import SwiftUI

// Temporary placeholder — replaced by the real MainTabView in Step 6.
struct MainTabPlaceholder: View {
    let user: User
    @State private var auth = AuthService.shared

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(spacing: 28) {
                Text("Welcome,")
                    .font(.fraunces(18, weight: .light).italic())
                    .foregroundStyle(Color.slate)
                Text(user.displayName ?? user.email ?? "friend")
                    .font(.fraunces(32, weight: .light))
                    .foregroundStyle(Color.brandNavy)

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
                .padding(.top, 12)
            }
        }
    }
}
