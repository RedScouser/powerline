import AppKit
import SwiftUI

/// Іконка в меню-барі: кольорова блискавка за станом, опційно час до зміни стану.
struct MenuBarLabel: View {
    let model: AppModel

    var body: some View {
        let status = model.status
        let _ = model.prefs.language
        HStack(spacing: 3) {
            Image(nsImage: PowerIcon.menuBarImage(status.state))
            if model.prefs.showsCountdown, let changeAt = status.changeAt {
                Text(verbatim: TimeText.compact(changeAt.timeIntervalSince(model.now)))
                    .monospacedDigit()
            }
        }
        .accessibilityLabel(Text(verbatim: PowerIcon.title(status.state)))
    }
}

enum PowerIcon {
    static func symbol(_ state: PowerState) -> String {
        switch state {
        case .on: "bolt.fill"
        case .off: "bolt.slash.fill"
        case .possible: "bolt.badge.clock.fill"
        case .unknown: "bolt"
        }
    }

    static func title(_ state: PowerState) -> String {
        switch state {
        case .on: L10n.powerOn
        case .off: L10n.powerOff
        case .possible: L10n.powerPossible
        case .unknown: L10n.powerUnknown
        }
    }

    static func color(_ state: PowerState) -> Color {
        switch state {
        case .on: Tokens.Power.on
        case .off: Tokens.Power.off
        case .possible: Tokens.Power.possible
        case .unknown: Tokens.Power.unknown
        }
    }

    /// Кольорова (не template) картинка: MenuBarExtra інакше перефарбовує SF Symbol у монохром.
    /// Невідомий стан лишається template, щоб виглядати як звичайна системна іконка.
    static func menuBarImage(_ state: PowerState) -> NSImage {
        let size = NSImage.SymbolConfiguration(pointSize: 14, weight: .semibold)
        let hex: UInt32? = switch state {
        case .on: Tokens.Power.onHex
        case .off: Tokens.Power.offHex
        case .possible: Tokens.Power.possibleHex
        case .unknown: nil
        }
        let base = NSImage(systemSymbolName: symbol(state), accessibilityDescription: title(state)) ?? NSImage()
        guard let hex else {
            let image = base.withSymbolConfiguration(size) ?? base
            image.isTemplate = true
            return image
        }
        let color = NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                            blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        let image = base.withSymbolConfiguration(size.applying(.init(paletteColors: [color]))) ?? base
        image.isTemplate = false
        return image
    }
}
