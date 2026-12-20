import SwiftUI

/// Stacja FM, dla której edytujemy przesunięcie i subton.
struct FMChannelTarget: Identifiable {
    var callsign: String
    var dialHz: Int
    var id: String { FMChannelSetup.key(callsign: callsign, dialHz: dialHz) }
}

/// Okno ustawień kanału FM dla jednej stacji: simpleks albo przemiennik, subton.
struct FMChannelEditor: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    let target: FMChannelTarget
    @State private var setup = FMChannelSetup.simplex
    @State private var offsetKHz = "600"

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L("Kanał FM: %@, %@ MHz", target.callsign, String(format: "%.4f", Double(target.dialHz) / 1_000_000)))
                .font(.headline)
            Text(L("Maclink ustawia to w radiu po każdym strojeniu na tę stację. Bramki VARA FM pracują zwykle simpleksowo."))
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            Picker(L("Praca"), selection: $setup.shift) {
                ForEach(RepeaterShift.allCases) { shift in
                    Text(shift.title).tag(shift)
                }
            }
            .pickerStyle(.segmented)

            if setup.shift != .none {
                HStack {
                    Text(L("Przesunięcie"))
                    TextField("600", text: $offsetKHz)
                        .frame(width: 80)
                    Text("kHz")
                }
            }

            Picker(L("Subton (nadawanie)"), selection: $setup.toneHz) {
                Text(L("bez subtonu")).tag(0.0)
                ForEach(FMChannelSetup.ctcssTones, id: \.self) { tone in
                    Text(FMChannelSetup.formatTone(tone) + " Hz").tag(tone)
                }
            }
            .frame(width: 300)

            Toggle(L("Blokada szumów na subton (TSQL)"), isOn: $setup.toneSquelch)
                .disabled(setup.toneHz <= 0)

            Text(setup.rigctlCommands.joined(separator: "   "))
                .font(.system(.caption, design: .monospaced))
                .foregroundColor(.secondary)

            HStack {
                Button(L("Simpleks")) {
                    setup = .simplex
                    offsetKHz = "600"
                }
                Spacer()
                Button(L("Anuluj")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(L("Zapisz")) {
                    var result = setup
                    if let khz = Double(offsetKHz.replacingOccurrences(of: ",", with: ".")), khz > 0 {
                        result.offsetHz = Int((khz * 1000).rounded())
                    }
                    if result.toneHz <= 0 { result.toneSquelch = false }
                    model.saveFMChannel(result, callsign: target.callsign, dialHz: target.dialHz)
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(20)
        .frame(width: 440)
        .onAppear {
            setup = model.fmChannel(callsign: target.callsign, dialHz: target.dialHz)
            offsetKHz = FMChannelSetup.formatKHz(setup.offsetHz)
        }
    }
}
