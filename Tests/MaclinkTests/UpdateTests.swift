import XCTest
@testable import Maclink

final class UpdateTests: XCTestCase {
    func testVersionCompare() {
        XCTAssertLessThan(AppVersion("1.10.9")!, AppVersion("1.10.10")!)
        XCTAssertLessThan(AppVersion("v1.10.10")!, AppVersion("1.11")!)
        XCTAssertEqual(AppVersion("1.11")!, AppVersion("1.11.0")!)
        XCTAssertFalse(AppVersion("2.0.0")! < AppVersion("1.99.99")!)
        XCTAssertNil(AppVersion("1.11.0-beta1"))
        XCTAssertNil(AppVersion(""))
    }

    func testParseLatest() throws {
        let json = """
        {"tag_name":"v1.11.0","html_url":"https://github.com/owner/Maclink/releases/tag/v1.11.0",
         "body":"- New","draft":false,"prerelease":false,"published_at":"2026-12-20T12:00:00Z",
         "assets":[{"name":"hamlib-4.7.2.tar.gz","browser_download_url":"https://github.com/owner/Maclink/releases/download/v1.11.0/hamlib-4.7.2.tar.gz"},
                   {"name":"Maclink-1.11.0.dmg","browser_download_url":"https://github.com/owner/Maclink/releases/download/v1.11.0/Maclink-1.11.0.dmg"}]}
        """
        let r = try UpdateCheck.parseLatest(Data(json.utf8))
        XCTAssertEqual(r.version, "1.11.0")
        XCTAssertEqual(r.dmgURL?.lastPathComponent, "Maclink-1.11.0.dmg")
        XCTAssertEqual(r.notes, "- New")
        XCTAssertTrue(UpdateCheck.isNewer(r, than: "1.10.10"))
        XCTAssertFalse(UpdateCheck.isNewer(r, than: "1.11.0"))
        XCTAssertFalse(UpdateCheck.isNewer(r, than: "1.12.0"))
    }

    func testPrereleaseRejected() {
        let json = #"{"tag_name":"v1.12.0","html_url":"https://github.com/o/r","prerelease":true}"#
        XCTAssertThrowsError(try UpdateCheck.parseLatest(Data(json.utf8)))
    }

    func testRepositoryValidation() {
        XCTAssertTrue(UpdateCheck.isValidRepository("sp5xtf/Maclink"))
        XCTAssertFalse(UpdateCheck.isValidRepository("Maclink"))
        XCTAssertFalse(UpdateCheck.isValidRepository("a/b/c"))
        XCTAssertFalse(UpdateCheck.isValidRepository("../x"))
        XCTAssertFalse(UpdateCheck.isValidRepository("a/b?x=1"))
    }

    func testDue() {
        let now = Date()
        XCTAssertTrue(UpdateCheck.isDue(lastCheck: nil, now: now))
        XCTAssertFalse(UpdateCheck.isDue(lastCheck: now.addingTimeInterval(-3600), now: now))
        XCTAssertTrue(UpdateCheck.isDue(lastCheck: now.addingTimeInterval(-25 * 3600), now: now))
    }
}
