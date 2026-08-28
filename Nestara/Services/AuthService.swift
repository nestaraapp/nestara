import Foundation
import AuthenticationServices
import CryptoKit
import UIKit
import FirebaseAuth
import FirebaseFirestore

@Observable
final class AuthService {
    static let shared = AuthService()

    var currentUser: User?
    var isLoading: Bool = false
    var errorMessage: String?

    private var authStateHandle: AuthStateDidChangeListenerHandle?
    private var currentAppleNonce: String?
    private var pendingAppleFullName: PersonNameComponents?

    private init() {
        authStateHandle = Auth.auth().addStateDidChangeListener { [weak self] _, fbUser in
            Task { @MainActor [weak self] in
                guard let self else { return }
                self.currentUser = fbUser.map(Self.makeUser(from:))
            }
        }
    }

    deinit {
        if let handle = authStateHandle {
            Auth.auth().removeStateDidChangeListener(handle)
        }
    }

    // MARK: - Apple

    func signInWithApple() async throws {
        let provider = ASAuthorizationAppleIDProvider()
        let request = provider.createRequest()
        prepareAppleRequest(request)
        let controller = ASAuthorizationController(authorizationRequests: [request])
        let coordinator = AppleSignInCoordinator()
        do {
            isLoading = true
            errorMessage = nil
            let authorization = try await coordinator.run(controller)
            try await processAppleAuthorization(authorization)
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapAppleError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    func prepareAppleRequest(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = Self.randomNonceString()
        currentAppleNonce = nonce
        request.requestedScopes = [.fullName, .email]
        request.nonce = Self.sha256(nonce)
    }

    func handleAppleCompletion(_ result: Result<ASAuthorization, Error>) async throws {
        do {
            isLoading = true
            errorMessage = nil
            switch result {
            case .success(let authorization):
                try await processAppleAuthorization(authorization)
            case .failure(let error):
                throw error
            }
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapAppleError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    private func processAppleAuthorization(_ authorization: ASAuthorization) async throws {
        guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
              let identityTokenData = credential.identityToken,
              let identityToken = String(data: identityTokenData, encoding: .utf8),
              let nonce = currentAppleNonce else {
            throw AuthFlowError.generic
        }
        let firebaseCredential = OAuthProvider.appleCredential(
            withIDToken: identityToken,
            rawNonce: nonce,
            fullName: credential.fullName
        )
        let result = try await Auth.auth().signIn(with: firebaseCredential)
        let displayName = composeDisplayName(from: credential.fullName) ?? result.user.displayName
        if let displayName, displayName != result.user.displayName {
            let change = result.user.createProfileChangeRequest()
            change.displayName = displayName
            try? await change.commitChanges()
        }
        try await upsertUserDocument(
            uid: result.user.uid,
            displayName: displayName,
            email: credential.email ?? result.user.email,
            photoURL: result.user.photoURL?.absoluteString
        )
        currentAppleNonce = nil
    }

    // MARK: - Email

    func signUpWithEmail(email: String, password: String, displayName: String) async throws {
        do {
            isLoading = true
            errorMessage = nil
            let result = try await Auth.auth().createUser(withEmail: email, password: password)
            let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty {
                let change = result.user.createProfileChangeRequest()
                change.displayName = trimmed
                try? await change.commitChanges()
            }
            try await upsertUserDocument(
                uid: result.user.uid,
                displayName: trimmed.isEmpty ? nil : trimmed,
                email: result.user.email,
                photoURL: result.user.photoURL?.absoluteString
            )
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapAuthError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    func signInWithEmail(email: String, password: String) async throws {
        do {
            isLoading = true
            errorMessage = nil
            let result = try await Auth.auth().signIn(withEmail: email, password: password)
            try await upsertUserDocument(
                uid: result.user.uid,
                displayName: result.user.displayName,
                email: result.user.email,
                photoURL: result.user.photoURL?.absoluteString
            )
            isLoading = false
        } catch {
            isLoading = false
            let mapped = mapAuthError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    // MARK: - Sign out

    func signOut() throws {
        do {
            try Auth.auth().signOut()
            errorMessage = nil
            Task { @MainActor in WidgetSnapshotService.shared.clear() }
        } catch {
            let mapped = mapAuthError(error)
            errorMessage = mapped.localizedDescription
            throw mapped
        }
    }

    // MARK: - Firestore

    private func upsertUserDocument(uid: String,
                                    displayName: String?,
                                    email: String?,
                                    photoURL: String?) async throws {
        let docRef = Firestore.firestore().collection("users").document(uid)
        let snapshot = try await docRef.getDocument()
        var data: [String: Any] = [:]
        if let displayName { data["displayName"] = displayName }
        if let email { data["email"] = email }
        if let photoURL { data["photoURL"] = photoURL }
        if snapshot.exists {
            guard !data.isEmpty else { return }
            try await docRef.updateData(data)
        } else {
            data["createdAt"] = FieldValue.serverTimestamp()
            try await docRef.setData(data)
        }
    }

    // MARK: - Helpers

    private func composeDisplayName(from components: PersonNameComponents?) -> String? {
        guard let components else { return nil }
        let formatter = PersonNameComponentsFormatter()
        formatter.style = .default
        let formatted = formatter.string(from: components).trimmingCharacters(in: .whitespacesAndNewlines)
        return formatted.isEmpty ? nil : formatted
    }

    private static func makeUser(from fbUser: FirebaseAuth.User) -> User {
        User(
            id: fbUser.uid,
            displayName: fbUser.displayName,
            email: fbUser.email,
            photoURL: fbUser.photoURL?.absoluteString,
            createdAt: nil
        )
    }

    // MARK: - Nonce

    private static func randomNonceString(length: Int = 32) -> String {
        precondition(length > 0)
        var randomBytes = [UInt8](repeating: 0, count: length)
        let status = SecRandomCopyBytes(kSecRandomDefault, randomBytes.count, &randomBytes)
        if status != errSecSuccess {
            fatalError("Unable to generate nonce. SecRandomCopyBytes failed with status \(status)")
        }
        let charset: [Character] =
            Array("0123456789ABCDEFGHIJKLMNOPQRSTUVXYZabcdefghijklmnopqrstuvwxyz-._")
        return String(randomBytes.map { charset[Int($0) % charset.count] })
    }

    private static func sha256(_ input: String) -> String {
        let data = Data(input.utf8)
        let hashed = SHA256.hash(data: data)
        return hashed.map { String(format: "%02x", $0) }.joined()
    }

    // MARK: - Error mapping

    private func mapAuthError(_ error: Error) -> AuthFlowError {
        let nsError = error as NSError
        guard nsError.domain == AuthErrorDomain,
              let code = AuthErrorCode(rawValue: nsError.code) else {
            return .generic
        }
        switch code {
        case .networkError:
            return .network
        case .wrongPassword, .invalidCredential, .userNotFound, .invalidEmail:
            return .invalidCredentials
        case .emailAlreadyInUse:
            return .emailInUse
        case .weakPassword:
            return .weakPassword
        default:
            return .generic
        }
    }

    private func mapAppleError(_ error: Error) -> AuthFlowError {
        if let asError = error as? ASAuthorizationError {
            return asError.code == .canceled ? .canceled : .generic
        }
        return mapAuthError(error)
    }
}

enum AuthFlowError: LocalizedError {
    case network
    case invalidCredentials
    case emailInUse
    case weakPassword
    case canceled
    case generic

    var errorDescription: String? {
        switch self {
        case .network:
            return "We couldn't reach Nestara right now. Try again in a moment."
        case .invalidCredentials:
            return "That email and password don't match. Want to try again?"
        case .emailInUse:
            return "Looks like you already have an account with this email. Sign in instead?"
        case .weakPassword:
            return "That password is a little short. Try one with at least six characters."
        case .canceled:
            return ""
        case .generic:
            return "Something didn't quite work. Give it another try in a moment."
        }
    }
}

@MainActor
private final class AppleSignInCoordinator: NSObject {
    private var continuation: CheckedContinuation<ASAuthorization, Error>?

    func run(_ controller: ASAuthorizationController) async throws -> ASAuthorization {
        try await withCheckedThrowingContinuation { cont in
            self.continuation = cont
            controller.delegate = self
            controller.presentationContextProvider = self
            controller.performRequests()
        }
    }
}

extension AppleSignInCoordinator: ASAuthorizationControllerDelegate {
    nonisolated func authorizationController(controller: ASAuthorizationController,
                                             didCompleteWithAuthorization authorization: ASAuthorization) {
        Task { @MainActor in
            self.continuation?.resume(returning: authorization)
            self.continuation = nil
        }
    }

    nonisolated func authorizationController(controller: ASAuthorizationController,
                                             didCompleteWithError error: Error) {
        Task { @MainActor in
            self.continuation?.resume(throwing: error)
            self.continuation = nil
        }
    }
}

extension AppleSignInCoordinator: ASAuthorizationControllerPresentationContextProviding {
    nonisolated func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        MainActor.assumeIsolated {
            UIApplication.shared.connectedScenes
                .compactMap { $0 as? UIWindowScene }
                .flatMap(\.windows)
                .first(where: \.isKeyWindow) ?? ASPresentationAnchor()
        }
    }
}
