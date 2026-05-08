import Foundation
import FirebaseFirestore

// LEGACY — pre-v1.1 named-list-container model. Read-only during the v1.1
// migration window via TodoListMigrationService. Scheduled for removal in
// v1.2 once migration is verified across the install base.

enum LegacyListKind: String, Codable, CaseIterable, Hashable {
    case yours
    case assigned
}

struct LegacyTodoList: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var name: String
    var icon: String?
    var accentColor: String?
    var kind: LegacyListKind
    var createdBy: String
    var assignedTo: [String] = []
    var sortOrder: Int = 0
    @ServerTimestamp var createdAt: Date?
    var archived: Bool = false
}
