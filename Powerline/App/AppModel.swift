import AppKit
import Observation

/// Стан застосунку: вибір регіону й черги, завантажений графік, поточний час, оновлення, нагадування.
@MainActor @Observable
final class AppModel {
    /// Фіди перезбираються кожні ~5 хв, тож частіше питати немає сенсу.
    static let refreshInterval: TimeInterval = 300
    /// Після невдалої спроби — швидший повтор, щоб відновитись одразу, як з'явиться мережа.
    static let retryInterval: TimeInterval = 60
    /// Перелік регіонів майже не змінюється.
    static let regionsInterval: TimeInterval = 3600

    /// Попередження над нижньою панеллю поповера.
    enum DataWarning: Equatable {
        case offline(Date), operatorDown(String?), fallback
    }

    var regionID: String {
        didSet {
            guard regionID != oldValue else { return }
            defaults.set(regionID, forKey: Keys.region)
            schedule = client.cachedSchedule(regionID: regionID)
            lastSuccess = client.cacheDate(regionID: regionID)
            lastError = nil
            group = defaults.string(forKey: Keys.group(regionID))
            if started { Task { await refresh() } }
        }
    }

    var group: String? {
        didSet {
            defaults.set(group, forKey: Keys.group(regionID))
            if group != oldValue { evaluateNotifications() }
        }
    }

    let prefs: Preferences
    let notifier: Notifier
    let updates: UpdateChecker
    let loginItem = LoginItemService()

    private(set) var regions: [Region]
    private(set) var schedule: Schedule?
    private(set) var lastSuccess: Date?
    private(set) var lastError: String?
    private(set) var isRefreshing = false
    private(set) var now = Date()

    @ObservationIgnored private let client: FeedClient
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private var started = false
    /// Під час оновлення прийшов новий запит (напр., змінили регіон) — повторити одразу після.
    @ObservationIgnored private var refreshAgain = false
    @ObservationIgnored private var lastAttempt: Date?
    @ObservationIgnored private var regionsFetchedAt: Date?

    init(client: FeedClient = FeedClient(), defaults: UserDefaults = .standard,
         prefs: Preferences? = nil, notifier: Notifier? = nil, updates: UpdateChecker? = nil) {
        self.client = client
        self.defaults = defaults
        self.prefs = prefs ?? Preferences(defaults: defaults)
        self.notifier = notifier ?? Notifier(defaults: defaults)
        self.updates = updates ?? UpdateChecker(defaults: defaults)
        let regionID = defaults.string(forKey: Keys.region) ?? Region.defaultID
        self.regionID = regionID
        group = defaults.string(forKey: Keys.group(regionID))
        regions = client.cachedRegions() ?? Region.known
        schedule = client.cachedSchedule(regionID: regionID)
        lastSuccess = client.cacheDate(regionID: regionID)
    }

    // MARK: Похідні значення

    var region: Region {
        regions.first { $0.id == regionID } ?? Region.known.first { $0.id == regionID }
            ?? Region(id: regionID, title: regionID, operatorName: regionID, groups: Region.dtekGroups)
    }

    /// Черги з графіка (точніші), інакше з index.json.
    var groups: [String] {
        if let schedule, schedule.regionID == regionID, !schedule.groups.isEmpty { return schedule.groups }
        return region.groups
    }

    var outages: [Outage] {
        guard let group, let schedule, schedule.regionID == regionID else { return [] }
        return schedule.outages[group] ?? []
    }

    var status: PowerStatus {
        guard group != nil, schedule?.regionID == regionID else { return .unknown }
        let status = PowerEngine.status(outages, now: now)
        // Порожній графік без даних на сьогодні — це «невідомо», а не «світло є».
        if status.state == .on, status.next == nil, !hasData(on: now) { return .unknown }
        return status
    }

    var dataWarning: DataWarning? {
        guard let schedule, schedule.regionID == regionID else { return nil }
        if lastError != nil, let lastSuccess { return .offline(lastSuccess) }
        if !schedule.sourceOK { return .operatorDown(schedule.sourceUpdatedAt) }
        if schedule.origin == .fallback { return .fallback }
        return nil
    }

