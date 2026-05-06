import SwiftUI

struct TodoItemRowView: View {
    let todo: Todo
    let onToggle: () -> Void
    let onTap: () -> Void

    private var isOverdue: Bool {
        guard let due = todo.dueDate, !todo.completed else { return false }
        return due < Calendar.current.startOfDay(for: Date())
    }

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                checkButton
                Text(todo.title)
                    .font(.dmSans(14, weight: .medium))
                    .foregroundStyle(todo.completed ? Color.slateSoft : Color.brandNavy)
                    .strikethrough(todo.completed, color: Color.slateSoft)
                Spacer(minLength: 8)
                if let due = todo.dueDate, !todo.completed {
                    duePill(due)
                }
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
        .buttonStyle(.plain)
    }

    private var checkButton: some View {
        Button(action: onToggle) {
            ZStack {
                Circle()
                    .fill(todo.completed ? Color.brandSage : Color.surfaceCreamSoft)
                    .frame(width: 22, height: 22)
                Circle()
                    .stroke(todo.completed ? Color.brandSage : Color.line, lineWidth: 1)
                    .frame(width: 22, height: 22)
                if todo.completed {
                    Image(systemName: "checkmark")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(Color.brandCream)
                }
            }
            .animation(.easeOut(duration: 0.2), value: todo.completed)
        }
        .buttonStyle(.plain)
    }

    private func duePill(_ date: Date) -> some View {
        Text(formatDate(date))
            .font(.dmSans(10, weight: .medium))
            .foregroundStyle(isOverdue ? Color.memberTerracotta : Color.slate)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                Capsule().fill(
                    isOverdue ? Color.memberTerracotta.opacity(0.12) : Color.surfaceCreamSoft
                )
            )
    }

    private func formatDate(_ date: Date) -> String {
        let cal = Calendar.current
        if cal.isDateInToday(date) { return "Today" }
        if cal.isDateInTomorrow(date) { return "Tomorrow" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d"
        return formatter.string(from: date)
    }
}
