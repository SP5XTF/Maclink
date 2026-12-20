import SwiftUI
import Charts
import WebKit

/// Okno modemu jak w VARA: wodospad z pasmem sygnału i mierniki.
struct ModemMonitorView: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        if model.settings.profile.activeModem.hasMonitor {
            MonitorContent(monitor: model.monitor)
        } else if let port = model.settings.profile.activeModem.webMonitorPort {
            // ARDOP: wodospad i stan z interfejsu WWW ardopcf, gdy modem działa.
            VStack(spacing: 0) {
                if model.xaraRunning {
                    ModemWebView(url: URL(string: "http://127.0.0.1:\(port)/")!)
                } else {
                    VStack(spacing: 10) {
                        Image(systemName: "waveform")
                            .font(.system(size: 36))
                            .foregroundColor(.secondary)
                        Text(L("Wodospad ARDOP pojawi się tu, gdy modem działa (połączenie, nasłuch P2P albo podgląd pasma)."))
                            .foregroundColor(.secondary)
                        Button(L("Podgląd pasma")) { Task { await model.startListening() } }
                            .disabled(model.sessionActive || model.p2pListening)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                HStack {
                    SWRReadout()
                    Spacer()
                    if model.listening {
                        Button(L("Zakończ podgląd")) { Task { await model.stopListening() } }
                    }
                }
                .padding(8)
            }
        } else {
            VStack(spacing: 10) {
                Image(systemName: "waveform.slash")
                    .font(.system(size: 36))
                    .foregroundColor(.secondary)
                Text(L("Wodospad i wskaźniki są dostępne tylko z modemem XaraNext."))
                    .foregroundColor(.secondary)
                Text(L("Profil „%@” używa modemu %@. Stan połączenia widać na pasku stanu.", model.settings.profile.name, model.settings.profile.activeModem.title))
                    .font(.caption)
                    .foregroundColor(.secondary)
                SWRReadout()
                    .font(.title3)
                    .padding(.top, 8)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

private struct MonitorContent: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var monitor: ModemMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // Górny pas: wykres prędkości i panel stanu.
            HStack(alignment: .top, spacing: 10) {
                ThroughputChart(history: monitor.history)
                    .frame(minWidth: 320, maxWidth: .infinity, minHeight: 150, maxHeight: 170)
                StatePanel(monitor: monitor)
                    .frame(width: 250, height: 160)
            }

            // Wskaźniki: VU, lampki ramek, AFC, S/N.
            HStack(alignment: .center, spacing: 14) {
                let t = monitor.telemetry
                DialGauge(
                    title: "VU",
                    value: t.map { $0.ptt ? $0.tx.rms : $0.rx.rms },
                    range: -60...0,
                    zones: [(-60 ... -30, .yellow), (-30 ... -6, .green), (-6...0, .red)],
                    caption: t.map { L("Audio: %@ dBFS", String(format: "%.0f", $0.ptt ? $0.tx.rms : $0.rx.rms)) } ?? "—",
                    alert: (t?.rx.clip ?? 0) > 0 || (t?.tx.clip ?? 0) > 0
                )
                FrameLamps(lastFrames: monitor.lastFrames)
                DialGauge(
                    title: "AFC",
                    value: t?.afcHz,
                    range: -100...100,
                    zones: [(-100 ... -50, .red), (-50...50, .green), (50...100, .red)],
                    caption: t?.afcHz.map { String(format: "%+.0f Hz", $0) } ?? "—",
                    alert: false
                )
                DialGauge(
                    title: "S/N",
                    value: t?.sn,
                    range: -10...30,
                    zones: [(-10...0, .red), (0...10, .yellow), (10...30, .green)],
                    caption: t?.sn.map { String(format: "%+.1f dB", $0) } ?? "—",
                    alert: false
                )
            }
            .frame(maxWidth: .infinity)

            WaterfallView(monitor: monitor)
                .frame(minHeight: 130, maxHeight: .infinity)

            if let t = monitor.telemetry {
                LevelBar(title: L("Nadawanie"), meter: t.tx, active: t.ptt)
            }

            ModemStatusStrip(monitor: monitor)
        }
        .padding(12)
    }
}

/// Wykres prędkości modemu w ostatnich minutach.
struct ThroughputChart: View {
    let history: ThroughputHistory

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("bit/s")
                    .font(.caption)
                    .foregroundColor(.secondary)
                Spacer()
                if history.peak > 0 {
                    Text(L("maks. %ld bit/s", history.peak))
                        .font(.caption.monospacedDigit())
                        .foregroundColor(.secondary)
                }
            }
            Chart(history.points) { point in
                AreaMark(
                    x: .value("t", point.time),
                    y: .value("bit/s", Double(point.bps))
                )
                .interpolationMethod(.stepEnd)
                .foregroundStyle(Color.green.opacity(0.18))
                LineMark(
                    x: .value("t", point.time),
                    y: .value("bit/s", Double(point.bps))
                )
                .interpolationMethod(.stepEnd)
                .foregroundStyle(Color.green)
            }
            .chartXScale(domain: Date().addingTimeInterval(-history.window)...Date())
            .chartYScale(domain: 0...max(100, Double(history.peak) * 1.15))
            .chartXAxis(.hidden)
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color.gray.opacity(0.08)))
    }
}

