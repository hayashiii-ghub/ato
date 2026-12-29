import AtoCore
import WidgetKit

struct UsageEntry: TimelineEntry {
    let date: Date
    let snapshot: UsageSnapshot
}

struct UsageTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> UsageEntry { sample() }

    func getSnapshot(in context: Context, completion: @escaping (UsageEntry) -> Void) {
        if context.isPreview { completion(sample()); return }
        Task {
            let snapshot = await WidgetSnapshotReader.load()
            completion(UsageEntry(date: Date(), snapshot: snapshot))
        }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<UsageEntry>) -> Void) {
        let showCountdown = context.family == .systemLarge
        Task { completion(timeline(snapshot: await WidgetSnapshotReader.load(), showCountdown: showCountdown)) }
    }

    private func timeline(snapshot: UsageSnapshot, showCountdown: Bool) -> Timeline<UsageEntry> {
        let now = Date()
        let refresh = now.addingTimeInterval(15 * 60)
        // Include expiry even beyond the requested reload, which macOS may defer.
        let ticks = showCountdown ? UsageTable.countdownDates(for: snapshot, after: now) : []
        let dates = Set([now, refresh] + snapshot.validityBoundaries(after: now) + ticks).sorted()
        return Timeline(entries: dates.map { UsageEntry(date: $0, snapshot: snapshot) }, policy: .after(refresh))
    }

    private func sample() -> UsageEntry {
        let now = Date()
        return UsageEntry(date: now, snapshot: .widgetExample(at: now))
    }
}
