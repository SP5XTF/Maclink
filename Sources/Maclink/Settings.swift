import Foundation

/// Rodzaj łączności profilu radiowego.
enum RadioKind: String, Codable, CaseIterable, Identifiable {
    case hf
    case fm

    var id: String { rawValue }
}

/// Sposób kluczowania nadajnika przez modem.
enum PTTMethod: String, Codable, CaseIterable, Identifiable {
    /// Polecenie T przez serwer CAT (rigctld): FT-710 Control albo program CAT dla IC-706 (który kluczuje linią RTS).
    case cat
    /// Radio samo przechodzi na nadawanie, gdy słyszy dźwięk.
    case vox

    var id: String { rawValue }
}

/// Filtr odbiornika przy strojeniu radia na KF (szerokość w poleceniu `M` rigctld).
enum FilterWidth: String, Codable, CaseIterable, Identifiable {
    /// Według pasma modemu: do 500 Hz zwykły filtr radia, dla szerszych modemów 3000 Hz.
    case auto
    /// Maclink ustawia tylko tryb, a filtr zostaje taki, jaki jest w radiu.
    case keep

    var id: String { rawValue }

    /// Hamlib: „zwykła” szerokość dla trybu. W FT-710 w DATA-U to 600 Hz.
    static let normal = 0
    /// Hamlib (RIG_PASSBAND_NOCHANGE): nie zmieniaj szerokości.
    static let unchanged = -1
    /// Filtr dla modemów szerszych niż 500 Hz (najszerszy, VARA 2750, zajmuje 2750 Hz).
    static let wide = 3000

    /// Szerokości do wypróbowania po kolei dla modemu o podanym paśmie.
    func candidates(signalHz: Int) -> [Int] {
        switch self {
        case .auto: return signalHz <= 500 ? [Self.normal, Self.wide] : [Self.wide, Self.unchanged, Self.normal]
        case .keep: return [Self.unchanged, Self.normal]
        }
    }
}

/// Komplet ustawień jednego radia: CAT, dźwięk, PTT, modem i stacja domyślna.
struct RadioProfile: Codable, Equatable, Identifiable {
    var id = UUID()
    var name = "FT-710 (HF)"
    var kind: RadioKind = .hf
    /// Zewnętrzny serwer CAT (np. CAT Share) albo rigctld uruchamiany przez Maclink.
    var catSource: CATSource = .external
    /// Adres zewnętrznego serwera CAT.
    var rigHost = "127.0.0.1"
    var rigPort = 4532
    /// Ustawienia rigctld, gdy catSource == .hamlib.
    var hamlib = HamlibConfig()
    var captureDevice = "USB Audio Device"
    var playbackDevice = "USB Audio Device"
    var pttMethod: PTTMethod = .cat
    var pttLeadMs = 60
    var pttTailMs = 100
    var driveDb = "-10"
    /// Kolejka dźwięku nadawanego w ms (0 = wartość domyślna modemu).
    var txBufferMs = 0
    /// Pasmo modemu dla HF: 500, 2300 albo 2750 Hz.
    var bandwidth = 500
    /// Pasmo ARQ modemu ARDOP (200/500/1000/2000 Hz, maksymalne).
    var ardopBandwidth = 2000
    /// Tryb modemu dla FM: szeroki albo wąski.
    var fmWide = false
    /// Tryb radia (nazwa Hamlib) dla VARA HF: PKTUSB (DATA-U) albo USB dla radiów bez trybu danych.
    var hfRigMode = "PKTUSB"
    /// Szerokość filtra odbiornika ustawiana razem z trybem (tylko KF).
    var filterWidth: FilterWidth = .auto
    /// Tryb radia (nazwa Hamlib) dla VARA FM: FM albo PKTFM (DATA-FM).
    var fmRigMode = "FM"
    /// Łącz bez czekania na wolny kanał (opcja Pat --ignore-busy). Dla radiów, w których
    /// szum odbiornika w wyjściu audio modem bierze za ruch na kanale.
    var ignoreBusy = false
    /// Profil FM: po strojeniu ustaw resztę kanału (przesunięcie, subton; domyślnie simpleks).
    var setsFMChannel = true
    /// Modem dla VARA HF: XaraNext albo Mercury (FM zawsze XaraNext).
    var modem: ModemKind = .xara
    var band = "80m"
    var favoriteCallsign = ""
    var favoriteDialHz = 0
    var favoriteMode = ""

