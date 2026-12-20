import Foundation

// MARK: - Książka adresowa

/// Adres, do którego wysyłano wiadomości (albo dodany ręcznie).
struct Contact: Codable, Equatable, Identifiable {
    var address: String
    var name: String
    var lastUsed: Date
    var useCount: Int

    var id: String { address.lowercased() }

    /// Klucz sortowania A–Z: nazwa, a gdy jej brak – adres.
    var sortName: String { (name.isEmpty ? address : name).lowercased() }

    /// Tekst do listy: „Jan Kowalski <jan@example.com>” albo sam adres.
    var label: String { name.isEmpty ? address : "\(name) <\(address)>" }
}

/// Książka adresowa: uzupełniana sama adresami, do których wysyłasz wiadomości.
struct AddressBook: Codable, Equatable {
    private(set) var contacts: [Contact] = []

    /// Zapisuje użycie adresów (np. adresatów wysłanej wiadomości).
    mutating func recordUse(_ addresses: [String], at date: Date = Date()) {
        for raw in addresses {
            let address = raw.trimmingCharacters(in: .whitespaces)
            guard !address.isEmpty else { continue }
            if let i = index(of: address) {
                contacts[i].useCount += 1
                contacts[i].lastUsed = max(contacts[i].lastUsed, date)
            } else {
                contacts.append(Contact(address: address, name: "", lastUsed: date, useCount: 1))
            }
        }
    }

    /// Dodaje kontakt albo zmienia nazwę istniejącego.
    mutating func upsert(address raw: String, name: String) {
        let address = raw.trimmingCharacters(in: .whitespaces)
        guard !address.isEmpty else { return }
        if let i = index(of: address) {
            contacts[i].name = name.trimmingCharacters(in: .whitespaces)
        } else {
            contacts.append(Contact(address: address, name: name.trimmingCharacters(in: .whitespaces), lastUsed: Date(), useCount: 0))
        }
    }

    mutating func remove(address: String) {
        contacts.removeAll { $0.id == address.lowercased() }
    }

    /// Kontakty posortowane: najczęściej i najświeżej używane najpierw.
    var sorted: [Contact] {
        contacts.sorted {
            $0.useCount != $1.useCount ? $0.useCount > $1.useCount : $0.lastUsed > $1.lastUsed
        }
    }

    /// Podpowiedzi dla wpisywanego fragmentu (początek adresu, początek słowa w nazwie).
    func suggestions(for token: String, excluding taken: [String] = [], limit: Int = 6) -> [Contact] {
        let text = token.trimmingCharacters(in: .whitespaces).lowercased()
        guard !text.isEmpty else { return [] }
        let used = Set(taken.map { $0.lowercased() })
        return sorted.filter { contact in
            guard !used.contains(contact.id) else { return false }
            if contact.address.lowercased().hasPrefix(text) { return true }
            return contact.name.lowercased().split(separator: " ").contains { $0.hasPrefix(text) }
        }
        .prefix(limit)
        .map { $0 }
    }

    private func index(of address: String) -> Int? {
        contacts.firstIndex { $0.id == address.lowercased() }
    }

    // MARK: Pole adresatów

    /// Fragment wpisywany po ostatnim przecinku lub średniku.
    static func currentToken(in field: String) -> String {
        let parts = field.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "," || $0 == ";" })
        return (parts.last.map(String.init) ?? "").trimmingCharacters(in: .whitespaces)
    }

    /// Adresy już wpisane przed bieżącym fragmentem.
    static func completedAddresses(in field: String) -> [String] {
        let parts = field.split(omittingEmptySubsequences: false, whereSeparator: { $0 == "," || $0 == ";" })
        return parts.dropLast().map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
    }

    /// Zastępuje bieżący fragment wybranym adresem i dodaje separator na następny.
    static func complete(field: String, with address: String) -> String {
        (completedAddresses(in: field) + [address]).joined(separator: ", ") + ", "
    }
}

// MARK: - Historia połączeń

/// Jedna sesja: radio albo internet.
struct HistoryEntry: Codable, Equatable, Identifiable {
    var id = UUID()
    var date: Date
    var station: String
    var profileName: String
    /// "hf", "fm" albo "internet".
    var link: String
    var dialHz: Int
    var mode: String
    var connected: Bool
    var received: Int
    var sent: Int
    var bytesSent: Int
    var bytesReceived: Int
    var duration: TimeInterval?

    var isInternet: Bool { link == "internet" }
}

struct ConnectionHistory: Codable, Equatable {
    static let capacity = 500
    /// Najnowsze pierwsze.
    private(set) var entries: [HistoryEntry] = []

    mutating func add(_ entry: HistoryEntry) {
        entries.insert(entry, at: 0)
        if entries.count > Self.capacity {
            entries.removeLast(entries.count - Self.capacity)
        }
    }

    mutating func clear() {
        entries.removeAll()
    }
}

// MARK: - Ulubione stacje

struct FavoriteStation: Codable, Equatable, Identifiable {
    var callsign: String
    var grid: String
    var mode: String
    var dialHz: Int
    var centerHz: Int
    var kind: RadioKind
    /// Profil, z którym stacja została dodana (do łączenia tym samym radiem).
    var profileID: UUID?

    var id: String { "\(callsign)|\(dialHz)|\(kind.rawValue)" }

    init(station: Station, kind: RadioKind, profileID: UUID?) {
        callsign = station.callsign
        grid = station.grid
        mode = station.mode
        dialHz = station.dialHz
        centerHz = station.centerHz
        self.kind = kind
        self.profileID = profileID
    }

    var station: Station {
        Station(callsign: callsign, grid: grid, distanceKm: nil, azimuth: nil, mode: mode, dialHz: dialHz, centerHz: centerHz, url: "")
    }
}

// MARK: - Zapis w plikach

/// Pliki JSON w ~/Library/Application Support/Maclink.
enum RecordStore {
    static func url(_ name: String) -> URL {
        URL(fileURLWithPath: PatConfig.directory).appendingPathComponent(name)
    }

    static func load<T: Decodable>(_ type: T.Type, from name: String) -> T? {
        guard let data = try? Data(contentsOf: url(name)) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(type, from: data)
    }

    static func save<T: Encodable>(_ value: T, to name: String) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        guard let data = try? encoder.encode(value) else { return }
        try? FileManager.default.createDirectory(atPath: PatConfig.directory, withIntermediateDirectories: true)
        try? data.write(to: url(name), options: .atomic)
    }
}
