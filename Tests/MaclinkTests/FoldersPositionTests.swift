import XCTest
@testable import Maclink

final class FoldersPositionTests: XCTestCase {

    override func setUp() {
        super.setUp()
        Loc.language = .pl
    }

    // MARK: Foldery własne

    func testFolderIdentity() {
        let custom = MailFolder.custom("Ćwiczenia SP5")
        XCTAssertTrue(custom.isCustom)
        XCTAssertEqual(custom.customName, "Ćwiczenia SP5")
        XCTAssertEqual(custom.title, "Ćwiczenia SP5")
        XCTAssertEqual(custom.icon, "folder")
        XCTAssertFalse(MailFolder.inbox.isCustom)
        XCTAssertEqual(MailFolder.inbox.title, "Odebrane")
        XCTAssertTrue(MailFolder.sent.isOutgoing)
        XCTAssertFalse(custom.isOutgoing)
        XCTAssertTrue(MailFolder.isValidName("Ćwiczenia"))
        XCTAssertFalse(MailFolder.isValidName("  "))
        XCTAssertFalse(MailFolder.isValidName("a/b"))
        XCTAssertFalse(MailFolder.isValidName(".ukryty"))
    }

    func testCreateRenameDeleteFolderKeepsMessages() throws {
        let root = NSTemporaryDirectory() + "maclink-folders-\(UUID().uuidString)"
        defer { try? FileManager.default.removeItem(atPath: root) }
        let store = MailboxStore(userPath: root)
        try FileManager.default.createDirectory(atPath: store.directory(.inbox), withIntermediateDirectories: true)
        let path = store.directory(.inbox) + "/ABC123.b2f"
        let b2f = "Mid: ABC123\r\nDate: 2026/11/25 22:00\r\nType: Private\r\nFrom: SP5KAB\r\nTo: SP5XTF\r\nSubject: Test\r\nMbo: SP5KAB\r\nBody: 4\r\n\r\nTest\r\n"
        try Data(b2f.utf8).write(to: URL(fileURLWithPath: path))

        let folder = try store.createFolder("Ćwiczenia")
        XCTAssertEqual(store.customFolders(), [folder])
        try store.move(path: path, to: folder)
        XCTAssertEqual(store.load(folder).map(\.id), ["ABC123"])

        let renamed = try store.renameFolder(folder, to: "Archiwum ćwiczeń")
        XCTAssertEqual(store.load(renamed).count, 1)
        XCTAssertEqual(Set(store.loadAll().keys), Set(MailFolder.allCases + [renamed]))

        try store.deleteFolder(renamed)
        XCTAssertTrue(store.customFolders().isEmpty)
        XCTAssertEqual(store.load(.archive).map(\.id), ["ABC123"], "wiadomości z usuniętego folderu trafiają do Archiwum")
    }

    // MARK: Wyszukiwanie i sortowanie

    private func message(_ id: String, subject: String, from: String, body: String, minutes: Double) -> MailMessage {
        let b2f = "Mid: \(id)\r\nDate: 2026/11/25 22:00\r\nType: Private\r\nFrom: \(from)\r\nTo: SP5XTF\r\nSubject: \(subject)\r\nMbo: X\r\nBody: \(body.utf8.count)\r\n\r\n\(body)\r\n"
        var m = B2F.parse(data: Data(b2f.utf8), path: "/tmp/\(id).b2f", folder: .inbox)!
        // Pola ustawiamy wprost: nagłówki Winlink są w Latin-1, więc polskie litery
        // z pliku B2F nie przeszłyby dekodowania 1:1.
        m.subject = subject
        m.body = body
        m.date = Date(timeIntervalSince1970: minutes * 60)
        return m
    }

    func testSearchIgnoresCaseAndPolishLetters() {
        let list = [
            message("1", subject: "Żółw na 2 m", from: "SP5KAB", body: "test", minutes: 1),
            message("2", subject: "Raport", from: "SP5XYZ", body: "Łączność przez bramkę", minutes: 2),
            message("3", subject: "Inne", from: "oe3xec@winlink.org", body: "nic", minutes: 3),
        ]
        XCTAssertEqual(MessageFilter.apply(list, query: "zolw", sort: .newest).map(\.id), ["1"])
        XCTAssertEqual(MessageFilter.apply(list, query: "lacznosc", sort: .newest).map(\.id), ["2"], "przeszukiwana jest też treść")
        XCTAssertEqual(MessageFilter.apply(list, query: "OE3XEC", sort: .newest).map(\.id), ["3"])
        XCTAssertEqual(MessageFilter.apply(list, query: "sp5 raport", sort: .newest).map(\.id), ["2"], "wszystkie słowa muszą pasować")
        XCTAssertEqual(MessageFilter.apply(list, query: "", sort: .newest).map(\.id), ["3", "2", "1"])
        XCTAssertEqual(MessageFilter.apply(list, query: "", sort: .oldest).map(\.id), ["1", "2", "3"])
        XCTAssertEqual(MessageFilter.apply(list, query: "", sort: .subject).map(\.id), ["3", "2", "1"])
    }

    // MARK: Raport pozycji

    func testMaidenhead() throws {
        let c = try XCTUnwrap(Maidenhead.center(of: "KO02md"))
        XCTAssertEqual(c.lat, 52.1458, accuracy: 0.001)
        XCTAssertEqual(c.lon, 21.0417, accuracy: 0.001)
        XCTAssertEqual(Maidenhead.locator(lat: 52.2297, lon: 21.0122), "KO02mf", "centrum Warszawy")
        XCTAssertEqual(Maidenhead.locator(lat: c.lat, lon: c.lon), "KO02md")
        XCTAssertEqual(Maidenhead.locator(lat: 48.20, lon: 16.37)?.prefix(4), "JN88", "Wiedeń")
        XCTAssertNotNil(Maidenhead.center(of: "KO02"))
        XCTAssertNil(Maidenhead.center(of: "XYZ"))
        XCTAssertNil(Maidenhead.locator(lat: 95, lon: 0))
    }

    func testPositionReportArguments() {
        XCTAssertEqual(PositionReport.parseCoordinate("52,2297", limit: 90), 52.2297)
        XCTAssertNil(PositionReport.parseCoordinate("120", limit: 90))
        let report = PositionReport(latitude: 52.2297, longitude: -21.0122, comment: "QRV 145.500 żółw")
        XCTAssertEqual(report.patArguments, ["position", "--latlon", "52.22970,-21.01220", "--comment", "QRV 145.500 zólw"], "ó jest w Latin-1, ż nie")
        XCTAssertEqual(PositionReport(latitude: 1, longitude: 2, comment: " ").patArguments.count, 3)
    }
}
