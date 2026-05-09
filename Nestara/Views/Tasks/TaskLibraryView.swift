import SwiftUI

struct TaskLibraryView: View {
    let onAssign: (ChoreTemplate) -> Void
    let onEdit: (ChoreTemplate) -> Void

    @State private var family = FamilyService.shared
    @State private var auth = AuthService.shared
    @State private var choreService = ChoreService.shared
    @State private var search: String = ""
    @State private var pendingDeleteId: String?
    @State private var errorText: String?

    private var role: Member.Role? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }?.role
    }

    private var canManage: Bool {
        guard let role else { return false }
        return PermissionGate.can(.createChore, as: role)
    }

    private var sortedTemplates: [ChoreTemplate] {
        let trimmed = search.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let base = choreService.templates.sorted { $0.useCount > $1.useCount }
        if trimmed.isEmpty { return base }
        return base.filter { $0.title.lowercased().contains(trimmed) }
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    searchField
                    if choreService.templates.isEmpty {
                        emptyState
                    } else if sortedTemplates.isEmpty {
                        noResultsState
                    } else {
                        VStack(spacing: 12) {
                            ForEach(sortedTemplates) { template in
                                row(template)
                            }
                        }
                    }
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
        .navigationTitle("Task library")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Task library")
                .font(.fraunces(28, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("\(choreService.templates.count) saved")
                .font(.fraunces(12, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
    }

    private var searchField: some View {
        TextField("", text: $search,
                  prompt: Text("Search the library").foregroundColor(.slateSoft))
            .font(.dmSans(13))
            .foregroundStyle(Color.brandNavy)
            .padding(.bottom, 6)
            .overlay(alignment: .bottom) {
                Rectangle().fill(Color.line).frame(height: 1)
            }
            .autocorrectionDisabled()
    }

    private var emptyState: some View {
        VStack(spacing: 12) {
            Image(systemName: "books.vertical")
                .font(.system(size: 32, weight: .light))
                .foregroundStyle(Color.brandGold)
            Text("Save tasks to your library to reuse them.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
                .multilineTextAlignment(.center)
            Text("Anything you create can be added with one tap.")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 40)
        .frame(maxWidth: .infinity)
    }

    private var noResultsState: some View {
        Text("Nothing matches that yet.")
            .font(.fraunces(13, weight: .light).italic())
            .foregroundStyle(Color.slate)
            .padding(.top, 12)
    }

    private func row(_ template: ChoreTemplate) -> some View {
        HStack(alignment: .center, spacing: 12) {
            Button { onEdit(template) } label: {
                VStack(alignment: .leading, spacing: 4) {
                    Text(template.title)
                        .font(.dmSans(14, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                    if let desc = template.description, !desc.isEmpty {
                        Text(desc)
                            .font(.dmSans(11))
                            .foregroundStyle(Color.slate)
                            .lineLimit(1)
                    }
                    Text(defaultsSummary(template))
                        .font(.fraunces(11, weight: .light).italic())
                        .foregroundStyle(Color.slate)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canManage)
            useButton(template)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
        .contextMenu {
            if canManage {
                Button { onEdit(template) } label: {
                    Label("Edit", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    Task { await delete(template) }
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    private func useButton(_ template: ChoreTemplate) -> some View {
        Button { onAssign(template) } label: {
            Text("Use")
                .font(.dmSans(12, weight: .medium))
                .foregroundStyle(Color.brandCream)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.brandNavy))
        }
        .buttonStyle(.plain)
        .disabled(!canManage)
    }

    private func defaultsSummary(_ template: ChoreTemplate) -> String {
        let cadence = humanCadence(template.defaultRecurrence)
        return "\(cadence) · \(template.defaultPoints) pts"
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
        case .monthly where rule.interval == 1: return "Monthly"
        default: return "Custom"
        }
    }

    private func delete(_ template: ChoreTemplate) async {
        guard let id = template.id else { return }
        do {
            try await choreService.deleteTemplate(id)
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't delete that one. Try again in a moment."
        }
    }
}
