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

    private static let image = Bundle.main.url(forResource: "SettingsWordmark", withExtension: "svg")
        .flatMap { NSImage(contentsOf: $0) }

    init?(punctuationWidth: CGFloat, scale: CGFloat, light: Color, dark: Color) {
        guard Self.image != nil else { return nil }
        self.scale = scale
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
            .mask(Image(nsImage: image).resizable())
            .padding(.leading, 1.5)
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

struct ShortcutResetButton: View {
    let shortcut: String
    let spokenShortcut: String
    let action: () -> Void

    var body: some View {
        Button("Reset to \(shortcut)", action: action)
            .buttonStyle(.link)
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

struct AppAbout<Mark: View>: View {
    @ObservedObject var updates: AppUpdateController
    let helpURL: URL
    let releasesURL: URL
    var isBusy = false
    @ViewBuilder var wordmark: () -> Mark

    var body: some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 6) {
                wordmark().frame(height: 24)
                Text(SettingsStyle.version).font(SettingsStyle.note).foregroundStyle(.secondary)
            }
            .fixedSize()
            Spacer(minLength: 0)
            AppUpdateView(updates: updates, isBusy: isBusy)
        }
        .padding(.horizontal, 12).frame(minHeight: 55)
        if updates.isConfigured {
            PreferenceGroup("Updates") {
                PreferenceSwitch("Check for updates automatically", isOn: $updates.checksAutomatically)
                if updates.checksAutomatically {
                    PreferenceSwitch("Install updates automatically", detail: "Downloads in the background and installs when you quit.",
                                     isOn: $updates.installsAutomatically)
                }
            }
            .disabled(updates.status == .askingPermission)
        }
        PreferenceGroup("Support") {
            PreferenceRow("Help") {
                Link(destination: helpURL) { Label("GitHub", systemImage: "arrow.up.right") }
            }
            PreferenceRow("Release notes") {
                Link(destination: updates.status.releaseNotes ?? releasesURL) {
                    Label(updates.status.releaseNotes == nil ? "Releases" : "What’s new", systemImage: "arrow.up.right")
                }
            }
        }
    }
}

extension SettingsStyle {
    static var version: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return version.flatMap { $0 == "0.0.0" ? nil : $0 } ?? "Development"
    }
}
