import SwiftUI
import PhotosUI

struct TasksView: View {
    enum Segment: String, CaseIterable, Hashable {
        case yours = "Yours"
        case family = "Family"
    }

    enum Route: Hashable {
        case detail(String)
        case library
        case newTask
        case assignFromTemplate(String)
        case editTask(String)
        case editTemplate(String)
    }

    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var choreService = ChoreService.shared
    @State private var router = TabRouter.shared

    @State private var path: [Route] = []
    @State private var segment: Segment = .yours
    @State private var showingChooser = false
    @State private var completing: Set<String> = []
    @State private var photoPickerChore: Chore?
    @State private var photoPickerItem: PhotosPickerItem?
    @State private var pendingDelegateChore: Chore?
    @State private var toastPoints: Int?
    @State private var toastDismissTask: Task<Void, Never>?
    @State private var feedbackTrigger: Int = 0
    @State private var completionErrorText: String?
    @State private var nudgeMessage: String?
    @State private var nudgeDismissTask: Task<Void, Never>?

    private var role: Member.Role? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }?.role
    }

    private var canCreate: Bool {
        guard let role else { return false }
        return PermissionGate.can(.createChore, as: role)
    }

    private var visibleChores: [Chore] {
        let all = choreService.chores
        switch segment {
        case .yours:
            guard let uid = auth.currentUser?.id else { return [] }
            return all.filter { $0.assignedTo == uid }
        case .family:
            return all
        }
    }

    private var sectionedChores: [(label: String, chores: [Chore])] {
        let cal = Calendar.current
        let now = Date()
        let tomorrow = cal.date(byAdding: .day, value: 1, to: now) ?? now
        var today: [Chore] = []
        var tomorrowList: [Chore] = []
        var thisWeek: [Chore] = []
        for chore in visibleChores {
            let dueToday = chore.isDueToday(now: now, calendar: cal)
            let dueTomorrow = chore.isDueToday(now: tomorrow, calendar: cal)
            if dueToday {
                today.append(chore)
            } else if dueTomorrow {
                tomorrowList.append(chore)
            } else {
                thisWeek.append(chore)
            }
        }
        var result: [(String, [Chore])] = []
        if !today.isEmpty { result.append(("Today", today)) }
        if !tomorrowList.isEmpty { result.append(("Tomorrow", tomorrowList)) }
        if !thisWeek.isEmpty { result.append(("This week", thisWeek)) }
        return result
    }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack(alignment: .top) {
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

                if let toastPoints {
                    TaskCompletionToast(pointsAwarded: toastPoints)
                        .padding(.top, 12)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }

                if let nudgeMessage {
                    QuietToast(message: nudgeMessage)
                        .padding(.top, 12)
                        .padding(.horizontal, 24)
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
            .navigationBarHidden(true)
            .navigationDestination(for: Route.self, destination: destinationView)
        }
        .tint(Color.brandNavy)
        .task(id: family.currentFamily?.id) { startListening() }
        .onChange(of: router.openTasksChooser) { _, newValue in
            if newValue && canCreate {
                showingChooser = true
                router.openTasksChooser = false
            } else if newValue {
                router.openTasksChooser = false
            }
        }
        .sheet(isPresented: $showingChooser) {
            TaskCreateChooserSheet(
                onLibrary: { closeChooserAndNavigate(to: .library) },
                onNewTask: { closeChooserAndNavigate(to: .newTask) }
            )
            .presentationDetents([.medium])
            .presentationDragIndicator(.visible)
        }
        .photosPicker(
            isPresented: photoPickerBinding,
            selection: $photoPickerItem,
            matching: .images
        )
        .onChange(of: photoPickerItem) { _, newValue in
            handlePhotoSelection(newValue)
        }
        .alert(
            "Mark complete on behalf of \(pendingDelegateChore.flatMap(assigneeName) ?? "them")?",
            isPresented: delegateAlertBinding,
            actions: delegateAlertActions,
            message: delegateAlertMessage
        )
        .sensoryFeedback(.success, trigger: feedbackTrigger)
        .alert(
            "Couldn't complete that",
            isPresented: completionErrorBinding,
            actions: { Button("OK", role: .cancel) { completionErrorText = nil } },
            message: { Text(completionErrorText ?? "") }
        )
    }

    private var completionErrorBinding: Binding<Bool> {
        Binding(
            get: { completionErrorText != nil },
            set: { newValue in if !newValue { completionErrorText = nil } }
        )
    }

    // MARK: - Top bar / segments

    private var topBar: some View {
        HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 4) {
                Text("NESTARA TASKS")
                    .font(.dmSans(11, weight: .medium))
                    .tracking(2)
                    .foregroundStyle(Color.brandGold)
                Text("Today")
                    .font(.fraunces(32, weight: .light))
                    .foregroundStyle(Color.brandNavy)
            }
            Spacer()
            if canCreate {
                Button { showingChooser = true } label: {
                    Image(systemName: "plus")
                        .font(.fraunces(20, weight: .light))
                        .foregroundStyle(Color.brandCream)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(Color.brandNavy))
                }
                .buttonStyle(.plain)
            }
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
            .frame(width: 80, alignment: .leading)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Content

    @ViewBuilder
    private var contentBlock: some View {
        if visibleChores.isEmpty {
            emptyView
        } else {
            VStack(alignment: .leading, spacing: 24) {
                ForEach(Array(sectionedChores.enumerated()), id: \.offset) { _, section in
                    sectionView(label: section.label, chores: section.chores)
                }
            }
        }
    }

    @ViewBuilder
    private var emptyView: some View {
        VStack(spacing: 12) {
            Image(systemName: "sparkles")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Color.brandGold)
            if canCreate && choreService.chores.isEmpty {
                Text("Add your first task.")
                    .font(.fraunces(20, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Button { showingChooser = true } label: {
                    Text("Create a task")
                        .font(.dmSans(13, weight: .medium))
                        .foregroundStyle(Color.brandCream)
                        .padding(.horizontal, 16)
                        .padding(.vertical, 10)
                        .background(Capsule().fill(Color.brandNavy))
                }
                .buttonStyle(.plain)
            } else {
                Text("Done for now.")
                    .font(.fraunces(20, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Text("Nothing on the list — enjoy the quiet.")
                    .font(.fraunces(13, weight: .light).italic())
                    .foregroundStyle(Color.slate)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 36)
    }

    private func sectionView(label: String, chores: [Chore]) -> some View {
        let counts = countsFor(chores)
        return VStack(alignment: .leading, spacing: 8) {
            if label != "Today" {
                Text(label)
                    .font(.fraunces(14, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
            }
            Text("\(counts.todo) to do · \(counts.done) done")
                .font(.fraunces(11, weight: .light).italic())
                .foregroundStyle(Color.slateSoft)
            VStack(spacing: 10) {
                ForEach(chores) { chore in
                    rowFor(chore)
                }
            }
            .padding(.top, 4)
        }
    }

    private func rowFor(_ chore: Chore) -> some View {
        let assigneeMember = family.members.first { $0.id == chore.assignedTo }
        let choreId = chore.id ?? ""
        let myUid = auth.currentUser?.id ?? ""
        let isDone = !choreId.isEmpty &&
            (choreService.isCompletedToday(choreId, by: myUid)
             || choreService.isCompletedToday(choreId, by: chore.assignedTo))
        let isCompleting = completing.contains(choreId)
        return TaskRowView(
            chore: chore,
            assignee: assigneeMember,
            isCompleted: isDone,
            isCompleting: isCompleting,
            isDueToday: chore.isDueToday(),
            onToggle: { handleCheckTap(chore) },
            onTap: {
                if let id = chore.id { path.append(.detail(id)) }
            }
        )
        .contextMenu {
            if canNudge(chore, isCompleted: isDone) {
                Button {
                    Task { await sendNudge(for: chore) }
                } label: {
                    Label("Send a gentle reminder", systemImage: "bell")
                }
            }
        }
    }

    // MARK: - Gentle nudge

    /// Parents only, and only for someone else's task that is still open today.
    private func canNudge(_ chore: Chore, isCompleted: Bool) -> Bool {
        guard let role, PermissionGate.can(.sendNudge, as: role) else { return false }
        guard let uid = auth.currentUser?.id, chore.assignedTo != uid else { return false }
        guard chore.id != nil, !isCompleted else { return false }
        return chore.isDueToday()
    }

    private func sendNudge(for chore: Chore) async {
        guard let choreId = chore.id,
              let familyId = family.currentFamily?.id else { return }
        do {
            try await FunctionsService.shared.sendNudge(
                familyId: familyId,
                target: .chore,
                itemId: choreId
            )
            showNudgeMessage("Reminder on its way.")
        } catch {
            showNudgeMessage(error.localizedDescription)
        }
    }

    private func showNudgeMessage(_ message: String) {
        nudgeDismissTask?.cancel()
        withAnimation(.easeOut(duration: 0.25)) { nudgeMessage = message }
        nudgeDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.6))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.2)) { nudgeMessage = nil }
        }
    }

    private func countsFor(_ chores: [Chore]) -> (todo: Int, done: Int) {
        var todo = 0
        var done = 0
        let myUid = auth.currentUser?.id ?? ""
        for chore in chores {
            let id = chore.id ?? ""
            let isDone = !id.isEmpty &&
                (choreService.isCompletedToday(id, by: chore.assignedTo)
                 || choreService.isCompletedToday(id, by: myUid))
            if isDone { done += 1 } else { todo += 1 }
        }
        return (todo, done)
    }

    // MARK: - Completion flow

    private func handleCheckTap(_ chore: Chore) {
        guard let uid = auth.currentUser?.id else { return }
        guard chore.isDueToday() else { return }
        if chore.assignedTo != uid && role == .parent {
            pendingDelegateChore = chore
            return
        }
        if chore.assignedTo != uid { return }
        if chore.photoRequired {
            photoPickerChore = chore
            return
        }
        Task { await completeNoPhoto(chore) }
    }

    private func completeNoPhoto(_ chore: Chore) async {
        guard let myself = currentMember(),
              let choreId = chore.id else { return }
        await runCompletion(chore: chore, member: myself, photo: nil, choreId: choreId)
    }

    @MainActor
    private func runCompletion(chore: Chore,
                               member: Member,
                               photo: UIImage?,
                               choreId: String,
                               delegated: Bool = false) async {
        completing.insert(choreId)
        defer { completing.remove(choreId) }
        do {
            try await choreService.completeChore(chore, by: member, photo: photo,
                                                 delegated: delegated)
            feedbackTrigger += 1
            showToast(points: chore.pointsAwarded(completedAt: Date()))
        } catch {
            completionErrorText = (error as? LocalizedError)?.errorDescription
                ?? "Something didn't quite work. Try again in a moment."
        }
    }

    private func showToast(points: Int) {
        toastDismissTask?.cancel()
        withAnimation(.easeOut(duration: 0.25)) { toastPoints = points }
        toastDismissTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2))
            withAnimation(.easeIn(duration: 0.2)) { toastPoints = nil }
        }
    }

    private func currentMember() -> Member? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }
    }

    // MARK: - Photo picker

    private var photoPickerBinding: Binding<Bool> {
        Binding(
            get: { photoPickerChore != nil },
            set: { newValue in if !newValue { photoPickerChore = nil } }
        )
    }

    private func handlePhotoSelection(_ item: PhotosPickerItem?) {
        guard let item, let chore = photoPickerChore else { return }
        Task { await loadAndComplete(item: item, chore: chore) }
    }

    private func loadAndComplete(item: PhotosPickerItem, chore: Chore) async {
        guard let myself = currentMember(), let choreId = chore.id else { return }
        photoPickerItem = nil
        let data = try? await item.loadTransferable(type: Data.self)
        guard let data, let image = UIImage(data: data) else { return }
        await runCompletion(chore: chore, member: myself, photo: image, choreId: choreId)
        photoPickerChore = nil
    }

    // MARK: - Delegate alert

    private var delegateAlertBinding: Binding<Bool> {
        Binding(
            get: { pendingDelegateChore != nil },
            set: { newValue in if !newValue { pendingDelegateChore = nil } }
        )
    }

    @ViewBuilder
    private func delegateAlertActions() -> some View {
        Button("Cancel", role: .cancel) {}
        // Capture the chore synchronously here. The alert binding setter
        // nils pendingDelegateChore on dismiss, racing the Task; reading
        // it inside the async block was the cause of the no-op confirm.
        let chore = pendingDelegateChore
        Button("Mark complete") {
            guard let chore else { return }
            Task { await delegateComplete(chore: chore) }
        }
    }

    private func delegateAlertMessage() -> some View {
        Text("Recording the completion in their column.")
    }

    private func delegateComplete(chore: Chore) async {
        guard let myself = currentMember(),
              let choreId = chore.id else { return }
        await runCompletion(chore: chore, member: myself, photo: nil,
                            choreId: choreId, delegated: true)
    }

    private func assigneeName(_ chore: Chore) -> String? {
        family.members.first { $0.id == chore.assignedTo }?.displayName
    }

    // MARK: - Navigation

    private func closeChooserAndNavigate(to route: Route) {
        showingChooser = false
        Task {
            try? await Task.sleep(for: .milliseconds(220))
            path.append(route)
        }
    }

    @ViewBuilder
    private func destinationView(for route: Route) -> some View {
        switch route {
        case .detail(let choreId): detailDestination(choreId: choreId)
        case .library: libraryDestination
        case .newTask: TaskEditView(mode: .create, onSaved: { path.removeAll() })
        case .assignFromTemplate(let templateId): assignDestination(templateId: templateId)
        case .editTask(let choreId): editTaskDestination(choreId: choreId)
        case .editTemplate(let templateId): editTemplateDestination(templateId: templateId)
        }
    }

    @ViewBuilder
    private func detailDestination(choreId: String) -> some View {
        if let chore = choreService.chores.first(where: { $0.id == choreId }) {
            TaskDetailView(
                chore: chore,
                onEdit: {
                    path.removeLast()
                    Task {
                        try? await Task.sleep(for: .milliseconds(220))
                        path.append(.editTask(choreId))
                    }
                },
                onArchived: { path.removeAll() }
            )
        }
    }

    private var libraryDestination: some View {
        TaskLibraryView(
            onAssign: { template in
                guard let id = template.id else { return }
                path.append(.assignFromTemplate(id))
            },
            onEdit: { template in
                guard let id = template.id else { return }
                path.append(.editTemplate(id))
            }
        )
    }

    @ViewBuilder
    private func assignDestination(templateId: String) -> some View {
        if let template = choreService.templates.first(where: { $0.id == templateId }) {
            TaskAssignFromTemplateView(template: template, onSaved: { path.removeAll() })
        }
    }

    @ViewBuilder
    private func editTaskDestination(choreId: String) -> some View {
        if let chore = choreService.chores.first(where: { $0.id == choreId }) {
            TaskEditView(mode: .edit(chore), onSaved: { path.removeAll() })
        }
    }

    @ViewBuilder
    private func editTemplateDestination(templateId: String) -> some View {
        if let template = choreService.templates.first(where: { $0.id == templateId }) {
            TaskEditView(mode: .editTemplate(template), onSaved: { path.removeLast() })
        }
    }

    private func startListening() {
        guard let familyId = family.currentFamily?.id else {
            choreService.stopListening()
            return
        }
        choreService.startListening(familyId: familyId)
    }
}

#Preview { TasksView() }
