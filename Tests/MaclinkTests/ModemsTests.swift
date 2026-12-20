import XCTest
@testable import Maclink

final class ModemsTests: XCTestCase {

    func testModemChoicePerProfile() throws {
        var hf = RadioProfile.ft710
        XCTAssertEqual(hf.activeModem, .xara, "domyślnie XaraNext")
        hf.modem = .mercury
        XCTAssertEqual(hf.activeModem, .mercury)
        var fm = RadioProfile.ic706
        fm.modem = .mercury
        XCTAssertEqual(fm.activeModem, .xara, "Mercury tylko dla HF")
        let old = #"{"name":"Stary","kind":"hf"}"#
        XCTAssertEqual(try JSONDecoder().decode(RadioProfile.self, from: Data(old.utf8)).modem, .xara)
        XCTAssertEqual(ModemKind.mercury.serviceCode, "MERCURY")
        XCTAssertFalse(ModemKind.mercury.hasMonitor)
    }

    func testMercuryArguments() {
        var profile = RadioProfile.ft710
        profile.modem = .mercury
        let args = MercuryCommand.arguments(
            capture: "AppleUSBAudioEngine:C-Media Electronics Inc.:USB Audio Device:2120000:2,1",
            playback: "AppleUSBAudioEngine:C-Media Electronics Inc.:USB Audio Device:2120000:2,1",
            profile: profile, cat: ("127.0.0.1", 4532), configPath: "/tmp/mercury.ini", logPath: nil)
        XCTAssertEqual(args[args.firstIndex(of: "-x")! + 1], "coreaudio")
        XCTAssertEqual(args[args.firstIndex(of: "-p")! + 1], "8300", "ten sam port co XaraNext: Pat bez zmian")
        // PTT przez Hamlib „NET rigctl” (model 2) do serwera CAT Maclink.
        XCTAssertEqual(Array(args[args.firstIndex(of: "-P")!...].prefix(6)), ["-P", "hamlib", "-R", "2", "-A", "127.0.0.1:4532"])
        XCTAssertEqual(args[args.firstIndex(of: "-C")! + 1], "/tmp/mercury.ini")
        profile.pttMethod = .vox
        let vox = MercuryCommand.arguments(capture: "a", playback: "b", profile: profile, cat: ("127.0.0.1", 4532),
                                           configPath: "/tmp/m.ini", logPath: "/tmp/m.log")
        XCTAssertEqual(vox[vox.firstIndex(of: "-P")! + 1], "none")
        XCTAssertEqual(vox[vox.firstIndex(of: "-L")! + 1], "/tmp/m.log")
    }

    func testHostLinesFeedStatusParsers() {
        var buffer = HostLineBuffer()
        XCTAssertEqual(buffer.feed(Data("PTT ON\rBUS".utf8)), ["< PTT ON"])
        XCTAssertEqual(buffer.feed(Data("Y OFF\rCONNECTED SP5XTF YO4CIL-3 2300\r".utf8)),
                       ["< BUSY OFF", "< CONNECTED SP5XTF YO4CIL-3 2300"])
        var link = LinkStats()
        for line in ["< CONNECTED SP5XTF YO4CIL-3 2300", "< BITRATE (3) 600 bps TX"] {
            link.update(modemLine: line)
        }
        XCTAssertTrue(link.isConnected)
        XCTAssertEqual(link.peer, "YO4CIL-3")
        XCTAssertEqual(link.bitrate, 600)
        var status = ModemStatus()
        status.update(line: "< PTT ON")
        XCTAssertTrue(status.ptt)
    }

    func testPatServiceCodes() {
        let config = PatConfig.apply(to: [:], callsign: "SP5XTF", locator: "KO02md", bandwidth: 2300, serviceCodes: ["MERCURY"])
        XCTAssertEqual(config["service_codes"] as? [String], ["MERCURY"])
        XCTAssertEqual(PatConfig.apply(to: [:], callsign: "SP5XTF", locator: "", bandwidth: 500)["service_codes"] as? [String], ["PUBLIC"])
    }

