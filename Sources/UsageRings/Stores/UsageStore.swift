import AppKit
import UsageCore
import SwiftUI
import WidgetKit

@MainActor
final class UsageStore: ObservableObject {
    private static let preferenceKey = "usageMonitoringEnabled"
    private static let consentKey = "usageMonitoringConsentVersion"
    private static let consentVersion = 2
    private static let ringOrderKey = "usageRingOrder"
    @Published private(set) var snapshot: UsageSnapshot = .empty
    @Published private(set) var isRefreshing = false
    @Published private(set) var sharingError = false
    @Published private(set) var isEnabled: Bool
    @Published private(set) var needsConsent: Bool
    @Published private(set) var ringOrder: [UsageService]
    private let defaults: UserDefaults
    private let fetch: @Sendable (UsageService) async -> ServiceUsage
    private let onPublish: @MainActor () -> Void
    private let onSnapshot: @MainActor (UsageSnapshot) -> Void
    private var pollingTask: Task<Void, Never>?
    private var wakeObserver: NSObjectProtocol?
    private var generation = 0
    private let bridge = UsageSnapshotServer()

    init(defaults: UserDefaults = .standard,
         fetch: @escaping @Sendable (UsageService) async -> ServiceUsage = { await UsageClient.fetch($0) },
         onPublish: @escaping @MainActor () -> Void = {
             WidgetCenter.shared.reloadTimelines(ofKind: UsageSnapshot.widgetKind)
         },
         onSnapshot: @escaping @MainActor (UsageSnapshot) -> Void = { _ in }) {
        self.defaults = defaults
        self.fetch = fetch
        self.onPublish = onPublish
        self.onSnapshot = onSnapshot
        // The pre-consent preference is preserved, but cannot authorize this connection method.
        let hasConsent = defaults.integer(forKey: Self.consentKey) == Self.consentVersion
        let resumesMonitoring = hasConsent && defaults.bool(forKey: Self.preferenceKey)
        needsConsent = !resumesMonitoring
        isEnabled = resumesMonitoring
        let savedOrder = defaults.stringArray(forKey: Self.ringOrderKey)?.compactMap(UsageService.init(rawValue:))
        ringOrder = UsageSnapshot.normalizedRingOrder(savedOrder ?? UsageSnapshot.defaultRingOrder)
        snapshot = UsageSnapshot(services: UsageSnapshot.empty.services, ringOrder: ringOrder)
    }

    /// Called only by the explicit enable action beside the connection explanation.
    func enableAfterConsent() {
        defaults.set(Self.consentVersion, forKey: Self.consentKey)
        needsConsent = false
        setEnabled(true)
    }

    func setEnabled(_ enabled: Bool) {
        guard !enabled || !needsConsent, isEnabled != enabled else { return }
        generation += 1
        isEnabled = enabled
        defaults.set(enabled, forKey: Self.preferenceKey)
        if enabled { start() } else { stop() }
    }

    func moveRing(from index: Int, to destination: Int) {
        guard ringOrder.indices.contains(index), ringOrder.indices.contains(destination) else { return }
        var order = ringOrder
        let service = order.remove(at: index)
        order.insert(service, at: destination)
        guard order != ringOrder else { return }
        ringOrder = order
        defaults.set(order.map(\.rawValue), forKey: Self.ringOrderKey)
        snapshot = UsageSnapshot(services: snapshot.services, ringOrder: order)
        publish()
    }

    func startIfEnabled() {
        bridge.start(snapshot: { [weak self] in self?.snapshot ?? .empty }, onStateChange: { [weak self] ready in
            self?.sharingError = !ready
        })
        if isEnabled { start() } else { publish() }
    }

    func refresh() async {
        guard !needsConsent, isEnabled, !isRefreshing else { return }
        isRefreshing = true
        // The first poll may take a while. Monitoring has already been authorized.
        if snapshot.services.allSatisfy({ $0.state == .disabled }) {
            snapshot = UsageSnapshot(services: ringOrder.map { ServiceUsage(service: $0, pending: .refreshing) },
                                     ringOrder: ringOrder)
        }
        let requestGeneration = generation
        defer {
            if generation == requestGeneration {
                isRefreshing = false
                if Task.isCancelled, snapshot.services.allSatisfy({ $0.pending == .refreshing }) {
                    snapshot = UsageSnapshot(services: ringOrder.map { ServiceUsage(service: $0, state: .unavailable) },
                                             ringOrder: ringOrder)
                }
            }
        }
        let selectedServices = ringOrder
        async let first = fetch(selectedServices[0])
        async let second = fetch(selectedServices[1])
        async let third = fetch(selectedServices[2])
        async let fourth = fetch(selectedServices[3])
        let readings = await [first, second, third, fourth]
        guard isEnabled, generation == requestGeneration, !Task.isCancelled else { return }
        snapshot = UsageSnapshot(services: readings.map { reading in
            guard reading.state == .unavailable else { return reading }
            let previous = snapshot.usage(for: reading.service)
            // Preserve the last layout, never a previous wait reason or a fresh timestamp.
            guard !previous.windows.isEmpty else { return reading }
            var result = reading
            result.windows = previous.windows
            result.updatedAt = previous.updatedAt
            return result
        }, ringOrder: ringOrder)
        publish()
    }

    private func start() {
        guard pollingTask == nil else { return }
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in await self?.refresh() }
        }
        pollingTask = Task { [weak self] in
            while !Task.isCancelled {
                guard self != nil else { return }
                await self?.refresh()
                do { try await Task.sleep(for: .seconds(UsageSnapshot.pollIntervalSeconds)) } catch { return }
            }
        }
    }

    private func stopPolling() {
        pollingTask?.cancel()
        pollingTask = nil
        isRefreshing = false
        if let wakeObserver { NSWorkspace.shared.notificationCenter.removeObserver(wakeObserver) }
        wakeObserver = nil
    }

    private func stop() {
        stopPolling()
        snapshot = UsageSnapshot(services: UsageSnapshot.empty.services, ringOrder: ringOrder)
        publish()
    }

    private func publish() {
        onSnapshot(snapshot)
        onPublish()
    }
}
