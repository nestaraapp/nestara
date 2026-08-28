import SwiftUI
import WidgetKit

struct TodayWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: TodayEntry

    var body: some View {
        switch family {
        case .systemMedium: mediumBody
        default: smallBody
        }
    }

    // MARK: - Small

    private var smallBody: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel
            if let next = entry.snapshot.nextItem(now: entry.date) {
                Text(next.title)
                    .font(.fraunces(17, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                    .lineLimit(2)
                    .minimumScaleFactor(0.85)
                if let time = timeLabel(for: next) {
                    Text(time)
                        .font(.dmSans(11))
                        .foregroundStyle(Color.slate)
                }
                Spacer(minLength: 0)
                countsLine
            } else {
                emptyLine
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    // MARK: - Medium

    private var mediumBody: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                sectionLabel
                Spacer(minLength: 0)
                countsLine
            }
            if rows.isEmpty {
                emptyLine
                Spacer(minLength: 0)
            } else {
                VStack(spacing: 6) {
                    ForEach(rows) { item in
                        row(item)
                    }
                }
                Spacer(minLength: 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var rows: [WidgetSnapshot.Item] {
        Array(entry.snapshot.items.prefix(4))
    }

    private func row(_ item: WidgetSnapshot.Item) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(Color.member(item.colorToken))
                .frame(width: 5, height: 5)
            Text(item.title)
                .font(.dmSans(13))
                .foregroundStyle(item.completed ? Color.slateSoft : Color.brandNavy)
                .strikethrough(item.completed, color: Color.slateSoft)
                .lineLimit(1)
            Spacer(minLength: 4)
            if item.completed {
                Image(systemName: "checkmark")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(Color.brandSage)
            } else if let time = timeLabel(for: item) {
                Text(time)
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slate)
            }
        }
    }

    // MARK: - Shared pieces

    private var sectionLabel: some View {
        Text("TODAY")
            .font(.dmSans(10, weight: .medium))
            .tracking(2)
            .foregroundStyle(Color.brandGold)
    }

    private var emptyLine: some View {
        Text("Nothing waiting. A calm start to the day.")
            .font(.fraunces(15, weight: .light))
            .foregroundStyle(Color.brandNavy)
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var countsLine: some View {
        Text(countsText)
            .font(.dmSans(11))
            .foregroundStyle(Color.slate)
            .lineLimit(1)
    }

    private var countsText: String {
        let tasks = entry.snapshot.openTaskCount
        let items = entry.snapshot.openListItemCount
        let taskPart = "\(tasks) \(tasks == 1 ? "task" : "tasks")"
        let itemPart = "\(items) \(items == 1 ? "item" : "items")"
        return "\(taskPart) · \(itemPart)"
    }

    private func timeLabel(for item: WidgetSnapshot.Item) -> String? {
        guard let time = item.time else { return "All day" }
        return Self.timeFormatter.string(from: time)
    }

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter
    }()
}

#Preview(as: .systemSmall) {
    TodayWidget()
} timeline: {
    TodayEntry(date: Date(), snapshot: .preview)
    TodayEntry(date: Date(), snapshot: .empty)
}

#Preview(as: .systemMedium) {
    TodayWidget()
} timeline: {
    TodayEntry(date: Date(), snapshot: .preview)
    TodayEntry(date: Date(), snapshot: .empty)
}
