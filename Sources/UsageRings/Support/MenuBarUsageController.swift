import AppKit
import SwiftUI

@MainActor
final class MenuBarUsageController {
    private let store: UsageStore
    private var panel: NSPanel?
    private var localMonitor: Any?
    private var globalMonitor: Any?

    init(store: UsageStore) {
        self.store = store
    }

    func toggle(relativeTo button: NSStatusBarButton, event: NSEvent?) {
        // The clicked status item can be on a different display from the button's host window.
        let clickWindow = event?.type == .leftMouseUp ? event?.window : nil
        guard let anchor = clickWindow ?? button.window, let screen = anchor.screen else { return }
        let shouldClose = panel?.screen == screen && panel?.isVisible == true
        hide()
        guard !shouldClose else { return }

        let anchorFrame = anchor.frame
        let visibleFrame = screen.visibleFrame
        let panel = UsagePopupPanel(
            contentRect: Self.frame(anchor: anchorFrame, visible: visibleFrame, height: 280),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.title = "ato?"
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.hidesOnDeactivate = false
        panel.level = .popUpMenu
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        self.panel = panel

        let host = NSHostingView(rootView: MenuBarUsageView(store: store) { [weak panel] height in
            guard let panel else { return }
            let frame = Self.frame(anchor: anchorFrame, visible: visibleFrame, height: height)
            guard frame != panel.frame else { return }
            panel.setFrame(frame, display: true)
            panel.invalidateShadow()
        })
        host.sizingOptions = []
        panel.contentView = host
        host.layoutSubtreeIfNeeded()
        monitorEvents(anchor: anchor)
        panel.orderFrontRegardless()
        panel.makeKey()
        panel.makeFirstResponder(nil)
    }

    static func frame(anchor: NSRect, visible: NSRect, height: CGFloat) -> NSRect {
        let width = min(372, visible.width - 16)
        let x = min(max(anchor.midX - width / 2, visible.minX + 8), visible.maxX - width - 8)
        let top = min(anchor.minY, visible.maxY) - 4
        let height = min(height.rounded(.up), top - visible.minY - 8)
        return NSRect(x: x.rounded(), y: top - height, width: width, height: height)
    }

    func hide() {
        if let localMonitor { NSEvent.removeMonitor(localMonitor) }
        if let globalMonitor { NSEvent.removeMonitor(globalMonitor) }
        localMonitor = nil
        globalMonitor = nil
        panel?.orderOut(nil)
        panel = nil
    }

    private func monitorEvents(anchor: NSWindow) {
        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: clicks.union(.keyDown)) { [weak self, weak anchor] event in
            guard let self, let panel, NSApp.modalWindow == nil else { return event }
            if event.type == .keyDown {
                if panel.isKeyWindow && event.keyCode == 53 {
                    hide()
                    return nil
                }
            } else if event.window !== panel && event.window !== anchor {
                hide()
            }
            return event
        }
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak self] _ in
            self?.hide()
        }
    }
}

private final class UsagePopupPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}
