import Foundation

/// Modem używany przez profil HF. Wszystkie mają interfejs w stylu VARA (porty 8300/8301),
/// więc Pat łączy się z nimi tak samo. W eterze są ze sobą niezgodne: Mercury łączy się
/// tylko z bramkami Mercury (kod usługi MERCURY).
enum ModemKind: String, Codable, CaseIterable, Identifiable {
    case xara
    case mercury
    case ion
    case data2g
    case ardop

    var id: String { rawValue }

    var title: String {
        switch self {
        case .xara: return "XaraNext (VARA)"
        case .mercury: return "Mercury"
        case .ion: return "ION-HF"
        case .data2g: return "Data2G"
        case .ardop: return "ARDOP (ardopcf)"
        }
    }

    /// Kod usługi Winlink bramek obsługujących ten modem.
    var serviceCode: String {
        switch self {
        case .xara: return "PUBLIC"
        case .mercury: return "MERCURY"
        case .ion: return "IONHF"
        case .data2g: return "DATA2G"
        case .ardop: return "PUBLIC"
        }
    }

    /// Nazwa programu w Maclink.app/Contents/MacOS.
    var executableName: String {
        switch self {
        case .xara: return "xara"
        case .mercury: return "mercury"
        case .ion: return "ionhf"
        case .data2g: return "data2g-host"
        case .ardop: return "ardopcf"
        }
    }

    /// Wodospad i wskaźniki z interfejsu WWW są dostępne tylko w XaraNext.
    var hasMonitor: Bool { self == .xara }

    /// Pat ma filtr trybu dla VARA i ARDOP; bramki innych modemów wybieramy po kodzie usługi.
    var patModeFilter: Bool { self == .xara || self == .ardop }

    /// Modem z interfejsem w stylu VARA (porty 8300/8301, przekaźnik liczący bajty).
    /// ARDOP ma własny protokół (porty 8515/8516), Pat łączy się z nim bezpośrednio.
    var usesVaraHost: Bool { self != .ardop }

    /// Wodospad z interfejsu WWW modemu pokazywany w zakładce Modem (ardopcf ma własny).
    var webMonitorPort: Int? { self == .ardop ? ArdopCommand.guiPort : nil }

    /// Modem wbudowany w aplikację, jeśli jest.
    var bundledPath: String? {
        guard let url = Bundle.main.url(forAuxiliaryExecutable: executableName),
              FileManager.default.isExecutableFile(atPath: url.path) else { return nil }
        return url.path
    }
}

/// Argumenty modemu Mercury (Rhizomatica). Urządzenia audio Mercury przyjmuje tylko jako UID
/// CoreAudio; PTT przez Hamlib model 2 (NET rigctl) do tego samego serwera CAT co Maclink.
enum MercuryCommand {
    static func arguments(capture: String, playback: String, profile: RadioProfile,
                          cat: (host: String, port: Int), configPath: String, logPath: String?) -> [String] {
        var args = [
            "-x", "coreaudio",
            "-i", capture,
            "-o", playback,
            "-p", "8300",
            "-b", "8100",
            "-C", configPath,
        ]
        switch profile.pttMethod {
        case .cat: args += ["-P", "hamlib", "-R", "2", "-A", "\(cat.host):\(cat.port)"]
        case .vox: args += ["-P", "none"]
        }
        if let logPath {
            args += ["-L", logPath]
        }
        return args
    }
}

/// Zamiana linii protokołu VARA (kanał poleceń, odpowiedzi modemu) na postać, którą
/// rozumieją parsery stanu Maclink („< CONNECTED …”). Dzięki temu pasek stanu działa
/// także dla modemów, które nie wypisują protokołu na konsolę (Mercury).
struct HostLineBuffer {
    private var pending = ""

    /// Dokłada dane z modemu; zwraca kompletne linie (VARA kończy je znakiem CR).
    mutating func feed(_ data: Data) -> [String] {
        pending += String(decoding: data, as: UTF8.self)
        var lines = [String]()
        while let end = pending.firstIndex(where: { $0 == "\r" || $0 == "\n" }) {
            let line = String(pending[..<end]).trimmingCharacters(in: .whitespaces)
            pending = String(pending[pending.index(after: end)...])
            if !line.isEmpty {
                lines.append("< " + line)
            }
        }
        if pending.count > 4096 { pending = "" }
        return lines
    }
}

/// Ustawienia modemu ION-HF (plik `ionhf.toml`). ION-HF to program z własnym oknem,
/// bez trybu bez okna, więc Maclink przed każdym startem zapisuje mu ustawienia i uruchamia
/// go z osobnym katalogiem domowym, żeby nie ruszać ustawień samodzielnej instalacji.
enum IonConfig {
    /// Katalog domowy dla ION-HF w Maclink; plik ląduje w <home>/Library/Application Support/Ion HF.
    static func home(base: String) -> String { base + "/ion-home" }

    static func path(base: String) -> String {
        home(base: base) + "/Library/Application Support/Ion HF/ionhf.toml"
    }

