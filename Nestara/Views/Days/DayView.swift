import SwiftUI

struct DayView: View {
    @Bindable var viewModel: CalendarViewModel
    let events: [Event]
    let chores: [Chore]
    let members: [Member]
    let onEventTap: (Event) -> Void
    let onChoreTap: (Chore) -> Void

    private var dayItems: [CalendarItem] {
        viewModel.combinedItems(events: events, chores: chores, on: viewModel.selectedDate)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if dayItems.isEmpty {
                    emptyState
                } else {
                    ForEach(dayItems) { item in
                        Button { handleTap(item) } label: {
                            row(for: item)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Text("Your day is clear.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("A quiet day. Add something with the plus button.")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private func row(for item: CalendarItem) -> some View {
        HStack(alignment: .top, spacing: 12) {
            timeColumn(item)
            Rectangle()
                .fill(barColor(item))
                .frame(width: 3)
                .frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(item.title)
                        .font(.dmSans(13.5, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                    sourceIcon(item)
                }
                Text(subline(item))
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slate)
            }
            Spacer(minLength: 0)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 14)
        .frame(minHeight: 56)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
    }

    @ViewBuilder
    private func sourceIcon(_ item: CalendarItem) -> some View {
        switch item.kind {
        case .chore:
            Image(systemName: "checkmark.circle")
                .font(.system(size: 11))
                .foregroundStyle(Color.brandGold)
        case .event:
            if item.isExternalSource {
                Image(systemName: "calendar.badge.clock")
                    .font(.system(size: 11))
                    .foregroundStyle(Color.slate)
            }
        }
    }

    private func timeColumn(_ item: CalendarItem) -> some View {
        if item.isAllDay {
            return AnyView(
                Text("all day")
                    .font(.fraunces(11, weight: .medium).italic())
                    .foregroundStyle(Color.slate)
                    .frame(width: 56, alignment: .leading)
            )
        }
        let parts = timeParts(for: item.start)
        return AnyView(
            HStack(alignment: .top, spacing: 1) {
                Text(parts.body)
                    .font(.fraunces(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                Text(parts.suffix)
                    .font(.fraunces(10, weight: .medium))
                    .foregroundStyle(Color.slate)
                    .baselineOffset(4)
            }
            .frame(width: 56, alignment: .leading)
        )
    }

    private func timeParts(for date: Date) -> (body: String, suffix: String) {
        let cal = viewModel.calendar
        let hour = cal.component(.hour, from: date)
        let minute = cal.component(.minute, from: date)
        let hour12 = (hour % 12 == 0) ? 12 : hour % 12
        let minStr = String(format: "%02d", minute)
        let suffix = hour < 12 ? "a" : "p"
        return ("\(hour12):\(minStr)", suffix)
    }

    private func barColor(_ item: CalendarItem) -> Color {
        if item.assignedTo.isEmpty { return Color.brandNavy }
        if let assigneeId = item.assignedTo.first,
           let member = members.first(where: { $0.id == assigneeId }) {
            return Color.member(member.color)
        }
        return Color.brandNavy
    }

    private func subline(_ item: CalendarItem) -> String {
        let prefix = (item.kind == .chore) ? "Task · " : ""
        if item.assignedTo.isEmpty { return "\(prefix)Whole circle" }
        let names = item.assignedTo.compactMap { id in
            members.first(where: { $0.id == id })?.displayName
        }
        return "\(prefix)\(names.joined(separator: ", "))"
    }

    private func handleTap(_ item: CalendarItem) {
        switch item.kind {
        case .event:
            if let id = item.sourceEventId,
               let event = events.first(where: { $0.id == id }) {
                onEventTap(event)
            }
        case .chore:
            if let id = item.sourceChoreId,
               let chore = chores.first(where: { $0.id == id }) {
                onChoreTap(chore)
            }
        }
    }
}
