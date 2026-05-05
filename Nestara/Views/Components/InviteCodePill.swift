import SwiftUI
import UIKit

struct InviteCodePill: View {
    let code: String

    @State private var copied: Bool = false

    var body: some View {
        Button {
            UIPasteboard.general.string = code
            withAnimation(.easeInOut(duration: 0.18)) { copied = true }
            Task {
                try? await Task.sleep(for: .seconds(1.4))
                withAnimation(.easeInOut(duration: 0.18)) { copied = false }
            }
        } label: {
            HStack(spacing: 10) {
                Image(systemName: copied ? "checkmark" : "doc.on.doc")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.brandGold)
                Text(copied ? "Copied" : code)
                    .font(.fraunces(16, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                    .tracking(copied ? 0 : 1.2)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(
                Capsule().fill(Color.surfacePaper)
            )
            .overlay(
                Capsule().stroke(Color.brandGold.opacity(0.45), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Invite code \(code). Tap to copy.")
    }
}

#Preview {
    InviteCodePill(code: "H8K-M2P")
        .padding()
        .background(Color.brandCream)
}
