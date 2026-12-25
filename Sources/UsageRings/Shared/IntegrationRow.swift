import AppKit
import SwiftUI

enum IntegrationState: Equatable {
    case checking, working, connect, connected, update, unavailable, legacy
    case review(String, URL?)
}

struct IntegrationRefresh: View {
    let checking: Bool
    let busy: Bool
    let refresh: () -> Void

    var body: some View {
        Button(action: refresh) {
            if checking { ProgressView().controlSize(.mini) }
            else { Image(systemName: "arrow.clockwise") }
        }
        .disabled(busy)
        .accessibilityLabel("Check integrations").help("Check integrations")
    }
}

struct IntegrationRow<Mark: View>: View {
    let name: String
    let state: IntegrationState
    var hint: String?
    let connect: () -> Void
    let disconnect: (() -> Void)?
    let removalMessage: String
    @ViewBuilder let mark: () -> Mark
    @State private var confirmingRemoval = false

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 8) {
                mark().frame(width: 24, height: 24).accessibilityHidden(true)
                Text(name).lineLimit(1).minimumScaleFactor(0.9)
                Spacer(minLength: 0)
                control
                if disconnect != nil && state != .connected && state != .working && state != .checking {
                    Menu { removal } label: {
                        Image(systemName: "ellipsis").frame(width: 24, height: 28).contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton).menuIndicator(.hidden)
                    .frame(width: 24).tint(.secondary)
                    .accessibilityLabel("More for \(name)")
                }
            }
            .frame(minHeight: 34)
            if case .review(let message, _) = state {
                note(message, warning: true)
            } else if let hint {
                note(hint, warning: false)
            }
        }
        .padding(.horizontal, PanelLayout.horizontalInset).padding(.vertical, 6)
        .accessibilityElement(children: .contain)
        .confirmationDialog("Disconnect \(name)?", isPresented: $confirmingRemoval, titleVisibility: .visible) {
            Button("Disconnect", role: .destructive) { disconnect?() }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text(removalMessage)
        }
    }

    private func note(_ text: String, warning: Bool) -> some View {
        Text(text).font(SettingsStyle.note)
            .foregroundStyle(warning ? Color.orange : .secondary)
            .fixedSize(horizontal: false, vertical: true).padding(.leading, 32)
    }

    @ViewBuilder private var control: some View {
        switch state {
        case .checking, .working:
            ProgressView().controlSize(.small)
                .accessibilityLabel(state == .working ? "Working" : "Checking")
        case .connect, .update:
            let title = state == .update ? "Update" : "Connect"
            Button(title, action: connect)
                .buttonStyle(SettingsActionButton())
                .accessibilityLabel("\(title) \(name)")
        case .connected:
            HStack(spacing: 5) {
                Circle().fill(.green).frame(width: 7, height: 7).accessibilityHidden(true)
                if disconnect != nil {
                    Menu("Connected") { removal }
                        .menuStyle(.borderlessButton).menuIndicator(.visible)
                        .fixedSize().tint(.secondary)
                        .accessibilityLabel("\(name), Connected")
                } else {
                    Text("Connected").foregroundStyle(.secondary)
                }
            }
            .font(SettingsStyle.note)
        case .review(_, let url):
            if let url {
                Button("Review…") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                    .buttonStyle(SettingsLinkStyle())
                    .help("Show in Finder: \(url.path)")
                    .accessibilityLabel("Review \(name) in Finder")
            } else {
                Text("Needs attention").font(SettingsStyle.note).foregroundStyle(.orange)
            }
        case .unavailable:
            Text("Unavailable").font(SettingsStyle.note).foregroundStyle(.secondary)
        case .legacy:
            Text("Legacy").font(SettingsStyle.note).foregroundStyle(.secondary)
        }
    }

    private var removal: some View {
        Button("Disconnect…", role: .destructive) { confirmingRemoval = true }
    }
}
