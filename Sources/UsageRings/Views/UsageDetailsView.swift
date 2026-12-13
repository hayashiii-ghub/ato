import AppKit
import UsageCore
import SwiftUI

struct UsageDetailsView: View {
    @ObservedObject var store: UsageStore
    @ObservedObject var panel: UsagePanelState
    @ObservedObject var updateController: AppUpdateController
    @ObservedObject var notifications: UsageNotificationController
    @ObservedObject var agentTools: AgentToolsController
    let onClose: () -> Void
    private enum Details { case order, tools, updates }
    @State private var expanded: Details?
    static let helpURL = URL(string: "https://github.com/hayashiii-ghub/ato#readme")!
    private static let wordmark = SettingsWordmark(
        punctuationWidth: 9.5,
        light: Color(red: 0.09, green: 0.61, blue: 0.31),
        dark: Color(red: 0.33, green: 0.85, blue: 0.51)
    )

    var body: some View {
        PanelChrome(
            title: panel.showsSettings ? "Settings" : "ato?",
            titleIcon: panel.showsSettings ? nil : Self.wordmark,
            onBack: panel.showsSettings ? { panel.showsSettings = false } : nil,
            onClose: onClose
        ) {
            if !panel.showsSettings {
                GlassIconButton("Refresh usage", systemImage: "arrow.clockwise", glyphSize: 15) {
                    Task { await store.refresh() }
                }
                .disabled(!store.isEnabled || store.isRefreshing || store.isAuthorizingAntigravity)
            }
        } content: {
            VStack(spacing: 13) {
                if panel.showsSettings { settings } else { usage }
            }
            .font(.system(size: 14))
            .padding([.horizontal, .bottom], 4)
            .padding(.top, 6)
        } footer: {
            SettingsFooter(updates: updateController)
        }
        .onChange(of: panel.showsSettings) { _, showingSettings in
            if !showingSettings { expanded = nil }
        }
    }

    @ViewBuilder private var usage: some View {
        if store.sharingError {
            SettingsSection {
                SettingsNote("Restart ato? to reconnect the widget.", isWarning: true)
            }
        }
        if store.needsConsent {
            UsageConsentView(store: store)
        } else {
            TimelineView(.periodic(from: .now, by: 30)) { timeline in
                SettingsSection {
                    RingRows(store: store, date: timeline.date)
                }
            }
        }
        SettingsSection {
            Button {
                panel.showsSettings = true
            } label: {
                HStack(spacing: 10) {
                    Image(systemName: "gearshape").accessibilityHidden(true)
                    Text("Settings")
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(SettingsStyle.statusSymbol)
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                }
                .padding(.horizontal, 12)
                .frame(minHeight: 46)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
    }

    @ViewBuilder private var settings: some View {
        UsageDisplaySettings(store: store, showsMenuBarIcon: $panel.showsMenuBarIcon,
                             isExpanded: $expanded.disclosure(.order))
        UsageNotificationSettings(controller: notifications, monitoringEnabled: store.isEnabled)
        AgentToolsView(controller: agentTools, isExpanded: $expanded.disclosure(.tools))
        SystemSettingsSection(updates: updateController, showsUpdates: $expanded.disclosure(.updates),
                              isBusy: agentTools.isWorking)
        SettingsActions(appName: "ato?", helpURL: Self.helpURL, isBusy: agentTools.isWorking)
    }
}

struct UsageConsentView: View {
    @ObservedObject var store: UsageStore

    var body: some View {
        SettingsSection("Enable usage monitoring?") {
            VStack(alignment: .leading, spacing: 10) {
                Text("Codex uses its CLI. Claude uses its local status line. Grok Build and Antigravity use their existing sign-ins to request usage from xAI and Google. Antigravity may need separate Keychain permission.")
                Text("Usage and reset times are shared with the widget and can be read by other apps on this Mac. Nothing is sent to the ato? developer. Quit stops monitoring; status-line helpers are disconnected separately.")
                HStack {
                    Link("Privacy", destination: URL(string: "https://github.com/hayashiii-ghub/ato#security-and-data-faq")!)
                    Spacer()
                    Button("Enable") { store.enableAfterConsent() }
                        .buttonStyle(.borderedProminent)
                }
            }
            .font(SettingsStyle.body)
            .fixedSize(horizontal: false, vertical: true)
            .settingsCell()
        }
    }
}
