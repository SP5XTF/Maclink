import SwiftUI
import CoreLocation

/// Okno raportu pozycji: współrzędne albo lokator, opcjonalnie położenie Maca, komentarz.
struct PositionReportView: View {
    @EnvironmentObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @StateObject private var location = LocationFetcher()

    @State private var latitude = ""
    @State private var longitude = ""
    @State private var locator = ""
    @State private var comment = ""
    @State private var sending = false
    @State private var errorText: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(L("Raport pozycji"))
                        .font(.title2.bold())
                    Text(L("Wysyła Twoje położenie do systemu Winlink (mapa pozycji na winlink.org)."))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
                Spacer()
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Label(L("Położenie"), systemImage: "location.circle")
                            .font(.headline)
                        Spacer()
                        Button {
                            location.request()
                        } label: {
                            Label(L("Położenie Maca"), systemImage: "location")
                        }
                        .disabled(location.busy)
                        .help(L("Użyj położenia z usług lokalizacji macOS"))
                    }
                    FieldRow(L("Szerokość")) {
                        TextField(L("np. 52.2297"), text: $latitude)
                            .textFieldStyle(.roundedBorder)
                        Text("°")
                    }
                    FieldRow(L("Długość")) {
                        TextField(L("np. 21.0122"), text: $longitude)
                            .textFieldStyle(.roundedBorder)
                        Text("°")
                    }
                    FieldRow(L("Lokator")) {
                        TextField(L("np. KO02md"), text: $locator)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 120)
                        Button(L("Użyj lokatora")) { applyLocator() }
                            .disabled(Maidenhead.center(of: locator) == nil)
                            .help(L("Wpisz współrzędne środka kwadratu lokatora"))
                    }
                    if let note = location.message {
                        Text(note)
                            .font(.caption)
                            .foregroundColor(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(6)
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("Komentarz"))
                        .font(.headline)
                    TextField(L("opcjonalnie, np. QRV 145.500 MHz"), text: $comment)
                        .textFieldStyle(.roundedBorder)
                }
                .padding(6)
            }

            Text(L("Raport trafi do „Do wysłania” i wyjdzie przy najbliższym połączeniu, radiowym albo przez internet."))
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let errorText {
                Text(errorText)
                    .font(.callout)
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            HStack {
                if sending { ProgressView().controlSize(.small) }
                Spacer()
                Button(L("Anuluj")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .disabled(sending)
                Button(L("Wyślij raport")) { send() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(sending || report == nil)
            }
        }
        .padding(18)
        .frame(width: 520)
        .onAppear {
            locator = model.settings.locator
            if let center = Maidenhead.center(of: model.settings.locator) {
                latitude = String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), center.lat)
                longitude = String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), center.lon)
            }
        }
        .onChange(of: location.coordinate?.latitude) { _ in
            guard let c = location.coordinate else { return }
            latitude = String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), c.latitude)
            longitude = String(format: "%.5f", locale: Locale(identifier: "en_US_POSIX"), c.longitude)
            locator = Maidenhead.locator(lat: c.latitude, lon: c.longitude) ?? locator
        }
    }

    private var report: PositionReport? {
        guard let lat = PositionReport.parseCoordinate(latitude, limit: 90),
              let lon = PositionReport.parseCoordinate(longitude, limit: 180) else { return nil }
        return PositionReport(latitude: lat, longitude: lon, comment: comment)
    }

    private func applyLocator() {
        guard let center = Maidenhead.center(of: locator) else { return }
        latitude = String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), center.lat)
        longitude = String(format: "%.4f", locale: Locale(identifier: "en_US_POSIX"), center.lon)
    }

    @MainActor
    private func send() {
        guard let report, !sending else { return }
        sending = true
        errorText = nil
        Task { @MainActor in
            if let failure = await model.postPositionReport(report) {
                errorText = failure
                sending = false
            } else {
                model.showPositionReport = false
                dismiss()
            }
        }
    }
}

/// Jednorazowy odczyt położenia z usług lokalizacji macOS.
@MainActor
final class LocationFetcher: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var coordinate: CLLocationCoordinate2D?
    @Published var message: String?
    @Published var busy = false
    private let manager = CLLocationManager()

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func request() {
        busy = true
        message = L("Ustalam położenie…")
        switch manager.authorizationStatus {
        case .notDetermined:
            manager.requestWhenInUseAuthorization()
        case .denied, .restricted:
            busy = false
            message = L("Brak zgody na położenie. Włącz ją w Ustawieniach systemowych → Prywatność i ochrona → Usługi lokalizacji.")
        default:
            manager.requestLocation()
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            guard self.busy else { return }
            switch manager.authorizationStatus {
            case .denied, .restricted:
                self.busy = false
                self.message = L("Brak zgody na położenie. Włącz ją w Ustawieniach systemowych → Prywatność i ochrona → Usługi lokalizacji.")
            case .notDetermined:
                break
            default:
                manager.requestLocation()
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let last = locations.last else { return }
        Task { @MainActor in
            self.coordinate = last.coordinate
            self.busy = false
            self.message = L("Położenie ustalone z dokładnością ok. %ld m.", Int(last.horizontalAccuracy))
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            self.busy = false
            self.message = L("Nie udało się ustalić położenia: %@", error.localizedDescription)
        }
    }
}
