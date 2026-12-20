import Foundation
import CoreAudio

/// Urządzenie dźwiękowe widoczne w CoreAudio.
struct AudioDevice: Identifiable, Hashable {
    let id: AudioDeviceID
    let name: String
    let uid: String
    let manufacturer: String
    let inputChannels: Int
    let outputChannels: Int

    var info: AudioDeviceInfo {
        AudioDeviceInfo(name: name, uid: uid, manufacturer: manufacturer)
    }
}

/// Lista urządzeń dźwiękowych systemu (to samo, co pokazuje `xara --list-devices`).
enum AudioDevices {
    static func all() -> [AudioDevice] {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let system = AudioObjectID(kAudioObjectSystemObject)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else {
            return []
        }
        var ids = [AudioDeviceID](repeating: 0, count: Int(size) / MemoryLayout<AudioDeviceID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else {
            return []
        }
        return ids.compactMap { id in
            guard let name = string(id, kAudioObjectPropertyName) else { return nil }
            return AudioDevice(
                id: id,
                name: name,
                uid: string(id, kAudioDevicePropertyDeviceUID) ?? "",
                manufacturer: string(id, kAudioObjectPropertyManufacturer) ?? "",
                inputChannels: channels(id, scope: kAudioObjectPropertyScopeInput),
                outputChannels: channels(id, scope: kAudioObjectPropertyScopeOutput)
            )
        }
    }

    static func inputs() -> [AudioDevice] {
        all().filter { $0.inputChannels > 0 }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    static func outputs() -> [AudioDevice] {
        all().filter { $0.outputChannels > 0 }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Wejścia w kolejności CoreAudio (bez sortowania): tak numerują je modemy, które
    /// przyjmują numer urządzenia (Data2G z miniaudio).
    static func inputsInSystemOrder() -> [AudioDevice] { all().filter { $0.inputChannels > 0 } }

    /// Wyjścia w kolejności CoreAudio (bez sortowania).
    static func outputsInSystemOrder() -> [AudioDevice] { all().filter { $0.outputChannels > 0 } }

    private static func string(_ id: AudioObjectID, _ selector: AudioObjectPropertySelector) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value)
        guard status == noErr, let value else { return nil }
        return value.takeRetainedValue() as String
    }

    private static func channels(_ id: AudioObjectID, scope: AudioObjectPropertyScope) -> Int {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: scope,
            mElement: kAudioObjectPropertyElementMain
        )
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr, size > 0 else {
            return 0
        }
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size), alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { raw.deallocate() }
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, raw) == noErr else {
            return 0
        }
        let list = UnsafeMutableAudioBufferListPointer(raw.assumingMemoryBound(to: AudioBufferList.self))
        return list.reduce(0) { $0 + Int($1.mNumberChannels) }
    }
}
