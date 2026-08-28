import Foundation
import WidgetKit

/// Writes today's shape into the shared App Group container so the widget can render
/// without touching Firebase. Called from the Firestore listeners that own today's data.
@Observable
@MainActor
final class WidgetSnapshotService {
    static let shared = WidgetSnapshotService()

    private(set) var lastError: String?
    private var lastContent: Data?

    private init() {}

    // MARK: - Entry points

    func refresh() {
        write(buildSnapshot())
    }

    /// Called when the member signs out or leaves a circle — the widget falls back to its
    /// empty state rather than showing a stale day.
    func clear() {
        write(.empty)
    }

    // MARK: - Building

    private func buildSnapshot() -> WidgetSnapshot {
        let auth = AuthService.shared
        let family = FamilyService.shared
        let chores = ChoreService.shared
        let events = EventService.shared

        guard let uid = auth.currentUser?.id,
              let member = family.members.first(where: { $0.id == uid })
        else { return .empty }

        let calendar = Calendar.current
        let today = Date()
        var items: [WidgetSnapshot.Item] = []

        for chore in chores.dueToday(for: member) {
            guard let choreId = chore.id else { continue }
            items.append(
                WidgetSnapshot.Item(
                    id: "task_\(choreId)",
                    kind: .task,
                    title: chore.title,
                    time: chore.dueDate(on: today, calendar: calendar),
                    completed: chores.isCompletedToday(choreId, by: uid),
                    colorToken: member.color
                )
            )
        }

        for event in events.events where calendar.isDate(event.start, inSameDayAs: today) {
            guard let eventId = event.id else { continue }
            items.append(
                WidgetSnapshot.Item(
                    id: "event_\(eventId)",
                    kind: .event,
                    title: event.title,
                    time: event.isAllDay ? nil : event.start,
                    completed: false,
                    colorToken: eventColorToken(event, members: family.members)
                )
            )
        }

        return WidgetSnapshot(
            generatedAt: today,
            items: items.sorted(by: Self.inTimeOrder),
            openTaskCount: items.filter { $0.kind == .task && !$0.completed }.count,
            openListItemCount: openListItemCount(uid: uid, role: member.role)
        )
    }

    /// Whole-family events carry the family's navy; otherwise the first assignee's colour.
    private func eventColorToken(_ event: Event, members: [Member]) -> String {
        for assigneeId in event.assignedTo {
            if let member = members.first(where: { $0.id == assigneeId }) { return member.color }
        }
        return "navy"
    }

    private func openListItemCount(uid: String, role: Member.Role) -> Int {
        let todos = TodoItemService.shared
        let yoursOpen = todos.yoursItems.filter { $0.status == .pending }.count
        let assignedOpen = todos.assigned(for: uid, isParent: role == .parent)
            .filter { $0.status == .pending }
            .count
        return yoursOpen + assignedOpen
    }

    private static func inTimeOrder(_ lhs: WidgetSnapshot.Item, _ rhs: WidgetSnapshot.Item) -> Bool {
        switch (lhs.time, rhs.time) {
        case let (left?, right?): return left < right
        case (nil, _?): return true
        case (_?, nil): return false
        case (nil, nil): return lhs.title < rhs.title
        }
    }

    // MARK: - Writing

    private func write(_ snapshot: WidgetSnapshot) {
        guard let defaults = WidgetSharedStore.defaults else {
            lastError = "The Nestara app group is unavailable, so the widget can't be updated."
            return
        }
        do {
            var comparable = snapshot
            comparable.generatedAt = .distantPast
            let content = try WidgetSharedStore.encoder.encode(comparable)
            guard content != lastContent else { return }
            lastContent = content

            let payload = try WidgetSharedStore.encoder.encode(snapshot)
            defaults.set(payload, forKey: WidgetSharedStore.snapshotKey)
            WidgetCenter.shared.reloadTimelines(ofKind: WidgetSharedStore.widgetKind)
            lastError = nil
        } catch {
            lastError = error.localizedDescription
        }
    }
}
