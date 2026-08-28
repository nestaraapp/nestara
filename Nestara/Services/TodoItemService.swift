import Foundation
import UIKit
import FirebaseAuth
import FirebaseFirestore

@Observable
final class TodoItemService {
    static let shared = TodoItemService()

    var yoursItems: [TodoItem] = []
    var sharedItems: [TodoItem] = []
    var isLoading: Bool = false
    var errorMessage: String?

    private var attachedFamilyId: String?
    private var attachedUserId: String?
    private var yoursListener: ListenerRegistration?
    private var sharedListener: ListenerRegistration?

    private init() {}

    // MARK: - Listening

    func startListening(familyId: String, userId: String) {
        if attachedFamilyId == familyId && attachedUserId == userId { return }
        stopListening()
        attachedFamilyId = familyId
        attachedUserId = userId
        let firestore = Firestore.firestore()

        yoursListener = firestore.collection("families/\(familyId)/todoItems")
            .whereField("kind", isEqualTo: TodoItemKind.personal.rawValue)
            .whereField("ownerId", isEqualTo: userId)
            .addSnapshotListener { [weak self] snap, _ in
                Task { @MainActor [weak self] in
                    let docs = snap?.documents ?? []
                    self?.yoursItems = docs.compactMap { try? $0.data(as: TodoItem.self) }
                    WidgetSnapshotService.shared.refresh()
                }
            }

        sharedListener = firestore.collection("families/\(familyId)/todoItems")
            .whereField("kind", in: [
                TodoItemKind.assigned.rawValue,
                TodoItemKind.upForGrabs.rawValue
            ])
            .addSnapshotListener { [weak self] snap, _ in
                Task { @MainActor [weak self] in
                    let docs = snap?.documents ?? []
                    self?.sharedItems = docs.compactMap { try? $0.data(as: TodoItem.self) }
                    WidgetSnapshotService.shared.refresh()
                }
            }
    }

    func stopListening() {
        yoursListener?.remove()
        sharedListener?.remove()
        yoursListener = nil
        sharedListener = nil
        attachedFamilyId = nil
        attachedUserId = nil
        yoursItems = []
        sharedItems = []
    }

    // MARK: - Filters

    func assigned(for userId: String, isParent: Bool) -> [TodoItem] {
        let visible = sharedItems.filter { item in
            switch item.status {
            case .pending, .submitted, .approved, .completed, .missed:
                return true
            }
        }
        if isParent { return visible }
        return visible.filter {
            ($0.kind == .assigned && $0.assignedTo == userId)
                || $0.kind == .upForGrabs
        }
    }

    func upForGrabs() -> [TodoItem] {
        sharedItems.filter { $0.kind == .upForGrabs }
    }

    // MARK: - Validation

