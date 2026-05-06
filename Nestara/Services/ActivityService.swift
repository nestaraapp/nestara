import Foundation
import FirebaseFirestore

@Observable
final class ActivityService {
    static let shared = ActivityService()

    var events: [ActivityEvent] = []

    private var attachedFamilyId: String?
    private var listener: ListenerRegistration?

    private init() {}

    // MARK: - Listening

    func startListening(familyId: String) {
        if attachedFamilyId == familyId { return }
        stopListening()
        attachedFamilyId = familyId
        let firestore = Firestore.firestore()
        listener = firestore.collection("families/\(familyId)/activity")
            .order(by: "timestamp", descending: true)
            .limit(to: 100)
            .addSnapshotListener { [weak self] snap, _ in
                Task { @MainActor [weak self] in
                    let docs = snap?.documents ?? []
                    self?.events = docs.compactMap { try? $0.data(as: ActivityEvent.self) }
                }
            }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
        attachedFamilyId = nil
        events = []
    }

    func recordStreakMilestone(memberId: String, days: Int) async {
        guard let familyId = FamilyService.shared.currentFamily?.id else { return }
        let memberName = FamilyService.shared.members
            .first { $0.id == memberId }?.displayName ?? "Someone"
        let event = ActivityEvent(
            id: nil,
            type: "streak",
            userId: memberId,
            refId: nil,
            message: "\(memberName) hit a \(days)-day streak",
            timestamp: nil,
            points: nil,
            photoUrl: nil
        )
        await write(event)
        _ = familyId
    }

    func recordPointsMilestone(memberId: String, total: Int) async {
        let memberName = FamilyService.shared.members
            .first { $0.id == memberId }?.displayName ?? "Someone"
        let event = ActivityEvent(
            id: nil,
            type: "points",
            userId: memberId,
            refId: nil,
            message: "\(memberName) reached \(total) points",
            timestamp: nil,
            points: total,
            photoUrl: nil
        )
        await write(event)
    }

    func recordTopOfWeek(memberId: String) async {
        let memberName = FamilyService.shared.members
            .first { $0.id == memberId }?.displayName ?? "Someone"
        let event = ActivityEvent(
            id: nil,
            type: "topOfWeek",
            userId: memberId,
            refId: nil,
            message: "\(memberName) took MVP of the Week",
            timestamp: nil,
            points: nil,
            photoUrl: nil
        )
        await write(event)
    }

    private func write(_ event: ActivityEvent) async {
        guard let familyId = FamilyService.shared.currentFamily?.id else { return }
        let firestore = Firestore.firestore()
        guard let data = try? Firestore.Encoder().encode(event) else { return }
        try? await firestore.collection("families/\(familyId)/activity")
            .document().setData(data)
    }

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
