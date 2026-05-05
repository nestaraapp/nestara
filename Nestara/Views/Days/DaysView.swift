import SwiftUI

struct DaysView: View {
    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(spacing: 12) {
                Text("Days")
                    .font(.fraunces(28, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Text("Your calendar lives here.")
                    .font(.fraunces(15, weight: .light).italic())
                    .foregroundStyle(Color.slate)
            }
        }
    }
}

#Preview { DaysView() }
