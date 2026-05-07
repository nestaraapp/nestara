import Foundation
import UIKit
import UserNotifications
import FirebaseAuth
import FirebaseFirestore
import FirebaseMessaging

@MainActor
@Observable
final class NotificationService: NSObject {
    static let shared = NotificationService()

    enum AuthorizationState {
        case unknown
        case granted
        case denied
        case provisional
    }

    enum PendingDeepLink: Equatable {
        case tasks
        case lists
        case recognition
        case circle
    }

    var authorization: AuthorizationState = .unknown
    var pendingDeepLink: PendingDeepLink?

    private var registeredToken: String?

    override private init() { super.init() }

    func bootstrap() {
        UNUserNotificationCenter.current().delegate = self
        Messaging.messaging().delegate = self
        Task { await refreshAuthorizationState() }
    }

    func requestPermissionIfNeeded() async {
        await refreshAuthorizationState()
        if authorization != .unknown { return }
        do {
            let granted = try await UNUserNotificationCenter.current()
                .requestAuthorization(options: [.alert, .badge, .sound, .provisional])
            authorization = granted ? .granted : .denied
            if granted {
                UIApplication.shared.registerForRemoteNotifications()
            }
        } catch {
            authorization = .denied
        }
    }

    func refreshAuthorizationState() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        switch settings.authorizationStatus {
        case .authorized:
            authorization = .granted
            UIApplication.shared.registerForRemoteNotifications()
        case .denied:
            authorization = .denied
        case .provisional:
            authorization = .provisional
            UIApplication.shared.registerForRemoteNotifications()
        case .ephemeral, .notDetermined:
            authorization = .unknown
        @unknown default:
            authorization = .unknown
        }
    }

    func storeToken(_ token: String) async {
        if registeredToken == token { return }
        registeredToken = token
        guard let uid = Auth.auth().currentUser?.uid,
              let familyId = FamilyService.shared.currentFamily?.id else { return }
        let memberRef = Firestore.firestore()
            .collection("families/\(familyId)/members")
            .document(uid)
        try? await memberRef.updateData([
            "deviceTokens": FieldValue.arrayUnion([token])
        ])
    }

    func removeStoredTokenOnSignOut() async {
        guard let token = registeredToken else { return }
        registeredToken = nil
        guard let uid = Auth.auth().currentUser?.uid,
              let familyId = FamilyService.shared.currentFamily?.id else { return }
        let memberRef = Firestore.firestore()
            .collection("families/\(familyId)/members")
            .document(uid)
        try? await memberRef.updateData([
            "deviceTokens": FieldValue.arrayRemove([token])
        ])
    }

    func consumeDeepLink() -> PendingDeepLink? {
        let pending = pendingDeepLink
        pendingDeepLink = nil
        return pending
    }

    fileprivate func resolveDeepLink(from userInfo: [AnyHashable: Any]) {
        let type = userInfo["type"] as? String
        switch type {
        case "chore":
            pendingDeepLink = .tasks
        case "list":
            pendingDeepLink = .lists
        case "badge":
            pendingDeepLink = .recognition
        case "welcome":
            pendingDeepLink = .circle
        default:
            return
        }
    }
}

extension NotificationService: UNUserNotificationCenterDelegate {
    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                willPresent notification: UNNotification) async
    -> UNNotificationPresentationOptions {
        [.banner, .sound, .badge]
    }

    func userNotificationCenter(_ center: UNUserNotificationCenter,
                                didReceive response: UNNotificationResponse) async {
        let userInfo = response.notification.request.content.userInfo
        resolveDeepLink(from: userInfo)
    }
}

extension NotificationService: MessagingDelegate {
    nonisolated func messaging(_ messaging: Messaging,
                               didReceiveRegistrationToken fcmToken: String?) {
        guard let token = fcmToken else { return }
        Task { @MainActor [weak self] in
            await self?.storeToken(token)
        }
    }
}
