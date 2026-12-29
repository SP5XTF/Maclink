import Foundation

/// Raport dla autora programu: opis problemu, dane Maca, ustawienia profilu i log w jednym
/// pliku tekstowym. Nic nie jest wysyłane samo: plik zapisuje i wysyła użytkownik.
struct TesterReport {
    /// Co tester chce przekazać (może być puste).
    var note = ""
    var facts: [(name: String, value: String)] = []
    /// Aktywny profil radiowy w JSON.
    var profile = ""
    /// Log poprzedniego uruchomienia: przydaje się po awarii i po zamknięciu programu.
    var previousLog = ""
    var log = ""
    /// Teksty, których nie wolno pokazać w raporcie (klucz API).
    var secrets: [String] = []
    var home = NSHomeDirectory()

    /// Najwięcej wierszy z poprzedniego uruchomienia (liczą się ostatnie).
    static let previousLines = 5000

    var text: String {
        let note = self.note.trimmingCharacters(in: .whitespacesAndNewlines)
        let previous = previousLog.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline)
            .suffix(TesterReport.previousLines).joined(separator: "\n")
        let sections: [(String, String)] = [
            (L("OPIS PROBLEMU"), note.isEmpty ? L("(brak opisu)") : note),
            (L("PROGRAM I KOMPUTER"), facts.map { "\($0.name): \($0.value)" }.joined(separator: "\n")),
            (L("PROFIL RADIOWY"), profile),
            (L("LOG: BIEŻĄCE URUCHOMIENIE"), log),
            (L("LOG: POPRZEDNIE URUCHOMIENIE"), previous.isEmpty ? L("(brak)") : previous),
        ]
        let body = sections.map { "=== \($0.0) ===\n\($0.1)\n" }.joined(separator: "\n")
        return TesterReport.redact(L("RAPORT MACLINK DLA AUTORA") + "\n\n" + body, secrets: secrets, home: home)
    }

    /// Usuwa klucze API, adresy e-mail spoza Winlink i nazwę konta użytkownika w ścieżkach.
    static func redact(_ text: String, secrets: [String], home: String) -> String {
        var result = text
        for secret in secrets where !secret.isEmpty {
            result = result.replacingOccurrences(of: secret, with: "***", options: .caseInsensitive)
        }
        result = result.replacingOccurrences(of: #"(?i)\bkey=[^&\s]+"#, with: "key=***", options: .regularExpression)
        result = result.replacingOccurrences(
            of: #"(?i)\b[A-Z0-9._%+-]+@(?!winlink\.org\b)[A-Z0-9-]+(\.[A-Z0-9-]+)*\.[A-Z]{2,}\b"#,
            with: "***@***", options: .regularExpression)
        if home.count > 1 {
            result = result.replacingOccurrences(of: home, with: "~")
        }
        return result
    }

    static func fileName(callsign: String, date: Date) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMdd-HHmm"
        let call = callsign.uppercased().filter { $0.isLetter || $0.isNumber || $0 == "-" }
        return "maclink-raport-" + (call.isEmpty ? "" : call + "-") + formatter.string(from: date) + ".txt"
    }
}

/// Kopia logu na dysku (~/Library/Logs/Maclink), żeby raport po awarii albo ponownym
/// uruchomieniu zawierał też poprzednie uruchomienie. Zostają dwa pliki: bieżący i poprzedni.
final class LogFile {
    static let defaultDirectory = NSHomeDirectory() + "/Library/Logs/Maclink"
    static let maxBytes = 5_000_000

    private let current: String
    private let previous: String
    private var handle: FileHandle?
    private var pending = ""
    private var size = 0
    private let maxBytes: Int

    /// Log zostawiony przez poprzednie uruchomienie przechodzi do pliku „previous”.
    init(directory: String = LogFile.defaultDirectory, maxBytes: Int = LogFile.maxBytes) {
        self.maxBytes = maxBytes
        current = directory + "/maclink.log"
        previous = directory + "/maclink-previous.log"
        let fm = FileManager.default
        try? fm.createDirectory(atPath: directory, withIntermediateDirectories: true)
        if fm.fileExists(atPath: current) {
            try? fm.removeItem(atPath: previous)
            try? fm.moveItem(atPath: current, toPath: previous)
        }
        open()
    }

    private func open() {
        // Log bywa prywatny (tematy, znaki): czyta go tylko właściciel konta.
        _ = FileManager.default.createFile(atPath: current, contents: nil, attributes: [.posixPermissions: 0o600])
        handle = FileHandle(forWritingAtPath: current)
        size = 0
        // Wiersze logu mają samą godzinę, więc datę i wersję zapisujemy raz, na początku pliku.
        append("--- Maclink \(UpdateCheck.currentVersion), " + ISO8601DateFormatter().string(from: Date()) + " ---")
    }

    func append(_ line: String) {
        pending += line + "\n"
    }

    /// Zapisuje zebrane wiersze. Błąd dysku nie może przeszkodzić w łączności, więc jest pomijany.
    func flush() {
        guard !pending.isEmpty else { return }
        let data = Data(pending.utf8)
        pending = ""
        if size + data.count > maxBytes {
            // Za duży plik: dotychczasowy zostaje jako „previous”, a dalej piszemy do nowego.
            try? handle?.close()
            let fm = FileManager.default
            try? fm.removeItem(atPath: previous)
            try? fm.moveItem(atPath: current, toPath: previous)
            open()
        }
        try? handle?.write(contentsOf: data)
        size += data.count
    }

    /// „Wyczyść” w zakładce Log usuwa też kopie z dysku.
    func clear() {
        pending = ""
        try? handle?.close()
        try? FileManager.default.removeItem(atPath: previous)
        open()
    }

    var previousText: String {
        guard let data = FileManager.default.contents(atPath: previous) else { return "" }
        return String(decoding: data, as: UTF8.self)
    }
}

extension AppModel {
    func testerReport(note: String) -> String {
        logFile.flush()
        let profile = settings.profile
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
        let json = (try? encoder.encode(profile)).map { String(decoding: $0, as: UTF8.self) } ?? "?"
        let devices = { (list: [AudioDevice]) in list.isEmpty ? "—" : list.map(\.name).joined(separator: ", ") }

        var report = TesterReport()
        report.note = note
        report.facts = [
            ("Maclink", UpdateCheck.currentVersion),
            ("macOS", ProcessInfo.processInfo.operatingSystemVersionString),
            ("Mac", MacInfo.model),
            (L("Data"), ISO8601DateFormatter().string(from: Date())),
            (L("Znak"), settings.callsign),
            (L("Język"), Loc.isEnglish ? "en" : "pl"),
            (L("Modem"), profile.modemDescription + (modemVersion.map { " (\($0))" } ?? "")),
            (L("Własny program modemu"), settings.usesBundledXara ? L("nie") : settings.xaraPath),
            (L("Wymuszony AUHAL"), settings.forceAUHALAudio ? L("tak") : L("nie")),
            (L("Wejścia audio"), devices(inputDevices)),
            (L("Wyjścia audio"), devices(outputDevices)),
            (L("Porty szeregowe"), serialPorts.isEmpty ? "—" : serialPorts.joined(separator: ", ")),
            (L("Radio"), [rigText, rigWarning].compactMap { $0 }.joined(separator: ". ")),
        ]
        report.profile = json
        report.previousLog = logFile.previousText
        report.log = fullLogText
        report.secrets = [settings.winlinkAPIKey.trimmingCharacters(in: .whitespaces), ChannelListRequest.builtInKey ?? ""]
        return report.text
    }
}
