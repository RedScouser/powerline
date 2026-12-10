import Foundation

/// Що й коли нагадувати (знімок налаштувань, без UI).
struct NotificationRules: Equatable, Sendable {
    var enabled: Bool
    /// За скільки секунд до початку відключення попереджати.
    var lead: TimeInterval
    var possible: Bool
    var powerBack: Bool
}

/// Подія для сповіщення. `key` унікальний для інтервалу, щоб не нагадувати двічі.
struct OutageEvent: Equatable, Sendable {
    enum Kind: Equatable, Sendable { case soon, powerBack }
    var kind: Kind
    var outage: Outage
    var key: String
}

/// Чиста логіка: які події «настали» на момент `now`.
///
/// Перевірка йде щохвилини й після пробудження, тому подія вважається актуальною весь час
/// у вікні `[початок − lead, початок)`: якщо Mac спав чи застосунок стартував пізніше, нагадаємо одразу
/// з реальним часом, що лишився. Після початку відключення попереджати вже пізно — пропускаємо.
enum NotificationPlanner {
    /// Скільки після повернення світла ще має сенс сповіщати про це (напр., після пробудження Mac).
    static let powerBackWindow: TimeInterval = 10 * 60

    static func due(_ outages: [Outage], now: Date, rules: NotificationRules, scope: String) -> [OutageEvent] {
        guard rules.enabled else { return [] }
        var events: [OutageEvent] = []
        for outage in PowerEngine.normalize(outages) {
            let wanted = outage.kind == .off || rules.possible
            if wanted, outage.start - rules.lead <= now, now < outage.start {
                events.append(OutageEvent(kind: .soon, outage: outage, key: key(scope, "soon", outage)))
            }
            if rules.powerBack, outage.kind == .off, outage.end <= now, now < outage.end + powerBackWindow {
                events.append(OutageEvent(kind: .powerBack, outage: outage, key: key(scope, "back", outage)))
            }
        }
        return events
    }

    private static func key(_ scope: String, _ kind: String, _ outage: Outage) -> String {
        "\(scope)|\(kind)|\(outage.kind.rawValue)|\(Int(outage.start.timeIntervalSince1970))"
    }
}