/// Panel stanu: z kim, w jakim stanie, z jaką prędkością.
struct StatePanel: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var monitor: ModemMonitor

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let t = monitor.telemetry {
                Text(t.peer.isEmpty ? L("Rozłączono") : t.peer)
                    .font(.title2.bold())
                Text(t.state)
                    .foregroundColor(.secondary)
                if let bps = t.bitrate {
                    Text("\(bps) bit/s · P\(t.level)")
                        .font(.title3.monospacedDigit())
                }
                HStack(spacing: 14) {
                    Readout(title: L("Powtórzenia"), value: String(t.retries))
                    Readout(title: L("Bufor"), value: LinkStats.bytes(t.buffered))
                }
                .font(.callout)
                if model.listening {
                    TestToneControls(monitor: monitor, telemetry: t)
                }
            } else {
                Text(model.xaraRunning ? L("Łączenie z modemem…") : L("Modem nie działa. Połącz się albo uruchom podgląd pasma."))
                    .foregroundColor(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            HStack {
                if model.listening {
                    Button(L("Zakończ podgląd")) {
                        Task { await model.stopListening() }
                    }
                } else {
                    Button(L("Podgląd pasma")) {
                        Task { await model.startListening() }
                    }
                    .disabled(model.sessionActive || model.xaraRunning)
                    .help(L("Uruchom sam modem, bez łączenia, żeby zobaczyć pasmo i ustawić poziomy"))
                }
                Spacer()
                Picker("", selection: Binding(
                    get: { model.settings.waterfallStyle },
                    set: { value in Task { @MainActor in model.settings.waterfallStyle = value } }
                )) {
                    Text(L("zielony")).tag(WaterfallStyle.green)
                    Text(L("kolorowy")).tag(WaterfallStyle.color)
                }
                .labelsHidden()
                .frame(width: 100)
                .help(L("Kolory wodospadu"))
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color.accentColor.opacity(0.12)))
    }
}

/// Wskaźnik wychyłowy z kolorowymi strefami, jak w klasycznych programach modemowych.
struct DialGauge: View {
    let title: String
    let value: Double?
    let range: ClosedRange<Double>
    let zones: [(ClosedRange<Double>, Color)]
    let caption: String
    let alert: Bool

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { geo in
                let size = min(geo.size.width, geo.size.height * 2)
                let center = CGPoint(x: geo.size.width / 2, y: geo.size.height - 4)
                let radius = size / 2 - 6
                ZStack {
                    ForEach(Array(zones.enumerated()), id: \.offset) { _, zone in
                        ArcShape(center: center, radius: radius, from: fraction(zone.0.lowerBound), to: fraction(zone.0.upperBound))
                            .stroke(zone.1, style: StrokeStyle(lineWidth: 9))
                    }
                    if let value {
                        NeedleShape(center: center, length: radius - 4, fraction: fraction(value))
                            .stroke(Color.primary, style: StrokeStyle(lineWidth: 2, lineCap: .round))
                    }
                    Circle()
                        .fill(Color.primary)
                        .frame(width: 8, height: 8)
                        .position(center)
                    Text(title)
                        .font(.headline)
                        .position(x: center.x, y: center.y - radius * 0.45)
                }
            }
            .frame(width: 130, height: 70)
            Text(caption)
                .font(.caption.monospacedDigit())
                .padding(.horizontal, 6)
                .padding(.vertical, 1)
                .background(RoundedRectangle(cornerRadius: 3).fill(alert ? Color.red.opacity(0.7) : Color.green.opacity(0.35)))
        }
    }

    private func fraction(_ v: Double) -> Double {
        min(max((v - range.lowerBound) / (range.upperBound - range.lowerBound), 0), 1)
    }
}

/// Łuk półkola od lewej (0) do prawej (1), przez górę.
struct ArcShape: Shape {
    let center: CGPoint
    let radius: CGFloat
    let from: Double
    let to: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addArc(
            center: center,
            radius: radius,
            startAngle: .degrees(180 + 180 * from),
            endAngle: .degrees(180 + 180 * to),
            clockwise: false
        )
        return path
    }
}

