import AppKit
import Observation
import UserNotifications

/// Доставка нагадувань: системні сповіщення або «критичне» вікно поверх усього.
@MainActor @Observable
final class Notifier {
    enum Permission: Equatable { case unknown, notDetermined, denied, banners, alerts }

    private(set) var permission: Permission = .unknown

    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let panel = CriticalAlertPanel()
    /// Ключі вже надісланих подій → час події; чистимо старші за 2 доби.
    @ObservationIgnored private var sent: [String: Double]
    @ObservationIgnored private let enabled: Bool

    private static let sentKey = "sentNotifications"

    init(defaults: UserDefaults = .standard, enabled: Bool = !AppEnvironment.isRunningTests) {
        self.defaults = defaults
        self.enabled = enabled
        sent = defaults.dictionary(forKey: Self.sentKey) as? [String: Double] ?? [:]
    }

    // MARK: Дозволи

    func refreshPermission() async {
        guard enabled else { return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        permission = switch settings.authorizationStatus {
        case .notDetermined: .notDetermined
        case .denied: .denied
        default: settings.alertStyle == .alert ? .alerts : .banners
        }
    }

    func requestPermissionIfNeeded() async {
        guard enabled else { return }
        await refreshPermission()
        guard permission == .notDetermined else { return }
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        await refreshPermission()
    }

    // MARK: Доставка

    /// Надсилає події, яких ще не було. Повертає надіслані (для тестів і логів).
    @discardableResult
    func deliver(_ events: [OutageEvent], group: String, all outages: [Outage], now: Date,
                 style: Preferences.AlertStyle) -> [OutageEvent] {
        let fresh = events.filter { sent[$0.key] == nil }
        guard !fresh.isEmpty else { return [] }
        for event in fresh {
            sent[event.key] = event.outage.start.timeIntervalSince1970
            let message = Self.message(for: event, group: group, outages: outages, now: now)
            show(message, style: style, kind: event.kind == .powerBack ? .on : event.outage.kind == .off ? .off : .possible)
        }
        let cutoff = now.timeIntervalSince1970 - 2 * 86_400
        sent = sent.filter { $0.value > cutoff }
        defaults.set(sent, forKey: Self.sentKey)
        return fresh
    }

    func sendTest(style: Preferences.AlertStyle) {
        show(Message(title: L10n.testTitle, body: L10n.testBody), style: style, kind: .off)
    }

    struct Message: Equatable {
        var title: String
        var body: String
    }

    static func message(for event: OutageEvent, group: String, outages: [Outage], now: Date) -> Message {
        let outage = event.outage
        switch event.kind {
        case .soon:
            let left = outage.start.timeIntervalSince(now)
            let duration = TimeText.duration(left)
            let title = left < 60 ? L10n.outageStarting
                : outage.kind == .off ? L10n.outageIn(duration) : L10n.possibleIn(duration)
            return Message(title: title,
                           body: "\(L10n.groupName(group)) · \(TimeText.interval(outage.start, outage.end))")
        case .powerBack:
            let next = PowerEngine.status(outages, now: now).next.map { TimeText.interval($0.start, $0.end) }
            return Message(title: L10n.powerBackTitle, body: L10n.powerBackBody(group, next: next))
        }
    }

    private func show(_ message: Message, style: Preferences.AlertStyle, kind: PowerState) {
        guard enabled else { return }
        switch style {
        case .critical:
            panel.show(title: message.title, body: message.body, state: kind)
        case .standard:
            let content = UNMutableNotificationContent()
            content.title = message.title
            content.body = message.body
            content.sound = .default
            content.threadIdentifier = "outages"
            let request = UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
            UNUserNotificationCenter.current().add(request)
        }
    }

    /// Пункт «Сповіщення» для Powerline у Системних параметрах.
    static func openSystemNotificationSettings() {
        let id = Bundle.main.bundleIdentifier ?? ""
        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension?id=\(id)") {
            NSWorkspace.shared.open(url)
        }
    }
}
