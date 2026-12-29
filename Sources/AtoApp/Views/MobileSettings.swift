import AppKit
import CoreImage.CIFilterBuiltins
import SwiftUI

struct MobileSettings: View {
    @ObservedObject var mobile: MobileAccess
    let canShare: Bool
    @State private var copied = false

    var body: some View {
        PreferenceGroup {
            PreferenceRow("Tailscale", detail: status, compact: mobile.sharing) {
                if mobile.checking && !mobile.sharing {
                    ProgressView().controlSize(.small)
                } else if let error = mobile.error {
                    action(for: error)
                } else if mobile.owner != nil {
                    Image(systemName: "checkmark").foregroundStyle(.green)
                }
            }
            PreferenceSwitch("Mobile access", detail: "Only your Tailscale account.", isOn: Binding(
                get: { mobile.approved != nil },
                set: { $0 ? mobile.enable() : mobile.disable() }
            ))
            .disabled(mobile.approved == nil && (!canShare || mobile.owner == nil || mobile.checking || mobile.error != nil))
        }
        .onAppear { mobile.refresh() }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            mobile.refresh()
        }
        if !canShare {
            SettingsNote("Choose Set Up on the main screen before sharing usage.")
        } else if let error = mobile.error {
            SettingsNote(error.hint, isWarning: mobile.approved != nil || error == .accountChanged)
        } else if let owner = mobile.owner, mobile.sharing {
            address(owner.address)
        } else if mobile.approved == nil {
            SettingsNote("View remaining usage and reset times on your phone while this Mac is awake and ato? is running.")
            if let owner = mobile.owner {
                SettingsNote("Enabling HTTPS records this device name in a public certificate log.\n\(owner.domain)")
            }
        }
    }

    private var status: String {
        if let error = mobile.error { return error.label }
        if let owner = mobile.owner { return owner.login }
        return "Checking…"
    }

    @ViewBuilder private func action(for error: MobileError) -> some View {
        switch error {
        case .missing:
            Link("Get Tailscale", destination: URL(string: "https://tailscale.com/download/mac")!)
                .buttonStyle(SettingsLinkStyle())
        case .https:
            Link("DNS settings", destination: URL(string: "https://login.tailscale.com/admin/dns")!)
                .buttonStyle(SettingsLinkStyle())
        case .disconnected, .signIn:
            Button("Open") { NSWorkspace.shared.open(URL(fileURLWithPath: "/Applications/Tailscale.app")) }
                .buttonStyle(SettingsActionButton())
        default:
            Button("Retry", action: mobile.refresh).buttonStyle(SettingsActionButton())
        }
    }

    private func address(_ address: String) -> some View {
        VStack(spacing: 8) {
            if let code = Self.qr(address) {
                Image(code, scale: 1, label: Text("Scan to open ato? on your phone"))
                    .interpolation(.none).resizable()
                    .frame(width: 116, height: 116).padding(10)
                    .background(.white, in: RoundedRectangle(cornerRadius: 10))
                    .help("Scan with Tailscale connected. In Safari, tap Share → Add to Home Screen.")
            } else {
                Text(address).font(SettingsStyle.note).textSelection(.enabled)
                    .multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            }
            Button {
                NSPasteboard.general.clearContents()
                copied = NSPasteboard.general.setString(address, forType: .string)
            } label: {
                Text(copied ? "Copied" : "Copy URL").font(SettingsStyle.action)
                    .frame(minWidth: 88, minHeight: 24).contentShape(Rectangle())
            }
            .buttonStyle(SettingsLinkStyle())
            .help(Text(verbatim: address))
            .accessibilityValue(Text(verbatim: address))
            .task(id: copied) {
                guard copied else { return }
                try? await Task.sleep(for: .seconds(2))
                copied = false
            }
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity)
    }

    static func qr(_ address: String) -> CGImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(address.utf8)
        filter.correctionLevel = "M"
        guard let output = filter.outputImage else { return nil }
        let enlarged = output.samplingNearest().transformed(by: CGAffineTransform(scaleX: 8, y: 8))
        return CIContext().createCGImage(enlarged, from: enlarged.extent)
    }
}

private extension MobileError {
    var label: String {
        switch self {
        case .missing: "Not installed"
        case .disconnected: "Disconnected"
        case .signIn: "Sign in required"
        case .identity: "No personal account"
        case .https: "HTTPS unavailable"
        case .accountChanged: "Account or device changed"
        case .conflict: "Port in use"
        case .unavailable: "Unable to check status"
        case .serve: "Serve unavailable"
        }
    }

    var hint: String {
        switch self {
        case .missing: "Install Tailscale in Applications and sign in on both devices with the same account."
        case .disconnected, .signIn: "Connect Tailscale on this Mac and your phone with the same account. Then check again."
        case .identity: "Use a Mac owned by an individual Tailscale user. Tagged devices are not supported."
        case .https: "Ask your Tailscale admin to enable MagicDNS and HTTPS. Certificates include your device name in a public log."
        case .accountChanged: "Sharing stopped. Check the new account and device name before enabling Mobile access again."
        case .conflict: "Another service uses port \(MobileOwner.port). Its settings have been preserved."
        case .unavailable: "Check that the Tailscale app is running and up to date."
        case .serve: "Check that your tailnet allows HTTPS and Tailscale Serve, then retry."
        }
    }
}
