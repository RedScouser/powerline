import Foundation

/// Регіон (оператор) з переліком черг.
struct Region: Identifiable, Hashable, Sendable {
    var id: String
    /// Коротка назва для заголовка поповера («Одеса»).
    var title: String
    /// Повна назва оператора («ДТЕК Одеські електромережі»).
    var operatorName: String
    var groups: [String]

    /// Відомі регіони — показуються, поки index.json ще не завантажено або недоступний.
    static let known: [Region] = [
        Region(id: "dtek-oem", title: "Одеса", operatorName: "ДТЕК Одеські електромережі", groups: dtekGroups),
        Region(id: "dtek-kem", title: "Київ", operatorName: "ДТЕК Київські електромережі", groups: dtekGroups),
        Region(id: "dtek-krem", title: "Київщина", operatorName: "ДТЕК Київські регіональні електромережі",
               groups: dtekGroups),
        Region(id: "dtek-dnem", title: "Дніпро", operatorName: "ДТЕК Дніпровські електромережі", groups: dtekGroups),
        Region(id: "ztoe", title: "Житомир", operatorName: "Житомиробленерго", groups: dtekGroups),
        Region(id: "mykolaiv", title: "Миколаїв", operatorName: "Миколаївобленерго", groups: dtekGroups),
    ]

    static let defaultID = "dtek-oem"

    static let dtekGroups = (1...6).flatMap { ["\($0).1", "\($0).2"] }

    /// Коротка назва за id; для нових джерел — назва регіону з фіду.
    static func title(for id: String, fallback: String) -> String {
        known.first { $0.id == id }?.title ?? fallback
    }

    /// Назви мовою інтерфейсу.
    var localizedTitle: String { L10n.regionTitle(id: id, fallback: title) }
    var localizedOperator: String { L10n.operatorName(id: id, fallback: operatorName) }
}

/// Нормалізований графік одного регіону: усе, що потрібно UI.
struct Schedule: Sendable, Equatable {
    enum Origin: String, Sendable { case primary, fallback }

    var regionID: String
    var operatorName: String
    var sourceURL: URL?
    var groups: [String]
    var outages: [String: [Outage]]
    /// Банер «Увага» з сайту оператора (стабілізаційні/аварійні відключення, ремонти).
    var notice: String?
    /// Чи вдалося збирачу прочитати сайт оператора під час останнього опитування.
    var sourceOK: Bool
    var sourceMessage: String?
    /// Мітка «оновлено» з самого сайту оператора, як рядок (`10.12.2026 10:41`).
    var sourceUpdatedAt: String?
    var origin: Origin
}

/// Сортування черг як чисел: 1.1, 1.2, 2.1 … 10.1.
func groupSort(_ lhs: String, _ rhs: String) -> Bool {
    lhs.compare(rhs, options: .numeric) == .orderedAscending
}
