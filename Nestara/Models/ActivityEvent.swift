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

extension ActivityEvent {
    /// Activity types that carry points. Chores are written by
    /// `awardPointsForCompletion`, Lists items by `submitTodoItem` and
    /// `approveTodoItem`. Both must be counted wherever points are totalled.
    static let pointEarningTypes: Set<String> = ["chore", "todoItem"]

    var earnsPoints: Bool {
        Self.pointEarningTypes.contains(type)
    }
}
