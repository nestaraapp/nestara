import SwiftUI

struct AppSettingsView: View {
    let onOpenNotifications: () -> Void
    let onOpenPrivacy: () -> Void
    let onOpenAbout: () -> Void

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    intro
                    sectionCard {
                        row(icon: "bell", label: "Notifications", action: onOpenNotifications)
                        Divider().background(Color.lineSoft)
                        row(icon: "lock", label: "Privacy", action: onOpenPrivacy)
                        Divider().background(Color.lineSoft)
                        row(icon: "info.circle", label: "About Nestara", action: onOpenAbout)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }
        }
        .navigationTitle("App settings")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var intro: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("APP SETTINGS")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text("A few small choices about how Nestara reaches you.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private func row(icon: String, label: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 14) {
                Image(systemName: icon)
                    .font(.system(size: 14))
                    .foregroundStyle(Color.brandNavy)
                    .frame(width: 24, alignment: .center)
                Text(label)
                    .font(.dmSans(15))
                    .foregroundStyle(Color.brandNavy)
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.slateSoft)
            }
            .padding(.vertical, 14)
            .padding(.horizontal, 16)
        }
        .buttonStyle(.plain)
    }

    private func sectionCard<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 0) { content() }
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.lineSoft, lineWidth: 1)
            )
    }
}
