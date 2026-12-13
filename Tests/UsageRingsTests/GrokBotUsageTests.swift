import Foundation
import Testing
import UsageCore
@testable import UsageRings

struct GrokBotUsageTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func readsWeeklyRemainingAndFractionalReset() throws {
        let data = Data(#"{"status":"ok","usedPercent":12.5,"period":"weekly","resetsAt":"2027-02-01T04:03:33.761Z","partialFailure":null}"#.utf8)
        let usage = try UsageResponseParser.grokBuild(data, now: now)
        #expect(usage.headline?.remainingPercent == 87.5)
        #expect(usage.headline?.period == .week)
        #expect(usage.headline?.resetsAt == UsageResponseParser.parseDate("2027-02-01T04:03:33.761Z"))
        #expect(usage.updatedAt == now)
    }

    @Test func rejectsPartialExpiredAndInvalidReports() {
        for report in [
            #"{"status":"ok","usedPercent":12,"partialFailure":"error"}"#,
            #"{"status":"ok","usedPercent":12}"#,
            #"{"status":"ok","usedPercent":true,"partialFailure":null}"#,
            #"{"status":"ok","usedPercent":101,"partialFailure":null}"#,
            #"{"status":"ok","usedPercent":-1,"partialFailure":null}"#,
            #"{"status":"ok","usedPercent":10,"partialFailure":null,"resetsAt":"2026-01-01T01:23:00Z"}"#,
            #"{"status":"error","usedPercent":0,"partialFailure":null}"#,
            #"{"config":{"creditUsagePercent":12}}"#
        ] {
            #expect(throws: (any Error).self) { try UsageResponseParser.grokBuild(Data(report.utf8), now: now) }
        }
    }

    @Test func grokSnapshotRoundTripsThroughWidgetBridge() throws {
        let usage = ServiceUsage(service: .grokBot, state: .ready,
                                 windows: [UsageWindow(id: "subscription", title: "Week", usedPercent: 13, resetsAt: nil)], updatedAt: now)
        let snapshot = UsageSnapshot(services: [usage])
        let data = try JSONEncoder().encode(snapshot)
        #expect(try JSONDecoder().decode(UsageSnapshot.self, from: data) == snapshot)
    }
}
