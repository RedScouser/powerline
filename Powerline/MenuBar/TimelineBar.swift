import SwiftUI

/// Смуга доби 00–24: зелене — світло є, кораловий — відключення, бурштинова штриховка — можливе.
/// Минула частина доби приглушена, біла риска — зараз. Наведення курсора підсвічує відрізок
/// і показує його точний час.
struct TimelineBar: View {
    var pieces: [DayPiece]
    /// Частка доби «зараз»; `nil` для інших днів.
    var progress: Double?
    /// Без даних смуга сіра, а не «зелена», щоб не обіцяти світло, якого графік не гарантує.
    var hasData = true

    @Environment(\.timelineHoverPreview) private var hoverPreview
    @State private var hovered: DayPiece?
    @State private var width: CGFloat = 0
    @State private var labelWidth: CGFloat = 0

    init(pieces: [DayPiece], progress: Double?, hasData: Bool = true, hovered: DayPiece? = nil) {
        self.pieces = pieces
        self.progress = progress
        self.hasData = hasData
        _hovered = State(initialValue: hovered)  // для snapshot-тестів
    }

    var body: some View {
        VStack(spacing: 6) {
            Canvas { context, size in
                draw(in: &context, size: size)
            }
            .frame(height: Tokens.Size.timelineHeight)
            .overlay(alignment: .leading) { nowMarker }
            .overlay(alignment: .topLeading) { tooltip }
            axis
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        // Ціль наведення — уся смуга разом з підписами годин, щоб не треба було цілитись у 14 pt.
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            switch phase {
            case .active(let point): hovered = piece(at: point.x)
            case .ended: hovered = nil
            }
        }
        .animation(Tokens.Motion.quick, value: hovered)
        .onAppear {
            // Для скріншотів: показати підказку для відрізка, що містить заданий час (лише на «сьогодні»).
            guard let hoverPreview, progress != nil, hovered == nil else { return }
            var transaction = Transaction()
            transaction.disablesAnimations = true
            withTransaction(transaction) {
                hovered = pieces.first { $0.start <= hoverPreview && hoverPreview < $0.end }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: accessibilityText))
    }

    private func piece(at x: CGFloat) -> DayPiece? {
        guard hasData, width > 0 else { return nil }
        let fraction = min(max(x / width, 0), 0.9999)
        return pieces.first { $0.from <= fraction && fraction < $0.to }
    }

    // MARK: Малювання

    private func draw(in context: inout GraphicsContext, size: CGSize) {
        let bar = Path(roundedRect: CGRect(origin: .zero, size: size), cornerRadius: size.height / 2)
        context.clip(to: bar)
        guard hasData else {
            context.fill(bar, with: .color(Tokens.Colors.track))
            return
        }
        for piece in pieces {
            let rect = rect(piece, size)
            switch piece.state {
            case .off:
                context.fill(Path(rect), with: .color(Tokens.Power.off))
            case .possible:
                context.fill(Path(rect), with: .color(Tokens.Power.possible.opacity(0.35)))
                var stripes = context
                stripes.clip(to: Path(rect))
                var path = Path()
                var x = rect.minX - size.height
                while x < rect.maxX {
                    path.move(to: CGPoint(x: x, y: size.height))
                    path.addLine(to: CGPoint(x: x + size.height, y: 0))
                    x += 5
                }
                stripes.stroke(path, with: .color(Tokens.Power.possible), lineWidth: 2)
            case .on, .unknown:
                context.fill(Path(rect), with: .color(Tokens.Power.on.opacity(0.85)))
            }
        }
        // Тонкі розділювачі між сусідніми відрізками, щоб короткі інтервали читались.
        for piece in pieces where piece.from > 0 {
            context.fill(Path(CGRect(x: size.width * piece.from - 0.5, y: 0, width: 1, height: size.height)),
                         with: .color(Tokens.Colors.bgBase.opacity(0.5)))
        }
        if let progress {
            context.fill(Path(CGRect(x: 0, y: 0, width: size.width * progress, height: size.height)),
                         with: .color(Tokens.Colors.bgBase.opacity(0.45)))
        }
        // Наведений відрізок: решта приглушується, сам він — у світлій рамці.
        if let hovered {
            for piece in pieces where piece != hovered {
                context.fill(Path(rect(piece, size)), with: .color(Tokens.Colors.bgBase.opacity(0.45)))
            }
            let highlight = rect(hovered, size).insetBy(dx: 0.75, dy: 0.75)
            context.stroke(Path(roundedRect: highlight, cornerRadius: min(highlight.height / 2, 4)),
                           with: .color(.white.opacity(0.9)), lineWidth: 1.5)
        }
    }

