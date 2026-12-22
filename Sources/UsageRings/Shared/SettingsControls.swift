// Mirrored by hand in cc:, ato? and nee. Keep the three Shared directories identical.
import AppKit
import ServiceManagement
import SwiftUI

extension View {
    func settingsCell() -> some View {
        padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            // A minimum-height frame may be squeezed below its content; rows must keep their text.
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A line of guidance or a result inside a section, for text that is not itself a setting.
struct SettingsNote: View {
    private let text: String
    private let isWarning: Bool

    init(_ text: String, isWarning: Bool = false) {
        self.text = text
        self.isWarning = isWarning
    }

    var body: some View {
        Text(text)
            .font(SettingsStyle.caption)
            .foregroundStyle(isWarning ? Color.orange : Color.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .settingsCell()
    }
}

enum LaunchAtLogin {
    /// True when macOS started the app as a login item, so it should stay out of the way.
    static var wasLaunchedAtLogin: Bool {
        let event = NSAppleEventManager.shared().currentAppleEvent
        return event?.eventID == kAEOpenApplication
            && event?.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) throws {
        if enabled {
            try SMAppService.mainApp.register()
        } else {
            try SMAppService.mainApp.unregister()
        }
    }
}

struct SettingsWordmark: View {
    @Environment(\.colorScheme) private var scheme
    let punctuationWidth: CGFloat
    let scale: CGFloat
    let light: Color
    let dark: Color

    private static let image = SettingsStyle.resources.url(forResource: "SettingsWordmark", withExtension: "svg")
        .flatMap { NSImage(contentsOf: $0) }

    init?(punctuationWidth: CGFloat, width: CGFloat, light: Color, dark: Color) {
        guard let image = Self.image, image.size.width > 0 else { return nil }
        self.scale = width / image.size.width
        self.punctuationWidth = punctuationWidth
        self.light = light
        self.dark = dark
    }

    var body: some View {
        if let image = Self.image {
            // The color boundary falls in the gap before the punctuation.
            HStack(spacing: 0) {
                Color.primary
                (scheme == .dark ? dark : light).frame(width: punctuationWidth * scale)
            }
            .frame(width: image.size.width * scale, height: image.size.height * scale)
            .mask(Image(nsImage: image).resizable().interpolation(.high))
        }
    }
}

struct PanelLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 5) {
            configuration.icon
            configuration.title
        }
    }
}

struct PanelToolbarButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 15, weight: .medium))
            .frame(width: 30, height: 30)
            .glassEffect(.regular.interactive(enabled), in: .circle)
            .frame(width: 32, height: 32)
            .contentShape(Rectangle())
            .opacity(enabled ? 1 : 0.4)
    }
}

struct ClipIconButton: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    var size: CGFloat = 32
    var iconSize: CGFloat = 14

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: iconSize, weight: .medium))
            .frame(width: size, height: size)
            .contentShape(Rectangle())
            .modifier(Highlight(pressed: configuration.isPressed, enabled: enabled))
            .opacity(enabled ? 1 : 0.4)
    }

    // Each icon tracks its own hover, even when the style is applied to a whole toolbar.
    private struct Highlight: ViewModifier {
        let pressed: Bool
        let enabled: Bool
        @State private var hovered = false

        func body(content: Content) -> some View {
            content
                .background(Color.primary.opacity(enabled ? (pressed ? 0.16 : hovered ? 0.09 : 0) : 0), in: Circle())
                .onHover { hovered = $0 }
        }
    }
}

struct SettingsRowStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .panelRowBackground(active: false, hover: enabled && hovered, accent: .primary)
            .onHover { hovered = $0 }
    }
}

struct SettingsLinkStyle: ButtonStyle {
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.tint)
            .underline(enabled && hovered)
            .opacity(enabled ? (configuration.isPressed ? 0.65 : 1) : 0.45)
            .onHover { hovered = $0 }
    }
}

struct SettingsAddButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(title, action: action)
            .buttonStyle(SettingsLinkStyle())
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 13)
    }
}

struct ShortcutWarning: View {
    var body: some View {
        Image(systemName: "exclamationmark.circle")
            .foregroundStyle(.orange)
            .accessibilityLabel("Shortcut unavailable")
    }
}

struct ShortcutResetButton: View {
    let shortcut: String
    let spokenShortcut: String
    let action: () -> Void

