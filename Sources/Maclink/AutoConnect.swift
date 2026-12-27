import Foundation

/// Ustawienia połączeń cyklicznych z ulubionymi stacjami.
struct AutoConnectSettings: Codable, Equatable {
    var enabled = false
    /// Odstęp w minutach. Terminy liczone od północy (co 30 min: :00 i :30).
    var intervalMinutes = 60
    /// Ulubione stacje biorące udział (FavoriteStation.id). W jednym terminie Maclink
    /// próbuje ich po kolei (w kolejności z listy ulubionych), aż któraś się połączy.
    var favoriteIDs: [String] = []
    /// Łącz tylko wtedy, gdy w „Do wysłania” coś czeka.
    var onlyWithOutbox = false

    static let intervals = [15, 30, 60, 120, 180, 240, 360, 720, 1440]

    static func intervalTitle(_ minutes: Int) -> String {
        minutes < 60 ? L("co %ld min", minutes) : L("co %ld h", minutes / 60)
    }

    /// Najbliższy termin po `date`, wyrównany do wielokrotności odstępu od północy.
    /// Odstęp, który nie dzieli doby (np. 7 h), zaczyna się od nowa o północy.
    static func nextFire(after date: Date, intervalMinutes: Int, calendar: Calendar = .current) -> Date {
        let interval = TimeInterval(max(1, intervalMinutes) * 60)
        let midnight = calendar.startOfDay(for: date)
        let elapsed = date.timeIntervalSince(midnight)
        let slots = (elapsed / interval).rounded(.down) + 1
        let candidate = midnight.addingTimeInterval(slots * interval)
        let nextMidnight = calendar.date(byAdding: .day, value: 1, to: midnight) ?? candidate
        return min(candidate, nextMidnight)
    }
}

extension AppModel {
    /// Stacje biorące udział, w kolejności z listy ulubionych.
    var autoConnectTargets: [FavoriteStation] {
        let ids = Set(settings.autoConnect.favoriteIDs)
        return favorites.filter { ids.contains($0.id) }
    }

    func isAutoConnectTarget(_ favorite: FavoriteStation) -> Bool {
        settings.autoConnect.favoriteIDs.contains(favorite.id)
    }

    func setAutoConnectTarget(_ favorite: FavoriteStation, _ on: Bool) {
        var ids = settings.autoConnect.favoriteIDs.filter { $0 != favorite.id }
        if on { ids.append(favorite.id) }
        settings.autoConnect.favoriteIDs = ids
    }

    /// Uruchamia od nowa odliczanie (po zmianie ustawień i przy starcie).
    func restartAutoConnect() {
        autoConnectTask?.cancel()
        autoConnectTask = nil
        autoConnectNext = nil
        if let activity = autoConnectActivity {
            ProcessInfo.processInfo.endActivity(activity)
            autoConnectActivity = nil
        }
        let config = settings.autoConnect
        guard config.enabled else { return }
        guard !autoConnectTargets.isEmpty else {
            addLog("AUTO", L("Połączenia cykliczne: zaznacz co najmniej jedną ulubioną stację."))
            return
        }
        // Bez tego macOS (App Nap) potrafi mocno opóźnić termin, gdy okno jest schowane,
        // a uśpiony Mac nie połączy się wcale. Ekran może się wyłączyć, komputer nie zaśnie.
        autoConnectActivity = ProcessInfo.processInfo.beginActivity(
            options: [.userInitiated],
            reason: "Maclink: połączenia cykliczne z bramkami Winlink")
        autoConnectTask = Task { [weak self] in
            await self?.runAutoConnectLoop()
        }
    }

    private func runAutoConnectLoop() async {
        while !Task.isCancelled {
            let next = AutoConnectSettings.nextFire(after: Date(), intervalMinutes: settings.autoConnect.intervalMinutes)
            autoConnectNext = next
            addLog("AUTO", L("następne połączenie cykliczne o %@", Self.shortTime(next)))
            // Krótkie odcinki zamiast jednego długiego snu: po uśpieniu Maca termin minięty
            // w czasie snu wykona się zaraz po wybudzeniu, a nie po pełnym odstępie.
            while Date() < next {
                let remaining = next.timeIntervalSinceNow
                try? await Task.sleep(nanoseconds: UInt64(min(max(remaining, 0.5), 20) * 1_000_000_000))
                if Task.isCancelled { return }
            }
            await runAutoConnect()
        }
    }

    /// Jeden termin: po kolei przez zaznaczone stacje, aż któraś się połączy.
    func runAutoConnect() async {
        let stamp = Self.shortTime(Date())
        func note(_ text: String) {
            addLog("AUTO", text)
            autoConnectLast = stamp + " · " + text
        }
        if sessionActive {
            note(L("pominięto: trwa inna sesja"))
            return
        }
        if chatActive {
            note(L("pominięto: włączony czat"))
            return
        }
        if p2pListening {
            note(L("pominięto: włączony nasłuch P2P"))
            return
        }
        // Test echo czeka na sesję radio-only i nie jest powodem do zwykłego połączenia.
        let waiting = messages(in: .outbox).filter { networkMode == .radioOnly || !EchoTest.isRequest($0) }
        if settings.autoConnect.onlyWithOutbox, waiting.isEmpty {
            note(L("pominięto: nic nie czeka w „Do wysłania”"))
            return
        }
        let targets = autoConnectTargets
        guard !targets.isEmpty else {
            note(L("pominięto: brak zaznaczonych ulubionych stacji"))
            return
        }
        for (index, favorite) in targets.enumerated() {
            if Task.isCancelled { return }
            addLog("AUTO", L("połączenie cykliczne z %@ (%ld z %ld)", favorite.callsign, index + 1, targets.count))
            connect(favorite: favorite)
            guard sessionActive else { continue }   // np. brak profilu dla stacji
            _ = await waitUntil(timeout: 3600, { !self.sessionActive })
            if sessionConnected {
                autoConnectLast = stamp + " · " + sessionStatus
                return
            }
        }
        note(L("żadna z zaznaczonych stacji nie odpowiedziała; następna próba w kolejnym terminie"))
    }

    static func shortTime(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "EEE HH:mm"
        return formatter.string(from: date)
    }
}
