import SwiftUI

// Temporary placeholder — replaced by the real MainTabView in Step 6.
struct MainTabPlaceholder: View {
    let user: User
    let family: Family
    @State private var auth = AuthService.shared

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(spacing: 28) {
                Spacer()

                VStack(spacing: 14) {
                    Text("Welcome to")
                        .font(.fraunces(18, weight: .light).italic())
                        .foregroundStyle(Color.slate)
                    Text(family.name + ".")
                        .font(.fraunces(34, weight: .light))
                        .foregroundStyle(Color.brandNavy)
                        .multilineTextAlignment(.center)
                }

                VStack(spacing: 10) {
                    Text("INVITE CODE")
                        .font(.dmSans(11, weight: .medium))
                        .tracking(2)
                        .foregroundStyle(Color.brandGold)
                    InviteCodePill(code: family.inviteCode)
                }
                .padding(.top, 8)

                Spacer()

                Button {
                    do {
                        try auth.signOut()
                    } catch {
                        // errorMessage already set by service
                    }
                } label: {
                    Text("Sign out")
                        .font(.dmSans(15, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                        .padding(.horizontal, 24)
                        .padding(.vertical, 14)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.line, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
                .padding(.bottom, 40)
            }
            .padding(.horizontal, 28)
        }
    }
}
