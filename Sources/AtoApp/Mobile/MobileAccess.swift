import Foundation
import Combine

@MainActor
final class MobileAccess: ObservableObject {
    @Published private(set) var owner: MobileOwner?
    @Published private(set) var error: MobileError?
    @Published private(set) var checking = false
    @Published private(set) var sharing = false
    @Published private(set) var approved: MobileOwner?

    private let store: UsageStore
    private let defaults: UserDefaults
    private let client: () -> Tailscale
    private let folder: URL
    private static let key = "mobileApprovedOwner"
    private var server: MobileServer?
    private var task: Task<Void, Never>?

    init(store: UsageStore, defaults: UserDefaults = .standard,
         folder: URL = Bundle.main.bundleURL.appendingPathComponent("Contents/Resources/Mobile"),
         client: @escaping () -> Tailscale = { .installed }) {
        self.store = store
        self.defaults = defaults
        self.client = client
        self.folder = folder
        if store.isEnabled, let data = defaults.data(forKey: Self.key) {
            approved = try? JSONDecoder().decode(MobileOwner.self, from: data)
        } else {
            defaults.removeObject(forKey: Self.key)
        }
    }

    var summary: String {
        if sharing { return "On" }
        if approved == nil { return "Off" }
        return error == nil ? "Starting…" : "Paused"
    }

    func restore() {
        if approved != nil { refresh() }
    }

    func enable() {
        guard store.isEnabled, !checking, let owner, error == nil, approved == nil,
              let data = try? JSONEncoder().encode(owner) else { return }
        approved = owner
        defaults.set(data, forKey: Self.key)
        refresh()
    }

    func disable() {
        shutdown()
        approved = nil
        defaults.removeObject(forKey: Self.key)
        if owner == nil { refresh() }
    }

    func shutdown() {
        task?.cancel()
        task = nil
        checking = false
        stopServing()
    }

    private func stopServing() {
        server?.stop()
        server = nil
        sharing = false
    }

    func refresh() {
        guard !checking else { return }
        task?.cancel()
        checking = true
        task = Task { [weak self] in
            await self?.check()
            guard !Task.isCancelled, let self else { return }
            self.checking = false
            guard self.approved != nil else { return }
            try? await Task.sleep(for: .seconds(30))
            if !Task.isCancelled { self.refresh() }
        }
    }

    private func check() async {
        do {
            let cli = client()
            let current = try await cli.owner()
            try Task.checkCancellation()
            guard approved == nil || approved == current else { throw MobileError.accountChanged }
            owner = current
            let routes = try await cli.routes()
            try Task.checkCancellation()
            if let server, server.target == nil { throw MobileError.serve }
            guard try routes.check(owner: current, target: server?.target) else { throw MobileError.serve }
            error = nil
            guard let approved, approved == current, store.isEnabled else { stopServing(); return }
            if let server {
                server.verified()
                return
            }
            let http = try MobileHTTP(owner: current, folder: folder)
            let pending = try MobileServer(http: http) { [weak store] in
                guard let store, store.isEnabled, !store.needsConsent else { return nil }
                return store.snapshot
            }
            server = pending
            try await pending.start(cli)
            for _ in 0..<12 {
                try await Task.sleep(for: .milliseconds(300))
                let after = try await cli.routes()
                try Task.checkCancellation()
                if try after.check(owner: current, target: pending.target) {
                    guard try await cli.owner() == current else { throw MobileError.accountChanged }
                    try Task.checkCancellation()
                    pending.verified()
                    sharing = true
                    return
                }
            }
            throw MobileError.serve
        } catch {
            guard !Task.isCancelled else { return }
            stopServing()
            owner = nil
            self.error = error as? MobileError ?? .unavailable
            if self.error == .accountChanged || self.error == .identity {
                approved = nil
                defaults.removeObject(forKey: Self.key)
            }
        }
    }
}
