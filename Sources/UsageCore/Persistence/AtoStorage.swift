import Darwin
import Foundation

public enum AtoStorage {
    public static func cacheDirectory(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        let paths = ["claude-statusline-v1.json", "gemini-statusline-v1.json"]
        migrate(home: home, parent: "Caches", allowed: Set(paths + paths.map { $0 + ".lock" }))
        return home.appendingPathComponent("Library/Caches/ato", isDirectory: true)
    }

    public static func migrateAgentDirectory(home: URL) {
        migrate(home: home, parent: "Application Support", allowed: ["agent-tools-v1.json", "agent-tools.lock"])
    }

    // Keep the existing lock inodes and timestamps. Never merge directories or move unrelated files.
    private static func migrate(home: URL, parent: String, allowed: Set<String>) {
        let flags = O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC
        let library = open(home.appendingPathComponent("Library").path, flags)
        guard library >= 0 else { return }
        defer { close(library) }
        let folder = openat(library, parent, flags)
        guard folder >= 0 else { return }
        defer { close(folder) }
        let source = "Usage Rings"
        let old = openat(folder, source, flags)
        guard old >= 0 else { return }
        defer { close(old) }
        var info = stat()
        guard fstat(old, &info) == 0, info.st_uid == getuid(),
              let stream = fdopendir(dup(old)) else { return }
        defer { closedir(stream) }
        var found = false
        while let entry = readdir(stream) {
            let name = withUnsafeBytes(of: entry.pointee.d_name) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
            if name == "." || name == ".." { continue }
            var file = stat()
            guard allowed.contains(name), fstatat(old, name, &file, AT_SYMLINK_NOFOLLOW) == 0,
                  file.st_mode & S_IFMT == S_IFREG, file.st_uid == getuid(), file.st_nlink == 1 else { return }
            found = true
        }
        var current = stat()
        guard found, fstatat(folder, source, &current, AT_SYMLINK_NOFOLLOW) == 0,
              current.st_ino == info.st_ino, current.st_dev == info.st_dev else { return }
        _ = renameatx_np(folder, source, folder, "ato", UInt32(RENAME_EXCL))
    }
}
