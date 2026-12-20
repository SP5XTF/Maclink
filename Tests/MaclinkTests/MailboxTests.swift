import XCTest
@testable import Maclink

final class MailboxTests: XCTestCase {

    override func setUp() {
        super.setUp()
        // Testy sprawdzają teksty polskie niezależnie od języka systemu.
        Loc.language = .pl
    }

    private let sample = "Mid: ABC123\r\nBody: 12\r\nContent-Type: text/plain; charset=ISO-8859-1\r\nDate: 2026/11/16 22:30\r\nFrom: SMTP:jan@example.com\r\nMbo: SP5XTF\r\nSubject: =?ISO-8859-1?Q?Za=F3lty?= test\r\nTo: SP5XTF\r\nTo: SMTP:ola@example.com\r\nType: Private\r\nX-Unread: true\r\nFile: 5 a.txt\r\n\r\nHello world!\r\nABCDE\r\n"

    private func sampleData() -> Data {
        sample.data(using: .isoLatin1)!
    }

    func testParsesMessage() throws {
        let message = try XCTUnwrap(B2F.parse(data: sampleData(), path: "/tmp/ABC123.b2f", folder: .inbox))
        XCTAssertEqual(message.id, "ABC123")
        XCTAssertEqual(message.from, "jan@example.com")
        XCTAssertEqual(message.to, ["SP5XTF", "ola@example.com"])
        XCTAssertEqual(message.subject, "Za\u{F3}lty test")
        XCTAssertEqual(message.body, "Hello world!")
        XCTAssertTrue(message.unread)
        XCTAssertEqual(message.attachments.count, 1)
        let attachment = try XCTUnwrap(message.attachments.first)
        XCTAssertEqual(attachment.name, "a.txt")
        XCTAssertEqual(String(decoding: attachment.data, as: UTF8.self), "ABCDE")

        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let parts = calendar.dateComponents([.year, .month, .day, .hour, .minute], from: try XCTUnwrap(message.date))
        XCTAssertEqual(parts.year, 2026)
        XCTAssertEqual(parts.month, 11)
        XCTAssertEqual(parts.day, 16)
        XCTAssertEqual(parts.hour, 22)
        XCTAssertEqual(parts.minute, 30)
    }

    func testParsesBodyInLatin1() throws {
        let text = "Mid: M1\r\nBody: 4\r\nFrom: SP5XTF\r\nTo: OE3XEC\r\nSubject: x\r\nDate: 2026/01/02 03:04\r\n\r\n"
        var data = text.data(using: .isoLatin1)!
        data.append(contentsOf: [0x5A, 0xF3, 0x6C, 0x74]) // "Zólt" w ISO-8859-1
        let message = try XCTUnwrap(B2F.parse(data: data, path: "", folder: .sent))
        XCTAssertEqual(message.body, "Z\u{F3}lt")
        XCTAssertFalse(message.unread)
        XCTAssertEqual(message.counterpart, "OE3XEC")
    }

    func testRejectsFileWithoutMid() {
        let data = "Subject: nic\r\n\r\ntekst".data(using: .isoLatin1)!
        XCTAssertNil(B2F.parse(data: data, path: "", folder: .inbox))
    }

    func testRemovingUnreadHeaderKeepsEverythingElse() throws {
        let updated = try XCTUnwrap(B2F.removingUnreadHeader(sampleData()))
        let text = try XCTUnwrap(String(data: updated, encoding: .isoLatin1))
        XCTAssertFalse(text.contains("X-Unread"))
        XCTAssertEqual(text, sample.replacingOccurrences(of: "X-Unread: true\r\n", with: ""))

        let message = try XCTUnwrap(B2F.parse(data: updated, path: "", folder: .inbox))
        XCTAssertFalse(message.unread)
        XCTAssertEqual(message.body, "Hello world!")
        XCTAssertEqual(message.attachments.count, 1)

        XCTAssertNil(B2F.removingUnreadHeader(updated), "drugi raz nie ma czego usuwać")
    }

    func testStoreLoadsMarksAndMoves() throws {
        let root = NSTemporaryDirectory() + "maclink-test-" + UUID().uuidString
        let store = MailboxStore(userPath: root)
        let fm = FileManager.default
        try fm.createDirectory(atPath: store.directory(.inbox), withIntermediateDirectories: true)
        defer { try? fm.removeItem(atPath: root) }
        let path = store.directory(.inbox) + "/ABC123.b2f"
        try sampleData().write(to: URL(fileURLWithPath: path))

        var inbox = store.load(.inbox)
        XCTAssertEqual(inbox.count, 1)
        XCTAssertTrue(inbox[0].unread)

        XCTAssertTrue(store.markRead(path: path))
        inbox = store.load(.inbox)
        XCTAssertFalse(inbox[0].unread)

        try store.move(path: path, to: .archive)
        XCTAssertTrue(store.load(.inbox).isEmpty)
        XCTAssertEqual(store.load(.archive).count, 1)
    }

    func testHeadersSplitOnWindowsLineEnds() {
        // W Swifcie "\r\n" to jeden znak (Character), więc podział tylko po "\n" by go nie rozdzielił.
        let headers = B2F.parseHeaders(ArraySlice(Array("Mid: A\r\nBody: 3\r\nTo: X".utf8)))
        XCTAssertEqual(headers.map { $0.name }, ["mid", "body", "to"])
        XCTAssertEqual(headers.first?.value, "A")
    }

    func testDecodesBase64EncodedWord() {
        // "Zażółć" w UTF-8, zakodowane Base64
        let encoded = "=?UTF-8?B?" + Data("Za\u{17C}\u{F3}\u{142}\u{107}".utf8).base64EncodedString() + "?="
        XCTAssertEqual(B2F.decodeEncodedWords(encoded), "Za\u{17C}\u{F3}\u{142}\u{107}")
        XCTAssertEqual(B2F.decodeEncodedWords("zwykly temat"), "zwykly temat")
    }

    func testPatEnvironment() throws {
        let output = """
        PAT_MYCALL="SP5XTF"
        PAT_LOCATOR="KO02md"
        PAT_VERSION="v1.0.0"
        PAT_MAILBOX_PATH="/Users/example/Library/Application Support/pat/mailbox"
        PAT_DEBUG=""
        """
        let environment = try XCTUnwrap(PatEnvironment.parse(output))
        XCTAssertEqual(environment.mycall, "SP5XTF")
        XCTAssertEqual(environment.userPath, "/Users/example/Library/Application Support/pat/mailbox/SP5XTF")
        XCTAssertNil(PatEnvironment.parse("Missing mycall"))
    }

    func testLatin1Sanitize() {
        // "Zażółć gęślą jaźń" → litery spoza ISO-8859-1 tracą znaki diakrytyczne, "ó" zostaje.
        let polish = "Za\u{17C}\u{F3}\u{142}\u{107} g\u{119}\u{15B}l\u{105} ja\u{17A}\u{144}"
        XCTAssertFalse(Latin1.isEncodable(polish))
        XCTAssertEqual(Latin1.sanitize(polish), "Zaz\u{F3}lc gesla jazn")
        XCTAssertEqual(Latin1.sanitize("plain text"), "plain text")
        XCTAssertTrue(Latin1.isEncodable(Latin1.sanitize("\u{201E}cytat\u{201D} \u{2013} test\u{2026}")))
    }

    func testSplitAddresses() {
        XCTAssertEqual(AppModel.splitAddresses("SP5ABC, jan@example.com; OE3XEC"), ["SP5ABC", "jan@example.com", "OE3XEC"])
        XCTAssertEqual(AppModel.splitAddresses("  "), [])
    }
}
