import SwiftUI
import UIKit

struct MainTabView: View {
    enum Tab: Hashable {
        case home
        case days
        case tasks
        case lists
        case shop
    }

    @State private var selection: Tab = .home

    init() {
        Self.applyTabBarAppearance()
    }

    var body: some View {
        TabView(selection: $selection) {
            HomeView()
                .tag(Tab.home)
                .tabItem {
                    Label("Home",
                          systemImage: selection == .home ? "house.fill" : "house")
                }
            DaysView()
                .tag(Tab.days)
                .tabItem { Label("Days", systemImage: "calendar") }
            TasksView()
                .tag(Tab.tasks)
                .tabItem { Label("Tasks", systemImage: "checkmark.circle") }
            ListsView()
                .tag(Tab.lists)
                .tabItem { Label("Lists", systemImage: "list.bullet") }
            ShopView()
                .tag(Tab.shop)
                .tabItem {
                    Label("Shop",
                          systemImage: selection == .shop ? "bag.fill" : "bag")
                }
        }
        .tint(Color.brandNavy)
    }

    private static func applyTabBarAppearance() {
        let appearance = UITabBarAppearance()
        appearance.configureWithDefaultBackground()
        appearance.backgroundColor = UIColor.nestaraCream.withAlphaComponent(0.85)
        appearance.shadowColor = UIColor.nestaraLineSoft

        let tabFont = UIFont(name: "DMSans", size: 10) ?? UIFont.systemFont(ofSize: 10)
        let kern: CGFloat = 0.4

        let inactive: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.nestaraSlateSoft,
            .font: tabFont,
            .kern: kern
        ]
        let active: [NSAttributedString.Key: Any] = [
            .foregroundColor: UIColor.nestaraNavy,
            .font: tabFont,
            .kern: kern
        ]

        appearance.stackedLayoutAppearance.normal.iconColor = UIColor.nestaraSlateSoft
        appearance.stackedLayoutAppearance.normal.titleTextAttributes = inactive
        appearance.stackedLayoutAppearance.selected.iconColor = UIColor.nestaraNavy
        appearance.stackedLayoutAppearance.selected.titleTextAttributes = active

        appearance.inlineLayoutAppearance.normal.iconColor = UIColor.nestaraSlateSoft
        appearance.inlineLayoutAppearance.normal.titleTextAttributes = inactive
        appearance.inlineLayoutAppearance.selected.iconColor = UIColor.nestaraNavy
        appearance.inlineLayoutAppearance.selected.titleTextAttributes = active

        UITabBar.appearance().standardAppearance = appearance
        UITabBar.appearance().scrollEdgeAppearance = appearance
    }
}

extension UIColor {
    static let nestaraNavy = UIColor(red: 0x1F / 255, green: 0x32 / 255, blue: 0x47 / 255, alpha: 1)
    static let nestaraCream = UIColor(red: 0xFA / 255, green: 0xF6 / 255, blue: 0xED / 255, alpha: 1)
    static let nestaraLineSoft = UIColor(red: 0xEF / 255, green: 0xE6 / 255, blue: 0xCF / 255, alpha: 1)
    static let nestaraSlateSoft = UIColor(red: 0x9C / 255, green: 0xA3 / 255, blue: 0xAC / 255, alpha: 1)
}
