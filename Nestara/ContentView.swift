//
//  ContentView.swift
//  Nestara
//
//  Created by SonicGoo on 5/4/26.
//

import SwiftUI

struct ContentView: View {
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var todos = TodoListService.shared
    @State private var badgeNotifications = BadgeNotificationCenter.shared

    private var memberIdsKey: String {
        family.members.compactMap { $0.id }.sorted().joined(separator: ",")
    }

    private var listIdsKey: String {
        todos.lists.compactMap { $0.id }.joined(separator: ",")
    }

    var body: some View {
        Group {
            if auth.currentUser != nil {
                if !family.isReady {
                    Color.brandCream.ignoresSafeArea()
                } else if family.currentFamily != nil {
                    MainTabView()
                } else {
                    OnboardingView()
                }
            } else {
                WelcomeView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: auth.currentUser)
        .animation(.easeInOut(duration: 0.25), value: family.currentFamily)
        .overlay {
            if let badge = badgeNotifications.pendingUnlock {
                BadgeUnlockView(badge: badge,
                                onDismiss: { badgeNotifications.dismiss() })
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: 0.3), value: badgeNotifications.pendingUnlock)
        .task(id: auth.currentUser?.id) {
            if let id = auth.currentUser?.id {
                await family.attach(uid: id)
            } else {
                family.detach()
            }
        }
        .task(id: family.currentFamily?.id) {
            if let familyId = family.currentFamily?.id {
                ActivityService.shared.startListening(familyId: familyId)
                TodoListService.shared.startListening(familyId: familyId)
                ShoppingService.shared.startListening(familyId: familyId)
                ChoreService.shared.startListening(familyId: familyId)
                await RecognitionService.shared.evaluateOwnStreakOnAppOpen()
            } else {
                ActivityService.shared.stopListening()
                TodoListService.shared.stopListening()
                ShoppingService.shared.stopListening()
                ChoreService.shared.stopListening()
                EventService.shared.stopListening()
                BadgeService.shared.stopListening()
            }
        }
        .task(id: family.currentFamily?.id.map { $0 + "|" + memberIdsKey } ?? "") {
            if let familyId = family.currentFamily?.id, !family.members.isEmpty {
                BadgeService.shared.startListening(
                    familyId: familyId,
                    memberIds: family.members.compactMap { $0.id }
                )
            }
        }
        .task(id: listIdsKey) {
            for list in todos.lists {
                if let id = list.id { todos.startListeningItems(listId: id) }
            }
        }
    }
}

#Preview {
    ContentView()
}
