import Combine
import Foundation

@MainActor
final class UsagePanelState: ObservableObject {
    private static let menuBarKey = "showInMenuBar"
    private let defaults: UserDefaults

    @Published var showsSettings = false
    @Published var showsMenuBarIcon: Bool {
        didSet { defaults.set(showsMenuBarIcon, forKey: Self.menuBarKey) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        showsMenuBarIcon = defaults.bool(forKey: Self.menuBarKey)
    }
}
