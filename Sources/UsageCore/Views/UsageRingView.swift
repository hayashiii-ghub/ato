import SwiftUI

public struct UsageRingView: View {
    @Environment(\.colorScheme) private var scheme
    public let usage: ServiceUsage
    public let date: Date
    public let size: CGFloat
    public let compact: Bool
    private let isWidget: Bool

    public init(usage: ServiceUsage, date: Date, size: CGFloat, compact: Bool = false, isWidget: Bool = false) {
        self.usage = usage
        self.date = date
        self.size = size
        self.compact = compact
        self.isWidget = isWidget
    }

    public var body: some View {
        let values = usage.ringValues(at: date)
        VStack(spacing: 10) {
            ZStack {
                arcs(for: values)
                    .padding(size * 0.055)
                mark(hasReading: values.hasReading)
                    .frame(width: size * 0.57, height: size * 0.57)
            }
            .frame(width: size, height: size)
            if !compact, values != .unknown {
                WidgetUsageReadout(values: values)
                    .frame(width: size)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(usage.service.name)
        .accessibilityValue(accessibleValue(values))
        .accessibilityHint(usage.isFiveHourArcBlocked(at: date) ? "Weekly usage limit reached." : "")
    }

    @ViewBuilder
    private func mark(hasReading: Bool) -> some View {
        let logo = ServiceMark(service: usage.service)
        let color = hasReading ? Color.primary : .secondary
        if isWidget {
            // A translucent template tint can apply the label's opacity twice in dark widgets.
            color.mask { logo.foregroundStyle(.white) }
        } else {
            logo.foregroundStyle(scheme == .dark ? .white.opacity(hasReading ? 0.94 : 0.54) : color)
        }
    }

    @ViewBuilder
    private func arcs(for values: UsageRingValues) -> some View {
        switch values {
        case let .split(top, bottom):
            UsageArc(remaining: top.remaining, fraction: 156.0 / 360, rotation: 192,
                     width: size * 0.09, isWidget: isWidget)
            UsageArc(remaining: bottom.remaining, fraction: 156.0 / 360, rotation: 12,
                     width: size * 0.09, isWidget: isWidget, mirrored: true)
        case let .single(reading):
            UsageArc(remaining: reading.remaining, fraction: 1, rotation: -90, width: size * 0.09, isWidget: isWidget)
        case .unknown:
            UsageArc(remaining: nil, fraction: 1, rotation: -90, width: size * 0.09, isWidget: isWidget)
        }
    }

    private func accessibleValue(_ values: UsageRingValues) -> String {
        func value(_ reading: UsageRingValues.Reading) -> String {
            let remaining = reading.remaining.map { "\(Int($0.rounded())) percent remaining" } ?? "unavailable"
            return "\(reading.title): \(remaining)."
        }
        switch values {
        case let .split(top, bottom):
            return "\(value(top)) \(value(bottom))"
        case let .single(reading):
            return value(reading)
        case .unknown:
            return "Unavailable"
        }
    }
}

public enum UsageLevel {
    case unavailable, critical, low, normal

    public init(remaining: Double?) {
        guard let remaining else {
            self = .unavailable
            return
        }
        self = remaining <= 10 ? .critical : remaining <= 20 ? .low : .normal
    }

    func arcGradient(in scheme: ColorScheme) -> LinearGradient {
        let colors: [Color]
        switch self {
        case .unavailable: colors = [.clear]
        case .critical: colors = [.red.mix(with: .white, by: 0.2), .red, .red.mix(with: .black, by: 0.14)]
        case .low: colors = [.yellow, .yellow.mix(with: .orange, by: 0.24), .orange]
        case .normal:
            colors = scheme == .dark
                ? [Color(red: 0.45, green: 0.93, blue: 0.65), Color(red: 0.25, green: 0.86, blue: 0.51),
                   Color(red: 0.13, green: 0.72, blue: 0.40)]
                : [Color(red: 0.29, green: 0.79, blue: 0.51), Color(red: 0.12, green: 0.71, blue: 0.40),
                   Color(red: 0.06, green: 0.60, blue: 0.33)]
        }
        return LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
    }

    public func textColor(in scheme: ColorScheme) -> Color {
        switch self {
        case .unavailable: .secondary
        case .critical:
            scheme == .dark ? Color(red: 1, green: 0.47, blue: 0.46) : Color(red: 0.72, green: 0.12, blue: 0.14)
        case .low:
            scheme == .dark ? .yellow : Color(red: 0.57, green: 0.32, blue: 0)
        case .normal: .primary
        }
    }
}

private struct UsageArc: View {
    @Environment(\.colorScheme) private var scheme
    let remaining: Double?
    let fraction: CGFloat
    let rotation: Double
    let width: CGFloat
    let isWidget: Bool
    var mirrored = false

    // Rotate the path before stroking so the light falls from the same side on both arcs.
    private func arc(_ progress: CGFloat) -> some Shape {
        Circle().trim(from: 0, to: fraction * progress)
            .rotation(.degrees(rotation))
            .scale(x: mirrored ? -1 : 1, y: 1)
    }

    var body: some View {
        let stroke = StrokeStyle(lineWidth: width, lineCap: .round)
        let track = Color.primary.opacity(remaining == nil ? 0.11 : 0.16)
        ZStack {
            arc(1)
                .stroke(LinearGradient(colors: [track, track.opacity(0.68)], startPoint: .top, endPoint: .bottom),
                        style: stroke)
            if remaining == 0 {
                // A zero-length trimmed path has no round cap. Keep the start visible only for a known zero.
                GeometryReader { frame in
                    let radius = min(frame.size.width, frame.size.height) / 2
                    let angle = rotation * .pi / 180
                    Circle().fill(.red)
                        .frame(width: width, height: width)
                        .position(x: frame.size.width / 2 + radius * cos(angle) * (mirrored ? -1 : 1),
                                  y: frame.size.height / 2 + radius * sin(angle))
                }
            } else if let remaining, remaining > 0 {
                let fill = arc(CGFloat(remaining / 100))
                let level = UsageLevel(remaining: remaining)
                if isWidget && level == .normal {
                    fill.stroke(Color.green, style: stroke)
                } else {
                    fill.stroke(level.arcGradient(in: scheme), style: stroke)
                    fill.stroke(LinearGradient(colors: [.white.opacity(0.52), .white.opacity(0.08)],
                                               startPoint: .top, endPoint: .bottom),
                                style: StrokeStyle(lineWidth: width * 0.13, lineCap: .round))
                        .padding(-width * 0.33)
                }
            }
        }
    }
}

private struct WidgetUsageReadout: View {
    @Environment(\.colorScheme) private var scheme
    let values: UsageRingValues

    var body: some View {
        VStack(spacing: 2) {
            switch values {
            case let .split(top, bottom):
                row(top)
                row(bottom)
            case let .single(reading):
                // Weekly-only plans share the weekly baseline with split rings.
                if reading.widgetMarker == "W" { Color.clear.frame(height: 18) }
                row(reading)
            case .unknown:
                EmptyView()
            }
        }
        .frame(maxWidth: 57)
        .frame(height: 42, alignment: .top)
        .lineLimit(1)
    }

    private func row(_ reading: UsageRingValues.Reading) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 2) {
            Text(reading.widgetMarker)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            Text(reading.remaining.map { "\(Int($0.rounded()))%" } ?? "–")
                .font(.system(size: 13, weight: .semibold))
                .monospacedDigit()
                .foregroundStyle(UsageLevel(remaining: reading.remaining).textColor(in: scheme))
        }
        .minimumScaleFactor(0.78)
        .frame(height: 18)
    }
}

extension UsageRingValues.Reading {
    // The fixed-size widget column fits only a few characters; the host app keeps full titles.
    // Antigravity prefixes a model family ("Gemini · Week") that the ring's mark already shows.
    var widgetMarker: String {
        let name = title.components(separatedBy: " · ").last ?? title
        switch name {
        case "5h": return "5h"
        case UsagePeriod.week.title: return "W"
        case "This month", "Monthly credits": return "M"
        default:
            let parts = name.split(separator: " ")
            guard parts.count == 2, let count = Int(parts[0]) else { return "?" }
            switch parts[1] {
            case "days": return "\(count)d"
            case "hours": return "\(count)h"
            default: return "?"
            }
        }
    }
}
