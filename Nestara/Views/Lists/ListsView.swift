import SwiftUI

struct ListsView: View {
    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(spacing: 12) {
                Text("Lists")
                    .font(.fraunces(28, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Text("To-dos and shared lists.")
                    .font(.fraunces(15, weight: .light).italic())
                    .foregroundStyle(Color.slate)
            }
        }
    }
}

#Preview { ListsView() }
