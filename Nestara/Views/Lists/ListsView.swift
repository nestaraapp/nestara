import SwiftUI

struct ListsView: View {
    enum Segment: String, CaseIterable, Hashable {
        case yours = "Yours"
        case assigned = "Assigned"
    }

    enum Route: Hashable {
        case detail(String)
        case newList
        case editList(String)
    }

    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var todoService = TodoListService.shared

    @State private var path: [Route] = []
    @State private var segment: Segment = .yours

    private var splitLists: (yours: [TodoList], assigned: [TodoList]) {
        guard let uid = auth.currentUser?.id else { return ([], []) }
        return todoService.listsVisible(to: uid)
    }

    private var visibleLists: [TodoList] {
        switch segment {
        case .yours: return splitLists.yours
        case .assigned: return splitLists.assigned
        }
    }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack {
                Color.brandCream.ignoresSafeArea()
                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        topBar
                        segmentRow
                        contentBlock
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(for: Route.self, destination: destinationView)
        }
        .tint(Color.brandNavy)
        .task(id: family.currentFamily?.id) { startListening() }
        .task(id: listIdsKey) { attachItemListeners() }
    }

    private var listIdsKey: String {
        todoService.lists.compactMap { $0.id }.joined(separator: ",")
    }

    // MARK: - Top bar / segment row

    private var topBar: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("NESTARA LISTS")
                    .font(.dmSans(11, weight: .medium))
                    .tracking(2)
                    .foregroundStyle(Color.brandGold)
                Text("Lists")
                    .font(.fraunces(32, weight: .light))
                    .foregroundStyle(Color.brandNavy)
            }
            Spacer()
            Button { path.append(.newList) } label: {
                Image(systemName: "plus")
                    .font(.fraunces(20, weight: .light))
                    .foregroundStyle(Color.brandCream)
                    .frame(width: 36, height: 36)
                    .background(Circle().fill(Color.brandNavy))
            }
            .buttonStyle(.plain)
        }
    }

    private var segmentRow: some View {
        HStack(spacing: 24) {
            ForEach(Segment.allCases, id: \.self) { seg in
                segmentButton(seg)
            }
            Spacer()
        }
    }

    private func segmentButton(_ seg: Segment) -> some View {
        Button { segment = seg } label: {
            VStack(spacing: 6) {
                Text(seg.rawValue)
                    .font(.dmSans(14, weight: .medium))
                    .foregroundStyle(segment == seg ? Color.brandNavy : Color.slate)
                Rectangle()
                    .fill(segment == seg ? Color.brandGold : Color.clear)
                    .frame(height: 1.5)
            }
            .frame(width: 100, alignment: .leading)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Content

    @ViewBuilder
    private var contentBlock: some View {
        if visibleLists.isEmpty {
            emptyState
        } else {
            VStack(spacing: 12) {
                ForEach(visibleLists) { list in
                    cardLink(for: list)
                }
            }
        }
    }

    private func cardLink(for list: TodoList) -> some View {
        Button {
            if let id = list.id { path.append(.detail(id)) }
        } label: {
            ListCardView(
                list: list,
                itemCount: itemCount(list),
                doneCount: doneCount(list),
                assignees: assignees(for: list)
            )
        }
        .buttonStyle(.plain)
    }

    private func itemCount(_ list: TodoList) -> Int {
        guard let id = list.id else { return 0 }
        return todoService.items[id]?.count ?? 0
    }

    private func doneCount(_ list: TodoList) -> Int {
        guard let id = list.id else { return 0 }
        return todoService.items[id]?.filter(\.completed).count ?? 0
    }

    private func assignees(for list: TodoList) -> [Member] {
        list.assignedTo.compactMap { id in
            family.members.first { $0.id == id }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "checklist")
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
        switch segment {
        case .yours: return "No personal lists yet."
        case .assigned: return "Nothing shared with you yet."
        }
    }

    private var emptyMessage: String {
        switch segment {
        case .yours: return "Use the plus to add your first list."
        case .assigned: return "When someone shares a list with you, it'll show up here."
        }
    }

    // MARK: - Navigation

    @ViewBuilder
    private func destinationView(for route: Route) -> some View {
        switch route {
        case .detail(let listId):
            ListDetailView(
                listId: listId,
                onEdit: {
                    path.removeLast()
                    Task {
                        try? await Task.sleep(for: .milliseconds(220))
                        path.append(.editList(listId))
                    }
                },
                onDeleted: { path.removeAll() }
            )
        case .newList:
            ListEditView(mode: .create, onSaved: { path.removeAll() })
        case .editList(let listId):
            if let list = todoService.lists.first(where: { $0.id == listId }) {
                ListEditView(mode: .edit(list), onSaved: { path.removeAll() })
            }
        }
    }

    // MARK: - Listening lifecycle

    private func startListening() {
        guard let familyId = family.currentFamily?.id else {
            todoService.stopListening()
            return
        }
        todoService.startListening(familyId: familyId)
    }

    private func attachItemListeners() {
        for list in todoService.lists {
            if let id = list.id { todoService.startListeningItems(listId: id) }
        }
    }
}

#Preview { ListsView() }
