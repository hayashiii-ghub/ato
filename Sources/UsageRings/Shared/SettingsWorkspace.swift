import AppKit
import Carbon.HIToolbox
import SwiftUI

@MainActor
final class SettingsNavigation<Page>: ObservableObject {
    @Published var page: Page? {
        didSet { if page != nil { setupStep = nil } }
    }
    @Published var setupStep: Int?
    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    @discardableResult
    func showSetupOnce(needed: Bool) -> Bool {
        let key = "didOfferInitialSetup"
        guard !defaults.bool(forKey: key), page == nil else { return false }
        defaults.set(true, forKey: key)
        if needed { setupStep = 0 }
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
    let sections: [[Page]]
    @Binding var selected: Page?
    let accent: Color
    var onBack: (() -> Void)?
    let onClose: () -> Void
    @ViewBuilder let wordmark: () -> Mark
    @ViewBuilder let basics: () -> Basics
    @ViewBuilder let value: (Page) -> Value
    @ViewBuilder let actions: (Page) -> Actions
    @ViewBuilder let detail: (Page) -> Detail

    var body: some View {
        PanelWorkspace(appName: appName, sections: sections, title: \.rawValue,
                       selected: $selected, accent: accent, groupsBasics: true,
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
    let sections: [[Page]]
    let title: KeyPath<Page, String>
    @Binding var selected: Page?
    let accent: Color
    var groupsBasics = false
    var onBack: (() -> Void)?
    let onClose: () -> Void
    @ViewBuilder let wordmark: () -> Mark
    @ViewBuilder let toolbar: () -> Toolbar
    @ViewBuilder let basics: () -> Basics
    @ViewBuilder let rowContent: (Page) -> Row
    @ViewBuilder let actions: (Page) -> Actions
    @ViewBuilder let detail: (Page) -> Detail

    var pages: [Page] { sections.flatMap { $0 } }
    @Environment(\.configureSettingsWindow) private var configure
    @State private var detailOnLeft = false
    @FocusState private var focused: Page?
    @State private var hovered: Page?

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
            PanelToolbar {
                if let onBack { PanelBackButton(action: onBack) }
                wordmark()
                    .accessibilityElement(children: .ignore).accessibilityLabel(appName)
                    .accessibilityAddTraits(.isHeader)
                    .allowsHitTesting(false)
                    .padding(.leading, onBack == nil ? 11.5 : 0)
                Spacer()
                PanelActions {
                    toolbar()
                    Button(action: onClose) { Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)) }
                        .accessibilityLabel("Close").help("Close")
                }
            }
            .padding(.horizontal, PanelLayout.horizontalInset).padding(.top, 4).frame(height: 56)
            .background { WindowMoveBackground() }
            ScrollViewReader { reader in
                PanelScrollView {
                    VStack(spacing: 12) {
                        if !groupsBasics { basics() }
                        ForEach(sections.indices, id: \.self) { index in
                            PreferenceGroup(grouped: groupsBasics) {
                                if groupsBasics && index == 0 { basics() }
                                ForEach(sections[index], id: \.self) { page in row(page).id(page) }
                            }
                        }
                    }
                    .id("settings-home")
                    .padding(.horizontal, PanelLayout.horizontalInset).padding(.vertical, 3)
                }
                .onChange(of: selected, initial: true) { _, page in
                    focused = page
                    if let page { reader.scrollTo(page) }
                    else { reader.scrollTo("settings-home", anchor: .top) }
                }
            }
        }
        .buttonStyle(.plain).labelStyle(PanelLabelStyle())
    }

    private func row(_ page: Page) -> some View {
        let active = page == selected
        return Button { selected = active ? nil : page } label: {
            HStack(spacing: 10) {
                rowContent(page)
                Image(systemName: detailOnLeft ? "chevron.left" : "chevron.right")
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(active ? accent : .secondary)
                    .frame(width: 8)
                    .accessibilityHidden(true)
            }
            .lineLimit(1)
            .padding(.horizontal, PanelLayout.horizontalInset).frame(minHeight: 40)
            .panelRowBackground(active: active, hover: hovered == page || (!active && focused == page), accent: accent)
            .contentShape(Rectangle())
        }
        .focused($focused, equals: page)
        .focusEffectDisabled()
        .onHover { over in
            hovered = over ? page : (hovered == page ? nil : hovered)
        }
        .accessibilityAddTraits(active ? .isSelected : [])
    }

    private func detailPanel(_ page: Page) -> some View {
        VStack(spacing: 0) {
            PanelToolbar {
                Text(page[keyPath: title]).font(SettingsStyle.title).accessibilityAddTraits(.isHeader)
                Spacer()
                PanelActions {
                    actions(page)
                    Button { selected = nil } label: { Image(systemName: "xmark").font(.system(size: 13, weight: .semibold)) }
                        .accessibilityLabel("Close details").help("Close details (Esc)")
                }
            }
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

private struct PanelToolbar<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        GlassEffectContainer(spacing: 2) {
            HStack(spacing: 6, content: content)
        }
    }
}

struct PanelBackButton: View {
    let action: () -> Void

    var body: some View {
        PanelActions {
            Button(action: action) { Image(systemName: "chevron.left") }
                .accessibilityLabel("Back").help("Back")
        }
    }
}

private struct PanelActions<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        HStack(spacing: 2, content: content)
            .buttonStyle(PanelActionStyle())
            // Extend the glass past the buttons without moving their hit targets or the content below.
            .padding(2)
            .modifier(PanelToolSurface())
            .padding(-2)
    }
}

private struct PanelActionStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.modifier(Feedback(pressed: configuration.isPressed))
    }

    private struct Feedback: ViewModifier {
        let pressed: Bool
        @Environment(\.isEnabled) private var enabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion
        @State private var hovered = false

        func body(content: Content) -> some View {
            let highlighted = enabled && hovered
            content
                .panelSymbol(size: 14, highlighted: highlighted || pressed)
                .scaleEffect(pressed && !reduceMotion ? 0.92 : 1)
                .frame(width: 28, height: 28)
                .background(.primary.opacity(pressed ? 0.15 : highlighted ? 0.08 : 0), in: Circle())
                .padding(2)
                .contentShape(Rectangle())
                .opacity(enabled ? 1 : 0.45)
                .animation(reduceMotion ? nil : .easeOut(duration: highlighted ? 0.08 : 0.15), value: highlighted)
                .animation(reduceMotion ? nil : .easeOut(duration: 0.09), value: pressed)
                .onHover { hovered = $0 }
        }
    }
}
