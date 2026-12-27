import SwiftUI

struct FieldRow<Content: View>: View {
    let label: String
    let content: Content

    init(_ label: String, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(label)
                .font(.callout)
                .foregroundColor(.secondary)
                .frame(width: 150, alignment: .leading)
            content
        }
    }
}

// MARK: - Ustawienia

struct SettingsView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                GroupBox(L("Powiadomienia")) {
                    VStack(alignment: .leading, spacing: 6) {
                        Toggle(L("Powiadamiaj o nowej poczcie i pokazuj liczbę nieprzeczytanych na ikonie w Docku"), isOn: $model.settings.notifyNewMail)
                        Text(L("Powiadomienie pojawia się po każdej sesji (także cyklicznej i P2P), która przyniosła nowe wiadomości. Za pierwszym razem macOS zapyta o zgodę; zmienisz ją w Ustawieniach systemowych → Powiadomienia."))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                        Toggle(L("Sprawdzaj, czy jest nowa wersja Maclinka"), isOn: $model.settings.checkForUpdates)
                        HStack(spacing: 8) {
                            Text(L("Raz na dobę Maclink pyta GitHub o najnowsze wydanie (wysyłany jest tylko numer wersji w nagłówku zapytania). Wersja %@.", UpdateCheck.currentVersion))
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .fixedSize(horizontal: false, vertical: true)
                            Spacer()
                            Button(L("Sprawdź teraz")) {
                                Task { await model.checkForUpdates(userInitiated: true) }
                            }
                            .disabled(UpdateCheck.repository == nil)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                }
                GroupBox(L("Język")) {
                    VStack(alignment: .leading, spacing: 6) {
                        Picker("", selection: Binding(
                            get: { model.settings.language },
                            set: { value in Task { @MainActor in model.settings.language = value } }
                        )) {
                            Text(L("systemowy")).tag(AppLanguage.system)
                            Text("Polski").tag(AppLanguage.pl)
                            Text("English").tag(AppLanguage.en)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                        .frame(width: 300)
                        Text(L("Okno zmienia język od razu, a standardowe menu macOS (Plik, Edycja, Okno…) po ponownym uruchomieniu programu."))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: 560, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                }

                GroupBox(L("Konto Winlink")) {
                    VStack(alignment: .leading, spacing: 8) {
                        AccountSettings()
                        FieldRow(L("Sieć Hybrid")) {
                            Button(L("Stacje odbioru (MPS) i test echo…")) { model.showHybrid = true }
                                .disabled(!model.accountReady)
                            Text(model.settings.mps.joined(separator: ", "))
                                .foregroundColor(.secondary)
                        }
                        Divider()
                        FieldRow(L("Klucz API Winlink")) {
                            TextField(ChannelListRequest.builtInKey != nil
                                      ? L("wbudowany – wpisz, aby użyć własnego")
                                      : L("32 znaki, np. 0123456789ABCDEF0123456789ABCDEF"),
                                      text: $model.settings.winlinkAPIKey)
                                .textFieldStyle(.roundedBorder)
                                .font(.system(.body, design: .monospaced))
                                .frame(maxWidth: 340)
                        }
                        Text(ChannelListRequest.builtInKey != nil
                             ? L("Potrzebny tylko do zamawiania listy bramek przez radio. Ta kopia ma wbudowany klucz, więc pole możesz zostawić puste; wpisz własny tylko, aby go zastąpić. Lista bramek przez internet działa bez klucza.")
                             : L("Potrzebny tylko do zamawiania listy bramek przez radio. Klucze wydaje Winlink Development Team; lista bramek przez internet działa bez klucza."))
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                            .frame(maxWidth: 560, alignment: .leading)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                }

                GroupBox("Pat") {
                    VStack(alignment: .leading, spacing: 8) {
                        FieldRow(L("Program pat")) {
                            TextField(L("wbudowany w aplikację"), text: $model.settings.patPath)
                                .textFieldStyle(.roundedBorder)
                        }
                        if let environment = model.patEnvironment {
                            Text(L("Pat %@, znak %@, skrzynka: %@", environment.version, environment.mycall, environment.userPath))
                                .font(.caption)
                                .foregroundColor(.secondary)
                                .textSelection(.enabled)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                }

                GroupBox(L("Profil radia")) {
                    ProfileSettings()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(6)
                }

                GroupBox(L("Modem (XaraNext)")) {
                    ModemSettings()
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(6)
                }

                GroupBox(L("Radio (serwer CAT)")) {
                    VStack(alignment: .leading, spacing: 8) {
                        CATSettings()
                            // Zmiana sterowania CAT w trakcie sesji odcięłaby modemowi PTT.
                            .disabled(model.sessionActive || model.listening)
                        FieldRow(L("Stan radia")) {
                            Text(model.rigText)
                                .font(.system(.body, design: .monospaced))
                            Button(L("Odczytaj")) {
                                Task {
                                    await model.readRig()
                                    model.releaseCATIfIdle()
                                }
                            }
                            .disabled(model.sessionActive)
                        }
                        if let warning = model.rigWarning {
                            Text(warning)
                                .font(.caption)
                                .foregroundColor(.orange)
                                .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 560, alignment: .leading)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                }

                GroupBox(L("Diagnostyka")) {
                    VStack(alignment: .leading, spacing: 8) {
                        Toggle(L("Zapisuj raport, dziennik modemu i nagranie każdej sesji radiowej"), isOn: $model.settings.diagnostics)
                        Button(L("Pokaż folder z raportami")) { model.showDiagnosticsFolder() }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(6)
                }
            }
            .padding(16)
        }
    }
}

struct ModemSettings: View {
    @EnvironmentObject var model: AppModel

    private var modemDescription: String {
        guard let path = model.settings.resolvedXaraPath() else {
            return L("Nie znaleziono modemu. Zbuduj aplikację skryptem build-app.sh albo wpisz ścieżkę do programu xara.")
        }
        let origin: String
        if !model.settings.usesBundledXara {
            origin = L("wskazany ręcznie")
        } else if path == Settings.bundledXaraPath {
            origin = L("wbudowany")
        } else {
            origin = L("z katalogu ~/xaranext (brak wbudowanego)")
        }
        let version = model.modemVersion.map { ", " + $0 } ?? ""
        return "Modem: \(origin)\(version)"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldRow(L("Program modemu")) {
                TextField(L("wbudowany w aplikację"), text: $model.settings.xaraPath)
                    .textFieldStyle(.roundedBorder)
            }
            Text(modemDescription)
                .font(.caption)
                .foregroundColor(model.settings.resolvedXaraPath() == nil ? .orange : .secondary)
                .textSelection(.enabled)
                .fixedSize(horizontal: false, vertical: true)
            if model.settings.profile.kind == .hf, model.settings.profile.activeModem == .ardop {
                FieldRow(L("Pasmo ARDOP")) {
                    Picker("", selection: $model.settings.profile.ardopBandwidth) {
                        ForEach(ArdopCommand.bandwidths, id: \.self) { bw in
                            Text("\(bw)").tag(bw)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 220)
                }
            } else if model.settings.profile.kind == .hf {
                FieldRow(L("Pasmo modemu")) {
                    Picker("", selection: Binding(
                        get: { model.settings.bandwidth },
                        set: { value in Task { @MainActor in model.settings.bandwidth = value } }
                    )) {
                        Text("500").tag(500)
                        Text("2300").tag(2300)
                        Text("2750").tag(2750)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 220)
                }
            } else {
                FieldRow(L("Tryb FM")) {
                    Picker("", selection: Binding(
                        get: { model.settings.profile.fmWide },
                        set: { value in Task { @MainActor in model.settings.profile.fmWide = value } }
                    )) {
                        Text("narrow").tag(false)
                        Text("wide").tag(true)
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .frame(width: 220)
                }
            }
            FieldRow(L("Wejście audio")) {
                AudioDevicePicker(
                    devices: model.inputDevices,
                    selection: Binding(
                        get: { model.settings.captureDevice },
                        set: { value in Task { @MainActor in model.settings.captureDevice = value } }
                    )
                )
                Button {
                    model.refreshAudioDevices()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help(L("Odśwież listę urządzeń"))
            }
            FieldRow(L("Wyjście audio")) {
                AudioDevicePicker(
                    devices: model.outputDevices,
                    selection: Binding(
                        get: { model.settings.playbackDevice },
                        set: { value in Task { @MainActor in model.settings.playbackDevice = value } }
                    )
                )
            }
            Text(L("Wybierz urządzenie dźwiękowe radia (dla FT-710: „USB Audio Device”) na wejściu i na wyjściu."))
                .font(.caption)
                .foregroundColor(.secondary)
            Toggle(L("Wymuś AUHAL dla dźwięku modemu"), isOn: $model.settings.forceAUHALAudio)
            Text(L("Włącz, jeśli modem nie dostaje dźwięku z karty (w logu „audio loop stalled” albo „capture (no audio)”). Używa tej samej ścieżki dźwięku co ARDOP. Zmiana działa od następnego startu modemu."))
                .font(.caption)
                .foregroundColor(.secondary)
            FieldRow("PTT lead / tail") {
                TextField("ms", value: $model.settings.pttLeadMs, format: IntegerFormatStyle<Int>().grouping(.never))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 60)
                TextField("ms", value: $model.settings.pttTailMs, format: IntegerFormatStyle<Int>().grouping(.never))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 60)
                Text("ms")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            FieldRow(L("Wysterowanie")) {
                DriveLevelControl(monitor: model.monitor)
            }
            FieldRow(L("Bufor nadawania")) {
                TextField("ms", value: $model.settings.txBufferMs, format: IntegerFormatStyle<Int>().grouping(.never))
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 60)
                Text(L("ms (0 = domyślnie 40, zakres 30–500)"))
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            Text(L("Modem jest uruchamiany na czas połączenia i zatrzymywany po jego zakończeniu, więc zmiany obowiązują od następnej sesji."))
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        // Na prawdziwym widoku (EmptyView nie wywołuje onAppear ani task).
        .task(id: model.settings.xaraPath) {
            await model.checkModem()
        }
        .onAppear {
            model.refreshAudioDevices()
        }
    }
}

/// Lista urządzeń dźwiękowych. Zapamiętana nazwa, której teraz nie ma (np. odłączone radio),
/// zostaje na liście z dopiskiem, żeby nie zgubić ustawienia.
struct AudioDevicePicker: View {
    let devices: [AudioDevice]
    @Binding var selection: String

    var body: some View {
        let options = AudioSelection.options(devices.map(\.info))
        VStack(alignment: .leading, spacing: 4) {
            Picker("", selection: $selection) {
                if selection.isEmpty {
                    Text(L("wybierz urządzenie")).tag("")
                }
                ForEach(options, id: \.value) { option in
                    Text(option.label).tag(option.value)
                }
                if !selection.isEmpty, !options.contains(where: { $0.value == selection }) {
                    Text(L("%@ (niepodłączone)", selection)).tag(selection)
                }
            }
            .labelsHidden()
            .frame(maxWidth: 420)
            if case .ambiguous(let matches) = AudioSelection.resolve(selection, in: devices.map(\.info)) {
                Text(L("Nazwa „%@” pasuje do %ld urządzeń. Wybierz właściwe z listy.", selection, matches.count))
                    .font(.caption)
                    .foregroundColor(.orange)
            }
        }
    }
}

/// Wybór i edycja profilu radiowego.
struct ProfileSettings: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            FieldRow(L("Profil")) {
                ProfilePicker()
                    .frame(width: 220)
                Menu(L("Nowy")) {
                    Button(L("Radio HF (VARA HF)")) { model.addProfile(kind: .hf) }
                    Button(L("Radio FM (VARA FM)")) { model.addProfile(kind: .fm) }
                    Divider()
                    Button(L("Kopia bieżącego")) { model.duplicateProfile() }
                }
                .fixedSize()
                Button(L("Usuń")) { model.deleteActiveProfile() }
                    .disabled(model.settings.profiles.count < 2)
            }
            .disabled(model.sessionActive)
            FieldRow(L("Nazwa")) {
                TextField("", text: $model.settings.profile.name)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 220)
            }
            FieldRow(L("Rodzaj")) {
                Picker("", selection: Binding(
                    get: { model.settings.profile.kind },
                    set: { value in
                        Task { @MainActor in
                            model.settings.profile.kind = value
                            if !model.settings.profile.bands.contains(model.settings.band) {
                                model.settings.band = value == .hf ? "80m" : "2m"
                            }
                            model.stations = []
                        }
                    }
                )) {
                    Text("VARA HF").tag(RadioKind.hf)
                    Text("VARA FM").tag(RadioKind.fm)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 220)
            }
            if model.settings.profile.kind == .hf {
                FieldRow(L("Modem")) {
                    Picker("", selection: Binding(
                        get: { model.settings.profile.modem },
                        set: { value in Task { @MainActor in model.settings.profile.modem = value } }
                    )) {
                        ForEach(ModemKind.allCases) { kind in
                            Text(kind.title).tag(kind)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 220)
                }
                if model.settings.profile.modem == .ardop {
                    Text(L("ARDOP to darmowy, otwarty modem KF; łączy się z bramkami ARDOP (lista bramek pokazuje je osobno). Maclink używa ardopcf przeniesionego na macOS. PTT kluczuje Pat przez serwer CAT, a przy VOX radio samo. Wodospad ardopcf jest w zakładce Modem."))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 560, alignment: .leading)
                }
                if model.settings.profile.modem == .data2g {
                    Text(L("Data2G łączy się tylko z bramkami Data2G (kod usługi DATA2G, np. YO4CIL-5). Działa bez własnego okna; karty audio wybiera po nazwie, PTT przez serwer CAT albo VOX."))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 560, alignment: .leading)
                }
                if model.settings.profile.modem == .ion {
                    Text(L("ION-HF łączy się tylko z bramkami ION-HF (kod usługi IONHF, np. YO4CIL-6). Przy połączeniu otwiera własne, małe okno ze swoim wodospadem; ustawienia (radio, karty audio, PTT) Maclink przekazuje mu sam. To wersja alfa."))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 560, alignment: .leading)
                }
                if model.settings.profile.modem == .mercury {
                    Text(L("Mercury łączy się tylko z bramkami Mercury (kod usługi MERCURY, np. YO4CIL-3); lista bramek pokazuje je osobno. Wodospad i wskaźniki są dostępne tylko z XaraNext. PTT przez serwer CAT wymaga, by serwer obsługiwał pełny protokół rigctld (wbudowany Hamlib to zapewnia)."))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .frame(maxWidth: 560, alignment: .leading)
                }
            }
            FieldRow(L("Tryb radia")) {
                Picker("", selection: Binding(
                    get: { model.settings.profile.rigMode },
                    set: { value in Task { @MainActor in model.settings.profile.rigMode = value } }
                )) {
                    ForEach(RadioProfile.rigModes(for: model.settings.profile.kind), id: \.mode) { option in
                        Text(option.label).tag(option.mode)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 220)
            }
            if model.settings.profile.kind == .hf {
                FieldRow(L("Filtr odbiornika")) {
                    Picker("", selection: Binding(
                        get: { model.settings.profile.filterWidth },
                        set: { value in Task { @MainActor in model.settings.profile.filterWidth = value } }
                    )) {
                        Text(L("według pasma modemu")).tag(FilterWidth.auto)
                        Text(L("nie zmieniaj filtra")).tag(FilterWidth.keep)
                    }
                    .labelsHidden()
                    .frame(width: 220)
                }
                Text(L("Według pasma: dla modemu 500 Hz zwykły filtr radia, dla szerszych 3000 Hz. „Nie zmieniaj” zostawia filtr ustawiony w radiu; musi być szerszy niż pasmo modemu."))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 560, alignment: .leading)
            }
            if model.settings.profile.rigMode == "USB" {
                Text(L("W zwykłym USB radio może brać dźwięk także z mikrofonu: odłącz go albo wycisz, wyłącz kompresor i ustaw szeroki filtr nadawania. Sprawdź w instrukcji radia, czy wejście audio z tyłu (ACC/DATA) działa w USB."))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 560, alignment: .leading)
            }
            if model.settings.profile.kind == .fm {
                FieldRow(L("Kanał FM")) {
                    Toggle(L("Ustawiaj przesunięcie i subton (domyślnie simpleks)"), isOn: $model.settings.profile.setsFMChannel)
                }
                Text(L("Po strojeniu Maclink wysyła R None, U TONE 0, U TSQL 0, a dla stacji ustawionych jako przemiennik przesunięcie i subton (menu stacji: Przemiennik i subton…). Wyłącz, jeśli radio lub program CAT nie obsługuje tych poleceń."))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 560, alignment: .leading)
            }
            FieldRow(L("Zajęty kanał")) {
                Toggle(L("Łącz bez czekania na wolny kanał"), isOn: $model.settings.profile.ignoreBusy)
            }
            if model.settings.profile.ignoreBusy {
                Text(L("Używaj tylko wtedy, gdy modem bierze szum odbiornika za ruch na kanale i nie da się tego poprawić w radiu. Przed połączeniem sprawdź na wodospadzie, czy kanał jest naprawdę wolny."))
                    .font(.caption)
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 560, alignment: .leading)
            }
            FieldRow("PTT") {
                Picker("", selection: Binding(
                    get: { model.settings.profile.pttMethod },
                    set: { value in Task { @MainActor in model.settings.profile.pttMethod = value } }
                )) {
                    Text(L("przez serwer CAT")).tag(PTTMethod.cat)
                    Text("VOX").tag(PTTMethod.vox)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 220)
            }
            Text(model.settings.profile.pttMethod == .cat
                 ? L("Modem wysyła polecenie nadawania do serwera CAT; ten kluczuje radio po swojemu (np. linią RTS).")
                 : L("Radio przechodzi na nadawanie samo, gdy słyszy dźwięk z modemu. Włącz VOX w radiu."))
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Lista profili radiowych (w Ustawieniach i na pasku narzędzi).
struct ProfilePicker: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Picker(L("Radio"), selection: Binding(
            get: { model.settings.profile.id },
            set: { id in Task { @MainActor in model.selectProfile(id) } }
        )) {
            ForEach(model.settings.profiles) { profile in
                Text(profile.name).tag(profile.id)
            }
        }
        .labelsHidden()
        .pickerStyle(.menu)
        .disabled(model.sessionActive)
    }
}

