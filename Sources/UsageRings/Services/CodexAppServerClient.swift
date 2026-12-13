import Foundation
import UsageCore

enum CodexAppServerClient {
    // Direct execution of fixed install locations; never run a shell or resolve a user-supplied PATH.
    static func executable(home: URL = FileManager.default.homeDirectoryForCurrentUser,
                           isExecutable: (String) -> Bool = FileManager.default.isExecutableFile(atPath:)) -> URL? {
        ["/opt/homebrew/bin/codex", "/usr/local/bin/codex", home.appendingPathComponent(".local/bin/codex").path]
            .first(where: isExecutable).map { URL(fileURLWithPath: $0) }
    }

    static func fetch() async -> ServiceUsage {
        guard let executable = executable() else {
            return ServiceUsage(service: .codex, state: .setupRequired)
        }
        do {
            return try await read(executable: executable)
        } catch let error as UsageCLIError {
            return ServiceUsage(service: .codex, state: error.state)
        } catch {
            return ServiceUsage(service: .codex, state: .unavailable)
        }
    }

    static func read(executable: URL, arguments: [String] = launchArguments,
                     versionArguments: [String] = ["--version"],
                     timeout: TimeInterval = 20) async throws -> ServiceUsage {
        // The older CLI may ignore explicitGatewayOauth and authorize automatically after initialize.
        // Check a known-compatible stable version without starting the server or loading account state.
        let probe = UsageCLIProcess(executable: executable, arguments: versionArguments,
                                    timeout: min(timeout, 3), mode: .codexVersion)
        _ = try await probe.run()
        try Task.checkCancellation()
        let connection = UsageCLIProcess(executable: executable, arguments: arguments, timeout: timeout, mode: .codex)
        guard case .usage(let usage) = try await connection.run() else { throw UsageCLIError.invalidResponse }
        return usage
    }

    // Overrides only affect this short-lived process. The CLI owns its saved authentication.
    static let launchArguments = [
        "app-server", "--listen", "stdio://",
        "--disable", "plugins", "--disable", "apps",
        "--disable", "local_thread_store_compression", "--disable", "background_paginated_rollout_migration",
        "-c", "analytics.enabled=false", "-c", "feedback.enabled=false"
    ]

    static func supportedVersion(_ data: Data) -> Bool {
        guard let text = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines),
              text.hasPrefix("codex-cli ") else { return false }
        let components = text.dropFirst("codex-cli ".count).split(separator: ".", omittingEmptySubsequences: false)
        guard components.count == 3,
              components.allSatisfy({ !$0.isEmpty && $0.utf8.allSatisfy({ $0 >= 48 && $0 <= 57 }) }),
              let major = Int(components[0]), let minor = Int(components[1]), let patch = Int(components[2]) else { return false }
        return major > 0 || minor > 160 || (minor == 160 && patch >= 1)
    }
}
