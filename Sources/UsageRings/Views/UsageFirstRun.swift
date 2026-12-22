import SwiftUI
import UsageCore

struct RingStrip: View {
    let snapshot: UsageSnapshot
    let date: Date

    var body: some View {
        HStack(spacing: 5) {
            ForEach(snapshot.ringOrder) { service in
                UsageRingView(usage: snapshot.usage(for: service), date: date, size: 28, compact: true, isWidget: true)
            }
        }
    }
}

struct UsageFirstRun<Mark: View>: View {
    @ObservedObject var store: UsageStore
    let step: Int
    let changeStep: (Int) -> Void
    let finish: () -> Void
    @ViewBuilder var wordmark: () -> Mark
    @State private var exampleDate = Date()

    var body: some View {
        let example = UsageSnapshot.widgetExample(at: exampleDate)
        FirstRunPanel(step: step, accent: UsageDetailsView.accent, skip: finish,
                      back: step > 0 ? { changeStep(step - 1) } : nil,
                      actionTitle: step == 2 ? "Done" : step == 0 && !store.isEnabled ? "Enable" : "Continue",
                      canSkip: step != 2, next: {
                          if step == 0 && !store.isEnabled { store.enableAfterConsent() }
                          if step == 2 { finish() } else { changeStep(step + 1) }
                      }, wordmark: wordmark) {
            if step == 0 {
                RingStrip(snapshot: example, date: exampleDate)
                FirstRunTitle(title: "See what’s left", detail: MonitoringInfo.frequency)
                MonitoringInfo()
            } else {
                FirstRunTitle(title: step == 1 ? "Read your rings" : "Add a widget",
                              detail: step == 1 ? "5 hours on top, the week below. A single limit uses the whole ring." : nil)
                UsageRingsView(snapshot: example, date: exampleDate)
                    .frame(height: 108).padding(8).background(.primary.opacity(0.05), in: .rect(cornerRadius: 14))
                    .accessibilityLabel("Example widget")
                if step == 1 {
                    Text("Example · A red dot means 0% left. An empty track means no current reading.")
                        .font(SettingsStyle.note).foregroundStyle(.secondary).multilineTextAlignment(.center)
                } else {
                    Text("Right-click the desktop → Edit Widgets → ato? → AI Usage")
                        .font(SettingsStyle.body).multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
    }
}

private struct MonitoringInfo: View {
    static let frequency = "Checks signed-in tools every 10 minutes."

    var body: some View {
        PreferenceGroup {
            row("desktopcomputer", "The widget and other apps on this Mac can read usage and reset times.")
            row("lock", "Nothing is sent to the developer.")
        }
        Link(destination: URL(string: "https://github.com/hayashiii-ghub/ato#security-and-data-faq")!) {
            HStack(spacing: 4) {
                Text("Usage & privacy")
                Image(systemName: "arrow.up.right").font(SettingsStyle.caption).accessibilityHidden(true)
            }.foregroundStyle(UsageDetailsView.accent)
        }
        .buttonStyle(SettingsLinkStyle()).font(SettingsStyle.action)
        .padding(.horizontal, 13).frame(maxWidth: .infinity, alignment: .leading)
    }

    private func row(_ symbol: String, _ text: String) -> some View {
        HStack(spacing: 10) {
            Image(systemName: symbol).foregroundStyle(.secondary).frame(width: 18).accessibilityHidden(true)
            Text(text).font(SettingsStyle.body).fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 13).padding(.vertical, 11)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct UsageConsentView: View {
    @ObservedObject var store: UsageStore

    var body: some View {
        SettingsNote(MonitoringInfo.frequency)
        MonitoringInfo()
        HStack {
            Spacer()
            if store.isEnabled {
                Button("Turn Off") { store.setEnabled(false) }.buttonStyle(SettingsActionButton())
            } else {
                Button("Enable", action: store.enableAfterConsent).buttonStyle(SettingsActionButton(primary: true))
            }
        }
        .padding(.horizontal, 6)
    }
}
