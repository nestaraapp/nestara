import SwiftUI

struct DayView: View {
    @Bindable var viewModel: CalendarViewModel
    let events: [Event]
    let members: [Member]
    let onEventTap: (Event) -> Void

    private var dayEvents: [Event] {
        viewModel.eventsForDay(events, date: viewModel.selectedDate)
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                if dayEvents.isEmpty {
                    emptyState
                } else {
                    ForEach(Array(dayEvents.enumerated()), id: \.offset) { _, event in
                        Button { onEventTap(event) } label: {
                            row(for: event)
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
            Text("Nothing scheduled.")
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

    private func row(for event: Event) -> some View {
        HStack(alignment: .top, spacing: 12) {
            timeColumn(event)
            Rectangle()
                .fill(barColor(event))
                .frame(width: 3)
                .frame(maxHeight: .infinity)
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 6) {
                    Text(event.title)
                        .font(.dmSans(13.5, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                    if event.source != .manual {
                        Image(systemName: "calendar.badge.clock")
                            .font(.system(size: 11))
                            .foregroundStyle(Color.slate)
                    }
                }
                Text(subline(event))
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

    private func timeColumn(_ event: Event) -> some View {
        if event.isAllDay {
            return AnyView(
                Text("all day")
                    .font(.fraunces(11, weight: .medium).italic())
                    .foregroundStyle(Color.slate)
                    .frame(width: 56, alignment: .leading)
            )
        }
        let parts = timeParts(for: event.start)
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

    private func barColor(_ event: Event) -> Color {
        if event.assignedTo.isEmpty { return Color.brandNavy }
        if let assigneeId = event.assignedTo.first,
           let member = members.first(where: { $0.id == assigneeId }) {
            return Color.member(member.color)
        }
        return Color.brandNavy
    }

    private func subline(_ event: Event) -> String {
        if event.assignedTo.isEmpty { return "Whole circle" }
        let names = event.assignedTo.compactMap { id in
            members.first(where: { $0.id == id })?.displayName
        }
        return names.joined(separator: ", ")
    }
}
