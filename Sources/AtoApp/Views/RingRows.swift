import SwiftUI
import AtoCore

struct ServiceDetails: View {
    let usage: ServiceUsage
    let date: Date
    let columns: [UsageColumn]
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        if let status = UsageDisplayText.status(usage, at: date) {
            SettingsNote(status)
        }
        if !usage.windows.isEmpty {
            PreferenceGroup {
                ForEach(usage.windows) { window in reading(window) }
            }
        }
        if let updated = usage.updatedAt {
            HStack {
                Text("Last reading")
                Spacer()
                Text(timestamp(updated))
            }
            .font(SettingsStyle.note).foregroundStyle(.secondary)
            .padding(.horizontal, 13)
            .accessibilityElement(children: .combine)
        }
    }

    @ViewBuilder private func reading(_ window: UsageWindow) -> some View {
        let column = columns.first { $0.id == window.id }
        let reported = usage.remainingPercent(for: window, at: date)
        if column?.blockedByWeek == true {
            PreferenceRow(window.title, detail: reported.map { "\(Int($0.rounded()))% unused in this window" }) {
                Label("Blocked", systemImage: "lock.fill").font(SettingsStyle.note).foregroundStyle(.secondary)
            }
        } else {
            // A missing main reading must stay missing until the weekly limit is refreshed.
            let remaining = if let column { column.remaining } else { reported }
            allowance(window, remaining: remaining)
        }
    }

    private func allowance(_ window: UsageWindow, remaining: Double?) -> some View {
        let level = UsageLevel(remaining: remaining)
        let color = level.textColor(in: scheme)
        return VStack(alignment: .leading, spacing: 7) {
            HStack(alignment: .firstTextBaseline) {
                Text(window.title)
                Spacer()
                Text(remaining.map { "\(Int($0.rounded()))%" } ?? "–")
                    .font(.system(size: 16, weight: .semibold).monospacedDigit())
                    .foregroundStyle(color)
                    .fixedSize()
                    .accessibilityLabel(remaining.map { "\(Int($0.rounded()))% remaining" } ?? "Unavailable")
            }
            if let remaining {
                ProgressView(value: remaining, total: 100)
                    .progressViewStyle(.linear).controlSize(.small)
                    .tint(level == .normal ? UsageDetailsView.accent : color)
                    .accessibilityHidden(true)
                if let reset = window.resetsAt {
                    Text("Resets \(timestamp(reset))")
                        .font(SettingsStyle.note).foregroundStyle(.secondary)
                }
            }
        }
        .padding(.horizontal, 13).padding(.vertical, 12)
        .accessibilityElement(children: .combine)
    }

    private func timestamp(_ date: Date) -> String {
        date.formatted(.dateTime.month(.abbreviated).day().hour().minute().locale(Locale(identifier: "en_US")))
    }
}
