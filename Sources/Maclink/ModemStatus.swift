import Foundation

/// Stan modemu odczytywany z linii, które xara wypisuje na konsolę.
struct ModemStatus: Equatable {
    var ptt = false
    var busy = false
    var connected = false
    var linkState = "—"
    var lastSN: Double?
    var lastHits: Int?
    var txFrames = 0
    var rxFrames = 0

    mutating func update(line: String) {
        if line.contains("< PTT ON") { ptt = true; return }
        if line.contains("< PTT OFF") { ptt = false; return }
        if line.contains("< BUSY ON") { busy = true; return }
        if line.contains("< BUSY OFF") { busy = false; return }
        if line.contains("< DISCONNECTED") {
            connected = false
            linkState = L("rozłączono")
            return
        }
        if line.contains("< CONNECTED") {
            connected = true
            linkState = L("POŁĄCZONO")
            return
        }

        let tokens = line.split(separator: " ").map(String.init)
        guard tokens.count >= 3 else { return }
        // Format: "<czas> tx c26 f0 Calling" albo "<czas> rx c2 f0 hits 31 sn -8.5 end <czas> HeaderSent"
        if tokens[1] == "tx" {
            txFrames += 1
            if let last = tokens.last { linkState = last }
        } else if tokens[1] == "rx" {
            rxFrames += 1
            if let last = tokens.last { linkState = last }
            if let i = tokens.firstIndex(of: "sn"), i + 1 < tokens.count {
                lastSN = Double(tokens[i + 1])
            }
            if let i = tokens.firstIndex(of: "hits"), i + 1 < tokens.count {
                lastHits = Int(tokens[i + 1])
            }
        }
    }
}

/// Przebieg trwającego połączenia: prędkość, przesłane bajty, bieżąca wiadomość.
struct LinkStats: Equatable {
    var peer: String?
    var connectedAt: Date?
    var level: Int?
    var bitrate: Int?
    var bitrateIsTX = false
    var bytesSent = 0
    var bytesReceived = 0
    var transferTitle: String?
    var transferPercent: Int?
    var transferReceiving = false
    /// Czas trwania ostatniego zakończonego połączenia.
    var lastDuration: TimeInterval?
    /// Chwila, w której modem zgłosił koniec połączenia radiowego.
    var disconnectedAt: Date?

    var isConnected: Bool { connectedAt != nil }

    /// Linia z konsoli modemu, np. "14.160 < CONNECTED SP5XTF OE3XEC 500" albo "< BITRATE (4)  88 bps TX".
    mutating func update(modemLine raw: String, now: Date = Date()) {
        let tokens = raw.split(separator: " ").map(String.init)
        guard let marker = tokens.firstIndex(of: "<"), marker + 1 < tokens.count else { return }
        let rest = Array(tokens[(marker + 1)...])
        switch rest[0] {
        case "CONNECTED":
            if rest.count >= 3 { peer = rest[2] }
            connectedAt = now
        case "DISCONNECTED":
            if let start = connectedAt {
                lastDuration = now.timeIntervalSince(start)
                disconnectedAt = now
            }
            connectedAt = nil
            transferTitle = nil
            transferPercent = nil
        case "BITRATE":
            // BITRATE (4) 88 bps TX
            if rest.count >= 4 {
                level = Int(rest[1].trimmingCharacters(in: CharacterSet(charactersIn: "()")))
                bitrate = Int(rest[2])
                bitrateIsTX = rest.last == "TX"
            }
        default:
            break
        }
    }

    /// Linia z wyjścia Pat: postęp wymiany wiadomości.
    mutating func update(patLine raw: String) {
        // Linie dziennika Pat zaczynają się od daty i godziny: "2026/11/16 23:15:11 ".
        var line = raw.trimmingCharacters(in: .whitespaces)
        if line.count > 20, line.prefix(4).allSatisfy(\.isNumber), line.dropFirst(4).first == "/" {
            line = String(line.dropFirst(20))
        }
        if let title = LinkStats.bracketed(after: "Receiving ", in: line) {
            transferTitle = title
            transferReceiving = true
            transferPercent = 0
            return
        }
        if let title = LinkStats.bracketed(after: "Transmitting ", in: line) {
            transferTitle = title
            transferReceiving = false
            transferPercent = 0
            return
        }
        // Postęp: "<temat>: 45%"
        if line.hasSuffix("%"), let colon = line.lastIndex(of: ":") {
            let number = line[line.index(after: colon)...].dropLast().trimmingCharacters(in: .whitespaces)
            if let percent = Int(number) {
                transferPercent = percent
                if percent >= 100 {
                    transferTitle = nil
                    transferPercent = nil
                }
            }
        }
    }

    static func bracketed(after prefix: String, in line: String) -> String? {
        guard line.hasPrefix(prefix + "["),
              let close = line.range(of: "] [offset") ?? line.range(of: "]", options: .backwards) else {
            return nil
        }
        let start = line.index(line.startIndex, offsetBy: prefix.count + 1)
        guard start <= close.lowerBound else { return nil }
        return String(line[start..<close.lowerBound])
    }

    var duration: TimeInterval? {
        connectedAt.map { Date().timeIntervalSince($0) }
    }

    /// Krótki zapis rozmiaru niezależny od języka systemu: "433 B", "1,4 kB", "2,1 MB".
    static func bytes(_ count: Int) -> String {
        if count < 1000 { return "\(count) B" }
        let kilo = Double(count) / 1000
        if kilo < 1000 { return decimal(kilo) + " kB" }
        return decimal(kilo / 1000) + " MB"
    }

    private static func decimal(_ value: Double) -> String {
        let text = value < 10 ? String(format: "%.1f", value) : String(format: "%.0f", value)
        return text.replacingOccurrences(of: ".", with: Loc.decimalSeparator)
    }

    static func clock(_ seconds: TimeInterval) -> String {
        let total = Int(seconds.rounded())
        return String(format: "%d:%02d", total / 60, total % 60)
    }

    var speedText: String? {
        guard let bitrate else { return nil }
        var text = "\(bitrate) bit/s"
        if let level { text += " · P\(level)" }
        return text
    }

    var trafficText: String {
        "↑\(LinkStats.bytes(bytesSent)) ↓\(LinkStats.bytes(bytesReceived))"
    }

    var transferText: String? {
        guard let title = transferTitle else { return nil }
        let verb = transferReceiving ? L("Odbieram") : L("Wysyłam")
        let percent = transferPercent.map { " \($0)%" } ?? ""
        return L("%@ „%@”%@", verb, title, percent)
    }
}
