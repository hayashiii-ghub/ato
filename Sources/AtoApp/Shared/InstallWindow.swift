import AppKit
import SwiftUI

@MainActor
final class InstallWindow: NSObject, NSApplicationDelegate {
    private let name: String
    private let accent: Color
    private let destination: URL
    private var window: NSWindow?

    private init(name: String, accent: Color, destination: URL) {
        self.name = name
        self.accent = accent
        self.destination = destination
    }

    // Run before taking the single-instance lock or starting any app services.
    static func runIfNeeded(name: String, bundleName: String, accent: Color) -> Bool {
        let source = Bundle.main.bundleURL
        let readOnly = try? source.resourceValues(forKeys: [.volumeIsReadOnlyKey]).volumeIsReadOnly
        guard let downloads = FileManager.default.urls(for: .downloadsDirectory, in: .userDomainMask).first,
              AppInstallation.needsInstallation(source, downloads: downloads, readOnly: readOnly == true)
        else { return false }

        let target = URL(fileURLWithPath: "/Applications", isDirectory: true).appendingPathComponent(bundleName)
        let session = InstallWindow(name: name, accent: accent, destination: target)
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        app.delegate = session
        withExtendedLifetime(session) { app.run() }
        return true
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        let view = InstallView(name: name, destination: destination).tint(accent)
        let panel = NSWindow(contentViewController: NSHostingController(rootView: view))
        window = panel
        panel.styleMask = [.titled, .closable, .fullSizeContentView]
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility = .hidden
        panel.isMovableByWindowBackground = true
        panel.isReleasedWhenClosed = false
        panel.title = "Install \(name)"
        panel.center()
        NSApp.activate()
        panel.makeKeyAndOrderFront(nil)
    }

    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
}

private struct InstallView: View {
    let name: String
    let destination: URL
    @State private var busy = false
    @State private var explanation: String?

    private var alreadyInstalled: Bool {
        let userApps = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Applications")
        return [destination, userApps.appendingPathComponent(destination.lastPathComponent)].contains {
            FileManager.default.fileExists(atPath: $0.path)
        }
    }

    var body: some View {
        let occupied = alreadyInstalled
        VStack(spacing: 13) {
            Image(nsImage: NSApplication.shared.applicationIconImage)
                .resizable().frame(width: 80, height: 80)
            FirstRunTitle(title: occupied && !busy ? "\(name) is already installed" : "Install \(name)",
                          detail: explanation ?? (occupied && !busy
                              ? "Open your copy in Applications to check for updates."
                              : "Add to Applications and start setup."))
            if busy {
                ProgressView().controlSize(.small).frame(height: 38)
            } else if occupied || explanation != nil {
                Button("Close") { NSApp.terminate(nil) }.buttonStyle(SettingsActionButton())
            } else {
                Button("Install & Open") { install() }.buttonStyle(SettingsActionButton(primary: true))
            }
        }
        .padding(.horizontal, 20).padding(.top, 28).padding(.bottom, 20)
        .frame(width: PanelLayout.listSize.width).fixedSize(horizontal: false, vertical: true)
    }

    private func install() {
        guard !busy, !alreadyInstalled, let identifier = Bundle.main.bundleIdentifier else { return }
        busy = true
        let source = Bundle.main.bundleURL
        let target = destination
        Task { @MainActor in
            defer { busy = false }
            do {
                try await Task.detached(priority: .userInitiated) {
                    try AppInstallation.install(from: source, to: target, identifier: identifier)
                }.value
            } catch AppInstallation.Issue.occupied {
                explanation = "Another copy is already in Applications. It was left in place."
                return
            } catch is AppInstallation.Issue {
                explanation = "Couldn’t verify this copy. Stop here and check the original download."
                return
            } catch {
                explanation = "Couldn’t copy to Applications. Check write access and available space."
                return
            }
            let config = NSWorkspace.OpenConfiguration()
            config.createsNewApplicationInstance = true
            do {
                _ = try await NSWorkspace.shared.openApplication(at: target, configuration: config)
                NSApp.terminate(nil)
            } catch {
                explanation = "Copied to Applications. Check the macOS message before opening the app yourself."
            }
        }
    }
}
