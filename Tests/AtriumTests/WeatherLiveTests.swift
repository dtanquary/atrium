import CryptoKit
import Metal
import SpriteKit
import Testing
import UniformTypeIdentifiers
@testable import Atrium

// Weather's skies from the live report (docs/weather/live.md): `./test.sh WeatherLive` runs these.

/// Weather at a pinned moment, so two builds' pictures can be compared on any day: the Sun, the Moon and the stars
/// are that moment's at the tests' place, 40° N 90° W.
private final class WeatherAt: WeatherScene {
    private let moment: Date
    init(size: CGSize, conditions: Conditions?, at moment: Date) {
        self.moment = moment
        super.init(size: size, conditions: conditions)
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    override var now: Date { moment }
}

/// A report from `code=63,rain=0.5,temp=-3`: the names are short for `LiveWeather.Conditions`' own, in its units.
private func report(_ text: Substring) -> LiveWeather.Conditions? {
    guard !text.isEmpty else { return nil }
    var c = LiveWeather.Conditions()
    for pair in text.split(separator: ",").map({ $0.split(separator: "=") }) where pair.count == 2 {
        let v = Double(pair[1]) ?? 0
        switch pair[0] {
        case "code": c.code = Int(v)
        case "cover": c.cloudCover = v
        case "wind": c.wind = v
        case "gusts": c.gusts = v
        case "from": c.windFrom = v
        case "high": c.highCloud = v
        case "depth": c.snowDepth = v
        case "vis": c.visibility = v
        case "total": c.precipitationTotal = v
        case "rain": c.rain = v
        case "showers": c.showers = v
        case "snowfall": c.snowfall = v
        case "temp": c.temperature = v
        case "low": c.lowCloud = v
        case "mid": c.midCloud = v
        default: Issue.record("no such number in a report: \(pair[0])")
        }
    }
    return c
}

/// A report's low and middle cloud parse (a real reply for 40° N 90° W, 2026-12-08), and a reply without them, as
/// every reply is while the mostly cloudy sky isn't offered, still counts, with none.
@MainActor @Test func weatherLiveParsesCloudLayers() throws {
    let reply = #"{"latitude":39.989697,"longitude":-90.00073,"current":{"time":"2026-12-09T03:30","interval":900,"weather_code":0,"cloud_cover":2,"cloud_cover_high":0,"wind_speed_10m":11.3,"wind_direction_10m":215,"wind_gusts_10m":16.2,"snow_depth":0.00,"visibility":26000.00,"precipitation":0.00,"rain":0.00,"showers":0.00,"snowfall":0.00,"temperature_2m":0.8,"relative_humidity_2m":68,"dew_point_2m":-4.4,"cloud_cover_low":2,"cloud_cover_mid":0}}"#
    let report = try #require(LiveWeather.conditions(from: Data(reply.utf8)))
    #expect(report.lowCloud == 2 && report.midCloud == 0 && report.highCloud == 0 && report.visibility == 26000)
    let bare = #"{"current":{"weather_code":3,"cloud_cover":100,"wind_speed_10m":5}}"#
    let without = try #require(LiveWeather.conditions(from: Data(bare.utf8)))
    #expect(without.lowCloud == nil && without.midCloud == nil)
}

/// The first uniform of that name among a scene's own sprites' shaders: the sky's, the ground's, the rain's.
@MainActor private func uniform(_ name: String, in scene: SKScene) -> SKUniform? {
    scene.children.lazy.compactMap { ($0 as? SKSpriteNode)?.shader?.uniformNamed(name) }.first
}

private let small = CGSize(width: 320, height: 200)

/// With the `unfinished` default unset nothing of these looks shows: Settings lists the rows it always has, none of
/// the looks is offered, the report is asked for the fifteen numbers it always was, and the scene is the one it was:
/// rain by its code with the shader it had, clear air whatever the visibility, and nothing pinned.
@MainActor @Test func weatherLiveIsHiddenUnlessUnfinished() throws {
    let defaults = UserDefaults.standard, before = defaults.object(forKey: "unfinished")
    defer {
        defaults.set(before, forKey: "unfinished")
        for key in ["weather.rate", "weather.visibility", "weather.high"] { defaults.removeObject(forKey: key) }
    }
    defaults.removeObject(forKey: "unfinished")
    defaults.set(40.0, forKey: "weather.rate")
    defaults.set(3.0, forKey: "weather.visibility")
    defaults.set(40.0, forKey: "weather.high")
    var heavy = LiveWeather.Conditions(code: 65, cloudCover: 100, wind: 10, windFrom: 250)
    (heavy.rain, heavy.precipitationTotal) = (6, 6)
    let rain = WeatherScene(size: small, conditions: heavy)
    #expect(uniform("u_rate", in: rain) == nil && uniform("u_precip", in: rain)?.vectorFloat4Value.x == 0.95)
    #expect(!rain.children.contains { ($0 as? SKSpriteNode)?.shader?.source?.contains("u_deck.rgb * 1.7") == true })
    #expect(uniform("u_fog", in: rain)?.floatValue == 0.25)
    let built = rain.children
    heavy.code = 61
    rain.take(heavy) // another strength of rain is another scene, as it was
    #expect(built.allSatisfy { $0.parent == nil })
    var hazy = LiveWeather.Conditions(code: 0, cloudCover: 5, wind: 10, windFrom: 250)
    hazy.visibility = 5000
    let clear = WeatherScene(size: small, conditions: hazy)
    #expect(uniform("u_haze", in: clear)?.floatValue == 0.05 && uniform("u_fog", in: clear)?.floatValue == 0)
    // Mostly cloudy is the dozen cumulus it was, with no layer and no photograph, under the cirrus' streaks however
    // much high cloud there is, and 85% is the solid deck.
    var cloudy = LiveWeather.Conditions(code: 2, cloudCover: 75, wind: 10, windFrom: 250)
    (cloudy.lowCloud, cloudy.midCloud, cloudy.highCloud) = (60, 40, 100)
    let partly = WeatherScene(size: small, conditions: cloudy)
    #expect(uniform("u_cloud", in: partly)?.vectorFloat4Value == [0, 1.4, 1, 0] && uniform("u_photo", in: partly) == nil)
    #expect(uniform("u_high", in: partly)?.floatValue == 0.7)
    (cloudy.code, cloudy.cloudCover) = (3, 85)
    #expect(uniform("u_cloud", in: WeatherScene(size: small, conditions: cloudy))?.vectorFloat4Value == [0.97, 1, 1.3, 0.75])
    // Showers are the steady rain they were, under the solid deck, with no rainbow, whatever is pinned.
    defaults.set(0.75, forKey: "weather.shower")
    defer { defaults.removeObject(forKey: "weather.shower") }
    var showers = LiveWeather.Conditions(code: 81, cloudCover: 70, wind: 10, windFrom: 250)
    (showers.showers, showers.precipitationTotal) = (1, 1)
    let wet = WeatherScene(size: small, conditions: showers)
    #expect(uniform("u_cloud", in: wet)?.vectorFloat4Value == [1, 0.8, 2.2, 0.9] && uniform("u_bow", in: wet) == nil && uniform("u_photo", in: wet) == nil)
    #expect(WeatherScene.Unfinished.allCases.allSatisfy { !WeatherScene.offers($0) })
    let rows = WeatherScene.settings("weather") // afresh: `WeatherScene.knobs` is as the default stood when first read
    #expect(rows.map(\.key) == ["weather.lock", "weather.cloudSpeed", "weather.previewTime", "weather.previewHour",
                                 "weather.seasons", "weather.sunrise"])
    #expect(rows[0].range == 0...8)
    #expect(LiveWeather.asked == "weather_code,cloud_cover,cloud_cover_high,wind_speed_10m,wind_direction_10m,wind_gusts_10m,snow_depth,"
        + "visibility,precipitation,rain,showers,snowfall,temperature_2m,relative_humidity_2m,dew_point_2m")
    defaults.set(true, forKey: "unfinished")
    #expect(LiveWeather.asked.hasSuffix(",cloud_cover_low,cloud_cover_mid") && LiveWeather.asked.split(separator: ",").count == 17)
    // Offered, the Weather menu's two new picks come after the eight it had, which keep their numbers.
    let menu = WeatherScene.settings("weather")[0]
    guard case .choice(let names) = menu.format else { Issue.record("the Weather menu is no menu"); return }
    #expect(menu.range == 0...10 && names.count == 11 && names[8] == "Thunderstorm" && names[9...] == ["Mostly cloudy", "Showers"])
}

