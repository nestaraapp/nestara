import SwiftUI

struct TaskCompletionToast: View {
    let pointsAwarded: Int

    var body: some View {
        Text("+\(pointsAwarded) points.")
            .font(.fraunces(14, weight: .medium))
            .foregroundStyle(Color.brandGold)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Capsule().fill(Color.surfacePaper))
            .overlay(Capsule().stroke(Color.line, lineWidth: 1))
            .shadow(color: Color.brandNavy.opacity(0.08), radius: 6, y: 2)
    }
}
