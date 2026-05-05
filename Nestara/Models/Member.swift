import Foundation
import FirebaseFirestore

struct Member: Codable, Identifiable, Hashable {
    enum Role: String, Codable, CaseIterable, Hashable {
        case parent
        case adult
        case teen
        case child
    }

    @DocumentID var id: String?
    var displayName: String
    var role: Role
    var color: String
    var points: Int = 0
    var monthlyPoints: Int = 0
    var badges: [String] = []
    var streakCount: Int = 0
    var lastStreakDate: Date?
    @ServerTimestamp var joinedAt: Date?
}

extension Member {
    static let memberPalette: [String] = [
        "navy", "sage", "teal", "terracotta",
        "plum", "slateBlue", "rose", "olive"
    ]
}
