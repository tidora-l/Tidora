import SwiftUI

enum WorkbenchAssetIcon: String {
    case spot = "wb_spot"
    case method = "wb_method"
    case lure = "wb_lure"
    case fishingPole = "wb_fishing_pole"
    case fish = "wb_fish"
    case fishTank = "wb_fish_tank"
    case tropicalFish = "wb_tropical_fish"
    case bucket = "wb_bucket"
    case octopus = "wb_octopus"
    case crab = "wb_crab"
    case shrimp = "wb_shrimp"
    case lobster = "wb_lobster"
    case shell = "wb_shell"
    case camera = "wb_camera"
    case image = "wb_image"
    case ruler = "wb_ruler"
    case weight = "wb_weight"
    case settings = "wb_settings"
    case chevron = "wb_chevron"
    case mapPin = "wb_map_pin"
    case search = "wb_search"
    case locate = "wb_locate"
    case back = "wb_back"

    case reviewFish = "rv_fish"
    case reviewTimer = "rv_timer"
    case reviewPause = "rv_pause"
    case reviewSpan = "rv_span"
    case reviewPie = "rv_pie"
    case reviewList = "rv_list"

    case weatherCloud = "wx_cloud"
    case weatherSun = "wx_sun"
    case weatherRain = "wx_rain"
    case weatherThermometer = "wx_thermometer"
    case weatherHumidity = "wx_humidity"
    case weatherWind = "wx_wind"
    case weatherGauge = "wx_gauge"
    case weatherCompass = "wx_compass"
    case weatherNotes = "wx_notes"
    case weatherTide = "wx_tide"
    case weatherFog = "wx_fog"
    case weatherSnow = "wx_snow"
    case weatherStorm = "wx_storm"
    case weatherDrizzle = "wx_drizzle"
    case weatherHail = "wx_hail"
    case weatherPartly = "wx_partly"
    case weatherCloudy = "wx_cloudy"
    case weatherUnknown = "wx_unknown"
    case weatherEdit = "wx_edit"
    case aiRobot = "wb_ai_robot"
}

struct WorkbenchIcon: View {
    let icon: WorkbenchAssetIcon
    var size: CGFloat = 20
    var color: Color = WorkbenchTheme.deepSea

    var body: some View {
        Image(icon.rawValue)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(color)
    }
}

struct FishingMethodIcon: View {
    var method: FishingMethodOption?
    var size: CGFloat = 28

    var body: some View {
        Group {
            if let method {
                Image(method.assetName)
                    .resizable()
                    .renderingMode(.original)
                    .scaledToFit()
            } else {
                WorkbenchIcon(icon: .method, size: size * 0.55, color: WorkbenchTheme.deepSea)
            }
        }
        .frame(width: size, height: size)
    }
}

struct BaitCategoryIcon: View {
    let category: BaitCategory?
    var size: CGFloat = 22
    var color: Color = WorkbenchTheme.deepSea

    var body: some View {
        Image(category?.iconAssetName ?? WorkbenchAssetIcon.lure.rawValue)
            .renderingMode(.template)
            .resizable()
            .scaledToFit()
            .frame(width: size, height: size)
            .foregroundStyle(color)
    }
}

extension WeatherConditionOption {
    var icon: WorkbenchAssetIcon {
        switch self {
        case .clear:
            return .weatherSun
        case .mostlyClear:
            return .weatherPartly
        case .partlyCloudy:
            return .weatherPartly
        case .mostlyCloudy:
            return .weatherCloudy
        case .cloudy:
            return .weatherCloud
        case .foggy, .haze:
            return .weatherFog
        case .windy:
            return .weatherWind
        case .drizzle:
            return .weatherDrizzle
        case .rain, .heavyRain:
            return .weatherRain
        case .snow:
            return .weatherSnow
        case .sleet:
            return .weatherHail
        case .thunderstorms:
            return .weatherStorm
        case .unknown:
            return .weatherUnknown
        }
    }
}

extension CatchIconKind {
    var workbenchIcon: WorkbenchAssetIcon {
        switch self {
        case .fish: return .fish
        case .octopus: return .octopus
        case .crab: return .crab
        case .shrimp: return .shrimp
        case .lobster: return .lobster
        case .shell: return .shell
        }
    }
}

enum WeatherConditionVisual {
    static func icon(for condition: String?) -> WorkbenchAssetIcon {
        guard let condition, !condition.isEmpty else { return .weatherUnknown }
        if let option = WeatherConditionOption(rawValue: condition) {
            return option.icon
        }

        let text = condition.lowercased()
        if text.contains("thunder") || text.contains("storm") { return .weatherStorm }
        if text.contains("heavy rain") { return .weatherRain }
        if text.contains("drizzle") { return .weatherDrizzle }
        if text.contains("rain") { return .weatherRain }
        if text.contains("snow") { return .weatherSnow }
        if text.contains("sleet") || text.contains("hail") || text.contains("wintry") { return .weatherHail }
        if text.contains("fog") || text.contains("haze") || text.contains("smoke") { return .weatherFog }
        if text.contains("wind") || text.contains("breezy") { return .weatherWind }
        if text.contains("partly") { return .weatherPartly }
        if text.contains("mostly cloudy") { return .weatherCloudy }
        if text.contains("mostly clear") { return .weatherPartly }
        if text.contains("cloudy") { return .weatherCloud }
        if text.contains("clear") || text.contains("sun") { return .weatherSun }
        return .weatherUnknown
    }
}