/// A mostly cloudy sky: from half the sky to 95% a broken layer stands behind the cumulus, nothing of it at half
/// and all of it at 95%, drawn from the photographed stratocumulus with a soft edge in a shader of no more uniforms
/// than the broken sky came with. It comes into the sky's own sprite from nothing when a report first has some, and
/// opens to nothing before the sprite gets its shader back when one has none: nothing is built again either way. A
/// code 3 under 95% is broken cloud too, by its low and middle cloud where the report has them, and one that is high
/// cloud alone is cirrus over a few cumulus; from 95% it is the solid deck it was, as it is at any cover without the
/// photographed skies.
@MainActor @Test func weatherLiveMostlyCloudyComesInFromNothing() throws {
    let defaults = UserDefaults.standard, before = defaults.object(forKey: "unfinished")
    defer {
        defaults.set(before, forKey: "unfinished")
        defaults.removeObject(forKey: "weather.without.skies")
    }
    defaults.set(true, forKey: "unfinished")
    // The covers asked of the photograph: under its darkest at none, rising all the way, its own 95% at all of it.
    let asked = stride(from: 0.0, through: 1, by: 0.05).map(WeatherLive.layerCover)
    #expect(asked[0] == -1.9 && asked[20] == 0.95 && zip(asked, asked.dropFirst()).allSatisfy { $0 < $1 })

    // At half the sky there is no layer and no photograph: the sky partly cloudy always had.
    var half = LiveWeather.Conditions(code: 2, cloudCover: 50, wind: 10, windFrom: 250)
    let scene = WeatherScene(size: small, conditions: half)
    let layer = try #require(uniform("u_cloud", in: scene))
    let above = try #require(scene.children.first { ($0 as? SKSpriteNode)?.shader?.uniformNamed("u_cloud") != nil } as? SKSpriteNode)
    let plain = try #require(above.shader)
    #expect(layer.vectorFloat4Value == [0, 1.4, 1, 0] && plain.uniformNamed("u_photo") == nil)
    // More cloud: the layer comes into the same sprite, in a shader of the photographed sky's with a soft edge, and
    // nothing of it shows yet: it opens above a level that is under anything the photograph holds (0.05).
    half.cloudCover = 80
    scene.take(half)
    let sky = try #require(above.shader), photo = try #require(sky.uniformNamed("u_photoMove"))
    #expect(above.parent === scene && sky.uniformNamed("u_photo") != nil && sky.uniforms.count <= 30)
    #expect(sky.source?.contains("u_photoMove[2].z + 0.35") == true && sky.source?.contains(WeatherLive.hardEdge) == false)
    #expect(photo.matrixFloat3x3Value.columns.2.z + 0.35 < 0.05)
    scene.update(0); scene.update(0.05)
    #expect(abs(layer.vectorFloat4Value.x - 0.01) < 0.005 && abs(layer.vectorFloat4Value.w - 0.15) < 0.005)
    for frame in 1...1200 { scene.update(Double(frame) / 10) } // two minutes
    #expect(above.parent === scene && above.shader === sky)
    #expect(abs(layer.vectorFloat4Value.x - 0.6) < 0.01 && abs(layer.vectorFloat4Value.w - 0.317) < 0.01)
    #expect(photo.matrixFloat3x3Value.columns.2.z > 0.6)
    // Less cloud than half the sky below the cirrus: the layer opens first, and then the sprite has its shader back.
    (half.lowCloud, half.midCloud) = (20, 20)
    scene.take(half)
    #expect(above.shader === sky)
    for frame in 1201...1300 { scene.update(Double(frame) / 10) }
    #expect(above.shader === sky && layer.vectorFloat4Value.x < 0.55 && layer.vectorFloat4Value.x > 0.01)
    for frame in 1301...3600 { scene.update(Double(frame) / 10) } // four minutes
    #expect(above.parent === scene && above.shader === plain && layer.vectorFloat4Value == [0, 1.4, 1, 0])

    // An "overcast" of 90% is broken cloud; by its low and middle cloud it is 76% of the sky, however much is high.
    var grey = LiveWeather.Conditions(code: 3, cloudCover: 90, wind: 10, windFrom: 250)
    #expect(abs((uniform("u_cloud", in: WeatherScene(size: small, conditions: grey))?.vectorFloat4Value.x ?? 0) - 0.8) < 1e-5)
    (grey.lowCloud, grey.midCloud) = (40, 60)
    #expect(abs((uniform("u_cloud", in: WeatherScene(size: small, conditions: grey))?.vectorFloat4Value.x ?? 0) - 0.52) < 1e-5)
    // High cloud alone is no deck: no layer and no photograph, the cirrus over a few cumulus.
    (grey.cloudCover, grey.highCloud, grey.lowCloud, grey.midCloud) = (100, 100, 5, 10)
    let veil = WeatherScene(size: small, conditions: grey)
    #expect(uniform("u_cloud", in: veil)?.vectorFloat4Value == [0, 1.4, 1, 0] && uniform("u_photo", in: veil) == nil)
    #expect((uniform("u_high", in: veil)?.floatValue ?? 0) > 0.5)
    // From 95% it is the solid deck, the photographed one.
    (grey.highCloud, grey.lowCloud, grey.midCloud) = (0, 96, 30)
    let deck = WeatherScene(size: small, conditions: grey)
    #expect(uniform("u_cloud", in: deck)?.vectorFloat4Value == [0.97, 1, 1.3, 0.75] && uniform("u_photo", in: deck) != nil)
    // And a change that crosses to it builds the scene again, as another kind of weather does.
    grey.lowCloud = 80
    let was = deck.children
    deck.take(grey)
    #expect(was.allSatisfy { $0.parent == nil })
    // Without the photographed skies there is no layer to draw it from: the sky it was.
    defaults.set(true, forKey: "weather.without.skies")
    grey.cloudCover = 85
    #expect(uniform("u_cloud", in: WeatherScene(size: small, conditions: grey))?.vectorFloat4Value == [0.97, 1, 1.3, 0.75])
    half.cloudCover = 70
    #expect(uniform("u_cloud", in: WeatherScene(size: small, conditions: half))?.vectorFloat4Value == [0, 1.4, 1, 0])
}

