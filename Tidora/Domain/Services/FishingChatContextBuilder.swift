import Foundation

struct FishingChatContextPayload: Encodable, Equatable {
    var todayWeather: TodayWeatherContext?
    var spots: [SpotContext]
    var recentTrips: [TripContext]
}

struct TodayWeatherContext: Encodable, Equatable {
    var condition: String
    var temperatureC: Double?
    var windSpeedMps: Double?
    var humidity: Double?
    var locationName: String?
}

struct SpotContext: Encodable, Equatable {
    var id: String
    var name: String
    var waterType: String
    var region: String
    var latitude: Double?
    var longitude: Double?
    var lastVisitedAt: String?
}

struct TripWeatherContext: Encodable, Equatable {
    var condition: String?
    var temperatureC: Double?
    var windSpeedMps: Double?
    var humidity: Double?
    var airPressureHPa: Double?
}

struct TripCatchContext: Encodable, Equatable {
    var speciesName: String
    var quantity: Int
    var methodName: String?
    var baitName: String?
}

struct TripContext: Encodable, Equatable {
    var id: String
    var spotName: String?
    var spotID: String?
    var latitude: Double?
    var longitude: Double?
    var methodName: String
    var startedAt: String
    var endedAt: String?
    var durationMinutes: Int?
    var totalCatchCount: Int
    var catches: [TripCatchContext]
    var weather: TripWeatherContext?
    var weatherNote: String?
    var tideNote: String?
}

enum FishingChatContextBuilder {
    private static let maxTrips = 20
    private static let maxCatchesPerTrip = 12
    private static let isoFormatter: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    static func build(
        todayWeather: HomepageWeatherSummary?,
        spots: [FishingSpotRecord],
        trips: [TripSession],
        weatherSnapshot: (String) -> WeatherSnapshotPayload?
    ) -> FishingChatContextPayload {
        let today: TodayWeatherContext? = {
            guard let todayWeather else { return nil }
            return TodayWeatherContext(
                condition: todayWeather.condition,
                temperatureC: todayWeather.temperatureC,
                windSpeedMps: todayWeather.windSpeedMps,
                humidity: todayWeather.humidity,
                locationName: todayWeather.locationLabel
            )
        }()

        let spotContexts = spots.map { spot in
            SpotContext(
                id: spot.id,
                name: spot.name,
                waterType: spot.waterType,
                region: spot.region,
                latitude: spot.latitude,
                longitude: spot.longitude,
                lastVisitedAt: spot.lastVisitedAt.map { isoFormatter.string(from: $0) }
            )
        }

        let recentTrips = Array(trips.prefix(maxTrips)).map { trip in
            makeTripContext(trip, weatherSnapshot: weatherSnapshot(trip.id))
        }

        return FishingChatContextPayload(
            todayWeather: today,
            spots: spotContexts,
            recentTrips: recentTrips
        )
    }

    private static func makeTripContext(
        _ trip: TripSession,
        weatherSnapshot: WeatherSnapshotPayload?
    ) -> TripContext {
        let end = trip.endedAt ?? trip.startedAt
        let durationMinutes = max(0, Int(end.timeIntervalSince(trip.startedAt) / 60))
        let catchContexts = Array(trip.catches.prefix(maxCatchesPerTrip)).map { entry in
            TripCatchContext(
                speciesName: entry.speciesName,
                quantity: entry.quantity,
                methodName: entry.methodName ?? trip.methodName,
                baitName: entry.baitName
            )
        }
        let totalCatchCount = trip.catches.reduce(0) { $0 + $1.quantity }

        let weather: TripWeatherContext? = {
            guard let snapshot = weatherSnapshot else { return nil }
            let values = snapshot.confirmedData
            if values == .empty {
                return nil
            }
            return TripWeatherContext(
                condition: values.condition,
                temperatureC: values.airTemperatureC,
                windSpeedMps: values.windSpeedMps,
                humidity: values.humidity,
                airPressureHPa: values.airPressureHPa
            )
        }()

        return TripContext(
            id: trip.id,
            spotName: trip.spot?.name,
            spotID: trip.spot?.id,
            latitude: trip.spot?.latitude,
            longitude: trip.spot?.longitude,
            methodName: trip.methodName,
            startedAt: isoFormatter.string(from: trip.startedAt),
            endedAt: trip.endedAt.map { isoFormatter.string(from: $0) },
            durationMinutes: durationMinutes,
            totalCatchCount: totalCatchCount,
            catches: catchContexts,
            weather: weather,
            weatherNote: trip.weatherNote,
            tideNote: trip.tideNote
        )
    }
}
