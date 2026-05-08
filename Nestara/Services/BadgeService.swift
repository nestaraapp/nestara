import Foundation
import FirebaseAuth
import FirebaseFirestore

@Observable
final class BadgeService {
    static let shared = BadgeService()

    var earnedByMember: [String: [EarnedBadge]] = [:]

    private var attachedFamilyId: String?
    private var earnedListeners: [String: ListenerRegistration] = [:]

    private init() {}

    // MARK: - Listening

    func startListening(familyId: String, memberIds: [String]) {
        let key = familyId + "|" + memberIds.sorted().joined(separator: ",")
        if attachedFamilyId == key { return }
        stopListening()
        attachedFamilyId = key
        let firestore = Firestore.firestore()
        for memberId in memberIds {
            let listener = firestore
                .collection("families/\(familyId)/badges/\(memberId)/earned")
                .addSnapshotListener { [weak self] snap, _ in
                    Task { @MainActor [weak self] in
                        let docs = snap?.documents ?? []
                        self?.earnedByMember[memberId] = docs.compactMap {
                            try? $0.data(as: EarnedBadge.self)
                        }
                    }
                }
            earnedListeners[memberId] = listener
        }
    }

    func stopListening() {
        for listener in earnedListeners.values { listener.remove() }
        earnedListeners.removeAll()
        attachedFamilyId = nil
        earnedByMember = [:]
    }

    // MARK: - Lookup helpers

    func isEarned(badgeId: String, by memberId: String) -> Bool {
        (earnedByMember[memberId] ?? []).contains { $0.badgeId == badgeId }
    }

    func earnedCount(for memberId: String) -> Int {
        (earnedByMember[memberId] ?? []).count
    }

    // MARK: - Snapshot

    struct Snapshot {
        var lifetimePoints: Int = 0
        var streakDays: Int = 0
        var choreCount: Int = 0
        var photoCount: Int = 0
        var earlyMorningCount: Int = 0
        var earlyBeforeDueCount: Int = 0
        var listAddsCount: Int = 0
        var activeDays: Int = 0
        var firstTodoComplete: Bool = false
        var firstShoppingAdd: Bool = false
        var topOfWeek: Bool = false
        var helpedCount: Int = 0
    }

    func snapshot(for memberId: String) -> Snapshot {
        var snap = Snapshot()
        if let member = FamilyService.shared.members.first(where: { $0.id == memberId }) {
            snap.lifetimePoints = member.points
            snap.streakDays = member.streakCount
        }
        let events = ActivityService.shared.events.filter { $0.userId == memberId }
        let choreEvents = events.filter { $0.type == "chore" }
        snap.choreCount = choreEvents.count
        snap.photoCount = choreEvents.filter { ($0.photoUrl ?? "").isEmpty == false }.count
        snap.earlyMorningCount = choreEvents.filter { event in
            guard let date = event.timestamp else { return false }
            return Calendar.current.component(.hour, from: date) < 9
        }.count
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dayKeys = Set(events.compactMap { event -> String? in
            guard let date = event.timestamp else { return nil }
            return formatter.string(from: date)
        })
        snap.activeDays = dayKeys.count
        let yoursDone = TodoItemService.shared.yoursItems.contains {
            $0.completedBy == memberId && $0.status == .completed
        }
        let sharedDone = TodoItemService.shared.sharedItems.contains {
            $0.completedBy == memberId &&
                ($0.status == .completed || $0.status == .approved)
        }
        snap.firstTodoComplete = yoursDone || sharedDone
        let shoppingMine = ShoppingService.shared.items.contains { $0.addedBy == memberId }
        let libraryMine = ShoppingService.shared.library.contains { $0.createdBy == memberId }
        snap.firstShoppingAdd = shoppingMine || libraryMine
        snap.listAddsCount = ShoppingService.shared.library
            .filter { $0.createdBy == memberId }
            .count
        snap.topOfWeek = isTopOfWeek(memberId: memberId)
        return snap
    }

    private func isTopOfWeek(memberId: String) -> Bool {
        let cal = Calendar.current
        guard let weekStart = cal.date(byAdding: .day, value: -7, to: Date()) else {
            return false
        }
        let range = DateInterval(start: weekStart, end: Date())
        let scored = FamilyService.shared.members.map { member -> (String, Int) in
            (
                member.id ?? "",
                RecognitionService.shared.points(forMember: member.id ?? "", in: range)
            )
        }
        guard let top = scored.max(by: { $0.1 < $1.1 }), top.1 > 0 else { return false }
        return top.0 == memberId
    }

