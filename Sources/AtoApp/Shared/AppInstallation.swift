import Foundation
import Security

enum AppInstallation {
    enum Issue: Error, Equatable {
        case invalidSource, invalidSignature, occupied
    }

    static func needsInstallation(_ url: URL, downloads: URL, readOnly: Bool) -> Bool {
        let location = url.standardizedFileURL
        guard location.pathExtension == "app" else { return false }
        let path = location.pathComponents
        if location.deletingLastPathComponent().lastPathComponent == "Applications" { return false }
        return location.deletingLastPathComponent() == downloads.standardizedFileURL ||
            (readOnly && (path.starts(with: ["/", "Volumes"]) || path.contains("AppTranslocation")))
    }

    private static func signature(at url: URL, requirement: SecRequirement? = nil) throws -> SecStaticCode {
        var code: SecStaticCode?
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSCheckNestedCode | kSecCSStrictValidate)
        guard SecStaticCodeCreateWithPath(url as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, flags, requirement) == errSecSuccess
        else { throw Issue.invalidSignature }
        return code
    }

    static func install(from source: URL, to target: URL, identifier: String) throws {
        let files = FileManager.default
        guard source.pathExtension == "app", target.pathExtension == "app",
              try source.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == false,
              Bundle(url: source)?.bundleIdentifier == identifier else { throw Issue.invalidSource }
        if files.fileExists(atPath: target.path) { throw Issue.occupied }

        let original = try signature(at: source)
        var requirement: SecRequirement?
        guard SecCodeCopyDesignatedRequirement(original, [], &requirement) == errSecSuccess, let requirement
        else { throw Issue.invalidSignature }

        let temporary = target.deletingLastPathComponent().appendingPathComponent(".install-\(UUID())", isDirectory: true)
        try files.createDirectory(at: temporary, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
        defer { try? files.removeItem(at: temporary) }
        let staged = temporary.appendingPathComponent(target.lastPathComponent)
        try files.copyItem(at: source, to: staged)
        _ = try signature(at: staged, requirement: requirement)
        // Another install can finish while the copy is being verified.
        guard renamex_np(staged.path, target.path, UInt32(RENAME_EXCL)) == 0 else {
            if errno == EEXIST { throw Issue.occupied }
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
    }
}
