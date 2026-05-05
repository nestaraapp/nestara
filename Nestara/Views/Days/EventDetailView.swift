import SwiftUI

struct EventDetailView: View {
    let event: Event
    let members: [Member]
    let onEdit: () -> Void
    let onDelete: () async -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var deleting = false

    private var canModify: Bool {
        if event.source != .manual { return false }
        guard let uid = auth.currentUser?.id else { return false }
        if event.createdBy == uid { return true }
        guard let role = family.members.first(where: { $0.id == uid })?.role else { return false }
        return PermissionGate.can(.editAnyEvent, as: role)
    }

    private var sourceBadge: String? {
        switch event.source {
        case .manual: return nil
        case .appleCalendar: return "From Apple Calendar"
        case .googleCalendar: return "From Google Calendar"
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.brandCream.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        header
                        if let sourceBadge { sourceBanner(sourceBadge) }
                        timeBlock
                        if let desc = event.description, !desc.isEmpty {
                            descBlock(desc)
                        }
                        assigneeBlock
                        if let rrule = event.recurrence, !rrule.isEmpty {
                            recurrenceBlock(rrule)
                        }
                        if canModify { actionRow }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Close") { dismiss() }
                        .foregroundStyle(Color.brandNavy)
                        .font(.dmSans(13, weight: .medium))
                }
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel(label)
            Text(event.title)
                .font(.fraunces(28, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private var label: String {
        event.assignedTo.isEmpty ? "WHOLE CIRCLE" : event.type.rawValue.uppercased()
    }

    private var timeBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionLabel("WHEN")
            Text(timeString)
                .font(.fraunces(15, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private var timeString: String {
        if event.isAllDay {
            return event.start.formatted(date: .complete, time: .omitted) + " — all day"
        }
        let day = event.start.formatted(date: .complete, time: .omitted)
        let startT = event.start.formatted(date: .omitted, time: .shortened)
        let endT = event.end.formatted(date: .omitted, time: .shortened)
        return "\(day)\n\(startT) – \(endT)"
    }

    private func descBlock(_ desc: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionLabel("DETAILS")
            Text(desc)
                .font(.dmSans(13))
                .foregroundStyle(Color.brandNavy)
        }
    }

    private var assigneeBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("ASSIGNED")
            if event.assignedTo.isEmpty {
                Text("Whole circle")
                    .font(.dmSans(13))
                    .foregroundStyle(Color.brandNavy)
            } else {
                HStack(spacing: 8) {
                    ForEach(assignedMembers) { member in
                        AvatarView(member: member, size: .small)
                    }
                }
            }
        }
    }

    private var assignedMembers: [Member] {
        event.assignedTo.compactMap { id in
            members.first(where: { $0.id == id })
        }
    }

    private func recurrenceBlock(_ rrule: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionLabel("REPEATS")
            Text(rrule)
                .font(.dmSans(12))
                .foregroundStyle(Color.slate)
        }
    }

    private var actionRow: some View {
        HStack(spacing: 10) {
            Button { onEdit() } label: {
                Text("Edit")
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.surfacePaper)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.line, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            Button {
                Task {
                    deleting = true
                    await onDelete()
                    deleting = false
                }
            } label: {
                Text(deleting ? "Removing…" : "Delete")
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.surfaceCreamSoft)
                    )
            }
            .buttonStyle(.plain)
            .disabled(deleting)
        }
        .padding(.top, 8)
    }

    private func sourceBanner(_ text: String) -> some View {
        HStack(spacing: 8) {
            Image(systemName: "calendar.badge.clock")
                .font(.system(size: 12))
                .foregroundStyle(Color.slate)
            Text(text + " — read only")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.surfaceCreamSoft)
        )
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(11, weight: .medium))
            .tracking(2)
            .foregroundStyle(Color.brandGold)
    }
}
