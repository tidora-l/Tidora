import CoreLocation
import Foundation

enum DeviceLocationError: LocalizedError {
    case denied
    case unavailable

    var errorDescription: String? {
        switch self {
        case .denied:
            return "Location permission was denied."
        case .unavailable:
            return "Current location is unavailable."
        }
    }
}

@MainActor
final class DeviceLocationProvider: NSObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()
    private var continuation: CheckedContinuation<CLLocationCoordinate2D, Error>?

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyHundredMeters
    }

    func requestCurrentCoordinate() async throws -> CLLocationCoordinate2D {
        if let continuation {
            continuation.resume(throwing: DeviceLocationError.unavailable)
            self.continuation = nil
        }

        return try await withCheckedThrowingContinuation { continuation in
            self.continuation = continuation
            switch manager.authorizationStatus {
            case .authorizedAlways, .authorizedWhenInUse:
                manager.requestLocation()
            case .notDetermined:
                manager.requestWhenInUseAuthorization()
            case .denied, .restricted:
                self.continuation = nil
                continuation.resume(throwing: DeviceLocationError.denied)
            @unknown default:
                self.continuation = nil
                continuation.resume(throwing: DeviceLocationError.unavailable)
            }
        }
    }

    nonisolated func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        Task { @MainActor in
            switch manager.authorizationStatus {
            case .authorizedAlways, .authorizedWhenInUse:
                manager.requestLocation()
            case .denied, .restricted:
                resumeFailure(.denied)
            default:
                break
            }
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        Task { @MainActor in
            guard let coordinate = locations.last?.coordinate else {
                resumeFailure(.unavailable)
                return
            }
            resumeSuccess(coordinate)
        }
    }

    nonisolated func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        Task { @MainActor in
            resumeFailure(.unavailable)
        }
    }

    private func resumeSuccess(_ coordinate: CLLocationCoordinate2D) {
        continuation?.resume(returning: coordinate)
        continuation = nil
    }

    private func resumeFailure(_ error: DeviceLocationError) {
        continuation?.resume(throwing: error)
        continuation = nil
    }
}
