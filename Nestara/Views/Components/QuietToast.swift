import SwiftUI

/// A small, calm confirmation that sits above the content for a moment.
struct QuietToast: View {
    let message: String

    var body: some View {
        Text(message)
            .font(.dmSans(13))
            .foregroundStyle(Color.brandNavy)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(Capsule().fill(Color.surfacePaper))
            .overlay(Capsule().stroke(Color.line, lineWidth: 1))
            .shadow(color: Color.brandNavy.opacity(0.08), radius: 6, y: 2)
    }
}

#Preview {
    QuietToast(message: "Reminder on its way.")
        .padding()
        .background(Color.brandCream)
}
