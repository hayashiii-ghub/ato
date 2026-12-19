import AppKit
import Carbon.HIToolbox
import SwiftUI

@MainActor
final class SettingsNavigation<Page>: ObservableObject {
    @Published var page: Page?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    @discardableResult
    func showSetupOnce(_ setup: Page, needed: Bool) -> Bool {
        let key = "didOfferInitialSetup"
        guard !defaults.bool(forKey: key), page == nil else { return false }
        defaults.set(true, forKey: key)
        if needed { page = setup }
        return needed
    }
}

struct SettingsWindowConfiguration {
    let showsDetail: Bool
    let setDetailOnLeft: (Bool) -> Void
    let handleKey: (NSEvent) -> Bool
}

private struct ConfigureSettingsWindowKey: EnvironmentKey {
    static let defaultValue: (@MainActor (SettingsWindowConfiguration) -> Void)? = nil
}

extension EnvironmentValues {
    var configureSettingsWindow: (@MainActor (SettingsWindowConfiguration) -> Void)? {
        get { self[ConfigureSettingsWindowKey.self] }
        set { self[ConfigureSettingsWindowKey.self] = newValue }
    }
}

struct SettingsWorkspace<Page: Hashable & RawRepresentable, Mark: View, Basics: View, Value: View,
                         Actions: View, Detail: View>: View where Page.RawValue == String {
    let appName: String
    let helpURL: URL
    let pages: [Page]
    @Binding var selected: Page?
    let accent: Color
    var isBusy = false
    var onBack: (() -> Void)?
    let onClose: () -> Void
    @ViewBuilder let wordmark: () -> Mark
    @ViewBuilder let basics: () -> Basics
    @ViewBuilder let value: (Page) -> Value
    @ViewBuilder let actions: (Page) -> Actions
    @ViewBuilder let detail: (Page) -> Detail

    var body: some View {
        PanelWorkspace(appName: appName, helpURL: helpURL, pages: pages, title: \.rawValue,
                       selected: $selected, accent: accent, isBusy: isBusy,
                       onBack: onBack, onClose: onClose,
                       wordmark: wordmark, toolbar: { EmptyView() }, basics: basics) { page in
            Text(page.rawValue).fontWeight(page == selected ? .semibold : .medium).layoutPriority(1)
            Spacer(minLength: 4)
            value(page).font(SettingsStyle.note).foregroundStyle(.secondary)
        } actions: { page in
            actions(page)
        } detail: { page in
            detail(page)
        }
    }
}

