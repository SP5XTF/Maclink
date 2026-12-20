import Foundation
import CoreGraphics

/// Odbiera z interfejsu WWW modemu (WebSocket) stan, mierniki i wodospad.
/// Osobny obiekt, żeby częste odświeżenia (10–12 na sekundę) nie przerysowywały całej aplikacji.
@MainActor
final class ModemMonitor: ObservableObject {
    @Published private(set) var telemetry: ModemTelemetry?
    @Published private(set) var connected = false
    @Published private(set) var image: CGImage?
    @Published private(set) var info = WaterfallInfo()
    /// Szerokość pokazywanego widma w Hz (w FM węższa niż liczone przez modem 6 kHz).
    @Published private(set) var visibleSpan: Double = 3000
    /// Prędkość modemu w ostatnich minutach (wykres).
    @Published private(set) var history = ThroughputHistory()
    /// Ostatnia ramka każdego rodzaju: czas i kierunek (lampki DATA, ACK, NACK…).
    @Published private(set) var lastFrames: [FrameKind: (time: Date, tx: Bool)] = [:]
    /// Styl wodospadu; zmiana przerysowuje obraz.
    var style: WaterfallStyle = .green {
        didSet {
            if style != oldValue { image = renderCurrent() }
        }
    }

    /// Modem pracuje w trybie FM (widmo do 6 kHz), co zmienia znaczenie kodów ramek.
    var isFM: Bool { info.span > 3000 }

    private var buffer = WaterfallBuffer()
    private var port = 0
    private var token: String?
    private var transmit = TransmitTracker()
    /// Wygładzony kontrast odbioru, żeby obraz nie migotał przy każdym wierszu.
    private var smoothedContrast: (low: Double, high: Double)?
    private var task: URLSessionWebSocketTask?
    private var generation = 0
    private let session = URLSession(configuration: .ephemeral)

    /// Łączy się z modemem uruchomionym z --ui-port. Ponawia próby, dopóki modem nie wystartuje.
    func connect(port: Int, token: String? = nil) {
        self.port = port
        self.token = token
        generation += 1
        let current = generation
        buffer.clear()
        image = nil
        smoothedContrast = nil
        history.clear()
        lastFrames = [:]
        Task { await run(port: port, generation: current) }
    }

    func disconnect() {
        generation += 1
        task?.cancel(with: .goingAway, reason: nil)
        task = nil
        connected = false
        telemetry = nil
    }

    private func run(port: Int, generation current: Int) async {
        guard let url = URL(string: "ws://127.0.0.1:\(port)/ws") else { return }
        var request = URLRequest(url: url)
        if let token {
            // Modem przyznaje prawo sterowania po ciasteczku z tokenem.
            request.setValue("xara_token_\(port)=\(token)", forHTTPHeaderField: "Cookie")
        }
        for _ in 0..<40 {
            guard current == generation else { return }
            let socket = session.webSocketTask(with: request)
            task = socket
            socket.resume()
            do {
                try await socket.send(.string("WATERFALL ON"))
                connected = true
                startKeepAlive(socket, generation: current)
                while current == generation {
                    handle(try await socket.receive())
                }
            } catch {
                // Modem jeszcze nie słucha albo zakończył pracę.
            }
            connected = false
            socket.cancel(with: .goingAway, reason: nil)
            guard current == generation else { return }
            try? await Task.sleep(nanoseconds: 500_000_000)
        }
    }

    /// Modem zamyka połączenie po kilku sekundach ciszy, więc co 3 s wysyłamy ping.
    private func startKeepAlive(_ socket: URLSessionWebSocketTask, generation current: Int) {
        Task { [weak self] in
            while true {
                try? await Task.sleep(nanoseconds: 3_000_000_000)
                guard let self, current == self.generation, self.task === socket else { return }
                socket.sendPing { _ in }
            }
        }
    }

