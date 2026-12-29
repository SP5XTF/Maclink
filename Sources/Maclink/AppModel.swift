import Foundation
import SwiftUI
import AppKit

/// Wpis w dzienniku aplikacji.
struct LogLine: Identifiable {
    let id: Int
    let time: Date
    let source: String
    let text: String
}

/// Źródło listy bramek.
enum StationSource: String, CaseIterable, Identifiable {
    case pat
    case radio
    var id: String { rawValue }
}

/// Szkic nowej wiadomości przekazywany do okna pisania.
struct Draft: Identifiable {
    let id = UUID()
    var to = ""
    var cc = ""
    var subject = ""
    var body = ""
    var attachmentPaths: [String] = []
    /// Tylko połączenia P2P: Pat nie wyśle jej przez bramkę do serwera Winlink.
    var p2pOnly = false
    /// Edytowana wiadomość z „Do wysłania”: po zapisaniu nowej wersji stara jest usuwana.
    var replacing: MailMessage?
}

@MainActor
final class AppModel: ObservableObject {
    @Published var settings: Settings {
        didSet {
            if settings != oldValue { settings.save() }
            if settings.autoConnect != oldValue.autoConnect { restartAutoConnect() }
            if settings.checkForUpdates != oldValue.checkForUpdates {
                if settings.checkForUpdates {
                    startUpdateChecks()
                } else {
                    updateTask?.cancel()
                    availableUpdate = nil
                }
            }
            if settings.notifyNewMail != oldValue.notifyNewMail {
                if settings.notifyNewMail { MailNotifier.requestAuthorization() }
                updateDockBadge()
            }
            if settings.language != oldValue.language {
                Loc.applyToSystemMenus(settings.language, changed: true)
            }
            Loc.language = settings.language
            monitor.style = settings.waterfallStyle
        }
    }

    // Poczta
    @Published var folders: [MailFolder: [MailMessage]] = [:]
    /// Foldery własne użytkownika (obok folderów Pat).
    @Published var customFolders: [MailFolder] = []
    @Published var patEnvironment: PatEnvironment?
    @Published var mailboxError: String?
    @Published var draft: Draft?
    @Published var showPositionReport = false

    // Książka adresowa, historia połączeń i ulubione stacje (pliki JSON).
    @Published var addressBook = AddressBook() {
        didSet { if addressBook != oldValue { RecordStore.save(addressBook, to: "contacts.json") } }
    }
    @Published var history = ConnectionHistory() {
        didSet { if history != oldValue { RecordStore.save(history, to: "history.json") } }
    }
    /// Lista bramek odebrana przez radio w wiadomości od Winlink (SERVICE).
    @Published var radioChannels: WinlinkChannelList? {
        didSet { if let radioChannels, radioChannels != oldValue { RecordStore.save(radioChannels, to: "channels.json") } }
    }
    /// Skąd brać listę bramek: z Pat (internet) czy z wiadomości Winlink (radio).
    @Published var stationSource: StationSource = .pat
    /// Ostatnia zgłoszona odpowiedź z błędem od SERVICE (żeby nie powtarzać komunikatu).
    var reportedServiceError: String?
    @Published var favorites: [FavoriteStation] = [] {
        didSet { if favorites != oldValue { RecordStore.save(favorites, to: "favorites.json") } }
    }
    /// Ustawienia kanału FM (przemiennik, subton) dla stacji; brak wpisu = simpleks.
    @Published var fmChannels: [String: FMChannelSetup] = [:] {
        didSet { if fmChannels != oldValue { RecordStore.save(fmChannels, to: "fm-channels.json") } }
    }

    // Radio i modem
    @Published var stations: [Station] = []
    @Published var loadingStations = false
    @Published var modem = ModemStatus()
    @Published var link = LinkStats()
    var relays: [TCPRelay] = []
    @Published var xaraRunning = false
    @Published var patRunning = false
    @Published var rigText = ""
    @Published var rigWarning: String?
    @Published var modemVersion: String?
    @Published var inputDevices: [AudioDevice] = []
    @Published var outputDevices: [AudioDevice] = []

    /// Wodospad i mierniki modemu (osobny obiekt, odświeżany często).
    let monitor = ModemMonitor()
    /// Modem działa w trybie podglądu pasma, bez połączenia.
    @Published var listening = false
    // P2P i radio-only
    @Published var p2pListening = false
    @Published var p2pStatus = ""
    @Published var p2pPeer: String?
    var p2pTask: Task<Void, Never>?
    var p2pDialHz = 0
    /// Identyfikatory wiadomości w „Odebrane” przy ostatnim odczycie (do powiadomień).
    var knownInboxIDs: Set<String>?
    // Czat
    @Published var chatState: ChatState = .off
    @Published var chatStatus = ""
    @Published var chatLines: [ChatLine] = RecordStore.load([ChatLine].self, from: "chat-history.json") ?? []
    @Published var chatBuffer = 0
    var chatTask: Task<Void, Never>?
    var chatHost: VaraHostClient?
    var chatReceive = ChatReceiveBuffer()
    /// Rodzaj połączeń z listą bramek: Winlink (CMS) albo radio-only (Hybrid). Zapamiętywany.
    @Published var networkMode: ConnectMode = ConnectMode(rawValue: UserDefaults.standard.string(forKey: "Maclink.networkMode") ?? "") ?? .winlink {
        didSet { UserDefaults.standard.set(networkMode.rawValue, forKey: "Maclink.networkMode") }
    }

