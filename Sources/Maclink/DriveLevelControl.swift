import SwiftUI

/// Wysterowanie nadawania: suwak na wskaźniku poziomu TX, wartość w dB i wskaźnik ALC z radia.
/// Zmiana zapisuje się w profilu, a gdy modem działa, od razu trafia do modemu.
struct DriveLevelControl: View {
    @EnvironmentObject var model: AppModel
    @ObservedObject var monitor: ModemMonitor
    var trackWidth: CGFloat = 180

    /// Wartość podczas przeciągania (zapis do profilu po puszczeniu).
    @State private var dragValue: Double?
    @FocusState private var focused: Bool

    static let range: ClosedRange<Double> = -40...0

    var body: some View {
        HStack(spacing: 10) {
            track
                .frame(width: trackWidth, height: 18)
            Text(String(format: "%.0f dB", value))
                .monospacedDigit()
                .frame(width: 52, alignment: .trailing)
            ALCMeter()
        }
        .font(.callout)
    }

    private var value: Double {
        dragValue ?? model.settings.profile.driveValue
    }

    /// Poziom nadawania z miernika modemu (dBFS), tylko w czasie nadawania.
    private var txLevel: Double? {
        guard let t = monitor.telemetry, t.ptt || t.tuning, t.tx.rms > -119 else { return nil }
        return t.tx.rms
    }

    private var track: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let thumbX = fraction(value) * width
            ZStack(alignment: .leading) {
                SegmentBar(fill: txLevel.map { meterFraction($0) } ?? 0, color: meterColor)
                    .frame(height: 8)
                    .clipShape(RoundedRectangle(cornerRadius: 2))
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(nsColor: .controlColor))
                    .overlay(RoundedRectangle(cornerRadius: 4).stroke(Color.secondary.opacity(0.6), lineWidth: 0.5))
                    .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
                    .frame(width: 9, height: 18)
                    .offset(x: min(max(thumbX - 4.5, 0), width - 9))
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        focused = true
                        dragValue = valueAt(x: g.location.x, width: width)
                    }
                    .onEnded { g in
                        commit(valueAt(x: g.location.x, width: width))
                        dragValue = nil
                    }
            )
        }
        .focusable()
        .focused($focused)
        .onMoveCommand { direction in
            switch direction {
            case .left, .down: commit(value - 1)
            case .right, .up: commit(value + 1)
            default: break
            }
        }
        .accessibilityElement()
        .accessibilityLabel(L("Wysterowanie"))
        .accessibilityValue(String(format: "%.0f dB", value))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: commit(value + 1)
            case .decrement: commit(value - 1)
            @unknown default: break
            }
        }
        .help(L("Wysterowanie modemu (−40…0 dB). Pasek pod suwakiem pokazuje poziom nadawanego dźwięku, ALC – odczyt z radia. Strzałki zmieniają o 1 dB."))
    }

    private var meterColor: Color {
        guard let level = txLevel else { return .green }
        if (monitor.telemetry?.tx.clip ?? 0) > 0 || level > -3 { return .red }
        if level > -10 { return .orange }
        return .green
    }

    private func fraction(_ db: Double) -> CGFloat {
        CGFloat((db - Self.range.lowerBound) / (Self.range.upperBound - Self.range.lowerBound))
    }

    private func meterFraction(_ dbfs: Double) -> CGFloat {
        CGFloat(min(max((dbfs + 60) / 60, 0), 1))
    }

    private func valueAt(x: CGFloat, width: CGFloat) -> Double {
        let f = Double(min(max(x / max(width, 1), 0), 1))
        let db = Self.range.lowerBound + f * (Self.range.upperBound - Self.range.lowerBound)
        return db.rounded()
    }

    private func commit(_ db: Double) {
        let clamped = min(max(db.rounded(), Self.range.lowerBound), Self.range.upperBound)
        guard clamped != model.settings.profile.driveValue || model.settings.profile.driveDb.isEmpty else { return }
        model.settings.profile.driveDb = String(format: "%.0f", clamped)
        if monitor.connected {
            monitor.setDrive(clamped)
        }
    }
}

/// Pasek z kreskami (jak w wskaźniku nadawania) wypełniony do `fill` (0…1).
struct SegmentBar: View {
    let fill: CGFloat
    let color: Color

    var body: some View {
        Canvas { context, size in
            let segment: CGFloat = 4
            let count = Int(size.width / segment)
            let filled = Int((fill * CGFloat(count)).rounded())
            for i in 0..<count {
                let rect = CGRect(x: CGFloat(i) * segment, y: 0, width: segment - 1.5, height: size.height)
                context.fill(Path(rect), with: .color(i < filled ? color : Color.secondary.opacity(0.35)))
            }
        }
    }
}

/// ALC z radia w czasie nadawania; po 3 s bez odczytu pasek gaśnie.
struct ALCMeter: View {
    @EnvironmentObject var model: AppModel

    var body: some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let value = current(now: context.date)
            HStack(spacing: 5) {
                Text("ALC")
                    .font(.callout.bold())
                    .foregroundColor(model.alcUnsupported ? .secondary : .primary)
                SegmentBar(fill: CGFloat(value ?? 0), color: color(value))
                    .frame(width: 60, height: 8)
                    .clipShape(RoundedRectangle(cornerRadius: 2))
            }
            .help(model.alcUnsupported
                  ? L("Radio albo serwer CAT nie podaje ALC")
                  : L("ALC odczytywane z radia podczas nadawania. Dobre wysterowanie: pełna moc, ALC nisko albo wcale."))
        }
    }

    private func current(now: Date) -> Double? {
        guard let alc = model.alc, let time = model.alcTime, now.timeIntervalSince(time) < 3 else { return nil }
        return min(max(alc, 0), 1)
    }

    private func color(_ value: Double?) -> Color {
        guard let value else { return .green }
        if value > 0.5 { return .red }
        if value > 0.2 { return .orange }
        return .green
    }
}

extension RadioProfile {
    /// Wysterowanie z profilu jako liczba (puste albo błędne: −10 dB).
    var driveValue: Double {
        Double(driveDb.trimmingCharacters(in: .whitespaces).replacingOccurrences(of: ",", with: ".")) ?? -10
    }
}
