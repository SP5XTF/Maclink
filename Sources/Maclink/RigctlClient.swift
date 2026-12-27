import Foundation
import Darwin

/// Stan radia odczytany przez rigctld (CAT Share).
struct RigState: Equatable {
    var frequencyHz: Int
    var mode: String
    var passband: Int
    var split: Bool?
}

enum RigError: Error, LocalizedError {
    case resolve(String)
    case connect(String)
    case io(String)
    case rig(String)

    var errorDescription: String? {
        switch self {
        case .resolve(let m): return L("nie można ustalić adresu: %@", m)
        case .connect(let m): return L("brak połączenia z radiem przez CAT (%@). Sprawdź, czy radio jest włączone, port lub serwer CAT jest poprawny i czy nie zajmuje go inny program.", m)
        case .io(let m): return L("błąd transmisji: %@", m)
        case .rig(let m): return L("radio odrzuciło polecenie: %@", m)
        }
    }
}

/// Minimalny klient protokołu Hamlib rigctld.
/// Cała operacja (np. ustawienie trybu, częstotliwości i odczyt kontrolny) idzie
/// jednym połączeniem TCP, tak jak robią to WSJT-X czy Pat. Przy błędzie
/// transmisji operacja jest ponawiana.
struct RigctlClient {
    var host: String
    var port: Int
    var attempts = 3

    // MARK: Połączenie

