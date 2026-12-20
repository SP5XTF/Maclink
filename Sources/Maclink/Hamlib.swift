import Foundation

/// Skąd Maclink bierze serwer CAT dla profilu.
enum CATSource: String, Codable, CaseIterable, Identifiable {
    /// Gotowy serwer zgodny z rigctld, np. CAT Share w FT-710 Control.
    case external
    /// Maclink sam uruchamia rigctld z Hamlib i steruje radiem przez port szeregowy.
    case hamlib

    var id: String { rawValue }
}

/// Sposób kluczowania PTT przez rigctld (opcja -P).
enum HamlibPTT: String, Codable, CaseIterable, Identifiable {
    /// Polecenie CAT radia.
    case rig = "RIG"
    /// Linia RTS portu szeregowego.
    case rts = "RTS"
    /// Linia DTR portu szeregowego.
    case dtr = "DTR"
    /// Bez PTT przez Hamlib (np. gdy radio kluczuje VOX).
    case none = "NONE"

    var id: String { rawValue }
}

/// Ustawienia rigctld dla profilu w trybie Hamlib.
struct HamlibConfig: Codable, Equatable {
    /// Numer modelu radia w Hamlib (rigctld -l), np. 1049 dla FT-710, 3011 dla IC-706MkIIG.
    var model = 0
    /// Nazwa modelu do wyświetlenia, np. „Icom IC-706MkIIG”.
    var modelName = ""
    var serialPort = ""
    var serialSpeed = 9600
    /// Adres CI-V radia Icom w zapisie szesnastkowym, np. „58”. Pusty = domyślny dla modelu.
    var civAddress = ""
    var ptt: HamlibPTT = .rig
    /// Osobny port dla PTT. Pusty = ten sam co radio.
    var pttPort = ""
    /// Dodatkowe parametry Hamlib (opcja -C), np. „serial_handshake=None,stop_bits=2”.
    var extraConf = ""

    static let speeds = [1200, 2400, 4800, 9600, 19200, 38400, 57600, 115200]

    var isComplete: Bool { model > 0 && !serialPort.isEmpty }

    init() {}

    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        model = try c.decodeIfPresent(Int.self, forKey: .model) ?? model
        modelName = try c.decodeIfPresent(String.self, forKey: .modelName) ?? modelName
        serialPort = try c.decodeIfPresent(String.self, forKey: .serialPort) ?? serialPort
        serialSpeed = try c.decodeIfPresent(Int.self, forKey: .serialSpeed) ?? serialSpeed
        civAddress = try c.decodeIfPresent(String.self, forKey: .civAddress) ?? civAddress
        ptt = try c.decodeIfPresent(HamlibPTT.self, forKey: .ptt) ?? ptt
        pttPort = try c.decodeIfPresent(String.self, forKey: .pttPort) ?? pttPort
        extraConf = try c.decodeIfPresent(String.self, forKey: .extraConf) ?? extraConf
    }

    /// Parametry -C: adres CI-V i parametry dodatkowe.
    var confList: String {
        var items = [String]()
        let civ = civAddress.trimmingCharacters(in: .whitespaces).lowercased()
            .replacingOccurrences(of: "0x", with: "")
            .replacingOccurrences(of: "h", with: "")
        if !civ.isEmpty, UInt8(civ, radix: 16) != nil {
            items.append("civaddr=0x" + civ)
        }
        let extra = extraConf.trimmingCharacters(in: .whitespaces)
        if !extra.isEmpty {
            items.append(extra)
        }
        return items.joined(separator: ",")
    }

    /// Argumenty rigctld nasłuchującego tylko na tym komputerze.
    func rigctldArguments(port: Int) -> [String] {
        var args = [
            "-m", String(model),
            "-r", serialPort,
            "-s", String(serialSpeed),
            "-T", "127.0.0.1",
            "-t", String(port),
            "-P", ptt.rawValue,
        ]
        let separatePTT = pttPort.trimmingCharacters(in: .whitespaces)
        if !separatePTT.isEmpty, ptt != .rig, ptt != .none {
            args += ["-p", separatePTT]
        }
        let conf = confList
        if !conf.isEmpty {
            args += ["-C", conf]
        }
        return args
    }
}

