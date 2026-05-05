import Foundation

@Observable
final class GoogleCalendarSync {
    static let shared = GoogleCalendarSync()

    enum AccessState: Equatable {
        case unconfigured  // GoogleSignIn package or GIDClientID not present yet
        case signedOut
        case signedIn(email: String)
    }

    enum SyncError: LocalizedError {
        case unconfigured
        case signInRequired

        var errorDescription: String? {
            switch self {
            case .unconfigured:
                return "Google Calendar isn't ready yet. We're finishing the setup."
            case .signInRequired:
                return "Sign in with Google before syncing."
            }
        }
    }

    var accessState: AccessState = .unconfigured
    var isSyncing: Bool = false
    var lastSync: Date?

    private static let tokenAccount = "google.calendar.accessToken"
    private static let refreshTokenAccount = "google.calendar.refreshToken"

    private init() {
        loadLastSync()
        accessState = .unconfigured
    }

    // MARK: - Sign in (stub)

    func signIn() async throws {
        throw SyncError.unconfigured
    }

    func signOut() {
        Keychain.remove(Self.tokenAccount)
        Keychain.remove(Self.refreshTokenAccount)
        accessState = .signedOut
    }

    // MARK: - Sync (stub)

    func syncCalendars(familyId: String, memberId: String) async throws {
        throw SyncError.unconfigured
    }

    // MARK: - Persistence

    private func loadLastSync() {
        let key = "nestara.google.lastSync.global"
        let value = UserDefaults.standard.double(forKey: key)
        if value > 0 { lastSync = Date(timeIntervalSince1970: value) }
    }
}
