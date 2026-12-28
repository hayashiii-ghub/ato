import SwiftUI

struct PreferenceGroup<Content: View>: View {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast
    let title: String?
    let grouped: Bool
    let content: Content

    init(_ title: String? = nil, grouped: Bool = true, @ViewBuilder content: () -> Content) {
        self.title = title
        self.grouped = grouped
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let title {
                Text(title).font(SettingsStyle.heading)
                    .foregroundStyle(.secondary).padding(.leading, PanelLayout.horizontalInset)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(rows) { row in
                        row
                        if row.id != rows.last?.id {
                            Divider()
                                .opacity(contrast == .increased ? 1 : grouped ? 0.62 : 0)
                                .padding(.horizontal, PanelLayout.horizontalInset)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background {
                let shape = RoundedRectangle(cornerRadius: 13, style: .continuous)
                if grouped { shape.fill(.white.opacity(scheme == .light ? 0.32 : 0.05)) }
                if contrast == .increased {
                    shape.strokeBorder(.primary.opacity(0.3), lineWidth: 1)
                }
            }
        }
    }
}

struct PreferenceRow<Control: View>: View {
    let title: String
    let detail: String?
    let control: Control
    let isWarning: Bool
    let compact: Bool

    init(_ title: String, detail: String? = nil, isWarning: Bool = false, compact: Bool = false,
         @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.control = control()
        self.isWarning = isWarning
        self.compact = compact
    }

    var body: some View {
        HStack(spacing: 11) {
            VStack(alignment: .leading, spacing: compact ? 1 : 4) {
                Text(title).font(SettingsStyle.body)
                if let detail {
                    Text(detail)
                        .font(SettingsStyle.note)
                        .foregroundStyle(isWarning ? Color.orange : Color.secondary)
                        .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            control.fixedSize()
        }
        .padding(.vertical, compact ? 3 : (detail == nil ? 7 : 10))
        .padding(.horizontal, PanelLayout.horizontalInset)
        .frame(minHeight: 40).fixedSize(horizontal: false, vertical: true)
    }
}

struct PreferenceSwitch: View {
    let title: String
    let detail: String?
    @Binding var isOn: Bool
    private var hiddenHint: String?

    init(_ title: String, detail: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        _isOn = isOn
    }

    init(menuBar isOn: Binding<Bool>, hiddenHint: String) {
        self.init("Show in menu bar", isOn: isOn)
        self.hiddenHint = hiddenHint
    }

    var body: some View {
        // Keep the next switch in place when the menu bar hint appears.
        let note = isOn ? detail : hiddenHint ?? detail
        PreferenceRow(title, detail: note, compact: hiddenHint != nil) {
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
}
