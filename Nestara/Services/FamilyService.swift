import Foundation
import FirebaseAuth
import FirebaseFirestore

@Observable
final class FamilyService {
    static let shared = FamilyService()

    var currentFamily: Family?
    var members: [Member] = []
    var isLoading: Bool = false
    var errorMessage: String?
    var isReady: Bool = false

    private var attachedUid: String?
    private var attachedFamilyId: String?
    private var userListener: ListenerRegistration?
    private var familyListener: ListenerRegistration?
    private var membersListener: ListenerRegistration?

    private init() {}

    // MARK: - Attach / detach

    func attach(uid: String) async {
        if attachedUid == uid { return }
        detach()
        attachedUid = uid
        let userRef = Firestore.firestore().collection("users").document(uid)
        userListener = userRef.addSnapshotListener { [weak self] snapshot, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                let familyId = snapshot?.data()?["currentFamilyId"] as? String
                self.bindFamily(familyId: familyId)
                self.isReady = true
            }
        }
    }

    func detach() {
        userListener?.remove()
        userListener = nil
        unbindFamily()
        attachedUid = nil
        currentFamily = nil
        members = []
        isReady = false
        errorMessage = nil
    }

    private func bindFamily(familyId: String?) {
        if attachedFamilyId == familyId { return }
        unbindFamily()
        attachedFamilyId = familyId
        guard let familyId else {
            currentFamily = nil
            members = []
            return
        }
        let famRef = Firestore.firestore().collection("families").document(familyId)
        familyListener = famRef.addSnapshotListener { [weak self] snapshot, _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let snapshot, snapshot.exists,
                   let family = try? snapshot.data(as: Family.self) {
                    self.currentFamily = family
                } else {
                    self.currentFamily = nil
                }
            }
        }
        membersListener = famRef.collection("members").addSnapshotListener { [weak self] snapshot, error in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if let error {
                    self.errorMessage = self.mapError(error).localizedDescription
                    return
                }
                let docs = snapshot?.documents ?? []
                self.members = docs.compactMap { try? $0.data(as: Member.self) }
            }
        }
    }

    private func unbindFamily() {
        familyListener?.remove()
        familyListener = nil
        membersListener?.remove()
        membersListener = nil
        attachedFamilyId = nil
    }

    // MARK: - Create

    func createFamily(name: String) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw FamilyFlowError.generic }
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw FamilyFlowError.generic }

        do {
            isLoading = true
            errorMessage = nil
            let inviteCode = try await uniqueInviteCode()
            let displayName = Auth.auth().currentUser?.displayName ?? "Member"

            let firestore = Firestore.firestore()
            let familyRef = firestore.collection("families").document()
            let memberRef = familyRef.collection("members").document(uid)
            let userRef = firestore.collection("users").document(uid)

            let family = Family(
                name: trimmed,
                inviteCode: inviteCode,
                createdBy: uid,
                settings: Family.Settings()
            )
            let member = Member(
                displayName: displayName,
                role: .parent,
                color: "navy"
            )

            let batch = firestore.batch()
            try batch.setData(from: family, forDocument: familyRef)
            try batch.setData(from: member, forDocument: memberRef)
            batch.setData(["currentFamilyId": familyRef.documentID],
                          forDocument: userRef,
                          merge: true)
            try await batch.commit()

            // Starter list is created after the family + member exist so the
            // todoLists rule (which checks family membership) can resolve.
            let starterList = Self.makeStarterList(creator: uid)
            let starterListRef = familyRef.collection("todoLists").document()
            do {
                let data = try Firestore.Encoder().encode(starterList)
                try await starterListRef.setData(data)
            } catch {
                // Non-critical — user can always create lists later.
            }

            optimisticallyApplyCreated(
                familyId: familyRef.documentID,
                family: family,
                memberUid: uid,
                member: member
            )
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    // MARK: - Join

    func joinFamily(inviteCode: String, as displayName: String) async throws {
        guard let uid = Auth.auth().currentUser?.uid else { throw FamilyFlowError.generic }
        let trimmedName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let canonical = canonicalizeInviteCode(inviteCode)
        guard canonical.count == Self.formattedCodeLength else {
            throw FamilyFlowError.codeNotFound
        }

        do {
            isLoading = true
            errorMessage = nil

            let firestore = Firestore.firestore()
            let snapshot = try await firestore.collection("families")
                .whereField("inviteCode", isEqualTo: canonical)
                .limit(to: 1)
                .getDocuments()
            guard let famDoc = snapshot.documents.first else { throw FamilyFlowError.codeNotFound }
            let familyRef = famDoc.reference
            let memberRef = familyRef.collection("members").document(uid)

            let existingMember = try await memberRef.getDocument()
            if existingMember.exists {
                let userRef = firestore.collection("users").document(uid)
                try await userRef.setData(["currentFamilyId": familyRef.documentID], merge: true)
                isLoading = false
                return
            }

            let membersSnap = try await familyRef.collection("members").getDocuments()
            let takenColors = Set(membersSnap.documents.compactMap { $0.data()["color"] as? String })
            let color = nextAvailableColor(taken: takenColors)
            let resolvedName = trimmedName.isEmpty
                ? (Auth.auth().currentUser?.displayName ?? "Member")
                : trimmedName

            let member = Member(
                displayName: resolvedName,
                role: .child,
                color: color
            )

            let batch = firestore.batch()
            try batch.setData(from: member, forDocument: memberRef)
            batch.setData(["currentFamilyId": familyRef.documentID],
                          forDocument: firestore.collection("users").document(uid),
                          merge: true)
            try await batch.commit()
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    // MARK: - Leave

    func leaveFamily() async throws {
        guard let uid = Auth.auth().currentUser?.uid,
              let familyId = currentFamily?.id else { throw FamilyFlowError.generic }
        do {
            isLoading = true
            errorMessage = nil
            let firestore = Firestore.firestore()
            let memberRef = firestore.collection("families")
                .document(familyId)
                .collection("members")
                .document(uid)
            let userRef = firestore.collection("users").document(uid)
            let batch = firestore.batch()
            batch.deleteDocument(memberRef)
            batch.updateData(["currentFamilyId": FieldValue.delete()], forDocument: userRef)
            try await batch.commit()
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    // MARK: - Invite codes

    static let formattedCodeLength = 7 // 6 chars + 1 hyphen
    private static let inviteAlphabet = Array("23456789ABCDEFGHJKMNPQRSTUVWXYZ")

    func generateInviteCode() -> String {
        var raw = String()
        raw.reserveCapacity(6)
        for _ in 0..<6 {
            let index = Int.random(in: 0..<Self.inviteAlphabet.count)
            raw.append(Self.inviteAlphabet[index])
        }
        let mid = raw.index(raw.startIndex, offsetBy: 3)
        return String(raw[..<mid]) + "-" + String(raw[mid...])
    }

    private func uniqueInviteCode(maxAttempts: Int = 8) async throws -> String {
        let firestore = Firestore.firestore()
        for _ in 0..<maxAttempts {
            let candidate = generateInviteCode()
            let existing = try await firestore.collection("families")
                .whereField("inviteCode", isEqualTo: candidate)
                .limit(to: 1)
                .getDocuments()
            if existing.documents.isEmpty { return candidate }
        }
        throw FamilyFlowError.generic
    }

    func canonicalizeInviteCode(_ raw: String) -> String {
        let stripped = raw.uppercased().filter { $0.isLetter || $0.isNumber }
        guard stripped.count == 6 else { return stripped }
        let mid = stripped.index(stripped.startIndex, offsetBy: 3)
        return String(stripped[..<mid]) + "-" + String(stripped[mid...])
    }

    // MARK: - Member updates

    func updateMemberColor(memberId: String, to color: String) async throws {
        guard let familyId = currentFamily?.id else { throw FamilyFlowError.generic }
        let collision = members.contains { $0.id != memberId && $0.color == color }
        guard !collision else { throw FamilyFlowError.colorTaken }

        do {
            isLoading = true
            errorMessage = nil
            let memberRef = Firestore.firestore()
                .collection("families")
                .document(familyId)
                .collection("members")
                .document(memberId)
            try await memberRef.updateData(["color": color])
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    func updateMemberRole(memberId: String, to role: Member.Role) async throws {
        guard let familyId = currentFamily?.id else { throw FamilyFlowError.generic }
        guard let target = members.first(where: { $0.id == memberId }) else {
            throw FamilyFlowError.generic
        }
        if target.role == .parent && role != .parent {
            let otherParents = members.filter { $0.id != memberId && $0.role == .parent }
            if otherParents.isEmpty { throw FamilyFlowError.lastParent }
        }

        do {
            isLoading = true
            errorMessage = nil
            let memberRef = Firestore.firestore()
                .collection("families")
                .document(familyId)
                .collection("members")
                .document(memberId)
            try await memberRef.updateData(["role": role.rawValue])
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    func updateMemberName(memberId: String, to name: String) async throws {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { throw FamilyFlowError.generic }
        guard let familyId = currentFamily?.id else { throw FamilyFlowError.generic }

        do {
            isLoading = true
            errorMessage = nil
            let memberRef = Firestore.firestore()
                .collection("families")
                .document(familyId)
                .collection("members")
                .document(memberId)
            try await memberRef.updateData(["displayName": trimmed])
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    func updateNotificationPrefs(memberId: String,
                                 to prefs: NotificationPrefs) async throws {
        guard let familyId = currentFamily?.id else { throw FamilyFlowError.generic }
        do {
            isLoading = true
            errorMessage = nil
            let memberRef = Firestore.firestore()
                .collection("families")
                .document(familyId)
                .collection("members")
                .document(memberId)
            let payload = try Firestore.Encoder().encode(prefs)
            try await memberRef.updateData(["notificationPrefs": payload])
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    func updateEmailPrefs(memberId: String, to prefs: EmailPrefs) async throws {
        guard let familyId = currentFamily?.id else { throw FamilyFlowError.generic }
        do {
            isLoading = true
            errorMessage = nil
            let memberRef = Firestore.firestore()
                .collection("families")
                .document(familyId)
                .collection("members")
                .document(memberId)
            let payload = try Firestore.Encoder().encode(prefs)
            try await memberRef.updateData(["emailPrefs": payload])
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    func assignNextAvailableColor() -> String {
        let taken = Set(members.compactMap { $0.color })
        return nextAvailableColor(taken: taken)
    }

    // MARK: - Color assignment

    private func nextAvailableColor(taken: Set<String>) -> String {
        Member.memberPalette.first { !taken.contains($0) } ?? "navy"
    }

    // MARK: - Optimistic state

    private static func makeStarterList(creator uid: String) -> TodoList {
        TodoList(
            id: nil,
            name: "Errands",
            icon: "list.bullet",
            accentColor: "navy",
            kind: .yours,
            createdBy: uid,
            assignedTo: [],
            sortOrder: 0,
            createdAt: nil,
            archived: false
        )
    }

    private func optimisticallyApplyCreated(familyId: String,
                                            family: Family,
                                            memberUid: String,
                                            member: Member) {
        var localFamily = family
        localFamily.id = familyId
        localFamily.createdAt = Date()
        currentFamily = localFamily

        var localMember = member
        localMember.id = memberUid
        localMember.joinedAt = Date()
        members = [localMember]
    }

    // MARK: - Error mapping

    private func mapError(_ error: Error) -> FamilyFlowError {
        if let mapped = error as? FamilyFlowError { return mapped }
        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain { return .network }
        return .generic
    }
}

enum FamilyFlowError: LocalizedError {
    case network
    case codeNotFound
    case alreadyMember
    case colorTaken
    case lastParent
    case generic

    var errorDescription: String? {
        switch self {
        case .network:
            return "We couldn't reach Nestara right now. Try again in a moment."
        case .codeNotFound:
            return "That invite code didn't match a circle. Try checking it once more."
        case .alreadyMember:
            return "Looks like you're already part of this circle."
        case .colorTaken:
            return "Another member already has that color. Pick a different one."
        case .lastParent:
            return "Every circle needs at least one parent. Promote someone first, then try again."
        case .generic:
            return "Something didn't quite work. Give it another try in a moment."
        }
    }
}
