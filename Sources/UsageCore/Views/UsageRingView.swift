import SwiftUI

public struct UsageRingView: View {
    public let usage: ServiceUsage
    public let date: Date
    public let size: CGFloat
    public let compact: Bool

    public init(usage: ServiceUsage, date: Date, size: CGFloat, compact: Bool = false) {
        self.usage = usage
        self.date = date
        self.size = size
        self.compact = compact
    }

    public var body: some View {
        let values = usage.ringValues(at: date)
        VStack(spacing: 10) {
            ZStack {
                arcs(for: values)
                    .padding(size * 0.055)
                ServiceMark(service: usage.service)
                    .foregroundStyle(values.hasReading ? .primary : .secondary)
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
    private func arcs(for values: UsageRingValues) -> some View {
        switch values {
        case let .split(top, bottom):
            UsageArc(remaining: top.remaining, fraction: 156.0 / 360, rotation: 192, width: size * 0.09)
            UsageArc(remaining: bottom.remaining, fraction: 156.0 / 360, rotation: 12, width: size * 0.09)
                .scaleEffect(x: -1, y: 1)
        case let .single(reading):
            UsageArc(remaining: reading.remaining, fraction: 1, rotation: -90, width: size * 0.09)
        case .unknown:
            UsageArc(remaining: nil, fraction: 1, rotation: -90, width: size * 0.09)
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

    var arcColor: Color {
        switch self {
        case .unavailable: .clear
        case .critical: .red
        case .low: .yellow
        case .normal: .green
        }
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
    let remaining: Double?
    let fraction: CGFloat
    let rotation: Double
    let width: CGFloat

    var body: some View {
        let stroke = StrokeStyle(lineWidth: width, lineCap: .round)
        ZStack {
            Circle().trim(from: 0, to: fraction)
                .stroke(.primary.opacity(remaining == nil ? 0.10 : 0.14), style: stroke)
            if let remaining, remaining > 0 {
                Circle().trim(from: 0, to: fraction * CGFloat(remaining / 100))
                    .stroke(UsageLevel(remaining: remaining).arcColor, style: stroke)
            }
        }
        .rotationEffect(.degrees(rotation))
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

public struct UsageRingReadout: View {
    private let values: UsageRingValues

    public init(values: UsageRingValues) { self.values = values }

    public var body: some View {
        if values.hasReading {
            VStack(alignment: .trailing, spacing: 2) {
                switch values {
                case let .split(top, bottom):
                    row(top)
                    row(bottom)
                case let .single(reading):
                    if let remaining = reading.remaining {
                        ViewThatFits(in: .horizontal) {
                            row(reading).fixedSize(horizontal: true, vertical: false)
                            VStack(spacing: 0) {
                                percentage(remaining)
                                label(reading.title)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                case .unknown:
                    EmptyView()
                }
            }
            .font(.system(size: 11, weight: .medium))
            .lineLimit(1)
        }
    }

    @ViewBuilder
    private func row(_ reading: UsageRingValues.Reading) -> some View {
        if let remaining = reading.remaining {
            HStack(spacing: 4) {
                label(reading.title)
                percentage(remaining)
                    .layoutPriority(1)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(reading.title)
            .accessibilityValue("\(Int(remaining.rounded())) percent remaining")
        } else {
            Color.clear
                .frame(width: 0, height: 13.2)
                .accessibilityHidden(true)
        }
    }

    private func label(_ title: String) -> some View {
        Text(title)
            .foregroundStyle(.secondary)
            .minimumScaleFactor(0.8)
    }

    private func percentage(_ remaining: Double) -> some View {
        Text("\(Int(remaining.rounded()))%")
            .monospacedDigit()
            .minimumScaleFactor(0.8)
    }
}
