import SwiftUI

// MARK: - Stacje RMS

struct StationsView: View {
    @EnvironmentObject var model: AppModel
    /// Domyślnie od najbliższej stacji.
    @State private var sortOrder = [KeyPathComparator(\Station.distanceSort)]
    @State private var sortKey: StationSortKey = .distance
    /// Wybrane sortowanie zostaje po zmianie zakładki i po ponownym uruchomieniu.
    @AppStorage("Maclink.stationSort") private var savedSort = StationSortKey.distance.rawValue
    @AppStorage("Maclink.stationSortReverse") private var savedReverse = false
    @State private var selectedID: Station.ID?
    @State private var query = ""
    @State private var modeFilter = ""
@AppStorage("Maclink.showMap") private var showMap = true
    @State private var fmTarget: FMChannelTarget?

    /// Nazwa w nagłówku: rodzaj łączności albo modem profilu (Mercury, ION-HF, Data2G).
    private var listTitle: String {
        let profile = model.settings.profile
        if profile.kind == .fm { return "VARA FM" }
        return profile.activeModem == .xara ? "VARA HF" : profile.activeModem.title
    }

    private var radioSourceTitle: String {
        guard let list = model.radioChannels else { return L("Winlink (radio) – brak listy") }
        return L("Winlink (radio) z %@", MailMessage.displayFormatter.string(from: list.received))
    }

    /// Lista po wyszukiwaniu i filtrze trybu, posortowana.
    private var visible: [Station] {
        model.stations
            .filter { $0.matches(query) && (modeFilter.isEmpty || $0.mode == modeFilter) }
            .sorted(using: sortOrder)
    }

    private var modes: [String] {
        Array(Set(model.stations.map(\.mode))).sorted()
    }

    var body: some View {
        let list = visible
        let selected = list.first { $0.id == selectedID } ?? model.stations.first { $0.id == selectedID }
        let hasQuality = model.stations.contains { $0.quality != nil }
        VStack(spacing: 0) {
            // Pierwszy rząd: rodzaj, pasmo, źródło listy.
            HStack {
                Text(L("Stacje RMS (%@)", listTitle))
                    .font(.headline)
                    .lineLimit(1)
                    .fixedSize()
                Picker("", selection: Binding(
                    get: { model.settings.band },
                    set: { value in Task { @MainActor in model.settings.band = value } }
                )) {
                    Text(L("Wszystkie pasma")).tag("")
                    ForEach(model.settings.profile.bands, id: \.self) { band in
                        Text(band).tag(band)
                    }
                }
                .labelsHidden()
                .frame(width: 140)
                Picker("", selection: Binding(
                    get: { model.stationSource },
                    set: { value in Task { @MainActor in model.stationSource = value } }
                )) {
                    Text(L("Pat (internet)")).tag(StationSource.pat)
                    Text(radioSourceTitle).tag(StationSource.radio)
                }
                .labelsHidden()
                .frame(width: 230)
                .help(L("Lista bramek z Pat albo z wiadomości z listą odebranej przez radio"))
                if model.stationSource == .pat {
                    Button(L("Odśwież z winlink.org")) {
                        Task { await model.loadStations(forceDownload: true) }
                    }
                    .disabled(model.loadingStations)
                } else {
                    Button(L("Zamów listę przez radio")) {
                        Task {
                            if let failure = await model.requestChannelListByRadio() {
                                model.sessionStatus = failure
                            }
                        }
                    }
                    .help(L("Zamówienie trafi do „Do wysłania”; lista przyjdzie przy kolejnym połączeniu i wczyta się sama"))
                }
                if model.loadingStations {
                    ProgressView().controlSize(.small)
                }
                Spacer()
                Toggle(L("Mapa"), isOn: $showMap)
                    .toggleStyle(.switch)
                    .controlSize(.small)
            }
            .padding(.horizontal, 10)
            .padding(.top, 10)

            // Drugi rząd: wyszukiwanie, tryb, sortowanie.
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                TextField(L("Szukaj znaku"), text: $query)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 170)
                Text(L("Tryb")).foregroundColor(.secondary)
                Picker("", selection: $modeFilter) {
                    Text(L("Wszystkie")).tag("")
                    ForEach(modes, id: \.self) { mode in
                        Text(mode).tag(mode)
                    }
                }
                .labelsHidden()
                .frame(width: 150)
                Text(L("Sortuj")).foregroundColor(.secondary)
                Picker("", selection: $sortKey) {
                    ForEach(StationSortKey.allCases.filter { $0 != .quality || hasQuality }) { key in
                        Text(key.title).tag(key)
                    }
                }
                .labelsHidden()
                .frame(width: 160)
                .onChange(of: sortKey) { key in
                    // Zmiana w menu: domyślny kierunek tego sortowania.
                    if StationSortKey.matching(sortOrder) != key {
                        sortOrder = key.order
                    }
                    savedSort = key.rawValue
                    savedReverse = StationSortKey.isReversed(sortOrder, for: key)
                }
                Picker("", selection: $model.networkMode) {
                    Text(ConnectMode.winlink.title).tag(ConnectMode.winlink)
                    Text(ConnectMode.radioOnly.title).tag(ConnectMode.radioOnly)
                }
                .labelsHidden()
                .pickerStyle(.segmented)
                .fixedSize()
                .help(L("Radio-only: poczta przez sieć bramek Hybrid, bez internetu po stronie bramki. Działa tylko z bramkami Hybrid i znakiem bez SSID."))
                if model.networkMode == .radioOnly {
                    Button(L("MPS i echo…")) { model.showHybrid = true }
                        .disabled(!model.accountReady)
                        .help(L("Stacje odbioru poczty radio-only (MPS) i test echo"))
                }
                Spacer()
                Text(L("%ld bramek", list.count))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)

