import Foundation

// Sieć Winlink Hybrid (radio-only): stacje odbioru poczty (MPS) i test echo.

/// Bramka sieci Hybrid z listy `pat mps list --all`.
struct HybridStation: Identifiable, Equatable {
    enum Forwarding: String {
        /// Przekazuje pocztę do innych bramek sama.
        case automatic
        /// Przekazywanie uruchamia operator bramki.
        case manual
        case unknown

        var title: String {
            switch self {
            case .automatic: return L("przekazuje automatycznie")
            case .manual: return L("przekazuje ręcznie")
            case .unknown: return L("sposób przekazywania nieznany")
            }
        }
    }

    let callsign: String
    let forwarding: Forwarding

    var id: String { callsign }

    static func parseList(_ output: String) -> [HybridStation] {
        MPS.rows(output).map {
            HybridStation(callsign: $0.callsign, forwarding: Forwarding(rawValue: $0.rest) ?? .unknown)
        }
    }
}

/// Stacje odbioru poczty radio-only (Message Pickup Stations). Zapisuje je system Winlink,
/// a zmienia Pat (`pat mps …`, przez internet). Pat nie umie usunąć jednej stacji, tylko wszystkie.
enum MPS {
    /// Winlink przyjmuje najwyżej 3 stacje, a zaleca 2.
    static let limit = 3

    /// Wiersze tabeli Pat po nagłówku „mps callsign …”.
    static func rows(_ output: String) -> [(callsign: String, rest: String)] {
        let lines = output.split(whereSeparator: \.isNewline)
        guard let header = lines.firstIndex(where: { $0.hasPrefix("mps callsign") }) else { return [] }
        return lines[(header + 1)...].compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            guard let call = parts.first, P2P.isValidCallsign(String(call)) else { return nil }
            let rest = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : ""
            return (call.uppercased(), rest)
        }
    }

    /// Moje stacje z wyniku `pat mps list`.
    static func parseMine(_ output: String) -> [String] {
        normalized(rows(output).map(\.callsign))
    }

    /// Wielkie litery, bez powtórzeń i pustych, w kolejności podania.
    static func normalized(_ calls: [String]) -> [String] {
        var result = [String]()
        for call in calls {
            let clean = call.trimmingCharacters(in: .whitespaces).uppercased()
            if !clean.isEmpty, !result.contains(clean) { result.append(clean) }
        }
        return result
    }

    /// Polecenia Pat zmieniające listę `current` w `wanted`. Samo dodanie stacji nie kasuje
    /// dotychczasowych; po usunięciu którejś trzeba wyczyścić listę i zapisać ją od nowa.
    static func commands(from current: [String], to wanted: [String]) -> [[String]] {
        let old = normalized(current)
        let new = normalized(wanted)
        let removesAny = old.contains { !new.contains($0) }
        let kept = removesAny ? [] : old
        return (removesAny ? [["mps", "clear"]] : [])
            + new.filter { !kept.contains($0) }.map { ["mps", "add", $0] }
    }
}

/// Test echo w sieci Hybrid: wiadomość o temacie „/ping/” wysłana w sesji radio-only na znak
/// bramki Hybrid. Bramka odpowiada „Echo from <znak> for <MID>.”, a odpowiedź wraca przez
/// radio do stacji odbioru (MPS) nadawcy.
enum EchoTest {
    static let subject = "/ping/"
    /// Pat nie wysyła wiadomości bez treści, a dla bramki liczy się sam temat.
    static let body = "Winlink radio-only echo test"

    static func isRequest(_ message: MailMessage) -> Bool {
        message.subject.trimmingCharacters(in: .whitespaces).lowercased() == subject
    }

    static func isReply(_ message: MailMessage, to request: MailMessage) -> Bool {
        let text = message.subject.uppercased()
        return text.hasPrefix("ECHO FROM") && text.contains(request.id.uppercased())
    }

