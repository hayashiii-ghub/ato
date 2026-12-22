import AppKit
import SwiftUI

struct UsageNotificationSettings: View {
    @ObservedObject var controller: UsageNotificationController
    let monitoringEnabled: Bool
    let service: String

    var body: some View {
        PreferenceGroup {
            PreferenceSwitch("Alert at 20% and 10% left", isOn: Binding(
                get: { controller.isEnabled },
                set: { enabled in Task { await controller.setEnabled(enabled) } }
            ))
            .disabled(controller.isRequestingAuthorization)
            .frame(minHeight: 46)
            if controller.isEnabled {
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
            if controller.authorizationStatus == .denied {
                PreferenceRow("Notifications are off for ato?") {
                    Button("Open Settings…") {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .buttonStyle(SettingsLinkStyle())
                }
            }
            if controller.isEnabled && !monitoringEnabled {
                SettingsNote("Enable usage monitoring to receive alerts.")
            }
            if let error = controller.errorMessage {
                SettingsNote(error, isWarning: true)
            }
        }
        VStack(alignment: .leading, spacing: 9) {
            Text("Preview").foregroundStyle(.secondary).padding(.leading, 13)
                .accessibilityAddTraits(.isHeader)
            preview
        }
    }

    static func previewText(service: String) -> UsageAlertText {
        UsageAlertText(service: service, threshold: 10, period: "Week", remaining: 6, countdown: "5d 13h")
    }

    private var preview: some View {
        let text = Self.previewText(service: service)
        return HStack(spacing: 10) {
            Image(nsImage: SettingsStyle.appIcon)
                .resizable().interpolation(.high).scaledToFit()
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text(text.title).font(SettingsStyle.body.weight(.semibold))
                    Spacer(minLength: 0)
                    Text("now").font(SettingsStyle.note).foregroundStyle(.secondary).fixedSize()
                }
                Text(text.body).font(SettingsStyle.body)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
        .padding(.vertical, 11).padding(.leading, 11).padding(.trailing, 14)
        .glassEffect(.regular, in: .rect(cornerRadius: 21))
    }
}
