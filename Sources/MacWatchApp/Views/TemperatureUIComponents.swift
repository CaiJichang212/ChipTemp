import AppKit
import MacWatchCore
import SwiftUI

enum TemperatureDomainIcon {
    static func systemName(for domain: TemperatureDomain) -> String {
        switch domain {
        case .cpu:
            return "cpu"
        case .gpu:
            return "display"
        case .ssd:
            return "internaldrive"
        case .battery:
            return "battery.100"
        case .system:
            return "fanblades"
        case .sensor:
            return "dot.scope"
        }
    }
}

enum TemperatureSemanticTone: Equatable {
    case healthy
    case warning
    case neutral
}

struct TemperatureStatusBadge: View {
    let text: String
    var tone: TemperatureSemanticTone = .neutral

    init(text: String, tone: TemperatureSemanticTone = .neutral) {
        self.text = text
        self.tone = tone
    }

    var body: some View {
        HStack(spacing: 5) {
            Circle()
                .fill(dotColor)
                .frame(width: 6, height: 6)

            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(textColor)
                .lineLimit(1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .background(backgroundColor, in: Capsule())
        .overlay(
            Capsule()
                .strokeBorder(borderColor, lineWidth: 1)
        )
    }

    private var dotColor: Color {
        switch tone {
        case .healthy:
            return .green
        case .warning:
            return .orange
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
            return .green.opacity(0.12)
        case .warning:
            return .orange.opacity(0.14)
        case .neutral:
            return .primary.opacity(0.06)
        }
    }

    private var borderColor: Color {
        switch tone {
        case .healthy:
            return .green.opacity(0.22)
        case .warning:
            return .orange.opacity(0.24)
        case .neutral:
            return .primary.opacity(0.08)
        }
    }
}

private struct TemperatureCardSurfaceModifier: ViewModifier {
    let cornerRadius: CGFloat
    let useMaterial: Bool
    let isInteractive: Bool

    @State private var isHovered = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        let borderOpacity = (isHovered && isInteractive) ? 0.16 : 0.08

        let styled = content
            .background {
                if useMaterial {
                    shape.fill(.regularMaterial)
                } else {
                    shape.fill(Color(nsColor: .controlBackgroundColor))
                }
            }
            .overlay(
                shape.strokeBorder(Color.primary.opacity(borderOpacity), lineWidth: 1)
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
}

extension View {
    func temperatureCardSurface(
        cornerRadius: CGFloat = 10,
        useMaterial: Bool = false,
        isInteractive: Bool = false
    ) -> some View {
        modifier(
            TemperatureCardSurfaceModifier(
                cornerRadius: cornerRadius,
                useMaterial: useMaterial,
                isInteractive: isInteractive
            )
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