            HSplitView {
                // Kliknięcie nagłówka kolumny też sortuje (drugie kliknięcie odwraca kolejność).
                Table(list, selection: $selectedID, sortOrder: $sortOrder) {
                    TableColumn("★") { station in
                        let starred = model.isFavorite(station)
                        Button {
                            model.toggleFavorite(station)
                        } label: {
                            Image(systemName: starred ? "star.fill" : "star")
                                .foregroundColor(starred ? .yellow : .secondary)
                        }
                        .buttonStyle(.borderless)
                    }
                    .width(24)
                    TableColumn(L("Znak"), value: \.callsign)
                    TableColumn(L("VFO (dial) kHz"), value: \.dialHz) { station in
                        Text(station.dialText).monospacedDigit()
                    }
                    TableColumn(L("Tryb"), value: \.mode)
                    TableColumn(L("Pasmo"), value: \.centerHz) { station in
                        Text(station.band)
                    }
                    .width(55)
                    TableColumn(L("Lokator"), value: \.grid)
                    TableColumn(L("Jakość"), value: \.qualitySort) { station in
                        Text(station.qualityText).monospacedDigit()
                            .foregroundColor(qualityColor(station.quality))
                    }
                    .width(55)
                    TableColumn("km", value: \.distanceSort) { station in
                        Text(station.distanceText).monospacedDigit()
                    }
                    .width(60)
                    TableColumn(L("Azymut"), value: \.azimuthSort) { station in
                        Text(station.azimuthText).monospacedDigit()
                    }
                    .width(55)
                }
                // Podwójne kliknięcie łączy z bramką.
                .contextMenu(forSelectionType: Station.ID.self) { ids in
                    if let id = ids.first, let station = list.first(where: { $0.id == id }) {
                        Button(L("Połącz z %@", station.callsign)) { model.connect(to: station) }
                            .disabled(model.sessionActive)
                        if model.networkMode == .winlink {
                            Button(L("Połącz radio-only (Hybrid)")) { model.connect(to: station, mode: .radioOnly) }
                                .disabled(model.sessionActive)
                        } else {
                            Button(L("Połącz przez Winlink (CMS)")) { model.connect(to: station, mode: .winlink) }
                                .disabled(model.sessionActive)
                        }
                        Button(model.isFavorite(station) ? L("Usuń z ulubionych") : L("Dodaj do ulubionych")) {
                            model.toggleFavorite(station)
                        }
                        Button(L("Ustaw jako domyślną")) { model.setFavorite(station) }
                        if model.settings.profile.kind == .fm {
                            Button(L("Przemiennik i subton…")) {
                                fmTarget = FMChannelTarget(callsign: station.callsign, dialHz: station.dialHz)
                            }
                        }
                    }
                } primaryAction: { ids in
                    guard !model.sessionActive, let id = ids.first,
                          let station = list.first(where: { $0.id == id }) else { return }
                    model.connect(to: station)
                }
                .onChange(of: sortOrder) { order in
                    // Kliknięcie nagłówka: zapamiętujemy, jeśli odpowiada któremuś sortowaniu z menu.
                    if let key = StationSortKey.matching(order) {
                        savedSort = key.rawValue
                        savedReverse = StationSortKey.isReversed(order, for: key)
                        if sortKey != key { sortKey = key }
                    }
                }
                .frame(minWidth: 470)
                .sheet(item: $fmTarget) { target in
                    FMChannelEditor(target: target).environmentObject(model)
                }

                if showMap {
                    VStack(spacing: 0) {
                        StationMapView(myLocator: model.settings.locator, myCall: model.settings.callsign,
                                       stations: list, selected: selected)
                        if let station = selected {
                            StationDetails(station: station)
                        }
                    }
                    .frame(minWidth: 280, idealWidth: 380)
                }
            }

