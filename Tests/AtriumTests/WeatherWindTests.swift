import SpriteKit
import Testing
@testable import Atrium

// Weather's wind you can see (WeatherWind.swift, docs/weather/wind.md).

/// Runs `body` with the unfinished looks offered or not, the wind among them, and puts the settings back.
@MainActor private func offered<T>(_ on: Bool, _ body: () throws -> T) rethrows -> T {
    let defaults = UserDefaults.standard
    let before = (defaults.object(forKey: "unfinished"), defaults.object(forKey: "weather.without.wind"))
    defaults.set(on, forKey: "unfinished")
    defaults.removeObject(forKey: "weather.without.wind")
    defer {
        defaults.set(before.0, forKey: "unfinished")
        defaults.set(before.1, forKey: "weather.without.wind")
    }
    return try body()
}

/// The sprite the land is drawn on, by its shader's aux map.
@MainActor private func land(_ scene: WeatherScene) -> SKSpriteNode? {
    scene.children.compactMap { $0 as? SKSpriteNode }.first { $0.shader?.uniforms.contains { $0.name == "u_aux" } == true }
}

private let small = CGSize(width: 320, height: 200)

/// Without `unfinished` there is no wind at all: Settings list the rows they did, and the land wears the ground's own
/// shader, with nothing of the wind's in it or given to it.
@MainActor @Test func weatherWindIsHiddenUntilOffered() throws {
    try offered(false) {
        #expect(!WeatherScene.offers(.wind))
        #expect(WeatherScene.settings("weather").map(\.key) == ["weather.lock", "weather.cloudSpeed", "weather.previewTime", "weather.previewHour",
                                                                 "weather.seasons", "weather.sunrise"])
        let shader = try #require(land(WeatherScene(size: small, conditions: .init()))?.shader)
        #expect(!shader.uniforms.contains { $0.name.hasPrefix("u_wind") })
        #expect(!(shader.source ?? "").contains("u_wind"))
    }
    try offered(true) {
        UserDefaults.standard.set(true, forKey: "weather.without.wind")
        #expect(!WeatherScene.offers(.wind))
        #expect(!WeatherScene.settings("weather").contains { $0.key == "weather.wind" })
        let shader = try #require(land(WeatherScene(size: small, conditions: .init()))?.shader)
        #expect(!shader.uniforms.contains { $0.name.hasPrefix("u_wind") })
    }
}

/// Offered, Settings list Wind after the rows there were, with Canopy's four strengths after "as the weather has it",
/// and the land's shader has the wind written into it: every read of the photo and its aux map moved to where the
/// wind has each piece (`wtc`), by the ground's wind map.
@MainActor @Test func weatherWindIsWrittenIntoTheGround() throws {
    try offered(true) {
        let rows = WeatherScene.settings("weather")
        let wind = try #require(rows.first { $0.key == "weather.wind" })
        #expect(rows.firstIndex { $0.key == "weather.wind" }! > rows.firstIndex { $0.key == "weather.sunrise" }!)
        #expect((wind.label, wind.section, wind.range, wind.standard) == ("Wind", "Weather", 0...4, 0))
        guard case .choice(let names) = wind.format else { Issue.record("Wind is a choice"); return }
        #expect(names == ["As the weather has it", "Light", "Breezy", "Windy", "Very windy"])

        let shader = try #require(land(WeatherScene(size: small, conditions: .init()))?.shader)
        let source = try #require(shader.source)
        #expect(shader.uniforms.contains { $0.name == "u_wind" } && shader.uniforms.contains { $0.name == "u_windMap" })
        #expect(source.contains("vec2 wtc = v_tex_coord - wMove") && source.contains("texture2D(u_texture, wtc)") && source.contains("texture2D(u_aux, wtc)"))
        #expect(!source.contains("texture2D(u_texture, v_tex_coord)") && !source.contains("texture2D(u_aux, v_tex_coord)"))
        #expect(source.contains("albedo *= 1.0 + u_wind[1].x * wBand * wGrass;"))
        // SpriteKit's limit is about 30 uniforms: say so here before it says so by drawing nothing.
        #expect(shader.uniforms.count <= 29)
    }
    // Were the ground's shader to lose the lines the wind is written in by, the land keeps the shader it has.
    #expect(WeatherWind.source("void main() {\n    gl_FragColor = vec4(1.0);\n}", map: nil) == nil)
}

