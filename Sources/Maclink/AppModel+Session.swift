import Foundation
import AppKit

// Sesje połączeń (radio i internet), raport sesji.
extension AppModel {
    /// Pat po rozłączeniu radiowym powinien skończyć pracę w ciągu kilku sekund.
    /// Jeśli tego nie robi, Maclink kończy sesję sam, zamiast czekać w nieskończoność.
    var patStuckAfterDisconnect: Bool {
        guard let since = link.disconnectedAt, !link.isConnected else { return false }
        return Date().timeIntervalSince(since) > 12
    }

    // MARK: - Sesja

    /// Pauza, której nie skraca anulowanie zadania.
    func pause(_ seconds: Double) async {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
                continuation.resume()
            }
        }
    }

    func waitUntil(timeout: Double, _ condition: () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while !condition() {
            if Date() > deadline { return false }
            await pause(0.2)
        }
        return true
    }

    /// Zamyka Pat: najpierw przerwaniem, w ostateczności siłowo (potrafi zawisnąć w „Waiting for clear channel”).
    func shutDownPat() async {
        guard patRunning else { return }
        stopPat()
        if await waitUntil(timeout: 6, { !self.patRunning }) { return }
        addLog("APP", L("Pat nie zakończył pracy po przerwaniu – zamykam go siłowo"))
        pat?.forceKill()
        if await waitUntil(timeout: 3, { !self.patRunning }) { return }
        pat = nil
        patRunning = false
    }

    func shutDownXara() async {
        guard xaraRunning else { return }
        stopXara()
        _ = await waitUntil(timeout: 8, { !self.xaraRunning })
    }

    func connectFavorite() {
        guard let station = settings.favoriteStation else {
            sessionStatus = L("Wybierz stację w zakładce „Stacje RMS” i ustaw ją jako domyślną.")
            return
        }
        connect(to: station)
    }

    /// Połączenie radiowe. Bez podanego trybu: wybrany na liście bramek (Winlink albo radio-only).
    func connect(to station: Station, mode: ConnectMode? = nil) {
        guard !sessionActive else { return }
        if chatActive {
            sessionStatus = L("Najpierw wyłącz czat – zajmuje radio i modem.")
            addLog("APP", sessionStatus)
            return
        }
        let mode = mode ?? networkMode
        if mode == .radioOnly, !P2P.radioOnlyAllowed(callsign: settings.callsign) {
            sessionStatus = L("Radio-only wymaga znaku bez SSID (np. SP5XTF, nie SP5XTF-7).")
            addLog("APP", sessionStatus)
            return
        }
        sessionActive = true
        sessionTask = Task { [weak self] in
            // Nasłuch P2P zajmuje radio i modem: wyłączamy go na czas połączenia
            // i włączamy z powrotem (na jego częstotliwości) po zakończeniu.
            var resumeListen: Int??
            if let self, self.p2pListening {
                resumeListen = .some(self.p2pDialHz > 0 ? self.p2pDialHz : nil)
                self.addLog("P2P", L("nasłuch P2P wyłączony na czas połączenia"))
                self.stopP2PListen()
                _ = await self.waitUntil(timeout: 20, { !self.p2pListening })
            }
            await self?.runRadioSession(station, mode: mode)
            self?.sessionActive = false
            if let self, let resume = resumeListen {
                self.addLog("P2P", L("przywracam nasłuch P2P"))
                self.startP2PListen(dialHz: resume)
            }
        }
    }

    func connectTelnet() {
        guard !sessionActive else { return }
        sessionActive = true
        sessionTask = Task { [weak self] in
            await self?.runTelnetSession()
            self?.sessionActive = false
        }
    }

    func cancelSession() {
        guard sessionActive else { return }
        addLog("APP", L("rozłączanie na żądanie"))
        sessionStatus = link.isConnected ? L("Rozłączanie…") : L("Przerywanie…")
        sessionTask?.cancel()
        stopPat()
    }

    func mailCounts() -> (inbox: Int, sent: Int) {
        (messages(in: .inbox).count, messages(in: .sent).count)
    }

    func finishSession(name: String, before: (inbox: Int, sent: Int), station: Station?, profile: RadioProfile?, mode: ConnectMode = .winlink) async {
        await reloadMailbox()
        let after = mailCounts()
        let received = max(0, after.inbox - before.inbox)
        let sent = max(0, after.sent - before.sent)
        if sessionConnected {
            var summary = L("Sesja z %@ zakończona: odebrano %ld, wysłano %ld", name, received, sent)
            if link.bytesSent + link.bytesReceived > 0 {
                summary += " · " + link.trafficText
            }
            if let duration = link.lastDuration ?? link.duration {
                summary += " · " + LinkStats.clock(duration)
            }
            sessionStatus = summary
        } else if Task.isCancelled {
            sessionStatus = L("Połączenie z %@ przerwane", name)
        } else {
            sessionStatus = L("Nie udało się połączyć z %@ (szczegóły w logu)", name)
        }
        addLog("APP", sessionStatus)
        history.add(HistoryEntry(
            date: Date(),
            station: station?.callsign ?? "CMS",
            profileName: profile?.name ?? L("internet"),
            link: profile.map { $0.kind.rawValue } ?? "internet",
            dialHz: station?.dialHz ?? 0,
            mode: (station?.mode ?? "telnet") + (mode == .winlink ? "" : " · " + mode.title),
            connected: sessionConnected,
            received: received,
            sent: sent,
            bytesSent: link.bytesSent,
            bytesReceived: link.bytesReceived,
            duration: sessionConnected ? (link.lastDuration ?? link.duration) : nil
        ))
    }

    func runTelnetSession() async {
        sessionConnected = false
        guard accountReady else {
            sessionStatus = L("Najpierw skonfiguruj konto Winlink")
            showAccountSetup = true
            return
        }
        sessionStatus = L("Łączenie przez internet…")
        link = LinkStats()
        await reloadMailbox()
        let before = mailCounts()
        await shutDownPat()
        if startPat(target: "telnet") {
            _ = await waitUntil(timeout: 600, { !self.patRunning || Task.isCancelled })
            await shutDownPat()
        }
        await finishSession(name: L("CMS (internet)"), before: before, station: nil, profile: nil)
    }

    func runRadioSession(_ station: Station, mode: ConnectMode = .winlink) async {
        sessionConnected = false
        guard accountReady else {
            sessionStatus = L("Najpierw skonfiguruj konto Winlink")
            showAccountSetup = true
            return
        }
        sessionStatus = L("Przygotowanie połączenia z %@…", station.callsign)
        link = LinkStats()
        await reloadMailbox()
        let before = mailCounts()
        let profile = settings.profile
        let firstLogID = nextLogID + 1
        addLog("APP", L("=== sesja: %@ przez %@, VFO %@ kHz, modem %@ ===", station.callsign, profile.name, station.dialText, profile.modemDescription))
        if mode != .winlink {
            addLog("APP", L("rodzaj połączenia: %@", mode.title))
        }

        var base: String?
        if settings.diagnostics {
            let directory = NSHomeDirectory() + "/Maclink-sesje"
            try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
            base = directory + "/sesja-" + stamp.string(from: Date()) + "-" + station.callsign
        }

        await shutDownPat()
        await shutDownXara()

        var rigBefore: RigState?
        var rigAfter: RigState?
        sessionStatus = L("Ustawiam radio: %@ kHz, %@…", station.dialText, profile.rigMode)
        rigBefore = await setRig(dialHz: station.dialHz, callsign: station.callsign)

        if rigBefore == nil {
            addLog("APP", L("PRZERWANO: nie udało się ustawić radia przez CAT"))
        } else if rigBefore?.split == true {
            addLog("APP", L("PRZERWANO: SPLIT jest włączony"))
        } else {
            sessionStatus = L("Uruchamiam modem…")
            let portsReady = await prepareModemPorts()
            let recordPath = base.map { $0 + ".flac" }
            let logPath = base.map { $0 + "-modem.log" }
            if portsReady, startXara(recordPath: recordPath, logPath: logPath) {
                await pause(3)
                if !xaraRunning {
                    addLog("APP", L("PRZERWANO: modem zakończył pracę zaraz po starcie (sprawdź ścieżkę programu, sterowanie CAT i urządzenia audio)"))
                } else if !Task.isCancelled {
                    sessionStatus = L("Wywołuję %@…", station.callsign)
                    if !startRelays() {
                        addLog("APP", L("PRZERWANO: przekaźnik między Pat a modemem nie wystartował"))
                    } else {
                        // Pat czyta konfigurację przy starcie, więc zapisujemy ją tuż przed połączeniem.
                        try? await ensurePatConfig()
                        if startPat(target: P2P.connectURL(profile.connectURL(to: station), mode: mode), logPath: base.map { $0 + "-pat.log" }) {
                            _ = await waitUntil(timeout: 1800, {
                                !self.patRunning || Task.isCancelled || self.patStuckAfterDisconnect
                            })
                            if patRunning, patStuckAfterDisconnect {
                                addLog("APP", L("Modem zgłosił koniec połączenia, a Pat nie zakończył pracy – kończę sesję"))
                            }
                            await shutDownPat()
                        }
                        await pause(2)
                        stopRelays()
                    }
                }
                await shutDownXara()
            }
            rigAfter = await readRig()
        }
        // Port szeregowy radia zwalniamy zaraz po sesji.
        stopCATServer()

        await finishSession(name: station.callsign, before: before, station: station, profile: profile, mode: mode)
        if let base {
            saveReport(base: base, station: station, profile: profile, firstLogID: firstLogID, rigBefore: rigBefore, rigAfter: rigAfter)
        }
    }

    func saveReport(base: String, station: Station, profile: RadioProfile, firstLogID: Int, rigBefore: RigState?, rigAfter: RigState?) {
        let lines = log.filter { $0.id >= firstLogID }
        let xaraLines = lines.filter { $0.source == "XARA" }.map { $0.text }
        var summaryText = AttemptSummary(xaraLines: xaraLines).text
        if let modemLog = try? String(contentsOfFile: base + "-modem.log", encoding: .utf8),
           let timingText = TxTiming.analyze(debugLog: modemLog).text {
            summaryText += "\n" + timingText
        }

        var text = L("RAPORT SESJI MACLINK") + "\n"
        text += L("Stacja: %@, VFO (dial) %@ kHz, %@", station.callsign, station.dialText, station.mode) + "\n"
        text += L("Radio przed sesją: %@", describe(rigBefore)) + "\n"
        text += L("Radio po sesji: %@", describe(rigAfter)) + "\n"
        text += L("Radio: %@, modem %@, PTT lead %ld ms, tail %ld ms, drive %@ dB", profile.name, profile.modemDescription, profile.pttLeadMs, profile.pttTailMs, profile.driveDb) + "\n"
        text += L("Wynik: %@", sessionStatus) + "\n"
        text += "\n" + L("PODSUMOWANIE") + "\n" + summaryText + "\n"
        text += "\n" + L("DZIENNIK") + "\n"
        text += lines.map { format($0) }.joined(separator: "\n")
        text += "\n"
        do {
            try text.write(toFile: base + ".txt", atomically: true, encoding: .utf8)
            addLog("APP", L("raport sesji zapisany: %@", base + ".txt"))
        } catch {
            addLog("APP", L("BŁĄD zapisu raportu: %@", error.localizedDescription))
        }
    }

    func showDiagnosticsFolder() {
        let directory = NSHomeDirectory() + "/Maclink-sesje"
        try? FileManager.default.createDirectory(atPath: directory, withIntermediateDirectories: true)
        NSWorkspace.shared.open(URL(fileURLWithPath: directory))
    }

    /// Przed wyjściem z aplikacji: przerywa Pat, modem i rigctld (PTT zostaje zwolnione),
    /// czeka na nie najwyżej 2 s, a te, które nie zdążyły, zamyka siłowo.
    func prepareForQuit() async {
        let hamlib = hamlibProcess
        pat?.interrupt()
        xara?.interrupt()
        stopCATServer()
        stopRelays()
        _ = await waitUntil(timeout: 2) { !self.patRunning && !self.xaraRunning }
        pat?.forceKill()
        xara?.forceKill()
        hamlib?.forceKill()
    }

    /// Wywoływane przy zamykaniu aplikacji: zwalnia PTT i zamyka pliki.
    func shutdown() {
        pat?.interrupt()
        xara?.interrupt()
        stopCATServer()
        stopRelays()
        logFile.flush()
    }
}
