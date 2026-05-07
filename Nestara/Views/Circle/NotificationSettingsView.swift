import SwiftUI

struct NotificationSettingsView: View {
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var notifications = NotificationService.shared

    @State private var hydrated = false
    @State private var saving = false
    @State private var statusMessage: String?

    @State private var choreReminders = true
    @State private var listAssignments = true
    @State private var badgeUnlocks = true
    @State private var newMembers = true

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
                    permissionStateCard
                    togglesCard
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
        .navigationTitle("Notifications")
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
        .onAppear { hydrate() }
        .task { await notifications.refreshAuthorizationState() }
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("NOTIFICATIONS")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text("A gentle nudge for the moments that matter.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private var permissionStateCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Image(systemName: permissionIcon)
                    .font(.system(size: 14))
                    .foregroundStyle(permissionTint)
                Text(permissionTitle)
                    .font(.dmSans(14, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                Spacer()
            }
            Text(permissionMessage)
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
            if notifications.authorization == .unknown {
                Button("Allow notifications") {
                    Task { await notifications.requestPermissionIfNeeded() }
                }
                .font(.dmSans(12, weight: .medium))
                .foregroundStyle(Color.brandCream)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.brandNavy))
                .padding(.top, 4)
            } else if notifications.authorization == .denied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) {
                        UIApplication.shared.open(url)
                    }
                }
                .font(.dmSans(12, weight: .medium))
                .foregroundStyle(Color.brandNavy)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.surfaceCreamSoft))
                .padding(.top, 4)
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

    private var togglesCard: some View {
        VStack(spacing: 0) {
            toggleRow(label: "Task reminders",
                      hint: "30 minutes before something is due.",
                      binding: $choreReminders)
            Divider().background(Color.lineSoft)
            toggleRow(label: "List assignments",
                      hint: "When someone shares a list with you.",
                      binding: $listAssignments)
            Divider().background(Color.lineSoft)
            toggleRow(label: "Badges",
                      hint: "When you earn a moment.",
                      binding: $badgeUnlocks)
            Divider().background(Color.lineSoft)
            toggleRow(label: "New circle members",
                      hint: "When the circle grows.",
                      binding: $newMembers)
        }
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.lineSoft, lineWidth: 1)
        )
    }

    private func toggleRow(label: String, hint: String, binding: Binding<Bool>) -> some View {
        Toggle(isOn: binding) {
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.dmSans(15))
                    .foregroundStyle(Color.brandNavy)
                Text(hint)
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slate)
            }
        }
        .tint(Color.brandSage)
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
    }

    private var permissionIcon: String {
        switch notifications.authorization {
        case .granted, .provisional: return "checkmark.circle.fill"
        case .denied: return "exclamationmark.circle"
        case .unknown: return "bell.slash"
        }
    }

    private var permissionTint: Color {
        switch notifications.authorization {
        case .granted, .provisional: return Color.brandSage
        case .denied: return Color.brandGold
        case .unknown: return Color.slate
        }
    }

    private var permissionTitle: String {
        switch notifications.authorization {
        case .granted: return "Notifications on"
        case .provisional: return "Quiet delivery"
        case .denied: return "Notifications are off"
        case .unknown: return "Permission not set"
        }
    }

    private var permissionMessage: String {
        switch notifications.authorization {
        case .granted, .provisional:
            return "Nestara will send only the categories you've kept on below."
        case .denied:
            return "Nestara can't send anything until you allow it in iOS Settings."
        case .unknown:
            return "Allow Nestara to send notifications to receive these nudges."
        }
    }

    // MARK: - Hydrate / save

    private func hydrate() {
        if hydrated { return }
        hydrated = true
        let prefs = currentMember?.resolvedNotificationPrefs ?? .defaultPrefs
        choreReminders = prefs.choreReminders
        listAssignments = prefs.listAssignments
        badgeUnlocks = prefs.badgeUnlocks
        newMembers = prefs.newMembers
    }

    private func currentPrefs() -> NotificationPrefs {
        NotificationPrefs(
            choreReminders: choreReminders,
            listAssignments: listAssignments,
            badgeUnlocks: badgeUnlocks,
            newMembers: newMembers
        )
    }

    @MainActor
    private func save() async {
        guard let memberId = auth.currentUser?.id else { return }
        saving = true
        defer { saving = false }
        do {
            try await family.updateNotificationPrefs(memberId: memberId, to: currentPrefs())
            statusMessage = "Saved."
        } catch {
            statusMessage = error.localizedDescription
        }
    }
}
