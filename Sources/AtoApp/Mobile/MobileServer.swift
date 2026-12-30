import AtoCore
import Foundation
import Network

// This is a display model, not the widget snapshot. No provider responses, settings or account IDs.
struct MobileReport: Encodable {
    struct Row: Encodable {
        struct Reading: Encodable {
            let period: String
            let percent: Double?
            let reset: TimeInterval?
            let expires: TimeInterval?
            let blocked: Bool
        }
        let id: String
        let observed: TimeInterval?
        let readings: [Reading]
    }
    let now: TimeInterval
    let maxAge = UsageSnapshot.maximumAge
    let rows: [Row]

    init(snapshot: UsageSnapshot, date: Date) {
        now = date.timeIntervalSince1970
        rows = snapshot.ringOrder.map { service in
            let usage = snapshot.usage(for: service)
            let selected = usage.ringReadings(at: date)
            let weekly = selected.first { usage.period(for: $0.window) == .week }?.window
            let readings = selected.map { window, reading in
                let period = usage.period(for: window)
                let blocked = period == .fiveHours && usage.isFiveHourArcBlocked(at: date)
                let value = reading.remaining
                let expires = (blocked ? weekly : window)?.resetsAt?.timeIntervalSince1970
                return Row.Reading(period: period?.rawValue ?? reading.widgetMarker,
                                   percent: value,
                                   reset: value == nil || blocked ? nil : window.resetsAt?.timeIntervalSince1970,
                                   expires: value == nil ? nil : expires,
                                   blocked: blocked && value != nil)
            }
            let observed = usage.updatedAt.flatMap {
                $0.timeIntervalSince1970.isFinite && $0 <= date.addingTimeInterval(60) ? $0.timeIntervalSince1970 : nil
            }
            return Row(id: service.rawValue, observed: observed, readings: readings)
        }
    }
}

struct MobileHTTP {
    let owner: MobileOwner
    let prefix = "/" + UUID().uuidString
    let assets: [String: Data]

    static let types = [
        "/": "text/html; charset=utf-8", "/mobile.css": "text/css", "/mobile.js": "text/javascript",
        "/sw.js": "text/javascript", "/manifest.webmanifest": "application/manifest+json",
        "/manifest-dark.webmanifest": "application/manifest+json",
        "/favicon.svg": "image/svg+xml", "/favicon-32.png": "image/png", "/favicon-32-dark.png": "image/png",
        "/apple-touch-icon.png": "image/png", "/apple-touch-icon-dark.png": "image/png",
        "/SettingsWordmark.svg": "image/svg+xml",
        "/codex.svg": "image/svg+xml", "/claude.svg": "image/svg+xml",
        "/grokBot.svg": "image/svg+xml", "/gemini.svg": "image/svg+xml"
    ]

    init(owner: MobileOwner, folder: URL) throws {
        self.owner = owner
        assets = try Dictionary(uniqueKeysWithValues: Self.types.keys.map { path in
            let file = path == "/" ? "index.html" : String(path.dropFirst())
            return (path, try Data(contentsOf: folder.appendingPathComponent(file)))
        })
    }

