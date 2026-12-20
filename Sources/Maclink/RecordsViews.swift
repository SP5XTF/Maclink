import SwiftUI

// MARK: - Kontakty

struct ContactsView: View {
    @EnvironmentObject var model: AppModel
    /// Domyślnie alfabetycznie.
    @State private var contactOrder = [KeyPathComparator(\Contact.sortName)]
    @State private var newAddress = ""
    @State private var newName = ""
    @State private var selection: Contact.ID?

    var body: some View {
        let contacts = model.addressBook.contacts.sorted(using: contactOrder)
        VStack(spacing: 0) {
            HStack {
                Text(L("Kontakty"))
                    .font(.headline)
                Text(L("Adresy, do których wysyłasz wiadomości, dopisują się same. Kliknij nagłówek kolumny, żeby sortować."))
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
            }
            .padding(10)

            // Kliknięcie nagłówka sortuje: A–Z, Z–A (drugie kliknięcie), daty, liczba użyć.
            Table(contacts, selection: $selection, sortOrder: $contactOrder) {
                TableColumn(L("Nazwa"), value: \.sortName) { contact in
                    ContactNameField(contact: contact)
                }
                TableColumn(L("Adres"), value: \.address)
                TableColumn(L("Użyto"), value: \.useCount) { contact in
                    Text(String(contact.useCount)).monospacedDigit()
                }
                .width(60)
                TableColumn(L("Ostatnio"), value: \.lastUsed) { contact in
                    Text(MailMessage.displayFormatter.string(from: contact.lastUsed))
                }
            }

            Divider()
            HStack {
                TextField(L("Adres e-mail albo znak"), text: $newAddress)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 240)
                TextField(L("Nazwa (opcjonalnie)"), text: $newName)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 200)
                Button(L("Dodaj")) {
                    model.addressBook.upsert(address: newAddress, name: newName)
                    newAddress = ""
                    newName = ""
                }
                .disabled(newAddress.trimmingCharacters(in: .whitespaces).isEmpty)
                Spacer()
                if let id = selection, let contact = contacts.first(where: { $0.id == id }) {
                    Button(L("Napisz")) { model.composeMessage(to: contact.address) }
                    Button(L("Usuń"), role: .destructive) {
                        model.addressBook.remove(address: contact.address)
                        selection = nil
                    }
                }
            }
            .padding(10)
        }
    }
}

/// Edytowalna nazwa kontaktu w tabeli.
private struct ContactNameField: View {
    @EnvironmentObject var model: AppModel
    let contact: Contact
    @State private var name = ""

    var body: some View {
        TextField(L("nazwa"), text: $name)
            .textFieldStyle(.plain)
            .onAppear { name = contact.name }
            .onSubmit { model.addressBook.upsert(address: contact.address, name: name) }
    }
}

// MARK: - Ulubione

struct FavoritesView: View {
    @EnvironmentObject var model: AppModel
    @State private var selection: FavoriteStation.ID?
    @State private var fmTarget: FMChannelTarget?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("Ulubione stacje"))
                    .font(.headline)
                Text(L("Dodajesz je w zakładce Stacje RMS (gwiazdka)."))
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
            }
            .padding(10)

            Table(model.favorites, selection: $selection) {
                TableColumn(L("Znak"), value: \.callsign)
                TableColumn(L("Lokator"), value: \.grid)
                TableColumn(L("Rodzaj")) { fav in
                    Text(fav.kind == .hf ? "VARA HF" : "VARA FM")
                }
                TableColumn(L("Tryb"), value: \.mode)
                TableColumn(L("VFO (dial) kHz")) { fav in
                    Text(Station.formatKHz(fav.dialHz)).monospacedDigit()
                }
                TableColumn(L("Profil")) { fav in
                    Text(model.profile(for: fav.kind, preferred: fav.profileID)?.name ?? "—")
                }
                TableColumn(L("Kanał FM")) { fav in
                    Text(fav.kind == .fm ? model.fmChannel(callsign: fav.callsign, dialHz: fav.dialHz).summary : "")
                        .foregroundColor(.secondary)
                }
            }
            .sheet(item: $fmTarget) { target in
                FMChannelEditor(target: target).environmentObject(model)
            }

            // Podwójne kliknięcie łączy z ulubioną stacją (jak w Stacjach RMS).
            .contextMenu(forSelectionType: FavoriteStation.ID.self) { ids in
                if let id = ids.first, let fav = model.favorites.first(where: { $0.id == id }) {
                    Button(L("Połącz z %@", fav.callsign)) { model.connect(favorite: fav) }
                        .disabled(model.sessionActive)
                    if fav.kind == .fm {
                        Button(L("Przemiennik i subton…")) {
                            fmTarget = FMChannelTarget(callsign: fav.callsign, dialHz: fav.dialHz)
                        }
                    }
                    Button(L("Usuń z ulubionych"), role: .destructive) { model.removeFavorite(fav) }
                }
            } primaryAction: { ids in
                guard !model.sessionActive, let id = ids.first,
                      let fav = model.favorites.first(where: { $0.id == id }) else { return }
                model.connect(favorite: fav)
            }

            Divider()
            HStack {
                Spacer()
                if let id = selection, let fav = model.favorites.first(where: { $0.id == id }) {
                    Button(L("Usuń z ulubionych"), role: .destructive) {
                        model.removeFavorite(fav)
                        selection = nil
                    }
                    if model.sessionActive {
                        Button(L("Rozłącz")) { model.cancelSession() }
                            .buttonStyle(.borderedProminent)
                            .tint(.red)
                    } else {
                        Button(L("Połącz")) { model.connect(favorite: fav) }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .padding(10)
        }
    }
}