/// A ground with no wind map still builds, and shows the gusts' bands alone: nothing in it moves or reads a map.
@MainActor @Test func weatherWindNeedsNoMap() throws {
    try offered(true) {
        let bare = WeatherGround(photo: sharedTexture("weather-ground.heic"), aux: sharedTexture("weather-ground-aux.png"), top: 0.56, horizon: 0.45)
        #expect(bare.wind == nil)
        let shader = try #require(land(WeatherScene(size: small, conditions: .init(), ground: bare))?.shader)
        let source = try #require(shader.source)
        #expect(shader.uniforms.contains { $0.name == "u_wind" } && !shader.uniforms.contains { $0.name == "u_windMap" })
        #expect(source.contains("(u_wind[1].x * 0.57) * wBand") && !source.contains("u_windMap") && !source.contains("wtc"))
        // A map named but not there is no map, not a fault.
        var lost = bare
        lost.wind = "weather-no-such-wind.png"
        let other = try #require(land(WeatherScene(size: small, conditions: .init(), ground: lost))?.shader)
        #expect(other.source == source && !other.uniforms.contains { $0.name == "u_windMap" })
    }
}

/// Fort Ord's wind map is two maps one over the other, each the size of the ground's aux map, and in it the wood
/// stays still: no tree is free to move within a texel of its foot (a tree by the aux map's own trees), nor is
/// anything free where no piece is named.
@Test func weatherWindMapHoldsTheWood() throws {
    let map = try #require(WeatherWind.bytes("weather-ground-wind.png"))
    let aux = try #require(WeatherWind.bytes("weather-ground-aux.png"))
    #expect((map.width, map.height) == (aux.width, aux.height * 2))
    let half = map.height / 2
    var trees = 0, moving = 0, loose = 0, unnamed = 0
    map.data.withUnsafeBytes { (bytes: UnsafeRawBufferPointer) in
        aux.data.withUnsafeBytes { (ground: UnsafeRawBufferPointer) in
            for y in 0..<half {
                for x in 0..<map.width {
                    let (top, bottom) = ((y * map.width + x) * 4, ((y + half) * map.width + x) * 4)
                    let (free, who, piece, above) = (bytes[top + 2], bytes[bottom], bytes[bottom + 1], bytes[bottom + 2])
                    if who > 0 { trees += 1 }
                    if free > 0 { moving += 1 }
                    if who > 0, ground[top + 1] > 128, above <= 1, free > 25 { loose += 1 }
                    if free > 0, piece == 0 { unnamed += 1 }
                }
            }
        }
    }
    #expect(trees > 20_000 && moving > 100_000 && moving < half * map.width / 2)
    #expect(loose == 0 && unnamed == 0)
}

