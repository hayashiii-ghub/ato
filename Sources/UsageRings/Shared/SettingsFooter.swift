// Mirrored by hand in cc:, ato? and nee. Keep the three Shared directories identical.
import SwiftUI

struct SettingsActionButton: PrimitiveButtonStyle {
    var primary = false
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
        .controlSize(.large)
        .font(SettingsStyle.note.weight(.semibold))
        .fixedSize()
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
        .padding(.horizontal, 12)
    }
}
