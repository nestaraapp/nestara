import SwiftUI

struct ShoppingItemRowView: View {
    let item: ShoppingItem
    let addedByMember: Member?
    let onToggle: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            checkButton
            Text(item.name)
                .font(.dmSans(14, weight: .medium))
                .foregroundStyle(item.purchased ? Color.slateSoft : Color.brandNavy)
                .strikethrough(item.purchased, color: Color.slateSoft)
            Spacer(minLength: 8)
            Text(addedByLabel)
                .font(.dmSans(11))
                .foregroundStyle(Color.slateSoft)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
    }

    private var checkButton: some View {
        Button(action: onToggle) {
            ZStack {
                Circle()
                    .fill(item.purchased ? Color.brandSage : Color.surfaceCreamSoft)
                    .frame(width: 22, height: 22)
                Circle()
                    .stroke(item.purchased ? Color.brandSage : Color.line, lineWidth: 1)
                    .frame(width: 22, height: 22)
                if item.purchased {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.brandCream)
                }
            }
            .animation(.easeOut(duration: 0.2), value: item.purchased)
        }
        .buttonStyle(.plain)
    }

    private var addedByLabel: String {
        guard let member = addedByMember else { return "" }
        let trimmed = member.displayName.trimmingCharacters(in: .whitespaces)
        return trimmed.split(separator: " ").first.map(String.init) ?? trimmed
    }
}
