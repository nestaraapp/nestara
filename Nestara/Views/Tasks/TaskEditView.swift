import SwiftUI

struct TaskEditView: View {
    enum Mode: Equatable {
        case create
        case edit(Chore)
        case editTemplate(ChoreTemplate)
    }

    enum RecurrencePreset: String, CaseIterable, Hashable {
        case daily = "Daily"
        case weekdays = "Weekdays"
        case weekly = "Weekly"
        case custom = "Custom"
    }

    enum CustomFrequency: String, CaseIterable, Hashable {
        case days
        case weeks
        case months
    }

    let mode: Mode
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var choreService = ChoreService.shared

    @State private var title: String = ""
    @State private var description: String = ""
    @State private var assignedTo: String = ""
    @State private var recurrencePreset: RecurrencePreset = .daily
    @State private var weeklyDays: Set<RecurrenceRule.Weekday> = []
    @State private var customInterval: Int = 2
    @State private var customFrequency: CustomFrequency = .weeks
    @State private var customDays: Set<RecurrenceRule.Weekday> = []
    @State private var dueTime: Date = Self.defaultDueTime()
    @State private var points: Int = 10
    @State private var photoRequired: Bool = false
    @State private var saveToLibrary: Bool = true
    @State private var saving: Bool = false
    @State private var errorText: String?
    @State private var hydrated: Bool = false

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    titleField
                    descriptionField
                    if !isEditingTemplate { assigneeBlock }
                    recurrenceBlock
                    dueTimeBlock
                    pointsBlock
                    photoToggle
                    if isCreating { libraryToggle }
                    if let errorText { errorView(errorText) }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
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
            ToolbarItem(placement: .confirmationAction) {
                Button(saving ? "Saving…" : "Save") { Task { await save() } }
                    .disabled(saving || !canSave)
                    .foregroundStyle(canSave ? Color.brandNavy : Color.slateSoft)
                    .font(.dmSans(13, weight: .medium))
            }
        }
        .onAppear { hydrate() }
    }

    private var isCreating: Bool {
        if case .create = mode { return true }
        return false
    }

    private var isEditingTemplate: Bool {
        if case .editTemplate = mode { return true }
        return false
    }

    private var navTitle: String {
        switch mode {
        case .create: return "New task"
        case .edit: return "Edit task"
        case .editTemplate: return "Edit task in library"
        }
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        guard !trimmedTitle.isEmpty, composedRRule() != nil else { return false }
        if isEditingTemplate { return true }
        return !assignedTo.isEmpty
    }

    // MARK: - Sections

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
                .lineLimit(2...4)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.line).frame(height: 1)
                }
        }
    }

    private var assigneeBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("ASSIGNED TO")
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
                ForEach(RecurrencePreset.allCases, id: \.self) { preset in
                    presetChip(preset)
                }
            }
            if recurrencePreset == .weekly { weekdayPicker }
            if recurrencePreset == .custom { customField }
        }
    }

    private func presetChip(_ preset: RecurrencePreset) -> some View {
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
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Text("Every")
                    .font(.dmSans(13))
                    .foregroundStyle(Color.brandNavy)
                Stepper(value: $customInterval, in: 1...30) {
                    Text("\(customInterval)")
                        .font(.fraunces(16, weight: .light))
                        .foregroundStyle(Color.brandNavy)
                }
                .labelsHidden()
                Picker("", selection: $customFrequency) {
                    ForEach(CustomFrequency.allCases, id: \.self) { freq in
                        Text(customInterval == 1 ? singularLabel(freq) : freq.rawValue)
                            .tag(freq)
                    }
                }
                .pickerStyle(.menu)
                .tint(Color.brandNavy)
                Spacer()
            }
            if customFrequency == .weeks {
                Text("On these days")
                    .font(.dmSans(11, weight: .medium))
                    .tracking(2)
                    .foregroundStyle(Color.brandGold)
                customDayPicker
            }
        }
    }

    private var customDayPicker: some View {
        HStack(spacing: 6) {
            ForEach(RecurrenceRule.Weekday.allCases, id: \.self) { day in
                let active = customDays.contains(day)
                Button {
                    if active { customDays.remove(day) } else { customDays.insert(day) }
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

    private func singularLabel(_ frequency: CustomFrequency) -> String {
        switch frequency {
        case .days: return "day"
        case .weeks: return "week"
        case .months: return "month"
        }
    }

    private var dueTimeBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("DUE BY")
            DatePicker("Due time", selection: $dueTime, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .tint(Color.brandNavy)
        }
    }

    private var pointsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("POINTS")
            HStack(spacing: 14) {
                Stepper(value: $points, in: 5...100, step: 5) {
                    Text("+\(points)")
                        .font(.fraunces(22, weight: .medium))
                        .foregroundStyle(Color.brandGold)
                }
            }
        }
    }

    private var photoToggle: some View {
        Toggle(isOn: $photoRequired) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Photo proof")
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                Text("A quick photo confirms it's done.")
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slate)
            }
        }
        .tint(Color.brandSage)
    }

    private var libraryToggle: some View {
        Toggle(isOn: $saveToLibrary) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Save to library for next time")
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                Text("Reuse this with one tap later.")
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slate)
            }
        }
        .tint(Color.brandSage)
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

    // MARK: - Hydrate

    private func hydrate() {
        guard !hydrated else { return }
        hydrated = true
        switch mode {
        case .create:
            if assignedTo.isEmpty, let uid = auth.currentUser?.id { assignedTo = uid }
        case .edit(let chore):
            title = chore.title
            description = chore.description ?? ""
            assignedTo = chore.assignedTo
            points = chore.points
            photoRequired = chore.photoRequired
            if let parsed = parseDueTime(chore.dueTime) { dueTime = parsed }
            hydrateRecurrence(chore.recurrence)
        case .editTemplate(let template):
            title = template.title
            description = template.description ?? ""
            points = template.defaultPoints
            photoRequired = template.defaultPhotoRequired
            if let parsed = parseDueTime(template.defaultDueTime) { dueTime = parsed }
            hydrateRecurrence(template.defaultRecurrence)
        }
    }

    private func hydrateRecurrence(_ rrule: String) {
        guard let rule = RecurrenceRule.parse(rrule) else {
            recurrencePreset = .custom
            customFrequency = .weeks
            customInterval = 2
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
        case .daily:
            recurrencePreset = .custom
            customFrequency = .days
            customInterval = max(1, rule.interval)
        case .weekly:
            recurrencePreset = .custom
            customFrequency = .weeks
            customInterval = max(1, rule.interval)
            customDays = Set(rule.byDay)
        case .monthly:
            recurrencePreset = .custom
            customFrequency = .months
            customInterval = max(1, rule.interval)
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

    // MARK: - Save

    private func composedRRule() -> String? {
        switch recurrencePreset {
        case .daily: return "FREQ=DAILY"
        case .weekdays: return "FREQ=WEEKLY;BYDAY=MO,TU,WE,TH,FR"
        case .weekly:
            if weeklyDays.isEmpty { return nil }
            let codes = weeklyDays.sorted().map(\.rawValue).joined(separator: ",")
            return "FREQ=WEEKLY;BYDAY=\(codes)"
        case .custom:
            let interval = max(1, customInterval)
            switch customFrequency {
            case .days:
                return "FREQ=DAILY;INTERVAL=\(interval)"
            case .weeks:
                guard !customDays.isEmpty else { return nil }
                let codes = customDays.sorted().map(\.rawValue).joined(separator: ",")
                return "FREQ=WEEKLY;INTERVAL=\(interval);BYDAY=\(codes)"
            case .months:
                return "FREQ=MONTHLY;INTERVAL=\(interval)"
            }
        }
    }

    private func dueTimeString() -> String {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: dueTime)
        return String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
    }

    private func save() async {
        guard let uid = auth.currentUser?.id else { return }
        guard let rrule = composedRRule() else {
            errorText = "Pick at least one day for the weekly schedule."
            return
        }
        saving = true
        errorText = nil
        do {
            switch mode {
            case .create:
                let chore = buildChore(uid: uid, rrule: rrule)
                try await choreService.createChore(chore)
                if saveToLibrary {
                    try? await choreService.saveAsTemplate(from: chore)
                }
            case .edit:
                let chore = buildChore(uid: uid, rrule: rrule)
                try await choreService.updateChore(chore)
            case .editTemplate(let template):
                let updated = buildTemplate(from: template, rrule: rrule)
                try await choreService.updateTemplate(updated)
            }
            onSaved()
            dismiss()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't save. Try again in a moment."
        }
        saving = false
    }

    private func buildTemplate(from template: ChoreTemplate, rrule: String) -> ChoreTemplate {
        var updated = template
        updated.title = trimmedTitle
        updated.description = description.isEmpty ? nil : description
        updated.defaultPoints = points
        updated.defaultPhotoRequired = photoRequired
        updated.defaultDueTime = dueTimeString()
        updated.defaultRecurrence = rrule
        return updated
    }

    private func buildChore(uid: String, rrule: String) -> Chore {
        let existingId: String?
        let existingTemplateId: String?
        let existingActive: Bool
        switch mode {
        case .create, .editTemplate:
            existingId = nil
            existingTemplateId = nil
            existingActive = true
        case .edit(let chore):
            existingId = chore.id
            existingTemplateId = chore.templateId
            existingActive = chore.active
        }
        return Chore(
            id: existingId,
            title: trimmedTitle,
            description: description.isEmpty ? nil : description,
            assignedTo: assignedTo,
            recurrence: rrule,
            dueTime: dueTimeString(),
            points: points,
            photoRequired: photoRequired,
            active: existingActive,
            templateId: existingTemplateId,
            createdBy: uid,
            createdAt: nil
        )
    }

    private static func defaultDueTime() -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: Date())
        comps.hour = 20
        comps.minute = 0
        return cal.date(from: comps) ?? Date()
    }
}
