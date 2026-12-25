import AppKit
import SwiftUI
import UsageCore

struct UsageAlertLevels: View {
    @Binding var draft: UsageAlertSettings

    var body: some View {
        PreferenceGroup {
            HStack(spacing: 0) {
                level("First alert", value: $draft.first, range: (draft.second + 1)...100)
                Divider()
                level("Second alert", value: $draft.second, range: 1...(draft.first - 1))
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.vertical, 9)
        }
        .help("Mac and AI alerts use the same percentages.")
    }

    private func level(_ title: String, value: Binding<Int>, range: ClosedRange<Int>) -> some View {
        HStack(spacing: 6) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(SettingsStyle.note).foregroundStyle(.secondary)
                Text("\(value.wrappedValue)% left").font(.system(size: 15, weight: .semibold)).monospacedDigit()
            }
            .accessibilityHidden(true)
            Spacer(minLength: 0)
            Stepper(title, value: value, in: range)
                .labelsHidden()
                .accessibilityValue("\(value.wrappedValue)% left")
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 13)
    }
}

struct UsageAlertMessageEditor: View {
    let stage: UsageAlertSettings.Stage
    @ObservedObject var controller: UsageNotificationController
    let close: () -> Void
    @State private var text: String
    @State private var saveFailed = false
    @State private var editMonitor: Any?
    @FocusState private var focused: Bool

    init(stage: UsageAlertSettings.Stage, controller: UsageNotificationController, close: @escaping () -> Void) {
        self.stage = stage
        self.controller = controller
        self.close = close
        _text = State(initialValue: controller.alerts[message: stage])
    }

    private var message: String {
        text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    }

    var body: some View {
        let valid = UsageAlertSettings.validMessage(message)
        VStack(spacing: 10) {
            TextEditor(text: $text)
                .font(.system(size: 14)).lineSpacing(4)
                .scrollContentBackground(.hidden)
                .focused($focused)
                .accessibilityLabel("AI message at \(controller.alerts.threshold(for: stage))% left")
                .overlay(alignment: .topLeading) {
                    if text.isEmpty {
                        Text("Optional message for AI tools")
                            .font(.system(size: 14)).foregroundStyle(.secondary)
                            .padding(.leading, 5).allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, 8).padding(.top, 13)
            if saveFailed || (!valid && message.utf16.count <= UsageAlertSettings.messageLimit) {
                Text(saveFailed ? "Couldn’t save this message." : "Remove tabs or other control characters.")
                    .font(SettingsStyle.note).foregroundStyle(.orange)
            }
            SettingsEditorActions(canSave: valid, cancel: close, save: {
                if controller.saveMessage(message, for: stage) { close() }
                else { saveFailed = true }
            }) {
                Text("\(message.utf16.count) / \(UsageAlertSettings.messageLimit)")
                    .monospacedDigit().font(SettingsStyle.note)
                    .foregroundStyle(valid ? Color.secondary : Color.orange)
            }
            .padding(.horizontal, PanelLayout.horizontalInset)
        }
        .containerRelativeFrame(.vertical) { height, _ in max(180, height - 16) }
        .task {
            // Let the panel finish moving focus off the settings row that just disappeared.
            await Task.yield()
            if !Task.isCancelled { focused = true }
        }
        .onChange(of: focused) {
            stopEditingShortcuts()
            if focused {
                editMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown, handler: Self.handleEditingShortcut)
            }
        }
        .onChange(of: text) { saveFailed = false }
        .onDisappear { stopEditingShortcuts() }
    }

    private func stopEditingShortcuts() {
        if let editMonitor { NSEvent.removeMonitor(editMonitor) }
        editMonitor = nil
    }

    // The accessory app has no Edit menu to forward Command shortcuts to the text view.
    private static func handleEditingShortcut(_ event: NSEvent) -> NSEvent? {
        guard let window = event.window ?? NSApp.keyWindow, window.isKeyWindow,
              let editor = window.firstResponder as? NSTextView, editor.isEditable else { return event }
        let modifiers = event.modifierFlags.intersection([.command, .shift, .control, .option])
        let key = event.charactersIgnoringModifiers?.lowercased()
        if modifiers == [.command, .shift], key == "z" {
            editor.undoManager?.redo()
            return nil
        }
        guard modifiers == .command else { return event }
        switch key {
        case "a": editor.selectAll(nil)
        case "x": editor.cut(nil)
        case "c": editor.copy(nil)
        case "v": editor.pasteAsPlainText(nil)
        case "z": editor.undoManager?.undo()
        default: return event
        }
        return nil
    }
}
