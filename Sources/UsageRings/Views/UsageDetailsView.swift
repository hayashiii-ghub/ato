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
        case monitoring = "Usage monitoring"
        case order = "Ring order"
        case notifications = "Notifications"
        case tools = "AI Tools"
        case about = "About ato?"
    }

    @State private var service: UsageService?
    static let accent = SettingsStyle.adaptive(light: 0x168648, dark: 0x54D982)
    static let helpURL = URL(string: "https://github.com/hayashiii-ghub/ato#readme")!
    private static let mark = SettingsWordmark(
        punctuationWidth: 9.5, scale: 1.25,
        light: Color(red: 0.09, green: 0.61, blue: 0.31),
        dark: Color(red: 0.33, green: 0.85, blue: 0.51)
    )

    @ViewBuilder private var wordmark: some View {
        if let mark = Self.mark { mark }
        else { Text("ato?").font(SettingsStyle.title) }
    }

    var body: some View {
        if panel.showsSettings {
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
            appName: "ato?", helpURL: Self.helpURL, pages: store.isEnabled ? store.ringOrder : [],
            title: \.name, selected: $service, accent: Self.accent, isBusy: agentTools.isWorking, onClose: onClose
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
                PreferenceGroup {
                    PreferenceRow("Usage monitoring is off", detail: "Enable it to see remaining usage.") {
                        Button("Set Up") {
                            navigation.page = .monitoring
                            panel.showsSettings = true
                        }
                        .buttonStyle(SettingsActionButton(primary: true))
                    }
                }
            } else {
                UsageHeadings(inlinePeriods: table.inlinePeriods)
                    .padding(.leading, 13).padding(.trailing, 31).padding(.top, 5)
            }
        } rowContent: { service in
            UsageSummary(usage: store.snapshot.usage(for: service), date: date,
                         columns: table.columns[service] ?? [], inlinePeriods: table.inlinePeriods)
                .frame(minHeight: 64)
        } actions: { _ in
            EmptyView()
        } detail: { service in
            ServiceDetails(usage: store.snapshot.usage(for: service), date: date)
        }
    }

    private var settings: some View {
        SettingsWorkspace(
            appName: "ato?", helpURL: Self.helpURL, pages: Details.allCases,
            selected: $navigation.page, accent: Self.accent,
            isBusy: agentTools.isWorking,
            onBack: showUsage, onClose: onClose
        ) {
            wordmark
        } basics: {
            PreferenceGroup {
                PreferenceSwitch(menuBar: $panel.showsMenuBarIcon, hiddenHint: "Reopen ato? and click the gear.")
                LoginPreference()
            }
        } value: { page in
            switch page {
            case .monitoring:
                if store.isEnabled { Text("On") } else { Text("Set Up").foregroundStyle(.tint) }
            case .order: Text("Widget preview")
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
                .accessibilityLabel("Check AI Tools").help("Check AI Tools")
            }
        } detail: { page in
            switch page {
            case .monitoring:
                UsageConsentView(store: store, dismiss: { navigation.page = nil }, done: showUsage)
            case .order: UsageDisplaySettings(store: store)
            case .notifications:
                UsageNotificationSettings(controller: notifications, monitoringEnabled: store.isEnabled)
            case .tools: AgentToolsView(controller: agentTools)
            case .about:
                AppAbout(updates: updateController, helpURL: Self.helpURL,
                         releasesURL: URL(string: "https://github.com/hayashiii-ghub/ato/releases")!,
                         isBusy: agentTools.isWorking) { wordmark }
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

struct UsageConsentView: View {
    @ObservedObject var store: UsageStore
    let dismiss: () -> Void
    let done: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SetupIntro(title: store.isEnabled ? "Monitoring is on" : "See your remaining usage",
                       detail: "Every 10 minutes, ato? runs the Codex, Grok Build and Antigravity CLIs and reads Claude Code’s local status line. Each CLI manages its own sign-in.")
            VStack(alignment: .leading, spacing: 10) {
                Text("Usage and reset times are shared with the widget and can be read by other apps on this Mac. Nothing is sent to the developer.")
                Text("Quit to stop monitoring. Disconnect status-line helpers separately.")
            }
            .font(SettingsStyle.body)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 12)
            Spacer(minLength: 0)
            HStack {
                Link("Privacy", destination: URL(string: "https://github.com/hayashiii-ghub/ato#security-and-data-faq")!)
                    .buttonStyle(.link)
                if store.isEnabled {
                    Spacer()
                    Button("Turn Off") { store.setEnabled(false) }.buttonStyle(SettingsActionButton())
                    Button("Done", action: done).buttonStyle(SettingsActionButton(primary: true))
                } else {
                    SetupFooter(dismiss: dismiss, actionTitle: "Enable", action: store.enableAfterConsent)
                }
            }
            .padding(.leading, 12)
        }
    }
}
