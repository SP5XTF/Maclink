import XCTest
@testable import Maclink

final class ProcessCleanupTests: XCTestCase {

    private let ps = """
        1     0 /sbin/launchd
      412     1 /Applications/Maclink.app/Contents/MacOS/Maclink
      520   412 /Applications/Maclink.app/Contents/MacOS/xara
      601     1 /Applications/Maclink.app/Contents/MacOS/xara
      602     1 /Users/example/Downloads/Maclink/build/Maclink.app/Contents/MacOS/rigctld
      603     1 /Users/example/xaranext/target/release/xara
      604     1 /opt/homebrew/bin/rigctld
      605     1 /Applications/Maclink.app/Contents/MacOS/pat
    """

    func testParsesPS() {
        let list = ProcessCleanup.parsePS(ps)
        XCTAssertEqual(list.count, 8)
        XCTAssertEqual(list[2], RunningProcess(pid: 520, ppid: 412, path: "/Applications/Maclink.app/Contents/MacOS/xara"))
        XCTAssertEqual(list[2].name, "xara")
    }

    func testFindsOnlyOrphanedMaclinkHelpers() {
        let orphans = ProcessCleanup.orphanedHelpers(in: ProcessCleanup.parsePS(ps)).map(\.pid)
        // 520 ma żywego rodzica (działający Maclink), 603 i 604 nie pochodzą z Maclink.app.
        XCTAssertEqual(orphans, [601, 602, 605])
    }

    func testModemPorts() {
        XCTAssertEqual(ProcessCleanup.modemPorts, [8300, 8301, 8100, 8515, 8516])
    }
}
