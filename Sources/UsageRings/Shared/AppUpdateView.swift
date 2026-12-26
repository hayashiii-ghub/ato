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
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GlassEffectContainer(spacing: 2) { controls }
    }

    private var controls: some View {
        HStack(spacing: 7) {
            switch updates.status {
            case let .message(text, isError) where isError || !updates.isConfigured:
                Text(text).fixedSize(horizontal: false, vertical: true)
                    .foregroundStyle(isError ? Color.orange : Color.secondary)
            case .idle, .checking, .message:
                if updates.isConfigured { checkButton }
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

    private var checkButton: some View {
        let idle = updates.status == .idle
        let checking = updates.status == .checking
        let upToDate = !idle && !checking
        let canCheck = idle && updates.canCheckForUpdates && !isBusy
        let title = "Check for Updates…"
        let label = checking ? "Checking…" : idle ? title : "Up to date"
        return Button(action: checking ? updates.cancel : updates.checkForUpdates) {
            ZStack {
                Text(title).hidden().accessibilityHidden(true)
                HStack(spacing: 0) {
                    if checking {
                        ProgressView().controlSize(.mini).padding(.trailing, 5).accessibilityHidden(true)
                    }
                    checkmark(visible: upToDate)
                        .opacity(upToDate ? 1 : 0)
                        .frame(width: upToDate ? 18 : 0, alignment: .leading)
                    Text(label)
                        .contentTransition(.opacity)
                        .animation(reduceMotion ? nil : .easeInOut(duration: 0.14), value: label)
                    if checking {
                        Image(systemName: "xmark").imageScale(.small).padding(.leading, 5)
                    }
                }
                .foregroundStyle(.primary)
            }
        }
        .disabled(!canCheck && !checking)
        .accessibilityLabel(checking ? "Cancel update check" : label)
    }

    private func checkmark(visible: Bool) -> some View {
        Image(systemName: "checkmark")
            .foregroundStyle(.green)
            .keyframeAnimator(initialValue: CGFloat(1), trigger: visible) { mark, scale in
                mark.scaleEffect(scale)
            } keyframes: { _ in
                if visible && !reduceMotion {
                    MoveKeyframe(0.65)
                    CubicKeyframe(1.14, duration: 0.16)
                    CubicKeyframe(1, duration: 0.14)
                } else {
                    MoveKeyframe(1)
                }
            }
    }

    private var later: some View {
        Button("Later", action: updates.later).fixedSize()
    }

    private var cancel: some View {
        Button(action: updates.cancel) { Image(systemName: "xmark") }
            .buttonStyle(PanelToolbarButton(diameter: 26, iconSize: 12))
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
