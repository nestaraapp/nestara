import SwiftUI

struct EventEditView: View {
    enum Mode: Equatable {
        case create(start: Date, title: String)
        case edit(Event)

        /// Most callers open an empty event; quick add pre-fills the title it parsed.
        static func create(start: Date) -> Mode { .create(start: start, title: "") }
    }

    enum RecurrenceMode: String, CaseIterable, Hashable {
        case none = "None"
        case daily = "Daily"
        case weekly = "Weekly"
        case custom = "Custom"
    }

    let mode: Mode

    @Environment(\.dismiss) private var dismiss
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var eventService = EventService.shared

    @State private var title: String = ""
    @State private var description: String = ""
    @State private var isAllDay: Bool = false
    @State private var start: Date = Date()
    @State private var end: Date = Date()
    @State private var type: EventType = .family
    @State private var assignedTo: Set<String> = []
    @State private var recurrenceMode: RecurrenceMode = .none
    @State private var weeklyDays: Set<RecurrenceRule.Weekday> = []
    @State private var customRRule: String = ""
    @State private var saving: Bool = false
    @State private var errorText: String?
    @State private var hydrated: Bool = false

    private var lockedSource: String? {
        guard case let .edit(event) = mode else { return nil }
        switch event.source {
        case .manual: return nil
        case .appleCalendar: return "Apple Calendar"
        case .googleCalendar: return "Google Calendar"
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.brandCream.ignoresSafeArea()
                if let lockedSource {
                    lockedView(source: lockedSource)
                } else {
                    formScroll
                }
            }
            .navigationTitle(navTitle)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                        .foregroundStyle(Color.slate)
                        .font(.dmSans(13))
                }
                if lockedSource == nil {
                    ToolbarItem(placement: .confirmationAction) {
                        Button(saving ? "Saving…" : "Save") {
                            Task { await save() }
                        }
                        .disabled(saving || trimmedTitle.isEmpty)
                        .foregroundStyle(Color.brandNavy)
                        .font(.dmSans(13, weight: .medium))
                    }
                }
            }
            .onAppear { hydrate() }
        }
    }

    private func lockedView(source: String) -> some View {
        VStack(spacing: 14) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Color.brandGold)
            Text("This event is from \(source).")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
                .multilineTextAlignment(.center)
            Text("Make changes there and Nestara will pick them up on the next sync.")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var formScroll: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 22) {
                titleField
                descriptionField
                Toggle("All day", isOn: $isAllDay)
                    .tint(Color.brandSage)
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                timeFields
                typePicker
                assigneeBlock
                recurrenceBlock
                if let errorText {
                    Text(errorText)
                        .font(.dmSans(12))
                        .foregroundStyle(Color.brandNavy)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
        }
    }

    private var navTitle: String {
        switch mode {
        case .create: return "New event"
        case .edit: return "Edit event"
        }
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Title / description

    private var titleField: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel("TITLE")
            TextField("", text: $title, prompt: Text("Add a title").foregroundColor(.slateSoft))
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.line).frame(height: 1)
                }
        }
    }

    private var descriptionField: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel("DETAILS")
            TextField("", text: $description,
                      prompt: Text("Optional notes").foregroundColor(.slateSoft),
                      axis: .vertical)
                .font(.dmSans(13))
                .foregroundStyle(Color.brandNavy)
                .lineLimit(3...6)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.line).frame(height: 1)
                }
        }
    }

    // MARK: - Time

    private var timeFields: some View {
        VStack(alignment: .leading, spacing: 14) {
            DatePicker("Starts", selection: $start, displayedComponents: dateComponents)
                .font(.dmSans(13))
                .foregroundStyle(Color.brandNavy)
                .tint(Color.brandNavy)
                .onChange(of: start) { _, newStart in
                    if end <= newStart { end = newStart.addingTimeInterval(3600) }
                }
            if !isAllDay {
                DatePicker("Ends", selection: $end, in: start..., displayedComponents: dateComponents)
                    .font(.dmSans(13))
                    .foregroundStyle(Color.brandNavy)
                    .tint(Color.brandNavy)
            }
        }
    }

    private var dateComponents: DatePickerComponents {
        isAllDay ? [.date] : [.date, .hourAndMinute]
    }

    // MARK: - Type

    private var typePicker: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("TYPE")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(EventType.allCases, id: \.self) { eventType in
                        typeChip(eventType)
                    }
                }
            }
        }
    }

    private func typeChip(_ eventType: EventType) -> some View {
        let active = type == eventType
        return Button { type = eventType } label: {
            Text(eventType.rawValue.capitalized)
                .font(.dmSans(12, weight: .medium))
                .foregroundStyle(active ? Color.brandCream : Color.brandNavy)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(active ? Color.brandNavy : Color.surfacePaper)
                )
                .overlay(Capsule().stroke(Color.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    // MARK: - Assignees

    private var assigneeBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("ASSIGNED")
            Text("Leave empty for the whole circle.")
                .font(.dmSans(12))
                .foregroundStyle(Color.slate)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(family.members) { member in
                        assigneeChip(member)
                    }
                }
            }
        }
    }

    private func assigneeChip(_ member: Member) -> some View {
        let id = member.id ?? ""
        let active = assignedTo.contains(id)
        return Button {
            if active { assignedTo.remove(id) } else { assignedTo.insert(id) }
        } label: {
            HStack(spacing: 6) {
                AvatarView(member: member, size: .small)
                Text(firstName(of: member))
                    .font(.dmSans(12, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
            }
            .padding(.leading, 4)
            .padding(.trailing, 12)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(active ? Color.member(member.color).opacity(0.2) : Color.clear)
            )
            .overlay(
                Capsule().stroke(active ? Color.member(member.color) : Color.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Recurrence

    private var recurrenceBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("REPEATS")
            HStack(spacing: 8) {
                ForEach(RecurrenceMode.allCases, id: \.self) { mode in
                    recurrenceChip(mode)
                }
            }
            if recurrenceMode == .weekly { weekdayPicker }
            if recurrenceMode == .custom { customRRuleField }
        }
    }

    private func recurrenceChip(_ mode: RecurrenceMode) -> some View {
        let active = recurrenceMode == mode
        return Button { recurrenceMode = mode } label: {
            Text(mode.rawValue)
                .font(.dmSans(12, weight: .medium))
                .foregroundStyle(active ? Color.brandCream : Color.brandNavy)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(active ? Color.brandNavy : Color.surfacePaper)
                )
                .overlay(Capsule().stroke(Color.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var weekdayPicker: some View {
        HStack(spacing: 6) {
            ForEach(RecurrenceRule.Weekday.allCases, id: \.self) { day in
                let active = weeklyDays.contains(day)
                Button {
                    if active { weeklyDays.remove(day) } else { weeklyDays.insert(day) }
                } label: {
                    Text(weekdayLetter(day))
                        .font(.dmSans(12, weight: .medium))
                        .foregroundStyle(active ? Color.brandCream : Color.brandNavy)
                        .frame(width: 32, height: 32)
                        .background(
                            Circle().fill(active ? Color.brandNavy : Color.surfacePaper)
                        )
                        .overlay(Circle().stroke(Color.line, lineWidth: 1))
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func weekdayLetter(_ day: RecurrenceRule.Weekday) -> String {
        switch day {
        case .sunday: return "S"
        case .monday: return "M"
        case .tuesday: return "T"
        case .wednesday: return "W"
        case .thursday: return "T"
        case .friday: return "F"
        case .saturday: return "S"
        }
    }

    private var customRRuleField: some View {
        TextField("", text: $customRRule,
                  prompt: Text("FREQ=DAILY;COUNT=10").foregroundColor(.slateSoft))
            .font(.dmSans(12))
            .foregroundStyle(Color.brandNavy)
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Color.line).frame(height: 1)
            }
            .autocorrectionDisabled()
            .textInputAutocapitalization(.characters)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(11, weight: .medium))
            .tracking(2)
            .foregroundStyle(Color.brandGold)
    }

    private func firstName(of member: Member) -> String {
        let trimmed = member.displayName.trimmingCharacters(in: .whitespaces)
        return trimmed.split(separator: " ").first.map(String.init) ?? trimmed
    }

    // MARK: - Hydration

    private func hydrate() {
        guard !hydrated else { return }
        hydrated = true
        switch mode {
        case .create(let initial, let initialTitle):
            start = initial
            end = initial.addingTimeInterval(3600)
            title = initialTitle
        case .edit(let event):
            title = event.title
            description = event.description ?? ""
            isAllDay = event.isAllDay
            start = event.start
            end = event.end
            type = event.type
            assignedTo = Set(event.assignedTo)
            hydrateRecurrence(from: event.recurrence)
        }
    }

    private func hydrateRecurrence(from rrule: String?) {
        guard let rrule, !rrule.isEmpty, let rule = RecurrenceRule.parse(rrule) else { return }
        let isSimple = rule.interval == 1 && rule.until == nil && rule.count == nil
        switch rule.frequency {
        case .daily where isSimple:
            recurrenceMode = .daily
        case .weekly where isSimple:
            recurrenceMode = .weekly
            weeklyDays = Set(rule.byDay)
        default:
            recurrenceMode = .custom
            customRRule = rrule
        }
    }

    // MARK: - Save

    private func save() async {
        guard let uid = auth.currentUser?.id else { return }
        saving = true
        errorText = nil
        let payload = buildEvent(creator: uid)
        guard let payload else {
            saving = false
            return
        }
        do {
            switch mode {
            case .create:
                try await eventService.createEvent(payload)
            case .edit:
                try await eventService.updateEvent(payload)
            }
            dismiss()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't save the event. Try again in a moment."
        }
        saving = false
    }

    private func buildEvent(creator: String) -> Event? {
        let cal = Calendar.current
        var finalStart = start
        var finalEnd = end
        if isAllDay {
            finalStart = cal.startOfDay(for: start)
            finalEnd = cal.date(byAdding: .day, value: 1, to: finalStart) ?? finalStart
        } else if finalEnd <= finalStart {
            finalEnd = finalStart.addingTimeInterval(3600)
        }
        let rrule = composedRRule()
        if recurrenceMode == .custom, let rrule, RecurrenceRule.parse(rrule) == nil {
            errorText = "That recurrence rule didn't parse. Try FREQ=DAILY or FREQ=WEEKLY;BYDAY=MO."
            return nil
        }
        let existingId: String?
        let existingCreatedBy: String
        switch mode {
        case .create:
            existingId = nil
            existingCreatedBy = creator
        case .edit(let event):
            existingId = event.id
            existingCreatedBy = event.createdBy
        }
        return Event(
            id: existingId,
            title: trimmedTitle,
            description: description.isEmpty ? nil : description,
            start: finalStart,
            end: finalEnd,
            isAllDay: isAllDay,
            assignedTo: Array(assignedTo),
            type: type,
            recurrence: rrule,
            source: .manual,
            externalId: nil,
            createdBy: existingCreatedBy
        )
    }

    private func composedRRule() -> String? {
        switch recurrenceMode {
        case .none: return nil
        case .daily: return "FREQ=DAILY"
        case .weekly:
            if weeklyDays.isEmpty { return "FREQ=WEEKLY" }
            let codes = weeklyDays.sorted().map(\.rawValue).joined(separator: ",")
            return "FREQ=WEEKLY;BYDAY=\(codes)"
        case .custom:
            let trimmed = customRRule.trimmingCharacters(in: .whitespaces)
            return trimmed.isEmpty ? nil : trimmed
        }
    }
}
