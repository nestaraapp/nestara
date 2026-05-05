import SwiftUI

struct TaskCreateChooserSheet: View {
    let onLibrary: () -> Void
    let onNewTask: () -> Void

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 16) {
                header
                card(systemImage: "books.vertical",
                     title: "From your library",
                     subtitle: "Pick a saved task to assign.",
                     action: onLibrary)
                card(systemImage: "sparkles",
                     title: "New task",
                     subtitle: "Create something fresh.",
                     action: onNewTask)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 24)
            .padding(.top, 24)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("ADD A TASK")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text("How would you like to start?")
                .font(.fraunces(22, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private func card(systemImage: String,
                      title: String,
                      subtitle: String,
                      action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 16) {
                Image(systemName: systemImage)
                    .font(.system(size: 20, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                    .frame(width: 44, height: 44)
                    .background(Circle().fill(Color.surfaceCreamSoft))
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.fraunces(17, weight: .light))
                        .foregroundStyle(Color.brandNavy)
                    Text(subtitle)
                        .font(.dmSans(12))
                        .foregroundStyle(Color.slate)
                }
                Spacer(minLength: 0)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.slateSoft)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous).fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.lineSoft, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }
}
