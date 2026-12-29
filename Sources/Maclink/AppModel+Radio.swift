import Foundation

// Radio, modem, Pat, profile radiowe i przekaźnik Pat ↔ modem.
extension AppModel {
    // MARK: - Radio (serwer CAT / rigctld)

    var rig: RigctlClient {
        RigctlClient(host: catEndpoint.host, port: catEndpoint.port)
    }

    func describe(_ state: RigState?) -> String {
        guard let state else { return L("brak odczytu") }
        let split: String
        switch state.split {
        case .some(true): split = L("WŁĄCZONY")
        case .some(false): split = L("wyłączony")
        case .none: split = L("nieznany")
        }
        let filter = state.passband > 0 ? ", " + L("filtr %ld Hz", state.passband) : ""
        return "\(Station.formatKHz(state.frequencyHz)) kHz, \(state.mode)\(filter), split \(split)"
    }

    func present(_ state: RigState) {
        rigText = "\(Station.formatKHz(state.frequencyHz)) kHz, \(state.mode)"
        if state.split == true {
            rigWarning = L("SPLIT jest włączony – wyłącz go przed połączeniem.")
        } else if !Hamlib.sameMode(state.mode, settings.profile.rigMode) {
            rigWarning = L("Tryb radia inny niż %@.", settings.profile.rigMode)
        } else {
            rigWarning = nil
        }
        addLog("CAT", L("radio: ") + describe(state))
    }

    func presentRigError(_ error: Error) {
        rigText = L("brak odczytu")
        rigWarning = error.localizedDescription
        addLog("CAT", L("BŁĄD: %@", error.localizedDescription))
    }

    @discardableResult
    func readRig() async -> RigState? {
        guard await ensureCATServer() else { return nil }
        let client = rig
        do {
            let state = try await Task.detached { try client.readState() }.value
            present(state)
            return state
        } catch {
            presentRigError(error)
            return nil
        }
    }

    /// Ustawia tryb profilu (DATA-U albo FM) i częstotliwość VFO; zwraca stan radia tylko wtedy, gdy radio ją przyjęło.
    @discardableResult
    func setRig(dialHz: Int, callsign: String? = nil) async -> RigState? {
        guard await ensureCATServer() else { return nil }
        let client = rig
        let profile = settings.profile
        let mode = profile.rigMode
        let widths = profile.filterCandidates
        addLog("CAT", L("ustawiam tryb %@ i VFO %@ kHz", mode, Station.formatKHz(dialHz)))
        do {
            let state = try await Task.detached { try client.tune(mode: mode, hz: dialHz, widths: widths) }.value
            present(state)
            if profile.filterTooNarrow(passband: state.passband) {
                addLog("CAT", L("UWAGA: filtr radia (%ld Hz) jest węższy niż pasmo modemu (%ld Hz) i obcina odbiór. Modem może wtedy stale zgłaszać zajęty kanał i nie zacząć nadawać. Ustaw szerszy filtr w radiu.", state.passband, profile.signalBandwidth ?? 0))
            }
            // Kanał FM (simpleks, subton) zaraz po strojeniu, także gdy kontrola niżej przerwie
            // połączenie: DUP−/DUP+ zostawione przez inny program ma zniknąć w każdym przypadku.
            if settings.profile.kind == .fm, settings.profile.setsFMChannel {
                await setFMChannel(fmChannel(callsign: callsign, dialHz: dialHz))
            }
            if state.frequencyHz != dialHz {
                addLog("CAT", L("UWAGA: radio pokazuje %@ kHz zamiast %@ kHz", Station.formatKHz(state.frequencyHz), Station.formatKHz(dialHz)))
                return nil
            }
            // Nadawanie w złym trybie (np. VARA FM w USB) nie ma sensu: przerywamy.
            guard Hamlib.sameMode(state.mode, mode) else {
                rigWarning = L("Radio nie przełączyło się na tryb %@ (pokazuje %@). Ustaw tryb ręcznie albo sprawdź program sterujący radiem.", mode, state.mode)
                addLog("CAT", L("BŁĄD: %@", rigWarning ?? ""))
                return nil
            }
            return state
        } catch {
            presentRigError(error)
            return nil
        }
    }

    /// Ustawienia kanału FM zapisane dla stacji, a bez wpisu simpleks.
    func fmChannel(callsign: String?, dialHz: Int) -> FMChannelSetup {
        guard let callsign else { return .simplex }
        return fmChannels[FMChannelSetup.key(callsign: callsign, dialHz: dialHz)] ?? .simplex
    }

    func saveFMChannel(_ setup: FMChannelSetup, callsign: String, dialHz: Int) {
        let key = FMChannelSetup.key(callsign: callsign, dialHz: dialHz)
        fmChannels[key] = setup.isSimplex ? nil : setup
    }

