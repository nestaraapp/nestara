import SwiftUI
import AuthenticationServices

struct WelcomeView: View {
    @State private var showEmailAuth = false
    @State private var auth = AuthService.shared

    var body: some View {
        GeometryReader { geo in
            ZStack {
                Color.brandCream.ignoresSafeArea()

                VStack(spacing: 0) {
                    Spacer().frame(height: geo.size.height * 0.30)
                    brandStack
                    Spacer()
                    bottomStack
                        .padding(.bottom, 40)
                }
                .padding(.horizontal, 32)
            }
        }
        .sheet(isPresented: $showEmailAuth) {
            EmailAuthView()
        }
    }

    private var brandStack: some View {
        VStack(spacing: 0) {
            markBadge
                .padding(.bottom, 32)
            Text("Nestara")
                .font(.fraunces(42, weight: .light))
                .foregroundStyle(Color.brandNavy)
                .padding(.bottom, 16)
            Text("Where home life flows.")
                .font(.fraunces(16, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
    }

    private var markBadge: some View {
        RoundedRectangle(cornerRadius: 22, style: .continuous)
            .fill(Color.surfacePaper)
            .frame(width: 80, height: 80)
            .shadow(color: Color.brandNavy.opacity(0.06), radius: 18, x: 0, y: 8)
            .overlay {
                NestaraMarkView(size: 50)
            }
    }

    private var bottomStack: some View {
        VStack(spacing: 12) {
            SignInWithAppleButton(.signIn) { request in
                auth.prepareAppleRequest(request)
            } onCompletion: { result in
                Task {
                    do {
                        try await auth.handleAppleCompletion(result)
                    } catch {
                        // errorMessage already set by service
                    }
                }
            }
            .signInWithAppleButtonStyle(.black)
            .frame(height: 52)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))

            Button {
                showEmailAuth = true
            } label: {
                Text("Continue with email")
                    .font(.dmSans(15, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .stroke(Color.line, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            Text("By continuing you agree to our terms and privacy policy.")
                .font(.dmSans(11))
                .foregroundStyle(Color.slateSoft)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 220)
                .padding(.top, 4)

            if let message = auth.errorMessage, !message.isEmpty {
                Text(message)
                    .font(.fraunces(13).italic())
                    .foregroundStyle(Color.memberTerracotta)
                    .multilineTextAlignment(.center)
                    .padding(.top, 4)
                    .transition(.opacity)
            }
        }
    }
}

#Preview {
    WelcomeView()
}
