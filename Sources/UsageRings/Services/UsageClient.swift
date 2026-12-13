import Foundation
import UsageCore

enum UsageClient {
    static func fetch(_ service: UsageService) async -> ServiceUsage {
        switch service {
        case .codex: return await CodexAppServerClient.fetch()
        case .claude: return ClaudeStatuslineFile.read()?.usage ?? ServiceUsage(service: service, state: .signInRequired)
        case .gemini: return await QuotaCommand.antigravity.fetch()
        case .grokBot: return await QuotaCommand.grok.fetch()
        }
    }
}

enum QuotaCommand: Sendable {
    case grok, antigravity

    var service: UsageService { self == .grok ? .grokBot : .gemini }
    var arguments: [String] {
        self == .grok ? ["--no-auto-update", "usage", "--json"] : ["usage", "--json"]
    }

    func fetch() async -> ServiceUsage {
        let name = self == .grok ? "grok" : "agy"
        let home = FileManager.default.homeDirectoryForCurrentUser
        let paths = ["/opt/homebrew/bin", "/usr/local/bin", home.appendingPathComponent(".local/bin").path]
        guard let executable = paths.map({ URL(fileURLWithPath: $0).appendingPathComponent(name) })
            .first(where: { FileManager.default.isExecutableFile(atPath: $0.path) }) else {
            return ServiceUsage(service: service, state: .setupRequired)
        }
        do {
            let process = UsageCLIProcess(executable: executable, arguments: arguments,
                                          timeout: self == .grok ? 30 : 60, mode: .quota(self))
            guard case .usage(let usage) = try await process.run() else { throw UsageCLIError.invalidResponse }
            return usage
        } catch {
            return ServiceUsage(service: service, state: (error as? UsageCLIError)?.state ?? .unavailable)
        }
    }

    func parse(_ data: Data, succeeded: Bool) throws -> ServiceUsage {
        let status = (try? JSONSerialization.jsonObject(with: data) as? [String: Any])?["status"] as? String
        if let status, ["unauthenticated", "not_logged_in", "auth_required", "signed_out"].contains(status.lowercased()) {
            throw UsageCLIError.signInRequired
        }
        guard succeeded else { throw UsageCLIError.requestFailed }
        switch self {
        case .grok: return try UsageResponseParser.grokBuild(data)
        case .antigravity: return try AntigravityQuotaResponse.usage(data)
        }
    }
}
