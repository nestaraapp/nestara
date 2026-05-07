import Foundation

enum CalendarItemKind: Hashable {
    case event
    case chore
}

struct CalendarItem: Identifiable, Hashable {
    let id: String
    let kind: CalendarItemKind
    let title: String
    let start: Date
    let end: Date
    let isAllDay: Bool
    let assignedTo: [String]
    let isExternalSource: Bool
    let sourceEventId: String?
    let sourceChoreId: String?
}

@Observable
final class CalendarViewModel {
    enum ViewMode: String, CaseIterable, Hashable {
        case month, week, day

        var label: String {
            switch self {
            case .month: return "Month"
            case .week: return "Week"
            case .day: return "Day"
            }
        }
    }

    var selectedDate: Date = Date()
    var viewMode: ViewMode = .month
    var hiddenMembers: Set<String> = []

    var calendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = .current
        return cal
    }

    // MARK: - Header labels

    var monthLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM"
        return formatter.string(from: selectedDate)
    }

    var yearLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy"
        return formatter.string(from: selectedDate)
    }

    // MARK: - Navigation

    func goPrev() {
        switch viewMode {
        case .month: shift(.month, by: -1)
        case .week: shift(.weekOfYear, by: -1)
        case .day: shift(.day, by: -1)
        }
    }

    func goNext() {
        switch viewMode {
        case .month: shift(.month, by: 1)
        case .week: shift(.weekOfYear, by: 1)
        case .day: shift(.day, by: 1)
        }
    }

    private func shift(_ component: Calendar.Component, by amount: Int) {
        if let next = calendar.date(byAdding: component, value: amount, to: selectedDate) {
            selectedDate = next
        }
    }

    // MARK: - Member filter

    func toggleMember(_ id: String) {
        if hiddenMembers.contains(id) {
            hiddenMembers.remove(id)
        } else {
            hiddenMembers.insert(id)
        }
    }

    func resetMembers() { hiddenMembers.removeAll() }

    func isMemberActive(_ id: String) -> Bool {
        !hiddenMembers.contains(id)
    }

    var isFiltering: Bool { !hiddenMembers.isEmpty }

    // MARK: - Listening range

    var listeningRange: DateInterval {
        let cal = calendar
        guard let monthInterval = cal.dateInterval(of: .month, for: selectedDate) else {
            return DateInterval(start: selectedDate, duration: 30 * 86_400)
        }
        let start = cal.date(byAdding: .month, value: -1, to: monthInterval.start) ?? monthInterval.start
        let end = cal.date(byAdding: .month, value: 2, to: monthInterval.start) ?? monthInterval.end
        return DateInterval(start: start, end: end)
    }

    // MARK: - Filtering

    func filtered(_ events: [Event]) -> [Event] {
        guard !hiddenMembers.isEmpty else { return events }
        return events.filter { event in
            if event.assignedTo.isEmpty { return true }
            return event.assignedTo.contains { !hiddenMembers.contains($0) }
        }
    }

    private func passesMemberFilter(assignedTo: [String]) -> Bool {
        guard !hiddenMembers.isEmpty else { return true }
        if assignedTo.isEmpty { return true }
        return assignedTo.contains { !hiddenMembers.contains($0) }
    }

    // MARK: - Range slices

    func eventsForDay(_ events: [Event], date: Date) -> [Event] {
        let cal = calendar
        return filtered(events).filter { cal.isDate($0.start, inSameDayAs: date) }
            .sorted { $0.start < $1.start }
    }

    // MARK: - Combined items (events + chores)

    func combinedItems(events: [Event], chores: [Chore], on date: Date) -> [CalendarItem] {
        let cal = calendar
        guard let dayInterval = cal.dateInterval(of: .day, for: date) else { return [] }
        let eventItems = events
            .filter { cal.isDate($0.start, inSameDayAs: date) }
            .map { Self.itemFromEvent($0) }
        let choreItems = expandChores(chores, in: dayInterval, calendar: cal)
        return (eventItems + choreItems)
            .filter { passesMemberFilter(assignedTo: $0.assignedTo) }
            .sorted { Self.sortKey($0) < Self.sortKey($1) }
    }

    func combinedItems(events: [Event], chores: [Chore], in interval: DateInterval) -> [CalendarItem] {
        let cal = calendar
        let eventItems = events
            .filter { interval.contains($0.start) }
            .map { Self.itemFromEvent($0) }
        let choreItems = expandChores(chores, in: interval, calendar: cal)
        return (eventItems + choreItems)
            .filter { passesMemberFilter(assignedTo: $0.assignedTo) }
            .sorted { Self.sortKey($0) < Self.sortKey($1) }
    }

    private func expandChores(_ chores: [Chore],
                              in interval: DateInterval,
                              calendar cal: Calendar) -> [CalendarItem] {
        var items: [CalendarItem] = []
        for chore in chores {
            guard chore.active,
                  let choreId = chore.id,
                  let rule = RecurrenceRule.parse(chore.recurrence) else { continue }
            let anchor = chore.createdAt ?? interval.start
            let dayStarts = rule.expandedDates(from: cal.startOfDay(for: anchor), in: interval)
            for dayStart in dayStarts {
                guard let due = chore.dueDate(on: dayStart, calendar: cal) else { continue }
                guard interval.contains(due) else { continue }
                let end = cal.date(byAdding: .minute, value: 30, to: due) ?? due
                let dayKey = Self.dayKey(dayStart, calendar: cal)
                items.append(
                    CalendarItem(
                        id: "chore_\(choreId)_\(dayKey)",
                        kind: .chore,
                        title: chore.title,
                        start: due,
                        end: end,
                        isAllDay: false,
                        assignedTo: [chore.assignedTo],
                        isExternalSource: false,
                        sourceEventId: nil,
                        sourceChoreId: choreId
                    )
                )
            }
        }
        return items
    }

    private static func itemFromEvent(_ event: Event) -> CalendarItem {
        CalendarItem(
            id: "event_\(event.id ?? UUID().uuidString)",
            kind: .event,
            title: event.title,
            start: event.start,
            end: event.end,
            isAllDay: event.isAllDay,
            assignedTo: event.assignedTo,
            isExternalSource: event.source != .manual,
            sourceEventId: event.id,
            sourceChoreId: nil
        )
    }

    private static func sortKey(_ item: CalendarItem) -> Date {
        // All-day items sort to the top of the day; otherwise by start time.
        item.isAllDay ? Date.distantPast : item.start
    }

    private static func dayKey(_ date: Date, calendar: Calendar) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }
}
