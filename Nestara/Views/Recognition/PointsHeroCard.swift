import SwiftUI

struct PointsHeroCard: View {
    let monthLabel: String
    let points: Int
    let streak: Int

    var body: some View {
        ZStack {
            background
            content
            if streak > 0 { streakChip }
        }
        .frame(maxWidth: .infinity, minHeight: 180)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
    }

    private var background: some View {
        ZStack {
            LinearGradient(
                colors: [Color.brandNavy, Color(hex: 0x2A4263)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            RadialGradient(
                colors: [Color.goldPale.opacity(0.4), Color.clear],
                center: .topTrailing,
                startRadius: 8,
                endRadius: 220
            )
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("YOUR POINTS")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold.opacity(0.9))
            Text("\(points)")
                .font(.fraunces(56, weight: .light))
                .foregroundStyle(Color.brandCream)
            Text(monthLabel.lowercased() == "" ? "earned this month" : "earned \(monthLabel)")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.brandGold.opacity(0.85))
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
    }

    private var streakChip: some View {
        HStack(spacing: 6) {
            Image(systemName: "flame.fill")
                .font(.system(size: 11))
                .foregroundStyle(Color.brandGold)
            Text("\(streak)-day streak")
                .font(.dmSans(12, weight: .medium))
                .foregroundStyle(Color.brandCream)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(
            Capsule().fill(Color.white.opacity(0.12))
        )
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
    }
}

#Preview {
    PointsHeroCard(monthLabel: "this month", points: 42, streak: 5)
        .padding()
        .background(Color.brandCream)
}
