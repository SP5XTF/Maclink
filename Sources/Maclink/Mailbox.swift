import Foundation

/// Skrzynki Pat. Wartość to nazwa podkatalogu w skrzynce pocztowej.
/// Folder skrzynki: jeden z folderów Pat (in, out, sent, archive) albo folder własny
/// Maclink w podkatalogu „maclink-folders” skrzynki. `rawValue` to ścieżka względem
/// katalogu skrzynki danego znaku.
struct MailFolder: Hashable, Identifiable {
    let rawValue: String

    static let inbox = MailFolder(rawValue: "in")
    static let outbox = MailFolder(rawValue: "out")
    static let sent = MailFolder(rawValue: "sent")
    static let archive = MailFolder(rawValue: "archive")

    /// Foldery Pat (stałe, zawsze w tej kolejności).
    static let allCases: [MailFolder] = [.inbox, .outbox, .sent, .archive]

    static let customRoot = "maclink-folders"

    static func custom(_ name: String) -> MailFolder {
        MailFolder(rawValue: customRoot + "/" + name)
    }

    var isCustom: Bool { rawValue.hasPrefix(Self.customRoot + "/") }

    /// Nazwa folderu własnego (dla folderów Pat nil).
    var customName: String? {
        isCustom ? String(rawValue.dropFirst(Self.customRoot.count + 1)) : nil
    }

    /// Dopuszczalna nazwa folderu własnego: niepusta, bez ukośników i kropki na początku.
    static func isValidName(_ name: String) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespaces)
        return !trimmed.isEmpty && !trimmed.contains("/") && !trimmed.contains(":") && !trimmed.hasPrefix(".")
    }

    var id: String { rawValue }

    var title: String {
        switch self {
        case .inbox: return L("Odebrane")
        case .outbox: return L("Do wysłania")
        case .sent: return L("Wysłane")
        case .archive: return L("Archiwum")
        default: return customName ?? rawValue
        }
    }

    var icon: String {
        switch self {
        case .inbox: return "tray.and.arrow.down"
        case .outbox: return "tray.and.arrow.up"
        case .sent: return "paperplane"
        case .archive: return "archivebox"
        default: return "folder"
        }
    }

    /// Wiadomości wychodzące (pokazujemy adresata, a nie nadawcę).
    var isOutgoing: Bool { self == .outbox || self == .sent }
}

struct MailAttachment: Identifiable, Equatable {
    let id: Int
    let name: String
    let data: Data
}

/// Wiadomość Winlink odczytana z pliku .b2f.
struct MailMessage: Identifiable, Equatable {
    let id: String
    let path: String
    let folder: MailFolder
    var from: String
    var to: [String]
    var cc: [String]
    var subject: String
    var date: Date?
    var body: String
    var unread: Bool
    var attachments: [MailAttachment]
    /// Wiadomość tylko do połączeń P2P (nagłówek X-P2POnly, w „Do wysłania”).
    var p2pOnly = false

    var dateText: String {
        guard let date else { return "" }
        return MailMessage.displayFormatter.string(from: date)
    }

    /// Nadawca albo, w skrzynkach wychodzących, adresaci.
    var counterpart: String {
        folder.isOutgoing ? to.joined(separator: ", ") : from
    }

    static let displayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "dd.MM.yyyy HH:mm"
        return f
    }()

    /// Format daty w nagłówku Winlink: "2006/01/02 15:04" w UTC.
    static let headerDateFormatter: DateFormatter = {
        let f = DateFormatter()
        f.locale = Locale(identifier: "en_US_POSIX")
        f.timeZone = TimeZone(identifier: "UTC")
        f.dateFormat = "yyyy/MM/dd HH:mm"
        return f
    }()
}

// MARK: - Format B2F

enum B2F {
    /// Zwraca indeks znaku nowej linii kończącego ostatni nagłówek oraz początek treści.
    static func findHeaderEnd(_ b: [UInt8]) -> (headerEnd: Int, bodyStart: Int)? {
        var i = 0
        while i < b.count {
            if b[i] == 10 {
                if i + 1 < b.count, b[i + 1] == 10 {
                    return (i, i + 2)
                }
                if i + 2 < b.count, b[i + 1] == 13, b[i + 2] == 10 {
                    return (i, i + 3)
                }
            }
            i += 1
        }
        return nil
    }