    private func rect(_ piece: DayPiece, _ size: CGSize) -> CGRect {
        CGRect(x: size.width * piece.from, y: 0, width: size.width * (piece.to - piece.from), height: size.height)
    }

    // MARK: Шари поверх

    @ViewBuilder
    private var tooltip: some View {
        if let hovered {
            let center = width * (hovered.from + hovered.to) / 2
            let x = min(max(center - labelWidth / 2, 0), max(width - labelWidth, 0))
            HStack(spacing: 6) {
                Circle().fill(color(hovered.state)).frame(width: 7, height: 7)
                Text(verbatim: Self.title(hovered.state))
                    .foregroundStyle(Tokens.Colors.textSecondary)
                Text(verbatim: TimeText.interval(hovered.start, hovered.end))
                    .foregroundStyle(Tokens.Colors.textPrimary)
                    .monospacedDigit()
                Text(verbatim: TimeText.duration(hovered.end.timeIntervalSince(hovered.start)))
                    .foregroundStyle(Tokens.Colors.textTertiary)
            }
            .font(Tokens.Fonts.caption)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, Tokens.Spacing.xs)
            .frame(height: 24)
            .background(Capsule().fill(Tokens.Colors.bgElevated))
            .overlay(Capsule().strokeBorder(Tokens.Colors.cardStrokeHover, lineWidth: 1))
            .shadow(color: .black.opacity(0.4), radius: 6, y: 2)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { labelWidth = $0 }
            .offset(x: x, y: -30)
            .allowsHitTesting(false)
            .transition(.opacity)
        }
    }

    @ViewBuilder
    private var nowMarker: some View {
        if let progress {
            GeometryReader { proxy in
                Capsule()
                    .fill(Color.white)
                    .frame(width: 2.5, height: Tokens.Size.timelineHeight + 8)
                    .shadow(color: .black.opacity(0.5), radius: 2)
                    .position(x: proxy.size.width * progress, y: proxy.size.height / 2)
            }
            .allowsHitTesting(false)
        }
    }

    private var axis: some View {
        HStack(spacing: 0) {
            ForEach(Array(stride(from: 0, through: 24, by: 3)), id: \.self) { hour in
                if hour > 0 { Spacer(minLength: 0) }
                Text(verbatim: String(format: "%02d", hour))
                    .font(Tokens.Fonts.axis)
                    .foregroundStyle(Tokens.Colors.textTertiary)
            }
        }
    }

    // MARK: Тексти

    static func title(_ state: PowerState) -> String {
        switch state {
        case .off: L10n.legendOff
        case .possible: L10n.legendPossible
        case .on, .unknown: L10n.legendOn
        }
    }

    private func color(_ state: PowerState) -> Color {
        switch state {
        case .off: Tokens.Power.off
        case .possible: Tokens.Power.possible
        case .on, .unknown: Tokens.Power.on
        }
    }

    /// VoiceOver зачитує всі відрізки: «Відключення 14:30 – 18:30, Світло є 18:30 – 01:00…».
    private var accessibilityText: String {
        guard hasData else { return L10n.notPublished }
        return pieces.map { "\(Self.title($0.state)) \(TimeText.interval($0.start, $0.end))" }
            .joined(separator: ", ")
    }
}

/// Легенда кольорів таймлайну.
struct TimelineLegend: View {
    var body: some View {
        HStack(spacing: Tokens.Spacing.s) {
            item(Tokens.Power.on, L10n.legendOn)
            item(Tokens.Power.off, L10n.legendOff)
            item(Tokens.Power.possible, L10n.legendPossible)
            Spacer(minLength: 0)
        }
    }

    private func item(_ color: Color, _ title: String) -> some View {
        HStack(spacing: 5) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(verbatim: title)
                .font(Tokens.Fonts.caption)
                .foregroundStyle(Tokens.Colors.textSecondary)
        }
    }
}

extension EnvironmentValues {
    /// Час, відрізок якого таймлайн «сьогодні» одразу показує наведеним (для скріншотів у README).
    @Entry var timelineHoverPreview: Date?
}
