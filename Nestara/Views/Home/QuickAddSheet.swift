import SwiftUI

struct QuickAddSheet: View {
    let canAddTasks: Bool
    let onPickDay: () -> Void
    let onPickTask: () -> Void
    let onPickListItem: () -> Void
    let onPickShopping: () -> Void
    /// Confirming a detected date hands the parsed title and start to the event editor.
    var onDraftEvent: (String, Date) -> Void = { _, _ in }
    var onAddToLists: (String) -> Void = { _ in }
    var onAddToShop: (String) -> Void = { _ in }
    var onDraftTask: (String) -> Void = { _ in }

    @State private var entry: String = ""
    @FocusState private var fieldFocused: Bool

    private var parsed: QuickAddParser.Result {
        QuickAddParser.parse(entry)
    }

    private var hasEntry: Bool {
        !entry.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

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
                entryField
                if let date = parsed.date, hasEntry {
                    interpretationRow(title: parsed.title, date: date)
                } else if hasEntry {
                    routingChips
                } else {
                    grid
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 22)
            .padding(.bottom, 28)
        }
    }

    // MARK: - Entry

    private var entryField: some View {
        TextField("Add to today...", text: $entry)
            .font(.dmSans(15))
            .foregroundStyle(Color.brandNavy)
            .focused($fieldFocused)
            .submitLabel(.done)
            .textInputAutocapitalization(.sentences)
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.line, lineWidth: 1)
            )
    }

    // MARK: - Detected date

    private func interpretationRow(title: String, date: Date) -> some View {
        Button {
            onDraftEvent(title, date)
        } label: {
            HStack(spacing: 10) {
                Image(systemName: "calendar")
                    .font(.system(size: 14, weight: .light))
                    .foregroundStyle(Color.brandGold)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Days · \(QuickAddParser.displayLabel(for: date))")
                        .font(.dmSans(13, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                    Text(title)
                        .font(.dmSans(11))
                        .foregroundStyle(Color.slate)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.slateSoft)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.lineSoft, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Routing

    private var routingChips: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Where should this go?")
                .font(.dmSans(12))
                .foregroundStyle(Color.slate)
            HStack(spacing: 8) {
                chip(label: "Add to Lists", icon: "list.bullet") {
                    onAddToLists(parsed.title)
                }
                chip(label: "Add to Shop", icon: "bag") {
                    onAddToShop(parsed.title)
                }
                if canAddTasks {
                    chip(label: "New task", icon: "checkmark.circle") {
                        onDraftTask(parsed.title)
                    }
                }
            }
        }
    }

    private func chip(label: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 11, weight: .light))
                Text(label)
                    .font(.dmSans(12, weight: .medium))
            }
            .foregroundStyle(Color.brandNavy)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background(Capsule().fill(Color.surfaceCreamSoft))
            .overlay(Capsule().stroke(Color.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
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