    var body: some View {
        Button("Reset to \(shortcut)", action: action)
            .buttonStyle(SettingsLinkStyle())
            .accessibilityLabel("Reset shortcut to \(spokenShortcut)")
            .settingsCell()
    }
}

struct LoginPreference: View {
    @State private var opensAtLogin = LaunchAtLogin.isEnabled
    @State private var loginError: String?

    var body: some View {
        Group {
            PreferenceSwitch("Open at login", isOn: Binding(
                get: { opensAtLogin },
                set: { requested in
                    do {
                        try LaunchAtLogin.setEnabled(requested)
                        loginError = nil
                    } catch { loginError = error.localizedDescription }
                    opensAtLogin = LaunchAtLogin.isEnabled
                }
            ))
            if let loginError { SettingsNote(loginError, isWarning: true) }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            opensAtLogin = LaunchAtLogin.isEnabled
        }
    }
}

struct GeneralSettings: View {
    let appName: String
    let helpURL: URL
    @Binding var menuVisible: Bool
    let hiddenHint: String
    var isBusy = false

    var body: some View {
        PreferenceGroup {
            PreferenceSwitch(menuBar: $menuVisible, hiddenHint: hiddenHint)
            LoginPreference()
        }
        PreferenceGroup {
            external("Help", url: helpURL)
            license("App license", filename: "LICENSE")
            license("Third-party notices", filename: "THIRD_PARTY_NOTICES.md")
        }
        PreferenceGroup {
            Button { NSApp.terminate(nil) } label: {
                PreferenceRow("Quit \(appName)") { Text("⌘Q").foregroundStyle(.secondary) }
                    .contentShape(Rectangle())
            }
            .buttonStyle(SettingsRowStyle()).disabled(isBusy)
        }
    }

    @ViewBuilder private func license(_ title: String, filename: String) -> some View {
        if let file = SettingsStyle.resources.url(forResource: filename, withExtension: nil) {
            Button {
                NSWorkspace.shared.open([file], withApplicationAt:
                    URL(fileURLWithPath: "/System/Applications/TextEdit.app"), configuration: .init())
            } label: {
                PreferenceRow(title) { Image(systemName: "arrow.up.right").foregroundStyle(.secondary) }
                    .contentShape(Rectangle())
            }.buttonStyle(SettingsRowStyle())
        }
    }
}

private func external(_ title: String, url: URL) -> some View {
    Button { NSWorkspace.shared.open(url) } label: {
        PreferenceRow(title) { Image(systemName: "arrow.up.right").foregroundStyle(.secondary) }
            .contentShape(Rectangle())
    }.buttonStyle(SettingsRowStyle())
}

struct AppVersion: View {
    let appName: String
    @ObservedObject var updates: AppUpdateController
    let releasesURL: URL
    var isBusy = false

    var body: some View {
        VStack(spacing: 10) {
            VStack(spacing: 2) {
                Image(nsImage: SettingsStyle.appIcon)
                    .resizable().interpolation(.high).scaledToFit()
                    .frame(width: 84, height: 84)
                    .accessibilityHidden(true)
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(appName).font(.system(size: 14, weight: .semibold))
                    Text(SettingsStyle.version).font(SettingsStyle.action).foregroundStyle(.secondary)
                }
                .accessibilityElement(children: .combine)
            }
            AppUpdateView(updates: updates, isBusy: isBusy)
        }
        .frame(maxWidth: .infinity)
        .padding(.bottom, 4)
        if updates.isConfigured {
            PreferenceGroup {
                PreferenceSwitch("Check automatically", isOn: $updates.checksAutomatically)
                if updates.checksAutomatically {
                    PreferenceSwitch("Install automatically", detail: "Downloads in the background and installs when you quit.",
                                     isOn: $updates.installsAutomatically)
                }
            }
            .disabled(updates.status == .askingPermission)
        }
        PreferenceGroup { external("Release Notes", url: updates.status.releaseNotes ?? releasesURL) }
    }
}

extension SettingsStyle {
    @MainActor static let appIcon = NSWorkspace.shared.icon(forFile: resources.bundlePath)

    static let resources: Bundle = {
        #if DEBUG
        // SwiftPM's test host has no app resources. Render tests can use the signed bundle.
        if let path = ProcessInfo.processInfo.environment["SETTINGS_TEST_BUNDLE"], let bundle = Bundle(path: path) {
            return bundle
        }
        #endif
        return .main
    }()

    static var version: String {
        let version = resources.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return version.flatMap { $0 == "0.0.0" ? nil : $0 } ?? "Development"
    }
}
