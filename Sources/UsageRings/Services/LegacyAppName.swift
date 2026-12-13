import Darwin
import Foundation
import OSLog

enum LegacyAppName {
    static let previousName = "Usage Rings.app"
    static let currentName = "ato?.app"
    private static let log = Logger(subsystem: "work.hayashigoto.UsageRings", category: "AppName")

    // Sparkle replaces the existing bundle in place. Re-exec before AppKit and
    // Sparkle cache that old path so future updates target the real bundle.
    static func runIfNeeded() {
        let bundle = Bundle.main
        guard bundle.bundleIdentifier == "work.hayashigoto.UsageRings",
              let executable = bundle.executableURL, executable.lastPathComponent == "ato?",
              let app = migrate(bundle.bundleURL, applications: FileManager.default.urls(
                  for: .applicationDirectory, in: [.localDomainMask, .userDomainMask])) else { return }
        let path = app.appendingPathComponent("Contents/MacOS/ato?").path
        path.withCString { target in
            let argv = CommandLine.unsafeArgv
            let original = argv[0]
            argv[0] = UnsafeMutablePointer(mutating: target)
            execv(target, argv)
            argv[0] = original
        }
        log.error("Could not restart ato? at the new path. The previous path remains available.")
    }

    static func migrate(_ source: URL, applications: [URL]) -> URL? {
        let parent = source.deletingLastPathComponent()
        var info = stat()
        guard source.lastPathComponent == previousName,
              applications.contains(where: { $0.standardizedFileURL.path == parent.standardizedFileURL.path }),
              lstat(source.path, &info) == 0, (info.st_mode & S_IFMT) == S_IFDIR else { return nil }

        let destination = parent.appendingPathComponent(currentName, isDirectory: true)
        // Stage a hidden relative link first. Existing status lines and agent
        // hooks use absolute helper paths and may belong to other users.
        let link = parent.appendingPathComponent(".ato-link-" + UUID().uuidString)
        guard symlink(currentName, link.path) == 0 else {
            log.warning("Cannot create a compatibility link. Leaving the installed app in place.")
            return nil
        }
        defer { unlink(link.path) }
        guard lchflags(link.path, UInt32(UF_HIDDEN)) == 0,
              renamex_np(source.path, destination.path, UInt32(RENAME_EXCL)) == 0 else {
            log.warning("Could not rename the installed app without replacing another item.")
            return nil
        }
        guard renamex_np(link.path, source.path, UInt32(RENAME_EXCL)) == 0 else {
            log.error("Could not place the compatibility link.")
            if renamex_np(destination.path, source.path, UInt32(RENAME_EXCL)) == 0 { return nil }
            return destination
        }
        return destination
    }
}