    /// Przesunięcie i subton po strojeniu. Odmowa radia nie przerywa połączenia: wiele radiów
    /// i serwerów CAT nie obsługuje części tych poleceń, a kanał może już być ustawiony dobrze.
    private func setFMChannel(_ setup: FMChannelSetup) async {
        let client = rig
        let commands = setup.rigctlCommands
        addLog("CAT", L("kanał FM: %@ (%@)", setup.summary, commands.joined(separator: ", ")))
        do {
            let fallbacks = setup.shift == .none ? ["R None": FMChannelSetup.simplexFallback] : [:]
            let rejected = try await Task.detached { try client.setChannel(commands, fallbacks: fallbacks) }.value
            for message in rejected {
                if message.hasSuffix("(RPRT 0)") {
                    let offsetOnly = message.contains("O 0")
                    addLog("CAT", offsetOnly ? message + " " + L("– nadawanie na częstotliwości odbioru, choć radio może dalej pokazywać DUP.") : message)
                } else {
                    addLog("CAT", L("UWAGA: radio nie przyjęło %@. Jeśli bramka nie odpowiada, sprawdź przesunięcie i subton w radiu.", message))
                }
            }
        } catch {
            addLog("CAT", L("UWAGA: nie ustawiono przesunięcia ani subtonu: %@", error.localizedDescription))
        }
    }

    // MARK: - Modem (XaraNext)

    @discardableResult
    func startXara(recordPath: String?, logPath: String?) -> Bool {
        guard !xaraRunning else { return true }
        guard audioDevicesReady() else { return false }
        if settings.profile.activeModem == .mercury {
            return startMercury(logPath: logPath)
        }
        if settings.profile.activeModem == .ion {
            return startIon()
        }
        if settings.profile.activeModem == .data2g {
            return startData2G()
        }
        if settings.profile.activeModem == .ardop {
            return startArdop(logPath: logPath)
        }
        guard let path = settings.resolvedXaraPath() else {
            if settings.usesBundledXara {
                addLog("APP", L("BŁĄD: brak wbudowanego modemu. Zbuduj aplikację skryptem build-app.sh albo wskaż program xara w Ustawieniach."))
            } else {
                addLog("APP", L("BŁĄD: nie ma programu modemu pod ścieżką %@", settings.xaraPath))
            }
            return false
        }
        let uiPort = AppModel.freeLocalPort()
        // Losowy token: sterowanie modemem (ton próbny, wysterowanie) tylko dla Maclink.
        let uiToken = String((0..<24).map { _ in "ABCDEFGHJKLMNPQRSTUVWXYZabcdefghijkmnopqrstuvwxyz23456789".randomElement()! })
        let args = settings.xaraArguments(recordPath: recordPath, logPath: logPath, cat: catEndpoint, uiPort: uiPort, uiToken: uiToken)
        addLog("APP", L("start modemu: %@ ", path) + args.joined(separator: " ").replacingOccurrences(of: uiToken, with: "…"))
        do {
            let halCapture = settings.forceAUHALAudio || XaraCapture.usesHAL(device: settings.captureDevice)
            if halCapture {
                addLog("APP", settings.forceAUHALAudio
                        ? L("dźwięk modemu przez AUHAL (wymuszony w Ustawieniach)")
                        : L("dźwięk modemu przez AUHAL (AudioQueue nie działał na tym Macu)"))
            }
            let process = try ManagedProcess(path: path, arguments: args,
                                             environment: halCapture ? XaraCapture.halEnvironment : [:])
            xara = process
            xaraRunning = true
            startSWRPolling()
            if let uiPort {
                monitor.connect(port: uiPort, token: uiToken)
            }
            modem = ModemStatus()
            Task { [weak self] in
                for await event in process.events {
                    guard let self else { return }
                    switch event {
                    case .line(let line):
                        self.modem.update(line: line)
                        self.link.update(modemLine: line)
                        self.monitor.noteModemLine(line)
                        self.addLog("XARA", line)
                        if line.contains("switching to AUHAL") {
                            XaraCapture.rememberHAL(device: self.settings.captureDevice)
                            self.audioHintShown = true
                        } else if line.contains("audio loop stalled") || line.contains("capture (no audio)") {
                            // xara otworzyła kartę, ale nie dostaje z niej próbek — pętla audio staje.
                            // Jeśli to nie był już AUHAL, zapamiętujemy go na następną próbę.
                            if !halCapture { XaraCapture.rememberHAL(device: self.settings.captureDevice) }
                            if !self.audioHintShown {
                                self.audioHintShown = true
                                self.addLog("APP", halCapture
                                    ? L("Pętla audio modemu zacięła się w trakcie nadawania na karcie „%@”. Audio działa (AUHAL odbiera próbki), ale karta co jakiś czas się gubi. Spróbuj: zwiększ „Bufor nadawania” w Ustawieniach (np. 250 ms), użyj krótkiego kabla USB i innego portu (bez huba), wyłącz oszczędzanie energii USB.", self.settings.captureDevice)
                                    : L("Modem nie dostaje dźwięku z karty „%@” (pętla audio stanęła). Następnym razem użyję trybu AUHAL; możesz go też włączyć od razu w Ustawieniach (Wymuś AUHAL dla dźwięku modemu).", self.settings.captureDevice))
                            }
                        } else {
                            self.noteModemAudioError(line)
                        }
                        if line.contains("< CONNECTED") {
                            self.sessionConnected = true
                            self.sessionStatus = L("Połączono – trwa wymiana poczty")
                        }
                    case .exit(let status):
                        self.xaraRunning = false
                        self.xara = nil
                        self.monitor.disconnect()
                        self.listening = false
                        self.modem.ptt = false
                        self.addLog("APP", L("modem zakończył pracę (kod %d)", status))
                    }
                }
            }
            return true
        } catch {
            addLog("APP", L("BŁĄD uruchomienia modemu: %@", error.localizedDescription))
            return false
        }
    }

