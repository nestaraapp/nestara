import SwiftUI
import PhotosUI

struct AssignedTabView: View {
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var todoItems = TodoItemService.shared

    @State private var editingItem: TodoItem?
    // photoPickerItem outlives the picker sheet on purpose. Tying it to the
    // sheet's isPresented binding cleared it during dismissal, before the
    // selection change arrived, so every submission was dropped in silence.
    @State private var photoPickerItem: TodoItem?
    @State private var showingPhotoPicker = false
    @State private var photoPickerSelection: PhotosPickerItem?
    @State private var submitting: Set<String> = []
    @State private var errorText: String?
    @State private var noticeText: String?
    @State private var noticeDismissTask: Task<Void, Never>?

    private var role: Member.Role? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }?.role
    }

    private var isParent: Bool { role == .parent }

    private var currentUid: String? { auth.currentUser?.id }

    private var assignedSlice: [TodoItem] {
        guard let uid = currentUid else { return [] }
        return todoItems.assigned(for: uid, isParent: isParent)
    }

    private var upForGrabsItems: [TodoItem] {
        assignedSlice
            .filter { $0.kind == .upForGrabs }
            .sorted { (lhs, rhs) in
                statusRank(lhs.status) < statusRank(rhs.status) ||
                    (statusRank(lhs.status) == statusRank(rhs.status)
                        && (lhs.dueDate ?? Date()) < (rhs.dueDate ?? Date()))
            }
    }

    private var individualAssignments: [TodoItem] {
        assignedSlice
            .filter { $0.kind == .assigned }
            .sorted { (lhs, rhs) in
                statusRank(lhs.status) < statusRank(rhs.status) ||
                    (statusRank(lhs.status) == statusRank(rhs.status)
                        && (lhs.dueDate ?? Date()) < (rhs.dueDate ?? Date()))
            }
    }

    private func statusRank(_ status: TodoItemStatus) -> Int {
        switch status {
        case .pending: return 0
        case .submitted: return 1
        case .approved: return 2
        case .completed: return 3
        case .missed: return 4
        }
    }

    private var groupedAssignments: [(member: Member?, items: [TodoItem])] {
        guard isParent else { return [(nil, individualAssignments)] }
        var groups: [String: [TodoItem]] = [:]
        for item in individualAssignments {
            let key = item.assignedTo ?? "?"
            groups[key, default: []].append(item)
        }
        return groups.map { (key, items) in
            let member = family.members.first { $0.id == key }
            return (member, items)
        }
        .sorted { ($0.member?.displayName ?? "") < ($1.member?.displayName ?? "") }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            if upForGrabsItems.isEmpty && individualAssignments.isEmpty {
                emptyState
            } else {
                if !upForGrabsItems.isEmpty {
                    upForGrabsSection
                }
                if !individualAssignments.isEmpty {
                    individualSection
                }
            }

            if let errorText {
                Text(errorText)
                    .font(.dmSans(13))
                    .foregroundStyle(Color.brandClay)
            }

            if let noticeText {
                Text(noticeText)
                    .font(.dmSans(13))
                    .foregroundStyle(Color.slate)
            }
        }
        .sheet(item: $editingItem) { item in
            TodoItemEditorSheet(mode: .edit(item)) { editingItem = nil }
        }
        .photosPicker(
            isPresented: $showingPhotoPicker,
            selection: $photoPickerSelection,
            matching: .images
        )
        .onChange(of: photoPickerSelection) { _, newValue in
            handlePhotoSelection(newValue)
        }
    }

    // MARK: - Sections

    private var upForGrabsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("UP FOR GRABS")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            ForEach(upForGrabsItems) { item in
                rowFor(item)
            }
        }
    }

    @ViewBuilder
    private var individualSection: some View {
        if isParent {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(groupedAssignments, id: \.member?.id) { group in
                    parentGroup(member: group.member, items: group.items)
                }
            }
        } else {
            VStack(alignment: .leading, spacing: 8) {
                ForEach(individualAssignments) { item in
                    rowFor(item)
                }
            }
        }
    }

    private func parentGroup(member: Member?, items: [TodoItem]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                if let member {
                    AvatarView(member: member, size: .small)
                    Text(member.displayName)
                        .font(.dmSans(13, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                } else {
                    Text("Unassigned")
                        .font(.dmSans(13, weight: .medium))
                        .foregroundStyle(Color.slate)
                }
                Spacer()
                Text("\(items.count)")
                    .font(.dmSans(12, weight: .medium))
                    .foregroundStyle(Color.slate)
            }
            ForEach(items) { item in
                rowFor(item, recipient: member)
            }
        }
    }

    @ViewBuilder
    private func rowFor(_ item: TodoItem, recipient: Member? = nil) -> some View {
        TodoItemRowView(
            item: item,
            recipientMember: isParent ? recipient : nil,
            onPrimaryTap: { handlePrimaryTap(item) },
            onCheckboxTap: { Task { await handleCheckbox(item) } }
        )
        .contextMenu {
            if canNudge(item) {
                Button {
                    Task { await sendNudge(for: item) }
                } label: {
                    Label("Send a gentle reminder", systemImage: "bell")
                }
            }
            if item.createdBy == currentUid
                && (item.status == .pending || item.status == .completed) {
                Button {
                    editingItem = item
                } label: {
                    Label("Edit", systemImage: "pencil")
                }
                Button(role: .destructive) {
                    Task { await deleteItem(item) }
                } label: {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }

    // MARK: - Gentle nudge

    /// Parents only, and only for an open item that belongs to someone else.
    private func canNudge(_ item: TodoItem) -> Bool {
        guard let role, PermissionGate.can(.sendNudge, as: role) else { return false }
        guard item.status == .pending, item.id != nil else { return false }
        guard let assignee = item.assignedTo, assignee != currentUid else { return false }
        return true
    }

    private func sendNudge(for item: TodoItem) async {
        guard let itemId = item.id else { return }
        do {
            try await FunctionsService.shared.sendNudge(
                familyId: item.familyId,
                target: .todoItem,
                itemId: itemId
            )
            showNotice("Reminder on its way.")
        } catch {
            showNotice(error.localizedDescription)
        }
    }

    private func showNotice(_ message: String) {
        noticeDismissTask?.cancel()
        noticeText = message
        noticeDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.6))
            guard !Task.isCancelled else { return }
            noticeText = nil
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Color.brandGold)
            Text(emptyTitle)
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text(emptyMessage)
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private var emptyTitle: String {
        isParent ? "No assignments yet." : "Nothing assigned right now."
    }

    private var emptyMessage: String {
        isParent ? "Add one to get started." : "Check back a little later."
    }

    // MARK: - Tap handlers

    private func handlePrimaryTap(_ item: TodoItem) {
        switch item.kind {
        case .personal:
            return
        case .assigned:
            // Assignee submits photo when needed; checkbox handles no-photo
            // case via onCheckboxTap. Parent who created the item edits via
            // long-press context menu.
            if item.assignedTo == currentUid && item.status == .pending && item.photoRequired {
                presentPhotoPicker(for: item)
            }
        case .upForGrabs:
            // Up for Grabs is open to anyone in the family — including the
            // parent who posted it. The context menu handles edit/delete for
            // the creator; primary tap is always submit while pending.
            if item.status == .pending {
                presentPhotoPicker(for: item)
            }
        }
    }

    private func presentPhotoPicker(for item: TodoItem) {
        photoPickerSelection = nil
        photoPickerItem = item
        showingPhotoPicker = true
    }

    private func deleteItem(_ item: TodoItem) async {
        do {
            try await todoItems.deleteItem(item)
        } catch let flow as TodoItemFlowError {
            errorText = flow.errorDescription
        } catch {
            errorText = "Couldn't delete that. \(error.localizedDescription)"
        }
    }

    private func handleCheckbox(_ item: TodoItem) async {
        // Used only for assigned items without photo proof.
        guard item.kind == .assigned, !item.photoRequired else { return }
        guard item.assignedTo == currentUid, item.status == .pending else { return }
        guard let id = item.id else { return }
        submitting.insert(id)
        defer { submitting.remove(id) }
        do {
            try await todoItems.submit(item, photo: nil)
        } catch let flow as TodoItemFlowError {
            errorText = flow.errorDescription
        } catch {
            errorText = "Something didn't quite work."
        }
    }

    private func handlePhotoSelection(_ selection: PhotosPickerItem?) {
        guard let selection, let item = photoPickerItem else { return }
        Task { await loadAndSubmit(selection: selection, item: item) }
    }

    private func loadAndSubmit(selection: PhotosPickerItem, item: TodoItem) async {
        photoPickerSelection = nil
        errorText = nil
        let data: Data?
        do {
            data = try await selection.loadTransferable(type: Data.self)
        } catch {
            errorText = "Couldn't open that photo. Try another one."
            photoPickerItem = nil
            return
        }
        guard let data, let image = UIImage(data: data) else {
            errorText = "Couldn't read that photo. Try another one."
            photoPickerItem = nil
            return
        }
        do {
            try await todoItems.submit(item, photo: image)
        } catch let flow as TodoItemFlowError {
            errorText = flow.errorDescription
        } catch {
            errorText = "Couldn't submit that photo."
        }
        photoPickerItem = nil
    }
}
