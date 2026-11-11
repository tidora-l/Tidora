import CoreLocation
import Foundation
import MapKit
import Observation
import SwiftUI

@Observable
@MainActor
final class MapSpotPickerViewModel: NSObject {
    static let fallbackCoordinate = CLLocationCoordinate2D(
        latitude: 30.2642,
        longitude: -97.7488
    ) // Lady Bird Lake, Austin, TX

    var cameraPosition: MapCameraPosition = .region(
        MKCoordinateRegion(
            center: fallbackCoordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.04, longitudeDelta: 0.04)
        )
    )
    var selectedCoordinate = fallbackCoordinate
    var isMapMoving = false
    var placeTitle = "Lady Bird Lake"
    var placeSubtitle = "Austin, Texas, United States"
    var spotName = "Lady Bird Lake"
    var searchText = ""
    var searchResults: [MKLocalSearchCompletion] = []
    var isSearching = false
    var authorizationStatus: CLAuthorizationStatus = .notDetermined
    var locationMessage: String?
    var isResolvingAddress = false

    private let locationManager = CLLocationManager()
    private let geocoder = CLGeocoder()
    private let completer = MKLocalSearchCompleter()
    private var reverseTask: Task<Void, Never>?
    private var didApplyInitialLocation = false
    private var autoFillSpotName = true

    override init() {
        super.init()
        locationManager.delegate = self
        locationManager.desiredAccuracy = kCLLocationAccuracyHundredMeters
        completer.delegate = self
        completer.resultTypes = [.address, .pointOfInterest]
    }

    func onAppear() {
        authorizationStatus = locationManager.authorizationStatus
        requestLocationIfNeeded()
    }

    func requestLocationIfNeeded() {
        switch locationManager.authorizationStatus {
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        case .authorizedAlways, .authorizedWhenInUse:
            locationManager.requestLocation()
            locationMessage = nil
        case .denied, .restricted:
            applyFallbackIfNeeded()
            locationMessage = "Location access is off. Showing Austin, TX."
        @unknown default:
            applyFallbackIfNeeded()
        }
    }

    func recenterOnUser() {
        switch locationManager.authorizationStatus {
        case .authorizedAlways, .authorizedWhenInUse:
            locationManager.requestLocation()
        case .notDetermined:
            locationManager.requestWhenInUseAuthorization()
        default:
            applyFallback(animated: true)
            locationMessage = "Location access is off. Showing Austin, TX."
        }
    }

    func updateSearchQuery(_ query: String) {
        searchText = query
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        isSearching = !trimmed.isEmpty
        if trimmed.isEmpty {
            searchResults = []
            completer.queryFragment = ""
            return
        }
        completer.queryFragment = trimmed
    }

    func clearSearch() {
        searchText = ""
        searchResults = []
        isSearching = false
        completer.queryFragment = ""
    }

    func updateSpotName(_ name: String) {
        spotName = name
        autoFillSpotName = false
    }

    func selectCompletion(_ completion: MKLocalSearchCompletion) {
        clearSearch()
        let request = MKLocalSearch.Request(completion: completion)
        let search = MKLocalSearch(request: request)
        search.start { [weak self] response, error in
            Task { @MainActor in
                guard let self else { return }
                if let error {
                    self.locationMessage = error.localizedDescription
                    return
                }
                guard let item = response?.mapItems.first else { return }
                let coordinate = item.placemark.coordinate
                self.autoFillSpotName = true
                self.moveCamera(to: coordinate, animated: true)
                self.selectedCoordinate = coordinate
                self.applyMapItem(item, fallbackTitle: completion.title)
            }
        }
    }

    func handleCameraChange(_ context: MapCameraUpdateContext, isSettled: Bool) {
        selectedCoordinate = context.camera.centerCoordinate
        isMapMoving = !isSettled
        guard isSettled else { return }
        scheduleReverseGeocode(for: context.camera.centerCoordinate)
    }

    private func scheduleReverseGeocode(for coordinate: CLLocationCoordinate2D) {
        reverseTask?.cancel()
        geocoder.cancelGeocode()
        isResolvingAddress = true
        reverseTask = Task {
            try? await Task.sleep(nanoseconds: 280_000_000)
            guard !Task.isCancelled else { return }
            await reverseGeocode(coordinate)
        }
    }

    private func reverseGeocode(_ coordinate: CLLocationCoordinate2D) async {
        let location = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        do {
            let marks = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<[CLPlacemark], Error>) in
                geocoder.reverseGeocodeLocation(location) { marks, error in
                    if let error {
                        continuation.resume(throwing: error)
                        return
                    }
                    continuation.resume(returning: marks ?? [])
                }
            }
            guard let mark = marks.first else {
                isResolvingAddress = false
                return
            }
            applyPlacemark(mark, coordinate: coordinate)
        } catch {
            let nsError = error as NSError
            if nsError.domain == kCLErrorDomain, nsError.code == CLError.geocodeCanceled.rawValue {
                return
            }
            placeTitle = String(format: "%.5f, %.5f", coordinate.latitude, coordinate.longitude)
            placeSubtitle = "Dropped pin"
            if autoFillSpotName {
                spotName = "Map Spot"
            }
        }
        isResolvingAddress = false
    }

    private func applyPlacemark(_ mark: CLPlacemark, coordinate: CLLocationCoordinate2D) {
        let title = mark.name
            ?? mark.areasOfInterest?.first
            ?? mark.thoroughfare
            ?? mark.locality
            ?? "Selected Spot"
        let subtitleParts = [mark.locality, mark.administrativeArea, mark.country]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
        placeTitle = title
        placeSubtitle = subtitleParts.joined(separator: ", ")
        if autoFillSpotName {
            spotName = title
        }
        selectedCoordinate = coordinate
    }

    private func applyMapItem(_ item: MKMapItem, fallbackTitle: String) {
        let mark = item.placemark
        let title = item.name ?? mark.name ?? fallbackTitle
        let subtitleParts = [mark.locality, mark.administrativeArea, mark.country]
            .compactMap { $0 }
            .filter { !$0.isEmpty }
        placeTitle = title
        placeSubtitle = subtitleParts.isEmpty ? (mark.title ?? fallbackTitle) : subtitleParts.joined(separator: ", ")
        if autoFillSpotName {
            spotName = title
        }
    }

    private func applyFallbackIfNeeded() {
        guard !didApplyInitialLocation else { return }
        applyFallback(animated: false)
    }

    private func applyFallback(animated: Bool) {
        didApplyInitialLocation = true
        placeTitle = "Lady Bird Lake"
        placeSubtitle = "Austin, Texas, United States"
        if autoFillSpotName {
            spotName = "Lady Bird Lake"
        }
        selectedCoordinate = Self.fallbackCoordinate
        moveCamera(to: Self.fallbackCoordinate, animated: animated)
    }

    private func moveCamera(to coordinate: CLLocationCoordinate2D, animated: Bool) {
        let region = MKCoordinateRegion(
            center: coordinate,
            span: MKCoordinateSpan(latitudeDelta: 0.03, longitudeDelta: 0.03)
        )
        if animated {
            withAnimation(.easeInOut(duration: 0.35)) {
                cameraPosition = .region(region)
            }
        } else {
            cameraPosition = .region(region)
        }
    }

    func makeSpotRecord() -> FishingSpotRecord {
        let name = spotName.trimmingCharacters(in: .whitespacesAndNewlines)
        let resolvedName = name.isEmpty ? placeTitle : name
        let regionLabel = placeSubtitle.split(separator: ",").first.map(String.init) ?? "Mapped"
        return FishingSpotRecord(
            id: UUID().uuidString,
            name: resolvedName,
            waterType: "Shore",
            region: regionLabel,
            note: nil,
            lastVisitedAt: Date(),
            latitude: selectedCoordinate.latitude,
            longitude: selectedCoordinate.longitude,
            address: [placeTitle, placeSubtitle]
                .filter { !$0.isEmpty }
                .joined(separator: " · ")
        )
    }
}

