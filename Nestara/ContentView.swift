//
//  ContentView.swift
//  Nestara
//
//  Created by SonicGoo on 5/4/26.
//

import SwiftUI

struct ContentView: View {
    @State private var auth = AuthService.shared

    var body: some View {
        Group {
            if let user = auth.currentUser {
                MainTabPlaceholder(user: user)
            } else {
                WelcomeView()
            }
        }
        .animation(.easeInOut(duration: 0.25), value: auth.currentUser)
    }
}

#Preview {
    ContentView()
}
