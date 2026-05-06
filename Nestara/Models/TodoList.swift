import Foundation
import FirebaseFirestore

enum ListKind: String, Codable, CaseIterable, Hashable {
    case yours
    case assigned
}

struct TodoList: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var name: String
    var icon: String?
    var accentColor: String?
    var kind: ListKind
    var createdBy: String
    var assignedTo: [String] = []
    var sortOrder: Int = 0
    @ServerTimestamp var createdAt: Date?
    var archived: Bool = false
}