    /// Nagłówki jako lista par (nazwa małymi literami, wartość). Nazwy mogą się powtarzać (To, Cc, File).
    static func parseHeaders(_ bytes: ArraySlice<UInt8>) -> [(name: String, value: String)] {
        let text = String(bytes: bytes, encoding: .isoLatin1) ?? ""
        var result = [(name: String, value: String)]()
        for rawLine in text.split(whereSeparator: \.isNewline) {
            var line = String(rawLine)
            if line.hasSuffix("\r") { line.removeLast() }
            if line.isEmpty { continue }
            if let first = line.first, first == " " || first == "\t" {
                // Kontynuacja poprzedniego nagłówka.
                if !result.isEmpty {
                    result[result.count - 1].value += " " + line.trimmingCharacters(in: .whitespaces)
                }
                continue
            }
            guard let colon = line.firstIndex(of: ":") else { continue }
            let name = line[line.startIndex..<colon].trimmingCharacters(in: .whitespaces).lowercased()
            let value = line[line.index(after: colon)...].trimmingCharacters(in: .whitespaces)
            result.append((name: name, value: value))
        }
        return result
    }

    static func charset(fromContentType value: String?) -> String.Encoding {
        guard let value else { return .isoLatin1 }
        let lower = value.lowercased()
        guard let range = lower.range(of: "charset=") else { return .isoLatin1 }
        var name = String(lower[range.upperBound...])
        if let semicolon = name.firstIndex(of: ";") {
            name = String(name[name.startIndex..<semicolon])
        }
        name = name.trimmingCharacters(in: CharacterSet(charactersIn: "\"' \t"))
        return encoding(named: name)
    }

    static func encoding(named name: String) -> String.Encoding {
        switch name.lowercased() {
        case "utf-8", "utf8": return .utf8
        case "iso-8859-2", "latin2": return .isoLatin2
        case "windows-1250", "cp1250": return .windowsCP1250
        case "windows-1252", "cp1252": return .windowsCP1252
        case "us-ascii", "ascii": return .ascii
        default: return .isoLatin1
        }
    }

    static func decode(_ bytes: [UInt8], encoding: String.Encoding) -> String {
        if let text = String(bytes: bytes, encoding: encoding) {
            return text
        }
        return String(bytes: bytes, encoding: .isoLatin1) ?? ""
    }

    /// Dekoduje słowa zakodowane wg RFC 2047, np. "=?ISO-8859-1?Q?Za=F3lty?=".
    static func decodeEncodedWords(_ text: String) -> String {
        guard text.contains("=?") else { return text }
        var result = ""
        var rest = Substring(text)
        var previousWasEncoded = false
        while let start = rest.range(of: "=?") {
            let before = rest[rest.startIndex..<start.lowerBound]
            let afterStart = rest[start.upperBound...]
            // charset ? kodowanie ? treść ?=
            let parts = afterStart.split(separator: "?", maxSplits: 2, omittingEmptySubsequences: false)
            guard parts.count == 3, let end = parts[2].range(of: "?=") else { break }
            let payload = parts[2][parts[2].startIndex..<end.lowerBound]
            let kind = parts[1].lowercased()
            let enc = encoding(named: String(parts[0]))
            var bytes: [UInt8]?
            if kind == "q" {
                bytes = decodeQ(String(payload))
            } else if kind == "b", let data = Data(base64Encoded: String(payload)) {
                bytes = [UInt8](data)
            }
            guard let decodedBytes = bytes else { break }
            // Białe znaki między dwoma słowami zakodowanymi są pomijane.
            let gap = String(before)
            if !(previousWasEncoded && gap.trimmingCharacters(in: .whitespaces).isEmpty) {
                result += gap
            }
            result += decode(decodedBytes, encoding: enc)
            previousWasEncoded = true
            rest = parts[2][end.upperBound...]
        }
        return result + String(rest)
    }

