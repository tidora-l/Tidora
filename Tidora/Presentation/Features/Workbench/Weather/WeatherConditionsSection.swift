import SwiftUI

struct WeatherConditionsSection: View {
    @Bindable var weather: TripWeatherEditorState
    var tripID: String
    var tripEndedAt: Date?
    var onChooseLocation: () -> Void
    var onUseCurrentLocation: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            sectionHeader

            switch weather.phase {
            case .fetching:
                fetchingView
            case .failed:
                failedView
            case .needsLocation:
                needsLocationView
            case .skipped:
                skippedView
            case .idle, .ready, .manualEntry:
                if weather.isEditingWeather {
                    editorContent
                } else {
                    previewContent
                }
            }

            if weather.showPendingAutoBanner {
                pendingBanner
            }

            if weather.timeMatchStatus == .mismatched {
                warningRow("Weather time may not match the trip end time.")
            }
        }
        .padding(16)
        .background(WorkbenchTheme.surface)
        .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
        .shadow(color: .black.opacity(0.04), radius: 12, y: 4)
    }

    private var sectionHeader: some View {
        HStack(alignment: .center, spacing: 12) {
            VStack(alignment: .leading, spacing: 4) {
                Text("Weather Conditions")
                    .font(.system(size: 17, weight: .semibold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text(weather.isEditingWeather ? "Edit snapshot details" : "End-of-trip snapshot")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }

            Spacer()

            if canShowEditControls {
                if weather.isEditingWeather {
                    Button("Done") {
                        weather.finishEditingWeather()
                    }
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.deepSea)
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(WorkbenchTheme.mint.opacity(0.28))
                    .clipShape(Capsule())
                } else {
                    Button {
                        weather.beginEditingWeather()
                    } label: {
                        HStack(spacing: 6) {
                            WorkbenchIcon(icon: .weatherEdit, size: 14, color: WorkbenchTheme.deepSea)
                            Text("Edit")
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(WorkbenchTheme.deepSea)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 8)
                        .background(WorkbenchTheme.pageBackground)
                        .clipShape(Capsule())
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private var canShowEditControls: Bool {
        switch weather.phase {
        case .ready, .manualEntry, .idle:
            return true
        case .failed, .skipped:
            return weather.isEditingWeather
        default:
            return false
        }
    }

    private var previewContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            weatherHero

            metaChips

            Text("Review the conditions and adjust anything that doesn't match your experience.")
                .font(.system(size: 13))
                .foregroundStyle(WorkbenchTheme.secondary)

            previewMetricGrid

            if hasMorePreviewDetails {
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        weather.showMoreDetails.toggle()
                    }
                } label: {
                    HStack(spacing: 8) {
                        Text(weather.showMoreDetails ? "Hide More Details" : "More Details")
                            .font(.system(size: 13, weight: .semibold))
                        Spacer()
                        Image(systemName: weather.showMoreDetails ? "chevron.up" : "chevron.down")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .foregroundStyle(WorkbenchTheme.deepSea)
                }

                if weather.showMoreDetails {
                    previewMoreGrid
                }
            }

            if weather.userHasEdited {
                Text("Edited")
                    .font(.system(size: 11, weight: .bold))
                    .foregroundStyle(WorkbenchTheme.deepSea)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(WorkbenchTheme.mint.opacity(0.25))
                    .clipShape(Capsule())
            }

            if let attribution = weather.attributionText, weather.provider == .weatherKit {
                Text(attribution)
                    .font(.system(size: 10))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
        }
    }

    private var fetchingView: some View {
        HStack(spacing: 12) {
            ProgressView()
            VStack(alignment: .leading, spacing: 2) {
                Text("Fetching weather…")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.ink)
                Text("Using your confirmed fishing location.")
                    .font(.system(size: 12))
                    .foregroundStyle(WorkbenchTheme.secondary)
            }
            Spacer()
        }
        .padding(14)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var failedView: some View {
        VStack(alignment: .leading, spacing: 12) {
            if weather.isEditingWeather {
                editorContent
            } else {
                warningRow("Weather couldn't be loaded. Add it manually or save without it.")
                if let detail = weather.lastFailureMessage, !detail.isEmpty {
                    Text(detail)
                        .font(.system(size: 11))
                        .foregroundStyle(WorkbenchTheme.secondary)
                        .padding(.horizontal, 4)
                }
                HStack(spacing: 10) {
                    Button("Retry") { weather.retry(for: tripID) }
                        .buttonStyle(WeatherSecondaryButtonStyle())
                    Button("Add Manually") { weather.beginManualEntry(tripID: tripID) }
                        .buttonStyle(WeatherPrimaryButtonStyle())
                }
            }
        }
    }

    private var needsLocationView: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("No confirmed fishing location for weather.")
                .font(.system(size: 14))
                .foregroundStyle(WorkbenchTheme.secondary)

            Button {
                onChooseLocation()
            } label: {
                labelRow(icon: .mapPin, title: "Choose Location")
            }
            .buttonStyle(WeatherPrimaryButtonStyle())

            Button {
                onUseCurrentLocation()
            } label: {
                labelRow(icon: .locate, title: "Use Current Location")
            }
            .buttonStyle(WeatherSecondaryButtonStyle())

            Button("Skip Weather") {
                weather.skipWeather(tripID: tripID)
            }
            .font(.system(size: 14, weight: .medium))
            .foregroundStyle(WorkbenchTheme.secondary)
            .frame(maxWidth: .infinity)
        }
    }

    private var skippedView: some View {
        VStack(alignment: .leading, spacing: 10) {
            if weather.isEditingWeather {
                editorContent
            } else {
                Text("Weather skipped for this trip.")
                    .font(.system(size: 14))
                    .foregroundStyle(WorkbenchTheme.secondary)
                Button("Add Manually") {
                    weather.beginManualEntry(tripID: tripID)
                }
                .buttonStyle(WeatherSecondaryButtonStyle())
            }
        }
    }

    private var pendingBanner: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("New automatic weather arrived. Your edits were kept.")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(WorkbenchTheme.ink)
            HStack(spacing: 10) {
                Button("Replace with Automatic") {
                    weather.acceptPendingAutoData()
                }
                .buttonStyle(WeatherPrimaryButtonStyle())
                Button("Keep My Edits") {
                    weather.dismissPendingAutoData()
                }
                .buttonStyle(WeatherSecondaryButtonStyle())
            }
        }
        .padding(12)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private var editorContent: some View {
        VStack(alignment: .leading, spacing: 14) {
            weatherHero
            metaChips

            Text("Update any fields that don't match what you experienced.")
                .font(.system(size: 13))
                .foregroundStyle(WorkbenchTheme.secondary)

            metricGrid
            conditionPicker

            Button {
                withAnimation(.easeInOut(duration: 0.2)) {
                    weather.showMoreDetails.toggle()
                }
            } label: {
                HStack(spacing: 8) {
                    Text(weather.showMoreDetails ? "Hide More Details" : "More Details")
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                    Image(systemName: weather.showMoreDetails ? "chevron.up" : "chevron.down")
                        .font(.system(size: 12, weight: .semibold))
                }
                .foregroundStyle(WorkbenchTheme.deepSea)
                .padding(.vertical, 4)
            }

            if weather.showMoreDetails {
                VStack(spacing: 10) {
                    numericField(title: windGustTitle, icon: .weatherWind, key: .windGustMps, text: $weather.windGustText)
                    numericField(title: "Cloud Cover (%)", icon: .weatherCloud, key: .cloudCover, text: $weather.cloudCoverText)
                    fieldPicker(
                        title: "Pressure Trend",
                        icon: .weatherGauge,
                        key: .pressureTrend,
                        selection: $weather.pressureTrendText,
                        options: PressureTrendOption.allCases.map(\.rawValue)
                    )
                    numericField(title: apparentTitle, icon: .weatherThermometer, key: .apparentTemperatureC, text: $weather.apparentTemperatureText)
                    numericField(title: precipTitle, icon: .weatherRain, key: .precipitationIntensityMmh, text: $weather.precipitationText)
                }
            }

            Button {
                weather.finishEditingWeather()
            } label: {
                Text("Done Editing")
            }
            .buttonStyle(WeatherPrimaryButtonStyle())
        }
    }

    private var weatherHero: some View {
        HStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [WorkbenchTheme.mint.opacity(0.35), WorkbenchTheme.pageBackground],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 72, height: 72)
                WorkbenchIcon(
                    icon: WeatherConditionVisual.icon(for: weather.conditionText),
                    size: 34,
                    color: WorkbenchTheme.deepSea
                )
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(weather.conditionText.isEmpty ? "No condition" : weather.conditionText)
                    .font(.system(size: 20, weight: .bold, design: .serif))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .lineLimit(1)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    WorkbenchIcon(icon: .weatherThermometer, size: 14, color: WorkbenchTheme.secondary)
                    Text(displayOrDash(weather.airTemperatureText))
                        .font(.system(size: 28, weight: .semibold, design: .rounded))
                        .foregroundStyle(WorkbenchTheme.ink)
                    Text(weather.measurementSystem == .metric ? "°C" : "°F")
                        .font(.system(size: 14, weight: .medium))
                        .foregroundStyle(WorkbenchTheme.secondary)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 18, style: .continuous))
    }

    private var metaChips: some View {
        HStack(spacing: 8) {
            metaChip(icon: .mapPin, text: weather.locationName ?? "Unspecified")
            metaChip(icon: .reviewTimer, text: weather.localWeatherTimeText)
        }
    }

    private var previewMetricGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            previewMetric(icon: .weatherHumidity, title: "Humidity", value: percentDisplay(weather.humidityText))
            previewMetric(icon: .weatherWind, title: "Wind", value: windDisplay(weather.windSpeedText))
            previewMetric(icon: .weatherCompass, title: "Wind Dir.", value: displayOrDash(weather.windDirectionText))
            previewMetric(icon: .weatherGauge, title: "Pressure", value: pressureDisplay(weather.airPressureText))
        }
    }

    private var hasMorePreviewDetails: Bool {
        !weather.windGustText.isEmpty
            || !weather.cloudCoverText.isEmpty
            || !weather.pressureTrendText.isEmpty
            || !weather.apparentTemperatureText.isEmpty
            || !weather.precipitationText.isEmpty
    }

    private var previewMoreGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            previewMetric(icon: .weatherWind, title: "Gust", value: windDisplay(weather.windGustText))
            previewMetric(icon: .weatherCloud, title: "Cloud", value: percentDisplay(weather.cloudCoverText))
            previewMetric(icon: .weatherGauge, title: "Trend", value: displayOrDash(weather.pressureTrendText))
            previewMetric(icon: .weatherThermometer, title: "Feels Like", value: feelsLikeDisplay)
            previewMetric(icon: .weatherRain, title: "Precip", value: precipDisplay(weather.precipitationText))
                .gridCellColumns(2)
        }
    }

    private var metricGrid: some View {
        LazyVGrid(columns: [GridItem(.flexible(), spacing: 10), GridItem(.flexible(), spacing: 10)], spacing: 10) {
            numericField(title: temperatureTitle, icon: .weatherThermometer, key: .airTemperatureC, text: $weather.airTemperatureText)
            numericField(title: "Humidity (%)", icon: .weatherHumidity, key: .humidity, text: $weather.humidityText)
            numericField(title: windTitle, icon: .weatherWind, key: .windSpeedMps, text: $weather.windSpeedText)
            fieldPicker(
                title: "Wind Dir.",
                icon: .weatherCompass,
                key: .windDirectionDegrees,
                selection: $weather.windDirectionText,
                options: WeatherUnitConverter.windDirectionOptions
            )
            numericField(title: "Pressure (hPa)", icon: .weatherGauge, key: .airPressureHPa, text: $weather.airPressureText)
                .gridCellColumns(2)
        }
    }

    private var temperatureTitle: String {
        weather.measurementSystem == .metric ? "Air Temp (°C)" : "Air Temp (°F)"
    }

    private var apparentTitle: String {
        weather.measurementSystem == .metric ? "Feels Like (°C)" : "Feels Like (°F)"
    }

    private var windTitle: String {
        weather.measurementSystem == .metric ? "Wind (km/h)" : "Wind (mph)"
    }

    private var windGustTitle: String {
        weather.measurementSystem == .metric ? "Gust (km/h)" : "Gust (mph)"
    }

    private var precipTitle: String {
        weather.measurementSystem == .metric ? "Precip (mm/h)" : "Precip (in/h)"
    }

    private var feelsLikeDisplay: String {
        let value = displayOrDash(weather.apparentTemperatureText)
        guard value != "—" else { return value }
        return "\(value)\(weather.measurementSystem == .metric ? "°C" : "°F")"
    }

    private var conditionPicker: some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel("Condition", key: .condition)

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 96), spacing: 8)],
                spacing: 8
            ) {
                ForEach(WeatherConditionOption.allCases) { option in
                    let isSelected = weather.conditionText == option.rawValue
                    Button {
                        weather.conditionText = option.rawValue
                        weather.markEdited(
                            field: .condition,
                            wasEmptyInRaw: weather.rawData.condition == nil
                        )
                    } label: {
                        VStack(spacing: 8) {
                            ZStack {
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .fill(isSelected ? WorkbenchTheme.mint.opacity(0.35) : WorkbenchTheme.pageBackground)
                                    .frame(width: 40, height: 40)
                                WorkbenchIcon(
                                    icon: option.icon,
                                    size: 20,
                                    color: WorkbenchTheme.deepSea
                                )
                            }
                            Text(option.rawValue)
                                .font(.system(size: 11, weight: .medium))
                                .foregroundStyle(WorkbenchTheme.ink)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .minimumScaleFactor(0.8)
                        }
                        .padding(.vertical, 10)
                        .padding(.horizontal, 6)
                        .frame(maxWidth: .infinity)
                        .background(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .fill(isSelected ? WorkbenchTheme.mint.opacity(0.18) : WorkbenchTheme.pageBackground)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(isSelected ? WorkbenchTheme.mint : Color.clear, lineWidth: 1.5)
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func previewMetric(icon: WorkbenchAssetIcon, title: String, value: String) -> some View {
        HStack(spacing: 10) {
            iconBadge(icon)
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(WorkbenchTheme.secondary)
                Text(value)
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
                    .foregroundStyle(WorkbenchTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: 0)
        }
        .padding(12)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }

    private func displayOrDash(_ text: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "—" : trimmed
    }

    private func percentDisplay(_ text: String) -> String {
        let value = displayOrDash(text)
        return value == "—" ? value : "\(value)%"
    }

    private func windDisplay(_ text: String) -> String {
        let value = displayOrDash(text)
        guard value != "—" else { return value }
        return "\(value) \(weather.measurementSystem == .metric ? "km/h" : "mph")"
    }

    private func pressureDisplay(_ text: String) -> String {
        let value = displayOrDash(text)
        return value == "—" ? value : "\(value) hPa"
    }

    private func precipDisplay(_ text: String) -> String {
        let value = displayOrDash(text)
        guard value != "—" else { return value }
        return "\(value) \(weather.measurementSystem == .metric ? "mm/h" : "in/h")"
    }

    private func metaChip(icon: WorkbenchAssetIcon, text: String) -> some View {
        HStack(spacing: 6) {
            WorkbenchIcon(icon: icon, size: 12, color: WorkbenchTheme.deepSea)
            Text(text)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(WorkbenchTheme.ink)
                .lineLimit(1)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(WorkbenchTheme.pageBackground)
        .clipShape(Capsule())
    }

    private func warningRow(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 13))
            .foregroundStyle(WorkbenchTheme.ink)
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(WorkbenchTheme.amber.opacity(0.18))
            .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
    }

    private func labelRow(icon: WorkbenchAssetIcon, title: String) -> some View {
        HStack(spacing: 8) {
            WorkbenchIcon(icon: icon, size: 16, color: WorkbenchTheme.ink)
            Text(title)
        }
    }

    private func fieldPicker(
        title: String,
        icon: WorkbenchAssetIcon,
        key: WeatherFieldKey,
        selection: Binding<String>,
        options: [String]
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel(title, key: key)
            HStack(spacing: 10) {
                iconBadge(icon)
                Picker(title, selection: selection) {
                    Text("—").tag("")
                    ForEach(options, id: \.self) { option in
                        Text(option).tag(option)
                    }
                }
                .pickerStyle(.menu)
                .tint(WorkbenchTheme.deepSea)
                Spacer(minLength: 0)
            }
            .padding(10)
            .background(WorkbenchTheme.pageBackground)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .onChange(of: selection.wrappedValue) { _, _ in
                weather.markEdited(field: key, wasEmptyInRaw: weather.rawData.stringValue(for: key) == nil)
            }
            if let error = weather.fieldErrors[key] {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
            }
        }
    }

    private func numericField(
        title: String,
        icon: WorkbenchAssetIcon,
        key: WeatherFieldKey,
        text: Binding<String>
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel(title, key: key)
            HStack(spacing: 10) {
                iconBadge(icon)
                TextField("—", text: text)
                    .keyboardType(.decimalPad)
                    .textFieldStyle(.plain)
                    .font(.system(size: 16, weight: .semibold, design: .rounded))
                    .foregroundStyle(WorkbenchTheme.ink)
            }
            .padding(10)
            .background(WorkbenchTheme.pageBackground)
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
            .onChange(of: text.wrappedValue) { _, _ in
                weather.markEdited(field: key, wasEmptyInRaw: weather.rawData.value(for: key) == nil)
            }
            if let error = weather.fieldErrors[key] {
                Text(error)
                    .font(.system(size: 12))
                    .foregroundStyle(.red)
            }
        }
    }

    private func iconBadge(_ icon: WorkbenchAssetIcon) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(WorkbenchTheme.mint.opacity(0.2))
                .frame(width: 32, height: 32)
            WorkbenchIcon(icon: icon, size: 16, color: WorkbenchTheme.deepSea)
        }
    }

    private func fieldLabel(_ title: String, key: WeatherFieldKey) -> some View {
        HStack(spacing: 6) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(WorkbenchTheme.secondary)
            if weather.modifiedFields.contains(key) || weather.manuallyEnteredFields.contains(key) {
                Text("Edited")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(WorkbenchTheme.deepSea)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 3)
                    .background(WorkbenchTheme.mint.opacity(0.28))
                    .clipShape(Capsule())
                if weather.rawData.value(for: key) != nil || weather.rawData.stringValue(for: key) != nil {
                    Button("Restore") {
                        weather.restoreField(key)
                    }
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(WorkbenchTheme.deepSea)
                }
            }
            Spacer()
        }
    }
}

private struct WeatherPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(WorkbenchTheme.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(WorkbenchTheme.mint.opacity(configuration.isPressed ? 0.7 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}

private struct WeatherSecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(WorkbenchTheme.ink)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(WorkbenchTheme.pageBackground.opacity(configuration.isPressed ? 0.7 : 1))
            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
