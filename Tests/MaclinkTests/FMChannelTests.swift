import XCTest
@testable import Maclink

final class FMChannelTests: XCTestCase {
    func testSimplexCommands() {
        XCTAssertEqual(FMChannelSetup.simplex.rigctlCommands, ["R None", "U TONE 0", "U TSQL 0"])
        XCTAssertTrue(FMChannelSetup.simplex.isSimplex)
    }

    func testRepeaterWithToneCommands() {
        let setup = FMChannelSetup(shift: .minus, offsetHz: 600_000, toneHz: 88.5, toneSquelch: false)
        XCTAssertEqual(setup.rigctlCommands, ["R -", "O 600000", "C 885", "U TONE 1", "U TSQL 0"])
        XCTAssertFalse(setup.isSimplex)
    }

    func testToneSquelchCommands() {
        let setup = FMChannelSetup(shift: .plus, offsetHz: 7_600_000, toneHz: 123.0, toneSquelch: true)
        XCTAssertEqual(setup.rigctlCommands, ["R +", "O 7600000", "C 1230", "U TONE 1", "c 1230", "U TSQL 1"])
    }

    func testSummaryAndKey() {
        Loc.language = .pl
        defer { Loc.language = .pl }
        XCTAssertEqual(FMChannelSetup(shift: .minus, offsetHz: 600_000, toneHz: 88.5).summary, "przemiennik −600 kHz, subton 88.5 Hz")
        XCTAssertEqual(FMChannelSetup.simplex.summary, "simpleks, bez subtonu")
        XCTAssertEqual(FMChannelSetup.key(callsign: "sr5wlk", dialHz: 145_312_500), "SR5WLK|145312500")
        XCTAssertEqual(FMChannelSetup.ctcssTones.count, 50)
    }
}
