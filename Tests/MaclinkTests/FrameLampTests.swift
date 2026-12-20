import XCTest
@testable import Maclink

final class FrameLampTests: XCTestCase {

    /// Linie z prawdziwych dzienników modemu (HF z OE3XEC, FM z SP5KAB).
    func testHFFrames() {
        func k(_ line: String) -> FrameKind? { FrameKind.classify(line, fm: false)?.kind }
        XCTAssertEqual(k("    21.330   rx c2 f1 hits 15 sn 0.0 end 21.296 HeaderSent"), .nack)
        XCTAssertEqual(k("    43.570   rx L2 [+] end 43.531 Receiving"), .data)
        XCTAssertEqual(k("    15.950   tx L4x1 HeaderSent"), .data)
        XCTAssertEqual(k("    63.020   tx c49 f0 Break"), .brk)
        XCTAssertEqual(k("    74.560   rx c50 f0 hits 28 sn -4.3 end 74.528 Receiving"), .idle)
        XCTAssertEqual(k("    86.820   tx c12 f0 Sending"), .req)
        XCTAssertEqual(k("    82.850   tx c46 f0 Qrt"), .qrt)
        XCTAssertEqual(k("    50.270   tx c7 f0 Receiving"), .ack)
        XCTAssertNil(k("     4.150   tx c26 f0+ Calling"), "wywołanie nie jest ramką z lampki")
        XCTAssertNil(k("     2.940 < BUSY ON"))
        XCTAssertEqual(FrameKind.classify("    15.950   tx L4x1 HeaderSent", fm: false)?.tx, true)
        XCTAssertEqual(FrameKind.classify("    43.570   rx L2 [+] end 43.531 Receiving", fm: false)?.tx, false)
    }

    func testFMFrames() {
        func k(_ line: String) -> FrameKind? { FrameKind.classify(line, fm: true)?.kind }
        XCTAssertEqual(k("    19.850   rx rec15 [+] end 19.788 Receiving"), .data)
        XCTAssertEqual(k("    24.420   tx rec15x1 lead 2 Sending"), .data)
        XCTAssertNil(k("    15.020   tx rec0x1 lead 21 Calling"), "rec0 to wywołanie")
        XCTAssertEqual(k("    23.020   tx c4 lead 2 AwaitGo"), .brk)
        XCTAssertEqual(k("    34.290   rx c3 hits 30 lead 25 end 34.272 FqWait"), .qrt)
        XCTAssertEqual(k("    29.620   rx c20 hits 30 lead 27 end 29.600 Receiving"), .idle)
        XCTAssertEqual(k("    19.850   tx c1 lead 2 Receiving"), .ack)
        XCTAssertNil(k("    17.690   rx c23 hits 30 lead 12 end 17.672 Calling"), "odpowiedź na wywołanie")
    }

    func testThroughputHistory() {
        var history = ThroughputHistory(window: 10)
        let t0 = Date(timeIntervalSince1970: 0)
        history.add(bps: 41, tx: false, at: t0)
        history.add(bps: 41, tx: false, at: t0.addingTimeInterval(0.1))
        XCTAssertEqual(history.points.count, 1, "co 100 ms ten sam stan – jeden punkt")
        history.add(bps: 175, tx: true, at: t0.addingTimeInterval(0.2))
        XCTAssertEqual(history.points.count, 2, "zmiana prędkości zapisuje się od razu")
        history.add(bps: 82, tx: false, at: t0.addingTimeInterval(20))
        XCTAssertEqual(history.points.map(\.bps), [82], "starsze niż okno są usuwane")
        XCTAssertEqual(history.peak, 82)
    }

    func testGreenPalette() {
        XCTAssertTrue(WaterfallPalette.rgb(0, style: .green) == (0, 0, 0))
        let mid = WaterfallPalette.rgb(0.5, style: .green)
        XCTAssertTrue(mid.1 > mid.0 && mid.1 > mid.2, "w połowie skali dominuje zieleń")
        XCTAssertEqual(WaterfallPalette.table(low: 0, high: 100, style: .green).count, 256)
    }
}
