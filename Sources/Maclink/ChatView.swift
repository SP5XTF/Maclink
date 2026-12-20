import SwiftUI

/// Zakładka „Czat”: rozmowa na klawiaturze przez VARA (stacja–stacja).
struct ChatView: View {
    @EnvironmentObject var model: AppModel
    @AppStorage("Maclink.chatKHz") private var chatKHz = ""
    @AppStorage("Maclink.chatCall") private var callText = ""
    @State private var draft = ""
    @State private var shownPeer: String?
    @FocusState private var inputFocused: Bool

    var body: some View {
        VStack(spacing: 0) {
            controls
                .padding(12)
            Divider()
            HStack(spacing: 0) {
                peerList
                    .frame(width: 150)
                Divider()
                VStack(spacing: 0) {
                    transcript
                    Divider()
                    inputBar
                        .padding(10)
                }
            }
        }
        .onChange(of: model.chatPeer) { peer in
            if let peer { shownPeer = peer }
        }
    }

    // MARK: - Górny pasek

    private var controls: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(L("Czat")).font(.headline)
                Text(model.settings.profile.name + " · " + model.settings.profile.modemDescription)
                    .foregroundColor(.secondary)
                Spacer()
                Text(statusText)
                    .font(.callout)
                    .foregroundColor(model.chatPeer != nil ? .green : .secondary)
                    .lineLimit(1)
            }
            HStack(spacing: 10) {
                if model.chatActive {
                    Button(L("Wyłącz czat")) { model.stopChat() }
                        .tint(.red)
                } else {
                    Text(L("VFO (dial) kHz"))
                    TextField(L("puste = bez zmiany"), text: $chatKHz)
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 130)
                    Button(L("Włącz czat")) {
                        model.startChat(dialHz: chatKHz.isEmpty ? nil : P2P.parseKHz(chatKHz))
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(model.sessionActive || model.p2pListening || (!chatKHz.isEmpty && P2P.parseKHz(chatKHz) == nil))
                }
                Divider().frame(height: 18)
                Text(L("Znak"))
                TextField("SP5ABC", text: $callText)
                    .textFieldStyle(.roundedBorder)
                    .frame(width: 110)
                    .onSubmit(call)
                if model.chatPeer != nil {
                    Button(L("Rozłącz")) { model.chatHangUp() }
                } else {
                    Button(L("Wołaj"), action: call)
                        .disabled(model.chatState != .listening || !P2P.isValidCallsign(callText))
                }
                if model.chatBuffer > 0 {
                    Text(L("w kolejce: %ld B", model.chatBuffer))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
        }
    }

    private var statusText: String {
        switch model.chatState {
        case .off: return model.chatStatus.isEmpty ? L("Czat wyłączony") : model.chatStatus
        case .connected(let peer): return L("Połączono z %@", peer)
        case .calling(let peer): return L("Wołam %@…", peer)
        default: return model.chatStatus
        }
    }

    private func call() {
        model.chatCall(callText)
        shownPeer = callText.trimmingCharacters(in: .whitespaces).uppercased()
    }

    // MARK: - Lista rozmów

    private var peerList: some View {
        List(selection: $shownPeer) {
            Section(L("Rozmowy")) {
                ForEach(model.chatPeers, id: \.self) { peer in
                    HStack {
                        Text(peer)
                        Spacer()
                        if peer == model.chatPeer {
                            Circle().fill(Color.green).frame(width: 7, height: 7)
                        }
                    }
                    .tag(peer)
                    .contextMenu {
                        Button(L("Wołaj %@", peer)) {
                            callText = peer
                            call()
                        }
                        .disabled(model.chatState != .listening)
                        Button(L("Usuń rozmowę"), role: .destructive) {
                            model.clearChat(peer: peer)
                            if shownPeer == peer { shownPeer = nil }
                        }
                    }
                }
            }
        }
        .listStyle(.sidebar)
    }

    // MARK: - Rozmowa

    private var lines: [ChatLine] {
        guard let peer = shownPeer ?? model.chatPeer ?? model.chatPeers.first else { return [] }
        return model.chatLines.filter { $0.peer == peer }
    }

    private var transcript: some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 6) {
                    if lines.isEmpty {
                        Text(L("Włącz czat, wpisz znak drugiej stacji i kliknij „Wołaj”. Druga stacja też musi mieć włączony czat (Maclink) albo terminal VARA, na tej samej częstotliwości i w tym samym modemie. Nasłuch działa cały czas, więc ktoś może zawołać Ciebie."))
                            .foregroundColor(.secondary)
                            .padding()
                    }
                    ForEach(lines) { line in
                        ChatBubble(line: line, mycall: model.settings.callsign.uppercased())
                            .id(line.id)
                    }
                }
                .padding(12)
            }
            .onChange(of: model.chatLines.count) { _ in
                if let last = lines.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
            }
            .onAppear {
                if let last = lines.last { proxy.scrollTo(last.id, anchor: .bottom) }
            }
        }
    }

    private var inputBar: some View {
        HStack(spacing: 8) {
            TextField(model.chatPeer == nil ? L("Najpierw połącz się ze stacją") : L("Wiadomość…"), text: $draft, axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)
                .focused($inputFocused)
                .disabled(model.chatPeer == nil)
                .onSubmit(send)
            Button(L("Wyślij"), action: send)
                .keyboardShortcut(.return, modifiers: [.command])
                .disabled(model.chatPeer == nil || draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }

    private func send() {
        model.chatSend(draft)
        draft = ""
        inputFocused = true
    }
}

/// Dymek rozmowy: moje po prawej, drugiej stacji po lewej, komunikaty na środku.
struct ChatBubble: View {
    let line: ChatLine
    let mycall: String

    private static let time: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }()

    var body: some View {
        switch line.kind {
        case .system:
            HStack {
                Spacer()
                Text(Self.time.string(from: line.date) + " · " + line.text)
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
            }
        case .sent, .received:
            let mine = line.kind == .sent
            HStack(alignment: .bottom) {
                if mine { Spacer(minLength: 60) }
                VStack(alignment: mine ? .trailing : .leading, spacing: 2) {
                    Text(line.text)
                        .textSelection(.enabled)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(mine ? Color.accentColor.opacity(0.85) : Color.secondary.opacity(0.2))
                        .foregroundColor(mine ? .white : .primary)
                        .clipShape(RoundedRectangle(cornerRadius: 10))
                    Text((mine ? mycall : line.peer) + " · " + Self.time.string(from: line.date))
                        .font(.caption2)
                        .foregroundColor(.secondary)
                }
                if !mine { Spacer(minLength: 60) }
            }
        }
    }
}
