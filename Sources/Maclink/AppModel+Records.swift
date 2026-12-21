import Foundation

// Książka adresowa, historia połączeń, ulubione stacje i zapis logu.
extension AppModel {
    // MARK: - Książka adresowa

    /// Przy pierwszym uruchomieniu uzupełnia książkę adresatami z folderu Wysłane.
    func seedAddressBookIfNeeded() {
        guard addressBook.contacts.isEmpty else { return }
        let sent = messages(in: .sent)
        guard !sent.isEmpty else { return }
        var book = AddressBook()
        for message in sent.reversed() {
            book.recordUse(message.to + message.cc, at: message.date ?? Date())
        }
        addressBook = book
    }

    func composeMessage(to address: String) {
        draft = Draft(to: address, cc: "", subject: "", body: "")
    }

    // MARK: - Ulubione

    func isFavorite(_ station: Station) -> Bool {
        let kind = settings.profile.kind
        return favorites.contains { $0.callsign == station.callsign && $0.dialHz == station.dialHz && $0.kind == kind }
    }

    func toggleFavorite(_ station: Station) {
        let kind = settings.profile.kind
        if let i = favorites.firstIndex(where: { $0.callsign == station.callsign && $0.dialHz == station.dialHz && $0.kind == kind }) {
            favorites.remove(at: i)
        } else {
            favorites.append(FavoriteStation(station: station, kind: kind, profileID: settings.profile.id))
        }
    }

    func removeFavorite(_ favorite: FavoriteStation) {
        favorites.removeAll { $0.id == favorite.id }
    }

    /// Profil do połączenia: ten, z którym stację dodano, albo pierwszy profil tego samego rodzaju.
    func profile(for kind: RadioKind, preferred id: UUID?) -> RadioProfile? {
        if let id, let profile = settings.profiles.first(where: { $0.id == id }), profile.kind == kind {
            return profile
        }
        if settings.profile.kind == kind { return settings.profile }
        return settings.profiles.first { $0.kind == kind }
    }

    /// Łączy z ulubioną stacją, przełączając w razie potrzeby profil radia.
    func connect(favorite: FavoriteStation) {
        guard !sessionActive else { return }
        guard let profile = profile(for: favorite.kind, preferred: favorite.profileID) else {
            sessionStatus = L("Brak profilu radia dla tej stacji (%@)", favorite.kind == .hf ? "VARA HF" : "VARA FM")
            return
        }
        if profile.id != settings.profile.id {
            selectProfile(profile.id)
        }
        connect(to: favorite.station)
    }

    // MARK: - Historia

    /// Ponowne połączenie z sesji z historii.
    func reconnect(_ entry: HistoryEntry) {
        guard !sessionActive else { return }
        if entry.isInternet {
            connectTelnet()
            return
        }
        guard let kind = RadioKind(rawValue: entry.link) else { return }
        let station = Station(callsign: entry.station, grid: "", distanceKm: nil, azimuth: nil,
                              mode: entry.mode, dialHz: entry.dialHz,
                              centerHz: kind == .hf ? entry.dialHz + 1500 : entry.dialHz, url: "")
        let preferred = settings.profiles.first { $0.name == entry.profileName }?.id
        connect(favorite: FavoriteStation(station: station, kind: kind, profileID: preferred))
    }

    /// Stacja z historii jako ulubiona (tylko sesje radiowe).
    func favorite(for entry: HistoryEntry) -> FavoriteStation? {
        guard !entry.isInternet, let kind = RadioKind(rawValue: entry.link) else { return nil }
        let station = Station(callsign: entry.station, grid: "", distanceKm: nil, azimuth: nil,
                              mode: entry.mode, dialHz: entry.dialHz,
                              centerHz: kind == .hf ? entry.dialHz + 1500 : entry.dialHz, url: "")
        let profileID = settings.profiles.first { $0.name == entry.profileName }?.id
        return FavoriteStation(station: station, kind: kind, profileID: profileID)
    }

    func isFavorite(_ entry: HistoryEntry) -> Bool {
        guard let candidate = favorite(for: entry) else { return false }
        return favorites.contains { $0.id == candidate.id }
    }

    /// Gwiazdka w historii: dodaje stację do ulubionych albo ją z nich usuwa.
    func toggleFavorite(_ entry: HistoryEntry) {
        guard let candidate = favorite(for: entry) else { return }
        if let i = favorites.firstIndex(where: { $0.id == candidate.id }) {
            favorites.remove(at: i)
        } else {
            // Lokator i dokładne dane trybu bierzemy z listy bramek, jeśli stacja na niej jest.
            var favorite = candidate
            if let known = stations.first(where: { $0.callsign == entry.station && $0.dialHz == entry.dialHz }) {
                favorite = FavoriteStation(station: known, kind: candidate.kind, profileID: candidate.profileID)
            }
            favorites.append(favorite)
        }
    }

