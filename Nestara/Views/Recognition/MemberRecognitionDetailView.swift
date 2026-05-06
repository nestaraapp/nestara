import SwiftUI

struct MemberRecognitionDetailView: View {
    let memberId: String

    @State private var family = FamilyService.shared
    @State private var recognition = RecognitionService.shared
    @State private var activity = ActivityService.shared

    private var member: Member? { family.members.first { $0.id == memberId } }

    private var monthlyPoints: Int {
        recognition.points(forMember: memberId, in: recognition.currentMonthInterval())
    }

    private var memberHistory: [ActivityEvent] {
        recognition.pointsHistory.filter { $0.userId == memberId }
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                if let member {
                    VStack(alignment: .leading, spacing: 22) {
                        header(member)
                        PointsHeroCard(
                            monthLabel: monthLabel,
                            points: monthlyPoints,
                            streak: member.streakCount
                        )
                        badgesPlaceholder
                        historyBlock
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                } else {
                    ProgressView().tint(Color.brandNavy)
                }
            }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func header(_ member: Member) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("RECOGNITION")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text(member.displayName)
                .font(.fraunces(28, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private var badgesPlaceholder: some View {
        let earnedIds = Set(
            (BadgeService.shared.earnedByMember[memberId] ?? []).map { $0.badgeId }
        )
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
                Text("No badges yet.")
                    .font(.fraunces(13, weight: .light).italic())
                    .foregroundStyle(Color.slate)
            } else {
                HStack(spacing: 10) {
                    ForEach(preview) { badge in
                        Text(badge.emoji)
                            .font(.system(size: 24))
                            .frame(width: 40, height: 40)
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

    private var historyBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Last 30 days")
                .font(.fraunces(13, weight: .medium))
                .foregroundStyle(Color.brandNavy)
            if memberHistory.isEmpty {
                Text("Nothing yet — finishing tasks earns points here.")
                    .font(.fraunces(13, weight: .light).italic())
                    .foregroundStyle(Color.slate)
            } else {
                VStack(spacing: 8) {
                    ForEach(memberHistory) { event in
                        historyRow(event)
                    }
                }
            }
        }
    }

    private func historyRow(_ event: ActivityEvent) -> some View {
        HStack(spacing: 10) {
            VStack(alignment: .leading, spacing: 2) {
                Text(event.message)
                    .font(.dmSans(13))
                    .foregroundStyle(Color.brandNavy)
                Text(eventDateText(event))
                    .font(.fraunces(11, weight: .light).italic())
                    .foregroundStyle(Color.slate)
            }
            Spacer(minLength: 8)
            if let points = event.points {
                Text("+\(points)")
                    .font(.fraunces(13, weight: .medium))
                    .foregroundStyle(Color.brandGold)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
    }

    private func eventDateText(_ event: ActivityEvent) -> String {
        guard let date = event.timestamp else { return "" }
        return date.formatted(date: .abbreviated, time: .shortened)
    }

    private var monthLabel: String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMMM"
        return formatter.string(from: Date()).lowercased()
    }
}
