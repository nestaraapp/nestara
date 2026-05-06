import Foundation
import UIKit
import FirebaseAuth
import FirebaseFirestore

@Observable
final class ChoreService {
    static let shared = ChoreService()

    var chores: [Chore] = []
    var todayCompletions: [ChoreCompletion] = []
    var templates: [ChoreTemplate] = []
    var isLoading: Bool = false
    var errorMessage: String?

    private var attachedFamilyId: String?
    private var choresListener: ListenerRegistration?
    private var templatesListener: ListenerRegistration?

    private init() {}

    // MARK: - Listening

    func startListening(familyId: String) {
        if attachedFamilyId == familyId { return }
        stopListening()
        attachedFamilyId = familyId
        let firestore = Firestore.firestore()
        choresListener = firestore.collection("families/\(familyId)/chores")
            .whereField("active", isEqualTo: true)
            .addSnapshotListener { [weak self] snap, _ in
                Task { @MainActor [weak self] in
                    let docs = snap?.documents ?? []
                    self?.chores = docs.compactMap { try? $0.data(as: Chore.self) }
                    Task { await self?.refreshTodayCompletions() }
                }
            }
        templatesListener = firestore.collection("families/\(familyId)/choreTemplates")
            .addSnapshotListener { [weak self] snap, _ in
                Task { @MainActor [weak self] in
                    let docs = snap?.documents ?? []
                    self?.templates = docs.compactMap { try? $0.data(as: ChoreTemplate.self) }
                }
            }
    }

    func stopListening() {
        choresListener?.remove(); choresListener = nil
        templatesListener?.remove(); templatesListener = nil
        attachedFamilyId = nil
        chores = []
        templates = []
        todayCompletions = []
    }

    // MARK: - Chore CRUD

