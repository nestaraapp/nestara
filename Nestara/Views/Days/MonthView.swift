import SwiftUI

struct MonthView: View {
    @Bindable var viewModel: CalendarViewModel
    let events: [Event]
    let chores: [Chore]
    let members: [Member]

    private let weekdaySymbols = ["S", "M", "T", "W", "T", "F", "S"]

    var body: some View {
        VStack(spacing: 6) {
            weekdayHeader
            gridBody
        }
        .padding(.horizontal, 16)
    }

    private var weekdayHeader: some View {
        HStack(spacing: 2) {
            ForEach(0..<7, id: \.self) { idx in
                Text(weekdaySymbols[idx])
                    .font(.dmSans(10, weight: .medium))
                    .tracking(1.2)
                    .foregroundStyle(Color.slateSoft)
                    .frame(maxWidth: .infinity)
            }
        }
        .padding(.bottom, 4)
    }

    private var gridBody: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 2), count: 7)
        return LazyVGrid(columns: columns, spacing: 2) {
            ForEach(monthCells, id: \.self) { date in
                dayCell(date: date)
            }
        }
    }

    private func dayCell(date: Date) -> some View {
        let cal = viewModel.calendar
        let inMonth = cal.isDate(date, equalTo: viewModel.selectedDate, toGranularity: .month)
        let isToday = cal.isDateInToday(date)
        let dotItems = Array(
            viewModel.combinedItems(events: events, chores: chores, on: date).prefix(3)
        )

        return Button {
            viewModel.selectedDate = date
            viewModel.viewMode = .day
        } label: {
            VStack(spacing: 4) {
                Text("\(cal.component(.day, from: date))")
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(inMonth ? Color.brandNavy : Color.slateSoft)
                    .padding(.top, 6)
                dotRow(dotItems)
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .aspectRatio(1, contentMode: .fit)
            .background(
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(isToday ? Color.goldPale : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    private func dotRow(_ dotItems: [CalendarItem]) -> some View {
        HStack(spacing: 3) {
            ForEach(dotItems) { item in
                Circle()
                    .fill(itemDotColor(item))
                    .frame(width: 5, height: 5)
            }
        }
        .frame(height: 6)
    }

    private var monthCells: [Date] {
        let cal = viewModel.calendar
        guard let monthInterval = cal.dateInterval(of: .month, for: viewModel.selectedDate),
              let firstWeekStart = cal.dateInterval(of: .weekOfYear, for: monthInterval.start)?.start
        else { return [] }
        return (0..<42).compactMap { cal.date(byAdding: .day, value: $0, to: firstWeekStart) }
    }

    private func itemDotColor(_ item: CalendarItem) -> Color {
        if item.assignedTo.isEmpty { return Color.brandNavy }
        if let assigneeId = item.assignedTo.first,
           let member = members.first(where: { $0.id == assigneeId }) {
            return Color.member(member.color)
        }
        return Color.brandNavy
    }
}
