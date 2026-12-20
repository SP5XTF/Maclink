import XCTest
@testable import Maclink

final class P2PTests: XCTestCase {
    func testRadioOnlyURL() {
        XCTAssertEqual(P2P.connectURL("varahf:///SR5WLK?bw=2750", mode: .radioOnly), "varahf:///SR5WLK?bw=2750&radio_only=true")
        XCTAssertEqual(P2P.connectURL("varafm:///SP5KAB", mode: .radioOnly), "varafm:///SP5KAB?radio_only=true")
        XCTAssertEqual(P2P.connectURL("varafm:///SP5KAB", mode: .winlink), "varafm:///SP5KAB")
        XCTAssertEqual(P2P.connectURL("varahf:///SP5ABC?bw=2300", mode: .p2p), "varahf:///SP5ABC?bw=2300")
    }

    func testRadioOnlyCallsign() {
        XCTAssertTrue(P2P.radioOnlyAllowed(callsign: "SP5XTF"))
        XCTAssertFalse(P2P.radioOnlyAllowed(callsign: "SP5XTF-7"))
    }

    func testCallsignValidation() {
        XCTAssertTrue(P2P.isValidCallsign("sp5abc"))
        XCTAssertTrue(P2P.isValidCallsign("SP5ABC-10"))
        XCTAssertFalse(P2P.isValidCallsign("SP5ABC-16"))
        XCTAssertFalse(P2P.isValidCallsign("ABCDEF"))
        XCTAssertFalse(P2P.isValidCallsign(""))
    }

    func testParseKHz() {
        XCTAssertEqual(P2P.parseKHz("7105.00"), 7_105_000)
        XCTAssertEqual(P2P.parseKHz("145 325,5"), 145_325_500)
        XCTAssertNil(P2P.parseKHz("abc"))
        XCTAssertNil(P2P.parseKHz("12"))
    }

    func testListenArgumentsAndInbound() {
        XCTAssertEqual(P2P.listenArguments(transport: "varafm", logPath: nil), ["--listen", "varafm", "interactive"])
        XCTAssertEqual(P2P.inboundCallsign(fromPatLine: "2026/12/11 12:30:01 Got connect (varahf:SP5ABC)"), "SP5ABC")
        XCTAssertNil(P2P.inboundCallsign(fromPatLine: "Connected to SR5WLK"))
    }

    func testP2POnlyHeaderParsed() {
        let raw = "Mid: ABC123\r\nBody: 2\r\nTo: SP5ABC\r\nFrom: SP5XTF\r\nSubject: t\r\nX-P2POnly: true\r\n\r\nhi"
        let message = B2F.parse(data: Data(raw.utf8), path: "/tmp/x.b2f", folder: .outbox)
        XCTAssertEqual(message?.p2pOnly, true)
    }
}
