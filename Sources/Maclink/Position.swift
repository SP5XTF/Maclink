import Foundation

/// Lokator Maidenhead ↔ współrzędne geograficzne.
enum Maidenhead {
    /// Środek kwadratu lokatora (4, 6 albo 8 znaków), np. „KO02md” → (52.15, 21.04).
    static func center(of locator: String) -> (lat: Double, lon: Double)? {
        let c = Array(locator.trimmingCharacters(in: .whitespaces).uppercased())
        guard [4, 6, 8].contains(c.count) else { return nil }
        func letter(_ ch: Character, max: Character) -> Double? {
            guard let a = ch.asciiValue, ch >= "A", ch <= max else { return nil }
            return Double(a - 65)
        }
        func digit(_ ch: Character) -> Double? { ch.wholeNumberValue.map(Double.init) }
        guard let f1 = letter(c[0], max: "R"), let f2 = letter(c[1], max: "R"),
              let s1 = digit(c[2]), let s2 = digit(c[3]) else { return nil }
        var lon = -180 + f1 * 20 + s1 * 2
        var lat = -90 + f2 * 10 + s2
        var lonSize = 2.0, latSize = 1.0
        if c.count >= 6 {
            guard let t1 = letter(c[4], max: "X"), let t2 = letter(c[5], max: "X") else { return nil }
            lonSize = 2.0 / 24; latSize = 1.0 / 24
            lon += t1 * lonSize
            lat += t2 * latSize
        }
        if c.count == 8 {
            guard let e1 = digit(c[6]), let e2 = digit(c[7]) else { return nil }
            lonSize /= 10; latSize /= 10
            lon += e1 * lonSize
            lat += e2 * latSize
        }
        return (lat + latSize / 2, lon + lonSize / 2)
    }

    /// Lokator 6-znakowy dla współrzędnych, np. (52.15, 21.04) → „KO02md”.
    static func locator(lat: Double, lon: Double) -> String? {
        guard (-90...90).contains(lat), (-180...180).contains(lon) else { return nil }
        let x = min(lon + 180, 359.999999)
        let y = min(lat + 90, 179.999999)
        let a = UnicodeScalar(65 + Int(x / 20))!
        let b = UnicodeScalar(65 + Int(y / 10))!
        let c = Int(x.truncatingRemainder(dividingBy: 20) / 2)
        let d = Int(y.truncatingRemainder(dividingBy: 10))
        let e = UnicodeScalar(97 + Int(x.truncatingRemainder(dividingBy: 2) * 12))!
        let f = UnicodeScalar(97 + Int(y.truncatingRemainder(dividingBy: 1) * 24))!
        return "\(Character(a))\(Character(b))\(c)\(d)\(Character(e))\(Character(f))"
    }
}

/// Raport pozycji Winlink (wysyłany przez Pat: `pat position`).
struct PositionReport: Equatable {
    var latitude: Double
    var longitude: Double
    var comment: String

    /// Odczyt współrzędnych wpisanych z kropką albo przecinkiem.
    static func parseCoordinate(_ text: String, limit: Double) -> Double? {
        let cleaned = text.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")
        guard let value = Double(cleaned), abs(value) <= limit else { return nil }
        return value
    }

    /// Argumenty `pat position`. Współrzędne zawsze z kropką, niezależnie od języka systemu.
    var patArguments: [String] {
        var args = ["position", "--latlon", String(format: "%.5f,%.5f", locale: Locale(identifier: "en_US_POSIX"), latitude, longitude)]
        let text = comment.trimmingCharacters(in: .whitespaces)
        if !text.isEmpty {
            args += ["--comment", Latin1.sanitize(text)]
        }
        return args
    }
}
