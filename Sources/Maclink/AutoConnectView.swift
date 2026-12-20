import SwiftUI

/// Zakładka „Połączenia cykliczne”: harmonogram i stacje, z którymi Maclink łączy się sam.
struct AutoConnectView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(alignment: .leading, spacing: 12) {
                Text(L("Połączenia cykliczne"))
                    .font(.headline)

                HStack(spacing: 16) {
                    Toggle(L("Łącz cyklicznie"), isOn: $model.settings.autoConnect.enabled)
                        .toggleStyle(.switch)
                    Picker(L("Odstęp"), selection: $model.settings.autoConnect.intervalMinutes) {
                        ForEach(AutoConnectSettings.intervals, id: \.self) { minutes in
                            Text(AutoConnectSettings.intervalTitle(minutes)).tag(minutes)
                        }
                    }
                    .frame(width: 180)
                    Toggle(L("tylko gdy jest poczta do wysłania"), isOn: $model.settings.autoConnect.onlyWithOutbox)
                }

                Grid(alignment: .leading, horizontalSpacing: 10, verticalSpacing: 4) {
                    GridRow {
                        Text(L("Następne połączenie:")).foregroundColor(.secondary)
                        Text(nextText).monospacedDigit()
                    }
                    GridRow {
                        Text(L("Ostatnie:")).foregroundColor(.secondary)
                        Text(model.autoConnectLast ?? "—")
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .font(.callout)
            }
            .padding(14)

            Divider()

            Text(L("Stacje (z listy Ulubione, łączone po kolei, aż któraś odpowie)"))
                .font(.subheadline)
                .foregroundColor(.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)

            if model.favorites.isEmpty {
                VStack(spacing: 8) {
                    Image(systemName: "star")
                        .font(.largeTitle)
                        .foregroundColor(.secondary)
                    Text(L("Najpierw dodaj stacje do Ulubionych (gwiazdka w zakładce Stacje RMS)."))
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List {
                    ForEach(model.favorites) { fav in
                        HStack(spacing: 12) {
                            Toggle("", isOn: Binding(
                                get: { model.isAutoConnectTarget(fav) },
                                set: { model.setAutoConnectTarget(fav, $0) }))
                                .toggleStyle(.checkbox)
                                .labelsHidden()
                            Text(fav.callsign)
                                .fontWeight(.medium)
                                .frame(width: 110, alignment: .leading)
                            Text(fav.kind == .hf ? "VARA HF" : "VARA FM")
                                .frame(width: 80, alignment: .leading)
                            Text(Station.formatKHz(fav.dialHz) + " kHz")
                                .monospacedDigit()
                                .frame(width: 120, alignment: .trailing)
                            Text(model.profile(for: fav.kind, preferred: fav.profileID)?.name ?? "—")
                                .foregroundColor(.secondary)
                            Spacer()
                        }
                        .padding(.vertical, 2)
                    }
                }
                .listStyle(.inset(alternatesRowBackgrounds: true))
            }

            Divider()
            Text(L("Maclink łączy się w stałych terminach liczonych od północy (co 30 min: o :00 i :30). Termin w czasie trwającej sesji jest pomijany. Gdy połączenia cykliczne są włączone, Mac nie zasypia sam (ekran może się wyłączyć); radio musi być włączone. To nadawanie automatyczne: kanał jest sprawdzany jak przy zwykłym połączeniu, chyba że profil ma włączone „Łącz bez czekania na wolny kanał”."))
                .font(.caption)
                .foregroundColor(.secondary)
                .lineLimit(4)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
        }
    }

    private var nextText: String {
        guard model.settings.autoConnect.enabled else { return L("wyłączone") }
        guard let next = model.autoConnectNext else { return L("zaznacz co najmniej jedną stację") }
        return AppModel.shortTime(next)
    }
}
