import SwiftUI

struct RolePickerView: View {
    let memberId: String

    @Environment(\.dismiss) private var dismiss
    @State private var family = FamilyService.shared

    private var member: Member? {
        family.members.first { $0.id == memberId }
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(alignment: .leading, spacing: 24) {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Choose a role.")
                        .font(.fraunces(24, weight: .light))
                        .foregroundStyle(Color.brandNavy)
                    Text("Roles shape what each member can do.")
                        .font(.fraunces(14, weight: .light).italic())
                        .foregroundStyle(Color.slate)
                }

                VStack(spacing: 8) {
                    ForEach(Member.Role.allCases, id: \.self) { role in
                        roleRow(for: role)
                    }
                }

                if let message = family.errorMessage, !message.isEmpty {
                    Text(message)
                        .font(.fraunces(13).italic())
                        .foregroundStyle(Color.memberTerracotta)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 28)
            .padding(.top, 28)
            .padding(.bottom, 24)
        }
        .onAppear { family.errorMessage = nil }
    }

    private func roleRow(for role: Member.Role) -> some View {
        let isCurrent = member?.role == role
        return Button {
            Task {
                do {
                    try await family.updateMemberRole(memberId: memberId, to: role)
                    dismiss()
                } catch {
                    // errorMessage already set by service
                }
            }
        } label: {
            HStack {
                Text(role.rawValue.capitalized)
                    .font(.fraunces(17, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Spacer()
                if isCurrent {
                    Image(systemName: "checkmark")
                        .font(.system(size: 13, weight: .medium))
                        .foregroundStyle(Color.brandGold)
                }
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(isCurrent ? Color.brandGold.opacity(0.45) : Color.lineSoft,
                            lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .disabled(isCurrent)
    }
}

#Preview {
    RolePickerView(memberId: "preview")
}
