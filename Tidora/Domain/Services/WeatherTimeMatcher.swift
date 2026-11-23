import Foundation

enum WeatherTimeMatcher {
    static func matchStatus(
        weatherDate: Date?,
        tripEndedAt: Date?,
        windowMinutes: Int
    ) -> WeatherTimeMatchStatus {
        guard let weatherDate, let tripEndedAt else { return .unknown }
        let delta = abs(weatherDate.timeIntervalSince(tripEndedAt))
        let window = TimeInterval(max(1, windowMinutes) * 60)
        return delta <= window ? .matched : .mismatched
    }

    static func windowMinutes(from preferences: PreferencesStore, infoPlist: [String: Any]? = Bundle.main.infoDictionary) -> Int {
        if let stored = preferences.string(forKey: AppPreferenceKey.weatherTimeMatchWindowMinutes),
           let value = Int(stored), value > 0 {
            return value
        }
        if let plistValue = infoPlist?["WeatherTimeMatchWindowMinutes"] as? Int, plistValue > 0 {
            return plistValue
        }
        return 60
    }
}
