import SwiftUI

struct OnboardingCard: View {
    let title: String
    let subtitle: String
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(alignment: .center, spacing: 16) {
                VStack(alignment: .leading, spacing: 8) {
                    Text(title)
                        .font(.fraunces(20, weight: .light))
                        .foregroundStyle(Color.brandNavy)
                    Text(subtitle)
                        .font(.dmSans(14))
                        .foregroundStyle(Color.slate)
                        .multilineTextAlignment(.leading)
                }
                Spacer(minLength: 12)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.slateSoft)
            }
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.surfacePaper)
                    .shadow(color: Color.brandNavy.opacity(0.05), radius: 14, x: 0, y: 6)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    VStack(spacing: 14) {
        OnboardingCard(
            title: "Create a new circle",
            subtitle: "Start fresh and invite the rest later.",
            action: {}
        )
        OnboardingCard(
            title: "Join an existing circle",
            subtitle: "You'll need a 6-character invite code.",
            action: {}
        )
    }
    .padding(24)
    .background(Color.brandCream)
}
