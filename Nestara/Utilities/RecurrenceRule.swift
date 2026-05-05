import Foundation

struct RecurrenceRule: Equatable {
    enum Frequency: String, Equatable {
        case daily = "DAILY"
        case weekly = "WEEKLY"
        case monthly = "MONTHLY"
    }

    enum Weekday: String, CaseIterable, Comparable {
        case sunday = "SU"
        case monday = "MO"
        case tuesday = "TU"
        case wednesday = "WE"
        case thursday = "TH"
        case friday = "FR"
        case saturday = "SA"

        var calendarValue: Int {
            switch self {
            case .sunday: return 1
            case .monday: return 2
            case .tuesday: return 3
            case .wednesday: return 4
            case .thursday: return 5
            case .friday: return 6
            case .saturday: return 7
            }
        }

        static func < (lhs: Weekday, rhs: Weekday) -> Bool {
            lhs.calendarValue < rhs.calendarValue
        }
    }

    var frequency: Frequency
    var interval: Int = 1
    var byDay: [Weekday] = []
    var until: Date?
    var count: Int?

    static func parse(_ rrule: String) -> RecurrenceRule? {
        var frequency: Frequency?
        var interval: Int = 1
        var byDay: [Weekday] = []
        var until: Date?
        var count: Int?

        for pair in rrule.split(separator: ";") {
            let parts = pair.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let key = parts[0].uppercased()
            let value = String(parts[1]).uppercased()

            switch key {
            case "FREQ":
                frequency = Frequency(rawValue: value)
            case "INTERVAL":
                interval = max(1, Int(value) ?? 1)
            case "BYDAY":
                byDay = value.split(separator: ",")
                    .compactMap { Weekday(rawValue: String($0)) }
            case "UNTIL":
                until = Self.parseUntil(value)
            case "COUNT":
                if let parsed = Int(value), parsed > 0 { count = parsed }
            default:
                continue
            }
        }

        guard let frequency else { return nil }
        return RecurrenceRule(
            frequency: frequency,
            interval: interval,
            byDay: byDay,
            until: until,
            count: count
        )
    }

    func expandedDates(from start: Date, in range: DateInterval) -> [Date] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let occurrences = generate(from: start, calendar: calendar, range: range)
        return occurrences
            .filter { range.contains($0) }
            .sorted()
    }

    private func generate(from start: Date, calendar: Calendar, range: DateInterval) -> [Date] {
        let endLimit = until ?? range.end
        let safetyCap = 1_000

        switch frequency {
        case .daily:
            return walkLinear(start: start,
                              calendar: calendar,
                              endLimit: endLimit,
                              cap: safetyCap,
                              advance: { calendar.date(byAdding: .day, value: interval, to: $0) })

        case .monthly:
            return walkLinear(start: start,
                              calendar: calendar,
                              endLimit: endLimit,
                              cap: safetyCap,
                              advance: { calendar.date(byAdding: .month, value: interval, to: $0) })

        case .weekly:
            return walkWeekly(start: start,
                              calendar: calendar,
                              endLimit: endLimit,
                              cap: safetyCap)
        }
    }

    private func walkLinear(start: Date,
                            calendar: Calendar,
                            endLimit: Date,
                            cap: Int,
                            advance: (Date) -> Date?) -> [Date] {
        var occurrences: [Date] = []
        var current = start
        for _ in 0..<cap {
            if current > endLimit { break }
            if let count, occurrences.count >= count { break }
            occurrences.append(current)
            guard let next = advance(current) else { break }
            current = next
        }
        return occurrences
    }

    private func walkWeekly(start: Date,
                            calendar: Calendar,
                            endLimit: Date,
                            cap: Int) -> [Date] {
        var occurrences: [Date] = []
        let timeOfDay = calendar.dateComponents([.hour, .minute, .second], from: start)
        let weekdayValues: [Int] = byDay.isEmpty
            ? [calendar.component(.weekday, from: start)]
            : byDay.sorted().map(\.calendarValue)

        guard let initialWeekStart = calendar.dateInterval(of: .weekOfYear, for: start)?.start else {
            return []
        }
        var weekCursor = initialWeekStart

        outer: for _ in 0..<cap {
            for weekdayValue in weekdayValues {
                var components = calendar.dateComponents(
                    [.weekOfYear, .yearForWeekOfYear],
                    from: weekCursor
                )
                components.weekday = weekdayValue
                components.hour = timeOfDay.hour
                components.minute = timeOfDay.minute
                components.second = timeOfDay.second

                guard let candidate = calendar.date(from: components) else { continue }
                if candidate < start { continue }
                if candidate > endLimit { break outer }
                occurrences.append(candidate)
                if let count, occurrences.count >= count { break outer }
            }
            guard let nextWeek = calendar.date(byAdding: .weekOfYear,
                                                value: interval,
                                                to: weekCursor) else { break }
            weekCursor = nextWeek
            if weekCursor > endLimit { break }
        }
        return occurrences
    }

    private static func parseUntil(_ value: String) -> Date? {
        let formats = [
            "yyyyMMdd'T'HHmmss'Z'",
            "yyyyMMdd'T'HHmmss",
            "yyyyMMdd"
        ]
        let formatter = DateFormatter()
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.calendar = Calendar(identifier: .gregorian)
        formatter.locale = Locale(identifier: "en_US_POSIX")
        for format in formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: value) { return date }
        }
        return nil
    }
}
