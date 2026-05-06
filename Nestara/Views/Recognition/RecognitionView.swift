import SwiftUI

struct RecognitionView: View {
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var recognition = RecognitionService.shared
    @State private var activity = ActivityService.shared

    private var monthLabelTitle: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM"
        return formatter.string(from: Date()).uppercased()
    }

    private var monthLabelLower: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM"
        return formatter.string(from: Date()).lowercased()
    }

    private var currentMember: Member? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }
    }

    private var myPoints: Int {
        guard let uid = auth.currentUser?.id else { return 0 }
        return recognition.points(forMember: uid, in: recognition.currentMonthInterval())
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    PointsHeroCard(
                        monthLabel: monthLabelLower,
                        points: myPoints,
                        streak: currentMember?.streakCount ?? 0
                    )
                    LeaderboardSection(
                        entries: recognition.leaderboard(),
                        monthLabel: monthLabelTitle,
                        currentUserId: auth.currentUser?.id
                    )
                    badgesPlaceholder
                    activityLink
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("\(monthLabelTitle) · THIS MONTH")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text("Recognition")
                .font(.fraunces(32, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private var activityLink: some View {
        NavigationLink {
            ActivityFeedView()
        } label: {
            HStack(spacing: 12) {
                Image(systemName: "sparkles")
                    .font(.system(size: 14))
                    .foregroundStyle(Color.brandGold)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Family flow")
                        .font(.fraunces(15, weight: .light))
                        .foregroundStyle(Color.brandNavy)
                    Text("Recent recognitions across the circle")
                        .font(.dmSans(11))
                        .foregroundStyle(Color.slate)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(Color.slateSoft)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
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

    private var badgesPlaceholder: some View {
        Group {
            if let uid = auth.currentUser?.id { badgesSection(memberId: uid) }
        }
    }

    private func badgesSection(memberId: String) -> some View {
        let badgeService = BadgeService.shared
        let earnedIds = Set((badgeService.earnedByMember[memberId] ?? []).map { $0.badgeId })
        let earned = Badges.all.filter { earnedIds.contains($0.id) }
        let preview = Array(earned.prefix(6))
        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text("Badges")
                    .font(.fraunces(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                Spacer()
                NavigationLink {
                    BadgeGalleryView(memberId: memberId)
                } label: {
                    Text("\(earned.count) of \(Badges.all.count) · See all")
                        .font(.dmSans(12, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                }
            }
            if preview.isEmpty {
                Text("Finish a task to start collecting.")
                    .font(.fraunces(13, weight: .light).italic())
                    .foregroundStyle(Color.slate)
            } else {
                HStack(spacing: 10) {
                    ForEach(preview) { badge in
                        Text(badge.emoji)
                            .font(.system(size: 26))
                            .frame(width: 44, height: 44)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(Color.surfacePaper)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.lineSoft, lineWidth: 1)
                            )
                    }
                }
            }
        }
    }
}

#Preview { RecognitionView() }
