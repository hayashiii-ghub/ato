import AppKit
import Testing
@testable import UsageRings

@MainActor
struct MenuBarUsageTests {
    @Test func listAndDetailsStayCenteredUnderTheSameIcon() {
        let screen = NSRect(x: -1440, y: 0, width: 1440, height: 868)
        let icon = NSRect(x: -620, y: 868, width: 38, height: 32)
        let anchor = PanelLayout.Anchor.menu(icon.midX, bottom: icon.minY)
        let list = PanelLayout.placement(at: anchor, showsDetail: false, in: screen)
        let details = PanelLayout.placement(at: anchor, showsDetail: true, in: screen)

        #expect(list.frame.midX == icon.midX)
        #expect(list.frame.size == CGSize(width: 342, height: 400))
        #expect(list.frame.maxY == icon.minY - 4)
        #expect(details.frame.minX + details.listOffset == list.frame.minX)
        #expect(details.frame.maxY == list.frame.maxY)
        #expect(details.frame.size == CGSize(width: 698, height: 400))
    }

    @Test func limitsLongContentToTheUsableScreenWithAnAutoHiddenMenuBar() {
        let screen = NSRect(x: 1440, y: -320, width: 800, height: 600)
        for x in [screen.minX, screen.maxX - 38] {
            let icon = NSRect(x: x, y: 256, width: 38, height: 24)
            let anchor = PanelLayout.Anchor.menu(icon.midX, bottom: icon.minY)
            let popup = PanelLayout.placement(at: anchor, showsDetail: true, in: screen)
            #expect(popup.frame.minX >= screen.minX + 8)
            #expect(popup.frame.maxX <= screen.maxX - 8)
            #expect(popup.detailOnLeft == (x > screen.midX))
            #expect(popup.frame.maxY == icon.minY - 4)
            let short = CGRect(x: screen.minX, y: 0, width: screen.width, height: screen.maxY)
            let clipped = anchor.frame(for: PanelLayout.listSize, in: short)
            #expect(short.contains(clipped) && clipped.maxY == icon.minY - 4)
        }
    }
}
