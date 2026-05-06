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
                await RecognitionService.shared.evaluateOwnStreakOnAppOpen()
            } else {
                ActivityService.shared.stopListening()
            }
        }
    }
}

#Preview {
    ContentView()
}
