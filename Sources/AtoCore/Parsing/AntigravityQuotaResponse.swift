import Foundation

public enum AntigravityQuotaResponse {
    public static func usage(_ data: Data, now: Date = Date()) throws -> ServiceUsage {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        let report = try decoder.decode(Report.self, from: data)
        guard report.status == "SUCCESS", report.command.name == "usage" else {
            throw UsageReadError.invalidResponse
        }
        var windows: [UsageWindow] = []
        var seen = Set<String>()
        for group in report.command.data.groups {
            for bucket in group.buckets {
                guard bucket.disabled != true, !bucket.id.isEmpty, let remaining = bucket.remainingFraction,
                      (0...1).contains(remaining), seen.insert(bucket.id).inserted else { continue }
                let period: UsagePeriod? = bucket.window == "5h" ? .fiveHours : bucket.window == "weekly" ? .week : nil
                let reset = bucket.resetTime.flatMap(UsageResponseParser.parseDate)
                if bucket.resetTime != nil, (reset ?? .distantPast) <= now { continue }
                // Full, untouched buckets can report a rolling reset relative to each request.
                let duration: TimeInterval? = period.map { $0 == .fiveHours ? 18_000 : 604_800 }
                let movingReset = remaining == 1 && bucket.description == nil
                    && reset.map { date in duration.map { abs(date.timeIntervalSince(now) - $0) <= 60 } ?? false } == true
                let title = "\(family(for: bucket.id, group: group.name)) · \(period?.title ?? bucket.name ?? "Quota")"
                windows.append(UsageWindow(id: bucket.id, title: title, usedPercent: (1 - remaining) * 100,
                                           resetsAt: movingReset ? nil : reset, period: period))
            }
        }
        let usage = ServiceUsage(service: .gemini, state: .ready, windows: windows, updatedAt: now)
        guard usage.headline != nil else { throw UsageReadError.invalidResponse }
        return usage
    }

    private static func family(for id: String, group: String?) -> String {
        if id.hasPrefix("gemini-argon-") { return group ?? "Gemini Argon" }
        if id.hasPrefix("gemini-carbon-") { return group ?? "Gemini Carbon" }
        if id.hasPrefix("gemini-") { return "Gemini" }
        if id.hasPrefix("3p-") { return "Claude & GPT (shared)" }
        return group ?? id
    }

    private struct Report: Decodable {
        let status: String
        let command: Command
        struct Command: Decodable {
            let name: String
            let data: Summary
        }
        struct Summary: Decodable { let groups: [Group] }
        struct Group: Decodable {
            let name: String?
            let buckets: [Bucket]
        }
        struct Bucket: Decodable {
            let id: String
            let window: String?
            let name: String?
            let description: String?
            let disabled: Bool?
            let remainingFraction: Double?
            let resetTime: String?
        }
    }
}