struct NeedleShape: Shape {
    let center: CGPoint
    let length: CGFloat
    let fraction: Double

    func path(in rect: CGRect) -> Path {
        let angle = Angle.degrees(180 + 180 * fraction).radians
        var path = Path()
        path.move(to: center)
        path.addLine(to: CGPoint(x: center.x + length * CGFloat(cos(angle)), y: center.y + length * CGFloat(sin(angle))))
        return path
    }
}

/// Lampki rodzajów ramek; świecą przez chwilę po ramce (zielone: odebrana, pomarańczowe: nadana).
struct FrameLamps: View {
    let lastFrames: [FrameKind: (time: Date, tx: Bool)]

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.25)) { context in
            let columns = [GridItem(.fixed(62)), GridItem(.fixed(62))]
            VStack(spacing: 4) {
                lamp(.data, now: context.date)
                LazyVGrid(columns: columns, spacing: 4) {
                    ForEach([FrameKind.ack, .idle, .nack, .brk, .req, .qrt]) { kind in
                        lamp(kind, now: context.date)
                    }
                }
            }
            .frame(width: 132)
        }
    }

    private func lamp(_ kind: FrameKind, now: Date) -> some View {
        let recent = lastFrames[kind].flatMap { now.timeIntervalSince($0.time) < 1.5 ? $0 : nil }
        let color: Color = recent == nil ? .clear : (recent!.tx ? .orange : .green)
        return Text(kind.rawValue)
            .font(.caption.bold())
            .frame(maxWidth: .infinity)
            .padding(.vertical, 3)
            .background(RoundedRectangle(cornerRadius: 3).fill(color.opacity(0.85)))
            .overlay(RoundedRectangle(cornerRadius: 3).stroke(Color.gray.opacity(0.5)))
    }
}

/// Pasek stanu modemu: odbiór/nadawanie, stan, pasmo, zajętość kanału.
struct ModemStatusStrip: View {
    @ObservedObject var monitor: ModemMonitor

    var body: some View {
        let t = monitor.telemetry
        HStack(spacing: 14) {
            Lamp(label: t?.ptt == true ? "TX" : "RX", isOn: t != nil, color: t?.ptt == true ? .red : .green)
            Text(t.map { $0.peer.isEmpty ? $0.state : L("Połączono z %@", $0.peer) } ?? L("Modem zatrzymany"))
                .lineLimit(1)
            Spacer()
            if let bw = t?.bandwidth, !bw.isEmpty {
                Text(bw)
                    .monospacedDigit()
            }
            SWRReadout()
            Lamp(label: "DCD", isOn: t?.busy == true, color: .yellow)
            Lamp(label: L("modem"), isOn: monitor.connected, color: .green)
        }
        .font(.caption)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(RoundedRectangle(cornerRadius: 4).fill(Color.gray.opacity(0.1)))
    }
}

/// Wodospad z osią częstotliwości i zaznaczonym pasmem sygnału modemu.
struct WaterfallView: View {
    @ObservedObject var monitor: ModemMonitor

    var body: some View {
        VStack(spacing: 2) {
            GeometryReader { geo in
                ZStack(alignment: .topLeading) {
                    Rectangle().fill(Color.black)
                    if let image = monitor.image {
                        Image(decorative: image, scale: 1)
                            .resizable()
                            .interpolation(.none)
                            .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                    }
                    if let band = monitor.telemetry?.passband, monitor.visibleSpan > 0 {
                        let x0 = geo.size.width * band.0 / monitor.visibleSpan
                        let x1 = geo.size.width * band.1 / monitor.visibleSpan
                        Rectangle()
                            .fill(Color.white.opacity(0.08))
                            .frame(width: max(x1 - x0, 1), height: geo.size.height)
                            .offset(x: x0)
                        let edge = monitor.style == .green ? Color.red.opacity(0.85) : Color.white.opacity(0.6)
                        Rectangle().fill(edge).frame(width: 1, height: geo.size.height).offset(x: x0)
                        Rectangle().fill(edge).frame(width: 1, height: geo.size.height).offset(x: x1)
                    }
                }
                .clipped()
            }
            .clipShape(RoundedRectangle(cornerRadius: 6))

            FrequencyScale(span: monitor.visibleSpan)
                .frame(height: 14)
        }
    }
}

/// Podziałka 0…span Hz co 500 Hz.
struct FrequencyScale: View {
    let span: Double

    var body: some View {
        GeometryReader { geo in
            ForEach(Array(stride(from: 0.0, through: span, by: 500.0)), id: \.self) { hz in
                Text(hz == 0 ? "0" : String(format: "%.0f", hz))
                    .font(.system(size: 9).monospacedDigit())
                    .foregroundColor(.secondary)
                    .fixedSize()
                    .position(x: min(max(geo.size.width * hz / max(span, 1), 10), geo.size.width - 14), y: 7)
            }
        }
    }
}

