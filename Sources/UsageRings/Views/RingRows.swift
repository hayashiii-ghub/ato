import SwiftUI
import UsageCore

struct RingRows: View {
    @ObservedObject var store: UsageStore
    let date: Date
    @State private var expanded: UsageService?

    var body: some View {
        let usages = store.ringOrder.map { store.snapshot.usage(for: $0) }
        let columns = usages.map { UsageColumn.columns(for: $0, at: date) }
        // A shared Week heading would mislabel monthly and custom allowances.
        let inlinePeriods = columns.joined().contains { $0.period == nil }
        return SettingsSection {
            VStack(spacing: 0) {
                header(inlinePeriods: inlinePeriods)
                ForEach(Array(usages.enumerated()), id: \.element.id) { index, usage in
                    if index > 0 { Divider().padding(.leading, 12) }
                    row(usage, columns: columns[index], inlinePeriods: inlinePeriods)
                }
            }
        }
    }

    private func header(inlinePeriods: Bool) -> some View {
        HStack(spacing: 8) {
            Text("Remaining")
            Spacer()
            if !inlinePeriods {
                Text("5h").frame(width: UsageReadings.width, alignment: .trailing)
                Text("Week").frame(width: UsageReadings.width, alignment: .trailing)
                Color.clear.frame(width: 12, height: 1)
            }
        }
        .font(SettingsStyle.heading)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .padding(.top, 13)
        .padding(.bottom, 3)
    }

    private func row(_ usage: ServiceUsage, columns: [UsageColumn], inlinePeriods: Bool) -> some View {
        let service = usage.service
        let needsAccess = service == .gemini && store.needsAntigravityAuthorization
        let hasDetails = usage.updatedAt != nil || !usage.windows.isEmpty
        let isExpanded = expanded == service && hasDetails
        let label = HStack(spacing: 12) {
            UsageRingView(usage: usage, date: date, size: 34, compact: true)
                .accessibilityHidden(true)
            Text(service.name).fontWeight(.medium)
        }
        return VStack(alignment: .leading, spacing: 4) {
            if needsAccess {
                HStack {
                    label
                    Spacer()
                    Button(store.isAuthorizingAntigravity ? "Waiting…" : "Allow Access…") {
                        Task { await store.authorizeAntigravityAccess() }
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.isRefreshing || store.isAuthorizingAntigravity)
                }
            } else {
                Button { expanded = isExpanded ? nil : service } label: {
                    HStack(spacing: 8) {
                        label
                        Spacer(minLength: 0)
                        UsageReadings(columns: columns, inlinePeriods: inlinePeriods)
                        if hasDetails {
                            Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                                .font(SettingsStyle.statusSymbol)
                                .foregroundStyle(.secondary)
                                .frame(width: 12)
                                .accessibilityHidden(true)
                        }
                    }
                    .frame(minHeight: 49)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!hasDetails)
                .accessibilityHint(hasDetails ? (isExpanded ? "Hide usage details" : "Show usage details") : "")
            }
            if let status = UsageDisplayText.status(usage, at: date) {
                Text(status)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, 46)
            }
            if isExpanded && !needsAccess {
                UsageReadingDetails(usage: usage, date: date)
                    .padding(.bottom, 6)
            }
        }
        .settingsCell()
    }
}
