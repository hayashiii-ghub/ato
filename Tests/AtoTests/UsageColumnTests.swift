import Foundation
import Testing
import AtoCore
@testable import AtoApp

struct UsageColumnTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func largeWidgetCountsDownOnlyUntilTheReadingExpires() {
        let snapshot = UsageSnapshot.widgetExample(at: now)
        let dates = UsageTable.countdownDates(for: snapshot, after: now)
        #expect(dates.first == now.addingTimeInterval(60))
        #expect(dates.last == now.addingTimeInterval(UsageSnapshot.maximumAge - 60))
        let next = UsageTable(snapshot: snapshot, date: now.addingTimeInterval(60))
        #expect(next.columns[.codex]?.first?.countdown == "1h 29m")
        #expect(next.columns[.grokBot]?.map(\.period) == [.week])
        let expiry = now.addingTimeInterval(UsageSnapshot.maximumAge)
        #expect(UsageTable.countdownDates(for: snapshot, after: expiry).isEmpty)
        #expect(UsageTable.countdownDates(for: .empty, after: now).isEmpty)
    }

    @Test func countdownTicksDoNotReplaceExactResetBoundaries() {
        let reset = now.addingTimeInterval(91)
        let window = UsageWindow(id: "primary", title: "5 hours", usedPercent: 82, resetsAt: reset, period: .fiveHours)
        let usage = ServiceUsage(service: .codex, state: .ready, windows: [window], updatedAt: now)
        let snapshot = UsageSnapshot(services: [usage])
        #expect(UsageTable.countdownDates(for: snapshot, after: now) == [now.addingTimeInterval(60)])
        #expect(snapshot.validityBoundaries(after: now).contains(reset))
        #expect(UsageTable(snapshot: snapshot, date: reset).columns[.codex]?.first?.remaining == nil)
        #expect(UsageTable.countdownDates(for: snapshot, after: reset).isEmpty)
    }

    @Test func weeklyOnlyKeepsItsPeriodAndMonthlyStaysUnclassified() {
        let week = UsageWindow(id: "subscription", title: "Week", usedPercent: 23,
                               resetsAt: now.addingTimeInterval(7200), period: .week)
        let weekly = ServiceUsage(service: .grokBot, state: .ready, windows: [week], updatedAt: now)
        let columns = UsageColumn.columns(for: weekly, at: now)
        #expect(columns.map(\.period) == [.week])
        #expect(columns.first?.remaining == 77)
        #expect(columns.first?.countdown == "2h")
        let month = UsageWindow(id: "individual", title: "Monthly credits", usedPercent: 21, resetsAt: nil)
        let monthly = ServiceUsage(service: .codex, state: .ready, windows: [month], updatedAt: now)
        let credits = UsageColumn.columns(for: monthly, at: now)
        #expect(credits.map(\.period) == [nil])
        #expect(credits.first?.title == "Monthly credits")
        #expect(credits.first?.remaining == 79)
    }

    @Test func providerDetailsDoNotReplaceTheMainReadingOrItsReset() {
        let windows = [
            UsageWindow(id: "other", title: "Claude & GPT · Week", usedPercent: 96, resetsAt: nil, period: .week),
            UsageWindow(id: "gemini-weekly", title: "Gemini · Week", usedPercent: 26,
                        resetsAt: now.addingTimeInterval(3600), period: .week),
            UsageWindow(id: "gemini-5h", title: "Gemini · 5 hours", usedPercent: 13,
                        resetsAt: now.addingTimeInterval(300), period: .fiveHours)
        ]
        let usage = ServiceUsage(service: .gemini, state: .ready, windows: windows, updatedAt: now)
        let columns = UsageColumn.columns(for: usage, at: now)
        #expect(columns.map(\.remaining) == [87, 74])
        #expect(columns.map(\.countdown) == ["5m", "1h"])
        let expired = UsageColumn.columns(for: usage, at: now.addingTimeInterval(300))
        #expect(expired.map(\.remaining) == [nil, 74])
        #expect(expired.first?.countdown == nil)
    }

    @Test func blockedAndStaleReadingsNeverPromiseAnEarlyReset() {
        let windows = [
            UsageWindow(id: "five_hour", title: "5 hours", usedPercent: 5, resetsAt: now.addingTimeInterval(1800)),
            UsageWindow(id: "seven_day", title: "Week", usedPercent: 100, resetsAt: now.addingTimeInterval(7200))
        ]
        var usage = ServiceUsage(service: .claude, state: .ready, windows: windows, updatedAt: now)
        let blocked = UsageColumn.columns(for: usage, at: now)
        #expect(blocked.map(\.remaining) == [0, 0])
        #expect(blocked.map(\.blockedByWeek) == [true, false])
        #expect(blocked.map(\.countdown) == [nil, "2h"])
        let stale = UsageColumn.columns(for: usage, at: now.addingTimeInterval(UsageSnapshot.maximumAge))
        #expect(stale.map(\.remaining) == [nil, nil])
        #expect(stale.allSatisfy { !$0.blockedByWeek })
        #expect(stale.map(\.countdown) == [nil, nil])
        usage.state = .unavailable
        let unavailable = UsageColumn.columns(for: usage, at: now)
        #expect(unavailable.map(\.period) == [.fiveHours, .week])
        #expect(unavailable.map(\.remaining) == [nil, nil])
        #expect(unavailable.map(\.countdown) == [nil, nil])
    }
}
