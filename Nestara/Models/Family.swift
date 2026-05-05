import Foundation
import FirebaseFirestore

struct Family: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var name: String
    var inviteCode: String
    var createdBy: String
    @ServerTimestamp var createdAt: Date?
    var settings: Settings = Settings()

    struct Settings: Codable, Hashable {}
}
