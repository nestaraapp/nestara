import Foundation
import FirebaseFirestore

struct Chore: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var title: String
    var description: String?
    var assignedTo: String
    var recurrence: String
    var dueTime: String
    var points: Int
    var photoRequired: Bool = false
    var active: Bool = true
    var templateId: String?
    var createdBy: String
    @ServerTimestamp var createdAt: Date?
}

extension Chore {
    func isDueToday(now: Date = Date(), calendar: Calendar = .current) -> Bool {
        guard active else { return false }
        guard let rule = RecurrenceRule.parse(recurrence) else { return false }
        let dayInterval = calendar.dateInterval(of: .day, for: now)
            ?? DateInterval(start: now, duration: 86_400)
        let anchor = createdAt ?? dayInterval.start
        let dates = rule.expandedDates(from: anchor, in: dayInterval)
        return !dates.isEmpty
    }

    func dueDate(on day: Date = Date(), calendar: Calendar = .current) -> Date? {
        let parts = dueTime.split(separator: ":")
        guard parts.count == 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else { return nil }
        let dayStart = calendar.startOfDay(for: day)
        return calendar.date(bySettingHour: hour, minute: minute, second: 0, of: dayStart)
    }

    func isOnTime(completedAt: Date, calendar: Calendar = .current) -> Bool {
        guard let due = dueDate(on: completedAt, calendar: calendar) else { return true }
        return completedAt <= due
    }

    func pointsAwarded(completedAt: Date, calendar: Calendar = .current) -> Int {
        isOnTime(completedAt: completedAt, calendar: calendar) ? points : (points / 2)
    }

    func toTemplate(createdBy uid: String) -> ChoreTemplate {
        ChoreTemplate(
            id: nil,
            title: title,
            description: description,
            defaultPoints: points,
            defaultDueTime: dueTime,
            defaultPhotoRequired: photoRequired,
            defaultRecurrence: recurrence,
            createdBy: uid,
            createdAt: nil,
            useCount: 0
        )
    }
}
