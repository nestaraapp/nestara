import SwiftUI

struct OnboardingView: View {
    enum Destination: Hashable {
        case create
        case join
    }

    @State private var path: [Destination] = []

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Color.brandCream.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.top, 24)
                        .padding(.bottom, 36)
                    cards
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 28)
                .padding(.top, 16)
            }
            .navigationDestination(for: Destination.self) { destination in
                switch destination {
                case .create:
                    CreateFamilyView()
                case .join:
                    JoinFamilyView()
                }
            }
        }
        .tint(Color.brandNavy)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 12) {
            (Text("Welcome to ")
                .font(.fraunces(32, weight: .light))
                .foregroundColor(Color.brandNavy)
             + Text.nestaraWordmark(size: 32)
             + Text(".")
                .font(.fraunces(32, weight: .light))
                .foregroundColor(Color.brandNavy))
            Text("Let's set up your circle.")
                .font(.fraunces(18, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
    }

    private var cards: some View {
        VStack(spacing: 14) {
            OnboardingCard(
                title: "Create a new circle",
                subtitle: "Start fresh and invite the rest later."
            ) {
                path.append(.create)
            }
            OnboardingCard(
                title: "Join an existing circle",
                subtitle: "You'll need a 6-character invite code."
            ) {
                path.append(.join)
            }
        }
    }
}

#Preview {
    OnboardingView()
}