/// Model radia z listy Hamlib (rigctld -l).
struct RigModel: Identifiable, Equatable {
    let id: Int
    let manufacturer: String
    let name: String
    let status: String

    var displayName: String { "\(manufacturer) \(name)" }

    /// Wyszukiwanie odporne na zapis: „IC705”, „ic 705” i „IC-705” znajdują „Icom IC-705”.
    func matches(_ query: String) -> Bool {
        let text = query.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return true }
        if String(id) == text { return true }
        func normalized(_ s: String) -> String {
            s.lowercased().filter { $0.isLetter || $0.isNumber }
        }
        let wanted = normalized(text)
        guard !wanted.isEmpty else { return false }
        if normalized(displayName).contains(wanted) { return true }
        // „icom705”: nazwa producenta, a po niej fragment modelu.
        let maker = normalized(manufacturer)
        if wanted.hasPrefix(maker), wanted.count > maker.count {
            return normalized(name).contains(String(wanted.dropFirst(maker.count)))
        }
        return false
    }

    /// Odczyt tabeli wypisywanej przez `rigctld -l`. Kolumny wyznacza nagłówek.
    static func parseList(_ text: String) -> [RigModel] {
        let lines = text.split(whereSeparator: \.isNewline).map(String.init)
        guard let header = lines.first(where: { $0.contains("Mfg") && $0.contains("Model") }),
              let mfgStart = header.range(of: "Mfg")?.lowerBound,
              let modelStart = header.range(of: "Model")?.lowerBound,
              let versionStart = header.range(of: "Version")?.lowerBound,
              let statusStart = header.range(of: "Status")?.lowerBound else {
            return []
        }
        let mfgCol = header.distance(from: header.startIndex, to: mfgStart)
        let modelCol = header.distance(from: header.startIndex, to: modelStart)
        let versionCol = header.distance(from: header.startIndex, to: versionStart)
        let statusCol = header.distance(from: header.startIndex, to: statusStart)

        func column(_ line: [Character], _ from: Int, _ to: Int) -> String {
            guard from < line.count else { return "" }
            return String(line[from..<min(to, line.count)]).trimmingCharacters(in: .whitespaces)
        }

        var models = [RigModel]()
        for raw in lines where raw != header {
            let line = Array(raw)
            guard let number = Int(column(line, 0, mfgCol)), number > 0 else { continue }
            let statusWords = column(line, statusCol, line.count).split(separator: " ")
            models.append(RigModel(
                id: number,
                manufacturer: column(line, mfgCol, modelCol),
                name: column(line, modelCol, versionCol),
                status: statusWords.first.map(String.init) ?? ""
            ))
        }
        return models
    }
}

enum Hamlib {
    /// Hamlib zna dwie nazwy niektórych trybów danych, np. przy ustawieniu PKTFM
    /// odczytuje z powrotem „FM-D”. Porównanie traktuje je jako ten sam tryb.
    static func sameMode(_ a: String, _ b: String) -> Bool {
        func canonical(_ mode: String) -> String {
            switch mode.uppercased() {
            case "USB-D": return "PKTUSB"
            case "LSB-D": return "PKTLSB"
            case "FM-D": return "PKTFM"
            case "AM-D": return "PKTAM"
            default: return mode.uppercased()
            }
        }
        return canonical(a) == canonical(b)
    }

    /// Wersja Hamlib dołączana do aplikacji przez build-app.sh.
    static let bundledVersion = "4.7.2"

    /// rigctld: wbudowany w aplikację albo z Homebrew.
    static func rigctldPath() -> String? {
        let fm = FileManager.default
        if let url = Bundle.main.url(forAuxiliaryExecutable: "rigctld"), fm.isExecutableFile(atPath: url.path) {
            return url.path
        }
        return ["/opt/homebrew/bin/rigctld", "/usr/local/bin/rigctld"].first { fm.isExecutableFile(atPath: $0) }
    }

    static var isBundled: Bool {
        guard let path = rigctldPath() else { return false }
        return path.contains(".app/")
    }

    /// Porty szeregowe widoczne w systemie (/dev/cu.*), bez portów Bluetooth.
    static func serialPorts() -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: "/dev")) ?? []
        return names
            .filter { $0.hasPrefix("cu.") && !$0.localizedCaseInsensitiveContains("bluetooth") }
            .map { "/dev/" + $0 }
            .sorted()
    }
}
