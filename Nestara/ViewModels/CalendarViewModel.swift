import Foundation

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

    // MARK: - Range slices

    func eventsForDay(_ events: [Event], date: Date) -> [Event] {
        let cal = calendar
        return filtered(events).filter { cal.isDate($0.start, inSameDayAs: date) }
            .sorted { $0.start < $1.start }
    }
}
