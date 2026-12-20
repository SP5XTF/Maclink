import XCTest
@testable import Maclink

final class ChatTests: XCTestCase {
    func testFrame() {
        XCTAssertEqual(ChatText.frame("Cześć"), Data("Cześć\r".utf8))
        XCTAssertEqual(ChatText.frame("a\nb"), Data("a\rb\r".utf8))
    }

    func testPeerFromConnected() {
        XCTAssertEqual(ChatText.peer(fromConnected: "< CONNECTED SP5XTF SP5BOM NARROW", mycall: "SP5XTF"), "SP5BOM")
        XCTAssertEqual(ChatText.peer(fromConnected: "< CONNECTED SP5BOM SP5XTF 2300", mycall: "sp5xtf"), "SP5BOM")
        XCTAssertEqual(ChatText.peer(fromConnected: "< CONNECTED SP5BOM SP5XTF-7", mycall: "SP5XTF-7"), "SP5BOM")
        XCTAssertNil(ChatText.peer(fromConnected: "< DISCONNECTED", mycall: "SP5XTF"))
    }

    func testReceiveBuffer() {
        var buffer = ChatReceiveBuffer()
        XCTAssertEqual(buffer.feed(Data("Wit".utf8)), [])
        XCTAssertEqual(buffer.feed(Data("aj\rCo sły".utf8)), ["Witaj"])
        XCTAssertEqual(buffer.feed(Data("chać?\r\n".utf8)), ["Co słychać?"])
        XCTAssertEqual(buffer.feed(Data("bez końca".utf8)), [])
        XCTAssertEqual(buffer.flush(), "bez końca")
        XCTAssertNil(buffer.flush())
    }
}