    // Sieć Hybrid: stacje odbioru (MPS) i test echo
    @Published var showHybrid = false
    @Published var hybridStations: [HybridStation] = []
    @Published var hybridBusy = false

    // Hamlib (rigctld uruchamiany przez Maclink)
    @Published var rigModels: [RigModel] = []
    /// Czy lista modeli pochodzi z działającego rigctld (a nie z listy wbudowanej).
    @Published var rigModelsFromRigctld = false
    @Published var serialPorts: [String] = []
    @Published var hamlibRunning = false
    var hamlibProcess: ManagedProcess?
    /// Ostatni odczyt SWR z radia (w czasie nadawania) i czas odczytu.
    @Published var swr: Double?
    /// Ostatni odczyt ALC z radia (0…1) i czas odczytu.
    @Published var alc: Double?
    @Published var alcTime: Date?
    var alcUnsupported = false
    /// Podpowiedź o wejściu audio pokazana już przy tym starcie modemu.
    var audioHintShown = false
    // Aktualizacje
    @Published var availableUpdate: ReleaseInfo?
    /// Wynik sprawdzenia z menu (pokazywany w oknie dialogowym).
    @Published var updateMessage: String?
    var updateTask: Task<Void, Never>?
    @Published var swrTime: Date?
    /// Radio albo serwer CAT nie podaje SWR: nie pytamy więcej w tej sesji modemu.
    var swrUnsupported = false
    var swrTask: Task<Void, Never>?
    /// Bufor linii protokołu VARA z kanału poleceń (modemy bez konsoli protokołu).
    var hostLines = HostLineBuffer()
    var hamlibPort: Int?
    var hamlibSignature: [String]?

    // Konto Winlink
    @Published var accountReady = false
    @Published var showAccountSetup = false
    @Published var showPasswordChange = false
    @Published var recoveryEmail: String?

    // Sesja
    @Published var sessionActive = false
    @Published var sessionStatus = ""

    // Log: widok odświeża się przez `logVersion`, najwyżej 10 razy na sekundę.
    var log: [LogLine] = []
    @Published var logVersion = 0
    var logRefreshScheduled = false
    var nextLogID = 0
    let logFile = LogFile()

    var xara: ManagedProcess?
    var pat: ManagedProcess?
    var sessionTask: Task<Void, Never>?
    // Połączenia cykliczne
    @Published var autoConnectNext: Date?
    /// Wynik ostatniego terminu (do widoku Połączenia cykliczne).
    @Published var autoConnectLast: String?
    var autoConnectTask: Task<Void, Never>?
    var autoConnectActivity: NSObjectProtocol?
    var sessionConnected = false
    let clock: DateFormatter
    let stamp: DateFormatter

    init() {
        // Język ustawiamy z lokalnej kopii: przed zainicjowaniem wszystkich pól
        // nie wolno jeszcze odczytywać właściwości obiektu.
        let loaded = Settings.load()
        Loc.language = loaded.language
        Loc.applyToSystemMenus(loaded.language, changed: false)
        settings = loaded
        let clockFormatter = DateFormatter()
        clockFormatter.dateFormat = "HH:mm:ss.SSS"
        clock = clockFormatter
        let stampFormatter = DateFormatter()
        stampFormatter.dateFormat = "yyyyMMdd-HHmmss"
        stamp = stampFormatter
        // Od tego miejsca obiekt jest w pełni zainicjowany.
        addressBook = RecordStore.load(AddressBook.self, from: "contacts.json") ?? AddressBook()
        history = RecordStore.load(ConnectionHistory.self, from: "history.json") ?? ConnectionHistory()
        favorites = RecordStore.load([FavoriteStation].self, from: "favorites.json") ?? []
        fmChannels = RecordStore.load([String: FMChannelSetup].self, from: "fm-channels.json") ?? [:]
        radioChannels = RecordStore.load(WinlinkChannelList.self, from: "channels.json")
        monitor.style = settings.waterfallStyle
        rigText = L("nie odczytano")
        sessionStatus = L("Gotowy")
        // Zapis do zamkniętego potoku ma zwracać błąd zamiast kończyć aplikację.
        signal(SIGPIPE, SIG_IGN)
        addLog("APP", L("Maclink %@ uruchomiony", UpdateCheck.currentVersion))
        refreshAccountState()
        // Listy urządzeń od razu po starcie, żeby ustawienia nie pokazywały „niepodłączone”.
        refreshAudioDevices()
        refreshSerialPorts()
        // Programy pomocnicze, które przeżyły poprzednie uruchomienie, blokowałyby porty modemu.
        Task { await cleanUpOrphans() }
        restartAutoConnect()
    }

    // MARK: - Log

    func addLog(_ source: String, _ text: String) {
        nextLogID += 1
        let line = LogLine(id: nextLogID, time: Date(), source: source, text: text)
        log.append(line)
        logFile.append(format(line))
        if log.count > 20000 {
            log.removeFirst(log.count - 20000)
        }
        scheduleLogRefresh()
    }

    func scheduleLogRefresh() {
        guard !logRefreshScheduled else { return }
        logRefreshScheduled = true
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 100_000_000)
            guard let self else { return }
            self.logRefreshScheduled = false
            self.logFile.flush()
            self.logVersion += 1
        }
    }

    func format(_ line: LogLine) -> String {
        "\(clock.string(from: line.time)) [\(line.source)] \(line.text)"
    }

    var visibleLogText: String {
        log.suffix(500).map { format($0) }.joined(separator: "\n")
    }

    func clearLog() {
        log.removeAll()
        logFile.clear()
        logVersion += 1
    }
}
