import Foundation

/// Kanał bramki z listy, którą system Winlink odsyła w wiadomości od SERVICE
/// (temat „INQUIRY: …”, treść JSON {"Channels":[…]}) – lista pobrana przez radio.
struct WinlinkChannel: Codable, Equatable {
    let callsign: String
    let gridsquare: String
    /// Częstotliwość środkowa kanału w Hz.
    let frequency: Int
    /// Kod trybu Winlink (np. 50 = VARA, 54 = VARA 2750).
    let mode: Int
    let hours: String
    let serviceCode: String

    enum CodingKeys: String, CodingKey {
        case callsign = "Callsign"
        case gridsquare = "Gridsquare"
        case frequency = "Frequency"
        case mode = "Mode"
        case hours = "Hours"
        case serviceCode = "ServiceCode"
    }

    /// Kody trybów VARA, potwierdzone na odpowiedziach z listą: HF 50, 53, 54
    /// (zamówienie HF), FM 51 i 52 (zamówienie FM: bramki 2 m z tymi kodami).
    static let modeNames: [Int: String] = [
        50: "VARA",
        51: "VARA FM",
        52: "VARA FM WIDE",
        53: "VARA 500",
        54: "VARA 2750",
    ]

    var modeName: String? { Self.modeNames[mode] }
    var isVaraHF: Bool { [50, 53, 54].contains(mode) }
    var isVaraFM: Bool { [51, 52].contains(mode) }

    /// Stacja do listy Maclink; odległość i azymut liczone od lokatora użytkownika.
    func station(from myLocator: String) -> Station? {
        guard let name = modeName else { return nil }
        // VARA HF w DATA-U: radio stroi się 1,5 kHz poniżej środka sygnału; w FM bez przesunięcia.
        let dial = isVaraHF ? frequency - 1500 : frequency
        var distance: Int?
        var azimuth: Int?
        if let me = Maidenhead.center(of: myLocator), let them = Maidenhead.center(of: gridsquare) {
            let path = Geo.path(from: me, to: them)
            distance = Int(path.km.rounded())
            azimuth = Int(path.bearing.rounded()) % 360
        }
        return Station(callsign: callsign, grid: gridsquare, distanceKm: distance, azimuth: azimuth,
                       mode: name, dialHz: dial, centerHz: frequency, url: "")
    }
}

/// Lista kanałów z wiadomości Winlink, z datą odebrania.
struct WinlinkChannelList: Codable, Equatable {
    var received: Date
    var messageID: String
    var channels: [WinlinkChannel]
    /// Odpowiedzi już wczytane (każda wczytuje się raz).
    var importedIDs: [String] = []

    init(received: Date, messageID: String, channels: [WinlinkChannel], importedIDs: [String] = []) {
        self.received = received
        self.messageID = messageID
        self.channels = channels
        self.importedIDs = importedIDs.isEmpty ? [messageID] : importedIDs
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        received = try c.decode(Date.self, forKey: .received)
        messageID = try c.decode(String.self, forKey: .messageID)
        channels = try c.decode([WinlinkChannel].self, forKey: .channels)
        importedIDs = try c.decodeIfPresent([String].self, forKey: .importedIDs) ?? [messageID]
    }

    /// Dołącza nową odpowiedź. Zamówienia HF i FM przychodzą osobno, więc odpowiedź
    /// zastępuje tylko kanały swojego rodzaju (HF albo FM), a drugi rodzaj zostaje.
    func merging(_ new: [WinlinkChannel], received date: Date, messageID id: String) -> WinlinkChannelList {
        let hasHF = new.contains(where: \.isVaraHF)
        let hasFM = new.contains(where: \.isVaraFM)
        let kept = channels.filter { channel in
            if channel.isVaraHF { return !hasHF }
            if channel.isVaraFM { return !hasFM }
            return !(hasHF || hasFM)
        }
        return WinlinkChannelList(received: max(received, date), messageID: id,
                                  channels: kept + new, importedIDs: importedIDs + [id])
    }

    private struct Payload: Decodable {
        let channels: [WinlinkChannel]
        enum CodingKeys: String, CodingKey { case channels = "Channels" }
    }

    /// Odczyt treści wiadomości; nil, jeśli to nie jest lista kanałów.
    static func parse(body: String) -> [WinlinkChannel]? {
        let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.hasPrefix("{"), text.contains("\"Channels\""),
              let data = text.data(using: .utf8),
              let payload = try? JSONDecoder().decode(Payload.self, from: data) else {
            return nil
        }
        return payload.channels
    }

    /// Odpowiedź z błędem, np. {"ErrorCode":-1,"ErrorMessage"="Unable to process request. …"}.
    /// Serwer potrafi przysłać to w niepoprawnym JSON (znak „=” zamiast „:”), więc czytamy tekstowo.
    static func parseError(body: String) -> (code: Int, message: String)? {
        let text = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard text.hasPrefix("{"), text.contains("ErrorCode") else { return nil }
        func value(after key: String) -> String? {
            guard let range = text.range(of: "\"\(key)\"") else { return nil }
            var rest = text[range.upperBound...].drop { $0 == " " || $0 == ":" || $0 == "=" }
            if rest.first == "\"" {
                rest = rest.dropFirst()
                return String(rest.prefix { $0 != "\"" })
            }
            return String(rest.prefix { $0 == "-" || $0.isNumber })
        }
        guard let code = value(after: "ErrorCode").flatMap(Int.init) else { return nil }
        return (code, value(after: "ErrorMessage") ?? "")
    }

