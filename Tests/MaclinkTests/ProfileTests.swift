import XCTest
@testable import Maclink

final class ProfileTests: XCTestCase {

    private let station = Station(
        callsign: "SR5WLK", grid: "KO02", distanceKm: 12, azimuth: 90,
        mode: "VARA FM", dialHz: 145_050_000, centerHz: 145_050_000, url: ""
    )

    func testDefaultsHaveHFAndFMProfiles() {
        let settings = Settings()
        XCTAssertEqual(settings.profiles.count, 2)
        XCTAssertEqual(settings.profile.kind, .hf)
        XCTAssertEqual(settings.profiles[1].kind, .fm)
        XCTAssertEqual(settings.profiles[1].rigPort, 4599)
    }

    func testFMModemArguments() {
        var settings = Settings()
        settings.callsign = "SP5XTF"
        settings.activeProfileID = settings.profiles[1].id
        settings.captureDevice = "USB Audio CODEC"
        settings.playbackDevice = "USB Audio CODEC"
        let args = settings.xaraArguments(recordPath: nil, logPath: nil)
        XCTAssertEqual(args[args.firstIndex(of: "--fm")! + 1], "narrow")
        XCTAssertFalse(args.contains("--hf"))
        XCTAssertEqual(args[args.firstIndex(of: "--ptt")! + 1], "rigctld:127.0.0.1:4599")
        XCTAssertEqual(args[args.firstIndex(of: "--capture")! + 1], "USB Audio CODEC")
        XCTAssertFalse(args.contains("--waveform"), "wybór kluczowania dotyczy tylko HF")

        settings.profile.fmWide = true
        settings.profile.pttMethod = .vox
        let wide = settings.xaraArguments(recordPath: nil, logPath: nil)
        XCTAssertEqual(wide[wide.firstIndex(of: "--fm")! + 1], "wide")
        XCTAssertEqual(wide[wide.firstIndex(of: "--ptt")! + 1], "vox")
    }

    func testProfileSpecificBehaviour() {
        let hf = RadioProfile.ft710
        let fm = RadioProfile.ic706
        XCTAssertEqual(hf.rigMode, "PKTUSB")
        XCTAssertEqual(fm.rigMode, "FM")
        XCTAssertEqual(hf.patTransport, "varahf")
        XCTAssertEqual(fm.patTransport, "varafm")
        XCTAssertEqual(fm.connectURL(to: station), "varafm:///SR5WLK")
        XCTAssertEqual(hf.connectURL(to: station), "varahf:///SR5WLK?bw=500")
        XCTAssertTrue(fm.bands.contains("2m"))
        XCTAssertFalse(hf.bands.contains("2m"))
    }

    func testRadioModeChoice() throws {
        var hf = RadioProfile.ft710
        XCTAssertEqual(hf.rigMode, "PKTUSB")
        hf.rigMode = "USB"
        XCTAssertEqual(hf.hfRigMode, "USB")
        XCTAssertEqual(hf.fmRigMode, "FM", "tryb FM się nie zmienia")

        var ic706 = RadioProfile.ic706
        XCTAssertEqual(ic706.rigMode, "FM")
        ic706.kind = .hf
        XCTAssertEqual(ic706.rigMode, "USB", "IC-706 nie ma trybu danych na KF")

        XCTAssertEqual(RadioProfile.rigModes(for: .hf).map(\.mode), ["PKTUSB", "USB"])
        XCTAssertEqual(RadioProfile.rigModes(for: .fm).map(\.mode), ["FM", "PKTFM"])

        // Profil zapisany przed wprowadzeniem wyboru trybu dostaje tryby domyślne.
        let old = #"{"name":"Stary","kind":"hf"}"#
        let decoded = try JSONDecoder().decode(RadioProfile.self, from: Data(old.utf8))
        XCTAssertEqual(decoded.rigMode, "PKTUSB")
    }

    func testPatConnectArguments() throws {
        var profile = RadioProfile.ic706
        XCTAssertEqual(profile.patConnectArguments(target: "varafm:///SP5KAB", logPath: nil),
                       ["connect", "varafm:///SP5KAB"])
        profile.ignoreBusy = true
        XCTAssertEqual(profile.patConnectArguments(target: "varafm:///SP5KAB", logPath: "/tmp/p.log"),
                       ["--log", "/tmp/p.log", "--ignore-busy", "connect", "varafm:///SP5KAB"],
                       "opcje Pat przed poleceniem connect")
        let old = #"{"name":"Stary","kind":"fm"}"#
        XCTAssertFalse(try JSONDecoder().decode(RadioProfile.self, from: Data(old.utf8)).ignoreBusy)
    }

    func testFavoriteIsPerProfile() {
        var settings = Settings()
        settings.favoriteCallsign = "OE3XEC"
        settings.favoriteDialHz = 3_607_000
        settings.activeProfileID = settings.profiles[1].id
        XCTAssertNil(settings.favoriteStation)
        settings.favoriteCallsign = "SR5WLK"
        settings.favoriteDialHz = 145_050_000
        XCTAssertEqual(settings.favoriteStation?.centerHz, 145_050_000, "w FM VFO = częstotliwość bramki")
        settings.activeProfileID = settings.profiles[0].id
        XCTAssertEqual(settings.favoriteStation?.callsign, "OE3XEC")
    }

    func testMigratesOldFlatSettings() throws {
        let json = #"{"callsign":"SP5XTF","captureDevice":"USB Audio Device","bandwidth":2300,"rigPort":4532,"driveDb":"-8","favoriteCallsign":"OE3XEC","favoriteDialHz":3607000}"#
        let settings = try JSONDecoder().decode(Settings.self, from: Data(json.utf8))
        XCTAssertEqual(settings.profiles.count, 2)
        XCTAssertEqual(settings.profile.kind, .hf)
        XCTAssertEqual(settings.bandwidth, 2300)
        XCTAssertEqual(settings.driveDb, "-8")
        XCTAssertEqual(settings.favoriteCallsign, "OE3XEC")
        XCTAssertEqual(settings.profiles[1].name, "IC-706MKIIG (FM)")
    }

    func testRoundTripKeepsProfiles() throws {
        var settings = Settings()
        settings.activeProfileID = settings.profiles[1].id
        settings.profile.name = "Moje FM"
        let data = try JSONEncoder().encode(settings)
        let decoded = try JSONDecoder().decode(Settings.self, from: data)
        XCTAssertEqual(decoded, settings)
        XCTAssertEqual(decoded.profile.name, "Moje FM")
    }
}
