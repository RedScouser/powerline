import Foundation

/// Мова інтерфейсу. Тексти з сайту оператора (банер «Увага») лишаються як є — українською.
enum AppLanguage: String, CaseIterable, Identifiable, Sendable {
    case uk, en
    var id: String { rawValue }
    var nativeName: String { self == .uk ? "Українська" : "English" }
    var locale: Locale { Locale(identifier: self == .uk ? "uk_UA" : "en_GB") }
}

/// Усі рядки UI українською та англійською. Мову перемикає `Preferences.language`.
enum L10n {
    /// Пишеться лише з головного потоку (`Preferences`); читається з view й форматерів.
    nonisolated(unsafe) static var language: AppLanguage = .uk

    private static func t(_ uk: String, _ en: String) -> String { language == .en ? en : uk }

    // MARK: Стан
    static var powerOn: String { t("Є світло", "Power on") }
    static var powerOff: String { t("Немає світла", "Power off") }
    static var powerPossible: String { t("Можливе відключення", "Possible outage") }
    static var powerUnknown: String { t("Невідомо", "Unknown") }
    /// Коротко для нижньої панелі поповера (повний текст — у головній картці).
    static var powerPossibleShort: String { t("Може зникнути", "May go off") }

    // MARK: Головна картка
    static var nextOutage: String { t("Наступне відключення", "Next outage") }
    static var nextPossible: String { t("Можливе відключення", "Possible outage") }
    static var outageNow: String { t("Світла немає", "Power is off") }
    static var possibleNow: String { t("Зараз можливе відключення", "Possible outage now") }
    static var noOutages: String { t("Відключень не заплановано", "No outages planned") }
    static var noOutagesHint: String { t("У графіку на найближчі дні вільно", "The schedule is clear for the coming days") }
    static var noSchedule: String { t("Графіка ще немає", "No schedule yet") }
    static var noScheduleHint: String {
        t("Оператор ще не опублікував графік на сьогодні.", "The operator hasn't published today's schedule yet.")
    }
    static var notPublished: String { t("ще не опубліковано", "not published yet") }
    static func comesBackIn(_ duration: String) -> String { t("Увімкнуть через \(duration)", "Back on in \(duration)") }
    static func startsIn(_ duration: String) -> String { t("Через \(duration)", "In \(duration)") }
    static func endsIn(_ duration: String) -> String { t("Ще \(duration)", "\(duration) left") }

    // MARK: Таймлайн
    static var today: String { t("Сьогодні", "Today") }
    static var tomorrow: String { t("Завтра", "Tomorrow") }
    static var forecast: String { t("прогноз", "forecast") }
    static func nowAt(_ time: String) -> String { t("Зараз \(time)", "Now \(time)") }
    static var legendOn: String { t("Світло є", "Power on") }
    static var legendOff: String { t("Відключення", "Outage") }
    static var legendPossible: String { t("Можливе", "Possible") }

    // MARK: Черга й регіон
    static var group: String { t("Черга", "Group") }
    static func groupName(_ group: String) -> String { t("Черга \(group)", "Group \(group)") }
    static var chooseGroup: String { t("Оберіть чергу", "Choose your group") }
    static var chooseGroupHint: String {
        t("Номер черги є на сайті оператора за вашою адресою або в рахунку за світло.",
          "Find your group number on the operator's website by your address, or on your electricity bill.")
    }
    static var findGroup: String { t("Дізнатися свою чергу", "Find my group") }
    static var region: String { t("Регіон", "Region") }

    // MARK: Дані
    static var loading: String { t("Завантажую графік…", "Loading the schedule…") }
    static var loadFailed: String { t("Не вдалося завантажити графік", "Couldn't load the schedule") }
    static var refresh: String { t("Оновити", "Refresh") }
    static func staleFetch(_ time: String) -> String {
        t("Немає зв'язку. Показано дані, отримані о \(time).", "No connection. Showing data received at \(time).")
    }
    static func operatorDown(_ stamp: String?) -> String {
        if let stamp {
            t("Сайт оператора зараз не відповідає. Графік від \(stamp).",
              "The operator's website isn't responding. Schedule as of \(stamp).")
        } else {
            t("Сайт оператора зараз не відповідає. Графік може бути застарілим.",
              "The operator's website isn't responding. The schedule may be out of date.")
        }
    }
    static var fallbackSource: String {
        t("Резервне джерело даних: лише сьогодні й завтра.", "Backup data source: today and tomorrow only.")
    }
    static func updatedAt(_ time: String) -> String { t("Оновлено о \(time)", "Updated at \(time)") }

