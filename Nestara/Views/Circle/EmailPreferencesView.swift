import SwiftUI

struct EmailPreferencesView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared

    @State private var enabled: Bool = true
    @State private var dayOfWeek: Int = 0
    @State private var timeOfDay: Date = EmailPreferencesView.defaultTime()
    @State private var timezone: String = TimeZone.current.identifier
    @State private var sections: Set<String> = Set(EmailPrefs.allSections)

    @State private var hydrated = false
    @State private var saving = false
    @State private var statusMessage: String?
    @State private var previewHTML: String?
    @State private var previewLoading = false

    private static let weekdayNames = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"]

    private static let popularTimezones: [String] = [
        "America/Los_Angeles",
        "America/Denver",
        "America/Chicago",
        "America/New_York",
        "America/Anchorage",
        "America/Phoenix",
        "America/Toronto",
        "Europe/London",
        "Europe/Berlin",
        "Europe/Paris",
        "Asia/Tokyo",
        "Asia/Singapore",
        "Australia/Sydney",
        "UTC"
    ]

    private struct SectionOption: Identifiable {
        var id: String
        var label: String
    }

    private static let sectionOptions: [SectionOption] = [
        SectionOption(id: "days", label: "Days"),
        SectionOption(id: "tasks", label: "Tasks"),
        SectionOption(id: "lists", label: "Lists"),
        SectionOption(id: "flow", label: "Family flow")
    ]

    private var currentMember: Member? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    intro
                    enabledCard
                    if enabled {
                        scheduleCard
                        sectionsCard
                        previewButton
                    }
                    if let statusMessage {
                        Text(statusMessage)
                            .font(.dmSans(12))
                            .foregroundStyle(Color.brandNavy)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }
        }
        .navigationTitle("Weekly email")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .confirmationAction) {
                Button(saving ? "Saving…" : "Save") {
                    Task { await save() }
                }
                .disabled(saving)
                .foregroundStyle(Color.brandNavy)
                .font(.dmSans(13, weight: .medium))
            }
        }
        .sheet(item: previewBinding) { wrapped in
            NavigationStack {
                AgendaPreviewWebView(html: wrapped.html)
                    .ignoresSafeArea(edges: .bottom)
                    .navigationTitle("Preview")
                    .navigationBarTitleDisplayMode(.inline)
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Close") { previewHTML = nil }
                        }
                    }
            }
        }
        .onAppear { hydrate() }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("WEEKLY EMAIL")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text("We'll send you a calm look at the week ahead.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("Pick a day and a time. We'll deliver in your timezone.")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
    }

    private var enabledCard: some View {
        Toggle(isOn: $enabled) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Send me a weekly email")
                    .font(.dmSans(15))
                    .foregroundStyle(Color.brandNavy)
                Text("Toggle off any time.")
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slate)
            }
        }
        .tint(Color.brandSage)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lineSoft, lineWidth: 1)
        )
    }

    private var scheduleCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionLabel("WHEN")
            VStack(alignment: .leading, spacing: 12) {
                dayPickerRow
                Divider().background(Color.lineSoft)
                timePickerRow
                Divider().background(Color.lineSoft)
                timezoneRow
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lineSoft, lineWidth: 1)
        )
    }

    private var dayPickerRow: some View {
        HStack {
            Text("Day")
                .font(.dmSans(14))
                .foregroundStyle(Color.brandNavy)
            Spacer()
            Picker("", selection: $dayOfWeek) {
                ForEach(0..<7, id: \.self) { idx in
                    Text(Self.weekdayNames[idx]).tag(idx)
                }
            }
            .pickerStyle(.menu)
            .tint(Color.brandNavy)
        }
    }

    private var timePickerRow: some View {
        HStack {
            Text("Time")
                .font(.dmSans(14))
                .foregroundStyle(Color.brandNavy)
            Spacer()
            DatePicker("", selection: $timeOfDay, displayedComponents: .hourAndMinute)
                .labelsHidden()
                .tint(Color.brandNavy)
        }
    }

    private var timezoneRow: some View {
        HStack {
            Text("Timezone")
                .font(.dmSans(14))
                .foregroundStyle(Color.brandNavy)
            Spacer()
            Picker("", selection: $timezone) {
                ForEach(Self.popularTimezones, id: \.self) { zone in
                    Text(zone).tag(zone)
                }
            }
            .pickerStyle(.menu)
            .tint(Color.brandNavy)
        }
    }

    private var sectionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionLabel("INCLUDE")
            ForEach(Self.sectionOptions) { option in
                sectionToggle(option)
            }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lineSoft, lineWidth: 1)
        )
    }

    private func sectionToggle(_ option: SectionOption) -> some View {
        let isOn = sections.contains(option.id)
        return Button {
            if isOn { sections.remove(option.id) } else { sections.insert(option.id) }
        } label: {
            HStack(spacing: 12) {
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 18, weight: .light))
                    .foregroundStyle(isOn ? Color.brandSage : Color.slateSoft)
                Text(option.label)
                    .font(.dmSans(14))
                    .foregroundStyle(Color.brandNavy)
                Spacer()
            }
            .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
    }

    private var previewButton: some View {
        Button {
            Task { await loadPreview() }
        } label: {
            HStack(spacing: 8) {
                if previewLoading {
                    ProgressView().tint(Color.brandNavy).scaleEffect(0.7)
                }
                Text(previewLoading ? "Loading…" : "Preview my agenda")
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
            }
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous).stroke(Color.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(previewLoading)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(11, weight: .medium))
            .tracking(2)
            .foregroundStyle(Color.brandGold)
    }

    private var previewBinding: Binding<PreviewWrapper?> {
        Binding(
            get: { previewHTML.map(PreviewWrapper.init) },
            set: { newValue in if newValue == nil { previewHTML = nil } }
        )
    }

    private struct PreviewWrapper: Identifiable {
        var id: String { html.count.description }
        var html: String
    }

    // MARK: - Hydrate / save

    private func hydrate() {
        if hydrated { return }
        hydrated = true
        let prefs = currentMember?.resolvedEmailPrefs ?? .defaultPrefs
        enabled = prefs.enabled
        dayOfWeek = max(0, min(6, prefs.dayOfWeek))
        timeOfDay = Self.dateFromString(prefs.timeOfDay)
        timezone = prefs.timezone
        sections = Set(prefs.sections.isEmpty ? EmailPrefs.allSections : prefs.sections)
    }

    private func currentPrefs() -> EmailPrefs {
        EmailPrefs(
            enabled: enabled,
            dayOfWeek: dayOfWeek,
            timeOfDay: Self.stringFromDate(timeOfDay),
            timezone: timezone,
            sections: EmailPrefs.allSections.filter { sections.contains($0) }
        )
    }

    @MainActor
    private func save() async {
        guard let memberId = auth.currentUser?.id else { return }
        saving = true
        defer { saving = false }
        do {
            try await family.updateEmailPrefs(memberId: memberId, to: currentPrefs())
            statusMessage = "Saved."
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    @MainActor
    private func loadPreview() async {
        guard let memberId = auth.currentUser?.id else { return }
        previewLoading = true
        defer { previewLoading = false }
        do {
            let html = try await FunctionsService.shared.generateAgendaPreview(memberId: memberId)
            previewHTML = html
        } catch {
            statusMessage = error.localizedDescription
        }
    }

    // MARK: - Time helpers

    private static func defaultTime() -> Date {
        dateFromString("18:00")
    }

    private static func dateFromString(_ value: String) -> Date {
        let parts = value.split(separator: ":")
        guard parts.count == 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else {
            return defaultTimeFallback()
        }
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: Date())
        comps.hour = hour
        comps.minute = minute
        return cal.date(from: comps) ?? defaultTimeFallback()
    }

    private static func stringFromDate(_ date: Date) -> String {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        return String(format: "%02d:%02d", comps.hour ?? 0, comps.minute ?? 0)
    }

    private static func defaultTimeFallback() -> Date {
        let cal = Calendar.current
        var comps = cal.dateComponents([.year, .month, .day], from: Date())
        comps.hour = 18
        comps.minute = 0
        return cal.date(from: comps) ?? Date()
    }
}

#Preview {
    NavigationStack { EmailPreferencesView() }
}
