import SwiftUI

struct BadgeGalleryView: View {
    let memberId: String

    @State private var family = FamilyService.shared
    @State private var badgeService = BadgeService.shared

    private var memberName: String {
        family.members.first { $0.id == memberId }?.displayName ?? "Member"
    }

    private var earnedCount: Int {
        badgeService.earnedCount(for: memberId)
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    grid
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }
        }
        .navigationTitle("Badges")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("\(earnedCount) of \(Badges.all.count) earned")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text("\(memberName)'s badges")
                .font(.fraunces(28, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private var grid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 12), count: 4)
        return LazyVGrid(columns: columns, spacing: 12) {
            ForEach(Badges.all) { badge in
                NavigationLink {
                    BadgeDetailView(badge: badge, memberId: memberId)
                } label: {
                    cell(for: badge)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private func cell(for badge: Badge) -> some View {
        let earned = badgeService.isEarned(badgeId: badge.id, by: memberId)
        return ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color.surfacePaper)
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
            VStack(spacing: 6) {
                Text(badge.emoji)
                    .font(.system(size: 28))
                    .grayscale(earned ? 0 : 0.9)
                    .opacity(earned ? 1 : 0.35)
                Text(badge.name)
                    .font(.dmSans(10, weight: .medium))
                    .foregroundStyle(earned ? Color.brandNavy : Color.slateSoft)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(height: 24)
            }
            .padding(8)
            if !earned {
                Image(systemName: "lock.fill")
                    .font(.system(size: 9))
                    .foregroundStyle(Color.slateSoft)
                    .padding(6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }
}
