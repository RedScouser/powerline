import SwiftUI

/// Єдине джерело кольорів, відступів, радіусів, шрифтів і анімацій.
/// Базові значення взяті з дизайн-системи Respire (`~/dev/respire`), додано лише кольори стану живлення.
enum Tokens {
    enum Colors {
        static let bgBase = Color(hex: 0x0B0B0E)
        static let bgElevated = Color(hex: 0x141418)

        static let textPrimary = Color.white.opacity(0.95)
        static let textSecondary = Color.white.opacity(0.55)
        static let textTertiary = Color.white.opacity(0.35)

        static let cardFill = Color.white.opacity(0.05)
        static let cardFillHover = Color.white.opacity(0.08)
        static let cardHighlightTop = Color.white.opacity(0.08)
        static let cardStroke = Color.white.opacity(0.09)
        static let cardStrokeHover = Color.white.opacity(0.16)
        static let cardFillHighContrast = Color.white.opacity(0.10)
        static let cardStrokeHighContrast = Color.white.opacity(0.35)
        static let textSecondaryHighContrast = Color.white.opacity(0.78)
        static let track = Color.white.opacity(0.08)
        static let divider = Color.white.opacity(0.08)

        static let primaryButtonFill = Color.white
        static let primaryButtonFillHover = Color.white.opacity(0.88)
        static let primaryButtonText = Color.black

        static let accent = Color(hex: 0xC084FC)
        static let success = Color(hex: 0xA8E05F)
    }

    /// Стан живлення: є світло / немає / можливе відключення / невідомо.
    enum Power {
        static let onHex: UInt32 = 0xA8E05F     // lime (success у Respire)
        static let offHex: UInt32 = 0xFF6B6B    // coral
        static let possibleHex: UInt32 = 0xFFB547 // amber
        static let on = Color(hex: onHex)
        static let off = Color(hex: offHex)
        static let possible = Color(hex: possibleHex)
        static let unknown = Color.white.opacity(0.35)
    }

    /// Палітра Respire (coral, amber, lime, teal, sky, indigo, violet, pink).
    static let palette: [Color] = [
        Color(hex: 0xFF6B6B), Color(hex: 0xFFB547), Color(hex: 0xA8E05F), Color(hex: 0x2DD4BF),
        Color(hex: 0x38BDF8), Color(hex: 0x818CF8), Color(hex: 0xC084FC), Color(hex: 0xF472B6),
    ]

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let s: CGFloat = 12
        static let m: CGFloat = 16
        static let l: CGFloat = 24
        static let xl: CGFloat = 32
        static let cardPadding: CGFloat = 18
    }

    enum Radius {
        static let card: CGFloat = 18
        static let cardActive: CGFloat = 24
        static let small: CGFloat = 10
    }

    enum Stroke {
        static let hairline: CGFloat = 1
        static let activeOpacity: Double = 0.6
        static let activeShadowOpacity: Double = 0.35
        static let activeShadowRadius: CGFloat = 18
    }

    enum Fonts {
        /// Інтервал відключення в поповері (`19:00 – 21:00`).
        static let display = Font.system(size: 42, weight: .bold, design: .rounded).monospacedDigit()
        static let kpi = Font.system(size: 34, weight: .semibold, design: .rounded).monospacedDigit()
        static let title = Font.system(size: 20, weight: .semibold)
        static let body = Font.system(size: 14)
        static let bodyStrong = Font.system(size: 14, weight: .semibold)
        static let small = Font.system(size: 13)
        static let caption = Font.system(size: 11, weight: .medium)
        static let captionTracking: CGFloat = 0.2
        static let axis = Font.system(size: 10, weight: .medium).monospacedDigit()
        static let button = Font.system(size: 14, weight: .semibold)
    }

    enum Size {
        static let buttonHeight: CGFloat = 36
        static let iconButton: CGFloat = 32
        static let popoverWidth: CGFloat = 360
        static let timelineHeight: CGFloat = 14
    }

    enum Motion {
        static let spring = Animation.spring(response: 0.35, dampingFraction: 0.8)
        static let quick = Animation.easeOut(duration: 0.15)
        static let fade = Animation.easeInOut(duration: 0.2)
    }

    enum Glow {
        static let blur: CGFloat = 80
    }
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255,
            opacity: opacity
        )
    }
}

/// Дрібний підпис 11pt medium з трекінгом +0.2 (як у Respire).
struct CaptionText: View {
    var text: String
    var color: Color = Tokens.Colors.textSecondary

    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        Text(verbatim: text)
            .font(Tokens.Fonts.caption)
            .tracking(Tokens.Fonts.captionTracking)
            .foregroundStyle(contrast == .increased ? Tokens.Colors.textSecondaryHighContrast : color)
    }
}
