import AppKit
import MacWatchCore
import SwiftUI

enum TemperatureDomainIcon {
    static func systemName(for domain: TemperatureDomain) -> String {
        switch domain {
        case .cpu:
            return "cpu"
        case .gpu:
            return "memorychip"
        case .ssd:
            return "internaldrive"
        case .battery:
            return "battery.100"
        case .system:
            return "laptopcomputer"
        case .sensor:
            return "sensor.tag.radiowaves.forward"
        }
    }
}

enum TemperatureThermalPalette {
    static func color(for level: TemperatureThermalLevel, colorScheme: ColorScheme) -> Color {
        switch level {
        case .normal:
            return colorScheme == .dark
                ? Color(red: 0.24, green: 0.82, blue: 0.48)
                : Color(red: 0.11, green: 0.58, blue: 0.30)
        case .warm:
            return colorScheme == .dark
                ? Color(red: 1.00, green: 0.62, blue: 0.22)
                : Color(red: 0.85, green: 0.43, blue: 0.08)
        case .hot:
            return colorScheme == .dark
                ? Color(red: 0.98, green: 0.36, blue: 0.34)
                : Color(red: 0.82, green: 0.20, blue: 0.18)
        }
    }

    static func foregroundColor(
        level: TemperatureThermalLevel?,
        colorScheme: ColorScheme,
        isStale: Bool = false,
        fallback: Color = .primary
    ) -> Color {
        guard let level else {
            return fallback
        }
        let resolved = color(for: level, colorScheme: colorScheme)
        return isStale ? resolved.opacity(0.62) : resolved
    }
}

enum TemperatureSemanticTone: Equatable {
    case healthy
    case warning
    case neutral
}

enum TemperatureSurfaceStyle: Equatable {
    case card
    case prominentBanner
    case popoverRecessedBlur
}

enum TemperatureSurfaceTokens {
    static func subtlePillFill(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.09) : Color.black.opacity(0.055)
    }

    static func tableHeaderFill(for colorScheme: ColorScheme) -> Color {
        colorScheme == .dark ? Color.white.opacity(0.035) : Color.black.opacity(0.03)
    }
}

struct TemperatureStatusBadge: View {
    enum Size: Equatable {
        case compact
        case regular
    }

    @Environment(\.colorScheme) private var colorScheme

    let text: String
    var tone: TemperatureSemanticTone = .neutral
    var size: Size = .compact

    init(text: String, tone: TemperatureSemanticTone = .neutral, size: Size = .compact) {
        self.text = text
        self.tone = tone
        self.size = size
    }

    var body: some View {
        HStack(spacing: contentSpacing) {
            Circle()
                .fill(dotColor)
                .frame(width: dotDiameter, height: dotDiameter)

            Text(text)
                .font(.system(size: fontSize, weight: .medium))
                .foregroundStyle(textColor)
                .lineLimit(1)
        }
        .padding(.horizontal, horizontalPadding)
        .padding(.vertical, verticalPadding)
        .background(backgroundColor, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(borderColor, lineWidth: 1)
        )
    }

    private var contentSpacing: CGFloat {
        switch size {
        case .compact:
            return 5
        case .regular:
            return 6
        }
    }

    private var dotDiameter: CGFloat {
        switch size {
        case .compact:
            return 6
        case .regular:
            return 7
        }
    }

    private var fontSize: CGFloat {
        switch size {
        case .compact:
            return 11
        case .regular:
            return 12
        }
    }

    private var horizontalPadding: CGFloat {
        switch size {
        case .compact:
            return 8
        case .regular:
            return 10
        }
    }

    private var verticalPadding: CGFloat {
        switch size {
        case .compact:
            return 3
        case .regular:
            return 4
        }
    }

    private var dotColor: Color {
        switch tone {
        case .healthy:
            return Color(nsColor: .systemGreen)
        case .warning:
            return Color(nsColor: .systemOrange)
        case .neutral:
            return .secondary
        }
    }

