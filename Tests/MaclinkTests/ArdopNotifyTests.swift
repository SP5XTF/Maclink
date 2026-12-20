import XCTest
@testable import Maclink

final class ArdopNotifyTests: XCTestCase {
    func testArdopDriveLevel() {
        XCTAssertEqual(ArdopCommand.driveLevel(db: "0"), 100)
        XCTAssertEqual(ArdopCommand.driveLevel(db: "-6"), 50)
        XCTAssertEqual(ArdopCommand.driveLevel(db: "-10"), 32)
        XCTAssertEqual(ArdopCommand.driveLevel(db: "-60"), 1)
        XCTAssertEqual(ArdopCommand.driveLevel(db: "3"), 100)
    }

    func testArdopArgumentsAndURL() {
        var profile = RadioProfile()
        profile.driveDb = "-6"
        let args = ArdopCommand.arguments(input: "USB Audio CODEC", output: "2", profile: profile, logDir: nil)
        XCTAssertEqual(args, ["--nologfile", "--webgui", "8514", "--hostcommands", "DRIVELEVEL 50", "8515", "USB Audio CODEC", "2"])
        XCTAssertEqual(ArdopCommand.connectURL(callsign: "SR5WLK", bandwidth: 2000), "ardop:///SR5WLK?bw=2000MAX")
    }

    func testArdopProfileTransport() {
        var profile = RadioProfile()
        profile.kind = .hf
        profile.modem = .ardop
        XCTAssertEqual(profile.patTransport, "ardop")
        XCTAssertFalse(profile.activeModem.usesVaraHost)
        profile.modem = .xara
        XCTAssertEqual(profile.patTransport, "varahf")
    }

    func testPatConfigArdopSection() {
        let config = PatConfig.apply(to: [:], callsign: "sp5xtf", locator: "KO02", bandwidth: 2300,
                                     ardop: (bandwidth: 1000, ptt: true, cat: "127.0.0.1:4532"))
        let ardop = config["ardop"] as? [String: Any]
        XCTAssertEqual(ardop?["addr"] as? String, "localhost:8515")
        XCTAssertEqual(ardop?["rig"] as? String, "maclink")
        XCTAssertEqual(ardop?["ptt_ctrl"] as? Bool, true)
        let rigs = config["hamlib_rigs"] as? [String: Any]
        XCTAssertEqual((rigs?["maclink"] as? [String: Any])?["address"] as? String, "127.0.0.1:4532")

        let plain = PatConfig.apply(to: config, callsign: "SP5XTF", locator: "KO02", bandwidth: 2300)
        XCTAssertNil((plain["hamlib_rigs"] as? [String: Any])?["maclink"])
        XCTAssertEqual((plain["ardop"] as? [String: Any])?["ptt_ctrl"] as? Bool, false)
    }

    func testNewMailDetection() {
        func message(_ id: String) -> MailMessage {
            MailMessage(id: id, path: "", folder: .inbox, from: "SP5BOM", to: ["SP5XTF"], cc: [], subject: "test " + id,
                        date: nil, body: "", unread: true, attachments: [])
        }
        let current = [message("A"), message("B"), message("C")]
        XCTAssertTrue(MailNotifier.newMessages(previous: nil, current: current).isEmpty)
        XCTAssertEqual(MailNotifier.newMessages(previous: ["A"], current: current).map(\.id), ["B", "C"])
        Loc.language = .pl
        let text = MailNotifier.content(for: [message("B")])
        XCTAssertEqual(text.title, "Nowa wiadomość Winlink")
        XCTAssertEqual(text.body, "SP5BOM: test B")
        XCTAssertNil(MailNotifier.badge(unread: 0))
        XCTAssertEqual(MailNotifier.badge(unread: 4), "4")
    }
}