/// The gusts' travel and the pieces' clock both wrap, and nothing may jump as they do: the travel's lap is a whole
/// number of each size of gust (the sizes the shader reads them at), and every pace the clock is read at is whole.
@MainActor @Test func weatherWindWrapsWithoutAJump() throws {
    for length in WeatherWind.repeats {
        let turns = WeatherWind.lap / length
        #expect(abs(turns - turns.rounded()) < 1e-9, "\(length) km")
    }
    let source = try #require(offered(true) { land(WeatherScene(size: small, conditions: .init()))?.shader?.source })
    for read in ["wS / 1.2,", "(wS + u_wind[0].z * 0.25) / 0.16,", "(wS + u_wind[0].z * 0.5) / 0.03,", "wFs / 1.2,", "(wFs + u_wind[0].z * 0.25) / 0.16,"] {
        #expect(source.contains(read), "\(read)")
    }
    let paces = source.matches(of: /u_wind\[0\]\.w \* \(?([0-9.]+)/).compactMap { Double($0.1) }
    #expect(paces.count == 3 && paces.allSatisfy { $0 == $0.rounded() && $0 > 0 })
    #expect(source.contains("mod(wB.g, 3.0)"))

    // And as it runs, the wind on the land moves on: in a second its gusts have travelled, and downwind is a direction.
    try offered(true) {
        let scene = WeatherScene(size: small, conditions: .init(wind: 30, windFrom: 250))
        for frame in 0...30 { scene.update(100 + Double(frame) / 30) }
        let wind = try #require(land(scene)?.shader?.uniforms.first { $0.name == "u_wind" }).matrixFloat4x4Value.columns
        #expect(abs(simd_length(SIMD2(wind.0.x, wind.0.y)) - 1) < 1e-4)
        #expect(wind.0.z > 0.01 && wind.0.z < 0.03 && wind.0.w > 0.03 && wind.0.w < 0.04)
        #expect(wind.1.x > 0.2 && wind.1.z > wind.1.y && wind.2.y > wind.2.x)
    }
}

/// There is always a little wind (Dave, 2026-11-18, of Canopy's): in still air the land shows a light breeze that
/// gusts, and a real wind is shown as it is.
@Test func weatherWindIsNeverLessThanALightBreeze() {
    let still = WeatherWind.blowing(mean: 0, gusts: 0, across: 1, away: 0)
    #expect(still.mean == Canopy.Breeze.calm && still.gust >= 1.3 * still.mean)
    #expect(WeatherWind.sheen(still.mean) > 0.05 && WeatherWind.reach(still.mean * 0.56) > 0.1)
    let fresh = WeatherWind.blowing(mean: 30, gusts: 48, across: 0, away: -1)
    #expect(abs(fresh.mean - 30 / 3.6) < 1e-9 && abs(fresh.gust - 48 / 3.6) < 1e-9 && abs((fresh.heading ?? 0) + .pi / 2) < 1e-9)
    // More wind shows as more of everything, and a gale's sprays stay within three times a breeze's reach.
    let winds = stride(from: 0.0, through: 30, by: 0.5)
    for show in [WeatherWind.sheen, WeatherWind.reach, WeatherWind.lean, WeatherWind.pale, WeatherWind.flicker] {
        #expect(zip(winds, winds.dropFirst()).allSatisfy { show($0) <= show($1) })
    }
    #expect(WeatherWind.reach(40) <= 3 * WeatherWind.reach(4.3) + 1e-9)
}

/// Settings' Wind: 0 leaves the weather's wind as it is, 1 to 4 hold Canopy's four with the weather's own direction,
/// and the pin for pictures comes before either.
@Test func weatherWindHoldsWhatSettingsAsk() {
    let weather = LiveWeather.Conditions(code: 3, wind: 10, gusts: 21, windFrom: 200)
    #expect(WeatherWind.held(weather, pick: 0) == weather && WeatherWind.held(weather, pick: 9) == weather)
    for (pick, speed) in Canopy.held.enumerated() {
        let held = WeatherWind.held(weather, pick: pick + 1)
        #expect(abs(held.wind - speed * 3.6) < 1e-9 && abs(held.gusts - held.wind / 0.62) < 1e-9)
        #expect((held.windFrom, held.code) == (200, 3))
    }
    #expect(WeatherWind.held(weather, pick: 2, pin: 50).wind == 50)
    #expect(WeatherWind.knob("weather").key == "weather.wind")
}

/// Held, the wind is the whole picture's: the clouds drift and the rain leans by the same one. And at 30 fps, the
/// most calm skies are drawn at, nothing the wind moves steps 2 px a frame even at 50 km/h.
@MainActor @Test func weatherWindIsOneWind() throws {
    let defaults = UserDefaults.standard
    let before = (defaults.object(forKey: "weather.wind"), defaults.object(forKey: "weather.lock"))
    defer {
        defaults.set(before.0, forKey: "weather.wind")
        defaults.set(before.1, forKey: "weather.lock")
    }
    defaults.set(2, forKey: "weather.lock")
    defaults.set(4, forKey: "weather.wind")
    #expect(offered(true) { WeatherScene(size: small).conditions.wind } == Canopy.held[3] * 3.6)
    #expect(offered(false) { WeatherScene(size: small).conditions.wind } == 15)
    for wind in [7.2, 15, 30, 50] {
        #expect(WeatherWind.fastest(gust: wind / 3.6 / 0.62) / 30 < 2, "\(wind) km/h")
    }
}
