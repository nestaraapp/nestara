import SwiftUI

extension Color {
    init(hex: UInt) {
        let red = Double((hex >> 16) & 0xFF) / 255.0
        let green = Double((hex >> 8) & 0xFF) / 255.0
        let blue = Double(hex & 0xFF) / 255.0
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: 1)
    }

    // Foundation
    static let brandNavy  = Color(hex: 0x1F3247)
    static let brandCream = Color(hex: 0xFAF6ED)
    static let brandGold  = Color(hex: 0xC99A4F)
    static let brandSage  = Color(hex: 0x8FA68B)
    static let brandClay  = Color(hex: 0xB66256)

    // Tints
    static let surfacePaper      = Color(hex: 0xFFFCF5)
    static let surfaceCreamSoft  = Color(hex: 0xF4ECDA)
    static let goldPale          = Color(hex: 0xF2E2C0)
    static let line              = Color(hex: 0xE5DBC5)
    static let lineSoft          = Color(hex: 0xEFE6CF)
    static let slate             = Color(hex: 0x6E7681)
    static let slateSoft         = Color(hex: 0x9CA3AC)

    // Member palette
    static let memberNavy        = Color(hex: 0x1F3247)
    static let memberSage        = Color(hex: 0x8FA68B)
    static let memberTeal        = Color(hex: 0x4F7D7D)
    static let memberTerracotta  = Color(hex: 0xC58463)
    static let memberPlum        = Color(hex: 0x7B5C7E)
    static let memberSlateBlue   = Color(hex: 0x6B7E94)
    static let memberRose        = Color(hex: 0xB07D7B)
    static let memberOlive       = Color(hex: 0x857C56)

    static func member(_ token: String) -> Color {
        switch token {
        case "navy":       return .memberNavy
        case "sage":       return .memberSage
        case "teal":       return .memberTeal
        case "terracotta": return .memberTerracotta
        case "plum":       return .memberPlum
        case "slateBlue":  return .memberSlateBlue
        case "rose":       return .memberRose
        case "olive":      return .memberOlive
        default:           return .memberNavy
        }
    }
}
