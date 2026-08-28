import SwiftUI
import WidgetKit

struct TodayEntry: TimelineEntry {
    let date: Date
    let snapshot: WidgetSnapshot
}

struct TodayProvider: TimelineProvider {
    func placeholder(in context: Context) -> TodayEntry {
        TodayEntry(date: Date(), snapshot: .preview)
    }

    func getSnapshot(in context: Context, completion: @escaping (TodayEntry) -> Void) {
        let snapshot: WidgetSnapshot = context.isPreview ? .preview : loadSnapshot()
        completion(TodayEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<TodayEntry>) -> Void) {
        let snapshot = loadSnapshot()
        let now = Date()
        // The app pushes fresh snapshots as the day changes; these entries only let the
        // "next up" line move along on its own between writes.
        let steps: [Int] = Array(0...8)
        let entries = steps.compactMap { step -> TodayEntry? in
            guard let date = Calendar.current.date(byAdding: .minute, value: step * 30, to: now) else {
                return nil
            }
            return TodayEntry(date: date, snapshot: snapshot)
        }
        completion(Timeline(entries: entries, policy: .atEnd))
    }

    private func loadSnapshot() -> WidgetSnapshot {
        guard let data = WidgetSharedStore.defaults?.data(forKey: WidgetSharedStore.snapshotKey),
              let snapshot = try? WidgetSharedStore.decoder.decode(WidgetSnapshot.self, from: data)
        else { return .empty }
        return snapshot
    }
}

struct TodayWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: WidgetSharedStore.widgetKind, provider: TodayProvider()) { entry in
            TodayWidgetView(entry: entry)
                .containerBackground(Color.brandCream, for: .widget)
                .widgetURL(WidgetSharedStore.homeDeepLink)
        }
        .configurationDisplayName("Today")
        .description("Today's tasks and days, at a glance.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
