import SwiftUI

struct ApprovalQueueView: View {
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var todoItems = TodoItemService.shared

    @State private var rejectingItem: TodoItem?
    @State private var rejectReason: String = ""
    @State private var working: Set<String> = []
    @State private var errorText: String?

    private var pending: [TodoItem] {
        todoItems.sharedItems
            .filter { $0.status == .submitted }
            .sorted { ($0.completedAt ?? .distantPast) < ($1.completedAt ?? .distantPast) }
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    header
                    if pending.isEmpty {
                        emptyState
                    } else {
                        ForEach(pending) { item in
                            row(for: item)
                        }
                    }
                    if let errorText {
                        Text(errorText)
                            .font(.dmSans(13))
                            .foregroundStyle(Color.brandClay)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .alert("Send back for another try?", isPresented: rejectBinding,
               actions: rejectAlertActions,
               message: rejectAlertMessage)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("REVIEW")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text("Awaiting review")
                .font(.fraunces(28, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
        .padding(.bottom, 4)
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "tray")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Color.brandGold)
            Text("All clear.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("Nothing waiting on your review.")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    private func row(for item: TodoItem) -> some View {
        let submitter = family.members.first { $0.id == item.completedBy }
        let isWorking = working.contains(item.id ?? "")
        return VStack(alignment: .leading, spacing: 12) {
            submitterHeader(submitter: submitter, item: item)
            Text(item.title)
                .font(.fraunces(18, weight: .light))
                .foregroundStyle(Color.brandNavy)
            if let urlString = item.photoUrl, let url = URL(string: urlString) {
                photoView(url: url)
            }
            pointsRow(item: item)
            actionRow(item: item, isWorking: isWorking)
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .stroke(Color.lineSoft, lineWidth: 1)
        )
    }

    private func submitterHeader(submitter: Member?, item: TodoItem) -> some View {
        HStack(spacing: 10) {
            if let submitter {
                AvatarView(member: submitter, size: .small)
                Text(submitter.displayName)
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
            }
            Spacer()
            if item.kind == .upForGrabs {
                Text("UP FOR GRABS")
                    .font(.dmSans(10, weight: .medium))
                    .tracking(1.5)
                    .foregroundStyle(Color.brandGold)
            }
        }
    }

    private func photoView(url: URL) -> some View {
        AsyncImage(url: url) { phase in
            switch phase {
            case .empty:
                Rectangle().fill(Color.surfaceCreamSoft).frame(height: 160)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            case .success(let img):
                img.resizable().scaledToFill()
                    .frame(maxWidth: .infinity).frame(height: 220)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            case .failure:
                Rectangle().fill(Color.surfaceCreamSoft).frame(height: 80)
                    .overlay(Text("Couldn't load photo")
                        .font(.dmSans(12)).foregroundStyle(Color.slate))
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            @unknown default:
                EmptyView()
            }
        }
    }

    private func pointsRow(item: TodoItem) -> some View {
        HStack(spacing: 10) {
            if item.points > 0 {
                Text("\(item.points)pt")
                    .font(.dmSans(11, weight: .medium))
                    .foregroundStyle(Color.brandGold)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .fill(Color.goldPale)
                    )
            }
            Spacer()
        }
    }

    private func actionRow(item: TodoItem, isWorking: Bool) -> some View {
        HStack(spacing: 10) {
            Button {
                rejectingItem = item
                rejectReason = ""
            } label: {
                Text("Send back")
                    .font(.dmSans(14, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .stroke(Color.line, lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)
            .disabled(isWorking)

            Button {
                Task { await approve(item) }
            } label: {
                Text(isWorking ? "Working" : "Approve")
                    .font(.dmSans(14, weight: .medium))
                    .foregroundStyle(Color.brandCream)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.brandNavy)
                    )
            }
            .buttonStyle(.plain)
            .disabled(isWorking)
        }
    }

    // MARK: - Reject alert

    private var rejectBinding: Binding<Bool> {
        Binding(
            get: { rejectingItem != nil },
            set: { newValue in if !newValue { rejectingItem = nil } }
        )
    }

    @ViewBuilder
    private func rejectAlertActions() -> some View {
        TextField("Reason (optional)", text: $rejectReason)
        let pendingItem = rejectingItem
        Button("Send back", role: .destructive) {
            guard let pendingItem else { return }
            let reasonCopy = rejectReason
            Task { await reject(pendingItem, reason: reasonCopy) }
        }
        Button("Cancel", role: .cancel) {}
    }

    private func rejectAlertMessage() -> some View {
        Text("They'll see this when they retry.")
    }

    // MARK: - Actions

    private func approve(_ item: TodoItem) async {
        guard let id = item.id else { return }
        working.insert(id)
        defer { working.remove(id) }
        do {
            try await todoItems.approve(item)
        } catch let flow as TodoItemFlowError {
            errorText = flow.errorDescription
        } catch {
            errorText = "Couldn't approve right now."
        }
    }

    private func reject(_ item: TodoItem, reason: String) async {
        guard let id = item.id else { return }
        working.insert(id)
        defer { working.remove(id) }
        let trimmed = reason.trimmingCharacters(in: .whitespacesAndNewlines)
        do {
            try await todoItems.reject(item, reason: trimmed.isEmpty ? nil : trimmed)
        } catch let flow as TodoItemFlowError {
            errorText = flow.errorDescription
        } catch {
            errorText = "Couldn't send that back right now."
        }
    }
}
