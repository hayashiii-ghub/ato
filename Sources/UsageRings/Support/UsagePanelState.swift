import Combine
import Foundation
import UsageCore

@MainActor
final class UsagePanelState: ObservableObject {
    private static let menuBarKey = "showInMenuBar"
    private let defaults: UserDefaults
    let shortcut: AppShortcut

    @Published var showsSettings = false
    @Published var editingMessage: UsageAlertSettings.Stage?
    @Published var showsMenuBarIcon: Bool {
        didSet { defaults.set(showsMenuBarIcon, forKey: Self.menuBarKey) }
    }

    init(defaults: UserDefaults = .standard, toggleUsage: @escaping () -> Void = {}) {
        self.defaults = defaults
        shortcut = AppShortcut(defaults: defaults, onDown: toggleUsage)
        showsMenuBarIcon = defaults.bool(forKey: Self.menuBarKey)
    }
}
