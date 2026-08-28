import SwiftUI

struct ActivityRowView: View {
    let event: ActivityEvent
    let member: Member?

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            avatar
            VStack(alignment: .leading, spacing: 4) {
                Text(event.message)
                    .font(.dmSans(13))
                    .foregroundStyle(Color.brandNavy)
                Text(timeText)
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slateSoft)
            }
            Spacer(minLength: 8)
            trailing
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

    private var timeText: String {
        guard let timestamp = event.timestamp else { return "" }
        return timestamp.timeAgo
    }

    @ViewBuilder
    private var avatar: some View {
        if let member {
            AvatarView(member: member, size: .small)
        } else {
            Circle()
                .fill(Color.surfaceCreamSoft)
                .frame(width: 28, height: 28)
        }
    }

    @ViewBuilder
    private var trailing: some View {
        switch event.type {
        case "chore", "todoItem":
            completionTrailing
        case "badge":
            badgeTrailing
        case "streak":
            symbolTrailing("flame.fill", color: Color.brandGold)
        case "points":
            symbolTrailing("100.circle.fill", color: Color.brandGold)
        case "topOfWeek":
            symbolTrailing("star.fill", color: Color.brandGold)
        default:
            EmptyView()
        }
    }

    @ViewBuilder
    private var completionTrailing: some View {
        if let url = event.photoUrl, !url.isEmpty {
            AsyncImage(url: URL(string: url)) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    Color.surfaceCreamSoft
                }
            }
            .frame(width: 36, height: 36)
            .clipShape(RoundedRectangle(cornerRadius: 8, style: .continuous))
        } else if let points = event.points {
            Text("+\(points)")
                .font(.fraunces(13, weight: .medium))
                .foregroundStyle(Color.brandGold)
        }
    }

    @ViewBuilder
    private var badgeTrailing: some View {
        if let badgeId = event.refId, let badge = Badges.find(badgeId) {
            Text(badge.emoji)
                .font(.system(size: 22))
        }
    }

    private func symbolTrailing(_ name: String, color: Color) -> some View {
        Image(systemName: name)
            .font(.system(size: 18))
            .foregroundStyle(color)
    }
}
