import Foundation
import SpriteKit
import Testing
import simd
@testable import Atrium

/// A real Open-Meteo reply parses. A snake-case decoding strategy once turned wind_speed_10m into windSpeed10M,
/// which silently dropped every live update and left the scene on its default.
@MainActor @Test func parsesOpenMeteo() throws {
    let reply = #"{"current":{"time":"2026-09-25T19:15","interval":900,"weather_code":1,"cloud_cover":49,"cloud_cover_high":3,"wind_speed_10m":12.4,"wind_direction_10m":73,"snow_depth":0.00,"visibility":33200.00,"precipitation":0.00,"rain":0.00,"showers":0.00,"snowfall":0.00,"temperature_2m":18.3,"relative_humidity_2m":64,"dew_point_2m":11.4}}"#
    let conditions = try #require(LiveWeather.conditions(from: Data(reply.utf8)))
    #expect(conditions.code == 1)
    #expect(conditions.cloudCover == 49)
    #expect(conditions.wind == 12.4)
    #expect(conditions.windFrom == 73)
    #expect(conditions.highCloud == 3)
    #expect(conditions.visibility == 33200)
    #expect(conditions.temperature == 18.3)
    // what Settings shows, in the units of the place
    #expect(conditions.summary(Locale(identifier: "en_CA")) == "Clear (WMO 1) · 18°C · 49% cloud · wind 12 km/h from ENE")
    #expect(conditions.summary(Locale(identifier: "en_US")) == "Clear (WMO 1) · 65°F · 49% cloud · wind 8 mph from ENE")
    // Some weather models leave out the extras; the reply still counts.
    let bare = #"{"current":{"weather_code":3,"cloud_cover":100,"wind_speed_10m":5}}"#
    #expect(LiveWeather.conditions(from: Data(bare.utf8))?.snowDepth == 0)
}

/// Weather's stars turn with the sky. A star among them has to land on screen where the Sun and Moon's own path
/// (`Sky.horizonMatrix`, then `SkyCamera.screen`) puts its direction, and, looking west, sink as the minutes pass.
/// `place` is what `skyStars` does in the sky shader.
@Test func weatherStarsTurnWithTheSky() throws {
    let camera = SkyCamera(aspect: 1.5, horizon: 0.45, facing: 1.5 * .pi)
    let date = Date(timeIntervalSince1970: 1_790_000_000), later = date.addingTimeInterval(600)
    func toHorizon(_ date: Date) -> simd_double3x3 { Sky.horizonMatrix(jd: Sky.julianDate(date), latitude: 40, longitude: -90) }
    func place(_ star: Sky.Vector, _ date: Date) -> SIMD2<Double> {
        let lens = camera.amongStars(date, latitude: 40, longitude: -90).transpose * star
        return [0.5 + lens.x / lens.y / (2 * camera.tanH), camera.horizon + lens.z / lens.y / (2 * camera.tanV)]
    }
    let star = toHorizon(date).transpose * camera.ray(0.3, 0.8) // the star behind one point on screen
    #expect(distance(place(star, date), [0.3, 0.8]) < 1e-9)
    let moved = try #require(camera.screen(toHorizon(later) * star))
    #expect(distance(place(star, later), moved) < 1e-9)
    #expect(moved.y < 0.78 && moved.x > 0.3) // setting, down and to the north
}

/// Every cumulus in Weather's pool has its photo, and none of them is a tower but the one. A missing photo would draw
/// nothing: `packedCloud` falls back to an empty texture.
@MainActor @Test func weatherCloudsHaveTheirPhotos() {
    for cloud in WeatherScene.photoClouds {
        #expect(FileManager.default.fileExists(atPath: resource("weather-cloud-\(cloud.name).heic").path), "\(cloud.name)")
        #expect(cloud.lum.x < cloud.lum.y)
    }
    #expect(WeatherScene.photoClouds.filter(\.tower).count == 1)
}

