import Foundation

@Observable
@MainActor
final class HomeViewModel {
    var auth = AuthService.shared
    var family = FamilyService.shared
    var chores = ChoreService.shared
    var todos = TodoItemService.shared
    var events = EventService.shared
    var activity = ActivityService.shared
    var recognition = RecognitionService.shared

    var currentMember: Member? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }
    }

    var firstName: String {
        let trimmed = currentMember?.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed?.split(separator: " ").first.map(String.init) ?? "there"
    }

    var greeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        switch hour {
        case 5..<12: return "Good morning,"
        case 12..<17: return "Good afternoon,"
        case 17..<22: return "Good evening,"
        default: return "Hello,"
        }
    }

    var rotatingMicrocopy: String {
        let weekday = Calendar.current.component(.weekday, from: Date())
        switch weekday {
        case 1: return "A calm start to the day."
        case 2: return "Let's keep the day flowing."
        case 3: return "Your home rhythm is looking good today."
        case 4: return "Everything's in one place, so the day feels easier."
        case 5: return "Keep the day moving."
        case 6: return "A gentle finish to the week."
        case 7: return "Your home is in flow."
        default: return "Your home is in flow."
        }
    }

    var taskCount: Int {
        guard let myself = currentMember, let myUid = myself.id else { return 0 }
        let due = chores.dueToday(for: myself)
        return due.filter { chore in
            guard let id = chore.id else { return false }
            return !chores.isCompletedToday(id, by: myUid)
        }.count
    }

    var openItemsCount: Int {
        guard let uid = auth.currentUser?.id else { return 0 }
        let isParent = currentMember?.role == .parent
        let yoursOpen = todos.yoursItems.filter { $0.status == .pending }.count
        let assignedOpen = todos.assigned(for: uid, isParent: isParent)
            .filter { $0.status == .pending }
            .count
        return yoursOpen + assignedOpen
    }

    var pendingApprovalsCount: Int {
        guard currentMember?.role == .parent else { return 0 }
        return todos.sharedItems.filter { $0.status == .submitted }.count
    }

    var myMonthlyPoints: Int {
        guard let uid = auth.currentUser?.id else { return 0 }
        return recognition.points(forMember: uid, in: recognition.currentMonthInterval())
    }

    var todaysEvents: [Event] {
        let cal = Calendar.current
        let today = Date()
        return events.events
            .filter { cal.isDate($0.start, inSameDayAs: today) }
            .sorted { $0.start < $1.start }
    }

    var recentActivity: [ActivityEvent] {
        Array(activity.events.prefix(3))
    }

    func refresh() async {
        await recognition.evaluateOwnStreakOnAppOpen()
    }
}
