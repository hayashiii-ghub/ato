import Foundation

public struct UsageAlertSettings: Codable, Equatable, Sendable {
    // Keep the original cache IDs so changing percentages cannot repeat a delivered stage.
    public enum Stage: Int, Sendable {
        case first = 20, second = 10
    }

    public static let domain = "work.hayashigoto.UsageRings"
    private static let key = "agentAlertSettings.v1"
    public static let messageLimit = 60
    private static let disallowedCharacters = CharacterSet.controlCharacters.union(.newlines)
        .subtracting(CharacterSet(charactersIn: "\n"))

    private enum CodingKeys: String, CodingKey {
        case aiEnabled = "enabled"
        case first, second, firstMessage, secondMessage
    }

    public var aiEnabled = true
    public var first = Int(UsageLevel.lowThreshold)
    public var second = Int(UsageLevel.criticalThreshold)
    public var firstMessage = ""
    public var secondMessage = ""

    public init() {}

    public static func validMessage(_ text: String) -> Bool {
        text.utf16.count <= messageLimit && text.rangeOfCharacter(from: disallowedCharacters) == nil
    }

    public subscript(message stage: Stage) -> String {
        get { stage == .first ? firstMessage : secondMessage }
        set {
            if stage == .first { firstMessage = newValue }
            else { secondMessage = newValue }
        }
    }

    public var isValid: Bool {
        second >= 1 && second < first && first <= 100 &&
            Self.validMessage(firstMessage) && Self.validMessage(secondMessage)
    }

    public static func load(domain: String = Self.domain) -> Self {
        decode(UserDefaults.standard.persistentDomain(forName: domain)?[key])
    }

    public static func load(from defaults: UserDefaults) -> Self {
        decode(defaults.object(forKey: key))
    }

    private static func decode(_ stored: Any?) -> Self {
        guard let stored else { return Self() }
        guard let data = stored as? Data, let value = try? JSONDecoder().decode(Self.self, from: data),
              value.isValid else {
            var disabled = Self()
            disabled.aiEnabled = false
            return disabled
        }
        return value
    }

    public func save(to defaults: UserDefaults) -> Bool {
        guard isValid, let data = try? JSONEncoder().encode(self) else { return false }
        defaults.set(data, forKey: Self.key)
        return true
    }

    func stage(for remaining: Double) -> Stage? {
        switch UsageLevel(remaining: remaining, lowThreshold: Double(first), criticalThreshold: Double(second)) {
        case .low: return .first
        case .critical: return .second
        default: return nil
        }
    }

    public func threshold(for stage: Stage) -> Int {
        stage == .first ? first : second
    }

    func notice(provider: String, window: String, remaining: Double, reset: String, stage: Stage) -> String {
        let percent = String(format: "%.12g", remaining)
        let reading = "ato? / \(provider) / \(window) · \(percent)% remaining, \(reset)."
        let message = self[message: stage].trimmingCharacters(in: .whitespacesAndNewlines)
        return message.isEmpty ? reading : "\(reading) \(message)"
    }
}
