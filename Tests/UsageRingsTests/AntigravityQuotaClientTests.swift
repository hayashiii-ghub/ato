import Foundation
import Testing
import UsageCore
@testable import UsageRings

struct AntigravityQuotaClientTests {
    private let now = Date(timeIntervalSince1970: 1_800_000_000)

    @Test func onlyStandardGeminiBucketsDriveRingAndAlerts() throws {
        let data = Data(#"""
        {"status":"SUCCESS","command":{"name":"usage","data":{"groups":[
          {"name":"Gemini Models","buckets":[
            {"id":"gemini-5h","window":"5h","remaining_fraction":1,"reset_time":"2027-01-15T13:00:00Z"},
            {"id":"gemini-weekly","window":"weekly","remaining_fraction":0.75,"reset_time":"2027-01-20T00:00:00Z"},
            {"id":"gemini-disabled","disabled":true,"remaining_fraction":0},
            {"id":"gemini-weekly","window":"weekly","remaining_fraction":0},
            {"id":"gemini-argon-weekly","window":"weekly","remaining_fraction":0.1}]},
          {"name":"Claude and GPT models","buckets":[{"id":"3p-weekly","window":"weekly","remaining_fraction":0}]}
        ]}}}
        """#.utf8)
        var usage = try AntigravityQuotaResponse.usage(data, now: now)
        #expect(usage.windows.map(\.id) == ["gemini-5h", "gemini-weekly", "gemini-argon-weekly", "3p-weekly"])
        #expect(usage.windows.first?.resetsAt == nil)
        #expect(usage.remainingPercent(at: now) == 75)
        usage.preferredPeriod = .week
        #expect(usage.remainingPercent(at: now) == 75)
        let report = UsageStatusReport(snapshot: UsageSnapshot(services: [usage]), provider: .gemini, now: now)
        #expect(report.services[0].windows.map(\.isMain) == [true, true, false, false])
        #expect(report.alerts.isEmpty)
    }

    @Test func rejectsInvalidOrUnrelatedReadings() {
        for bucket in [
            #"{"id":"gemini-5h","remaining_fraction":1.1}"#,
            #"{"id":"gemini-weekly","remaining_fraction":0.5,"reset_time":"bad"}"#,
            #"{"id":"gemini-weekly","remaining_fraction":0.5,"reset_time":"2026-01-01T00:00:00Z"}"#,
            #"{"id":"gemini-weekly","disabled":true,"remaining_fraction":0}"#,
            #"{"id":"3p-weekly","remaining_fraction":0.25}"#
        ] {
            let report = #"{"status":"SUCCESS","command":{"name":"usage","data":{"groups":[{"buckets":[\#(bucket)]}]}}}"#
            #expect(throws: (any Error).self) { try AntigravityQuotaResponse.usage(Data(report.utf8), now: now) }
        }
    }
}
