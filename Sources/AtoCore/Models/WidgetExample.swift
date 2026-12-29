import Foundation

extension UsageSnapshot {
    public static func widgetExample(at now: Date) -> UsageSnapshot {
        let services = [
            ServiceUsage(service: .codex, state: .ready, windows: [
                UsageWindow(id: "primary", title: "5 hours", usedPercent: 28, resetsAt: now.addingTimeInterval(5400), period: .fiveHours),
                UsageWindow(id: "secondary", title: "Week", usedPercent: 60, resetsAt: now.addingTimeInterval(367200), period: .week)
            ], updatedAt: now),
            ServiceUsage(service: .claude, state: .ready, windows: [
                UsageWindow(id: "five_hour", title: "5 hours", usedPercent: 70, resetsAt: now.addingTimeInterval(7800)),
                UsageWindow(id: "seven_day", title: "Week", usedPercent: 34, resetsAt: now.addingTimeInterval(187200))
            ], updatedAt: now),
            ServiceUsage(service: .grokBot, state: .ready, windows: [
                UsageWindow(id: "subscription", title: "Week", usedPercent: 13, resetsAt: now.addingTimeInterval(302400), period: .week)
            ], updatedAt: now),
            ServiceUsage(service: .gemini, state: .ready, windows: [
                UsageWindow(id: "gemini-5h", title: "5 hours", usedPercent: 59, resetsAt: now.addingTimeInterval(13200), period: .fiveHours),
                UsageWindow(id: "gemini-weekly", title: "Week", usedPercent: 37, resetsAt: now.addingTimeInterval(439200), period: .week)
            ], updatedAt: now)
        ]
        return UsageSnapshot(services: services)
    }
}
