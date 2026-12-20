import SwiftUI

/// Zakładka „P2P”: połączenie bezpośrednio z inną stacją i nasłuch połączeń przychodzących.
struct P2PView: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("Maclink.p2pCall") private var peerCall = ""
    @AppStorage("Maclink.p2pKHz") private var peerKHz = ""
    @AppStorage("Maclink.p2pListenKHz") private var listenKHz = ""

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(L("Peer-to-peer (P2P)"))
                        .font(.headline)
                    Text(L("Poczta bezpośrednio między dwiema stacjami przez radio, bez bramki i bez internetu. Druga stacja musi mieć włączony nasłuch P2P (Maclink, Pat, Winlink Express), na tej samej częstotliwości i w tym samym modemie."))
                        .font(.callout)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Divider()

                // Połączenie wychodzące
                VStack(alignment: .leading, spacing: 10) {
                    Text(L("Połącz z inną stacją")).font(.subheadline.weight(.semibold))
                    HStack(spacing: 10) {
                        Text(L("Znak")).frame(width: 110, alignment: .leading)
                        TextField("SP5ABC", text: $peerCall)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 140)
                    }
                    HStack(spacing: 10) {
                        Text(L("VFO (dial) kHz")).frame(width: 110, alignment: .leading)
                        TextField(model.settings.profile.kind == .hf ? "7105.00" : "145325.00", text: $peerKHz)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 140)
                        Text(model.settings.profile.name + " · " + model.settings.profile.modemDescription)
                            .foregroundColor(.secondary)
                    }
                    HStack(spacing: 12) {
                        Button(L("Połącz P2P")) {
                            guard let hz = P2P.parseKHz(peerKHz) else { return }
                            model.connect(to: model.p2pStation(callsign: peerCall, dialHz: hz), mode: .p2p)
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(model.sessionActive || !P2P.isValidCallsign(peerCall) || P2P.parseKHz(peerKHz) == nil)
                        if model.sessionActive {
                            Button(L("Rozłącz")) { model.cancelSession() }
                        }
                        Text(outboxInfo)
                            .font(.callout)
                            .foregroundColor(.secondary)
                    }
                    if !peerKHz.isEmpty, P2P.parseKHz(peerKHz) == nil {
                        Text(L("Podaj częstotliwość w kHz, np. 7105.00 albo 145325.00."))
                            .font(.caption).foregroundColor(.red)
                    }
                    Text(L("Przy połączeniu P2P Pat wysyła tylko wiadomości zaadresowane wyłącznie do tej stacji (pole „Do” = jej znak, bez innych adresatów). Odbierasz to, co druga stacja ma dla Ciebie."))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Divider()

                // Nasłuch
                VStack(alignment: .leading, spacing: 10) {
                    Text(L("Nasłuch połączeń przychodzących")).font(.subheadline.weight(.semibold))
                    HStack(spacing: 10) {
                        Text(L("VFO (dial) kHz")).frame(width: 110, alignment: .leading)
                        TextField(L("puste = bez zmiany"), text: $listenKHz)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 140)
                            .disabled(model.p2pListening)
                    }
                    HStack(spacing: 12) {
                        if model.p2pListening {
                            Button(L("Wyłącz nasłuch")) { model.stopP2PListen() }
                                .buttonStyle(.borderedProminent)
                                .tint(.red)
                            ProgressView().controlSize(.small)
                        } else {
                            Button(L("Włącz nasłuch P2P")) {
                                model.startP2PListen(dialHz: listenKHz.isEmpty ? nil : P2P.parseKHz(listenKHz))
                            }
                            .buttonStyle(.borderedProminent)
                            .disabled(model.sessionActive || (!listenKHz.isEmpty && P2P.parseKHz(listenKHz) == nil))
                        }
                        Text(model.p2pStatus.isEmpty ? L("Nasłuch wyłączony") : model.p2pStatus)
                            .font(.callout)
                            .lineLimit(2)
                    }
                    Text(L("W czasie nasłuchu modem pracuje cały czas, a radio może nadawać, gdy ktoś się połączy. Ręczne połączenie z bramką wyłącza nasłuch na swój czas i potem go przywraca; połączenia cykliczne są w czasie nasłuchu pomijane. Odebrane wiadomości trafiają do „Odebrane”, a sesje do historii połączeń."))
                        .font(.caption)
                        .foregroundColor(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(16)
            .frame(maxWidth: 760, alignment: .leading)
        }
    }

    private var outboxInfo: String {
        let call = peerCall.trimmingCharacters(in: .whitespaces).uppercased()
        guard P2P.isValidCallsign(call) else { return "" }
        let count = model.messages(in: .outbox).filter { message in
            message.to.count == 1 && message.cc.isEmpty && message.to[0].uppercased() == call
        }.count
        return L("W „Do wysłania” dla %@: %ld", call, count)
    }
}
