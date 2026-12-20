import Foundation

/// Poziom sygnału z miernika modemu (dBFS).
struct LevelMeter: Equatable {
    var rms: Double = -120
    var peak: Double = -120
    /// Liczba przesterowanych próbek w ostatnim okresie pomiaru.
    var clip: Int = 0

    init(rms: Double = -120, peak: Double = -120, clip: Int = 0) {
        self.rms = rms
        self.peak = peak
        self.clip = clip
    }

    init?(_ object: Any?) {
        guard let d = object as? [String: Any] else { return nil }
        rms = ModemTelemetry.number(d["rms"]) ?? -120
        peak = ModemTelemetry.number(d["peak"]) ?? -120
        clip = Int(ModemTelemetry.number(d["clip"]) ?? 0)
    }
}

/// Stan modemu z jego interfejsu WWW (komunikat "status", 10 razy na sekundę).
struct ModemTelemetry: Equatable {
    var rx = LevelMeter()
    var tx = LevelMeter()
    var ptt = false
    var busy = false
    var drive: Double?
    /// Stan łącza, np. „Listen”, „Calling”, „Connected”.
    var state = ""
    var level = 0
    var peer = ""
    var bandwidth = ""
    /// Pasmo sygnału modemu w Hz audio (dolna i górna granica).
    var passband: (Double, Double)?
    var retries = 0
    var afcHz: Double?
    var sn: Double?
    var bitrate: Int?
    var bitrateTX = false
    var buffered = 0
    /// Trwa ton próbny i ile sekund mu zostało.
    var tuning = false
    var tuneLeft: Double = 0

    static func == (a: ModemTelemetry, b: ModemTelemetry) -> Bool {
        a.rx == b.rx && a.tx == b.tx && a.ptt == b.ptt && a.busy == b.busy && a.drive == b.drive
            && a.state == b.state && a.level == b.level && a.peer == b.peer && a.bandwidth == b.bandwidth
            && a.passband?.0 == b.passband?.0 && a.passband?.1 == b.passband?.1 && a.retries == b.retries
            && a.afcHz == b.afcHz && a.sn == b.sn && a.bitrate == b.bitrate && a.bitrateTX == b.bitrateTX
            && a.buffered == b.buffered && a.tuning == b.tuning && a.tuneLeft == b.tuneLeft
    }

    static func number(_ value: Any?) -> Double? {
        if let n = value as? NSNumber { return n.doubleValue }
        if let d = value as? Double { return d }
        if let i = value as? Int { return Double(i) }
        return nil
    }

    /// Odczyt komunikatu {"t":"status", …}. Zwraca nil dla innych komunikatów.
    static func parse(_ object: [String: Any]) -> ModemTelemetry? {
        guard object["t"] as? String == "status" else { return nil }
        var t = ModemTelemetry()
        t.rx = LevelMeter(object["rx"]) ?? t.rx
        t.tx = LevelMeter(object["tx"]) ?? t.tx
        t.ptt = object["ptt"] as? Bool ?? false
        t.busy = object["busy"] as? Bool ?? false
        t.drive = number(object["drive"])
        t.state = object["state"] as? String ?? ""
        t.level = Int(number(object["level"]) ?? 0)
        t.peer = object["peer"] as? String ?? ""
        t.bandwidth = object["bw"] as? String ?? ""
        if let band = object["passband"] as? [Any], band.count == 2,
           let lo = number(band[0]), let hi = number(band[1]) {
            t.passband = (lo, hi)
        }
        t.retries = Int(number(object["retries"]) ?? 0)
        t.afcHz = number(object["afc"])
        t.sn = number(object["sn"])
        if let rate = object["bitrate"] as? [String: Any] {
            t.bitrate = number(rate["bps"]).map { Int($0) }
            t.bitrateTX = rate["tx"] as? Bool ?? false
        }
        t.buffered = Int(number(object["buffer"]) ?? 0)
        t.tuning = object["tuning"] as? Bool ?? false
        t.tuneLeft = number(object["tune_left"]) ?? 0
        return t
    }
}

