import XCTest
@testable import Maclink

final class RecordsTests: XCTestCase {

    func testAddressBookRecordsAndRanks() {
        var book = AddressBook()
        let t0 = Date(timeIntervalSince1970: 1000)
        book.recordUse(["tomek.nowak@example.com", "SP5KAB"], at: t0)
        book.recordUse(["Tomek.Nowak@example.com"], at: t0.addingTimeInterval(60))
        XCTAssertEqual(book.contacts.count, 2, "wielkość liter nie tworzy duplikatów")
        XCTAssertEqual(book.sorted.first?.address, "tomek.nowak@example.com")
        XCTAssertEqual(book.sorted.first?.useCount, 2)
        book.upsert(address: "SP5KAB", name: "Bramka Warszawa")
        XCTAssertEqual(book.contacts.first { $0.address == "SP5KAB" }?.label, "Bramka Warszawa <SP5KAB>")
        book.remove(address: "sp5kab")
        XCTAssertEqual(book.contacts.count, 1)
    }

    func testSuggestions() {
        var book = AddressBook()
        book.recordUse(["tomek.nowak@example.com", "tadeusz@example.com", "SP5XTF"])
        book.upsert(address: "SP5XTF", name: "Tomasz Mac")
        XCTAssertTrue(book.suggestions(for: "to").contains { $0.address == "tomek.nowak@example.com" })
        XCTAssertTrue(book.suggestions(for: "to").contains { $0.address == "SP5XTF" }, "po początku słowa w nazwie")
        XCTAssertFalse(book.suggestions(for: "to").contains { $0.address == "tadeusz@example.com" })
        XCTAssertTrue(book.suggestions(for: "").isEmpty)
        XCTAssertFalse(book.suggestions(for: "to", excluding: ["tomek.nowak@example.com"]).contains { $0.address == "tomek.nowak@example.com" },
                       "adres już wpisany nie jest podpowiadany")
    }

    func testAddressFieldCompletion() {
        XCTAssertEqual(AddressBook.currentToken(in: "SP5KAB, tom"), "tom")
        XCTAssertEqual(AddressBook.currentToken(in: "tom"), "tom")
        XCTAssertEqual(AddressBook.completedAddresses(in: "SP5KAB; jan@x.pl, tom"), ["SP5KAB", "jan@x.pl"])
        XCTAssertEqual(AddressBook.complete(field: "SP5KAB, tom", with: "tomek.nowak@example.com"),
                       "SP5KAB, tomek.nowak@example.com, ")
        XCTAssertEqual(AddressBook.complete(field: "", with: "SP5KAB"), "SP5KAB, ")
    }

    func testHistoryKeepsNewestAndCaps() {
        var history = ConnectionHistory()
        for i in 0..<(ConnectionHistory.capacity + 5) {
            history.add(HistoryEntry(date: Date(timeIntervalSince1970: Double(i)), station: "S\(i)", profileName: "FT-710 (HF)",
                                     link: "hf", dialHz: 3_607_000, mode: "VARA 2750", connected: i % 2 == 0,
                                     received: 0, sent: 1, bytesSent: 77, bytesReceived: 172, duration: 78))
        }
        XCTAssertEqual(history.entries.count, ConnectionHistory.capacity)
        XCTAssertEqual(history.entries.first?.station, "S\(ConnectionHistory.capacity + 4)", "najnowsza na górze")
    }

    func testFavoriteStation() {
        let station = Station(callsign: "SP5KAB", grid: "KO02", distanceKm: 10, azimuth: 0, mode: "VARA FM",
                              dialHz: 144_925_000, centerHz: 144_925_000, url: "")
        let fav = FavoriteStation(station: station, kind: .fm, profileID: nil)
        XCTAssertEqual(fav.id, "SP5KAB|144925000|fm")
        XCTAssertEqual(fav.station.dialHz, 144_925_000)
        XCTAssertEqual(RadioProfile.ic706.connectURL(to: fav.station), "varafm:///SP5KAB")
    }

