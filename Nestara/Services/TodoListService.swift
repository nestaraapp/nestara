import Foundation
import FirebaseAuth
import FirebaseFirestore

@Observable
final class TodoListService {
    static let shared = TodoListService()

    var lists: [TodoList] = []
    var items: [String: [Todo]] = [:]
    var isLoading: Bool = false
    var errorMessage: String?

    private var attachedFamilyId: String?
    private var listsListener: ListenerRegistration?
    private var itemListeners: [String: ListenerRegistration] = [:]

    private init() {}

    // MARK: - Listening

    func startListening(familyId: String) {
        if attachedFamilyId == familyId { return }
        stopListening()
        attachedFamilyId = familyId
        let firestore = Firestore.firestore()
        listsListener = firestore.collection("families/\(familyId)/todoLists")
            .whereField("archived", isEqualTo: false)
            .addSnapshotListener { [weak self] snap, _ in
                Task { @MainActor [weak self] in
                    let docs = snap?.documents ?? []
                    self?.lists = docs.compactMap { try? $0.data(as: TodoList.self) }
                }
            }
    }

    func stopListening() {
        listsListener?.remove()
        listsListener = nil
        for listener in itemListeners.values { listener.remove() }
        itemListeners.removeAll()
        attachedFamilyId = nil
        lists = []
        items = [:]
    }

    func startListeningItems(listId: String) {
        guard let familyId = attachedFamilyId else { return }
        if itemListeners[listId] != nil { return }
        let firestore = Firestore.firestore()
        let listener = firestore
            .collection("families/\(familyId)/todoLists/\(listId)/items")
            .order(by: "sortOrder")
            .addSnapshotListener { [weak self] snap, _ in
                Task { @MainActor [weak self] in
                    let docs = snap?.documents ?? []
                    self?.items[listId] = docs.compactMap { try? $0.data(as: Todo.self) }
                }
            }
        itemListeners[listId] = listener
    }

    func stopListeningItems(listId: String) {
        itemListeners[listId]?.remove()
        itemListeners[listId] = nil
        items[listId] = nil
    }

    // MARK: - Visibility (pure)

    func listsVisible(to memberId: String) -> (yours: [TodoList], assigned: [TodoList]) {
        Self.split(lists: lists, for: memberId)
    }

    static func split(lists: [TodoList],
                      for memberId: String) -> (yours: [TodoList], assigned: [TodoList]) {
        let yours = lists.filter { $0.createdBy == memberId }
        let assigned = lists.filter {
            $0.kind == .assigned
                && $0.assignedTo.contains(memberId)
                && $0.createdBy != memberId
        }
        return (yours, assigned)
    }

