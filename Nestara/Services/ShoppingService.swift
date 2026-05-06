import Foundation
import FirebaseAuth
import FirebaseFirestore

@Observable
final class ShoppingService {
    static let shared = ShoppingService()

    var items: [ShoppingItem] = []
    var library: [ShoppingLibraryItem] = []
    var isLoading: Bool = false
    var errorMessage: String?

    private var attachedFamilyId: String?
    private var listener: ListenerRegistration?
    private var libraryListener: ListenerRegistration?

    private init() {}

    // MARK: - Listening

    func startListening(familyId: String) {
        if attachedFamilyId == familyId { return }
        stopListening()
        attachedFamilyId = familyId
        let firestore = Firestore.firestore()
        listener = firestore.collection("families/\(familyId)/shoppingList")
            .addSnapshotListener { [weak self] snap, _ in
                Task { @MainActor [weak self] in
                    let docs = snap?.documents ?? []
                    self?.items = docs.compactMap { try? $0.data(as: ShoppingItem.self) }
                }
            }
        libraryListener = firestore.collection("families/\(familyId)/shoppingLibrary")
            .addSnapshotListener { [weak self] snap, _ in
                Task { @MainActor [weak self] in
                    let docs = snap?.documents ?? []
                    self?.library = docs.compactMap {
                        try? $0.data(as: ShoppingLibraryItem.self)
                    }
                }
            }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
        libraryListener?.remove()
        libraryListener = nil
        attachedFamilyId = nil
        items = []
        library = []
    }

    // MARK: - CRUD

    func addItem(_ name: String) async throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw ShoppingFlowError.noFamily
        }
        guard let uid = Auth.auth().currentUser?.uid else {
            throw ShoppingFlowError.generic
        }
        let firestore = Firestore.firestore()
        let coll = firestore.collection("families/\(familyId)/shoppingList")
        if let existing = items.first(where: {
            !$0.purchased && $0.name.lowercased() == trimmed.lowercased()
        }), let existingId = existing.id {
            try await coll.document(existingId).updateData([
                "addedAt": FieldValue.serverTimestamp(),
                "addedBy": uid
            ])
            await upsertLibrary(name: trimmed, uid: uid, familyId: familyId)
            return
        }
        let item = ShoppingItem(
            id: nil,
            name: trimmed,
            addedBy: uid,
            addedAt: nil,
            purchased: false,
            purchasedBy: nil,
            purchasedAt: nil
        )
        let ref = coll.document()
        let data = try Firestore.Encoder().encode(item)
        try await ref.setData(data)
        await upsertLibrary(name: trimmed, uid: uid, familyId: familyId)
        await BadgeService.shared.evaluate(memberId: uid)
    }

    private func upsertLibrary(name: String, uid: String, familyId: String) async {
        let firestore = Firestore.firestore()
        let coll = firestore.collection("families/\(familyId)/shoppingLibrary")
        let normalized = name.lowercased()
        if let existing = library.first(where: { $0.name.lowercased() == normalized }),
           let existingId = existing.id {
            try? await coll.document(existingId).updateData([
                "useCount": FieldValue.increment(Int64(1)),
                "lastUsed": FieldValue.serverTimestamp()
            ])
            return
        }
        let entry = ShoppingLibraryItem(
            id: nil,
            name: name,
            useCount: 1,
            lastUsed: nil,
            createdBy: uid,
            createdAt: nil
        )
        guard let data = try? Firestore.Encoder().encode(entry) else { return }
        try? await coll.document().setData(data)
    }

    func deleteLibraryItem(_ itemId: String) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw ShoppingFlowError.noFamily
        }
        let firestore = Firestore.firestore()
        try await firestore.collection("families/\(familyId)/shoppingLibrary")
            .document(itemId).delete()
    }

    func togglePurchased(_ itemId: String) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw ShoppingFlowError.noFamily
        }
        guard let uid = Auth.auth().currentUser?.uid else {
            throw ShoppingFlowError.generic
        }
        guard let item = items.first(where: { $0.id == itemId }) else {
            throw ShoppingFlowError.generic
        }
        let firestore = Firestore.firestore()
        let ref = firestore.collection("families/\(familyId)/shoppingList").document(itemId)
        if item.purchased {
            try await ref.updateData([
                "purchased": false,
                "purchasedAt": FieldValue.delete(),
                "purchasedBy": FieldValue.delete()
            ])
        } else {
            try await ref.updateData([
                "purchased": true,
                "purchasedAt": Timestamp(date: Date()),
                "purchasedBy": uid
            ])
        }
    }

    func deleteItem(_ itemId: String) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw ShoppingFlowError.noFamily
        }
        guard let uid = Auth.auth().currentUser?.uid else {
            throw ShoppingFlowError.generic
        }
        guard let item = items.first(where: { $0.id == itemId }) else {
            throw ShoppingFlowError.generic
        }
        let isAdder = item.addedBy == uid
        let isPurchaser = item.purchasedBy == uid
        let isParent = FamilyService.shared.members
            .first { $0.id == uid }?.role == .parent
        guard isAdder || isPurchaser || isParent else {
            throw ShoppingFlowError.notAllowed
        }
        let firestore = Firestore.firestore()
        try await firestore.collection("families/\(familyId)/shoppingList")
            .document(itemId).delete()
    }

    // swiftlint:disable:next todo
    // TODO: Step 20 — move "auto-clear after a window" to a Cloud Function so it
    // runs without requiring someone to open the app.
    func clearPurchased() async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw ShoppingFlowError.noFamily
        }
        let purchased = items.filter(\.purchased)
        guard !purchased.isEmpty else { return }
        let firestore = Firestore.firestore()
        let batch = firestore.batch()
        for item in purchased {
            guard let id = item.id else { continue }
            let ref = firestore.collection("families/\(familyId)/shoppingList").document(id)
            batch.deleteDocument(ref)
        }
        try await batch.commit()
    }
}

enum ShoppingFlowError: LocalizedError {
    case network
    case noFamily
    case notAllowed
    case generic

    var errorDescription: String? {
        switch self {
        case .network:
            return "We couldn't reach Nestara right now. Try again in a moment."
        case .noFamily:
            return "Join or create a circle before shopping."
        case .notAllowed:
            return "Only the person who added it (or a parent) can remove it."
        case .generic:
            return "Something didn't quite work. Give it another try in a moment."
        }
    }
}
