import SwiftUI

struct ShopView: View {
    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(spacing: 12) {
                Text("Shop")
                    .font(.fraunces(28, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Text("Your shared shopping list.")
                    .font(.fraunces(15, weight: .light).italic())
                    .foregroundStyle(Color.slate)
            }
        }
    }
}

#Preview { ShopView() }
