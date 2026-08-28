import Foundation

/// Identifiers shared by the app and the widget extension. The widget never talks to
/// Firebase — the app writes a snapshot here and the widget reads it back.
enum WidgetSharedStore {
    static let appGroupId = "group.com.sonicgoo.nestara"
    static let snapshotKey = "todaySnapshot"
    static let widgetKind = "NestaraTodayWidget"
    static let homeDeepLink = URL(string: "nestara://home")

    static var defaults: UserDefaults? {
        UserDefaults(suiteName: appGroupId)
    }

    static var encoder: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        return encoder
    }

    static var decoder: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

/// A lightweight picture of today, written by the app whenever today's data changes.
struct WidgetSnapshot: Codable, Hashable {
    enum ItemKind: String, Codable, Hashable {
        case task
        case event
    }

    struct Item: Codable, Hashable, Identifiable {
        var id: String
        var kind: ItemKind
        var title: String
        /// Due time for a task, start time for a timed event; nil for all-day events.
        var time: Date?
        var completed: Bool
        /// Member palette token, or "navy" for whole-family events.
        var colorToken: String
    }

    var generatedAt: Date
    /// Today's tasks and events in time order, all-day items first.
    var items: [Item]
    var openTaskCount: Int
    var openListItemCount: Int

    static let empty = WidgetSnapshot(
        generatedAt: .distantPast,
        items: [],
        openTaskCount: 0,
        openListItemCount: 0
    )

    var openItems: [Item] { items.filter { !$0.completed } }

    /// The next thing worth surfacing: the soonest item still ahead, else the first one open.
    func nextItem(now: Date = Date()) -> Item? {
        let open = openItems
        let upcoming = open.filter { item in
            guard let time = item.time else { return true }
            return time >= now
        }
        return upcoming.first ?? open.first
    }
}

extension WidgetSnapshot {
    static let preview = WidgetSnapshot(
        generatedAt: Date(),
        items: [
            Item(
                id: "task-1",
                kind: .task,
                title: "Empty the dishwasher",
                time: Calendar.current.date(bySettingHour: 9, minute: 0, second: 0, of: Date()),
                completed: true,
                colorToken: "plum"
            ),
            Item(
                id: "event-1",
                kind: .event,
                title: "Soccer practice",
                time: Calendar.current.date(bySettingHour: 16, minute: 0, second: 0, of: Date()),
                completed: false,
                colorToken: "teal"
            ),
            Item(
                id: "task-2",
                kind: .task,
                title: "Clean bathroom upstairs",
                time: Calendar.current.date(bySettingHour: 20, minute: 0, second: 0, of: Date()),
                completed: false,
                colorToken: "plum"
            )
        ],
        openTaskCount: 1,
        openListItemCount: 3
    )
}