/// The grass never changes colour overnight, New Year included: where autumn runs late (nearer the equator than
/// about 36°) it is still fading on 31 December, and it went to straw at midnight. At 42° nothing has changed.
@Test func grassTurnsOverNewYear() {
    for latitude in [28.0, 30, 34, 36, 40, 42, 50] {
        let oak = Phenology.whiteOak.moved(latitude: latitude, warmer: 0)
        for step in 0..<(366 * 4) { // six hours at a time, round the year and across its end
            let d = 1 + Double(step) / 4, next = d + 0.25 > 366 ? 1 : d + 0.25
            #expect(abs(Phenology.greenness(day: next, oak) - Phenology.greenness(day: d, oak)) < 0.05, "\(latitude)°, day \(d)")
        }
    }
    #expect(Phenology.greenness(day: 1, .whiteOak) == 0 && Phenology.greenness(day: 150, .whiteOak) == 1)
    #expect(Phenology.greenness(day: 1, .whiteOak.moved(latitude: 30, warmer: 0)) > 0.5) // it was 0
}

/// The grass's year on Weather's hills: Fort Ord's own grass (linear R/G 0.75, B/G 0.29), multiplied by `grass`,
/// comes out as dormant straw (R/G 1.30, B/G 0.58, 1.6 times as bright) and at its peak as green (R/G 0.70, B/G 0.30).
@MainActor @Test func weatherGrassTurnsWithTheYear() {
    let fortOrd = SIMD3<Float>(0.75, 1, 0.29)
    for (g, rg, bg, bright) in [(0.0, 1.30, 0.58, 1.6), (1.0, 0.70, 0.30, 1.0)] {
        let m = WeatherScene.grass(greenness: g), lit = fortOrd * m * m
        #expect(abs(Double(lit.x / lit.y) - rg) < 0.01 && abs(Double(lit.z / lit.y) - bg) < 0.01)
        let luminance = { (c: SIMD3<Float>) in Double(0.2126 * c.x + 0.7152 * c.y + 0.0722 * c.z) }
        #expect(abs(luminance(lit) / luminance(fortOrd) - bright) < 0.01)
    }
}

