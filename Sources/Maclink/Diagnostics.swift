import Foundation

/// Podsumowanie jednej próby do raportu.
struct AttemptSummary {
    var calls = 0
    var rxFrames = 0
    var headerFrames = 0
    var connected = false
    var snValues: [Double] = []
    /// Jakość naszego wywołania według stacji (1 = najsłabsza, 4 = najlepsza).
    var replyQuality: Int?
    var nacks = 0

    /// Kod odpowiedzi na wywołanie → jakość 1...4 (500: c22–c25, 2300: c15–c18, 2750: c41–c44).
    static func replyQuality(code: Int) -> Int? {
        for base in [15, 22, 41] where code >= base && code < base + 4 {
            return code - base + 1
        }
        return nil
    }

    init(xaraLines: [String]) {
        var status = ModemStatus()
        for rawLine in xaraLines {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            let before = status
            status.update(line: line)
            if status.txFrames > before.txFrames {
                if line.hasSuffix("Calling") { calls += 1 }
                if line.contains(" L1") || line.contains(" L2") { headerFrames += 1 }
            }
            if status.rxFrames > before.rxFrames {
                rxFrames += 1
                if let sn = status.lastSN { snValues.append(sn) }
                let tokens = line.split(separator: " ").map(String.init)
                if tokens.count > 2, tokens[2].hasPrefix("c"), let code = Int(tokens[2].dropFirst()) {
                    if code == 2 { nacks += 1 }
                    if let quality = AttemptSummary.replyQuality(code: code) { replyQuality = quality }
                }
            }
            if status.connected { connected = true }
        }
    }

    var text: String {
        var lines = [String]()
        lines.append(L("Wywołania nadane: %ld", calls))
        lines.append(L("Ramki odebrane od stacji: %ld", rxFrames))
        if let lo = snValues.min(), let hi = snValues.max() {
            lines.append(L("S/N odbioru: od %.1f do %.1f dB", lo, hi))
        }
        if let quality = replyQuality {
            lines.append(L("Jakość Twojego sygnału według stacji: %ld z 4", quality))
        }
        lines.append(L("Ramki danych nadane (nagłówek): %ld", headerFrames))
        lines.append(L("Odmowy stacji (NACK): %ld", nacks))
        lines.append(L("Stan CONNECTED: %@", connected ? L("TAK") : L("nie")))
        if !connected {
            if calls == 0 {
                lines.append(L("Wniosek: próba nie doszła do wywołania stacji (przyczyna w logu)."))
            } else if rxFrames == 0 {
                lines.append(L("Wniosek: stacja nie odpowiedziała na wywołanie."))
            } else if headerFrames > 1 {
                lines.append(L("Wniosek: stacja słyszy ramki sterujące, ale nie dekoduje ramki danych z nagłówkiem."))
            }
        }
        return lines.joined(separator: "\n")
    }
}

/// Porównanie zegara modemu (liczonego w próbkach dźwięku) z czasem rzeczywistym
/// podczas nadawania, na podstawie dziennika modemu (--log).
/// Wynik 1.00 oznacza, że dźwięk płynie bez przerw. Wartość wyraźnie większa
/// oznacza, że w trakcie nadawania karta dźwiękowa gubi próbki.
struct TxTiming {
    var frames = 0
    var medianRatio: Double?

    /// Przyjmuje znacznik "2026-11-15T18:29:12.857Z" oraz samą godzinę "18:29:12.857".
    static func wallSeconds(_ stamp: String) -> Double? {
        var text = stamp
        if let separator = text.firstIndex(of: "T") {
            text = String(text[text.index(after: separator)...])
        }
        if text.hasSuffix("Z") {
            text.removeLast()
        }
        let parts = text.split(separator: ":")
        guard parts.count == 3,
              let h = Double(parts[0]), let m = Double(parts[1]), let s = Double(parts[2]) else {
            return nil
        }
        return h * 3600 + m * 60 + s
    }

    static func analyze(debugLog text: String) -> TxTiming {
        var onWall: Double?
        var onModem: Double?
        var ratios = [Double]()
        for raw in text.split(whereSeparator: \.isNewline) {
            // Format: "18:29:12.857      3.140 < PTT ON"
            let tokens = raw.split(separator: " ").map(String.init)
            guard tokens.count >= 5,
                  let wall = wallSeconds(tokens[0]),
                  let modem = Double(tokens[1]),
                  tokens[2] == "<", tokens[3] == "PTT" else {
                continue
            }
            if tokens[4] == "ON" {
                onWall = wall
                onModem = modem
            } else if tokens[4] == "OFF", let w0 = onWall, let m0 = onModem {
                var wallDelta = wall - w0
                if wallDelta < 0 { wallDelta += 86400 }
                let modemDelta = modem - m0
                if modemDelta > 0.5 {
                    ratios.append(wallDelta / modemDelta)
                }
                onWall = nil
                onModem = nil
            }
        }
        var result = TxTiming()
        result.frames = ratios.count
        if !ratios.isEmpty {
            let sorted = ratios.sorted()
            result.medianRatio = sorted[sorted.count / 2]
        }
        return result
    }

    var isHealthy: Bool? {
        guard let ratio = medianRatio else { return nil }
        return ratio <= 1.06
    }

    var text: String? {
        guard let ratio = medianRatio else { return nil }
        var line = L("Tempo dźwięku przy nadawaniu: %.2f× czasu rzeczywistego (norma: 1,00–1,05)", ratio)
        if isHealthy == false {
            line += "\n" + L("UWAGA: podczas nadawania gubione są próbki dźwięku, więc sygnał w eterze jest poszatkowany.")
        }
        return line
    }
}
