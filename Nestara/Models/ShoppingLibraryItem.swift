import Foundation
import FirebaseFirestore

struct ShoppingLibraryItem: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var name: String
    var useCount: Int = 0
    @ServerTimestamp var lastUsed: Date?
    var createdBy: String
    @ServerTimestamp var createdAt: Date?
}
