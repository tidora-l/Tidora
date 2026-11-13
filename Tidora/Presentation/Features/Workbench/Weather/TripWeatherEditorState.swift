import CoreLocation
import Foundation
import Observation

enum WeatherEditorPhase: Equatable {
    case idle
    case needsLocation
    case fetching
    case ready
    case failed
    case skipped
    case manualEntry
}

@Observable
@MainActor
final class TripWeatherEditorState {
    var phase: WeatherEditorPhase = .idle
    var showMoreDetails = false
    var isEditingWeather = false
    var showPendingAutoBanner = false
    var lastFailureMessage: String?

    private(set) var rawData: WeatherValues = .empty
    var draftData: WeatherValues = .empty
    private(set) var pendingAutoData: WeatherValues?
    private(set) var pendingWeatherDate: Date?
    private(set) var pendingFetchedAt: Date?
    private(set) var pendingAttribution: String?

    var weatherDate: Date?
    var fetchedAt: Date?
    var attributionText: String?
    var provider: WeatherProvider = .none
    var locationSource: WeatherLocationSource = .skipped
    var latitude: Double?
    var longitude: Double?
    var locationName: String?
    var tripEndedAt: Date?
    var timeMatchStatus: WeatherTimeMatchStatus = .unknown
    var fetchStatus: WeatherFetchStatus = .idle
    var snapshotID: String = UUID().uuidString

    var fieldErrors: [WeatherFieldKey: String] = [:]
    var modifiedFields: Set<WeatherFieldKey> = []
    var manuallyEnteredFields: Set<WeatherFieldKey> = []
    var userHasEdited = false
    private(set) var isApplyingProgrammaticUpdate = false

    var conditionText = ""
    var airTemperatureText = ""
    var humidityText = ""
    var windSpeedText = ""
    var windDirectionText = ""
    var airPressureText = ""
    var windGustText = ""
    var cloudCoverText = ""
    var pressureTrendText = ""
    var apparentTemperatureText = ""
    var precipitationText = ""

    private var fetchGeneration = 0
    private var activeFetchTask: Task<Void, Never>?
    private let weatherService: WeatherPort
    private let snapshotStore: WeatherSnapshotPort
    private let preferences: PreferencesStore
    private(set) var measurementSystem: MeasurementSystemPreference

    init(
        weatherService: WeatherPort,
        snapshotStore: WeatherSnapshotPort,
        preferences: PreferencesStore
    ) {
        self.weatherService = weatherService
        self.snapshotStore = snapshotStore
        self.preferences = preferences
        self.measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
    }

    var hasCoordinate: Bool {
        latitude != nil && longitude != nil
    }

    var localWeatherTimeText: String {
        guard let weatherDate else { return "—" }
        let formatter = DateFormatter()
        formatter.dateFormat = "MMM d · h:mm a"
        formatter.timeZone = TimeZone.current
        return formatter.string(from: weatherDate)
    }

    func cancelInFlightFetch() {
        fetchGeneration += 1
        activeFetchTask?.cancel()
        activeFetchTask = nil
        if phase == .fetching {
            phase = hasCoordinate ? .failed : .needsLocation
            fetchStatus = .failed
        }
    }

    func resetForNewReview() {
        cancelInFlightFetch()
        phase = .idle
        showMoreDetails = false
        isEditingWeather = false
        showPendingAutoBanner = false
        lastFailureMessage = nil
        rawData = .empty
        draftData = .empty
        pendingAutoData = nil
        pendingWeatherDate = nil
        pendingFetchedAt = nil
        pendingAttribution = nil
        weatherDate = nil
        fetchedAt = nil
        attributionText = nil
        provider = .none
        locationSource = .skipped
        latitude = nil
        longitude = nil
        locationName = nil
        tripEndedAt = nil
        timeMatchStatus = .unknown
        fetchStatus = .idle
        snapshotID = UUID().uuidString
        fieldErrors = [:]
        modifiedFields = []
        manuallyEnteredFields = []
        userHasEdited = false
        clearTexts()
        measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
    }

