import SwiftUI

struct HomeView: View {
    /// A parsed quick-add line on its way to the event editor for final review.
    struct EventDraft: Identifiable {
        let id = UUID()
        let title: String
        let start: Date
    }

    enum Route: Hashable {
        case circle
        case recognition
        case settings
        case activity
        case emailPrefs
        case notificationSettings
        case privacy
        case about
        case approvals
    }

    @State private var viewModel = HomeViewModel()
    @State private var family = FamilyService.shared
    @State private var auth = AuthService.shared
    @State private var tabRouter = TabRouter.shared

    @State private var path: [Route] = []
    @State private var showProfile = false
    @State private var showQuickAdd = false
    @State private var showCreateEvent = false
    @State private var draftEvent: EventDraft?
    @State private var quickAddNotice: String?
    @State private var quickAddNoticeTask: Task<Void, Never>?

    private var canAddTasks: Bool {
        guard let role = viewModel.currentMember?.role else { return false }
        return PermissionGate.can(.createChore, as: role)
    }

    var body: some View {
        NavigationStack(path: $path) {
            ZStack(alignment: .bottomTrailing) {
                Color.brandCream.ignoresSafeArea()
                scrollContent
                fab
                    .padding(.trailing, 22)
                    .padding(.bottom, 22)
                if let quickAddNotice {
                    QuietToast(message: quickAddNotice)
                        .padding(.bottom, 96)
                        .frame(maxWidth: .infinity, alignment: .center)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .navigationDestination(for: Route.self, destination: destinationView)
        }
        .tint(Color.brandNavy)
        .task(id: family.currentFamily?.id) { warmEventsListener() }
        .sheet(isPresented: $showProfile) { profileSheet }
        .sheet(isPresented: $showQuickAdd) { quickAddSheet }
        .sheet(isPresented: $showCreateEvent) {
            EventEditView(mode: .create(start: Date()))
        }
        .sheet(item: $draftEvent) { draft in
            EventEditView(mode: .create(start: draft.start, title: draft.title))
        }
    }

    // MARK: - Scroll content

    private var scrollContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 26) {
                topBar
                greetingBlock
                heroCard
                if viewModel.pendingApprovalsCount > 0 {
                    approvalsChip
                }
                statsRow
                todaysDaysSection
                familyFlowSection
            }
            .padding(.horizontal, 24)
            .padding(.top, 8)
            .padding(.bottom, 110)
        }
        .refreshable { await viewModel.refresh() }
    }

    private var approvalsChip: some View {
        Button { path.append(.approvals) } label: {
            HStack(spacing: 12) {
                Image(systemName: "checkmark.circle")
                    .font(.system(size: 18, weight: .regular))
                    .foregroundStyle(Color.brandGold)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Awaiting your review")
                        .font(.dmSans(13, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                    Text(viewModel.pendingApprovalsCount == 1
                         ? "1 submission"
                         : "\(viewModel.pendingApprovalsCount) submissions")
                        .font(.dmSans(12))
                        .foregroundStyle(Color.slate)
                }
                Spacer()
                Image(systemName: "chevron.right")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(Color.slateSoft)
            }
            .padding(14)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.goldPale, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack {
            Spacer()
            Button { showProfile = true } label: {
                ZStack(alignment: .topTrailing) {
                    if let member = viewModel.currentMember {
                        AvatarView(member: member, size: .medium)
                    } else {
                        AvatarView(initial: "?", color: Color.brandNavy, size: .medium)
                    }
                    if viewModel.pendingApprovalsCount > 0 {
                        Circle()
                            .fill(Color.brandGold)
                            .frame(width: 10, height: 10)
                            .overlay(Circle().stroke(Color.brandCream, lineWidth: 2))
                            .offset(x: 2, y: -2)
                            .accessibilityHidden(true)
                    }
                }
            }
            .buttonStyle(.plain)
            .accessibilityLabel(
                viewModel.pendingApprovalsCount > 0
                ? "Profile menu, \(viewModel.pendingApprovalsCount) submissions awaiting review"
                : "Profile menu"
            )
        }
    }

    // MARK: - Greeting

    private var greetingBlock: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(viewModel.greeting)
                .font(.fraunces(28, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text(viewModel.firstName + ".")
                .font(.fraunces(28, weight: .light).italic())
                .foregroundStyle(Color.brandNavy)
        }
    }

    // MARK: - Hero card

    private var heroCard: some View {
        ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .fill(Color.surfacePaper)
            RadialGradient(
                colors: [Color.goldPale.opacity(0.55), Color.goldPale.opacity(0)],
                center: UnitPoint(x: 0.95, y: 0.05),
                startRadius: 4,
                endRadius: 220
            )
            .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
            VStack(alignment: .leading, spacing: 8) {
                Text("TODAY")
                    .font(.dmSans(11, weight: .medium))
                    .tracking(2)
                    .foregroundStyle(Color.brandGold)
                Text(viewModel.rotatingMicrocopy)
                    .font(.fraunces(19, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(20)
        }
        .overlay(
            RoundedRectangle(cornerRadius: 20, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
    }

    // MARK: - Stats row

    private var statsRow: some View {
        HStack(spacing: 12) {
            statCard(label: "TASKS",
                     number: viewModel.taskCount,
                     hint: "due today") {
                tabRouter.selection = .tasks
            }
            statCard(label: "ITEMS",
                     number: viewModel.openItemsCount,
                     hint: "open") {
                tabRouter.selection = .lists
            }
            statCard(label: "POINTS",
                     number: viewModel.myMonthlyPoints,
                     hint: "this month") {
                path.append(.recognition)
            }
        }
    }

    private func statCard(label: String,
                          number: Int,
                          hint: String,
                          action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 6) {
                Text(label)
                    .font(.dmSans(10, weight: .medium))
                    .tracking(1.5)
                    .foregroundStyle(Color.brandGold)
                Text("\(number)")
                    .font(.fraunces(28, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Text(hint)
                    .font(.dmSans(10))
                    .foregroundStyle(Color.slate)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(Color.lineSoft, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    // MARK: - Today's days

    @ViewBuilder
    private var todaysDaysSection: some View {
        let evs = viewModel.todaysEvents
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "TODAY'S DAYS",
                          seeAll: { tabRouter.selection = .days })
            if evs.isEmpty {
                Text("Nothing on today.")
                    .font(.fraunces(13, weight: .light).italic())
                    .foregroundStyle(Color.slate)
                    .padding(.vertical, 6)
            } else {
                VStack(spacing: 8) {
                    ForEach(Array(evs.prefix(4))) { event in
                        eventRow(event)
                    }
                }
            }
        }
    }

    private func eventRow(_ event: Event) -> some View {
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        let timeText = event.isAllDay ? "All day" : formatter.string(from: event.start)
        return HStack(spacing: 12) {
            Text(timeText)
                .font(.fraunces(13, weight: .light))
                .foregroundStyle(Color.brandNavy)
                .frame(width: 76, alignment: .leading)
            Text(event.title)
                .font(.dmSans(13))
                .foregroundStyle(Color.brandNavy)
                .lineLimit(1)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
    }

    // MARK: - Family flow

    @ViewBuilder
    private var familyFlowSection: some View {
        let recent = viewModel.recentActivity
        VStack(alignment: .leading, spacing: 10) {
            sectionHeader(title: "FAMILY FLOW",
                          seeAll: { path.append(.activity) })
            if recent.isEmpty {
                Text("Nothing's flowed yet.")
                    .font(.fraunces(13, weight: .light).italic())
                    .foregroundStyle(Color.slate)
            } else {
                VStack(spacing: 8) {
                    ForEach(recent) { event in
                        ActivityRowView(event: event, member: memberFor(event))
                    }
                }
            }
        }
    }

    private func memberFor(_ event: ActivityEvent) -> Member? {
        family.members.first { $0.id == event.userId }
    }

    // MARK: - Section header

    private func sectionHeader(title: String, seeAll: @escaping () -> Void) -> some View {
        HStack {
            Text(title)
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Spacer()
            Button(action: seeAll) {
                Text("See all")
                    .font(.dmSans(12, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - FAB

    private var fab: some View {
        Button { showQuickAdd = true } label: {
            Image(systemName: "plus")
                .font(.fraunces(26, weight: .light))
                .foregroundStyle(Color.brandCream)
                .frame(width: 56, height: 56)
                .background(Circle().fill(Color.brandNavy))
                .shadow(color: Color.brandNavy.opacity(0.18), radius: 14, x: 0, y: 8)
        }
        .buttonStyle(.plain)
    }

    // MARK: - Sheets

    private var profileSheet: some View {
        ProfileMenuView { destination in
            showProfile = false
            Task {
                try? await Task.sleep(for: .milliseconds(220))
                path.append(destination)
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var quickAddSheet: some View {
        QuickAddSheet(
            canAddTasks: canAddTasks,
            onPickDay: {
                dismissQuickAddThen { showCreateEvent = true }
            },
            onPickTask: {
                dismissQuickAddThen {
                    tabRouter.selection = .tasks
                    tabRouter.openTasksChooser = true
                }
            },
            onPickListItem: {
                dismissQuickAddThen { tabRouter.selection = .lists }
            },
            onPickShopping: {
                dismissQuickAddThen {
                    tabRouter.selection = .shop
                    tabRouter.focusShopInput = true
                }
            },
            onDraftEvent: { title, start in
                dismissQuickAddThen {
                    draftEvent = EventDraft(title: title, start: start)
                }
            },
            onAddToLists: { title in
                dismissQuickAddThen {
                    Task { await addToLists(title) }
                }
            },
            onAddToShop: { title in
                dismissQuickAddThen {
                    Task { await addToShop(title) }
                }
            },
            onDraftTask: { _ in
                dismissQuickAddThen {
                    tabRouter.selection = .tasks
                    tabRouter.openTasksChooser = true
                }
            }
        )
        .presentationDetents([.medium])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Quick add routing

    private func addToLists(_ title: String) async {
        do {
            try await TodoItemService.shared.createPersonal(title: title, dueDate: nil)
            showQuickAddNotice("Added to your list.")
        } catch {
            showQuickAddNotice(error.localizedDescription)
        }
    }

    private func addToShop(_ title: String) async {
        do {
            try await ShoppingService.shared.addItem(title)
            showQuickAddNotice("Added to Shop.")
        } catch {
            showQuickAddNotice(error.localizedDescription)
        }
    }

    private func showQuickAddNotice(_ message: String) {
        quickAddNoticeTask?.cancel()
        withAnimation(.easeOut(duration: 0.25)) { quickAddNotice = message }
        quickAddNoticeTask = Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.4))
            guard !Task.isCancelled else { return }
            withAnimation(.easeIn(duration: 0.2)) { quickAddNotice = nil }
        }
    }

    private func dismissQuickAddThen(_ action: @escaping () -> Void) {
        showQuickAdd = false
        Task {
            try? await Task.sleep(for: .milliseconds(220))
            action()
        }
    }

    // MARK: - Routes

    @ViewBuilder
    private func destinationView(for route: Route) -> some View {
        switch route {
        case .circle:
            CircleView()
        case .recognition:
            RecognitionView()
        case .settings:
            AppSettingsView(
                onOpenNotifications: { path.append(.notificationSettings) },
                onOpenPrivacy: { path.append(.privacy) },
                onOpenAbout: { path.append(.about) }
            )
        case .activity:
            ActivityFeedView()
        case .emailPrefs:
            EmailPreferencesView()
        case .notificationSettings:
            NotificationSettingsView()
        case .privacy:
            PrivacyView()
        case .about:
            AboutView()
        case .approvals:
            ApprovalQueueView()
        }
    }

    private func placeholderView(title: String, subtitle: String) -> some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            VStack(spacing: 12) {
                Text(title)
                    .font(.fraunces(28, weight: .light))
                    .foregroundStyle(Color.brandNavy)
                Text(subtitle)
                    .font(.fraunces(15, weight: .light).italic())
                    .foregroundStyle(Color.slate)
                    .multilineTextAlignment(.center)
                    .padding(.horizontal, 32)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Listener warming

    private func warmEventsListener() {
        guard let familyId = family.currentFamily?.id else { return }
        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let start = cal.date(byAdding: .day, value: -7, to: today) ?? today
        let end = cal.date(byAdding: .day, value: 30, to: today) ?? today
        EventService.shared.startListening(
            familyId: familyId,
            range: DateInterval(start: start, end: end)
        )
    }
}

#Preview { HomeView() }
