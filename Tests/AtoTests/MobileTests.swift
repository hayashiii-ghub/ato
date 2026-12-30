import AtoCore
import AppKit
import CoreImage
import Foundation
import SwiftUI
import Testing
@testable import AtoApp

struct MobileTests {
    private static let status = """
    {"BackendState":"Running","Self":{"ID":"node","UserID":42,"DNSName":"mac.sample.ts.net.","Online":true},
     "User":{"42":{"LoginName":"me@example.org"},"43":{"LoginName":"other@example.org"}},
     "CurrentTailnet":{"MagicDNSEnabled":true},"CertDomains":["mac.sample.ts.net"]}
    """
    private let owner = MobileOwner(node: "node", user: 42, login: "me@example.org", domain: "mac.sample.ts.net")

    @Test func requiresPersonalOnlineIdentityAndCertifiableDomain() throws {
        #expect(try MobileOwner.read(Data(Self.status.utf8)) == owner)
        #expect(owner.address == "https://mac.sample.ts.net:52389/")
        for (key, value, reason) in [
            ("Running", "NeedsLogin", MobileError.signIn),
            ("Running", "Stopped", .disconnected),
            ("\"Online\":true", "\"Online\":false", .disconnected),
            ("\"UserID\":42", "\"UserID\":44", .identity),
            ("\"Online\":true", "\"Online\":true,\"Tags\":[\"tag:server\"]", .identity),
            ("me@example.org", "", .identity),
            ("mac.sample.ts.net", "mac.sample.invalid", .https),
            ("mac.sample.ts.net", "mac/other.sample.ts.net", .https),
            ("\"MagicDNSEnabled\":true", "\"MagicDNSEnabled\":false", .https),
            ("\"CertDomains\"", "\"NoCerts\"", .https)
        ] {
            let data = Data(Self.status.replacingOccurrences(of: key, with: value).utf8)
            #expect(throws: reason) { try MobileOwner.read(data) }
        }
    }

