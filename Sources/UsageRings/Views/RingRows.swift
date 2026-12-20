import SwiftUI
import UsageCore

struct UsageTable {
    let columns: [UsageService: [UsageColumn]]
    let inlinePeriods: Bool

    init(snapshot: UsageSnapshot, date: Date) {
        columns = Dictionary(uniqueKeysWithValues: snapshot.ringOrder.map { service in
            (service, UsageColumn.columns(for: snapshot.usage(for: service), at: date))
        })
        // A shared Week heading would mislabel monthly and custom allowances.
        inlinePeriods = columns.values.joined().contains { $0.period == nil }
    }
}

struct UsageHeadings: View {
    let inlinePeriods: Bool

    var body: some View {
        HStack(spacing: 8) {
            Text("Remaining")
            Spacer()
            if !inlinePeriods {
                Text("5h").frame(width: UsageReadings.width, alignment: .trailing)
                Text("Week").frame(width: UsageReadings.width, alignment: .trailing)
            }
        }
        .font(SettingsStyle.heading)
        .foregroundStyle(.secondary)
    }
}

struct UsageSummary: View {
    let usage: ServiceUsage
    let date: Date
    let columns: [UsageColumn]
    let inlinePeriods: Bool

    var body: some View {
        HStack(spacing: 8) {
            UsageRingView(usage: usage, date: date, size: 34, compact: true)
                .accessibilityHidden(true)
            Text(usage.service.name).fontWeight(.medium)
                .frame(maxWidth: .infinity, alignment: .leading)
            if columns.isEmpty {
                Text("Unavailable").font(SettingsStyle.note).foregroundStyle(.secondary)
            } else {
                UsageReadings(columns: columns, inlinePeriods: inlinePeriods)
            }
        }
        .help(UsageDisplayText.status(usage, at: date) ?? "Show usage details")
    }
}

struct ServiceDetails: View {
    let usage: ServiceUsage
    let date: Date
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let status = UsageDisplayText.status(usage, at: date) {
            SettingsNote(status)
        }
        if !usage.windows.isEmpty {
            PreferenceGroup("Remaining") {
                ForEach(usage.windows) { window in
                    let remaining = usage.remainingPercent(for: window, at: date)
                    let reset = window.resetsAt.map { "Resets \(timestamp($0))" }
                    PreferenceRow(window.title, detail: remaining == nil ? nil : reset) {
                        Text(remaining.map { "\(Int($0.rounded()))%" } ?? "–")
                            .font(.system(size: 15, weight: .semibold).monospacedDigit())
                            .foregroundStyle(UsageLevel(remaining: remaining).textColor(in: scheme))
                    }
                }
            }
        }
        if let updated = usage.updatedAt {
            LabeledContent("Last reading", value: timestamp(updated))
                .font(SettingsStyle.note).foregroundStyle(.secondary)
                .padding(.horizontal, 13)
        }
    }

    private func timestamp(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day().hour().minute().locale(Locale(identifier: "en_US")))
    }
}
