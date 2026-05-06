import Foundation
import FirebaseAuth
import FirebaseFirestore

enum StreakOutcome: Sendable {
    case unchanged
    case set(Int)
}

extension StreakOutcome: Equatable {
    nonisolated static func == (lhs: StreakOutcome, rhs: StreakOutcome) -> Bool {
        switch (lhs, rhs) {
        case (.unchanged, .unchanged): return true
        case (.set(let lhsValue), .set(let rhsValue)): return lhsValue == rhsValue
        default: return false
        }
    }
}

@Observable
final class RecognitionService {
    static let shared = RecognitionService()

    private init() {}

    // MARK: - Pure streak math

    static func nextStreak(currentStreak: Int,
                           lastStreakDate: Date?,
                           completionDate: Date,
                           calendar: Calendar = .current) -> StreakOutcome {
        let today = calendar.startOfDay(for: completionDate)
        guard let last = lastStreakDate else {
            return .set(1)
        }
        let lastDay = calendar.startOfDay(for: last)
        if lastDay == today { return .unchanged }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: today),
           lastDay == yesterday {
            return .set(currentStreak + 1)
        }
        return .set(1)
    }

    static func resetIfStale(currentStreak: Int,
                             lastStreakDate: Date?,
                             now: Date = Date(),
                             calendar: Calendar = .current) -> Int? {
        guard let last = lastStreakDate else { return nil }
        guard currentStreak > 0 else { return nil }
        let today = calendar.startOfDay(for: now)
        let lastDay = calendar.startOfDay(for: last)
        guard let yesterday = calendar.date(byAdding: .day, value: -1, to: today) else { return nil }
        if lastDay < yesterday {
            return 0
        }
        return nil
    }

    // MARK: - Points + leaderboard

    func points(forMember memberId: String, in range: DateInterval) -> Int {
        ActivityService.shared.events
            .filter {
                $0.userId == memberId && $0.type == "chore"
                    && range.contains($0.timestamp ?? .distantPast)
            }
            .compactMap(\.points)
            .reduce(0, +)
    }

    var pointsHistory: [ActivityEvent] {
        let cutoff = Calendar.current.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        return ActivityService.shared.events.filter {
            $0.type == "chore" && $0.points != nil
                && ($0.timestamp ?? .distantPast) >= cutoff
        }
    }

    func leaderboard() -> [(member: Member, points: Int)] {
        let cal = Calendar.current
        let monthInterval = cal.dateInterval(of: .month, for: Date())
            ?? DateInterval(start: Date(), duration: 30 * 86_400)
        let pairs = FamilyService.shared.members.map { member -> (Member, Int) in
            let pts = points(forMember: member.id ?? "", in: monthInterval)
            return (member, pts)
        }
        return pairs.sorted {
            if $0.1 != $1.1 { return $0.1 > $1.1 }
            return $0.0.displayName.localizedCaseInsensitiveCompare($1.0.displayName)
                == .orderedAscending
        }
    }

    func currentMonthInterval(now: Date = Date(), calendar: Calendar = .current) -> DateInterval {
        calendar.dateInterval(of: .month, for: now)
            ?? DateInterval(start: now, duration: 30 * 86_400)
    }

    // MARK: - Wire-in

    func updateStreak(for memberId: String,
                      after completion: ChoreCompletion) async throws {
        guard completion.onTime else { return }
        guard let familyId = FamilyService.shared.currentFamily?.id else { return }
        let firestore = Firestore.firestore()
        let memberRef = firestore.collection("families/\(familyId)/members")
            .document(memberId)
        let snap = try await memberRef.getDocument()
        let data = snap.data() ?? [:]
        let current = data["streakCount"] as? Int ?? 0
        let last = (data["lastStreakDate"] as? Timestamp)?.dateValue()
        let completionDate = completion.completedAt ?? Date()
        let outcome = Self.nextStreak(
            currentStreak: current,
            lastStreakDate: last,
            completionDate: completionDate
        )
        switch outcome {
        case .unchanged:
            return
        case .set(let value):
            try await memberRef.updateData([
                "streakCount": value,
                "lastStreakDate": Timestamp(date: Calendar.current.startOfDay(for: completionDate))
            ])
            if [3, 7, 30].contains(value) {
                await ActivityService.shared.recordStreakMilestone(
                    memberId: memberId,
                    days: value
                )
            }
        }
    }

    func evaluateOwnStreakOnAppOpen() async {
        guard let familyId = FamilyService.shared.currentFamily?.id,
              let uid = Auth.auth().currentUser?.uid else { return }
        let firestore = Firestore.firestore()
        let memberRef = firestore.collection("families/\(familyId)/members")
            .document(uid)
        guard let snap = try? await memberRef.getDocument(),
              let data = snap.data() else { return }
        let current = data["streakCount"] as? Int ?? 0
        let last = (data["lastStreakDate"] as? Timestamp)?.dateValue()
        if let newValue = Self.resetIfStale(currentStreak: current, lastStreakDate: last) {
            try? await memberRef.updateData(["streakCount": newValue])
        }
    }
}
