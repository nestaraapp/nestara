import Foundation

extension Date {
    var timeAgo: String {
        let cal = Calendar.current
        let now = Date()
        let seconds = now.timeIntervalSince(self)
        if seconds < 60 { return "just now" }
        if seconds < 3_600 { return "\(Int(seconds / 60))m" }
        if cal.isDateInToday(self) { return "\(Int(seconds / 3_600))h" }
        if cal.isDateInYesterday(self) { return "yesterday" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: self)
    }
}
