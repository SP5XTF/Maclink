import XCTest
@testable import Maclink

final class HelpTests: XCTestCase {

    func testBothLanguagesHaveTheSameTopics() {
        let pl = HelpContent.topics(english: false)
        let en = HelpContent.topics(english: true)
        XCTAssertGreaterThanOrEqual(pl.count, 8)
        XCTAssertEqual(pl.map(\.id), en.map(\.id))
        XCTAssertEqual(pl.map(\.icon), en.map(\.icon))
        XCTAssertEqual(Set(pl.map(\.id)).count, pl.count, "identyfikatory tematów muszą być unikalne")
    }

    func testTopicsHaveMatchingStructure() {
        let pl = HelpContent.topics(english: false)
        let en = HelpContent.topics(english: true)
        for (p, e) in zip(pl, en) {
            XCTAssertEqual(p.blocks.count, e.blocks.count, "temat \(p.id): różna liczba fragmentów")
            for (pb, eb) in zip(p.blocks, e.blocks) {
                switch (pb, eb) {
                case (.paragraph, .paragraph), (.heading, .heading), (.note, .note):
                    break
                case let (.bullets(a), .bullets(b)):
                    XCTAssertEqual(a.count, b.count, "temat \(p.id): różna liczba punktów")
                default:
                    XCTFail("temat \(p.id): różne rodzaje fragmentów")
                }
            }
        }
    }

    func testStartTopicComesFirst() {
        XCTAssertEqual(HelpContent.topics(english: false).first?.id, "start")
    }
}
