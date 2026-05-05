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
            if let user = auth.currentUser {
                if !family.isReady {
                    Color.brandCream.ignoresSafeArea()
                } else if let currentFamily = family.currentFamily {
                    MainTabPlaceholder(user: user, family: currentFamily)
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
    }
}

#Preview {
    ContentView()
}
