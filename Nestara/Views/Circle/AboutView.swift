import SwiftUI

struct AboutView: View {
    private var versionString: String {
        let version = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "—"
        let build = Bundle.main.infoDictionary?["CFBundleVersion"] as? String ?? "—"
        return "\(version) (\(build))"
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            VStack(alignment: .leading, spacing: 22) {
                wordmark
                tagline
                versionBlock
                Spacer(minLength: 0)
                footer
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 20)
        }
        .navigationTitle("About")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var wordmark: some View {
        Text("Nestara")
            .font(.fraunces(48, weight: .light))
            .foregroundStyle(Color.brandNavy)
    }

    private var tagline: some View {
        Text("Where home life flows.")
            .font(.fraunces(17, weight: .light).italic())
            .foregroundStyle(Color.slate)
    }

    private var versionBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("VERSION")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text(versionString)
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private var footer: some View {
        Text("Made with care for households.")
            .font(.dmSans(12))
            .foregroundStyle(Color.slateSoft)
            .frame(maxWidth: .infinity, alignment: .center)
    }
}