    // MARK: Меню
    static var settingsMenu: String { t("Налаштування…", "Settings…") }
    static var quit: String { t("Вийти з Powerline", "Quit Powerline") }
    static var more: String { t("Ще", "More") }

    // MARK: Налаштування
    static var settingsTitle: String { t("Налаштування Powerline", "Powerline Settings") }
    static var general: String { t("Загальні", "General") }
    static var languageLabel: String { t("Мова", "Language") }
    static var launchAtLogin: String { t("Запускати при вході в систему", "Open at login") }
    static var launchAtLoginHint: String {
        t("Powerline стартує сам після перезавантаження Mac.", "Powerline starts automatically after your Mac restarts.")
    }
    static var loginNeedsApproval: String {
        t("Дозвольте Powerline у Системних параметрах → Елементи входу.",
          "Allow Powerline in System Settings → Login Items.")
    }
    static var showCountdown: String { t("Час до зміни стану в меню-барі", "Time until change in the menu bar") }
    static var location: String { t("Адреса", "Location") }
    static var notifications: String { t("Сповіщення", "Notifications") }
    static var notifyBefore: String { t("Попереджати про відключення", "Warn before outages") }
    static var leadTime: String { t("За скільки", "How early") }
    static func minutes(_ value: Int) -> String { t("за \(value) хв", "\(value) min before") }
    static var notifyPossible: String { t("Також про можливі відключення", "Also for possible outages") }
    static var notifyPowerBack: String { t("Коли світло повернеться", "When power comes back") }
    static var alertStyle: String { t("Вигляд", "Style") }
    static var styleStandard: String { t("Звичайне сповіщення", "Standard notification") }
    static var styleCritical: String { t("Критичне — не зникає", "Critical — stays on screen") }
    static var styleCriticalHint: String {
        t("Вікно поверх усіх програм і на всіх робочих столах, зі звуком. Зникає, лише коли ви його закриєте. Працює навіть у режимі зосередження.",
          "A window above all apps and on every desktop, with a sound. It stays until you close it, even in Focus mode.")
    }
    static var notificationsDenied: String {
        t("Сповіщення для Powerline вимкнені в Системних параметрах.",
          "Notifications for Powerline are turned off in System Settings.")
    }
    static var bannersHint: String {
        t("Зараз macOS показує їх як банери, що зникають за кілька секунд. Оберіть «Попередження» в Системних параметрах або вигляд «Критичне».",
          "macOS currently shows them as banners that disappear after a few seconds. Choose Alerts in System Settings, or use the Critical style.")
    }
    static var openSystemSettings: String { t("Відкрити Системні параметри", "Open System Settings") }
    static var sendTest: String { t("Надіслати тестове", "Send a test") }
    static var about: String { t("Про програму", "About") }
    static var version: String { t("Версія", "Version") }
    static var developer: String { t("Розробник", "Developer") }
    static var updates: String { t("Оновлення", "Updates") }
    static var autoCheckUpdates: String { t("Перевіряти оновлення автоматично", "Check for updates automatically") }
    static var checkNow: String { t("Перевірити зараз", "Check now") }
    static var checking: String { t("Перевіряю…", "Checking…") }
    static var upToDate: String { t("У вас остання версія", "You're up to date") }
    static var updateFailed: String { t("Не вдалося перевірити оновлення", "Couldn't check for updates") }
    static func updateAvailable(_ version: String) -> String {
        t("Доступна версія \(version)", "Version \(version) is available")
    }
    static var download: String { t("Завантажити", "Download") }
    static var skipVersion: String { t("Не нагадувати про цю версію", "Skip this version") }
    static var developerName: String { t("Дмитро Лівшиць", "Dmytro Livshyts") }
    static var madeInUkraine: String { t("Зроблено в Україні", "Made in Ukraine") }
    static var dataSource: String { t("Дані", "Data") }
    static var dataSourceValue: String {
        t("Публічні графіки операторів (ДТЕК та інші), оновлюються кожні 5 хв.",
          "Public operator schedules (DTEK and others), refreshed every 5 minutes.")
    }