    // MARK: - Evaluation

    func evaluate(memberId: String) async {
        let snap = snapshot(for: memberId)
        let earned = Set((earnedByMember[memberId] ?? []).map { $0.badgeId })
        for badge in Badges.all where !earned.contains(badge.id) {
            if matches(badge.criteria, snapshot: snap) {
                await unlock(badge: badge, memberId: memberId)
            }
        }
    }

    private func matches(_ criteria: BadgeCriteria, snapshot snap: Snapshot) -> Bool {
        if let value = numericTarget(for: criteria, snapshot: snap) {
            return value.actual >= value.target
        }
        return matchesBoolean(criteria, snapshot: snap)
    }

    // swiftlint:disable:next cyclomatic_complexity
    private func numericTarget(for criteria: BadgeCriteria,
                               snapshot snap: Snapshot) -> (actual: Int, target: Int)? {
        switch criteria {
        case .firstChore: return (snap.choreCount, 1)
        case .choresCompleted(let target): return (snap.choreCount, target)
        case .streakDays(let target): return (snap.streakDays, target)
        case .pointsEarned(let target): return (snap.lifetimePoints, target)
        case .photoCompletions(let target): return (snap.photoCount, target)
        case .listAdds(let target): return (snap.listAddsCount, target)
        case .activeForDays(let target): return (snap.activeDays, target)
        case .earlyBeforeDue(let target): return (snap.earlyBeforeDueCount, target)
        case .earlyMorningChores(let target): return (snap.earlyMorningCount, target)
        case .helpedSomeoneElse(let target): return (snap.helpedCount, target)
        default: return nil
        }
    }

    private func matchesBoolean(_ criteria: BadgeCriteria,
                                snapshot snap: Snapshot) -> Bool {
        switch criteria {
        case .firstTodo: return snap.firstTodoComplete
        case .firstShoppingItem: return snap.firstShoppingAdd
        case .topOfWeek: return snap.topOfWeek
        default: return false
        }
    }

    private func unlock(badge: Badge, memberId: String) async {
        guard let familyId = FamilyService.shared.currentFamily?.id else { return }
        let firestore = Firestore.firestore()
        let earnedRef = firestore
            .collection("families/\(familyId)/badges/\(memberId)/earned")
            .document(badge.id)
        let didUnlock = await runUnlockTransaction(earnedRef: earnedRef, badgeId: badge.id)
        guard didUnlock else { return }
        await writeActivity(badge: badge, memberId: memberId, familyId: familyId)
        if memberId == AuthService.shared.currentUser?.id {
            await MainActor.run { BadgeNotificationCenter.shared.enqueue(badge) }
        }
    }

    private func runUnlockTransaction(earnedRef: DocumentReference,
                                      badgeId: String) async -> Bool {
        let firestore = Firestore.firestore()
        var unlocked = false
        _ = try? await firestore.runTransaction { transaction, errorPointer -> Any? in
            do {
                let snap = try transaction.getDocument(earnedRef)
                if snap.exists { return nil }
                let earned = EarnedBadge(id: nil, badgeId: badgeId, earnedAt: nil)
                try transaction.setData(from: earned, forDocument: earnedRef)
                unlocked = true
            } catch let error as NSError {
                errorPointer?.pointee = error
            }
            return nil
        }
        return unlocked
    }

    private func writeActivity(badge: Badge, memberId: String, familyId: String) async {
        let firestore = Firestore.firestore()
        let memberName = FamilyService.shared.members
            .first { $0.id == memberId }?.displayName ?? "Someone"
        let event = ActivityEvent(
            id: nil,
            type: "badge",
            userId: memberId,
            refId: badge.id,
            message: "\(memberName) earned \(badge.name) \(badge.emoji)",
            timestamp: nil,
            points: nil,
            photoUrl: nil
        )
        guard let data = try? Firestore.Encoder().encode(event) else { return }
        try? await firestore.collection("families/\(familyId)/activity")
            .document().setData(data)
    }
}
