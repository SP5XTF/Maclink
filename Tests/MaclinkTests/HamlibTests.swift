import XCTest
@testable import Maclink

final class HamlibTests: XCTestCase {

    /// Fragment prawdziwego wyjścia `rigctld -l` z Hamlib 4.7.2.
    private let listing = """
     Rig #  Mfg                    Model                   Version         Status      Macro
         1  Hamlib                 Dummy                   20240709.0      Stable      RIG_MODEL_DUMMY
         2  Hamlib                 NET rigctl              20250211.0      Stable      RIG_MODEL_NETRIGCTL
         4  FLRig                  FLRig                   20260130.0      Stable      RIG_MODEL_FLRIG
         5  TRXManager             TRXManager 5.7.630+     20210613.0      Stable      RIG_MODEL_TRXMANAGER_RIG
      1049  Yaesu                  FT-710                  20241118.7      Stable      RIG_MODEL_FT710
      3011  Icom                   IC-706MkIIG             20250517.2      Stable      RIG_MODEL_IC706MKIIG
      3073  Icom                   IC-7300                 20250517.14     Stable      RIG_MODEL_IC7300
    """

    func testParsesModelList() throws {
        let models = RigModel.parseList(listing)
        XCTAssertEqual(models.count, 7)
        let ic706 = try XCTUnwrap(models.first { $0.id == 3011 })
        XCTAssertEqual(ic706.manufacturer, "Icom")
        XCTAssertEqual(ic706.name, "IC-706MkIIG")
        XCTAssertEqual(ic706.status, "Stable")
        XCTAssertEqual(ic706.displayName, "Icom IC-706MkIIG")
        XCTAssertEqual(models.first { $0.id == 2 }?.name, "NET rigctl", "nazwy ze spacjami")
        XCTAssertEqual(models.first { $0.id == 5 }?.name, "TRXManager 5.7.630+")
        XCTAssertEqual(models.first { $0.id == 1049 }?.displayName, "Yaesu FT-710")
        XCTAssertTrue(RigModel.parseList("brak tabeli").isEmpty)
    }

    func testRigctldArgumentsForIC706() {
        var config = HamlibConfig()
        config.model = 3011
        config.serialPort = "/dev/cu.usbserial-10"
        config.serialSpeed = 9600
        config.civAddress = "58"
        config.ptt = .rts
        let args = config.rigctldArguments(port: 4540)
        XCTAssertEqual(args, [
            "-m", "3011", "-r", "/dev/cu.usbserial-10", "-s", "9600",
            "-T", "127.0.0.1", "-t", "4540", "-P", "RTS", "-C", "civaddr=0x58",
        ])
        XCTAssertTrue(config.isComplete)
    }

    func testSeparatePTTPortAndExtraConf() {
        var config = HamlibConfig()
        config.model = 1049
        config.serialPort = "/dev/cu.SLAB_USBtoUART"
        config.ptt = .dtr
        config.pttPort = "/dev/cu.SLAB_USBtoUART2"
        config.civAddress = "0x94"
        config.extraConf = "serial_handshake=None"
        let args = config.rigctldArguments(port: 5000)
        XCTAssertEqual(args[args.firstIndex(of: "-p")! + 1], "/dev/cu.SLAB_USBtoUART2")
        XCTAssertEqual(args[args.firstIndex(of: "-C")! + 1], "civaddr=0x94,serial_handshake=None")

        config.ptt = .rig
        XCTAssertFalse(config.rigctldArguments(port: 5000).contains("-p"), "osobny port PTT tylko dla RTS/DTR")
        config.civAddress = "zz"
        XCTAssertEqual(config.confList, "serial_handshake=None", "błędny adres CI-V jest pomijany")
    }

    func testIncompleteConfig() {
        var config = HamlibConfig()
        XCTAssertFalse(config.isComplete)
        config.model = 3011
        XCTAssertFalse(config.isComplete)
        config.serialPort = "/dev/cu.usbserial-10"
        XCTAssertTrue(config.isComplete)
    }

    func testOldProfilesUseExternalServer() throws {
        let old = #"{"name":"FT-710","kind":"hf","rigPort":4532}"#
        let profile = try JSONDecoder().decode(RadioProfile.self, from: Data(old.utf8))
        XCTAssertEqual(profile.catSource, .external)
        XCTAssertEqual(profile.hamlib, HamlibConfig())
    }

    func testBundledModelList() {
        let models = RigModel.bundled
        XCTAssertGreaterThan(models.count, 300)
        XCTAssertEqual(Set(models.map(\.id)).count, models.count, "numery modeli są unikalne")
        XCTAssertEqual(models.first { $0.id == 1049 }?.displayName, "Yaesu FT-710")
        XCTAssertEqual(models.first { $0.id == 3011 }?.displayName, "Icom IC-706MkIIG")
        // Lista wbudowana jest zgodna z tym, co podaje rigctld tej wersji.
        for rig in RigModel.parseList(listing) {
            XCTAssertEqual(models.first { $0.id == rig.id }, rig)
        }
    }

    func testSearchIgnoresHyphensAndSpaces() {
        let ic705 = RigModel(id: 3085, manufacturer: "Icom", name: "IC-705", status: "Stable")
        for query in ["IC-705", "IC705", "ic 705", "icom705", "705", "3085", ""] {
            XCTAssertTrue(ic705.matches(query), "„\(query)” powinno znaleźć IC-705")
        }
        XCTAssertFalse(ic705.matches("IC-7300"))
        XCTAssertFalse(ic705.matches("FT-710"))
        XCTAssertEqual(RigModel.bundled.filter { $0.matches("IC705") }.map(\.id), [3085])
        XCTAssertTrue(RigModel.bundled.contains { $0.matches("ft710") && $0.id == 1049 })
    }

    func testModeAliases() {
        // Sprawdzone z rigctld 4.7.2: po „M PKTFM 0” polecenie „m” zwraca „FM-D”.
        XCTAssertTrue(Hamlib.sameMode("FM-D", "PKTFM"))
        XCTAssertTrue(Hamlib.sameMode("PKTUSB", "USB-D"))
        XCTAssertTrue(Hamlib.sameMode("usb", "USB"))
        XCTAssertFalse(Hamlib.sameMode("USB", "PKTUSB"))
        XCTAssertFalse(Hamlib.sameMode("FM", "PKTFM"))
    }

    func testPresets() {
        XCTAssertEqual(RadioProfile.ft710.hamlib.model, 1049)
        XCTAssertEqual(RadioProfile.ic706.hamlib.model, 3011)
        XCTAssertEqual(RadioProfile.ic706.hamlib.ptt, .rts)
        XCTAssertEqual(RadioProfile.ic706.catSource, .external, "domyślnie zostaje dotychczasowy program CAT")
    }

    func testModemPTTFollowsCATEndpoint() {
        var settings = Settings()
        settings.callsign = "SP5XTF"
        let args = settings.xaraArguments(recordPath: nil, logPath: nil, cat: ("127.0.0.1", 4544))
        XCTAssertEqual(args[args.firstIndex(of: "--ptt")! + 1], "rigctld:127.0.0.1:4544")
        let external = settings.xaraArguments(recordPath: nil, logPath: nil)
        XCTAssertEqual(external[external.firstIndex(of: "--ptt")! + 1], "rigctld:127.0.0.1:4532")
    }
}
