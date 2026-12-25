import SwiftUI
import UsageCore

struct UsageDisplaySettings: View {
    @ObservedObject var store: UsageStore

    var body: some View {
        TimelineView(.periodic(from: .now, by: 30)) { timeline in
            UsageRingsLayout(ringOrder: store.ringOrder) { service, size in
                UsageRingView(usage: store.snapshot.usage(for: service), date: timeline.date, size: size, isWidget: true)
                    .contentShape(Rectangle())
                    .modifier(RingDrag(service: service, store: store))
            }
                .frame(height: 118)
                .padding(.horizontal, PanelLayout.horizontalInset)
                .padding(.vertical, 10)
                .background(.primary.opacity(0.05), in: .rect(cornerRadius: 14))
                .accessibilityLabel("Widget preview")
        }
        PreferenceGroup {
            ForEach(Array(store.ringOrder.enumerated()), id: \.element) { index, service in
                HStack(spacing: 9) {
                    HStack {
                        Image(systemName: "line.3.horizontal").foregroundStyle(.secondary)
                        Text(service.name)
                        Spacer()
                    }
                    .contentShape(Rectangle())
                    .modifier(RingDrag(service: service, store: store))
                    GlassEffectContainer(spacing: 2) {
                        HStack(spacing: 4) {
                            moveButton(service, from: index, by: -1)
                            moveButton(service, from: index, by: 1)
                        }
                    }
                }
                .frame(minHeight: 40).padding(.horizontal, PanelLayout.horizontalInset)
            }
        }
    }

    private func moveButton(_ service: UsageService, from index: Int, by offset: Int) -> some View {
        let direction = offset == -1 ? "up" : "down"
        let title = "Move \(service.name) \(direction)"
        let canMove = store.ringOrder.indices.contains(index + offset)
        return Button {
            store.moveRing(from: index, to: index + offset)
        } label: {
            Image(systemName: "arrow.\(direction)")
                .opacity(canMove ? 1 : 0.55)
        }
        .buttonStyle(PanelToolbarButton(diameter: 26, iconSize: 12))
        .disabled(!canMove)
        .help(title)
        .accessibilityLabel(title)
    }
}

private struct RingDrag: ViewModifier {
    let service: UsageService
    let store: UsageStore
    @State private var targeted = false

    func body(content: Content) -> some View {
        content
            .background(.tint.opacity(targeted ? 0.16 : 0), in: .rect(cornerRadius: 10))
            .draggable("ato-ring:" + service.rawValue)
            .dropDestination(for: String.self) { strings, _ in
                guard strings.count == 1,
                      let source = store.ringOrder.firstIndex(where: { "ato-ring:" + $0.rawValue == strings[0] }),
                      let target = store.ringOrder.firstIndex(of: service), source != target else { return false }
                store.moveRing(from: source, to: target)
                return true
            } isTargeted: { targeted = $0 }
            .help("Drag to reorder \(service.name)")
    }
}
