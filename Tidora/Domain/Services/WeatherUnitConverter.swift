import Foundation

nonisolated enum MeasurementSystemPreference: String, Codable, Equatable, Sendable {
    case metric
    case imperial

    static func resolved(from preferences: PreferencesStore) -> MeasurementSystemPreference {
        if let raw = preferences.string(forKey: AppPreferenceKey.measurementSystem),
           let value = MeasurementSystemPreference(rawValue: raw) {
            return value
        }
        // Default to international (metric) units unless the angler picks Imperial.
        return .metric
    }
}

/// App UserDefaults keys. Named to avoid clashing with SwiftUI's `PreferenceKey`.
nonisolated enum AppPreferenceKey {
    static let measurementSystem = "MeasurementSystem"
    static let localAnglerDisplayName = "LocalAnglerDisplayName"
    /// Short personal signature under the email on the Angler profile (max 23 chars).
    static let localAnglerSignature = "LocalAnglerSignature"
    static let weatherTimeMatchWindowMinutes = "WeatherTimeMatchWindowMinutes"
    /// When true, each catch photo logged while fishing is also saved to the Photos library.
    static let saveCatchPhotosToAlbum = "SaveCatchPhotosToAlbum"
}

nonisolated enum WeatherUnitConverter {
    static func temperatureDisplay(celsius: Double?, system: MeasurementSystemPreference) -> String? {
        guard let celsius else { return nil }
        switch system {
        case .metric:
            return String(format: "%.1f°C", celsius)
        case .imperial:
            return String(format: "%.1f°F", celsius * 9 / 5 + 32)
        }
    }

    static func temperatureInputToCelsius(_ text: String, system: MeasurementSystemPreference) -> Double? {
        guard let value = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        switch system {
        case .metric: return value
        case .imperial: return (value - 32) * 5 / 9
        }
    }

    static func temperatureCelsiusToInput(_ celsius: Double?, system: MeasurementSystemPreference) -> String {
        guard let celsius else { return "" }
        switch system {
        case .metric:
            return formatNumber(celsius)
        case .imperial:
            return formatNumber(celsius * 9 / 5 + 32)
        }
    }

    static func windDisplay(mps: Double?, system: MeasurementSystemPreference) -> String? {
        guard let mps else { return nil }
        switch system {
        case .metric:
            let kph = mps * 3.6
            return String(format: "%.1f km/h", kph)
        case .imperial:
            let mph = mps * 2.236_94
            return String(format: "%.1f mph", mph)
        }
    }

    static func windInputToMps(_ text: String, system: MeasurementSystemPreference) -> Double? {
        guard let value = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        switch system {
        case .metric: return value / 3.6
        case .imperial: return value / 2.236_94
        }
    }

    static func windMpsToInput(_ mps: Double?, system: MeasurementSystemPreference) -> String {
        guard let mps else { return "" }
        switch system {
        case .metric:
            return formatNumber(mps * 3.6)
        case .imperial:
            return formatNumber(mps * 2.236_94)
        }
    }

    static func humidityPercentInput(_ fraction: Double?) -> String {
        guard let fraction else { return "" }
        return formatNumber(fraction * 100)
    }

    static func humidityFraction(fromPercentText text: String) -> Double? {
        guard let value = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        return value / 100
    }

    static func pressureDisplay(hPa: Double?) -> String? {
        guard let hPa else { return nil }
        return String(format: "%.1f hPa", hPa)
    }

    static func precipitationDisplay(mmh: Double?, system: MeasurementSystemPreference) -> String? {
        guard let mmh else { return nil }
        switch system {
        case .metric:
            return String(format: "%.2f mm/h", mmh)
        case .imperial:
            return String(format: "%.2f in/h", mmh / 25.4)
        }
    }

    static func precipitationInputToMmh(_ text: String, system: MeasurementSystemPreference) -> Double? {
        guard let value = Double(text.trimmingCharacters(in: .whitespacesAndNewlines)) else { return nil }
        switch system {
        case .metric: return value
        case .imperial: return value * 25.4
        }
    }

    static func precipitationMmhToInput(_ mmh: Double?, system: MeasurementSystemPreference) -> String {
        guard let mmh else { return "" }
        switch system {
        case .metric: return formatNumber(mmh)
        case .imperial: return formatNumber(mmh / 25.4)
        }
    }

    static func windDirectionLabel(degrees: Double?) -> String? {
        guard let degrees else { return nil }
        let dirs = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        let index = Int((degrees.truncatingRemainder(dividingBy: 360) / 22.5).rounded()) % 16
        return dirs[index]
    }

    static func degrees(fromDirectionLabel label: String) -> Double? {
        let dirs = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        guard let index = dirs.firstIndex(of: label.uppercased()) else { return nil }
        return Double(index) * 22.5
    }

    static let windDirectionOptions = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]

    private static func formatNumber(_ value: Double) -> String {
        String(format: "%.1f", value)
    }
}
