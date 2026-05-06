import SwiftUI
import FirebaseFirestore

struct TaskDetailView: View {
    let chore: Chore
    let onEdit: () -> Void
    let onArchived: () -> Void

    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var choreService = ChoreService.shared
    @State private var recentCompletions: [ChoreCompletion] = []
    @State private var loadingCompletions: Bool = false
    @State private var showArchiveAlert: Bool = false
    @State private var errorText: String?

    private var role: Member.Role? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }?.role
    }

    private var canManage: Bool {
        guard let role else { return false }
        return PermissionGate.can(.editChore, as: role)
    }

    private var assignee: Member? {
        family.members.first { $0.id == chore.assignedTo }
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    header
                    detailsBlock
                    assigneeBlock
                    completionsBlock
                    if canManage { actionRow }
                    if let errorText {
                        Text(errorText)
                            .font(.dmSans(12))
                            .foregroundStyle(Color.brandNavy)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }
        }
        .navigationTitle("Task")
        .navigationBarTitleDisplayMode(.inline)
        .alert("Remove this task?",
               isPresented: $showArchiveAlert,
               actions: archiveAlertActions,
               message: archiveAlertMessage)
        .task { await loadRecentCompletions() }
    }

    // MARK: - Sections

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("NESTARA TASKS")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text(chore.title)
                .font(.fraunces(28, weight: .light))
                .foregroundStyle(Color.brandNavy)
            if let desc = chore.description, !desc.isEmpty {
                Text(desc)
                    .font(.dmSans(13))
                    .foregroundStyle(Color.slate)
            }
        }
    }

    private var detailsBlock: some View {
        VStack(alignment: .leading, spacing: 4) {
            sectionLabel("DETAILS")
            HStack(spacing: 14) {
                pill(text: humanCadence(chore.recurrence))
                pill(text: "by " + humanDueTime(chore.dueTime))
                Text("+\(chore.points)")
                    .font(.fraunces(15, weight: .medium))
                    .foregroundStyle(Color.brandGold)
            }
            if chore.photoRequired {
                HStack(spacing: 6) {
                    Image(systemName: "camera")
                        .font(.system(size: 11))
                        .foregroundStyle(Color.slate)
                    Text("Photo proof required")
                        .font(.fraunces(12, weight: .light).italic())
                        .foregroundStyle(Color.slate)
                }
                .padding(.top, 4)
            }
        }
    }

    private func pill(text: String) -> some View {
        Text(text)
            .font(.dmSans(12, weight: .medium))
            .foregroundStyle(Color.brandNavy)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.surfacePaper))
            .overlay(Capsule().stroke(Color.line, lineWidth: 1))
    }

    private var assigneeBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("ASSIGNED")
            HStack(spacing: 10) {
                if let assignee {
                    AvatarView(member: assignee, size: .small)
                    Text(assignee.displayName)
                        .font(.dmSans(13, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                } else {
                    Text("Unassigned")
                        .font(.dmSans(13))
                        .foregroundStyle(Color.slate)
                }
            }
        }
    }

    private var completionsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                sectionLabel("RECENT COMPLETIONS")
                Spacer()
                if hasAnyPhoto {
                    NavigationLink {
                        TaskPhotoGalleryView(chore: chore)
                    } label: {
                        Text("View photos")
                            .font(.dmSans(12, weight: .medium))
                            .foregroundStyle(Color.brandNavy)
                    }
                }
            }
            if loadingCompletions {
                ProgressView().tint(Color.brandNavy)
            } else if recentCompletions.isEmpty {
                Text("Nothing yet — first finish earns the points.")
                    .font(.fraunces(13, weight: .light).italic())
                    .foregroundStyle(Color.slate)
            } else {
                VStack(spacing: 8) {
                    ForEach(recentCompletions) { completion in
                        completionRow(completion)
                    }
                }
            }
        }
    }

    private var hasAnyPhoto: Bool {
        recentCompletions.contains { ($0.photoUrl ?? "").isEmpty == false }
    }

    private func completionRow(_ completion: ChoreCompletion) -> some View {
        HStack(spacing: 10) {
            Image(systemName: completion.onTime ? "checkmark.seal" : "clock.badge.exclamationmark")
                .font(.system(size: 13))
                .foregroundStyle(completion.onTime ? Color.brandSage : Color.slate)
            Text(completion.date)
                .font(.dmSans(12, weight: .medium))
                .foregroundStyle(Color.brandNavy)
            Spacer(minLength: 0)
            Text("+\(completion.pointsAwarded)")
                .font(.fraunces(12, weight: .medium))
                .foregroundStyle(Color.brandGold)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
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
            Button { showArchiveAlert = true } label: {
                Text("Archive")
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
        }
        .padding(.top, 8)
    }

    @ViewBuilder
    private func archiveAlertActions() -> some View {
        Button("Cancel", role: .cancel) {}
        Button("Archive", role: .destructive) { Task { await archive() } }
    }

    private func archiveAlertMessage() -> some View {
        Text("It won't appear anymore but past completions are kept.")
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(11, weight: .medium))
            .tracking(2)
            .foregroundStyle(Color.brandGold)
    }

    private func humanCadence(_ rrule: String) -> String {
        guard let rule = RecurrenceRule.parse(rrule) else { return "Custom" }
        let weekdays: Set<RecurrenceRule.Weekday> = [.monday, .tuesday, .wednesday, .thursday, .friday]
        switch rule.frequency {
        case .daily where rule.interval == 1: return "Daily"
        case .weekly where rule.interval == 1 && Set(rule.byDay) == weekdays: return "Weekdays"
        case .weekly where rule.interval == 1 && !rule.byDay.isEmpty:
            return rule.byDay.sorted().map(\.rawValue).joined(separator: "/")
        case .weekly where rule.interval == 1: return "Weekly"
        default: return "Custom"
        }
    }

    private func humanDueTime(_ raw: String) -> String {
        let parts = raw.split(separator: ":")
        guard parts.count == 2,
              let hour = Int(parts[0]),
              let minute = Int(parts[1]) else { return raw }
        let hour12 = (hour % 12 == 0) ? 12 : hour % 12
        let suffix = hour < 12 ? "AM" : "PM"
        return minute == 0
            ? "\(hour12):00 \(suffix)"
            : String(format: "%d:%02d %@", hour12, minute, suffix)
    }

    private func loadRecentCompletions() async {
        guard let familyId = family.currentFamily?.id, let choreId = chore.id else { return }
        loadingCompletions = true
        let firestore = Firestore.firestore()
        let snap = try? await firestore
            .collection("families/\(familyId)/chores/\(choreId)/completions")
            .order(by: "date", descending: true)
            .limit(to: 7)
            .getDocuments()
        let docs = snap?.documents ?? []
        recentCompletions = docs.compactMap { try? $0.data(as: ChoreCompletion.self) }
        loadingCompletions = false
    }

    private func archive() async {
        guard let id = chore.id else { return }
        do {
            try await choreService.archiveChore(id)
            onArchived()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't archive just now. Try again in a moment."
        }
    }
}