    func prepare(for trip: TripSession) {
        measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
        currentTripIDPlaceholder = trip.id
        isEditingWeather = false
        showMoreDetails = false
        tripEndedAt = trip.endedAt
        locationName = trip.spot?.name
        if let coordinate = trip.spot?.coordinate {
            latitude = coordinate.latitude
            longitude = coordinate.longitude
            locationSource = .tripSnapshot
            phase = .fetching
        } else {
            latitude = nil
            longitude = nil
            locationSource = .skipped
            phase = .needsLocation
        }

        if let draft = try? snapshotStore.loadDraft(tripID: trip.id) {
            applyDraft(draft)
            if draft.fetchStatus == .succeeded || draft.provider == .manual {
                return
            }
        }

        if hasCoordinate {
            startFetch(for: trip.id)
        }
    }

    func retry(for tripID: String) {
        guard hasCoordinate else {
            phase = .needsLocation
            return
        }
        userHasEdited = false
        pendingAutoData = nil
        showPendingAutoBanner = false
        startFetch(for: tripID)
    }

    func beginManualEntry(tripID: String) {
        cancelInFlightFetch()
        phase = .manualEntry
        provider = .manual
        fetchStatus = .skipped
        locationSource = hasCoordinate ? locationSource : .skipped
        isEditingWeather = true
        persistDraft(tripID: tripID)
    }

    func beginEditingWeather() {
        isEditingWeather = true
        showMoreDetails = false
    }

    func finishEditingWeather() {
        syncDraftFromTexts()
        _ = validateCurrentTexts()
        guard fieldErrors.isEmpty else { return }
        isEditingWeather = false
        showMoreDetails = false
        persistDraftIfPossible()
    }

    func skipWeather(tripID: String) {
        cancelInFlightFetch()
        phase = .skipped
        provider = .none
        fetchStatus = .skipped
        locationSource = .skipped
        isEditingWeather = false
        rawData = .empty
        draftData = .empty
        clearTexts()
        modifiedFields = []
        manuallyEnteredFields = []
        userHasEdited = false
        timeMatchStatus = .notApplicable
        persistDraft(tripID: tripID)
    }

    func applyChosenCoordinate(
        latitude: Double,
        longitude: Double,
        name: String?,
        source: WeatherLocationSource,
        tripID: String,
        tripEndedAt: Date?
    ) {
        self.latitude = latitude
        self.longitude = longitude
        self.locationName = name ?? locationName
        self.locationSource = source
        self.tripEndedAt = tripEndedAt
        userHasEdited = false
        pendingAutoData = nil
        showPendingAutoBanner = false
        startFetch(for: tripID)
    }

    func markEdited(field: WeatherFieldKey, wasEmptyInRaw: Bool) {
        guard !isApplyingProgrammaticUpdate else { return }
        userHasEdited = true
        modifiedFields.insert(field)
        if wasEmptyInRaw {
            manuallyEnteredFields.insert(field)
        }
        syncDraftFromTexts()
        _ = validateCurrentTexts()
        persistDraftIfPossible()
    }

