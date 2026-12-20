import Foundation

/// Stacja RMS z listy `pat rmslist`.
struct Station: Identifiable, Equatable {
    var id: String { "\(callsign)|\(dialHz)|\(mode)" }
    let callsign: String
    let grid: String
    let distanceKm: Int?
    let azimuth: Int?
    let mode: String
    let dialHz: Int
    let centerHz: Int
    let url: String
    /// Przewidywana jakość ścieżki w % (Pat podaje ją, gdy ma program VOACAP).
    var quality: Int? = nil

    /// Pasmo („80m”, „2m”…) według częstotliwości środkowej.
    var band: String { Band.name(for: centerHz) ?? "—" }
    /// Klucze sortowania: jakość malejąco (brak na końcu), azymut, pasmo po częstotliwości.
    var qualitySort: Int { quality ?? -1 }
    var azimuthSort: Int { azimuth ?? Int.max }
    var qualityText: String { quality.map { "\($0)%" } ?? "—" }
    var azimuthText: String { azimuth.map { String(format: "%03d", $0) } ?? "—" }

    /// Czy znak pasuje do wyszukiwania (początek znaku, bez rozróżniania wielkości liter).
    func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespaces).uppercased()
        return q.isEmpty || callsign.uppercased().hasPrefix(q) || callsign.uppercased().contains(q)
    }

    var distanceText: String { distanceKm.map { String($0) } ?? "—" }
    /// Klucze sortowania w tabeli (stacje bez odległości na końcu).
    var distanceSort: Int { distanceKm ?? Int.max }
    var dialText: String { Station.formatKHz(dialHz) }
    var centerText: String { Station.formatKHz(centerHz) }

    static func formatKHz(_ hz: Int) -> String {
        String(format: "%.2f", Double(hz) / 1000.0)
    }

    /// Adres połączenia bez parametru freq (radio stroi aplikacja, nie Pat).
    func connectURL(bandwidth: Int) -> String {
        "varahf:///\(callsign)?bw=\(bandwidth)"
    }

    /// „3.616.00” (MHz.kHz.10 Hz) → 3 616 000 Hz
    static func parseFrequency(_ text: String) -> Int? {
        let digits = text.filter { $0.isNumber }
        guard !digits.isEmpty, let value = Int(digits) else { return nil }
        return value * 10
    }

    private static let rowRegex: NSRegularExpression = {
        let pattern = #"^(\S+)\s+\[(\w*)\]\s+(?:(\d+)\s+(\d+)\s+)?(.+?)\s+(\d+\.\d{3}\.\d{2}) MHz\s+(\d+\.\d{3}\.\d{2}) MHz\s+(.*?)\s*(\S+:///\S+)\s*$"#
        // Wzorzec jest stały, więc błąd kompilacji wyrażenia nie może wystąpić.
        return try! NSRegularExpression(pattern: pattern)
    }()

    static func parseRow(_ rawLine: String) -> Station? {
        let line = rawLine.trimmingCharacters(in: .whitespaces)
        let range = NSRange(line.startIndex..<line.endIndex, in: line)
        guard let match = rowRegex.firstMatch(in: line, range: range) else { return nil }

        func group(_ index: Int) -> String? {
            let r = match.range(at: index)
            guard r.location != NSNotFound, let swiftRange = Range(r, in: line) else { return nil }
            return String(line[swiftRange])
        }

        guard let callsign = group(1),
              let mode = group(5),
              let dialText = group(6), let dial = parseFrequency(dialText),
              let centerText = group(7), let center = parseFrequency(centerText),
              let url = group(9) else {
            return nil
        }
        // Kolumna „qual”: „57%” albo „N/A”, gdy Pat nie ma prognozy propagacji.
        let quality = group(8).flatMap { Int($0.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: "%", with: "")) }
        return Station(
            callsign: callsign,
            grid: group(2) ?? "",
            distanceKm: group(3).flatMap { Int($0) },
            azimuth: group(4).flatMap { Int($0) },
            mode: mode.trimmingCharacters(in: .whitespaces),
            dialHz: dial,
            centerHz: center,
            url: url,
            quality: quality
        )
    }

    static func parseList(_ text: String) -> [Station] {
        var seen = Set<String>()
        var result = [Station]()
        for line in text.split(whereSeparator: \.isNewline) {
            if let station = parseRow(String(line)), !seen.contains(station.id) {
                seen.insert(station.id)
                result.append(station)
            }
        }
        return result
    }
}