/// Parametry wodospadu z komunikatu {"t":"waterfall", …}.
struct WaterfallInfo: Equatable {
    /// Szerokość widma w Hz (od 0 Hz).
    var span: Double = 3000
    var bins = 512
    /// Poziom odpowiadający wartości 0 w wierszu (dB).
    var floor: Double = -130
    /// Krok wartości w wierszu (dB na jednostkę).
    var step: Double = 0.5
    /// Wierszy na sekundę.
    var rate: Double = 11.7

    static func parse(_ object: [String: Any]) -> WaterfallInfo? {
        guard object["t"] as? String == "waterfall" else { return nil }
        var info = WaterfallInfo()
        info.span = ModemTelemetry.number(object["span"]) ?? info.span
        info.bins = Int(ModemTelemetry.number(object["bins"]) ?? Double(info.bins))
        info.floor = ModemTelemetry.number(object["floor"]) ?? info.floor
        info.step = ModemTelemetry.number(object["step"]) ?? info.step
        info.rate = ModemTelemetry.number(object["rate"]) ?? info.rate
        return info
    }
}

/// Bufor wierszy wodospadu (najnowszy pierwszy) i dobór kontrastu.
///
/// Wiersze z czasu nadawania są oznaczane osobno: radio podaje wtedy na wyjście
/// audio coś zupełnie innego niż odbiór (zwykle bardzo głośno), więc nie mogą
/// wpływać na kontrast odbioru i są rysowane wyciszone.
struct WaterfallBuffer {
    static let rowKind: UInt8 = 1

    struct Row: Equatable {
        let values: [UInt8]
        let tx: Bool
    }

    private(set) var rows: [Row] = []
    let capacity: Int

    init(capacity: Int = 240) {
        self.capacity = capacity
    }

    /// Wiersz binarny modemu: [1, 0, długość (2 bajty LE), wartości…].
    static func parseRow(_ data: Data) -> [UInt8]? {
        let bytes = [UInt8](data)
        guard bytes.count >= 4, bytes[0] == rowKind else { return nil }
        let length = Int(bytes[2]) | (Int(bytes[3]) << 8)
        guard length > 0, bytes.count >= 4 + length else { return nil }
        return Array(bytes[4..<(4 + length)])
    }

    mutating func append(_ values: [UInt8], tx: Bool = false) {
        rows.insert(Row(values: values, tx: tx), at: 0)
        if rows.count > capacity {
            rows.removeLast(rows.count - capacity)
        }
    }

    mutating func clear() {
        rows.removeAll()
    }

    /// Oznacza `count` najnowszych wierszy jako nadawanie.
    mutating func markLatestAsTransmit(_ count: Int) {
        for i in 0..<min(count, rows.count) where !rows[i].tx {
            rows[i] = Row(values: rows[i].values, tx: true)
        }
    }

    /// Zakres wartości do wyświetlenia, liczony z ostatnich `window` wierszy danego rodzaju
    /// i tylko z kolumn `bins` (pasmo sygnału modemu). Dolna granica to poziom szumu
    /// (20. percentyl), górna sięga najsilniejszych sygnałów, w zakresie 30–50 dB.
    ///
    /// Liczenie z całej szerokości wodospadu zawodzi w FM: modem pokazuje 0–6 kHz, a wyjście
    /// danych radia przenosi tylko ok. 0,3–3 kHz, więc martwa połowa obrazu zaniżała próg
    /// szumu i całe pasmo świeciło na biało.
    func contrast(bins: Range<Int>? = nil, tx: Bool = false, window: Int = 90) -> (low: Int, high: Int) {
        var values = [UInt8]()
        for row in rows.lazy.filter({ $0.tx == tx }).prefix(window) {
            if let bins {
                let lo = max(0, min(bins.lowerBound, row.values.count))
                let hi = max(lo, min(bins.upperBound, row.values.count))
                values.append(contentsOf: row.values[lo..<hi])
            } else {
                values.append(contentsOf: row.values)
            }
        }
        guard !values.isEmpty else { return (0, 255) }
        values.sort()
        let low = Int(values[values.count / 5])
        let top = Int(values[min(values.count - 1, values.count * 995 / 1000)])
        let high = max(low + 60, min(low + 100, top + 6))
        return (low, min(255, high))
    }