    func restoreField(_ key: WeatherFieldKey) {
        isApplyingProgrammaticUpdate = true
        switch key {
        case .condition:
            conditionText = rawData.condition ?? ""
            draftData.condition = rawData.condition
        case .pressureTrend:
            pressureTrendText = rawData.pressureTrend ?? ""
            draftData.pressureTrend = rawData.pressureTrend
        case .airTemperatureC:
            airTemperatureText = WeatherUnitConverter.temperatureCelsiusToInput(rawData.airTemperatureC, system: measurementSystem)
            draftData.airTemperatureC = rawData.airTemperatureC
        case .apparentTemperatureC:
            apparentTemperatureText = WeatherUnitConverter.temperatureCelsiusToInput(rawData.apparentTemperatureC, system: measurementSystem)
            draftData.apparentTemperatureC = rawData.apparentTemperatureC
        case .humidity:
            humidityText = WeatherUnitConverter.humidityPercentInput(rawData.humidity)
            draftData.humidity = rawData.humidity
        case .cloudCover:
            cloudCoverText = WeatherUnitConverter.humidityPercentInput(rawData.cloudCover)
            draftData.cloudCover = rawData.cloudCover
        case .windSpeedMps:
            windSpeedText = WeatherUnitConverter.windMpsToInput(rawData.windSpeedMps, system: measurementSystem)
            draftData.windSpeedMps = rawData.windSpeedMps
        case .windGustMps:
            windGustText = WeatherUnitConverter.windMpsToInput(rawData.windGustMps, system: measurementSystem)
            draftData.windGustMps = rawData.windGustMps
        case .windDirectionDegrees:
            windDirectionText = WeatherUnitConverter.windDirectionLabel(degrees: rawData.windDirectionDegrees) ?? ""
            draftData.windDirectionDegrees = rawData.windDirectionDegrees
        case .airPressureHPa:
            airPressureText = rawData.airPressureHPa.map { String(format: "%.1f", $0) } ?? ""
            draftData.airPressureHPa = rawData.airPressureHPa
        case .precipitationIntensityMmh:
            precipitationText = WeatherUnitConverter.precipitationMmhToInput(rawData.precipitationIntensityMmh, system: measurementSystem)
            draftData.precipitationIntensityMmh = rawData.precipitationIntensityMmh
        }
        isApplyingProgrammaticUpdate = false
        modifiedFields.remove(key)
        manuallyEnteredFields.remove(key)
        fieldErrors.removeValue(forKey: key)
        if modifiedFields.isEmpty && manuallyEnteredFields.isEmpty {
            userHasEdited = false
        }
        persistDraftIfPossible()
    }

    func acceptPendingAutoData() {
        guard let pending = pendingAutoData else { return }
        applyAutomatic(
            values: pending,
            weatherDate: pendingWeatherDate,
            fetchedAt: pendingFetchedAt,
            attribution: pendingAttribution,
            replaceEdits: true
        )
        pendingAutoData = nil
        pendingWeatherDate = nil
        pendingFetchedAt = nil
        pendingAttribution = nil
        showPendingAutoBanner = false
        userHasEdited = false
        modifiedFields = []
        manuallyEnteredFields = []
        persistDraftIfPossible()
    }

    func dismissPendingAutoData() {
        pendingAutoData = nil
        pendingWeatherDate = nil
        pendingFetchedAt = nil
        pendingAttribution = nil
        showPendingAutoBanner = false
    }

    func refreshMeasurementSystem() {
        measurementSystem = MeasurementSystemPreference.resolved(from: preferences)
        populateTexts(from: draftData)
    }

    func validateCurrentTexts() -> Bool {
        fieldErrors = WeatherValidator.validate(values: draftData, texts: currentTextMap())
        return fieldErrors.isEmpty
    }

