import Foundation
import Testing
@testable import UsageRings

@MainActor
struct UsagePanelStateTests {
    @Test func menuBarVisibilityIsOptInAndSurvivesRelaunch() throws {
        let name = "UsagePanelStateTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let panel = UsagePanelState(defaults: defaults)
        #expect(!panel.showsMenuBarIcon)
        panel.showsSettings = true
        panel.showsMenuBarIcon = true
        #expect(panel.showsSettings)

        let reopened = UsagePanelState(defaults: defaults)
        #expect(reopened.showsMenuBarIcon)
        #expect(!reopened.showsSettings)
        reopened.showsMenuBarIcon = false
        #expect(!UsagePanelState(defaults: defaults).showsMenuBarIcon)
    }

    @Test func menuBarVisibilityDoesNotEnableMonitoringOrChangeRingOrder() throws {
        let name = "UsagePanelStateTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }

        let store = UsageStore(defaults: defaults, onPublish: {})
        store.moveRing(from: 0, to: 2)
        let panel = UsagePanelState(defaults: defaults)
        panel.showsMenuBarIcon = true

        let reopened = UsageStore(defaults: defaults, onPublish: {})
        #expect(reopened.needsConsent)
        #expect(!reopened.isEnabled)
        #expect(reopened.ringOrder == store.ringOrder)
    }
}
