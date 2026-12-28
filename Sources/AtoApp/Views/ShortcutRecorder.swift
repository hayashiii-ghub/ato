import AppKit
import Carbon.HIToolbox
import SwiftUI

struct ShortcutRecorder: View {
    let binding: ShortcutBinding
    let isRecording: Bool
    let actionName: String
    let onBegin: () -> Void
    let onCancel: () -> Void
    let onRecord: (ShortcutBinding) -> Void

    var body: some View {
        ZStack {
            if isRecording {
                Text("Press shortcut…").foregroundStyle(.tint)
            } else {
                ViewThatFits(in: .horizontal) {
                    HStack(spacing: 4) {
                        ForEach(Array(binding.keycaps.enumerated()), id: \.offset) { keycap($0.element) }
                    }
                    .fixedSize()
                    keycap(binding.displayString)
                }
            }
        }
        .frame(minHeight: 26)
        .accessibilityHidden(true)
        // Keep the AppKit responder alive while the prompt replaces the keycaps.
        .overlay {
            ShortcutButton(binding: binding, isRecording: isRecording, actionName: actionName,
                           onBegin: onBegin, onCancel: onCancel, onRecord: onRecord)
        }
    }

    private func keycap(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13, weight: .medium))
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .padding(.horizontal, 6)
            .frame(minWidth: 27, minHeight: 25)
            .background(.primary.opacity(0.06), in: .rect(cornerRadius: 6))
            .overlay { RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.12)) }
    }
}

private struct ShortcutButton: NSViewRepresentable {
    let binding: ShortcutBinding
    let isRecording: Bool
    let actionName: String
    let onBegin: () -> Void
    let onCancel: () -> Void
    let onRecord: (ShortcutBinding) -> Void

    func makeNSView(context: Context) -> ShortcutRecorderButton {
        ShortcutRecorderButton()
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: ShortcutRecorderButton, context: Context) -> CGSize? {
        proposal.replacingUnspecifiedDimensions()
    }

    func updateNSView(_ button: ShortcutRecorderButton, context: Context) {
        button.isEnabled = context.environment.isEnabled
        button.onBegin = onBegin
        button.onCancel = onCancel
        button.onRecord = onRecord
        button.setAccessibilityLabel("\(actionName) shortcut")
        button.setAccessibilityValue(isRecording ? "Recording" : binding.accessibilityString)
        button.toolTip = isRecording ? "Press a shortcut or Esc to cancel." : "Click to change the shortcut."
        if !isRecording { button.stopRecording() }
    }

    static func dismantleNSView(_ button: ShortcutRecorderButton, coordinator: ()) {
        button.cancelRecording()
    }
}

final class ShortcutRecorderButton: NSButton {
    var onBegin: () -> Void = {}
    var onCancel: () -> Void = {}
    var onRecord: (ShortcutBinding) -> Void = { _ in }
    private var isRecording = false
    private var eventMonitor: Any?
    private var windowObservers: [NSObjectProtocol] = []

    init() {
        super.init(frame: .zero)
        title = ""
        isBordered = false
        setButtonType(.momentaryPushIn)
        target = self
        action = #selector(pressed)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var acceptsFirstResponder: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    @objc private func pressed() {
        if isRecording {
            cancelRecording()
        } else {
            // Only the clicked button should listen. SwiftUI may also measure offscreen copies.
            guard window?.makeFirstResponder(self) == true else { return }
            onBegin()
            isRecording = true
            startMonitoring()
        }
    }

    func stopRecording() {
        isRecording = false
        stopMonitoring()
    }

    func cancelRecording() {
        guard isRecording else { return }
        stopRecording()
        onCancel()
    }

    override func resignFirstResponder() -> Bool {
        cancelRecording()
        return super.resignFirstResponder()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil { cancelRecording() }
        super.viewWillMove(toWindow: newWindow)
    }

    override func keyDown(with event: NSEvent) {
        if isRecording {
            record(event)
        } else {
            super.keyDown(with: event)
        }
    }

    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        guard isRecording else { return super.performKeyEquivalent(with: event) }
        record(event)
        return true
    }

    private func startMonitoring() {
        guard let window else { return cancelRecording() }
        // A local monitor receives Command chords before window/menu key
        // equivalents such as Command-W can close Settings.
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.isRecording, event.window === self.window,
                  self.window?.isKeyWindow == true, self.window?.firstResponder === self else { return event }
            self.record(event)
            return nil
        }
        for name in [NSWindow.didResignKeyNotification, NSWindow.willCloseNotification] {
            windowObservers.append(NotificationCenter.default.addObserver(
                forName: name, object: window, queue: .main
            ) { [weak self] _ in
                self?.cancelRecording()
            })
        }
    }

    private func record(_ event: NSEvent) {
        guard !event.isARepeat else { return }
        let binding = ShortcutBinding(event: event)
        if event.keyCode == UInt16(kVK_Escape), binding.modifiers == 0 {
            cancelRecording()
            return
        }
        stopRecording()
        onRecord(binding)
    }

    private func stopMonitoring() {
        if let eventMonitor {
            NSEvent.removeMonitor(eventMonitor)
            self.eventMonitor = nil
        }
        for observer in windowObservers { NotificationCenter.default.removeObserver(observer) }
        windowObservers.removeAll()
    }

    deinit {
        if let eventMonitor { NSEvent.removeMonitor(eventMonitor) }
        for observer in windowObservers { NotificationCenter.default.removeObserver(observer) }
    }
}
