import SwiftUI

struct PrivacyView: View {
    private static let privacyURL = URL(string: "https://nestaraapp.github.io/nestara-privacy/")

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    paragraph(
                        "Nestara stores only what your household needs to coordinate: the events, "
                        + "tasks, lists, shopping, and recognition you put in. Your data lives in "
                        + "your private circle."
                    )
                    paragraph(
                        "We don't sell your information. We don't share it with advertisers. "
                        + "The only third parties we lean on are the ones we need to run the app "
                        + "— Firebase for storage and auth, and Resend for email."
                    )
                    paragraph(
                        "You can export or delete your circle's data at any time by leaving the "
                        + "circle from Profile → Circle."
                    )
                    if let url = Self.privacyURL {
                        Link(destination: url) {
                            HStack(spacing: 8) {
                                Text("Read the full policy")
                                    .font(.dmSans(13, weight: .medium))
                                    .foregroundStyle(Color.brandNavy)
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 11, weight: .medium))
                                    .foregroundStyle(Color.brandNavy)
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 12)
                            .background(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .stroke(Color.line, lineWidth: 1)
                            )
                        }
                        .padding(.top, 6)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }
        }
        .navigationTitle("Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("PRIVACY")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text("How we treat your home's information.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(14))
            .foregroundStyle(Color.slate)
            .lineSpacing(4)
    }
}
