import Foundation
import FirebaseFirestore

struct NotificationPrefs: Codable, Hashable, Sendable {
    var choreReminders: Bool = true
    var listAssignments: Bool = true
    var badgeUnlocks: Bool = true
    var newMembers: Bool = true

    static let defaultPrefs = NotificationPrefs()
}

struct EmailPrefs: Codable, Hashable, Sendable {
    var enabled: Bool = true
    var dayOfWeek: Int = 0
    var timeOfDay: String = "18:00"
    var timezone: String = "America/Los_Angeles"
    var sections: [String] = EmailPrefs.allSections

    static let allSections: [String] = ["days", "tasks", "lists", "flow"]

    static let defaultPrefs = EmailPrefs()
}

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
    var emailPrefs: EmailPrefs?
    var notificationPrefs: NotificationPrefs?
    var deviceTokens: [String]?
    @ServerTimestamp var joinedAt: Date?

    var resolvedEmailPrefs: EmailPrefs { emailPrefs ?? .defaultPrefs }
    var resolvedNotificationPrefs: NotificationPrefs { notificationPrefs ?? .defaultPrefs }
}

extension Member {
    static let memberPalette: [String] = [
        "navy", "sage", "teal", "terracotta",
        "plum", "slateBlue", "rose", "olive"
    ]
}