    static var ft710: RadioProfile {
        var profile = RadioProfile()
        // Gotowe ustawienia na wypadek przełączenia na wbudowany Hamlib (FT-710 przez USB).
        profile.hamlib.model = 1049
        profile.hamlib.modelName = "Yaesu FT-710"
        profile.hamlib.serialSpeed = 38400
        profile.hamlib.ptt = .rig
        return profile
    }

    static var ic706: RadioProfile {
        var profile = RadioProfile()
        profile.name = "IC-706MKIIG (FM)"
        profile.kind = .fm
        profile.rigPort = 4599
        // Gotowe ustawienia na wypadek przełączenia na wbudowany Hamlib.
        profile.hamlib.model = 3011
        profile.hamlib.modelName = "Icom IC-706MkIIG"
        profile.hamlib.serialSpeed = 9600
        profile.hamlib.civAddress = "58"
        profile.hamlib.ptt = .rts
        profile.captureDevice = ""
        profile.playbackDevice = ""
        profile.pttLeadMs = 100
        profile.band = "2m"
        // IC-706MKIIG nie ma trybu danych: na KF pracuje w zwykłym USB.
        profile.hfRigMode = "USB"
        return profile
    }

    /// Tryby radia do wyboru dla danego rodzaju łączności: (nazwa Hamlib, opis).
    static func rigModes(for kind: RadioKind) -> [(mode: String, label: String)] {
        switch kind {
        case .hf: return [("PKTUSB", "DATA-U (PKTUSB)"), ("USB", "USB")]
        case .fm: return [("FM", "FM"), ("PKTFM", "DATA-FM (PKTFM)")]
        }
    }

    /// Modem faktycznie używany: Mercury tylko dla VARA HF.
    var activeModem: ModemKind { kind == .hf ? modem : .xara }

    /// Pasmo zajmowane przez sygnał modemu w Hz; nil dla FM (filtra FM nie ruszamy).
    /// Mercury, ION-HF i Data2G same dobierają pasmo, więc liczymy je jak szerokie.
    var signalBandwidth: Int? {
        guard kind == .hf else { return nil }
        switch activeModem {
        case .xara: return bandwidth
        case .ardop: return ardopBandwidth
        case .mercury, .ion, .data2g: return 2300
        }
    }

    /// Szerokości filtra do wypróbowania przy ustawianiu trybu.
    var filterCandidates: [Int] {
        guard let signalBandwidth else { return [FilterWidth.normal, FilterWidth.wide] }
        return filterWidth.candidates(signalHz: signalBandwidth)
    }

    /// Czy filtr odczytany z radia obcina sygnał modemu (0 = radio nie podało szerokości).
    func filterTooNarrow(passband: Int) -> Bool {
        guard let signalBandwidth, passband > 0 else { return false }
        return passband < signalBandwidth
    }

    /// Tryb radia ustawiany przez CAT.
    var rigMode: String {
        get { kind == .hf ? hfRigMode : fmRigMode }
        set {
            if kind == .hf { hfRigMode = newValue } else { fmRigMode = newValue }
        }
    }

    /// Transport Pat dla tego profilu.
    var patTransport: String {
        switch kind {
        case .hf: return activeModem == .ardop ? "ardop" : "varahf"
        case .fm: return "varafm"
        }
    }

