import Foundation
import FirebaseFirestore

// LEGACY — pre-v1.1 list item model, used inside a LegacyTodoList container.
// Read-only during the v1.1 migration window via TodoListMigrationService.
// Scheduled for removal in v1.2.

struct LegacyTodoItem: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var title: String
    var description: String?
    var listId: String
    var dueDate: Date?
    var completed: Bool = false
    var completedAt: Date?
    var completedBy: String?
    var sortOrder: Int = 0
    @ServerTimestamp var createdAt: Date?
}
