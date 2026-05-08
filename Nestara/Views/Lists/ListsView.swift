import SwiftUI

struct ListsView: View {
    enum Segment: String, CaseIterable, Hashable {
        case yours = "Yours"
        case assigned = "Assigned"
    }

    @State private var auth = AuthService.shared
    @State private var family = FamilyService.shared
    @State private var todoItems = TodoItemService.shared

    @State private var segment: Segment = .yours
    @State private var showingNew = false

    private var role: Member.Role? {
        guard let uid = auth.currentUser?.id else { return nil }
        return family.members.first { $0.id == uid }?.role
    }

    var body: some View {
        NavigationStack {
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
        }
        .tint(Color.brandNavy)
        .sheet(isPresented: $showingNew) {
            TodoItemEditorSheet(mode: .create) { showingNew = false }
        }
    }

    // MARK: - Top bar / segments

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
            Button { showingNew = true } label: {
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
        switch segment {
        case .yours:
            YoursTabView()
        case .assigned:
            AssignedTabView()
        }
    }
}

#Preview { ListsView() }