/// Rain by its rate: the harder it falls the more streaks there are and the longer, wider and brighter they are,
/// drizzle has none of the long ones and a downpour comes in sheets; the hills fade behind it, Settings' Drizzle
/// (0.3 mm an hour) as they did; and the gusts in it are whole at the hour's wrap.
@Test func weatherLiveRainGoesByItsRate() {
    let rates = [0.2, 2, 8, 25, 60].map(WeatherLive.rain)
    for (light, heavy) in zip(rates, rates.dropFirst()) {
        #expect(heavy[5] > light[5] && heavy[6] > light[6] && heavy[7] > light[7] && heavy[3] + heavy[4] > light[3] + light[4])
    }
    #expect(rates[0][3] == 0 && rates[0][4] == 0 && rates[0][8] == 0 && rates[4][8] == 1)
    #expect(WeatherLive.rain(0.01) == rates[0] && WeatherLive.rain(500) == rates[4])
    let veils = stride(from: -1.0, through: 2, by: 0.1).map { WeatherLive.rainVeil(pow(10, $0)) }
    #expect(zip(veils, veils.dropFirst()).allSatisfy { $1 > $0 } && veils[0] > 0.1 && veils.last! < 2.3)
    #expect(abs(WeatherLive.rainVeil(0.3) - 0.25) < 0.02)
    #expect((0..<3600).allSatisfy { (0...1).contains(WeatherLive.gust(Double($0))) })
    #expect(abs(WeatherLive.gust(0) - WeatherLive.gust(3600)) < 1e-9 && (0..<60).contains { WeatherLive.gust(Double($0)) > 0.8 })
}