    /// Pasma, dla których ma sens lista stacji.
    var bands: [String] {
        kind == .hf
            ? ["160m", "80m", "60m", "40m", "30m", "20m", "17m", "15m", "12m", "10m"]
            : ["2m", "70cm", "6m", "10m"]
    }

    /// Krótki opis modemu, np. „2300 Hz” albo „FM narrow”.
    var modemDescription: String {
        if kind == .hf, activeModem == .ardop { return "ARDOP \(ardopBandwidth) Hz" }
        return kind == .hf ? "\(bandwidth) Hz" : (fmWide ? "FM wide" : "FM narrow")
    }

    /// PTT dla modemu: polecenie do serwera CAT pod podanym adresem albo VOX.
    func pttSpec(host: String, port: Int) -> String {
        switch pttMethod {
        case .cat: return "rigctld:\(host):\(port)"
        case .vox: return "vox"
        }
    }

    /// Argumenty `pat connect` (opcje Pat muszą stać przed poleceniem).
    func patConnectArguments(target: String, logPath: String?) -> [String] {
        var args = [String]()
        if let logPath {
            args += ["--log", logPath]
        }
        if ignoreBusy {
            args.append("--ignore-busy")
        }
        return args + ["connect", target]
    }

    /// Adres połączenia Pat ze stacją.
    func connectURL(to station: Station) -> String {
        switch kind {
        case .hf where activeModem == .ardop:
            return ArdopCommand.connectURL(callsign: station.callsign, bandwidth: ardopBandwidth)
        case .hf: return station.connectURL(bandwidth: bandwidth)
        case .fm: return "varafm:///\(station.callsign)"
        }
    }

    /// Stacja zapamiętana jako domyślna dla przycisku „Połącz”.
    var favoriteStation: Station? {
        guard !favoriteCallsign.isEmpty, favoriteDialHz > 0 else { return nil }
        return Station(
            callsign: favoriteCallsign,
            grid: "",
            distanceKm: nil,
            azimuth: nil,
            mode: favoriteMode,
            dialHz: favoriteDialHz,
            centerHz: kind == .hf ? favoriteDialHz + 1500 : favoriteDialHz,
            url: ""
        )
    }

    init() {}

    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decodeIfPresent(UUID.self, forKey: .id) ?? id
        name = try c.decodeIfPresent(String.self, forKey: .name) ?? name
        kind = try c.decodeIfPresent(RadioKind.self, forKey: .kind) ?? kind
        rigHost = try c.decodeIfPresent(String.self, forKey: .rigHost) ?? rigHost
        rigPort = try c.decodeIfPresent(Int.self, forKey: .rigPort) ?? rigPort
        catSource = try c.decodeIfPresent(CATSource.self, forKey: .catSource) ?? catSource
        hamlib = try c.decodeIfPresent(HamlibConfig.self, forKey: .hamlib) ?? hamlib
        captureDevice = try c.decodeIfPresent(String.self, forKey: .captureDevice) ?? captureDevice
        playbackDevice = try c.decodeIfPresent(String.self, forKey: .playbackDevice) ?? playbackDevice
        pttMethod = try c.decodeIfPresent(PTTMethod.self, forKey: .pttMethod) ?? pttMethod
        pttLeadMs = try c.decodeIfPresent(Int.self, forKey: .pttLeadMs) ?? pttLeadMs
        pttTailMs = try c.decodeIfPresent(Int.self, forKey: .pttTailMs) ?? pttTailMs
        driveDb = try c.decodeIfPresent(String.self, forKey: .driveDb) ?? driveDb
        txBufferMs = try c.decodeIfPresent(Int.self, forKey: .txBufferMs) ?? txBufferMs
        bandwidth = try c.decodeIfPresent(Int.self, forKey: .bandwidth) ?? bandwidth
        ardopBandwidth = try c.decodeIfPresent(Int.self, forKey: .ardopBandwidth) ?? ardopBandwidth
        fmWide = try c.decodeIfPresent(Bool.self, forKey: .fmWide) ?? fmWide
        hfRigMode = try c.decodeIfPresent(String.self, forKey: .hfRigMode) ?? hfRigMode
        filterWidth = try c.decodeIfPresent(FilterWidth.self, forKey: .filterWidth) ?? filterWidth
        fmRigMode = try c.decodeIfPresent(String.self, forKey: .fmRigMode) ?? fmRigMode
        ignoreBusy = try c.decodeIfPresent(Bool.self, forKey: .ignoreBusy) ?? ignoreBusy
        setsFMChannel = try c.decodeIfPresent(Bool.self, forKey: .setsFMChannel) ?? setsFMChannel
        modem = try c.decodeIfPresent(ModemKind.self, forKey: .modem) ?? modem
        band = try c.decodeIfPresent(String.self, forKey: .band) ?? band
        favoriteCallsign = try c.decodeIfPresent(String.self, forKey: .favoriteCallsign) ?? favoriteCallsign
        favoriteDialHz = try c.decodeIfPresent(Int.self, forKey: .favoriteDialHz) ?? favoriteDialHz
        favoriteMode = try c.decodeIfPresent(String.self, forKey: .favoriteMode) ?? favoriteMode
    }
}

