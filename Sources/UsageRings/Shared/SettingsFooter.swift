// Mirrored by hand in cc:, ato? and nee. Keep the three Shared directories identical.
import SwiftUI

struct SettingsFooter: View {
    @ObservedObject var updates: AppUpdateController

    var body: some View {
        // Keep a measurable zero-height view so the window shrinks when an update ends.
        VStack(spacing: 0) {
            switch updates.status {
            case .idle:
                EmptyView()
            case let .message(text, isError):
                SettingsNote(text, isWarning: isError)
            case .checking:
                bar {
                    ProgressView().controlSize(.small)
                    Text("Checking…")
                    Spacer(minLength: 4)
                    action("Cancel", perform: updates.cancel)
                }
            case .askingPermission:
                bar {
                    Text("Check for updates automatically?")
                    Spacer(minLength: 4)
                    action("No") { updates.allowAutomaticChecks(false) }
                    action("Yes", isPrimary: true) { updates.allowAutomaticChecks(true) }
                }
            case let .available(version, info, informationOnly):
                bar {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("\(version) is available")
                        if let info, !informationOnly {
                            Link("What’s new", destination: info)
                                .font(SettingsStyle.caption)
                        }
                    }
                    Spacer(minLength: 4)
                    action("Later", perform: updates.later)
                    action(informationOnly ? "Learn More" : "Install", isPrimary: true, perform: updates.install)
                }
            case let .downloading(fraction):
                bar {
                    Text("Downloading…")
                    ProgressView(value: fraction)
                    action("Cancel", perform: updates.cancel)
                }
            case let .preparing(fraction):
                bar {
                    Text("Preparing…")
                    ProgressView(value: fraction)
                }
            case .readyToInstall:
                bar {
                    Text("Ready to install")
                    Spacer(minLength: 4)
                    action("Later", perform: updates.later)
                    action("Relaunch", isPrimary: true, perform: updates.install)
                }
            case .installing:
                bar {
                    ProgressView().controlSize(.small)
                    Text("Installing…")
                    Spacer(minLength: 4)
                }
            }
        }
    }

    @ViewBuilder private func bar<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        Divider()
        HStack(spacing: 8, content: content)
            .padding(.leading, 16)
            .padding(.trailing, 10)
            .frame(height: 48)
    }

    private func action(_ title: String, isPrimary: Bool = false, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Text(title)
                .foregroundStyle(isPrimary ? Color.white : Color.primary)
                .glassControlLabel(width: 84, tint: isPrimary ? .accentColor : nil)
        }
        .buttonStyle(.plain)
    }
}
