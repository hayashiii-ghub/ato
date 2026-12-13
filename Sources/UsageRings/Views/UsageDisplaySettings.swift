import SwiftUI
import UsageCore

struct UsageDisplaySettings: View {
    @ObservedObject var store: UsageStore
    @Binding var showsMenuBarIcon: Bool
    @Binding var isExpanded: Bool

    var body: some View {
        SettingsSection {
            SettingsToggle("Show in menu bar", isOn: $showsMenuBarIcon)
                .frame(minHeight: 46)
            SettingsDisclosure(title: "Ring order", value: "Widget preview", isExpanded: $isExpanded)
            if isExpanded {
                TimelineView(.periodic(from: .now, by: 30)) { timeline in
                    UsageRingsView(snapshot: store.snapshot, date: timeline.date)
                        .frame(height: 118)
                        .padding(.horizontal, 28)
                        .padding(.vertical, 10)
                        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 14))
                        .accessibilityLabel("Widget preview")
                }
                .padding(12)
                ForEach(Array(store.ringOrder.enumerated()), id: \.element) { index, service in
                    SettingsRow(service.name) {
                        HStack(spacing: 4) {
                            moveButton(service, from: index, by: -1)
                            moveButton(service, from: index, by: 1)
                        }
                    }
                }
            }
        }
    }

    private func moveButton(_ service: UsageService, from index: Int, by offset: Int) -> some View {
        let direction = offset == -1 ? "up" : "down"
        let title = "Move \(service.name) \(direction)"
        return Button {
            store.moveRing(from: index, to: index + offset)
        } label: {
            Image(systemName: "arrow.\(direction)")
                .font(SettingsStyle.statusSymbol)
                .frame(width: 27, height: 27)
                .background(.primary.opacity(0.06), in: Circle())
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!store.ringOrder.indices.contains(index + offset))
        .help(title)
        .accessibilityLabel(title)
    }
}