/// A clear night with no Moon still shows its sky and its land. The sky has its own light (`SkyLight.airglow`) and
/// the land is never darker than starlight shows it; it was a black screen with stars on it, sky 2 of 255 and land 0.
@Test func weatherMoonlessNightIsNotBlack() {
    let camera = SkyCamera(aspect: 1.54, horizon: 0.45, facing: 1.5 * .pi)
    // midnight on 9 December 2026 at 40°N 90°W, the night of the new Moon
    let night = SkyLight.bake(camera: camera, date: Date(timeIntervalSince1970: 1_796_796_000), latitude: 40, longitude: -90)
    #expect(night.moonPower == 0 && night.sun.z < -0.5)
    let top = (SkyLight.height - 1) * SkyLight.width * 4, low = 12 * SkyLight.width * 4 // rows of the baked sky
    #expect(night.pixels[top + 2] >= 12)                      // blue at the top of the screen, stored as sqrt(v / 4): 17
    #expect(night.pixels[low + 2] > night.pixels[top + 2])    // and the sky is lighter toward the horizon
    for brightness in [1e-9, 1e-6, 1e-3] { #expect(WeatherScene.adapted(brightness, sun: -0.8) * brightness >= 0.028 - 1e-12) }
    #expect(WeatherScene.adapted(1, sun: 0.5) == 1) // daylight is as it was
}

/// A live report nearly always differs a little from the last, and each one rebuilt the scene with a new roll of
/// clouds. The same kind of weather now keeps what it has: more cloud forms a few more cumulus, and only another
/// kind of weather builds the scene again.
@MainActor @Test func weatherKeepsItsCloudsThroughAReport() {
    let scene = WeatherScene(size: CGSize(width: 320, height: 200), conditions: .init(code: 2, cloudCover: 45, wind: 12, windFrom: 250))
    let before = scene.children
    #expect(scene.mainsRate == 30)
    scene.take(.init(code: 2, cloudCover: 47, wind: 14, windFrom: 240))
    #expect(scene.children.count == before.count && zip(scene.children, before).allSatisfy { $0 === $1 })
    scene.take(.init(code: 2, cloudCover: 60, wind: 14, windFrom: 240)) // 12 cumulus become 14
    #expect(scene.children.count == before.count + 2 && before.allSatisfy { $0.parent === scene })
    scene.take(.init(code: 2, cloudCover: 30, wind: 14, windFrom: 240)) // four too many dissolve in their own time
    #expect(scene.children.count == before.count + 2)
    scene.take(.init(code: 63, cloudCover: 100, wind: 14, windFrom: 240)) // rain
    #expect(before.allSatisfy { $0.parent == nil })
    #expect(scene.mainsRate == nil)
}

/// The view faces the sunrise from first light until the Sun is 10° up, and the sunset the rest of the day. At
/// 40°N 90°W on 2 December 2026 the Sun rises a little after 13:00 UTC.
@Test func weatherFacesTheSunriseAtDawn() {
    let midnight = 1_796_169_600.0 // 2 December 2026, 00:00 UTC
    for (hour, east) in [(6.0, false), (12.5, true), (13.5, true), (15, false), (18, false), (22, false)] {
        #expect(WeatherScene.dawn(Date(timeIntervalSince1970: midnight + hour * 3600), latitude: 40, longitude: -90) == east, "\(hour) h UTC")
    }
}

/// The hills are green all year unless Follow my local seasons is on, when January's are straw (at the tests' 40°N).
@MainActor @Test func weatherGrassIsGreenUnlessItFollowsTheSeasons() {
    let scene = WeatherScene(size: CGSize(width: 320, height: 200), conditions: .init())
    let january = Date(timeIntervalSince1970: 1_800_000_000) // 15 January 2027
    #expect(scene.season(january) == SIMD4<Float>(1, 1, 1, 0))
    defer { UserDefaults.standard.removeObject(forKey: "weather.seasons") }
    UserDefaults.standard.set(1.0, forKey: "weather.seasons")
    #expect(scene.season(january).w > 0.5)
}

/// The grey deck and the cirrus are noise the sky's shader samples at a point plus a drift (`u_drift`,
/// `u_cirrusDrift`), so the cloud sits at the sampled point less the drift, and the drift has to run against the
/// wind for the cloud to travel with it. Added along the wind, as it was until 2026-12-03, an overcast sky crossed
/// the screen right to left while its rain and the cumulus went left to right. Fog is the sky that still wears the
/// deck of noise: the other grey kinds wear a photograph since 0.150.0 (`weatherSkiesDriftWithTheWind` is theirs).
@MainActor @Test func weatherCloudLayersDriftWithTheWind() throws {
    let scene = WeatherScene(size: CGSize(width: 320, height: 200), conditions: .init(code: 45, cloudCover: 100, wind: 15, windFrom: 250))
    for name in ["u_drift", "u_cirrusDrift"] {
        let found = scene.children.compactMap { ($0 as? SKSpriteNode)?.shader?.uniformNamed(name) }.first
        let drift = try #require(found)
        scene.update(10); scene.update(10.05) // the first frame only starts the clock
        let before = drift.vectorFloat2Value
        scene.update(10.1)
        let moved = SIMD2<Double>(drift.vectorFloat2Value - before)
        // Cirrus is sampled along its streaks: turned 37° and stretched, which keeps the wind's side of it.
        let wind = SIMD2<Double>(sin(70 * .pi / 180), cos(70 * .pi / 180)) // from 250°, so toward 70°: (east, north)
        let streaks = SIMD2<Double>((wind.x * 0.8 + wind.y * 0.6) * 0.012, (wind.y * 0.8 - wind.x * 0.6) * 0.09)
        let along: SIMD2<Double> = name == "u_drift" ? wind : streaks
        #expect(simd_dot(moved, along) < 0, "\(name) moved \(moved)")
    }
}
