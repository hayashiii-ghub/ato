import Foundation

extension UsageSnapshot {
    public static func widgetExample(at now: Date) -> UsageSnapshot {
        let services = [
            ServiceUsage(service: .codex, state: .ready, windows: [
                UsageWindow(id: "primary", title: "5 hours", usedPercent: 28, resetsAt: nil, period: .fiveHours),
                UsageWindow(id: "secondary", title: "Week", usedPercent: 60, resetsAt: nil, period: .week)
            ], updatedAt: now),
            ServiceUsage(service: .claude, state: .ready, windows: [
                UsageWindow(id: "five_hour", title: "5 hours", usedPercent: 70, resetsAt: nil),
                UsageWindow(id: "seven_day", title: "Week", usedPercent: 34, resetsAt: nil)
            ], updatedAt: now),
            ServiceUsage(service: .grokBot, state: .ready, windows: [
                UsageWindow(id: "subscription", title: "Week", usedPercent: 13, resetsAt: nil, period: .week)
            ], updatedAt: now),
            ServiceUsage(service: .gemini, state: .ready, windows: [
                UsageWindow(id: "gemini-5h", title: "5 hours", usedPercent: 59, resetsAt: nil, period: .fiveHours),
                UsageWindow(id: "gemini-weekly", title: "Week", usedPercent: 37, resetsAt: nil, period: .week)
            ], updatedAt: now)
        ]
        return UsageSnapshot(services: services)
    }
}
