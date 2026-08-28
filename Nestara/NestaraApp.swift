//
//  NestaraApp.swift
//  Nestara
//
//  Created by SonicGoo on 5/4/26.
//

import SwiftUI
import UIKit

@main
struct NestaraApp: App {
    @UIApplicationDelegateAdaptor(NestaraAppDelegate.self) private var appDelegate

    var body: some Scene {
        WindowGroup {
            ContentView()
                .onOpenURL { url in
                    guard url.scheme == "nestara", url.host == "home" else { return }
                    TabRouter.shared.selection = .home
                }
        }
    }
}
