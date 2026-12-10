import Foundation
import Observation

/// Налаштування користувача, збережені в UserDefaults.
@MainActor @Observable
final class Preferences {
    enum AlertStyle: String, CaseIterable, Identifiable, Sendable {
        /// Системне сповіщення macOS (банер або «попередження» — як налаштовано в системі).
        case standard
        /// Власне вікно поверх усього, зі звуком; зникає лише після закриття.
        case critical
        var id: String { rawValue }
    }

    static let leadTimes = [10, 15, 30, 60]

    var language: AppLanguage { didSet { L10n.language = language; save(language.rawValue, Keys.language) } }
    var showsCountdown: Bool { didSet { save(showsCountdown, Keys.countdown) } }
    var notificationsEnabled: Bool { didSet { save(notificationsEnabled, Keys.notify) } }
    var leadMinutes: Int { didSet { save(leadMinutes, Keys.lead) } }
    var notifyPossible: Bool { didSet { save(notifyPossible, Keys.possible) } }
    var notifyPowerBack: Bool { didSet { save(notifyPowerBack, Keys.powerBack) } }
    var alertStyle: AlertStyle { didSet { save(alertStyle.rawValue, Keys.style) } }

    @ObservationIgnored let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        defaults.register(defaults: [Keys.notify: true, Keys.lead: 30, Keys.possible: false,
                                     Keys.powerBack: false, Keys.countdown: false])
        language = defaults.string(forKey: Keys.language).flatMap(AppLanguage.init) ?? .uk
        showsCountdown = defaults.bool(forKey: Keys.countdown)
        notificationsEnabled = defaults.bool(forKey: Keys.notify)
        let lead = defaults.integer(forKey: Keys.lead)
        leadMinutes = Self.leadTimes.contains(lead) ? lead : 30
        notifyPossible = defaults.bool(forKey: Keys.possible)
        notifyPowerBack = defaults.bool(forKey: Keys.powerBack)
        alertStyle = defaults.string(forKey: Keys.style).flatMap(AlertStyle.init) ?? .standard
        L10n.language = language
    }

    var notificationRules: NotificationRules {
        NotificationRules(enabled: notificationsEnabled, lead: TimeInterval(leadMinutes * 60),
                          possible: notifyPossible, powerBack: notifyPowerBack)
    }

    private func save(_ value: Any, _ key: String) { defaults.set(value, forKey: key) }

    private enum Keys {
        static let language = "language"
        static let countdown = "showsCountdown"
        static let notify = "notificationsEnabled"
        static let lead = "leadMinutes"
        static let possible = "notifyPossible"
        static let powerBack = "notifyPowerBack"
        static let style = "alertStyle"
    }
}