    private var textColor: Color {
        switch tone {
        case .healthy, .warning:
            return .primary
        case .neutral:
            return .secondary
        }
    }

    private var backgroundColor: Color {
        switch tone {
        case .healthy:
            return Color(nsColor: .systemGreen).opacity(0.14)
        case .warning:
            return Color(nsColor: .systemOrange).opacity(colorScheme == .dark ? 0.16 : 0.15)
        case .neutral:
            return TemperatureSurfaceTokens.subtlePillFill(for: colorScheme)
        }
    }

    private var borderColor: Color {
        switch tone {
        case .healthy:
            return Color(nsColor: .systemGreen).opacity(colorScheme == .dark ? 0.24 : 0.28)
        case .warning:
            return Color(nsColor: .systemOrange).opacity(colorScheme == .dark ? 0.26 : 0.30)
        case .neutral:
            return colorScheme == .dark ? Color.white.opacity(0.12) : Color.black.opacity(0.09)
        }
    }
}

private struct PopoverVisualEffectView: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        view.isEmphasized = false
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = .popover
        nsView.blendingMode = .behindWindow
        nsView.state = .active
        nsView.isEmphasized = false
    }
}

private struct TemperatureCardSurfaceModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    let cornerRadius: CGFloat
    let style: TemperatureSurfaceStyle
    let isInteractive: Bool

    @State private var isHovered = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let showsLightCardShadow = style == .card && reduceTransparency == false && colorScheme == .light

        let styled = content
            .background {
                backgroundView(shape: shape)
            }
            .overlay(
                shape.strokeBorder(borderColor, lineWidth: 1)
            )
            .shadow(
                color: showsLightCardShadow ? Color.black.opacity(0.03) : .clear,
                radius: showsLightCardShadow ? 3 : 0,
                x: 0,
                y: showsLightCardShadow ? 1 : 0
            )

        if isInteractive {
            styled
                .onHover { hovering in
                    isHovered = hovering
                }
                .animation(.easeOut(duration: 0.12), value: isHovered)
        } else {
            styled
        }
    }

    @ViewBuilder
    private func backgroundView(shape: RoundedRectangle) -> some View {
        if reduceTransparency {
            shape.fill(Color(nsColor: .controlBackgroundColor))
        } else {
            switch style {
            case .popoverRecessedBlur:
                ZStack {
                    PopoverVisualEffectView()
                    colorScheme == .dark ? Color.black.opacity(0.26) : Color.white.opacity(0.54)
                }
                .clipShape(shape)
            case .card:
                if colorScheme == .dark {
                    shape.fill(Color.white.opacity(isHovered && isInteractive ? 0.085 : 0.055))
                } else {
                    shape.fill(Color.white.opacity(isHovered && isInteractive ? 0.98 : 0.88))
                }
            case .prominentBanner:
                ZStack {
                    shape.fill(.regularMaterial)
                    shape.fill(colorScheme == .dark ? Color.white.opacity(0.03) : Color.white.opacity(0.62))
                }
            }
        }
    }

    private var borderColor: Color {
        if reduceTransparency {
            return Color.primary.opacity((isHovered && isInteractive) ? 0.16 : 0.12)
        }

        switch style {
        case .popoverRecessedBlur:
            return colorScheme == .dark ? Color.white.opacity(0.10) : Color.black.opacity(0.08)
        case .card:
            if colorScheme == .dark {
                return Color.white.opacity(isHovered && isInteractive ? 0.18 : 0.09)
            } else {
                return Color.black.opacity(isHovered && isInteractive ? 0.15 : 0.08)
            }
        case .prominentBanner:
            return colorScheme == .dark ? Color.white.opacity(0.11) : Color.black.opacity(0.09)
        }
    }
}

extension View {
    func temperatureCardSurface(
        cornerRadius: CGFloat = 10,
        style: TemperatureSurfaceStyle,
        isInteractive: Bool = false
    ) -> some View {
        modifier(
            TemperatureCardSurfaceModifier(
                cornerRadius: cornerRadius,
                style: style,
                isInteractive: isInteractive
            )
        )
    }

