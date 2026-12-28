// Mirrored by hand in cc:, ato? and nee. Keep the three Shared directories identical.
import AppKit
import SwiftUI

enum SettingsStyle {
    static let title = Font.system(size: 17, weight: .semibold)
    static let action = Font.system(size: 13, weight: .medium)
    static let note = Font.system(size: 12)
    static let body = Font.system(size: 13)
    static let heading = Font.system(size: 12, weight: .semibold)
    static let caption = Font.system(size: 11)
    static let statusSymbol = Font.system(size: 12, weight: .medium)
    static func adaptive(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        })
    }
}

@MainActor
final class PanelController: NSObject, NSWindowDelegate, PanelDragHandling {
    private let title: String
    private let size = PanelLayout.listSize
    private let onClose: () -> Void
    private let content: (_ close: @escaping () -> Void) -> AnyView
    private var window: PanelWindow?
    private var settings: SettingsWindowConfiguration?
    private var listOffset: CGFloat = 0
    private var hostingController: NSHostingController<AnyView>?
    private var localClicks: Any?
    private var globalClicks: Any?

    init<Content: View>(
        title: String,
        onClose: @escaping () -> Void = {},
        content: @escaping (_ close: @escaping () -> Void) -> Content
    ) {
        self.title = title
        self.onClose = onClose
        self.content = { AnyView(content($0)) }
    }

    func showForUpdate() {
        // Reopening a visible menu panel as a standalone window moves the user's controls.
        guard window?.isVisible != true, !LaunchAtLogin.wasLaunchedAtLogin else { return }
        show()
    }

    func toggle() {
        if let window, window.isVisible { window.close() }
        else { show() }
    }