    private func handle(_ message: URLSessionWebSocketTask.Message) {
        switch message {
        case .string(let text):
            guard let data = text.data(using: .utf8),
                  let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return
            }
            if let status = ModemTelemetry.parse(object) {
                telemetry = status
                if let bps = status.bitrate {
                    history.add(bps: bps, tx: status.bitrateTX, at: Date())
                }
                visibleSpan = WaterfallBuffer.visibleSpan(span: info.span, passband: status.passband)
            } else if let waterfall = WaterfallInfo.parse(object) {
                info = waterfall
                visibleSpan = WaterfallBuffer.visibleSpan(span: info.span, passband: telemetry?.passband)
            }
        case .data(let data):
            if let row = WaterfallBuffer.parseRow(data) {
                let decision = transmit.classify(pttNow: telemetry?.ptt ?? false)
                buffer.markLatestAsTransmit(decision.markPrevious)
                buffer.append(row, tx: decision.tx)
                image = renderCurrent()
            }
        @unknown default:
            break
        }
    }

    private func renderCurrent() -> CGImage? {
        let count = buffer.rows.first?.values.count ?? info.bins
        // Kontrast odbioru z pasma sygnału modemu (albo z 0,3–3 kHz, zanim modem je poda).
        let band = telemetry?.passband ?? (300, min(3000, info.span))
        let bins = WaterfallBuffer.bins(for: band, span: info.span, count: count)
        let current = buffer.contrast(bins: bins, tx: false)
        let smoothed: (low: Double, high: Double)
        if let previous = smoothedContrast {
            smoothed = (previous.low * 0.85 + Double(current.low) * 0.15,
                        previous.high * 0.85 + Double(current.high) * 0.15)
        } else {
            smoothed = (Double(current.low), Double(current.high))
        }
        smoothedContrast = smoothed
        let visibleBins = Int((visibleSpan / max(info.span, 1) * Double(count)).rounded(.up))
        return Self.render(
            buffer,
            rx: (Int(smoothed.low), Int(smoothed.high)),
            tx: buffer.contrast(bins: bins, tx: true),
            columns: min(count, max(1, visibleBins)),
            style: style
        )
    }

    /// Ton próbny: modem włącza nadawanie z tonem (najwyżej 20 s), żeby sprawdzić tor nadawczy.
    func setTune(_ on: Bool) {
        send(on ? "TUNE ON" : "TUNE OFF")
    }

    /// Zmienia wysterowanie modemu na żywo (dB, 0 = pełna skala).
    func setDrive(_ db: Double) {
        send("DRIVE " + String(format: "%.0f", db))
    }

    private func send(_ text: String) {
        guard let task, connected else { return }
        Task { try? await task.send(.string(text)) }
    }

    /// Linia z dziennika modemu: zapala lampkę rodzaju ramki.
    func noteModemLine(_ line: String) {
        if let frame = FrameKind.classify(line, fm: isFM) {
            lastFrames[frame.kind] = (Date(), frame.tx)
        }
    }

    /// Obraz wodospadu: jeden wiersz pikseli na wiersz danych, najnowszy u góry,
    /// z `columns` pierwszych kolumn (0 Hz do pokazywanej szerokości widma).
    static func render(_ buffer: WaterfallBuffer, rx: (low: Int, high: Int), tx: (low: Int, high: Int), columns: Int, style: WaterfallStyle = .green) -> CGImage? {
        guard let first = buffer.rows.first, !first.values.isEmpty else { return nil }
        let width = min(columns, first.values.count)
        let height = buffer.rows.count
        let rxColors = WaterfallPalette.table(low: rx.low, high: rx.high, style: style)
        let txColors = WaterfallPalette.transmitTable(low: tx.low, high: tx.high)
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        for (y, row) in buffer.rows.enumerated() {
            let colors = row.tx ? txColors : rxColors
            for x in 0..<min(width, row.values.count) {
                // Czerwony znacznik przy lewej krawędzi oznacza czas nadawania.
                let c: (UInt8, UInt8, UInt8) = row.tx && x < 4 ? (200, 40, 40) : colors[Int(row.values[x])]
                let i = (y * width + x) * 4
                pixels[i] = c.0
                pixels[i + 1] = c.1
                pixels[i + 2] = c.2
            }
        }
        guard let provider = CGDataProvider(data: Data(pixels) as CFData) else { return nil }
        return CGImage(
            width: width,
            height: height,
            bitsPerComponent: 8,
            bitsPerPixel: 32,
            bytesPerRow: width * 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue),
            provider: provider,
            decode: nil,
            shouldInterpolate: false,
            intent: .defaultIntent
        )
    }
}
