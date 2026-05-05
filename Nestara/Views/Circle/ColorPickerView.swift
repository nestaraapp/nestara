import SwiftUI

struct ColorPickerView: View {
    let memberId: String

    @Environment(\.dismiss) private var dismiss
    @State private var family = FamilyService.shared

    private var takenColors: Set<String> {
        Set(family.members.compactMap { $0.id != memberId ? $0.color : nil })
    }

    private let columns = Array(repeating: GridItem(.flexible(), spacing: 16), count: 4)

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Pick a color.")
                        .font(.fraunces(24, weight: .light))
                        .foregroundStyle(Color.brandNavy)
                    Text("Each member's colour stays unique to them.")
                        .font(.fraunces(14, weight: .light).italic())
                        .foregroundStyle(Color.slate)
                }

                LazyVGrid(columns: columns, spacing: 18) {
                    ForEach(Member.memberPalette, id: \.self) { token in
                        cell(for: token)
                    }
                }

                if let message = family.errorMessage, !message.isEmpty {
                    Text(message)
                        .font(.fraunces(13).italic())
                        .foregroundStyle(Color.memberTerracotta)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .onAppear { family.errorMessage = nil }
    }

    private func cell(for token: String) -> some View {
        let taken = takenColors.contains(token)
        return Button {
            Task {
                do {
                    try await family.updateMemberColor(memberId: memberId, to: token)
                    dismiss()
                } catch {
                    // errorMessage already set by service
                }
            }
        } label: {
            ZStack {
                Circle()
                    .fill(Color.member(token))
                    .frame(width: 52, height: 52)
                    .opacity(taken ? 0.28 : 1)
                if taken {
                    Image(systemName: "line.diagonal")
                        .font(.system(size: 28, weight: .light))
                        .foregroundStyle(Color.slate.opacity(0.6))
                }
            }
            .frame(maxWidth: .infinity)
        }
        .disabled(taken)
        .buttonStyle(.plain)
        .accessibilityLabel(token + (taken ? ", already taken" : ""))
    }
}

#Preview {
    ColorPickerView(memberId: "preview")
}
