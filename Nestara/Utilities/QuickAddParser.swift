import Foundation

/// Reads a single line of quick-add text and, when it finds a date, separates the
/// date phrase from what the thing is actually called. Parsing is deliberately
/// forgiving: anything it gets wrong is corrected in the editor that opens next.
enum QuickAddParser {
    struct Result: Equatable {
        /// The input with the detected date phrase removed.
        var title: String
        /// The detected start, or nil when the text carries no date.
        var date: Date?
        /// False when only a day was named, so the time is our default rather than theirs.
        var timeIsSignificant: Bool

        var hasDate: Bool { date != nil }
    }

    /// Time given to a day named without one ("dentist on Friday").
    static let defaultHour = 9

    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)

    /// Words left dangling once the date phrase is lifted out ("dentist on" → "dentist").
    private static let trailingFillers: Set<String> = ["on", "at", "by", "for", "from", "this", "next"]

    static func parse(_ text: String, calendar: Calendar = .current) -> Result {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return Result(title: "", date: nil, timeIsSignificant: false)
        }

        let range = NSRange(trimmed.startIndex..<trimmed.endIndex, in: trimmed)
        let match = detector?
            .matches(in: trimmed, options: [], range: range)
            .first { $0.date != nil }

        guard let match, let matchedDate = match.date, let matchRange = Range(match.range, in: trimmed) else {
            return Result(title: trimmed, date: nil, timeIsSignificant: false)
        }

        let timeIsSignificant = mentionsTime(String(trimmed[matchRange]))
        let start = timeIsSignificant
            ? matchedDate
            : (calendar.date(bySettingHour: defaultHour, minute: 0, second: 0, of: matchedDate) ?? matchedDate)

        var remainder = trimmed
        remainder.removeSubrange(matchRange)
        let title = tidy(remainder)

        // A bare date ("tomorrow 8am") leaves nothing to call the event, so keep the
        // original text and let the editor sort it out.
        return Result(
            title: title.isEmpty ? trimmed : title,
            date: start,
            timeIsSignificant: timeIsSignificant
        )
    }

    /// True when the matched phrase names a clock time rather than only a day.
    private static func mentionsTime(_ phrase: String) -> Bool {
        let lower = phrase.lowercased()
        if lower.contains(":") || lower.contains("noon") || lower.contains("midnight") { return true }
        return lower.range(of: #"\d\s*(a\.?m\.?|p\.?m\.?)"#, options: .regularExpression) != nil
    }

    /// Collapses the gap the date phrase left behind and drops any stranded filler word.
    private static func tidy(_ raw: String) -> String {
        let collapsed = raw
            .split(whereSeparator: { $0 == " " || $0 == "\t" || $0 == "\n" })
            .joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,;-–—@"))

        var words = collapsed.split(separator: " ").map(String.init)
        while let last = words.last, trailingFillers.contains(last.lowercased()) {
            words.removeLast()
        }
        while let first = words.first, trailingFillers.contains(first.lowercased()) {
            words.removeFirst()
        }
        return words.joined(separator: " ")
            .trimmingCharacters(in: CharacterSet(charactersIn: " ,;-–—@"))
    }

    /// "Thursday, Sep 3 at 4:00 PM" — the line shown under the field before confirming.
    static func displayLabel(for date: Date, calendar: Calendar = .current) -> String {
        let dayFormatter = DateFormatter()
        dayFormatter.calendar = calendar
        dayFormatter.timeZone = calendar.timeZone
        dayFormatter.dateFormat = "EEEE, MMM d"

        let timeFormatter = DateFormatter()
        timeFormatter.calendar = calendar
        timeFormatter.timeZone = calendar.timeZone
        timeFormatter.dateFormat = "h:mm a"

        return "\(dayFormatter.string(from: date)) at \(timeFormatter.string(from: date))"
    }
}
