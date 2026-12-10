import AppKit
import SwiftUI
import Testing
@testable import Powerline

/// Усе, що залежить від глобальної мови `L10n.language`, — в одному послідовному наборі.
/// PNG пишуться, лише якщо задано POWERLINE_SNAPSHOT_DIR (`make snapshots`).
/// Набори, що змінюють глобальну мову або підміняють мережу, — під одним послідовним батьком,
/// щоб не заважати один одному при паралельному запуску.
@Suite(.serialized) enum SerialTests {}

extension SerialTests {
@MainActor @Suite
struct LocalizedTests {
    static let outputDir = ProcessInfo.processInfo.environment["POWERLINE_SNAPSHOT_DIR"].map(URL.init(fileURLWithPath:))

    // MARK: Формати

    @Test func ukrainianFormatting() {
        L10n.language = .uk
        #expect(TimeText.interval(kyiv(22), kyiv(0, day: 11)) == "22:00 – 24:00")
        #expect(TimeText.interval(kyiv(6), kyiv(8)) == "06:00 – 08:00")
        #expect(TimeText.duration(88 * 60) == "1 год 28 хв")
        #expect(TimeText.duration(45 * 60) == "45 хв")
        #expect(TimeText.duration(20) == "1 хв")
        #expect(TimeText.duration(0) == "менше хвилини")
        #expect(TimeText.compact(88 * 60) == "1:28")
        #expect(TimeText.compact(20 * 60) == "20хв")
        #expect(TimeText.dayLabel(kyiv(9, day: 11), now: kyiv(12)) == "Завтра")
    }

    @Test func englishFormatting() {
        L10n.language = .en
        defer { L10n.language = .uk }
        #expect(TimeText.duration(88 * 60) == "1 h 28 min")
        #expect(TimeText.duration(3 * 86_400) == "3 d")
        #expect(TimeText.compact(20 * 60) == "20m")
        #expect(TimeText.dayLabel(kyiv(9, day: 11), now: kyiv(12)) == "Tomorrow")
        #expect(L10n.regionTitle(id: "dtek-oem", fallback: "") == "Odesa")
        #expect(L10n.powerOn == "Power on")
    }

