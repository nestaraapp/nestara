import Foundation
import FirebaseFirestore

@Observable
final class ActivityService {
    static let shared = ActivityService()

    private init() {}

    func recordChoreCompletion(member: Member,
                               chore: Chore,
                               completion: ChoreCompletion) async {
        guard let familyId = FamilyService.shared.currentFamily?.id else { return }
        guard let memberId = member.id else { return }
        let event = ActivityEvent(
            id: nil,
            type: "chore",
            userId: memberId,
            refId: chore.id,
            message: "\(member.displayName) completed \(chore.title)",
            timestamp: nil,
            points: completion.pointsAwarded,
            photoUrl: completion.photoUrl
        )
        let firestore = Firestore.firestore()
        let ref = firestore.collection("families/\(familyId)/activity").document()
        guard let data = try? Firestore.Encoder().encode(event) else { return }
        try? await ref.setData(data)
    }
}
