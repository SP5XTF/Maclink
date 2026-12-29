import XCTest
@testable import Maclink

final class RadioTests: XCTestCase {

    override func setUp() {
        super.setUp()
        // Testy sprawdzają teksty polskie niezależnie od języka systemu.
        Loc.language = .pl
    }

    func testParsesStationRow() throws {
        let row = "OE3XEC    [JN78LC] 627    226 VARA 2750         3.616.00 MHz   3.617.50 MHz   N/A varahf:///OE3XEC?bw=2750&freq=3616"
        let station = try XCTUnwrap(Station.parseRow(row))
        XCTAssertEqual(station.callsign, "OE3XEC")
        XCTAssertEqual(station.distanceKm, 627)
        XCTAssertEqual(station.mode, "VARA 2750")
        XCTAssertEqual(station.dialHz, 3_616_000)
        XCTAssertEqual(station.centerHz, 3_617_500)
        XCTAssertEqual(station.connectURL(bandwidth: 500), "varahf:///OE3XEC?bw=500")
    }

    func testIgnoresHeaderAndNoise() {
        let text = """
        callsign  [gridsq] dist    Az mode(s)           dial freq    center freq url
        OE3XEC    [JN78LC] 627    226 VARA 2750         3.616.00 MHz   3.617.50 MHz   N/A varahf:///OE3XEC?bw=2750&freq=3616
        Missing mycall
        """
        XCTAssertEqual(Station.parseList(text).count, 1)
    }

    func testModemStatusFromModemLines() {
        var status = ModemStatus()
        status.update(line: "     3.110 < PTT ON")
        XCTAssertTrue(status.ptt)
        status.update(line: "     5.000 < PTT OFF")
        XCTAssertFalse(status.ptt)
        status.update(line: "     9.070   rx c25 f1 hits 15 sn -2.0 end 9.036 Calling")
        XCTAssertEqual(status.lastSN, -2)
        XCTAssertEqual(status.rxFrames, 1)
        status.update(line: "    14.160 < CONNECTED SP5XTF OE3XEC 500")
        XCTAssertTrue(status.connected)
        status.update(line: "    73.900 < DISCONNECTED")
        XCTAssertFalse(status.connected)
    }

    func testLinkStatsFromModemLines() throws {
        var link = LinkStats()
        let start = Date(timeIntervalSince1970: 1000)
        link.update(modemLine: "     9.070 < BITRATE (4)  88 bps TX", now: start)
        XCTAssertEqual(link.bitrate, 88)
        XCTAssertEqual(link.level, 4)
        XCTAssertTrue(link.bitrateIsTX)
        XCTAssertFalse(link.isConnected)

        link.update(modemLine: "    14.160 < CONNECTED SP5XTF OE3XEC 500", now: start)
        XCTAssertEqual(link.peer, "OE3XEC")
        XCTAssertTrue(link.isConnected)

        link.update(modemLine: "    19.490 < BITRATE (3)  61 bps RX", now: start)
        XCTAssertEqual(link.speedText, "61 bit/s · P3")
        XCTAssertFalse(link.bitrateIsTX)


        link.update(modemLine: "    73.900 < DISCONNECTED", now: start.addingTimeInterval(60))
        XCTAssertFalse(link.isConnected)
        XCTAssertEqual(try XCTUnwrap(link.lastDuration), 60, accuracy: 0.001)
        XCTAssertEqual(link.disconnectedAt, start.addingTimeInterval(60))
        // Linie ramek modemu nie zmieniają stanu.
        link.update(modemLine: "    14.160   tx c54 f1 Receiving", now: start)
        XCTAssertFalse(link.isConnected)
    }

    func testLinkStatsFromPatLines() {
        var link = LinkStats()
        link.update(patLine: "2026/11/16 23:15:40 Receiving [Your New Winlink Account] [offset 0]")
        XCTAssertEqual(link.transferTitle, "Your New Winlink Account")
        XCTAssertTrue(link.transferReceiving)
        XCTAssertEqual(link.transferText, "Odbieram „Your New Winlink Account” 0%")
        link.update(patLine: "Your New Winlink Account:  45%")
        XCTAssertEqual(link.transferPercent, 45)
        link.update(patLine: "Your New Winlink Account: 100%")
        XCTAssertNil(link.transferTitle)

        link.update(patLine: "2026/11/16 23:16:01 Transmitting [Test: z Maclink] [offset 0]")
        XCTAssertEqual(link.transferTitle, "Test: z Maclink")
        XCTAssertFalse(link.transferReceiving)
        link.update(patLine: "Test: z Maclink:  60%")
        XCTAssertEqual(link.transferPercent, 60)

        // Zwykłe linie dziennika nie zmieniają postępu.
        link.update(patLine: "2026/11/16 23:15:11 Connected to OE3XEC (vara)")
        XCTAssertEqual(link.transferTitle, "Test: z Maclink")
        XCTAssertEqual(link.transferPercent, 60)
        link.update(patLine: "Test: z Maclink: 100%")
        XCTAssertNil(link.transferTitle)
    }

