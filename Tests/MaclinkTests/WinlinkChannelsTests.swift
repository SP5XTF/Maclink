import XCTest
@testable import Maclink

final class WinlinkChannelsTests: XCTestCase {

    /// Fragment prawdziwej odpowiedzi SERVICE („INQUIRY: …”) odebranej przez VARA FM.
    private let body = """
    {"Channels":
    [{"Callsign":"4G1JKA","Gridsquare":"PK04OP","Frequency":7065000,"Mode":50,"Hours":"00-23","ServiceCode":"PUBLIC"},
    {"Callsign":"8P6BWS","Gridsquare":"GK03ED","Frequency":3647000,"Mode":19,"Hours":"00-23","ServiceCode":"PUBLIC"},
    {"Callsign":"8P6BWS","Gridsquare":"GK03ED","Frequency":3647000,"Mode":43,"Hours":"00-23","ServiceCode":"PUBLIC"},
    {"Callsign":"8P6BWS","Gridsquare":"GK03ED","Frequency":3647000,"Mode":54,"Hours":"00-23","ServiceCode":"PUBLIC"},
    {"Callsign":"8S5GNE","Gridsquare":"JO89PB","Frequency":5356000,"Mode":53,"Hours":"00-23","ServiceCode":"PUBLIC"},
    {"Callsign":"AA5AF","Gridsquare":"EL19AN","Frequency":3586000,"Mode":50,"Hours":"00-23","ServiceCode":"PUBLIC"},
    {"Callsign":"SP5KAB","Gridsquare":"KO02MF","Frequency":144925000,"Mode":51,"Hours":"00-23","ServiceCode":"PUBLIC"}]}
    """

    func testParsesChannelList() throws {
        let channels = try XCTUnwrap(WinlinkChannelList.parse(body: body))
        XCTAssertEqual(channels.count, 7)
        XCTAssertEqual(channels[0].callsign, "4G1JKA")
        XCTAssertEqual(channels[0].frequency, 7_065_000)
        XCTAssertEqual(channels[3].modeName, "VARA 2750")
        XCTAssertNil(channels[1].modeName, "Pactor (19) nie jest VARA")
        XCTAssertNil(WinlinkChannelList.parse(body: "Zwykła wiadomość"))
        XCTAssertTrue(WinlinkChannelList.isChannelMessage(from: "SERVICE", subject: "INQUIRY: E8H2DW6LDH5A"))
        XCTAssertFalse(WinlinkChannelList.isChannelMessage(from: "SP5KAB", subject: "INQUIRY: X"))
    }

    func testStationsForProfileAndBand() throws {
        let list = WinlinkChannelList(received: Date(), messageID: "E8H2DW6LDH5A",
                                      channels: try XCTUnwrap(WinlinkChannelList.parse(body: body)))
        let hf80 = list.stations(kind: .hf, band: "80m", myLocator: "KO02md")
        XCTAssertEqual(Set(hf80.map(\.callsign)), ["8P6BWS", "AA5AF"], "tylko VARA HF z pasma 80 m")
        let aa5af = try XCTUnwrap(hf80.first { $0.callsign == "AA5AF" })
        XCTAssertEqual(aa5af.centerHz, 3_586_000)
        XCTAssertEqual(aa5af.dialHz, 3_584_500, "w HF radio stroi się 1,5 kHz niżej")
        XCTAssertEqual(aa5af.mode, "VARA")
        let fm = list.stations(kind: .fm, band: "2m", myLocator: "KO02md")
        XCTAssertEqual(fm.map(\.callsign), ["SP5KAB"])
        XCTAssertEqual(fm.first?.dialHz, 144_925_000, "w FM bez przesunięcia")
        XCTAssertLessThan(try XCTUnwrap(fm.first?.distanceKm), 30)
        XCTAssertEqual(list.stations(kind: .hf, band: "60m", myLocator: "KO02md").map(\.mode), ["VARA 500"])
    }

    func testDistanceAndBand() {
        // Warszawa (KO02) – Wiedeń (JN88): ok. 550 km na południowy zachód.
        let path = Geo.path(from: Maidenhead.center(of: "KO02md")!, to: Maidenhead.center(of: "JN88ee")!)
        XCTAssertEqual(path.km, 555, accuracy: 30)
        XCTAssertEqual(path.bearing, 215, accuracy: 15)
        XCTAssertEqual(Band.name(for: 3_607_000), "80m")
        XCTAssertEqual(Band.name(for: 144_925_000), "2m")
        XCTAssertNil(Band.name(for: 1_000_000))
    }

