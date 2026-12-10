import SwiftUI

@main
struct PowerlineApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    private let model: AppModel

    init() {
        let model = AppModel()
        self.model = model
        if !AppEnvironment.isRunningTests { model.start() }
    }

    var body: some Scene {
        MenuBarExtra(isInserted: .constant(!AppEnvironment.isRunningTests)) {
            PopoverView(model: model)
                .onAppear { model.popoverOpened() }
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)

        Window("Powerline", id: SettingsWindow.id) {
            SettingsView(model: model)
        }
        .windowResizability(.contentSize)
        .defaultLaunchBehavior(.suppressed)
        .restorationBehavior(.disabled)
        .commands { CommandGroup(replacing: .newItem) {} }
    }
}

/// Застосунок живе в меню-барі: закриття вікна налаштувань не має його завершувати.
/// (SwiftUI за замовчуванням завершує застосунок, коли закрито останнє звичайне вікно.)
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { false }
}

enum SettingsWindow {
    static let id = "settings"

    /// Застосунок без Dock-іконки сам не виходить на передній план — активуємо явно.
    @MainActor
    static func open(_ openWindow: OpenWindowAction) {
        openWindow(id: id)
        NSApp.activate()
    }
}

enum AppEnvironment {
    /// Під час тестів застосунок є test host: не ходимо в мережу й не показуємо іконку.
    static let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
}
