import SwiftUI

struct TaskRowView: View {
    let chore: Chore
    let assignee: Member?
    let isCompleted: Bool
    let isCompleting: Bool
    let isDueToday: Bool
    let onToggle: () -> Void
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(alignment: .center, spacing: 12) {
                checkButton
                VStack(alignment: .leading, spacing: 4) {
                    titleRow
                    metaRow
                }
                Spacer(minLength: 0)
                pointsBadge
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

    @ViewBuilder
    private var checkButton: some View {
        if isDueToday {
            Button(action: onToggle) {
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
                .scaleEffect(isCompleting ? 0.85 : 1)
                .animation(.easeOut(duration: 0.3), value: isCompleted)
                .animation(.easeOut(duration: 0.18), value: isCompleting)
            }
            .buttonStyle(.plain)
        } else {
            Circle()
                .fill(Color.clear)
                .overlay(
                    Circle()
                        .stroke(Color.lineSoft, style: StrokeStyle(lineWidth: 1, dash: [3, 3]))
                )
                .frame(width: 22, height: 22)
        }
    }

    private var titleRow: some View {
        HStack(spacing: 6) {
            Text(chore.title)
                .font(.dmSans(14, weight: .medium))
                .foregroundStyle(isCompleted ? Color.slateSoft : Color.brandNavy)
                .strikethrough(isCompleted, color: Color.slateSoft)
            if chore.photoRequired {
                Image(systemName: "camera")
                    .font(.system(size: 10))
                    .foregroundStyle(Color.slateSoft)
            }
        }
    }

    private var metaRow: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(assigneeColor)
                .frame(width: 7, height: 7)
            Text(metaText)
                .font(.dmSans(11))
                .foregroundStyle(Color.slate)
        }
    }

    private var assigneeColor: Color {
        guard let assignee else { return Color.slateSoft }
        return Color.member(assignee.color)
    }

    private var metaText: String {
        let name = assignee?.displayName ?? "Unassigned"
        let timeText = humanDueTime(chore.dueTime)
        return "\(name) · by \(timeText)"
    }

    private var pointsBadge: some View {
        Text("+\(chore.points)")
            .font(.fraunces(13, weight: .medium))
            .foregroundStyle(Color.brandGold)
    }

    private func humanDueTime(_ raw: String) -> String {
        let parts = raw.split(separator: ":")
        guard parts.count == 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else { return raw }
        let hour12 = (hour % 12 == 0) ? 12 : hour % 12
        let suffix = hour < 12 ? "AM" : "PM"
        if minute == 0 { return "\(hour12):00 \(suffix)" }
        return String(format: "%d:%02d %@", hour12, minute, suffix)
    }
}
