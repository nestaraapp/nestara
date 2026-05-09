import SwiftUI

struct ShopView: View {
    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var shop = ShoppingService.shared
    @State private var router = TabRouter.shared

    @State private var newItemText: String = ""
    @State private var adding: Bool = false
    @State private var errorText: String?
    @FocusState private var inputFocused: Bool

    private var toBuy: [ShoppingItem] {
        shop.items
            .filter { !$0.purchased }
            .sorted { ($0.addedAt ?? .distantPast) > ($1.addedAt ?? .distantPast) }
    }

    private var inCart: [ShoppingItem] {
        shop.items
            .filter(\.purchased)
            .sorted { ($0.purchasedAt ?? .distantPast) > ($1.purchasedAt ?? .distantPast) }
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    header
                    inputBlock
                    buyAgainStrip
                    contentBlock
                    if let errorText {
                        Text(errorText)
                            .font(.dmSans(12))
                            .foregroundStyle(Color.brandNavy)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
        }
        .task(id: family.currentFamily?.id) { startListening() }
        .onChange(of: router.focusShopInput) { _, newValue in
            if newValue {
                inputFocused = true
                router.focusShopInput = false
            }
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("SHARED LIST")
                .font(.dmSans(11, weight: .medium))
                .tracking(2)
                .foregroundStyle(Color.brandGold)
            Text("Shopping")
                .font(.fraunces(32, weight: .light))
                .foregroundStyle(Color.brandNavy)
        }
    }

    // MARK: - Input

