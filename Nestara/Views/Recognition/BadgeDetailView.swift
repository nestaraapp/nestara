import SwiftUI

struct BadgeDetailView: View {
    let badge: Badge
    let memberId: String

    @State private var family = FamilyService.shared
    @State private var badgeService = BadgeService.shared

    private var earned: Bool {
        badgeService.isEarned(badgeId: badge.id, by: memberId)
    }

    private var snapshot: BadgeService.Snapshot {
        badgeService.snapshot(for: memberId)
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(spacing: 22) {
                    emojiCard
                    titleBlock
                    progressBlock
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 28)
                .frame(maxWidth: .infinity)
            }
        }
        .navigationTitle("Badge")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var emojiCard: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color.surfacePaper)
                .frame(width: 120, height: 120)
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.lineSoft, lineWidth: 1)
                )
            Text(badge.emoji)
                .font(.system(size: 64))
                .grayscale(earned ? 0 : 0.9)
                .opacity(earned ? 1 : 0.45)
        }
    }

    private var titleBlock: some View {
        VStack(spacing: 6) {
            Text(badge.name)
                .font(.fraunces(28, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text(badge.description)
                .font(.fraunces(15, weight: .light).italic())
                .foregroundStyle(Color.slate)
                .multilineTextAlignment(.center)
        }
    }

    @ViewBuilder
    private var progressBlock: some View {
        if earned {
            Text("Earned")
                .font(.dmSans(12, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandSage)
        } else {
            VStack(spacing: 6) {
                Text("PROGRESS")
                    .font(.dmSans(11, weight: .medium))
                    .tracking(2)
                    .foregroundStyle(Color.brandGold)
                Text(progressText)
                    .font(.fraunces(15, weight: .light))
                    .foregroundStyle(Color.brandNavy)
            }
        }
    }

    private var progressText: String {
        switch badge.criteria {
        case .firstChore: return "\(snapshot.choreCount) of 1 task"
        case .choresCompleted(let target): return "\(snapshot.choreCount) of \(target) tasks"
        case .streakDays(let target): return "\(snapshot.streakDays) of \(target) days"
        case .pointsEarned(let target): return "\(snapshot.lifetimePoints) of \(target) points"
        case .photoCompletions(let target): return "\(snapshot.photoCount) of \(target) photo tasks"
        case .listAdds(let target): return "\(snapshot.listAddsCount) of \(target) list additions"
        case .activeForDays(let target): return "\(snapshot.activeDays) of \(target) active days"
        case .firstTodo: return snapshot.firstTodoComplete ? "Done" : "Tick off your first list item"
        case .firstShoppingItem: return snapshot.firstShoppingAdd ? "Done" : "Add your first shop item"
        case .earlyBeforeDue(let target): return "\(snapshot.earlyBeforeDueCount) of \(target) early"
        case .earlyMorningChores(let target):
            return "\(snapshot.earlyMorningCount) of \(target) before 9 AM"
        case .helpedSomeoneElse(let target): return "\(snapshot.helpedCount) of \(target) helped"
        case .topOfWeek: return snapshot.topOfWeek ? "You're #1 this week" : "Climb to #1 this week"
        }
    }
}