    /// Kolumny wodospadu odpowiadające zakresowi częstotliwości.
    static func bins(for band: (Double, Double), span: Double, count: Int) -> Range<Int> {
        guard span > 0, count > 0 else { return 0..<0 }
        let lo = max(0, Int((band.0 / span * Double(count)).rounded(.down)))
        let hi = min(count, Int((band.1 / span * Double(count)).rounded(.up)))
        return lo..<max(lo, hi)
    }

    /// Szerokość pokazywanego widma. W FM modem liczy widmo do 6 kHz, ale sygnał
    /// i wyjście audio radia kończą się wcześniej: pokazujemy do pasma sygnału z zapasem.
    static func visibleSpan(span: Double, passband: (Double, Double)?) -> Double {
        guard span > 3000, let band = passband else { return span }
        let wanted = (band.1 * 1.2 / 500).rounded(.up) * 500
        return min(span, max(3000, wanted))
    }
}

/// Ustala, które wiersze wodospadu pochodzą z czasu nadawania.
///
/// Wiersz powstaje z ok. 170 ms dźwięku (co ok. 85 ms) i przychodzi z opóźnieniem,
/// a stan PTT modem podaje co 100 ms. Dlatego:
/// - po zwolnieniu PTT jeszcze kilka wierszy traktujemy jak nadawanie (radio wraca
///   na odbiór z opóźnieniem; w FM dochodzi jeszcze przełączanie i blokada szumów),
/// - w chwili włączenia PTT oznaczamy wstecz ostatnie wiersze, bo informacja o PTT
///   mogła przyjść później niż pierwszy głośny wiersz.
struct TransmitTracker {
    /// Wierszy po zwolnieniu PTT (ok. 0,5 s).
    static let hangoverRows = 6
    /// Wierszy oznaczanych wstecz przy włączeniu PTT.
    static let leadRows = 2

    private var hangover = 0
    private var wasTransmitting = false

    /// Zwraca, czy nowy wiersz pochodzi z nadawania, oraz ile poprzednich
    /// wierszy trzeba oznaczyć wstecz (tylko przy włączeniu PTT).
    mutating func classify(pttNow: Bool) -> (tx: Bool, markPrevious: Int) {
        defer { wasTransmitting = pttNow }
        if pttNow {
            hangover = Self.hangoverRows
            return (true, wasTransmitting ? 0 : Self.leadRows)
        }
        if hangover > 0 {
            hangover -= 1
            return (true, 0)
        }
        return (false, 0)
    }
}

/// Styl wodospadu.
enum WaterfallStyle: String, Codable, CaseIterable, Identifiable {
    /// Zielony na czarnym, jak w klasycznych programach modemowych Winlink.
    case green
    /// Wielokolorowy (niebieski → żółty → czerwony).
    case color

    var id: String { rawValue }
}

/// Kolory wodospadu.
enum WaterfallPalette {
    /// Zielony: czarny → ciemnozielony → zielony → jasnozielony → żółtawobiały.
    private static let greenStops: [(Double, (Double, Double, Double))] = [
        (0.00, (0, 0, 0)),
        (0.25, (0, 40, 0)),
        (0.50, (0, 120, 0)),
        (0.75, (40, 220, 40)),
        (0.90, (180, 255, 100)),
        (1.00, (255, 255, 210)),
    ]

    /// Wielokolorowy: czarny → granatowy → niebieski → turkusowy → żółty → czerwony → biały.
    private static let stops: [(Double, (Double, Double, Double))] = [
        (0.00, (0, 0, 0)),
        (0.15, (0, 0, 80)),
        (0.35, (0, 60, 200)),
        (0.55, (0, 200, 200)),
        (0.75, (240, 220, 0)),
        (0.90, (240, 40, 0)),
        (1.00, (255, 255, 255)),
    ]

    static func rgb(_ value: Double, style: WaterfallStyle = .color) -> (UInt8, UInt8, UInt8) {
        let stops = style == .green ? greenStops : Self.stops
        let v = min(max(value, 0), 1)
        for i in 1..<stops.count where v <= stops[i].0 {
            let (p0, c0) = stops[i - 1]
            let (p1, c1) = stops[i]
            let f = (v - p0) / (p1 - p0)
            return (
                UInt8(c0.0 + (c1.0 - c0.0) * f),
                UInt8(c0.1 + (c1.1 - c0.1) * f),
                UInt8(c0.2 + (c1.2 - c0.2) * f)
            )
        }
        return (255, 255, 255)
    }

