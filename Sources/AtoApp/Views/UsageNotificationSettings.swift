import AppKit
import SwiftUI
import AtoCore

struct UsageNotificationSettings: View {
    @ObservedObject var controller: UsageNotificationController
    let monitoringEnabled: Bool
    let needsConnection: Bool
    @Binding var editingMessage: UsageAlertSettings.Stage?
    @State private var edits: UsageAlertSettings?
    @State private var saveFailed = false

    private var draft: UsageAlertSettings {
        get {
            // Switches take effect immediately, independently of pending level changes.
            var value = edits ?? controller.alerts
            value.aiEnabled = controller.alerts.aiEnabled
            return value
        }
        nonmutating set {
            edits = newValue == controller.alerts ? nil : newValue
            saveFailed = false
        }
    }

    var body: some View {
        let binding = Binding(get: { draft }, set: { draft = $0 })
        UsageAlertLevels(draft: binding)
            .disabled(editingMessage != nil)
        macSettings
        PreferenceGroup {
            PreferenceSwitch("AI alerts", detail: needsConnection ? "Connect AI tools in Integrations." : nil,
                             isOn: Binding(get: { controller.alerts.aiEnabled }, set: controller.setAIEnabled))
            messageRow(.first)
            messageRow(.second)
        }
        if editingMessage == nil && (draft != controller.alerts || draft != defaults) { actions }
        if saveFailed {
            SettingsNote("Couldn’t save alert settings.", isWarning: true)
        }
        if !monitoringEnabled && (controller.isEnabled || (controller.alerts.aiEnabled && !needsConnection)) {
            SettingsNote("Choose Set Up on the main screen to receive alerts.")
        }
    }

    private func messageRow(_ stage: UsageAlertSettings.Stage) -> some View {
        let percent = draft.threshold(for: stage)
        let active = editingMessage == stage
        let locked = editingMessage != nil || edits != nil
        let empty = draft[message: stage].trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        let title = active ? "Editing message" : (empty ? "Add message" : "Edit message")
        return Button { editingMessage = stage } label: {
            HStack(spacing: 9) {
                Text("\(percent)%").monospacedDigit().frame(width: 39, alignment: .leading)
                Text(active ? "Editing" : title).font(SettingsStyle.body)
                    .foregroundStyle(active ? UsageDetailsView.accent : Color.secondary)
                Spacer()
                SettingsEditIndicator(accent: UsageDetailsView.accent)
            }
            .padding(.horizontal, 13).frame(minHeight: 40)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .accessibilityLabel("\(title) for AI, \(percent)% left")
        .accessibilityAddTraits(active ? .isSelected : [])
        .disabled(locked)
        .opacity(locked && !active ? 0.5 : 1)
        .help(locked ? "Save or cancel the changes first." : "Edit the AI message for \(percent)% left.")
    }

    private var macSettings: some View {
        PreferenceGroup {
            if controller.authorizationStatus == .denied && !controller.isEnabled {
                PreferenceRow("Mac notifications", detail: "Blocked by macOS") {
                    openNotificationSettings
                }
            } else {
                PreferenceSwitch("Mac notifications", isOn: Binding(
                    get: { controller.isEnabled },
                    set: { enabled in Task { await controller.setEnabled(enabled) } }
                ))
                .disabled(controller.isRequestingAuthorization)
            }
            // If permission was revoked, keep the user's option to turn off future notifications.
            if controller.isEnabled && controller.authorizationStatus == .denied {
                PreferenceRow("Blocked by macOS") { openNotificationSettings }
            } else if controller.isEnabled {
                PreferenceSwitch("Alert sound", isOn: Binding(
                    get: { controller.soundEnabled },
                    set: { controller.setSoundEnabled($0) }
                ))
            }
            if controller.isRequestingAuthorization {
                PreferenceRow("Allow notifications when macOS asks.") {
                    ProgressView().controlSize(.small)
                }
            }
            if let error = controller.errorMessage {
                SettingsNote(error, isWarning: true)
            }
        }
    }

    private var openNotificationSettings: some View {
        Button("Open Settings…") {
            if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
                NSWorkspace.shared.open(url)
            }
        }
        .buttonStyle(SettingsLinkStyle())
        .help("Allow notifications for ato? in System Settings.")
    }

    private var defaults: UsageAlertSettings {
        var defaults = UsageAlertSettings()
        defaults.aiEnabled = controller.alerts.aiEnabled
        return defaults
    }

    private var actions: some View {
        GlassEffectContainer(spacing: 2) {
            levelActions
        }
        .font(SettingsStyle.note)
        .frame(minHeight: 26)
        .padding(.horizontal, 5)
    }

    private var levelActions: some View {
        HStack(spacing: 8) {
            if draft != defaults {
                Button("Reset") { draft = defaults }
                    .buttonStyle(SettingsLinkStyle())
                    .help("Restore the default levels and clear both messages.")
            }
            Spacer(minLength: 0)
            if draft != controller.alerts {
                Button("Cancel") {
                    edits = nil
                    saveFailed = false
                }
                .buttonStyle(SettingsActionButton(size: .regular))
                Button("Save") {
                    saveFailed = !controller.saveAlerts(draft)
                    if !saveFailed { edits = nil }
                }
                .buttonStyle(SettingsActionButton(primary: true, size: .regular))
                .disabled(!draft.isValid)
            }
        }
    }
}