    @Test func protectsExistingServeAndFunnelRoutes() throws {
        func decode(_ source: String) throws -> MobileRoutes {
            try JSONDecoder().decode(MobileRoutes.self, from: Data(source.utf8))
        }
        let empty = try decode(#"{"TCP":{"443":{"HTTPS":true}}}"#)
        #expect(try empty.check(owner: owner))
        #expect(try !empty.check(owner: owner, target: "local"))
        for occupied in [
            #"{"TCP":{"52389":{"HTTPS":true}}}"#,
            #"{"AllowFunnel":{"mac.sample.ts.net:52389":true}}"#,
            #"{"Foreground":{"other":{"TCP":{"52389":{"TCPForward":"other"}}}}}"#
        ] {
            let routes = try decode(occupied)
            #expect(throws: MobileError.conflict) { try routes.check(owner: owner) }
        }
        let session = try decode(Self.session)
        #expect(try session.check(owner: owner, target: "TARGET"))
        #expect(throws: MobileError.conflict) { try session.check(owner: owner, target: "other") }
    }

    private static let session = """
    {"Foreground":{"session":{"TCP":{"52389":{"HTTPS":true}},
    "Web":{"mac.sample.ts.net:52389":{"Handlers":{"/":{"Proxy":"TARGET"}}}}}}}
    """

    @Test func onlyServeRequestsByTheApprovedOwnerCanReadPagesOrUsage() throws {
        let folder = try Self.assets()
        defer { try? FileManager.default.removeItem(at: folder) }
        let http = try MobileHTTP(owner: owner, folder: folder)
        let request = "GET \(http.prefix)/usage.json HTTP/1.1\r\nHost: \(owner.host)\r\n" +
            "X-Forwarded-Proto: https\r\nX-Forwarded-Host: \(owner.host)\r\nTailscale-User-Login: \(owner.login)\r\n\r\n"
        func response(_ request: String) -> String {
            String(decoding: http.response(Data(request.utf8)) { .empty }, as: UTF8.self)
        }
        let allowed = response(request)
        #expect(allowed.hasPrefix("HTTP/1.1 200"))
        #expect(allowed.contains("Cache-Control: no-store"))
        #expect(!allowed.contains(owner.login))
        for path in Array(MobileHTTP.types.keys) + ["/home-icon.png", "/home-icon-light.png", "/home-icon-dark.png"] {
            let page = request.replacingOccurrences(of: "/usage.json", with: path)
            #expect(response(page).hasPrefix("HTTP/1.1 200"))
            #expect(response(page.replacingOccurrences(of: owner.login, with: "other")).hasPrefix("HTTP/1.1 403"))
        }
        for (url, file) in [("/home-icon-light.png", "/apple-touch-icon.png"),
                            ("/home-icon-dark.png", "/apple-touch-icon-dark.png"),
                            ("/home-icon.png", "/apple-touch-icon-dark.png")] {
            let page = request.replacingOccurrences(of: "/usage.json", with: url)
            let png = try #require(http.assets[file])
            let reply = http.response(Data(page.utf8)) { .empty }
            #expect(reply.suffix(png.count) == png)
        }
        for (from, to) in [
            (owner.login, ""), (owner.login, "other@example.org"), (owner.host, "localhost"),
            ("GET ", "POST "), (http.prefix, ""), ("https", "http"),
            ("Host: ", "Host: bad\r\nHost: "), ("Tailscale-User-Login", "X-Untrusted"),
            (owner.login, owner.login + "\r\ntailscale-user-login: me@example.org"),
            (owner.login, owner.login + "\r\nTailscale-Funnel-Request: ?1"),
            (owner.login, owner.login + "\r\nOrigin: https://other.example.org")
        ] {
            let denied = response(request.replacingOccurrences(of: from, with: to))
            #expect(denied.hasPrefix("HTTP/1.1 403"))
            #expect(!denied.contains("rows"))
        }
        for path in ["/../Info.plist", "/v1/usage", "/usage.json?param", "/other"] {
            #expect(response(request.replacingOccurrences(of: "/usage.json", with: path)).hasPrefix("HTTP/1.1 404"))
        }
    }

    @Test func browserAndHomeScreenIconsMatchTheirAppearance() throws {
        let folder = try Self.assets()
        defer { try? FileManager.default.removeItem(at: folder) }
        let http = try MobileHTTP(owner: owner, folder: folder)
        let html = String(decoding: try #require(http.assets["/"]), as: UTF8.self)
        let shell = String(decoding: try #require(http.assets["/sw.js"]), as: UTF8.self)
        for icon in ["favicon.svg", "favicon-32.png", "favicon-32-dark.png", "home-icon-light.png", "home-icon-dark.png"] {
            #expect(html.contains("/" + icon))
            #expect(shell.contains("/" + icon))
        }
        for dark in [false, true] {
            let path = dark ? "/manifest-dark.webmanifest" : "/manifest.webmanifest"
            let icon = dark ? "/home-icon-dark.png" : "/home-icon-light.png"
            #expect(html.contains(path) && shell.contains(path))
            let manifest = String(decoding: try #require(http.assets[path]), as: UTF8.self)
            #expect(manifest.contains(icon))
            let suffix = dark ? "-dark.png" : ".png"
            let favicon = try #require(http.assets["/favicon-32" + suffix])
            let tab = try #require(NSBitmapImageRep(data: favicon))
            #expect(tab.pixelsWide == 32 && tab.pixelsHigh == 32 && tab.hasAlpha)
            let png = try #require(http.assets["/apple-touch-icon" + suffix])
            let image = try #require(NSBitmapImageRep(data: png))
            #expect(image.pixelsWide == 180 && image.pixelsHigh == 180 && !image.hasAlpha)
            let background = try #require(image.colorAt(x: 56, y: 90)?.usingColorSpace(.sRGB))
            let mark = try #require(image.colorAt(x: 90, y: 90)?.usingColorSpace(.sRGB))
            #expect(dark ? background.brightnessComponent < 0.3 : background.brightnessComponent > 0.9)
            #expect(dark ? mark.brightnessComponent > 0.9 : mark.brightnessComponent < 0.3)
        }
    }

    @Test func reportKeepsOriginalTimesOrderExpiryAndWeeklyBlock() throws {
        let date = Date(timeIntervalSince1970: 100_000)
        let short = UsageWindow(id: "five_hour", title: "private", usedPercent: 12, resetsAt: date.addingTimeInterval(600), period: .fiveHours)
        let week = UsageWindow(id: "seven_day", title: "private", usedPercent: 100, resetsAt: date.addingTimeInterval(700), period: .week)
        let expired = UsageWindow(id: "weekly", title: "private", usedPercent: 25, resetsAt: date, period: .week)
        let snapshot = UsageSnapshot(services: [
            ServiceUsage(service: .claude, state: .ready, windows: [short, week], updatedAt: date.addingTimeInterval(-5)),
            ServiceUsage(service: .codex, state: .ready, windows: [short], updatedAt: date.addingTimeInterval(-1200)),
            ServiceUsage(service: .grokBot, state: .ready, windows: [expired], updatedAt: date),
            ServiceUsage(service: .gemini, state: .unavailable, windows: [short], updatedAt: date)
        ], ringOrder: [.claude, .grokBot, .codex, .gemini])
        let report = MobileReport(snapshot: snapshot, date: date)
        #expect(report.rows.map(\.id) == ["claude", "grokBot", "codex", "gemini"])
        #expect(report.rows[0].observed == 99_995)
        #expect(report.rows[0].readings.first?.blocked == true)
        #expect(report.rows[0].readings.first?.percent == 0)
        #expect(report.rows[0].readings.first?.reset == nil)
        #expect(report.rows[0].readings.first?.expires == 100_700)
        #expect(report.rows[0].readings.last?.reset == 100_700)
        #expect(report.rows.dropFirst().flatMap(\.readings).allSatisfy { $0.percent == nil && $0.reset == nil })
        #expect(!String(decoding: try JSONEncoder().encode(report), as: UTF8.self).contains("private"))
    }

    private static func assets() throws -> URL {
        let folder = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
        for path in MobileHTTP.types.keys {
            let name = path == "/" ? "index.html" : String(path.dropFirst())
            let prefix: String
            switch name {
            case "SettingsWordmark.svg": prefix = "Assets"
            case _ where name.hasPrefix("favicon") || name.hasPrefix("apple-touch-icon"): prefix = "site/public/assets"
            case _ where name.hasSuffix(".svg"): prefix = "Sources/AtoCore/Resources"
            default: prefix = "Assets/Mobile"
            }
            try FileManager.default.copyItem(at: root.appendingPathComponent(prefix + "/" + name), to: folder.appendingPathComponent(name))
        }
        return folder
    }

    @MainActor @Test func sharingIsOptInAndStopsOnAccountChangeOrDisable() async throws {
        let name = "ato.mobile.\(UUID())"
        let defaults = try #require(UserDefaults(suiteName: name))
        defer { defaults.removePersistentDomain(forName: name) }
        let folder = try Self.assets()
        defer { try? FileManager.default.removeItem(at: folder) }
        let script = folder.appendingPathComponent("tailscale")
        let status = folder.appendingPathComponent("status")
        let target = folder.appendingPathComponent("target")
        try Self.status.write(to: status, atomically: true, encoding: .utf8)
        let fake = """
        #!/bin/sh
        cd "$(dirname "$0")"
        if [ "$1" = status ]; then cat status; exit; fi
        if [ "$2" = status ]; then
          if [ -f target ]; then
            echo '\(Self.session)' | sed "s|TARGET|$(cat target)|"
          else
            echo '{}'
          fi
          exit
        fi
        test "$1" = serve && test "$2" = --https=52389 && test $# = 3 || exit 1
        trap 'rm -f target; exit' TERM
        echo "$3" > target
        while true; do sleep 0.05; done
        """
        try fake.write(to: script, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: script.path)
        func settle(_ access: MobileAccess) async throws {
            for _ in 0..<300 where access.checking { try await Task.sleep(for: .milliseconds(25)) }
            try #require(!access.checking)
        }
        func waitForStop() async throws {
            for _ in 0..<100 where FileManager.default.fileExists(atPath: target.path) {
                try await Task.sleep(for: .milliseconds(20))
            }
            #expect(!FileManager.default.fileExists(atPath: target.path))
        }
        let store = UsageStore(defaults: defaults, fetch: { ServiceUsage(service: $0, state: .unavailable) }, onPublish: {})
        defer { store.setEnabled(false) }
        let access = MobileAccess(store: store, defaults: defaults, folder: folder, client: { Tailscale(executable: script) })
        defer { access.shutdown() }
        access.restore()
        #expect(access.approved == nil && !access.checking)
        access.refresh()
        try await settle(access)
        try #require(access.owner == owner)
        access.enable()
        #expect(!access.sharing && !store.isEnabled && access.approved == nil)
        store.enableAfterConsent()
        access.enable()
        try await settle(access)
        try #require(access.sharing, "Unexpected status: \(String(describing: access.error))")
        let backend = try String(contentsOf: target, encoding: .utf8).trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(backend.hasPrefix("http://127.0.0.1:"))
        let url = try #require(URL(string: backend + "/usage.json"))
        let session = URLSession(configuration: .ephemeral)
        defer { session.invalidateAndCancel() }
        var request = URLRequest(url: url, timeoutInterval: 3)
        request.setValue(owner.host, forHTTPHeaderField: "Host")
        request.setValue(owner.host, forHTTPHeaderField: "X-Forwarded-Host")
        request.setValue("https", forHTTPHeaderField: "X-Forwarded-Proto")
        let (_, anonymous) = try await session.data(for: request)
        #expect((anonymous as? HTTPURLResponse)?.statusCode == 403)
        request.setValue(owner.login, forHTTPHeaderField: "Tailscale-User-Login")
        let (data, allowed) = try await session.data(for: request)
        #expect((allowed as? HTTPURLResponse)?.statusCode == 200)
        #expect(String(decoding: data, as: UTF8.self).contains("rows"))
        let qr = try #require(MobileSettings.qr(owner.address))
        let detector = try #require(CIDetector(ofType: CIDetectorTypeQRCode, context: nil))
        let decoded = detector.features(in: CIImage(cgImage: qr)).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
        #expect(decoded == [owner.address])
        if let dir = ProcessInfo.processInfo.environment["SETTINGS_TEST_RENDER"] {
            let view = VStack(spacing: 12) { MobileSettings(mobile: access, canShare: true) }
                .tint(UsageDetailsView.accent)
                .frame(width: 316).padding().background(Color(nsColor: .windowBackgroundColor))
            let controller = NSHostingController(rootView: view)
            let host = controller.view
            let window = NSWindow(contentViewController: controller)
            window.setContentSize(host.fittingSize)
            window.orderFront(nil)
            defer { window.orderOut(nil) }
            try await Task.sleep(for: .milliseconds(220))
            let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            let png = try #require(bitmap.representation(using: .png, properties: [:]))
            try png.write(to: URL(fileURLWithPath: dir).appendingPathComponent("ato-mobile-on.png"))
            let rendered = try #require(CIImage(data: png))
            let links = detector.features(in: rendered).compactMap { ($0 as? CIQRCodeFeature)?.messageString }
            #expect(links == [owner.address])
        }
        access.shutdown()
        try await waitForStop()
        let restored = MobileAccess(store: store, defaults: defaults, folder: folder, client: { Tailscale(executable: script) })
        defer { restored.shutdown() }
        restored.restore()
        try await settle(restored)
        #expect(restored.sharing)
        restored.disable()
        #expect(restored.approved == nil && !restored.sharing)
        try await waitForStop()
        try await settle(restored)
        restored.enable()
        try await settle(restored)
        try #require(restored.sharing)
        try Self.status.replacingOccurrences(of: "me@example.org", with: "other@example.org")
            .write(to: status, atomically: true, encoding: .utf8)
        restored.refresh()
        try await settle(restored)
        #expect(restored.error == .accountChanged && !restored.sharing && restored.approved == nil)
        try await waitForStop()
    }
}