extension MapSpotPickerViewModel: CLLocationManagerDelegate {
    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            authorizationStatus = manager.authorizationStatus
            switch manager.authorizationStatus {
            case .authorizedAlways, .authorizedWhenInUse:
                locationMessage = nil
                manager.requestLocation()
            case .denied, .restricted:
                applyFallbackIfNeeded()
                locationMessage = "Location access is off. Showing Austin, TX."
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let location = locations.last else { return }
        Task { @MainActor in
            didApplyInitialLocation = true
            locationMessage = nil
            selectedCoordinate = location.coordinate
            moveCamera(to: location.coordinate, animated: true)
            scheduleReverseGeocode(for: location.coordinate)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            applyFallbackIfNeeded()
            if locationMessage == nil {
                locationMessage = "Could not get current location. Showing Austin, TX."
            }
        }
    }
}

extension MapSpotPickerViewModel: MKLocalSearchCompleterDelegate {
    nonisolated func completerDidUpdateResults(_ completer: MKLocalSearchCompleter) {
        Task { @MainActor in
            searchResults = Array(completer.results.prefix(8))
        }
    }

    nonisolated func completer(_ completer: MKLocalSearchCompleter, didFailWithError error: Error) {
        Task { @MainActor in
            searchResults = []
        }
    }
}
