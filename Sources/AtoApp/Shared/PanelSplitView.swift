import SwiftUI

struct PanelSplitView<ListContent: View, Detail: View>: View {
    let detailOnLeft: Bool
    let showsDetail: Bool
    @ViewBuilder let list: ListContent
    @ViewBuilder let detail: Detail
    @State private var marker: CGFloat = 112

    var body: some View {
        GeometryReader { space in
            let width = showsDetail ? PanelLayout.listWidth(in: space.size.width) : space.size.width
            // Keep both children mounted so moving the detail doesn't reset the editor.
            ZStack {
                list
                    .coordinateSpace(name: "panel-list")
                    .onPreferenceChange(PreviewMarker.self) { if let y = $0 { marker = y } }
                    .frame(width: width, height: space.size.height)
                    .modifier(ClipPanel())
                    .frame(maxWidth: .infinity, alignment: detailOnLeft ? .trailing : .leading)
                if showsDetail {
                    detail
                        .modifier(DetailEntrance(onLeft: detailOnLeft))
                        .padding(.horizontal, PanelLayout.horizontalInset)
                        .padding(.vertical, 14)
                        .frame(width: max(0, space.size.width - width - PanelLayout.gap), height: space.size.height)
                        .modifier(ClipPanel(marker: marker, pointsRight: detailOnLeft))
                        .frame(maxWidth: .infinity, alignment: detailOnLeft ? .leading : .trailing)
                }
            }.frame(width: space.size.width, height: space.size.height)
        }
    }
}

// Keep AppKit's window frame and the list anchored while the detail settles.
private struct DetailEntrance: ViewModifier {
    let onLeft: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var appeared = false

    func body(content: Content) -> some View {
        content
            .offset(x: appeared || reduceMotion ? 0 : (onLeft ? 6 : -6))
            .opacity(appeared || reduceMotion ? 1 : 0.35)
            .animation(reduceMotion ? nil : .timingCurve(0.2, 0.75, 0.3, 1, duration: 0.16), value: appeared)
            .onAppear { appeared = true }
    }
}

private struct PreviewMarker: PreferenceKey {
    static var defaultValue: CGFloat? { nil }
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) { value = nextValue() ?? value }
}

struct ClipPanel: ViewModifier {
    var marker: CGFloat?
    var pointsRight = false
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.displayScale) private var scale
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = PanelOutline(marker: marker)
        content
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .background {
                // Disabling hit testing on the material lets WindowServer route clicks to the app behind the panel.
                Group {
                    if reduceTransparency {
                        shape.fill(Color(nsColor: .windowBackgroundColor))
                    } else {
                        shape.fill(.regularMaterial)
                    }
                }
                .overlay {
                    let bright = scheme == .light
                    let rim = LinearGradient(colors: [.white.opacity(bright ? 0.95 : 0.27),
                                                       .white.opacity(bright ? 0.18 : 0.04),
                                                       .white.opacity(bright ? 0.55 : 0.10)],
                                             startPoint: .top, endPoint: .bottom)
                    shape.stroke(rim, lineWidth: 3 / scale).clipShape(shape)
                    shape.stroke(.primary.opacity(contrast == .increased ? 0.5 : 0.22), lineWidth: 1 / scale)
                }
                .padding(.leading, marker == nil ? 0 : -8)
                .scaleEffect(x: pointsRight ? -1 : 1, y: 1)
                WindowMoveBackground().clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            }
    }
}

private struct PanelOutline: Shape {
    let marker: CGFloat?

    func path(in rect: CGRect) -> Path {
        let inset = rect.insetBy(dx: 0.5, dy: 0.5)
        guard let marker else {
            return RoundedRectangle(cornerRadius: 22, style: .continuous).path(in: inset)
        }
        let body = CGRect(x: inset.minX + 8, y: inset.minY, width: inset.width - 8, height: inset.height)
        let y = min(body.maxY - 34, max(body.minY + 34, marker))
        var path = Path()
        let x = body.minX
        path.move(to: CGPoint(x: x, y: y + 10))
        path.addCurve(to: CGPoint(x: x - 7, y: y + 1.5),
                      control1: CGPoint(x: x, y: y + 6), control2: CGPoint(x: x - 5, y: y + 4))
        path.addQuadCurve(to: CGPoint(x: x - 7, y: y - 1.5), control: CGPoint(x: x - 8.5, y: y))
        path.addCurve(to: CGPoint(x: x, y: y - 10),
                      control1: CGPoint(x: x - 5, y: y - 4), control2: CGPoint(x: x, y: y - 6))
        path.closeSubpath()
        let panel = RoundedRectangle(cornerRadius: 22, style: .continuous).path(in: body)
        return panel.union(path)
    }
}

extension View {
    func panelRowBackground(active: Bool, hover: Bool, accent: Color) -> some View {
        self
            .background { RowHighlight(active: active, hover: hover, accent: accent) }
            .background {
                if active {
                    GeometryReader { frame in
                        Color.clear.preference(key: PreviewMarker.self, value: frame.frame(in: .named("panel-list")).midY)
                    }
                }
            }
    }
}

private struct RowHighlight: View {
    let active: Bool
    let hover: Bool
    let accent: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        RoundedRectangle(cornerRadius: 10, style: .continuous)
            .fill(active ? accent : Color.primary)
            .opacity(active ? (hover ? 0.18 : 0.12) : (hover ? 0.065 : 0))
            .animation(reduceMotion ? nil : .easeOut(duration: hover ? 0.08 : 0.15), value: hover)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.12), value: active)
    }
}

private struct ScrollFade: Equatable {
    static let length: CGFloat = 12
    var top: CGFloat = 0
    var bottom: CGFloat = 0

    init() {}

    init(_ geometry: ScrollGeometry) {
        let range = max(0, geometry.contentSize.height - geometry.containerSize.height)
        let offset = min(range, max(0, geometry.visibleRect.minY))
        top = min(1, offset / Self.length)
        bottom = min(1, (range - offset) / Self.length)
    }
}

struct PanelScrollView<Content: View>: View {
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var fade = ScrollFade()
    @ViewBuilder var content: () -> Content

    var body: some View {
        GeometryReader { area in
            ScrollView {
                content()
                    .frame(maxWidth: .infinity, minHeight: area.size.height, alignment: .topLeading)
                    .background { WindowMoveBackground() }
            }
            .onScrollGeometryChange(for: ScrollFade.self) { geometry in
                ScrollFade(geometry)
            } action: { _, next in
                fade = next
            }
            .mask {
                let length = min(0.5, ScrollFade.length / max(1, area.size.height))
                let edges = reduceTransparency || contrast == .increased ? ScrollFade() : fade
                LinearGradient(stops: [
                    .init(color: .black.opacity(1 - edges.top), location: 0),
                    .init(color: .black, location: length),
                    .init(color: .black, location: 1 - length),
                    .init(color: .black.opacity(1 - edges.bottom), location: 1)
                ], startPoint: .top, endPoint: .bottom)
            }
        }
    }
}