    /// Чи опубліковано графік на цю добу для обраної черги. Якщо ні, «усе зелене» вводило б в оману.
    ///
    /// Вважаємо опублікованим, якщо інтервали є в нашій черзі або хоча б у половини всіх черг.
    /// Друге — бо черга без жодного відключення за день теж буває. А от кілька черг з даними
    /// не означають, що день готовий для всіх: у Києві на завтра часто є прогноз лише для черг x.2.
    func hasData(on day: Date) -> Bool {
        guard let schedule, schedule.regionID == regionID else { return false }
        let calendar = Calendar.kyiv
        let start = calendar.startOfDay(for: day)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return false }
        func covers(_ list: [Outage]) -> Bool { list.contains { $0.end > start && $0.start < end } }
        if let group, let own = schedule.outages[group], covers(own) { return true }
        let withData = schedule.outages.values.filter(covers).count
        return withData > 0 && withData * 2 >= schedule.outages.count
    }

    var siteURL: URL {
        schedule?.sourceURL ?? URL(string: "https://www.dtek-oem.com.ua/ua/shutdowns")!
    }

    // MARK: Життєвий цикл

    func start() {
        guard !started else { return }
        started = true
        enableLoginItemOnFirstLaunch()
        Task { await refreshLoop() }
        Task { await clockLoop() }
        Task { await updateLoop() }
        if prefs.notificationsEnabled, prefs.alertStyle == .standard {
            Task { await notifier.requestPermissionIfNeeded() }
        }
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.tick()
                // Мережа після пробудження з'являється не одразу; невдачу підхопить швидкий повтор.
                Task {
                    try? await Task.sleep(for: .seconds(3))
                    await self?.refresh()
                }
            }
        }
    }

    /// Викликається при відкритті поповера: оновлює, якщо дані старші за хвилину.
    func popoverOpened() {
        tick()
        if let lastSuccess, lastError == nil, Date().timeIntervalSince(lastSuccess) < 60 { return }
        Task { await refresh() }
    }

    func refresh() async {
        if isRefreshing {
            refreshAgain = true
            return
        }
        isRefreshing = true
        defer { isRefreshing = false }
        repeat {
            refreshAgain = false
            await fetchOnce()
        } while refreshAgain
        tick()
    }

    private func fetchOnce() async {
        let requested = region
        lastAttempt = Date()
        let needsRegions = regionsFetchedAt.map { Date().timeIntervalSince($0) > Self.regionsInterval } ?? true
        async let regionsResult = needsRegions ? try? client.regions() : nil
        do {
            let fresh = try await client.schedule(for: requested)
            if requested.id == regionID {
                schedule = fresh
                lastSuccess = Date()
                lastError = nil
            }
        } catch {
            if requested.id == regionID { lastError = error.localizedDescription }
        }
        if let fetched = await regionsResult, !fetched.isEmpty {
            regions = fetched
            regionsFetchedAt = Date()
        }
    }

    /// Оновлює «зараз» і перевіряє, чи не час нагадати.
    func tick() {
        now = Date()
        evaluateNotifications()
    }

    func evaluateNotifications() {
        guard started, let group, schedule?.regionID == regionID else { return }
        let events = NotificationPlanner.due(outages, now: now, rules: prefs.notificationRules,
                                             scope: "\(regionID)/\(group)")
        notifier.deliver(events, group: group, all: outages, now: now, style: prefs.alertStyle)
    }

    /// Перевіряє кожні 30 с, чи пора оновлюватись: звичайно раз на 5 хв, після збою — щохвилини.
    /// Так оновлення, запущені ззовні (пробудження, поповер), не збивають розклад.
    private func refreshLoop() async {
        while !Task.isCancelled {
            let interval = lastError == nil ? Self.refreshInterval : Self.retryInterval
            if lastAttempt.map({ Date().timeIntervalSince($0) >= interval }) ?? true {
                await refresh()
            }
            try? await Task.sleep(for: .seconds(30))
        }
    }

    /// Перевірка нових версій: при запуску й далі раз на 12 год (`checkIfDue` сам стежить за інтервалом).
    private func updateLoop() async {
        while !Task.isCancelled {
            await updates.checkIfDue()
            try? await Task.sleep(for: .seconds(3600))
        }
    }

    /// Тік на початку кожної хвилини, щоб іконка й нагадування спрацьовували точно в момент зміни.
    private func clockLoop() async {
        while !Task.isCancelled {
            let seconds = 60 - Date().timeIntervalSince1970.truncatingRemainder(dividingBy: 60)
            try? await Task.sleep(for: .seconds(seconds + 0.05))
            tick()
        }
    }

    /// Автозапуск вмикаємо сам один раз — лише для встановленої копії, не для збірки з `build/`.
    private func enableLoginItemOnFirstLaunch() {
        guard !defaults.bool(forKey: Keys.loginConfigured),
              Bundle.main.bundlePath.hasPrefix("/Applications/") else { return }
        defaults.set(true, forKey: Keys.loginConfigured)
        if loginItem.state == .disabled { loginItem.setEnabled(true) }
    }

    private enum Keys {
        static let region = "regionID"
        static let loginConfigured = "loginItemConfigured"
        static func group(_ region: String) -> String { "group.\(region)" }
    }

    #if DEBUG
    /// Для snapshot-тестів: модель з готовим графіком і фіксованим часом.
    static func preview(schedule: Schedule?, group: String?, now: Date, error: String? = nil,
                        language: AppLanguage = .uk, availableUpdate: String? = nil) -> AppModel {
        let defaults = UserDefaults(suiteName: "powerline.preview.\(UUID().uuidString)")!
        defaults.set(language.rawValue, forKey: "language")
        if let availableUpdate {
            defaults.set(availableUpdate, forKey: "updates.latestVersion")
            defaults.set(UpdateChecker.releasesPage, forKey: "updates.latestURL")
        }
        let model = AppModel(client: FeedClient(cache: nil), defaults: defaults,
                             notifier: Notifier(defaults: defaults, enabled: false),
                             updates: UpdateChecker(defaults: defaults, currentVersion: "1.0.4"))
        if let schedule { model.regions = Region.known; model.regionID = schedule.regionID }
        model.schedule = schedule
        model.group = group
        model.now = now
        model.lastSuccess = now - 240
        model.lastError = error
        return model
    }
    #endif
}