    static func validate(name: String,
                         kind: ListKind,
                         assignedTo: [String]) -> TodoFlowError? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .nameRequired }
        if kind == .yours && !assignedTo.isEmpty { return .yoursCannotAssign }
        if kind == .assigned && assignedTo.isEmpty { return .assignedNeedsMembers }
        return nil
    }

    // MARK: - List CRUD

    func createList(name: String,
                    kind: ListKind,
                    assignedTo: [String],
                    icon: String?,
                    accentColor: String?) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoFlowError.noFamily
        }
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoFlowError.generic }
        if let invalid = Self.validate(name: name, kind: kind, assignedTo: assignedTo) {
            throw invalid
        }
        let list = TodoList(
            id: nil,
            name: name.trimmingCharacters(in: .whitespacesAndNewlines),
            icon: icon,
            accentColor: accentColor,
            kind: kind,
            createdBy: uid,
            assignedTo: assignedTo,
            sortOrder: 0,
            createdAt: nil,
            archived: false
        )
        let firestore = Firestore.firestore()
        let ref = firestore.collection("families/\(familyId)/todoLists").document()
        let data = try Firestore.Encoder().encode(list)
        try await ref.setData(data)
    }

    func updateList(_ list: TodoList) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoFlowError.noFamily
        }
        guard let listId = list.id else { throw TodoFlowError.generic }
        try requireListOwner(list)
        if let invalid = Self.validate(
            name: list.name,
            kind: list.kind,
            assignedTo: list.assignedTo
        ) { throw invalid }
        let firestore = Firestore.firestore()
        let ref = firestore.collection("families/\(familyId)/todoLists").document(listId)
        let data = try Firestore.Encoder().encode(list)
        try await ref.setData(data, merge: true)
    }

    func deleteList(_ listId: String) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoFlowError.noFamily
        }
        guard let list = lists.first(where: { $0.id == listId }) else {
            throw TodoFlowError.generic
        }
        try requireListOwner(list)
        let firestore = Firestore.firestore()
        let coll = firestore.collection("families/\(familyId)/todoLists/\(listId)/items")
        let snap = try await coll.getDocuments()
        let batch = firestore.batch()
        for doc in snap.documents { batch.deleteDocument(doc.reference) }
        let listRef = firestore.collection("families/\(familyId)/todoLists").document(listId)
        batch.deleteDocument(listRef)
        try await batch.commit()
    }

    func archiveList(_ listId: String) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoFlowError.noFamily
        }
        guard let list = lists.first(where: { $0.id == listId }) else {
            throw TodoFlowError.generic
        }
        try requireListOwner(list)
        let firestore = Firestore.firestore()
        let ref = firestore.collection("families/\(familyId)/todoLists").document(listId)
        try await ref.updateData(["archived": true])
    }

    // MARK: - Item CRUD

    func addItem(_ item: Todo) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoFlowError.noFamily
        }
        guard let list = lists.first(where: { $0.id == item.listId }) else {
            throw TodoFlowError.generic
        }
        try requireItemEditor(list)
        let firestore = Firestore.firestore()
        let coll = firestore.collection("families/\(familyId)/todoLists/\(item.listId)/items")
        let ref = coll.document()
        let data = try Firestore.Encoder().encode(item)
        try await ref.setData(data)
    }

    func toggleCompleted(_ itemId: String, listId: String) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoFlowError.noFamily
        }
        guard let list = lists.first(where: { $0.id == listId }) else {
            throw TodoFlowError.generic
        }
        try requireItemEditor(list)
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoFlowError.generic }
        guard let item = items[listId]?.first(where: { $0.id == itemId }) else {
            throw TodoFlowError.generic
        }
        let firestore = Firestore.firestore()
        let ref = firestore.collection("families/\(familyId)/todoLists/\(listId)/items")
            .document(itemId)
        if item.completed {
            try await ref.updateData([
                "completed": false,
                "completedAt": FieldValue.delete(),
                "completedBy": FieldValue.delete()
            ])
        } else {
            try await ref.updateData([
                "completed": true,
                "completedAt": Timestamp(date: Date()),
                "completedBy": uid
            ])
            await BadgeService.shared.evaluate(memberId: uid)
        }
    }

    func updateItem(_ item: Todo) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoFlowError.noFamily
        }
        guard let itemId = item.id else { throw TodoFlowError.generic }
        guard let list = lists.first(where: { $0.id == item.listId }) else {
            throw TodoFlowError.generic
        }
        try requireItemEditor(list)
        let firestore = Firestore.firestore()
        let ref = firestore.collection("families/\(familyId)/todoLists/\(item.listId)/items")
            .document(itemId)
        let data = try Firestore.Encoder().encode(item)
        try await ref.setData(data, merge: true)
    }

    func deleteItem(_ itemId: String, listId: String) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoFlowError.noFamily
        }
        guard let list = lists.first(where: { $0.id == listId }) else {
            throw TodoFlowError.generic
        }
        try requireItemEditor(list)
        let firestore = Firestore.firestore()
        try await firestore.collection("families/\(familyId)/todoLists/\(listId)/items")
            .document(itemId).delete()
    }

    func reorderItems(_ items: [Todo], listId: String) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoFlowError.noFamily
        }
        guard let list = lists.first(where: { $0.id == listId }) else {
            throw TodoFlowError.generic
        }
        try requireItemEditor(list)
        let firestore = Firestore.firestore()
        let batch = firestore.batch()
        for (index, item) in items.enumerated() {
            guard let itemId = item.id else { continue }
            let ref = firestore.collection("families/\(familyId)/todoLists/\(listId)/items")
                .document(itemId)
            batch.updateData(["sortOrder": index], forDocument: ref)
        }
        try await batch.commit()
    }

    // MARK: - Permissions

    private func requireListOwner(_ list: TodoList) throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoFlowError.generic }
        if list.createdBy == uid { return }
        guard let role = FamilyService.shared.members.first(where: { $0.id == uid })?.role else {
            throw TodoFlowError.generic
        }
        if PermissionGate.can(.editAnyList, as: role) { return }
        throw TodoFlowError.notAllowed
    }

    private func requireItemEditor(_ list: TodoList) throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoFlowError.generic }
        if list.createdBy == uid { return }
        if list.assignedTo.contains(uid) { return }
        guard let role = FamilyService.shared.members.first(where: { $0.id == uid })?.role else {
            throw TodoFlowError.generic
        }
        if PermissionGate.can(.editAnyList, as: role) { return }
        throw TodoFlowError.notAllowed
    }
}

enum TodoFlowError: LocalizedError, Equatable, Sendable {
    case network
    case noFamily
    case nameRequired
    case yoursCannotAssign
    case assignedNeedsMembers
    case notAllowed
    case generic

    var errorDescription: String? {
        switch self {
        case .network:
            return "We couldn't reach Nestara right now. Try again in a moment."
        case .noFamily:
            return "Join or create a circle before adding lists."
        case .nameRequired:
            return "Give the list a name first."
        case .yoursCannotAssign:
            return "Yours-lists are private — they can't have other members."
        case .assignedNeedsMembers:
            return "Pick at least one member for this shared list."
        case .notAllowed:
            return "Only the list owner or a parent can do that."
        case .generic:
            return "Something didn't quite work. Give it another try in a moment."
        }
    }
}
