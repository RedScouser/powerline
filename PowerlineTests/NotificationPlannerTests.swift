import Foundation
import Testing
@testable import Powerline

struct NotificationPlannerTests {
    let outages = [
        Outage(start: kyiv(14, 30), end: kyiv(18, 30), kind: .off),
        Outage(start: kyiv(20), end: kyiv(22), kind: .possible),
    ]
    let rules = NotificationRules(enabled: true, lead: 30 * 60, possible: false, powerBack: false)

    func due(_ now: Date, _ rules: NotificationRules? = nil) -> [OutageEvent] {
        NotificationPlanner.due(outages, now: now, rules: rules ?? self.rules, scope: "dtek-oem/3.1")
    }

    @Test func firesExactlyAtLeadTime() {
        #expect(due(kyiv(13, 59)).isEmpty)
        #expect(due(kyiv(14)).map(\.kind) == [.soon])
        #expect(due(kyiv(14, 29)).count == 1)
    }

    @Test func tooLateOnceOutageStarted() {
        #expect(due(kyiv(14, 30)).isEmpty)
    }

    @Test func lateStartStillWarnsWithinWindow() {
        // Mac прокинувся о 14:20 — нагадування все одно має прийти.
        #expect(due(kyiv(14, 20)).first?.outage.start == kyiv(14, 30))
    }

    @Test func possibleOnlyWhenEnabled() {
        #expect(due(kyiv(19, 40)).isEmpty)
        var withPossible = rules
        withPossible.possible = true
        #expect(due(kyiv(19, 40), withPossible).first?.outage.kind == .possible)
    }

    @Test func disabledMeansNothing() {
        var off = rules
        off.enabled = false
        #expect(due(kyiv(14), off).isEmpty)
    }

    @Test func powerBackWithinWindow() {
        var back = rules
        back.powerBack = true
        #expect(due(kyiv(18, 30), back).map(\.kind) == [.powerBack])
        #expect(due(kyiv(18, 39), back).map(\.kind) == [.powerBack])
        #expect(due(kyiv(18, 41), back).isEmpty)
    }

    @Test func keysAreStableAndDistinct() {
        let first = due(kyiv(14)).first?.key
        #expect(first == due(kyiv(14, 10)).first?.key)
        let otherGroup = NotificationPlanner.due(outages, now: kyiv(14), rules: rules, scope: "dtek-oem/3.2")
        #expect(first != otherGroup.first?.key)
    }

    @Test @MainActor func notifierDeliversOnce() {
        let defaults = UserDefaults(suiteName: "powerline.test.\(UUID().uuidString)")!
        let notifier = Notifier(defaults: defaults, enabled: false)
        let events = due(kyiv(14))
        #expect(notifier.deliver(events, group: "3.1", all: outages, now: kyiv(14), style: .standard).count == 1)
        #expect(notifier.deliver(events, group: "3.1", all: outages, now: kyiv(14, 1), style: .standard).isEmpty)
        // Пам'ять про надіслане переживає перезапуск застосунку.
        let restarted = Notifier(defaults: defaults, enabled: false)
        #expect(restarted.deliver(events, group: "3.1", all: outages, now: kyiv(14, 2), style: .standard).isEmpty)
    }
}
