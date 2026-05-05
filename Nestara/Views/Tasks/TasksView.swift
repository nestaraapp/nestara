import SwiftUI

struct TasksView: View {
    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            VStack(spacing: 12) {
                Text("Tasks")
                    .font(.fraunces(28, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Text("Recurring chores and points.")
                    .font(.fraunces(15, weight: .light).italic())
                    .foregroundStyle(Color.slate)
            }
        }
    }
}

#Preview { TasksView() }
