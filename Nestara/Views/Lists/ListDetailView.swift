import SwiftUI

struct ListDetailView: View {
    let listId: String
    let onEdit: () -> Void
    let onDeleted: () -> Void

    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var todoService = TodoListService.shared

    @State private var inlineAddVisible: Bool = false
    @State private var inlineAddText: String = ""
    @State private var inlineSaving: Bool = false
    @State private var doneExpanded: Bool = false
    @State private var editingItem: Todo?
    @State private var creatingItem: Bool = false
    @State private var showDeleteAlert: Bool = false
    @State private var showArchiveAlert: Bool = false
    @State private var errorText: String?
    @FocusState private var inlineFocused: Bool

    private var list: TodoList? { todoService.lists.first { $0.id == listId } }
    private var items: [Todo] { todoService.items[listId] ?? [] }
    private var todoItems: [Todo] {
        items.filter { !$0.completed }.sorted { $0.sortOrder < $1.sortOrder }
    }
    private var doneItems: [Todo] {
        items.filter { $0.completed }.sorted {
            ($0.completedAt ?? Date.distantPast) > ($1.completedAt ?? Date.distantPast)
        }
    }

    private var role: Member.Role? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }?.role
    }

    private var canManageList: Bool {
        guard let list, let uid = auth.currentUser?.id else { return false }
        if list.createdBy == uid { return true }
        if let role { return PermissionGate.can(.editAnyList, as: role) }
        return false
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            if let list { content(list: list) } else { ProgressView().tint(Color.brandNavy) }
        }
        .navigationTitle("")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar { toolbarContent }
        .task { todoService.startListeningItems(listId: listId) }
        .onDisappear { todoService.stopListeningItems(listId: listId) }
        .sheet(item: $editingItem) { item in
            NavigationStack {
                ItemEditView(mode: .edit(item), onSaved: {})
            }
        }
        .sheet(isPresented: $creatingItem) {
            NavigationStack {
                ItemEditView(mode: .create(listId: listId), onSaved: {})
            }
        }
        .alert("Delete this list?",
               isPresented: $showDeleteAlert,
               actions: deleteAlertActions,
               message: { Text("All items will go with it.") })
        .alert("Archive this list?",
               isPresented: $showArchiveAlert,
               actions: archiveAlertActions,
               message: { Text("It'll move out of the way; you can restore later.") })
    }

    // MARK: - Toolbar

    @ToolbarContentBuilder
    private var toolbarContent: some ToolbarContent {
        ToolbarItem(placement: .topBarTrailing) {
            HStack(spacing: 14) {
                Button { creatingItem = true } label: {
                    Image(systemName: "plus")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                }
                if canManageList {
                    Menu {
                        Button("Edit list") { onEdit() }
                        Button("Archive") { showArchiveAlert = true }
                        Button("Delete", role: .destructive) { showDeleteAlert = true }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 14, weight: .medium))
                            .foregroundStyle(Color.brandNavy)
                    }
                }
            }
        }
    }

    // MARK: - Content

    private func content(list: TodoList) -> some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                header(list: list)
                if items.isEmpty {
                    emptyState
                    inlineAddRow
                } else {
                    todoSection
                    if !doneItems.isEmpty { doneSection }
                }
                if let errorText {
                    Text(errorText)
                        .font(.dmSans(12))
                        .foregroundStyle(Color.brandNavy)
                }
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 16)
        }
    }

    private func header(list: TodoList) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(list.name)
                .font(.fraunces(32, weight: .light))
                .foregroundStyle(Color.brandNavy)
            subHeader(list: list)
        }
    }

    @ViewBuilder
    private func subHeader(list: TodoList) -> some View {
        if list.kind == .yours {
            Text("Just for you")
                .font(.dmSans(12).italic())
                .foregroundStyle(Color.slate)
        } else {
            assigneeChips(list: list)
        }
    }

    private func assigneeChips(list: TodoList) -> some View {
        let members = list.assignedTo.compactMap { id in
            family.members.first { $0.id == id }
        }
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(members) { member in
                    assigneeChip(member)
                }
            }
        }
    }

    private func assigneeChip(_ member: Member) -> some View {
        HStack(spacing: 6) {
            AvatarView(member: member, size: .small)
            Text(member.displayName)
                .font(.dmSans(12, weight: .medium))
                .foregroundStyle(Color.brandNavy)
        }
        .padding(.leading, 4)
        .padding(.trailing, 12)
        .padding(.vertical, 4)
        .background(
            Capsule().fill(Color.member(member.color).opacity(0.16))
        )
    }

    // MARK: - Sections

    private var todoSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            sectionLabel("TO DO")
            VStack(spacing: 10) {
                ForEach(todoItems) { item in
                    rowFor(item: item)
                }
                inlineAddRow
            }
        }
    }

    private var doneSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button { withAnimation { doneExpanded.toggle() } } label: {
                HStack {
                    sectionLabel("DONE (\(doneItems.count))")
                    Spacer()
                    Image(systemName: doneExpanded ? "chevron.up" : "chevron.down")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Color.slate)
                }
            }
            .buttonStyle(.plain)
            if doneExpanded {
                VStack(spacing: 10) {
                    ForEach(doneItems) { item in
                        rowFor(item: item)
                    }
                }
            }
        }
        .padding(.top, 12)
    }

    private func rowFor(item: Todo) -> some View {
        TodoItemRowView(
            todo: item,
            onToggle: { Task { await toggle(item: item) } },
            onTap: { editingItem = item }
        )
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                Task { await delete(item: item) }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private var inlineAddRow: some View {
        Group {
            if inlineAddVisible {
                HStack(spacing: 10) {
                    TextField("",
                              text: $inlineAddText,
                              prompt: Text("Add an item")
                                .foregroundColor(.slateSoft))
                        .font(.dmSans(13))
                        .foregroundStyle(Color.brandNavy)
                        .focused($inlineFocused)
                        .submitLabel(.done)
                        .onSubmit { Task { await addInlineItem() } }
                    Button { Task { await addInlineItem() } } label: {
                        Text(inlineSaving ? "…" : "Add")
                            .font(.dmSans(12, weight: .medium))
                            .foregroundStyle(Color.brandNavy)
                    }
                    .buttonStyle(.plain)
                    .disabled(inlineSaving || inlineAddText.trimmingCharacters(in: .whitespaces).isEmpty)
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
            } else {
                Button {
                    inlineAddVisible = true
                    inlineFocused = true
                } label: {
                    HStack {
                        Image(systemName: "plus.circle")
                            .foregroundStyle(Color.brandGold)
                        Text("Add item")
                            .font(.dmSans(13, weight: .medium))
                            .foregroundStyle(Color.brandNavy)
                        Spacer()
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                }
                .buttonStyle(.plain)
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "checklist")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Color.brandGold)
            Text("This list is quiet for now.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("Add the first item with the plus button.")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    // MARK: - Actions

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(11, weight: .medium))
            .tracking(2)
            .foregroundStyle(Color.brandGold)
    }

    private func toggle(item: Todo) async {
        guard let id = item.id else { return }
        do {
            try await todoService.toggleCompleted(id, listId: listId)
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't save that change. Try again in a moment."
        }
    }

    private func delete(item: Todo) async {
        guard let id = item.id else { return }
        do {
            try await todoService.deleteItem(id, listId: listId)
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't delete that one. Try again in a moment."
        }
    }

    private func addInlineItem() async {
        let trimmed = inlineAddText.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        inlineSaving = true
        let order = (todoService.items[listId]?.count) ?? 0
        let todo = Todo(
            id: nil,
            title: trimmed,
            description: nil,
            listId: listId,
            dueDate: nil,
            completed: false,
            completedAt: nil,
            completedBy: nil,
            sortOrder: order,
            createdAt: nil
        )
        do {
            try await todoService.addItem(todo)
            inlineAddText = ""
            inlineFocused = true
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't add that one. Try again in a moment."
        }
        inlineSaving = false
    }

    @ViewBuilder
    private func deleteAlertActions() -> some View {
        Button("Cancel", role: .cancel) {}
        Button("Delete", role: .destructive) { Task { await deleteList() } }
    }

    @ViewBuilder
    private func archiveAlertActions() -> some View {
        Button("Cancel", role: .cancel) {}
        Button("Archive") { Task { await archiveList() } }
    }

    private func deleteList() async {
        do {
            try await todoService.deleteList(listId)
            onDeleted()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't delete just now. Try again in a moment."
        }
    }

    private func archiveList() async {
        do {
            try await todoService.archiveList(listId)
            onDeleted()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't archive just now. Try again in a moment."
        }
    }
}
