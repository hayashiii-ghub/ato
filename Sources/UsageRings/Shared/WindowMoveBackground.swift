import SwiftUI

@MainActor
protocol PanelDragHandling: AnyObject {
    func dragHandle(at x: CGFloat) -> (pane: PanelLayout.Pane, offset: CGFloat)
    func drag(_ pane: PanelLayout.Pane, to origin: NSPoint, pointer: NSPoint)
}

struct WindowMoveBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> MoveView { MoveView() }
    func updateNSView(_ view: MoveView, context: Context) {}

    @MainActor
    struct Drag {
        private let pane: PanelLayout.Pane
        private let offset: NSPoint

        init(_ down: NSEvent) {
            let point = down.locationInWindow
            let controller = down.window?.delegate as? PanelDragHandling
            let handle = controller?.dragHandle(at: point.x) ?? (.list, point.x)
            pane = handle.pane
            offset = NSPoint(x: handle.offset, y: point.y)
        }

        func move(_ window: NSWindow, with event: NSEvent) {
            // Queued events can still be relative to the panel's previous origin.
            let point = event.cgEvent?.unflippedLocation ?? window.convertPoint(toScreen: event.locationInWindow)
            let origin = NSPoint(x: point.x - offset.x, y: point.y - offset.y)
            if let controller = window.delegate as? PanelDragHandling {
                controller.drag(pane, to: origin, pointer: point)
            } else {
                window.setFrameOrigin(origin)
            }
        }
    }

    final class MoveView: NSView {
        private var drag: Drag?
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override var mouseDownCanMoveWindow: Bool { false }

        override func mouseDown(with event: NSEvent) { drag = Drag(event) }

        override func mouseDragged(with event: NSEvent) {
            guard let window else { return }
            drag?.move(window, with: event)
        }

        override func mouseUp(with event: NSEvent) { drag = nil }
        override func resetCursorRects() { addCursorRect(bounds, cursor: .openHand) }
    }
}
