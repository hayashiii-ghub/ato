import SwiftUI
import UsageCore

struct MenuBarUsageView: View {
    @ObservedObject var store: UsageStore
    let onHeightChange: (CGFloat) -> Void
    @State private var selected: UsageService?
    private let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

    var body: some View {
        ScrollView {
            Group {
                if store.needsConsent {
                    UsageConsentView(store: store).padding(10)
                } else {
                    TimelineView(.periodic(from: .now, by: 30)) { timeline in
                        if let selected {
                            details(store.snapshot.usage(for: selected), at: timeline.date)
                        } else {
                            RingRows(store: store, date: timeline.date) { selected = $0 }
                                .padding(.bottom, 5)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { onHeightChange($0) }
        }
        .id(selected)
        .scrollBounceBehavior(.basedOnSize)
        .font(.system(size: 14))
        .glassEffect(.regular, in: shape)
        .overlay { shape.strokeBorder(.primary.opacity(0.09), lineWidth: 0.5).allowsHitTesting(false) }
        .clipShape(shape)
    }

    private func details(_ usage: ServiceUsage, at date: Date) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                Button { selected = nil } label: {
                    SettingsIcon(name: "chevron.left")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Back")
                UsageRingView(usage: usage, date: date, size: 34, compact: true)
                    .accessibilityHidden(true)
                Text(usage.service.name).fontWeight(.semibold)
                Spacer()
                Button {
                    Task { await store.refresh() }
                } label: {
                    SettingsIcon(name: "arrow.clockwise")
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Refresh usage")
                .disabled(!store.isEnabled || store.isRefreshing || store.isAuthorizingAntigravity)
            }
            Divider()
            if let status = UsageDisplayText.status(usage, at: date) {
                Text(status)
                    .font(SettingsStyle.body)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if usage.service == .gemini && store.needsAntigravityAuthorization {
                AntigravityAccessButton(store: store)
            }
            if usage.updatedAt != nil || !usage.windows.isEmpty {
                UsageReadingDetails(usage: usage, date: date)
            }
        }
        .padding(14)
    }
}
