import XCTest
@testable import Maclink

final class HybridTests: XCTestCase {

    override func setUp() {
        super.setUp()
        Loc.language = .pl
    }

    // MARK: MPS

    func testParsesHybridStationList() {
        let output = """
        2026/12/26 12:00:00 komunikat Pat
        mps callsign forwarding type
        N0CALL       automatic
        N1CALL       manual
        N2CALL       unknown
        """
        XCTAssertEqual(HybridStation.parseList(output), [
            HybridStation(callsign: "N0CALL", forwarding: .automatic),
            HybridStation(callsign: "N1CALL", forwarding: .manual),
            HybridStation(callsign: "N2CALL", forwarding: .unknown),
        ])
        XCTAssertEqual(HybridStation.parseList("No message pickup stations found.\n"), [])
    }

    func testParsesMyStations() {
        let output = "mps callsign timestamp\r\nN0CALL       2026-12-26 10:11:12\r\nN1CALL       2026-12-26 10:11:13\r\n"
        XCTAssertEqual(MPS.parseMine(output), ["N0CALL", "N1CALL"])
        XCTAssertEqual(MPS.parseMine("No message pickup stations configured for your callsign.\n"), [])
    }

    func testMPSCommands() {
        XCTAssertEqual(MPS.commands(from: ["N0CALL", "N1CALL"], to: ["n1call", "N0CALL"]), [], "ta sama lista")
        XCTAssertEqual(MPS.commands(from: ["N0CALL"], to: ["N0CALL", "N1CALL"]), [["mps", "add", "N1CALL"]],
                       "dodanie nie kasuje dotychczasowych")
        XCTAssertEqual(MPS.commands(from: ["N0CALL", "N1CALL"], to: ["N1CALL", "N2CALL"]),
                       [["mps", "clear"], ["mps", "add", "N1CALL"], ["mps", "add", "N2CALL"]])
        XCTAssertEqual(MPS.commands(from: ["N0CALL"], to: []), [["mps", "clear"]])
    }

    // MARK: Test echo

    private func message(_ id: String, _ folder: MailFolder, subject: String, to: String = "N1CALL",
                         minute: Double = 0) -> MailMessage {
        MailMessage(id: id, path: "/tmp/\(id).b2f", folder: folder, from: "N0CALL", to: [to], cc: [],
                    subject: subject, date: Date(timeIntervalSince1970: minute * 60), body: "x",
                    unread: false, attachments: [])
    }

    func testEchoEntriesMatchReplyByMessageID() {
        let entries = EchoTest.entries(
            outbox: [message("AAAAAAAAAAAA", .outbox, subject: "/ping/", minute: 3), message("X", .outbox, subject: "ping")],
            sent: [message("BBBBBBBBBBBB", .sent, subject: "/PING/", minute: 2),
                   message("CCCCCCCCCCCC", .sent, subject: "/ping/", to: "N2CALL", minute: 1)],
            received: [message("R1", .inbox, subject: "Echo from N2CALL for CCCCCCCCCCCC.", minute: 9)])
        XCTAssertEqual(entries.map(\.id), ["AAAAAAAAAAAA", "BBBBBBBBBBBB", "CCCCCCCCCCCC"])
        XCTAssertEqual(entries.map(\.state), [.waiting, .sent, .returned(Date(timeIntervalSince1970: 540))])
        XCTAssertEqual(entries.last?.station, "N2CALL")
    }

