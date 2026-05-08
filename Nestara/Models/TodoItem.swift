import Foundation
import FirebaseFirestore

enum TodoItemKind: String, Codable, CaseIterable, Hashable {
    case personal
    case assigned
    case upForGrabs
}

enum TodoItemStatus: String, Codable, CaseIterable, Hashable {
    case pending
    case submitted
    case approved
    case missed
    case completed
}

struct TodoItem: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var familyId: String
    var kind: TodoItemKind
    var title: String
    var createdBy: String
    @ServerTimestamp var createdAt: Date?

    // Personal only.
    var ownerId: String?

    // Assigned + Up for Grabs.
    var assignedTo: String?
    var points: Int = 0
    var photoRequired: Bool = false
    var dueDate: Date?

    // Lifecycle.
    var status: TodoItemStatus = .pending
    var completedBy: String?
    var completedAt: Date?
    var photoUrl: String?
    var approvedBy: String?
    var approvedAt: Date?
    var rejectedReason: String?
}

extension TodoItem {
    static var mockPersonal: TodoItem {
        TodoItem(
            id: "mock-personal",
            familyId: "fam",
            kind: .personal,
            title: "Pick up dry cleaning",
            createdBy: "user-1",
            createdAt: Date(),
            ownerId: "user-1"
        )
    }

    static var mockAssigned: TodoItem {
        TodoItem(
            id: "mock-assigned",
            familyId: "fam",
            kind: .assigned,
            title: "Take out the recycling",
            createdBy: "parent-1",
            createdAt: Date(),
            assignedTo: "kid-1",
            points: 5,
            photoRequired: false,
            dueDate: Calendar.current.date(byAdding: .day, value: 1, to: Date())
        )
    }

    static var mockUpForGrabs: TodoItem {
        TodoItem(
            id: "mock-ufg",
            familyId: "fam",
            kind: .upForGrabs,
            title: "Wash the car",
            createdBy: "parent-1",
            createdAt: Date(),
            assignedTo: nil,
            points: 15,
            photoRequired: true,
            dueDate: Calendar.current.date(byAdding: .day, value: 2, to: Date())
        )
    }
}
