import SwiftUI

/// Скляна картка : заливка white@0.05, верхній відблиск, 1px обводка, радіус 18.
/// Активна картка: обводка accent@0.6 + кольорова тінь, радіус 24.
struct GlassCard<Content: View>: View {
    var isActive: Bool = false
    var isHovered: Bool = false
    var accent: Color = Tokens.Colors.accent
    var padding: CGFloat = Tokens.Spacing.cardPadding
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(padding)
            .background(GlassSurface(isActive: isActive, isHovered: isHovered, accent: accent))
    }
}

/// Фон скляної картки окремо, щоб ним могли користуватись кнопки й пікери.
struct GlassSurface: View {
    var isActive: Bool = false
    var isHovered: Bool = false
    var accent: Color = Tokens.Colors.accent
    var shape: GlassShape = .card

    enum GlassShape { case card, capsule }

    @Environment(\.colorSchemeContrast) private var contrast
    private var highContrast: Bool { contrast == .increased }

    var body: some View {
        switch shape {
        case .card:
            surface(RoundedRectangle(cornerRadius: isActive ? Tokens.Radius.cardActive : Tokens.Radius.card,
                                     style: .continuous))
        case .capsule:
            surface(Capsule(style: .continuous))
        }
    }

    private func surface<S: InsettableShape>(_ shape: S) -> some View {
        shape
            .fill(highContrast ? Tokens.Colors.cardFillHighContrast
                  : (isHovered ? Tokens.Colors.cardFillHover : Tokens.Colors.cardFill))
            .overlay(
                shape.fill(
                    LinearGradient(colors: [Tokens.Colors.cardHighlightTop, .clear],
                                   startPoint: .top, endPoint: .center)
                )
            )
            .overlay(
                shape.strokeBorder(
                    isActive ? accent.opacity(highContrast ? 1 : Tokens.Stroke.activeOpacity)
                        : (highContrast ? Tokens.Colors.cardStrokeHighContrast
                           : (isHovered ? Tokens.Colors.cardStrokeHover : Tokens.Colors.cardStroke)),
                    lineWidth: Tokens.Stroke.hairline
                )
            )
            .shadow(color: isActive ? accent.opacity(Tokens.Stroke.activeShadowOpacity) : .clear,
                    radius: Tokens.Stroke.activeShadowRadius)
    }
}
