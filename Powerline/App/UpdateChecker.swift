import Foundation
import Observation

/// Перевірка нових релізів на GitHub. Нічого не завантажує сам — лише показує, що є нова версія,
/// і відкриває сторінку релізу. Запит анонімний.
@MainActor @Observable
final class UpdateChecker {
    enum State: Equatable {
        case idle, checking, upToDate, failed
        case available(version: String, url: URL)
    }

    static let latestURL = URL(string: "https://api.github.com/repos/RedScouser/powerline/releases/latest")!
    static let releasesPage = URL(string: "https://github.com/RedScouser/powerline/releases/latest")!
    static let checkInterval: TimeInterval = 12 * 3600

    private(set) var state: State = .idle
    private(set) var lastChecked: Date?
    var autoCheck: Bool { didSet { defaults.set(autoCheck, forKey: Keys.auto) } }
    /// Версія, про яку користувач попросив не нагадувати.
    private(set) var skippedVersion: String?

    let currentVersion: String
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let session: URLSession

    init(defaults: UserDefaults = .standard, session: URLSession = .shared,
         currentVersion: String = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? "0") {
        self.defaults = defaults
        self.session = session
        self.currentVersion = currentVersion
        defaults.register(defaults: [Keys.auto: true])
        autoCheck = defaults.bool(forKey: Keys.auto)
        lastChecked = defaults.object(forKey: Keys.lastChecked) as? Date
        skippedVersion = defaults.string(forKey: Keys.skipped)
        // Відома з минулої перевірки нова версія — показуємо одразу, без мережі.
        if let version = defaults.string(forKey: Keys.latest), Self.isNewer(version, than: currentVersion),
           let url = defaults.url(forKey: Keys.latestURL) {
            state = .available(version: version, url: url)
        }
    }

    /// Нова версія, про яку ще варто нагадати в поповері.
    var pendingUpdate: (version: String, url: URL)? {
        guard case .available(let version, let url) = state, version != skippedVersion else { return nil }
        return (version, url)
    }

    func skip() {
        guard case .available(let version, _) = state else { return }
        skippedVersion = version
        defaults.set(version, forKey: Keys.skipped)
    }

    func checkIfDue(now: Date = Date()) async {
        guard autoCheck else { return }
        if let lastChecked, now.timeIntervalSince(lastChecked) < Self.checkInterval { return }
        await check()
    }

    func check() async {
        guard state != .checking else { return }
        let previous = state
        state = .checking
        do {
            var request = URLRequest(url: Self.latestURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 20)
            request.setValue("application/vnd.github+json", forHTTPHeaderField: "Accept")
            request.setValue("Powerline-macOS", forHTTPHeaderField: "User-Agent")
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else { throw URLError(.badServerResponse) }
            let release = try JSONDecoder().decode(Release.self, from: data)
            let version = Self.normalize(release.tagName)
            lastChecked = Date()
            defaults.set(lastChecked, forKey: Keys.lastChecked)
            if Self.isNewer(version, than: currentVersion) {
                state = .available(version: version, url: release.htmlURL ?? Self.releasesPage)
                defaults.set(version, forKey: Keys.latest)
                defaults.set(release.htmlURL ?? Self.releasesPage, forKey: Keys.latestURL)
            } else {
                state = .upToDate
                defaults.removeObject(forKey: Keys.latest)
            }
        } catch {
            // Відома нова версія не «зникає» через тимчасову помилку мережі.
            if case .available = previous { state = previous } else { state = .failed }
        }
    }

    // MARK: Порівняння версій

    nonisolated static func normalize(_ tag: String) -> String {
        tag.trimmingCharacters(in: .whitespaces).trimmingCharacters(in: CharacterSet(charactersIn: "vV"))
    }

    /// `1.0.10` новіша за `1.0.9`; відсутні частини вважаються нулями (`1.1` == `1.1.0`).
    nonisolated static func isNewer(_ remote: String, than local: String) -> Bool {
        let lhs = parts(normalize(remote)), rhs = parts(normalize(local))
        for index in 0..<max(lhs.count, rhs.count) {
            let a = index < lhs.count ? lhs[index] : 0, b = index < rhs.count ? rhs[index] : 0
            if a != b { return a > b }
        }
        return false
    }

    nonisolated private static func parts(_ version: String) -> [Int] {
        version.split(separator: ".").map { Int($0.prefix { $0.isNumber }) ?? 0 }
    }

    private struct Release: Decodable {
        var tagName: String
        var htmlURL: URL?
        enum CodingKeys: String, CodingKey { case tagName = "tag_name", htmlURL = "html_url" }
    }

    private enum Keys {
        static let auto = "updates.autoCheck"
        static let lastChecked = "updates.lastChecked"
        static let skipped = "updates.skipped"
        static let latest = "updates.latestVersion"
        static let latestURL = "updates.latestURL"
    }
}
