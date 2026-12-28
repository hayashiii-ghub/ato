// Mirrored by hand in cc:, ato? and nee. Keep the three Shared directories identical.
import SwiftUI

struct SettingsActionButton: PrimitiveButtonStyle {
    var primary = false
    var size: ControlSize = .large
    @Environment(\.appearsActive) private var active
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        Group {
            if primary {
                Button(role: configuration.role, action: configuration.trigger) {
                    // macOS removes the accent when a panel is inactive or a button is disabled.
                    if active && enabled {
                        configuration.label.foregroundStyle(SettingsStyle.adaptive(light: 0xFFFFFF, dark: 0x101419))
                    } else {
                        configuration.label
                    }
                }
                .buttonStyle(.glassProminent)
            } else {
                Button(configuration).buttonStyle(.glass).tint(nil)
            }
        }
        .buttonBorderShape(.capsule)
        .controlSize(size)
        .font(SettingsStyle.note.weight(.semibold))
        .fixedSize()
    }
}

struct SettingsEditorActions<Leading: View>: View {
    let canSave: Bool
    let cancel: () -> Void
    let save: () -> Void
    @ViewBuilder let leading: () -> Leading

    var body: some View {
        VStack(spacing: 12) {
            Divider()
            GlassEffectContainer(spacing: 2) {
                HStack(spacing: 8) {
                    leading()
                    Spacer(minLength: 0)
                    Button("Cancel", action: cancel)
                    Button("Save", action: save)
                        .buttonStyle(SettingsActionButton(primary: true, size: .regular))
                        .keyboardShortcut("s", modifiers: .command)
                        .disabled(!canSave)
                }
                .buttonStyle(SettingsActionButton(size: .regular))
            }
        }
        .padding(.bottom, 10)
    }
}

struct SetupIntro: View {
    let title: String
    let detail: String
    var isWarning = false

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 15, weight: .semibold))
            Text(detail).font(SettingsStyle.body)
                .foregroundStyle(isWarning ? Color.orange : .secondary).lineSpacing(2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, PanelLayout.horizontalInset)
    }
}