    func buildConfirmedPayload(tripID: String, tripEndedAt: Date?) -> WeatherSnapshotPayload? {
        syncDraftFromTexts()
        guard validateCurrentTexts() else { return nil }

        let confirmedAt = Date()
        let hasAnyValue = draftData != .empty
        let resolvedProvider: WeatherProvider = {
            if provider == .weatherKit && !userHasEdited { return .weatherKit }
            if provider == .weatherKit && userHasEdited { return .weatherKit }
            if hasAnyValue { return provider == .weatherKit ? .weatherKit : .manual }
            return .none
        }()

        let status: WeatherFetchStatus = {
            switch phase {
            case .fetching:
                return .failed
            case .failed:
                return hasAnyValue ? .succeeded : .failed
            case .skipped:
                return .skipped
            case .ready, .manualEntry:
                return hasAnyValue || provider == .weatherKit ? .succeeded : .skipped
            case .needsLocation, .idle:
                return hasAnyValue ? .succeeded : .skipped
            }
        }()

        let match = WeatherTimeMatcher.matchStatus(
            weatherDate: weatherDate,
            tripEndedAt: tripEndedAt,
            windowMinutes: WeatherTimeMatcher.windowMinutes(from: preferences)
        )

        // In-flight fetch unfinished → save without weather.
        let effectiveRaw = (phase == .fetching) ? WeatherValues.empty : rawData
        let effectiveConfirmed = (phase == .fetching) ? WeatherValues.empty : draftData
        let effectiveProvider = (phase == .fetching) ? WeatherProvider.none : resolvedProvider

        return WeatherSnapshotPayload(
            id: snapshotID,
            tripID: tripID,
            provider: effectiveProvider,
            latitude: latitude,
            longitude: longitude,
            locationName: locationName,
            locationSource: locationSource,
            tripEndedAt: tripEndedAt,
            weatherDate: phase == .fetching ? nil : weatherDate,
            fetchedAt: phase == .fetching ? nil : fetchedAt,
            confirmedAt: confirmedAt,
            rawData: effectiveRaw,
            confirmedData: effectiveConfirmed,
            modifiedFields: Array(modifiedFields.map(\.rawValue)).sorted(),
            manuallyEnteredFields: Array(manuallyEnteredFields.map(\.rawValue)).sorted(),
            fetchStatus: phase == .fetching ? .failed : status,
            timeMatchStatus: phase == .fetching ? .notApplicable : match,
            attributionText: effectiveProvider == .weatherKit ? attributionText : nil,
            isDraft: false,
            updatedAt: Date()
        )
    }

    func bindTripID(_ tripID: String) {
        currentTripIDPlaceholder = tripID
    }

    func persistDraftIfPossible() {
        guard !currentTripIDPlaceholder.isEmpty else { return }
        persistDraft(tripID: currentTripIDPlaceholder)
    }

    func persistDraft(tripID: String) {
        guard !tripID.isEmpty else { return }
        currentTripIDPlaceholder = tripID
        syncDraftFromTexts()
        let payload = WeatherSnapshotPayload(
            id: snapshotID,
            tripID: tripID,
            provider: provider,
            latitude: latitude,
            longitude: longitude,
            locationName: locationName,
            locationSource: locationSource,
            tripEndedAt: tripEndedAt,
            weatherDate: weatherDate,
            fetchedAt: fetchedAt,
            confirmedAt: nil,
            rawData: rawData,
            confirmedData: draftData,
            modifiedFields: Array(modifiedFields.map(\.rawValue)).sorted(),
            manuallyEnteredFields: Array(manuallyEnteredFields.map(\.rawValue)).sorted(),
            fetchStatus: fetchStatus == .idle ? .draft : (phase == .fetching ? .fetching : fetchStatus),
            timeMatchStatus: timeMatchStatus,
            attributionText: attributionText,
            isDraft: true,
            updatedAt: Date()
        )
        try? snapshotStore.upsertSnapshot(payload)
    }

    func clearDraft(tripID: String) {
        try? snapshotStore.deleteDraft(tripID: tripID)
    }

    // MARK: - Private

    private var currentTripIDPlaceholder = ""

