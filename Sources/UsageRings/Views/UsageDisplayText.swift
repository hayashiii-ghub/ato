import Foundation
import UsageCore

enum UsageDisplayText {
    static func summary(_ usage: ServiceUsage) -> String {
        switch usage.pending {
        case .refreshing: return "Checking…"
        case .waitingForHelper: return "Waiting for helper"
        case .waitingForResponse: return "Waiting for reply"
        case nil: break
        }
        switch usage.state {
        case .setupRequired: return "Set up CLI"
        case .signInRequired: return "Sign in"
        case .disabled: return "Off"
        default: return "Unavailable"
        }
    }

    static func status(_ usage: ServiceUsage, at date: Date) -> String? {
        if usage.isFiveHourArcBlocked(at: date) { return "Weekly usage limit reached." }
        if usage.ringValues(at: date).hasReading { return nil }

        switch usage.pending {
        case .refreshing: return "Checking usage…"
        case .waitingForHelper:
            return "Check the status-line helper, then open Claude Code in a terminal and refresh."
        case .waitingForResponse:
            return "Refresh after the next Claude Code reply in your terminal."
        case nil: break
        }
        switch usage.state {
        case .disabled: return "Enable AI usage to connect."
        case .setupRequired:
            switch usage.service {
            case .gemini: return "Install or update Antigravity CLI (agy 1.5.22 or later), then refresh."
            case .grokBot: return "Install or update Grok Build CLI (2.x or later), then refresh."
            case .claude: return "Set up the Claude Code status-line helper, then refresh."
            case .codex: return "Install or update the Codex CLI, then refresh."
            }
        case .signInRequired:
            switch usage.service {
            case .codex: return "Sign in to the Codex CLI with ChatGPT, then refresh."
            case .claude: return "Sign in to Claude Code in a terminal, then refresh."
            case .grokBot: return "Run grok login for your Grok Build subscription, then refresh."
            case .gemini: return "Sign in with Google using agy, then refresh."
            }
        case .unavailable:
            return "Could not update. Try refreshing in a moment."
        case .ready:
            if usage.hasFreshReading(at: date), usage.windows.contains(where: { $0.resetsAt.map { $0 <= date } ?? false }) {
                switch usage.service {
                case .claude: return "A usage window has reset. Use Claude Code in a terminal, then refresh."
                default: return "A usage window has reset. Refresh to receive a new reading."
                }
            }
            switch usage.service {
            case .claude: return "Use Claude Code in a terminal, then refresh to update your usage."
            default: return "Waiting for a fresh reading."
            }
        }
    }

    static func countdown(until reset: Date, from date: Date) -> String? {
        let seconds = reset.timeIntervalSince(date)
        guard seconds.isFinite, seconds > 0 else { return nil }
        if seconds < 60 { return "<1m" }
        guard let totalMinutes = Int(exactly: floor(seconds / 60)) else { return nil }
        let units = [
            (totalMinutes / 1440, "d"),
            (totalMinutes % 1440 / 60, "h"),
            (totalMinutes % 60, "m")
        ]
        return units.filter { $0.0 > 0 }.prefix(2).map { "\($0.0)\($0.1)" }.joined(separator: " ")
    }
}
