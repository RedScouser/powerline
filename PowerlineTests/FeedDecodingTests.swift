import Foundation
import Testing
@testable import Powerline

enum Fixture {
    static func data(_ name: String) throws -> Data {
        let bundle = Bundle(for: BundleToken.self)
        let url = try #require(bundle.url(forResource: name, withExtension: "json", subdirectory: "Fixtures")
            ?? bundle.url(forResource: name, withExtension: "json"))
        return try Data(contentsOf: url)
    }

    static func primarySchedule() throws -> Schedule {
        try FeedDecoding.primary(data("dtek-oem"))
    }

    private final class BundleToken {}
}

struct FeedDecodingTests {
    @Test func indexListsOdesa() throws {
        let regions = try FeedDecoding.index(Fixture.data("index")).regions
        let odesa = try #require(regions.first { $0.id == "dtek-oem" })
        #expect(odesa.title == "Одеса")
        #expect(odesa.groups.first == "1.1")
        #expect(odesa.groups.last == "6.2")
    }

    @Test func primaryFeed() throws {
        let schedule = try Fixture.primarySchedule()
        #expect(schedule.regionID == "dtek-oem")
        #expect(schedule.sourceOK)
        #expect(schedule.groups.count == 12)
        #expect(schedule.notice != nil)
        let group = try #require(schedule.outages["3.1"])
        #expect(group.contains(Outage(start: kyiv(6), end: kyiv(8), kind: .off)))
        #expect(group.contains(Outage(start: kyiv(14, 30), end: kyiv(18, 30), kind: .off)))
        let possible = group.filter { $0.kind == .possible }
        #expect(!possible.isEmpty && possible.allSatisfy { $0.isForecast })
    }

    @Test func fallbackFeedMatchesPrimaryToday() throws {
        let fallback = try FeedDecoding.fallback(Fixture.data("raw-odesa"), regionID: "dtek-oem",
                                                 operatorName: "ДТЕК Одеські електромережі")
        #expect(fallback.origin == .fallback)
        #expect(fallback.sourceUpdatedAt == "10.12.2026 10:41")
        let raw = PowerEngine.normalize(try #require(fallback.outages["3.1"]))
        #expect(raw == [Outage(start: kyiv(6), end: kyiv(8), kind: .off),
                        Outage(start: kyiv(14, 30), end: kyiv(18, 30), kind: .off)])
    }

    @Test func halfHourSlots() {
        let day = kyiv(0)
        let outages = FeedDecoding.rawSlots(["15": "second", "19": "first", "3": "mfirst", "4": "yes"],
                                            day: day, calendar: .kyiv)
            .sorted { $0.start < $1.start }
        #expect(outages == [
            Outage(start: kyiv(2), end: kyiv(2, 30), kind: .possible),
            Outage(start: kyiv(14, 30), end: kyiv(15), kind: .off),
            Outage(start: kyiv(18), end: kyiv(18, 30), kind: .off),
        ])
    }

    @Test func groupSortIsNumeric() {
        #expect(["10.1", "2.1", "1.2", "1.1"].sorted(by: groupSort) == ["1.1", "1.2", "2.1", "10.1"])
    }
}
