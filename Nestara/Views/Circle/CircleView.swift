import SwiftUI

struct CircleView: View {
    @State private var family = FamilyService.shared

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 28) {
                    header
                    inviteCard
                    membersSection
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("NESTARA CIRCLE")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text("The \(family.currentFamily?.name ?? "—") family")
                .font(.fraunces(32, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private var inviteCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("INVITE CODE")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            if let code = family.currentFamily?.inviteCode {
                Text(code)
                    .font(.fraunces(28, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                    .tracking(28 * 0.16)
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
                InviteCodePill(code: code)
            }
            Text("Share this code with anyone you'd like to add to the circle.")
                .font(.dmSans(13))
                .foregroundStyle(Color.slate)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(20)
        .background(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .stroke(Color.line, lineWidth: 1)
        )
    }

    private var membersSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("MEMBERS")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            VStack(spacing: 10) {
                ForEach(family.members) { member in
                    if let id = member.id {
                        NavigationLink {
                            MemberDetailView(memberId: id)
                        } label: {
                            MemberCardView(member: member)
                        }
                        .buttonStyle(.plain)
                    } else {
                        MemberCardView(member: member)
                    }
                }
            }
        }
    }
}

#Preview {
    NavigationStack { CircleView() }
}