// MARK: - Historia połączeń

struct HistoryView: View {
    @EnvironmentObject var model: AppModel
    /// Domyślnie od najnowszej sesji.
    @State private var historyOrder = [KeyPathComparator(\HistoryEntry.date, order: .reverse)]
    @State private var selection: HistoryEntry.ID?

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text(L("Historia połączeń"))
                    .font(.headline)
                Spacer()
                Button(L("Wyczyść historię")) { model.clearHistory() }
                    .disabled(model.history.entries.isEmpty)
            }
            .padding(10)

            Table(model.history.entries.sorted(using: historyOrder), selection: $selection, sortOrder: $historyOrder) {
                TableColumn("★") { entry in
                    if entry.isInternet {
                        Text("")
                    } else {
                        let starred = model.isFavorite(entry)
                        Button {
                            model.toggleFavorite(entry)
                        } label: {
                            Image(systemName: starred ? "star.fill" : "star")
                                .foregroundColor(starred ? .yellow : .secondary)
                        }
                        .buttonStyle(.borderless)
                        .help(starred ? L("Usuń z ulubionych") : L("Dodaj do ulubionych"))
                    }
                }
                .width(28)
                TableColumn(L("Data"), value: \.date) { entry in
                    Text(MailMessage.displayFormatter.string(from: entry.date))
                }
                TableColumn(L("Stacja"), value: \.station)
                TableColumn(L("Łącze")) { entry in
                    Text(entry.isInternet ? L("internet") : "\(entry.profileName) · \(Station.formatKHz(entry.dialHz)) kHz")
                }
                TableColumn(L("Wynik")) { entry in
                    Label(entry.connected ? L("połączono") : L("bez połączenia"),
                          systemImage: entry.connected ? "checkmark.circle.fill" : "xmark.circle")
                        .foregroundColor(entry.connected ? .green : .secondary)
                }
                TableColumn(L("Odebrano / wysłano")) { entry in
                    Text("\(entry.received) / \(entry.sent)").monospacedDigit()
                }
                TableColumn(L("Dane")) { entry in
                    Text("↑\(LinkStats.bytes(entry.bytesSent)) ↓\(LinkStats.bytes(entry.bytesReceived))").monospacedDigit()
                }
                TableColumn(L("Czas")) { entry in
                    Text(entry.duration.map { LinkStats.clock($0) } ?? "—").monospacedDigit()
                }
                .width(60)
            }

            // Podwójne kliknięcie powtarza połączenie z tej sesji.
            .contextMenu(forSelectionType: HistoryEntry.ID.self) { ids in
                if let id = ids.first, let entry = model.history.entries.first(where: { $0.id == id }) {
                    Button(L("Połącz ponownie")) { model.reconnect(entry) }
                        .disabled(model.sessionActive)
                    if !entry.isInternet {
                        Button(model.isFavorite(entry) ? L("Usuń z ulubionych") : L("Dodaj do ulubionych")) {
                            model.toggleFavorite(entry)
                        }
                    }
                }
            } primaryAction: { ids in
                guard !model.sessionActive, let id = ids.first,
                      let entry = model.history.entries.first(where: { $0.id == id }) else { return }
                model.reconnect(entry)
            }

            Divider()
            HStack {
                let total = model.history.entries.count
                let ok = model.history.entries.filter(\.connected).count
                Text(L("Sesji: %ld, udanych: %ld", total, ok))
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                if let id = selection, let entry = model.history.entries.first(where: { $0.id == id }) {
                    Button(L("Połącz ponownie")) { model.reconnect(entry) }
                        .buttonStyle(.borderedProminent)
                        .disabled(model.sessionActive)
                }
            }
            .padding(10)
        }
    }
}
