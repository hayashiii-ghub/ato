import AppKit
import Testing
@testable import UsageRings

@MainActor
struct MenuBarUsageTests {
    @Test func listAndDetailsStayCenteredUnderTheSameIcon() {
        let screen = NSRect(x: -1440, y: 0, width: 1440, height: 868)
        let icon = NSRect(x: -620, y: 868, width: 38, height: 32)
        let list = MenuBarUsageController.frame(anchor: icon, visible: screen, height: 381.5)
        let details = MenuBarUsageController.frame(anchor: icon, visible: screen, height: 155)

        #expect(list.midX == icon.midX)
        #expect(list.width == 372)
        #expect(list.height == 382)
        #expect(list.maxY == icon.minY - 4)
        #expect(details.midX == list.midX)
        #expect(details.maxY == list.maxY)
        #expect(details.height == 155)
    }

    @Test func limitsLongContentToTheUsableScreenWithAnAutoHiddenMenuBar() {
        let screen = NSRect(x: 1440, y: -320, width: 800, height: 600)
        for x in [screen.minX, screen.maxX - 38] {
            let icon = NSRect(x: x, y: 256, width: 38, height: 24)
            let popup = MenuBarUsageController.frame(anchor: icon, visible: screen, height: 900)
            #expect(popup.minX >= screen.minX + 8)
            #expect(popup.maxX <= screen.maxX - 8)
            #expect(popup.minY == screen.minY + 8)
            #expect(popup.maxY == icon.minY - 4)
        }
    }
}