    static func validatePersonal(title: String) -> TodoItemFlowError? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .titleRequired }
        return nil
    }

    static func validateAssigned(title: String,
                                 points: Int,
                                 dueDate: Date?) -> TodoItemFlowError? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .titleRequired }
        if dueDate == nil { return .dueDateRequired }
        if points < 0 || points > 50 { return .pointsOutOfRange }
        return nil
    }

    static func validateUpForGrabs(title: String,
                                   points: Int,
                                   dueDate: Date?) -> TodoItemFlowError? {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return .titleRequired }
        if dueDate == nil { return .dueDateRequired }
        if points < 1 || points > 50 { return .upForGrabsPointsTooLow }
        return nil
    }

    // MARK: - Create

    func createPersonal(title: String, dueDate: Date?) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoItemFlowError.noFamily
        }
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoItemFlowError.generic }
        if let invalid = Self.validatePersonal(title: title) { throw invalid }
        let item = TodoItem(
            id: nil,
            familyId: familyId,
            kind: .personal,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            createdBy: uid,
            createdAt: nil,
            ownerId: uid,
            assignedTo: nil,
            points: 0,
            photoRequired: false,
            dueDate: dueDate,
            status: .pending,
            completedBy: nil,
            completedAt: nil,
            photoUrl: nil,
            approvedBy: nil,
            approvedAt: nil,
            rejectedReason: nil
        )
        try await write(item)
    }

    func createAssigned(title: String,
                        assignedTo: String,
                        points: Int,
                        photoRequired: Bool,
                        dueDate: Date?) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoItemFlowError.noFamily
        }
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoItemFlowError.generic }
        try requireParent()
        if let invalid = Self.validateAssigned(title: title, points: points, dueDate: dueDate) {
            throw invalid
        }
        let item = TodoItem(
            id: nil,
            familyId: familyId,
            kind: .assigned,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            createdBy: uid,
            createdAt: nil,
            ownerId: nil,
            assignedTo: assignedTo,
            points: points,
            photoRequired: photoRequired,
            dueDate: dueDate,
            status: .pending,
            completedBy: nil,
            completedAt: nil,
            photoUrl: nil,
            approvedBy: nil,
            approvedAt: nil,
            rejectedReason: nil
        )
        try await write(item)
    }

    func createUpForGrabs(title: String,
                          points: Int,
                          dueDate: Date?) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw TodoItemFlowError.noFamily
        }
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoItemFlowError.generic }
        try requireParent()
        if let invalid = Self.validateUpForGrabs(title: title, points: points, dueDate: dueDate) {
            throw invalid
        }
        let item = TodoItem(
            id: nil,
            familyId: familyId,
            kind: .upForGrabs,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            createdBy: uid,
            createdAt: nil,
            ownerId: nil,
            assignedTo: nil,
            points: points,
            photoRequired: true,
            dueDate: dueDate,
            status: .pending,
            completedBy: nil,
            completedAt: nil,
            photoUrl: nil,
            approvedBy: nil,
            approvedAt: nil,
            rejectedReason: nil
        )
        try await write(item)
    }

    private func write(_ item: TodoItem) async throws {
        let firestore = Firestore.firestore()
        let ref = firestore.collection("families/\(item.familyId)/todoItems").document()
        let raw = try Firestore.Encoder().encode(item)
        // Firestore.Encoder writes Swift nil optionals as NSNull values, which
        // Firestore stores as `null` and security rules count as "present"
        // (`'field' in request.resource.data` is true even for null). The new
        // create rule rejects any present-but-server-only field, so strip
        // NSNull entries before writing.
        let cleaned = raw.compactMapValues { value -> Any? in
            value is NSNull ? nil : value
        }
        try await ref.setData(cleaned)
    }

    // MARK: - Personal lifecycle (direct writes; no points involved)

    func markPersonalComplete(_ item: TodoItem) async throws {
        guard let itemId = item.id else { throw TodoItemFlowError.generic }
        guard item.kind == .personal else { throw TodoItemFlowError.notAllowed }
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoItemFlowError.generic }
        guard item.ownerId == uid else { throw TodoItemFlowError.notAllowed }
        let firestore = Firestore.firestore()
        let ref = firestore
            .collection("families/\(item.familyId)/todoItems")
            .document(itemId)
        try await ref.updateData([
            "status": TodoItemStatus.completed.rawValue,
            "completedBy": uid,
            "completedAt": Timestamp(date: Date())
        ])
    }

    func reopenPersonal(_ item: TodoItem) async throws {
        guard let itemId = item.id else { throw TodoItemFlowError.generic }
        guard item.kind == .personal else { throw TodoItemFlowError.notAllowed }
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoItemFlowError.generic }
        guard item.ownerId == uid else { throw TodoItemFlowError.notAllowed }
        let firestore = Firestore.firestore()
        let ref = firestore
            .collection("families/\(item.familyId)/todoItems")
            .document(itemId)
        try await ref.updateData([
            "status": TodoItemStatus.pending.rawValue,
            "completedBy": FieldValue.delete(),
            "completedAt": FieldValue.delete()
        ])
    }

    func updateTitleAndDueDate(_ item: TodoItem,
                               title: String,
                               dueDate: Date?) async throws {
        guard let itemId = item.id else { throw TodoItemFlowError.generic }
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoItemFlowError.generic }
        if item.createdBy != uid { throw TodoItemFlowError.notAllowed }
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { throw TodoItemFlowError.titleRequired }
        var data: [String: Any] = ["title": trimmed]
        if let dueDate {
            data["dueDate"] = Timestamp(date: dueDate)
        } else if item.kind == .personal {
            data["dueDate"] = FieldValue.delete()
        }
        let firestore = Firestore.firestore()
        let ref = firestore
            .collection("families/\(item.familyId)/todoItems")
            .document(itemId)
        try await ref.updateData(data)
    }

    func deleteItem(_ item: TodoItem) async throws {
        guard let itemId = item.id else { throw TodoItemFlowError.generic }
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoItemFlowError.generic }
        if item.createdBy != uid { throw TodoItemFlowError.notAllowed }
        guard item.status == .pending || item.status == .completed else {
            throw TodoItemFlowError.deletionNotAllowedNow
        }
        let firestore = Firestore.firestore()
        try await firestore
            .collection("families/\(item.familyId)/todoItems")
            .document(itemId)
            .delete()
    }

    // MARK: - Server-routed mutations

    func submit(_ item: TodoItem, photo: UIImage?) async throws {
        guard let itemId = item.id else { throw TodoItemFlowError.generic }
        if item.photoRequired && photo == nil {
            throw TodoItemFlowError.photoRequired
        }
        var photoUrl: String?
        if let photo {
            let url = try await StorageService.shared.uploadTodoItemPhoto(
                photo,
                itemId: itemId
            )
            photoUrl = url.absoluteString
        }
        try await FunctionsService.shared.submitTodoItem(itemId: itemId,
                                                         familyId: item.familyId,
                                                         photoUrl: photoUrl)
    }

    func approve(_ item: TodoItem) async throws {
        guard let itemId = item.id else { throw TodoItemFlowError.generic }
        try requireParent()
        try await FunctionsService.shared.approveTodoItem(itemId: itemId,
                                                          familyId: item.familyId)
    }

    func reject(_ item: TodoItem, reason: String?) async throws {
        guard let itemId = item.id else { throw TodoItemFlowError.generic }
        try requireParent()
        try await FunctionsService.shared.rejectTodoItem(itemId: itemId,
                                                         familyId: item.familyId,
                                                         reason: reason)
    }

    // MARK: - Permissions

    private func requireParent() throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw TodoItemFlowError.generic }
        guard let role = FamilyService.shared.members.first(where: { $0.id == uid })?.role else {
            throw TodoItemFlowError.generic
        }
        if role != .parent { throw TodoItemFlowError.parentOnly }
    }
}

enum TodoItemFlowError: LocalizedError, Equatable, Sendable {
    case noFamily
    case titleRequired
    case dueDateRequired
    case pointsOutOfRange
    case upForGrabsPointsTooLow
    case parentOnly
    case notAllowed
    case photoRequired
    case deletionNotAllowedNow
    case generic

    var errorDescription: String? {
        switch self {
        case .noFamily:
            return "Join or create a circle before adding items."
        case .titleRequired:
            return "Give the item a title first."
        case .dueDateRequired:
            return "Pick a due date for this one."
        case .pointsOutOfRange:
            return "Points should be between 0 and 50."
        case .upForGrabsPointsTooLow:
            return "Up for Grabs needs at least 1 point."
        case .parentOnly:
            return "Only a parent can do that."
        case .notAllowed:
            return "That isn't yours to change."
        case .photoRequired:
            return "This one needs a photo."
        case .deletionNotAllowedNow:
            return "Wait for the parent's review before removing this."
        case .generic:
            return "Something didn't quite work. Give it another try in a moment."
        }
    }
}