    private func openSocket() throws -> Int32 {
        var hints = addrinfo()
        hints.ai_family = AF_INET
        hints.ai_socktype = SOCK_STREAM
        var result: UnsafeMutablePointer<addrinfo>?
        let rc = getaddrinfo(host, String(port), &hints, &result)
        guard rc == 0, let info = result else {
            throw RigError.resolve(String(cString: gai_strerror(rc)))
        }
        defer { freeaddrinfo(result) }

        let fd = socket(info.pointee.ai_family, info.pointee.ai_socktype, info.pointee.ai_protocol)
        guard fd >= 0 else {
            throw RigError.connect(String(cString: strerror(errno)))
        }
        var tv = timeval(tv_sec: 2, tv_usec: 0)
        let tvSize = socklen_t(MemoryLayout<timeval>.size)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &tv, tvSize)
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &tv, tvSize)

        guard Darwin.connect(fd, info.pointee.ai_addr, info.pointee.ai_addrlen) == 0 else {
            let message = String(cString: strerror(errno))
            _ = Darwin.close(fd)
            throw RigError.connect(message)
        }
        return fd
    }

    /// Wysyła jedno polecenie otwartym połączeniem i zwraca linie odpowiedzi.
    private func exchange(_ fd: Int32, _ cmd: String, expectedLines: Int) throws -> [String] {
        let out = Array((cmd + "\n").utf8)
        let sent = out.withUnsafeBytes { Darwin.send(fd, $0.baseAddress, $0.count, 0) }
        guard sent == out.count else {
            throw RigError.io(String(cString: strerror(errno)))
        }

        var received = [UInt8]()
        var buffer = [UInt8](repeating: 0, count: 1024)
        while true {
            let n = buffer.withUnsafeMutableBytes { Darwin.recv(fd, $0.baseAddress, $0.count, 0) }
            if n <= 0 { break }
            received.append(contentsOf: buffer[0..<n])
            if received.last == UInt8(ascii: "\n") {
                let lines = RigctlClient.splitLines(received)
                if lines.count >= expectedLines || lines.contains(where: { $0.hasPrefix("RPRT") }) {
                    break
                }
            }
        }

        let lines = RigctlClient.splitLines(received)
        if lines.isEmpty {
            throw RigError.io(L("brak odpowiedzi na polecenie „%@”", cmd))
        }
        if let report = lines.first(where: { $0.hasPrefix("RPRT") }), report != "RPRT 0" {
            throw RigError.rig("\(cmd) → \(report)")
        }
        return lines
    }

    /// Otwiera połączenie, wykonuje operację i zamyka. Błędy transmisji ponawia;
    /// odmowy radia (RPRT z kodem błędu) nie, bo powtórka nic by nie zmieniła.
    private func withConnection<T>(_ body: (Int32) throws -> T) throws -> T {
        var lastError: Error = RigError.io(L("nie wykonano żadnej próby"))
        for attempt in 0..<max(1, attempts) {
            if attempt > 0 { usleep(300_000) }
            do {
                let fd = try openSocket()
                defer { _ = Darwin.close(fd) }
                return try body(fd)
            } catch let error as RigError {
                if case .rig = error { throw error }
                lastError = error
            }
        }
        throw lastError
    }

    static func splitLines(_ bytes: [UInt8]) -> [String] {
        String(decoding: bytes, as: UTF8.self)
            .split(whereSeparator: \.isNewline)
            .map { String($0).trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty }
    }

    // MARK: Operacje

    private func readState(on fd: Int32) throws -> RigState {
        let freqLines = try exchange(fd, "f", expectedLines: 1)
        guard let first = freqLines.first, let hz = Double(first) else {
            throw RigError.io(L("nieoczekiwana odpowiedź na %@: %@", "f", "\(freqLines)"))
        }
        let modeLines = try exchange(fd, "m", expectedLines: 2)
        guard let mode = modeLines.first else {
            throw RigError.io(L("nieoczekiwana odpowiedź na %@: %@", "m", "\(modeLines)"))
        }
        let passband = modeLines.count > 1 ? (Int(modeLines[1]) ?? 0) : 0

        // Odczyt splitu jest dodatkiem: jego brak nie unieważnia reszty.
        var split: Bool?
        if let splitLines = try? exchange(fd, "s", expectedLines: 2), let value = splitLines.first {
            if value == "1" { split = true }
            if value == "0" { split = false }
        }
        return RigState(frequencyHz: Int(hz.rounded()), mode: mode, passband: passband, split: split)
    }

    /// Odczyt częstotliwości, trybu i splitu.
    func readState() throws -> RigState {
        try withConnection { fd -> RigState in
            try readState(on: fd)
        }
    }

    /// Współczynnik fali stojącej (SWR) z radia, polecenie `l SWR`. Ma sens w czasie nadawania;
    /// radio albo serwer bez tej funkcji odpowiada błędem (RigError.rig).
    /// ALC nadajnika (Hamlib: 0…1). Nil, gdy radio nie podało liczby.
    func readALC() throws -> Double? {
        try withConnection { fd -> Double? in
            let lines = try exchange(fd, "l ALC", expectedLines: 1)
            return lines.first.flatMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        }
    }

    func readSWR() throws -> Double? {
        try withConnection { fd -> Double? in
            let lines = try exchange(fd, "l SWR", expectedLines: 1)
            return lines.first.flatMap { Double($0.trimmingCharacters(in: .whitespaces)) }
        }
    }

    /// Ustawia tryb i częstotliwość, a potem odczytuje stan radia do kontroli.
    ///
    /// Najpierw częstotliwość, potem tryb: przy zmianie pasma (np. z 80 m na 2 m) radia Icom
    /// i inne potrafią przywrócić tryb zapamiętany dla nowego pasma, co skasowałoby
    /// wcześniej ustawiony tryb. Po ustawieniu tryb jest sprawdzany i w razie potrzeby
    /// ustawiany drugi raz.
    ///
    /// `widths` to szerokości filtra do wypróbowania po kolei (``FilterWidth``), aż radio którąś
    /// przyjmie. Przy „nie zmieniaj filtra” radio, które jest już w dobrym trybie, nie dostaje
    /// polecenia `M` wcale.
    func tune(mode: String, hz: Int, widths: [Int] = [0, 3000]) throws -> RigState {
        try withConnection { fd -> RigState in
            _ = try exchange(fd, "F \(hz)", expectedLines: 1)
            if widths.first == FilterWidth.unchanged {
                let current = try readState(on: fd)
                if Hamlib.sameMode(current.mode, mode) { return current }
            }
            var width = try setMode(mode, widths: widths, on: fd)
            var state = try readState(on: fd)
            if !Hamlib.sameMode(state.mode, mode) {
                width = try setMode(mode, widths: widths, on: fd)
                state = try readState(on: fd)
            }
            // Po wybraniu zwykłego filtra rigctld potrafi jeszcze podać z pamięci poprzednią
            // szerokość: lepiej nie pokazać żadnej niż złą.
            if width == FilterWidth.normal { state.passband = 0 }
            return state
        }
    }

    /// Ustawia resztę kanału FM (przesunięcie, subton) osobnym połączeniem, po strojeniu.
    /// Każde polecenie z osobna: radio albo serwer CAT, który czegoś nie obsługuje (np. brak
    /// blokady TSQL), odrzuca tylko to jedno. Zwraca polecenia odrzucone z odpowiedzią.
    /// Przy błędzie transmisji (brak odpowiedzi) przerywa, bo spóźniona odpowiedź pomieszałaby
    /// kolejne polecenia; reszta trafia na listę z opisem błędu.
    /// - Parameter fallbacks: polecenia wysyłane zamiast odrzuconego (np. `O 0` za `R None`).
    func setChannel(_ commands: [String], fallbacks: [String: [String]] = [:]) throws -> [String] {
        try withConnection { fd -> [String] in
            var rejected = [String]()
            for (index, command) in commands.enumerated() {
                do {
                    _ = try exchange(fd, command, expectedLines: 1)
                } catch RigError.rig(let message) {
                    rejected.append(message)
                    // Kolejne zastępstwa do pierwszego przyjętego.
                    for fallback in fallbacks[command] ?? [] {
                        do {
                            _ = try exchange(fd, fallback, expectedLines: 1)
                            rejected.append(L("zamiast tego wysłano %@ (RPRT 0)", fallback))
                            break
                        } catch RigError.rig(let message) {
                            rejected.append(message)
                        }
                    }
                } catch {
                    rejected.append(contentsOf: commands[index...].map { "\($0) → \(error.localizedDescription)" })
                    break
                }
            }
            return rejected
        }
    }

    /// Niektóre radia i serwery odrzucają część szerokości: próbujemy kolejnych.
    /// Zwraca szerokość przyjętą.
    private func setMode(_ mode: String, widths: [Int], on fd: Int32) throws -> Int {
        for (index, width) in widths.enumerated() {
            do {
                _ = try exchange(fd, "M \(mode) \(width)", expectedLines: 1)
                return width
            } catch RigError.rig(let message) {
                if index == widths.count - 1 { throw RigError.rig(message) }
            }
        }
        return FilterWidth.normal
    }
}
