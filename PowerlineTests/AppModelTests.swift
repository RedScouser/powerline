import Foundation
import Testing
@testable import Powerline

/// Підміна мережі: відповідь за шляхом URL. Тести з нею йдуть послідовно (спільний обробник).
final class StubProtocol: URLProtocol, @unchecked Sendable {
    struct Reply: Sendable { var status: Int; var body: Data; var delay: TimeInterval = 0 }
    nonisolated(unsafe) static var handler: @Sendable (URL) -> Reply = { _ in Reply(status: 404, body: Data()) }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        guard let url = request.url else { return }
        let reply = Self.handler(url)
        DispatchQueue.global().asyncAfter(deadline: .now() + reply.delay) { [self] in
            let response = HTTPURLResponse(url: url, statusCode: reply.status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: reply.body)
            client?.urlProtocolDidFinishLoading(self)
        }
    }

    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [StubProtocol.self]
        return URLSession(configuration: config)
    }
}

extension SerialTests {
@MainActor @Suite
struct AppModelTests {
    let cacheDir = FileManager.default.temporaryDirectory.appendingPathComponent("powerline-tests-\(UUID().uuidString)")

    func makeModel(region: String = "dtek-oem") -> AppModel {
        let defaults = UserDefaults(suiteName: "powerline.test.\(UUID().uuidString)")!
        defaults.set(region, forKey: "regionID")
        defaults.set("3.1", forKey: "group.\(region)")
        let client = FeedClient(session: StubProtocol.session(), cache: FeedCache(directory: cacheDir))
        return AppModel(client: client, defaults: defaults, notifier: Notifier(defaults: defaults, enabled: false))
    }

    /// Основний фід для будь-якого регіону: фікстура Одеси з підміненим id.
    nonisolated static func primary(for url: URL) throws -> Data {
        let id = url.deletingPathExtension().lastPathComponent
        let text = String(decoding: try Fixture.data("dtek-oem"), as: UTF8.self)
        return Data(text.replacingOccurrences(of: "\"id\": \"dtek-oem\"", with: "\"id\": \"\(id)\"").utf8)
    }

    @Test func loadsPrimaryFeed() async throws {
        let index = try Fixture.data("index"), primary = try Self.primary(for: URL(string: "x/dtek-oem.json")!)
        StubProtocol.handler = { url in
            url.lastPathComponent == "index.json" ? .init(status: 200, body: index) : .init(status: 200, body: primary)
        }
        let model = makeModel()
        await model.refresh()
        #expect(model.schedule?.origin == .primary)
        #expect(model.lastError == nil)
        #expect(model.lastSuccess != nil)
        #expect(model.regions.contains { $0.id == "dtek-oem" })
    }

    @Test func fallsBackWhenPrimaryIsDown() async throws {
        let raw = try Fixture.data("raw-odesa")
        StubProtocol.handler = { url in
            url.absoluteString.contains("uapowerguardkit") ? .init(status: 200, body: raw) : .init(status: 503, body: Data())
        }
        let model = makeModel()
        await model.refresh()
        #expect(model.schedule?.origin == .fallback)
        #expect(model.dataWarning == .fallback)
    }

    @Test func offlineKeepsCacheAndWarns() async throws {
        let primary = try Self.primary(for: URL(string: "x/dtek-oem.json")!)
        StubProtocol.handler = { _ in .init(status: 200, body: primary) }
        await makeModel().refresh()

        // Новий запуск без мережі: графік з кешу, попередження з часом кешу.
        StubProtocol.handler = { _ in .init(status: 500, body: Data()) }
        let offline = makeModel()
        #expect(offline.schedule != nil)
        #expect(offline.lastSuccess != nil)
        await offline.refresh()
        #expect(offline.lastError != nil)
        if case .offline = offline.dataWarning {} else { Issue.record("expected offline warning, got \(String(describing: offline.dataWarning))") }
    }

    @Test func regionChangeDuringRefreshIsNotLost() async throws {
        StubProtocol.handler = { url in
            .init(status: 200, body: (try? Self.primary(for: url)) ?? Data(), delay: 0.2)
        }
        let model = makeModel()
        let first = Task { await model.refresh() }
        try await Task.sleep(for: .milliseconds(50))
        model.regionID = "dtek-kem"
        await model.refresh()  // під час активного оновлення лише ставить повтор у чергу
        await first.value
        #expect(model.schedule?.regionID == "dtek-kem")
        #expect(model.isRefreshing == false)
    }

    // MARK: Оновлення (тут, бо ділять підміну мережі)

    func makeChecker(_ defaults: UserDefaults) -> UpdateChecker {
        UpdateChecker(defaults: defaults, session: StubProtocol.session(), currentVersion: "1.0.4")
    }

    @Test func findsNewRelease() async {
        StubProtocol.handler = { _ in
            .init(status: 200, body: Data(#"{"tag_name":"v1.0.5","html_url":"https://github.com/RedScouser/powerline/releases/tag/v1.0.5"}"#.utf8))
        }
        let defaults = UserDefaults(suiteName: "powerline.test.\(UUID().uuidString)")!
        let checker = makeChecker(defaults)
        await checker.check()
        #expect(checker.pendingUpdate?.version == "1.0.5")
        // Після перезапуску без мережі про нову версію все одно відомо.
        StubProtocol.handler = { _ in .init(status: 500, body: Data()) }
        let restarted = makeChecker(defaults)
        #expect(restarted.pendingUpdate?.version == "1.0.5")
        await restarted.check()
        #expect(restarted.pendingUpdate?.version == "1.0.5")
        restarted.skip()
        #expect(restarted.pendingUpdate == nil)
        #expect(makeChecker(defaults).pendingUpdate == nil)
    }

    @Test func upToDateAndThrottled() async {
        StubProtocol.handler = { _ in .init(status: 200, body: Data(#"{"tag_name":"v1.0.4"}"#.utf8)) }
        let defaults = UserDefaults(suiteName: "powerline.test.\(UUID().uuidString)")!
        let checker = makeChecker(defaults)
        await checker.checkIfDue()
        #expect(checker.state == .upToDate)
        // Протягом 12 год повторно не питаємо.
        StubProtocol.handler = { _ in .init(status: 200, body: Data(#"{"tag_name":"v9.0.0"}"#.utf8)) }
        await checker.checkIfDue()
        #expect(checker.state == .upToDate)
        checker.autoCheck = false
        await checker.checkIfDue(now: Date() + 86_400)
        #expect(checker.state == .upToDate)
    }

    @Test func detectsDaysWithoutData() throws {
        let model = AppModel.preview(schedule: try Fixture.primarySchedule(), group: "3.1", now: kyiv(12))
        #expect(model.hasData(on: kyiv(12)))
        #expect(model.hasData(on: kyiv(12, day: 11)))
        #expect(!model.hasData(on: kyiv(12, day: 25)))
    }

    @Test func noWarningWhenFresh() throws {
        let model = AppModel.preview(schedule: try Fixture.primarySchedule(), group: "3.1", now: kyiv(12))
        #expect(model.dataWarning == nil)
    }
}
}