    func testRequestMatchesWinlinkFormat() {
        let key = "0123456789ABCDEF0123456789ABCDEF"
        XCTAssertEqual(ChannelListRequest.recipient, "INQUIRY")
        XCTAssertEqual(ChannelListRequest.subject, "CMSWEBSVC")
        // Ten sam układ co w zamówieniu z MacWinlink, ale tylko z trybami VARA HF.
        XCTAssertEqual(ChannelListRequest.body(kind: .hf, apiKey: " \(key) "),
                       "/gateway/channel/report?format=json&key=\(key)&ServiceCodes=PUBLIC&FrequencyMinimum=1800000&FrequencyMaximum=71000000&Modes=50,53,54")
        XCTAssertTrue(ChannelListRequest.body(kind: .fm, apiKey: key).hasSuffix("&Modes=51,52"))
        XCTAssertTrue(ChannelListRequest.isValidKey(key))
        XCTAssertFalse(ChannelListRequest.isValidKey("abc"))
        XCTAssertFalse(ChannelListRequest.isValidKey(String(repeating: "Z", count: 32)))
    }

    func testFallsBackToPatKey() {
        XCTAssertNil(ChannelListRequest.effectiveKey(""))
        XCTAssertNil(ChannelListRequest.effectiveKey("zly"))
        XCTAssertEqual(ChannelListRequest.effectiveKey(" 0123456789ABCDEF0123456789ABCDEF "), "0123456789ABCDEF0123456789ABCDEF")
    }

    func testResolvedKeyPrefersUserEntered() {
        // W testach nie ma wbudowanego klucza (Info.plist bez wartości), więc działa sama gałąź użytkownika.
        XCTAssertEqual(ChannelListRequest.resolvedKey(userEntered: " 0123456789ABCDEF0123456789ABCDEF "),
                       "0123456789ABCDEF0123456789ABCDEF")
        XCTAssertEqual(ChannelListRequest.resolvedKey(userEntered: "zly"), ChannelListRequest.builtInKey)
    }

    func testParsesServiceError() throws {
        // Dokładnie jak w odpowiedzi SERVICE (ze znakiem „=” zamiast „:”).
        let body = #"{"ErrorCode":-1,"ErrorMessage"="Unable to process request. Please try again later."}"#
        let error = try XCTUnwrap(WinlinkChannelList.parseError(body: body))
        XCTAssertEqual(error.code, -1)
        XCTAssertEqual(error.message, "Unable to process request. Please try again later.")
        XCTAssertNil(WinlinkChannelList.parse(body: body))
        XCTAssertNil(WinlinkChannelList.parseError(body: #"{"Channels":[]}"#))
        XCTAssertTrue(WinlinkChannelList.isServiceMessage(from: "SERVICE"))
    }

    func testHFAndFMRepliesAreMerged() throws {
        let hf = try XCTUnwrap(WinlinkChannelList.parse(body: body)).filter(\.isVaraHF)
        // Odpowiedź na zamówienie FM (fragment prawdziwej, z kodami 51 i 52).
        let fmBody = """
        {"Channels":[{"Callsign":"4F1PH-10","Gridsquare":"PK02NH","Frequency":145220000,"Mode":52,"Hours":"00-23","ServiceCode":"PUBLIC"},
        {"Callsign":"4G1CLT-10","Gridsquare":"PK04KJ","Frequency":145220000,"Mode":51,"Hours":"00-23","ServiceCode":"PUBLIC"}]}
        """
        let fm = try XCTUnwrap(WinlinkChannelList.parse(body: fmBody))
        XCTAssertEqual(fm.compactMap(\.modeName), ["VARA FM WIDE", "VARA FM"])

        let t0 = Date(timeIntervalSince1970: 1000)
        let afterHF = WinlinkChannelList(received: t0, messageID: "HF1", channels: hf)
        let afterFM = afterHF.merging(fm, received: t0.addingTimeInterval(3600), messageID: "FM1")
        XCTAssertEqual(afterFM.channels.filter(\.isVaraHF).count, hf.count, "lista HF zostaje po odpowiedzi FM")
        XCTAssertEqual(afterFM.channels.filter(\.isVaraFM).count, 2)
        XCTAssertEqual(afterFM.importedIDs, ["HF1", "FM1"])

        // Nowa odpowiedź HF zastępuje tylko kanały HF.
        let newHF = Array(hf.prefix(1))
        let again = afterFM.merging(newHF, received: t0.addingTimeInterval(7200), messageID: "HF2")
        XCTAssertEqual(again.channels.filter(\.isVaraHF).count, 1)
        XCTAssertEqual(again.channels.filter(\.isVaraFM).count, 2)
        XCTAssertEqual(again.stations(kind: .fm, band: "2m", myLocator: "KO02md").count, 2)
    }
}
