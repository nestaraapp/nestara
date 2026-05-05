import SwiftUI

struct TaskAssignFromTemplateView: View {
    let template: ChoreTemplate
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var choreService = ChoreService.shared

    @State private var assignedTo: String = ""
    @State private var recurrencePreset: TaskEditView.RecurrencePreset = .daily
    @State private var weeklyDays: Set<RecurrenceRule.Weekday> = []
    @State private var customRRule: String = ""
    @State private var dueTime: Date = Date()
    @State private var saving: Bool = false
    @State private var errorText: String?
    @State private var hydrated: Bool = false

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    summary
                    assigneeBlock
                    recurrenceBlock
                    dueTimeBlock
                    if let errorText { errorView(errorText) }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }
        }
        .navigationTitle("Use task")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
                    .foregroundStyle(Color.slate)
                    .font(.dmSans(13))
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(saving ? "Saving…" : "Save") { Task { await save() } }
                    .disabled(saving || !canSave)
                    .foregroundStyle(canSave ? Color.brandNavy : Color.slateSoft)
                    .font(.dmSans(13, weight: .medium))
            }
        }
        .onAppear { hydrate() }
    }

    private var canSave: Bool {
        !assignedTo.isEmpty && composedRRule() != nil
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("FROM LIBRARY")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text(template.title)
                .font(.fraunces(24, weight: .light))
                .foregroundStyle(Color.brandNavy)
            if let desc = template.description, !desc.isEmpty {
                Text(desc)
                    .font(.dmSans(13))
                    .foregroundStyle(Color.slate)
            }
            Text("\(template.defaultPoints) pts · " + (template.defaultPhotoRequired ? "photo proof" : "no photo"))
                .font(.fraunces(12, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
    }

    private var assigneeBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("ASSIGN TO")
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
        let active = assignedTo == id
        return Button { assignedTo = id } label: {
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
                Capsule().fill(active ? Color.member(member.color).opacity(0.2) : Color.clear)
            )
            .overlay(
                Capsule().stroke(active ? Color.member(member.color) : Color.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var recurrenceBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("REPEATS")
            HStack(spacing: 8) {
                ForEach(TaskEditView.RecurrencePreset.allCases, id: \.self) { preset in
                    presetChip(preset)
                }
            }
            if recurrencePreset == .weekly { weekdayPicker }
            if recurrencePreset == .custom { customField }
        }
    }

    private func presetChip(_ preset: TaskEditView.RecurrencePreset) -> some View {
        let active = recurrencePreset == preset
        return Button { recurrencePreset = preset } label: {
            Text(preset.rawValue)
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

    private var customField: some View {
        TextField("", text: $customRRule,
                  prompt: Text("FREQ=WEEKLY;BYDAY=MO,TH").foregroundColor(.slateSoft))
            .font(.dmSans(12))
            .foregroundStyle(Color.brandNavy)
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Color.line).frame(height: 1)
            }
            .autocorrectionDisabled()
            .textInputAutocapitalization(.characters)
    }

    private var dueTimeBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("DUE BY")
            DatePicker("Due time", selection: $dueTime, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .tint(Color.brandNavy)
        }
    }

    private func errorView(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(12))
            .foregroundStyle(Color.brandNavy)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(11, weight: .medium))
            .tracking(2)
            .foregroundStyle(Color.brandGold)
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

    private func firstName(of member: Member) -> String {
        let trimmed = member.displayName.trimmingCharacters(in: .whitespaces)
        return trimmed.split(separator: " ").first.map(String.init) ?? trimmed
    }

    // MARK: - Hydrate / save

    private func hydrate() {
        guard !hydrated else { return }
        hydrated = true
        if let uid = auth.currentUser?.id { assignedTo = uid }
        if let parsed = parseDueTime(template.defaultDueTime) { dueTime = parsed }
        hydrateRecurrence(template.defaultRecurrence)
    }

    private func hydrateRecurrence(_ rrule: String) {
        guard let rule = RecurrenceRule.parse(rrule) else {
            recurrencePreset = .custom
            customRRule = rrule
            return
        }
        let weekdays: Set<RecurrenceRule.Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
        switch rule.frequency {
        case .daily where rule.interval == 1:
            recurrencePreset = .daily
        case .weekly where rule.interval == 1 && Set(rule.byDay) == weekdays:
            recurrencePreset = .weekdays
        case .weekly where rule.interval == 1:
            recurrencePreset = .weekly
            weeklyDays = Set(rule.byDay)
        default:
            recurrencePreset = .custom
            customRRule = rrule
        }
    }

    private func parseDueTime(_ raw: String) -> Date? {
        let parts = raw.split(separator: ":")
        guard parts.count == 2, let hour = Int(parts[0]), let minute = Int(parts[1]) else { return nil }
        var comps = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        return Calendar.current.date(from: comps)
    }

    private func composedRRule() -> String? {
        switch recurrencePreset {
        case .daily: return "FREQ=DAILY"
        case .weekdays: return "FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR"
        case .weekly:
            if weeklyDays.isEmpty { return nil }
            let codes = weeklyDays.sorted().map(\.rawValue).joined(separator: ",")
            return "FREQ=WEEKLY;BYDAY=\(codes)"
        case .custom:
            let trimmed = customRRule.trimmingCharacters(in: .whitespaces)
            guard !trimmed.isEmpty, RecurrenceRule.parse(trimmed) != nil else { return nil }
            return trimmed
        }
    }

    private func dueTimeString() -> String {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: dueTime)
        return String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
    }

    private func save() async {
        guard composedRRule() != nil else {
            errorText = "Pick at least one day for the weekly schedule."
            return
        }
        saving = true
        errorText = nil
        do {
            _ = try await choreService.createChoreFromTemplate(
                template,
                assignTo: assignedTo,
                customRecurrence: composedRRule(),
                customDueTime: dueTimeString()
            )
            onSaved()
            dismiss()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't save. Try again in a moment."
        }
        saving = false
    }
}