    // MARK: Сповіщення
    static func outageIn(_ duration: String) -> String { t("Відключення через \(duration)", "Power off in \(duration)") }
    static func possibleIn(_ duration: String) -> String {
        t("Можливе відключення через \(duration)", "Possible outage in \(duration)")
    }
    static var outageStarting: String { t("Відключення починається", "Power is going off") }
    static var powerBackTitle: String { t("Світло повернулось", "Power is back") }
    static func powerBackBody(_ group: String, next: String?) -> String {
        let base = t("\(groupName(group)) за графіком.", "\(groupName(group)) per schedule.")
        guard let next else { return base }
        return base + " " + t("Наступне відключення: \(next).", "Next outage: \(next).")
    }
    static var testTitle: String { t("Тестове сповіщення", "Test notification") }
    static var testBody: String { t("Так виглядатиме попередження про відключення.", "This is how an outage warning will look.") }
    static var dismiss: String { t("Зрозуміло", "Got it") }

    // MARK: Регіони
    static func regionTitle(id: String, fallback: String) -> String {
        guard let names = regionNames[id] else { return fallback }
        return language == .en ? names.en : names.uk
    }

    static func operatorName(id: String, fallback: String) -> String {
        guard language == .en, let name = operatorNamesEN[id] else { return fallback }
        return name
    }

    private static let regionNames: [String: (uk: String, en: String)] = [
        "dtek-oem": ("Одеса", "Odesa"), "dtek-kem": ("Київ", "Kyiv"), "dtek-krem": ("Київщина", "Kyiv region"),
        "dtek-dnem": ("Дніпро", "Dnipro"), "ztoe": ("Житомир", "Zhytomyr"), "mykolaiv": ("Миколаїв", "Mykolaiv"),
    ]

    private static let operatorNamesEN: [String: String] = [
        "dtek-oem": "DTEK Odesa Electric Networks", "dtek-kem": "DTEK Kyiv Electric Networks",
        "dtek-krem": "DTEK Kyiv Regional Electric Networks", "dtek-dnem": "DTEK Dnipro Electric Networks",
        "ztoe": "Zhytomyroblenergo", "mykolaiv": "Mykolaivoblenergo",
    ]
}

/// Формати часу й тривалості. Завжди київський час, мова — за `L10n.language`.
enum TimeText {
    static func time(_ date: Date, calendar: Calendar = .kyiv) -> String {
        date.formatted(Date.FormatStyle(timeZone: calendar.timeZone).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }

    /// `19:00 – 21:00`; північ у кінці інтервалу пишемо як `24:00`.
    static func interval(_ start: Date, _ end: Date, calendar: Calendar = .kyiv) -> String {
        let endText = calendar.startOfDay(for: end) == end && calendar.isDate(start, inSameDayAs: end - 1)
            ? "24:00" : time(end, calendar: calendar)
        return "\(time(start, calendar: calendar)) – \(endText)"
    }

    /// `1 год 28 хв` / `1 h 28 min`, `менше хвилини` / `less than a minute`.
    static func duration(_ seconds: TimeInterval) -> String {
        let en = L10n.language == .en
        let minutes = Int((seconds / 60).rounded(.up))
        guard minutes >= 1 else { return en ? "less than a minute" : "менше хвилини" }
        let (d, h, m) = en ? ("d", "h", "min") : ("д", "год", "хв")
        let days = minutes / 1440, hours = (minutes % 1440) / 60, mins = minutes % 60
        if days > 0 { return hours > 0 ? "\(days) \(d) \(hours) \(h)" : "\(days) \(d)" }
        if hours > 0 { return mins > 0 ? "\(hours) \(h) \(mins) \(m)" : "\(hours) \(h)" }
        return "\(mins) \(m)"
    }

    /// Компактно для меню-бару: `1:28`, `45хв` / `45m`.
    static func compact(_ seconds: TimeInterval) -> String {
        let en = L10n.language == .en
        let minutes = max(1, Int((seconds / 60).rounded(.up)))
        if minutes < 60 { return "\(minutes)\(en ? "m" : "хв")" }
        if minutes >= 1440 { return "\(minutes / 1440)\(en ? "d" : "д")" }
        return String(format: "%d:%02d", minutes / 60, minutes % 60)
    }

    /// Підпис дня для інтервалу не сьогодні: «завтра», «пт, 12.12».
    static func dayLabel(_ date: Date, now: Date, calendar: Calendar = .kyiv) -> String? {
        if calendar.isDate(date, inSameDayAs: now) { return nil }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(date, inSameDayAs: tomorrow) {
            return L10n.tomorrow
        }
        return date.formatted(Date.FormatStyle(timeZone: calendar.timeZone).locale(L10n.language.locale)
            .weekday(.abbreviated).day(.twoDigits).month(.twoDigits))
    }
}
