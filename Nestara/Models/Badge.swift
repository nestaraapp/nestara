import Foundation
import FirebaseFirestore

enum BadgeCategory: String, CaseIterable, Hashable {
    case gettingStarted
    case streaks
    case volume
    case quality
    case social
    case milestones
}

enum BadgeCriteria: Hashable {
    case firstChore
    case choresCompleted(Int)
    case streakDays(Int)
    case pointsEarned(Int)
    case photoCompletions(Int)
    case listAdds(Int)
    case activeForDays(Int)
    case firstTodo
    case firstShoppingItem
    case earlyBeforeDue(Int)
    case earlyMorningChores(Int)
    case helpedSomeoneElse(Int)
    case topOfWeek
}

struct Badge: Identifiable, Hashable {
    let id: String
    let name: String
    let description: String
    let emoji: String
    let category: BadgeCategory
    let criteria: BadgeCriteria
}

struct EarnedBadge: Codable, Identifiable, Hashable {
    @DocumentID var id: String?
    var badgeId: String
    @ServerTimestamp var earnedAt: Date?
}
