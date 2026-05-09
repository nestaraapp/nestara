import SwiftUI

struct YoursTabView: View {
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var todoItems = TodoItemService.shared

    @State private var editingItem: TodoItem?
    @State private var errorText: String?

    private var pending: [TodoItem] {
        todoItems.yoursItems
            .filter { $0.status == .pending }
            .sorted { lhs, rhs in
                switch (lhs.dueDate, rhs.dueDate) {
                case let (lhsDate?, rhsDate?): return lhsDate < rhsDate
                case (_?, nil): return true
                case (nil, _?): return false
                default:
                    return (lhs.createdAt ?? Date()) < (rhs.createdAt ?? Date())
                }
            }
    }

    private var completed: [TodoItem] {
        todoItems.yoursItems
            .filter { $0.status == .completed }
            .sorted { ($0.completedAt ?? Date()) > ($1.completedAt ?? Date()) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            if pending.isEmpty && completed.isEmpty {
                emptyState
            } else {
                if !pending.isEmpty {
                    pendingSection
                }
                if !completed.isEmpty {
                    completedSection
                }
            }
            if let errorText {
                Text(errorText)
                    .font(.dmSans(13))
                    .foregroundStyle(Color.brandClay)
            }
        }
        .sheet(item: $editingItem) { item in
            TodoItemEditorSheet(mode: .edit(item)) { editingItem = nil }
        }
    }

    private var pendingSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(pending) { item in
                TodoItemRowView(item: item,
                                recipientMember: nil,
                                onPrimaryTap: { editingItem = item },
                                onCheckboxTap: { Task { await complete(item) } })
            }
        }
    }

    private var completedSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DONE")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.slate)
                .padding(.top, 8)
            ForEach(completed) { item in
                TodoItemRowView(item: item,
                                recipientMember: nil,
                                onPrimaryTap: { editingItem = item },
                                onCheckboxTap: { Task { await reopen(item) } })
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "checklist")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Color.brandGold)
            Text("Nothing on your list.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("Add something to start the day.")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private func complete(_ item: TodoItem) async {
        do {
            try await todoItems.markPersonalComplete(item)
        } catch let flow as TodoItemFlowError {
            errorText = flow.errorDescription
        } catch {
            errorText = "Couldn't mark complete. \(error.localizedDescription)"
        }
    }

    private func reopen(_ item: TodoItem) async {
        do {
            try await todoItems.reopenPersonal(item)
        } catch let flow as TodoItemFlowError {
            errorText = flow.errorDescription
        } catch {
            errorText = "Couldn't reopen. \(error.localizedDescription)"
        }
    }
}
