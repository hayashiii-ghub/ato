import AppKit
import Foundation
import SwiftUI

@main
@MainActor
struct IconAssets {
    private static let root = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()

    static func main() throws {
        var outputs = try webAssets()
        if !CommandLine.arguments.contains("--web-only") {
            outputs += try nativeAssets()
        }
        for (path, data) in outputs {
            let destination = root.appendingPathComponent(path)
            try FileManager.default.createDirectory(at: destination.deletingLastPathComponent(),
                                                    withIntermediateDirectories: true)
            try data.write(to: destination, options: .atomic)
            print(path)
        }
    }

    private static func nativeAssets() throws -> [(String, Data)] {
        let source = try Data(contentsOf: root.appendingPathComponent("Assets/AppIcon.svg"))
        let document = try XMLDocument(data: source)
        guard let svg = document.rootElement(), svg.name == "svg",
              svg.attribute(forName: "viewBox") != nil else {
            throw AssetError.invalidSVG
        }
        let shapes = try ["track", "ring", "question", "dot"].reduce(into: [String: XMLElement]()) { result, id in
            let matches = (svg.children ?? []).compactMap { $0 as? XMLElement }
                .filter { $0.attribute(forName: "id")?.stringValue == id }
            guard matches.count == 1, let shape = matches.first else { throw AssetError.invalidSVG }
            result[id] = shape
        }
        let light = try Palette(scheme: .light)
        let ids = ["track", "ring", "question", "dot"]
        let lightSVG = try svgData(svg, shapes: shapes, ids: ids, palette: light)
        let icon: [String: Any] = [
            // An explicit dark specialization renders a flat fill; dark as the default keeps the system's gradient.
            "fill-specializations": [
                ["value": ["solid": "extended-srgb:0.04314,0.04314,0.05098,1.00000"]],
                ["appearance": "light", "value": ["solid": "extended-srgb:0.94902,0.95294,0.94510,1.00000"]]
            ],
            "groups": [
                nativeGroup("ring", shadow: 0.34, opacity: 1),
                nativeGroup("mark", shadow: 0.42, opacity: 0.9)
            ],
            "supported-platforms": ["squares": ["macOS"]]
        ]
        var metadata = try JSONSerialization.data(withJSONObject: icon, options: [.prettyPrinted, .sortedKeys])
        metadata.append(0x0A)
        return [
            ("Assets/AppIcon.icon/icon.json", metadata),
            ("Assets/AppIcon.png", try png(lightSVG, size: 1024))
        ]
    }

    private static func nativeGroup(_ name: String, shadow: Double, opacity: Double) -> [String: Any] {
        [
            "blend-mode": "normal",
            "shadow": ["kind": "neutral", "opacity": shadow],
            "translucency": ["enabled": false, "value": 0],
            // A native fill override fills stroke interiors; retain SVG paints in appearance-specific layers.
            "layers": [[
                "image-name-specializations": [
                    ["value": "\(name)-dark.svg"],
                    ["appearance": "light", "value": "\(name)-light.svg"]
                ], "name": name, "glass": true, "hidden": false, "opacity": opacity
            ]]
        ]
    }

    private struct RGBA {
        let red, green, blue, alpha: CGFloat

        init(_ color: Color, environment: EnvironmentValues) throws {
            let resolved = color.resolve(in: environment)
            guard let value = NSColor(cgColor: resolved.cgColor)?.usingColorSpace(.sRGB) else {
                throw AssetError.colorResolution
            }
            red = value.redComponent
            green = value.greenComponent
            blue = value.blueComponent
            alpha = value.alphaComponent
        }

        var svgColor: String {
            "rgb(" + [red, green, blue].map { Self.decimal($0 * 255) }.joined(separator: ",") + ")"
        }

        var svgOpacity: String { Self.decimal(alpha) }

        private static func decimal(_ value: CGFloat) -> String {
            String(format: "%.9f", locale: Locale(identifier: "en_US_POSIX"), Double(value))
        }
    }

    private struct Palette {
        let track, ring, mark: RGBA

        init(scheme: ColorScheme) throws {
            var environment = EnvironmentValues()
            environment.colorScheme = scheme
            track = try RGBA(Color.primary.opacity(0.13), environment: environment)
            ring = try RGBA(Color.green, environment: environment)
            mark = try RGBA(Color.primary, environment: environment)
        }

        func color(for id: String) -> RGBA {
            switch id {
            case "track": return track
            case "ring": return ring
            default: return mark
            }
        }
    }

    private static func svgData(_ original: XMLElement, shapes: [String: XMLElement], ids: [String],
                                palette: Palette) throws -> Data {
        let svg = original.copy() as! XMLElement
        for child in svg.children ?? [] { child.detach() }
        set("width", "1024", on: svg)
        set("height", "1024", on: svg)
        for id in ids {
            guard let shape = shapes[id]?.copy() as? XMLElement else { throw AssetError.invalidSVG }
            let color = palette.color(for: id)
            let channel = id == "track" || id == "ring" ? "stroke" : "fill"
            set(channel, color.svgColor, on: shape)
            set(channel + "-opacity", color.svgOpacity, on: shape)
            svg.addChild(shape)
        }
        return XMLDocument(rootElement: svg).xmlData(options: [.nodePrettyPrint])
    }

    private static func set(_ name: String, _ value: String, on element: XMLElement) {
        element.removeAttribute(forName: name)
        element.addAttribute(XMLNode.attribute(withName: name, stringValue: value) as! XMLNode)
    }

