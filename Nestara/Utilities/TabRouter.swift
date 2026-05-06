import Foundation

enum NestaraTab: Hashable {
    case home
    case days
    case tasks
    case lists
    case shop
}

@Observable
@MainActor
final class TabRouter {
    static let shared = TabRouter()

    var selection: NestaraTab = .home
    var openTasksChooser: Bool = false
    var focusShopInput: Bool = false

    private init() {}
}
