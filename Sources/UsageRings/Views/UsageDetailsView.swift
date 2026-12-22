import AppKit
import UsageCore
import SwiftUI

struct UsageDetailsView: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var panel: UsagePanelState
    @ObservedObject var updateController: AppUpdateController
    @ObservedObject var notifications: UsageNotificationController
    @ObservedObject var agentTools: AgentToolsController
    @ObservedObject var navigation: SettingsNavigation<Details>
    let onClose: () -> Void
    enum Details: String, CaseIterable {
        case order = "Ring order"
        case monitoring = "Monitoring"
        case notifications = "Notifications"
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
            mark.padding(.leading, 1.5).accessibilityLabel("ato?")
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
                        if updateController.status.summary != nil {
                            Circle().fill(.tint).frame(width: 6, height: 6).offset(x: 3, y: -2)
                        }
                    }
            }
            .accessibilityLabel("Settings").help("Settings (⌘,)")
            .accessibilityValue(updateController.status.summary ?? "")
            .keyboardShortcut(",", modifiers: .command)
        } basics: {
            if store.sharingError {
                SettingsNote("Restart ato? to reconnect the widget.", isWarning: true)
            }
            if !store.isEnabled {
                VStack(spacing: 16) {
                    RingStrip(snapshot: store.snapshot, date: date).accessibilityHidden(true)
                    FirstRunTitle(title: "Monitoring is off")
                    Button("Set Up") {
                        navigation.page = .monitoring
                        panel.showsSettings = true
                    }
                    .buttonStyle(SettingsActionButton(primary: true))
                }
                .frame(maxWidth: .infinity)
                .containerRelativeFrame(.vertical) { height, _ in height * 0.85 }
            } else {
                UsageHeadings(inlinePeriods: table.inlinePeriods)
                    .padding(.leading, 13).padding(.trailing, 31).padding(.top, 5)
            }
        } rowContent: { service in
            UsageSummary(usage: store.snapshot.usage(for: service), date: date,
                         columns: table.columns[service] ?? [], inlinePeriods: table.inlinePeriods)
                .frame(minHeight: store.sharingError ? 61 : 73)
        } actions: { _ in
            EmptyView()
        } detail: { service in
            ServiceDetails(usage: store.snapshot.usage(for: service), date: date, columns: table.columns[service] ?? [])
        }
    }

    private var settings: some View {
        SettingsWorkspace(
            appName: "ato?", sections: [[.order, .monitoring, .notifications], [.shortcuts, .tools], [.general, .about]],
            selected: $navigation.page, accent: Self.accent,
            onBack: showUsage, onClose: onClose
        ) {
            wordmark
        } basics: {
            EmptyView()
        } value: { page in
            switch page {
            case .monitoring:
                Text(store.isEnabled ? "On" : "Off")
            case .order:
                TimelineView(.periodic(from: .now, by: 30)) { clock in
                    RingStrip(snapshot: store.snapshot, date: clock.date).frame(minHeight: 50)
                }
            case .shortcuts: UsageShortcutView(shortcut: panel.shortcut, compact: true)
            case .general: EmptyView()
            case .notifications: Text(notificationSummary)
            case .tools:
                let summary = agentTools.summary
                Text(summary.text).foregroundStyle(summary.offersSetup ? Self.accent : Color.secondary)
            case .about: AboutVersion(updates: updateController)
            }
        } actions: { page in
            if page == .tools {
                Button { Task { await agentTools.refresh() } } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .disabled(agentTools.isWorking)
                .accessibilityLabel("Check integrations").help("Check integrations")
            }
        } detail: { page in
            switch page {
            case .monitoring:
                UsageConsentView(store: store)
            case .order: UsageDisplaySettings(store: store)
            case .notifications:
                UsageNotificationSettings(controller: notifications, monitoringEnabled: store.isEnabled, service: store.ringOrder.first?.name ?? "Codex")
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
        .onAppear { service = nil }
        .task { await refreshSettings() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await refreshSettings() }
        }
    }

    private func showUsage() {
        navigation.page = nil
        panel.showsSettings = false
    }

    private var notificationSummary: String {
        if notifications.isRequestingAuthorization { return "Waiting…" }
        if notifications.authorizationStatus == .denied || notifications.errorMessage != nil { return "Needs review" }
        return notifications.isEnabled ? "20% and 10%" : "Off"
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
            if shortcut.error != nil { Image(systemName: "exclamationmark.circle").foregroundStyle(.orange) }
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