    private static func webAssets() throws -> [(String, Data)] {
        // Reuse the two foreground layers. Icon Composer adds the square background separately.
        let light = try webIcon("light")
        let dark = try webIcon("dark")
        let lightSVG = light.xmlData()
        let darkSVG = dark.xmlData()
        let style = XMLElement(name: "style", stringValue: """
            @media (prefers-color-scheme: dark) {
              #track { stroke: \(try color(dark, "//*[@id='track']/@stroke")); }
              #question { fill: \(try color(dark, "//*[@id='question']/@fill")); }
              #green stop:nth-child(1) { stop-color: \(try color(dark, "//*[local-name()='stop'][1]/@stop-color")); }
              #green stop:nth-child(2) { stop-color: \(try color(dark, "//*[local-name()='stop'][2]/@stop-color")); }
              #green stop:nth-child(3) { stop-color: \(try color(dark, "//*[local-name()='stop'][3]/@stop-color")); }
            }
            """)
        guard let svg = light.rootElement() else { throw AssetError.invalidSVG }
        svg.insertChild(style, at: 0)
        return [
            ("site/public/assets/header-light.svg", lightSVG),
            ("site/public/assets/header-dark.svg", darkSVG),
            ("site/public/assets/AppIcon.png", try png(lightSVG, size: 1024)),
            ("site/public/assets/AppIcon-dark.png", try png(darkSVG, size: 1024)),
            ("site/public/assets/apple-touch-icon.png", try png(lightSVG, size: 180, background: .light)),
            ("site/public/assets/apple-touch-icon-dark.png", try png(darkSVG, size: 180, background: .dark)),
            ("site/public/assets/favicon-32.png", try png(lightSVG, size: 32)),
            ("site/public/assets/favicon-32-dark.png", try png(darkSVG, size: 32)),
            ("site/public/assets/favicon.svg", light.xmlData(options: [.nodePrettyPrint])),
            ("site/public/favicon.ico", try ico(lightSVG))
        ]
    }

    private static func color(_ document: XMLDocument, _ xpath: String) throws -> String {
        guard let value = try document.nodes(forXPath: xpath).first?.stringValue else {
            throw AssetError.invalidSVG
        }
        return value
    }

    private static func webIcon(_ appearance: String) throws -> XMLDocument {
        let folder = root.appendingPathComponent("Assets/AppIcon.icon/Assets")
        let ring = try XMLDocument(contentsOf: folder.appendingPathComponent("ring-\(appearance).svg"))
        let mark = try XMLDocument(contentsOf: folder.appendingPathComponent("mark-\(appearance).svg"))
        guard let svg = ring.rootElement(),
              let track = try ring.nodes(forXPath: "//*[local-name()='circle'][1]").first as? XMLElement,
              let question = try mark.nodes(forXPath: "//*[local-name()='path']").first as? XMLElement else {
            throw AssetError.invalidSVG
        }
        // Leave half a pixel of breathing room at 16px while retaining the native proportions.
        set("viewBox", "96 96 832 832", on: svg)
        set("id", "track", on: track)
        set("stroke-opacity", "0.24", on: track)
        set("id", "question", on: question)
        question.detach()
        svg.addChild(question)
        return ring
    }

    private static func png(_ svg: Data, size: Int, background: ColorScheme? = nil) throws -> Data {
        let alpha: CGImageAlphaInfo = background == nil ? .premultipliedLast : .noneSkipLast
        let space = CGColorSpace(name: CGColorSpace.sRGB)!
        guard let image = NSImage(data: svg),
              let context = CGContext(data: nil, width: size, height: size, bitsPerComponent: 8,
                                      bytesPerRow: size * 4, space: space,
                                      bitmapInfo: alpha.rawValue | CGBitmapInfo.byteOrder32Big.rawValue) else {
            throw AssetError.svgRendering
        }
        var bounds = NSRect(x: 0, y: 0, width: size, height: size)
        if let background {
            // The Home Screen can change the backing independently of Safari's color scheme.
            let colors: [CGFloat] = background == .light
                ? [1, 1, 1, 1, 0.91, 0.92, 0.94, 1]
                : [0.20, 0.20, 0.22, 1, 0.075, 0.08, 0.095, 1]
            guard let gradient = CGGradient(colorSpace: space, colorComponents: colors, locations: nil, count: 2)
            else { throw AssetError.pngEncoding }
            context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: bounds.height), end: .zero, options: [])
            // Restore the native margins cropped by webIcon for small favicons.
            let inset = bounds.width * 96 / 1024
            bounds = bounds.insetBy(dx: inset, dy: inset)
        }
        context.interpolationQuality = .high
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        image.draw(in: bounds, from: .zero, operation: background == nil ? .copy : .sourceOver, fraction: 1)
        NSGraphicsContext.restoreGraphicsState()
        guard let result = context.makeImage(),
              let data = NSBitmapImageRep(cgImage: result).representation(using: .png, properties: [:]) else {
            throw AssetError.pngEncoding
        }
        return data
    }

    private static func ico(_ svg: Data) throws -> Data {
        let sizes = [16, 32, 48]
        let images = try sizes.map { try png(svg, size: $0) }
        var data = Data([0, 0, 1, 0, UInt8(sizes.count), 0])
        var offset = 6 + sizes.count * 16
        for (size, image) in zip(sizes, images) {
            data.append(contentsOf: [UInt8(size), UInt8(size), 0, 0, 1, 0, 32, 0])
            append(UInt32(image.count), to: &data)
            append(UInt32(offset), to: &data)
            offset += image.count
        }
        for image in images { data.append(image) }
        return data
    }

    private static func append(_ value: UInt32, to data: inout Data) {
        data.append(contentsOf: (0..<4).map { UInt8(truncatingIfNeeded: value >> ($0 * 8)) })
    }

    private enum AssetError: Error {
        case invalidSVG, colorResolution, svgRendering, pngEncoding
    }
}
