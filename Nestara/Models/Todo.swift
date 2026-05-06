import Foundation
import FirebaseFirestore

struct Todo: Codable, Identifiable, Hashable {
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