    /// Plik TOML: znak, lokator, interfejs w stylu VARA na 8300, bez odpowiadania na
    /// wywołania (Maclink jest klientem), radio przez serwer CAT (rigctld) i karty audio z profilu.
    static func toml(call: String, grid: String, profile: RadioProfile, cat: (host: String, port: Int),
                     audioIn: String, audioOut: String) -> String {
        func q(_ s: String) -> String {
            "\"" + s.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"") + "\""
        }
        // Wysterowanie z profilu (dB) jako poziom nadawania 0…1.
        let level = min(1, max(0.01, pow(10, (Double(profile.driveDb.trimmingCharacters(in: .whitespaces)) ?? -10) / 20)))
        let ptt = profile.pttMethod == .cat ? "cat" : "vox"
        return """
        call = \(q(call.uppercased()))
        grid = \(q(grid))
        answer = false
        mini = true
        host_enabled = true
        host_port = 8300

        [radio]
        backend = "rigctld"
        rigctld_addr = \(q("\(cat.host):\(cat.port)"))
        ptt = "\(ptt)"
        audio_in = \(q(audioIn))
        audio_out = \(q(audioOut))
        tx_level = \(String(format: "%.3f", locale: Locale(identifier: "en_US_POSIX"), level))
        ptt_lead_ms = \(profile.pttLeadMs)

        """
    }
}

/// Jak wskazać Data2G kartę dźwiękową. Data2G bierze pierwsze urządzenie, którego nazwa
/// ZAWIERA podany tekst, albo numer urządzenia na liście CoreAudio. Nazwę podajemy, gdy jest
/// jednoznaczna (czytelniejszy log); gdy pasuje też do innej karty (dwa „USB Audio CODEC”
/// z IC-7300 i IC-9700), podajemy numer.
enum Data2GDevice {
    /// - Parameters:
    ///   - setting: zapisane ustawienie (UID albo nazwa urządzenia),
    ///   - devices: urządzenia danego kierunku w kolejności CoreAudio (nazwa, UID).
    static func spec(for setting: String, in devices: [(name: String, uid: String)]) -> String? {
        guard let index = devices.firstIndex(where: { $0.uid == setting })
                ?? devices.firstIndex(where: { $0.name == setting }) else { return nil }
        let name = devices[index].name
        let needle = name.lowercased()
        let firstMatch = devices.firstIndex { $0.name.lowercased().contains(needle) }
        let ambiguous = devices.enumerated().contains { $0.offset != index && $0.element.name.lowercased().contains(needle) }
        return (firstMatch == index && !ambiguous) ? name : String(index)
    }
}

/// Argumenty modemu Data2G (program bez okna `data2g-host`). Karty dźwiękowe po nazwie albo
/// numerze (``Data2GDevice``), PTT przez Hamlib model 2 (NET rigctl) do serwera CAT Maclink.
enum Data2GCommand {
    static func arguments(call: String, input: String, output: String, profile: RadioProfile,
                          cat: (host: String, port: Int), configPath: String, recordDir: String?) -> [String] {
        var args = [
            "--config", configPath,
            "--mycall", call.uppercased(),
            "--listen", "127.0.0.1",
            "--command-port", "8300",
            "--kiss-port", "8100",
            "--input-device", input,
            "--output-device", output,
            "--rig-model", "2",
            "--rig-device", "\(cat.host):\(cat.port)",
            "--ptt-method", profile.pttMethod == .cat ? "cat" : "vox",
            "--ptt-on-delay-ms", String(profile.pttLeadMs),
            "--ptt-off-delay-ms", String(profile.pttTailMs),
        ]
        let drive = profile.driveDb.trimmingCharacters(in: .whitespaces)
        if Double(drive) != nil {
            args += ["--output-volume", drive]
        }
        if let recordDir {
            args += ["--record-dir", recordDir]
        } else {
            args.append("--no-record")
        }
        return args
    }
}

/// Argumenty modemu ARDOP (ardopcf, wersja Maclink z dźwiękiem przez CoreAudio).
///
/// PTT kluczuje Pat przez serwer CAT (rigctld): ardopcf bez własnego sterowania radiem
/// zgłasza Patowi „PTT TRUE/FALSE”, a Pat wysyła do rigctld „T 1/T 0”. Przy VOX PTT nie
/// jest sterowane wcale. Karty audio po nazwie albo numerze CoreAudio (jak w Data2G).
enum ArdopCommand {
    static let hostPort = 8515
    static let guiPort = 8514
    static let bandwidths = [200, 500, 1000, 2000]

    /// Poziom nadawania ardopcf (DRIVELEVEL 0–100, liniowo) z wysterowania profilu w dB.
    static func driveLevel(db: String) -> Int {
        let value = Double(db.replacingOccurrences(of: ",", with: ".")) ?? -10
        let linear = pow(10, min(0, value) / 20) * 100
        return max(1, min(100, Int(linear.rounded())))
    }

    static func arguments(input: String, output: String, profile: RadioProfile, logDir: String?) -> [String] {
        var args = [String]()
        if let logDir {
            args += ["--logdir", logDir]
        } else {
            args.append("--nologfile")
        }
        args += ["--webgui", String(guiPort)]
        args += ["--hostcommands", "DRIVELEVEL \(driveLevel(db: profile.driveDb))"]
        args += [String(hostPort), input, output]
        return args
    }

    /// Adres połączenia Pat ze stacją ARDOP, np. „ardop:///SR5WLK?bw=2000MAX”.
    static func connectURL(callsign: String, bandwidth: Int) -> String {
        "ardop:///\(callsign)?bw=\(bandwidth)MAX"
    }
}
