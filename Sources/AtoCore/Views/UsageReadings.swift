import SwiftUI

extension UsageTable {
    @ViewBuilder package func headings() -> some View {
        if !inlinePeriods {
            HStack(spacing: 8) {
                Spacer()
                Text("5h").frame(width: 76, alignment: .trailing)
                Text("Week").frame(width: 76, alignment: .trailing)
            }
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(.secondary)
        }
    }

    package func summary(_ usage: ServiceUsage, at date: Date, columnWidth: CGFloat = 76,
                         isWidget: Bool = false) -> some View {
        UsageSummary(usage: usage, date: date, columns: columns[usage.service] ?? [],
                     inlinePeriods: inlinePeriods, columnWidth: columnWidth, isWidget: isWidget)
    }
}

private struct UsageSummary: View {
    let usage: ServiceUsage
    let date: Date
    let columns: [UsageColumn]
    let inlinePeriods: Bool
    let columnWidth: CGFloat
    let isWidget: Bool

    var body: some View {
        HStack(spacing: 10) {
            UsageRingView(usage: usage, date: date, size: 40, compact: true, isWidget: isWidget)
                .accessibilityHidden(true)
            Text(usage.service.name).font(.system(size: 14, weight: .medium))
                .frame(maxWidth: .infinity, alignment: .leading)
            if columns.isEmpty {
                Text(UsageDisplayText.summary(usage)).font(.system(size: 12)).foregroundStyle(.secondary)
            } else {
                UsageReadings(columns: columns, inlinePeriods: inlinePeriods, width: columnWidth)
            }
        }
    }
}

private struct UsageReadings: View {
    @Environment(\.colorScheme) private var scheme
    let columns: [UsageColumn]
    let inlinePeriods: Bool
    let width: CGFloat

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 8) {
            if inlinePeriods {
                ForEach(columns) { column in
                    reading(column)
                        .frame(width: columns.count == 1 ? width * 2 + 8 : width, alignment: .trailing)
                }
            } else {
                ForEach([UsagePeriod.fiveHours, .week]) { period in
                    if let column = columns.first(where: { $0.period == period }) {
                        reading(column).frame(width: width, alignment: .trailing)
                    } else {
                        Color.clear.frame(width: width, height: 1)
                    }
                }
            }
        }
    }

    private func reading(_ column: UsageColumn) -> some View {
        VStack(alignment: .trailing, spacing: 3) {
            if inlinePeriods {
                Text(column.title).font(.system(size: 11)).foregroundStyle(.secondary).minimumScaleFactor(0.85)
            }
            Text(column.remaining.map { "\(Int($0.rounded()))%" } ?? "–")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(UsageLevel(remaining: column.remaining).textColor(in: scheme))
            if column.blockedByWeek {
                Text("Weekly limit").font(.system(size: 12)).foregroundStyle(.secondary)
            } else if let countdown = column.countdown {
                Text("in \(countdown)")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
        }
        .monospacedDigit()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(column.period?.title ?? column.title)
        .accessibilityValue((column.remaining.map { "\(Int($0.rounded()))% remaining" } ?? "Unavailable")
            + (column.blockedByWeek ? ", weekly limit reached" : column.countdown.map { ", resets in \($0)" } ?? ""))
    }
}
