import CoreLocation
import Foundation
import SwiftData

nonisolated enum WeatherProvider: String, Codable, Equatable, Sendable {
    case weatherKit
    case manual
    case none
}

nonisolated enum WeatherLocationSource: String, Codable, Equatable, Sendable {
    case tripSnapshot
    case userChosen
    case currentLocation
    case skipped
}

nonisolated enum WeatherFetchStatus: String, Codable, Equatable, Sendable {
    case idle
    case fetching
    case succeeded
    case failed
    case skipped
    case draft
}

nonisolated enum WeatherTimeMatchStatus: String, Codable, Equatable, Sendable {
    case matched
    case mismatched
    case unknown
    case notApplicable
}

nonisolated enum WeatherFieldKey: String, Codable, CaseIterable, Identifiable, Sendable {
    case condition
    case airTemperatureC
    case humidity
    case windSpeedMps
    case windDirectionDegrees
    case airPressureHPa
    case windGustMps
    case cloudCover
    case pressureTrend
    case apparentTemperatureC
    case precipitationIntensityMmh

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .condition: return "Condition"
        case .airTemperatureC: return "Air Temperature"
        case .humidity: return "Humidity"
        case .windSpeedMps: return "Wind Speed"
        case .windDirectionDegrees: return "Wind Direction"
        case .airPressureHPa: return "Air Pressure"
        case .windGustMps: return "Wind Gust"
        case .cloudCover: return "Cloud Cover"
        case .pressureTrend: return "Pressure Trend"
        case .apparentTemperatureC: return "Apparent Temperature"
        case .precipitationIntensityMmh: return "Precipitation Intensity"
        }
    }

    var isPrimary: Bool {
        switch self {
        case .condition, .airTemperatureC, .humidity, .windSpeedMps, .windDirectionDegrees, .airPressureHPa:
            return true
        default:
            return false
        }
    }
}

nonisolated enum WeatherConditionOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case clear = "Clear"
    case mostlyClear = "Mostly Clear"
    case partlyCloudy = "Partly Cloudy"
    case mostlyCloudy = "Mostly Cloudy"
    case cloudy = "Cloudy"
    case foggy = "Foggy"
    case haze = "Haze"
    case windy = "Windy"
    case drizzle = "Drizzle"
    case rain = "Rain"
    case heavyRain = "Heavy Rain"
    case snow = "Snow"
    case sleet = "Sleet"
    case thunderstorms = "Thunderstorms"
    case unknown = "Unknown"

    var id: String { rawValue }
}

nonisolated enum PressureTrendOption: String, Codable, CaseIterable, Identifiable, Sendable {
    case rising = "Rising"
    case falling = "Falling"
    case steady = "Steady"
    case unknown = "Unknown"

    var id: String { rawValue }
}

/// Canonical weather values. Missing service data stays nil — never coerced to zero.
nonisolated struct WeatherValues: Codable, Equatable, Hashable, Sendable {
    var condition: String?
    /// Celsius
    var airTemperatureC: Double?
    /// Relative humidity 0...1
    var humidity: Double?
    /// Meters per second
    var windSpeedMps: Double?
    /// Degrees from north, 0...360
    var windDirectionDegrees: Double?
    /// Hectopascals / millibars
    var airPressureHPa: Double?
    /// Meters per second
    var windGustMps: Double?
    /// 0...1
    var cloudCover: Double?
    var pressureTrend: String?
    /// Celsius — air feels-like, never labeled as water temperature
    var apparentTemperatureC: Double?
    /// Millimeters per hour
    var precipitationIntensityMmh: Double?

    static let empty = WeatherValues()

    func value(for key: WeatherFieldKey) -> Double? {
        switch key {
        case .condition, .pressureTrend:
            return nil
        case .airTemperatureC: return airTemperatureC
        case .humidity: return humidity
        case .windSpeedMps: return windSpeedMps
        case .windDirectionDegrees: return windDirectionDegrees
        case .airPressureHPa: return airPressureHPa
        case .windGustMps: return windGustMps
        case .cloudCover: return cloudCover
        case .apparentTemperatureC: return apparentTemperatureC
        case .precipitationIntensityMmh: return precipitationIntensityMmh
        }
    }

    func stringValue(for key: WeatherFieldKey) -> String? {
        switch key {
        case .condition: return condition
        case .pressureTrend: return pressureTrend
        default: return nil
        }
    }

    mutating func setString(_ value: String?, for key: WeatherFieldKey) {
        switch key {
        case .condition: condition = value
        case .pressureTrend: pressureTrend = value
        default: break
        }
    }

    mutating func setValue(_ value: Double?, for key: WeatherFieldKey) {
        switch key {
        case .condition, .pressureTrend:
            break
        case .airTemperatureC: airTemperatureC = value
        case .humidity: humidity = value
        case .windSpeedMps: windSpeedMps = value
        case .windDirectionDegrees: windDirectionDegrees = value
        case .airPressureHPa: airPressureHPa = value
        case .windGustMps: windGustMps = value
        case .cloudCover: cloudCover = value
        case .apparentTemperatureC: apparentTemperatureC = value
        case .precipitationIntensityMmh: precipitationIntensityMmh = value
        }
    }

    func differingFields(from other: WeatherValues) -> Set<WeatherFieldKey> {
        var keys = Set<WeatherFieldKey>()
        for key in WeatherFieldKey.allCases {
            switch key {
            case .condition, .pressureTrend:
                if stringValue(for: key) != other.stringValue(for: key) {
                    keys.insert(key)
                }
            default:
                if !Self.optionalDoublesEqual(value(for: key), other.value(for: key)) {
                    keys.insert(key)
                }
            }
        }
        return keys
    }

    private static func optionalDoublesEqual(_ a: Double?, _ b: Double?) -> Bool {
        switch (a, b) {
        case (nil, nil): return true
        case let (x?, y?): return abs(x - y) < 0.000_1
        default: return false
        }
    }
}

