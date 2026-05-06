import Foundation
import FirebaseFirestore

struct ActivityEvent: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var type: String
    var userId: String
    var refId: String?
    var message: String
    @ServerTimestamp var timestamp: Date?
    var points: Int?
    var photoUrl: String?
}
