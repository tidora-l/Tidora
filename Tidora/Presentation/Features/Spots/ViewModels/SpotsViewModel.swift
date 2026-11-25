import CoreLocation
import Foundation
import MapKit
import Observation
import SwiftUI

enum SpotsDisplayMode: Equatable {
    case map
    case list
}

struct TripMapMarker: Identifiable, Equatable {
    let id: String
    let trip: TripSession
    let coordinate: CLLocationCoordinate2D
    let title: String
    let catchCount: Int
    let activeSeconds: TimeInterval

    static func == (lhs: TripMapMarker, rhs: TripMapMarker) -> Bool {
        lhs.id == rhs.id
    }
}

@Observable
@MainActor
final class SpotsViewModel {
    private(set) var completedTrips: [TripSession] = []
    private(set) var displayMode: SpotsDisplayMode = .map
    private(set) var selectedTripID: String?
    private(set) var errorMessage: String?

    var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 30.2642, longitude: -97.7488),
            span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.12)
        )
    )

    /// Default region used by the post-login MapKit prewarmer.
    var prewarmRegion: MKCoordinateRegion {
        MKCoordinateRegion(
            center: CLLocationCoordinate2D(latitude: 30.2642, longitude: -97.7488),
            span: MKCoordinateSpan(latitudeDelta: 0.12, longitudeDelta: 0.12)
        )
    }

    /// Load trip markers early so the first Spots visit only pays for map chrome.
    func prewarmDataIfNeeded() {
        refresh(force: false)
    }

    private let tripStore: TripSessionPort
    private let weatherSnapshotStore: WeatherSnapshotPort
    private let cloudSync: CloudSyncCoordinator?
    private let locationManager = CLLocationManager()
    /// Avoid re-fitting markers after the angler (or Map) already owns the camera.
    private var didPerformInitialCameraFit = false

    init(
        catalog: FishingCatalogPort,
        tripStore: TripSessionPort,
        weatherSnapshotStore: WeatherSnapshotPort,
        cloudSync: CloudSyncCoordinator? = nil
    ) {
        self.tripStore = tripStore
        self.weatherSnapshotStore = weatherSnapshotStore
        self.cloudSync = cloudSync
        _ = catalog
    }

    func weatherSnapshot(for tripID: String) -> WeatherSnapshotPayload? {
        try? weatherSnapshotStore.loadSnapshot(tripID: tripID)
    }

    var selectedTrip: TripSession? {
        guard let selectedTripID else { return nil }
        return completedTrips.first { $0.id == selectedTripID }
    }

    var mapMarkers: [TripMapMarker] {
        completedTrips.compactMap { trip in
            guard let coordinate = trip.spot?.coordinate else { return nil }
            let recap = TripTimelineCalculator.makeRecap(trip: trip)
            return TripMapMarker(
                id: trip.id,
                trip: trip,
                coordinate: coordinate,
                title: trip.spot?.name ?? "Trip",
                catchCount: recap.catchCount,
                activeSeconds: recap.effectiveFishingSeconds
            )
        }
    }

    var showDetailCard: Bool {
        displayMode == .map && selectedTrip != nil
    }

    var showEmptyGuide: Bool {
        displayMode == .map && mapMarkers.isEmpty && selectedTrip == nil
    }

    func onAppear() {
        refresh(force: false)
        requestLocationIfNeeded()
    }

    /// Pull-to-refresh: sync cloud trips first, then rebuild markers from local store.
    func refreshFromPull() async {
        if let cloudSync {
            do {
                try await cloudSync.syncNow()
            } catch {
                if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
            }
        }
        refresh(force: true)
    }

    func refresh(force: Bool = true) {
        let gate = DataFreshnessGate.shared
        guard gate.begin(
            .spotsTrips,
            ttl: DataFreshnessGate.TTL.localTrips,
            force: force || completedTrips.isEmpty
        ) else {
            return
        }
        do {
            completedTrips = try tripStore.loadCompletedTrips().sorted { $0.startedAt > $1.startedAt }
            errorMessage = nil
            if let selectedTripID, !completedTrips.contains(where: { $0.id == selectedTripID }) {
                self.selectedTripID = nil
            }
            fitMapToMarkersIfNeeded()
            gate.end(.spotsTrips, success: true)
        } catch {
            gate.end(.spotsTrips, success: false)
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    func showMap() {
        displayMode = .map
    }

    func showList() {
        displayMode = .list
        clearSelection()
    }

    func selectTrip(_ trip: TripSession) {
        selectedTripID = trip.id
        displayMode = .map
        if let coordinate = trip.spot?.coordinate {
            moveCamera(to: coordinate, span: 0.04, animated: true)
        }
    }

    func clearSelection() {
        selectedTripID = nil
    }

    func deleteTripRecord(id: String) async {
        do {
            if let cloudSync {
                try await cloudSync.deleteTrip(id: id)
            } else {
                try tripStore.deleteCompletedTrip(id: id)
                try? weatherSnapshotStore.deleteSnapshots(tripID: id)
            }
            if selectedTripID == id {
                selectedTripID = nil
            }
            DataFreshnessGate.shared.invalidate(.spotsTrips, .insightsTrips)
            refresh(force: true)
        } catch {
            if !NetworkError.isCancellation(error) { errorMessage = error.localizedDescription }
        }
    }

    func recenterOnUser() {
        switch locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            if let location = locationManager.location {
                moveCamera(to: location.coordinate, span: 0.05, animated: true)
            } else {
                locationManager.requestLocation()
            }
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        default:
            break
        }
    }

    private func requestLocationIfNeeded() {
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        if locationManager.authorizationStatus == .notDetermined {
            locationManager.requestWhenInUseAuthorization()
        }
    }

    private func fitMapToMarkersIfNeeded() {
        guard !didPerformInitialCameraFit else { return }
        guard selectedTripID == nil else { return }
        let coordinates = mapMarkers.map(\.coordinate)
        guard !coordinates.isEmpty else { return }
        if coordinates.count == 1, let only = coordinates.first {
            moveCamera(to: only, span: 0.06, animated: false)
            didPerformInitialCameraFit = true
            return
        }
        var rect = MKMapRect.null
        for coordinate in coordinates {
            let point = MKMapPoint(coordinate)
            rect = rect.union(MKMapRect(origin: point, size: MKMapSize(width: 0, height: 0)))
        }
        let padded = rect.insetBy(dx: -max(rect.size.width * 0.3, 800), dy: -max(rect.size.height * 0.3, 800))
        cameraPosition = .region(MKCoordinateRegion(padded))
        didPerformInitialCameraFit = true
    }

    private func moveCamera(to coordinate: CLLocationCoordinate2D, span: Double, animated: Bool) {
        let region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: span, longitudeDelta: span)
        )
        if animated {
            withAnimation(.easeInOut(duration: 0.3)) {
                cameraPosition = .region(region)
            }
        } else {
            cameraPosition = .region(region)
        }
    }
}