/// Ustawienia aplikacji. Zapisywane w UserDefaults jako JSON.
struct Settings: Codable, Equatable {
    var callsign = ""
    var locator = ""
    /// Pusta ścieżka oznacza modem wbudowany w aplikację.
    var xaraPath = ""
    var patPath = ""
    /// Zapisuj dziennik, nagranie i raport z każdej sesji radiowej.
    var diagnostics = false
    var language: AppLanguage = .system
    var waterfallStyle: WaterfallStyle = .green
    /// Powiadomienia macOS o nowej poczcie i licznik nieprzeczytanych w Docku.
    var notifyNewMail = true
    /// Raz na dobę sprawdzaj na GitHubie, czy jest nowa wersja.
    var checkForUpdates = true
    /// Wymuś dźwięk modemu przez AUHAL (CoreAudio HAL, jak w ARDOP) zamiast AudioQueue.
    /// Pomaga, gdy xara nie dostaje dźwięku z karty (pętla audio się zatrzymuje).
    var forceAUHALAudio = false
    /// Klucz API Winlink dla zamówień listy bramek przez radio (wydawany programom przez Winlink Development Team).
    var winlinkAPIKey = ""
    /// Sieć Hybrid: moje stacje odbioru (MPS) z ostatniego odczytu lub zapisu w systemie Winlink.
    var mps: [String] = []
    /// Kiedy Maclink ostatnio zmienił MPS (bramki Hybrid poznają zmianę w ciągu około doby).
    var mpsChanged: Date?
    /// Połączenia cykliczne z ulubionymi stacjami.
    var autoConnect = AutoConnectSettings()
    var profiles: [RadioProfile] = [.ft710, .ic706]
    var activeProfileID: UUID?

    static let defaultsKey = "Maclink.settings.v1"

    // MARK: Profil aktywny

    var activeIndex: Int {
        profiles.firstIndex { $0.id == activeProfileID } ?? 0
    }

    /// Profil aktywny. Ustawienia radiowe poniżej czytają go i zapisują.
    var profile: RadioProfile {
        get { profiles.isEmpty ? RadioProfile() : profiles[activeIndex] }
        set {
            if profiles.isEmpty {
                profiles = [newValue]
                activeProfileID = newValue.id
            } else {
                profiles[activeIndex] = newValue
            }
        }
    }

