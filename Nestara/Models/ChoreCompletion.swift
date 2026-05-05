import Foundation
import FirebaseFirestore

struct ChoreCompletion: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var choreId: String
    var date: String
    var completedBy: String
    @ServerTimestamp var completedAt: Date?
    var photoUrl: String?
    var onTime: Bool
    var pointsAwarded: Int
    var approved: Bool = false
}