/// Snow by its rate and the cold: fine powder, slow and plentiful, in hard cold and big wet flakes at freezing, more
/// of either the harder it snows, and a veil that leaves the far ridge in flurries and never whites the hills out
/// (heavy snow's was 0.35, and fog's bank begins at 0.5).
@Test func weatherLiveSnowGoesByItsRateAndTheCold() {
    let powder = WeatherLive.snow(1, air: -12), wet = WeatherLive.snow(1, air: 0.5)
    #expect(powder.size < 0.6 && wet.size > 1.2 && powder.speed < wet.speed && powder.amount > wet.amount)
    #expect(WeatherLive.snow(1, air: -30).size == powder.size && WeatherLive.snow(1, air: 3).size == wet.size)
    #expect(abs(WeatherLive.snow(1.2, air: -2).speed - 1) < 0.1) // Settings' Snow falls as it did
    let amounts = [0.05, 0.1, 0.5, 1.5, 4, 8].map { WeatherLive.snow($0, air: -3).amount }
    #expect(zip(amounts, amounts.dropFirst()).allSatisfy { $1 >= $0 } && amounts[0] > 0.25 && amounts.last! < 1.5)
    let veils = [0.05, 0.1, 0.5, 1.5, 4, 8, 20].map(WeatherLive.snowVeil)
    #expect(zip(veils, veils.dropFirst()).allSatisfy { $1 >= $0 } && veils[0] == 0.12 && veils.last! == 0.55)
}

/// Haze by the visibility: clear air from 40 km reported, the figure drawn doubled below it, and the ground veiled
/// more at every step down (what is left of a hill 3 and 10 km off, as the ground's shader works it out) until at
/// 1 km it is drawn exactly as fog is at 1 km: clear air's haze and fog's own thickness.
@Test func weatherLiveHazeGoesByTheVisibility() {
    let clear = WeatherLive.air(visibility: 40_000), ordinary = WeatherLive.air(visibility: 22_000)
    #expect(clear == (0.05, 0, 0) && WeatherLive.air(visibility: 90_000) == (0.05, 0, 0))
    #expect(abs(ordinary.haze - 3.912 / 44) < 1e-9 && abs(ordinary.sky - (3.912 / 44 - 0.05)) < 1e-9 && ordinary.mist == 0)
    for far in [3.0, 10] {
        let left = stride(from: 4.7, through: 3, by: -0.05).map { step -> Double in
            let air = WeatherLive.air(visibility: pow(10, step))
            return exp(-air.haze * far) * (1 - 0.97 * (1 - exp(-far * air.mist * 0.45)))
        }
        #expect(zip(left, left.dropFirst()).allSatisfy { $1 <= $0 + 1e-9 }, "\(far) km off")
    }
    let fogged = WeatherLive.air(visibility: 1000)
    #expect(abs(fogged.haze - 0.05) < 1e-9 && abs(fogged.mist - 0.4) < 1e-9)
    // The sky pales toward its horizon's light without ever being brighter than the baked sky holds.
    let low = WeatherLive.hazed([0.5, 0.8, 1.6], horizon: [3.9, 3.4, 2.2], up: 0.05, by: 0.15)
    let high = WeatherLive.hazed([0.5, 0.8, 1.6], horizon: [3.9, 3.4, 2.2], up: 0.7, by: 0.15)
    #expect(low.x > 2 && low.max() <= 4 && low.x > low.z && high.z > high.x && high.x > 0.5)
    #expect(WeatherLive.through(0.15, up: 0.05) < WeatherLive.through(0.15, up: 0.7) && WeatherLive.through(0, up: 0.05) == 1)
}

