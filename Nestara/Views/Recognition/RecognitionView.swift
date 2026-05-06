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

    private var badgesPlaceholder: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Badges")
                .font(.fraunces(13, weight: .medium))
                .foregroundStyle(Color.brandNavy)
            Text("Coming soon — badges arrive in the next step.")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
    }
}

#Preview { RecognitionView() }
