import SwiftUI
import FirebaseFirestore

struct TaskPhotoGalleryView: View {
    let chore: Chore

    @State private var family = FamilyService.shared
    @State private var completions: [ChoreCompletion] = []
    @State private var loading = false
    @State private var selected: ChoreCompletion?

    private var completionsWithPhotos: [ChoreCompletion] {
        completions.filter { ($0.photoUrl ?? "").isEmpty == false }
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            content
        }
        .navigationTitle("Photos")
        .navigationBarTitleDisplayMode(.inline)
        .task { await loadCompletions() }
        .sheet(item: $selected) { completion in
            fullScreen(completion)
        }
    }

    @ViewBuilder
    private var content: some View {
        if loading {
            ProgressView().tint(Color.brandNavy)
        } else if completionsWithPhotos.isEmpty {
            emptyState
        } else {
            grid
        }
    }

    private var grid: some View {
        let columns = Array(repeating: GridItem(.flexible(), spacing: 1), count: 3)
        return ScrollView {
            LazyVGrid(columns: columns, spacing: 1) {
                ForEach(completionsWithPhotos) { completion in
                    thumbnail(completion)
                }
            }
        }
    }

    private func thumbnail(_ completion: ChoreCompletion) -> some View {
        Button { selected = completion } label: {
            AsyncImage(url: photoURL(completion)) { phase in
                switch phase {
                case .success(let image):
                    image.resizable().aspectRatio(contentMode: .fill)
                default:
                    Color.surfaceCreamSoft
                }
            }
            .frame(maxWidth: .infinity)
            .aspectRatio(1, contentMode: .fit)
            .clipped()
        }
        .buttonStyle(.plain)
    }

    private func fullScreen(_ completion: ChoreCompletion) -> some View {
        ZStack {
            Color.brandNavy.ignoresSafeArea()
            VStack(spacing: 14) {
                AsyncImage(url: photoURL(completion)) { phase in
                    switch phase {
                    case .success(let image):
                        image.resizable().aspectRatio(contentMode: .fit)
                    default:
                        ProgressView().tint(Color.brandCream)
                    }
                }
                Text(metaText(completion))
                    .font(.fraunces(13, weight: .light).italic())
                    .foregroundStyle(Color.brandCream)
            }
            .padding(24)
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "camera")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Color.brandGold)
            Text("No photos yet.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("Photo proof completions will appear here.")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 40)
    }

    private func metaText(_ completion: ChoreCompletion) -> String {
        let memberName = family.members.first { $0.id == completion.completedBy }?.displayName
            ?? "Someone"
        return "\(memberName) · \(completion.date)"
    }

    private func photoURL(_ completion: ChoreCompletion) -> URL? {
        guard let raw = completion.photoUrl else { return nil }
        return URL(string: raw)
    }

    private func loadCompletions() async {
        guard let familyId = family.currentFamily?.id, let choreId = chore.id else { return }
        loading = true
        let cal = Calendar.current
        let thirtyDaysAgo = cal.date(byAdding: .day, value: -30, to: Date()) ?? Date()
        let dateKey = ChoreService.todayKey(thirtyDaysAgo, calendar: cal)
        let firestore = Firestore.firestore()
        let snap = try? await firestore
            .collection("families/\(familyId)/chores/\(choreId)/completions")
            .whereField("date", isGreaterThanOrEqualTo: dateKey)
            .order(by: "date", descending: true)
            .getDocuments()
        let docs = snap?.documents ?? []
        completions = docs.compactMap { try? $0.data(as: ChoreCompletion.self) }
        loading = false
    }
}