/// Źródło sterowania CAT w profilu: zewnętrzny serwer albo wbudowany Hamlib.
struct CATSettings: View {
    @EnvironmentObject var model: AppModel
    @State private var choosingModel = false

    var body: some View {
        let profile = model.settings.profile
        VStack(alignment: .leading, spacing: 8) {
            FieldRow(L("Sterowanie")) {
                Picker("", selection: Binding(
                    get: { model.settings.profile.catSource },
                    set: { value in
                        Task { @MainActor in
                            model.stopCATServer()
                            model.settings.profile.catSource = value
                        }
                    }
                )) {
                    Text(L("Zewnętrzny serwer CAT")).tag(CATSource.external)
                    Text(L("Hamlib (wbudowany)")).tag(CATSource.hamlib)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 320)
            }
            .disabled(model.sessionActive)

            if profile.catSource == .external {
                FieldRow(L("Adres i port")) {
                    TextField("host", text: $model.settings.rigHost)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 160)
                    TextField("port", value: $model.settings.rigPort, format: IntegerFormatStyle<Int>().grouping(.never))
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 70)
                }
                Text(L("Serwer zgodny z Hamlib rigctld, np. CAT Share w FT-710 Control albo inny program sterujący radiem."))
                    .font(.caption)
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 560, alignment: .leading)
            } else {
                HamlibSettings(choosingModel: $choosingModel)
            }
        }
        .sheet(isPresented: $choosingModel) {
            RigModelPicker()
                .environmentObject(model)
        }
    }
}

