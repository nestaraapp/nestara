import SwiftUI

struct WeekView: View {
    @Bindable var viewModel: CalendarViewModel
    let events: [Event]
    let chores: [Chore]
    let members: [Member]
    let onEventTap: (Event) -> Void
    let onChoreTap: (Chore) -> Void

    private let hourHeight: CGFloat = 60
    private let timeAxisWidth: CGFloat = 48
    private let weekdaySymbols = ["S", "M", "T", "W", "T", "F", "S"]

    private var weekDates: [Date] {
        let cal = viewModel.calendar
        guard let start = cal.dateInterval(of: .weekOfYear, for: viewModel.selectedDate)?.start
        else { return [] }
        return (0..<7).compactMap { cal.date(byAdding: .day, value: $0, to: start) }
    }

    var body: some View {
        VStack(spacing: 0) {
            dayHeader
            ScrollView {
                ZStack(alignment: .topLeading) {
                    timeGrid
                    eventLayer
                }
                .frame(height: hourHeight * 24)
            }
        }
    }

    private var dayHeader: some View {
        HStack(spacing: 0) {
            Spacer().frame(width: timeAxisWidth)
            ForEach(weekDates, id: \.self) { date in
                dayHeaderCell(date)
            }
        }
        .padding(.bottom, 8)
    }

    private func dayHeaderCell(_ date: Date) -> some View {
        let cal = viewModel.calendar
        let isToday = cal.isDateInToday(date)
        let weekdayIdx = cal.component(.weekday, from: date) - 1
        return VStack(spacing: 4) {
            Text(weekdaySymbols[weekdayIdx])
                .font(.dmSans(10, weight: .medium))
                .tracking(1.2)
                .foregroundStyle(Color.slateSoft)
            Text("\(cal.component(.day, from: date))")
                .font(.dmSans(13, weight: .medium))
                .foregroundStyle(Color.brandNavy)
                .frame(width: 26, height: 26)
                .background(Circle().fill(isToday ? Color.goldPale : Color.clear))
        }
        .frame(maxWidth: .infinity)
    }

    private var timeGrid: some View {
        VStack(spacing: 0) {
            ForEach(0..<24, id: \.self) { hour in
                hourRow(hour)
            }
        }
    }

    private func hourRow(_ hour: Int) -> some View {
        HStack(spacing: 0) {
            Text(hourLabel(hour))
                .font(.dmSans(10, weight: .medium))
                .foregroundStyle(Color.slateSoft)
                .frame(width: timeAxisWidth, alignment: .trailing)
                .padding(.trailing, 6)
                .offset(y: -6)
            Rectangle()
                .fill(Color.lineSoft)
                .frame(height: 1)
        }
        .frame(height: hourHeight, alignment: .top)
    }

    private func hourLabel(_ hour: Int) -> String {
        if hour == 0 { return "" }
        let hour12 = (hour % 12 == 0) ? 12 : hour % 12
        let suffix = hour < 12 ? "a" : "p"
        return "\(hour12)\(suffix)"
    }

    private var eventLayer: some View {
        GeometryReader { geo in
            let columnWidth = max(0, (geo.size.width - timeAxisWidth) / 7)
            ZStack(alignment: .topLeading) {
                ForEach(visibleItems()) { item in
                    itemBlock(item, columnWidth: columnWidth)
                }
            }
        }
    }

    private func visibleItems() -> [CalendarItem] {
        let cal = viewModel.calendar
        guard let interval = cal.dateInterval(of: .weekOfYear, for: viewModel.selectedDate)
        else { return [] }
        return viewModel
            .combinedItems(events: events, chores: chores, in: interval)
            .filter { !$0.isAllDay }
    }

    private func itemBlock(_ item: CalendarItem, columnWidth: CGFloat) -> some View {
        let dayIndex = weekIndex(for: item.start)
        let startMinutes = minutesFromMidnight(item.start)
        let durationMinutes = max(28, Int(item.end.timeIntervalSince(item.start) / 60))
        let baseColor = blockColor(item)
        let isFamily = item.assignedTo.isEmpty
        let blockWidth = max(0, columnWidth - 4)
        let blockHeight = CGFloat(durationMinutes)

        return blockBody(item: item, baseColor: baseColor, isFamily: isFamily)
            .frame(width: blockWidth, height: blockHeight, alignment: .topLeading)
            .position(
                x: timeAxisWidth + (CGFloat(dayIndex) + 0.5) * columnWidth,
                y: CGFloat(startMinutes) + blockHeight / 2
            )
            .onTapGesture { handleTap(item) }
    }

    private func blockBody(item: CalendarItem, baseColor: Color, isFamily: Bool) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            HStack(spacing: 3) {
                if item.kind == .chore {
                    Image(systemName: "checkmark.circle")
                        .font(.system(size: 9))
                        .foregroundStyle(Color.brandCream)
                }
                Text(item.title)
                    .font(.dmSans(11, weight: .medium))
                    .foregroundStyle(Color.brandCream)
                    .lineLimit(2)
            }
            Text(timeLabel(item.start))
                .font(.dmSans(10))
                .foregroundStyle(Color.brandCream.opacity(0.78))
        }
        .padding(6)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: 6, style: .continuous).fill(baseColor)
        )
        .overlay(alignment: .top) {
            if isFamily {
                Rectangle()
                    .strokeBorder(
                        Color.brandCream.opacity(0.7),
                        style: StrokeStyle(lineWidth: 1, dash: [3, 2])
                    )
                    .frame(height: 1)
                    .padding(.horizontal, 2)
            }
        }
    }

    private func weekIndex(for date: Date) -> Int {
        let cal = viewModel.calendar
        guard let start = cal.dateInterval(of: .weekOfYear, for: viewModel.selectedDate)?.start,
              let days = cal.dateComponents([.day], from: start, to: date).day else { return 0 }
        return min(max(days, 0), 6)
    }

    private func minutesFromMidnight(_ date: Date) -> Int {
        let cal = viewModel.calendar
        let comps = cal.dateComponents([.hour, .minute], from: date)
        return (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
    }

    private func timeLabel(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mma"
        return formatter.string(from: date).lowercased()
    }

    private func blockColor(_ item: CalendarItem) -> Color {
        if item.assignedTo.isEmpty { return Color.brandNavy }
        if let assigneeId = item.assignedTo.first,
           let member = members.first(where: { $0.id == assigneeId }) {
            return Color.member(member.color)
        }
        return Color.brandNavy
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
