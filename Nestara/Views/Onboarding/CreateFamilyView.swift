import SwiftUI

struct CreateFamilyView: View {
    @State private var family = FamilyService.shared
    @State private var name: String = ""
    @FocusState private var focused: Bool

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 32) {
                header
                UnderlineField(
                    placeholder: "e.g. Hayes family",
                    text: $name,
                    contentType: .organizationName,
                    autocapitalization: .words
                )
                .focused($focused)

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
            focused = true
            family.errorMessage = nil
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("What should we call your circle?")
                .font(.fraunces(24, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("Pick something the household will recognise.")
                .font(.fraunces(14, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
    }

    private var primaryButton: some View {
        Button {
            focused = false
            Task {
                do {
                    try await family.createFamily(name: name)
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
                    Text("Create")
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
        !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

#Preview {
    NavigationStack { CreateFamilyView() }
}
