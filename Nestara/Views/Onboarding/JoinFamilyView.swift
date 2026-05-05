import SwiftUI

struct JoinFamilyView: View {
    @State private var family = FamilyService.shared
    @State private var auth = AuthService.shared
    @State private var rawCode: String = ""

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 32) {
                header

                SegmentedCodeField(length: 6, code: $rawCode)
                    .frame(maxWidth: .infinity)
                    .padding(.top, 4)

                if let message = family.errorMessage, !message.isEmpty {
                    Text(message)
                        .font(.fraunces(13).italic())
                        .foregroundStyle(Color.memberTerracotta)
                        .fixedSize(horizontal: false, vertical: true)
                }

                primaryButton
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
            .padding(.top, 24)
        }
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            family.errorMessage = nil
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Enter your invite code.")
                .font(.fraunces(24, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("Six characters, sent by someone in the circle.")
                .font(.fraunces(14, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
    }

    private var primaryButton: some View {
        Button {
            Task {
                do {
                    let displayName = auth.currentUser?.displayName ?? ""
                    try await family.joinFamily(inviteCode: rawCode, as: displayName)
                } catch {
                    // errorMessage already set by service
                }
            }
        } label: {
            HStack {
                if family.isLoading {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(Color.brandCream)
                } else {
                    Text("Join")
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
        .disabled(!submitEnabled || family.isLoading)
    }

    private var submitEnabled: Bool {
        rawCode.count == 6
    }
}

#Preview {
    NavigationStack { JoinFamilyView() }
}