    static func decodeQ(_ text: String) -> [UInt8] {
        var out = [UInt8]()
        let chars = Array(text.utf8)
        var i = 0
        while i < chars.count {
            let c = chars[i]
            if c == UInt8(ascii: "_") {
                out.append(32)
                i += 1
            } else if c == UInt8(ascii: "="), i + 2 < chars.count,
                      let hi = hexValue(chars[i + 1]), let lo = hexValue(chars[i + 2]) {
                out.append(hi * 16 + lo)
                i += 3
            } else {
                out.append(c)
                i += 1
            }
        }
        return out
    }

    static func hexValue(_ c: UInt8) -> UInt8? {
        switch c {
        case 48...57: return c - 48
        case 65...70: return c - 55
        case 97...102: return c - 87
        default: return nil
        }
    }

    static func stripProtocol(_ address: String) -> String {
        let trimmed = address.trimmingCharacters(in: .whitespaces)
        if trimmed.uppercased().hasPrefix("SMTP:") {
            return String(trimmed.dropFirst(5))
        }
        return trimmed
    }

    /// Odczytuje sekcję o podanej długości i resztę linii po niej (tak jak robi to Pat).
    static func takeSection(_ b: [UInt8], position: inout Int, length: Int) -> [UInt8] {
        let end = min(position + max(length, 0), b.count)
        let section = position < end ? Array(b[position..<end]) : []
        position = end
        while position < b.count {
            let c = b[position]
            position += 1
            if c == 10 { break }
        }
        return section
    }

    static func parse(data: Data, path: String, folder: MailFolder) -> MailMessage? {
        var bytes = [UInt8](data)
        // Pat pomija białe znaki przed nagłówkiem.
        while let lead = bytes.first, lead == 13 || lead == 10 || lead == 32 || lead == 9 {
            bytes.removeFirst()
        }
        // Wiadomość bez treści może kończyć się na nagłówkach.
        let split = findHeaderEnd(bytes) ?? (headerEnd: bytes.count, bodyStart: bytes.count)
        let headers = parseHeaders(bytes[0..<split.headerEnd])

        func first(_ name: String) -> String? {
            headers.first { $0.name == name }?.value
        }
        func all(_ name: String) -> [String] {
            headers.filter { $0.name == name }.map { $0.value }
        }

        guard let mid = first("mid"), !mid.isEmpty else { return nil }

        var position = split.bodyStart
        let bodyLength = Int(first("body") ?? "") ?? 0
        let bodyBytes = takeSection(bytes, position: &position, length: bodyLength)
        let encoding = charset(fromContentType: first("content-type"))
        let body = decode(bodyBytes, encoding: encoding)
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")

        var attachments = [MailAttachment]()
        for (index, value) in all("file").enumerated() {
            let parts = value.split(separator: " ", maxSplits: 1, omittingEmptySubsequences: true)
            guard parts.count == 2, let size = Int(parts[0]) else { continue }
            let fileBytes = takeSection(bytes, position: &position, length: size)
            let name = decodeEncodedWords(String(parts[1]))
            attachments.append(MailAttachment(id: index, name: name, data: Data(fileBytes)))
        }

        return MailMessage(
            id: mid,
            path: path,
            folder: folder,
            from: stripProtocol(first("from") ?? ""),
            to: all("to").map { stripProtocol($0) },
            cc: all("cc").map { stripProtocol($0) },
            subject: decodeEncodedWords(first("subject") ?? ""),
            date: first("date").flatMap { MailMessage.headerDateFormatter.date(from: $0) },
            body: body,
            unread: (first("x-unread") ?? "").lowercased() == "true",
            attachments: attachments,
            p2pOnly: (first("x-p2ponly") ?? "").lowercased() == "true"
        )
    }

