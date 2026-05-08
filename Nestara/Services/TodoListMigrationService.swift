import Foundation
import FirebaseAuth
import FirebaseFirestore

/// One-shot v1.1 migration from the legacy `todoLists` + `todoLists/{}/items`
/// shape into the new flat `todoItems` collection. Per-user, idempotent
/// (deterministic doc IDs + setData merge), gated on `users/{uid}.migratedToFlatLists`.
///
/// Each user only migrates the lists they CREATED. For shared lists this means
/// the original parent owns the migration — kids who were members of a shared
/// list don't re-create the same items. The legacy model did not track
/// per-item assignees, so a shared list maps to a single recipient: the first
/// member in the list's `assignedTo` array, falling back to the creator if
/// the array is empty. This is an acknowledged lossy mapping, called out in
/// the v1.1 release notes.
@Observable
@MainActor
final class TodoListMigrationService {
    static let shared = TodoListMigrationService()

    private(set) var isMigrating: Bool = false
    private var attemptedThisSession: Bool = false

    private init() {}

    func migrateIfNeeded() async {
        guard !attemptedThisSession, !isMigrating else { return }
        guard let uid = Auth.auth().currentUser?.uid else { return }
        guard let familyId = FamilyService.shared.currentFamily?.id else { return }
        attemptedThisSession = true

        let firestore = Firestore.firestore()
        let userRef = firestore.collection("users").document(uid)
        do {
            let userSnap = try await userRef.getDocument()
            let already = userSnap.data()?["migratedToFlatLists"] as? Bool ?? false
            if already { return }

            isMigrating = true
            defer { isMigrating = false }

            try await runMigration(uid: uid, familyId: familyId, firestore: firestore)
            try await userRef.setData(["migratedToFlatLists": true], merge: true)
        } catch {
            // Migration is best-effort: leave attemptedThisSession true so we
            // don't loop in-session, but the flag remains false on the user
            // doc, so the next app launch retries.
        }
    }

    private func runMigration(uid: String,
                              familyId: String,
                              firestore: Firestore) async throws {
        // Only migrate lists the current user created. This dedups across
        // family members in a clean per-user way — every legacy list has
        // exactly one creator.
        let listsRef = firestore.collection("families/\(familyId)/todoLists")
        let listsSnap = try await listsRef
            .whereField("createdBy", isEqualTo: uid)
            .getDocuments()

        for listDoc in listsSnap.documents {
            try? await migrateList(listDoc: listDoc, familyId: familyId,
                                   firestore: firestore)
        }
    }

    private struct ListContext {
        let listId: String
        let oldList: LegacyTodoList
        let familyId: String
        let firestore: Firestore
        var isYours: Bool { oldList.kind == .yours }
        // Pragmatic fallback: legacy shared lists didn't have per-item
        // assignees, so we route every item to the first listed member.
        var assignedFallback: String { oldList.assignedTo.first ?? oldList.createdBy }
    }

    private func migrateList(listDoc: QueryDocumentSnapshot,
                             familyId: String,
                             firestore: Firestore) async throws {
        guard let oldList = try? listDoc.data(as: LegacyTodoList.self) else { return }
        let context = ListContext(listId: listDoc.documentID,
                                  oldList: oldList,
                                  familyId: familyId,
                                  firestore: firestore)

        let itemsRef = firestore
            .collection("families/\(familyId)/todoLists/\(context.listId)/items")
        let itemsSnap = try await itemsRef.getDocuments()

        for itemDoc in itemsSnap.documents {
            guard let oldItem = try? itemDoc.data(as: LegacyTodoItem.self) else { continue }
            try? await migrateItem(oldItem: oldItem,
                                   itemDocId: itemDoc.documentID,
                                   context: context)
        }
    }

    private func migrateItem(oldItem: LegacyTodoItem,
                             itemDocId: String,
                             context: ListContext) async throws {
        // Skip already-completed shared items: bringing them back as pending
        // would just generate noise. Personal completed items DO migrate so
        // the user retains the "first todo" badge / done-section history.
        if !context.isYours && oldItem.completed { return }

        let migratedDocId = "mig_\(context.listId)_\(itemDocId)"
        let newRef = context.firestore
            .collection("families/\(context.familyId)/todoItems")
            .document(migratedDocId)

        var createPayload: [String: Any] = [
            "familyId": context.familyId,
            "kind": context.isYours ? "personal" : "assigned",
            "title": oldItem.title,
            "createdBy": context.oldList.createdBy,
            "createdAt": Timestamp(date: oldItem.createdAt
                                   ?? context.oldList.createdAt
                                   ?? Date()),
            "status": "pending",
            "points": 0,
            "photoRequired": false
        ]
        if context.isYours {
            createPayload["ownerId"] = context.oldList.createdBy
        } else {
            createPayload["assignedTo"] = context.assignedFallback
        }
        if let due = oldItem.dueDate {
            createPayload["dueDate"] = Timestamp(date: due)
        }

        // Create. Rules require status=pending and absent server-only fields.
        try await newRef.setData(createPayload, merge: true)

        // Personal-only: reapply completion state via the personal-owner-toggle
        // path. Skipped for assigned (rules don't allow client status updates
        // on shared items, and we already skipped completed shared items above).
        if context.isYours && oldItem.completed {
            var completionPayload: [String: Any] = [
                "status": "completed"
            ]
            if let completedBy = oldItem.completedBy {
                completionPayload["completedBy"] = completedBy
            }
            if let completedAt = oldItem.completedAt {
                completionPayload["completedAt"] = Timestamp(date: completedAt)
            }
            try? await newRef.updateData(completionPayload)
        }
    }
}
