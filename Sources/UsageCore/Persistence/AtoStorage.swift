import Foundation

public enum AtoStorage {
    public static func cacheDirectory(home: URL = FileManager.default.homeDirectoryForCurrentUser) -> URL {
        home.appendingPathComponent("Library/Caches/ato", isDirectory: true)
    }
}