nonisolated struct WeatherSnapshotPayload: Codable, Equatable, Identifiable, Sendable {
    var id: String
    var tripID: String
    var provider: WeatherProvider
    var latitude: Double?
    var longitude: Double?
    var locationName: String?
    var locationSource: WeatherLocationSource
    var tripEndedAt: Date?
    var weatherDate: Date?
    var fetchedAt: Date?
    var confirmedAt: Date?
    var rawData: WeatherValues
    var confirmedData: WeatherValues
    var modifiedFields: [String]
    var manuallyEnteredFields: [String]
    var fetchStatus: WeatherFetchStatus
    var timeMatchStatus: WeatherTimeMatchStatus
    var attributionText: String?
    var isDraft: Bool
    var updatedAt: Date?

    var coordinate: CLLocationCoordinate2D? {
        guard let latitude, let longitude else { return nil }
        return CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var dataOriginLabel: String {
        if provider == .manual || (!manuallyEnteredFields.isEmpty && modifiedFields.count == manuallyEnteredFields.count && rawData == .empty) {
            return "Manual"
        }
        if !modifiedFields.isEmpty || !manuallyEnteredFields.isEmpty {
            return "Edited"
        }
        if provider == .weatherKit && fetchStatus == .succeeded {
            return "Automatic"
        }
        if fetchStatus == .skipped || provider == .none {
            return "Manual"
        }
        return "Automatic"
    }
}

@Model
final class WeatherSnapshotRecord {
    @Attribute(.unique) var id: String
    var tripID: String
    var providerRaw: String
    var latitude: Double?
    var longitude: Double?
    var locationName: String?
    var locationSourceRaw: String
    var tripEndedAt: Date?
    var weatherDate: Date?
    var fetchedAt: Date?
    var confirmedAt: Date?
    var rawDataJSON: Data
    var confirmedDataJSON: Data
    var modifiedFieldsJSON: Data
    var manuallyEnteredFieldsJSON: Data
    var fetchStatusRaw: String
    var timeMatchStatusRaw: String
    var attributionText: String?
    var isDraft: Bool

    init(payload: WeatherSnapshotPayload) throws {
        id = payload.id
        tripID = payload.tripID
        providerRaw = payload.provider.rawValue
        latitude = payload.latitude
        longitude = payload.longitude
        locationName = payload.locationName
        locationSourceRaw = payload.locationSource.rawValue
        tripEndedAt = payload.tripEndedAt
        weatherDate = payload.weatherDate
        fetchedAt = payload.fetchedAt
        confirmedAt = payload.confirmedAt
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        rawDataJSON = try encoder.encode(payload.rawData)
        confirmedDataJSON = try encoder.encode(payload.confirmedData)
        modifiedFieldsJSON = try encoder.encode(payload.modifiedFields)
        manuallyEnteredFieldsJSON = try encoder.encode(payload.manuallyEnteredFields)
        fetchStatusRaw = payload.fetchStatus.rawValue
        timeMatchStatusRaw = payload.timeMatchStatus.rawValue
        attributionText = payload.attributionText
        isDraft = payload.isDraft
    }

    func apply(_ payload: WeatherSnapshotPayload) throws {
        id = payload.id
        tripID = payload.tripID
        providerRaw = payload.provider.rawValue
        latitude = payload.latitude
        longitude = payload.longitude
        locationName = payload.locationName
        locationSourceRaw = payload.locationSource.rawValue
        tripEndedAt = payload.tripEndedAt
        weatherDate = payload.weatherDate
        fetchedAt = payload.fetchedAt
        confirmedAt = payload.confirmedAt
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        rawDataJSON = try encoder.encode(payload.rawData)
        confirmedDataJSON = try encoder.encode(payload.confirmedData)
        modifiedFieldsJSON = try encoder.encode(payload.modifiedFields)
        manuallyEnteredFieldsJSON = try encoder.encode(payload.manuallyEnteredFields)
        fetchStatusRaw = payload.fetchStatus.rawValue
        timeMatchStatusRaw = payload.timeMatchStatus.rawValue
        attributionText = payload.attributionText
        isDraft = payload.isDraft
    }

    func toPayload() throws -> WeatherSnapshotPayload {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return WeatherSnapshotPayload(
            id: id,
            tripID: tripID,
            provider: WeatherProvider(rawValue: providerRaw) ?? .none,
            latitude: latitude,
            longitude: longitude,
            locationName: locationName,
            locationSource: WeatherLocationSource(rawValue: locationSourceRaw) ?? .skipped,
            tripEndedAt: tripEndedAt,
            weatherDate: weatherDate,
            fetchedAt: fetchedAt,
            confirmedAt: confirmedAt,
            rawData: try decoder.decode(WeatherValues.self, from: rawDataJSON),
            confirmedData: try decoder.decode(WeatherValues.self, from: confirmedDataJSON),
            modifiedFields: try decoder.decode([String].self, from: modifiedFieldsJSON),
            manuallyEnteredFields: try decoder.decode([String].self, from: manuallyEnteredFieldsJSON),
            fetchStatus: WeatherFetchStatus(rawValue: fetchStatusRaw) ?? .idle,
            timeMatchStatus: WeatherTimeMatchStatus(rawValue: timeMatchStatusRaw) ?? .unknown,
            attributionText: attributionText,
            isDraft: isDraft,
            updatedAt: confirmedAt ?? fetchedAt ?? weatherDate
        )
    }
}