    private func startFetch(for tripID: String) {
        currentTripIDPlaceholder = tripID
        guard let latitude, let longitude, let tripEndedAt else {
            phase = .needsLocation
            return
        }

        fetchGeneration += 1
        let generation = fetchGeneration
        phase = .fetching
        fetchStatus = .fetching
        lastFailureMessage = nil
        persistDraft(tripID: tripID)
        AppLogger.info("Weather fetch started at \(latitude), \(longitude)")

        let request = WeatherFetchRequest(
            coordinate: CLLocationCoordinate2D(latitude: latitude, longitude: longitude),
            locationName: locationName,
            tripEndedAt: tripEndedAt
        )

        activeFetchTask?.cancel()
        activeFetchTask = Task { [weak self] in
            guard let self else { return }
            do {
                let result = try await weatherService.fetchCurrentWeather(for: request)
                guard !Task.isCancelled, generation == self.fetchGeneration else { return }
                self.handleFetchSuccess(result, tripID: tripID)
            } catch {
                guard !Task.isCancelled, generation == self.fetchGeneration else { return }
                self.handleFetchFailure(tripID: tripID, message: error.localizedDescription)
            }
        }
    }

    private func handleFetchSuccess(_ result: WeatherFetchResult, tripID: String) {
        if userHasEdited {
            pendingAutoData = result.values
            pendingWeatherDate = result.weatherDate
            pendingFetchedAt = result.fetchedAt
            pendingAttribution = result.attributionText
            showPendingAutoBanner = true
            if phase == .fetching {
                phase = .ready
            }
            fetchStatus = .succeeded
            persistDraft(tripID: tripID)
            return
        }

        applyAutomatic(
            values: result.values,
            weatherDate: result.weatherDate,
            fetchedAt: result.fetchedAt,
            attribution: result.attributionText,
            replaceEdits: true
        )
        provider = result.provider
        attributionText = result.attributionText
        fetchedAt = result.fetchedAt
        weatherDate = result.weatherDate
        fetchStatus = .succeeded
        phase = .ready
        timeMatchStatus = WeatherTimeMatcher.matchStatus(
            weatherDate: weatherDate,
            tripEndedAt: tripEndedAt,
            windowMinutes: WeatherTimeMatcher.windowMinutes(from: preferences)
        )
        persistDraft(tripID: tripID)
    }

    private func handleFetchFailure(tripID: String, message: String) {
        phase = .failed
        fetchStatus = .failed
        lastFailureMessage = message
        AppLogger.error("Weather fetch failed: \(message)")
        persistDraft(tripID: tripID)
    }

    private func applyAutomatic(
        values: WeatherValues,
        weatherDate: Date?,
        fetchedAt: Date?,
        attribution: String?,
        replaceEdits: Bool
    ) {
        rawData = values
        if replaceEdits {
            draftData = values
            populateTexts(from: values)
        }
        self.weatherDate = weatherDate
        self.fetchedAt = fetchedAt
        if let attribution {
            attributionText = attribution
        }
        provider = .weatherKit
    }

    private func applyDraft(_ draft: WeatherSnapshotPayload) {
        snapshotID = draft.id
        provider = draft.provider
        latitude = draft.latitude
        longitude = draft.longitude
        locationName = draft.locationName
        locationSource = draft.locationSource
        tripEndedAt = draft.tripEndedAt
        weatherDate = draft.weatherDate
        fetchedAt = draft.fetchedAt
        rawData = draft.rawData
        draftData = draft.confirmedData
        modifiedFields = Set(draft.modifiedFields.compactMap(WeatherFieldKey.init(rawValue:)))
        manuallyEnteredFields = Set(draft.manuallyEnteredFields.compactMap(WeatherFieldKey.init(rawValue:)))
        userHasEdited = !modifiedFields.isEmpty || !manuallyEnteredFields.isEmpty
        attributionText = draft.attributionText
        fetchStatus = draft.fetchStatus
        timeMatchStatus = draft.timeMatchStatus
        populateTexts(from: draft.confirmedData)

        switch draft.fetchStatus {
        case .fetching:
            phase = .fetching
        case .succeeded:
            phase = .ready
        case .failed:
            phase = .failed
        case .skipped:
            phase = draft.provider == .manual ? .manualEntry : .skipped
        case .draft, .idle:
            phase = hasCoordinate ? .ready : .needsLocation
        }
    }

