import Foundation

/// Sortowanie listy bramek (jak w przeglądarce bramek Winlink).
enum StationSortKey: String, CaseIterable, Identifiable {
    case distance, quality, callsign, frequency, band, mode

    var id: String { rawValue }

    var title: String {
        switch self {
        case .distance: return L("Odległość")
        case .quality: return L("Jakość ścieżki")
        case .callsign: return L("Znak")
        case .frequency: return L("Częstotliwość")
        case .band: return L("Pasmo")
        case .mode: return L("Tryb")
        }
    }

    /// Sortowanie z menu odpowiadające kolejności tabeli (po pierwszym kluczu).
    static func matching(_ order: [KeyPathComparator<Station>]) -> StationSortKey? {
        guard let first = order.first else { return nil }
        return allCases.first { $0.order.first?.keyPath == first.keyPath }
    }

    /// Czy tabela jest posortowana odwrotnie niż domyślnie dla tego klucza.
    static func isReversed(_ order: [KeyPathComparator<Station>], for key: StationSortKey) -> Bool {
        guard let first = order.first, let base = key.order.first else { return false }
        return first.order != base.order
    }

    func order(reversed: Bool) -> [KeyPathComparator<Station>] {
        guard reversed else { return order }
        return order.map { comparator in
            var c = comparator
            c.order = c.order == .forward ? .reverse : .forward
            return c
        }
    }

    var order: [KeyPathComparator<Station>] {
        switch self {
        case .distance: return [KeyPathComparator(\Station.distanceSort)]
        case .quality: return [KeyPathComparator(\Station.qualitySort, order: .reverse), KeyPathComparator(\Station.distanceSort)]
        case .callsign: return [KeyPathComparator(\Station.callsign), KeyPathComparator(\Station.dialHz)]
        case .frequency, .band: return [KeyPathComparator(\Station.centerHz)]
        case .mode: return [KeyPathComparator(\Station.mode), KeyPathComparator(\Station.distanceSort)]
        }
    }
}