    @Test func notificationText() {
        let outage = Outage(start: kyiv(14, 30), end: kyiv(18, 30), kind: .off)
        let soon = OutageEvent(kind: .soon, outage: outage, key: "k")
        L10n.language = .uk
        #expect(Notifier.message(for: soon, group: "3.1", outages: [outage], now: kyiv(14)) ==
                .init(title: "Відключення через 30 хв", body: "Черга 3.1 · 14:30 – 18:30"))
        L10n.language = .en
        defer { L10n.language = .uk }
        #expect(Notifier.message(for: soon, group: "3.1", outages: [outage], now: kyiv(14, 20)).title == "Power off in 10 min")
        let back = OutageEvent(kind: .powerBack, outage: outage, key: "b")
        let next = Outage(start: kyiv(22), end: kyiv(23), kind: .off)
        #expect(Notifier.message(for: back, group: "3.1", outages: [outage, next], now: kyiv(18, 30)).body ==
                "Group 3.1 per schedule. Next outage: 22:00 – 23:00.")
    }

    // MARK: Знімки

    @Test(arguments: [
        ("popover-on", 12, 0, "3.1", AppLanguage.uk),
        ("popover-off", 15, 10, "3.1", .uk),
        ("popover-no-group", 12, 0, nil, .uk),
        ("popover-on-en", 12, 0, "3.1", .en),
        ("popover-off-en", 15, 10, "3.1", .en),
    ] as [(String, Int, Int, String?, AppLanguage)])
    func popover(name: String, hour: Int, minute: Int, group: String?, language: AppLanguage) throws {
        defer { L10n.language = .uk }
        let model = AppModel.preview(schedule: try Fixture.primarySchedule(), group: group, now: kyiv(hour, minute),
                                     language: language)
        try render(PopoverView(model: model), name: name)
    }

    @Test func unpublishedSchedule() throws {
        var schedule = try Fixture.primarySchedule()
        schedule.outages = schedule.outages.mapValues { _ in [] }
        let model = AppModel.preview(schedule: schedule, group: "3.1", now: kyiv(12))
        #expect(!model.hasData(on: kyiv(12)))
        #expect(model.status.state == .unknown)
        try render(PopoverView(model: model), name: "popover-no-data")
    }

    @Test func timelineHover() throws {
        L10n.language = .uk
        let schedule = try Fixture.primarySchedule()
        let pieces = PowerEngine.pieces(schedule.outages["3.1"] ?? [], day: kyiv(12), calendar: .kyiv)
        let outage = try #require(pieces.first { $0.state == .off && $0.start == kyiv(14, 30) })
        let evening = try #require(pieces.last)
        #expect(evening.state == .on)
        for (name, piece) in [("timeline-hover-off", outage), ("timeline-hover-on", evening)] {
            let bar = TimelineBar(pieces: pieces, progress: PowerEngine.dayProgress(kyiv(12), calendar: .kyiv),
                                  hovered: piece)
                .padding(.top, 40).padding(Tokens.Spacing.m)
                .frame(width: Tokens.Size.popoverWidth)
                .background(Tokens.Colors.bgBase)
            try render(bar, name: name, minHeight: 40)
        }
    }

    @Test func possibleStateFitsFooter() throws {
        let model = AppModel.preview(schedule: try Fixture.primarySchedule(), group: "3.1", now: kyiv(3, day: 11))
        #expect(model.status.state == .possible)
        try render(PopoverView(model: model), name: "popover-possible")
    }

    @Test func updateBanner() throws {
        let model = AppModel.preview(schedule: try Fixture.primarySchedule(), group: "3.1", now: kyiv(12),
                                     availableUpdate: "1.0.5")
        #expect(model.updates.pendingUpdate?.version == "1.0.5")
        try render(PopoverView(model: model), name: "popover-update")
    }

    @Test func loadError() throws {
        let model = AppModel.preview(schedule: nil, group: "3.1", now: kyiv(12), error: "Немає з'єднання з інтернетом.")
        try render(PopoverView(model: model), name: "popover-error")
    }

    @Test func offlineWarning() throws {
        let model = AppModel.preview(schedule: try Fixture.primarySchedule(), group: "3.1", now: kyiv(12),
                                     error: "offline")
        #expect(model.dataWarning == .offline(kyiv(12) - 240))
        try render(PopoverView(model: model), name: "popover-offline")
    }

    @Test(arguments: [AppLanguage.uk, .en])
    func settings(language: AppLanguage) throws {
        defer { L10n.language = .uk }
        let model = AppModel.preview(schedule: try Fixture.primarySchedule(), group: "3.1", now: kyiv(12),
                                     language: language)
        try render(SettingsView(model: model), name: "settings-\(language.rawValue)", scheme: nil)
    }

    @Test func criticalAlert() throws {
        L10n.language = .uk
        let view = CriticalAlertView(title: "Відключення через 30 хв", message: "Черга 3.1 · 14:30 – 18:30",
                                     state: .off) {}
        try render(view, name: "critical-alert", minHeight: 80)
    }

    func render(_ view: some View, name: String, scheme: ColorScheme? = .dark, minHeight: CGFloat = 200) throws {
        let host = NSHostingView(rootView: view.environment(\.colorScheme, scheme ?? .light))
        host.frame.size = host.fittingSize
        host.layoutSubtreeIfNeeded()
        // Другий прохід: виміряні onGeometryChange розміри (ширина смуги, підказки) застосовуються після першого.
        RunLoop.main.run(until: Date().addingTimeInterval(0.05))
        host.layoutSubtreeIfNeeded()
        #expect(host.fittingSize.height > minHeight)
        guard let outputDir = Self.outputDir else { return }
        let rep = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
        host.cacheDisplay(in: host.bounds, to: rep)
        let png = try #require(rep.representation(using: .png, properties: [:]))
        try png.write(to: outputDir.appendingPathComponent("\(name).png"))
    }
}
}
