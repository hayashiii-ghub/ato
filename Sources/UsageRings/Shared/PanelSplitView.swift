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
                        .padding(14)
                        .frame(width: max(0, space.size.width - width - PanelLayout.gap), height: space.size.height)
                        .modifier(ClipPanel(marker: marker, pointsRight: detailOnLeft))
                        .frame(maxWidth: .infinity, alignment: detailOnLeft ? .leading : .trailing)
                }
            }.frame(width: space.size.width, height: space.size.height)
        }
    }
}

private struct PreviewMarker: PreferenceKey {
    static var defaultValue: CGFloat? { nil }
    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) { value = nextValue() ?? value }
}

struct ClipPanel: ViewModifier {
    var marker: CGFloat?
    var pointsRight = false
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        let shape = PanelOutline(marker: marker)
        content
            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
            .background {
                // Disabling hit testing on the material lets WindowServer route clicks to the app behind the panel.
                Group {
                    if reduceTransparency { shape.fill(Color(nsColor: .windowBackgroundColor)) }
                    else if scheme == .light { shape.fill(.background) }
                    else { shape.fill(.regularMaterial) }
                }
                .overlay { shape.stroke(.primary.opacity(contrast == .increased ? 0.35 : 0.15), lineWidth: 1) }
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
            .background(
                (active ? accent : Color.primary)
                    .opacity(active ? (hover ? 0.21 : 0.14) : (hover ? 0.075 : 0)),
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .background {
                if active {
                    GeometryReader { frame in
                        Color.clear.preference(key: PreviewMarker.self, value: frame.frame(in: .named("panel-list")).midY)
                    }
                }
            }
    }
}

struct PanelScrollView<Content: View>: View {
    @ViewBuilder var content: () -> Content

    var body: some View {
        GeometryReader { area in
            ScrollView {
                content()
                    .frame(maxWidth: .infinity, minHeight: area.size.height, alignment: .topLeading)
                    .background { WindowMoveBackground() }
            }
        }
    }
}
