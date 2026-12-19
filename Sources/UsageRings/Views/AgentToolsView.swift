import AppKit
import SwiftUI
import UsageCore

extension AgentToolClient {
    var service: UsageService? {
        switch self {
        case .codex: .codex
        case .claude: .claude
        case .grok: .grokBot
        case .antigravity: .gemini
        case .cursor: nil
        }
    }
}

@MainActor
struct AgentToolsView: View {
    @ObservedObject var controller: AgentToolsController
    @State private var removingClient: AgentToolClient?
    private static let codexApprovalHint = "If not yet approved, open /hooks in Codex CLI and trust ato?. Check in a new session."

    var body: some View {
        PreferenceGroup {
            ForEach(controller.visibleClients) { client in
                clientRow(client)
            }
        }
        .confirmationDialog("Disconnect \(removingClient?.displayName ?? "assistant")?",
                            isPresented: Binding(
                                get: { removingClient != nil },
                                set: { if !$0 { removingClient = nil } }
                            ), titleVisibility: .visible) {
            if let client = removingClient {
                Button("Disconnect", role: .destructive) {
                    removingClient = nil
                    Task { await controller.remove(client) }
                }
            }
            Button("Cancel", role: .cancel) { removingClient = nil }
        } message: {
            Text("Remove the skill and budget hook installed by ato?. Other assistant settings are preserved. The shared CLI stays while another assistant uses it.")
        }
        Text(controller.errorMessage ?? controller.message ?? controller.guidance)
            .font(SettingsStyle.note)
            .foregroundStyle(controller.errorMessage == nil ? Color.secondary : .orange)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 13)
    }

    private func clientRow(_ client: AgentToolClient) -> some View {
        let report = controller.reports[client]
        let blocker = report.flatMap(blocker)
        return VStack(alignment: .leading, spacing: 5) {
            HStack(spacing: 9) {
                mark(client)
                    .frame(width: 28, height: 28)
                    .accessibilityHidden(true)
                Text(client.displayName)
                Spacer(minLength: 0)
                if controller.workingClient == client || report == nil {
                    ProgressView().controlSize(.small)
                        .accessibilityLabel(controller.workingClient == client ? "Working" : "Checking")
                } else if let report, blocker == nil {
                    if report.isInstalled {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 16)).foregroundStyle(.green)
                            .accessibilityLabel("Connected").help("Connected")
                    } else if AgentToolClient.setupClients.contains(client) {
                        let title = report.needsUpdate ? "Update" : "Set Up"
                        Button { Task { await controller.setUp(client) } } label: {
                            Text(title).frame(minWidth: 48).foregroundStyle(UsageDetailsView.accent)
                        }
                        .disabled(controller.isWorking)
                        .accessibilityLabel("\(title) \(client.displayName)")
                    }
                } else {
                    Image(systemName: "exclamationmark.circle.fill")
                        .foregroundStyle(.orange).accessibilityLabel("Needs review")
                }
                if report?.canRemove == true {
                    Menu {
                        Button("Disconnect…", role: .destructive) { removingClient = client }
                    } label: {
                        Image(systemName: "ellipsis")
                            .font(.system(size: 14, weight: .medium))
                            .frame(width: 28, height: 28)
                            .contentShape(Rectangle())
                    }
                    .menuStyle(.borderlessButton)
                    .menuIndicator(.hidden)
                    .frame(width: 26)
                    .tint(.secondary)
                    .disabled(controller.isWorking)
                    .accessibilityLabel("More for \(client.displayName)")
                } else if controller.reports.values.contains(where: \.canRemove) {
                    Color.clear.frame(width: 26, height: 1)
                }
            }
            if let blocker {
                VStack(alignment: .leading, spacing: 4) {
                    Text(blocker.message).foregroundStyle(.orange)
                        .fixedSize(horizontal: false, vertical: true)
                    if !blocker.path.isEmpty {
                        Text((blocker.path as NSString).abbreviatingWithTildeInPath)
                            .foregroundStyle(.secondary)
                            .lineLimit(1).truncationMode(.middle).help(blocker.path)
                        Button("Show in Finder") {
                            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: blocker.path)])
                        }
                        .buttonStyle(.link).foregroundStyle(UsageDetailsView.accent)
                    }
                }
                .font(SettingsStyle.note).padding(.leading, 37)
            } else if let report, report.isInstalled && report.requiresTrustReview {
                Text("If Codex asks, trust ato? under /hooks.")
                    .font(SettingsStyle.note).foregroundStyle(.secondary).padding(.leading, 37)
            }
        }
        .padding(.horizontal, 13).padding(.vertical, 10)
        .frame(minHeight: 52)
        .help(details(report))
        .accessibilityElement(children: .contain)
    }

    @ViewBuilder private func mark(_ client: AgentToolClient) -> some View {
        if let service = client.service {
            let mark = ServiceMark(service: service)
            switch service {
            case .claude:
                mark.foregroundStyle(SettingsStyle.adaptive(light: 0xC35733, dark: 0xF1916D))
            case .gemini:
                mark.foregroundStyle(LinearGradient(colors: [.blue, .purple], startPoint: .topLeading, endPoint: .bottomTrailing))
            default: mark
            }
        } else {
            Image(systemName: "cursorarrow").font(.system(size: 19))
        }
    }

    private func blocker(_ report: AgentToolsReport) -> AgentToolsComponentReport? {
        [report.cli, report.skill, report.hook].first { $0.state == .conflict }
    }

    private func details(_ report: AgentToolsReport?) -> String {
        guard let report else { return "Checking…" }
        var text = "CLI: \(report.cli.message)\nSkill: \(report.skill.message)\nHook: \(report.hook.message)"
        if report.requiresTrustReview && report.isInstalled {
            text += "\n" + Self.codexApprovalHint
        }
        return text
    }
}

extension AgentToolsController {
    private var setupReports: [AgentToolsReport] {
        AgentToolClient.setupClients.compactMap { reports[$0] }
    }

    var guidance: String {
        if setupReports.contains(where: { !$0.hasConflict && $0.cli.state == .outdated }) {
            return "Updating will switch the shared command from another copy of ato? to this one."
        }
        return "Warn AI tools when your remaining allowance falls below 20% or 10%."
    }

    var summary: (text: String, offersSetup: Bool) {
        if workingClient != nil { return ("Working…", false) }
        let clients = setupReports
        if isWorking || clients.isEmpty { return ("Checking…", false) }
        if clients.contains(where: \.hasConflict) { return ("Needs review", false) }
        if clients.contains(where: \.needsUpdate) { return ("Update available", false) }
        let count = clients.filter(\.isInstalled).count
        return count == 0 ? ("Set Up", true) : ("\(count) connected", false)
    }
}
