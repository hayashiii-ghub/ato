import SwiftUI

struct AboutVersion: View {
    @ObservedObject var updates: AppUpdateController

    var body: some View {
        if let summary = updates.status.summary {
            HStack(spacing: 5) {
                Circle().frame(width: 6, height: 6).accessibilityHidden(true)
                Text(summary)
            }
            .foregroundStyle(.tint)
        } else {
            Text(SettingsStyle.version)
        }
    }
}

struct AppUpdateView: View {
    @ObservedObject var updates: AppUpdateController
    let isBusy: Bool

    var body: some View {
        GlassEffectContainer(spacing: 2) { controls }
    }

    private var controls: some View {
        HStack(spacing: 7) {
            switch updates.status {
            case .idle:
                if updates.isConfigured {
                    Button("Check for Updates…", action: updates.checkForUpdates)
                        .disabled(!updates.canCheckForUpdates || isBusy)
                }
            case let .message(text, isError):
                if updates.isConfigured && !isError {
                    Label("Up to date", systemImage: "checkmark").foregroundStyle(.green)
                } else {
                    Text(text).fixedSize(horizontal: false, vertical: true)
                        .foregroundStyle(isError ? Color.orange : Color.secondary)
                }
            case .checking:
                ProgressView().controlSize(.small)
                Text("Checking…")
                cancel
            case .askingPermission:
                VStack(alignment: .trailing, spacing: 5) {
                    Text("Check automatically?")
                    HStack(spacing: 7) {
                        Button("No") { updates.allowAutomaticChecks(false) }
                        Button("Yes") { updates.allowAutomaticChecks(true) }
                            .buttonStyle(SettingsActionButton(primary: true))
                    }
                }
            case let .available(version, _, informationOnly):
                later
                ViewThatFits(in: .horizontal) {
                    if !informationOnly {
                        Button("Install \(version)", action: updates.install)
                    }
                    Button(informationOnly ? "Learn More" : "Install", action: updates.install)
                }
                .buttonStyle(SettingsActionButton(primary: true))
                .disabled(isBusy)
            case .downloading(let fraction):
                progress("Downloading", fraction)
                cancel
            case .preparing(let fraction):
                progress("Preparing", fraction)
            case .readyToInstall:
                later
                Button("Relaunch", action: updates.install)
                    .buttonStyle(SettingsActionButton(primary: true))
                    .disabled(isBusy)
            case .installing:
                ProgressView().controlSize(.small)
                Text("Installing…")
            }
        }
        .font(SettingsStyle.note)
        .buttonStyle(SettingsActionButton())
        .multilineTextAlignment(.trailing)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var later: some View {
        Button("Later", action: updates.later).fixedSize()
    }

    private var cancel: some View {
        Button(action: updates.cancel) { Image(systemName: "xmark") }
            .buttonStyle(ClipIconButton(size: 26, iconSize: 12))
            .accessibilityLabel("Cancel").help("Cancel")
    }

    private func progress(_ title: String, _ fraction: Double?) -> some View {
        VStack(spacing: 3) {
            HStack(spacing: 5) {
                Text(title)
                Spacer(minLength: 0)
                if let fraction {
                    Text(fraction, format: .percent.precision(.fractionLength(0))).monospacedDigit()
                }
            }
            ProgressView(value: fraction).progressViewStyle(.linear).controlSize(.small)
                .accessibilityLabel(title)
        }
        .frame(maxWidth: 134)
    }
}
