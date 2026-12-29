import AppKit
import Carbon.HIToolbox
import AtoCore
import SwiftUI

struct UsageDetailsView: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var panel: UsagePanelState
    @ObservedObject var updateController: AppUpdateController
    @ObservedObject var notifications: UsageNotificationController
    @ObservedObject var agentTools: AgentToolsController
    @ObservedObject var mobile: MobileAccess
    @ObservedObject var navigation: SettingsNavigation<Details>
    let onClose: () -> Void
    enum Details: String, CaseIterable {
        case order = "Ring order"
        case notifications = "Notifications"
        case mobile = "Mobile"
        case shortcuts = "Shortcuts"
        case tools = "Integrations"
        case general = "General"
        case about = "Version"
    }

    @State private var service: UsageService?
    static let accent = SettingsStyle.adaptive(light: 0x168648, dark: 0x54D982)
    static let helpURL = URL(string: "https://github.com/hayashiii-ghub/ato#readme")!
    @ViewBuilder private var wordmark: some View {
        if let mark = SettingsWordmark(punctuationWidth: 9.5, width: 51,
                                       light: Color(red: 0.09, green: 0.61, blue: 0.31),
                                       dark: Color(red: 0.33, green: 0.85, blue: 0.51)) {
            // The tall t and question mark lift the optical center above the SVG midpoint.
            mark.padding(.leading, 1.5).offset(y: 1).accessibilityLabel("ato?")
        } else { Text("ato?").font(SettingsStyle.title) }
    }

    var body: some View {
        if let step = navigation.setupStep {
            UsageFirstRun(store: store, step: step, changeStep: { navigation.setupStep = $0 },
                          finish: { navigation.setupStep = nil; showUsage() }) { wordmark }
        } else if panel.showsSettings {
            settings
        } else {
            TimelineView(.periodic(from: .now, by: 30)) { timeline in
                usage(at: timeline.date)
            }
        }
    }

    private func usage(at date: Date) -> some View {
        let table = UsageTable(snapshot: store.snapshot, date: date)
        return PanelWorkspace(
            appName: "ato?", sections: store.isEnabled ? [store.ringOrder] : [],
            title: \.name, selected: $service, accent: Self.accent, onClose: onClose
        ) {
            wordmark
        } toolbar: {
            if store.isEnabled {
                Button { Task { await store.refresh() } } label: {
                    if store.isRefreshing {
                        ProgressView().controlSize(.mini)
                    } else {
                        Image(systemName: "arrow.clockwise")
                    }
                }
                .disabled(store.isRefreshing)
                .accessibilityLabel("Refresh usage").help("Refresh usage")
            }
            Button { panel.showsSettings = true } label: {
                Image(systemName: "gearshape")
                    .overlay(alignment: .topTrailing) {
                        if updateController.summary != nil {
                            Circle().fill(.tint).frame(width: 6, height: 6).offset(x: 3, y: -2)
                        }
                    }
            }
            .accessibilityLabel("Settings").help("Settings (⌘,)")
            .accessibilityValue(updateController.summary ?? "")
            .keyboardShortcut(",", modifiers: .command)
        } basics: {
            if store.sharingError {
                SettingsNote("Restart ato? to reconnect the widget.", isWarning: true)
            }
            if !store.isEnabled {
                VStack(spacing: 16) {
                    RingStrip(snapshot: store.snapshot, date: date).accessibilityHidden(true)
                    FirstRunTitle(title: "See what’s left")
                    Button("Set Up") { navigation.setupStep = 0 }
                        .buttonStyle(SettingsActionButton(primary: true))
                }
                .frame(maxWidth: .infinity)
                .containerRelativeFrame(.vertical) { height, _ in height * 0.85 }
            } else {
                table.headings()
                    .padding(.leading, 13).padding(.trailing, 31).padding(.top, 5)
            }
        } rowContent: { service in
            let usage = store.snapshot.usage(for: service)
            table.summary(usage, at: date)
                .help(UsageDisplayText.status(usage, at: date) ?? "Show usage details")
                .frame(minHeight: store.sharingError ? 61 : 73)
        } actions: { _ in
            EmptyView()
        } detail: { service in
            ServiceDetails(usage: store.snapshot.usage(for: service), date: date, columns: table.columns[service] ?? [])
        }
    }

    private var settings: some View {
        let stage = panel.editingMessage
        let title = stage.map { "\(notifications.alerts.threshold(for: $0))% message" }
        let sections: [[Details]] = [[.order, .notifications, .mobile], [.shortcuts, .tools], [.general, .about]]
        // The first group hosts the editor. Keep Notifications mounted when the list changes.
        return SettingsWorkspace(
            appName: title ?? "ato?", sections: stage == nil ? sections : [[]],
            selected: Binding(get: { navigation.page }, set: { selection in
                if panel.editingMessage != nil { closeMessage() }
                else { navigation.page = selection }
            }), accent: Self.accent,
            onBack: stage == nil ? showUsage : closeMessage, onClose: onClose
        ) {
            if let title { Text(title).font(SettingsStyle.title) }
            else { wordmark }
        } basics: {
            if let stage {
                UsageAlertMessageEditor(stage: stage, controller: notifications, close: closeMessage)
                    .id(stage)
            }
        } value: { page in
            switch page {
            case .order:
                TimelineView(.periodic(from: .now, by: 30)) { clock in
                    RingStrip(snapshot: store.snapshot, date: clock.date).frame(minHeight: 50)
                }
            case .shortcuts: UsageShortcutView(shortcut: panel.shortcut, compact: true)
            case .general: EmptyView()
            case .notifications: Text(notificationSummary)
            case .mobile: Text(mobile.summary)
            case .tools:
                let summary = agentTools.summary
                Text(summary.text).foregroundStyle(summary.offersSetup ? Self.accent : Color.secondary)
            case .about: AboutVersion(updates: updateController)
            }
        } actions: { page in
            if page == .tools {
                IntegrationRefresh(checking: agentTools.isWorking && agentTools.workingClient == nil,
                                   busy: agentTools.isWorking) {
                    Task { await agentTools.refresh() }
                }
            } else if page == .mobile {
                Button(action: mobile.refresh) { Image(systemName: "arrow.clockwise") }
                    .disabled(mobile.checking).accessibilityLabel("Check Tailscale")
                    .help("Check Tailscale")
            }
        } detail: { page in
            switch page {
            case .order: UsageDisplaySettings(store: store)
            case .mobile: MobileSettings(mobile: mobile, canShare: store.isEnabled)
            case .notifications:
                UsageNotificationSettings(controller: notifications, monitoringEnabled: store.isEnabled,
                                          needsConnection: agentTools.summary.offersSetup,
                                          editingMessage: $panel.editingMessage)
            case .shortcuts: UsageShortcutView(shortcut: panel.shortcut)
            case .general:
                GeneralSettings(appName: "ato?", helpURL: Self.helpURL, menuVisible: $panel.showsMenuBarIcon,
                                hiddenHint: "Reopen ato? and click the gear.", isBusy: agentTools.isWorking)
            case .tools: AgentToolsView(controller: agentTools)
            case .about:
                AppVersion(appName: "ato?", updates: updateController,
                           releasesURL: URL(string: "https://github.com/hayashiii-ghub/ato/releases")!,
                           isBusy: agentTools.isWorking)
            }
        }
        .transformEnvironment(\.configureSettingsWindow) { configure in
            guard let install = configure else { return }
            configure = { configuration in
                install(SettingsWindowConfiguration(showsDetail: configuration.showsDetail,
                    setDetailOnLeft: configuration.setDetailOnLeft, handleKey: { event in
                        // Panel shortcuts run before the text view and its input method.
                        if panel.editingMessage != nil {
                            guard event.keyCode == kVK_Escape, !event.isARepeat,
                                  (event.window?.firstResponder as? NSTextView)?.hasMarkedText() != true
                            else { return false }
                            closeMessage()
                            return true
                        }
                        return configuration.handleKey(event)
                    }))
            }
        }
        .onAppear { service = nil }
        .onChange(of: navigation.page) { if navigation.page != .notifications { closeMessage() } }
        .onDisappear { closeMessage() }
        .task { await refreshSettings() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await refreshSettings() }
        }
    }

    private func closeMessage() {
        if panel.editingMessage != nil { panel.editingMessage = nil }
    }

    private func showUsage() {
        navigation.page = nil
        panel.showsSettings = false
    }

    private var notificationSummary: String {
        if notifications.isRequestingAuthorization { return "Waiting…" }
        if notifications.errorMessage != nil { return "Needs attention" }
        if notifications.isEnabled && notifications.authorizationStatus == .denied { return "Mac blocked" }
        let alerts = notifications.alerts
        guard notifications.isEnabled || (alerts.aiEnabled && !agentTools.summary.offersSetup) else { return "Off" }
        return "\(alerts.first)% and \(alerts.second)%"
    }

    private func refreshSettings() async {
        await notifications.refreshAuthorization()
        await agentTools.refresh()
    }
}

private struct UsageShortcutView: View {
    @ObservedObject var shortcut: AppShortcut
    var compact = false

    var body: some View {
        if compact {
            Text(shortcut.binding.displayString).accessibilityLabel(shortcut.binding.accessibilityString)
            if shortcut.error != nil { ShortcutWarning() }
        } else {
            PreferenceGroup {
                PreferenceRow("Show or hide usage") {
                    ShortcutRecorder(binding: shortcut.binding, isRecording: shortcut.isEditing, actionName: "Show or hide usage",
                                     onBegin: shortcut.beginEditing, onCancel: shortcut.cancelEditing, onRecord: shortcut.apply)
                }
                if shortcut.binding != .standard {
                    ShortcutResetButton(shortcut: "⌥A", spokenShortcut: "Option A") { shortcut.apply(.standard) }
                }
                if let error = shortcut.error { SettingsNote(error, isWarning: true) }
            }
        }
    }
}
