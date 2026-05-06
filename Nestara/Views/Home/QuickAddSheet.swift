import SwiftUI

struct QuickAddSheet: View {
    let canAddTasks: Bool
    let onPickDay: () -> Void
    let onPickTask: () -> Void
    let onPickListItem: () -> Void
    let onPickShopping: () -> Void

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 18) {
                Text("ADD")
                    .font(.dmSans(11, weight: .medium))
                    .tracking(2)
                    .foregroundStyle(Color.brandGold)
                Text("What are we adding?")
                    .font(.fraunces(22, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                grid
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
            .padding(.bottom, 28)
        }
    }

    private var grid: some View {
        let cols = [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)]
        return LazyVGrid(columns: cols, spacing: 12) {
            card(icon: "calendar",
                 label: "Day",
                 subtitle: "An event",
                 action: onPickDay)
            if canAddTasks {
                card(icon: "checkmark.circle",
                     label: "Task",
                     subtitle: "Recurring chore",
                     action: onPickTask)
            } else {
                disabledCard(icon: "checkmark.circle",
                             label: "Task",
                             subtitle: "Parents add tasks")
            }
            card(icon: "list.bullet",
                 label: "List item",
                 subtitle: "Add to a list",
                 action: onPickListItem)
            card(icon: "bag",
                 label: "Shopping",
                 subtitle: "Add to shop",
                 action: onPickShopping)
        }
    }

    private func card(icon: String,
                      label: String,
                      subtitle: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            cardBody(icon: icon, label: label, subtitle: subtitle, faded: false)
        }
        .buttonStyle(.plain)
    }

    private func disabledCard(icon: String, label: String, subtitle: String) -> some View {
        cardBody(icon: icon, label: label, subtitle: subtitle, faded: true)
    }

    private func cardBody(icon: String,
                          label: String,
                          subtitle: String,
                          faded: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .light))
                .foregroundStyle(faded ? Color.slateSoft : Color.brandGold)
            VStack(alignment: .leading, spacing: 2) {
                Text(label)
                    .font(.fraunces(18, weight: .light))
                    .foregroundStyle(faded ? Color.slateSoft : Color.brandNavy)
                Text(subtitle)
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slate)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 96, alignment: .topLeading)
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
        .opacity(faded ? 0.55 : 1)
    }
}

#Preview {
    QuickAddSheet(
        canAddTasks: true,
        onPickDay: {},
        onPickTask: {},
        onPickListItem: {},
        onPickShopping: {}
    )
}
