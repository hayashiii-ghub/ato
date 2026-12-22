import SwiftUI
import Carbon.HIToolbox

struct FirstRunPanel<Mark: View, Content: View>: View {
    let step: Int
    let accent: Color
    let skip: () -> Void
    var back: (() -> Void)?
    var actionTitle = "Continue"
    var canSkip = true
    var enabled = true
    var busy = false
    let next: () -> Void
    @ViewBuilder var wordmark: () -> Mark
    @ViewBuilder var content: () -> Content
    @Environment(\.configureSettingsWindow) private var configure

    var body: some View {
        VStack(spacing: 6) {
            HStack {
                wordmark()
                Spacer()
                HStack(spacing: 6) {
                    ForEach(0..<3) { index in
                        Circle().fill(index <= step ? accent : Color.secondary.opacity(0.25))
                            .frame(width: 7, height: 7)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Step \(step + 1) of 3")
            }
            .padding(.horizontal, 7).frame(height: 36)
            .background { WindowMoveBackground() }
            PanelScrollView {
                VStack(spacing: 12, content: content)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 4)
            }
            .id(step)
            HStack(spacing: 9) {
                if let back {
                    Button(action: back) { Image(systemName: "chevron.left") }
                        .buttonStyle(PanelToolbarButton()).accessibilityLabel("Back")
                }
                Spacer()
                if busy { ProgressView().controlSize(.small) }
                if canSkip {
                    Button("Not Now", action: skip).buttonStyle(.plain).foregroundStyle(.secondary)
                }
                Button(actionTitle, action: next)
                    .buttonStyle(SettingsActionButton(primary: true))
                    .disabled(!enabled)
            }
            .disabled(busy)
        }
        .font(SettingsStyle.action)
        .padding(.horizontal, 17).padding(.top, 10).padding(.bottom, 16)
        .tint(accent)
        .modifier(ClipPanel())
        .onChange(of: busy, initial: true) {
            configure?(SettingsWindowConfiguration(showsDetail: false, setDetailOnLeft: { _ in }) { event in
                guard event.keyCode == kVK_Escape, !event.isARepeat else { return false }
                if !busy { skip() }
                return true
            })
        }
    }
}

struct FirstRunTitle: View {
    let title: String
    var detail: String? = nil

    var body: some View {
        VStack(spacing: 5) {
            Text(title).font(.system(size: 19, weight: .semibold)).accessibilityAddTraits(.isHeader)
            if let detail { Text(detail).font(SettingsStyle.body).foregroundStyle(.secondary) }
        }
        .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
    }
}

struct SettingsOption: View {
    let title: String
    var subtitle: String?
    var symbol: String?
    var recommended = false
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 9) {
                if let symbol {
                    Image(systemName: symbol).frame(width: 22)
                        .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                        .accessibilityHidden(true)
                }
                VStack(alignment: .leading, spacing: 3) {
                    HStack {
                        Text(title).lineLimit(1).truncationMode(.middle)
                        if recommended { Text("Recommended").font(SettingsStyle.caption).foregroundStyle(.tint) }
                    }
                    if let subtitle {
                        Text(subtitle).font(SettingsStyle.note).foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                Image(systemName: selected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(selected ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, 13).frame(minHeight: subtitle == nil ? 40 : 52)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsRowStyle())
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
