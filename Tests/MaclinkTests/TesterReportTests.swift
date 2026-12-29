import XCTest
@testable import Maclink

final class TesterReportTests: XCTestCase {
    private var directory = ""

    override func setUp() {
        super.setUp()
        Loc.language = .pl
        directory = NSTemporaryDirectory() + "maclink-log-" + UUID().uuidString
    }

    override func tearDown() {
        try? FileManager.default.removeItem(atPath: directory)
        super.tearDown()
    }

    func testReportHasAllSections() {
        var report = TesterReport()
        report.note = "  Nie nadaje na 2300 Hz\n"
        report.facts = [("Maclink", "1.12.3"), ("Mac", "Mac16,12")]
        report.profile = "{ \"bandwidth\" : 2300 }"
        report.log = "10:00:00.000 [CAT] radio"
        let text = report.text
        for part in ["Nie nadaje na 2300 Hz", "Maclink: 1.12.3", "Mac: Mac16,12", "\"bandwidth\" : 2300", "[CAT] radio", "(brak)"] {
            XCTAssertTrue(text.contains(part), part)
        }
    }

    func testPreviousLogIsLimitedToLastLines() {
        var report = TesterReport()
        report.previousLog = (1...(TesterReport.previousLines + 10)).map { "wiersz \($0)." }.joined(separator: "\n")
        let text = report.text
        XCTAssertFalse(text.contains("wiersz 10.\n"))
        XCTAssertTrue(text.contains("wiersz 11.\n"))
        XCTAssertTrue(text.contains("wiersz \(TesterReport.previousLines + 10)."))
    }

    /// Raport trafia do innej osoby: bez kluczy, prywatnych adresów i nazwy konta na Macu.
    func testPrivateDataIsRemoved() {
        let key = "0123456789ABCDEF0123456789ABCDEF"
        let text = TesterReport.redact("""
            klucz \(key.lowercased())
            /gateway/channel/report?format=json&key=FEDCBA&ServiceCodes=PUBLIC
            do jan.kowalski@example.com.pl i SP5XTF@winlink.org
            /Users/example/Maclink-sesje/sesja.txt
            """, secrets: [key, ""], home: "/Users/example")
        XCTAssertFalse(text.lowercased().contains(key.lowercased()))
        XCTAssertTrue(text.contains("key=***&ServiceCodes=PUBLIC"))
        XCTAssertFalse(text.contains("kowalski"))
        XCTAssertTrue(text.contains("SP5XTF@winlink.org"))
        XCTAssertTrue(text.contains("~/Maclink-sesje/sesja.txt"))
        XCTAssertFalse(text.contains("/Users/example"))
    }

    func testFileName() {
        let name = TesterReport.fileName(callsign: "sp5xtf/p", date: Date(timeIntervalSince1970: 1_800_000_000))
        XCTAssertTrue(name.hasPrefix("maclink-raport-SP5XTFP-2027"), name)
        XCTAssertTrue(TesterReport.fileName(callsign: "", date: Date()).hasPrefix("maclink-raport-2"))
    }

    func testLogSurvivesRestart() {
        var log: LogFile? = LogFile(directory: directory)
        XCTAssertEqual(log?.previousText, "")
        log?.append("pierwsze uruchomienie")
        log?.flush()
        log = nil

        let second = LogFile(directory: directory)
        XCTAssertTrue(second.previousText.contains("pierwsze uruchomienie"))
        second.append("drugie uruchomienie")
        second.flush()
        XCTAssertFalse(second.previousText.contains("drugie"))
        XCTAssertTrue(LogFile(directory: directory).previousText.contains("drugie uruchomienie"))
    }

    func testLogFileIsLimitedAndCleared() throws {
        let log = LogFile(directory: directory, maxBytes: 1000)
        for i in 0..<100 {
            log.append("wiersz \(i) " + String(repeating: "x", count: 40))
            log.flush()
        }
        let attributes = try FileManager.default.attributesOfItem(atPath: directory + "/maclink.log")
        XCTAssertLessThanOrEqual((attributes[.size] as? NSNumber)?.intValue ?? .max, 1100)
        XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        XCTAssertFalse(log.previousText.isEmpty)
        log.clear()
        XCTAssertEqual(log.previousText, "")
        XCTAssertFalse(try String(contentsOfFile: directory + "/maclink.log", encoding: .utf8).contains("wiersz"))
    }
}
