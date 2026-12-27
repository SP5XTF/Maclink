import XCTest
@testable import Maclink

final class LocalizationTests: XCTestCase {

    override func tearDown() {
        Loc.language = .pl
        super.tearDown()
    }

    /// Wszystkie teksty L("…") użyte w kodzie.
    private func keysUsedInSources() throws -> Set<String> {
        let sources = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Maclink")
        let regex = try NSRegularExpression(pattern: #"\bL\("((?:[^"\\]|\\.)*)""#)
        var keys = Set<String>()
        let files = try FileManager.default.contentsOfDirectory(atPath: sources.path)
        for file in files where file.hasSuffix(".swift") && file != "Localization.swift" {
            let text = try String(contentsOf: sources.appendingPathComponent(file), encoding: .utf8)
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            for match in regex.matches(in: text, range: range) {
                if let r = Range(match.range(at: 1), in: text) {
                    // Sekwencja \n w kodzie to w kluczu prawdziwy znak nowej linii.
                    keys.insert(String(text[r]).replacingOccurrences(of: "\\n", with: "\n"))
                }
            }
        }
        return keys
    }

    func testEveryTextHasEnglishTranslation() throws {
        let keys = try keysUsedInSources()
        XCTAssertGreaterThan(keys.count, 100)
        let missing = keys.filter { Loc.english[$0] == nil }.sorted()
        XCTAssertTrue(missing.isEmpty, "Brak tłumaczenia: \(missing)")
    }

    func testPlaceholdersMatch() throws {
        let regex = try NSRegularExpression(pattern: #"%(\.\d+)?(@|ld|d|f)"#)
        func placeholders(_ text: String) -> [String] {
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            return regex.matches(in: text, range: range).compactMap { Range($0.range, in: text).map { String(text[$0]) } }
        }
        for (key, value) in Loc.english {
            XCTAssertEqual(placeholders(key), placeholders(value), "Niezgodne parametry w „\(key)”")
        }
    }

    /// Okno i menu macOS mają wybierać ten sam język.
    func testSystemLanguage() {
        XCTAssertEqual(Loc.systemLanguage(preferred: ["pl-PL", "en-US"]), "pl")
        XCTAssertEqual(Loc.systemLanguage(preferred: ["en-GB", "pl-PL"]), "en")
        XCTAssertEqual(Loc.systemLanguage(preferred: ["nl-NL"]), "en", "język spoza listy: angielski")
        XCTAssertEqual(Loc.systemLanguage(preferred: ["de-DE", "pl-PL", "en-US"]), "pl")
        XCTAssertEqual(Loc.systemLanguage(preferred: []), "en")
    }

    func testChosenLanguageReachesSystemMenus() throws {
        let suite = "maclink-test-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        func saved() -> [String]? { defaults.persistentDomain(forName: suite)?["AppleLanguages"] as? [String] }

        Loc.applyToSystemMenus(.en, changed: true, defaults: defaults)
        XCTAssertEqual(saved(), ["en"])
        Loc.applyToSystemMenus(.system, changed: false, defaults: defaults)
        XCTAssertEqual(saved(), ["en"], "start programu nie kasuje języka z Ustawień systemowych")
        Loc.applyToSystemMenus(.system, changed: true, defaults: defaults)
        XCTAssertNil(saved())
    }

    func testSwitchingLanguage() {
        Loc.language = .pl
        XCTAssertEqual(L("Połącz"), "Połącz")
        XCTAssertEqual(L("Połączono z %@", "OE3XEC"), "Połączono z OE3XEC")
        XCTAssertEqual(LinkStats.bytes(1430), "1,4 kB")
        XCTAssertEqual(MailFolder.inbox.title, "Odebrane")

        Loc.language = .en
        XCTAssertEqual(L("Połącz"), "Connect")
        XCTAssertEqual(L("Połączono z %@", "OE3XEC"), "Connected to OE3XEC")
        XCTAssertEqual(L("Nowa\nwiadomość"), "New\nmessage", "podpisy w dwóch liniach")
        XCTAssertEqual(L("Sesja z %@ zakończona: odebrano %ld, wysłano %ld", "OE3XEC", 2, 1),
                       "Session with OE3XEC finished: received 2, sent 1")
        XCTAssertEqual(LinkStats.bytes(1430), "1.4 kB")
        XCTAssertEqual(MailFolder.inbox.title, "Inbox")
        XCTAssertEqual(L("tekst bez tłumaczenia"), "tekst bez tłumaczenia")
    }
}
