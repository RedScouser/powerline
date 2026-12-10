import Foundation

/// Завантаження фідів: основний → резервний; останні вдалі дані зберігаються на диск для офлайн-старту.
struct FeedClient: Sendable {
    static let primaryBase = URL(string: "https://raw.githubusercontent.com/mrkaktuz/outages-data/data/")!
    static let fallbackBase = URL(string: "https://raw.githubusercontent.com/uapowerguardkit/outage-data-ua/main/data/")!

    var session: URLSession = .shared
    var cache: FeedCache? = FeedCache()

    func regions() async throws -> [Region] {
        let data = try await get(Self.primaryBase.appendingPathComponent("index.json"))
        let regions = try FeedDecoding.index(data).regions
        cache?.write(data, name: "index")
        return regions
    }

    /// Основний фід; якщо він недоступний або збирач не зміг прочитати сайт ДТЕК — резервний.
    func schedule(for region: Region) async throws -> Schedule {
        var primaryError: Error?
        do {
            let data = try await get(Self.primaryBase.appendingPathComponent("\(region.id).json"))
            let schedule = try FeedDecoding.primary(data)
            cache?.write(data, name: region.id)
            if schedule.sourceOK { return schedule }
            // Збирач повернув старі дані зі статусом збою — спробуємо резерв, інакше віддамо що є.
            if let fallback = try? await fallbackSchedule(for: region), fallback.sourceOK { return fallback }
            return schedule
        } catch {
            primaryError = error
        }
        if let fallback = try? await fallbackSchedule(for: region) { return fallback }
        throw primaryError ?? URLError(.unknown)
    }

    func fallbackSchedule(for region: Region) async throws -> Schedule {
        guard let file = FeedDecoding.fallbackFiles[region.id] else { throw URLError(.fileDoesNotExist) }
        let data = try await get(Self.fallbackBase.appendingPathComponent("\(file).json"))
        return try FeedDecoding.fallback(data, regionID: region.id, operatorName: region.operatorName)
    }

    // MARK: Кеш

    func cachedRegions() -> [Region]? {
        cache?.read("index").flatMap { try? FeedDecoding.index($0).regions }
    }

    func cachedSchedule(regionID: String) -> Schedule? {
        cache?.read(regionID).flatMap { try? FeedDecoding.primary($0) }
    }

    /// Коли графік регіону востаннє успішно збережено (= час останнього вдалого оновлення).
    func cacheDate(regionID: String) -> Date? {
        cache?.modificationDate(regionID)
    }

    private func get(_ url: URL) async throws -> Data {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
        request.setValue("Powerline-macOS", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return data
    }
}

/// Файли в `~/Library/Application Support/Powerline/`.
struct FeedCache: Sendable {
    let directory: URL

    init(directory: URL? = nil) {
        self.directory = directory ?? URL.applicationSupportDirectory.appendingPathComponent("Powerline", isDirectory: true)
    }

    func write(_ data: Data, name: String) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: directory.appendingPathComponent("\(name).json"), options: .atomic)
    }

    func modificationDate(_ name: String) -> Date? {
        let url = directory.appendingPathComponent("\(name).json")
        return (try? FileManager.default.attributesOfItem(atPath: url.path))?[.modificationDate] as? Date
    }

    func read(_ name: String) -> Data? {
        try? Data(contentsOf: directory.appendingPathComponent("\(name).json"))
    }
}
