import CoreLocation
import Foundation
import WeatherKit

final class WeatherKitService: WeatherPort {
    private let service = WeatherService.shared

    func fetchCurrentWeather(for request: WeatherFetchRequest) async throws -> WeatherFetchResult {
        let location = CLLocation(
            latitude: request.coordinate.latitude,
            longitude: request.coordinate.longitude
        )

        do {
            let current = try await service.weather(for: location, including: .current)
            let values = mapValues(from: current)
            return WeatherFetchResult(
                values: values,
                weatherDate: current.date,
                fetchedAt: Date(),
                provider: .weatherKit,
                attributionText: "Weather data provided by Apple Weather. Learn more at weatherkit.apple.com/legal-attribution.html"
            )
        } catch {
            let nsError = error as NSError
            let detail = "\(nsError.domain) (\(nsError.code)): \(error.localizedDescription)"
            AppLogger.error("WeatherKit request failed: \(detail)")
            throw WeatherServiceError.requestFailed(detail)
        }
    }

    private func mapValues(from current: CurrentWeather) -> WeatherValues {
        var values = WeatherValues()
        values.condition = mapCondition(current.condition)
        values.airTemperatureC = current.temperature.converted(to: .celsius).value
        values.humidity = current.humidity
        values.windSpeedMps = current.wind.speed.converted(to: .metersPerSecond).value
        values.windDirectionDegrees = current.wind.direction.converted(to: .degrees).value
        values.airPressureHPa = current.pressure.converted(to: .hectopascals).value
        if let gust = current.wind.gust {
            values.windGustMps = gust.converted(to: .metersPerSecond).value
        }
        values.cloudCover = current.cloudCover
        values.pressureTrend = mapPressureTrend(current.pressureTrend)
        values.apparentTemperatureC = current.apparentTemperature.converted(to: .celsius).value

        // WeatherKit exposes precipitation intensity; keep nil if conversion is unavailable.
        let precip = current.precipitationIntensity
        values.precipitationIntensityMmh = precip.value

        return values
    }

    private func mapCondition(_ condition: WeatherCondition) -> String {
        // Prefer human-readable description from WeatherKit, then normalize to known options.
        let description = condition.description.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalized = description.lowercased()

        if normalized.contains("thunder") { return WeatherConditionOption.thunderstorms.rawValue }
        if normalized.contains("heavy rain") { return WeatherConditionOption.heavyRain.rawValue }
        if normalized.contains("drizzle") { return WeatherConditionOption.drizzle.rawValue }
        if normalized.contains("rain") { return WeatherConditionOption.rain.rawValue }
        if normalized.contains("snow") || normalized.contains("flurries") {
            return WeatherConditionOption.snow.rawValue
        }
        if normalized.contains("sleet") || normalized.contains("wintry") || normalized.contains("freezing") {
            return WeatherConditionOption.sleet.rawValue
        }
        if normalized.contains("fog") { return WeatherConditionOption.foggy.rawValue }
        if normalized.contains("haze") || normalized.contains("smoke") {
            return WeatherConditionOption.haze.rawValue
        }
        if normalized.contains("wind") || normalized.contains("breezy") {
            return WeatherConditionOption.windy.rawValue
        }
        if normalized.contains("mostly cloudy") { return WeatherConditionOption.mostlyCloudy.rawValue }
        if normalized.contains("partly cloudy") { return WeatherConditionOption.partlyCloudy.rawValue }
        if normalized.contains("mostly clear") { return WeatherConditionOption.mostlyClear.rawValue }
        if normalized.contains("cloudy") { return WeatherConditionOption.cloudy.rawValue }
        if normalized.contains("clear") { return WeatherConditionOption.clear.rawValue }

        if description.isEmpty {
            return WeatherConditionOption.unknown.rawValue
        }
        return description
    }

    private func mapPressureTrend(_ trend: PressureTrend) -> String {
        switch trend {
        case .rising:
            return PressureTrendOption.rising.rawValue
        case .falling:
            return PressureTrendOption.falling.rawValue
        case .steady:
            return PressureTrendOption.steady.rawValue
        default:
            return PressureTrendOption.unknown.rawValue
        }
    }
}
