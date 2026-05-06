import SwiftUI

struct ItemEditView: View {
    enum Mode: Equatable {
        case create(listId: String)
        case edit(Todo)
    }

    let mode: Mode
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var todoService = TodoListService.shared

    @State private var title: String = ""
    @State private var description: String = ""
    @State private var hasDueDate: Bool = false
    @State private var dueDate: Date = Date()
    @State private var saving: Bool = false
    @State private var errorText: String?
    @State private var hydrated: Bool = false

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    titleField
                    descriptionField
                    dueDateBlock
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
        .navigationTitle(navTitle)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") { dismiss() }
                    .foregroundStyle(Color.slate)
                    .font(.dmSans(13))
            }
            ToolbarItem(placement: .confirmationAction) {
                Button(saving ? "Saving…" : "Save") { Task { await save() } }
                    .disabled(saving || trimmedTitle.isEmpty)
                    .foregroundStyle(canSave ? Color.brandNavy : Color.slateSoft)
                    .font(.dmSans(13, weight: .medium))
            }
        }
        .onAppear { hydrate() }
    }

    private var navTitle: String {
        if case .create = mode { return "New item" }
        return "Edit item"
    }

    private var trimmedTitle: String {
        title.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool { !trimmedTitle.isEmpty && !saving }

    private var titleField: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel("TITLE")
            TextField("", text: $title, prompt: Text("Add a title").foregroundColor(.slateSoft))
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.line).frame(height: 1)
                }
        }
    }

    private var descriptionField: some View {
        VStack(alignment: .leading, spacing: 6) {
            sectionLabel("DETAILS")
            TextField("", text: $description,
                      prompt: Text("Optional notes").foregroundColor(.slateSoft),
                      axis: .vertical)
                .font(.dmSans(13))
                .foregroundStyle(Color.brandNavy)
                .lineLimit(2...4)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.line).frame(height: 1)
                }
        }
    }

    private var dueDateBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            Toggle(isOn: $hasDueDate) {
                Text("Due date")
                    .font(.dmSans(13, weight: .medium))
                    .foregroundStyle(Color.brandNavy)
            }
            .tint(Color.brandSage)
            if hasDueDate {
                DatePicker("Due date",
                           selection: $dueDate,
                           displayedComponents: .date)
                    .labelsHidden()
                    .tint(Color.brandNavy)
            }
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text)
            .font(.dmSans(11, weight: .medium))
            .tracking(2)
            .foregroundStyle(Color.brandGold)
    }

    private func hydrate() {
        guard !hydrated else { return }
        hydrated = true
        if case .edit(let todo) = mode {
            title = todo.title
            description = todo.description ?? ""
            if let due = todo.dueDate {
                hasDueDate = true
                dueDate = due
            }
        }
    }

    private func save() async {
        saving = true
        errorText = nil
        do {
            switch mode {
            case .create(let listId):
                let order = (todoService.items[listId]?.count) ?? 0
                let todo = Todo(
                    id: nil,
                    title: trimmedTitle,
                    description: description.isEmpty ? nil : description,
                    listId: listId,
                    dueDate: hasDueDate ? dueDate : nil,
                    completed: false,
                    completedAt: nil,
                    completedBy: nil,
                    sortOrder: order,
                    createdAt: nil
                )
                try await todoService.addItem(todo)
            case .edit(let existing):
                var updated = existing
                updated.title = trimmedTitle
                updated.description = description.isEmpty ? nil : description
                updated.dueDate = hasDueDate ? dueDate : nil
                try await todoService.updateItem(updated)
            }
            onSaved()
            dismiss()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't save just now. Try again in a moment."
        }
        saving = false
    }
}