    func temperatureCardSurface(
        cornerRadius: CGFloat = 10,
        useMaterial: Bool = false,
        isInteractive: Bool = false
    ) -> some View {
        temperatureCardSurface(
            cornerRadius: cornerRadius,
            style: useMaterial ? .prominentBanner : .card,
            isInteractive: isInteractive
        )
    }
}

enum TemperatureUnitTypography {
    enum Segment: Equatable {
        case text(String)
        case unit(String)
    }

    private static let unitTokens: [(token: String, normalized: String)] = [
        ("°C", "°C"),
        ("°F", "°F"),
        ("℃", "°C"),
        ("℉", "°F"),
    ]

    static func segments(in input: String) -> [Segment] {
        guard input.isEmpty == false else {
            return []
        }

        var result: [Segment] = []
        var buffer = ""
        var index = input.startIndex

        while index < input.endIndex {
            let remaining = input[index...]
            if let match = unitTokens.first(where: { remaining.hasPrefix($0.token) }) {
                if buffer.isEmpty == false {
                    result.append(.text(buffer))
                    buffer = ""
                }
                result.append(.unit(match.normalized))
                index = input.index(index, offsetBy: match.token.count)
            } else {
                buffer.append(input[index])
                index = input.index(after: index)
            }
        }

        if buffer.isEmpty == false {
            result.append(.text(buffer))
        }

        return result
    }

    static func unitPointSize(for numberPointSize: CGFloat) -> CGFloat {
        if numberPointSize >= 25 {
            return numberPointSize - 6
        }
        if numberPointSize >= 18 {
            return numberPointSize - 4
        }
        if numberPointSize >= 13 {
            return numberPointSize - 2
        }
        return max(9.5, numberPointSize - 1.5)
    }

    static func menuBarAttributedString(for title: TemperatureDisplayText) -> NSAttributedString {
        let menuBarFontSize = NSFont.menuBarFont(ofSize: 0).pointSize
        let baseSize = menuBarFontSize > 0 ? menuBarFontSize : NSFont.systemFontSize
        let numberFont = NSFont.monospacedDigitSystemFont(ofSize: baseSize, weight: .regular)
        let unitSize = unitPointSize(for: baseSize)
        let unitFont = NSFont.monospacedDigitSystemFont(ofSize: unitSize, weight: .regular)
        let color = title.isStale ? NSColor.secondaryLabelColor : NSColor.labelColor

        let attributed = NSMutableAttributedString()
        for segment in segments(in: title.fullText) {
            switch segment {
            case let .text(str):
                attributed.append(
                    NSAttributedString(
                        string: str,
                        attributes: [
                            .font: numberFont,
                            .foregroundColor: color,
                        ]
                    )
                )
            case let .unit(unitStr):
                attributed.append(
                    NSAttributedString(
                        string: unitStr,
                        attributes: [
                            .font: unitFont,
                            .foregroundColor: color,
                        ]
                    )
                )
            }
        }
        return attributed
    }
}

struct TemperatureStyledText: View {
    let text: String
    let numberSize: CGFloat
    var numberWeight: Font.Weight = .regular
    var numberDesign: Font.Design = .default

    var body: some View {
        composedText
            .monospacedDigit()
    }

    private var composedText: Text {
        let segments = TemperatureUnitTypography.segments(in: text)
        let numberFont = Font.system(size: numberSize, weight: numberWeight, design: numberDesign)
        let unitFont = Font.system(
            size: TemperatureUnitTypography.unitPointSize(for: numberSize),
            weight: numberWeight,
            design: numberDesign
        )

        return segments.reduce(Text("")) { partial, segment in
            switch segment {
            case let .text(str):
                return partial + Text(str).font(numberFont)
            case let .unit(unitStr):
                return partial + Text(unitStr).font(unitFont)
            }
        }
    }
}