            Divider()
            HStack {
                if let station = selected {
                    Text("\(station.callsign) · \(station.dialText) kHz · \(station.mode)")
                        .foregroundColor(.secondary)
                    Spacer()
                    Button {
                        model.toggleFavorite(station)
                    } label: {
                        Label(model.isFavorite(station) ? L("W ulubionych") : L("Dodaj do ulubionych"),
                              systemImage: model.isFavorite(station) ? "star.fill" : "star")
                    }
                    Button(L("Ustaw jako domyślną")) {
                        model.setFavorite(station)
                    }
                    if model.sessionActive {
                        Button(L("Rozłącz")) { model.cancelSession() }
                            .buttonStyle(.borderedProminent)
                            .tint(.red)
                    } else {
                        Button(L("Połącz")) { model.connect(to: station) }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    Text(L("Wybierz stację z listy."))
                        .foregroundColor(.secondary)
                    Spacer()
                }
            }
            .padding(10)
        }
        .onAppear {
            let key = StationSortKey(rawValue: savedSort) ?? .distance
            sortKey = key
            sortOrder = key.order(reversed: savedReverse)
        }
        // Lista z pamięci Pat (bez internetu): wczytuje się sama przy otwarciu
        // i po zmianie pasma albo profilu. „Odśwież z winlink.org” pobiera nową.
        .task(id: "\(model.settings.profile.id)-\(model.settings.profile.activeModem.rawValue)-\(model.settings.band)-\(model.stationSource.rawValue)-\(model.radioChannels?.messageID ?? "")") {
            await model.loadStations(forceDownload: false)
        }
    }

    private func qualityColor(_ quality: Int?) -> Color {
        guard let quality else { return .secondary }
        switch quality {
        case ..<20: return .red
        case ..<50: return .orange
        default: return .green
        }
    }
}

/// Szczegóły wybranej bramki pod mapą.
private struct StationDetails: View {
    let station: Station

    var body: some View {
        Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 3) {
            GridRow { Text(L("Znak")).foregroundColor(.secondary); Text(station.callsign).bold() }
            GridRow { Text(L("VFO (dial)")).foregroundColor(.secondary); Text("\(station.dialText) kHz").monospacedDigit() }
            GridRow { Text(L("Środek")).foregroundColor(.secondary); Text("\(station.centerText) kHz").monospacedDigit() }
            GridRow { Text(L("Tryb")).foregroundColor(.secondary); Text(station.mode) }
            GridRow { Text(L("Lokator")).foregroundColor(.secondary); Text(station.grid) }
            GridRow { Text(L("Odległość")).foregroundColor(.secondary); Text("\(station.distanceText) km · \(station.azimuthText)°").monospacedDigit() }
            if station.quality != nil {
                GridRow { Text(L("Jakość ścieżki")).foregroundColor(.secondary); Text(station.qualityText) }
            }
        }
        .font(.callout)
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
