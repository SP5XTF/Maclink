import Foundation

/// Dane urządzenia dźwiękowego potrzebne do wyboru (bez zależności od CoreAudio).
struct AudioDeviceInfo: Equatable, Hashable {
    let name: String
    /// Stały identyfikator CoreAudio, np. „AppleUSBAudioEngine:C-Media…:2120000:2,1”.
    /// Zawiera położenie w USB, więc zmienia się po przełożeniu wtyczki do innego gniazda.
    let uid: String
    let manufacturer: String
}

/// Wybór urządzenia audio dla modemu.
///
/// Ustawienie przechowuje nazwę urządzenia, jeśli jest jednoznaczna (odporne na
/// przełożenie kabla), albo jego UID, gdy kilka urządzeń ma tę samą nazwę
/// (np. dwa „USB Audio Device” różnych producentów). Modem przyjmuje oba zapisy.
enum AudioSelection {
    struct Option: Equatable, Hashable {
        /// Wartość zapisywana w ustawieniach i przekazywana modemowi.
        let value: String
        let label: String
    }

    enum Resolution: Equatable {
        /// Urządzenie znalezione; wartość dla modemu.
        case device(String)
        /// Nazwa pasuje do kilku urządzeń.
        case ambiguous([AudioDeviceInfo])
        case missing
    }

    static func options(_ devices: [AudioDeviceInfo]) -> [Option] {
        var seen = Set<String>()
        let unique = devices.filter { seen.insert($0.uid.isEmpty ? $0.name : $0.uid).inserted }
        var counts = [String: Int]()
        for device in unique {
            counts[device.name, default: 0] += 1
        }
        return unique.map { device in
            guard counts[device.name, default: 0] > 1, !device.uid.isEmpty else {
                return Option(value: device.name, label: device.name)
            }
            // Ta sama nazwa: rozróżniamy producentem, a gdy i on się powtarza, końcówką UID.
            let sameMaker = unique.filter { $0.name == device.name && $0.manufacturer == device.manufacturer }.count > 1
            var detail = device.manufacturer.isEmpty ? device.uid : device.manufacturer
            if sameMaker {
                detail += " · " + String(device.uid.suffix(12))
            }
            return Option(value: device.uid, label: "\(device.name) (\(detail))")
        }
    }

    static func resolve(_ setting: String, in devices: [AudioDeviceInfo]) -> Resolution {
        guard !setting.isEmpty else { return .missing }
        if devices.contains(where: { $0.uid == setting }) {
            return .device(setting)
        }
        var seen = Set<String>()
        let matches = devices.filter { $0.name == setting && seen.insert($0.uid).inserted }
        switch matches.count {
        case 0: return .missing
        case 1: return .device(setting)
        default: return .ambiguous(matches)
        }
    }
}
