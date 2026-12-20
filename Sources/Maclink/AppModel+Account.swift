import Foundation

// Konto Winlink: konfiguracja Pat, hasło, zakładanie konta.
extension AppModel {
    // MARK: - Konto Winlink

    /// Argumenty Pat z plikiem konfiguracji należącym do Maclink.
    func patArgs(_ args: [String]) -> [String] {
        ["--config", PatConfig.path] + args
    }

    func refreshAccountState() {
        accountReady = !settings.callsign.isEmpty && Keychain.password(for: settings.callsign) != nil
    }

    /// Tworzy (przez Pat) i uzupełnia plik konfiguracji Pat dla bieżącego konta.
    func ensurePatConfig() async throws {
        try await writePatConfig(callsign: settings.callsign, locator: settings.locator)
    }

    func writePatConfig(callsign: String, locator: String) async throws {
        guard let patPath = settings.resolvedPatPath() else {
            throw NSError(domain: "Maclink", code: 1, userInfo: [NSLocalizedDescriptionKey: L("Nie znaleziono programu pat.")])
        }
        if !FileManager.default.fileExists(atPath: PatConfig.path) {
            // Pat zapisuje pełną konfigurację domyślną przy pierwszym uruchomieniu z nowym plikiem.
            try? FileManager.default.createDirectory(atPath: PatConfig.directory, withIntermediateDirectories: true)
            _ = try? await runCapture(path: patPath, arguments: patArgs(["env"]), timeout: 15)
        }
        let current = PatConfig.read(PatConfig.path) ?? [:]
        let updated = PatConfig.apply(to: current, callsign: callsign, locator: locator, bandwidth: settings.bandwidth,
                                      voacap: Settings.bundledVoacap,
                                      serviceCodes: [settings.profile.activeModem.serviceCode],
                                      ardop: settings.profile.activeModem == .ardop
                                          ? (settings.profile.ardopBandwidth, settings.profile.pttMethod == .cat,
                                             "\(catEndpoint.host):\(catEndpoint.port)")
                                          : nil)
        try PatConfig.write(updated, to: PatConfig.path)
    }

    enum PasswordCheck {
        case valid(recoveryEmail: String)
        case invalid(String)
    }

    /// Sprawdza znak i hasło w systemie Winlink (przez Pat; wymaga internetu).
    func checkPassword(callsign: String, locator: String, password: String) async -> PasswordCheck {
        guard let patPath = settings.resolvedPatPath() else { return .invalid(L("Nie znaleziono programu pat.")) }
        do {
            try await writePatConfig(callsign: callsign, locator: locator)
            let result = try await runCapture(
                path: patPath,
                arguments: patArgs(["account", "password.recovery.email"]),
                environment: PatConfig.environment(password: password),
                timeout: 40
            )
            let output = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            if result.status == 0 {
                let email = output.split(whereSeparator: \.isNewline).last.map(String.init) ?? ""
                return .valid(recoveryEmail: email)
            }
            addLog("PAT", L("sprawdzenie hasła: ") + output)
            return .invalid(output.isEmpty ? L("Pat zakończył pracę z kodem %d.", result.status) : output)
        } catch {
            return .invalid(error.localizedDescription)
        }
    }

    /// Zapisuje konto: hasło do pęku kluczy, znak i lokator do ustawień.
    func saveAccount(callsign: String, locator: String, password: String) async {
        let call = callsign.uppercased()
        if !settings.callsign.isEmpty, settings.callsign.uppercased() != call {
            Keychain.deletePassword(for: settings.callsign)
        }
        Keychain.setPassword(password, for: call)
        settings.callsign = call
        settings.locator = locator
        refreshAccountState()
        patEnvironment = nil
        try? await ensurePatConfig()
        addLog("APP", L("konto Winlink zapisane: %@", call))
        await reloadMailbox()
    }

    /// Zmiana hasła po jego zmianie na winlink.org: tylko nowa wartość w pęku kluczy.
    func savePassword(_ password: String) {
        Keychain.setPassword(password, for: settings.callsign)
        refreshAccountState()
        addLog("APP", L("hasło Winlink zaktualizowane w pęku kluczy"))
    }

    func loadRecoveryEmail() async {
        guard let password = Keychain.password(for: settings.callsign) else { return }
        if case .valid(let email) = await checkPassword(callsign: settings.callsign, locator: settings.locator, password: password) {
            recoveryEmail = email
        }
    }