    var captureDevice: String {
        get { profile.captureDevice }
        set { profile.captureDevice = newValue }
    }
    var playbackDevice: String {
        get { profile.playbackDevice }
        set { profile.playbackDevice = newValue }
    }
    var bandwidth: Int {
        get { profile.bandwidth }
        set { profile.bandwidth = newValue }
    }
    var rigHost: String {
        get { profile.rigHost }
        set { profile.rigHost = newValue }
    }
    var rigPort: Int {
        get { profile.rigPort }
        set { profile.rigPort = newValue }
    }
    var pttLeadMs: Int {
        get { profile.pttLeadMs }
        set { profile.pttLeadMs = newValue }
    }
    var pttTailMs: Int {
        get { profile.pttTailMs }
        set { profile.pttTailMs = newValue }
    }
    var driveDb: String {
        get { profile.driveDb }
        set { profile.driveDb = newValue }
    }
    var txBufferMs: Int {
        get { profile.txBufferMs }
        set { profile.txBufferMs = newValue }
    }
    var band: String {
        get { profile.band }
        set { profile.band = newValue }
    }
    var favoriteCallsign: String {
        get { profile.favoriteCallsign }
        set { profile.favoriteCallsign = newValue }
    }
    var favoriteDialHz: Int {
        get { profile.favoriteDialHz }
        set { profile.favoriteDialHz = newValue }
    }
    var favoriteMode: String {
        get { profile.favoriteMode }
        set { profile.favoriteMode = newValue }
    }
    var favoriteStation: Station? { profile.favoriteStation }

    // MARK: Zapis

    static func load() -> Settings {
        guard let data = UserDefaults.standard.data(forKey: defaultsKey),
              let decoded = try? JSONDecoder().decode(Settings.self, from: data) else {
            return Settings()
        }
        return decoded
    }

    func save() {
        if let data = try? JSONEncoder().encode(self) {
            UserDefaults.standard.set(data, forKey: Settings.defaultsKey)
        }
    }

    // MARK: Modem

    /// Argumenty wiersza poleceń dla modemu (XaraNext) w aktywnym profilu.
    /// `cat` to adres serwera CAT używany w tej sesji (dla Hamlib: uruchomiony rigctld).
    func xaraArguments(recordPath: String?, logPath: String?, cat: (host: String, port: Int)? = nil, uiPort: Int? = nil, uiToken: String? = nil) -> [String] {
        let p = profile
        let endpoint = cat ?? (p.rigHost, p.rigPort)
        var args = ["--call", callsign]
        switch p.kind {
        case .hf: args += ["--hf", String(p.bandwidth)]
        case .fm: args += ["--fm", p.fmWide ? "wide" : "narrow"]
        }
        args += [
            "--capture", p.captureDevice,
            "--playback", p.playbackDevice,
            "--radio",
            "--ptt", p.pttSpec(host: endpoint.host, port: endpoint.port),
            "--ptt-lead-ms", String(p.pttLeadMs),
            "--ptt-tail-ms", String(p.pttTailMs),
        ]
        let drive = p.driveDb.trimmingCharacters(in: .whitespaces)
        if !drive.isEmpty {
            args += ["--drive-db", drive]
        }
        if p.txBufferMs > 0 {
            args += ["--tx-buffer-ms", String(p.txBufferMs)]
        }
        // VARA HF 4.9.3 wycofała zmianę kluczowania planowaną na 2027 rok, więc modem
        // zostaje przy obecnym kluczowaniu także po 1 stycznia 2027 (w trybie „auto”
        // XaraNext przełączyłby się wtedy i zerwał zgodność z bramkami).
        if p.kind == .hf {
            args += ["--waveform", "legacy"]
        }
        if let uiPort {
            // Interfejs WWW modemu (tylko na tym komputerze): stąd Maclink bierze wodospad
            // i mierniki. Z tokenem może też włączyć ton próbny i zmieniać wysterowanie.
            args += ["--ui-port", String(uiPort)]
            if let uiToken {
                args += ["--ui-control", "--ui-token", uiToken]
            }
        }
        if let recordPath {
            args += ["--record", recordPath]
        }
        if let logPath {
            args += ["--log", logPath]
        }
        return args
    }

