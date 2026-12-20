import AppKit
import Foundation
import Network

/// Jedna pozycja rozmowy.
struct ChatLine: Codable, Identifiable, Equatable {
    enum Kind: String, Codable { case sent, received, system }

    var id = UUID()
    var date: Date
    var peer: String
    var kind: Kind
    var text: String
}

/// Czysty tekst przez łącze VARA: każda wiadomość to wiersz zakończony CR, w UTF-8.
/// Tak samo pracują proste terminale VARA, więc da się też rozmawiać z nimi.
enum ChatText {
    /// Dane do wysłania dla jednej wiadomości (wiele wierszy → kilka wierszy CR).
    static func frame(_ text: String) -> Data {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map { String($0) }
        return Data((lines.joined(separator: "\r") + "\r").utf8)
    }

    /// Znak drugiej stacji z „CONNECTED A B [pasmo]”: ten z dwóch, który nie jest nasz.
    static func peer(fromConnected line: String, mycall: String) -> String? {
        let parts = line.replacingOccurrences(of: "< ", with: "")
            .split(separator: " ").map(String.init)
        guard parts.count >= 3, parts[0] == "CONNECTED" else { return nil }
        let me = mycall.uppercased()
        let base = me.split(separator: "-").first.map(String.init) ?? me
        let a = parts[1].uppercased(), b = parts[2].uppercased()
        if a == me || a == base || a.hasPrefix(base + "-") { return b }
        return a
    }
}

/// Składanie wierszy z danych odebranych kawałkami (VARA dzieli tekst dowolnie).
struct ChatReceiveBuffer {
    private var pending = Data()

    mutating func feed(_ data: Data) -> [String] {
        pending.append(data)
        var lines = [String]()
        while let end = pending.firstIndex(where: { $0 == 0x0D || $0 == 0x0A }) {
            let chunk = pending[pending.startIndex..<end]
            pending = Data(pending[pending.index(after: end)...])
            let text = String(decoding: chunk, as: UTF8.self)
            if !text.trimmingCharacters(in: .whitespaces).isEmpty {
                lines.append(text)
            }
        }
        return lines
    }

    /// Resztę bez końca wiersza oddajemy po chwili ciszy (np. terminal bez CR).
    mutating func flush() -> String? {
        guard !pending.isEmpty else { return nil }
        let text = String(decoding: pending, as: UTF8.self)
        pending = Data()
        return text.trimmingCharacters(in: .whitespaces).isEmpty ? nil : text
    }
}

/// Połączenie z interfejsem modemu w stylu VARA: port poleceń (wiersze z CR) i port danych.
final class VaraHostClient {
    private let queue = DispatchQueue(label: "maclink.chat.vara")
    private var command: NWConnection?
    private var data: NWConnection?
    private var commandBuffer = HostLineBuffer()

    var onCommandLine: ((String) -> Void)?
    var onData: ((Data) -> Void)?
    var onClosed: (() -> Void)?

    func open(commandPort: UInt16, dataPort: UInt16) {
        command = connect(port: commandPort) { [weak self] chunk in
            guard let self else { return }
            let lines = self.commandBuffer.feed(chunk)
            DispatchQueue.main.async { lines.forEach { self.onCommandLine?($0) } }
        }
        data = connect(port: dataPort) { [weak self] chunk in
            DispatchQueue.main.async { self?.onData?(chunk) }
        }
    }

    private func connect(port: UInt16, receive: @escaping (Data) -> Void) -> NWConnection {
        let connection = NWConnection(host: "127.0.0.1", port: NWEndpoint.Port(rawValue: port)!, using: .tcp)
        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .failed, .cancelled:
                DispatchQueue.main.async { self?.onClosed?() }
            default:
                break
            }
        }
        func loop() {
            connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { chunk, _, done, error in
                if let chunk, !chunk.isEmpty { receive(chunk) }
                if done || error != nil {
                    connection.cancel()
                } else {
                    loop()
                }
            }
        }
        connection.start(queue: queue)
        loop()
        return connection
    }

    func send(command text: String) {
        command?.send(content: Data((text + "\r").utf8), completion: .contentProcessed { _ in })
    }

    func send(data payload: Data) {
        data?.send(content: payload, completion: .contentProcessed { _ in })
    }

    func close() {
        onClosed = nil
        command?.cancel()
        data?.cancel()
        command = nil
        data = nil
    }
}

