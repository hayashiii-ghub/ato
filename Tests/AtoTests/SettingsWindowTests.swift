import AppKit
import Carbon.HIToolbox
import SwiftUI
import Testing
import UserNotifications
import AtoCore
@testable import AtoApp

@MainActor
struct SettingsWindowTests {
    @Test func skippingInitialSetupKeepsAccountsDisabledAndDoesNotReopenSetupAutomatically() throws {
        let suite = "ato.setup.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = UsageStore(defaults: defaults, onPublish: {})
        let navigation = SettingsNavigation<UsageDetailsView.Details>(defaults: defaults)
        #expect(navigation.showSetupOnce(needed: store.needsConsent))
        #expect(navigation.setupStep == 0 && navigation.page == nil)
        #expect(!store.isEnabled && store.needsConsent)
        navigation.setupStep = nil
        #expect(!navigation.showSetupOnce(needed: store.needsConsent))
        #expect(defaults.object(forKey: "usageMonitoringConsentVersion") == nil)
    }

    @Test func usageShortcutDefaultsToOptionAAndRestoresTheChosenKey() throws {
        let suite = "ato.shortcut.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let shortcut = AppShortcut(defaults: defaults, onDown: {})
        #expect(shortcut.binding == ShortcutBinding(keyCode: UInt32(kVK_ANSI_A), modifiers: UInt32(optionKey)))
        let other = ShortcutBinding(keyCode: UInt32(kVK_ANSI_L), modifiers: UInt32(controlKey | optionKey))
        defaults.set(try JSONEncoder().encode(other), forKey: "usageShortcut")
        #expect(AppShortcut(defaults: defaults, onDown: {}).binding == other)
        defaults.set(Data("invalid".utf8), forKey: "usageShortcut")
        #expect(AppShortcut(defaults: defaults, onDown: {}).binding == .standard)
    }