    func route(_ request: Data) -> String? {
        guard request.count <= 16_384, let text = String(data: request, encoding: .utf8),
              text.hasSuffix("\r\n\r\n") else { return nil }
        let lines = text.components(separatedBy: "\r\n").dropLast(2)
        let first = lines[0].components(separatedBy: " ")
        guard first.count == 3, first[0] == "GET", first[2] == "HTTP/1.1",
              first[1] == prefix || first[1].hasPrefix(prefix + "/") else { return nil }
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            let pair = line.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false)
            guard pair.count == 2, !pair[0].isEmpty, pair[0].utf8.allSatisfy({
                (65...90).contains($0) || (97...122).contains($0) || (48...57).contains($0) || $0 == 45
            }), !pair[1].utf8.contains(where: { $0 < 32 && $0 != 9 }) else { return nil }
            let name = pair[0].lowercased()
            guard headers[name] == nil else { return nil }
            headers[name] = pair[1].trimmingCharacters(in: CharacterSet(charactersIn: " \t"))
        }
        guard headers["host"] == owner.host, headers["x-forwarded-host"] == owner.host,
              headers["x-forwarded-proto"] == "https", headers["tailscale-user-login"] == owner.login,
              headers["tailscale-funnel-request"] == nil, headers["transfer-encoding"] == nil,
              headers["content-length"] == nil || headers["content-length"] == "0",
              headers["origin"] == nil || headers["origin"] == "https://" + owner.host else { return nil }
        return first[1] == prefix ? "/" : String(first[1].dropFirst(prefix.count))
    }

    func response(_ input: Data, snapshot: () -> UsageSnapshot?) -> Data {
        guard let route = route(input), let usage = snapshot() else {
            let message = "Access denied. Use the same Tailscale account as your Mac."
            return Self.reply("403 Forbidden", "text/plain; charset=utf-8", Data(message.utf8))
        }
        if route == "/usage.json" {
            guard let body = try? JSONEncoder().encode(MobileReport(snapshot: usage, date: Date())) else {
                return Self.reply("503 Service Unavailable")
            }
            return Self.reply("200 OK", "application/json", body)
        }
        // Separate URLs avoid reusing Safari's saved transparent icon. Older installs request home-icon.png.
        let asset = switch route {
        case "/home-icon-light.png": "/apple-touch-icon.png"
        case "/home-icon-dark.png", "/home-icon.png": "/apple-touch-icon-dark.png"
        default: route
        }
        guard let type = Self.types[asset], let body = assets[asset] else { return Self.reply("404 Not Found") }
        return Self.reply("200 OK", type, body)
    }

    private static func reply(_ status: String, _ type: String = "text/plain", _ body: Data = Data()) -> Data {
        let lines = [
            "HTTP/1.1 " + status, "Content-Type: " + type, "Content-Length: \(body.count)",
            "Cache-Control: no-store", "Connection: close", "X-Content-Type-Options: nosniff",
            "Cross-Origin-Resource-Policy: same-origin", "Referrer-Policy: no-referrer",
            "Content-Security-Policy: default-src 'self'; object-src 'none'; base-uri 'none'; frame-ancestors 'none'; form-action 'none'"
        ]
        return Data((lines.joined(separator: "\r\n") + "\r\n\r\n").utf8) + body
    }
}

@MainActor
final class MobileServer {
    let http: MobileHTTP
    private let listener: NWListener
    private var connections: [ObjectIdentifier: NWConnection] = [:]
    private var stopped = false
    private var ready = false
    private var lifetime: FileHandle?
    private var validUntil = Date.distantPast
    private let snapshot: () -> UsageSnapshot?
    private(set) var target: String?

    init(http: MobileHTTP, snapshot: @escaping () -> UsageSnapshot?) throws {
        self.http = http
        self.snapshot = snapshot
        let tcp = NWParameters.tcp
        tcp.requiredLocalEndpoint = .hostPort(host: .ipv4(.loopback), port: .any)
        listener = try NWListener(using: tcp)
    }

    func start(_ client: Tailscale) async throws {
        listener.stateUpdateHandler = { [weak self] state in
            Task { @MainActor in
                switch state {
                case .ready: self?.ready = true
                case .failed: self?.stop()
                default: self?.ready = false
                }
            }
        }
        listener.newConnectionHandler = { [weak self] connection in
            Task { @MainActor in
                guard let self, !self.stopped, self.connections.count < 32 else { connection.cancel(); return }
                self.accept(connection)
            }
        }
        listener.start(queue: .main)
        for _ in 0..<60 {
            try Task.checkCancellation()
            guard !stopped else { throw MobileError.serve }
            if ready, let port = listener.port, port != .any {
                let proxy = "http://127.0.0.1:\(port.rawValue)\(http.prefix)"
                lifetime = try client.serve(proxy)
                target = proxy
                return
            }
            try await Task.sleep(for: .milliseconds(50))
        }
        throw MobileError.serve
    }

    func verified() { validUntil = Date().addingTimeInterval(65) }

    func stop() {
        stopped = true
        target = nil
        listener.cancel()
        for connection in connections.values { connection.cancel() }
        connections.removeAll()
        try? lifetime?.close()
        lifetime = nil
    }

    private func accept(_ connection: NWConnection) {
        let id = ObjectIdentifier(connection)
        connections[id] = connection
        connection.stateUpdateHandler = { [weak self] state in
            if case .cancelled = state { Task { @MainActor in self?.connections[id] = nil } }
        }
        connection.start(queue: .main)
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak connection] in connection?.cancel() }
        receive(connection, Data())
    }

    private func receive(_ connection: NWConnection, _ buffer: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 4096) { [weak self] bytes, _, complete, error in
            Task { @MainActor in
                guard let self, !self.stopped, error == nil, let bytes, buffer.count + bytes.count <= 16_384 else {
                    connection.cancel()
                    return
                }
                let input = buffer + bytes
                guard input.range(of: Data("\r\n\r\n".utf8)) != nil else {
                    if complete { connection.cancel() } else { self.receive(connection, input) }
                    return
                }
                let response = self.http.response(input) { Date() < self.validUntil ? self.snapshot() : nil }
                connection.send(content: response, completion: .contentProcessed { _ in connection.cancel() })
            }
        }
    }
}