/// Stan czatu.
enum ChatState: Equatable {
    case off
    case starting
    case listening
    case calling(String)
    case connected(String)
    case stopping
}

extension AppModel {
    var chatActive: Bool { chatState != .off }

    var chatPeer: String? {
        switch chatState {
        case .calling(let p), .connected(let p): return p
        default: return nil
        }
    }

    // MARK: - Start i stop

    /// Włącza czat: radio na częstotliwości (opcjonalnie), modem z nasłuchem połączeń.
    func startChat(dialHz: Int?) {
        guard chatState == .off, !sessionActive, !p2pListening else { return }
        guard settings.profile.activeModem.usesVaraHost else {
            chatStatus = L("Czat działa z modemami w stylu VARA (XaraNext). Dla ARDOP jeszcze go nie ma.")
            return
        }
        chatState = .starting
        chatTask = Task { [weak self] in
            await self?.runChat(dialHz: dialHz)
        }
    }

    func stopChat() {
        guard chatState != .off else { return }
        chatState = .stopping
        chatStatus = L("Wyłączanie czatu…")
        chatHost?.send(command: "DISCONNECT")
        chatTask?.cancel()
    }

    private func runChat(dialHz: Int?) async {
        defer {
            chatHost?.close()
            chatHost = nil
            chatState = .off
            chatTask = nil
        }
        if listening { await stopListening() }
        await shutDownPat()
        await shutDownXara()
        let profile = settings.profile
        addLog("CHAT", L("=== czat przez %@, modem %@ ===", profile.name, profile.modemDescription))
        if let dialHz {
            chatStatus = L("Ustawiam radio: %@ kHz…", Station.formatKHz(dialHz))
            guard await setRig(dialHz: dialHz) != nil else {
                chatStatus = L("Nie udało się ustawić radia (szczegóły w logu)")
                stopCATServer()
                return
            }
        } else if !(await ensureCATServer()) {
            chatStatus = L("Brak połączenia z radiem (szczegóły w logu)")
            return
        }
        defer { stopCATServer() }
        guard await prepareModemPorts(), startXara(recordPath: nil, logPath: nil) else {
            chatStatus = L("Modem nie wystartował (szczegóły w logu)")
            return
        }
        await pause(3)
        guard xaraRunning, !Task.isCancelled else {
            await shutDownXara()
            chatStatus = L("Czat wyłączony")
            return
        }

        let host = VaraHostClient()
        chatHost = host
        var closed = false
        host.onClosed = { closed = true }
        host.onCommandLine = { [weak self] line in self?.chatCommandLine(line) }
        host.onData = { [weak self] data in self?.chatReceived(data) }
        host.open(commandPort: 8300, dataPort: 8301)
        await pause(0.5)
        host.send(command: "MYCALL \(settings.callsign.uppercased())")
        host.send(command: "PUBLIC ON")
        host.send(command: "COMPRESSION TEXT")
        host.send(command: "LISTEN ON")
        chatState = .listening
        chatStatus = L("Czat włączony – czekam na połączenie albo połącz się ze stacją")
        addLog("CHAT", chatStatus)

        _ = await waitUntil(timeout: 7 * 24 * 3600, { Task.isCancelled || closed || !self.xaraRunning })
        if chatPeer != nil {
            host.send(command: "DISCONNECT")
            _ = await waitUntil(timeout: 8, { self.chatPeer == nil })
        }
        let modemGone = closed || !xaraRunning
        host.close()
        await shutDownXara()
        chatStatus = modemGone && !Task.isCancelled ? L("Modem zakończył pracę – czat wyłączony") : L("Czat wyłączony")
        addLog("CHAT", chatStatus)
    }

    // MARK: - Połączenie

