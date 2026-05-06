import SwiftUI

struct LeaderboardSection: View {
    let entries: [(member: Member, points: Int)]
    let monthLabel: String
    let currentUserId: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            VStack(spacing: 8) {
                ForEach(Array(entries.enumerated()), id: \.element.member.id) { index, entry in
                    LeaderboardRowView(
                        rank: index + 1,
                        member: entry.member,
                        points: entry.points,
                        isSelf: entry.member.id == currentUserId
                    )
                }
            }
        }
    }

    private var header: some View {
        HStack {
            Text("Family")
                .font(.fraunces(13, weight: .medium))
                .foregroundStyle(Color.brandNavy)
            Spacer()
            Text(monthLabel.uppercased())
                .font(.dmSans(10, weight: .medium))
                .tracking(1.4)
                .foregroundStyle(Color.slateSoft)
        }
    }
}

struct LeaderboardRowView: View {
    let rank: Int
    let member: Member
    let points: Int
    let isSelf: Bool

    var body: some View {
        NavigationLink {
            MemberRecognitionDetailView(memberId: member.id ?? "")
        } label: {
            HStack(spacing: 12) {
                Text("\(rank)")
                    .font(.fraunces(14, weight: .medium))
                    .foregroundStyle(rank == 1 ? Color.brandGold : Color.slate)
                    .frame(width: 18, alignment: .leading)
                AvatarView(member: member, size: .small)
                Text(displayName)
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                Spacer(minLength: 8)
                Text("\(points)")
                    .font(.fraunces(14, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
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

    private var displayName: String {
        let trimmed = member.displayName.trimmingCharacters(in: .whitespaces)
        let first = trimmed.split(separator: " ").first.map(String.init) ?? trimmed
        return isSelf ? "\(first) · you" : first
    }
}
