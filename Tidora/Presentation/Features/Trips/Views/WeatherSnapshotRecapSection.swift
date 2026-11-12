import SwiftUI

struct WeatherSnapshotRecapSection: View {
    let snapshot: WeatherSnapshotPayload
    @State private var showFieldSources = false

    private var system: MeasurementSystemPreference {
        MeasurementSystemPreference.resolved(from: UserDefaultsPreferencesStore())
    }

    var body: some View {
        Section {
            LabeledContent("Origin", value: snapshot.dataOriginLabel)
            LabeledContent("Provider", value: providerLabel)
            if let weatherDate = snapshot.weatherDate {
                LabeledContent("Weather time", value: format(weatherDate))
            }
            LabeledContent("Time match", value: matchLabel)

            primaryRows

            if showFieldSources {
                fieldSourceRows
            }

            Button(showFieldSources ? "Hide Field Sources" : "Show Field Sources") {
                showFieldSources.toggle()
            }

            if let attribution = snapshot.attributionText, snapshot.provider == .weatherKit {
                Text(attribution)
                    .font(.caption2)
                    .foregroundStyle(.secondary)
            }

            Text("This is an end-of-trip weather snapshot, not per-catch or per-lure weather.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        } header: {
            Text("Weather Conditions")
        }
    }

    @ViewBuilder
    private var primaryRows: some View {
        if let condition = snapshot.confirmedData.condition {
            LabeledContent("Condition", value: condition)
        }
        if let temperature = WeatherUnitConverter.temperatureDisplay(
            celsius: snapshot.confirmedData.airTemperatureC,
            system: system
        ) {
            LabeledContent("Air Temperature", value: temperature)
        }
        if let humidity = snapshot.confirmedData.humidity {
            LabeledContent("Humidity", value: String(format: "%.0f%%", humidity * 100))
        }
        if let wind = WeatherUnitConverter.windDisplay(
            mps: snapshot.confirmedData.windSpeedMps,
            system: system
        ) {
            LabeledContent("Wind Speed", value: wind)
        }
        if let direction = WeatherUnitConverter.windDirectionLabel(
            degrees: snapshot.confirmedData.windDirectionDegrees
        ) {
            LabeledContent("Wind Direction", value: direction)
        }
        if let pressure = WeatherUnitConverter.pressureDisplay(hPa: snapshot.confirmedData.airPressureHPa) {
            LabeledContent("Air Pressure", value: pressure)
        }
    }

    @ViewBuilder
    private var fieldSourceRows: some View {
        ForEach(WeatherFieldKey.allCases) { key in
            let hasConfirmed: Bool = {
                switch key {
                case .condition, .pressureTrend:
                    return snapshot.confirmedData.stringValue(for: key) != nil
                default:
                    return snapshot.confirmedData.value(for: key) != nil
                }
            }()
            if hasConfirmed {
                LabeledContent(key.displayName, value: sourceLabel(for: key))
            }
        }
    }

    private var providerLabel: String {
        switch snapshot.provider {
        case .weatherKit: return "WeatherKit"
        case .manual: return "Manual"
        case .none: return "None"
        }
    }

    private var matchLabel: String {
        switch snapshot.timeMatchStatus {
        case .matched: return "Matched"
        case .mismatched: return "Mismatched"
        case .unknown: return "Unknown"
        case .notApplicable: return "Not applicable"
        }
    }

    private func sourceLabel(for key: WeatherFieldKey) -> String {
        if snapshot.manuallyEnteredFields.contains(key.rawValue) {
            return "Manual"
        }
        if snapshot.modifiedFields.contains(key.rawValue) {
            return "Edited"
        }
        if snapshot.provider == .weatherKit {
            return "Automatic"
        }
        return "Manual"
    }

    private func format(_ date: Date) -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · h:mm a"
        return formatter.string(from: date)
    }
}
