import SwiftUI

struct DaysView: View {
    @State private var viewModel = CalendarViewModel()
    @State private var family = FamilyService.shared
    @State private var auth = AuthService.shared
    @State private var eventService = EventService.shared
    @State private var choreService = ChoreService.shared
    @State private var router = TabRouter.shared

    @State private var presentingNew = false
    @State private var detailEvent: Event?
    @State private var editEvent: Event?

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottomTrailing) {
                Color.brandCream.ignoresSafeArea()

                VStack(spacing: 14) {
                    header
                    segmentedControl
                    MemberFilterBar(members: family.members, viewModel: viewModel)
                    activeView
                    Spacer(minLength: 0)
                }
                .padding(.top, 8)

                addButton
                    .padding(.trailing, 22)
                    .padding(.bottom, 22)
            }
            .navigationBarHidden(true)
        }
        .task(id: family.currentFamily?.id) { startListening() }
        .onChange(of: viewModel.selectedDate) { _, _ in startListening() }
        .sheet(isPresented: $presentingNew) {
            EventEditView(mode: .create(start: defaultCreateStart()))
        }
        .sheet(item: $detailEvent) { event in
            EventDetailView(
                event: event,
                members: family.members,
                onEdit: {
                    let source = storedEvent(for: event) ?? event
                    detailEvent = nil
                    editEvent = source
                },
                onDelete: { await deleteEvent(event) }
            )
        }
        .sheet(item: $editEvent) { event in
            EventEditView(mode: .edit(event))
        }
    }

    // MARK: - Header

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            chevronButton(systemImage: "chevron.left", action: { viewModel.goPrev() })
            Spacer()
            monthYearLabel
            Spacer()
            chevronButton(systemImage: "chevron.right", action: { viewModel.goNext() })
        }
        .padding(.horizontal, 24)
    }

    private var monthYearLabel: some View {
        HStack(spacing: 4) {
            Text(viewModel.monthLabel)
                .font(.fraunces(22))
                .foregroundStyle(Color.brandNavy)
            Text(viewModel.yearLabel)
                .font(.fraunces(22, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
    }

    private func chevronButton(systemImage: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.brandNavy)
                .frame(width: 32, height: 32)
                .background(
                    Circle().fill(Color.surfacePaper)
                )
                .overlay(Circle().stroke(Color.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Segmented control

    private var segmentedControl: some View {
        HStack(spacing: 4) {
            ForEach(CalendarViewModel.ViewMode.allCases, id: \.self) { mode in
                segmentChip(mode)
            }
        }
        .padding(4)
        .background(
            Capsule().fill(Color.surfaceCreamSoft)
        )
        .padding(.horizontal, 24)
    }

    private func segmentChip(_ mode: CalendarViewModel.ViewMode) -> some View {
        let active = viewModel.viewMode == mode
        return Button { viewModel.viewMode = mode } label: {
            Text(mode.label)
                .font(.dmSans(12, weight: .medium))
                .foregroundStyle(active ? Color.brandNavy : Color.slate)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(active ? Color.surfacePaper : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Active view

    @ViewBuilder
    private var activeView: some View {
        switch viewModel.viewMode {
        case .month:
            MonthView(
                viewModel: viewModel,
                events: eventService.events,
                chores: choreService.chores,
                members: family.members
            )
        case .week:
            WeekView(
                viewModel: viewModel,
                events: eventService.events,
                chores: choreService.chores,
                members: family.members,
                onEventTap: { event in detailEvent = event },
                onChoreTap: { _ in router.selection = .tasks }
            )
        case .day:
            DayView(
                viewModel: viewModel,
                events: eventService.events,
                chores: choreService.chores,
                members: family.members,
                onEventTap: { event in detailEvent = event },
                onChoreTap: { _ in router.selection = .tasks }
            )
        }
    }

    // MARK: - Floating add button

    private var addButton: some View {
        Button { presentingNew = true } label: {
            Image(systemName: "plus")
                .font(.fraunces(22, weight: .light))
                .foregroundStyle(Color.brandCream)
                .frame(width: 44, height: 44)
                .background(
                    Circle().fill(Color.brandNavy)
                )
                .shadow(color: Color.brandNavy.opacity(0.18), radius: 8, x: 0, y: 4)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Helpers

    private func startListening() {
        guard let familyId = family.currentFamily?.id else {
            eventService.stopListening()
            return
        }
        eventService.startListening(familyId: familyId, range: viewModel.listeningRange)
    }

    private func defaultCreateStart() -> Date {
        let cal = Calendar.current
        if cal.isDateInToday(viewModel.selectedDate) {
            let comps = cal.dateComponents([.year, .month, .day, .hour], from: Date())
            var next = comps
            next.hour = (comps.hour ?? 0) + 1
            next.minute = 0
            return cal.date(from: next) ?? Date()
        }
        var comps = cal.dateComponents([.year, .month, .day], from: viewModel.selectedDate)
        comps.hour = 9
        comps.minute = 0
        return cal.date(from: comps) ?? viewModel.selectedDate
    }

    private func storedEvent(for occurrence: Event) -> Event? {
        guard let id = occurrence.id else { return nil }
        return eventService.storedEvents.first { $0.id == id }
    }

    private func deleteEvent(_ event: Event) async {
        guard let id = event.id else { return }
        do {
            try await eventService.deleteEvent(id)
            detailEvent = nil
        } catch {
            // errorMessage on EventService surfaces via state
        }
    }
}

#Preview { DaysView() }
