import SwiftUI

/// Глибокий фон із 2–3 великими радіальними світіннями акцентних кольорів .
struct GlowBackground: View {
    struct Glow: Hashable {
        var color: Color
        /// Центр у частках розміру контейнера.
        var center: UnitPoint
        var radius: CGFloat
        var opacity: Double
    }

    var base: Color = Tokens.Colors.bgBase
    var glows: [Glow] = GlowBackground.defaultGlows

    static let defaultGlows: [Glow] = [
        Glow(color: Tokens.palette[6], center: UnitPoint(x: 0.15, y: 0.1), radius: 600, opacity: 0.28),
        Glow(color: Tokens.palette[0], center: UnitPoint(x: 0.9, y: 0.95), radius: 520, opacity: 0.20),
        Glow(color: Tokens.palette[4], center: UnitPoint(x: 0.85, y: 0.05), radius: 420, opacity: 0.18),
    ]

    var body: some View {
        GeometryReader { proxy in
            ZStack {
                base
                ForEach(glows, id: \.self) { glow in
                    Circle()
                        .fill(
                            RadialGradient(colors: [glow.color.opacity(glow.opacity), .clear],
                                           center: .center, startRadius: 0, endRadius: glow.radius)
                        )
                        .frame(width: glow.radius * 2, height: glow.radius * 2)
                        .position(x: proxy.size.width * glow.center.x, y: proxy.size.height * glow.center.y)
                        .blur(radius: Tokens.Glow.blur)
                }
            }
            .frame(width: proxy.size.width, height: proxy.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
