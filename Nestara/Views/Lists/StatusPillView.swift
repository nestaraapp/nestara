import SwiftUI

struct StatusPillView: View {
    enum Style: Hashable {
        case due(Date)
        case submitted
        case approved
        case missed
    }

    let style: Style

    var body: some View {
        Text(label)
            .font(.dmSans(11, weight: .medium))
            .foregroundStyle(foreground)
            .padding(.horizontal, 8)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .fill(background)
            )
            .accessibilityLabel(accessibilityLabel)
    }

    private var label: String {
        switch style {
        case .due(let date):
            return "Due \(Self.formatDue(date))"
        case .submitted:
            return "Submitted"
        case .approved:
            return "Approved"
        case .missed:
            return "Missed"
        }
    }

    private var foreground: Color {
        switch style {
        case .due: return Color.brandNavy
        case .submitted: return Color.slate
        case .approved: return Color.brandGold
        case .missed: return Color.brandClay
        }
    }

    private var background: Color {
        switch style {
        case .due, .submitted: return Color.surfaceCreamSoft
        case .approved: return Color.goldPale
        case .missed: return Color.brandClay.opacity(0.10)
        }
    }

    private var accessibilityLabel: String {
        switch style {
        case .due: return label
        case .submitted: return "Submitted. Waiting on review."
        case .approved: return "Approved. Points added."
        case .missed: return "Missed by due date."
        }
    }

    static func formatDue(_ date: Date) -> String {
        let cal = Calendar.current
        let now = Date()
        let days = cal.dateComponents([.day], from: cal.startOfDay(for: now),
                                      to: cal.startOfDay(for: date)).day ?? 0
        if days < 0 || days > 6 {
            return date.formatted(.dateTime.month(.abbreviated).day())
        }
        if days == 0 { return "today" }
        if days == 1 { return "tomorrow" }
        return date.formatted(.dateTime.weekday(.abbreviated))
    }
}

#Preview {
    VStack(alignment: .leading, spacing: 8) {
        StatusPillView(style: .due(Date().addingTimeInterval(60 * 60 * 24 * 2)))
        StatusPillView(style: .submitted)
        StatusPillView(style: .approved)
        StatusPillView(style: .missed)
    }
    .padding()
    .background(Color.brandCream)
}