    /// Dawna domyślna ścieżka modemu; zapisana w ustawieniach oznacza „użyj wbudowanego”.
    static let legacyXaraPath = NSHomeDirectory() + "/xaranext/target/release/xara"

    /// Modem dołączony do aplikacji (Maclink.app/Contents/MacOS/xara), jeśli jest.
    static var bundledXaraPath: String? {
        guard let url = Bundle.main.url(forAuxiliaryExecutable: "xara"),
              FileManager.default.isExecutableFile(atPath: url.path) else {
            return nil
        }
        return url.path
    }

    var usesBundledXara: Bool {
        xaraPath.trimmingCharacters(in: .whitespaces).isEmpty
    }

    /// Program modemu: wskazany w ustawieniach, wbudowany albo z katalogu ~/xaranext.
    func resolvedXaraPath() -> String? {
        let fm = FileManager.default
        let custom = xaraPath.trimmingCharacters(in: .whitespaces)
        if !custom.isEmpty {
            return fm.isExecutableFile(atPath: custom) ? custom : nil
        }
        if let bundled = Settings.bundledXaraPath {
            return bundled
        }
        return fm.isExecutableFile(atPath: Settings.legacyXaraPath) ? Settings.legacyXaraPath : nil
    }

    // MARK: Pat

    /// Pat dołączony do aplikacji (Maclink.app/Contents/MacOS/pat), jeśli jest.
    static var bundledPatPath: String? {
        guard let url = Bundle.main.url(forAuxiliaryExecutable: "pat"),
              FileManager.default.isExecutableFile(atPath: url.path) else {
            return nil
        }
        return url.path
    }

    /// VOACAP wbudowany w aplikację (Contents/MacOS/voacapl i dane w Contents/Resources/itshfbc).
    /// Dane są tylko do odczytu: Pat uruchamia voacapl z osobnym katalogiem roboczym.
    static var bundledVoacap: (executable: String, dataDir: String)? {
        guard let exe = Bundle.main.url(forAuxiliaryExecutable: "voacapl"),
              FileManager.default.isExecutableFile(atPath: exe.path),
              let data = Bundle.main.resourceURL?.appendingPathComponent("itshfbc"),
              FileManager.default.fileExists(atPath: data.appendingPathComponent("coeffs").path) else {
            return nil
        }
        return (exe.path, data.path)
    }

    /// Program pat: wskazany w ustawieniach, wbudowany albo z typowych lokalizacji.
    func resolvedPatPath() -> String? {
        let fm = FileManager.default
        let custom = patPath.trimmingCharacters(in: .whitespaces)
        if !custom.isEmpty {
            return fm.isExecutableFile(atPath: custom) ? custom : nil
        }
        if let bundled = Settings.bundledPatPath {
            return bundled
        }
        let candidates = [
            "/usr/local/bin/pat",
            "/opt/homebrew/bin/pat",
            NSHomeDirectory() + "/go/bin/pat",
            "/usr/bin/pat",
        ]
        return candidates.first { fm.isExecutableFile(atPath: $0) }
    }
}

extension Settings {
    /// Pola z wersji sprzed profili radiowych (ustawienia radia leżały bezpośrednio w Settings).
    private enum LegacyKeys: String, CodingKey {
        case captureDevice, playbackDevice, bandwidth, rigHost, rigPort
        case pttLeadMs, pttTailMs, driveDb, txBufferMs, band
        case favoriteCallsign, favoriteDialHz, favoriteMode
    }