    struct Entry: Identifiable, Equatable {
        enum State: Equatable {
            case waiting
            case sent
            case returned(Date?)
        }

        let id: String
        let station: String
        let date: Date?
        let state: State
    }

    /// Testy od najnowszego, z odpowiedzią dopasowaną po identyfikatorze wiadomości.
    static func entries(outbox: [MailMessage], sent: [MailMessage], received: [MailMessage]) -> [Entry] {
        let all = outbox.filter(isRequest).map { ($0, false) } + sent.filter(isRequest).map { ($0, true) }
        return all
            .sorted { ($0.0.date ?? .distantPast) > ($1.0.date ?? .distantPast) }
            .map { message, wasSent in
                let state: Entry.State
                if let reply = received.first(where: { isReply($0, to: message) }) {
                    state = .returned(reply.date)
                } else {
                    state = wasSent ? .sent : .waiting
                }
                return Entry(id: message.id, station: message.to.first ?? "?", date: message.date, state: state)
            }
    }
}

extension MailboxStore {
    /// Katalog, w którym testy echo czekają, gdy trwa sesja inna niż radio-only.
    var heldEchoDirectory: String { userPath + "/maclink-echo" }

    /// Zabiera testy echo z „Do wysłania”; zwraca ich liczbę.
    func holdEchoTests() throws -> Int {
        let tests = load(.outbox).filter(EchoTest.isRequest)
        guard !tests.isEmpty else { return 0 }
        try FileManager.default.createDirectory(atPath: heldEchoDirectory, withIntermediateDirectories: true)
        for test in tests {
            let name = (test.path as NSString).lastPathComponent
            try FileManager.default.moveItem(atPath: test.path, toPath: heldEchoDirectory + "/" + name)
        }
        return tests.count
    }

    /// Oddaje odłożone testy echo do „Do wysłania”.
    func releaseEchoTests() {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: heldEchoDirectory)) ?? []
        for name in names where name.lowercased().hasSuffix(".b2f") {
            try? FileManager.default.moveItem(atPath: heldEchoDirectory + "/" + name,
                                              toPath: directory(.outbox) + "/" + name)
        }
    }
}

extension AppModel {
    // MARK: - Test echo

    var echoTests: [EchoTest.Entry] {
        EchoTest.entries(outbox: messages(in: .outbox), sent: messages(in: .sent),
                         received: messages(in: .inbox) + messages(in: .archive))
    }

    /// Zapisuje test echo w „Do wysłania” i przełącza listę bramek na radio-only.
    /// Zwraca nil przy powodzeniu albo opis błędu.
    func prepareEchoTest(station: String) async -> String? {
        let call = station.trimmingCharacters(in: .whitespaces).uppercased()
        guard P2P.isValidCallsign(call) else { return L("Podaj znak bramki Hybrid.") }
        guard P2P.radioOnlyAllowed(callsign: settings.callsign) else {
            return L("Radio-only wymaga znaku bez SSID (np. SP5XTF, nie SP5XTF-7).")
        }
        if echoTests.contains(where: { $0.state == .waiting && $0.station.uppercased() == call }) {
            return L("Test echo do %@ już czeka w „Do wysłania”.", call)
        }
        if let failure = await post(to: call, cc: "", subject: EchoTest.subject, body: EchoTest.body,
                                    attachmentPaths: [], rememberRecipients: false) {
            return failure
        }
        networkMode = .radioOnly
        addLog("APP", L("test echo do %@ czeka w „Do wysłania” na sesję radio-only", call))
        return nil
    }

    /// Przed sesją inną niż radio-only: Pat wysłałby test echo zwykłą drogą i test by przepadł.
    func holdEchoTests() {
        guard let store else { return }
        do {
            let count = try store.holdEchoTests()
            if count > 0 {
                addLog("APP", L("testy echo (%ld) czekają na sesję radio-only i nie wyjdą w tej sesji", count))
            }
        } catch {
            addLog("APP", L("UWAGA: nie udało się wstrzymać testu echo: %@", error.localizedDescription))
        }
    }

