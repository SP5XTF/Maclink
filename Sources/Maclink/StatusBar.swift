import SwiftUI

// MARK: - Pasek stanu

/// Lampka z podpisem; zapalona ma też kolorowe tło, żeby była widoczna z daleka.
struct Lamp: View {
    let label: String
    let isOn: Bool
    let color: Color

    var body: some View {
        HStack(spacing: 6) {
            Circle()
                .fill(isOn ? color : Color.gray.opacity(0.3))
                .frame(width: 13, height: 13)
            Text(label)
                .font(.system(size: 14, weight: .medium))
        }
        .padding(.horizontal, 7)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 6).fill(isOn ? color.opacity(0.3) : Color.clear))
        .fixedSize()
    }
}

struct StatusBar: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        HStack(spacing: 12) {
            if model.sessionActive {
                ProgressView().controlSize(.mini)
            }
            if model.sessionActive, model.link.isConnected {
                LinkSummary(link: model.link)
                    .layoutPriority(1)
            } else {
                Text(model.sessionStatus)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            Spacer(minLength: 8)
            if model.chatActive {
                Label(model.chatPeer.map { L("Czat: %@", $0) } ?? L("Czat: nasłuch"), systemImage: "bubble.left.and.bubble.right")
                    .foregroundColor(model.chatPeer == nil ? .secondary : .green)
                    .fixedSize()
            }
            if model.p2pListening {
                Label(model.p2pPeer.map { "P2P: " + $0 } ?? L("P2P: nasłuch"), systemImage: "person.line.dotted.person")
                    .foregroundColor(model.p2pPeer == nil ? .secondary : .green)
                    .fixedSize()
            }
            if let next = model.autoConnectNext, !model.sessionActive {
                Label(AppModel.shortTime(next), systemImage: "timer")
                    .monospacedDigit()
                    .foregroundColor(.secondary)
                    .help(L("Następne połączenie cykliczne"))
                    .fixedSize()
            }
            if model.xaraRunning {
                Lamp(label: "PTT", isOn: model.modem.ptt, color: .red)
                Lamp(label: L("zajęty"), isOn: model.modem.busy, color: .yellow)
                Lamp(label: L("połączono"), isOn: model.modem.connected, color: .green)
                if let sn = model.modem.lastSN {
                    Text(String(format: "S/N %.1f dB", sn))
                        .monospacedDigit()
                        .fixedSize()
                }
            }
            Text(model.settings.profile.name + " · " + model.rigText)
                .font(.caption)
                .monospacedDigit()
                .foregroundColor(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .font(.callout)
        .padding(.horizontal, 12)
        .padding(.vertical, 5)
    }
}

/// Przebieg aktywnego połączenia w pasku stanu (jedna linia).
struct LinkSummary: View {
    let link: LinkStats

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { _ in
            HStack(spacing: 10) {
                Text(link.peer ?? L("Połączono"))
                    .bold()
                    .fixedSize()
                if let duration = link.duration {
                    Text(LinkStats.clock(duration))
                        .monospacedDigit()
                        .fixedSize()
                }
                if let speed = link.speedText {
                    Text((link.bitrateIsTX ? "⇡ " : "⇣ ") + speed)
                        .monospacedDigit()
                        .fixedSize()
                        .help(link.bitrateIsTX ? L("Prędkość modemu przy nadawaniu (P = poziom)") : L("Prędkość modemu przy odbiorze (P = poziom)"))
                }
                Text(link.trafficText)
                    .monospacedDigit()
                    .fixedSize()
                    .help(L("Dane wysłane ↑ i odebrane ↓ w tym połączeniu"))
                if let transfer = link.transferText {
                    Text(transfer)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .foregroundColor(.secondary)
                }
            }
        }
    }
}