/// Offered, a report of harder rain builds nothing again and moves nothing at once: the streaks and the veil ease
/// to it over the next minute. Haze does the same when the visibility changes, and stays out of rain, whose
/// visibility is the rain's own doing.
@MainActor @Test func weatherLiveEasesToAnotherReport() throws {
    let defaults = UserDefaults.standard, before = defaults.object(forKey: "unfinished")
    defer { defaults.set(before, forKey: "unfinished") }
    defaults.set(true, forKey: "unfinished")
    var light = LiveWeather.Conditions(code: 61, cloudCover: 100, wind: 10, windFrom: 250)
    (light.rain, light.precipitationTotal, light.visibility) = (0.25, 0.25, 3000)
    let scene = WeatherScene(size: small, conditions: light), built = scene.children
    let streaks = try #require(uniform("u_rate", in: scene)), look = try #require(uniform("u_fall", in: scene))
    let fog = try #require(uniform("u_fog", in: scene)), was = (streaks.vectorFloat4Value, look.vectorFloat4Value, fog.floatValue)
    #expect(uniform("u_haze", in: scene)?.floatValue == 0.05 && abs(Double(was.2) - WeatherLive.rainVeil(1)) < 1e-6)
    // The sky's and the ground's shaders are the ones whose thick veil is the deck's grey: both lines were found.
    #expect(built.filter { ($0 as? SKSpriteNode)?.shader?.source?.contains("u_deck.rgb * 1.7") == true }.count == 2)
    var heavy = light
    (heavy.code, heavy.rain, heavy.precipitationTotal) = (65, 6, 6)
    scene.take(heavy)
    #expect(scene.children.count == built.count && zip(scene.children, built).allSatisfy { $0 === $1 })
    #expect(streaks.vectorFloat4Value == was.0 && fog.floatValue == was.2)
    for frame in 0...600 { scene.update(Double(frame) / 10) } // a minute
    #expect(scene.children.count == built.count && zip(scene.children, built).allSatisfy { $0 === $1 })
    #expect(streaks.vectorFloat4Value.w > was.0.w + 0.3 && look.vectorFloat4Value.y > was.1.y + 0.1 && fog.floatValue > was.2 + 0.5)
    #expect(Double(fog.floatValue) < WeatherLive.rainVeil(24))

    var hazy = LiveWeather.Conditions(code: 0, cloudCover: 5, wind: 10, windFrom: 250)
    hazy.visibility = 10_000
    let clear = WeatherScene(size: small, conditions: hazy), sky = clear.children, haze = try #require(uniform("u_haze", in: clear))
    #expect(abs(haze.floatValue - 0.1956) < 1e-4)
    hazy.visibility = 22_000
    clear.take(hazy)
    #expect(clear.children.count == sky.count && zip(clear.children, sky).allSatisfy { $0 === $1 } && abs(haze.floatValue - 0.1956) < 1e-4)
    for frame in 0...600 { clear.update(Double(frame) / 10) }
    #expect(haze.floatValue < 0.1 && haze.floatValue > 0.0889)
}

