// The phone as the app sees it, for Tapnaut's open_link, permissions, location and settings steps.
// Opened by the link sampleshop://device?from=...
import AVFoundation
import CoreLocation
import SwiftUI

final class Where: NSObject, ObservableObject, CLLocationManagerDelegate {
    @Published var text = "Location: unknown"
    private let manager = CLLocationManager()

    func start() {
        manager.delegate = self
        manager.requestWhenInUseAuthorization()
        manager.startUpdatingLocation()
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let l = locations.last else { return }
        text = String(format: "Location: %.4f, %.4f", l.coordinate.latitude, l.coordinate.longitude)
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        switch manager.authorizationStatus {
        case .denied, .restricted: text = "Location: not allowed"
        case .authorizedWhenInUse, .authorizedAlways: manager.startUpdatingLocation()
        default: break
        }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {}
}

struct DeviceView: View {
    let from: String
    @StateObject private var place = Where()
    @Environment(\.colorScheme) private var scheme
    @Environment(\.dynamicTypeSize) private var size

    private var camera: String {
        switch AVCaptureDevice.authorizationStatus(for: .video) {
        case .authorized: return "allowed"
        case .denied, .restricted: return "denied"
        default: return "not asked"
        }
    }

    var body: some View {
        GeometryReader { geo in
            // Read again every second: permissions and settings change from outside the app.
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                List {
                    // First: with the largest text the list is two pages, and the last lines were
                    // out of sight (iOS runs #57, #59).
                    Text("Orientation: \(geo.size.width > geo.size.height ? "landscape" : "portrait")")
                    Text("Language: \(Locale.preferredLanguages.first ?? "?")")
                    Text("Opened by link: \(from)")
                    Text("Camera: \(camera)")
                    Text(place.text)
                    Text("Dark mode: \(scheme == .dark ? "on" : "off")")
                    Text("Text size: \(String(describing: size))")
                }
                .navigationTitle("Device")
            }
        }
        .onAppear { place.start() }
    }
}