    private var inputBlock: some View {
        HStack(spacing: 10) {
            Image(systemName: "plus")
                .font(.system(size: 14, weight: .medium))
                .foregroundStyle(Color.slate)
            TextField("",
                      text: $newItemText,
                      prompt: Text("Add to today...").foregroundColor(.slateSoft))
                .font(.dmSans(14))
                .foregroundStyle(Color.brandNavy)
                .focused($inputFocused)
                .submitLabel(.done)
                .onSubmit { Task { await submitNewItem() } }
            if adding {
                ProgressView().scaleEffect(0.7).tint(Color.brandNavy)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 14)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous).fill(Color.surfacePaper)
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .stroke(Color.line, lineWidth: 1)
        )
    }

    // MARK: - Buy again

    @ViewBuilder
    private var buyAgainStrip: some View {
        let suggestions = topSuggestions(limit: 12)
        if !suggestions.isEmpty {
            VStack(alignment: .leading, spacing: 8) {
                Text("BUY AGAIN")
                    .font(.dmSans(11, weight: .medium))
                    .tracking(2)
                    .foregroundStyle(Color.brandGold)
                ScrollView(.horizontal, showsIndicators: false) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            ForEach(Array(suggestions.prefix(6))) { item in
                                buyAgainChip(item)
                            }
                        }
                        if suggestions.count > 6 {
                            HStack(spacing: 8) {
                                ForEach(Array(suggestions.dropFirst(6))) { item in
                                    buyAgainChip(item)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func buyAgainChip(_ item: ShoppingLibraryItem) -> some View {
        HStack(spacing: 8) {
            Button {
                Task { await addFromLibrary(item) }
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "arrow.uturn.left")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(Color.brandGold)
                    Text(item.name)
                        .font(.dmSans(12, weight: .medium))
                        .foregroundStyle(Color.brandNavy)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            Button { Task { await forgetLibrary(item) } } label: {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(Color.slate)
                    .frame(width: 18, height: 18)
                    .background(Circle().fill(Color.surfaceCreamSoft))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(item.name) from buy again")
        }
        .padding(.leading, 12)
        .padding(.trailing, 6)
        .padding(.vertical, 5)
        .background(Capsule().fill(Color.surfacePaper))
        .overlay(Capsule().stroke(Color.line, lineWidth: 1))
        .contextMenu {
            Button(role: .destructive) {
                Task { await forgetLibrary(item) }
            } label: {
                Label("Forget this one", systemImage: "trash")
            }
        }
    }

    private func topSuggestions(limit: Int) -> [ShoppingLibraryItem] {
        let activeNames = Set(
            shop.items.filter { !$0.purchased }.map { $0.name.lowercased() }
        )
        return shop.library
            .filter { !activeNames.contains($0.name.lowercased()) }
            .sorted {
                let lhsDate = $0.lastUsed ?? .distantPast
                let rhsDate = $1.lastUsed ?? .distantPast
                if lhsDate != rhsDate { return lhsDate > rhsDate }
                return $0.useCount > $1.useCount
            }
            .prefix(limit)
            .map { $0 }
    }

    // MARK: - Content

    @ViewBuilder
    private var contentBlock: some View {
        if shop.items.isEmpty {
            emptyState
        } else {
            VStack(alignment: .leading, spacing: 22) {
                if !toBuy.isEmpty { section(label: "To buy", items: toBuy) }
                if !inCart.isEmpty {
                    section(label: "In the cart", items: inCart)
                    clearButton
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "cart")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Color.brandGold)
            Text("Nothing on the list right now.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("Add the first item with the field above.")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 36)
    }

    private func section(label: String, items: [ShoppingItem]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(label) · \(items.count)")
                .font(.fraunces(13, weight: .medium))
                .foregroundStyle(Color.brandNavy)
            VStack(spacing: 10) {
                ForEach(items) { item in
                    rowFor(item: item)
                }
            }
        }
    }

    private func rowFor(item: ShoppingItem) -> some View {
        let addedBy = family.members.first { $0.id == item.addedBy }
        return ShoppingItemRowView(
            item: item,
            addedByMember: addedBy,
            onToggle: { Task { await togglePurchased(item) } }
        )
        .swipeActions(edge: .trailing, allowsFullSwipe: false) {
            Button(role: .destructive) {
                Task { await delete(item) }
            } label: {
                Label("Delete", systemImage: "trash")
            }
        }
    }

    private var clearButton: some View {
        HStack {
            Spacer()
            Button { Task { await clearPurchased() } } label: {
                Text("Clear all purchased")
                    .font(.dmSans(12, weight: .medium))
                    .foregroundStyle(Color.slate)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .overlay(Capsule().stroke(Color.line, lineWidth: 1))
            }
            .buttonStyle(.plain)
            Spacer()
        }
        .padding(.top, 4)
    }

    // MARK: - Actions

    private func submitNewItem() async {
        let trimmed = newItemText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        adding = true
        errorText = nil
        do {
            try await shop.addItem(trimmed)
            newItemText = ""
            inputFocused = true
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't add that one. Try again in a moment."
        }
        adding = false
    }

    private func togglePurchased(_ item: ShoppingItem) async {
        guard let id = item.id else { return }
        do {
            try await shop.togglePurchased(id)
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't save that change. Try again in a moment."
        }
    }

    private func delete(_ item: ShoppingItem) async {
        guard let id = item.id else { return }
        do {
            try await shop.deleteItem(id)
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't remove that one. Try again in a moment."
        }
    }

    private func addFromLibrary(_ item: ShoppingLibraryItem) async {
        do {
            try await shop.addItem(item.name)
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't add that one. Try again in a moment."
        }
    }

    private func forgetLibrary(_ item: ShoppingLibraryItem) async {
        guard let id = item.id else { return }
        do {
            try await shop.deleteLibraryItem(id)
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't forget that one. Try again in a moment."
        }
    }

    private func clearPurchased() async {
        do {
            try await shop.clearPurchased()
        } catch {
            errorText = (error as? LocalizedError)?.errorDescription
                ?? "Couldn't clear just now. Try again in a moment."
        }
    }

    private func startListening() {
        guard let familyId = family.currentFamily?.id else {
            shop.stopListening()
            return
        }
        shop.startListening(familyId: familyId)
    }
}

#Preview { ShopView() }
