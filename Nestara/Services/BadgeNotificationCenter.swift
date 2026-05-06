import Foundation

@Observable
@MainActor
final class BadgeNotificationCenter {
    static let shared = BadgeNotificationCenter()

    var pendingUnlock: Badge?

    private var queue: [Badge] = []

    private init() {}

    func enqueue(_ badge: Badge) {
        if pendingUnlock == nil {
            pendingUnlock = badge
        } else if !queue.contains(badge) && pendingUnlock != badge {
            queue.append(badge)
        }
    }

    func dismiss() {
        if !queue.isEmpty {
            pendingUnlock = queue.removeFirst()
        } else {
            pendingUnlock = nil
        }
    }
}
