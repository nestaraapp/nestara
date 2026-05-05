import SwiftUI

struct EmailAuthView: View {
    enum Mode {
        case signIn
        case signUp
    }

    @Environment(\.dismiss) private var dismiss
    @State private var auth = AuthService.shared
    @State private var mode: Mode = .signIn
    @State private var displayName: String = ""
    @State private var email: String = ""
    @State private var password: String = ""
    @FocusState private var focused: Field?

    private enum Field {
        case displayName
        case email
        case password
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 32) {
                    header
                    fields
                    if let message = auth.errorMessage, !message.isEmpty {
                        Text(message)
                            .font(.fraunces(13).italic())
                            .foregroundStyle(Color.memberTerracotta)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    primaryButton
                    toggleLink
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 32)
                .padding(.top, 28)
                .padding(.bottom, 40)
            }
        }
        .scrollDismissesKeyboard(.interactively)
        .onChange(of: mode) { _, _ in
            auth.errorMessage = nil
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(mode == .signIn ? "Welcome back" : "Create an account")
                .font(.fraunces(28, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text(mode == .signIn
                 ? "Pick up where you left off."
                 : "A few details to get started.")
                .font(.fraunces(15, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
        .padding(.top, 16)
    }

    private var fields: some View {
        VStack(alignment: .leading, spacing: 22) {
            if mode == .signUp {
                UnderlineField(
                    placeholder: "Your name",
                    text: $displayName,
                    contentType: .name,
                    autocapitalization: .words
                )
                .focused($focused, equals: .displayName)
            }
            UnderlineField(
                placeholder: "Email",
                text: $email,
                keyboard: .emailAddress,
                contentType: .emailAddress
            )
            .focused($focused, equals: .email)
            UnderlineField(
                placeholder: "Password",
                text: $password,
                kind: .secure,
                contentType: mode == .signUp ? .newPassword : .password
            )
            .focused($focused, equals: .password)
        }
    }

    private var primaryButton: some View {
        Button {
            focused = nil
            Task { await submit() }
        } label: {
            HStack {
                if auth.isLoading {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(Color.brandCream)
                } else {
                    Text(mode == .signIn ? "Sign in" : "Create account")
                        .font(.dmSans(15, weight: .medium))
                        .foregroundStyle(Color.brandCream)
                }
            }
            .frame(maxWidth: .infinity, minHeight: 52)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.brandNavy.opacity(submitEnabled ? 1 : 0.4))
            )
        }
        .buttonStyle(.plain)
        .disabled(!submitEnabled || auth.isLoading)
    }

    private var toggleLink: some View {
        HStack(spacing: 6) {
            Text(mode == .signIn ? "New here?" : "Have an account?")
                .font(.dmSans(13))
                .foregroundStyle(Color.slate)
            Button {
                withAnimation(.easeInOut(duration: 0.18)) {
                    mode = mode == .signIn ? .signUp : .signIn
                }
            } label: {
                Text(mode == .signIn ? "Create an account" : "Sign in")
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                    .underline()
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity)
    }

    private var submitEnabled: Bool {
        let emailValid = email.contains("@") && email.count > 3
        let passwordValid = password.count >= 6
        switch mode {
        case .signIn:
            return emailValid && passwordValid
        case .signUp:
            let nameValid = !displayName.trimmingCharacters(in: .whitespaces).isEmpty
            return emailValid && passwordValid && nameValid
        }
    }

    private func submit() async {
        do {
            switch mode {
            case .signIn:
                try await auth.signInWithEmail(email: email, password: password)
            case .signUp:
                try await auth.signUpWithEmail(email: email,
                                               password: password,
                                               displayName: displayName)
            }
        } catch {
            // errorMessage already set by service
        }
    }
}

#Preview {
    EmailAuthView()
}
