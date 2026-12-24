import Darwin
import Foundation

public struct ClaudeStatuslineCache: Codable, Equatable, Sendable {
    public var usage: ServiceUsage?
    public var responseMarkers: [String]
    public var sessionProgress: [String: SessionProgress]?
    public let version: Int

    public struct SessionProgress: Codable, Equatable, Sendable {
        public let apiDurationMilliseconds: Double
        public let expiresAt: Date
    }

    public func displayText(at date: Date) -> String {
        guard let usage else { return "Claude" }
        let text = usage.windows.compactMap { window in
            usage.remainingPercent(for: window, at: date).map { "\(window.title): \(Int($0.rounded()))% left" }
        }.joined(separator: " · ")
        return text.isEmpty ? "Claude" : text
    }
}

public enum ClaudeStatuslineFile {
    public static func url() -> URL {
        AtoStorage.cacheDirectory().appendingPathComponent("claude-statusline-v1.json")
    }

    // The helper is passive. Neither a missing cache nor a baseline proves a sign-in failure.
    public static func usage(from location: URL = url()) -> ServiceUsage {
        var info = stat()
        guard lstat(location.path, &info) == 0 else {
            if errno == ENOENT { return ServiceUsage(service: .claude, pending: .waitingForHelper) }
            return ServiceUsage(service: .claude, state: .unavailable)
        }
        guard info.st_mode & S_IFMT == S_IFREG, let cache = read(from: location) else {
            return ServiceUsage(service: .claude, state: .unavailable)
        }
        return cache.usage ?? ServiceUsage(service: .claude, pending: .waitingForResponse)
    }

    public static func read(from location: URL = url()) -> ClaudeStatuslineCache? {
        guard let size = try? location.resourceValues(forKeys: [.fileSizeKey]).fileSize,
              size <= 65_536, let data = try? Data(contentsOf: location),
              let cache = try? JSONDecoder().decode(ClaudeStatuslineCache.self, from: data),
              cache.version == 1, cache.responseMarkers.count <= 256,
              (cache.sessionProgress?.count ?? 0) <= 256,
              cache.sessionProgress?.allSatisfy({ entry in
                  entry.key.utf8.count == 64 && entry.key.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
                      && entry.value.apiDurationMilliseconds.isFinite && entry.value.apiDurationMilliseconds >= 0
                      && entry.value.expiresAt.timeIntervalSinceReferenceDate.isFinite
              }) ?? true else { return nil }
        if let usage = cache.usage {
            guard usage.service == .claude, usage.state == .ready,
                  usage.updatedAt?.timeIntervalSinceReferenceDate.isFinite == true,
                  !usage.windows.isEmpty, usage.windows.count <= 2,
                  Set(usage.windows.map(\.id)).count == usage.windows.count,
                  usage.windows.allSatisfy({
                      ["five_hour", "seven_day"].contains($0.id) && $0.usedPercent.isFinite &&
                      (0...100).contains($0.usedPercent) && $0.resetsAt?.timeIntervalSinceReferenceDate.isFinite == true
                  }) else { return nil }
        } else if cache.sessionProgress?.isEmpty != false {
            return nil
        }
        return cache
    }

    @discardableResult
    public static func write(_ input: ClaudeStatuslineInput, to location: URL = url()) throws -> ClaudeStatuslineCache {
        let folder = location.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true,
                                                attributes: [.posixPermissions: 0o700])
        let descriptor = open(location.path + ".lock", O_CREAT | O_RDWR | O_NOFOLLOW, S_IRUSR | S_IWUSR)
        guard descriptor >= 0 else { throw UsageReadError.requestFailed }
        defer { close(descriptor) }
        guard flock(descriptor, LOCK_EX) == 0 else { throw UsageReadError.requestFailed }
        defer { flock(descriptor, LOCK_UN) }
        let previous = read(from: location)
        let observedAt = input.observedAt
        guard observedAt.timeIntervalSinceReferenceDate.isFinite else { throw UsageReadError.invalidResponse }
        let reset = input.usage?.windows.compactMap(\.resetsAt).max() ?? observedAt.addingTimeInterval(24 * 60 * 60)
        var progress = (previous?.sessionProgress ?? [:]).filter { $0.value.expiresAt > observedAt }
        let previousProgress = progress[input.sessionMarker]
        if previousProgress == nil, progress.count == 256, let previous { return previous }
        progress[input.sessionMarker] = ClaudeStatuslineCache.SessionProgress(
            apiDurationMilliseconds: max(previousProgress?.apiDurationMilliseconds ?? 0, input.apiDurationMilliseconds),
            expiresAt: max(previousProgress?.expiresAt ?? reset, reset)
        )
        var markers = previous?.responseMarkers ?? []
        let wasSeen = markers.contains(input.responseMarker)
        if input.usage != nil, !wasSeen { markers = Array((markers + [input.responseMarker]).suffix(256)) }
        let advanced = previousProgress.map { input.apiDurationMilliseconds > $0.apiDurationMilliseconds } ?? false
        // A redraw after cache loss carries no observation time. Only a change in API activity proves freshness.
        var usage = previous?.usage
        if advanced, !wasSeen, let reading = input.usage, let date = reading.updatedAt,
           date >= (usage?.updatedAt ?? .distantPast) {
            usage = reading
        }
        let cache = ClaudeStatuslineCache(usage: usage, responseMarkers: markers, sessionProgress: progress, version: 1)
        if cache == previous { return cache }
        let data = try JSONEncoder().encode(cache)
        guard data.count <= 65_536 else { throw UsageReadError.requestFailed }
        try data.write(to: location, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: location.path)
        return cache
    }
}