    @Test func onlyCurrentZeroReadingsLeaveRedDots() throws {
        let now = Date()
        func reds(_ age: TimeInterval, split: Bool) throws -> (Int, Int) {
            var windows = [UsageWindow(id: "primary", title: "5h", usedPercent: 100, resetsAt: nil, period: .fiveHours)]
            if split { windows.append(UsageWindow(id: "secondary", title: "Week", usedPercent: 100, resetsAt: nil, period: .week)) }
            let usage = ServiceUsage(service: .codex, state: .ready, windows: windows, updatedAt: now.addingTimeInterval(-age))
            let renderer = ImageRenderer(content: UsageRingView(usage: usage, date: now, size: 64, compact: true, isWidget: true))
            let image = try #require(renderer.cgImage)
            let bitmap = NSBitmapImageRep(cgImage: image)
            var top = 0, bottom = 0
            for y in 0..<bitmap.pixelsHigh {
                for x in 0..<bitmap.pixelsWide {
                    guard let c = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB),
                          c.alphaComponent > 0.7, c.redComponent > 0.75, c.greenComponent < 0.5 else { continue }
                    if y < bitmap.pixelsHigh / 2 { top += 1 } else { bottom += 1 }
                }
            }
            return (top, bottom)
        }
        let full = try reds(0, split: false)
        let halves = try reds(0, split: true)
        let stale = try reds(UsageSnapshot.maximumAge, split: true)
        #expect(full.0 + full.1 > 4)
        #expect(halves.0 > 4 && halves.1 > 4)
        #expect(stale.0 + stale.1 == 0)
    }

    @Test func agentMarksMatchTheUsageList() {
        #expect(AgentToolClient.allCases.compactMap(\.service) == [.codex, .claude, .grokBot, .gemini])
        #expect(AgentToolClient.cursor.service == nil)
    }

    @Test func changingCopiesExplainsTheSharedCommandBeforeUpdating() async throws {
        let fixture = try AgentToolsInstallerTests.Fixture()
        let other = fixture.root.appendingPathComponent("other.app")
        try fixture.bundle(other, skill: "bundled skill")
        try AgentToolsInstaller(appURL: other, homeURL: fixture.home).install(client: .codex)
        let tools = AgentToolsController(installer: fixture.installer)
        await tools.refresh()
        #expect(tools.guidance.contains("another copy"))
        await tools.setUp(.codex)
        #expect(tools.reports[.codex]?.isInstalled == true)
        #expect(!tools.guidance.contains("another copy"))
    }

    @Test func keyboardNavigationAndEdgePlacement() async throws {
        guard let folder = ProcessInfo.processInfo.environment["SETTINGS_TEST_RENDER"] else { return }
        _ = NSApplication.shared
        let suite = "settings.test.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let updates = AppUpdateController()
        let title = "ato?"
        let panel = UsagePanelState(defaults: defaults)
        let navigation = SettingsNavigation<UsageDetailsView.Details>(defaults: defaults)
        panel.showsSettings = true
        let store = UsageStore(defaults: defaults, fetch: { ServiceUsage(service: $0, state: .unavailable) }, onPublish: {})
        defer { store.setEnabled(false) }
        let notifications = UsageNotificationController(defaults: defaults, client: Client())
        let fixture = try AgentToolsInstallerTests.Fixture()
        let tools = AgentToolsController(installer: fixture.installer)
        let mobile = MobileAccess(store: store, defaults: defaults, client: { Tailscale(executable: nil) })
        let controller = PanelController(title: title) { close in
            UsageDetailsView(store: store, panel: panel, updateController: updates, notifications: notifications,
                             agentTools: tools, mobile: mobile, navigation: navigation, onClose: close).defaultAppStorage(defaults)
        }
        controller.show()
        let window = try #require(NSApp.windows.first { $0.delegate === controller })
        defer { window.close() }
        let host = try #require(window.contentView)
        window.appearance = NSAppearance(named: .aqua)
        func settle() async throws {
            try await Task.sleep(for: .milliseconds(200))
            host.layoutSubtreeIfNeeded()
        }
        func render(_ name: String) throws {
            let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let data = try #require(bitmap.representation(using: .png, properties: [:]))
            try data.write(to: URL(fileURLWithPath: folder).appendingPathComponent("ato-\(name).png"))
        }
        func press(_ code: Int) async throws {
            let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero,
                modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: UInt16(code)))
            window.sendEvent(event)
            try await settle()
        }
        func click(_ point: CGPoint) async throws {
            let location = NSPoint(x: point.x, y: host.bounds.height - point.y)
            for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
                let event = try #require(NSEvent.mouseEvent(with: type, location: location, modifierFlags: [],
                    timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                    context: nil, eventNumber: 1, clickCount: 1, pressure: 1))
                window.sendEvent(event)
            }
            try await settle()
        }
        let notNow = CGPoint(x: 220, y: 368)
        let setUp = CGPoint(x: 171, y: 246)
        let primaryAction = CGPoint(x: 290, y: 368)
        try await settle()
        let screen = try #require(window.screen).visibleFrame
        #expect(navigation.showSetupOnce(needed: store.needsConsent))
        try await settle()
        #expect(window.frame.width == 342 && !store.isEnabled)
        try render("first-setup")
        try await click(notNow)
        #expect(navigation.setupStep == nil && !store.isEnabled && !panel.showsSettings)
        panel.showsSettings = true
        try await settle()
        #expect(window.frame.size == CGSize(width: 342, height: 400))
        window.setFrameOrigin(CGPoint(x: screen.minX + 36, y: window.frame.minY))
        let home = window.frame
        try render("home")
        panel.showsMenuBarIcon = false
        try await settle()
        try render("menu-hidden")
        #expect(window.frame == home)
        panel.showsMenuBarIcon = true
        try await settle()
        try render("menu-visible")
        for (index, page) in UsageDetailsView.Details.allCases.enumerated() {
            try await press(kVK_DownArrow)
            #expect(navigation.page == page)
            #expect(window.frame.size == CGSize(width: 698, height: 400))
            #expect(window.frame.minX == home.minX)
            try render("detail-\(index)")
            if [.general, .about, .notifications, .mobile].contains(page) {
                window.appearance = NSAppearance(named: .darkAqua)
                try await settle()
                try render("\(page.rawValue)-dark")
                window.appearance = NSAppearance(named: .aqua)
            }
            if page == .notifications {
                var custom = UsageAlertSettings()
                custom.first = 100
                custom.second = 5
                custom.firstMessage = "いまの作業をまとめてください。\n次にやることも残してください。"
                custom.secondMessage = "Keep track of unfinished work."
                #expect(notifications.saveAlerts(custom))
                #expect(UsageAlertSettings.load(domain: suite) == custom)
                window.appearance = NSAppearance(named: .darkAqua)
                try await settle()
                #expect(window.attachedSheet == nil)
                #expect(window.frame.size == CGSize(width: 698, height: 400))
                try render("notifications-custom")
                let frame = window.frame
                panel.editingMessage = .first
                try await settle()
                try render("message-editor")
                #expect(window.frame == frame && window.attachedSheet == nil)
                let editor = try #require(window.firstResponder as? NSTextView)
                #expect(editor.string == custom.firstMessage)
                editor.selectAll(nil)
                editor.insertText("破棄する\n下書き", replacementRange: editor.selectedRange())
                try await settle()
                try await press(kVK_Escape)
                #expect(panel.editingMessage == nil && navigation.page == .notifications)
                #expect(UsageAlertSettings.load(domain: suite) == custom)
                window.appearance = NSAppearance(named: .aqua)
                panel.editingMessage = .second
                try await settle()
                let second = try #require(window.firstResponder as? NSTextView)
                #expect(second.string == custom.secondMessage)
                let replacement = "次の手順を残してください。\n続きは後で。"
                second.selectAll(nil)
                second.insertText(replacement, replacementRange: second.selectedRange())
                try await settle()
                #expect(second.string == replacement)
                #expect(notifications.alerts == custom)
                try render("message-editor-light")
                let save = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero,
                    modifierFlags: .command, timestamp: ProcessInfo.processInfo.systemUptime,
                    windowNumber: window.windowNumber, context: nil, characters: "s",
                    charactersIgnoringModifiers: "s", isARepeat: false, keyCode: UInt16(kVK_ANSI_S)))
                #expect(window.performKeyEquivalent(with: save))
                try await settle()
                custom.secondMessage = replacement
                #expect(notifications.alerts == custom)
                #expect(UsageAlertSettings.load(domain: suite) == custom)
                #expect(panel.editingMessage == nil && navigation.page == .notifications)
                #expect(window.frame == frame)
            }
            if page == .about {
                updates.showDownloadInitiated {}
                updates.showDownloadDidReceiveExpectedContentLength(100)
                updates.showDownloadDidReceiveData(ofLength: 62)
                try await settle()
                try render("download")
                updates.dismissUpdateInstallation()
            }
            if page == .tools {
                for client in AgentToolClient.allCases where client != .cursor {
                    try fixture.installer.install(client: client)
                }
                await tools.refresh()
                try await settle()
                #expect(!tools.summary.offersSetup && tools.summary.text == "4 connected")
                try render("tools-connected")
                window.appearance = NSAppearance(named: .darkAqua)
                try fixture.bundle(fixture.app, skill: "updated skill")
                await tools.refresh()
                try await settle()
                #expect(!tools.summary.offersSetup && tools.summary.text == "Update available")
                try render("tools-dark")
                try fixture.write(".claude/skills/ato-budget/SKILL.md", "user edit")
                await tools.refresh()
                try await settle()
                #expect(!tools.summary.offersSetup && tools.summary.text == "Needs attention")
                try render("tools-review")
                window.appearance = NSAppearance(named: .aqua)
            }
        }
        try await press(kVK_Escape)
        #expect(window.frame == home)
        window.setFrameOrigin(CGPoint(x: screen.maxX - 362, y: home.minY))
        let right = window.frame
        window.appearance = NSAppearance(named: .darkAqua)
        try await press(kVK_DownArrow)
        #expect(window.frame.maxX == right.maxX)
        #expect(window.frame.minX < right.minX)
        try render("left")
        try await press(kVK_UpArrow)
        #expect(window.frame == right)
        navigation.page = .notifications
        try await settle()
        panel.editingMessage = .second
        try await settle()
        #expect(window.frame.maxX == right.maxX)
        let activeEditor = try #require(window.firstResponder as? NSTextView)
        #expect(activeEditor.convert(activeEditor.bounds, to: nil).minX > window.frame.width / 2)
        try render("message-editor-right")
        try await press(kVK_Escape)
        #expect(panel.editingMessage == nil && navigation.page == .notifications)
        try await press(kVK_Escape)
        #expect(window.frame == right)
        try await press(kVK_Escape)
        #expect(!panel.showsSettings)
        #expect(window.frame == right)
        #expect(!store.isEnabled)
        try await press(kVK_DownArrow)
        #expect(window.frame == right && store.needsConsent)
        try render("consent")
        try await click(setUp)
        try #require(navigation.setupStep == 0 && navigation.page == nil && !panel.showsSettings)
        #expect(!store.isEnabled && store.needsConsent)
        #expect(defaults.object(forKey: "usageMonitoringConsentVersion") == nil)
        try await press(kVK_Escape)
        #expect(navigation.setupStep == nil && !store.isEnabled)
        try await click(setUp)
        try await click(primaryAction)
        #expect(store.isEnabled && !store.needsConsent && navigation.setupStep == 1)
        try render("first-setup-1")
        try await click(primaryAction)
        #expect(navigation.setupStep == 2)
        try render("first-setup-2")
        try await click(primaryAction)
        #expect(navigation.setupStep == nil && !panel.showsSettings && store.isEnabled)
    }

    @Test func usageTableKeepsPeriodsAndMissingReadingsDistinct() {
        let date = Date()
        let weekly = UsageWindow(id: "weekly", title: "Week", usedPercent: 27, resetsAt: nil, period: .week)
        let monthly = UsageWindow(id: "individual", title: "Month", usedPercent: 42, resetsAt: nil)
        let grok = ServiceUsage(service: .grokBot, state: .ready, windows: [weekly], updatedAt: date)
        let codex = ServiceUsage(service: .codex, state: .ready, windows: [monthly], updatedAt: date)
        let regular = UsageTable(snapshot: UsageSnapshot(services: [grok]), date: date)
        #expect(!regular.inlinePeriods)
        #expect(regular.columns[.grokBot]?.first?.remaining == 73)
        let mixed = UsageSnapshot(services: [grok, codex])
        #expect(UsageTable(snapshot: mixed, date: date).inlinePeriods)
        let expired = UsageTable(snapshot: mixed, date: date.addingTimeInterval(UsageSnapshot.maximumAge))
        #expect(expired.columns[.codex]?.first?.title == "Month")
        #expect(expired.columns[.codex]?.first?.remaining == nil)
        #expect(expired.columns[.grokBot]?.first?.period == .week)
        #expect(expired.columns[.grokBot]?.first?.remaining == nil)
    }

    @Test func usageAndSettingsShareTheSamePanel() async throws {
        guard let folder = ProcessInfo.processInfo.environment["SETTINGS_TEST_RENDER"] else { return }
        _ = NSApplication.shared
        let suite = "usage.test.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set(2, forKey: "usageMonitoringConsentVersion")
        defaults.set(true, forKey: "usageMonitoringEnabled")
        defaults.set(true, forKey: "usageNotificationsEnabled")
        let panel = UsagePanelState(defaults: defaults)
        let navigation = SettingsNavigation<UsageDetailsView.Details>(defaults: defaults)
        let waitingDemo = ProcessInfo.processInfo.environment["ATO_TEST_WAITING"]
        let store = UsageStore(defaults: defaults, fetch: { service in
            if let waitingDemo {
                switch service {
                case .codex: return ServiceUsage(service: service, state: .signInRequired)
                case .claude: return ServiceUsage(service: service, pending: waitingDemo == "helper" ? .waitingForHelper : .waitingForResponse)
                case .grokBot: return ServiceUsage(service: service, state: .setupRequired)
                case .gemini: return ServiceUsage(service: service, pending: .refreshing)
                }
            }
            let now = Date()
            let week = UsageWindow(id: service == .gemini ? "gemini-weekly" : "seven_day",
                                   title: "Week", usedPercent: 23,
                                   resetsAt: now.addingTimeInterval(456000), period: .week)
            let short = UsageWindow(id: service == .gemini ? "gemini-5h" : "five_hour",
                                    title: "5 hours", usedPercent: service == .gemini ? 100 : 83,
                                    resetsAt: now.addingTimeInterval(11000), period: .fiveHours)
            return ServiceUsage(service: service, state: .ready, windows: service == .grokBot ? [week] : [short, week],
                                updatedAt: service == .claude ? now.addingTimeInterval(-1800) : now)
        }, onPublish: {})
        await store.refresh()
        let updates = AppUpdateController()
        let sound = UsageNotificationController(defaults: defaults, client: Client())
        let root = URL(fileURLWithPath: folder)
        let tools = AgentToolsController(installer: AgentToolsInstaller(appURL: root, homeURL: root))
        let mobile = MobileAccess(store: store, defaults: defaults, client: { Tailscale(executable: nil) })
        let controller = PanelController(title: "ato?") { close in
            UsageDetailsView(store: store, panel: panel, updateController: updates, notifications: sound,
                             agentTools: tools, mobile: mobile, navigation: navigation, onClose: close).defaultAppStorage(defaults)
        }
        let display = try #require(NSScreen.main)
        let button = NSRect(x: display.visibleFrame.minX + 220, y: display.visibleFrame.maxY, width: 24, height: 24)
        controller.toggleMenu(below: button, on: display)
        let window = try #require(NSApp.windows.first { $0.delegate === controller })
        defer { controller.closeMenu() }
        window.appearance = NSAppearance(named: .darkAqua)
        let host = try #require(window.contentView)
        func render(_ name: String) throws {
            host.layoutSubtreeIfNeeded()
            let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let png = try #require(bitmap.representation(using: .png, properties: [:]))
            try png.write(to: root.appendingPathComponent("ato-\(name).png"))
        }
        func press(_ code: Int) async throws {
            let event = try #require(NSEvent.keyEvent(with: .keyDown, location: .zero,
                modifierFlags: [], timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
                context: nil, characters: "", charactersIgnoringModifiers: "", isARepeat: false, keyCode: UInt16(code)))
            window.sendEvent(event)
            try await Task.sleep(for: .milliseconds(180))
        }
        try await Task.sleep(for: .milliseconds(220))
        let screen = try #require(window.screen).visibleFrame
        let home = window.frame
        #expect(home.midX == button.midX && home.maxY == button.minY - 4)
        #expect(window.styleMask.contains(.nonactivatingPanel))
        #expect(home.size == CGSize(width: 342, height: 400))
        try render("usage")
        try await press(kVK_DownArrow)
        #expect(window.frame.size == CGSize(width: 698, height: 400))
        #expect(window.frame.minX == home.minX)
        try render("usage-detail")
        window.appearance = NSAppearance(named: .aqua)
        try await Task.sleep(for: .milliseconds(180))
        try render("usage-detail-light")
        try await press(kVK_DownArrow)
        try render("usage-stale")
        try await press(kVK_DownArrow)
        try render("usage-week")
        try await press(kVK_DownArrow)
        try render("usage-zero")
        #expect(window.frame.size == CGSize(width: 698, height: 400))
        panel.showsSettings = true
        try await Task.sleep(for: .milliseconds(220))
        #expect(window.frame == home)
        window.appearance = NSAppearance(named: .darkAqua)
        try render("settings-enabled")
        navigation.page = .notifications
        try await Task.sleep(for: .milliseconds(220))
        try render("notification-settings")
        #expect(sound.isEnabled && !sound.soundEnabled && store.isEnabled)
        panel.editingMessage = .first
        try await Task.sleep(for: .milliseconds(220))
        try render("message-empty")
        try await press(kVK_Escape)
        #expect(panel.editingMessage == nil && navigation.page == .notifications)
        try await press(kVK_Escape)
        try await press(kVK_Escape)
        #expect(!panel.showsSettings && window.frame == home)
        window.setFrameOrigin(CGPoint(x: screen.maxX - 366, y: home.minY))
        let right = window.frame
        try await press(kVK_DownArrow)
        #expect(window.frame.maxX == right.maxX && window.frame.width == 698)
        try await press(kVK_Escape)
        #expect(window.frame == right)
        try await press(kVK_Escape)
        #expect(!window.isVisible)
        controller.toggleMenu(below: button, on: display)
        let reopened = try #require(NSApp.windows.first { $0.delegate === controller })
        try await Task.sleep(for: .milliseconds(180))
        #expect(reopened.isVisible && reopened.frame == home)
        controller.toggleMenu(below: button, on: display)
        #expect(!reopened.isVisible)
        #expect(!NSApp.windows.contains { $0.delegate === controller })
    }

    @MainActor
    private final class Client: UsageNotificationClient {
        var onOpen: (() -> Void)?
        func authorizationStatus() async -> UNAuthorizationStatus { .authorized }
        func requestAuthorization() async throws -> Bool { false }
        func add(_ request: UNNotificationRequest) async throws {}
        func removePending() {}
    }
}
