import Foundation
import FirebaseFirestore

struct ChoreTemplate: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var title: String
    var description: String?
    var defaultPoints: Int
    var defaultDueTime: String
    var defaultPhotoRequired: Bool
    var defaultRecurrence: String
    var createdBy: String
    @ServerTimestamp var createdAt: Date?
    var useCount: Int = 0
}

extension ChoreTemplate {
    func makeChore(assignTo: String,
                   createdBy: String,
                   customRecurrence: String? = nil,
                   customDueTime: String? = nil) -> Chore {
        Chore(
            id: nil,
            title: title,
            description: description,
            assignedTo: assignTo,
            recurrence: customRecurrence ?? defaultRecurrence,
            dueTime: customDueTime ?? defaultDueTime,
            points: defaultPoints,
            photoRequired: defaultPhotoRequired,
            active: true,
            templateId: id,
            createdBy: createdBy,
            createdAt: nil
        )
    }
}
