import SwiftUI

struct ProfileMenuView: View {
    let onSelect: (HomeView.Route) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared

    #if DEBUG
    @State private var showingTestEmailPrompt = false
    @State private var testEmailRecipient: String = ""
    @State private var testEmailStatus: String?
    @State private var testEmailSending = false
    #endif

    private var currentMember: Member? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 24) {
                header
                divider
                links
                #if DEBUG
                debugSection
                #endif
                Spacer(minLength: 0)
                signOutButton
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
            .padding(.bottom, 28)
        }
        #if DEBUG
        .alert("Send a test email", isPresented: $showingTestEmailPrompt, actions: {
            TextField("you@example.com", text: $testEmailRecipient)
                .textInputAutocapitalization(.never)
                .keyboardType(.emailAddress)
            Button("Send") { Task { await sendTestEmail() } }
            Button("Cancel", role: .cancel) {}
        }, message: {
            Text("Goes through Resend via Cloud Functions.")
        })
        .alert("Test email", isPresented: testEmailStatusBinding, actions: {
            Button("OK", role: .cancel) { testEmailStatus = nil }
        }, message: {
            Text(testEmailStatus ?? "")
        })
        #endif
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 14) {
            if let member = currentMember {
                AvatarView(member: member, size: .medium)
            } else {
                AvatarView(initial: "?", color: Color.brandNavy, size: .medium)
            }
            VStack(alignment: .leading, spacing: 4) {
                Text(currentMember?.displayName ?? "You")
                    .font(.fraunces(20, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Text(roleLine)
                    .font(.dmSans(12))
                    .foregroundStyle(Color.slate)
            }
            Spacer()
        }
    }

    private var roleLine: String {
        let role = currentMember?.role.rawValue.capitalized
        let familyName = family.currentFamily?.name
        switch (role, familyName) {
        case let (role?, family?):
            return "\(role) · \(family)"
        case let (role?, nil):
            return role
        case let (nil, family?):
            return family
        default:
            return ""
        }
    }

    private var divider: some View {
        Rectangle()
            .fill(Color.lineSoft)
            .frame(height: 1)
    }

    private var links: some View {
        VStack(spacing: 4) {
            link(icon: "trophy", label: "Recognition") { onSelect(.recognition) }
            link(icon: "person.2", label: "Circle") { onSelect(.circle) }
            link(icon: "envelope", label: "Weekly email") { onSelect(.emailPrefs) }
            link(icon: "gearshape", label: "App settings") { onSelect(.settings) }
        }
    }

    private func link(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(Color.brandNavy)
                    .frame(width: 24, alignment: .center)
                Text(label)
                    .font(.dmSans(15))
                    .foregroundStyle(Color.brandNavy)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.slateSoft)
            }
            .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var signOutButton: some View {
        Button {
            do {
                try auth.signOut()
                dismiss()
            } catch {
                // errorMessage already set by service
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "arrow.right.from.line")
                    .font(.system(size: 14, weight: .regular))
                Text("Sign out")
                    .font(.dmSans(15, weight: .medium))
            }
            .foregroundStyle(Color.brandNavy)
            .frame(maxWidth: .infinity, minHeight: 56)
            .contentShape(Rectangle())
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    #if DEBUG
    private var debugSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DEBUG")
                .font(.dmSans(10, weight: .medium))
                .tracking(1.5)
                .foregroundStyle(Color.slateSoft)
            Button {
                testEmailRecipient = auth.currentUser?.email ?? ""
                showingTestEmailPrompt = true
            } label: {
                HStack(spacing: 14) {
                    Image(systemName: "envelope")
                        .font(.system(size: 14, weight: .regular))
                        .foregroundStyle(Color.slate)
                        .frame(width: 24, alignment: .center)
                    Text(testEmailSending ? "Sending…" : "Send test email")
                        .font(.dmSans(13))
                        .foregroundStyle(Color.slate)
                    Spacer()
                }
                .frame(maxWidth: .infinity, minHeight: 56, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(testEmailSending)
        }
    }

    private var testEmailStatusBinding: Binding<Bool> {
        Binding(
            get: { testEmailStatus != nil },
            set: { newValue in if !newValue { testEmailStatus = nil } }
        )
    }

    @MainActor
    private func sendTestEmail() async {
        let recipient = testEmailRecipient.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !recipient.isEmpty else { return }
        testEmailSending = true
        defer { testEmailSending = false }
        do {
            try await FunctionsService.shared.sendTestEmail(to: recipient)
            testEmailStatus = "Sent. Check the inbox at \(recipient)."
        } catch {
            testEmailStatus = "Couldn't send. \(error.localizedDescription)"
        }
    }
    #endif
}

#Preview {
    ProfileMenuView { _ in }
}
