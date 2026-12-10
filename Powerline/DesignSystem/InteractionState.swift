import SwiftUI

/// Візуальний стан інтерактивного компонента.
/// `forcedInteractionState` дозволяє snapshot-тестам і галереї показати hover / active без миші.
enum InteractionState: String, CaseIterable, Sendable {
    case normal, hover, active, disabled
}

extension EnvironmentValues {
    @Entry var forcedInteractionState: InteractionState? = nil
}

extension View {
    func forcedInteractionState(_ state: InteractionState?) -> some View {
        environment(\.forcedInteractionState, state)
            .disabled(state == .disabled)
    }
}

/// Спільна логіка вибору стану з урахуванням форсованого значення.
struct ResolvedInteraction {
    let isHovered: Bool
    let isActive: Bool
    let isDisabled: Bool

    init(forced: InteractionState?, hovered: Bool, pressed: Bool, enabled: Bool) {
        switch forced {
        case .hover?: (isHovered, isActive, isDisabled) = (true, false, false)
        case .active?: (isHovered, isActive, isDisabled) = (true, true, false)
        case .disabled?: (isHovered, isActive, isDisabled) = (false, false, true)
        case .normal?: (isHovered, isActive, isDisabled) = (false, false, !enabled)
        case nil: (isHovered, isActive, isDisabled) = (hovered && enabled, pressed && enabled, !enabled)
        }
    }
}
