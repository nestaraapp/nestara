import Foundation
import EventKit
import FirebaseFirestore

@Observable
final class AppleCalendarSync {
    static let shared = AppleCalendarSync()

    enum AccessState: Equatable {
        case unknown
        case denied
        case granted
    }

    enum SyncError: LocalizedError {
        case accessDenied
        case noFamily

        var errorDescription: String? {
            switch self {
            case .accessDenied:
                return "Nestara needs calendar access. Turn it on in Settings, then try again."
            case .noFamily:
                return "Join or create a circle before syncing your calendar."
            }
        }
    }

    var accessState: AccessState = .unknown
    var isSyncing: Bool = false
    var lastSync: Date?
    var availableCalendars: [EKCalendar] = []

    private let store = EKEventStore()
    private static let windowDaysBack = 60
    private static let windowDaysForward = 90

    private init() {
        refreshAccessState()
        loadLastSync()
    }

    // MARK: - Access

    func refreshAccessState() {
        let status = EKEventStore.authorizationStatus(for: .event)
        switch status {
        case .fullAccess: accessState = .granted
        case .denied, .restricted, .writeOnly: accessState = .denied
        case .notDetermined: accessState = .unknown
        @unknown default: accessState = .unknown
        }
        if accessState == .granted { reloadCalendars() }
    }

    @discardableResult
    func requestAccess() async -> Bool {
        let granted = (try? await store.requestFullAccessToEvents()) ?? false
        await MainActor.run {
            accessState = granted ? .granted : .denied
            if granted { reloadCalendars() }
        }
        return granted
    }

    private func reloadCalendars() {
        availableCalendars = store.calendars(for: .event)
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }
    }

    // MARK: - Selection persistence (per uid, local)

    func enabledCalendarIdentifiers(for uid: String) -> [String] {
        UserDefaults.standard.stringArray(forKey: "nestara.apple.calendars.\(uid)") ?? []
    }

    func setEnabledCalendarIdentifiers(_ identifiers: [String], for uid: String) {
        UserDefaults.standard.set(identifiers, forKey: "nestara.apple.calendars.\(uid)")
    }

    func isEnabled(for uid: String) -> Bool {
        UserDefaults.standard.bool(forKey: "nestara.apple.enabled.\(uid)")
    }

    func setEnabled(_ enabled: Bool, for uid: String) {
        UserDefaults.standard.set(enabled, forKey: "nestara.apple.enabled.\(uid)")
    }

    private func loadLastSync() {
        let key = "nestara.apple.lastSync.global"
        let value = UserDefaults.standard.double(forKey: key)
        if value > 0 { lastSync = Date(timeIntervalSince1970: value) }
    }

    private func recordLastSync() {
        let now = Date()
        lastSync = now
        UserDefaults.standard.set(now.timeIntervalSince1970, forKey: "nestara.apple.lastSync.global")
    }

    // MARK: - Sync

    func syncCalendars(familyId: String, memberId: String) async throws {
        guard accessState == .granted else { throw SyncError.accessDenied }
        let identifiers = enabledCalendarIdentifiers(for: memberId)
        guard !identifiers.isEmpty else {
            await MainActor.run { recordLastSync() }
            return
        }
        await MainActor.run { isSyncing = true }
        defer { Task { @MainActor in self.isSyncing = false } }

        let ekEvents = fetchEvents(matching: identifiers)
        try await upsert(ekEvents: ekEvents, familyId: familyId, memberId: memberId)
        await MainActor.run { recordLastSync() }
    }

    private func fetchEvents(matching identifiers: [String]) -> [EKEvent] {
        let calendars = store.calendars(for: .event)
            .filter { identifiers.contains($0.calendarIdentifier) }
        guard !calendars.isEmpty else { return [] }
        let cal = Calendar.current
        let now = Date()
        let from = cal.date(byAdding: .day, value: -Self.windowDaysBack, to: now) ?? now
        let until = cal.date(byAdding: .day, value: Self.windowDaysForward, to: now) ?? now
        let predicate = store.predicateForEvents(withStart: from, end: until, calendars: calendars)
        return store.events(matching: predicate)
    }

    private func upsert(ekEvents: [EKEvent],
                        familyId: String,
                        memberId: String) async throws {
        let firestore = Firestore.firestore()
        let coll = firestore.collection("families/\(familyId)/events")
        let existing = try await fetchExistingApple(coll: coll, memberId: memberId)
        var seen = Set<String>()

        let batch = firestore.batch()
        for ekEvent in ekEvents {
            guard let externalId = externalId(for: ekEvent) else { continue }
            seen.insert(externalId)
            let event = makeEvent(ekEvent: ekEvent,
                                  externalId: externalId,
                                  memberId: memberId)
            let data = try Firestore.Encoder().encode(event)
            if let docId = existing[externalId] {
                batch.setData(data, forDocument: coll.document(docId), merge: true)
            } else {
                batch.setData(data, forDocument: coll.document())
            }
        }
        for (externalId, docId) in existing where !seen.contains(externalId) {
            batch.deleteDocument(coll.document(docId))
        }
        try await batch.commit()
    }

    private func fetchExistingApple(coll: CollectionReference,
                                    memberId: String) async throws -> [String: String] {
        let snapshot = try await coll
            .whereField("source", isEqualTo: EventSource.appleCalendar.rawValue)
            .whereField("createdBy", isEqualTo: memberId)
            .getDocuments()
        var map: [String: String] = [:]
        for doc in snapshot.documents {
            if let externalId = doc.data()["externalId"] as? String {
                map[externalId] = doc.documentID
            }
        }
        return map
    }

    private func externalId(for ekEvent: EKEvent) -> String? {
        guard let identifier = ekEvent.eventIdentifier else { return nil }
        return "\(identifier):\(Int(ekEvent.startDate.timeIntervalSince1970))"
    }

    private func makeEvent(ekEvent: EKEvent, externalId: String, memberId: String) -> Event {
        Event(
            id: nil,
            title: ekEvent.title ?? "Untitled",
            description: ekEvent.notes,
            start: ekEvent.startDate,
            end: ekEvent.endDate,
            isAllDay: ekEvent.isAllDay,
            assignedTo: [memberId],
            type: .personal,
            recurrence: nil,
            source: .appleCalendar,
            externalId: externalId,
            createdBy: memberId
        )
    }
}
