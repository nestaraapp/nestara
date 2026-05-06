import SwiftUI

struct StreakBadgeView: View {
    let streak: Int

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "flame.fill")
                .font(.system(size: 10))
                .foregroundStyle(Color.brandGold)
            Text("\(streak)")
                .font(.fraunces(11, weight: .medium))
                .foregroundStyle(Color.brandGold)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(Capsule().fill(Color.surfaceCreamSoft))
        .overlay(Capsule().stroke(Color.brandGold.opacity(0.3), lineWidth: 1))
    }
}

#Preview {
    HStack { StreakBadgeView(streak: 7) }
        .padding()
        .background(Color.brandCream)
}