    func stopXara() {
        guard let process = xara else { return }
        addLog("APP", L("zatrzymuję modem"))
        // Najpierw zamykamy połączenie z interfejsem WWW modemu: otwarte połączenie
        // potrafi opóźnić jego zamknięcie o kilka sekund.
        monitor.disconnect()
        process.interrupt()
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 4_000_000_000)
            guard let self else { return }
            if self.xaraRunning, self.xara === process {
                self.addLog("APP", L("modem nie zareagował, wymuszam zakończenie"))
                process.terminate()
            }
        }
    }

    // MARK: - Pat

    func loadStations(forceDownload: Bool) async {
        if stationSource == .radio, !forceDownload {
            let list = radioChannels?.stations(kind: settings.profile.kind, band: settings.band, myLocator: settings.locator) ?? []
            stations = list
            addLog("PAT", L("lista stacji z wiadomości Winlink: %ld pozycji", list.count))
            return
        }
        guard let patPath = settings.resolvedPatPath() else {
            addLog("PAT", L("BŁĄD: nie znaleziono programu pat"))
            return
        }
        loadingStations = true
        defer { loadingStations = false }
        // Bramki innych modemów (np. Mercury) mają własny kod usługi, a w filtrze trybów Pat
        // ich nie ma: wybieramy je samym kodem usługi z konfiguracji.
        var args = settings.profile.activeModem.patModeFilter
            ? ["rmslist", "-m", settings.profile.patTransport, "-s"]
            : ["rmslist", "-s"]
        // Pusty wybór pasma = wszystkie pasma.
        if !settings.band.isEmpty {
            args += ["-b", settings.band]
        }
        if forceDownload { args.append("-d") }
        addLog("PAT", "pat " + args.joined(separator: " "))
        do {
            try await ensurePatConfig()
            // Z prognozą propagacji (VOACAP) Pat liczy jakość ścieżki do każdej bramki KF,
            // co przy wszystkich pasmach może potrwać kilkanaście sekund.
            if settings.profile.kind == .hf, Settings.bundledVoacap != nil {
                sessionStatus = L("Liczę prognozę propagacji dla bramek…")
            }
            let result = try await runCapture(path: patPath, arguments: patArgs(args), timeout: 180)
            let parsed = Station.parseList(result.output)
            stations = parsed
            addLog("PAT", L("lista stacji: %ld pozycji", parsed.count))
            if sessionStatus == L("Liczę prognozę propagacji dla bramek…") {
                sessionStatus = L("Gotowy")
            }
            if parsed.isEmpty {
                let preview = String(result.output.trimmingCharacters(in: .whitespacesAndNewlines).prefix(600))
                addLog("PAT", L("odpowiedź programu: ") + (preview.isEmpty ? L("(pusta)") : preview))
            }
        } catch {
            addLog("PAT", L("BŁĄD: %@", error.localizedDescription))
        }
    }

    // MARK: - Profile radiowe

    func selectProfile(_ id: UUID) {
        guard !sessionActive, settings.profiles.contains(where: { $0.id == id }) else { return }
        stopCATServer()
        settings.activeProfileID = id
        stations = []
        rigWarning = nil
        rigText = L("nie odczytano")
        addLog("APP", L("profil radia: %@", settings.profile.name))
    }

    func addProfile(kind: RadioKind) {
        var profile = kind == .hf ? RadioProfile.ft710 : RadioProfile.ic706
        profile.hamlib = HamlibConfig()
        profile.name = kind == .hf ? L("Nowe radio HF") : L("Nowe radio FM")
        settings.profiles.append(profile)
        selectProfile(profile.id)
    }

    func duplicateProfile() {
        var copy = settings.profile
        copy.id = UUID()
        copy.name = L("%@ (kopia)", copy.name)
        settings.profiles.append(copy)
        selectProfile(copy.id)
    }

    func deleteActiveProfile() {
        guard settings.profiles.count > 1, !sessionActive else { return }
        settings.profiles.remove(at: settings.activeIndex)
        if let first = settings.profiles.first {
            selectProfile(first.id)
        }
    }

    func setFavorite(_ station: Station) {
        settings.favoriteCallsign = station.callsign
        settings.favoriteDialHz = station.dialHz
        settings.favoriteMode = station.mode
        addLog("APP", L("stacja domyślna: %@, VFO %@ kHz", station.callsign, station.dialText))
    }

    @discardableResult
    func startPat(target: String, logPath: String? = nil) -> Bool {
        guard !patRunning else {
            addLog("PAT", L("połączenie już trwa"))
            return false
        }
        guard let patPath = settings.resolvedPatPath() else {
            addLog("PAT", L("BŁĄD: nie znaleziono programu pat"))
            return false
        }
        guard let password = Keychain.password(for: settings.callsign) else {
            addLog("PAT", L("BŁĄD: brak hasła Winlink. Skonfiguruj konto w Ustawieniach."))
            return false
        }
        // Test echo ma sens tylko w sesji radio-only; Pat wysłałby go w każdej.
        if !P2P.isRadioOnly(target) { holdEchoTests() }
        addLog("PAT", "pat connect '\(target)'")
        do {
            let process = try ManagedProcess(
                path: patPath,
                arguments: patArgs(settings.profile.patConnectArguments(target: target, logPath: logPath)),
                environment: PatConfig.environment(password: password),
                keepStdinOpen: true
            )
            pat = process
            patRunning = true
            Task { [weak self] in
                for await event in process.events {
                    guard let self else { return }
                    switch event {
                    case .line(let raw):
                        // Pytanie Pat przy zajętym kanale nie ma końca linii i skleja się
                        // z następnym wierszem: usuwamy je, zostawiając właściwą treść.
                        let line = PatOutput.removingPrompts(raw)
                        if line.isEmpty { break }
                        self.link.update(patLine: line)
                        self.addLog("PAT", line)
                        if line.contains("Waiting for clear channel") {
                            self.sessionStatus = L("Kanał zajęty – czekam, aż się zwolni…")
                            self.watchBusyChannel(process)
                        }
                        if line.contains("Connected to") {
                            self.sessionConnected = true
                            self.sessionStatus = L("Połączono – trwa wymiana poczty")
                        }
                    case .exit(let status):
                        self.patRunning = false
                        self.pat = nil
                        self.releaseEchoTests()
                        self.addLog("PAT", L("pat zakończył pracę (kod %d)", status))
                    }
                }
            }
            return true
        } catch {
            releaseEchoTests()
            addLog("PAT", L("BŁĄD uruchomienia pat: %@", error.localizedDescription))
            return false
        }
    }

    func stopPat() {
        // Gdy Pat czeka na wolny kanał, „a” przerywa to oczekiwanie zgodnie z jego pytaniem.
        pat?.send("a\n")
        pat?.interrupt()
    }

    // MARK: - Przekaźnik Pat ↔ modem

    func startRelays() -> Bool {
        stopRelays()
        // ARDOP ma własny protokół: Pat łączy się z ardopcf bez przekaźnika.
        guard settings.profile.activeModem.usesVaraHost else { return true }
        // Modemy inne niż XaraNext nie wypisują protokołu na konsolę: stan łącza czytamy
        // z odpowiedzi modemu na kanale poleceń.
        var tap: (@Sendable (Data) -> Void)?
        if !settings.profile.activeModem.hasMonitor {
            tap = { [weak self] data in
                Task { @MainActor [weak self] () -> Void in
                    self?.handleHostData(data)
                }
            }
        }
        let command = TCPRelay(listenPort: ModemPorts.patCommand, targetPort: ModemPorts.modemCommand,
                               onModemData: tap) { _, _ in }
        let data = TCPRelay(listenPort: ModemPorts.patCommand + 1, targetPort: ModemPorts.modemCommand + 1) { [weak self] toModem, fromModem in
            // Licznik bajtów aktualizujemy w wątku głównym.
            guard let model = self else { return }
            Task { @MainActor in
                model.link.bytesSent += toModem
                model.link.bytesReceived += fromModem
            }
        }
        do {
            try command.start()
            try data.start()
            relays = [command, data]
            return true
        } catch {
            command.stop()
            data.stop()
            addLog("APP", L("BŁĄD: nie można otworzyć portów %@: %@", "\(ModemPorts.patCommand)/\(ModemPorts.patCommand + 1)", error.localizedDescription))
            return false
        }
    }

    func stopRelays() {
        for relay in relays {
            relay.stop()
        }
        relays.removeAll()
    }

    // MARK: - Urządzenia dźwiękowe i modem

    func refreshAudioDevices() {
        inputDevices = AudioDevices.inputs()
        outputDevices = AudioDevices.outputs()
    }

    /// Odczytuje wersję modemu (`xara --version`) do wyświetlenia w Ustawieniach.
    func checkModem() async {
        guard let path = settings.resolvedXaraPath() else {
            modemVersion = nil
            return
        }
        if let result = try? await runCapture(path: path, arguments: ["--version"]) {
            let text = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            modemVersion = text.isEmpty ? nil : text
        }
    }

    // MARK: - Podgląd pasma

    /// Uruchamia sam modem, bez połączenia, żeby zobaczyć wodospad i poziomy.
    func startListening() async {
        guard !sessionActive, !xaraRunning else { return }
        guard await prepareModemPorts() else { return }
        guard await ensureCATServer() else { return }
        if startXara(recordPath: nil, logPath: nil) {
            listening = true
            addLog("APP", L("podgląd pasma: modem nasłuchuje"))
        } else {
            stopCATServer()
        }
    }

    func stopListening() async {
        guard listening else { return }
        listening = false
        await shutDownXara()
        releaseCATIfIdle()
        addLog("APP", L("podgląd pasma zakończony"))
    }

    // MARK: - Porty modemu

    /// Zamyka programy pomocnicze osierocone przez poprzednie uruchomienie Maclink.
    @discardableResult
    func cleanUpOrphans() async -> Int {
        guard let result = try? await runCapture(path: "/bin/ps", arguments: ["-axo", "pid=,ppid=,comm="], timeout: 5) else {
            return 0
        }
        let orphans = ProcessCleanup.orphanedHelpers(in: ProcessCleanup.parsePS(result.output))
        for process in orphans {
            addLog("APP", L("zamykam pozostawiony program %@ (PID %d)", process.name, process.pid))
            kill(process.pid, SIGTERM)
        }
        if !orphans.isEmpty {
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            for process in orphans {
                kill(process.pid, SIGKILL)
            }
        }
        return orphans.count
    }

    /// Sprawdza, czy porty modemu są wolne; w razie potrzeby sprząta po poprzednim uruchomieniu.
    func prepareModemPorts() async -> Bool {
        audioHintShown = false
        guard await ensureMicrophoneAccess() else { return false }
        if ProcessCleanup.busyModemPorts().isEmpty { return true }
        await cleanUpOrphans()
        try? await Task.sleep(nanoseconds: 300_000_000)
        let busy = ProcessCleanup.busyModemPorts()
        if busy.isEmpty { return true }
        var who = ""
        if let result = try? await runCapture(path: "/usr/sbin/lsof", arguments: ["-nP", "-iTCP:\(busy[0])", "-sTCP:LISTEN", "-Fc"], timeout: 5) {
            who = result.output.split(whereSeparator: \.isNewline)
                .first { $0.hasPrefix("c") }
                .map { String($0.dropFirst()) } ?? ""
        }
        let ports = busy.map { String($0) }.joined(separator: ", ")
        sessionStatus = L("Porty modemu są zajęte")
        addLog("APP", who.isEmpty
            ? L("BŁĄD: porty modemu (%@) są zajęte przez inny program. Zamknij inny modem (np. VARA albo xara uruchomiony w Terminalu).", ports)
            : L("BŁĄD: porty modemu (%@) zajmuje program „%@”. Zamknij go i spróbuj ponownie.", ports, who))
        return false
    }

    // MARK: - Urządzenia audio

    /// Sprawdza wejście i wyjście audio profilu przed startem modemu. Gdy nazwa pasuje
    /// do kilku urządzeń albo urządzenia nie ma, podaje zrozumiały powód.
    func audioDevicesReady() -> Bool {
        let checks: [(String, String, [AudioDeviceInfo])] = [
            (L("Wejście audio"), settings.captureDevice, AudioDevices.inputs().map(\.info)),
            (L("Wyjście audio"), settings.playbackDevice, AudioDevices.outputs().map(\.info)),
        ]
        for (title, setting, devices) in checks {
            switch AudioSelection.resolve(setting, in: devices) {
            case .device:
                continue
            case .ambiguous(let matches):
                let makers = matches.map { $0.manufacturer.isEmpty ? $0.uid : $0.manufacturer }.joined(separator: ", ")
                rigWarning = L("%@: nazwa „%@” pasuje do kilku urządzeń (%@). Wybierz właściwe w Ustawieniach.", title, setting, makers)
                addLog("APP", L("BŁĄD: %@", rigWarning ?? ""))
                sessionStatus = L("Wybierz urządzenie audio w Ustawieniach")
                return false
            case .missing:
                rigWarning = L("%@: urządzenie „%@” nie jest podłączone.", title, setting.isEmpty ? "—" : setting)
                addLog("APP", L("BŁĄD: %@", rigWarning ?? ""))
                sessionStatus = L("Wybierz urządzenie audio w Ustawieniach")
                return false
            }
        }
        return true
    }

    // MARK: - Zajęty kanał

    /// Gdy Pat długo czeka na wolny kanał, podpowiada w logu, że „zajętość” może być
    /// szumem odbiornika (otwarta blokada szumów w wyjściu audio radia), a nie innymi stacjami.
    func watchBusyChannel(_ process: ManagedProcess) {
        Task { [weak self] in
            try? await Task.sleep(nanoseconds: 30_000_000_000)
            guard let self, self.pat === process, self.patRunning, !self.sessionConnected else { return }
            let hint = L("Kanał od 30 s jest zajęty. Jeśli na wodospadzie (zakładka Modem) widać tylko szum, wycisz szum w wyjściu audio radia (blokada szumów / USB AF SQL) albo zmniejsz poziom audio z radia.")
            self.addLog("APP", hint)
            self.sessionStatus = L("Kanał zajęty od 30 s – szczegóły w logu")
        }
    }

    // MARK: - Mercury

    /// Uruchamia modem Mercury z ustawieniami profilu. Wodospadu nie ma (to funkcja XaraNext),
    /// a stan łącza czytamy z kanału poleceń (handleHostData).
    func startMercury(logPath: String?) -> Bool {
        guard let path = ModemKind.mercury.bundledPath else {
            addLog("APP", L("BŁĄD: brak wbudowanego modemu Mercury. Zbuduj aplikację skryptem build-app.sh."))
            return false
        }
        // Mercury przyjmuje urządzenia audio tylko jako UID CoreAudio.
        guard let capture = audioUID(for: settings.captureDevice, in: AudioDevices.inputs()),
              let playback = audioUID(for: settings.playbackDevice, in: AudioDevices.outputs()) else {
            addLog("APP", L("BŁĄD: nie znaleziono urządzeń audio dla modemu Mercury."))
            return false
        }
        // Pusty plik ustawień Maclink: ustawienia Mercury z innych programów nie mieszają się z naszymi.
        let configPath = PatConfig.directory + "/mercury.ini"
        if !FileManager.default.fileExists(atPath: configPath) {
            _ = FileManager.default.createFile(atPath: configPath, contents: Data("; Maclink\n".utf8))
        }
        let args = MercuryCommand.arguments(capture: capture, playback: playback, profile: settings.profile,
                                            cat: catEndpoint, configPath: configPath, logPath: logPath)
        addLog("APP", L("start modemu: %@ ", path) + args.joined(separator: " "))
        do {
            let process = try ManagedProcess(path: path, arguments: args)
            xara = process
            xaraRunning = true
            startSWRPolling()
            hostLines = HostLineBuffer()
            modem = ModemStatus()
            Task { [weak self] in
                for await event in process.events {
                    guard let self else { return }
                    switch event {
                    case .line(let line):
                        self.addLog("MERCURY", line)
                    case .exit(let status):
                        self.xaraRunning = false
                        self.xara = nil
                        self.listening = false
                        self.addLog("APP", L("modem zakończył pracę (kod %d)", status))
                    }
                }
            }
            return true
        } catch {
            addLog("APP", L("BŁĄD uruchomienia modemu: %@", error.localizedDescription))
            return false
        }
    }

    /// UID urządzenia CoreAudio dla zapisanego ustawienia (nazwa albo UID).
    func audioUID(for setting: String, in devices: [AudioDevice]) -> String? {
        if let exact = devices.first(where: { $0.uid == setting }) { return exact.uid }
        let named = devices.filter { $0.name == setting }
        return named.count == 1 ? named[0].uid : nil
    }

    /// Odpowiedzi modemu na kanale poleceń (VARA): stan łącza dla paska stanu i sesji.
    func handleHostData(_ data: Data) {
        for line in hostLines.feed(data) {
            modem.update(line: line)
            link.update(modemLine: line)
            if line.hasPrefix("< CONNECTED") {
                sessionConnected = true
                sessionStatus = L("Połączono – trwa wymiana poczty")
            }
        }
    }

    // MARK: - ION-HF

    /// Uruchamia ION-HF z ustawieniami zapisanymi przez Maclink. ION-HF otwiera własne,
    /// małe okno ze swoim wodospadem; Pat łączy się z nim jak z VARA.
    func startIon() -> Bool {
        guard let path = ModemKind.ion.bundledPath else {
            addLog("APP", L("BŁĄD: brak wbudowanego modemu ION-HF. Zbuduj aplikację skryptem build-app.sh."))
            return false
        }
        // ION-HF wybiera karty dźwiękowe po nazwie.
        guard let input = audioName(for: settings.captureDevice, in: AudioDevices.inputs()),
              let output = audioName(for: settings.playbackDevice, in: AudioDevices.outputs()) else {
            addLog("APP", L("BŁĄD: nie znaleziono urządzeń audio dla modemu ION-HF."))
            return false
        }
        let configPath = IonConfig.path(base: PatConfig.directory)
        let text = IonConfig.toml(call: settings.callsign, grid: settings.locator, profile: settings.profile,
                                  cat: catEndpoint, audioIn: input, audioOut: output)
        do {
            try FileManager.default.createDirectory(atPath: (configPath as NSString).deletingLastPathComponent,
                                                    withIntermediateDirectories: true)
            try text.write(toFile: configPath, atomically: true, encoding: .utf8)
        } catch {
            addLog("APP", L("BŁĄD zapisu ustawień ION-HF: %@", error.localizedDescription))
            return false
        }
        addLog("APP", L("start modemu: %@ ", path) + L("(ustawienia: %@)", configPath))
        do {
            let process = try ManagedProcess(path: path, arguments: [],
                                             environment: ["HOME": IonConfig.home(base: PatConfig.directory)])
            xara = process
            xaraRunning = true
            startSWRPolling()
            hostLines = HostLineBuffer()
            modem = ModemStatus()
            Task { [weak self] in
                for await event in process.events {
                    guard let self else { return }
                    switch event {
                    case .line(let line):
                        self.addLog("ION", line)
                    case .exit(let status):
                        self.xaraRunning = false
                        self.xara = nil
                        self.listening = false
                        self.addLog("APP", L("modem zakończył pracę (kod %d)", status))
                    }
                }
            }
            return true
        } catch {
            addLog("APP", L("BŁĄD uruchomienia modemu: %@", error.localizedDescription))
            return false
        }
    }

    /// Nazwa urządzenia dla zapisanego ustawienia (nazwa albo UID).
    func audioName(for setting: String, in devices: [AudioDevice]) -> String? {
        if let exact = devices.first(where: { $0.uid == setting }) {
            if devices.filter({ $0.name == exact.name }).count > 1 {
                addLog("APP", L("UWAGA: kilka urządzeń nazywa się „%@”; ION-HF wybiera je po nazwie i może użyć innego.", exact.name))
            }
            return exact.name
        }
        return devices.contains { $0.name == setting } ? setting : nil
    }

    // MARK: - Data2G

    /// Uruchamia Data2G (data2g-host, bez okna) z ustawieniami profilu.
    func startData2G() -> Bool {
        guard let path = ModemKind.data2g.bundledPath else {
            addLog("APP", L("BŁĄD: brak wbudowanego modemu Data2G. Zbuduj aplikację skryptem build-app.sh."))
            return false
        }
        let inputs = AudioDevices.inputsInSystemOrder().map { (name: $0.name, uid: $0.uid) }
        let outputs = AudioDevices.outputsInSystemOrder().map { (name: $0.name, uid: $0.uid) }
        guard let input = Data2GDevice.spec(for: settings.captureDevice, in: inputs),
              let output = Data2GDevice.spec(for: settings.playbackDevice, in: outputs) else {
            addLog("APP", L("BŁĄD: nie znaleziono urządzeń audio dla modemu Data2G."))
            return false
        }
        let args = Data2GCommand.arguments(call: settings.callsign, input: input, output: output,
                                           profile: settings.profile, cat: catEndpoint,
                                           configPath: PatConfig.directory + "/data2g.conf",
                                           recordDir: nil)
        addLog("APP", L("start modemu: %@ ", path) + args.joined(separator: " "))
        do {
            let process = try ManagedProcess(path: path, arguments: args)
            xara = process
            xaraRunning = true
            startSWRPolling()
            hostLines = HostLineBuffer()
            modem = ModemStatus()
            Task { [weak self] in
                for await event in process.events {
                    guard let self else { return }
                    switch event {
                    case .line(let line):
                        self.addLog("DATA2G", line)
                    case .exit(let status):
                        self.xaraRunning = false
                        self.xara = nil
                        self.listening = false
                        self.addLog("APP", L("modem zakończył pracę (kod %d)", status))
                    }
                }
            }
            return true
        } catch {
            addLog("APP", L("BŁĄD uruchomienia modemu: %@", error.localizedDescription))
            return false
        }
    }

    // MARK: - ARDOP

    /// Uruchamia ardopcf (bez okna; wodospad z jego interfejsu WWW w zakładce Modem).
    func startArdop(logPath: String?) -> Bool {
        guard let path = ModemKind.ardop.bundledPath else {
            addLog("APP", L("BŁĄD: brak wbudowanego modemu ARDOP. Zbuduj aplikację skryptem build-app.sh."))
            return false
        }
        let inputs = AudioDevices.inputsInSystemOrder().map { (name: $0.name, uid: $0.uid) }
        let outputs = AudioDevices.outputsInSystemOrder().map { (name: $0.name, uid: $0.uid) }
        guard let input = Data2GDevice.spec(for: settings.captureDevice, in: inputs),
              let output = Data2GDevice.spec(for: settings.playbackDevice, in: outputs) else {
            addLog("APP", L("BŁĄD: nie znaleziono urządzeń audio dla modemu ARDOP."))
            return false
        }
        // Dzienniki ardopcf tylko w trybie diagnostycznym, obok raportu sesji.
        let logDir = logPath.map { ($0 as NSString).deletingLastPathComponent }
        let args = ArdopCommand.arguments(input: input, output: output, profile: settings.profile, logDir: logDir)
        addLog("APP", L("start modemu: %@ ", path) + args.joined(separator: " "))
        do {
            let process = try ManagedProcess(path: path, arguments: args)
            xara = process
            xaraRunning = true
            startSWRPolling()
            modem = ModemStatus()
            Task { [weak self] in
                for await event in process.events {
                    guard let self else { return }
                    switch event {
                    case .line(let line):
                        self.addLog("ARDOP", line)
                        if line.contains("probably clipping"), !self.audioHintShown {
                            self.audioHintShown = true
                            self.addLog("APP", L("Sygnał z radia jest za głośny (przesterowanie wejścia). Zmniejsz poziom wyjścia audio USB w radiu (w FT-710: menu poziomu wyjścia danych, DATA OUT LEVEL) albo czułość wejścia „USB Audio Device” w programie Audio MIDI Setup."))
                        }
                    case .exit(let status):
                        self.xaraRunning = false
                        self.xara = nil
                        self.listening = false
                        self.addLog("APP", L("modem zakończył pracę (kod %d)", status))
                    }
                }
            }
            return true
        } catch {
            addLog("APP", L("BŁĄD uruchomienia modemu: %@", error.localizedDescription))
            return false
        }
    }

    // MARK: - SWR

    /// Odczytuje SWR z radia co sekundę, gdy nadajnik jest włączony (PTT z modemu).
    /// Zaczyna przy starcie modemu, kończy, gdy modem przestaje działać.
    func startSWRPolling() {
        swrTask?.cancel()
        swrUnsupported = false
        swr = nil
        swrTime = nil
        alcUnsupported = false
        alc = nil
        alcTime = nil
        swrTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 1_000_000_000)
                guard let self, self.xaraRunning else { return }
                // Mierniki ALC/SWR odpytujemy tylko w podglądzie pasma. W czasie sesji,
                // nasłuchu P2P i czatu modem szybko przełącza PTT przez ten sam serwer CAT;
                // równoległe odczyty ALC/SWR potrafią kolidować z komendą PTT (zwłaszcza na
                // Icom CI-V, który jest półdupleksowy) — radio odrzuca PTT (RPRT -9) albo gniazdo
                // się zatyka (os error 35), xara przerywa, a połączenie pada po jednej próbie.
                guard !self.sessionActive, !self.p2pListening, !self.chatActive else { continue }
                let transmitting = self.modem.ptt || (self.monitor.telemetry?.ptt ?? false)
                guard transmitting else { continue }
                let client = self.rig
                if !self.alcUnsupported {
                    do {
                        if let value = try await Task.detached(operation: { try client.readALC() }).value, value >= 0 {
                            self.alc = value
                            self.alcTime = Date()
                        }
                    } catch RigError.rig(let message) {
                        self.alcUnsupported = true
                        self.addLog("CAT", L("radio nie podaje ALC (%@)", message))
                    } catch {}
                }
                guard !self.swrUnsupported else { continue }
                do {
                    if let value = try await Task.detached(operation: { try client.readSWR() }).value, value >= 1 {
                        self.swr = value
                        self.swrTime = Date()
                    }
                } catch RigError.rig(let message) {
                    self.swrUnsupported = true
                    self.addLog("CAT", L("radio nie podaje SWR (%@)", message))
                } catch {
                    // Chwilowy błąd połączenia: spróbujemy przy następnym nadawaniu.
                }
            }
        }
    }
}