    /// Usuwa nagłówek X-Unread z surowego pliku. Zwraca nil, jeśli nic nie trzeba zmieniać.
    static func removingUnreadHeader(_ data: Data) -> Data? {
        let b = [UInt8](data)
        guard let split = findHeaderEnd(b) else { return nil }
        let marker = Array("x-unread:".utf8)
        var out = [UInt8]()
        out.reserveCapacity(b.count)
        var lineStart = 0
        var removed = false
        var i = 0
        while i <= split.headerEnd {
            if b[i] == 10 {
                let line = b[lineStart...i]
                var matches = line.count >= marker.count
                if matches {
                    for (offset, expected) in marker.enumerated() {
                        var c = line[line.startIndex + offset]
                        if c >= 65 && c <= 90 { c += 32 }
                        if c != expected {
                            matches = false
                            break
                        }
                    }
                }
                if matches {
                    removed = true
                } else {
                    out.append(contentsOf: line)
                }
                lineStart = i + 1
            }
            i += 1
        }
        guard removed else { return nil }
        out.append(contentsOf: b[(split.headerEnd + 1)...])
        return Data(out)
    }
}

// MARK: - Skrzynka na dysku

/// Katalog skrzynki Pat dla jednego znaku: <root>/<ZNAK>/{in,out,sent,archive}/<MID>.b2f
struct MailboxStore {
    let userPath: String

    func directory(_ folder: MailFolder) -> String {
        userPath + "/" + folder.rawValue
    }

    func load(_ folder: MailFolder) -> [MailMessage] {
        let dir = directory(folder)
        let fm = FileManager.default
        guard let names = try? fm.contentsOfDirectory(atPath: dir) else { return [] }
        var messages = [MailMessage]()
        for name in names where name.lowercased().hasSuffix(".b2f") {
            let path = dir + "/" + name
            guard let data = fm.contents(atPath: path),
                  let message = B2F.parse(data: data, path: path, folder: folder) else {
                continue
            }
            messages.append(message)
        }
        return messages.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
    }

    func loadAll() -> [MailFolder: [MailMessage]] {
        var result = [MailFolder: [MailMessage]]()
        for folder in MailFolder.allCases + customFolders() {
            result[folder] = load(folder)
        }
        return result
    }

    // MARK: Foldery własne

    /// Foldery własne (podkatalogi „maclink-folders”), alfabetycznie.
    func customFolders() -> [MailFolder] {
        let root = userPath + "/" + MailFolder.customRoot
        var isDir: ObjCBool = false
        let names = (try? FileManager.default.contentsOfDirectory(atPath: root)) ?? []
        return names
            .filter { !$0.hasPrefix(".") && FileManager.default.fileExists(atPath: root + "/" + $0, isDirectory: &isDir) && isDir.boolValue }
            .sorted { $0.localizedStandardCompare($1) == .orderedAscending }
            .map { MailFolder.custom($0) }
    }

    func createFolder(_ name: String) throws -> MailFolder {
        let folder = MailFolder.custom(name.trimmingCharacters(in: .whitespaces))
        try FileManager.default.createDirectory(atPath: directory(folder), withIntermediateDirectories: true)
        return folder
    }

    func renameFolder(_ folder: MailFolder, to name: String) throws -> MailFolder {
        let target = MailFolder.custom(name.trimmingCharacters(in: .whitespaces))
        try FileManager.default.moveItem(atPath: directory(folder), toPath: directory(target))
        return target
    }

    /// Usuwa folder własny; zawarte w nim wiadomości przenosi do Archiwum.
    func deleteFolder(_ folder: MailFolder) throws {
        guard folder.isCustom else { return }
        for message in load(folder) {
            try move(path: message.path, to: .archive)
        }
        try FileManager.default.removeItem(atPath: directory(folder))
    }

    @discardableResult
    func markRead(path: String) -> Bool {
        guard let data = FileManager.default.contents(atPath: path),
              let updated = B2F.removingUnreadHeader(data) else {
            return false
        }
        do {
            try updated.write(to: URL(fileURLWithPath: path), options: .atomic)
            return true
        } catch {
            return false
        }
    }

    func move(path: String, to folder: MailFolder) throws {
        let dir = directory(folder)
        try FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)
        let target = dir + "/" + (path as NSString).lastPathComponent
        try FileManager.default.moveItem(atPath: path, toPath: target)
    }

    /// Przenosi plik wiadomości do Kosza systemowego.
    func trash(path: String) throws {
        try FileManager.default.trashItem(at: URL(fileURLWithPath: path), resultingItemURL: nil)
    }
}