/// Pasek poziomu w dBFS (-60…0) z zakresami i znacznikiem szczytu.
struct LevelBar: View {
    let title: String
    let meter: LevelMeter
    let active: Bool

    private let minDb = -60.0

    var body: some View {
        HStack(spacing: 10) {
            Text(title)
                .frame(width: 90, alignment: .leading)
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    RoundedRectangle(cornerRadius: 3).fill(Color.gray.opacity(0.2))
                    LinearGradient(
                        stops: [
                            .init(color: .green, location: 0),
                            .init(color: .green, location: fraction(-12)),
                            .init(color: .yellow, location: fraction(-6)),
                            .init(color: .red, location: 1),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .mask(
                        HStack(spacing: 0) {
                            Rectangle().frame(width: geo.size.width * fraction(meter.rms))
                            Spacer(minLength: 0)
                        }
                    )
                    Rectangle()
                        .fill(Color.primary)
                        .frame(width: 2)
                        .offset(x: geo.size.width * fraction(meter.peak) - 1)
                }
            }
            .frame(height: 12)
            .opacity(active ? 1 : 0.45)
            Text(meter.rms <= -119 ? "—" : String(format: "%.0f dBFS", meter.rms))
                .monospacedDigit()
                .frame(width: 72, alignment: .trailing)
            Text(meter.clip > 0 ? L("PRZESTER") : "")
                .font(.caption.bold())
                .foregroundColor(.red)
                .frame(width: 70, alignment: .leading)
        }
        .font(.callout)
    }

    private func fraction(_ db: Double) -> CGFloat {
        CGFloat(min(max((db - minDb) / -minDb, 0), 1))
    }
}

struct Readout: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(title)
                .font(.caption)
                .foregroundColor(.secondary)
            Text(value)
                .monospacedDigit()
        }
    }
}

/// Ton próbny i wysterowanie: sprawdzenie toru nadawczego bez łączenia się z bramką.
/// Dostępne w podglądzie pasma. Modem sam kończy ton po 20 s.
struct TestToneControls: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var monitor: ModemMonitor
    let telemetry: ModemTelemetry

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            testToneButton
            DriveLevelControl(monitor: monitor, trackWidth: 130)
        }
    }

    private var testToneButton: some View {
        HStack(spacing: 8) {
            if telemetry.tuning {
                Button(L("Zatrzymaj ton (%ld s)", Int(telemetry.tuneLeft.rounded(.up)))) {
                    monitor.setTune(false)
                }
                .tint(.red)
            } else {
                Button(L("Ton próbny")) {
                    monitor.setTune(true)
                }
                .help(L("Radio nadaje ton z modemu przez najwyżej 20 s: sprawdź moc, ALC i czy dźwięk dochodzi do radia"))
            }
            Spacer(minLength: 4)
        }
        .font(.callout)
    }
}

/// SWR z radia podczas nadawania: zielony do 1,5, pomarańczowy do 2, czerwony powyżej.
/// Wartość sprzed ponad 10 s jest szara (ostatnie nadawanie).
struct SWRReadout: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            HStack(spacing: 4) {
                Text("SWR")
                    .foregroundColor(.secondary)
                Text(model.swr.map { String(format: "%.1f", $0).replacingOccurrences(of: ".", with: Loc.decimalSeparator) } ?? "—")
                    .monospacedDigit()
                    .bold()
                    .foregroundColor(color(now: context.date))
            }
            .help(model.swrUnsupported ? L("Radio albo serwer CAT nie podaje SWR") : L("SWR odczytywany z radia podczas nadawania"))
        }
    }

    private func color(now: Date) -> Color {
        guard let swr = model.swr, let time = model.swrTime else { return .secondary }
        if now.timeIntervalSince(time) > 10 { return .secondary }
        switch swr {
        case ..<1.5: return .green
        case ..<2.0: return .orange
        default: return .red
        }
    }
}

/// Strona interfejsu WWW modemu (ardopcf) w zakładce Modem. Interfejs startuje razem
/// z modemem, więc przy pierwszym błędzie strona jest ładowana ponownie po chwili.
struct ModemWebView: NSViewRepresentable {
    let url: URL

    func makeNSView(context: Context) -> WKWebView {
        let view = WKWebView()
        view.navigationDelegate = context.coordinator
        view.load(URLRequest(url: url))
        return view
    }

    func updateNSView(_ view: WKWebView, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(url: url) }

    final class Coordinator: NSObject, WKNavigationDelegate {
        let url: URL
        init(url: URL) { self.url = url }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak webView, url] in
                webView?.load(URLRequest(url: url))
            }
        }
    }
}
