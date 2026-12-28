import Testing
@testable import AtoApp

struct LockedUpdateTests {
    @Test func requiresConsentIdleAndAnExplicitLock() {
        let locked = ["CGSSessionScreenIsLocked": true]
        #expect(!LockedUpdate.canRelaunch(optedIn: false, idle: true, session: locked))
        #expect(!LockedUpdate.canRelaunch(optedIn: true, idle: false, session: locked))
        #expect(!LockedUpdate.canRelaunch(optedIn: true, idle: true, session: nil))
        #expect(!LockedUpdate.canRelaunch(optedIn: true, idle: true, session: [:]))
        #expect(!LockedUpdate.canRelaunch(optedIn: true, idle: true, session: ["CGSSessionScreenIsLocked": false]))
        #expect(LockedUpdate.canRelaunch(optedIn: true, idle: true, session: locked))
    }

    @Test func onlyResumesThePreparedBuildOnce() {
        var update = LockedUpdate()
        #expect(update.begin(safe: true) == false)
        update.staged("203")
        #expect(update.begin(safe: false) == false)
        #expect(update.begin(safe: true) == true)
        #expect(update.begin(safe: true) == false)
        #expect(update.confirm(version: "204", installing: true, safe: true) == false)
        #expect(update.begin(safe: true) == true)
        #expect(update.confirm(version: "203", installing: false, safe: true) == false)
        #expect(update.begin(safe: true) == true)
        #expect(update.confirm(version: "203", installing: true, safe: false) == false)
        #expect(update.begin(safe: true) == true)
        #expect(update.confirm(version: "203", installing: true, safe: true) == true)
        #expect(update.begin(safe: true) == false)
        #expect(update.allowQuit(safe: true) == true)
    }

    @Test func unlockingDuringHandoffCancelsOnlyTheAutomaticQuit() {
        var update = LockedUpdate()
        update.staged("1.0.1")
        #expect(update.begin(safe: true) == true)
        #expect(update.confirm(version: "1.0.1", installing: true, safe: true) == true)
        #expect(update.allowQuit(safe: false) == false)
        #expect(update.quitCancelled)
        #expect(update.allowQuit(safe: false) == true)
    }
}