    func chatCall(_ callsign: String) {
        let peer = callsign.trimmingCharacters(in: .whitespaces).uppercased()
        guard chatState == .listening, P2P.isValidCallsign(peer) else { return }
        if modem.busy, !settings.profile.ignoreBusy {
            chatSystem(peer, L("Kanał zajęty – spróbuj za chwilę (albo włącz w profilu „Łącz bez czekania na wolny kanał”)."))
            return
        }
        chatState = .calling(peer)
        chatStatus = L("Wołam %@…", peer)
        chatHost?.send(command: "LISTEN OFF")
        chatHost?.send(command: "CONNECT \(settings.callsign.uppercased()) \(peer)")
        chatSystem(peer, L("Wołam %@…", peer))
    }

    func chatHangUp() {
        guard let peer = chatPeer else { return }
        if case .calling = chatState {
            chatHost?.send(command: "ABORT")
        } else {
            chatHost?.send(command: "DISCONNECT")
        }
        chatSystem(peer, L("Rozłączam…"))
    }

    func chatSend(_ text: String) {
        let clean = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty, case .connected(let peer) = chatState else { return }
        chatHost?.send(data: ChatText.frame(clean))
        appendChat(ChatLine(date: Date(), peer: peer, kind: .sent, text: clean))
    }

    // MARK: - Odebrane z modemu

    private func chatCommandLine(_ line: String) {
        modem.update(line: line)
        link.update(modemLine: line)
        if line.hasPrefix("< CONNECTED") {
            let peer = ChatText.peer(fromConnected: line, mycall: settings.callsign) ?? "?"
            chatState = .connected(peer)
            chatReceive = ChatReceiveBuffer()
            chatStatus = L("Połączono z %@", peer)
            chatSystem(peer, L("Połączono z %@", peer))
            addLog("CHAT", chatStatus)
            if !NSAppIsActive() {
                MailNotifier.postChat(title: L("Czat: %@", peer), body: L("Połączono z %@", peer))
            }
        } else if line.hasPrefix("< DISCONNECTED") {
            let peer = chatPeer
            if let rest = chatReceive.flush(), let peer {
                appendChat(ChatLine(date: Date(), peer: peer, kind: .received, text: rest))
            }
            if let peer {
                chatSystem(peer, L("Rozłączono"))
                addLog("CHAT", L("rozłączono z %@", peer))
            }
            if chatState != .stopping, chatState != .off {
                chatState = .listening
                chatStatus = L("Czat włączony – czekam na połączenie albo połącz się ze stacją")
                chatHost?.send(command: "LISTEN ON")
            }
        } else if line.hasPrefix("< BUFFER") {
            chatBuffer = Int(line.split(separator: " ").last ?? "0") ?? 0
        }
    }

    private func chatReceived(_ data: Data) {
        guard let peer = chatPeer else { return }
        for text in chatReceive.feed(data) {
            appendChat(ChatLine(date: Date(), peer: peer, kind: .received, text: text))
            if !NSAppIsActive() {
                MailNotifier.postChat(title: L("Czat: %@", peer), body: text)
            }
        }
    }

    // MARK: - Historia

    private func chatSystem(_ peer: String, _ text: String) {
        appendChat(ChatLine(date: Date(), peer: peer, kind: .system, text: text))
    }

    func appendChat(_ line: ChatLine) {
        chatLines.append(line)
        if chatLines.count > 5000 { chatLines.removeFirst(chatLines.count - 5000) }
        RecordStore.save(chatLines, to: "chat-history.json")
    }

    func clearChat(peer: String?) {
        if let peer {
            chatLines.removeAll { $0.peer == peer }
        } else {
            chatLines.removeAll()
        }
        RecordStore.save(chatLines, to: "chat-history.json")
    }

    /// Stacje, z którymi była rozmowa, od ostatniej.
    var chatPeers: [String] {
        var seen = Set<String>()
        return chatLines.reversed().compactMap { line in
            seen.insert(line.peer).inserted ? line.peer : nil
        }
    }
}

/// Czy Maclink jest na wierzchu (powiadomienia czatu tylko w tle).
func NSAppIsActive() -> Bool { NSApp?.isActive ?? false }