    func testRecordsSurviveJSONRoundTrip() throws {
        var book = AddressBook()
        book.recordUse(["SP5KAB"], at: Date(timeIntervalSince1970: 1_700_000_000))
        var history = ConnectionHistory()
        history.add(HistoryEntry(date: Date(timeIntervalSince1970: 1_700_000_000), station: "OE3XEC", profileName: "FT-710 (HF)",
                                 link: "hf", dialHz: 3_607_000, mode: "VARA 2750", connected: true,
                                 received: 0, sent: 0, bytesSent: 77, bytesReceived: 172, duration: 78))
        let encoder = JSONEncoder(); encoder.dateEncodingStrategy = .iso8601
        let decoder = JSONDecoder(); decoder.dateDecodingStrategy = .iso8601
        XCTAssertEqual(try decoder.decode(AddressBook.self, from: encoder.encode(book)), book)
        XCTAssertEqual(try decoder.decode(ConnectionHistory.self, from: encoder.encode(history)), history)
    }

    func testSortKeys() {
        var book = AddressBook()
        book.recordUse(["zenon@example.com", "SP5KAB", "adam@example.com"])
        book.upsert(address: "SP5KAB", name: "Bramka")
        let az = book.contacts.sorted { $0.sortName < $1.sortName }.map(\.address)
        XCTAssertEqual(az, ["adam@example.com", "SP5KAB", "zenon@example.com"], "A–Z po nazwie, a bez nazwy po adresie")

        let near = Station(callsign: "SP5KAB", grid: "KO02", distanceKm: 12, azimuth: 0, mode: "VARA FM", dialHz: 1, centerHz: 1, url: "")
        let unknown = Station(callsign: "X", grid: "", distanceKm: nil, azimuth: nil, mode: "VARA FM", dialHz: 1, centerHz: 1, url: "")
        XCTAssertLessThan(near.distanceSort, unknown.distanceSort, "stacje bez odległości na końcu")
    }

    func testStationQualityBandAndSearch() throws {
        let withQual = try XCTUnwrap(Station.parseRow("OH8STN    [KP25QC] 1459   8  VARA 500        7.043.50 MHz   7.045.00 MHz   49% varahf:///OH8STN?bw=500&freq=7043.5"))
        XCTAssertEqual(withQual.quality, 49)
        XCTAssertEqual(withQual.band, "40m")
        XCTAssertEqual(withQual.azimuthText, "008")
        let noQual = try XCTUnwrap(Station.parseRow("SP5KAB    [KO02ng] 19    61  VARA FM      144.925.00 MHz 144.925.00 MHz   N/A varafm:///SP5KAB"))
        XCTAssertNil(noQual.quality)
        XCTAssertEqual(noQual.qualityText, "—")
        XCTAssertEqual(noQual.band, "2m")
        XCTAssertLessThan(noQual.qualitySort, withQual.qualitySort, "brak prognozy na końcu przy sortowaniu malejącym")
        XCTAssertTrue(withQual.matches("oh8"))
        XCTAssertTrue(withQual.matches(""))
        XCTAssertFalse(withQual.matches("SP5"))
    }

    func testStationSortIsRemembered() {
        for key in StationSortKey.allCases where key != .band {
            XCTAssertEqual(StationSortKey.matching(key.order), key)
            XCTAssertFalse(StationSortKey.isReversed(key.order, for: key))
            let reversed = key.order(reversed: true)
            XCTAssertEqual(StationSortKey.matching(reversed), key)
            XCTAssertTrue(StationSortKey.isReversed(reversed, for: key), "kierunek po kliknięciu nagłówka też się zapamiętuje")
        }
        XCTAssertEqual(StationSortKey(rawValue: StationSortKey.quality.rawValue), .quality)
        XCTAssertEqual(MessageSort(rawValue: MessageSort.oldest.rawValue), .oldest)
    }
}
