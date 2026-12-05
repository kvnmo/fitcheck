import SwiftUI

/// Design tokens for the report look on Liquid Glass: a grouped ground, white
/// content cards with continuous corners, near-black ink and tabular numerals.
/// Glass is kept to the control layer (bars and buttons); content stays opaque.
nonisolated enum Theme {
    // Ink and rules
    static let ink = Color(hex: 0x111111)
    static let secondary = Color(hex: 0x595959)
    static let muted = Color(hex: 0x8A8A8A)
    static let rule = Color(hex: 0xD4D4D4)
    static let paper = Color.white
    /// Grouped background behind the cards.
    static let ground = Color(hex: 0xF2F2F7)

    // Neutral fills
    static let fillMid = Color(hex: 0xBDBDBD)
    static let fillLight = Color(hex: 0xE6E6E6)
    static let bandNeutral = Color(hex: 0xC2C2C2)

    // Scale bands
    static let bandGood = Color(hex: 0x1B64BE)
    static let bandWarn = Color(hex: 0xF2A600)
    static let bandBad = Color(hex: 0xEC4647)
    static let strengthRamp: [Color] = [
        Color(hex: 0xC2C2C2), Color(hex: 0x84B9F3), Color(hex: 0x519CED),
        Color(hex: 0x257DE0), Color(hex: 0x1757AC), Color(hex: 0x0E3D7E),
    ]

    // Deltas
    static let good = Color(hex: 0x006C10)
    static let bad = Color(hex: 0xC62828)

    // Metrics
    static let gutter: CGFloat = 20
    static let hairline: CGFloat = 1
    static let tapTarget: CGFloat = 44
    /// Gap between a card and the screen edge.
    static let cardInset: CGFloat = 8
    static let cardRadius: CGFloat = 24
    static let groupRadius: CGFloat = 22
    static let tileRadius: CGFloat = 16
    static let fieldRadius: CGFloat = 10
}

nonisolated extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: 1
        )
    }
}

extension Font {
    /// 11 pt: axis labels, legends, captions.
    static let caption11 = Font.system(size: 11)
    /// 13 pt: body.
    static let body13 = Font.system(size: 13)
    /// 15 pt semibold: small stat values.
    static let stat15 = Font.system(size: 15, weight: .semibold)
    /// 17 pt semibold: screen titles.
    static let title17 = Font.system(size: 17, weight: .semibold)
    /// 20 pt semibold: stat values.
    static let stat20 = Font.system(size: 20, weight: .semibold)
    /// 26 pt semibold: section hero numbers.
    static let hero26 = Font.system(size: 26, weight: .semibold)
    /// 34 pt semibold: screen hero numbers.
    static let hero34 = Font.system(size: 34, weight: .semibold)
}

extension View {
    /// Base text styling every screen shares.
    func reportStyle() -> some View {
        self
            .font(.body13)
            .monospacedDigit()
            .foregroundStyle(Theme.ink)
            .lineLimit(1)
            .tint(Theme.ink)
    }

    /// Hairline along one edge, drawn inside the view's bounds.
    func rule(_ edge: VerticalEdge, color: Color = Theme.ink) -> some View {
        overlay(alignment: edge == .top ? .top : .bottom) {
            color.frame(height: Theme.hairline)
        }
    }

    /// 1 pt square outline.
    func outlined(_ color: Color = Theme.ink) -> some View {
        overlay { Rectangle().strokeBorder(color, lineWidth: Theme.hairline) }
    }

    /// Opaque content card. `horizontal` is the distance from the screen edge to the content.
    func card(horizontal: CGFloat = Theme.gutter, top: CGFloat = 16, bottom: CGFloat = 16) -> some View {
        self
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, max(0, horizontal - Theme.cardInset))
            .padding(.top, top)
            .padding(.bottom, bottom)
            .background(Theme.paper, in: RoundedRectangle(cornerRadius: Theme.cardRadius, style: .continuous))
            .padding(.horizontal, Theme.cardInset)
    }

    /// Liquid Glass capsule for controls that float over content.
    @ViewBuilder
    func glassCapsule(tint: Color? = nil, interactive: Bool = true) -> some View {
        #if os(visionOS)
        if let tint {
            self.background(tint, in: Capsule())
        } else {
            self.background(.regularMaterial, in: Capsule())
        }
        #else
        self.glassEffect(.regular.tint(tint).interactive(interactive), in: .capsule)
        #endif
    }
}

nonisolated enum Format {
    /// 1650 → "1,650"
    static func int(_ value: Int) -> String {
        value.formatted(.number.locale(Locale(identifier: "en_US")))
    }

    /// 77.3 → "77.3"
    static func one(_ value: Double) -> String {
        String(format: "%.1f", value)
    }

    /// -420 → "▼420", 384 → "▲384". `spaced` adds a gap for large type.
    static func delta(_ value: Int, spaced: Bool = false) -> String {
        let arrow = value > 0 ? "▲" : "▼"
        return arrow + (spaced ? " " : "") + int(abs(value))
    }

    static func deltaColor(_ value: Int) -> Color {
        value > 0 ? Theme.bad : Theme.good
    }
}
