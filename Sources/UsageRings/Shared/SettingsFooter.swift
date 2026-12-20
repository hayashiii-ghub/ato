// Mirrored by hand in cc:, ato? and nee. Keep the three Shared directories identical.
import SwiftUI

struct SettingsActionButton: ButtonStyle {
    var primary = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(SettingsStyle.note.weight(.semibold))
            .fixedSize()
            .padding(.horizontal, 11).frame(minHeight: 30)
            .background {
                if primary {
                    RoundedRectangle(cornerRadius: 9).fill(.tint)
                } else {
                    RoundedRectangle(cornerRadius: 9).fill(Color.primary.opacity(0.08))
                }
            }
            .foregroundStyle(primary ? SettingsStyle.adaptive(light: 0xFFFFFF, dark: 0x101419) : Color.primary)
            .opacity(!enabled ? 0.45 : configuration.isPressed ? 0.65 : 1)
    }
}

struct SetupIntro: View {
    let title: String
    let detail: String

    var body: some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title).font(.system(size: 15, weight: .semibold))
            Text(detail).font(SettingsStyle.body).foregroundStyle(.secondary).lineSpacing(2)
        }
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, 12)
    }
}

struct SetupFooter: View {
    let dismiss: () -> Void
    var actionTitle: String?
    var action: (() -> Void)?
    var isBusy = false

    var body: some View {
        HStack(spacing: 8) {
            Spacer(minLength: 0)
            if let actionTitle, let action {
                Button("Not Now", action: dismiss).buttonStyle(SettingsActionButton())
                Button(actionTitle, action: action).buttonStyle(SettingsActionButton(primary: true))
            } else {
                Button("Done", action: dismiss).buttonStyle(SettingsActionButton(primary: true))
            }
        }
        .disabled(isBusy)
        .padding(.horizontal, 6)
    }
}
