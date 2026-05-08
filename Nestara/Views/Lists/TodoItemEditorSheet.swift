import SwiftUI

struct TodoItemEditorSheet: View {
    enum Mode: Hashable {
        case create
        case edit(TodoItem)
    }

    let mode: Mode
    let onClose: () -> Void

    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var todoItems = TodoItemService.shared

    @State private var title: String = ""
    @State private var kind: TodoItemKind = .personal
    @State private var assignedTo: AssignTarget = .specificMember(memberId: "")
    @State private var points: Int = 5
    @State private var photoRequired: Bool = false
    @State private var dueDate: Date = TodoItemEditorSheet.defaultDueDate()
    @State private var hasDueDate: Bool = false
    @State private var saving: Bool = false
    @State private var errorText: String?

    @Environment(\.dismiss) private var dismiss

    enum AssignTarget: Hashable {
        case specificMember(memberId: String)
        case upForGrabs
    }

    private var role: Member.Role? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }?.role
    }

    private var isParent: Bool { role == .parent }

    private var isEdit: Bool {
        if case .edit = mode { return true } else { return false }
    }

    private var saveDisabled: Bool {
        if title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty { return true }
        if isEdit { return false }
        switch kind {
        case .personal:
            return false
        case .assigned:
            if case .specificMember(let id) = assignedTo, id.isEmpty { return true }
            return false
        case .upForGrabs:
            return points < 1
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.brandCream.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 24) {
                        titleField
                        if !isEdit { typeSection }
                        if !isEdit && kind != .personal { assignedSection }
                        dueDateSection
                        if let errorText {
                            Text(errorText)
                                .font(.dmSans(13))
                                .foregroundStyle(Color.brandClay)
                        }
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 12)
                    .padding(.bottom, 32)
                }
            }
            .navigationTitle(isEdit ? "Edit item" : "New item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onClose() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "Saving" : "Save") { Task { await save() } }
                        .disabled(saveDisabled || saving)
                }
            }
            .task { primeForMode() }
        }
        .tint(Color.brandNavy)
    }

    // MARK: - Sections

    private var titleField: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("TITLE")
            TextField("What needs doing?", text: $title)
                .font(.dmSans(15))
                .padding(.horizontal, 14)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .fill(Color.surfacePaper)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .stroke(Color.line, lineWidth: 1)
                )
        }
    }

    private var typeSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("TYPE")
            HStack(spacing: 0) {
                typePill(.personal, label: "Personal")
                if isParent {
                    typePill(.assigned, label: "Assigned")
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.surfaceCreamSoft)
            )
            .frame(maxWidth: .infinity)
        }
    }

    private func typePill(_ value: TodoItemKind, label: String) -> some View {
        Button {
            kind = value
            if value == .personal {
                assignedTo = .specificMember(memberId: "")
                photoRequired = false
            }
        } label: {
            Text(label)
                .font(.dmSans(13, weight: .medium))
                .foregroundStyle(kind == value ? Color.brandNavy : Color.slate)
                .frame(maxWidth: .infinity, minHeight: 40)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(kind == value ? Color.brandCream : Color.clear)
                )
        }
        .buttonStyle(.plain)
        .padding(2)
    }

    private var assignedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("ASSIGN TO")
            VStack(spacing: 0) {
                ForEach(family.members.filter { $0.id != nil }, id: \.id) { member in
                    if let mid = member.id {
                        assignRow(label: member.displayName,
                                  selected: matchesMember(mid),
                                  avatar: AnyView(AvatarView(member: member, size: .small))) {
                            assignedTo = .specificMember(memberId: mid)
                            kind = .assigned
                            // Photo proof default: off for individual assignments.
                            photoRequired = false
                        }
                    }
                }
                Divider().background(Color.lineSoft)
                assignRow(label: "Up for Grabs",
                          selected: matchesUpForGrabs(),
                          avatar: AnyView(
                            Image(systemName: "sparkles")
                                .font(.system(size: 14, weight: .regular))
                                .foregroundStyle(Color.brandGold)
                                .frame(width: 28, height: 28)
                                .background(Circle().fill(Color.goldPale))
                          )) {
                    assignedTo = .upForGrabs
                    kind = .upForGrabs
                    photoRequired = true
                    if points < 1 { points = 5 }
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 12, style: .continuous)
                    .stroke(Color.line, lineWidth: 1)
            )

            if kind == .assigned || kind == .upForGrabs {
                pointsRow
                photoRequiredRow
            }
        }
    }

    private func matchesMember(_ id: String) -> Bool {
        if case .specificMember(let memberId) = assignedTo { return memberId == id }
        return false
    }

    private func matchesUpForGrabs() -> Bool {
        if case .upForGrabs = assignedTo { return true }
        return false
    }

    private func assignRow(label: String,
                           selected: Bool,
                           avatar: AnyView,
                           action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: 12) {
                avatar
                Text(label)
                    .font(.dmSans(14, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                Spacer()
                if selected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(Color.brandGold)
                }
            }
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var pointsRow: some View {
        HStack {
            sectionLabel("POINTS")
            Spacer()
            Stepper(value: $points,
                    in: kind == .upForGrabs ? 1...50 : 0...50,
                    step: 1) {
                Text("\(points)pt")
                    .font(.dmSans(14, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
            }
            .frame(maxWidth: 180)
        }
    }

    private var photoRequiredRow: some View {
        HStack {
            sectionLabel("PHOTO PROOF")
            Spacer()
            Toggle("", isOn: $photoRequired)
                .labelsHidden()
                .disabled(kind == .upForGrabs)
        }
    }

    private var dueDateSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                sectionLabel(kind == .personal ? "DUE DATE (OPTIONAL)" : "DUE DATE")
                Spacer()
                if kind == .personal {
                    Toggle("", isOn: $hasDueDate)
                        .labelsHidden()
                }
            }
            if kind != .personal || hasDueDate {
                DatePicker("Due", selection: $dueDate, displayedComponents: [.date])
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.surfacePaper)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.line, lineWidth: 1)
                    )
            }
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(11, weight: .medium))
            .tracking(2)
            .foregroundStyle(Color.brandGold)
    }

    // MARK: - Actions

    private func primeForMode() {
        switch mode {
        case .create:
            title = ""
            kind = .personal
            assignedTo = .specificMember(memberId: "")
            points = 5
            photoRequired = false
            dueDate = Self.defaultDueDate()
            hasDueDate = false
        case .edit(let item):
            title = item.title
            kind = item.kind
            switch item.kind {
            case .personal:
                hasDueDate = item.dueDate != nil
                dueDate = item.dueDate ?? Self.defaultDueDate()
                assignedTo = .specificMember(memberId: "")
            case .assigned:
                assignedTo = .specificMember(memberId: item.assignedTo ?? "")
                hasDueDate = true
                dueDate = item.dueDate ?? Self.defaultDueDate()
                points = item.points
                photoRequired = item.photoRequired
            case .upForGrabs:
                assignedTo = .upForGrabs
                hasDueDate = true
                dueDate = item.dueDate ?? Self.defaultDueDate()
                points = item.points
                photoRequired = true
            }
        }
    }

    private func save() async {
        saving = true
        defer { saving = false }
        errorText = nil
        do {
            switch mode {
            case .create:
                try await create()
            case .edit(let item):
                let due: Date? = (kind == .personal) ? (hasDueDate ? dueDate : nil) : dueDate
                try await todoItems.updateTitleAndDueDate(item, title: title, dueDate: due)
            }
            onClose()
        } catch let flow as TodoItemFlowError {
            errorText = flow.errorDescription
        } catch {
            // Surface the underlying error in dev so we can diagnose Firestore
            // permission / encoding issues. The wording is still calm, but the
            // detail goes through.
            errorText = "Couldn't save. \(error.localizedDescription)"
        }
    }

    private func create() async throws {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        switch kind {
        case .personal:
            try await todoItems.createPersonal(title: trimmed,
                                               dueDate: hasDueDate ? dueDate : nil)
        case .assigned:
            guard case .specificMember(let memberId) = assignedTo, !memberId.isEmpty else {
                errorText = TodoItemFlowError.titleRequired.errorDescription
                return
            }
            try await todoItems.createAssigned(title: trimmed,
                                               assignedTo: memberId,
                                               points: points,
                                               photoRequired: photoRequired,
                                               dueDate: dueDate)
        case .upForGrabs:
            try await todoItems.createUpForGrabs(title: trimmed,
                                                 points: points,
                                                 dueDate: dueDate)
        }
    }

    static func defaultDueDate() -> Date {
        let cal = Calendar.current
        let endOfToday = cal.date(bySettingHour: 23, minute: 59, second: 0, of: Date())
        return endOfToday ?? Date().addingTimeInterval(60 * 60 * 8)
    }
}
