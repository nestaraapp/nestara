import SwiftUI

struct ActivityFeedView: View {
    @State private var activity = ActivityService.shared
    @State private var family = FamilyService.shared

    private struct Bucket {
        var label: String
        var day: Date
        var events: [ActivityEvent]
    }

    private var grouped: [Bucket] {
        let cal = Calendar.current
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        var buckets: [Bucket] = []
        var bucketIndex: [String: Int] = [:]
        for event in activity.events {
            guard let date = event.timestamp else { continue }
            let key = formatter.string(from: date)
            if let idx = bucketIndex[key] {
                buckets[idx].events.append(event)
            } else {
                bucketIndex[key] = buckets.count
                buckets.append(Bucket(
                    label: dayLabel(for: date, calendar: cal),
                    day: cal.startOfDay(for: date),
                    events: [event]
                ))
            }
        }
        return buckets.sorted { $0.day > $1.day }
    }

    var body: some View {
        ZStack {
            Color.brandCream.ignoresSafeArea()
            content
        }
        .navigationTitle("Family flow")
        .navigationBarTitleDisplayMode(.inline)
    }

    @ViewBuilder
    private var content: some View {
        if activity.events.isEmpty {
            emptyState
        } else {
            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    ForEach(grouped, id: \.label) { bucket in
                        section(label: bucket.label, events: bucket.events)
                    }
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 20)
            }
        }
    }

    private func section(label: String, events: [ActivityEvent]) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(label)
                .font(.fraunces(13, weight: .medium))
                .foregroundStyle(Color.brandNavy)
            VStack(spacing: 8) {
                ForEach(events) { event in
                    ActivityRowView(event: event, member: memberFor(event))
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 10) {
            Image(systemName: "sparkles")
                .font(.system(size: 28, weight: .light))
                .foregroundStyle(Color.brandGold)
            Text("Nothing's flowed yet.")
                .font(.fraunces(20, weight: .light))
                .foregroundStyle(Color.brandNavy)
            Text("Completions, streaks, and badges will appear here.")
                .font(.fraunces(13, weight: .light).italic())
                .foregroundStyle(Color.slate)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 60)
    }

    private func memberFor(_ event: ActivityEvent) -> Member? {
        family.members.first { $0.id == event.userId }
    }

    private func dayLabel(for date: Date, calendar: Calendar) -> String {
        if calendar.isDateInToday(date) { return "Today" }
        if calendar.isDateInYesterday(date) { return "Yesterday" }
        let formatter = DateFormatter()
        formatter.dateFormat = "EEEE, MMM d"
        return formatter.string(from: date)
    }
}
