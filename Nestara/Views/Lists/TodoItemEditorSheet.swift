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
    @State private var typeChoice: TypeChoice = .personal
    @State private var assignedSelection: AssignSelection = .nobody
    @State private var points: Int = 5
    @State private var photoRequired: Bool = false
    @State private var dueDate: Date = TodoItemEditorSheet.defaultDueDate()
    @State private var hasPersonalDue: Bool = false
    @State private var saving: Bool = false
    @State private var errorText: String?
    @State private var hydrated: Bool = false

    @Environment(\.dismiss) private var dismiss

    enum TypeChoice: Hashable { case personal, assigned }
    enum AssignSelection: Hashable {
        case nobody
        case member(memberId: String)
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

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var resolvedKind: TodoItemKind {
        if typeChoice == .personal { return .personal }
        if case .upForGrabs = assignedSelection { return .upForGrabs }
        return .assigned
    }

    private var canSave: Bool {
        if trimmedTitle.isEmpty { return false }
        if isEdit { return true }
        switch resolvedKind {
        case .personal: return true
        case .assigned:
            if case .member(let id) = assignedSelection, !id.isEmpty { return true }
            return false
        case .upForGrabs:
            return points >= 1
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.brandCream.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 22) {
                        titleField
                        if !isEdit && isParent { typeBlock }
                        if !isEdit && typeChoice == .assigned { assigneeBlock }
                        dueDateBlock
                        if resolvedKind != .personal { pointsBlock }
                        if resolvedKind != .personal { photoToggle }
                        if let errorText { errorView(errorText) }
                    }
                    .padding(.horizontal, 24)
                    .padding(.vertical, 20)
                }
            }
            .navigationTitle(isEdit ? "Edit item" : "New item")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onClose() }
                        .foregroundStyle(Color.slate)
                        .font(.dmSans(13))
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(saving ? "Saving…" : "Save") { Task { await save() } }
                        .disabled(saving || !canSave)
                        .foregroundStyle(canSave ? Color.brandNavy : Color.slateSoft)
                        .font(.dmSans(13, weight: .medium))
                }
            }
            .task { hydrate() }
        }
        .tint(Color.brandNavy)
    }

    // MARK: - Sections

    private var titleField: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel("TITLE")
            TextField("", text: $title,
                      prompt: Text("Add a title").foregroundColor(.slateSoft))
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.line).frame(height: 1)
                }
        }
    }

    private var typeBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("TYPE")
            HStack(spacing: 8) {
                typeChip(.personal, label: "Personal")
                typeChip(.assigned, label: "Assigned")
            }
        }
    }

    private func typeChip(_ choice: TypeChoice, label: String) -> some View {
        let active = typeChoice == choice
        return Button {
            typeChoice = choice
            if choice == .personal {
                assignedSelection = .nobody
                photoRequired = false
            }
        } label: {
            Text(label)
                .font(.dmSans(12, weight: .medium))
                .foregroundStyle(active ? Color.brandCream : Color.brandNavy)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .background(
                    Capsule().fill(active ? Color.brandNavy : Color.surfacePaper)
                )
                .overlay(Capsule().stroke(Color.line, lineWidth: 1))
        }
        .buttonStyle(.plain)
    }

    private var assigneeBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("ASSIGN TO")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(family.members) { member in
                        memberChip(member)
                    }
                    upForGrabsChip
                }
            }
        }
    }

    private func memberChip(_ member: Member) -> some View {
        let id = member.id ?? ""
        let active: Bool = {
            if case .member(let mid) = assignedSelection { return mid == id }
            return false
        }()
        return Button {
            assignedSelection = .member(memberId: id)
            // Default photo proof off for individual assignments.
            photoRequired = false
        } label: {
            HStack(spacing: 6) {
                AvatarView(member: member, size: .small)
                Text(firstName(of: member))
                    .font(.dmSans(12, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
            }
            .padding(.leading, 4)
            .padding(.trailing, 12)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(active ? Color.member(member.color).opacity(0.2) : Color.clear)
            )
            .overlay(
                Capsule().stroke(active ? Color.member(member.color) : Color.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var upForGrabsChip: some View {
        let active = (assignedSelection == .upForGrabs)
        return Button {
            assignedSelection = .upForGrabs
            photoRequired = true
            if points < 1 { points = 5 }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: "sparkles")
                    .font(.system(size: 12, weight: .regular))
                    .foregroundStyle(Color.brandGold)
                    .frame(width: 22, height: 22)
                    .background(Circle().fill(Color.goldPale))
                Text("Up for Grabs")
                    .font(.dmSans(12, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
            }
            .padding(.leading, 4)
            .padding(.trailing, 12)
            .padding(.vertical, 4)
            .background(
                Capsule().fill(active ? Color.goldPale : Color.clear)
            )
            .overlay(
                Capsule().stroke(active ? Color.brandGold : Color.line, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private var dueDateBlock: some View {
        if resolvedKind == .personal {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    sectionLabel("DUE DATE (OPTIONAL)")
                    Spacer()
                    Toggle("", isOn: $hasPersonalDue)
                        .labelsHidden()
                        .tint(Color.brandSage)
                }
                if hasPersonalDue {
                    DatePicker("Due date", selection: $dueDate,
                               displayedComponents: .date)
                        .labelsHidden()
                        .tint(Color.brandNavy)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 10) {
                sectionLabel("DUE DATE")
                DatePicker("Due date", selection: $dueDate,
                           displayedComponents: .date)
                    .labelsHidden()
                    .tint(Color.brandNavy)
            }
        }
    }

    private var pointsBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("POINTS")
            HStack(spacing: 14) {
                let lower = (resolvedKind == .upForGrabs) ? 1 : 0
                Stepper(value: $points, in: lower...50, step: 1) {
                    Text("+\(points)")
                        .font(.fraunces(22, weight: .medium))
                        .foregroundStyle(Color.brandGold)
                }
            }
        }
    }

    private var photoToggle: some View {
        Toggle(isOn: $photoRequired) {
            VStack(alignment: .leading, spacing: 2) {
                Text("Photo proof")
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                Text(resolvedKind == .upForGrabs
                     ? "Always on for Up for Grabs."
                     : "A quick photo confirms it's done.")
                    .font(.dmSans(11))
                    .foregroundStyle(Color.slate)
            }
        }
        .tint(Color.brandSage)
        .disabled(resolvedKind == .upForGrabs)
    }

    private func errorView(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(12))
            .foregroundStyle(Color.brandClay)
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(11, weight: .medium))
            .tracking(2)
            .foregroundStyle(Color.brandGold)
    }

    private func firstName(of member: Member) -> String {
        let trimmed = member.displayName.trimmingCharacters(in: .whitespaces)
        return trimmed.split(separator: " ").first.map(String.init) ?? trimmed
    }

    // MARK: - Hydrate

    private func hydrate() {
        guard !hydrated else { return }
        hydrated = true
        switch mode {
        case .create:
            title = ""
            typeChoice = .personal
            assignedSelection = .nobody
            points = 5
            photoRequired = false
            hasPersonalDue = false
            dueDate = Self.defaultDueDate()
        case .edit(let item):
            title = item.title
            switch item.kind {
            case .personal:
                typeChoice = .personal
                assignedSelection = .nobody
                hasPersonalDue = item.dueDate != nil
                dueDate = item.dueDate ?? Self.defaultDueDate()
            case .assigned:
                typeChoice = .assigned
                assignedSelection = .member(memberId: item.assignedTo ?? "")
                points = item.points
                photoRequired = item.photoRequired
                dueDate = item.dueDate ?? Self.defaultDueDate()
            case .upForGrabs:
                typeChoice = .assigned
                assignedSelection = .upForGrabs
                points = item.points
                photoRequired = true
                dueDate = item.dueDate ?? Self.defaultDueDate()
            }
        }
    }

    // MARK: - Save

    private func save() async {
        saving = true
        defer { saving = false }
        errorText = nil
        do {
            switch mode {
            case .create:
                try await create()
            case .edit(let item):
                let due: Date? = (item.kind == .personal)
                    ? (hasPersonalDue ? dueDate : nil)
                    : dueDate
                try await todoItems.updateTitleAndDueDate(item, title: title, dueDate: due)
            }
            onClose()
        } catch let flow as TodoItemFlowError {
            errorText = flow.errorDescription
        } catch {
            errorText = "Couldn't save. \(error.localizedDescription)"
        }
    }

    private func create() async throws {
        let trimmed = trimmedTitle
        switch resolvedKind {
        case .personal:
            try await todoItems.createPersonal(title: trimmed,
                                               dueDate: hasPersonalDue ? dueDate : nil)
        case .assigned:
            guard case .member(let memberId) = assignedSelection, !memberId.isEmpty else {
                errorText = "Pick a member to assign this to."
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
