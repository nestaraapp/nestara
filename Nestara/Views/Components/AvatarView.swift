import SwiftUI

struct AvatarView: View {
    enum Size {
        case small
        case medium
        case large

        var dimension: CGFloat {
            switch self {
            case .small: return 28
            case .medium: return 44
            case .large: return 72
            }
        }

        var fontSize: CGFloat {
            switch self {
            case .small: return 12
            case .medium: return 17
            case .large: return 26
            }
        }
    }

    let initial: String
    let color: Color
    var size: Size = .medium

    init(initial: String, color: Color, size: Size = .medium) {
        self.initial = initial
        self.color = color
        self.size = size
    }

    init(member: Member, size: Size = .medium) {
        let trimmed = member.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let firstChar = trimmed.first.map { String($0).uppercased() } ?? "?"
        self.initial = firstChar
        self.color = Color.member(member.color)
        self.size = size
    }

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size.dimension, height: size.dimension)
            .overlay(
                Text(initial)
                    .font(.fraunces(size.fontSize, weight: .medium))
                    .foregroundStyle(Color.brandCream)
            )
    }
}

#Preview {
    HStack(spacing: 16) {
        AvatarView(initial: "E", color: Color.memberNavy, size: .small)
        AvatarView(initial: "S", color: Color.memberSage, size: .medium)
        AvatarView(initial: "T", color: Color.memberTerracotta, size: .large)
    }
    .padding()
    .background(Color.brandCream)
}