    func show() {
        if window?.isMenuPanel == true { discardWindow() }
        let window = window ?? makeWindow()
        let isOpening = !window.isVisible
        hostingController?.rootView = rootView(for: window)
        if settings != nil { positionSettings() }
        else { fitToScreen(window) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        // A scheduled update can ask for the panel while another app is active.
        window.orderFrontRegardless()
        if isOpening {
            window.makeFirstResponder(nil)
        }
    }

    func toggleMenu(below icon: NSRect, on screen: NSScreen) {
        if let window, window.isMenuPanel, window.isVisible, window.screen == screen {
            window.close()
            return
        }
        discardWindow()
        let anchor = PanelLayout.Anchor.menu(icon.midX, bottom: icon.minY)
        let frame = anchor.frame(for: size, in: screen.visibleFrame)
        let panel = makeWindow(menuFrame: frame)
        panel.orderFrontRegardless()
        panel.makeKey()
        panel.makeFirstResponder(nil)

        let clicks: NSEvent.EventTypeMask = [.leftMouseDown, .rightMouseDown, .otherMouseDown]
        localClicks = NSEvent.addLocalMonitorForEvents(matching: clicks) { [weak panel] event in
            guard let panel, NSApp.modalWindow == nil, panel.attachedSheet == nil,
                  event.window !== panel, event.window?.parent !== panel, !(event.window is NSColorPanel),
                  !icon.contains(event.cgEvent?.unflippedLocation ?? NSEvent.mouseLocation) else { return event }
            panel.close()
            return event
        }
        globalClicks = NSEvent.addGlobalMonitorForEvents(matching: clicks) { [weak panel] _ in
            guard let panel, NSApp.modalWindow == nil, panel.attachedSheet == nil else { return }
            panel.close()
        }
    }

    func closeMenu() {
        if window?.isMenuPanel == true { window?.close() }
    }

    private func discardWindow() {
        if let localClicks { NSEvent.removeMonitor(localClicks) }
        if let globalClicks { NSEvent.removeMonitor(globalClicks) }
        localClicks = nil
        globalClicks = nil
        window?.delegate = nil
        window?.orderOut(nil)
        window = nil
        hostingController = nil
        settings = nil
        listOffset = 0
    }

    func windowWillClose(_ notification: Notification) {
        if window?.isMenuPanel == true { discardWindow() }
        onClose()
    }

    func windowDidResize(_ notification: Notification) {
        // The shadow follows the rounded sheet, which AppKit does not track for a clear window.
        window?.invalidateShadow()
    }

    private func configureSettings(_ configuration: SettingsWindowConfiguration) {
        settings = configuration
        window?.settingsKey = configuration.handleKey
        positionSettings()
    }

    private func positionSettings(at anchor: PanelLayout.Anchor? = nil, on screen: NSScreen? = nil) {
        guard let window, let settings, let screen = screen ?? window.screen ?? NSScreen.main else { return }
        let home = CGPoint(x: window.frame.minX + listOffset, y: window.frame.maxY)
        let placement = PanelLayout.placement(at: anchor ?? .topLeft(home),
                                                  showsDetail: settings.showsDetail, in: screen.visibleFrame)
        listOffset = placement.listOffset
        settings.setDetailOnLeft(placement.detailOnLeft)
        guard window.frame != placement.frame else { return }
        window.setFrame(placement.frame, display: true)
        window.invalidateShadow()
    }

    func dragHandle(at x: CGFloat) -> (pane: PanelLayout.Pane, offset: CGFloat) {
        guard let settings, settings.showsDetail, let window else { return (.list, x) }
        return PanelLayout.dragHandle(at: x, in: window.frame, listOffset: listOffset)
    }

    func drag(_ pane: PanelLayout.Pane, to origin: NSPoint, pointer: NSPoint) {
        guard let window else { return }
        let screen = NSScreen.screens.first { $0.frame.contains(pointer) } ?? window.screen
        let top = CGPoint(x: origin.x, y: origin.y + window.frame.height)
        positionSettings(at: .topLeft(top, pane: pane), on: screen)
    }

    func windowDidChangeScreen(_ notification: Notification) {
        positionSettings()
    }

    private func rootView(for panel: PanelWindow) -> AnyView {
        AnyView(
            content { [weak panel] in panel?.close() }
                .environment(\.configureSettingsWindow) { [weak self, weak panel] configuration in
                    guard let self, let panel, self.window === panel else { return }
                    self.configureSettings(configuration)
                }
        )
    }

    private func makeWindow(menuFrame: NSRect? = nil) -> PanelWindow {
        let window = PanelWindow(
            contentRect: menuFrame ?? NSRect(origin: .zero, size: size),
            styleMask: menuFrame == nil ? [.borderless] : [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        self.window = window
        window.title = title
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.delegate = self

        let hostingController = NSHostingController(rootView: rootView(for: window))
        // Keep the panel size stable when its content changes.
        hostingController.sizingOptions = []
        window.contentViewController = hostingController
        if let menuFrame {
            window.level = .popUpMenu
            window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
            window.setFrame(menuFrame, display: true)
        } else {
            window.setContentSize(size)
            window.center()
        }
        self.hostingController = hostingController
        return window
    }

    private func fitToScreen(_ window: NSWindow) {
        guard let screen = window.screen ?? NSScreen.main else { return }
        let available = screen.visibleFrame.insetBy(dx: 12, dy: 12)
        var frame = window.frame
        frame.size.width = min(frame.width, available.width)
        frame.size.height = min(frame.height, available.height)
        frame.origin.x = min(max(frame.minX, available.minX), available.maxX - frame.width)
        frame.origin.y = min(max(frame.minY, available.minY), available.maxY - frame.height)
        window.setFrame(frame, display: true)
    }
}

private final class PanelWindow: NSPanel {
    var isMenuPanel: Bool { styleMask.contains(.nonactivatingPanel) }

    // Borderless windows refuse key status by default, which would block text fields and shortcuts.
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { !isMenuPanel }

    var settingsKey: ((NSEvent) -> Bool)?

    override func sendEvent(_ event: NSEvent) {
        // Shortcut recorders consume their own keys in a local monitor before window dispatch.
        if event.type == .keyDown, attachedSheet == nil, settingsKey?(event) == true { return }
        super.sendEvent(event)
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let modifiers = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard modifiers == [.command] else { return super.performKeyEquivalent(with: event) }
        switch event.charactersIgnoringModifiers?.lowercased() {
        case "w":
            // performClose needs a close button, which a borderless window lacks.
            close()
            return true
        case "q":
            // Handled here so the shortcut works whichever control has focus.
            NSApp.terminate(nil)
            return true
        default:
            return super.performKeyEquivalent(with: event)
        }
    }
}
