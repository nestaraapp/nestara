import SwiftUI

struct MemberFilterBar: View {
    let members: [Member]
    @Bindable var viewModel: CalendarViewModel

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                allChip
                ForEach(members) { member in
                    memberChip(for: member)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 4)
        }
    }

    private var allChip: some View {
        let active = !viewModel.isFiltering
        return Button { viewModel.resetMembers() } label: {
            Text("All")
                .font(.dmSans(12, weight: .medium))
                .foregroundStyle(Color.brandNavy)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule()
                        .fill(active ? Color.surfaceCreamSoft : Color.surfacePaper)
                )
                .overlay(Capsule().stroke(Color.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private func memberChip(for member: Member) -> some View {
        let id = member.id ?? ""
        let active = viewModel.isMemberActive(id) && viewModel.isFiltering
        let dimmed = viewModel.isFiltering && !viewModel.isMemberActive(id)
        return Button {
            viewModel.toggleMember(id)
        } label: {
            HStack(spacing: 6) {
                AvatarView(member: member, size: .small)
                    .opacity(dimmed ? 0.35 : 1)
                Text(firstName(of: member))
                    .font(.dmSans(12, weight: .medium))
                    .foregroundStyle(dimmed ? Color.slateSoft : Color.brandNavy)
            }
            .padding(.leading, 4)
            .padding(.trailing, 12)
            .padding(.vertical, 4)
            .background(
                Capsule()
                    .fill(active ? Color.member(member.color).opacity(0.16) : Color.clear)
            )
        }
        .buttonStyle(.plain)
    }

    private func firstName(of member: Member) -> String {
        let trimmed = member.displayName.trimmingCharacters(in: .whitespaces)
        return trimmed.split(separator: " ").first.map(String.init) ?? trimmed
    }
}