// MARK: - Środowisko Pat

/// Wynik polecenia `pat env`.
struct PatEnvironment: Equatable {
    var mycall: String
    var mailboxPath: String
    var version: String

    var userPath: String { mailboxPath + "/" + mycall }

    static func parse(_ output: String) -> PatEnvironment? {
        var values = [String: String]()
        for rawLine in output.split(whereSeparator: \.isNewline) {
            let line = String(rawLine)
            guard let equals = line.firstIndex(of: "=") else { continue }
            let key = String(line[line.startIndex..<equals])
            var value = String(line[line.index(after: equals)...])
            if value.hasPrefix("\"") && value.hasSuffix("\"") && value.count >= 2 {
                value = String(value.dropFirst().dropLast())
            }
            values[key] = value
        }
        guard let mycall = values["PAT_MYCALL"], !mycall.isEmpty,
              let mailbox = values["PAT_MAILBOX_PATH"], !mailbox.isEmpty else {
            return nil
        }
        return PatEnvironment(mycall: mycall, mailboxPath: mailbox, version: values["PAT_VERSION"] ?? "")
    }
}

// MARK: - Znaki dozwolone w Winlink

/// Pat zapisuje treść w ISO-8859-1, w którym nie ma m.in. ą, ę, ł, ś, ż.
enum Latin1 {
    static func isEncodable(_ text: String) -> Bool {
        text.data(using: .isoLatin1, allowLossyConversion: false) != nil
    }

    /// Zamienia znaki spoza ISO-8859-1 na najbliższe odpowiedniki.
    static func sanitize(_ text: String) -> String {
        if isEncodable(text) { return text }
        var out = ""
        for ch in text {
            let single = String(ch)
            if isEncodable(single) {
                out.append(ch)
                continue
            }
            switch ch {
            case "ł": out.append("l")
            case "Ł": out.append("L")
            case "„", "”", "“": out.append("\"")
            case "‚", "’", "‘": out.append("'")
            case "–", "—": out.append("-")
            case "…": out.append("...")
            default:
                let folded = single.folding(options: .diacriticInsensitive, locale: nil)
                out.append(isEncodable(folded) ? folded : "?")
            }
        }
        return out
    }
}

// MARK: - Sortowanie i wyszukiwanie

enum MessageSort: String, CaseIterable, Identifiable {
    case newest
    case oldest
    case counterpart
    case subject

    var id: String { rawValue }

    var title: String {
        switch self {
        case .newest: return L("Najnowsze")
        case .oldest: return L("Najstarsze")
        case .counterpart: return L("Nadawca / adresat")
        case .subject: return L("Temat")
        }
    }
}

enum MessageFilter {
    /// Wiadomości pasujące do zapytania (temat, nadawca, adresaci, treść), posortowane.
    /// Wielkość liter i polskie znaki nie mają znaczenia: „zolw” znajdzie „Żółw”.
    static func apply(_ messages: [MailMessage], query: String, sort: MessageSort) -> [MailMessage] {
        let words = normalize(query).split(separator: " ").map(String.init)
        let filtered = words.isEmpty ? messages : messages.filter { message in
            let haystack = normalize([message.subject, message.from, message.to.joined(separator: " "),
                                      message.cc.joined(separator: " "), message.body].joined(separator: " "))
            return words.allSatisfy { haystack.contains($0) }
        }
        switch sort {
        case .newest:
            return filtered.sorted { ($0.date ?? .distantPast) > ($1.date ?? .distantPast) }
        case .oldest:
            return filtered.sorted { ($0.date ?? .distantPast) < ($1.date ?? .distantPast) }
        case .counterpart:
            return filtered.sorted { $0.counterpart.localizedCaseInsensitiveCompare($1.counterpart) == .orderedAscending }
        case .subject:
            return filtered.sorted { $0.subject.localizedCaseInsensitiveCompare($1.subject) == .orderedAscending }
        }
    }

    static func normalize(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: Locale(identifier: "pl_PL"))
            .replacingOccurrences(of: "ł", with: "l")
            .replacingOccurrences(of: "Ł", with: "l")
            .lowercased()
    }
}
