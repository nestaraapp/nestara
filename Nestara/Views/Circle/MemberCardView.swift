import SwiftUI

struct MemberCardView: View {
    let member: Member

    var body: some View {
        HStack(spacing: 14) {
            AvatarView(member: member, size: .medium)

            VStack(alignment: .leading, spacing: 6) {
                Text(member.displayName)
                    .font(.dmSans(14.5, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                Text(member.role.rawValue)
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slate)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 3)
                    .background(
                        Capsule().fill(Color.surfaceCreamSoft)
                    )
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 4) {
                if member.streakCount > 0 {
                    StreakBadgeView(streak: member.streakCount)
                }
                Text("\(member.points)")
                    .font(.fraunces(15, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                Text("POINTS")
                    .font(.dmSans(9, weight: .medium))
                    .tracking(1)
                    .foregroundStyle(Color.slateSoft)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
    }
}
