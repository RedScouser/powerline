import AppKit
import SwiftUI

/// «Критичне» нагадування: плаваюче вікно в правому верхньому куті, поверх усіх програм і на всіх
/// робочих столах (зокрема поверх повноекранних), зі звуком. Не забирає фокус і не зникає саме.
@MainActor
final class CriticalAlertPanel {
    private var panel: NSPanel?

    func show(title: String, body: String, state: PowerState) {
        let view = CriticalAlertView(title: title, message: body, state: state) { [weak self] in self?.close() }
        let host = NSHostingView(rootView: view)
        host.frame.size = host.fittingSize

        let panel = panel ?? makePanel()
        panel.contentView = host
        panel.setContentSize(host.fittingSize)
        position(panel)
        panel.orderFrontRegardless()
        self.panel = panel
        NSSound(named: "Glass")?.play()
        NSAccessibility.post(element: panel, notification: .announcementRequested,
                             userInfo: [.announcement: "\(title). \(body)", .priority: NSAccessibilityPriorityLevel.high.rawValue])
    }

    func close() {
        panel?.orderOut(nil)
    }

    private func makePanel() -> NSPanel {
        let panel = KeyablePanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered,
                            defer: true)
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = true
        panel.isMovableByWindowBackground = true
        return panel
    }

    private func position(_ panel: NSPanel) {
        guard let screen = NSScreen.main ?? NSScreen.screens.first else { return }
        let visible = screen.visibleFrame
        let size = panel.frame.size
        panel.setFrameOrigin(NSPoint(x: visible.maxX - size.width - 16, y: visible.maxY - size.height - 12))
    }
}

/// Безрамкове вікно, яке все ж приймає клік і клавішу Return, не активуючи застосунок.
private final class KeyablePanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

struct CriticalAlertView: View {
    var title: String
    var message: String
    var state: PowerState
    var onDismiss: () -> Void

    var body: some View {
        HStack(alignment: .top, spacing: Tokens.Spacing.s) {
            Image(systemName: PowerIcon.symbol(state))
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(PowerIcon.color(state))
                .frame(width: 44, height: 44)
                .background(Circle().fill(PowerIcon.color(state).opacity(0.16)))
            VStack(alignment: .leading, spacing: Tokens.Spacing.xxs) {
                Text(verbatim: title)
                    .font(Tokens.Fonts.bodyStrong)
                    .foregroundStyle(Tokens.Colors.textPrimary)
                Text(verbatim: message)
                    .font(Tokens.Fonts.small)
                    .foregroundStyle(Tokens.Colors.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button(action: onDismiss) { Text(verbatim: L10n.dismiss) }
                    .buttonStyle(PillButtonStyle(kind: .primary))
                    .keyboardShortcut(.defaultAction)
                    .padding(.top, Tokens.Spacing.xs)
            }
            Spacer(minLength: 0)
        }
        .padding(Tokens.Spacing.m)
        .frame(width: 340)
        .background(GlowBackground(base: Tokens.Colors.bgBase.opacity(0.92),
                                   glows: [.init(color: PowerIcon.color(state), center: UnitPoint(x: 0, y: 0),
                                                 radius: 200, opacity: 0.28)]))
        .clipShape(RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: Tokens.Radius.card, style: .continuous)
            .strokeBorder(PowerIcon.color(state).opacity(0.45), lineWidth: 1))
        .environment(\.colorScheme, .dark)
    }
}
