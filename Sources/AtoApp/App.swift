import AppKit
import Combine
import SwiftUI

@main
struct AtoMain {
    @MainActor static func main() {
        if InstallWindow.runIfNeeded(name: "ato?", bundleName: "ato?.app",
                                     accent: UsageDetailsView.accent) { return }
        let app = NSApplication.shared
        let delegate = AtoApplication()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        withExtendedLifetime(delegate) { app.run() }
    }
}

@MainActor
final class AtoApplication: NSObject, NSApplicationDelegate {
    private lazy var notifications: UsageNotificationController = UsageNotificationController(onOpen: { [weak self] in self?.showWindow() })
    private lazy var store: UsageStore = UsageStore(onSnapshot: { [weak self] snapshot in
        self?.notifications.update(snapshot)
    })
    private lazy var mobile = MobileAccess(store: store)
    private let updateController = AppUpdateController()
    private let widgetRecovery = UsageWidgetRecovery()
    private lazy var panelState: UsagePanelState = UsagePanelState { [weak self] in
        guard let self else { return }
        self.navigation.setupStep = nil
        self.navigation.page = nil
        self.panelState.showsSettings = false
        self.window.toggle()
    }
    private let navigation = SettingsNavigation<UsageDetailsView.Details>()
    private var menuBarObservation: AnyCancellable?
    private var statusItem: NSStatusItem?
    private lazy var statusMenu = StatusMenu(appName: "ato?", helpURL: UsageDetailsView.helpURL) { [weak self] in
        self?.panelState.showsSettings = true
        self?.showWindow()
    }
    // Owned here rather than by the view so quitting can wait for an install in progress.
    private let agentTools = AgentToolsController()
    private lazy var window = PanelController(
        title: "ato?",
        onClose: { [unowned self] in
            navigation.setupStep = nil
            navigation.page = nil
            updateController.clearResult()
        }
    ) { [unowned self] close in
        UsageDetailsView(store: store, panel: panelState, updateController: updateController, notifications: notifications,
                         agentTools: agentTools, mobile: mobile, navigation: navigation, onClose: close)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        menuBarObservation = panelState.$showsMenuBarIcon.removeDuplicates().sink { [weak self] visible in
            self?.setMenuBarVisible(visible)
        }
        updateController.onNeedsAttention = { [weak self] in
            self?.navigation.page = .about
            self?.panelState.showsSettings = true
            self?.window.showForUpdate()
        }
        updateController.isIdleForUpdate = { [weak self] in
            guard let self, self.navigation.setupStep == nil else { return false }
            return !self.store.isRefreshing && !self.agentTools.isWorking
        }
        updateController.start()
        panelState.shortcut.start()
        store.startIfEnabled()
        mobile.restore()
        if !LaunchAtLogin.wasLaunchedAtLogin {
            navigation.showSetupOnce(needed: store.needsConsent)
            showWindow()
        }
        Task { await widgetRecovery.recoverIfNeeded() }
    }

    private func showWindow() {
        window.show()
    }

    func applicationDidChangeScreenParameters(_ notification: Notification) {
        window.closeMenu()
    }

    private func setMenuBarVisible(_ visible: Bool) {
        if !visible {
            if let statusItem { NSStatusBar.system.removeStatusItem(statusItem) }
            statusItem = nil
            return
        }

        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.autosaveName = "ato"
        let image = Bundle.main.url(forResource: "MenuBarTemplate", withExtension: "svg")
            .flatMap { NSImage(contentsOf: $0) }
            ?? NSImage(systemSymbolName: "questionmark", accessibilityDescription: "ato?")
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = "ato?"
        item.button?.setAccessibilityLabel("ato?")
        item.button?.target = self
        item.button?.action = #selector(statusItemClicked)
        item.button?.sendAction(on: [.leftMouseUp, .rightMouseUp])
        statusItem = item
    }

    @objc private func statusItemClicked(_ button: NSStatusBarButton) {
        let event = NSApp.currentEvent
        if StatusMenu.isMenuClick(event), let statusItem {
            window.closeMenu()
            statusMenu.show(on: statusItem)
        } else if let anchor = StatusMenu.anchor(for: button, event: event) {
            navigation.page = nil
            panelState.showsSettings = false
            window.toggleMenu(below: anchor.frame, on: anchor.screen)
        }
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        guard urls.contains(where: { $0.scheme == "ato" && $0.host == "usage" }) else { return }
        showWindow()
        Task { await store.refresh() }
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        guard updateController.allowsTermination() else { return .terminateCancel }
        return agentTools.isWorking ? .terminateCancel : .terminateNow
    }

    func applicationWillTerminate(_ notification: Notification) {
        mobile.shutdown()
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        showWindow()
        return true
    }
}