    func testAudioDeviceListDoesNotCrash() {
        // Lista zależy od komputera; sprawdzamy tylko spójność danych.
        for device in AudioDevices.all() {
            XCTAssertFalse(device.name.isEmpty)
            XCTAssertGreaterThanOrEqual(device.inputChannels + device.outputChannels, 0)
        }
        XCTAssertTrue(AudioDevices.inputs().allSatisfy { $0.inputChannels > 0 })
        XCTAssertTrue(AudioDevices.outputs().allSatisfy { $0.outputChannels > 0 })
    }

    func testTrafficFormatting() {
        XCTAssertEqual(LinkStats.clock(75), "1:15")
        XCTAssertEqual(LinkStats.bytes(433), "433 B")
        XCTAssertEqual(LinkStats.bytes(1430), "1,4 kB")
        XCTAssertEqual(LinkStats.bytes(25_400), "25 kB")
        XCTAssertEqual(LinkStats.bytes(2_100_000), "2,1 MB")
        var link = LinkStats()
        link.bytesSent = 433
        link.bytesReceived = 293
        XCTAssertEqual(link.trafficText, "↑433 B ↓293 B")
    }

    func testTxTimingFromModemLog() throws {
        let log = """
        2026-11-16T22:15:00.686Z      3.110 < PTT ON
        2026-11-16T22:15:02.576Z      5.000 < PTT OFF
        2026-11-16T22:15:03.965Z      6.400 < PTT ON
        2026-11-16T22:15:05.467Z      7.900 < PTT OFF
        """
        let timing = TxTiming.analyze(debugLog: log)
        XCTAssertEqual(timing.frames, 2)
        XCTAssertEqual(try XCTUnwrap(timing.medianRatio), 1.0, accuracy: 0.01)
        XCTAssertEqual(timing.isHealthy, true)
    }

    func testModemArguments() {
        var settings = Settings()
        settings.bandwidth = 2300
        settings.driveDb = "-10"
        settings.txBufferMs = 150
        let args = settings.xaraArguments(recordPath: nil, logPath: "/tmp/m.log")
        XCTAssertEqual(args[args.firstIndex(of: "--hf")! + 1], "2300")
        XCTAssertEqual(args[args.firstIndex(of: "--drive-db")! + 1], "-10")
        XCTAssertEqual(args[args.firstIndex(of: "--tx-buffer-ms")! + 1], "150")
        XCTAssertEqual(args[args.firstIndex(of: "--log")! + 1], "/tmp/m.log")
        XCTAssertFalse(args.contains("--record"))
        XCTAssertFalse(args.contains("--vara-dir"))
        XCTAssertEqual(args[args.firstIndex(of: "--waveform")! + 1], "legacy", "obecne kluczowanie także po 2027 roku")
        XCTAssertFalse(args.contains("--vara-dir"))
        XCTAssertFalse(args.contains("--debug-log"))
    }

    func testFavoriteStation() throws {
        var settings = Settings()
        XCTAssertNil(settings.favoriteStation)
        settings.favoriteCallsign = "OE3XEC"
        settings.favoriteDialHz = 3_616_000
        let station = try XCTUnwrap(settings.favoriteStation)
        XCTAssertEqual(station.dialText, "3616.00")
        XCTAssertEqual(station.connectURL(bandwidth: 500), "varahf:///OE3XEC?bw=500")
    }

    func testOldModemPathSwitchesToBundled() throws {
        let json = "{\"xaraPath\":\"\(Settings.legacyXaraPath)\"}"
        let settings = try JSONDecoder().decode(Settings.self, from: Data(json.utf8))
        XCTAssertTrue(settings.usesBundledXara)

        let custom = #"{"xaraPath":"/opt/xara/bin/xara"}"#
        let other = try JSONDecoder().decode(Settings.self, from: Data(custom.utf8))
        XCTAssertFalse(other.usesBundledXara)
        XCTAssertNil(other.resolvedXaraPath(), "nieistniejący plik nie jest uznawany za modem")
    }

    func testSettingsDecodeToleratesMissingFields() throws {
        let json = #"{"callsign":"SP5XTF","driveDb":"-8"}"#
        // Starsze ustawienia nie miały lokatora.
        let settings = try JSONDecoder().decode(Settings.self, from: Data(json.utf8))
        XCTAssertEqual(settings.driveDb, "-8")
        XCTAssertEqual(settings.rigPort, 4532)
        XCTAssertEqual(settings.locator, "")
    }
}
