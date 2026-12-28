import Foundation

enum PanelLayout {
    static let gap: CGFloat = 14
    static let horizontalInset: CGFloat = 13
    static let listSize = CGSize(width: 342, height: 400)

    static func size(showsDetail: Bool) -> CGSize {
        guard showsDetail else { return listSize }
        return CGSize(width: listSize.width * 2 + gap, height: listSize.height)
    }

    static func listWidth(in width: CGFloat) -> CGFloat {
        min(listSize.width, (width * 0.49).rounded())
    }

    static func dragHandle(at x: CGFloat, in frame: CGRect, listOffset: CGFloat) -> (pane: Pane, offset: CGFloat) {
        let width = listWidth(in: frame.width)
        if x >= listOffset, x < listOffset + width { return (.list, x - listOffset) }
        let onLeft = listOffset > 0
        return (.detail(onLeft: onLeft), x - (onLeft ? 0 : width + Self.gap))
    }

    struct Placement {
        let frame: CGRect
        var listOffset: CGFloat = 0
        var detailOnLeft: Bool { listOffset > 0 }
    }

    enum Pane {
        case list
        case detail(onLeft: Bool)
    }

    static func placement(at anchor: Anchor, showsDetail: Bool, in visible: CGRect) -> Placement {
        let desired = size(showsDetail: showsDetail)
        let frame = anchor.frame(for: desired, in: visible)
        guard showsDetail else {
            return Placement(frame: frame)
        }

        // Only the pane opposite the drag handle should switch sides.
        let width = listWidth(in: frame.width)
        let gripWidth: CGFloat
        let preferLeft: Bool
        switch anchor.pane {
        case .list:
            gripWidth = width
            preferLeft = false
        case .detail(let onLeft):
            gripWidth = frame.width - width - Self.gap
            preferLeft = onLeft
        }
        let grip = anchor.frame(for: CGSize(width: gripWidth, height: frame.height), in: visible)
        func candidate(detailOnLeft: Bool) -> (placement: Placement, shift: CGFloat) {
            let listOffset = detailOnLeft ? frame.width - width : 0
            let offset: CGFloat = switch anchor.pane {
            case .list: listOffset
            case .detail: detailOnLeft ? 0 : width + Self.gap
            }
            let x = grip.minX - offset
            let rect = Anchor.topLeft(CGPoint(x: x, y: grip.maxY)).frame(for: frame.size, in: visible)
            return (Placement(frame: rect, listOffset: listOffset), abs(rect.minX - x))
        }
        let preferred = candidate(detailOnLeft: preferLeft)
        guard preferred.shift > 0 else { return preferred.placement }
        let other = candidate(detailOnLeft: !preferLeft)
        return other.shift < preferred.shift ? other.placement : preferred.placement
    }

    enum Anchor {
        case menu(CGFloat, bottom: CGFloat? = nil)
        case topLeft(CGPoint, pane: Pane = .list)

        var pane: Pane {
            if case .topLeft(_, let pane) = self { return pane }
            return .list
        }

        func frame(for desired: CGSize, in visible: CGRect) -> CGRect {
            var available = visible
            // An auto-hidden menu bar is not excluded from the screen's visible frame.
            if case .menu(_, let bottom?) = self {
                available.size.height = min(visible.maxY, bottom) - visible.minY
            }
            let bounds = available.insetBy(dx: 8, dy: 6)
            let size = CGSize(width: min(desired.width, bounds.width), height: min(desired.height, bounds.height))
            let x: CGFloat
            let top: CGFloat
            switch self {
            case .menu(let center, _):
                x = center - size.width / 2
                top = available.maxY - 4
            case .topLeft(let origin, _):
                x = origin.x
                top = origin.y
            }
            let left = max(bounds.minX, min(x, bounds.maxX - size.width))
            let bottom = max(bounds.minY, min(top - size.height, visible.maxY - 4 - size.height))
            return CGRect(origin: CGPoint(x: left.rounded(), y: bottom.rounded()), size: size)
        }
    }
}
