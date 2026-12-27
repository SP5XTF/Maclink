import Foundation

/// Rodzaj połączenia radiowego.
enum ConnectMode: String, Codable, CaseIterable, Identifiable {
    /// Zwykła bramka RMS z dostępem do serwera Winlink (CMS).
    case winlink
    /// Sieć Hybrid bez internetu: bramki przekazują pocztę między sobą przez radio.
    case radioOnly
    /// Bezpośrednio z drugą stacją (bez bramki i bez serwera Winlink).
    case p2p

    var id: String { rawValue }

    var title: String {
        switch self {
        case .winlink: return L("Winlink (CMS)")
        case .radioOnly: return L("Radio-only (Hybrid)")
        case .p2p: return "P2P"
        }
    }
}

enum P2P {
    /// Adres połączenia Pat z dopiskiem trybu. Radio-only to parametr `radio_only=true`:
    /// Pat dopisuje wtedy do znaku „-T”, po czym bramka Hybrid wie, że ma nie używać internetu.
    static func connectURL(_ base: String, mode: ConnectMode) -> String {
        guard mode == .radioOnly else { return base }
        return base + (base.contains("?") ? "&" : "?") + "radio_only=true"
    }

    static func isRadioOnly(_ target: String) -> Bool {
        target.contains("radio_only=true")
    }

    /// Czy znak może pracować w trybie radio-only (Pat nie pozwala na SSID, np. SP5XTF-7).
    static func radioOnlyAllowed(callsign: String) -> Bool {
        !callsign.contains("-")
    }

    /// Poprawny znak drugiej stacji (litery, cyfry, opcjonalnie SSID 1–15).
    static func isValidCallsign(_ text: String) -> Bool {
        let call = text.trimmingCharacters(in: .whitespaces).uppercased()
        let parts = call.split(separator: "-", omittingEmptySubsequences: false)
        guard (1...2).contains(parts.count), let base = parts.first,
              (3...7).contains(base.count),
              base.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber) }),
              base.contains(where: { $0.isNumber }) else { return false }
        if parts.count == 2 {
            guard let ssid = Int(parts[1]), (1...15).contains(ssid) else { return false }
        }
        return true
    }

    /// Częstotliwość wpisana w kHz („145312.5”, „3 607,00”) w Hz; nil przy błędzie.
    static func parseKHz(_ text: String) -> Int? {
        let clean = text.replacingOccurrences(of: " ", with: "").replacingOccurrences(of: ",", with: ".")
        guard let khz = Double(clean), khz >= 1_800, khz <= 450_000 else { return nil }
        return Int((khz * 1000).rounded())
    }

    /// Argumenty Pat do nasłuchu P2P: tryb interaktywny trwa, dopóki go nie zamkniemy,
    /// i przyjmuje połączenia przychodzące na podanym modemie.
    static func listenArguments(transport: String, logPath: String?) -> [String] {
        var args = [String]()
        if let logPath { args += ["--log", logPath] }
        return args + ["--listen", transport, "interactive"]
    }

    /// Znak stacji z wiersza Pat „Got connect (varahf:SP5ABC)”.
    static func inboundCallsign(fromPatLine line: String) -> String? {
        guard let range = line.range(of: "Got connect (") else { return nil }
        let rest = line[range.upperBound...]
        guard let end = rest.firstIndex(of: ")") else { return nil }
        let inside = rest[..<end]
        let call = inside.split(separator: ":").last.map(String.init) ?? String(inside)
        return call.isEmpty ? nil : call
    }
}

extension AppModel {
    /// Druga stacja do połączenia P2P (bez listy bramek: znak i częstotliwość z ręki).
    func p2pStation(callsign: String, dialHz: Int) -> Station {
        let profile = settings.profile
        return Station(
            callsign: callsign.trimmingCharacters(in: .whitespaces).uppercased(),
            grid: "",
            distanceKm: nil,
            azimuth: nil,
            mode: profile.kind == .fm ? "VARA FM" : (profile.activeModem == .ardop ? "ARDOP \(profile.ardopBandwidth)" : "VARA \(profile.bandwidth)"),
            dialHz: dialHz,
            centerHz: profile.kind == .hf ? dialHz + 1500 : dialHz,
            url: ""
        )
    }

    // MARK: - Nasłuch P2P

    /// Włącza nasłuch połączeń P2P: radio na częstotliwości (jeśli podana), modem i Pat
    /// w trybie nasłuchu. Trwa, dopóki go nie wyłączymy; kolejne połączenia przychodzące
    /// są obsługiwane jedno po drugim.
    func startP2PListen(dialHz: Int?) {
        guard !sessionActive, !p2pListening, !chatActive else { return }
        guard accountReady else {
            p2pStatus = L("Najpierw skonfiguruj konto Winlink")
            showAccountSetup = true
            return
        }
        p2pListening = true
        p2pTask = Task { [weak self] in
            await self?.runP2PListen(dialHz: dialHz)
        }
    }