    func clearHistory() {
        history.clear()
    }

    // MARK: - Log

    /// Cały log (wszystkie zachowane linie) jako tekst do zapisu w pliku.
    var fullLogText: String {
        log.map { format($0) }.joined(separator: "\n") + "\n"
    }

    // MARK: - Raport pozycji

    /// Zapisuje raport pozycji w „Do wysłania” (wyśle się przy najbliższym połączeniu).
    func postPositionReport(_ report: PositionReport) async -> String? {
        guard let patPath = settings.resolvedPatPath() else {
            return L("Nie znaleziono programu pat.")
        }
        do {
            try await ensurePatConfig()
            let result = try await runCapture(path: patPath, arguments: patArgs(report.patArguments))
            let output = result.output.trimmingCharacters(in: .whitespacesAndNewlines)
            guard PatOutput.posted(output) else {
                return output.isEmpty ? L("Pat zakończył pracę z kodem %d.", result.status) : output
            }
        } catch {
            return error.localizedDescription
        }
        addLog("APP", L("raport pozycji czeka w „Do wysłania”: %@", report.patArguments[2]))
        sessionStatus = L("Raport pozycji czeka w „Do wysłania”")
        await reloadMailbox()
        return nil
    }

    // MARK: - Lista bramek przez radio

    /// Szuka w Odebranych najnowszej odpowiedzi Winlink z listą kanałów i zapamiętuje ją.
    func importChannelListIfNeeded() {
        let candidates = messages(in: .inbox)
            .filter { WinlinkChannelList.isServiceMessage(from: $0.from) }
            .sorted { ($0.date ?? .distantPast) < ($1.date ?? .distantPast) }
        var list = radioChannels
        var imported = [WinlinkChannel]()
        // Od najstarszej: każda nowa odpowiedź (HF albo FM) dołącza się do zapamiętanej listy.
        for message in candidates where !(list?.importedIDs.contains(message.id) ?? false) {
            if let error = WinlinkChannelList.parseError(body: message.body) {
                if message.id == candidates.last?.id, reportedServiceError != message.id {
                    reportedServiceError = message.id
                    let text = L("Winlink nie przygotował listy bramek (kod %ld): %@", error.code, error.message)
                    addLog("APP", text)
                    sessionStatus = text
                }
                continue
            }
            guard let channels = WinlinkChannelList.parse(body: message.body) else { continue }
            let date = message.date ?? Date()
            list = list.map { $0.merging(channels, received: date, messageID: message.id) }
                ?? WinlinkChannelList(received: date, messageID: message.id, channels: channels)
            imported += channels
        }
        guard !imported.isEmpty, let list else { return }
        radioChannels = list
        addLog("APP", L("lista bramek z Winlink (radio): %ld kanałów, w tym VARA HF %ld i VARA FM %ld",
                        imported.count, imported.filter(\.isVaraHF).count, imported.filter(\.isVaraFM).count))
        if stationSource == .radio {
            Task { await loadStations(forceDownload: false) }
        }
    }

    /// Zamawia przez Winlink listę bramek VARA dla aktywnego profilu. Zamówienie czeka
    /// w „Do wysłania”; odpowiedź przyjdzie przy kolejnym połączeniu i zaimportuje się sama.
    func requestChannelListByRadio() async -> String? {
        let kind = settings.profile.kind
        guard let key = ChannelListRequest.resolvedKey(userEntered: settings.winlinkAPIKey) else {
            return L("Brak klucza API Winlink. Ta kopia nie ma wbudowanego klucza – wpisz własny w Ustawieniach → Konto Winlink (32 znaki szesnastkowe). Bez klucza usługa Winlink nie odpowie na zamówienie listy bramek.")
        }
        let failure = await post(
            to: ChannelListRequest.recipient,
            cc: "",
            subject: ChannelListRequest.subject,
            body: ChannelListRequest.body(kind: kind, apiKey: key),
            attachmentPaths: [],
            rememberRecipients: false
        )
        if failure == nil {
            addLog("APP", L("zamówienie listy bramek %@ czeka w „Do wysłania”", kind == .hf ? "VARA HF" : "VARA FM"))
            sessionStatus = L("Zamówienie listy bramek czeka w „Do wysłania”")
        }
        return failure
    }
}
