import XCTest
@testable import Maclink

final class AccountTests: XCTestCase {

    func testConfigKeepsUnknownFieldsAndDropsPassword() throws {
        let original: [String: Any] = [
            "mycall": "",
            "secure_login_password": "stare",
            "http_addr": "localhost:8080",
            "varahf": ["addr": "localhost:9000", "bandwidth": 2300, "rig": "ft710", "ptt_ctrl": true, "custom": 1],
        ]
        let config = PatConfig.apply(to: original, callsign: "sp5xtf", locator: "KO02md", bandwidth: 500)
        XCTAssertEqual(config["mycall"] as? String, "SP5XTF")
        XCTAssertEqual(config["locator"] as? String, "KO02md")
        XCTAssertEqual(config["secure_login_password"] as? String, "")
        XCTAssertEqual(config["http_addr"] as? String, "localhost:8080")
        let vara = try XCTUnwrap(config["varahf"] as? [String: Any])
        XCTAssertEqual(vara["addr"] as? String, "localhost:8310")
        XCTAssertEqual(vara["bandwidth"] as? Int, 500)
        XCTAssertEqual(vara["rig"] as? String, "")
        XCTAssertEqual(vara["ptt_ctrl"] as? Bool, false)
        XCTAssertEqual(vara["custom"] as? Int, 1)
        let fm = try XCTUnwrap(config["varafm"] as? [String: Any])
        XCTAssertEqual(fm["addr"] as? String, "localhost:8310")
        XCTAssertEqual(fm["ptt_ctrl"] as? Bool, false)
        XCTAssertNil(fm["bandwidth"])
    }

    func testConfigWriteIsPrivate() throws {
        let path = NSTemporaryDirectory() + "maclink-\(UUID().uuidString)/pat-config.json"
        defer { try? FileManager.default.removeItem(atPath: (path as NSString).deletingLastPathComponent) }
        try PatConfig.write(["mycall": "SP5XTF"], to: path)
        let attributes = try FileManager.default.attributesOfItem(atPath: path)
        XCTAssertEqual((attributes[.posixPermissions] as? NSNumber)?.intValue, 0o600)
        XCTAssertEqual(PatConfig.read(path)?["mycall"] as? String, "SP5XTF")
    }

    func testPasswordGoesToEnvironmentOnly() {
        XCTAssertEqual(PatConfig.environment(password: "tajne"), ["PAT_SECURELOGINPASSWORD": "tajne"])
        XCTAssertEqual(PatConfig.environment(password: ""), [:])
        XCTAssertEqual(PatConfig.environment(password: nil), [:])
    }

    func testCallsignRules() {
        XCTAssertTrue(AccountRules.isValidCallsign("SP5XTF"))
        XCTAssertTrue(AccountRules.isValidCallsign("sp5xtf-10"))
        XCTAssertFalse(AccountRules.isValidCallsign("SPXTF"), "znak bez cyfry")
        XCTAssertFalse(AccountRules.isValidCallsign("SP5 XTF"))
        XCTAssertFalse(AccountRules.isValidCallsign("-SP5XTF"))
    }

    func testLocatorRules() {
        XCTAssertTrue(AccountRules.isValidLocator("KO02"))
        XCTAssertTrue(AccountRules.isValidLocator("KO02md"))
        XCTAssertFalse(AccountRules.isValidLocator("KO0"))
        XCTAssertFalse(AccountRules.isValidLocator("ZZ02md"))
        XCTAssertFalse(AccountRules.isValidLocator("KO02zz"))
    }

    func testNewPasswordLength() {
        XCTAssertFalse(AccountRules.isValidNewPassword("abc12"))
        XCTAssertTrue(AccountRules.isValidNewPassword("abc123"))
        XCTAssertTrue(AccountRules.isValidNewPassword("abcdefghij12"))
        XCTAssertFalse(AccountRules.isValidNewPassword("abcdefghij123"))
    }

    func testPredictionUsesBundledVOACAP() throws {
        let config = PatConfig.apply(to: [:], callsign: "sp5xtf", locator: "KO02md", bandwidth: 500,
                                     voacap: ("/Applications/Maclink.app/Contents/MacOS/voacapl",
                                              "/Applications/Maclink.app/Contents/Resources/itshfbc"))
        let prediction = try XCTUnwrap(config["prediction"] as? [String: Any])
        XCTAssertEqual(prediction["engine"] as? String, "voacap")
        let voacap = try XCTUnwrap(prediction["voacap"] as? [String: Any])
        // Nazwa programu musi brzmieć „voacapl”: wtedy Pat używa osobnego katalogu roboczego
        // i dane w aplikacji mogą być tylko do odczytu.
        XCTAssertEqual((voacap["executable"] as? String)?.split(separator: "/").last, "voacapl")
        XCTAssertEqual(voacap["data_dir"] as? String, "/Applications/Maclink.app/Contents/Resources/itshfbc")
        XCTAssertNil(PatConfig.apply(to: [:], callsign: "X", locator: "", bandwidth: 500)["prediction"],
                     "bez wbudowanego VOACAP Pat zostaje przy autowykrywaniu")
    }
}
