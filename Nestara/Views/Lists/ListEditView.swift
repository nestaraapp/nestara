import SwiftUI

struct ListEditView: View {
    enum Mode: Equatable {
        case create
        case edit(TodoList)
    }

    let mode: Mode
    let onSaved: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var todoService = TodoListService.shared

    @State private var name: String = ""
    @State private var kind: ListKind = .yours
    @State private var assignedTo: Set<String> = []
    @State private var icon: String?
    @State private var accentColor: String?
    @State private var saving: Bool = false
    @State private var errorText: String?
    @State private var hydrated: Bool = false

    private static let homeSymbols: [String] = [
        "list.bullet", "house", "cart", "fork.knife", "leaf", "tshirt",
        "book", "graduationcap", "pawprint", "heart", "wrench.and.screwdriver",
        "gift", "airplane", "car", "bag", "sparkles"
    ]

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    nameBlock
                    kindBlock
                    if kind == .assigned { assigneeBlock }
                    iconBlock
                    accentBlock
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
                    .disabled(saving || !canSave)
                    .foregroundStyle(canSave ? Color.brandNavy : Color.slateSoft)
                    .font(.dmSans(13, weight: .medium))
            }
        }
        .onAppear { hydrate() }
    }

    private var navTitle: String {
        if case .create = mode { return "New list" }
        return "Edit list"
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var canSave: Bool {
        !trimmedName.isEmpty && (kind == .yours || !assignedTo.isEmpty)
    }

    // MARK: - Sections

    private var nameBlock: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("Name your list")
                .font(.fraunces(24, weight: .light))
                .foregroundStyle(Color.brandNavy)
            TextField("", text: $name,
                      prompt: Text("Errands, House projects, …")
                        .foregroundColor(.slateSoft))
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
                .padding(.bottom, 6)
                .overlay(alignment: .bottom) {
                    Rectangle().fill(Color.line).frame(height: 1)
                }
        }
    }

    private var kindBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("WHAT KIND OF LIST IS THIS?")
            kindCard(.yours,
                     title: "Yours",
                     subtitle: "Just for you. Nobody else sees it.")
            kindCard(.assigned,
                     title: "Assigned",
                     subtitle: "Share with one or more family members.")
        }
    }

    private func kindCard(_ value: ListKind,
                          title: String,
                          subtitle: String) -> some View {
        let active = kind == value
        return Button {
            kind = value
            if value == .yours { assignedTo = [] }
        } label: {
            HStack(alignment: .center, spacing: 14) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(title)
                        .font(.fraunces(17, weight: .light))
                        .foregroundStyle(Color.brandNavy)
                    Text(subtitle)
                        .font(.dmSans(12))
                        .foregroundStyle(Color.slate)
                }
                Spacer(minLength: 0)
                Image(systemName: active ? "checkmark.circle.fill" : "circle")
                    .foregroundStyle(active ? Color.brandSage : Color.slateSoft)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(Color.surfacePaper)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(active ? Color.brandSage : Color.lineSoft, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var assigneeBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("ASSIGN TO")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(family.members) { member in
                        assigneeChip(member)
                    }
                }
            }
        }
    }

    private func assigneeChip(_ member: Member) -> some View {
        let id = member.id ?? ""
        let active = assignedTo.contains(id)
        return Button {
            if active { assignedTo.remove(id) } else { assignedTo.insert(id) }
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

    private var iconBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("ICON")
            let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 8)
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(Self.homeSymbols, id: \.self) { symbol in
                    iconButton(symbol)
                }
            }
        }
    }

    private func iconButton(_ symbol: String) -> some View {
        let active = icon == symbol
        return Button { icon = active ? nil : symbol } label: {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .light))
                .foregroundStyle(Color.brandNavy)
                .frame(width: 32, height: 32)
                .background(
                    Circle().fill(active ? Color.surfaceCreamSoft : Color.surfacePaper)
                )
                .overlay(
                    Circle().stroke(active ? Color.brandGold : Color.lineSoft, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }

    private var accentBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionLabel("ACCENT COLOR")
            let columns = Array(repeating: GridItem(.flexible(), spacing: 10), count: 8)
            LazyVGrid(columns: columns, spacing: 10) {
                ForEach(Member.memberPalette, id: \.self) { token in
                    accentButton(token)
                }
            }
        }
    }

    private func accentButton(_ token: String) -> some View {
        let active = accentColor == token
        return Button { accentColor = active ? nil : token } label: {
            Circle()
                .fill(Color.member(token))
                .frame(width: 32, height: 32)
                .overlay(
                    Circle().stroke(
                        active ? Color.brandGold : Color.surfacePaper,
                        lineWidth: active ? 2 : 1
                    )
                )
        }
        .buttonStyle(.plain)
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

    // MARK: - Hydrate / save

    private func hydrate() {
        guard !hydrated else { return }
        hydrated = true
        if case .edit(let list) = mode {
            name = list.name
            kind = list.kind
            assignedTo = Set(list.assignedTo)
            icon = list.icon
            accentColor = list.accentColor
        }
    }

    private func save() async {
        saving = true
        errorText = nil
        do {
            switch mode {
            case .create:
                try await todoService.createList(
                    name: trimmedName,
                    kind: kind,
                    assignedTo: Array(assignedTo),
                    icon: icon,
                    accentColor: accentColor
                )
            case .edit(let existing):
                var updated = existing
                updated.name = trimmedName
                updated.kind = kind
                updated.assignedTo = kind == .yours ? [] : Array(assignedTo)
                updated.icon = icon
                updated.accentColor = accentColor
                try await todoService.updateList(updated)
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