/// An overcast of high cloud alone is a veil: the cirrus closes from its streaks into one sheet as the report's
/// high cloud goes from four fifths of the sky to all of it, lit at 0.3 of the streaks' brightness and less round a
/// Sun in the view; up to four fifths, and wherever the look is hidden or left out, it is the cirrus it always was.
@MainActor @Test func weatherLiveHighCloudIsAVeil() throws {
    #expect(WeatherLive.veil(40) == Float(0.4 * 0.7) && abs(WeatherLive.veil(80) - 0.56) < 1e-6 && WeatherLive.veil(100) == 1 && WeatherLive.veil(130) == 1)
    #expect(stride(from: 0.0, to: 100, by: 1).allSatisfy { WeatherLive.veil($0 + 1) > WeatherLive.veil($0) && WeatherLive.veil($0 + 1) - WeatherLive.veil($0) < 0.023 })
    #expect(WeatherLive.veilLight(0.3) == 1 && abs(WeatherLive.veilLight(0.56) - 1) < 1e-6 && abs(WeatherLive.veilLight(0.78) - 0.3) < 1e-6 && abs(WeatherLive.veilLight(1) - 0.3) < 1e-9)
    #expect(abs(WeatherLive.veilLight(1, glare: 1) - 0.03) < 1e-9 && WeatherLive.veilLight(0.5, glare: 1) == 1)

    let defaults = UserDefaults.standard, before = defaults.object(forKey: "unfinished")
    defer { defaults.set(before, forKey: "unfinished"); defaults.removeObject(forKey: "weather.without.cover") }
    let noon = try #require(ISO8601DateFormatter().date(from: "2026-12-08T12:00:00-06:00"))
    var high = LiveWeather.Conditions(code: 3, cloudCover: 100, wind: 10, windFrom: 250)
    (high.highCloud, high.lowCloud, high.midCloud) = (100, 5, 10)
    func lit(_ scene: WeatherScene) -> Float { uniform("u_highCol", in: scene)?.vectorFloat3Value.y ?? 0 }
    defaults.set(true, forKey: "unfinished")
    let veil = WeatherAt(size: small, conditions: high, at: noon)
    #expect(uniform("u_high", in: veil)?.floatValue == 1 && uniform("u_photo", in: veil) == nil)
    // Less high cloud: the streaks come back over a minute or so, and their light with them. (At noon in December
    // the Sun is 60° to the left of the view, so nothing is taken off for its glare.)
    var less = high
    less.highCloud = 60
    veil.take(less)
    let dim = lit(veil)
    for frame in 0...6000 { veil.update(Double(frame) / 30) }
    #expect(abs((uniform("u_high", in: veil)?.floatValue ?? 0) - 0.42) < 0.001 && abs(lit(veil) * 0.3 - dim) < dim * 0.02, "\(uniform("u_high", in: veil)?.floatValue ?? -1) \(lit(veil)) \(dim)")
    // Left out, the report is the overcast it was, with no cirrus; and a partly cloudy sky's cirrus is as it was.
    defaults.set(true, forKey: "weather.without.cover")
    #expect((uniform("u_high", in: WeatherAt(size: small, conditions: high, at: noon))?.floatValue ?? 0) == 0) // the solid deck has none
    high.code = 2
    let streaks = WeatherAt(size: small, conditions: high, at: noon)
    #expect(uniform("u_high", in: streaks)?.floatValue == 0.7 && abs(lit(streaks) - lit(veil)) < lit(veil) * 0.02)
    // With the Sun in the view (14:30, 20° left of the way it faces) the veil is lit a tenth as brightly again.
    defaults.removeObject(forKey: "weather.without.cover")
    (high.code, less.code) = (3, 2)
    let afternoon = try #require(ISO8601DateFormatter().date(from: "2026-12-08T14:30:00-06:00"))
    let (glare, plain) = (WeatherAt(size: small, conditions: high, at: afternoon), WeatherAt(size: small, conditions: less, at: afternoon))
    #expect(lit(glare) < lit(plain) * 0.04 && lit(glare) > lit(plain) * 0.028, "\(lit(glare)) \(lit(plain))")
}

/// A shower's bursts: a lull of thin rain, a burst that comes on and eases off over minutes with nothing sudden in
/// it, no two running as hard, the hour's rain about what the report gives, and whole at the hour's wrap, as the
/// rainbow's brightness is.
@Test func weatherLiveShowersComeInBurstsAndLulls() {
    #expect(WeatherLive.burst(0) == 0.2 && abs(WeatherLive.burst(138) - 2.5) < 0.01 && WeatherLive.burst(280) == 0.2)
    let hour = stride(from: 0.0, to: 3600, by: 0.25).map(WeatherLive.burst)
    #expect(hour.allSatisfy { $0 >= 0.2 && $0 <= 2.5 })
    #expect(abs(hour.reduce(0, +) / Double(hour.count) - 0.9) < 0.1)
    #expect(zip(hour, hour.dropFirst() + [WeatherLive.burst(3600)]).allSatisfy { abs($0 - $1) < 0.0115 }, "a burst steps by more than half a percent of its range in a quarter second")
    #expect(abs(WeatherLive.burst(438) - 0.2 - 2.3 * 0.55) < 0.01) // the second is gentler
    let bow = stride(from: 0.0, to: 3600, by: 0.25).map(WeatherLive.bowShows)
    #expect(bow.allSatisfy { $0 >= 0.3 && $0 <= 1 } && abs(WeatherLive.bowShows(225) - 1) < 0.01)
    #expect(zip(bow, bow.dropFirst() + [WeatherLive.bowShows(3600)]).allSatisfy { abs($0 - $1) < 0.01 })
}

