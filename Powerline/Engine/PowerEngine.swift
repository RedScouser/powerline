import Foundation

/// Тип інтервалу в графіку: гарантоване відключення чи лише можливе.
enum OutageKind: String, Codable, Sendable {
    case off, possible
}

/// Один інтервал без світла (або з можливим відключенням) для конкретної черги.
struct Outage: Hashable, Sendable {
    var start: Date
    var end: Date
    var kind: OutageKind
    /// `true`, якщо інтервал узято з тижневого шаблону (preset), а не з фактичного графіка на день.
    var isForecast: Bool = false

    func contains(_ date: Date) -> Bool { start <= date && date < end }
}

enum PowerState: Equatable, Sendable {
    case on, off, possible, unknown
}

/// Підсумок для меню-бару й поповера на момент `now`.
struct PowerStatus: Equatable, Sendable {
    var state: PowerState
    /// Інтервал, у якому ми зараз (для `.off` / `.possible`).
    var current: Outage?
    /// Найближчий інтервал, що починається після `now`.
    var next: Outage?
    /// Коли стан зміниться (кінець поточного або початок наступного інтервалу).
    var changeAt: Date?

    static let unknown = PowerStatus(state: .unknown)
}

/// Відрізок доби для смуги-таймлайну: відключення, можливе відключення або «світло є» між ними.
struct DayPiece: Hashable, Sendable {
    /// Видима частина в межах доби, у частках 0…1.
    var from: Double
    var to: Double
    /// Повний інтервал (може виходити за межі доби — для підказки «22:00 – 02:00»).
    var start: Date
    var end: Date
    var state: PowerState
}

/// Чиста логіка розкладу: без UI, час передається явно.
enum PowerEngine {
    /// Сортує й зливає суміжні/перетинні інтервали одного типу. Там, де `off` перекриває `possible`,
    /// залишається `off`, а `possible` обрізається.
    static func normalize(_ outages: [Outage]) -> [Outage] {
        let merged = mergeSameKind(outages.filter { $0.end > $0.start })
        let offs = merged.filter { $0.kind == .off }
        var result = offs
        for possible in merged where possible.kind == .possible {
            result += subtract(offs, from: possible)
        }
        return result.sorted { $0.start < $1.start }
    }

    static func status(_ outages: [Outage], now: Date) -> PowerStatus {
        let list = normalize(outages)
        if let current = list.first(where: { $0.contains(now) }) {
            let next = list.first { $0.start >= current.end }
            // Якщо наступний інтервал іде впритул (можливе → відключення), стан зміниться саме тоді.
            return PowerStatus(state: current.kind == .off ? .off : .possible,
                               current: current, next: next, changeAt: current.end)
        }
        let next = list.first { $0.start > now }
        return PowerStatus(state: .on, current: nil, next: next, changeAt: next?.start)
    }

    /// Уся доба, розбита на відрізки без проміжків: відключення, можливі й «світло є» між ними.
    static func pieces(_ outages: [Outage], day: Date, calendar: Calendar) -> [DayPiece] {
        let dayStart = calendar.startOfDay(for: day)
        guard let dayEnd = calendar.date(byAdding: .day, value: 1, to: dayStart) else { return [] }
        // Повна стрічка часу: проміжки «світло є» тягнуться від сусіднього відключення,
        // а якщо його немає — від початку чи до кінця доби.
        var spans: [(start: Date, end: Date, state: PowerState)] = []
        var previousEnd: Date?
        for outage in normalize(outages) {
            let gapStart = previousEnd ?? min(dayStart, outage.start)
            if gapStart < outage.start { spans.append((gapStart, outage.start, .on)) }
            spans.append((outage.start, outage.end, outage.kind == .off ? .off : .possible))
            previousEnd = outage.end
        }
        let tail = previousEnd ?? dayStart
        if tail < dayEnd { spans.append((tail, max(dayEnd, tail), .on)) }

        let length = dayEnd.timeIntervalSince(dayStart)
        return spans.compactMap { span in
            let from = max(span.start, dayStart), to = min(span.end, dayEnd)
            guard to > from else { return nil }
            return DayPiece(from: from.timeIntervalSince(dayStart) / length, to: to.timeIntervalSince(dayStart) / length,
                            start: span.start, end: span.end, state: span.state)
        }
    }

    /// Частка доби, що минула на момент `now`.
    static func dayProgress(_ now: Date, calendar: Calendar) -> Double {
        let start = calendar.startOfDay(for: now)
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return 0 }
        return now.timeIntervalSince(start) / end.timeIntervalSince(start)
    }

    // MARK: Private

    private static func mergeSameKind(_ outages: [Outage]) -> [Outage] {
        var result: [Outage] = []
        for kind in [OutageKind.off, .possible] {
            for item in outages.filter({ $0.kind == kind }).sorted(by: { $0.start < $1.start }) {
                if let last = result.last, last.kind == kind, item.start <= last.end {
                    result[result.count - 1].end = max(last.end, item.end)
                    result[result.count - 1].isForecast = last.isForecast && item.isForecast
                } else {
                    result.append(item)
                }
            }
        }
        return result
    }

    private static func subtract(_ offs: [Outage], from possible: Outage) -> [Outage] {
        var pieces = [possible]
        for off in offs {
            pieces = pieces.flatMap { piece -> [Outage] in
                guard off.start < piece.end, off.end > piece.start else { return [piece] }
                var parts: [Outage] = []
                if off.start > piece.start { var left = piece; left.end = off.start; parts.append(left) }
                if off.end < piece.end { var right = piece; right.start = off.end; parts.append(right) }
                return parts
            }
        }
        return pieces
    }
}

extension Calendar {
    /// Графіки ДТЕК завжди в київському часі, незалежно від часового поясу Mac.
    static let kyiv: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Kyiv") ?? .current
        calendar.locale = Locale(identifier: "uk_UA")
        return calendar
    }()
}
