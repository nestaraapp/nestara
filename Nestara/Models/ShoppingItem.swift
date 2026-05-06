import Foundation
import FirebaseFirestore

struct ShoppingItem: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var name: String
    var addedBy: String
    @ServerTimestamp var addedAt: Date?
    var purchased: Bool = false
    var purchasedBy: String?
    var purchasedAt: Date?
}