struct PanelWorkspace<Page: Hashable, Mark: View, Toolbar: View, Basics: View, Row: View,
                      Actions: View, Detail: View>: View {
    let appName: String
    let helpURL: URL
    let pages: [Page]
    let title: KeyPath<Page, String>
    @Binding var selected: Page?
    let accent: Color
    var isBusy = false
    var onBack: (() -> Void)?
    let onClose: () -> Void
    @ViewBuilder let wordmark: () -> Mark
    @ViewBuilder let toolbar: () -> Toolbar
    @ViewBuilder let basics: () -> Basics
    @ViewBuilder let rowContent: (Page) -> Row
    @ViewBuilder let actions: (Page) -> Actions
    @ViewBuilder let detail: (Page) -> Detail

    @Environment(\.configureSettingsWindow) private var configure
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var detailOnLeft = false
    @FocusState private var focused: Page?
    @State private var hovered: Page?
    private var iconButtonStyle: ClipIconButton { ClipIconButton(iconSize: 16) }

    var body: some View {
        PanelSplitView(detailOnLeft: detailOnLeft, showsDetail: selected != nil) {
            home
        } detail: {
            if let selected { detailPanel(selected) }
        }
        .font(SettingsStyle.action)
        .tint(accent)
        .onChange(of: pages, initial: true) { configurePanel() }
        .onChange(of: selected != nil) { configurePanel() }
    }

    private func configurePanel() {
        configure?(SettingsWindowConfiguration(showsDetail: selected != nil,
            setDetailOnLeft: { detailOnLeft = $0 }, handleKey: handleKey))
    }

    private func handleKey(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.shift, .control, .command, .option]).isEmpty else { return false }
        switch Int(event.keyCode) {
        case kVK_Escape:
            if !event.isARepeat {
                if selected != nil { selected = nil } else { (onBack ?? onClose)() }
            }
        case kVK_UpArrow, kVK_DownArrow:
            let index = selected.flatMap { pages.firstIndex(of: $0) } ?? -1
            let next = index + (Int(event.keyCode) == kVK_UpArrow ? -1 : 1)
            if next == -1 { selected = nil }
            else if pages.indices.contains(next) { selected = pages[next] }
        default: return false
        }
        return true
    }

    private var home: some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                if let onBack {
                    Button(action: onBack) { Image(systemName: "chevron.left") }
                        .accessibilityLabel("Back")
                        .help("Back to usage")
                }
                wordmark()
                    .accessibilityElement(children: .ignore).accessibilityLabel(appName)
                    .accessibilityAddTraits(.isHeader)
                    .allowsHitTesting(false)
                    .padding(.leading, onBack == nil ? 11.5 : 0)
                Spacer()
                toolbar()
                Button(action: onClose) { Image(systemName: "xmark") }
                    .accessibilityLabel("Close").help("Close")
            }
            .buttonStyle(iconButtonStyle)
            .padding(.horizontal, 13).padding(.top, 4).frame(height: 56)
            .background { WindowMoveBackground() }
            ScrollViewReader { reader in
                PanelScrollView {
                    VStack(spacing: 12) {
                        basics().id("settings-home")
                        if !pages.isEmpty {
                            PreferenceGroup {
                                ForEach(pages, id: \.self) { page in row(page).id(page) }
                            }
                        }
                    }
                    .padding(.horizontal, 13).padding(.vertical, 3)
                }
                .onChange(of: selected, initial: true) { _, page in
                    focused = page
                    if let page { reader.scrollTo(page) }
                    else { reader.scrollTo("settings-home", anchor: .top) }
                }
            }
            HStack {
                Link(destination: helpURL) { Image(systemName: "questionmark.circle") }
                    .buttonStyle(ClipIconButton(iconSize: 17))
                    .accessibilityLabel("Help").help("Help")
                Spacer()
                Button { NSApp.terminate(nil) } label: { Image(systemName: "power") }
                    .accessibilityLabel("Quit \(appName)").help("Quit \(appName)")
                    .disabled(isBusy)
            }
            .buttonStyle(iconButtonStyle)
            .padding(.horizontal, 13).padding(.bottom, 4).frame(height: 40)
            .background { WindowMoveBackground() }
        }
        .buttonStyle(.plain).labelStyle(PanelLabelStyle())
    }

    private func row(_ page: Page) -> some View {
        let active = page == selected
        return Button { selected = active ? nil : page } label: {
            HStack(spacing: 10) {
                rowContent(page)
                Image(systemName: detailOnLeft ? "chevron.left" : "chevron.right")
                    .font(.system(size: 11, weight: .medium)).foregroundStyle(active ? accent : .secondary)
                    .frame(width: 8)
                    .accessibilityHidden(true)
            }
            .lineLimit(1)
            .padding(.horizontal, 13).frame(minHeight: 40)
            .panelRowBackground(active: active, hover: hovered == page || (!active && focused == page), accent: accent)
            .contentShape(Rectangle())
        }
        .focused($focused, equals: page)
        .focusEffectDisabled()
        .onHover { over in
            withAnimation(reduceMotion ? nil : .easeOut(duration: 0.14)) {
                hovered = over ? page : (hovered == page ? nil : hovered)
            }
        }
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func detailPanel(_ page: Page) -> some View {
        VStack(spacing: 0) {
            HStack(spacing: 6) {
                Text(page[keyPath: title]).font(SettingsStyle.title).accessibilityAddTraits(.isHeader)
                Spacer()
                actions(page)
                Button { selected = nil } label: { Image(systemName: "xmark") }
                    .accessibilityLabel("Close details").help("Close details (Esc)")
            }
            .buttonStyle(iconButtonStyle)
            .padding(.leading, 4).padding(.bottom, 10)
            .background { WindowMoveBackground() }
            PanelScrollView {
                VStack(alignment: .leading, spacing: 12) { detail(page) }
                    .padding(.vertical, 3)
            }
            .id(page)
        }
    }
}
