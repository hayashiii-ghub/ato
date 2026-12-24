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
    private static let codexApprovalHint = "If not yet approved, open /hooks in Codex CLI and trust ato?. Check in a new session."

    var body: some View {
        SetupIntro(title: "Usage reports", detail: controller.guidance)
        PreferenceGroup {
            ForEach(controller.visibleClients) { client in
                clientRow(client)
            }
        }
        .disabled(controller.isWorking)
        if let message = controller.errorMessage ?? controller.message {
            SettingsNote(message, isWarning: controller.errorMessage != nil)
        }
    }

    private func clientRow(_ client: AgentToolClient) -> some View {
        let report = controller.reports[client]
        let hint = report?.isInstalled == true && report?.requiresTrustReview == true
            ? "If Codex asks, trust ato? under /hooks." : nil
        return IntegrationRow(name: client.displayName, state: controller.state(for: client), hint: hint,
                              connect: { Task { await controller.setUp(client) } },
                              disconnect: report?.canRemove == true ? { Task { await controller.remove(client) } } : nil,
                              removalMessage: report?.removesCommand == true
                                  ? "Usage alerts stop for this tool. The ato command is also removed."
                                  : "Usage alerts stop for this tool. Monitoring won’t change.") {
            mark(client)
        }
        .help(details(report))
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
    func state(for client: AgentToolClient) -> IntegrationState {
        if workingClient == client { return .working }
        guard let report = reports[client] else { return .checking }
        if let blocker = [report.cli, report.skill, report.hook].first(where: { $0.state == .conflict }) {
            return .review(blocker.message, blocker.path.isEmpty ? nil : URL(fileURLWithPath: blocker.path))
        }
        if client == .cursor { return .legacy }
        if report.isInstalled { return .connected }
        return report.needsUpdate ? .update : .connect
    }

    private var setupReports: [AgentToolsReport] {
        AgentToolClient.setupClients.compactMap { reports[$0] }
    }

    var guidance: String {
        if setupReports.contains(where: { !$0.hasConflict && $0.cli.state == .outdated }) {
            return "Updating will switch the shared command from another copy of ato? to this one."
        }
        return "Connect tools to share reports. Manage tracking in Monitoring."
    }

    var summary: (text: String, offersSetup: Bool) {
        if workingClient != nil { return ("Working…", false) }
        let clients = setupReports
        if isWorking || clients.isEmpty { return ("Checking…", false) }
        if errorMessage != nil || clients.contains(where: \.hasConflict) { return ("Needs attention", false) }
        if clients.contains(where: \.needsUpdate) { return ("Update available", false) }
        let count = clients.filter(\.isInstalled).count
        return count == 0 ? ("Connect", true) : ("\(count) connected", false)
    }
}