    /// Odczyt tolerujący brak pól i przenoszący stare ustawienia do profilu FT-710.
    init(from decoder: Decoder) throws {
        self.init()
        let c = try decoder.container(keyedBy: CodingKeys.self)
        callsign = try c.decodeIfPresent(String.self, forKey: .callsign) ?? callsign
        locator = try c.decodeIfPresent(String.self, forKey: .locator) ?? locator
        xaraPath = try c.decodeIfPresent(String.self, forKey: .xaraPath) ?? xaraPath
        if xaraPath == Settings.legacyXaraPath {
            xaraPath = ""
        }
        patPath = try c.decodeIfPresent(String.self, forKey: .patPath) ?? patPath
        diagnostics = try c.decodeIfPresent(Bool.self, forKey: .diagnostics) ?? diagnostics
        language = try c.decodeIfPresent(AppLanguage.self, forKey: .language) ?? language
        waterfallStyle = try c.decodeIfPresent(WaterfallStyle.self, forKey: .waterfallStyle) ?? waterfallStyle
        notifyNewMail = try c.decodeIfPresent(Bool.self, forKey: .notifyNewMail) ?? notifyNewMail
        checkForUpdates = try c.decodeIfPresent(Bool.self, forKey: .checkForUpdates) ?? checkForUpdates
        forceAUHALAudio = try c.decodeIfPresent(Bool.self, forKey: .forceAUHALAudio) ?? forceAUHALAudio
        winlinkAPIKey = try c.decodeIfPresent(String.self, forKey: .winlinkAPIKey) ?? winlinkAPIKey
        mps = try c.decodeIfPresent([String].self, forKey: .mps) ?? mps
        mpsChanged = try c.decodeIfPresent(Date.self, forKey: .mpsChanged)
        autoConnect = try c.decodeIfPresent(AutoConnectSettings.self, forKey: .autoConnect) ?? autoConnect
        activeProfileID = try c.decodeIfPresent(UUID.self, forKey: .activeProfileID)

        if let saved = try c.decodeIfPresent([RadioProfile].self, forKey: .profiles), !saved.isEmpty {
            profiles = saved
        } else {
            // Ustawienia sprzed profili: radio z dotychczasowych pól + gotowy profil IC-706.
            let legacy = try decoder.container(keyedBy: LegacyKeys.self)
            var hf = RadioProfile.ft710
            hf.captureDevice = try legacy.decodeIfPresent(String.self, forKey: .captureDevice) ?? hf.captureDevice
            hf.playbackDevice = try legacy.decodeIfPresent(String.self, forKey: .playbackDevice) ?? hf.playbackDevice
            hf.bandwidth = try legacy.decodeIfPresent(Int.self, forKey: .bandwidth) ?? hf.bandwidth
            hf.rigHost = try legacy.decodeIfPresent(String.self, forKey: .rigHost) ?? hf.rigHost
            hf.rigPort = try legacy.decodeIfPresent(Int.self, forKey: .rigPort) ?? hf.rigPort
            hf.pttLeadMs = try legacy.decodeIfPresent(Int.self, forKey: .pttLeadMs) ?? hf.pttLeadMs
            hf.pttTailMs = try legacy.decodeIfPresent(Int.self, forKey: .pttTailMs) ?? hf.pttTailMs
            hf.driveDb = try legacy.decodeIfPresent(String.self, forKey: .driveDb) ?? hf.driveDb
            hf.txBufferMs = try legacy.decodeIfPresent(Int.self, forKey: .txBufferMs) ?? hf.txBufferMs
            hf.band = try legacy.decodeIfPresent(String.self, forKey: .band) ?? hf.band
            hf.favoriteCallsign = try legacy.decodeIfPresent(String.self, forKey: .favoriteCallsign) ?? hf.favoriteCallsign
            hf.favoriteDialHz = try legacy.decodeIfPresent(Int.self, forKey: .favoriteDialHz) ?? hf.favoriteDialHz
            hf.favoriteMode = try legacy.decodeIfPresent(String.self, forKey: .favoriteMode) ?? hf.favoriteMode
            profiles = [hf, .ic706]
            activeProfileID = hf.id
        }
        if activeProfileID == nil || !profiles.contains(where: { $0.id == activeProfileID }) {
            activeProfileID = profiles.first?.id
        }
    }
}