    /// Wiersze z nadawania: przyciemniona szarość, żeby nie oślepiały i nie myliły się z odbiorem.
    static func transmitTable(low: Int, high: Int) -> [(UInt8, UInt8, UInt8)] {
        let range = Double(max(high - low, 1))
        return (0...255).map {
            let v = min(max((Double($0) - Double(low)) / range, 0), 1)
            let g = UInt8(25 + 70 * v)
            return (g, g, UInt8(min(255, Int(g) + 10)))
        }
    }

    /// Tablica 256 kolorów dla wartości 0…255 przy danym kontraście.
    static func table(low: Int, high: Int, style: WaterfallStyle = .color) -> [(UInt8, UInt8, UInt8)] {
        let range = Double(max(high - low, 1))
        return (0...255).map { rgb((Double($0) - Double(low)) / range, style: style) }
    }
}


// MARK: - Ramki modemu (lampki jak w programach modemowych)

/// Rodzaj ramki widocznej w dzienniku modemu.
enum FrameKind: String, CaseIterable, Identifiable {
    case data = "DATA"
    case ack = "ACK"
    case nack = "NACK"
    case req = "REQ"
    case idle = "IDLE"
    case brk = "BREAK"
    case qrt = "QRT"

    var id: String { rawValue }

    // Kody ramek sterujących z xara (xara-phy, hf/ctrl/code.rs i fm/ctrl/code.rs).
    private static let hf: [FrameKind: Set<Int>] = [
        .ack: [1, 5, 6, 7, 8, 9, 10, 11],
        .nack: [2, 19],
        .qrt: [3, 46],
        .req: [12, 13],
        .idle: [21, 50],
        .brk: [49],
    ]
    private static let fm: [FrameKind: Set<Int>] = [
        .ack: [1, 5, 6, 7, 8, 9, 10, 11],
        .nack: [2],
        .qrt: [3],
        .brk: [4],
        .req: [12, 13],
        .idle: [20, 21],
    ]

    /// Odczyt linii modemu, np. „  21.330   rx c2 f1 hits 15 sn 0.0 …” albo „tx L4x1 Sending”.
    /// Zwraca rodzaj ramki i to, czy była nadana (true) czy odebrana.
    static func classify(_ line: String, fm: Bool) -> (kind: FrameKind, tx: Bool)? {
        let tokens = line.split(separator: " ")
        guard let at = tokens.firstIndex(where: { $0 == "rx" || $0 == "tx" }), at + 1 < tokens.count else {
            return nil
        }
        let tx = tokens[at] == "tx"
        let frame = tokens[at + 1]
        // Ramki danych: HF „L4”, „L4x1”; FM „rec15”, „rec15x1”.
        if frame.hasPrefix("L"), frame.dropFirst().first?.isNumber == true {
            return (.data, tx)
        }
        if frame.hasPrefix("rec"), frame.dropFirst(3).first?.isNumber == true {
            // „rec0” to w FM wywołanie stacji, nie dane.
            return frame.hasPrefix("rec0") ? nil : (.data, tx)
        }
        guard frame.hasPrefix("c"), let code = Int(frame.dropFirst()) else { return nil }
        for (kind, codes) in (fm ? Self.fm : Self.hf) where codes.contains(code) {
            return (kind, tx)
        }
        return nil
    }
}

/// Historia prędkości modemu do wykresu (ostatnie `window` sekund).
struct ThroughputHistory {
    struct Point: Identifiable, Equatable {
        let time: Date
        let bps: Int
        let tx: Bool
        var id: Date { time }
    }

    private(set) var points: [Point] = []
    let window: TimeInterval

    init(window: TimeInterval = 180) {
        self.window = window
    }

    /// Dopisuje punkt najwyżej raz na sekundę (stan modemu przychodzi 10 razy na sekundę).
    mutating func add(bps: Int, tx: Bool, at time: Date) {
        if let last = points.last, time.timeIntervalSince(last.time) < 1, last.bps == bps, last.tx == tx {
            return
        }
        points.append(Point(time: time, bps: bps, tx: tx))
        points.removeAll { time.timeIntervalSince($0.time) > window }
    }

    mutating func clear() {
        points.removeAll()
    }

    var peak: Int { points.map(\.bps).max() ?? 0 }
}
