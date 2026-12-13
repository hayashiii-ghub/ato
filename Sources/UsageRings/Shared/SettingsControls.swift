// Mirrored by hand in cc:, ato? and nee. Keep the three Shared directories identical.
import AppKit
import ServiceManagement
import SwiftUI

/// A slab of rows with hairlines between them. Its title, if it needs one, sits inside it.
struct SettingsSection<Accessory: View, Content: View>: View {
    private let title: String?
    private let accessory: Accessory
    private let content: Content

    init(_ title: String? = nil, accessory: Accessory = EmptyView(), @ViewBuilder content: () -> Content) {
        self.title = title
        self.accessory = accessory
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let title {
                HStack(spacing: 8) {
                    Text(title)
                        .font(SettingsStyle.heading)
                        .foregroundStyle(.secondary)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: 0)
                    accessory
                }
                .padding(.horizontal, 12)
                .padding(.top, 10)
                .padding(.bottom, 2)
            }
            Group(subviews: content) { rows in
                ForEach(rows) { row in
                    row
                    if row.id != rows.last?.id {
                        Divider().padding(.leading, 12)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SettingsStyle.card, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

extension View {
    /// The inset every row of a `SettingsSection` shares.
    func settingsCell() -> some View {
        padding(.horizontal, 12)
            .padding(.vertical, 6)
            .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
            // A minimum-height frame may be squeezed below its content; rows must keep their text.
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// One setting per row: its name on the left, its control on the right edge.
/// The second line is for a state or a problem, not for explaining the setting.
struct SettingsRow<Control: View>: View {
    private let title: String
    private let detail: String?
    private let isWarning: Bool
    private let control: Control

    init(
        _ title: String,
        detail: String? = nil,
        isWarning: Bool = false,
        @ViewBuilder control: () -> Control = { EmptyView() }
    ) {
        self.title = title
        self.detail = detail
        self.isWarning = isWarning
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                if let detail {
                    Text(detail)
                        .font(SettingsStyle.caption)
                        .foregroundStyle(isWarning ? Color.orange : Color.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
            control
        }
        .settingsCell()
    }
}

struct SettingsToggle: View {
    private let title: String
    private let detail: String?
    @Binding private var isOn: Bool

    init(_ title: String, detail: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        _isOn = isOn
    }

    var body: some View {
        SettingsRow(title, detail: detail) {
            Toggle(title, isOn: $isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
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
    let light: Color
    let dark: Color

    private static let image = Bundle.main.url(forResource: "SettingsWordmark", withExtension: "svg")
        .flatMap { NSImage(contentsOf: $0) }

    init?(punctuationWidth: CGFloat, light: Color, dark: Color) {
        guard Self.image != nil else { return nil }
        self.punctuationWidth = punctuationWidth
        self.light = light
        self.dark = dark
    }

    var body: some View {
        if let image = Self.image {
            // The color boundary falls in the gap before the punctuation.
            HStack(spacing: 0) {
                Color.primary
                (scheme == .dark ? dark : light).frame(width: punctuationWidth)
            }
            .frame(width: image.size.width, height: image.size.height)
            .mask(Image(nsImage: image).resizable())
            .padding(.leading, 1.5)
        }
    }
}

extension Binding {
    func disclosure<Section: Equatable>(_ section: Section) -> Binding<Bool> where Value == Section? {
        Binding<Bool>(
            get: { wrappedValue == section },
            set: { wrappedValue = $0 ? section : nil }
        )
    }
}

struct SettingsDisclosure: View {
    let title: String
    var value: String? = nil
    var version: String? = nil
    var detail: String? = nil
    var isWarning = false
    @Binding var isExpanded: Bool

    var body: some View {
        Button { isExpanded.toggle() } label: {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                    if let detail {
                        Text(detail)
                            .font(.system(size: 12))
                            .foregroundStyle(isWarning ? Color.orange : Color.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if let version {
                    Text(version)
                        .font(.system(size: 12).monospacedDigit())
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("Version \(version)")
                }
                Spacer(minLength: 0)
                if let value {
                    Text(value).font(SettingsStyle.body).foregroundStyle(.secondary)
                }
                Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                    .font(SettingsStyle.statusSymbol)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
            .frame(minHeight: 46)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
        .padding(.horizontal, 12)
    }
}

struct SystemSettingsSection: View {
    @ObservedObject var updates: AppUpdateController
    @Binding var showsUpdates: Bool
    let isBusy: Bool
    @State private var opensAtLogin = LaunchAtLogin.isEnabled
    @State private var loginError: String?

    private var version: String? {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
    }

    private var updateSummary: String {
        if !updates.checksAutomatically { return "Manual" }
        return updates.installsAutomatically ? "Automatic" : "Check only"
    }

    var body: some View {
        SettingsSection {
            SettingsToggle("Open at login", isOn: Binding(
                get: { opensAtLogin },
                set: { enabled in
                    do {
                        try LaunchAtLogin.setEnabled(enabled)
                        loginError = nil
                    } catch {
                        loginError = error.localizedDescription
                    }
                    opensAtLogin = LaunchAtLogin.isEnabled
                }
            ))
            .frame(minHeight: 46)
            if let loginError {
                SettingsNote(loginError, isWarning: true)
            }
            if updates.isConfigured {
                SettingsDisclosure(title: "Updates", value: updateSummary, version: version, isExpanded: $showsUpdates)
                if showsUpdates {
                    SettingsToggle("Check for updates automatically", isOn: $updates.checksAutomatically)
                    if updates.checksAutomatically {
                        SettingsToggle("Install updates automatically", isOn: $updates.installsAutomatically)
                            .help("Downloads in the background and installs when you quit.")
                    }
                    Button("Check for Updates…", action: updates.checkForUpdates)
                        .buttonStyle(.link)
                        .disabled(!updates.canCheckForUpdates || isBusy)
                        .settingsCell()
                }
            } else if let version {
                SettingsRow("Version") { Text(version).monospacedDigit().foregroundStyle(.secondary) }
                    .frame(minHeight: 46)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            opensAtLogin = LaunchAtLogin.isEnabled
        }
    }
}

struct SettingsActions: View {
    let appName: String
    let helpURL: URL
    let isBusy: Bool

    var body: some View {
        HStack {
            Link(destination: helpURL) { Label("Help", systemImage: "questionmark.circle") }
            Spacer()
            Button("Quit \(appName)") { NSApp.terminate(nil) }
                .disabled(isBusy)
        }
        .font(SettingsStyle.body)
        .foregroundStyle(.secondary)
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .frame(minHeight: 26)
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
