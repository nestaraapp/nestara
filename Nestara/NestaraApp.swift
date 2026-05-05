//
//  NestaraApp.swift
//  Nestara
//
//  Created by SonicGoo on 5/4/26.
//

import SwiftUI
import UIKit
import FirebaseCore

@main
struct NestaraApp: App {
    init() {
        FirebaseApp.configure()
        print(UIFont.familyNames.filter { $0.contains("Fraunces") || $0.contains("DM Sans") })
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
