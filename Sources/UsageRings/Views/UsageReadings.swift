import SwiftUI
import UsageCore

struct UsageColumn: Identifiable {
    let id: String
    let period: UsagePeriod?
    let title: String
    let remaining: Double?
    let countdown: String?

    static func columns(for usage: ServiceUsage, at date: Date) -> [UsageColumn] {
        usage.ringReadings(at: date).map { window, reading in
            let period = usage.period(for: window)
            let title = reading.title.components(separatedBy: " · ").last ?? reading.title
            // A weekly block can outlast this window's own reset.
            let blocked = period == .fiveHours && usage.isFiveHourArcBlocked(at: date)
            let countdown = window.resetsAt.flatMap { UsageDisplayText.countdown(until: $0, from: date) }
            return UsageColumn(id: window.id, period: period, title: title, remaining: reading.remaining,
                               countdown: reading.remaining == nil || blocked ? nil : countdown)
        }
    }
}

struct UsageReadings: View {
    @Environment(\.colorScheme) private var scheme
    let columns: [UsageColumn]
    let inlinePeriods: Bool
    static let width: CGFloat = 76

    var body: some View {
        HStack(spacing: 8) {
            if inlinePeriods {
                ForEach(columns) { column in
                    reading(column)
                        .frame(width: columns.count == 1 ? Self.width * 2 + 8 : Self.width, alignment: .trailing)
                }
            } else {
                ForEach([UsagePeriod.fiveHours, .week]) { period in
                    if let column = columns.first(where: { $0.period == period }) {
                        reading(column).frame(width: Self.width, alignment: .trailing)
                    } else {
                        Color.clear.frame(width: Self.width, height: 1)
                    }
                }
            }
        }
    }

    private func reading(_ column: UsageColumn) -> some View {
        VStack(alignment: .trailing, spacing: 2) {
            if inlinePeriods {
                Text(column.title).font(SettingsStyle.caption).foregroundStyle(.secondary)
            }
            Text(column.remaining.map { "\(Int($0.rounded()))%" } ?? "–")
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(UsageLevel(remaining: column.remaining).textColor(in: scheme))
            if let countdown = column.countdown {
                Text("in \(countdown)")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
            }
        }
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(column.period?.title ?? column.title)
        .accessibilityValue((column.remaining.map { "\(Int($0.rounded()))% remaining" } ?? "Unavailable")
            + (column.countdown.map { ", resets in \($0)" } ?? ""))
    }
}

struct UsageReadingDetails: View {
    let usage: ServiceUsage
    let date: Date

    var body: some View {
        VStack(spacing: 8) {
            if let updated = usage.updatedAt {
                LabeledContent("Last reading", value: updated.formatted(date: .abbreviated, time: .shortened))
            }
            ForEach(usage.windows) { window in
                let remaining = usage.remainingPercent(for: window, at: date)
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(window.title)
                    Spacer(minLength: 0)
                    Text(remaining.map { "\(Int($0.rounded()))%" } ?? "–")
                        .fontWeight(.medium)
                    if remaining != nil, let reset = window.resetsAt {
                        Text("Resets \(reset.formatted(.dateTime.month(.abbreviated).day().hour().minute()))")
                            .foregroundStyle(.secondary)
                    }
                }
                .accessibilityElement(children: .combine)
            }
        }
        .font(.system(size: 12))
        .monospacedDigit()
        .padding(.leading, 46)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
