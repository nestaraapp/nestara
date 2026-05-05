import SwiftUI

struct HomeView: View {
    enum Route: Hashable {
        case circle
        case recognition
        case settings
    }

    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var path: [Route] = []
    @State private var showProfile = false

    private var currentMember: Member? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Color.brandCream.ignoresSafeArea()

                VStack(alignment: .leading, spacing: 32) {
                    topBar
                    greetingBlock
                    Spacer(minLength: 0)
                }
                .padding(.horizontal, 28)
                .padding(.top, 8)
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .circle:
                    CircleView()
                case .recognition:
                    placeholderView(title: "Recognition",
                                    subtitle: "Points and badges arrive in a later step.")
                case .settings:
                    placeholderView(title: "Settings",
                                    subtitle: "Family settings will live here.")
                }
            }
        }
        .tint(Color.brandNavy)
        .sheet(isPresented: $showProfile) {
            ProfileMenuView { destination in
                showProfile = false
                Task {
                    try? await Task.sleep(for: .milliseconds(220))
                    path.append(destination)
                }
            }
            .presentationDetents([.medium, .large])
            .presentationDragIndicator(.visible)
        }
    }

    private var topBar: some View {
        HStack {
            Spacer()
            Button { showProfile = true } label: {
                if let member = currentMember {
                    AvatarView(member: member, size: .medium)
                } else {
                    AvatarView(initial: "?", color: Color.brandNavy, size: .medium)
                }
            }
            .buttonStyle(.plain)
        }
    }

    private var greetingBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(timeOfDayGreeting)
                .font(.fraunces(15, weight: .light).italic())
                .foregroundStyle(Color.slate)
            Text("Your home is in flow.")
                .font(.fraunces(28, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private var timeOfDayGreeting: String {
        let hour = Calendar.current.component(.hour, from: Date())
        let trimmed = currentMember?.displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        let firstName = trimmed?.split(separator: " ").first.map(String.init) ?? "there"
        switch hour {
        case 5..<12: return "Good morning, \(firstName)."
        case 12..<17: return "Good afternoon, \(firstName)."
        case 17..<22: return "Good evening, \(firstName)."
        default: return "Hello, \(firstName)."
        }
    }

    private func placeholderView(title: String, subtitle: String) -> some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            VStack(spacing: 12) {
                Text(title)
                    .font(.fraunces(28, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Text(subtitle)
                    .font(.fraunces(15, weight: .light).italic())
                    .foregroundStyle(Color.slate)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }
}

#Preview { HomeView() }