    func releaseEchoTests() {
        store?.releaseEchoTests()
    }

    // MARK: - Stacje odbioru (MPS)

    private struct PatFailure: LocalizedError {
        let errorDescription: String?
    }

    /// Uruchamia `pat mps …` (wymaga internetu) i zwraca wynik; błąd Pat jako wyjątek.
    private func runMPS(_ arguments: [String]) async throws -> String {
        guard let patPath = settings.resolvedPatPath() else {
            throw PatFailure(errorDescription: L("Nie znaleziono programu pat."))
        }
        guard let password = Keychain.password(for: settings.callsign) else {
            throw PatFailure(errorDescription: L("Brak zapisanego hasła."))
        }
        try await ensurePatConfig()
        addLog("PAT", "pat " + arguments.joined(separator: " "))
        let result = try await runCapture(path: patPath, arguments: patArgs(arguments),
                                          environment: PatConfig.environment(password: password), timeout: 60)
        guard result.status == 0 else {
            let output = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            addLog("PAT", output)
            throw PatFailure(errorDescription: output.isEmpty ? L("Pat zakończył pracę z kodem %d.", result.status) : output)
        }
        return result.output
    }

    /// Pobiera listę bramek Hybrid i moje MPS. Zwraca nil przy powodzeniu albo opis błędu.
    func refreshHybrid() async -> String? {
        guard !hybridBusy else { return nil }
        hybridBusy = true
        defer { hybridBusy = false }
        do {
            settings.mps = MPS.parseMine(try await runMPS(["mps", "list"]))
            hybridStations = HybridStation.parseList(try await runMPS(["mps", "list", "--all"]))
                .sorted { $0.callsign < $1.callsign }
            return nil
        } catch {
            return error.localizedDescription
        }
    }

    /// Zapisuje MPS w systemie Winlink. Zwraca nil przy powodzeniu albo opis błędu.
    func saveMPS(_ wanted: [String]) async -> String? {
        let new = MPS.normalized(wanted)
        guard new.count <= MPS.limit else { return L("Winlink przyjmuje najwyżej 3 stacje odbioru.") }
        guard !hybridBusy else { return L("Trwa inna operacja na MPS.") }
        hybridBusy = true
        defer { hybridBusy = false }

        var before = [String]()
        do {
            // Stan z serwera, a nie zapamiętany: listę mógł zmienić inny program.
            before = MPS.parseMine(try await runMPS(["mps", "list"]))
            for command in MPS.commands(from: before, to: new) {
                _ = try await runMPS(command)
            }
            settings.mps = MPS.parseMine(try await runMPS(["mps", "list"]))
            if Set(settings.mps) != Set(before) { settings.mpsChanged = Date() }
            guard Set(settings.mps) == Set(new) else {
                return L("Winlink podaje inne stacje, niż zapisano: %@", settings.mps.joined(separator: ", "))
            }
            addLog("APP", L("MPS zapisane: %@", new.isEmpty ? "—" : new.joined(separator: ", ")))
            return nil
        } catch {
            return await restoreMPS(before, after: error)
        }
    }

    /// Po nieudanym zapisie: jeśli lista została już wyczyszczona, przywraca poprzednie stacje.
    private func restoreMPS(_ before: [String], after error: Error) async -> String {
        let reason = error.localizedDescription
        do {
            let current = MPS.parseMine(try await runMPS(["mps", "list"]))
            for command in MPS.commands(from: current, to: before) {
                _ = try await runMPS(command)
            }
            settings.mps = before
            return L("Nie zapisano MPS, zostały poprzednie stacje. %@", reason)
        } catch {
            return L("Nie zapisano MPS i nie wiadomo, które stacje są teraz ustawione. Gdy internet wróci, odczytaj MPS i zapisz je ponownie. %@", reason)
        }
    }
}