/// Ustawienia rigctld dla profilu z wbudowanym Hamlib.
struct HamlibSettings: View {
    @EnvironmentObject var model: AppModel
    @Binding var choosingModel: Bool

    private static let speedOptions = HamlibConfig.speeds

    var body: some View {
        let config = model.settings.profile.hamlib
        VStack(alignment: .leading, spacing: 8) {
            FieldRow(L("Model radia")) {
                Text(config.model > 0 ? "\(config.modelName) (\(config.model))" : L("nie wybrano"))
                    .foregroundColor(config.model > 0 ? .primary : .orange)
                Button(L("Wybierz…")) { choosingModel = true }
            }
            FieldRow(L("Port szeregowy")) {
                Picker("", selection: Binding(
                    get: { model.settings.profile.hamlib.serialPort },
                    set: { value in Task { @MainActor in model.settings.profile.hamlib.serialPort = value } }
                )) {
                    if config.serialPort.isEmpty {
                        Text(L("wybierz port")).tag("")
                    }
                    ForEach(model.serialPorts, id: \.self) { port in
                        Text(port).tag(port)
                    }
                    if !config.serialPort.isEmpty, !model.serialPorts.contains(config.serialPort) {
                        Text(L("%@ (niepodłączone)", config.serialPort)).tag(config.serialPort)
                    }
                }
                .labelsHidden()
                .frame(maxWidth: 300)
                Button {
                    model.refreshSerialPorts()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .help(L("Odśwież listę portów"))
            }
            FieldRow(L("Prędkość")) {
                Picker("", selection: Binding(
                    get: { model.settings.profile.hamlib.serialSpeed },
                    set: { value in Task { @MainActor in model.settings.profile.hamlib.serialSpeed = value } }
                )) {
                    ForEach(Self.speedOptions, id: \.self) { speed in
                        Text(String(speed)).tag(speed)
                    }
                }
                .labelsHidden()
                .frame(width: 120)
            }
            if config.modelName.localizedCaseInsensitiveContains("icom") {
                FieldRow(L("Adres CI-V")) {
                    TextField(L("domyślny"), text: $model.settings.profile.hamlib.civAddress)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 80)
                    Text("hex")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            FieldRow(L("PTT w Hamlib")) {
                Picker("", selection: Binding(
                    get: { model.settings.profile.hamlib.ptt },
                    set: { value in Task { @MainActor in model.settings.profile.hamlib.ptt = value } }
                )) {
                    Text("CAT").tag(HamlibPTT.rig)
                    Text("RTS").tag(HamlibPTT.rts)
                    Text("DTR").tag(HamlibPTT.dtr)
                    Text(L("brak")).tag(HamlibPTT.none)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .frame(width: 260)
            }
            if config.ptt == .rts || config.ptt == .dtr {
                FieldRow(L("Port PTT")) {
                    TextField(L("ten sam co radio"), text: $model.settings.profile.hamlib.pttPort)
                        .textFieldStyle(.roundedBorder)
                        .frame(maxWidth: 300)
                }
            }
            if config.ptt == .none, model.settings.profile.pttMethod == .cat {
                Text(L("Bez PTT w Hamlib modem nie przełączy radia na nadawanie. Wybierz CAT, RTS albo DTR, albo ustaw w profilu PTT przez VOX."))
                    .font(.caption)
                    .foregroundColor(.orange)
                    .fixedSize(horizontal: false, vertical: true)
                    .frame(maxWidth: 560, alignment: .leading)
            }
            FieldRow(L("Parametry dodatkowe")) {
                TextField(L("np. serial_handshake=None"), text: $model.settings.profile.hamlib.extraConf)
                    .textFieldStyle(.roundedBorder)
                    .frame(maxWidth: 300)
            }
            Text(hamlibStatus)
                .font(.caption)
                .foregroundColor(Hamlib.rigctldPath() == nil ? .orange : .secondary)
                .fixedSize(horizontal: false, vertical: true)
            Text(L("Maclink uruchamia rigctld tylko na czas połączenia albo odczytu radia. W tym czasie port szeregowy nie może być zajęty przez inny program sterujący radiem."))
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onAppear { model.refreshSerialPorts() }
    }

    private var hamlibStatus: String {
        guard let path = Hamlib.rigctldPath() else {
            return L("Nie znaleziono programu rigctld (Hamlib).")
        }
        return Hamlib.isBundled
            ? L("Hamlib %@ wbudowany w aplikację", Hamlib.bundledVersion)
            : L("Hamlib z systemu: %@", path)
    }
}

/// Wybór modelu radia z listy Hamlib, z wyszukiwaniem i możliwością wpisania numeru.
struct RigModelPicker: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var selection: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(L("Model radia (Hamlib)"))
                .font(.headline)
            TextField(L("Szukaj, np. IC-7300, FT-991 albo numer modelu"), text: $query)
                .textFieldStyle(.roundedBorder)
            List(filtered, selection: $selection) { rig in
                HStack {
                    Text(rig.displayName)
                    Spacer()
                    Text(rig.status)
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(String(rig.id))
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                        .frame(width: 50, alignment: .trailing)
                }
            }
            .frame(minHeight: 320)
            Text(sourceText)
                .font(.caption)
                .foregroundColor(model.rigModelsFromRigctld ? .secondary : .orange)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button(L("Anuluj")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(L("Wybierz")) { choose() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(chosen == nil)
            }
        }
        .padding(16)
        .frame(width: 540, height: 500)
        .task {
            await model.loadRigModels()
            selection = model.settings.profile.hamlib.model > 0 ? model.settings.profile.hamlib.model : nil
        }
    }

    private var sourceText: String {
        if model.rigModels.isEmpty { return L("Wczytywanie listy modeli…") }
        if model.rigModelsFromRigctld {
            return L("%ld modeli z rigctld.", model.rigModels.count)
        }
        return L("Wbudowana lista %ld modeli (Hamlib %@). rigctld nie podał listy – szczegóły w logu.", model.rigModels.count, Hamlib.bundledVersion)
    }

    private var filtered: [RigModel] {
        model.rigModels.filter { $0.matches(query) }
    }

    /// Zaznaczony model albo – gdy wpisano sam numer spoza listy – model o tym numerze.
    private var chosen: RigModel? {
        if let id = selection, let rig = model.rigModels.first(where: { $0.id == id }) {
            return rig
        }
        let text = query.trimmingCharacters(in: .whitespaces)
        if let number = Int(text), number > 0, filtered.isEmpty {
            return RigModel(id: number, manufacturer: "Hamlib", name: L("model %ld", number), status: "")
        }
        return nil
    }

    @MainActor
    private func choose() {
        guard let rig = chosen else { return }
        model.stopCATServer()
        model.settings.profile.hamlib.model = rig.id
        model.settings.profile.hamlib.modelName = rig.displayName
        dismiss()
    }
}

/// Wybór profilu na pasku narzędzi: zawsze z nazwą profilu, nie tylko ikoną.
/// (Picker na pasku narzędzi macOS potrafi zwinąć się do samych strzałek.)
struct ToolbarProfileMenu: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        Menu {
            ForEach(model.settings.profiles) { profile in
                Button {
                    model.selectProfile(profile.id)
                } label: {
                    if profile.id == model.settings.profile.id {
                        Label(profile.name, systemImage: "checkmark")
                    } else {
                        Text(profile.name)
                    }
                }
            }
        } label: {
            Label(model.settings.profile.name, systemImage: "radio")
                .labelStyle(.titleAndIcon)
        }
        .fixedSize()
        .disabled(model.sessionActive)
        .help(L("Profil radia"))
    }
}
