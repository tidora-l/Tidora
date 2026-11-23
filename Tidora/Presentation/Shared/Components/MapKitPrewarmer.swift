import MapKit
import SwiftUI
import UIKit

/// Warms MapKit (Metal renderer + first tile pipeline) after login so the first
/// visit to the Spots map tab does not hitch on framework / tile startup.
enum MapKitPrewarmer {
    private static var warmed = false
    private static var retainedMapView: MKMapView?

    static func warmIfNeeded(
        region: MKCoordinateRegion = MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 30.2642, longitude: -97.7488),
            span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.12)
        )
    ) {
        guard !warmed else { return }
        warmed = true

        // Snapshotter pulls MapKit + tile services off the critical path.
        let options = MKMapSnapshotter.Options()
        options.region = region
        options.size = CGSize(width: 128, height: 128)
        options.scale = UIScreen.main.scale
        options.mapType = .standard
        MKMapSnapshotter(options: options).start { _, _ in }

        // A real MKMapView warms the same Metal path SwiftUI `Map` uses.
        DispatchQueue.main.async {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            guard let window = scenes.flatMap(\.windows).first(where: \.isKeyWindow)
                ?? scenes.flatMap(\.windows).first else {
                warmed = false
                return
            }

            let mapView = MKMapView(frame: CGRect(x: 0, y: 0, width: 2, height: 2))
            mapView.isHidden = true
            mapView.alpha = 0
            mapView.isUserInteractionEnabled = false
            mapView.isAccessibilityElement = false
            mapView.mapType = .standard
            mapView.pointOfInterestFilter = .excludingAll
            mapView.setRegion(region, animated: false)
            window.addSubview(mapView)
            retainedMapView = mapView

            // Keep it alive briefly so the renderer finishes first layout/tiles,
            // then drop it. Spots tab will mount its own SwiftUI Map afterward.
            DispatchQueue.main.asyncAfter(deadline: .now() + 2.5) {
                retainedMapView?.removeFromSuperview()
                retainedMapView = nil
            }
        }
    }
}

/// Tiny off-screen SwiftUI Map used once after authentication to pre-create
/// the MapKit bridge that TabView would otherwise initialize on first Spots visit.
struct MapKitSwiftUIPrewarmView: View {
    var body: some View {
        Map(initialPosition: .region(
            MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 30.2642, longitude: -97.7488),
                span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.12)
            )
        ))
        .mapStyle(.standard(elevation: .realistic))
        .frame(width: 2, height: 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
