import XCTest
@testable import Maclink

final class AudioSelectionTests: XCTestCase {

    /// Dwa urządzenia o tej samej nazwie, jak na Macu z FT-710 i drugą kartą USB.
    private let ft710 = AudioDeviceInfo(
        name: "USB Audio Device",
        uid: "AppleUSBAudioEngine:C-Media Electronics Inc.:USB Audio Device:2120000:2,1",
        manufacturer: "C-Media Electronics Inc."
    )
    private let generalPlus = AudioDeviceInfo(
        name: "USB Audio Device",
        uid: "AppleUSBAudioEngine:GeneralPlus:USB Audio Device:1100000:2",
        manufacturer: "GeneralPlus"
    )
    private let input = AudioDeviceInfo(name: "Input", uid: "AppleUSBAudioEngine:ASUS:Xonar U7:2240000:3", manufacturer: "ASUS")

    func testUniqueNamesAreStoredAsNames() {
        let options = AudioSelection.options([ft710, input])
        XCTAssertEqual(options.map(\.value), ["USB Audio Device", "Input"])
        XCTAssertEqual(options.map(\.label), ["USB Audio Device", "Input"])
    }

    func testDuplicateNamesUseUIDAndShowManufacturer() {
        let options = AudioSelection.options([ft710, generalPlus, input])
        XCTAssertEqual(options.map(\.value), [ft710.uid, generalPlus.uid, "Input"])
        XCTAssertEqual(options[0].label, "USB Audio Device (C-Media Electronics Inc.)")
        XCTAssertEqual(options[1].label, "USB Audio Device (GeneralPlus)")
    }

    func testResolve() {
        let devices = [ft710, generalPlus, input]
        // Dotychczasowe ustawienie (sama nazwa) jest teraz niejednoznaczne – jak w dzienniku modemu.
        XCTAssertEqual(AudioSelection.resolve("USB Audio Device", in: devices), .ambiguous([ft710, generalPlus]))
        XCTAssertEqual(AudioSelection.resolve(ft710.uid, in: devices), .device(ft710.uid))
        XCTAssertEqual(AudioSelection.resolve("Input", in: devices), .device("Input"))
        XCTAssertEqual(AudioSelection.resolve("USB Audio Device", in: [ft710, input]), .device("USB Audio Device"))
        XCTAssertEqual(AudioSelection.resolve("Speaker", in: devices), .missing)
        XCTAssertEqual(AudioSelection.resolve("", in: devices), .missing)
    }

    func testSameDeviceListedTwiceIsNotAmbiguous() {
        XCTAssertEqual(AudioSelection.resolve("USB Audio Device", in: [ft710, ft710]), .device("USB Audio Device"))
        XCTAssertEqual(AudioSelection.options([ft710, ft710]).count, 1)
    }
}
