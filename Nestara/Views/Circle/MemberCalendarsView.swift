import SwiftUI
import EventKit

struct MemberCalendarsView: View {
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var apple = AppleCalendarSync.shared
    @State private var google = GoogleCalendarSync.shared

    @State private var appleEnabled: Bool = false
    @State private var selectedAppleIdentifiers: Set<String> = []
    @State private var errorText: String?

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    intro
                    appleSection
                    googleSection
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
        .navigationTitle("Calendars")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear { hydrate() }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("READ-ONLY")
            Text("Nestara reads your calendars — it never writes back.")
                .font(.fraunces(15, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
    }

    // MARK: - Apple

    private var appleSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Apple Calendar")
            card {
                Toggle(isOn: appleToggleBinding) {
                    Text("Sync events from this device")
                        .font(.dmSans(13, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                }
                .tint(Color.brandSage)
            }
            if apple.accessState == .denied {
                helperText("Calendar access is off. Turn it on in Settings → Privacy → Calendars.")
            }
            if appleEnabled && apple.accessState == .granted {
                appleCalendarList
                appleSyncRow
            }
        }
    }

    private var appleToggleBinding: Binding<Bool> {
        Binding(
            get: { appleEnabled },
            set: { newValue in Task { await handleAppleToggle(newValue) } }
        )
    }

    private var appleCalendarList: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel("CALENDARS")
            VStack(spacing: 0) {
                ForEach(apple.availableCalendars, id: \.calendarIdentifier) { ekCalendar in
                    calendarRow(ekCalendar)
                    if ekCalendar !== apple.availableCalendars.last {
                        Divider().background(Color.lineSoft)
                    }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.lineSoft, lineWidth: 1)
            )
        }
    }

    private func calendarRow(_ ekCalendar: EKCalendar) -> some View {
        let id = ekCalendar.calendarIdentifier
        let isOn = selectedAppleIdentifiers.contains(id)
        return Button {
            toggleAppleCalendar(id)
        } label: {
            HStack(spacing: 12) {
                Circle()
                    .fill(Color(cgColor: ekCalendar.cgColor))
                    .frame(width: 10, height: 10)
                Text(ekCalendar.title)
                    .font(.dmSans(13))
                    .foregroundStyle(Color.brandNavy)
                Spacer()
                Image(systemName: isOn ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(isOn ? Color.brandSage : Color.slateSoft)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
    }

    private var appleSyncRow: some View {
        HStack {
            Text(lastSyncText(apple.lastSync))
                .font(.fraunces(12, weight: .light).italic())
                .foregroundStyle(Color.slate)
            Spacer()
            Button { Task { await syncApple() } } label: {
                Text(apple.isSyncing ? "Syncing…" : "Sync now")
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.surfacePaper))
                    .overlay(Capsule().stroke(Color.line, lineWidth: 1))
            }
            .buttonStyle(.plain)
            .disabled(apple.isSyncing || selectedAppleIdentifiers.isEmpty)
        }
    }

    // MARK: - Google

    private var googleSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionHeader("Google Calendar")
            card {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Sign in with Google to mirror your calendar.")
                        .font(.dmSans(13))
                        .foregroundStyle(Color.brandNavy)
                    Text("Coming soon — we're finishing the setup.")
                        .font(.fraunces(12, weight: .light).italic())
                        .foregroundStyle(Color.slate)
                }
            }
        }
    }

    // MARK: - Helpers

    private func sectionHeader(_ text: String) -> some View {
        Text(text)
            .font(.fraunces(20, weight: .light))
            .foregroundStyle(Color.brandNavy)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(11, weight: .medium))
            .tracking(2)
            .foregroundStyle(Color.brandGold)
    }

    private func helperText(_ text: String) -> some View {
        Text(text)
            .font(.fraunces(12, weight: .light).italic())
            .foregroundStyle(Color.slate)
    }

    private func card<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        content()
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.lineSoft, lineWidth: 1)
            )
    }

    private func lastSyncText(_ date: Date?) -> String {
        guard let date else { return "Not synced yet" }
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .full
        return "Last synced " + formatter.localizedString(for: date, relativeTo: Date())
    }

    // MARK: - Actions

    private func hydrate() {
        guard let uid = auth.currentUser?.id else { return }
        apple.refreshAccessState()
        appleEnabled = apple.isEnabled(for: uid)
        selectedAppleIdentifiers = Set(apple.enabledCalendarIdentifiers(for: uid))
    }

    private func handleAppleToggle(_ newValue: Bool) async {
        guard let uid = auth.currentUser?.id else { return }
        if newValue {
            if apple.accessState != .granted {
                let granted = await apple.requestAccess()
                if !granted {
                    appleEnabled = false
                    apple.setEnabled(false, for: uid)
                    return
                }
            }
            appleEnabled = true
            apple.setEnabled(true, for: uid)
        } else {
            appleEnabled = false
            apple.setEnabled(false, for: uid)
            selectedAppleIdentifiers = []
            apple.setEnabledCalendarIdentifiers([], for: uid)
        }
    }

    private func toggleAppleCalendar(_ id: String) {
        guard let uid = auth.currentUser?.id else { return }
        if selectedAppleIdentifiers.contains(id) {
            selectedAppleIdentifiers.remove(id)
        } else {
            selectedAppleIdentifiers.insert(id)
        }
        apple.setEnabledCalendarIdentifiers(Array(selectedAppleIdentifiers), for: uid)
    }

    private func syncApple() async {
        guard let uid = auth.currentUser?.id,
              let familyId = family.currentFamily?.id else {
            errorText = "Join or create a circle first."
            return
        }
        errorText = nil
        do {
            try await apple.syncCalendars(familyId: familyId, memberId: uid)
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't sync just now. Try again in a moment."
        }
    }
}

#Preview {
    NavigationStack { MemberCalendarsView() }
}