    func testIonSettingsFile() throws {
        var profile = RadioProfile.ft710
        profile.modem = .ion
        profile.driveDb = "-10"
        let text = IonConfig.toml(call: "sp5xtf", grid: "KO02md", profile: profile, cat: ("127.0.0.1", 4532),
                                  audioIn: "USB Audio \"CODEC\"", audioOut: "USB Audio Device")
        XCTAssertTrue(text.contains("call = \"SP5XTF\""))
        XCTAssertTrue(text.contains("answer = false"), "Maclink jest klientem: ION nie odbiera wywołań")
        XCTAssertTrue(text.contains("host_enabled = true"))
        XCTAssertTrue(text.contains("host_port = 8300"))
        XCTAssertTrue(text.contains("backend = \"rigctld\""))
        XCTAssertTrue(text.contains("rigctld_addr = \"127.0.0.1:4532\""))
        XCTAssertTrue(text.contains("audio_in = \"USB Audio \\\"CODEC\\\"\""), "cudzysłowy w nazwie są zabezpieczone")
        XCTAssertTrue(text.contains("tx_level = 0.316"), "-10 dB = 0,316")
        XCTAssertEqual(IonConfig.path(base: "/X"), "/X/ion-home/Library/Application Support/Ion HF/ionhf.toml")
        XCTAssertEqual(ModemKind.ion.serviceCode, "IONHF")
        XCTAssertFalse(ModemKind.ion.patModeFilter)
        try text.write(toFile: NSTemporaryDirectory() + "maclink-ion-test.toml", atomically: true, encoding: .utf8)
    }

    func testData2GArguments() {
        var profile = RadioProfile.ft710
        profile.modem = .data2g
        let args = Data2GCommand.arguments(call: "sp5xtf", input: "USB Audio Device", output: "USB Audio Device",
                                           profile: profile, cat: ("127.0.0.1", 4532),
                                           configPath: "/tmp/data2g.conf", recordDir: nil)
        func value(_ flag: String) -> String? { args.firstIndex(of: flag).map { args[$0 + 1] } }
        XCTAssertEqual(value("--mycall"), "SP5XTF")
        XCTAssertEqual(value("--command-port"), "8300", "ten sam port co pozostałe modemy")
        XCTAssertEqual(value("--listen"), "127.0.0.1")
        XCTAssertEqual(value("--rig-model"), "2", "NET rigctl")
        XCTAssertEqual(value("--rig-device"), "127.0.0.1:4532")
        XCTAssertEqual(value("--ptt-method"), "cat")
        XCTAssertEqual(value("--output-volume"), "-10")
        XCTAssertEqual(value("--config"), "/tmp/data2g.conf", "własne ustawienia, nie samodzielnej instalacji")
        XCTAssertTrue(args.contains("--no-record"))
        XCTAssertEqual(ModemKind.data2g.serviceCode, "DATA2G")
        XCTAssertEqual(ModemKind.data2g.executableName, "data2g-host")
    }

    func testData2GDeviceUsesNameWhenUnique() {
        let devices = [(name: "MacBook Pro Speakers", uid: "BuiltIn"), (name: "USB Audio CODEC", uid: "usb-1")]
        XCTAssertEqual(Data2GDevice.spec(for: "usb-1", in: devices), "USB Audio CODEC")
        XCTAssertEqual(Data2GDevice.spec(for: "USB Audio CODEC", in: devices), "USB Audio CODEC")
        XCTAssertNil(Data2GDevice.spec(for: "missing", in: devices))
    }

    func testData2GDeviceUsesIndexForDuplicateNames() {
        let devices = [(name: "USB Audio CODEC", uid: "ic7300"), (name: "Speakers", uid: "b"), (name: "USB Audio CODEC", uid: "ic9700")]
        XCTAssertEqual(Data2GDevice.spec(for: "ic9700", in: devices), "2")
        XCTAssertEqual(Data2GDevice.spec(for: "ic7300", in: devices), "0")
    }

    func testData2GDeviceUsesIndexWhenNameIsPartOfAnother() {
        // Data2G szuka fragmentu nazwy: „USB Audio” trafiłby najpierw w „USB Audio CODEC”.
        let devices = [(name: "USB Audio CODEC", uid: "a"), (name: "USB Audio", uid: "b")]
        XCTAssertEqual(Data2GDevice.spec(for: "b", in: devices), "1")
        XCTAssertEqual(Data2GDevice.spec(for: "a", in: devices), "USB Audio CODEC")
    }
}
