import SwiftUI
import MapKit

/// Mapa z Twoją stacją, bramkami z listy i ścieżką (po kole wielkim) do wybranej bramki.
struct StationMapView: NSViewRepresentable {
    let myLocator: String
    let myCall: String
    let stations: [Station]
    let selected: Station?

    func makeNSView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.showsCompass = true
        map.showsZoomControls = true
        return map
    }

    func updateNSView(_ map: MKMapView, context: Context) {
        let signature = "\(myLocator)|\(selected?.id ?? "")|\(stations.count)|\(stations.first?.id ?? "")"
        guard signature != context.coordinator.signature else { return }
        context.coordinator.signature = signature

        map.removeAnnotations(map.annotations)
        map.removeOverlays(map.overlays)

        let me = Maidenhead.center(of: myLocator).map { CLLocationCoordinate2D(latitude: $0.lat, longitude: $0.lon) }
        if let me {
            map.addAnnotation(GatewayPin(coordinate: me, title: myCall.isEmpty ? L("Ty") : myCall, kind: .me))
        }

        // Jedna pinezka na znak (bramka bywa na liście kilka razy, na różnych częstotliwościach).
        var seen = Set<String>()
        for station in stations where seen.insert(station.callsign).inserted {
            guard station.callsign != selected?.callsign,
                  let c = Maidenhead.center(of: station.grid) else { continue }
            map.addAnnotation(GatewayPin(coordinate: CLLocationCoordinate2D(latitude: c.lat, longitude: c.lon),
                                         title: station.callsign, kind: .gateway))
        }

        if let selected, let c = Maidenhead.center(of: selected.grid) {
            let target = CLLocationCoordinate2D(latitude: c.lat, longitude: c.lon)
            map.addAnnotation(GatewayPin(coordinate: target, title: selected.callsign, kind: .selected))
            if let me {
                var points = [me, target]
                let path = MKGeodesicPolyline(coordinates: &points, count: 2)
                map.addOverlay(path)
                map.setVisibleMapRect(path.boundingMapRect,
                                      edgePadding: NSEdgeInsets(top: 50, left: 50, bottom: 50, right: 50),
                                      animated: true)
                return
            }
            map.setRegion(MKCoordinateRegion(center: target, latitudinalMeters: 400_000, longitudinalMeters: 400_000), animated: true)
        } else if let me {
            // Mapa na Twoim QTH. Dopasowanie do wszystkich pinezek (showAnnotations) przy bramkach
            // z całego świata dawało prostokąt przez 180° i środek nad północnym Pacyfikiem.
            let region = Self.homeRegion(center: me, stations: stations)
            // Po zmianie układu okna mapa może mieć jeszcze zerowy rozmiar: region ustawiamy
            // w następnym obiegu pętli, gdy rozmiar jest już znany.
            DispatchQueue.main.async {
                map.setRegion(map.regionThatFits(region), animated: true)
            }
        } else {
            map.showAnnotations(map.annotations, animated: true)
        }
    }

    /// Region wokół QTH, obejmujący kilkanaście najbliższych bramek (od 150 do 4000 km
    /// promienia): na UKF okolica, na KF kraj i sąsiedzi.
    static func homeRegion(center: CLLocationCoordinate2D, stations: [Station]) -> MKCoordinateRegion {
        let home = CLLocation(latitude: center.latitude, longitude: center.longitude)
        let distances = stations.compactMap { station -> Double? in
            guard let c = Maidenhead.center(of: station.grid) else { return nil }
            return home.distance(from: CLLocation(latitude: c.lat, longitude: c.lon))
        }.sorted()
        let nearest = distances.isEmpty ? 1_000_000 : distances[min(distances.count - 1, 11)]
        let radius = min(max(nearest * 1.15, 150_000), 4_000_000)
        return MKCoordinateRegion(center: center, latitudinalMeters: radius * 2, longitudinalMeters: radius * 2)
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    final class Coordinator: NSObject, MKMapViewDelegate {
        var signature = ""

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            let renderer = MKPolylineRenderer(overlay: overlay)
            renderer.strokeColor = .systemOrange
            renderer.lineWidth = 2.5
            return renderer
        }

        func mapView(_ mapView: MKMapView, viewFor annotation: MKAnnotation) -> MKAnnotationView? {
            guard let pin = annotation as? GatewayPin else { return nil }
            let view = MKMarkerAnnotationView(annotation: pin, reuseIdentifier: nil)
            view.canShowCallout = true
            switch pin.kind {
            case .me:
                view.markerTintColor = .systemBlue
                view.glyphImage = NSImage(systemSymbolName: "house.fill", accessibilityDescription: nil)
                view.displayPriority = .required
            case .selected:
                view.markerTintColor = .systemRed
                view.glyphImage = NSImage(systemSymbolName: "antenna.radiowaves.left.and.right", accessibilityDescription: nil)
                view.displayPriority = .required
            case .gateway:
                view.markerTintColor = .systemGray
                view.glyphImage = NSImage(systemSymbolName: "antenna.radiowaves.left.and.right", accessibilityDescription: nil)
                view.displayPriority = .defaultLow
            }
            return view
        }
    }
}

final class GatewayPin: NSObject, MKAnnotation {
    enum Kind { case me, gateway, selected }
    let coordinate: CLLocationCoordinate2D
    let title: String?
    let kind: Kind

    init(coordinate: CLLocationCoordinate2D, title: String, kind: Kind) {
        self.coordinate = coordinate
        self.title = title
        self.kind = kind
    }
}
