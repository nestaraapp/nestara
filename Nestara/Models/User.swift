import Foundation

struct User: Codable, Identifiable, Hashable {
    var id: String
    var displayName: String?
    var email: String?
    var photoURL: String?
    var createdAt: Date?
}
