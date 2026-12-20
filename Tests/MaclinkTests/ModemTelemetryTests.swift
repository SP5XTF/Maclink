import XCTest
@testable import Maclink

final class ModemTelemetryTests: XCTestCase {

    /// Komunikat z testów samego modemu (xara-ui, messages.rs).
    private let statusJSON = #"{"t":"status","ts":1.5,"rx":{"rms":-6.02,"peak":-6.02,"clip":0},"tx":{"rms":-120,"peak":-120,"clip":0},"ptt":true,"busy":false,"tuning":false,"tune_left":0,"drive":0,"state":"Receiving","level":7,"peer":"N1CALL","bw":"2300","passband":[350,2650],"attempts":0,"retries":0,"afc":null,"sn":11.25,"bitrate":{"level":7,"bps":2412,"tx":false},"buffer":0,"calls":["N0CALL"],"dropped":0}"#

    private func object(_ json: String) throws -> [String: Any] {
        try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
    }

    func testParsesStatus() throws {
        let t = try XCTUnwrap(ModemTelemetry.parse(try object(statusJSON)))
        XCTAssertEqual(t.rx.rms, -6.02, accuracy: 0.001)
        XCTAssertEqual(t.tx.peak, -120)
        XCTAssertTrue(t.ptt)
        XCTAssertFalse(t.busy)
        XCTAssertEqual(t.state, "Receiving")
        XCTAssertEqual(t.level, 7)
        XCTAssertEqual(t.peer, "N1CALL")
        XCTAssertEqual(t.bandwidth, "2300")
        XCTAssertEqual(t.passband?.0, 350)
        XCTAssertEqual(t.passband?.1, 2650)
        XCTAssertNil(t.afcHz, "null w JSON to brak wartości")
        XCTAssertEqual(try XCTUnwrap(t.sn), 11.25, accuracy: 0.001)
        XCTAssertEqual(t.bitrate, 2412)
        XCTAssertFalse(t.bitrateTX)
        XCTAssertEqual(t.drive, 0)
    }

