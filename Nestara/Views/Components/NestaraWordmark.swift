import SwiftUI

extension Text {
    /// Renders "Nestara" with "Nest" in navy regular and "ara" in italic gold —
    /// a small moment baked into the wordmark wherever it appears.
    static func nestaraWordmark(size: CGFloat, weight: Font.Weight = .light) -> Text {
        Text("Nest")
            .font(.fraunces(size, weight: weight))
            .foregroundColor(Color.brandNavy)
        + Text("ara")
            .font(.fraunces(size, weight: weight).italic())
            .foregroundColor(Color.brandGold)
    }
}
