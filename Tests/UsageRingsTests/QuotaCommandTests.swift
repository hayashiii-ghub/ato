import Foundation
import Testing
import UsageCore
@testable import UsageRings

struct QuotaCommandTests {
    private func run(_ command: QuotaCommand, script: String, timeout: TimeInterval = 3) async throws -> ServiceUsage {
        let process = UsageCLIProcess(executable: URL(fileURLWithPath: "/bin/sh"),
                                      arguments: ["-c", "set -eu\n" + script, "fixture"] + command.arguments,
                                      timeout: timeout, mode: .quota(command))
        guard case .usage(let usage) = try await process.run() else { throw UsageCLIError.invalidResponse }
        return usage
    }

    @Test func closedInputNoBrowserOrUpdateAndMultilineJSON() async throws {
        let checks = """
        if read -r ignored; then exit 1; fi
        test "$BROWSER" = /usr/bin/false
        test "$(command -v open)" -ef "$PWD/open"
        test -z "${XAI_API_KEY-}"
        """
        let grok = try await run(.grok, script: checks + "\n" + #"""
        test "$*" = '--no-auto-update usage --json'
        printf '%s\n' '{"status":"ok","period":"weekly",' '"usedPercent":0,"partialFailure":null}'
        """#)
        #expect(grok.headline?.remainingPercent == 100)
        let gemini = try await run(.antigravity, script: checks + "\n" + #"""
        test "$*" = 'usage --json'
        test "$AGY_CLI_DISABLE_AUTO_UPDATE" = true
        printf '%s' '{"status":"SUCCESS","command":{"name":"usage","data":{"groups":[{"buckets":[{"id":"gemini-5h","window":"5h","remaining_fraction":0}]}]}}}'
        """#)
        #expect(gemini.headline?.remainingPercent == 0)
    }

    @Test func onlyReportedAuthenticationFailuresAskForSignIn() throws {
        for command in [QuotaCommand.grok, .antigravity] {
            #expect(throws: UsageCLIError.signInRequired) {
                try command.parse(Data(#"{"status":"unauthenticated"}"#.utf8), succeeded: false)
            }
            #expect(throws: UsageCLIError.requestFailed) {
                try command.parse(Data(#"{"status":"offline"}"#.utf8), succeeded: false)
            }
        }
    }

    @Test func rejectsNonzeroOversizeAndTimeout() async {
        await #expect(throws: UsageCLIError.requestFailed) {
            try await run(.grok, script: #"echo '{"status":"ok","usedPercent":25,"partialFailure":null}'; exit 1"#)
        }
        await #expect(throws: UsageCLIError.invalidResponse) {
            try await run(.antigravity, script: "head -c 300000 /dev/zero")
        }
        await #expect(throws: UsageCLIError.timedOut) {
            try await run(.grok, script: "sleep 20", timeout: 0.2)
        }
    }
}
