import SwiftUI

struct PreferenceGroup<Content: View>: View {
    let title: String?
    let content: Content

    init(_ title: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if let title {
                Text(title).font(SettingsStyle.action)
                    .foregroundStyle(.secondary).padding(.leading, 13)
                    .accessibilityAddTraits(.isHeader)
            }
            VStack(spacing: 0) {
                Group(subviews: content) { rows in
                    ForEach(rows) { row in
                        row
                        if row.id != rows.last?.id { Divider().padding(.horizontal, 13) }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.primary.opacity(0.055), in: RoundedRectangle(cornerRadius: 13, style: .continuous))
        }
    }
}

struct PreferenceRow<Control: View>: View {
    let title: String
    let detail: String?
    let control: Control
    let isWarning: Bool

    init(_ title: String, detail: String? = nil, isWarning: Bool = false, @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.control = control()
        self.isWarning = isWarning
    }

    var body: some View {
        HStack(spacing: 11) {
            VStack(alignment: .leading, spacing: 4) {
                Text(title)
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
        .padding(.vertical, detail == nil ? 7 : 10).padding(.horizontal, 13)
        .frame(minHeight: 40).fixedSize(horizontal: false, vertical: true)
    }
}

struct PreferenceSwitch: View {
    let title: String
    let detail: String?
    @Binding var isOn: Bool

    init(_ title: String, detail: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.detail = detail
        _isOn = isOn
    }

    var body: some View {
        PreferenceRow(title, detail: detail) {
            Toggle(title, isOn: $isOn).labelsHidden().toggleStyle(.switch).controlSize(.small)
        }
    }
}
