import Foundation
import Testing
@testable import Powerline

/// Київський час 10.12.2026, `h:m`.
func kyiv(_ hour: Int, _ minute: Int = 0, day: Int = 10) -> Date {
    Calendar.kyiv.date(from: DateComponents(year: 2026, month: 12, day: day, hour: hour, minute: minute))!
}

struct EngineTests {
    let schedule = [
        Outage(start: kyiv(6), end: kyiv(8), kind: .off),
        Outage(start: kyiv(14, 30), end: kyiv(18, 30), kind: .off),
        Outage(start: kyiv(1, day: 11), end: kyiv(8, day: 11), kind: .possible, isForecast: true),
    ]

    @Test func onBetweenOutages() {
        let status = PowerEngine.status(schedule, now: kyiv(12))
        #expect(status.state == .on)
        #expect(status.next?.start == kyiv(14, 30))
        #expect(status.changeAt == kyiv(14, 30))
    }

    @Test func offInsideOutage() {
        let status = PowerEngine.status(schedule, now: kyiv(15))
        #expect(status.state == .off)
        #expect(status.changeAt == kyiv(18, 30))
        #expect(status.next?.kind == .possible)
    }

    @Test func boundaryIsHalfOpen() {
        #expect(PowerEngine.status(schedule, now: kyiv(8)).state == .on)
        #expect(PowerEngine.status(schedule, now: kyiv(6)).state == .off)
    }

    @Test func possibleState() {
        #expect(PowerEngine.status(schedule, now: kyiv(3, day: 11)).state == .possible)
    }

    @Test func emptyScheduleIsOn() {
        let status = PowerEngine.status([], now: kyiv(12))
        #expect(status.state == .on)
        #expect(status.changeAt == nil)
    }

    @Test func mergesAdjacentOffs() {
        let list = PowerEngine.normalize([
            Outage(start: kyiv(10), end: kyiv(11), kind: .off),
            Outage(start: kyiv(11), end: kyiv(12), kind: .off),
        ])
        #expect(list == [Outage(start: kyiv(10), end: kyiv(12), kind: .off)])
    }

    @Test func offCutsPossible() {
        let list = PowerEngine.normalize([
            Outage(start: kyiv(10), end: kyiv(14), kind: .possible),
            Outage(start: kyiv(11), end: kyiv(12), kind: .off),
        ])
        #expect(list.map(\.kind) == [.possible, .off, .possible])
        #expect(list.first?.end == kyiv(11))
        #expect(list.last?.start == kyiv(12))
    }

    @Test func piecesCoverWholeDay() {
        let pieces = PowerEngine.pieces(schedule, day: kyiv(12), calendar: .kyiv)
        #expect(pieces.map(\.state) == [.on, .off, .on, .off, .on])
        #expect(pieces.first?.from == 0)
        #expect(pieces.last?.to == 1)
        #expect(zip(pieces, pieces.dropFirst()).allSatisfy { $0.to == $1.from })
        // Вечірній проміжок «світло є» триває до нічного можливого відключення наступної доби.
        #expect(pieces.last?.start == kyiv(18, 30))
        #expect(pieces.last?.end == kyiv(1, day: 11))
    }

    @Test func overnightOutageKeepsFullInterval() {
        let overnight = [Outage(start: kyiv(22), end: kyiv(2, day: 11), kind: .off)]
        let today = PowerEngine.pieces(overnight, day: kyiv(12), calendar: .kyiv)
        let tomorrow = PowerEngine.pieces(overnight, day: kyiv(12, day: 11), calendar: .kyiv)
        #expect(today.last == DayPiece(from: 22.0 / 24, to: 1, start: kyiv(22), end: kyiv(2, day: 11), state: .off))
        #expect(tomorrow.first?.to == 2.0 / 24)
        #expect(tomorrow.first?.start == kyiv(22))
    }

    @Test func emptyDayIsOnePowerOnPiece() {
        let pieces = PowerEngine.pieces([], day: kyiv(12), calendar: .kyiv)
        #expect(pieces.count == 1)
        #expect(pieces.first?.state == .on)
    }
}