    func stopP2PListen() {
        guard p2pListening else { return }
        addLog("P2P", L("nasłuch P2P: wyłączanie"))
        p2pStatus = L("Wyłączanie nasłuchu…")
        p2pTask?.cancel()
        pat?.send("q\n")
        pat?.interrupt()
    }

    private func runP2PListen(dialHz: Int?) async {
        defer {
            p2pListening = false
            p2pTask = nil
        }
        if listening { await stopListening() }
        await shutDownPat()
        await shutDownXara()
        let profile = settings.profile
        addLog("P2P", L("=== nasłuch P2P przez %@, modem %@ ===", profile.name, profile.modemDescription))

        p2pDialHz = dialHz ?? 0
        if let dialHz {
            p2pStatus = L("Ustawiam radio: %@ kHz…", Station.formatKHz(dialHz))
            guard await setRig(dialHz: dialHz) != nil else {
                p2pStatus = L("Nie udało się ustawić radia (szczegóły w logu)")
                stopCATServer()
                return
            }
        } else if !(await ensureCATServer()) {
            p2pStatus = L("Brak połączenia z radiem (szczegóły w logu)")
            return
        }

        defer { stopCATServer() }
        guard await prepareModemPorts(), startXara(recordPath: nil, logPath: nil) else {
            p2pStatus = L("Modem nie wystartował (szczegóły w logu)")
            return
        }
        await pause(3)
        guard xaraRunning, !Task.isCancelled else {
            await shutDownXara()
            p2pStatus = Task.isCancelled ? L("Nasłuch wyłączony") : L("Modem zakończył pracę zaraz po starcie")
            return
        }
        guard startRelays() else {
            await shutDownXara()
            p2pStatus = L("Przekaźnik między Pat a modemem nie wystartował")
            return
        }
        try? await ensurePatConfig()
        if startPatListener(transport: profile.patTransport) {
            let where_ = dialHz.map { Station.formatKHz($0) + " kHz" } ?? L("bieżącej częstotliwości radia")
            p2pStatus = L("Nasłuch P2P na %@ (%@) – czekam na połączenie", where_, profile.modemDescription)
            addLog("P2P", p2pStatus)
            _ = await waitUntil(timeout: 7 * 24 * 3600, { !self.patRunning || Task.isCancelled })
            await shutDownPat()
        }
        stopRelays()
        await shutDownXara()
        await reloadMailbox()
        p2pStatus = L("Nasłuch wyłączony")
        addLog("P2P", p2pStatus)
    }

    /// Pat w trybie nasłuchu. Wiersze Pat trafiają do logu; połączenie przychodzące
    /// i jego koniec zmieniają stan i odświeżają skrzynkę.
    private func startPatListener(transport: String) -> Bool {
        guard let patPath = settings.resolvedPatPath() else {
            addLog("PAT", L("BŁĄD: nie znaleziono programu pat"))
            return false
        }
        guard let password = Keychain.password(for: settings.callsign) else {
            addLog("PAT", L("BŁĄD: brak hasła Winlink. Skonfiguruj konto w Ustawieniach."))
            return false
        }
        let args = P2P.listenArguments(transport: transport, logPath: nil)
        addLog("PAT", "pat " + args.joined(separator: " "))
        do {
            let process = try ManagedProcess(
                path: patPath,
                arguments: patArgs(args),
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
                        let line = PatOutput.removingPrompts(raw).trimmingCharacters(in: .whitespaces)
                        if line.isEmpty || line == ">" { break }
                        self.link.update(patLine: line)
                        self.addLog("PAT", line)
                        if let call = P2P.inboundCallsign(fromPatLine: line) {
                            self.link = LinkStats()
                            self.p2pPeer = call
                            self.p2pStatus = L("Połączenie P2P od %@ – trwa wymiana poczty", call)
                        } else if line.hasPrefix("Disconnected") || line.hasPrefix("Exchange failed") {
                            let peer = self.p2pPeer ?? "?"
                            let ok = line.hasPrefix("Disconnected")
                            self.p2pStatus = ok
                                ? L("Sesja P2P z %@ zakończona – nasłuch trwa dalej", peer)
                                : L("Sesja P2P z %@ przerwana – nasłuch trwa dalej", peer)
                            self.history.add(HistoryEntry(
                                date: Date(), station: peer, profileName: self.settings.profile.name,
                                link: self.settings.profile.kind.rawValue, dialHz: self.p2pDialHz, mode: L("P2P (przychodzące)"),
                                connected: ok, received: 0, sent: 0,
                                bytesSent: self.link.bytesSent, bytesReceived: self.link.bytesReceived,
                                duration: self.link.lastDuration ?? self.link.duration))
                            self.p2pPeer = nil
                            Task { await self.reloadMailbox() }
                        }
                    case .exit(let status):
                        self.patRunning = false
                        self.pat = nil
                        self.addLog("PAT", L("pat zakończył pracę (kod %d)", status))
                    }
                }
            }
            return true
        } catch {
            addLog("PAT", L("BŁĄD uruchomienia pat: %@", error.localizedDescription))
            return false
        }
    }
}