/// Sunshine and showers: a showers code is rain under a broken sky with the cumulus, harder in a burst than in a
/// lull and thinner-veiled than steady rain; a rainbow stands only where the Sun puts one (a June morning, the Sun
/// 24° up behind the view; not at noon, not in the evening, not at night), and steady rain is as it was.
@MainActor @Test func weatherLiveShowersAreSunshineAndRain() throws {
    let defaults = UserDefaults.standard, before = defaults.object(forKey: "unfinished")
    defer {
        defaults.set(before, forKey: "unfinished")
        for key in ["weather.shower", "weather.without.rate", "weather.seed"] { defaults.removeObject(forKey: key) }
    }
    defaults.set(true, forKey: "unfinished")
    defaults.set(3, forKey: "weather.seed")
    let moments = ISO8601DateFormatter()
    func at(_ moment: String, _ report: LiveWeather.Conditions, shower: Double) throws -> WeatherScene {
        defaults.set(shower, forKey: "weather.shower")
        return WeatherAt(size: small, conditions: report, at: try #require(moments.date(from: moment + ":00-06:00")))
    }
    var showers = LiveWeather.Conditions(code: 81, cloudCover: 100, wind: 10, windFrom: 250)
    (showers.showers, showers.precipitationTotal) = (1, 1) // 4 mm an hour
    var steady = showers
    steady.code = 63

    let lull = try at("2026-06-20T06:45", showers, shower: 0), burst = try at("2026-06-20T06:45", showers, shower: 0.46)
    let rain = try at("2026-06-20T06:45", steady, shower: 0.46)
    // Broken cloud whatever cover the report gives (held to 80% of the sky), with the cumulus in front and stars by night.
    let sky = try #require(lull.children.compactMap { ($0 as? SKSpriteNode)?.shader }.first { $0.uniformNamed("u_photo") != nil })
    #expect(sky.uniforms.count <= 30 && sky.source?.contains("u_photoMove[2].z + 0.35") == true && sky.source?.contains("u_deck.rgb * 1.7") == true)
    #expect(abs((uniform("u_cloud", in: lull)?.vectorFloat4Value.x ?? 0) - 0.6) < 1e-5 && uniform("u_cloud", in: rain)?.vectorFloat4Value == [1, 0.8, 2.2, 0.9])
    #expect(lull.children.count >= rain.children.count + 12)
    // Harder in the burst, and the hills fade more in it, but less than in steady rain at the report's rate.
    let (thin, hard, even) = (try #require(uniform("u_rate", in: lull)), try #require(uniform("u_rate", in: burst)), try #require(uniform("u_rate", in: rain)))
    let streaks = [thin, even, hard].map { $0.vectorFloat4Value.sum() } // the four nearest layers' shares of cells with a streak
    #expect(streaks[0] < streaks[1] && streaks[1] < streaks[2], "\(streaks)")
    let veils = [lull, burst, rain].map { uniform("u_fog", in: $0)?.floatValue ?? 0 }
    #expect(veils[0] < veils[1] && veils[1] < veils[2])
    // The rainbow: faint in the lull, brightest as a burst eases off, lit by the Sun's own colour.
    func bow(_ scene: WeatherScene) -> (sprite: SKSpriteNode, light: SIMD4<Float>)? {
        scene.children.lazy.compactMap { $0 as? SKSpriteNode }.first { $0.shader?.uniformNamed("u_bow") != nil }
            .map { ($0, $0.shader?.uniformNamed("u_bow")?.vectorFloat4Value ?? .zero) }
    }
    let easing = try at("2026-06-20T06:45", showers, shower: 0.75)
    let (faint, bright) = (try #require(bow(lull)), try #require(bow(easing)))
    #expect(!faint.sprite.isHidden && !bright.sprite.isHidden && faint.light.x > 0 && bright.light.x > faint.light.x * 3)
    #expect(bright.light.x <= 0.085 && bright.light.x >= bright.light.z && bow(rain) == nil)
    // None with the Sun too high, ahead of the view (the evening), or down.
    for moment in ["2026-06-20T12:30", "2026-06-20T18:30", "2026-06-20T23:00", "2026-12-08T12:00"] {
        #expect(try #require(bow(try at(moment, showers, shower: 0.75))).sprite.isHidden, "a rainbow at \(moment)")
    }
    // Rain that turns to showers is another sky: the scene is built again, as for another kind of weather.
    let built = rain.children
    rain.take(showers)
    #expect(built.allSatisfy { $0.parent == nil } && bow(rain) != nil)
    // Without rain by its rate there are no showers: the rain it was.
    defaults.set(true, forKey: "weather.without.rate")
    let plain = try at("2026-06-20T06:45", showers, shower: 0.75)
    #expect(uniform("u_cloud", in: plain)?.vectorFloat4Value == [1, 0.8, 2.2, 0.9] && bow(plain) == nil)
}

/// Renders Weather as each line of a file of looks asks, for judging a look and for proving that a change leaves the
/// rest alone: `WEATHER_LIVE_LOOKS=<file> SNAPSHOT_DIR=<dir> ./test.sh --filter weatherLiveLooks`. A line is
///
///     name; settings; report; moment; seconds; movie; fps; then
///
/// `settings` are defaults as the render test takes them (`unfinished=1,weather.seed=3`), `report` the weather
/// (`code=63,cover=100,rain=0.5`; empty for what Settings picks, `weather.lock`), `moment` a local time at the tests'
/// place (`2026-12-08T12:00`), `seconds` how far in the picture is taken (4), `movie` how many seconds of frames
/// follow it at 15 fps, `fps` the rate the scene is stepped at (30), and `then` a second report, taken as the picture
/// is, for a movie of the change. Each look's picture is saved as a JPEG, and `looks.tsv` gets its name, the SHA-256 of its
/// pixels, what a frame cost (CPU and GPU, ms) and what building the scene and drawing its first frame took (ms), so
/// two runs of the same file compare pixel for pixel by their hashes.
@MainActor @Test func weatherLiveLooks() throws {
    let env = ProcessInfo.processInfo.environment
    guard let file = env["WEATHER_LIVE_LOOKS"] else { return }
    let dir = URL(fileURLWithPath: env["SNAPSHOT_DIR"] ?? NSTemporaryDirectory() + "atrium-snapshots")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let device = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(device.makeCommandQueue())
    let size = CGSize(width: 1512, height: 982), (w, h) = (Int(size.width) * 2, Int(size.height) * 2)
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = .shared
    let texture = try #require(device.makeTexture(descriptor: descriptor))
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = texture
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].storeAction = .store
    let moments = ISO8601DateFormatter()
    var table = ""

    for line in try String(contentsOfFile: file, encoding: .utf8).split(separator: "\n") where !line.hasPrefix("#") {
        let parts = line.split(separator: ";", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces)[...] }
        guard parts.count >= 4, let moment = moments.date(from: parts[3] + ":00-06:00") else { Issue.record("not a look: \(line)"); continue }
        let name = String(parts[0]), seconds = parts.count > 4 ? Double(parts[4]) ?? 4 : 4, movie = parts.count > 5 ? Double(parts[5]) ?? 0 : 0
        let fps = parts.count > 6 ? Double(parts[6]) ?? 30 : 30, then = parts.count > 7 ? report(parts[7]) : nil
        let settings = parts[1].split(separator: ",").map { $0.split(separator: "=") }.filter { $0.count == 2 }
        let stood = settings.map { UserDefaults.standard.object(forKey: String($0[0])) }
        for pair in settings { UserDefaults.standard.set(Double(pair[1]) ?? 0, forKey: String(pair[0])) }
        defer { for (pair, value) in zip(settings, stood) { UserDefaults.standard.set(value, forKey: String(pair[0])) } }

        let began = CFAbsoluteTimeGetCurrent()
        let renderer = SKRenderer(device: device), scene = WeatherAt(size: size, conditions: report(parts[2]), at: moment)
        renderer.scene = scene
        let build = CFAbsoluteTimeGetCurrent() - began
        // As the render test runs a scene: every frame at 30 fps, the last 30 before the picture timed.
        let frames = Int(seconds * fps), every = Int(fps / 15), clock = ProcessInfo.processInfo.systemUptime + 1
        WallpaperTime.restart()
        var cpu = 0.0, gpu = 0.0, first = 0.0
        for frame in 0...frames + Int(movie * fps) {
            let start = CFAbsoluteTimeGetCurrent()
            WallpaperTime.set(clock + Double(frame) / fps)
            renderer.update(atTime: clock + Double(frame) / fps)
            let buffer = try #require(queue.makeCommandBuffer())
            renderer.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: buffer, renderPassDescriptor: pass)
            buffer.commit()
            buffer.waitUntilCompleted()
            if frame == 0 { first = CFAbsoluteTimeGetCurrent() - start }
            if frame > frames - 30, frame <= frames {
                gpu += buffer.gpuEndTime - buffer.gpuStartTime
                cpu += CFAbsoluteTimeGetCurrent() - start - (buffer.gpuEndTime - buffer.gpuStartTime)
            }
            if frame == frames, let then { scene.take(then) }
            guard frame == frames || (frame > frames && (frame - frames) % every == 0) else { continue }
            var pixels = [UInt32](repeating: 0, count: w * h)
            texture.getBytes(&pixels, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
            let data = Data(bytes: pixels, count: w * h * 4)
            let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                                provider: CGDataProvider(data: data as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
            let still = frame == frames
            let url = dir.appendingPathComponent(still ? "\(name).jpg" : String(format: "%@-%03d.jpg", name, (frame - frames) / every))
            let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
            CGImageDestinationFinalize(destination)
            guard still else { continue }
            #expect(Set(stride(from: 0, to: pixels.count, by: 997).map { pixels[$0] }).count > 20, "\(name) rendered as a flat image")
            let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            table += String(format: "%@\t%@\t%.2f\t%.2f\t%.0f\t%.0f\n", name, hash, cpu / 30 * 1000, gpu / 30 * 1000, build * 1000, first * 1000)
            print(String(format: "%@: cpu≈%.2f ms, gpu %.2f ms per frame", name, cpu / 30 * 1000, gpu / 30 * 1000))
        }
    }
    try table.write(to: dir.appendingPathComponent("looks.tsv"), atomically: true, encoding: .utf8)
}
