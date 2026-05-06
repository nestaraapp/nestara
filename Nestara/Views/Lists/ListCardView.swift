import SwiftUI

struct ListCardView: View {
    let list: TodoList
    let itemCount: Int
    let doneCount: Int
    let assignees: [Member]

    var body: some View {
        HStack(spacing: 14) {
            iconCircle
            VStack(alignment: .leading, spacing: 4) {
                Text(list.name)
                    .font(.fraunces(18))
                    .foregroundStyle(Color.brandNavy)
                Text(subtitle)
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slate)
            }
            Spacer(minLength: 8)
            if list.kind == .assigned, !assignees.isEmpty {
                assigneeStack
            }
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
    }

    private var iconCircle: some View {
        ZStack {
            Circle()
                .fill(accentSolid.opacity(0.15))
                .frame(width: 28, height: 28)
            Image(systemName: list.icon ?? "list.bullet")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(accentSolid)
        }
    }

    private var accentSolid: Color {
        if let token = list.accentColor { return Color.member(token) }
        return Color.brandNavy
    }

    private var subtitle: String {
        if itemCount == 0 { return "Empty" }
        return "\(itemCount) items · \(doneCount) done"
    }

    private var assigneeStack: some View {
        HStack(spacing: -8) {
            ForEach(assignees.prefix(3)) { member in
                AvatarView(member: member, size: .small)
                    .overlay(Circle().stroke(Color.surfacePaper, lineWidth: 1.5))
            }
        }
    }
}
