import Foundation

package struct UsageTable {
    package let columns: [UsageService: [UsageColumn]]
    package let inlinePeriods: Bool

    package init(snapshot: UsageSnapshot, date: Date) {
        columns = Dictionary(uniqueKeysWithValues: snapshot.ringOrder.map { service in
            (service, UsageColumn.columns(for: snapshot.usage(for: service), at: date))
        })
        // A shared Week heading would mislabel monthly and custom allowances.
        inlinePeriods = columns.values.joined().contains { $0.period == nil }
    }

    // The large widget can advance the labels without asking providers for more readings.
    package static func countdownDates(for snapshot: UsageSnapshot, after now: Date) -> [Date] {
        let last = snapshot.services.compactMap { usage -> Date? in
            guard let observed = usage.updatedAt, usage.hasFreshReading(at: now) else { return nil }
            let resets = usage.ringReadings(at: now).compactMap { window, value in
                value.remaining == nil ? nil : window.resetsAt
            }
            guard let reset = resets.max() else { return nil }
            return min(reset, observed.addingTimeInterval(UsageSnapshot.maximumAge))
        }.max()
        guard let last else { return [] }
        return stride(from: 60.0, to: last.timeIntervalSince(now), by: 60).map { now.addingTimeInterval($0) }
    }
}

package struct UsageColumn: Identifiable {
    package let id: String
    package let period: UsagePeriod?
    package let title: String
    package let remaining: Double?
    package let countdown: String?
    package let blockedByWeek: Bool

    package static func columns(for usage: ServiceUsage, at date: Date) -> [UsageColumn] {
        usage.ringReadings(at: date).map { window, reading in
            let period = usage.period(for: window)
            let title = reading.title.components(separatedBy: " · ").last ?? reading.title
            // A weekly block can outlast this window's own reset.
            let blocked = period == .fiveHours && usage.isFiveHourArcBlocked(at: date)
            let countdown = window.resetsAt.flatMap { UsageDisplayText.countdown(until: $0, from: date) }
            return UsageColumn(id: window.id, period: period, title: title, remaining: reading.remaining,
                               countdown: reading.remaining == nil || blocked ? nil : countdown, blockedByWeek: blocked)
        }
    }
}

package enum UsageDisplayText {
    package static func summary(_ usage: ServiceUsage) -> String {
        switch usage.pending {
        case .refreshing: return "Checking…"
        case .waitingForHelper: return "Waiting for helper"
        case .waitingForResponse: return "Waiting for reply"
        case nil: break
        }
        switch usage.state {
        case .setupRequired: return "Set up CLI"
        case .signInRequired: return "Sign in"
        case .disabled: return "Off"
        default: return "Unavailable"
        }
    }

    package static func countdown(until reset: Date, from date: Date) -> String? {
        let seconds = reset.timeIntervalSince(date)
        guard seconds.isFinite, seconds > 0 else { return nil }
        if seconds < 60 { return "<1m" }
        guard let totalMinutes = Int(exactly: floor(seconds / 60)) else { return nil }
        let units = [
            (totalMinutes / 1440, "d"),
            (totalMinutes % 1440 / 60, "h"),
            (totalMinutes % 60, "m")
        ]
        return units.filter { $0.0 > 0 }.prefix(2).map { "\($0.0)\($0.1)" }.joined(separator: " ")
    }
}
