import Foundation
import FirebaseFirestore

enum EventType: String, Codable, CaseIterable, Hashable {
    case family
    case personal
    case work
    case school
    case other
}

enum EventSource: String, Codable, CaseIterable, Hashable {
    case manual
    case googleCalendar
    case appleCalendar
}

struct Event: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var title: String
    var description: String?
    var start: Date
    var end: Date
    var isAllDay: Bool = false
    var assignedTo: [String] = []
    var type: EventType = .family
    var recurrence: String?
    var source: EventSource = .manual
    var externalId: String?
    var createdBy: String
    @ServerTimestamp var createdAt: Date?
}

extension Event {
    static let mock: Event = {
        let start = Date()
        return Event(
            id: "mock",
            title: "Family dinner",
            description: "Pizza night.",
            start: start,
            end: start.addingTimeInterval(3600),
            isAllDay: false,
            assignedTo: [],
            type: .family,
            recurrence: nil,
            source: .manual,
            externalId: nil,
            createdBy: "preview-parent"
        )
    }()

    static let mockArray: [Event] = {
        let now = Date()
        let calendar = Calendar.current
        return [
            mock,
            Event(
                id: "mock-soccer",
                title: "Soccer practice",
                description: nil,
                start: calendar.date(byAdding: .hour, value: 4, to: now) ?? now,
                end: calendar.date(byAdding: .hour, value: 5, to: now) ?? now,
                isAllDay: false,
                assignedTo: ["preview-child"],
                type: .school,
                recurrence: "FREQ=WEEKLY;BYDAY=TU,TH",
                source: .manual,
                externalId: nil,
                createdBy: "preview-parent"
            ),
            Event(
                id: "mock-allday",
                title: "School holiday",
                description: nil,
                start: calendar.startOfDay(for: now).addingTimeInterval(86_400),
                end: calendar.startOfDay(for: now).addingTimeInterval(86_400 * 2),
                isAllDay: true,
                assignedTo: [],
                type: .school,
                recurrence: nil,
                source: .manual,
                externalId: nil,
                createdBy: "preview-parent"
            )
        ]
    }()
}