    /// Czy wiadomość wygląda na odpowiedź z listą kanałów.
    static func isChannelMessage(from: String, subject: String) -> Bool {
        from.uppercased().hasPrefix("SERVICE") && subject.uppercased().hasPrefix("INQUIRY")
    }

    /// Wiadomość od usługi Winlink (lista albo błąd); temat bywa samym identyfikatorem.
    static func isServiceMessage(from: String) -> Bool {
        from.uppercased().hasPrefix("SERVICE")
    }

    /// Stacje VARA dla rodzaju łączności i pasma, posortowane według odległości.
    func stations(kind: RadioKind, band: String, myLocator: String) -> [Station] {
        channels
            .filter { kind == .hf ? $0.isVaraHF : $0.isVaraFM }
            .filter { band.isEmpty || Band.name(for: $0.frequency) == band }
            .compactMap { $0.station(from: myLocator) }
            .sorted { ($0.distanceKm ?? Int.max) < ($1.distanceKm ?? Int.max) }
    }
}

/// Pasmo amatorskie dla częstotliwości (nazwy jak w Pat: „80m”, „2m”…).
enum Band {
    private static let ranges: [(String, ClosedRange<Int>)] = [
        ("160m", 1_800_000...2_000_000),
        ("80m", 3_500_000...4_000_000),
        ("60m", 5_250_000...5_450_000),
        ("40m", 7_000_000...7_300_000),
        ("30m", 10_100_000...10_150_000),
        ("20m", 14_000_000...14_350_000),
        ("17m", 18_068_000...18_168_000),
        ("15m", 21_000_000...21_450_000),
        ("12m", 24_890_000...24_990_000),
        ("10m", 28_000_000...29_700_000),
        ("6m", 50_000_000...54_000_000),
        ("2m", 144_000_000...148_000_000),
        ("70cm", 420_000_000...450_000_000),
    ]

    static func name(for hz: Int) -> String? {
        ranges.first { $0.1.contains(hz) }?.0
    }
}

enum Geo {
    /// Odległość po kole wielkim (km) i azymut początkowy (°).
    static func path(from a: (lat: Double, lon: Double), to b: (lat: Double, lon: Double)) -> (km: Double, bearing: Double) {
        let r = 6371.0
        let φ1 = a.lat * .pi / 180, φ2 = b.lat * .pi / 180
        let Δφ = (b.lat - a.lat) * .pi / 180
        let Δλ = (b.lon - a.lon) * .pi / 180
        let h = sin(Δφ / 2) * sin(Δφ / 2) + cos(φ1) * cos(φ2) * sin(Δλ / 2) * sin(Δλ / 2)
        let km = 2 * r * atan2(sqrt(h), sqrt(1 - h))
        let y = sin(Δλ) * cos(φ2)
        let x = cos(φ1) * sin(φ2) - sin(φ1) * cos(φ2) * cos(Δλ)
        let bearing = (atan2(y, x) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360)
        return (km, bearing)
    }
}

/// Zamówienie listy bramek przez radio: wiadomość do INQUIRY z tematem CMSWEBSVC,
/// a w treści zapytanie do usługi Winlink (format jak w programach Winlink).
enum ChannelListRequest {
    static let recipient = "INQUIRY"
    static let subject = "CMSWEBSVC"

    /// Klucz programu wbudowany przy budowaniu (Info.plist: MaclinkWinlinkKey). Autor wpisuje go
    /// przy budowaniu .dmg; nie ma go w źródłach ani w repozytorium. W kopiach zbudowanych bez
    /// klucza jest pusty i wtedy użytkownik podaje swój w Ustawieniach.
    static var builtInKey: String? {
        let key = Bundle.main.object(forInfoDictionaryKey: "MaclinkWinlinkKey") as? String ?? ""
        return isValidKey(key) ? key.trimmingCharacters(in: .whitespaces) : nil
    }

    /// Klucz do użycia: najpierw wpisany przez użytkownika (nadpisanie), potem wbudowany.
    /// nil, gdy żadnego nie ma albo oba mają zły format. Klucze wydaje Winlink Development
    /// Team i usługa odrzuca klucz innego programu (np. Pat).
    static func resolvedKey(userEntered: String) -> String? {
        if isValidKey(userEntered) { return userEntered.trimmingCharacters(in: .whitespaces) }
        return builtInKey
    }

    /// Zgodność wstecz / do testów: zwraca podany klucz, gdy poprawny.
    static func effectiveKey(_ configured: String) -> String? {
        isValidKey(configured) ? configured.trimmingCharacters(in: .whitespaces) : nil
    }

    /// Zamawiamy tylko kanały VARA dla danego rodzaju łączności: krótsza odpowiedź
    /// to krótsza transmisja przez radio.
    static func body(kind: RadioKind, apiKey: String) -> String {
        let key = apiKey.trimmingCharacters(in: .whitespaces)
        switch kind {
        case .hf:
            return "/gateway/channel/report?format=json&key=\(key)&ServiceCodes=PUBLIC&FrequencyMinimum=1800000&FrequencyMaximum=71000000&Modes=50,53,54"
        case .fm:
            return "/gateway/channel/report?format=json&key=\(key)&ServiceCodes=PUBLIC&FrequencyMinimum=28000000&FrequencyMaximum=450000000&Modes=51,52"
        }
    }

    /// Klucz API: 32 znaki szesnastkowe.
    static func isValidKey(_ key: String) -> Bool {
        let k = key.trimmingCharacters(in: .whitespaces)
        return k.count == 32 && k.allSatisfy(\.isHexDigit)
    }
}
