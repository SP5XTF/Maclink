import SwiftUI

/// Sieć Hybrid: stacje odbioru poczty radio-only (MPS) i test echo.
struct HybridView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss

    /// Wybrane stacje, jeszcze niezapisane; nil = bez zmian względem systemu Winlink.
    @State private var edited: [String]?
    @State private var query = ""
    @State private var echoStation = ""
    @State private var mpsMessage: String?
    @State private var mpsFailed = false
    @State private var echoMessage: String?
    @State private var echoFailed = false

    private var selection: [String] { edited ?? model.settings.mps }
    private var hasChanges: Bool { Set(selection) != Set(model.settings.mps) }

    private var typedCall: String { query.trimmingCharacters(in: .whitespaces).uppercased() }

    private var visible: [HybridStation] {
        let distances = knownDistances
        return model.hybridStations
            .filter { typedCall.isEmpty || $0.callsign.contains(typedCall) }
            .sorted {
                let a = distances[$0.callsign] ?? Int.max
                let b = distances[$1.callsign] ?? Int.max
                return a == b ? $0.callsign < $1.callsign : a < b
            }
    }

    /// Odległości bramek, które są na bieżącej liście stacji RMS.
    private var knownDistances: [String: Int] {
        var result = [String: Int]()
        for station in model.stations {
            // Na liście stacji RMS znak bywa z SSID (SR5WLK-10), a na liście Hybrid bez.
            let call = station.callsign.uppercased().split(separator: "-").first.map(String.init) ?? ""
            if let km = station.distanceKm { result[call] = km }
        }
        return result
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(L("Sieć Hybrid (radio-only)"))
                .font(.title2.bold())
            if !P2P.radioOnlyAllowed(callsign: model.settings.callsign) {
                Text(L("Radio-only wymaga znaku bez SSID (np. SP5XTF, nie SP5XTF-7)."))
                    .foregroundColor(.orange)
            }
            GroupBox(L("Moje stacje odbioru (MPS)")) {
                pickupStations
                    .padding(6)
            }
            GroupBox(L("Test echo")) {
                echo
                    .padding(6)
            }
            HStack {
                if model.hybridBusy {
                    ProgressView().controlSize(.small)
                }
                Spacer()
                Button(L("Zamknij")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
            }
        }
        .padding(20)
        .frame(width: 640, height: 640)
        .task {
            echoStation = model.settings.mps.first ?? ""
            await refresh()
            if echoStation.isEmpty { echoStation = model.settings.mps.first ?? "" }
        }
    }

    private func caption(_ text: String) -> some View {
        Text(text)
            .font(.caption)
            .foregroundColor(.secondary)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func refresh() async {
        let failure = await model.refreshHybrid()
        mpsMessage = failure
        mpsFailed = failure != nil
    }

    // MARK: - MPS

    private var pickupStations: some View {
        let distances = knownDistances
        return VStack(alignment: .leading, spacing: 8) {
            caption(L("Poczta wysłana do Ciebie w sieci Hybrid czeka w tych bramkach. Wybierz 2 (najwyżej 3), z którymi na pewno masz łączność. Zapis wymaga internetu, a bramki poznają go w ciągu około doby, więc zrób to zawczasu."))
            HStack(spacing: 8) {
                if selection.isEmpty {
                    Text(L("nie wybrano")).foregroundColor(.secondary)
                }
                ForEach(selection, id: \.self) { call in
                    Button {
                        edited = selection.filter { $0 != call }
                    } label: {
                        Label(call, systemImage: "xmark.circle.fill")
                    }
                    .help(L("Usuń %@ z MPS", call))
                }
                Spacer()
                Button(L("Odczytaj")) {
                    edited = nil
                    Task { await refresh() }
                }
                Button(L("Zapisz w Winlink")) { save() }
                    .buttonStyle(.borderedProminent)
                    .disabled(!hasChanges)
            }
            .disabled(model.hybridBusy)
            HStack {
                TextField(L("Szukaj albo wpisz znak bramki"), text: $query)
                    .textFieldStyle(.roundedBorder)
                Button(L("Dodaj")) { add(typedCall) }
                    .disabled(!canAdd(typedCall) || !P2P.isValidCallsign(typedCall))
            }
            List(visible) { station in
                HStack {
                    Text(station.callsign).font(.system(.body, design: .monospaced))
                    Text(station.forwarding.title).foregroundColor(.secondary)
                    Spacer()
                    if let km = distances[station.callsign] {
                        Text("\(km) km").foregroundColor(.secondary).monospacedDigit()
                    }
                    Button(L("Dodaj")) { add(station.callsign) }
                        .disabled(!canAdd(station.callsign))
                }
            }
            .frame(minHeight: 100)
            if let mpsMessage {
                Text(mpsMessage)
                    .font(.callout)
                    .foregroundColor(mpsFailed ? .red : .green)
                    .lineLimit(3)
                    .textSelection(.enabled)
            } else if let changed = model.settings.mpsChanged {
                caption(L("Ostatnia zmiana: %@", MailMessage.displayFormatter.string(from: changed)))
            }
        }
    }

    private func canAdd(_ call: String) -> Bool {
        !model.hybridBusy && selection.count < MPS.limit && !selection.contains(call)
    }

    private func add(_ call: String) {
        edited = MPS.normalized(selection + [call])
        query = ""
    }

    private func save() {
        let wanted = selection
        Task {
            let failure = await model.saveMPS(wanted)
            mpsFailed = failure != nil
            mpsMessage = failure ?? L("Zapisano. Bramki Hybrid poznają zmianę w ciągu około doby.")
            if failure == nil { edited = nil }
            if echoStation.isEmpty { echoStation = model.settings.mps.first ?? "" }
        }
    }

    // MARK: - Echo

    private var echo: some View {
        VStack(alignment: .leading, spacing: 8) {
            caption(L("Maclink przygotuje wiadomość „/ping/” do wybranej bramki Hybrid. Połącz się potem radio-only z dowolną bramką Hybrid, a po pewnym czasie jeszcze raz ze swoją stacją MPS: odpowiedź „Echo from…” trafi do Odebranych. Sesja radio-only wysyła też wszystko inne, co czeka w „Do wysłania”."))
            HStack {
                TextField(L("Znak bramki Hybrid"), text: $echoStation)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 180)
                Button(L("Przygotuj test echo")) { prepareEcho() }
                    .disabled(model.sessionActive || !P2P.isValidCallsign(echoStation))
                Spacer()
            }
            if model.settings.mps.isEmpty {
                Text(L("Bez zapisanych MPS odpowiedź nie ma dokąd wrócić."))
                    .font(.caption)
                    .foregroundColor(.orange)
            }
            if let echoMessage {
                Text(echoMessage)
                    .font(.callout)
                    .foregroundColor(echoFailed ? .red : .green)
                    .lineLimit(3)
            }
            ForEach(model.echoTests.prefix(4)) { test in
                HStack {
                    Text(test.station).font(.system(.callout, design: .monospaced))
                    Text(test.date.map { MailMessage.displayFormatter.string(from: $0) } ?? "")
                        .foregroundColor(.secondary)
                    Spacer()
                    Text(describe(test.state))
                }
                .font(.callout)
            }
        }
    }

    private func describe(_ state: EchoTest.Entry.State) -> String {
        switch state {
        case .waiting: return L("czeka na sesję radio-only")
        case .sent: return L("wysłany, bez odpowiedzi")
        case .returned(let date):
            return L("echo wróciło %@", date.map { MailMessage.displayFormatter.string(from: $0) } ?? "")
        }
    }

    private func prepareEcho() {
        Task {
            let failure = await model.prepareEchoTest(station: echoStation)
            echoFailed = failure != nil
            echoMessage = failure ?? L("Test czeka w „Do wysłania”. Połącz się radio-only z bramką Hybrid.")
        }
    }
}
