import Foundation

enum WeatherValidator {
    static func validate(values: WeatherValues, texts: [WeatherFieldKey: String]) -> [WeatherFieldKey: String] {
        var errors: [WeatherFieldKey: String] = [:]

        if let humidityText = texts[.humidity], !humidityText.isEmpty {
            if let value = Double(humidityText) {
                if value < 0 || value > 100 {
                    errors[.humidity] = "Humidity must be between 0 and 100%."
                }
            } else {
                errors[.humidity] = "Enter a valid humidity percentage."
            }
        }

        if let cloudText = texts[.cloudCover], !cloudText.isEmpty {
            if let value = Double(cloudText) {
                if value < 0 || value > 100 {
                    errors[.cloudCover] = "Cloud cover must be between 0 and 100%."
                }
            } else {
                errors[.cloudCover] = "Enter a valid cloud cover percentage."
            }
        }

        for key in [WeatherFieldKey.windSpeedMps, .windGustMps] {
            if let text = texts[key], !text.isEmpty {
                if let value = Double(text) {
                    if value < 0 {
                        errors[key] = "\(key.displayName) cannot be negative."
                    }
                } else {
                    errors[key] = "Enter a valid \(key.displayName.lowercased())."
                }
            }
        }

        if let pressureText = texts[.airPressureHPa], !pressureText.isEmpty {
            if let value = Double(pressureText) {
                if value <= 0 {
                    errors[.airPressureHPa] = "Air pressure must be greater than 0."
                }
            } else {
                errors[.airPressureHPa] = "Enter a valid air pressure."
            }
        }

        for key in [WeatherFieldKey.airTemperatureC, .apparentTemperatureC] {
            if let text = texts[key], !text.isEmpty, Double(text) == nil {
                errors[key] = "Enter a valid temperature."
            }
        }

        if let precipText = texts[.precipitationIntensityMmh], !precipText.isEmpty {
            if let value = Double(precipText) {
                if value < 0 {
                    errors[.precipitationIntensityMmh] = "Precipitation intensity cannot be negative."
                }
            } else {
                errors[.precipitationIntensityMmh] = "Enter a valid precipitation intensity."
            }
        }

        _ = values
        return errors
    }
}
