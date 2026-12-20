import Foundation

/// Kierunek przesunięcia przemiennika (Hamlib `R`).
enum RepeaterShift: String, Codable, CaseIterable, Identifiable {
    case none, minus, plus

    var id: String { rawValue }

    /// Wartość polecenia rigctld `R`.
    var hamlib: String {
        switch self {
        case .none: return "None"
        case .minus: return "-"
        case .plus: return "+"
        }
    }

    var title: String {
        switch self {
        case .none: return L("simpleks")
        case .minus: return L("przemiennik −")
        case .plus: return L("przemiennik +")
        }
    }
}

/// Ustawienia kanału FM poza częstotliwością i emisją: przesunięcie przemiennika i subton.
///
/// Program, który przestawia radio na kanał bramki, ustawia cały kanał. Inaczej zostaje to,
/// co było w radiu wcześniej (np. przesunięcie i subton z lokalnego przemiennika), i bramka
/// albo nie słyszy stacji, albo stacja nie słyszy bramki. Bramki VARA FM pracują zwykle
/// simpleksowo, więc domyślnie: bez przesunięcia, bez subtonu, bez blokady na subton.
struct FMChannelSetup: Codable, Equatable {
    var shift: RepeaterShift = .none
    /// Przesunięcie przemiennika w Hz (Hamlib `O`), np. 600000 dla 2 m.
    var offsetHz: Int = 600_000
    /// Subton CTCSS przy nadawaniu w Hz; 0 = bez subtonu.
    var toneHz: Double = 0
    /// Blokada szumów na subton (TSQL) przy odbiorze, tym samym tonem.
    var toneSquelch = false

    static let simplex = FMChannelSetup()

    var isSimplex: Bool { shift == .none && toneHz <= 0 }

    /// Polecenia rigctld w kolejności wysyłania.
    var rigctlCommands: [String] {
        var commands = ["R \(shift.hamlib)"]
        if shift != .none {
            commands.append("O \(offsetHz)")
        }
        // Hamlib podaje ton CTCSS w dziesiątych częściach herca (88,5 Hz → 885).
        let tenths = Int((toneHz * 10).rounded())
        if toneHz > 0 {
            commands.append("C \(tenths)")
            commands.append("U TONE 1")
        } else {
            commands.append("U TONE 0")
        }
        if toneHz > 0, toneSquelch {
            commands.append("c \(tenths)")
            commands.append("U TSQL 1")
        } else {
            commands.append("U TSQL 0")
        }
        return commands
    }

    /// Zastępstwa, gdy serwer CAT odrzuci `R None` (np. CAT2RIG 1.9.1 odpowiada RPRT -1 i radio
    /// zostaje w DUP−/DUP+, ustawionym wcześniej przez inny program). rigctld z Hamlib bierze
    /// każdy tekst poza „+” i „-” za simpleks, więc inne zapisy wyłączają DUP tak samo; inne
    /// serwery mogą przyjmować tylko któryś z nich. Na końcu przesunięcie 0 Hz: radio nadaje
    /// wtedy na częstotliwości odbioru, nawet jeśli wskaźnik DUP zostaje.
    static let simplexFallback = ["R 0", "R =", "R OFF", "O 0"]

    /// Krótki opis do logu i listy, np. „przemiennik −600 kHz, subton 88,5 Hz”.
    var summary: String {
        var parts = [String]()
        switch shift {
        case .none: parts.append(L("simpleks"))
        case .minus: parts.append(L("przemiennik −%@ kHz", FMChannelSetup.formatKHz(offsetHz)))
        case .plus: parts.append(L("przemiennik +%@ kHz", FMChannelSetup.formatKHz(offsetHz)))
        }
        if toneHz > 0 {
            parts.append(L("subton %@ Hz", FMChannelSetup.formatTone(toneHz)) + (toneSquelch ? " (TSQL)" : ""))
        } else {
            parts.append(L("bez subtonu"))
        }
        return parts.joined(separator: ", ")
    }

    static func formatKHz(_ hz: Int) -> String {
        let khz = Double(hz) / 1000
        return khz == khz.rounded() ? String(Int(khz)) : String(format: "%.1f", khz)
    }

    static func formatTone(_ hz: Double) -> String { String(format: "%.1f", hz) }

    /// Standardowe tony CTCSS (EIA, 50 tonów).
    static let ctcssTones: [Double] = [
        67.0, 69.3, 71.9, 74.4, 77.0, 79.7, 82.5, 85.4, 88.5, 91.5,
        94.8, 97.4, 100.0, 103.5, 107.2, 110.9, 114.8, 118.8, 123.0, 127.3,
        131.8, 136.5, 141.3, 146.2, 150.0, 151.4, 156.7, 159.8, 162.2, 165.5,
        167.9, 171.3, 173.8, 177.3, 179.9, 183.5, 186.2, 189.9, 192.8, 196.6,
        199.5, 203.5, 206.5, 210.7, 218.1, 225.7, 229.1, 233.6, 241.8, 250.3,
    ]

    /// Klucz zapisu ustawień kanału dla stacji: znak i częstotliwość.
    static func key(callsign: String, dialHz: Int) -> String {
        "\(callsign.uppercased())|\(dialHz)"
    }
}