    private func populateTexts(from values: WeatherValues) {
        isApplyingProgrammaticUpdate = true
        conditionText = values.condition ?? ""
        airTemperatureText = WeatherUnitConverter.temperatureCelsiusToInput(values.airTemperatureC, system: measurementSystem)
        humidityText = WeatherUnitConverter.humidityPercentInput(values.humidity)
        windSpeedText = WeatherUnitConverter.windMpsToInput(values.windSpeedMps, system: measurementSystem)
        windDirectionText = WeatherUnitConverter.windDirectionLabel(degrees: values.windDirectionDegrees) ?? ""
        airPressureText = values.airPressureHPa.map { String(format: "%.1f", $0) } ?? ""
        windGustText = WeatherUnitConverter.windMpsToInput(values.windGustMps, system: measurementSystem)
        cloudCoverText = WeatherUnitConverter.humidityPercentInput(values.cloudCover)
        pressureTrendText = values.pressureTrend ?? ""
        apparentTemperatureText = WeatherUnitConverter.temperatureCelsiusToInput(values.apparentTemperatureC, system: measurementSystem)
        precipitationText = WeatherUnitConverter.precipitationMmhToInput(values.precipitationIntensityMmh, system: measurementSystem)
        isApplyingProgrammaticUpdate = false
    }

    private func syncDraftFromTexts() {
        draftData.condition = conditionText.nilIfBlank
        draftData.pressureTrend = pressureTrendText.nilIfBlank
        draftData.airTemperatureC = airTemperatureText.isEmpty
            ? nil
            : WeatherUnitConverter.temperatureInputToCelsius(airTemperatureText, system: measurementSystem)
        draftData.apparentTemperatureC = apparentTemperatureText.isEmpty
            ? nil
            : WeatherUnitConverter.temperatureInputToCelsius(apparentTemperatureText, system: measurementSystem)
        draftData.humidity = humidityText.isEmpty
            ? nil
            : WeatherUnitConverter.humidityFraction(fromPercentText: humidityText)
        draftData.cloudCover = cloudCoverText.isEmpty
            ? nil
            : WeatherUnitConverter.humidityFraction(fromPercentText: cloudCoverText)
        draftData.windSpeedMps = windSpeedText.isEmpty
            ? nil
            : WeatherUnitConverter.windInputToMps(windSpeedText, system: measurementSystem)
        draftData.windGustMps = windGustText.isEmpty
            ? nil
            : WeatherUnitConverter.windInputToMps(windGustText, system: measurementSystem)
        draftData.windDirectionDegrees = windDirectionText.isEmpty
            ? nil
            : WeatherUnitConverter.degrees(fromDirectionLabel: windDirectionText)
        draftData.airPressureHPa = airPressureText.isEmpty ? nil : Double(airPressureText)
        draftData.precipitationIntensityMmh = precipitationText.isEmpty
            ? nil
            : WeatherUnitConverter.precipitationInputToMmh(precipitationText, system: measurementSystem)
    }

    private func currentTextMap() -> [WeatherFieldKey: String] {
        [
            .condition: conditionText,
            .airTemperatureC: airTemperatureText,
            .humidity: humidityText,
            .windSpeedMps: windSpeedText,
            .windDirectionDegrees: windDirectionText,
            .airPressureHPa: airPressureText,
            .windGustMps: windGustText,
            .cloudCover: cloudCoverText,
            .pressureTrend: pressureTrendText,
            .apparentTemperatureC: apparentTemperatureText,
            .precipitationIntensityMmh: precipitationText
        ]
    }

    private func clearTexts() {
        isApplyingProgrammaticUpdate = true
        conditionText = ""
        airTemperatureText = ""
        humidityText = ""
        windSpeedText = ""
        windDirectionText = ""
        airPressureText = ""
        windGustText = ""
        cloudCoverText = ""
        pressureTrendText = ""
        apparentTemperatureText = ""
        precipitationText = ""
        isApplyingProgrammaticUpdate = false
    }
}

private extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