    func createChore(_ chore: Chore) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else { throw ChoreFlowError.noFamily }
        try requireParent()
        try await runChoreWrite { firestore in
            let ref = firestore.collection("families/\(familyId)/chores").document()
            let data = try Firestore.Encoder().encode(chore)
            try await ref.setData(data)
        }
    }

    func updateChore(_ chore: Chore) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else { throw ChoreFlowError.noFamily }
        guard let choreId = chore.id else { throw ChoreFlowError.generic }
        try requireParent()
        try await runChoreWrite { firestore in
            let ref = firestore.collection("families/\(familyId)/chores").document(choreId)
            let data = try Firestore.Encoder().encode(chore)
            try await ref.setData(data, merge: true)
        }
    }

    func archiveChore(_ choreId: String) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else { throw ChoreFlowError.noFamily }
        try requireParent()
        try await runChoreWrite { firestore in
            let ref = firestore.collection("families/\(familyId)/chores").document(choreId)
            try await ref.updateData(["active": false])
        }
    }

    // MARK: - Templates

    func createChoreFromTemplate(_ template: ChoreTemplate,
                                 assignTo: String,
                                 customRecurrence: String? = nil,
                                 customDueTime: String? = nil) async throws -> Chore {
        guard let familyId = FamilyService.shared.currentFamily?.id else { throw ChoreFlowError.noFamily }
        guard let templateId = template.id else { throw ChoreFlowError.generic }
        guard let uid = Auth.auth().currentUser?.uid else { throw ChoreFlowError.generic }
        try requireParent()
        let chore = template.makeChore(
            assignTo: assignTo,
            createdBy: uid,
            customRecurrence: customRecurrence,
            customDueTime: customDueTime
        )
        let firestore = Firestore.firestore()
        let choreRef = firestore.collection("families/\(familyId)/chores").document()
        let templateRef = firestore.collection("families/\(familyId)/choreTemplates").document(templateId)
        let batch = firestore.batch()
        let data = try Firestore.Encoder().encode(chore)
        batch.setData(data, forDocument: choreRef)
        batch.updateData(["useCount": FieldValue.increment(Int64(1))], forDocument: templateRef)
        try await batch.commit()
        var local = chore
        local.id = choreRef.documentID
        return local
    }

    func saveAsTemplate(from chore: Chore) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else { throw ChoreFlowError.noFamily }
        guard let uid = Auth.auth().currentUser?.uid else { throw ChoreFlowError.generic }
        try requireParent()
        let template = chore.toTemplate(createdBy: uid)
        try await runChoreWrite { firestore in
            let ref = firestore.collection("families/\(familyId)/choreTemplates").document()
            let data = try Firestore.Encoder().encode(template)
            try await ref.setData(data)
        }
    }

    func updateTemplate(_ template: ChoreTemplate) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else { throw ChoreFlowError.noFamily }
        guard let templateId = template.id else { throw ChoreFlowError.generic }
        try requireParent()
        try await runChoreWrite { firestore in
            let ref = firestore.collection("families/\(familyId)/choreTemplates").document(templateId)
            let data = try Firestore.Encoder().encode(template)
            try await ref.setData(data, merge: true)
        }
    }

    func deleteTemplate(_ templateId: String) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else { throw ChoreFlowError.noFamily }
        try requireParent()
        try await runChoreWrite { firestore in
            try await firestore.collection("families/\(familyId)/choreTemplates")
                .document(templateId).delete()
        }
    }

    // MARK: - Completions

    func completeChore(_ chore: Chore, by member: Member, photo: UIImage?) async throws {
        guard let familyId = FamilyService.shared.currentFamily?.id else { throw ChoreFlowError.noFamily }
        guard let choreId = chore.id, let memberId = member.id else { throw ChoreFlowError.generic }
        if chore.assignedTo != memberId && member.role != .parent {
            throw ChoreFlowError.notAssigned
        }
        let dateKey = Self.todayKey()
        let completionId = "\(dateKey)_\(memberId)"
        let photoUrl = try await uploadPhotoIfNeeded(
            chore: chore,
            choreId: choreId,
            completionId: completionId,
            photo: photo
        )
        let completion = try await writeCompletion(
            chore: chore,
            member: member,
            familyId: familyId,
            photoUrl: photoUrl
        )
        try? await RecognitionService.shared.updateStreak(for: memberId, after: completion)
        await ActivityService.shared.recordChoreCompletion(
            member: member,
            chore: chore,
            completion: completion
        )
        await checkPointsMilestones(memberId: memberId,
                                    awarded: completion.pointsAwarded,
                                    familyId: familyId)
        await BadgeService.shared.evaluate(memberId: memberId)
    }

    private func checkPointsMilestones(memberId: String,
                                       awarded: Int,
                                       familyId: String) async {
        let firestore = Firestore.firestore()
        let snap = try? await firestore.collection("families/\(familyId)/members")
            .document(memberId).getDocument()
        let total = snap?.data()?["points"] as? Int ?? 0
        let prev = total - awarded
        for threshold in [100, 500, 1_000] where prev < threshold && total >= threshold {
            await ActivityService.shared.recordPointsMilestone(
                memberId: memberId,
                total: threshold
            )
        }
    }

    private func uploadPhotoIfNeeded(chore: Chore,
                                     choreId: String,
                                     completionId: String,
                                     photo: UIImage?) async throws -> String? {
        if let photo {
            let url = try await StorageService.shared.uploadChorePhoto(
                photo,
                choreId: choreId,
                completionId: completionId
            )
            return url.absoluteString
        }
        if chore.photoRequired { throw ChoreFlowError.photoRequired }
        return nil
    }

    private func writeCompletion(chore: Chore,
                                 member: Member,
                                 familyId: String,
                                 photoUrl: String?) async throws -> ChoreCompletion {
        guard let choreId = chore.id, let memberId = member.id else {
            throw ChoreFlowError.generic
        }
        let now = Date()
        let onTime = chore.isOnTime(completedAt: now)
        let points = chore.pointsAwarded(completedAt: now)
        let dateKey = Self.todayKey(now)
        let completionId = "\(dateKey)_\(memberId)"
        let completion = ChoreCompletion(
            id: nil,
            choreId: choreId,
            date: dateKey,
            completedBy: memberId,
            completedAt: nil,
            photoUrl: photoUrl,
            onTime: onTime,
            pointsAwarded: points,
            approved: !chore.photoRequired
        )
        await MainActor.run { isLoading = true }
        do {
            try await runCompletionTransaction(
                familyId: familyId,
                choreId: choreId,
                completionId: completionId,
                completion: completion
            )
            await applyLocalCompletion(completion: completion, completionId: completionId)
        } catch {
            await MainActor.run { isLoading = false }
            throw mapError(error)
        }
        await MainActor.run { isLoading = false }
        var stamped = completion
        stamped.id = completionId
        stamped.completedAt = Date()
        return stamped
    }

    private func runCompletionTransaction(familyId: String,
                                          choreId: String,
                                          completionId: String,
                                          completion: ChoreCompletion) async throws {
        let firestore = Firestore.firestore()
        let completionRef = firestore
            .collection("families/\(familyId)/chores/\(choreId)/completions")
            .document(completionId)
        let memberRef = firestore.collection("families/\(familyId)/members")
            .document(completion.completedBy)
        let points = completion.pointsAwarded
        _ = try await firestore.runTransaction { transaction, errorPointer -> Any? in
            do {
                let snap = try transaction.getDocument(completionRef)
                if snap.exists {
                    errorPointer?.pointee = NSError(
                        domain: "Nestara.Chore",
                        code: 100,
                        userInfo: [NSLocalizedDescriptionKey: "Already completed today"]
                    )
                    return nil
                }
                try transaction.setData(from: completion, forDocument: completionRef)
                transaction.updateData([
                    "points": FieldValue.increment(Int64(points)),
                    "monthlyPoints": FieldValue.increment(Int64(points))
                ], forDocument: memberRef)
            } catch let error as NSError {
                errorPointer?.pointee = error
            }
            return nil
        }
    }

    private func applyLocalCompletion(completion: ChoreCompletion, completionId: String) async {
        var local = completion
        local.id = completionId
        local.completedAt = Date()
        await MainActor.run { self.todayCompletions.append(local) }
    }

    // MARK: - Today queries

    func dueToday(for member: Member) -> [Chore] {
        guard let memberId = member.id else { return [] }
        return chores.filter { $0.assignedTo == memberId && $0.isDueToday() }
    }

    func isCompletedToday(_ choreId: String, by memberId: String) -> Bool {
        let dateKey = Self.todayKey()
        return todayCompletions.contains {
            $0.choreId == choreId && $0.completedBy == memberId && $0.date == dateKey
        }
    }

    func refreshTodayCompletions() async {
        guard let familyId = attachedFamilyId else { return }
        let firestore = Firestore.firestore()
        let dateKey = Self.todayKey()
        var collected: [ChoreCompletion] = []
        for chore in chores {
            guard let choreId = chore.id else { continue }
            let snap = try? await firestore
                .collection("families/\(familyId)/chores/\(choreId)/completions")
                .whereField("date", isEqualTo: dateKey)
                .getDocuments()
            let docs = snap?.documents ?? []
            collected.append(contentsOf: docs.compactMap { try? $0.data(as: ChoreCompletion.self) })
        }
        await MainActor.run { todayCompletions = collected }
    }

    // MARK: - Helpers

    static func todayKey(_ date: Date = Date(), calendar: Calendar = .current) -> String {
        let formatter = DateFormatter()
        formatter.calendar = calendar
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = calendar.timeZone
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.string(from: date)
    }

    private func requireParent() throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw ChoreFlowError.generic }
        guard let role = FamilyService.shared.members.first(where: { $0.id == uid })?.role else {
            throw ChoreFlowError.generic
        }
        if !PermissionGate.can(.createChore, as: role) { throw ChoreFlowError.notAllowed }
    }

    private func runChoreWrite(_ work: (Firestore) async throws -> Void) async throws {
        await MainActor.run {
            isLoading = true
            errorMessage = nil
        }
        do {
            try await work(Firestore.firestore())
            await MainActor.run { isLoading = false }
        } catch {
            await MainActor.run { isLoading = false }
            let mapped = mapError(error)
            await MainActor.run { errorMessage = mapped.localizedDescription }
            throw mapped
        }
    }

    private func mapError(_ error: Error) -> ChoreFlowError {
        if let mapped = error as? ChoreFlowError { return mapped }
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain { return .network }
        if nsError.domain == "Nestara.Chore", nsError.code == 100 {
            return .alreadyCompleted
        }
        return .generic
    }
}

enum ChoreFlowError: LocalizedError {
    case network
    case noFamily
    case notAllowed
    case notAssigned
    case photoRequired
    case alreadyCompleted
    case generic

    var errorDescription: String? {
        switch self {
        case .network:
            return "We couldn't reach Nestara right now. Try again in a moment."
        case .noFamily:
            return "Join or create a circle before adding tasks."
        case .notAllowed:
            return "Only parents can manage tasks in this circle."
        case .notAssigned:
            return "This task is for someone else in the circle."
        case .photoRequired:
            return "This task needs a photo before it can be marked done."
        case .alreadyCompleted:
            return "Looks like this one's already done for today."
        case .generic:
            return "Something didn't quite work. Give it another try in a moment."
        }
    }
}
