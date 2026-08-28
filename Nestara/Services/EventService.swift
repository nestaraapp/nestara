import Foundation
import FirebaseFirestore

@Observable
final class EventService {
    static let shared = EventService()

    var events: [Event] = []
    var isLoading: Bool = false
    var errorMessage: String?

    private(set) var storedEvents: [Event] = []
    private var listener: ListenerRegistration?
    private var attachedFamilyId: String?
    private var listeningRange: DateInterval?

    private init() {}

    // MARK: - Listening

    func startListening(familyId: String, range: DateInterval) {
        if attachedFamilyId == familyId, listeningRange == range { return }
        stopListening()
        attachedFamilyId = familyId
        listeningRange = range

        let firestore = Firestore.firestore()
        listener = firestore
            .collection("families/\(familyId)/events")
            .whereField("start", isLessThanOrEqualTo: Timestamp(date: range.end))
            .addSnapshotListener { [weak self] snapshot, _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    let docs = snapshot?.documents ?? []
                    self.storedEvents = docs.compactMap { try? $0.data(as: Event.self) }
                    self.events = Self.expand(stored: self.storedEvents, in: range)
                    WidgetSnapshotService.shared.refresh()
                }
            }
    }

    func stopListening() {
        listener?.remove()
        listener = nil
        attachedFamilyId = nil
        listeningRange = nil
        storedEvents = []
        events = []
    }

    // MARK: - CRUD

    func createEvent(_ event: Event) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw EventFlowError.noFamily
        }
        do {
            isLoading = true
            errorMessage = nil
            let firestore = Firestore.firestore()
            let ref = firestore.collection("families/\(familyId)/events").document()
            let data = try Firestore.Encoder().encode(event)
            try await ref.setData(data)
            isLoading = false
        } catch {
            isLoading = false
            let mapped = Self.mapError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    func updateEvent(_ event: Event) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw EventFlowError.noFamily
        }
        guard let eventId = event.id else { throw EventFlowError.generic }
        do {
            isLoading = true
            errorMessage = nil
            let firestore = Firestore.firestore()
            let ref = firestore.collection("families/\(familyId)/events").document(eventId)
            let data = try Firestore.Encoder().encode(event)
            try await ref.setData(data, merge: true)
            isLoading = false
        } catch {
            isLoading = false
            let mapped = Self.mapError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    func deleteEvent(_ eventId: String) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else {
            throw EventFlowError.noFamily
        }
        do {
            isLoading = true
            errorMessage = nil
            try await Firestore.firestore()
                .collection("families/\(familyId)/events")
                .document(eventId)
                .delete()
            isLoading = false
        } catch {
            isLoading = false
            let mapped = Self.mapError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    // MARK: - Helpers

    func events(forDay date: Date) -> [Event] {
        let calendar = Calendar.current
        return events.filter { calendar.isDate($0.start, inSameDayAs: date) }
    }

    func events(forWeek date: Date) -> [Event] {
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: .weekOfYear, for: date) else { return [] }
        return events.filter { interval.contains($0.start) }
    }

    func events(forMonth date: Date) -> [Event] {
        let calendar = Calendar.current
        guard let interval = calendar.dateInterval(of: .month, for: date) else { return [] }
        return events.filter { interval.contains($0.start) }
    }

    // MARK: - Expansion

    static func expand(stored: [Event], in range: DateInterval) -> [Event] {
        var expanded: [Event] = []
        for event in stored {
            if let rrule = event.recurrence,
               let rule = RecurrenceRule.parse(rrule) {
                let dates = rule.expandedDates(from: event.start, in: range)
                let duration = event.end.timeIntervalSince(event.start)
                for date in dates {
                    var occurrence = event
                    occurrence.start = date
                    occurrence.end = date.addingTimeInterval(duration)
                    expanded.append(occurrence)
                }
            } else if event.start <= range.end, event.end >= range.start {
                expanded.append(event)
            }
        }
        return expanded.sorted { $0.start < $1.start }
    }

    // MARK: - Errors

    private static func mapError(_ error: Error) -> EventFlowError {
        if let mapped = error as? EventFlowError { return mapped }
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain { return .network }
        return .generic
    }
}

enum EventFlowError: LocalizedError {
    case network
    case noFamily
    case generic

    var errorDescription: String? {
        switch self {
        case .network:
            return "We couldn't reach Nestara right now. Try again in a moment."
        case .noFamily:
            return "Join or create a circle before adding events."
        case .generic:
            return "Something didn't quite work. Give it another try in a moment."
        }
    }
}
