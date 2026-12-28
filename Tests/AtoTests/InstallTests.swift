import Foundation
import Testing
@testable import AtoApp

struct InstallTests {
    @Test func offerOnlyFromDistributionLocations() {
        let downloads = URL(fileURLWithPath: "/Users/test/Downloads", isDirectory: true)
        func offer(_ path: String, readOnly: Bool = false) -> Bool {
            AppInstallation.needsInstallation(URL(fileURLWithPath: path), downloads: downloads, readOnly: readOnly)
        }
        #expect(offer("/Users/test/Downloads/Demo.app"))
        #expect(offer("/Volumes/Demo/Demo.app", readOnly: true))
        #expect(offer("/private/var/folders/a/AppTranslocation/id/d/Demo.app", readOnly: true))
        #expect(!offer("/Volumes/Work/Demo.app"))
        #expect(!offer("/Volumes/Work/Applications/Demo.app", readOnly: true))
        #expect(!offer("/Applications/Demo.app"))
        #expect(!offer("/Users/test/Applications/Demo.app"))
        #expect(!offer("/Users/test/DownloadsElsewhere/Demo.app"))
        #expect(!offer("/Users/test/project/dist/Demo.app"))
        #expect(!offer("/Users/test/Downloads/tool"))
    }

    @Test func rejectsUnsignedAndMismatchedBundlesWithoutLeavingAnApp() throws {
        let files = FileManager.default
        let temp = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? files.removeItem(at: temp) }
        let source = temp.appendingPathComponent("Source.app")
        let target = temp.appendingPathComponent("Target.app")
        let contents = source.appendingPathComponent("Contents")
        try files.createDirectory(at: contents, withIntermediateDirectories: true)
        let plist = ["CFBundleIdentifier": "test.example", "CFBundlePackageType": "APPL"]
        try PropertyListEncoder().encode(plist).write(to: contents.appendingPathComponent("Info.plist"))
        #expect(throws: AppInstallation.Issue.invalidSource) {
            try AppInstallation.install(from: source, to: target, identifier: "other")
        }
        #expect(throws: AppInstallation.Issue.invalidSignature) {
            try AppInstallation.install(from: source, to: target, identifier: "test.example")
        }
        #expect(!files.fileExists(atPath: target.path))
        try Data("existing".utf8).write(to: target)
        #expect(throws: AppInstallation.Issue.occupied) {
            try AppInstallation.install(from: source, to: target, identifier: "test.example")
        }
        #expect(try String(contentsOf: target, encoding: .utf8) == "existing")
    }
}
