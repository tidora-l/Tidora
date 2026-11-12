import CoreLocation
import Foundation

struct WeatherFetchRequest: Equatable {
    var coordinate: CLLocationCoordinate2D
    var locationName: String?
    var tripEndedAt: Date

    static func == (lhs: WeatherFetchRequest, rhs: WeatherFetchRequest) -> Bool {
        lhs.coordinate.latitude == rhs.coordinate.latitude
            && lhs.coordinate.longitude == rhs.coordinate.longitude
            && lhs.locationName == rhs.locationName
            && lhs.tripEndedAt == rhs.tripEndedAt
    }
}

nonisolated struct WeatherFetchResult: Equatable, Sendable {
    var values: WeatherValues
    var weatherDate: Date
    var fetchedAt: Date
    var provider: WeatherProvider
    var attributionText: String
}

nonisolated enum WeatherServiceError: LocalizedError, Sendable {
    case unavailable
    case requestFailed(String)
    case missingLocation

    var errorDescription: String? {
        switch self {
        case .unavailable:
            return "Weather service is unavailable."
        case .requestFailed(let message):
            return message
        case .missingLocation:
            return "No location is available for weather."
        }
    }
}

protocol WeatherPort {
    func fetchCurrentWeather(for request: WeatherFetchRequest) async throws -> WeatherFetchResult
}
