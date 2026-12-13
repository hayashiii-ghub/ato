import Darwin
import Foundation
import Testing
@testable import UsageRings

struct LegacyAppNameTests {
    private let files = FileManager.default

    @Test func migratesOnlyOnceAndPreservesBundleContents() throws {
        let root = try temporaryDirectory()
        defer { try? files.removeItem(at: root) }
        let old = root.appendingPathComponent("Usage Rings.app")
        let new = root.appendingPathComponent("ato?.app")
        try files.createDirectory(at: old, withIntermediateDirectories: false)
        try Data("original".utf8).write(to: old.appendingPathComponent("marker"))
        #expect(LegacyAppName.migrate(old, applications: [root])?.path == new.path)
        #expect(try Data(contentsOf: new.appendingPathComponent("marker")) == Data("original".utf8))
        #expect(try files.destinationOfSymbolicLink(atPath: old.path) == "ato?.app")
        #expect(try Data(contentsOf: old.appendingPathComponent("marker")) == Data("original".utf8))
        var info = stat()
        #expect(lstat(old.path, &info) == 0)
        #expect(info.st_flags & UInt32(UF_HIDDEN) != 0)
        #expect(lstat(new.path, &info) == 0)
        #expect(info.st_flags & UInt32(UF_HIDDEN) == 0)
        #expect(LegacyAppName.migrate(new, applications: [root]) == nil)
        #expect(LegacyAppName.migrate(old, applications: [root]) == nil)
    }

    @Test func neverOverwritesAnotherCopyOrDanglingLink() throws {
        let root = try temporaryDirectory()
        defer { try? files.removeItem(at: root) }
        let old = root.appendingPathComponent("Usage Rings.app")
        let new = root.appendingPathComponent("ato?.app")
        try files.createDirectory(at: old, withIntermediateDirectories: false)
        try files.createDirectory(at: new, withIntermediateDirectories: false)
        #expect(LegacyAppName.migrate(old, applications: [root]) == nil)
        #expect(files.fileExists(atPath: old.path))
        try files.removeItem(at: new)
        try files.createSymbolicLink(atPath: new.path, withDestinationPath: "missing")
        #expect(LegacyAppName.migrate(old, applications: [root]) == nil)
        #expect(try files.destinationOfSymbolicLink(atPath: new.path) == "missing")
        #expect(files.fileExists(atPath: old.path))
    }

    @Test func preservesCustomNamesBackupsAndSymbolicLinks() throws {
        let root = try temporaryDirectory()
        defer { try? files.removeItem(at: root) }
        let other = root.appendingPathComponent("My Usage Rings.app")
        let backup = root.appendingPathComponent("backup/Usage Rings.app")
        let link = root.appendingPathComponent("Usage Rings.app")
        try files.createDirectory(at: other, withIntermediateDirectories: false)
        try files.createDirectory(at: backup, withIntermediateDirectories: true)
        try files.createSymbolicLink(at: link, withDestinationURL: other)
        for path in [other, backup, link] {
            #expect(LegacyAppName.migrate(path, applications: [root]) == nil)
            #expect(files.fileExists(atPath: path.path))
        }
    }

    private func temporaryDirectory() throws -> URL {
        let url = files.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try files.createDirectory(at: url, withIntermediateDirectories: false)
        return url
    }
}