    func testParsesTuningState() throws {
        let json = statusJSON.replacingOccurrences(of: #""tuning":false,"tune_left":0"#, with: #""tuning":true,"tune_left":12.5"#)
        let t = try XCTUnwrap(ModemTelemetry.parse(try object(json)))
        XCTAssertTrue(t.tuning)
        XCTAssertEqual(t.tuneLeft, 12.5)
        XCTAssertFalse(try XCTUnwrap(ModemTelemetry.parse(try object(statusJSON))).tuning)
    }

    func testControlTokenEnablesUIControl() {
        var settings = Settings()
        settings.callsign = "SP5XTF"
        let args = settings.xaraArguments(recordPath: nil, logPath: nil, uiPort: 45100, uiToken: "abcdEFGH1234")
        XCTAssertTrue(args.contains("--ui-control"))
        XCTAssertEqual(args[args.firstIndex(of: "--ui-token")! + 1], "abcdEFGH1234")
        // Bez portu interfejsu nie ma też sterowania (modem by tego nie przyjął).
        XCTAssertFalse(settings.xaraArguments(recordPath: nil, logPath: nil, uiToken: "abcdEFGH1234").contains("--ui-control"))
    }

    func testIgnoresOtherMessages() throws {
        XCTAssertNil(ModemTelemetry.parse(try object(#"{"t":"hello","v":1}"#)))
        XCTAssertNil(WaterfallInfo.parse(try object(statusJSON)))
    }

    func testParsesWaterfallInfo() throws {
        let info = try XCTUnwrap(WaterfallInfo.parse(try object(#"{"t":"waterfall","row":1,"span":3000,"bins":512,"floor":-130,"step":0.5,"rate":11.72}"#)))
        XCTAssertEqual(info.span, 3000)
        XCTAssertEqual(info.bins, 512)
        XCTAssertEqual(info.floor, -130)
        XCTAssertEqual(info.step, 0.5)
    }

    func testParsesWaterfallRow() {
        // Format modemu: [1, 0, długość LE, wartości…]
        XCTAssertEqual(WaterfallBuffer.parseRow(Data([1, 0, 3, 0, 10, 20, 30])), [10, 20, 30])
        XCTAssertNil(WaterfallBuffer.parseRow(Data([2, 0, 1, 0, 5])), "inny rodzaj ramki")
        XCTAssertNil(WaterfallBuffer.parseRow(Data([1, 0, 9, 0, 5])), "za krótka ramka")
        let long = [UInt8](repeating: 7, count: 512)
        XCTAssertEqual(WaterfallBuffer.parseRow(Data([1, 0, 0, 2] + long))?.count, 512)
    }

    func testBufferKeepsNewestFirstAndLimitsSize() {
        var buffer = WaterfallBuffer(capacity: 3)
        for v in 1...5 {
            buffer.append([UInt8(v)])
        }
        XCTAssertEqual(buffer.rows.map(\.values), [[5], [4], [3]])
    }

    func testContrastFollowsNoiseFloor() {
        var buffer = WaterfallBuffer()
        for _ in 0..<10 {
            buffer.append([UInt8](repeating: 60, count: 100) + [200])
        }
        let c = buffer.contrast()
        XCTAssertEqual(c.low, 60)
        XCTAssertEqual(c.high, 160, "zakres najwyżej 50 dB (100 jednostek) nad szumem")
        XCTAssertEqual(WaterfallBuffer().contrast().low, 0)
    }

    /// W FM modem liczy widmo do 6 kHz, a radio przenosi ok. 0,3–3 kHz: martwa połowa
    /// nie może zaniżyć progu szumu (inaczej całe pasmo świeci na biało).
    func testFMContrastIgnoresDeadPartOfSpectrum() {
        var buffer = WaterfallBuffer()
        let bins = 512
        for _ in 0..<40 {
            var row = [UInt8](repeating: 36, count: bins)            // -112 dB poza pasmem radia
            for i in 26..<256 { row[i] = 140 }                         // szum FM w paśmie 0,3–3 kHz
            buffer.append(row)
        }
        let whole = buffer.contrast()
        XCTAssertEqual(whole.low, 36, "z całego widma próg szumu wypada w martwej części")
        let band = WaterfallBuffer.bins(for: (350, 2650), span: 6000, count: bins)
        XCTAssertEqual(band, 29..<227)
        let passband = buffer.contrast(bins: band)
        XCTAssertEqual(passband.low, 140, "z pasma sygnału próg szumu jest właściwy")
        XCTAssertEqual(passband.high, 200)
    }

    func testVisibleSpan() {
        XCTAssertEqual(WaterfallBuffer.visibleSpan(span: 3000, passband: (350, 2650)), 3000, "HF bez zmian")
        XCTAssertEqual(WaterfallBuffer.visibleSpan(span: 6000, passband: (350, 2650)), 3500)
        XCTAssertEqual(WaterfallBuffer.visibleSpan(span: 6000, passband: (300, 4600)), 6000, "FM wide zostaje szerokie")
        XCTAssertEqual(WaterfallBuffer.visibleSpan(span: 6000, passband: nil), 6000)
    }

    func testTransmitRowsDoNotAffectReceiveContrast() {
        var buffer = WaterfallBuffer()
        for _ in 0..<10 {
            buffer.append([UInt8](repeating: 60, count: 100))
        }
        // Nadawanie: bardzo głośne wiersze (biel na całym paśmie).
        for _ in 0..<10 {
            buffer.append([UInt8](repeating: 250, count: 100), tx: true)
        }
        XCTAssertEqual(buffer.contrast().low, 60, "kontrast odbioru liczony bez wierszy z nadawania")
        XCTAssertEqual(buffer.contrast(tx: true).low, 250)
        XCTAssertEqual(buffer.rows.filter(\.tx).count, 10)
    }

    func testTransmitTrackerHangover() {
        var tracker = TransmitTracker()
        XCTAssertEqual(tracker.classify(pttNow: false).tx, false)
        // Włączenie PTT: wiersz z nadawania i oznaczenie wstecz poprzednich.
        let start = tracker.classify(pttNow: true)
        XCTAssertTrue(start.tx)
        XCTAssertEqual(start.markPrevious, TransmitTracker.leadRows)
        let next = tracker.classify(pttNow: true)
        XCTAssertTrue(next.tx)
        XCTAssertEqual(next.markPrevious, 0, "wstecz tylko raz, przy włączeniu")
        // Po zwolnieniu PTT jeszcze kilka wierszy zawiera dźwięk z nadawania i przełączania.
        for _ in 0..<TransmitTracker.hangoverRows {
            XCTAssertTrue(tracker.classify(pttNow: false).tx)
        }
        XCTAssertFalse(tracker.classify(pttNow: false).tx)
    }

    func testLeadRowsAreMarkedBackwards() {
        var buffer = WaterfallBuffer()
        var tracker = TransmitTracker()
        // Odbiór, potem głośny wiersz, zanim przyszła informacja o PTT.
        for value: UInt8 in [60, 60, 60, 250] {
            let d = tracker.classify(pttNow: false)
            buffer.markLatestAsTransmit(d.markPrevious)
            buffer.append([value], tx: d.tx)
        }
        let d = tracker.classify(pttNow: true)
        buffer.markLatestAsTransmit(d.markPrevious)
        buffer.append([250], tx: d.tx)
        XCTAssertEqual(buffer.rows.map(\.tx), [true, true, true, false, false])
        XCTAssertEqual(buffer.contrast().low, 60, "głośne wiersze nie psują kontrastu odbioru")
    }

    func testTransmitPaletteIsDim() {
        let table = WaterfallPalette.transmitTable(low: 100, high: 190)
        XCTAssertLessThanOrEqual(Int(table[255].0), 100, "nawet najgłośniejszy wiersz z nadawania jest ciemny")
        XCTAssertLessThan(Int(table[0].0), Int(table[255].0))
    }

    func testPalette() {
        XCTAssertTrue(WaterfallPalette.rgb(0) == (0, 0, 0))
        XCTAssertTrue(WaterfallPalette.rgb(1) == (255, 255, 255))
        XCTAssertTrue(WaterfallPalette.rgb(-5) == (0, 0, 0), "wartości spoza zakresu są przycinane")
        let table = WaterfallPalette.table(low: 60, high: 150)
        XCTAssertEqual(table.count, 256)
        XCTAssertTrue(table[0] == (0, 0, 0))
        XCTAssertTrue(table[255] == (255, 255, 255))
    }

    func testModemGetsUIPort() {
        var settings = Settings()
        settings.callsign = "SP5XTF"
        let args = settings.xaraArguments(recordPath: nil, logPath: nil, uiPort: 45100)
        XCTAssertEqual(args[args.firstIndex(of: "--ui-port")! + 1], "45100")
        XCTAssertFalse(args.contains("--ui-control"), "bez tokenu tylko podgląd")
        XCTAssertFalse(settings.xaraArguments(recordPath: nil, logPath: nil).contains("--ui-port"))
    }
}
