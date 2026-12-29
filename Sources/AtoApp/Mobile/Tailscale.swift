import Foundation

enum MobileError: Error, Equatable {
    case missing, disconnected, signIn, identity, https, accountChanged, conflict, unavailable, serve
}

struct MobileOwner: Codable, Equatable {
    static let port = "52389"
    let node: String
    let user: UInt64
    let login: String
    let domain: String
    var host: String { "\(domain):\(Self.port)" }
    var address: String { "https://\(host)/" }

    static func read(_ data: Data) throws -> Self {
        struct Status: Decodable {
            struct Device: Decodable {
                let ID: String?
                let DNSName: String?
                let UserID: UInt64?
                let Tags: [String]?
                let Online: Bool?
            }
            struct Profile: Decodable { let LoginName: String }
            struct Network: Decodable { let MagicDNSEnabled: Bool }
            let BackendState: String
            let SelfDevice: Device?
            let User: [String: Profile]?
            let CurrentTailnet: Network?
            let CertDomains: [String]?
            enum CodingKeys: String, CodingKey {
                case BackendState, SelfDevice = "Self", User, CurrentTailnet, CertDomains
            }
        }
        let value = try JSONDecoder().decode(Status.self, from: data)
        if ["NeedsLogin", "NeedsMachineAuth", "NoState"].contains(value.BackendState) { throw MobileError.signIn }
        guard value.BackendState == "Running", let device = value.SelfDevice, device.Online == true else {
            throw MobileError.disconnected
        }
        guard device.Tags?.isEmpty != false, let id = device.ID, !id.isEmpty,
              let user = device.UserID, user > 0, let login = value.User?[String(user)]?.LoginName,
              !login.isEmpty, login.utf8.allSatisfy({ (33...126).contains($0) && $0 != 44 }) else {
            throw MobileError.identity
        }
        guard value.CurrentTailnet?.MagicDNSEnabled == true, var domain = device.DNSName?.lowercased() else {
            throw MobileError.https
        }
        if domain.hasSuffix(".") { domain.removeLast() }
        guard domain.hasSuffix(".ts.net"), domain.count <= 253,
              domain.split(separator: ".", omittingEmptySubsequences: false).allSatisfy({ label in
                  (1...63).contains(label.count) && label.first != "-" && label.last != "-" &&
                  label.allSatisfy { $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-") }
              }), value.CertDomains?.contains(domain) == true else { throw MobileError.https }
        return Self(node: id, user: user, login: login, domain: domain)
    }
}

// Foreground sessions belong to individual Serve clients. Never reset or edit another client's routes.
struct MobileRoutes: Decodable {
    struct TCPHandler: Decodable { let HTTPS: Bool? }
    struct WebHandler: Decodable {
        struct Backend: Decodable { let Proxy: String? }
        let Handlers: [String: Backend]?
    }
    let TCP: [String: TCPHandler]?
    let Web: [String: WebHandler]?
    let AllowFunnel: [String: Bool]?
    let Foreground: [String: MobileRoutes]?

    private var usesPort: Bool {
        let suffix = ":" + MobileOwner.port
        return TCP?[MobileOwner.port] != nil || Web?.keys.contains { $0.hasSuffix(suffix) } == true ||
            AllowFunnel?.contains { $0.key.hasSuffix(suffix) && $0.value } == true
    }

    func check(owner: MobileOwner, target: String? = nil) throws -> Bool {
        guard !usesPort else { throw MobileError.conflict }
        let sessions = (Foreground ?? [:]).values.filter(\.usesPort)
        if sessions.isEmpty { return target == nil }
        guard let target, sessions.count == 1, let route = sessions.first,
              route.TCP?[MobileOwner.port]?.HTTPS == true,
              route.AllowFunnel?.values.contains(true) != true,
              let handlers = route.Web?[owner.host]?.Handlers, handlers.count == 1,
              handlers["/"]?.Proxy == target else { throw MobileError.conflict }
        return true
    }
}

struct Tailscale {
    let executable: URL?

    static var installed: Tailscale {
        let app = URL(fileURLWithPath: "/Applications/Tailscale.app")
        let binary = app.appendingPathComponent("Contents/MacOS/Tailscale")
        return Tailscale(executable: FileManager.default.isExecutableFile(atPath: binary.path) ? binary : nil)
    }

    func owner() async throws -> MobileOwner {
        try await MobileOwner.read(output(["status", "--json", "--peers=false"]))
    }

    func routes() async throws -> MobileRoutes {
        try await JSONDecoder().decode(MobileRoutes.self, from: output(["serve", "status", "--json"]))
    }

    private func output(_ arguments: [String]) async throws -> Data {
        guard let executable else { throw MobileError.missing }
        return try await Task.detached(priority: .utility) {
            let process = Process()
            process.executableURL = executable
            process.arguments = arguments
            process.environment = environment
            let pipe = Pipe()
            process.standardInput = FileHandle.nullDevice
            process.standardOutput = pipe
            process.standardError = FileHandle.nullDevice
            try process.run()
            let deadline = DispatchWorkItem {
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + 5, execute: deadline)
            defer {
                deadline.cancel()
                if process.isRunning { process.terminate() }
            }
            var data = Data()
            while let chunk = try pipe.fileHandleForReading.read(upToCount: 16_384), !chunk.isEmpty {
                guard data.count + chunk.count <= 2_097_152 else { throw MobileError.unavailable }
                data.append(chunk)
            }
            process.waitUntilExit()
            guard process.terminationStatus == 0 else { throw MobileError.unavailable }
            return data
        }.value
    }

    private var environment: [String: String] {
        ["TAILSCALE_BE_CLI": "1", "HOME": NSHomeDirectory(), "PATH": "/usr/bin:/bin:/usr/sbin:/sbin"]
    }

    func serve(_ target: String) throws -> FileHandle {
        guard let executable else { throw MobileError.missing }
        // Closing the pipe also stops the foreground client if ato? crashes.
        let lifetime = Pipe()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/sh")
        process.environment = environment
        process.arguments = ["-c", """
            "$@" </dev/null &
            child=$!
            trap 'kill "$child" 2>/dev/null; wait "$child"' EXIT
            read -r _ || exit 0
            """, "ato-serve", executable.path, "serve", "--https=\(MobileOwner.port)", target]
        process.standardInput = lifetime
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        return lifetime.fileHandleForWriting
    }
}
