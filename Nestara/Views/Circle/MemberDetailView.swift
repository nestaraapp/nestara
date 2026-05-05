import SwiftUI

struct MemberDetailView: View {
    let memberId: String

    @State private var family = FamilyService.shared
    @State private var auth = AuthService.shared
    @State private var showColorPicker = false
    @State private var showRolePicker = false

    private var member: Member? {
        family.members.first { $0.id == memberId }
    }

    private var isSelf: Bool {
        memberId == auth.currentUser?.id
    }

    private var currentRole: Member.Role? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }?.role
    }

    private var canChangeColor: Bool {
        guard let role = currentRole else { return false }
        return role == .parent || isSelf
    }

    private var canChangeRole: Bool {
        guard let role = currentRole else { return false }
        return PermissionGate.can(.editAnyMember, as: role)
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()

            if let member {
                ScrollView {
                    VStack(alignment: .center, spacing: 32) {
                        hero(for: member)
                        VStack(spacing: 14) {
                            colorRow(for: member)
                            roleRow(for: member)
                            if isSelf { calendarsRow }
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 32)
                }
            } else {
                ProgressView()
                    .tint(Color.brandNavy)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showColorPicker) {
            ColorPickerView(memberId: memberId)
                .presentationDetents([.medium])
        }
        .sheet(isPresented: $showRolePicker) {
            RolePickerView(memberId: memberId)
                .presentationDetents([.medium])
        }
    }

    private func hero(for member: Member) -> some View {
        VStack(spacing: 14) {
            AvatarView(member: member, size: .large)
            Text(member.displayName)
                .font(.fraunces(28, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text(member.role.rawValue)
                .font(.dmSans(13))
                .foregroundStyle(Color.slate)
                .tracking(0.4)
            if let joined = member.joinedAt {
                Text("Joined " + joined.formatted(date: .abbreviated, time: .omitted))
                    .font(.fraunces(13, weight: .light).italic())
                    .foregroundStyle(Color.slateSoft)
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func colorRow(for member: Member) -> some View {
        sectionRow(
            title: "Color",
            value: member.color,
            trailing: {
                Circle()
                    .fill(Color.member(member.color))
                    .frame(width: 22, height: 22)
            },
            actionTitle: canChangeColor ? "Change" : nil,
            action: { showColorPicker = true }
        )
    }

    private var calendarsRow: some View {
        NavigationLink {
            MemberCalendarsView()
        } label: {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Calendars")
                        .font(.fraunces(17, weight: .light))
                        .foregroundStyle(Color.brandNavy)
                    Text("Mirror Apple and Google calendars here.")
                        .font(.dmSans(13))
                        .foregroundStyle(Color.slate)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.slateSoft)
            }
            .padding(.horizontal, 18)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .stroke(Color.lineSoft, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private func roleRow(for member: Member) -> some View {
        sectionRow(
            title: "Role",
            value: member.role.rawValue,
            trailing: { EmptyView() },
            actionTitle: canChangeRole ? "Change" : nil,
            action: { showRolePicker = true }
        )
    }

    private func sectionRow<Trailing: View>(
        title: String,
        value: String,
        @ViewBuilder trailing: () -> Trailing,
        actionTitle: String?,
        action: @escaping () -> Void
    ) -> some View {
        HStack(alignment: .center, spacing: 14) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
                    .font(.fraunces(17, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Text(value)
                    .font(.dmSans(13))
                    .foregroundStyle(Color.slate)
            }
            Spacer(minLength: 8)
            trailing()
            if let actionTitle {
                Button(action: action) {
                    Text(actionTitle)
                        .font(.dmSans(13, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                        .padding(.horizontal, 14)
                        .padding(.vertical, 8)
                        .overlay(
                            Capsule().stroke(Color.line, lineWidth: 1)
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
    }
}
