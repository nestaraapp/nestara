import SwiftUI

struct TodoItemRowView: View {
    let item: TodoItem
    let recipientMember: Member?
    let onPrimaryTap: () -> Void
    let onCheckboxTap: () -> Void

    private var showCheckbox: Bool {
        switch item.kind {
        case .personal:
            return true
        case .assigned:
            return !item.photoRequired && item.status != .missed
        case .upForGrabs:
            return false
        }
    }

    private var isCompleted: Bool {
        item.status == .completed || item.status == .approved
    }

    private var titleColor: Color {
        isCompleted ? Color.slateSoft : Color.brandNavy
    }

    var body: some View {
        // Two side-by-side tap targets instead of nested Buttons. Nesting a
        // Button inside another Button's label causes the outer button to
        // swallow inner-button taps on iOS, so the checkbox would never fire.
        HStack(spacing: 12) {
            if showCheckbox {
                checkButton
            } else {
                statusIndicator
            }

            Button(action: onPrimaryTap) {
                bodyContent
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
        .opacity(item.status == .missed ? 0.85 : 1)
    }

    private var bodyContent: some View {
        HStack(spacing: 12) {
            Text(item.title)
                .font(.dmSans(14, weight: .medium))
                .foregroundStyle(titleColor)
                .strikethrough(isCompleted, color: Color.slateSoft)
                .multilineTextAlignment(.leading)

            Spacer(minLength: 8)

            if let recipientMember {
                AvatarView(member: recipientMember, size: .small)
            }

            if item.points > 0 {
                pointsPill
            }

            statusPill
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentShape(Rectangle())
    }

    private var checkButton: some View {
        Button(action: onCheckboxTap) {
            ZStack {
                Circle()
                    .fill(isCompleted ? Color.brandSage : Color.surfaceCreamSoft)
                    .frame(width: 22, height: 22)
                Circle()
                    .stroke(isCompleted ? Color.brandSage : Color.line, lineWidth: 1)
                    .frame(width: 22, height: 22)
                if isCompleted {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.brandCream)
                }
            }
            .animation(.easeOut(duration: 0.2), value: isCompleted)
            .frame(minWidth: 32, minHeight: 32, alignment: .center)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var statusIndicator: some View {
        switch item.status {
        case .pending:
            Image(systemName: "camera")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(Color.brandNavy)
                .frame(width: 22, height: 22)
        case .submitted:
            Image(systemName: "hourglass")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(Color.slate)
                .frame(width: 22, height: 22)
        case .approved, .completed:
            Circle()
                .fill(Color.brandSage)
                .frame(width: 22, height: 22)
                .overlay(
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.brandCream)
                )
        case .missed:
            Image(systemName: "clock.badge.exclamationmark")
                .font(.system(size: 12, weight: .regular))
                .foregroundStyle(Color.brandClay)
                .frame(width: 22, height: 22)
        }
    }

    @ViewBuilder
    private var statusPill: some View {
        switch item.status {
        case .pending:
            if let due = item.dueDate {
                StatusPillView(style: .due(due))
            }
        case .submitted:
            StatusPillView(style: .submitted)
        case .approved:
            StatusPillView(style: .approved)
        case .missed:
            StatusPillView(style: .missed)
        case .completed:
            EmptyView()
        }
    }

    private var pointsPill: some View {
        Text("\(item.points)pt")
            .font(.dmSans(11, weight: .medium))
            .foregroundStyle(Color.brandGold)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(Color.goldPale)
            )
    }
}

#Preview {
    VStack(spacing: 8) {
        TodoItemRowView(item: .mockPersonal,
                        recipientMember: nil,
                        onPrimaryTap: {},
                        onCheckboxTap: {})
        TodoItemRowView(item: .mockAssigned,
                        recipientMember: nil,
                        onPrimaryTap: {},
                        onCheckboxTap: {})
        TodoItemRowView(item: .mockUpForGrabs,
                        recipientMember: nil,
                        onPrimaryTap: {},
                        onCheckboxTap: {})
    }
    .padding()
    .background(Color.brandCream)
}