    /// W sesji innej niż radio-only test echo znika z „Do wysłania”, a potem wraca bez zmian.
    func testEchoTestIsHeldOutsideRadioOnly() throws {
        let root = NSTemporaryDirectory() + "maclink-hybrid-" + UUID().uuidString
        defer { try? FileManager.default.removeItem(atPath: root) }
        try FileManager.default.createDirectory(atPath: root + "/out", withIntermediateDirectories: true)
        func write(_ id: String, _ subject: String) throws {
            let text = "Mid: \(id)\r\nBody: 4\r\nDate: 2026/12/26 10:00\r\nFrom: N0CALL\r\nSubject: \(subject)\r\nTo: N1CALL\r\n\r\ntest\r\n"
            try Data(text.utf8).write(to: URL(fileURLWithPath: root + "/out/\(id).b2f"))
        }
        try write("AAAAAAAAAAAA", "/ping/")
        try write("BBBBBBBBBBBB", "zwykła")
        let store = MailboxStore(userPath: root)

        XCTAssertEqual(try store.holdEchoTests(), 1)
        XCTAssertEqual(store.load(.outbox).map(\.id), ["BBBBBBBBBBBB"])
        XCTAssertEqual(try store.holdEchoTests(), 0)
        XCTAssertTrue(store.customFolders().isEmpty, "odłożone testy nie są folderem poczty")

        store.releaseEchoTests()
        XCTAssertEqual(Set(store.load(.outbox).map(\.id)), ["AAAAAAAAAAAA", "BBBBBBBBBBBB"])
    }

    func testRadioOnlyTarget() {
        let base = "varahf:///N1CALL?bw=500"
        XCTAssertTrue(P2P.isRadioOnly(P2P.connectURL(base, mode: .radioOnly)))
        XCTAssertFalse(P2P.isRadioOnly(P2P.connectURL(base, mode: .winlink)))
        XCTAssertFalse(P2P.isRadioOnly("telnet"))
    }

    // MARK: Filtr odbiornika

    func testFilterFollowsModemBandwidth() {
        var profile = RadioProfile.ft710
        profile.bandwidth = 500
        XCTAssertEqual(profile.filterCandidates.first, 0, "dla 500 Hz zwykły filtr radia")
        for bandwidth in [2300, 2750] {
            profile.bandwidth = bandwidth
            XCTAssertEqual(profile.filterCandidates.first, 3000)
        }
        profile.modem = .ardop
        profile.ardopBandwidth = 500
        XCTAssertEqual(profile.filterCandidates.first, 0)
        profile.ardopBandwidth = 1000
        XCTAssertEqual(profile.filterCandidates.first, 3000)
        profile.modem = .mercury
        XCTAssertEqual(profile.filterCandidates.first, 3000)
        profile.filterWidth = .keep
        XCTAssertEqual(profile.filterCandidates.first, -1)
        // FM: bez zmian względem wcześniejszych wersji.
        var fm = RadioProfile.ic706
        fm.filterWidth = .keep
        XCTAssertEqual(fm.filterCandidates, [0, 3000])
    }

    func testTooNarrowFilter() {
        var profile = RadioProfile.ft710
        profile.bandwidth = 2300
        XCTAssertTrue(profile.filterTooNarrow(passband: 600))
        XCTAssertFalse(profile.filterTooNarrow(passband: 3000))
        XCTAssertFalse(profile.filterTooNarrow(passband: 0), "radio nie podało szerokości")
        profile.bandwidth = 500
        XCTAssertFalse(profile.filterTooNarrow(passband: 600))
        XCTAssertFalse(RadioProfile.ic706.filterTooNarrow(passband: 600))
    }

    func testOldProfileGetsAutomaticFilter() throws {
        var object = try XCTUnwrap(JSONSerialization.jsonObject(with: JSONEncoder().encode(RadioProfile.ft710)) as? [String: Any])
        object["filterWidth"] = nil
        let profile = try JSONDecoder().decode(RadioProfile.self, from: JSONSerialization.data(withJSONObject: object))
        XCTAssertEqual(profile.filterWidth, .auto)
        var changed = Settings()
        changed.mps = ["N0CALL"]
        changed.profile.filterWidth = .keep
        let back = try JSONDecoder().decode(Settings.self, from: JSONEncoder().encode(changed))
        XCTAssertEqual(back.mps, ["N0CALL"])
        XCTAssertEqual(back.profile.filterWidth, .keep)
    }
}