    /// Ustawia adres do odzyskiwania hasła. Zwraca nil przy powodzeniu albo opis błędu.
    func setRecoveryEmail(_ email: String) async -> String? {
        guard let patPath = settings.resolvedPatPath() else { return L("Nie znaleziono programu pat.") }
        guard let password = Keychain.password(for: settings.callsign) else { return L("Brak zapisanego hasła.") }
        do {
            try await ensurePatConfig()
            let result = try await runCapture(
                path: patPath,
                arguments: patArgs(["account", "password.recovery.email", email]),
                environment: PatConfig.environment(password: password),
                timeout: 40
            )
            let output = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            if result.status == 0 {
                recoveryEmail = output.split(whereSeparator: \.isNewline).last.map(String.init) ?? email
                return nil
            }
            return output.isEmpty ? L("Pat zakończył pracę z kodem %d.", result.status) : output
        } catch {
            return error.localizedDescription
        }
    }

    // MARK: Zakładanie konta (przez tymczasowy serwer HTTP Pat)

    static func freeLocalPort() -> Int? {
        let fd = socket(AF_INET, SOCK_STREAM, 0)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var addr = sockaddr_in()
        addr.sin_family = sa_family_t(AF_INET)
        addr.sin_addr.s_addr = inet_addr("127.0.0.1")
        addr.sin_port = 0
        let bound = withUnsafePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                bind(fd, $0, socklen_t(MemoryLayout<sockaddr_in>.size))
            }
        }
        guard bound == 0 else { return nil }
        var len = socklen_t(MemoryLayout<sockaddr_in>.size)
        let named = withUnsafeMutablePointer(to: &addr) {
            $0.withMemoryRebound(to: sockaddr.self, capacity: 1) {
                getsockname(fd, $0, &len)
            }
        }
        guard named == 0 else { return nil }
        return Int(UInt16(bigEndian: addr.sin_port))
    }

    func withPatHTTP<T>(callsign: String, locator: String, _ body: (URL) async throws -> T) async throws -> T {
        guard let patPath = settings.resolvedPatPath() else {
            throw NSError(domain: "Maclink", code: 1, userInfo: [NSLocalizedDescriptionKey: L("Nie znaleziono programu pat.")])
        }
        guard let port = AppModel.freeLocalPort() else {
            throw NSError(domain: "Maclink", code: 2, userInfo: [NSLocalizedDescriptionKey: L("Brak wolnego portu dla Pat.")])
        }
        try await writePatConfig(callsign: callsign, locator: locator)
        let process = try ManagedProcess(path: patPath, arguments: patArgs(["http", "-a", "127.0.0.1:\(port)"]))
        defer {
            process.interrupt()
            DispatchQueue.global().asyncAfter(deadline: .now() + 3) { process.terminate() }
        }
        let base = URL(string: "http://127.0.0.1:\(port)")!
        // Czekamy, aż serwer Pat zacznie odpowiadać.
        var ready = false
        for _ in 0..<50 {
            if let result = try? await URLSession.shared.data(from: base.appendingPathComponent("api/status")),
               (result.1 as? HTTPURLResponse)?.statusCode == 200 {
                ready = true
                break
            }
            try? await Task.sleep(nanoseconds: 200_000_000)
        }
        guard ready else {
            throw NSError(domain: "Maclink", code: 3, userInfo: [NSLocalizedDescriptionKey: L("Pat nie uruchomił serwera HTTP.")])
        }
        return try await body(base)
    }

    /// Czy konto o tym znaku istnieje w systemie Winlink.
    func accountExists(callsign: String, locator: String) async -> Bool? {
        do {
            return try await withPatHTTP(callsign: callsign, locator: locator) { (base: URL) async throws -> Bool? in
                var components = URLComponents(url: base.appendingPathComponent("api/winlink-account/registration"), resolvingAgainstBaseURL: false)!
                components.queryItems = [URLQueryItem(name: "callsign", value: callsign.uppercased())]
                let (data, response) = try await URLSession.shared.data(from: components.url!)
                guard (response as? HTTPURLResponse)?.statusCode == 200,
                      let object = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                    return nil
                }
                return object["exists"] as? Bool
            }
        } catch {
            addLog("PAT", L("sprawdzenie konta: %@", error.localizedDescription))
            return nil
        }
    }

    /// Zakłada konto Winlink. Zwraca nil przy powodzeniu albo opis błędu.
    func createAccount(callsign: String, locator: String, password: String, recoveryEmail: String) async -> String? {
        do {
            return try await withPatHTTP(callsign: callsign, locator: locator) { (base: URL) async throws -> String? in
                var request = URLRequest(url: base.appendingPathComponent("api/winlink-account/registration"))
                request.httpMethod = "POST"
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                request.httpBody = try JSONSerialization.data(withJSONObject: [
                    "callsign": callsign.uppercased(),
                    "password": password,
                    "recovery_email": recoveryEmail,
                ])
                let (data, response) = try await URLSession.shared.data(for: request)
                if (response as? HTTPURLResponse)?.statusCode == 200 {
                    return nil
                }
                let text = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
                return text.isEmpty ? L("Nie udało się założyć konta.") : text
            }
        } catch {
            return error.localizedDescription
        }
    }
}
