import CoreLocation

/// The weather where you are right now, from Open-Meteo (free, no key, CC BY 4.0), shared by every scene and display
/// that shows it, so they agree and the calls stay few. Call `poll()` from a scene's periodic action, read `latest`,
/// and observe `LiveWeather.changed` for new reports. Each fetch also writes a line for Settings to `weather.status`.
@MainActor final class LiveWeather {
    static let shared = LiveWeather()
    /// Posted when a new report lands in `latest`.
    static let changed = Notification.Name("LiveWeather.changed")

    /// The current weather as Open-Meteo reports it.
    struct Conditions: Equatable {
        var code = 2          // WMO weather code
        var cloudCover = 40.0 // percent
        var wind = 10.0       // km/h
        var gusts = 16.0      // km/h: the strongest in the preceding 15 minutes
        var windFrom = 270.0  // degrees clockwise from north
        var highCloud = 0.0   // percent: cirrus
        var snowDepth = 0.0   // m of snow on the ground
        var visibility = 30000.0 // m
        var precipitationTotal = 0.0 // mm in the preceding 15 minutes (Open-Meteo's `current` interval): rain, showers and snow as water
        var rain = 0.0        // mm in the preceding 15 minutes, from weather fronts
        var showers = 0.0     // mm in the preceding 15 minutes, from convective showers
        var snowfall = 0.0    // cm in the preceding 15 minutes
        var temperature = 15.0 // °C at 2 m
        var humidity = 70.0   // percent at 2 m
        var dewPoint = 10.0   // °C at 2 m
        var lowCloud: Double? // percent: cloud and fog up to 3 km; nil, like `midCloud`, where the report has none
        var midCloud: Double? // percent: cloud from 3 to 8 km
    }

    /// The last report, or nil before the first one lands.
    private(set) var latest: Conditions?
    /// When the last report arrived.
    private(set) var updated: Date?
    private var lastPoll = Date.distantPast
    /// When Refresh Now can next fetch.
    var available: Date { lastPoll + 300 }

    /// Fetches the weather now, but at most every 14½ minutes however many scenes ask, or 5 with `force` (Refresh
    /// Now). Open-Meteo's current conditions move on every 15 minutes (its reply's `interval` is 900 s), so asking
    /// sooner gets the same numbers again: it was 10 until 2026-12-09, and Canopy and Rain on Glass, which ask all
    /// the time, fetched half as often again as there was anything new. The half minute lets a scene that asks every
    /// 15 arrive a moment early. Offline, `latest` stays as it was.
    func poll(force: Bool = false) {
        guard abs(Date().timeIntervalSince(lastPoll)) > (force ? 300 : 870) else { return }
        lastPoll = Date()
        let spot = Location.shared.coordinate
        var url = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        // 0.01° (about a kilometre) is finer than the forecast, and says no more than that about where you are
        url.queryItems = [URLQueryItem(name: "latitude", value: String(format: "%.2f", spot.latitude)),
                          URLQueryItem(name: "longitude", value: String(format: "%.2f", spot.longitude)),
                          URLQueryItem(name: "current", value: Self.asked)]
        Task {
            let time = Date().formatted(date: .omitted, time: .shortened)
            guard let (data, _) = try? await URLSession.shared.data(from: url.url!), let report = Self.conditions(from: data) else {
                let last = UserDefaults.standard.string(forKey: "weather.status") ?? ""
                UserDefaults.standard.setIfChanged("Couldn't reach Open-Meteo at \(time). " + last.replacingOccurrences(of: #"^Couldn't reach.*?\. "#, with: "", options: .regularExpression),
                                          forKey: "weather.status")
                return
            }
            UserDefaults.standard.setIfChanged("Live: \(report.summary()) · \(Self.place(spot)) · updated \(time)", forKey: "weather.status")
            latest = report
            updated = Date()
            NotificationCenter.default.post(name: Self.changed, object: nil)
        }
    }

    /// What each report is asked for. Low and middle cloud only while Weather's mostly cloudy sky, which is drawn from
    /// them, is being built (`WeatherScene.Unfinished.cover`): Open-Meteo counts a request of more than ten numbers as
    /// more than one call, a tenth for each (1.5 for these fifteen, 1.7 with the two).
    static var asked: String {
        "weather_code,cloud_cover,cloud_cover_high,wind_speed_10m,wind_direction_10m,wind_gusts_10m,snow_depth,visibility,"
            + "precipitation,rain,showers,snowfall,temperature_2m,relative_humidity_2m,dew_point_2m"
            + (WeatherScene.offers(.cover) ? ",cloud_cover_low,cloud_cover_mid" : "")
    }

    /// Conditions from an Open-Meteo `current` reply.
    static func conditions(from reply: Data) -> Conditions? {
        struct Forecast: Decodable {
            struct Current: Decodable {
                let weatherCode: Int, cloudCover: Double, windSpeed: Double
                // Not every weather model has these.
                let windFrom: Double?, gusts: Double?, highCloud: Double?, snowDepth: Double?, visibility: Double?, precipitation: Double?, rain: Double?
                let showers: Double?, snowfall: Double?, temperature: Double?, humidity: Double?, dewPoint: Double?
                let lowCloud: Double?, midCloud: Double?
                // Spelled out: .convertFromSnakeCase turns wind_speed_10m into windSpeed10M.
                enum CodingKeys: String, CodingKey {
                    case weatherCode = "weather_code", cloudCover = "cloud_cover", windSpeed = "wind_speed_10m"
                    case windFrom = "wind_direction_10m", gusts = "wind_gusts_10m", highCloud = "cloud_cover_high", snowDepth = "snow_depth", visibility
                    case precipitation, rain, showers, snowfall, temperature = "temperature_2m", humidity = "relative_humidity_2m"
                    case dewPoint = "dew_point_2m", lowCloud = "cloud_cover_low", midCloud = "cloud_cover_mid"
                }
            }
            let current: Current
        }
        guard let now = try? JSONDecoder().decode(Forecast.self, from: reply).current else { return nil }
        let standard = Conditions()
        return Conditions(code: now.weatherCode, cloudCover: now.cloudCover, wind: now.windSpeed,
                          gusts: now.gusts ?? now.windSpeed * 1.6, windFrom: now.windFrom ?? standard.windFrom, highCloud: now.highCloud ?? 0, snowDepth: now.snowDepth ?? 0,
                          visibility: now.visibility ?? standard.visibility, precipitationTotal: now.precipitation ?? 0,
                          rain: now.rain ?? 0, showers: now.showers ?? 0, snowfall: now.snowfall ?? 0,
                          temperature: now.temperature ?? standard.temperature, humidity: now.humidity ?? standard.humidity,
                          dewPoint: now.dewPoint ?? standard.dewPoint, lowCloud: now.lowCloud, midCloud: now.midCloud)
    }

    /// Where the weather is for, as 42.18°N 88.41°W.
    private static func place(_ spot: CLLocationCoordinate2D) -> String {
        String(format: "%.2f°%@ %.2f°%@", abs(spot.latitude), spot.latitude >= 0 ? "N" : "S", abs(spot.longitude), spot.longitude >= 0 ? "E" : "W")
    }
}
