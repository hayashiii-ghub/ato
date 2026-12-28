// Mirrored by hand in cc:, ato? and nee. Keep the three Shared directories identical.
import AppKit

@MainActor
final class StatusMenu: NSObject {
    let menu: NSMenu
    private let helpURL: URL
    private let showSettings: () -> Void

    init(appName: String, helpURL: URL, menu: NSMenu = NSMenu(), showSettings: @escaping () -> Void) {
        self.menu = menu
        self.helpURL = helpURL
        self.showSettings = showSettings
        super.init()

        menu.title = appName
        menu.addItem(withTitle: "Settings", action: #selector(settings), keyEquivalent: ",").target = self
        menu.addItem(withTitle: "Help", action: #selector(help), keyEquivalent: "").target = self
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit \(appName)", action: #selector(NSApplication.terminate(_:)),
                     keyEquivalent: "q").target = NSApp
    }

    static func isMenuClick(_ event: NSEvent?) -> Bool {
        event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
    }

    static func anchor(for button: NSStatusBarButton, event: NSEvent?) -> (frame: NSRect, screen: NSScreen)? {
        // On a second display the click belongs to a copy of the button's window.
        let clicked = event?.type == .leftMouseUp ? event?.window : nil
        guard let window = clicked ?? button.window, let screen = window.screen else { return nil }
        return (window.frame, screen)
    }

    func show(on item: NSStatusItem) {
        // A permanently attached menu would also intercept the primary click.
        item.menu = menu
        defer { item.menu = nil }
        item.button?.performClick(nil)
    }

    @objc private func settings() { showSettings() }
    @objc private func help() { NSWorkspace.shared.open(helpURL) }
}
