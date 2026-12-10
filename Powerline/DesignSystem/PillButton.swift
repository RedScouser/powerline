import SwiftUI

/// Кнопки-капсули трьох стилів : primary (біла), secondary (скляна), quiet (текст).
struct PillButtonStyle: ButtonStyle {
    enum Kind: String, CaseIterable, Sendable { case primary, secondary, quiet }

    var kind: Kind
    /// Розтягнути кнопку на всю доступну ширину.
    var fillsWidth = false

    func makeBody(configuration: Configuration) -> some View {
        PillButtonBody(kind: kind, fillsWidth: fillsWidth, configuration: configuration)
    }
}

private struct PillButtonBody: View {
    let kind: PillButtonStyle.Kind
    let fillsWidth: Bool
    let configuration: ButtonStyleConfiguration

    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.forcedInteractionState) private var forced
    @State private var isHovered = false

    var body: some View {
        let state = ResolvedInteraction(forced: forced, hovered: isHovered,
                                        pressed: configuration.isPressed, enabled: isEnabled)
        configuration.label
            .font(Tokens.Fonts.button)
            .lineLimit(1)
            .foregroundStyle(foreground(state))
            .padding(.horizontal, kind == .quiet ? Tokens.Spacing.s : Tokens.Spacing.m + 2)
            .frame(maxWidth: fillsWidth ? .infinity : nil)
            .frame(height: Tokens.Size.buttonHeight)
            .background { background(state) }
            .contentShape(Capsule())
            .scaleEffect(state.isActive ? 0.97 : 1)
            .opacity(state.isDisabled ? 0.4 : 1)
            .animation(Tokens.Motion.quick, value: state.isHovered)
            .animation(Tokens.Motion.quick, value: state.isActive)
            .onHover { isHovered = $0 }
    }

    private func foreground(_ state: ResolvedInteraction) -> Color {
        switch kind {
        case .primary: Tokens.Colors.primaryButtonText
        case .secondary: Tokens.Colors.textPrimary
        case .quiet: state.isHovered ? Tokens.Colors.textPrimary : Tokens.Colors.textSecondary
        }
    }

    @ViewBuilder
    private func background(_ state: ResolvedInteraction) -> some View {
        switch kind {
        case .primary:
            Capsule(style: .continuous)
                .fill(state.isHovered && !state.isActive ? Tokens.Colors.primaryButtonFillHover
                      : Tokens.Colors.primaryButtonFill)
        case .secondary:
            GlassSurface(isHovered: state.isHovered || state.isActive, shape: .capsule)
        case .quiet:
            Color.clear
        }
    }
}

extension ButtonStyle where Self == PillButtonStyle {
    static var primaryPill: PillButtonStyle { PillButtonStyle(kind: .primary) }
    static var secondaryPill: PillButtonStyle { PillButtonStyle(kind: .secondary) }
    static var quietPill: PillButtonStyle { PillButtonStyle(kind: .quiet) }
}
