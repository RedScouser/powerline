import Foundation

/// Декодування двох публічних фідів у `Schedule`.
///
/// 1. Основний — `mrkaktuz/outages-data` (гілка `data`): нормалізований JSON з абсолютними інтервалами
///    для 6 операторів, оновлюється кожні ~5 хв.
/// 2. Резервний — `uapowerguardkit/outage-data-ua`: «сирий» об'єкт `DisconSchedule` з сайту ДТЕК
///    (погодинні слоти на сьогодні/завтра), лише для Одеси, Києва, Київщини й Дніпра.
enum FeedDecoding {
    enum DecodingError: Error, LocalizedError {
        case unsupported(String)
        var errorDescription: String? {
            switch self { case .unsupported(let what): "Невідомий формат даних: \(what)" }
        }
    }

    static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { decoder in
            let string = try decoder.singleValueContainer().decode(String.self)
            if let date = parseISO(string) { return date }
            throw Swift.DecodingError.dataCorrupted(.init(codingPath: decoder.codingPath,
                                                         debugDescription: "Bad date \(string)"))
        }
        return decoder
    }()

    static func parseISO(_ string: String) -> Date? {
        (try? Date(string, strategy: .iso8601)) ?? (try? Date.ISO8601FormatStyle(includingFractionalSeconds: true).parse(string))
    }

    // MARK: Основний фід

    struct Index: Decodable, Sendable {
        struct Source: Decodable, Sendable {
            var id: String
            var name: String
            var region: String
            var groups: [String]
        }
        var sources: [Source]

        var regions: [Region] {
            sources.map {
                Region(id: $0.id, title: Region.title(for: $0.id, fallback: $0.region),
                       operatorName: $0.name, groups: $0.groups.sorted(by: groupSort))
            }
        }
    }

    private struct PrimaryDocument: Decodable {
        struct Source: Decodable { var id: String; var name: String; var url: URL? }
        struct Status: Decodable { var ok: Bool; var message: String?; var sourceUpdatedAt: String? }
        struct Notice: Decodable { var text: String? }
        struct Group: Decodable { var intervals: [Interval] }
        struct Interval: Decodable {
            var start: Date
            var end: Date
            var kind: String
            var origin: String?
        }

        var source: Source
        var status: Status
        var notice: Notice?
        var groups: [String]
        var schedules: [String: Group]
    }

    static func index(_ data: Data) throws -> Index {
        try decoder.decode(Index.self, from: data)
    }

    static func primary(_ data: Data) throws -> Schedule {
        let doc = try decoder.decode(PrimaryDocument.self, from: data)
        let outages = doc.schedules.mapValues { group in
            group.intervals.map {
                Outage(start: $0.start, end: $0.end, kind: $0.kind == "off" ? .off : .possible,
                       isForecast: $0.origin == "preset")
            }
        }
        return Schedule(regionID: doc.source.id, operatorName: doc.source.name, sourceURL: doc.source.url,
                        groups: doc.groups.sorted(by: groupSort), outages: outages,
                        notice: doc.notice?.text?.nilIfBlank, sourceOK: doc.status.ok,
                        sourceMessage: doc.status.message, sourceUpdatedAt: doc.status.sourceUpdatedAt,
                        origin: .primary)
    }

    // MARK: Резервний фід (сирий DisconSchedule ДТЕК)

    /// id основного фіду → ім'я файлу в резервному репозиторії.
    static let fallbackFiles = ["dtek-oem": "odesa", "dtek-kem": "kyiv", "dtek-krem": "kyiv-region",
                                "dtek-dnem": "dnipro"]

    private struct RawDocument: Decodable {
        struct Fact: Decodable { var data: [String: [String: [String: String]]]; var update: String? }
        struct Attention: Decodable { var text: String? }
        struct UpdateStatus: Decodable { var ok: Bool?; var message: String? }
        var fact: Fact
        var attention: Attention?
        var lastUpdateStatus: UpdateStatus?
        var regionAffiliation: String?
    }

    static func fallback(_ data: Data, regionID: String, operatorName: String,
                         calendar: Calendar = .kyiv) throws -> Schedule {
        let doc = try decoder.decode(RawDocument.self, from: data)
        var outages: [String: [Outage]] = [:]
        for (dayKey, groups) in doc.fact.data {
            guard let seconds = TimeInterval(dayKey) else { throw DecodingError.unsupported("day \(dayKey)") }
            let day = calendar.startOfDay(for: Date(timeIntervalSince1970: seconds))
            for (gpv, slots) in groups {
                let group = gpv.replacingOccurrences(of: "GPV", with: "")
                outages[group, default: []] += rawSlots(slots, day: day, calendar: calendar)
            }
        }
        return Schedule(regionID: regionID, operatorName: operatorName, sourceURL: nil,
                        groups: outages.keys.sorted(by: groupSort), outages: outages,
                        notice: doc.attention?.text?.nilIfBlank, sourceOK: doc.lastUpdateStatus?.ok ?? true,
                        sourceMessage: doc.lastUpdateStatus?.message, sourceUpdatedAt: doc.fact.update,
                        origin: .fallback)
    }

    /// Погодинні слоти ДТЕК: ключ "1"…"24" — година 00–01 … 23–24.
    /// yes — світло є; no — немає; maybe — можливе; first/second — немає першу/другу пів години;
    /// mfirst/msecond — можливе відключення першу/другу пів години.
    static func rawSlots(_ slots: [String: String], day: Date, calendar: Calendar) -> [Outage] {
        slots.compactMap { key, value -> Outage? in
            guard let hour = Int(key), (1...24).contains(hour) else { return nil }
            let halves: (first: Bool, second: Bool, kind: OutageKind)
            switch value {
            case "no": halves = (true, true, .off)
            case "first": halves = (true, false, .off)
            case "second": halves = (false, true, .off)
            case "maybe": halves = (true, true, .possible)
            case "mfirst": halves = (true, false, .possible)
            case "msecond": halves = (false, true, .possible)
            default: return nil
            }
            guard let hourStart = calendar.date(byAdding: .hour, value: hour - 1, to: day),
                  let start = calendar.date(byAdding: .minute, value: halves.first ? 0 : 30, to: hourStart),
                  let end = calendar.date(byAdding: .minute, value: halves.second ? 60 : 30, to: hourStart)
            else { return nil }
            return Outage(start: start, end: end, kind: halves.kind)
        }
    }
}

extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
