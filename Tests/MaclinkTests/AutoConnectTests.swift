import XCTest
@testable import Maclink

final class AutoConnectTests: XCTestCase {
    private var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Europe/Warsaw")!
        return c
    }

    private func date(_ h: Int, _ m: Int, _ s: Int = 0, day: Int = 10) -> Date {
        calendar.date(from: DateComponents(year: 2026, month: 12, day: day, hour: h, minute: m, second: s))!
    }

    func testAlignedToInterval() {
        XCTAssertEqual(AutoConnectSettings.nextFire(after: date(22, 56), intervalMinutes: 30, calendar: calendar), date(23, 0))
        XCTAssertEqual(AutoConnectSettings.nextFire(after: date(23, 0), intervalMinutes: 30, calendar: calendar), date(23, 30))
        XCTAssertEqual(AutoConnectSettings.nextFire(after: date(22, 56), intervalMinutes: 60, calendar: calendar), date(23, 0))
        XCTAssertEqual(AutoConnectSettings.nextFire(after: date(13, 5), intervalMinutes: 240, calendar: calendar), date(16, 0))
    }

    func testCrossesMidnight() {
        XCTAssertEqual(AutoConnectSettings.nextFire(after: date(23, 40), intervalMinutes: 30, calendar: calendar), date(0, 0, day: 11))
        // 7 h nie dzieli doby: o północy liczenie zaczyna się od nowa.
        XCTAssertEqual(AutoConnectSettings.nextFire(after: date(22, 0), intervalMinutes: 420, calendar: calendar), date(0, 0, day: 11))
    }

    func testDefaultsAndDecoding() throws {
        let settings = AutoConnectSettings()
        XCTAssertFalse(settings.enabled)
        XCTAssertEqual(settings.intervalMinutes, 60)
        let decoded = try JSONDecoder().decode(AutoConnectSettings.self, from: JSONEncoder().encode(settings))
        XCTAssertEqual(decoded, settings)
    }
}
