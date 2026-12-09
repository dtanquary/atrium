import CoreLocation
import SpriteKit

@MainActor func weather(size: CGSize) -> SKScene { WeatherScene(size: size) }

/// A photo of land with its sky cut out, for `WeatherScene` to stand under the sky. `aux` is red for how far away each
/// point is, as log distance from 0 (nearest) to 1 (32 times further), and green where there are trees and bushes.
/// `top` is where the photo's top edge sits, as a fraction of the screen's height, and `horizon` where the sky meets
/// the land behind it, just under the photo's lowest skyline.
@MainActor struct WeatherGround {
    let photo: SKTexture, aux: SKTexture
    let top: CGFloat, horizon: Double
    /// The place it is, with the numbers the ground is drawn by (WeatherPlaces.swift): Fort Ord's unless given.
    var place = WeatherPlace.fortOrd
    /// Its wind map, if it has one: the picture in Resources that says which tree, spray or tuft each point of the
    /// land is, for the wind to move it by (`WeatherWind`; docs/weather/wind.md says how one is baked). Without one
    /// the wind shows as gusts crossing the grass alone.
    var wind: String?

    /// Fort Ord's green hills and oak woodland (BLM, public domain). Its distances were estimated offline with Apple's
    /// Core ML Depth Anything V2.
    static var fortOrd: WeatherGround {
        WeatherGround(photo: sharedTexture("weather-ground.heic"), aux: sharedTexture("weather-ground-aux.png"), top: 0.56, horizon: 0.45,
                      wind: "weather-ground-wind.png")
    }
}

/// Rolling hills under whatever the weather is doing outside right now, from Open-Meteo every 15 minutes:
/// sun or moon and stars, drifting clouds, drizzle, rain, snow, fog or a thunderstorm. Day or night follows the
/// real Sun where you are, checked every minute, so it's right offline too. The view faces today's sunset, and from
/// first light until the Sun is 10° up its sunrise (`dawn`). Another wallpaper can stand on its own
/// `WeatherGround` under the same sky, with its own settings keys, and add to it in `addForeground()`.
class WeatherScene: SKScene, BatteryPaced {
    nonisolated static let knobs = settings("weather")

    /// What is being built from Dave's picks of 2026-12-08 (docs/weather.md), each drawn and offered only while the
    /// `unfinished` default is set, the switch that shows a wallpaper hidden as unfinished (Scenes.swift): without it
    /// Settings lists none of their rows, and Weather draws exactly as it did before them. One can be left out alone
    /// with `weather.without.<its name>`, to see the rest without it. Unhiding one is taking its case out of here,
    /// as the photographed grey skies' was on 2026-12-09 (docs/weather/skies.md).
    enum Unfinished: String, CaseIterable { case wind, cover, showers, rate, haze, places }
    /// Read each time, so a test or a snapshot can set it (`SNAPSHOT_DEFAULTS="unfinished=1,…"`); what Settings lists
    /// takes it once, as it is at launch.
    nonisolated static func offers(_ look: Unfinished) -> Bool {
        UserDefaults.standard.bool(forKey: "unfinished") && !UserDefaults.standard.bool(forKey: "weather.without.\(look.rawValue)")
    }

    /// The weather lock, cloud speed, time preview, the grass's seasons and the sunrise view, stored under `prefix`.
    nonisolated static func settings(_ prefix: String) -> [Knob] {
        [
            Knob(key: "\(prefix).lock", label: "Weather", range: 0...Double(8 + WeatherLive.picks.count), standard: 0, section: "Weather",
                 format: .choice(["Live where you are", "Clear", "Partly cloudy", "Overcast", "Fog", "Drizzle", "Rain", "Snow",
                                  "Thunderstorm"] + WeatherLive.picks)),
            Knob(key: "\(prefix).cloudSpeed", label: "Cloud speed", range: 1...15, standard: 6, section: "Weather", format: .times),
            Knob(key: "\(prefix).previewTime", label: "Preview a time of day", range: 0...1, standard: 0, section: "Preview",
                 format: .toggle),
            Knob(key: "\(prefix).previewHour", label: "Time", range: 0...24, standard: 13, section: "Preview", format: .clock,
                 shownWhen: "\(prefix).previewTime"),
            // Dave, 2026-12-02, as he chose for Canopy: green unless he asks for his own year (straw from mid-December
            // to April at 42°N).
            Knob(key: "\(prefix).seasons", label: "Follow my local seasons", range: 0...1, standard: 0, section: "Hills", format: .toggle),
            Knob(key: "\(prefix).sunrise", label: "Face the sunrise at dawn", range: 0...1, standard: 1, section: "Hills", format: .toggle),
        ] + (offers(.wind) ? [WeatherWind.knob(prefix)] : []) + WeatherPlace.knobs(prefix)
    }

    typealias Conditions = LiveWeather.Conditions

    private var report: Conditions     // the latest live weather, or the pinned test state
    private(set) var conditions: Conditions // what's on screen: `report`, or the Settings preview
    let live: Bool
    private let knobs: [Knob]
    /// The land it stands on: one of its own, given when it was made, or the Place menu's pick (`followsPlace`).
    private var ground: WeatherGround
    private let followsPlace: Bool
    private var lastUpdate: TimeInterval?
    private(set) var viewpoint: SkyCamera
    private var sinceTrack = 0.0, baking = false, skyDate = Date.distantPast
    /// The light the scene shows, kept to light it again when a report changes how much cloud there is.
    private var lit: SkyLight?
    /// Whether the view faces the sunrise just now (`dawn`), not the sunset.
    private var east = false
    /// How much faster than the real wind the clouds drift: they'd look still at real speed. From Settings.
    private var cloudSpeed: Double
    /// `calmRate` under fair skies and fog, whose clouds drift under 1 px a frame at 15 fps (2 at Cloud speed 15×);
    /// none in drizzle, rain, snow and storms, whose streaks, flakes and flashes are fast. Set as each weather is built.
    private(set) var batteryRate: Int? { didSet { batteryRateChanged(from: oldValue) } }
    /// 30 fps at most under the same calm skies on any power (Dave's call, 2026-12-02): at 60 the nearest clouds
    /// moved a sixth of a device pixel a frame, and the stars' twinkle is slower than that.
    private(set) var mainsRate: Int? { didSet { if mainsRate != oldValue { NotificationCenter.default.post(name: .batteryRateChanged, object: self) } } }
    /// The ceiling on battery in calm weather, for a wallpaper built on this one whose own motion is faster to take
    /// back (as A Tree for the Year did for its sway, until it was cut; nothing does now).
    class var calmRate: Int? { 15 }
    /// How far the cloud deck (km) and the cirrus (in their noise's own units) have drifted, wrapped where the noise
    /// repeats so the floats keep their precision.
    private var deckDrift = SIMD2<Double>.zero, cirrusDrift = SIMD2<Double>.zero

    // The sky shader's inputs; see `skyShader`. The ones that aren't private also light and haze a foreground.
    let skyBefore = SKUniform(name: "u_before", texture: nil), skyAfter = SKUniform(name: "u_after", texture: nil)
    let skyBlend = SKUniform(name: "u_blend", float: 1)
    let cameraUniforms = (lens: SKUniform(name: "u_cam", vectorFloat4: .zero), forward: SKUniform(name: "u_fwd", vectorFloat3: .zero),
                                  right: SKUniform(name: "u_right", vectorFloat3: .zero))
    private let sunDirection = SKUniform(name: "u_sun", vectorFloat3: [0, 0, 1]), sunDisc = SKUniform(name: "u_disc", vectorFloat3: .zero)
    private let moonPlace = SKUniform(name: "u_moon", vectorFloat4: [0, 0, 0, 0]), moonLight = SKUniform(name: "u_moonLight", vectorFloat3: [0, 0, 1])
    private let moonColour = SKUniform(name: "u_moonCol", vectorFloat3: .zero), starsUniform = SKUniform(name: "u_stars", float: 0) // how much they show
    private let starTurn = SKUniform(name: "u_turn", matrixFloat3x3: matrix_identity_float3x3)
    private let groundLight = SKUniform(name: "u_light", vectorFloat3: [1, 1, 1]), groundHaze = SKUniform(name: "u_haze", float: 0.05)
    let groundColour = SKUniform(name: "u_colour", float: 1), groundHazeLit = SKUniform(name: "u_hazeLit", float: 1)
    private let cloudLayer = SKUniform(name: "u_cloud", vectorFloat4: .zero), cloudDrift = SKUniform(name: "u_drift", vectorFloat2: .zero)
    private let cirrusShift = SKUniform(name: "u_cirrusDrift", vectorFloat2: .zero)
    private let cloudSun = SKUniform(name: "u_sunCol", vectorFloat3: .zero), cloudAmbient = SKUniform(name: "u_amb", vectorFloat3: .zero)
    private let cirrus = SKUniform(name: "u_high", float: 0), cirrusSun = SKUniform(name: "u_highCol", vectorFloat3: .zero)
    let fog = SKUniform(name: "u_fog", float: 0), snowCover = SKUniform(name: "u_snow", float: 0)
    private let nightUniform = SKUniform(name: "u_night", float: 0), backlit = SKUniform(name: "u_backlit", float: 0)
    private let mist = SKUniform(name: "u_mist", float: 0)
    /// The grass out of its photo's season: the open grass's colour is multiplied by this (rgb, as the photo's values,
    /// so the square of it in light), and a is how far it is from green, 0 at its peak (when the photo shows as it
    /// is) to 1 as dormant straw. Set from the grass's year where you are by `show`.
    let grassSeason = SKUniform(name: "u_grass", vectorFloat4: .zero)
    /// Cloud time for the billowing, 0…1 around one period of the noise it scrolls, so it wraps seamlessly.
    private let billow = SKUniform(name: "u_billow", float: 0)
    /// The shadows of the four nearest cumulus on the ground: each one's centre and radii in km (across the view and
    /// away from it), how much there is of each cloud, and how dark a shadow is in each colour.
    private let shadows = (0..<4).map { SKUniform(name: "u_shadow\($0)", vectorFloat4: .zero) }
    private let shadowLife = SKUniform(name: "u_shadowLife", vectorFloat4: .zero), shadowShade = SKUniform(name: "u_shade", vectorFloat3: [1, 1, 1])
    private let photoCloudSun = SKUniform(name: "u_cloudSun", vectorFloat3: .zero), photoCloudShade = SKUniform(name: "u_cloudAmb", vectorFloat3: .zero)
    private var sunNow = Sky.Vector(0, 0, 1)
    private let flashAmount = SKUniform(name: "u_flash", float: 0), flashPlace = SKUniform(name: "u_flashPos", vectorFloat3: .zero)
    /// Under a deck: its underside's colour, and how much the horizon takes it on instead of the clear sky's.
    let deck = SKUniform(name: "u_deck", vectorFloat4: .zero)
    /// Seconds, wrapping hourly: at rain's speeds a float counting days loses the streaks (see `WallpaperTime`).
    private let clock = SKUniform(name: "u_clock", float: 0)
    private let precipitation = SKUniform(name: "u_precip", vectorFloat4: .zero)
    private let rainColour = SKUniform(name: "u_rainCol", vectorFloat3: .zero), snowColour = SKUniform(name: "u_snowCol", vectorFloat3: .zero)
    private static let moonTexture = SKTexture(imageNamed: resource("weather-moon.png").path)

    /// Pass `conditions` to pin the scene to one state (snapshots); leave it nil to follow the live weather. Pass a
    /// `ground` to stand on it whatever Settings say; left nil, it is the Place menu's pick (Fort Ord's, until places
    /// are offered).
    init(size: CGSize, conditions: Conditions? = nil, ground: WeatherGround? = nil, settings prefix: String = "weather") {
        report = conditions ?? Self.drawn(LiveWeather.shared.latest ?? Conditions())
        self.conditions = report
        live = conditions == nil
        knobs = Self.settings(prefix)
        followsPlace = ground == nil
        let ground = ground ?? WeatherGround(WeatherPlace.chosen(among: knobs))
        self.ground = ground
        cloudSpeed = knobs[1].value
        windKnob = WeatherWind.knob(prefix)
        viewpoint = SkyCamera(aspect: size.width / size.height, horizon: ground.horizon(on: size), facing: 1.5 * .pi)
        super.init(size: size)
        east = dawn
        keepGusts()
        self.conditions = wanted
        build()
        if live {
            NotificationCenter.default.addObserver(self, selector: #selector(redraw), name: UserDefaults.didChangeNotification, object: nil)
            NotificationCenter.default.addObserver(self, selector: #selector(weatherChanged), name: LiveWeather.changed, object: nil)
        }
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func didMove(to view: SKView) {
        guard live, action(forKey: "poll") == nil else { return }
        Location.shared.start()
        run(.sequence([.wait(forDuration: 2), // give a remembered location fix a moment to land
                       .repeatForever(.sequence([.run { [weak self] in self?.ask() }, .wait(forDuration: 900)]))]),
            withKey: "poll")
    }

    /// Asks for the live weather, unless Settings holds a kind of weather: a held kind draws nothing of the report
    /// (`asked`), and asking all the same was 96 requests a day for nothing. Asked again as Settings change, so going
    /// back to Live fetches at once (`LiveWeather` turns away whatever comes sooner than it has anything new).
    private func ask() {
        if knobs[0].value < 0.5 { LiveWeather.shared.poll() }
    }

    /// The weather to show: the live weather or the kind it's locked to, and with the wind offered, in the wind
    /// Settings hold if they hold one (`WeatherWind.held`), which the clouds' drift and the rain's lean follow too;
    /// then with any numbers pinned for a picture (`pinned`).
    private var wanted: Conditions {
        guard live, Self.offers(.wind) else { return Self.pinned(asked) }
        return Self.pinned(WeatherWind.held(asked, pick: Int(windKnob.value), pin: UserDefaults.standard.object(forKey: WeatherWind.pin) as? Double))
    }

    /// The live weather, or the kind it's locked to in Settings.
    private var asked: Conditions {
        guard live, knobs[0].value > 0.5 else { return report }
        let kind = min(max(Int(knobs[0].value) - 1, 0), 9) // from 8 on, `WeatherLive.picks`, which the menu has only while they're offered
        // Across the view from left to right and a little away, so the clouds visibly travel; toward the viewer
        // they only grow, which barely reads as motion.
        let facing = self.facing * 180 / .pi
        return Conditions(code: [0, 2, 3, 45, 53, 63, 73, 95, 2, 81][kind], cloudCover: [5, 45, 100, 100, 100, 100, 100, 100, 75, 70][kind], wind: 15,
                          windFrom: (facing + 250).truncatingRemainder(dividingBy: 360),
                          highCloud: [30, 20, 0, 0, 0, 0, 0, 0, 20, 20][kind], snowDepth: kind == 6 ? 0.12 : 0, visibility: kind == 3 ? 400 : 30000)
    }

    /// Shows the weather it should: another kind of weather (or another strength of rain or snow) rebuilds the scene,
    /// crossfading from how it looked; the same weather with other numbers settles in with nothing rebuilt, since a
    /// live report nearly always differs a little from the last (a percent of cloud, a km/h of wind) and every
    /// rebuild rolled a new set of clouds. A preview's new time of day is baked within the second by `update`.
    @objc private func redraw() {
        if view != nil { ask() }
        cloudSpeed = knobs[1].value
        movePlace()
        if let lit { grassSeason.vectorFloat4Value = season(lit.date) }
        if looks != (Self.offers(.rate), Self.offers(.haze)) { return rebuild(wanted, fade: 4) } // a live look switched
        take(wanted)
    }

    /// Takes `next` as the weather to show (the tests' way in, too).
    func take(_ next: Conditions) {
        guard next != conditions else { return }
        // Rain and snow drawn by their rate ease to another strength (`settle`), with nothing built again.
        let another = next.kind != conditions.kind || (next.intensity != conditions.intensity && !looks.rate) || (next.code == 95) != (conditions.code == 95)
            || next.showery != conditions.showery // showers are another sky than steady rain's
        if another { return rebuild(next, fade: 4) }
        conditions = next
        relayer()
        settleClouds()
        lean()
        if let lit { light(by: lit) } // how even the light is goes by the cloud
        if let lit, !baking, abs(air.sky - lit.haze) > 0.005 { bakeSky(fade: true) } // the sky pales in step with the ground
    }

    /// Builds the scene again for `next`, crossfading from how it looked over `fade` seconds.
    private func rebuild(_ next: Conditions, fade seconds: TimeInterval) {
        let before = view?.texture(from: self)
        conditions = next
        build()
        guard let before else { return }
        let fade = SKSpriteNode(texture: before, size: size)
        fade.anchorPoint = .zero
        fade.zPosition = 100
        addChild(fade)
        fade.run(.sequence([.fadeOut(withDuration: seconds), .removeFromParent()]))
    }

    /// Whether the view should face the sunrise just now: with Face the sunrise at dawn on, from first light until
    /// the Sun is 10° up. The rest of the day it faces the sunset, as it always did, with the morning's Sun behind
    /// us on the hills: facing the Sun all morning too, the land was never front-lit.
    private var dawn: Bool {
        let here = Location.shared.coordinate
        return live && knobs[5].value > 0.5 && Self.dawn(now, latitude: here.latitude, longitude: here.longitude)
    }

    /// Whether it's dawn at `date`: the Sun east of the meridian and between 12° under the horizon and 10° over it.
    static func dawn(_ date: Date, latitude: Double, longitude: Double) -> Bool {
        let jd = Sky.julianDate(date)
        let sun = normalize(Sky.horizonMatrix(jd: jd, latitude: latitude, longitude: longitude) * Sky.sun(jd))
        return sun.x > 0 && sun.z > -0.208 && sun.z < 0.174
    }

    /// The way the view looks, in radians clockwise from north: toward today's sunset, or at dawn its sunrise.
    private var facing: Double {
        let west = Self.sunsetAzimuth(now, latitude: Location.shared.coordinate.latitude)
        return east ? 2 * .pi - west : west
    }

    /// Now, or today at the preview hour while previewing.
    var now: Date {
        guard live, knobs[2].value > 0.5 else { return Date() }
        return Calendar.current.startOfDay(for: Date()).addingTimeInterval(knobs[3].value * 3600)
    }

    /// Takes a new live report, keeping only what Weather draws, so one that differs only in the rest (the
    /// temperature changes with every report) is no change at all.
    @objc private func weatherChanged() {
        guard let latest = LiveWeather.shared.latest else { return }
        report = Self.drawn(latest)
        keepGusts()
        redraw()
    }

    private static func drawn(_ c: Conditions) -> Conditions {
        Conditions(code: c.code, cloudCover: c.cloudCover, wind: c.wind, windFrom: c.windFrom, highCloud: c.highCloud,
                   snowDepth: c.snowDepth, visibility: c.visibility).keeping(c)
    }

    // MARK: - Building the scene

    /// Rebuilds everything for the current conditions.
    private func build() {
        let calm = [.clear, .partlyCloudy, .overcast, .fog].contains(conditions.kind)
        (batteryRate, mainsRate) = (calm ? Self.calmRate : nil, calm ? 30 : nil)
        looks = (Self.offers(.rate), Self.offers(.haze))
        layer = conditions.brokenSky?.layer ?? 0
        showerPin = Self.offers(.showers) ? UserDefaults.standard.object(forKey: "weather.shower") as? Double : nil
        showerLit = showerNow
        haze = air.haze
        if looks.haze { groundHaze.floatValue = Float(haze) }
        removeAllChildren()
        removeAction(forKey: "lightning")
        wearSky()
        addSky()
        addPhotoClouds()
        addGround()
        addForeground()
        addPrecipitation()
        if conditions.showery { addBow() }
        if conditions.kind == .storm { addLightning() }
    }

    /// Anything standing on the ground in front of the land and behind the rain and snow, for a wallpaper built on
    /// this one. It's rebuilt with everything else when the weather changes.
    func addForeground() {}

    /// The light on the ground whenever the sky changes, for a foreground to match: `direct` from the Sun or Moon in
    /// direction `from` (x east, y north, z up), and `sky`, the diffuse light, both in the ground shader's units.
    func relight(direct: Sky.Vector, from: Sky.Vector, sky: Sky.Vector) {}

    // MARK: - Sky

    /// The physical sky (see WeatherSky.swift), facing today's sunset or at dawn its sunrise: stars, and the real Sun
    /// and Moon.
    private func addSky() {
        let here = Location.shared.coordinate
        viewpoint.facing = facing
        cameraUniforms.lens.vectorFloat4Value = [Float(viewpoint.tanH), Float(viewpoint.tanV), Float(viewpoint.horizon), Float(viewpoint.horizon - 0.06)]
        cameraUniforms.forward.vectorFloat3Value = SIMD3<Float>(viewpoint.forward)
        cameraUniforms.right.vectorFloat3Value = SIMD3<Float>(viewpoint.right)
        // Only the sky above the land is drawn: its opaque photo hid the rest, stars and all. The sprite starts where
        // the bake does, 0.06 under the horizon, or lower where a wide screen crops the photo's foot and so lowers its
        // skyline, and the shader is told where (a constant in its source; it has no uniform to spare).
        let photo = ground.photo.size(), landHeight = max(size.width, size.height * ground.top * photo.width / max(photo.height, 1))
            * photo.height / max(photo.width, 1) / size.height
        let bottom = ground.top - (ground.top - CGFloat(viewpoint.horizon - 0.06)) * landHeight / ground.top
        let sky = SKSpriteNode(color: .black, size: CGSize(width: size.width, height: size.height * (1 - bottom)))
        sky.anchorPoint = .zero
        sky.position.y = size.height * bottom
        // Full: 29 uniforms, against the 30 or so a shader takes (CLAUDE.md). Pack two into one before adding another.
        let source = Self.skyShader.replacingOccurrences(of: "SKY_BOTTOM", with: String(format: "%.6f", Double(bottom)))
        sky.shader = SKShader(source: shaderCommon + moonShade + source, uniforms: [
            SKUniform(name: "u_size", vectorFloat2: [Float(size.width), Float(size.height)]), skyBefore, skyAfter, skyBlend,
            cameraUniforms.lens, cameraUniforms.forward, cameraUniforms.right, sunDirection, sunDisc, moonPlace, moonLight,
            moonColour, starsUniform, starTurn, SKUniform(name: "u_moonTex", texture: Self.moonTexture),
            SKUniform(name: "u_noise", texture: CloudNoise.texture), cloudLayer, cloudDrift, cirrusShift, cloudSun, cloudAmbient, cirrus, cirrusSun, fog, deck, flashAmount, flashPlace, nightUniform, WallpaperTime.now,
        ])
        (skySprite, plainSky, skyBottom) = (sky, sky.shader, Double(bottom))
        dressSky() // in the photographed sky, if this weather wears one
        fog.floatValue = veil
        let clouds = conditions.clouds
        cloudLayer.vectorFloat4Value = SIMD4<Float>(clouds.cover, clouds.base, clouds.thickness, clouds.deck)
        cirrus.floatValue = clouds.cirrus
        snowCover.floatValue = Float(conditions.snowCover)
        addChild(sky)
        show(SkyLight.bake(camera: viewpoint, date: now, latitude: here.latitude, longitude: here.longitude, haze: air.sky), fade: false)
        track()
    }

    /// Bakes the sky for now off the main thread, then fades to it, or with `fade` off shows it straight.
    private func bakeSky(fade: Bool) {
        baking = true
        let (camera, date, here) = (viewpoint, now, Location.shared.coordinate)
        let more = air.sky
        Task.detached(priority: .utility) {
            let light = SkyLight.bake(camera: camera, date: date, latitude: here.latitude, longitude: here.longitude, haze: more)
            await MainActor.run { [weak self] in
                self?.show(light, fade: fade)
                self?.baking = false
            }
        }
    }

    private func show(_ light: SkyLight, fade: Bool) {
        skyDate = light.date
        skyBefore.textureValue = fade ? skyAfter.textureValue : light.texture
        skyAfter.textureValue = light.texture
        skyBlend.floatValue = fade ? 0 : 1
        lit = light
        self.light(by: light)
    }

    /// Lights the scene by `light`: the clouds, the land, rain and snow, the haze and the stars, for the weather it shows.
    private func light(by light: SkyLight) {
        let visible: Double = conditions.kind == .clear || conditions.kind == .partlyCloudy || conditions.showery ? 1 : 0
        let moonUp: Double = light.moon.z > 0 ? min(light.moonPower / 2.5e-6, 1) : 0
        let dark = smoothstep(-0.07, -0.25, light.sun.z)
        starsUniform.floatValue = Float(dark * (1 - 0.6 * moonUp) * visible)
        sunDisc.vectorFloat3Value = light.sun.z > -0.02 ? SIMD3<Float>(light.sunColour) : .zero
        // Haze dims the Sun's disc and the stars as it pales the sky they stand in (`SkyLight.bake`).
        if light.haze > 0 {
            sunDisc.vectorFloat3Value *= Float(WeatherLive.through(light.haze, up: light.sun.z))
            starsUniform.floatValue *= Float(WeatherLive.through(light.haze, up: 0.4))
        }
        // What comes through a deck is a low Sun's light mixed with the whole sky's and scattered many times, so most
        // of its colour has gone: left as it reaches the cloud, an overcast sunrise was rust-brown and a sunset maroon.
        let clouds = clouded
        // A broken layer washes it more than so little of a deck would, and more as it closes: left to its deck, a
        // layer over most of the sky was that rust-brown and maroon again.
        let wash = (layered ? 0.4 + 0.5 * layer : Double(clouds.deck * clouds.cover)) * smoothstep(0.35, 0.05, light.sun.z) * 0.75
        let throughDeck = light.sunAtCloud * (1 - wash) + Sky.Vector(repeating: light.sunAtCloud.sum() / 3) * wash
        cloudSun.vectorFloat3Value = SIMD3<Float>(throughDeck)
        photoCloudSun.vectorFloat3Value = SIMD3<Float>(light.sunAtCloud * 0.18)
        photoCloudShade.vectorFloat3Value = SIMD3<Float>(light.ambient * 0.5 + light.sunAtCloud * max(light.sun.z, 0) * 0.03)
        // Low cloud at night glows faintly orange-grey with the lights of towns beneath it.
        let night = smoothstep(-0.02, -0.15, light.sun.z)
        let skyglow = Sky.Vector(0.4, 0.32, 0.24) * night * Double(clouds.deck) * Double(clouds.cover)
        // Rain shows the light around it; snow is white in whatever light there is, the glow under a deck at night
        // included: without it the flakes were darker than the cloud behind them, like soot. Tone-mapped like the
        // shaders, with their shift toward blue by night.
        let shift = smoothstep(-0.05, -0.2, light.sun.z) * 0.6
        func display(_ v: Sky.Vector) -> SIMD3<Float> {
            let seen = v * (1 - shift) + Sky.Vector(0.62, 0.85, 1.45) * (v * Sky.Vector(0.2126, 0.7152, 0.0722)).sum() * shift
            return SIMD3<Float>((Sky.Vector(1, 1, 1) - exp(-seen)).squareRoot())
        }
        let around = (light.ambient + skyglow) * 0.5 + light.sunColour * max(light.sun.z, 0) * 0.04
        rainColour.vectorFloat3Value = display(around * 0.8)
        snowColour.vectorFloat3Value = display(around * 1.6 + Sky.Vector(repeating: 0.002))
        cloudAmbient.vectorFloat3Value = SIMD3<Float>(light.ambient + skyglow)
        let underside = (throughDeck * max(light.sun.z, 0) * 0.12 + (light.ambient + skyglow) * 0.22) * exp(-0.6 * (Double(clouds.thickness) - 1))
            * Sky.Vector(0.92, 0.97, 1.08) * 0.78 // as it looks near the horizon
        // A storm's dark base ends in a bright band on the horizon where the sky beyond it is clear.
        let underDeck: Float = conditions.kind == .fog ? 0.3 : conditions.kind == .storm ? 0.45 : clouds.cover > 0.9 ? 0.92 : clouds.deck * clouds.cover
        deck.vectorFloat4Value = SIMD4<Float>(SIMD3<Float>(underside), underDeck)
        let high = light.sun.z > -0.14 ? light.sun : light.moon, highPower = light.sun.z > -0.14 ? 1 : light.moonPower
        cirrusSun.vectorFloat3Value = SIMD3<Float>(Atmosphere.shared.sunlight(8, high.z) * highPower * light.exposure * veilLight(under: light.sun))
        // The ground photo was taken under an even overcast, so it's lit here as if its colours were that light's:
        // skylight, plus the Sun (or Moon) on the slopes that face it. Facing a low Sun we see the shaded sides of
        // the hills, so it adds little there; behind us, it lights them fully. Just after it rises, only some
        // slopes catch it.
        func direct(_ d: Sky.Vector) -> Double {
            let front = -dot(Sky.Vector(d.x, d.y, 0), viewpoint.forward)
            let facing = min(max(0.55 * d.z + 0.35 * front * (1 - d.z * d.z).squareRoot() + 0.15, 0), 1)
            return facing * (0.4 + 0.6 * smoothstep(0, 0.15, d.z))
        }
        let moonDirect = Atmosphere.shared.sunlight(viewpoint.height, light.moon.z) * light.moonPower * light.exposure
        // The eye and a camera both take some of a low Sun's colour out: left whole, the first light on green hills
        // was rust red, where sunrise on grass is gold.
        let low = 0.45 * smoothstep(0.2, 0, light.sun.z)
        let sunOnLand = light.sunColour * (1 - low) + Sky.Vector(1.08, 1, 0.86) * (light.sunColour * Sky.Vector(0.2126, 0.7152, 0.0722)).sum() * low
        var sunlit = light.ambient + sunOnLand * direct(light.sun) + moonDirect * direct(light.moon)
        // Under a deck of cloud the light is grey, even, and about half the day's.
        let overcast = conditions.cloudiness + shade, global: Sky.Vector = light.ambient + light.sunColour * max(light.sun.z, 0)
        let grey = Sky.Vector(repeating: global.sum() / 3 * 0.5 * exp(-0.4 * (Double(clouds.thickness) - 1))) + skyglow * 0.4
        sunlit = sunlit * (1 - overcast) + grey * overcast
        // The eye adapts to the land as well as the sky: facing a sunset the hills go dark, but not black.
        // In a cloud's shadow only the skylight is left: darker and a little bluer, softened toward photos' 40–60%.
        let ratio = (light.ambient * (1 - overcast) + grey * overcast) / Sky.Vector.one.replacing(with: sunlit, where: sunlit .> 1e-6)
        shadowShade.vectorFloat3Value = SIMD3<Float>(Sky.Vector.one * 0.35 + ratio * 0.65)
        let lit = sunlit / 8, brightness = (lit * Sky.Vector(0.2126, 0.7152, 0.0722)).sum()
        // The eye goes on adapting as the light goes: by starlight alone the land is dim, never black (it was 0 of
        // 255 on a clear night with no Moon, under a sky of 2).
        let seen = Self.adapted(brightness, sun: light.sun.z)
        groundLight.vectorFloat3Value = SIMD3<Float>(lit * seen)
        // Whatever stands on the ground is lit the same way: the Sun (or the Moon) from its direction, less under cloud,
        // and the diffuse light of the whole open sky (π times a patch of it) or the deck.
        let scale = seen / 8
        let (key, from) = light.sun.z > -0.02 ? (light.sunColour, light.sun) : (moonDirect, light.moon)
        relight(direct: key * (1 - overcast) * scale, from: from, sky: (light.ambient * .pi * (1 - overcast) + grey * overcast) * scale)
        // At night the eye sees less colour (the Purkinje shift), and the haze isn't lit from low down any more,
        // since the air near the ground is in the Earth's shadow while the high sky still glows.
        groundColour.floatValue = Float(smoothstep(0.002, 0.03, brightness) * (1 - 0.7 * smoothstep(-0.03, -0.2, light.sun.z)))
        grassSeason.vectorFloat4Value = season(light.date)
        groundHazeLit.floatValue = Float(0.25 + 0.75 * smoothstep(-0.03, 0.2, light.sun.z))
        // Valley mist forms on still, clear nights and lingers into the morning until the Sun burns it off; it's
        // there in fog, and a little after rain.
        let morning = Calendar.current.component(.hour, from: light.date) < 12
        let still = conditions.wind < 12 && [.clear, .partlyCloudy].contains(conditions.kind)
        let dawnMist = still ? smoothstep(-0.1, 0.02, light.sun.z) * (morning ? smoothstep(0.3, 0.1, light.sun.z) : 0) : 0
        let damp: Double = switch conditions.kind { case .fog: 0.7; case .drizzle, .rain: 0.3; default: 0 }
        mist.floatValue = Float(max(dawnMist * 0.8, damp))
        if ground.place.mist == nil { mist.floatValue = 0 }
        let ahead = max(dot(Sky.Vector(light.sun.x, light.sun.y, 0), viewpoint.forward), 0)
        backlit.floatValue = Float(smoothstep(0.3, 0.02, light.sun.z) * smoothstep(-0.25, -0.1, light.sun.z) * ahead * (1 - overcast))
        let moonNight = smoothstep(0.05, -0.1, light.sun.z)
        nightUniform.floatValue = Float(smoothstep(-0.05, -0.2, light.sun.z) * 0.6)
        moonColour.vectorFloat3Value = SIMD3<Float>(Atmosphere.shared.sunlight(viewpoint.height, light.moon.z) * (0.5 + 1.5 * moonNight))
        if light.haze > 0 { moonColour.vectorFloat3Value *= Float(WeatherLive.through(light.haze, up: light.moon.z)) }
    }

    /// How much the land's light is multiplied by as the eye adapts to it: compressed by its brightness (`^−0.38`),
    /// dimmed by night, and never so far that the land is darker than starlight shows it.
    static func adapted(_ brightness: Double, sun: Double) -> Double {
        max(pow(max(brightness, 1e-5), -0.38) * (1 - 0.6 * smoothstep(-0.03, -0.2, sun)), 0.028 / max(brightness, 1e-9))
    }

    /// The grass for `date` (`u_grass`): green as the photo has it, or with Follow my local seasons on, its year where
    /// you are (Phenology.swift): dormant straw through the winter, green from three weeks before the oaks' buds
    /// break until the hard freezes, cured a little in late summer. A day pinned for a picture (`weather.seasonDay`,
    /// set only by tests and snapshots) wears its own grass either way.
    func season(_ date: Date) -> SIMD4<Float> {
        let latitude = Location.shared.coordinate.latitude, pinned = UserDefaults.standard.double(forKey: "weather.seasonDay")
        guard pinned > 0 || knobs[4].value > 0.5 else { return SIMD4<Float>(1, 1, 1, 0) }
        let day = pinned > 0 ? pinned : Phenology.day(date, latitude: latitude)
        if ground.place != .fortOrd { return ground.place.season(day: day, latitude: latitude) }
        let greenness = Phenology.greenness(day: day, .whiteOak.moved(latitude: latitude, warmer: 0))
        return SIMD4<Float>(Self.grass(greenness: greenness), Float(1 - greenness))
    }

    /// What to multiply the ground photo's grass by for `greenness`, 0 dormant straw to 1 at its peak. In linear light
    /// dormant straw is R/G 1.30, B/G 0.58 and 1.6 times as bright, and peak green R/G 0.70, B/G 0.30 (A Tree for the
    /// Year's PhenoCam research, in git history); Fort Ord's open grass, shot in May, measures R/G 0.75, B/G 0.29.
    static func grass(greenness g: Double) -> SIMD3<Float> {
        let rg = 1.30 + (0.70 - 1.30) * g, bg = 0.58 + (0.30 - 0.58) * g, bright = 1.6 + (1.0 - 1.6) * g
        let scale = bright * (0.2126 * 0.75 + 0.7152 + 0.0722 * 0.29) / (0.2126 * rg + 0.7152 + 0.0722 * bg)
        return SIMD3<Float>(SIMD3(rg / 0.75, 1, bg / 0.29) * scale).squareRoot()
    }

    /// Moves the Sun and Moon to where they are now; they'd hop visibly if they only moved with each minute's bake.
    private func track() {
        let here = Location.shared.coordinate, jd = Sky.julianDate(now)
        let toHorizon = Sky.horizonMatrix(jd: jd, latitude: here.latitude, longitude: here.longitude)
        let sun = normalize(toHorizon * Sky.sun(jd)), moon = normalize(toHorizon * Sky.moon(jd))
        sunDirection.vectorFloat3Value = SIMD3<Float>(sun.z > -0.14 ? sun : moon) // what lights the clouds
        sunNow = sun
        turnStars()
        guard let at = viewpoint.screen(moon), moon.z > -0.01 else { moonPlace.vectorFloat4Value = [0, 0, 0, 0]; return }
        // Light it from the real Sun, and turn it so its north points to the celestial pole, as in Night Sky.
        func angle(toward target: Sky.Vector) -> Double {
            let step = normalize(moon + (target - moon * dot(moon, target)) * 0.02)
            guard let next = viewpoint.screen(step) else { return 0 }
            return atan2((next.y - at.y) * size.height, (next.x - at.x) * size.width)
        }
        let north = angle(toward: normalize(toHorizon * Sky.Vector(0, 0, 1))), toSun = angle(toward: sun)
        let phase = acos(2 * Sky.moonPhase(jd).lit - 1) // the Sun–Moon–Earth angle
        moonLight.vectorFloat3Value = [Float(sin(phase) * cos(toSun)), Float(sin(phase) * sin(toSun)), Float(cos(phase))]
        moonPlace.vectorFloat4Value = [Float(at.x * size.width), Float(at.y * size.height), 15, Float(north - .pi / 2)]
    }

    /// Turns the stars to where the sky is now. `update` calls it every frame while they show: a second's turn at once
    /// is a fifth of a pixel, which every star would take on the same frame.
    private func turnStars() {
        let here = Location.shared.coordinate
        let turn = viewpoint.amongStars(now, latitude: here.latitude, longitude: here.longitude)
        starTurn.matrixFloat3x3Value = simd_float3x3(columns: (SIMD3<Float>(turn.columns.0), SIMD3<Float>(turn.columns.1),
                                                               SIMD3<Float>(turn.columns.2)))
    }

    /// Where the Sun sets today, in radians clockwise from north, so sunsets happen in view; due west where it
    /// doesn't set or doesn't rise.
    static func sunsetAzimuth(_ date: Date, latitude: Double) -> Double {
        let declination = asin(Sky.sun(Sky.julianDate(date)).z)
        let cosine = sin(declination) / cos(latitude * .pi / 180)
        return abs(cosine) < 1 ? 2 * .pi - acos(cosine) : 1.5 * .pi
    }

    /// The sky from its baked texture, crossfading into each new bake, with stars, the Sun and the Moon on top.
    /// Light is linear until the end, then tone-mapped like film.
    private static let skyShader = skySource.start + skySource.density + skySource.light + skySource.lumps + skySource.end
    /// `skyShader` in parts, so that a photographed sky (`PhotoSky`, WeatherSkies.swift) can give the cloud layer its
    /// own `density` and `lumps` in place of the noise's and share every other line: the layer's light, the
    /// lightning, the fog and the night. Joined as they stand they are the shader as it always was.
    static let skySource = (start: """
    vec3 decode(vec3 c) { return c * c * 4.0; }

    // Where to sample the baked tileable noise (CloudNoise) for point p. SKShader can't pass a sampler to a function,
    // so the fetches stay in main().
    vec2 nuv(vec2 p) { return (fract(p) * 256.0 + 0.5) / 257.0; }

    // Cloud density, 0…1, from two fetches: billows and fbm for the big shapes, and fine fbm drifting a little
    // differently so the clouds slowly change shape. `lod` fades detail with distance; `deck` 1 is a flat sheet.
    float cloudShape(vec4 a, vec4 b, float cover, float deck, float lod) {
        float shape = mix(a.g * 0.6 + a.r * 0.4, a.r * 0.5 + 0.35, deck);
        float d = shape + (b.b - 0.5) * 0.35 * (1.0 - lod) + (b.r - 0.5) * 0.12;
        return smoothstep(1.0 - cover, 1.0 - cover + mix(0.18, 0.5, deck), d);
    }

    // Where a direction among the stars lands through the lens: `turn` is a rotation, so its columns turn it back.
    vec2 throughLens(vec3 s, mat3 turn) { return vec2(dot(s, turn[0]), dot(s, turn[2])) / dot(s, turn[1]); }

    // A layer of stars fixed to the sky, so they turn with it. `at` is this pixel through the lens (x right, 1 ahead,
    // z up), `scale` its points per unit, and `turn` takes it to a direction among the stars. The grid of `cell`-point
    // squares lies on the six faces of a cube around the sky, evenly in angle and a whole number to a face, so no
    // star meets a face's edge; a star is then drawn where its own direction lands on screen, so it stays round
    // wherever the grid is skewed. Cells cover less sky toward a face's edges, so fewer of those hold a star.
    float skyStars(vec3 at, mat3 turn, float scale, float cell, float density, float t) {
        vec3 e = turn * at;
        vec3 a = abs(e);
        vec3 n = a.x > a.y && a.x > a.z ? vec3(sign(e.x), 0.0, 0.0) : (a.y > a.z ? vec3(0.0, sign(e.y), 0.0) : vec3(0.0, 0.0, sign(e.z)));
        vec3 u = n.yzx;
        vec3 v = n.zxy;
        // 1.96: a quarter turn to a face, times 1.25 so the cells average `cell` points across over the view, since
        // the lens spreads the sky wider away from its centre on the horizon.
        float cells = floor(scale * 1.96 / cell + 0.5);
        vec2 g = floor((atan(vec2(dot(e, u), dot(e, v)) / dot(e, n)) / 1.5708 + 0.5) * cells);
        vec4 r = hash42(g + dot(n, vec3(1237.0, 2473.0, 3719.0)) + cell * 131.0); // its own stars on each face and in each layer
        vec2 c = tan(((g + 0.5) / cells - 0.5) * 1.5708);
        if (r.x > density * (1.0 + c.x * c.x) * (1.0 + c.y * c.y) / pow(1.0 + dot(c, c), 1.5)) { return 0.0; }
        vec2 off = (r.yz - 0.5) * 0.7;
        vec2 w = tan(((g + 0.5 + off) / cells - 0.5) * 1.5708);
        // The star's room: how far it is from its cell's nearest edge, in points, on a cell the cube has skewed.
        vec2 edge = (0.5 - abs(off)) * sqrt((1.0 + c * c) / (1.0 + dot(c, c)));
        return starLight(length(throughLens(n + u * w.x + v * w.y, turn) - at.xz) * scale, min(edge.x, edge.y) * scale * 1.5708 / cells, r, t);
    }

    // Henyey–Greenstein: how much light a cloud scatters forward, toward us when we face the Sun.
    float hg(float c, float g) { return (1.0 - g * g) / pow(1.0 + g * g - 2.0 * g * c, 1.5) * 0.0796; }

    void main() {
        vec2 uv = vec2(v_tex_coord.x, SKY_BOTTOM + v_tex_coord.y * (1.0 - SKY_BOTTOM)); // the sprite starts there
        vec2 pts = uv * u_size;
        vec3 rd = normalize(u_right * ((uv.x * 2.0 - 1.0) * u_cam.x) + u_fwd + vec3(0.0, 0.0, (uv.y - u_cam.z) * 2.0 * u_cam.y));
        vec2 st = vec2(uv.x, max(uv.y - u_cam.w, 0.0) / (1.0 - u_cam.w));
        vec3 col = mix(decode(texture2D(u_before, st).rgb), decode(texture2D(u_after, st).rgb), u_blend);

        // Stars where the sky is dark enough, thinning toward the brighter horizon.
        if (u_stars > 0.0) {
            vec3 at = vec3((uv.x * 2.0 - 1.0) * u_cam.x, 1.0, (uv.y - u_cam.z) * 2.0 * u_cam.y);
            float scale = u_size.x * 0.5 / u_cam.x;
            float s = skyStars(at, u_turn, scale, 9.0, 0.3, u_now) + 0.6 * skyStars(at, u_turn, scale, 5.0, 0.22, u_now);
            col += vec3(0.9, 0.93, 1.0) * s * u_stars * 0.5 * clamp(1.0 - dot(col, vec3(0.3, 0.5, 0.2)) * 3.0, 0.0, 1.0);
        }
        // The Sun: a limb-darkened disc and a soft photographic glow, hidden by cloud below.
        float c = dot(rd, u_sun);
        float ang = acos(clamp(c, -1.0, 1.0));
        float disc = smoothstep(0.0050, 0.0044, ang);
        vec3 sunLight = u_disc * (disc * 60.0 * (0.6 + 0.4 * sqrt(max(1.0 - ang * ang / 0.000022, 0.0))) + 0.25 * exp(-ang * 40.0) + 0.02 * exp(-ang * 8.0));
        // The Moon: NASA's photo of the near side, lit from the real Sun, with a little earthshine on the dark part.
        vec2 m = (pts - u_moon.xy) / max(u_moon.z, 0.001);
        if (u_moon.z > 0.0 && dot(m, m) < 1.0) {
            float cs = cos(u_moon.w);
            float sn = sin(u_moon.w);
            vec4 surface = texture2D(u_moonTex, vec2(cs * m.x + sn * m.y, cs * m.y - sn * m.x) * 0.5 + 0.5);
            vec3 n = vec3(m, sqrt(max(1.0 - dot(m, m), 0.0)));
            float lit = moonShade(n, u_moonLight);
            col += surface.rgb * surface.rgb * u_moonCol * (lit + 0.015) * surface.a;
        }

        // Clouds: a flat layer at u_cloud.y km, seen in perspective, so they shrink and flatten toward the horizon.
        // Lit from three looks at the density: here, a little further along the ray (less cloud there means this is
        // a cloud's top edge on screen) and toward the Sun (cloud between here and the light).
        float T = 1.0;
        float flashTex = 1.0; // lightning lights the cloud's lumps unevenly
        vec3 cl = vec3(0.0);
        vec2 st0 = vec2(uv.x, (u_cam.z + 0.01 - u_cam.w) / (1.0 - u_cam.w));
        vec3 haze = mix(decode(texture2D(u_before, st0).rgb), decode(texture2D(u_after, st0).rgb), u_blend);
        vec3 under = vec3(dot(min(haze, vec3(1.5)), vec3(0.3, 0.5, 0.2))) * 0.08 + u_deck.rgb * 0.9; // the deck's own underside, far off
        haze = mix(min(haze, vec3(mix(40.0, 1.5, u_deck.a))), under, u_deck.a); // as it looks under the deck
        if (rd.z > 0.0 && u_cloud.x > 0.0) {
            float tBase = u_cloud.y / rd.z;

    """, density: """
            float lod = clamp(log2(tBase / 6.0) * 0.4, 0.0, 1.0);
            vec2 P = rd.xy * tBase + u_drift;
            vec2 toSun = u_sun.xy / max(length(u_sun.xy), 0.0001);
            vec4 na1 = texture2D(u_noise, nuv(P * 0.045));
            vec4 nb1 = texture2D(u_noise, nuv(P * 0.19 + na1.a * 0.3 + u_now * 0.00002));
            float d = cloudShape(na1, nb1, u_cloud.x, u_cloud.w, lod);
            vec2 Pu = P + normalize(rd.xy) * 0.35 * tBase / 6.0;
            vec4 na2 = texture2D(u_noise, nuv(Pu * 0.045));
            vec4 nb2 = texture2D(u_noise, nuv(Pu * 0.19 + na2.a * 0.3 + u_now * 0.00002));
            float du = cloudShape(na2, nb2, u_cloud.x, u_cloud.w, lod);
            vec2 Ps = P + toSun * 0.5;
            vec4 na3 = texture2D(u_noise, nuv(Ps * 0.045));
            vec4 nb3 = texture2D(u_noise, nuv(Ps * 0.19 + na3.a * 0.3 + u_now * 0.00002));
            float ds = cloudShape(na3, nb3, u_cloud.x, u_cloud.w, lod);

    """, light: """
            // A deck is opaque, or the Sun's glow behind it shows through; heaped cloud has soft, thin edges.
            float a = (1.0 - exp(-d * mix(6.0, 14.0, u_cloud.w) * u_cloud.z)) * smoothstep(0.0, 0.03, rd.z);
            float thin = exp(-d * 3.0 * u_cloud.z);                      // light getting through
            float top = clamp((d - du) * 3.0 + 0.35, 0.0, 1.0);         // a cloud's top edge on screen
            float high = smoothstep(0.0, 0.35, u_sun.z);                 // the Sun above the clouds' sides
            float shadow = exp(-ds * 2.5 * u_cloud.z);                   // cloud between here and the Sun
            // Seen from below, bases are grey: sunlight diffused through the cloud plus skylight, about as bright as
            // the blue beside them. Faces lit by the Sun are white; toward the Sun we see dark sides with bright rims.
            float face = 0.55 - 0.45 * c;
            vec3 base = u_sunCol * max(u_sun.z, 0.0) * mix(mix(0.04, 0.12, u_cloud.w), 0.16, thin) + u_amb * 0.22;
            // An overcast sky is brighter overhead than at the horizon (the CIE overcast sky), and faintly blue.
            base *= mix(vec3(1.0), vec3(0.92, 0.97, 1.08) * (0.75 + 1.2 * rd.z), u_cloud.w);

    """, lumps: """
            // A deck's underside is lumpy: rolls of thicker, darker cloud between thinner, brighter gaps. Thicker
            // decks are darker overall, down to a storm's slate.
            float lumps = na1.r * 0.55 + nb1.b * 0.3 + na1.g * 0.15;
            flashTex = 0.15 + 1.7 * smoothstep(0.3, 0.8, na1.g * 0.5 + nb1.r * 0.5);
            base *= mix(1.0, 0.55 + 0.9 * lumps, u_cloud.w) * exp(-0.6 * (u_cloud.z - 1.0));

    """, end: """
            vec3 lit = u_sunCol * 0.3 * shadow;
            // A low Sun lights the sides of heaped cloud, but not the underside of a deck: lit so, an overcast sky
            // away from the Sun took its colour whole, rust-brown at sunrise, and before it rose went near black.
            float litFrac = clamp(top * high * face * 1.5 + (1.0 - high) * face * (1.0 - u_cloud.w), 0.0, 1.0);
            cl = (mix(base, lit, litFrac) * (1.0 - 0.3 * u_cloud.w * d) + u_sunCol * shadow * thin * hg(c, 0.75) * 1.2) * a;
            T = 1.0 - a;
            // Distant cloud fades into the horizon haze, as a real sky ends in a pale band, not a cut-out edge. Under
            // a deck that band is the deck's own grey (u_deck), only a little brighter toward the Sun. With the Sun
            // low, the clear sky beyond a deck shows in the band alone, and above it far cloud fades to the deck's own
            // grey: the horizon's colour in each column, carried up, stood over a storm's sunset as pillars. By day
            // the horizon is one pale colour, and its lift up the sky is part of a storm's slate.
            float far = 1.0 - exp(-tBase / mix(45.0, 25.0, u_cloud.w));
            float above = (1.0 - smoothstep(0.2, 0.35, u_sun.z)) * min(u_deck.a * 2.0, 1.0) * smoothstep(0.02, 0.2, rd.z);
            cl = mix(cl, mix(haze, under, above) * (1.0 - T), far);
        }
        // High cirrus at 8 km: fine streaks along the wind, still lit pink after sunset down here.
        if (rd.z > 0.0 && u_high > 0.0) {
            vec2 H = rd.xy * (8.0 / rd.z);
            vec2 hs = vec2(H.x * 0.8 + H.y * 0.6, H.y * 0.8 - H.x * 0.6) * vec2(0.012, 0.09) + u_cirrusDrift;
            vec4 h1 = texture2D(u_noise, nuv(hs));
            vec4 h2 = texture2D(u_noise, nuv(hs * vec2(3.1, 2.3) + h1.a * 0.2));
            float ci = smoothstep(1.0 - u_high, 1.2 - u_high, h1.r * 0.7 + h2.b * 0.3) * (0.3 + 0.7 * h2.r);
            ci *= smoothstep(0.02, 0.12, rd.z) * 0.55;
            cl = cl + T * ci * (u_highCol * (0.7 + 6.0 * hg(c, 0.8)) + u_amb * 0.35);
            T *= 1.0 - ci;
        }
        col = col * T + cl + sunLight * T;
        // The cloud layer ends just over the horizon, and under a deck the clear sky's bright foot showed below it
        // wherever the land dips that low: a cyan-white sliver in the skyline's lowest notch on a rainy noon. By day
        // the lowest two degrees take the deck's own grey, by how much of a deck there is. Not with the Sun low,
        // when that strip is the sunset showing under the deck (above).
        col = mix(col, under, min(u_deck.a * 1.3, 1.0) * smoothstep(0.035, 0.005, rd.z) * smoothstep(0.2, 0.35, u_sun.z));

        // Lightning inside the cloud: brightest in medium-thick cloud around the strike, a faint lift everywhere.
        if (u_flash > 0.0) {
            vec2 off = (uv - u_flashPos.xy) * vec2(u_size.x / u_size.y, 1.0);
            float glow = u_flash * exp(-dot(off, off) / u_flashPos.z) * flashTex;
            float cloudA = 1.0 - T;
            col += vec3(0.85, 0.76, 0.86) * (glow * (0.3 + cloudA * (1.0 - 0.5 * cloudA)) * 2.5 + u_flash * 0.05); // mauve in photos
        }

        // Fog: optically thick, so it's grey-white whatever the sky's colour, and it swallows the low sky first.
        if (u_fog > 0.0) {
            vec3 fogCol = mix(haze, vec3(dot(haze, vec3(0.3, 0.5, 0.2))), 0.7) * 0.95;
            col = mix(col, fogCol, clamp(u_fog * 1.6, 0.0, 0.97) * smoothstep(u_cam.z + 1.2 * u_fog, u_cam.z - 0.05, uv.y));
        }
        // By night the eye sees little colour, and what it sees shifts blue (the Purkinje shift): moonlit cloud is silver.
        col = mix(col, vec3(dot(col, vec3(0.2126, 0.7152, 0.0722))) * vec3(0.62, 0.85, 1.45), u_night);
        col = sqrt(1.0 - exp(-col)); // film-like roll-off, then roughly sRGB
        gl_FragColor = vec4(col + (hash21(pts * 2.0) - 0.5) / 128.0, 1.0);
    }
    """)

    // MARK: - Skies

    /// The photographed sky a grey day wears in place of the layer of noise (`PhotoSky`), or nil. Kept while the
    /// scene is built again for the same weather, so the view that turns at dawn sees the other side of the same sky.
    private var photoSky: PhotoSky?

    /// The photographed sky this weather should wear, if any.
    var skyLook: PhotoSky.Look? { conditions.photoSky }

    /// Keeps the photographed sky for the weather being built, or takes another: a new part of a photograph each time.
    private func wearSky() {
        guard let look = skyLook else { return photoSky = nil }
        if photoSky?.wears(look) != true { photoSky = PhotoSky(look, toward: conditions.windToward) }
        photoSky?.cover = look.cover
    }

    /// Moves the photographed sky with the wind, at the speed the layer of noise had.
    private func driftSky(_ dt: Double) {
        photoSky?.drift(toward: conditions.windToward, rate: conditions.wind / 3600 * 0.6 * cloudSpeed / Double(conditions.clouds.base),
                        across: simd_dot(conditions.windToward, SIMD2(viewpoint.right.x, viewpoint.right.y)), dt: dt)
    }

    // MARK: - Photo clouds

    /// Real cumulus cut out of photos (Resources/weather-cloud-*.heic, credited in weather-credits.tsv): each one's
    /// width in km, and the range of its brightness in the photo (2nd and 98th percentiles of its luminance, in linear light, where it is over half opaque) so
    /// the shader can relight it, darkest to skylight and brightest to sunlight. Procedural cumulus looked like smears.
    static let photoClouds: [(name: String, km: Double, lum: SIMD2<Float>, tower: Bool)] = [
        ("cu-humilis-1", 1.2, [0.63, 0.86], false), ("cu-humilis-2", 1.0, [0.74, 0.88], false),
        ("cu-humilis-4", 1.3, [0.60, 0.98], false), ("cu-humilis-5", 1.6, [0.68, 0.95], false),
        ("cu-mediocris-1", 2.6, [0.35, 0.93], false), ("cu-mediocris-2", 2.2, [0.64, 0.86], false),
        ("cu-mediocris-3", 1.8, [0.40, 0.97], false), ("cu-mediocris-4", 2.2, [0.42, 0.94], false),
        ("cu-mediocris-5", 1.9, [0.62, 0.96], false), ("cu-mediocris-6", 1.8, [0.48, 0.97], false),
        ("cu-mediocris-7", 2.4, [0.38, 0.86], false),
        ("cu-flat-1", 3.5, [0.50, 0.83], false), ("cu-flat-2", 1.4, [0.81, 0.96], false),
        ("cu-congestus-3", 4.5, [0.65, 0.90], true),
    ] // ponytail: thirteen clouds and one tower from two skies; another sky's cut-outs would vary them further
    /// Each cloud as packed, kept while this scene lives so one that drifts off isn't packed again when it's next
    /// picked, and shared with any other scene showing it.
    private var cloudTextures: [String: SKTexture] = [:]

    private func cloudTexture(_ name: String) -> SKTexture {
        if let texture = cloudTextures[name] { return texture }
        let texture = sharedTexture("weather-cloud-\(name)") {
            let texture = Self.packedCloud(name).map { SKTexture(cgImage: $0) } ?? SKTexture()
            texture.usesMipmaps = true // drawn far smaller than the photo when far away
            return texture
        }
        cloudTextures[name] = texture
        return texture
    }

    /// A cloud photo repacked for its shader, which only needs its brightness to relight it: red and blue are its
    /// luminance, green its thickness (its alpha blurred by σ ≈ 3% of its width), alpha as it was. Forming and
    /// dissolving by thickness grows a cloud from a core and thins it from the edges; by raw alpha it broke into
    /// scraps and holes, since the photos have thin patches inside.
    private static func packedCloud(_ name: String) -> CGImage? {
        guard let image = NSImage(contentsOf: resource("weather-cloud-\(name).heic"))?.cgImage(forProposedRect: nil, context: nil, hints: nil),
              let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let data = context.data
        else { return nil }
        let (w, h) = (image.width, image.height)
        context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
        let pixels = data.bindMemory(to: UInt8.self, capacity: w * h * 4)
        var thickness = (0..<w * h).map { Float(pixels[$0 * 4 + 3]) / 255 }
        for _ in 0..<2 { boxBlur(&thickness, w, h, radius: max(1, w * 37 / 1000)) } // two passes ≈ a gaussian of σ 3%
        for i in 0..<w * h {
            let (r, g, b) = (Float(pixels[i * 4]), Float(pixels[i * 4 + 1]), Float(pixels[i * 4 + 2]))
            let luminance = UInt8(min(0.2126 * r + 0.7152 * g + 0.0722 * b, 255)) // premultiplied, like its alpha
            pixels[i * 4] = luminance
            pixels[i * 4 + 1] = UInt8(min(thickness[i], 1) * Float(pixels[i * 4 + 3]))
            pixels[i * 4 + 2] = luminance
        }
        return context.makeImage()
    }

    /// Blurs a single-channel image in place by averaging over a (2r+1)² box, one row then one column at a time.
    private static func boxBlur(_ values: inout [Float], _ w: Int, _ h: Int, radius r: Int) {
        var across = values
        let span = Float(2 * r + 1)
        for y in 0..<h {
            let row = y * w
            var sum = (-r...r).reduce(Float(0)) { $0 + values[row + min(max($1, 0), w - 1)] }
            for x in 0..<w {
                across[row + x] = sum / span
                sum += values[row + min(x + r + 1, w - 1)] - values[row + max(x - r, 0)]
            }
        }
        for x in 0..<w {
            var sum = (-r...r).reduce(Float(0)) { $0 + across[min(max($1, 0), h - 1) * w + x] }
            for y in 0..<h {
                values[y * w + x] = sum / span
                sum += across[min(y + r + 1, h - 1) * w + x] - across[max(y - r, 0) * w + x]
            }
        }
    }

    /// A cloud on screen: where it is, in km across the view and away from it, its base height and width in km, and
    /// how far through its life it is.
    private struct DriftingCloud {
        let node: SKSpriteNode
        var across, away, base, km: Double
        var age: Double, life: Double
    }
    private var photoCloudsShown: [DriftingCloud] = []
    /// The cumulus' draws: seeded from `weather.seed` when it's set (for two renders that differ only by the code;
    /// nothing but the tests and snapshots sets it), at random otherwise.
    private var rng = SplitMix(state: UserDefaults.standard.integer(forKey: "weather.seed") > 0
        ? UInt64(UserDefaults.standard.integer(forKey: "weather.seed")) : .random(in: 1...UInt64.max))
    private lazy var photoCloudShader: SKShader = {
        let shader = SKShader(source: Self.photoCloudShaderSource, uniforms: [
            photoCloudSun, photoCloudShade, skyBefore, skyAfter, skyBlend, cameraUniforms.lens, nightUniform, billow,
            SKUniform(name: "u_noise", texture: CloudNoise.texture),
        ])
        shader.attributes = [SKAttribute(name: "a_lum", type: .vectorFloat2), SKAttribute(name: "a_far", type: .float),
                             SKAttribute(name: "a_back", type: .float), SKAttribute(name: "a_screen", type: .vectorFloat4),
                             SKAttribute(name: "a_cloud", type: .vectorFloat4), SKAttribute(name: "a_sun", type: .vectorFloat4)]
        return shader
    }()

    /// How far off a new cumulus is, in km: from 3.5 (high on the screen and big) to 34 (small, on the horizon), more
    /// of them far than near. Much further and the ridge hides them.
    private func cloudDistance() -> Double { 3.5 + 30 * pow(.random(in: 0...1, using: &rng), 1.8) }

    /// How long a cumulus lives, sped up with the drift but never under three minutes: 10–20 minutes for a small one,
    /// 20–30 for a medium one, 30–45 for a tower.
    private func cloudLifetime(km: Double) -> Double {
        let minutes: ClosedRange<Double> = km < 1.5 ? 10...20 : km < 4 ? 20...30 : 30...45
        return max(180, .random(in: minutes, using: &rng) * 60 / cloudSpeed)
    }

    /// Fair-weather cumulus, a few on a mainly clear day and more when it's partly cloudy, now and then a tower. They
    /// start part-way through their lives, so they don't all form at once.
    private func addPhotoClouds() {
        photoCloudsShown = []
        overhead = []
        for _ in 0..<cloudsWanted { addCloud(formed: true) }
        driftClouds(0)
    }

    /// How many cumulus the sky holds for the cloud there is: 6 to 20 when it's partly cloudy, 1 to 7 on a mainly
    /// clear day with some.
    private var cloudsWanted: Int {
        let cover = conditions.brokenSky?.lower ?? conditions.cloudCover / 100
        return conditions.kind == .partlyCloudy || conditions.showery ? 6 + Int(cover * 14) : conditions.kind == .clear && cover > 0.08 ? 1 + Int(cover * 6) : 0
    }

    /// One more cumulus somewhere in view, part-way through its life (`formed`) or to form within a minute and a half.
    private func addCloud(formed: Bool) {
        // One tower at most, now and then; showers fall from them, so their sky has up to three.
        let tower = conditions.showery ? photoCloudsShown.filter { $0.base < 1 }.count < 3 && Double.random(in: 0...1, using: &rng) < 0.4
            : !photoCloudsShown.contains { $0.base < 1 } && Double.random(in: 0...1, using: &rng) < 0.15
        let pick = Self.photoClouds.filter { $0.tower == tower }.randomElement(using: &rng)!
        let node = SKSpriteNode(texture: cloudTexture(pick.name))
        node.anchorPoint = CGPoint(x: 0.5, y: 0.077) // the photo's base, in a node 4% bigger so puffs can swell
        node.shader = photoCloudShader
        node.userData = ["seed": SIMD2<Float>(Float.random(in: 0...1, using: &rng), Float.random(in: 0...1, using: &rng))]
        node.setValue(SKAttributeValue(vectorFloat2: pick.lum), forAttribute: "a_lum")
        node.xScale = Bool.random(using: &rng) ? 1 : -1
        addChild(node)
        // Towers stand far off, where the ridge hides the bottom of their photo.
        let away = tower ? Double.random(in: 26...40, using: &rng) : cloudDistance()
        let life = cloudLifetime(km: pick.km)
        let across = Double.random(in: -1.15...1.15, using: &rng) * viewpoint.tanH * away
        let base = tower ? 0.9 : 1.3 + .random(in: 0...0.3, using: &rng), km = pick.km * .random(in: 0.85...1.2, using: &rng)
        let age = formed ? .random(in: 0.15...0.75, using: &rng) * life : -.random(in: 0...90, using: &rng)
        photoCloudsShown.append(DriftingCloud(node: node, across: across, away: away, base: base, km: km, age: age, life: life))
    }

    /// After a report with more cloud or less: new cumulus form over the next minute or two, and the ones too many,
    /// the oldest, start to dissolve and aren't replaced (`driftClouds`). The rest drift on as they were.
    private func settleClouds() {
        let spare = photoCloudsShown.count - cloudsWanted
        for _ in 0..<max(-spare, 0) { addCloud(formed: false) }
        let oldest = photoCloudsShown.indices.sorted { photoCloudsShown[$0].age / photoCloudsShown[$0].life > photoCloudsShown[$1].age / photoCloudsShown[$1].life }
        for i in oldest.prefix(max(spare, 0)) { photoCloudsShown[i].age = max(photoCloudsShown[i].age, 0.8 * photoCloudsShown[i].life) }
        driftClouds(0)
    }

    /// Moves the clouds with the wind and places them in perspective. Each forms, grows a little and dissolves over
    /// its life, then forms again somewhere else in view as another cloud; one that drifts out of view comes back in,
    /// already formed, on the upwind side.
    private func driftClouds(_ dt: Double) {
        guard !photoCloudsShown.isEmpty else { return }
        let speed = conditions.wind / 3600 * 1.3 * cloudSpeed // km/s; the wind at cloud height is a little stronger
        let toward = conditions.windToward
        let across = simd_dot(toward, SIMD2(viewpoint.right.x, viewpoint.right.y)) * speed
        let away = simd_dot(toward, SIMD2(viewpoint.forward.x, viewpoint.forward.y)) * speed
        let (w, h) = (Double(size.width), Double(size.height))
        var spare = photoCloudsShown.count - cloudsWanted, left: [Int] = []
        for i in photoCloudsShown.indices {
            var cloud = photoCloudsShown[i]
            cloud.across += across * dt
            cloud.away += away * dt
            cloud.age += dt
            let tower = cloud.base < 1
            let gone = abs(cloud.across / cloud.away) > viewpoint.tanH * 1.35 || cloud.away < 3 || cloud.away > 42
            if (gone || cloud.age >= cloud.life) && spare > 0 { // one too many since the last report: it isn't replaced
                spare -= 1
                left.append(i)
                cloud.node.removeFromParent()
                continue
            }
            if gone || cloud.age >= cloud.life {
                cloud.away = tower ? Double.random(in: 26...40, using: &rng) : cloudDistance()
                cloud.across = gone && abs(across) > abs(away) * 0.3
                    ? (across > 0 ? -1 : 1) * viewpoint.tanH * 1.3 * cloud.away
                    : Double.random(in: -1.1...1.1, using: &rng) * viewpoint.tanH * cloud.away
                let pick = Self.photoClouds.filter { $0.tower == tower }.randomElement(using: &rng)!
                cloud.node.texture = cloudTexture(pick.name)
                cloud.node.setValue(SKAttributeValue(vectorFloat2: pick.lum), forAttribute: "a_lum")
                cloud.node.xScale = Bool.random(using: &rng) ? 1 : -1
                cloud.km = pick.km * .random(in: 0.85...1.2, using: &rng)
                cloud.life = cloudLifetime(km: pick.km)
                cloud.age = gone ? 0.15 * cloud.life : 0 // drifting in, it's already a cloud; otherwise it forms
            }
            let f = cloud.age / cloud.life
            let living = smoothstep(0, 0.15, f) * (1 - smoothstep(0.8, 1, f))
            let km = cloud.km * (0.85 + 0.2 * smoothstep(0, 0.7, f)) // it swells about its base as it forms
            let x = 0.5 + cloud.across / cloud.away / (2 * viewpoint.tanH)
            let y = viewpoint.horizon + (cloud.base - viewpoint.height) / cloud.away / (2 * viewpoint.tanV)
            let width = w * km / cloud.away / (2 * viewpoint.tanH)
            let texture = cloud.node.texture?.size() ?? CGSize(width: 2, height: 1)
            let aspect = texture.height / max(texture.width, 1)
            cloud.node.size = CGSize(width: width * 1.04, height: width * aspect * 1.04)
            cloud.node.position = CGPoint(x: x * w, y: y * h)
            cloud.node.zPosition = 1 + CGFloat(1 - cloud.away / 45) // nearer in front, all behind the hills
            let frame = cloud.node.frame
            attribute("a_screen", of: cloud.node, to: [Float(frame.minX / w), Float(frame.minY / h), Float(frame.width / w), Float(frame.height / h)])
            attribute("a_far", of: cloud.node, to: Float(1 - exp(-cloud.away / 45 - cloud.away * (haze - 0.05) * 0.3))) // sooner in haze
            let dir = normalize(viewpoint.right * cloud.across + viewpoint.forward * cloud.away + Sky.Vector(0, 0, cloud.base + 0.6 - viewpoint.height))
            attribute("a_back", of: cloud.node, to: Float(smoothstep(0.8, 0.97, dot(dir, sunNow))))
            // A low Sun lights a cloud from one side: where it is on the cloud's own picture (right and up of the line
            // of sight to it, mirrored with a mirrored cloud), how far beyond the cloud it is, and how low. Nothing
            // above 8°, or once it's 8° down and the Moon lights them.
            let side = normalize(cross(dir, Sky.Vector(0, 0, 1))), up = cross(side, dir)
            let onPicture = SIMD2(dot(sunNow, side), dot(sunNow, up)), aim = onPicture / max(length(onPicture), 0.25)
            let low = smoothstep(0.14, 0.02, sunNow.z) * smoothstep(-0.14, -0.04, sunNow.z)
            attribute("a_sun", of: cloud.node, to: [Float(aim.x * Double(cloud.node.xScale)), Float(aim.y),
                                                    Float(low * smoothstep(0, 0.85, dot(dir, sunNow))), Float(low)])
            let seed = cloud.node.userData?["seed"] as? SIMD2<Float> ?? .zero
            attribute("a_cloud", of: cloud.node, to: [seed.x, seed.y, Float(aspect), Float(1.1 * (1 - living))])
            photoCloudsShown[i] = cloud
        }
        for i in left.reversed() { photoCloudsShown.remove(at: i) }
        castShadows(dt, drift: SIMD2(across, away))
    }

    /// Sets a cloud's shader attribute by changing the node's own value in place, and only when it differs: four new
    /// `SKAttributeValue`s for every cloud every frame cost more than the changes they carried (as in Fish Tank).
    private func attribute(_ name: String, of node: SKSpriteNode, to value: SIMD4<Float>) {
        guard let current = node.value(forAttributeNamed: name) else {
            return node.setValue(SKAttributeValue(vectorFloat4: value), forAttribute: name)
        }
        if current.vectorFloat4Value != value { current.vectorFloat4Value = value }
    }

    private func attribute(_ name: String, of node: SKSpriteNode, to value: Float) {
        guard let current = node.value(forAttributeNamed: name) else {
            return node.setValue(SKAttributeValue(float: value), forAttribute: name)
        }
        if current.floatValue != value { current.floatValue = value }
    }

    /// Clouds overhead and behind, out of the frame, which only show as shadows: the ground in view is mostly within
    /// a kilometre or two, so the visible clouds' shadows fall on the far ridges, and in real life the shadows that
    /// sweep over the near hills come from clouds above you. Each is its shadow's centre on the ground (km across the
    /// view and away), its width in km, and its life.
    private var overhead: [(across: Double, away: Double, km: Double, age: Double, life: Double)] = []

    /// A new overhead cloud's shadow, somewhere on the ground in view, or drifting in from the upwind side.
    private func overheadCloud(upwind: SIMD2<Double>?) -> (across: Double, away: Double, km: Double, age: Double, life: Double) {
        let away = 0.05 + 2.4 * pow(.random(in: 0...1, using: &rng), 1.5), km = Double.random(in: 1...2.4, using: &rng)
        let life = cloudLifetime(km: km)
        let edge = viewpoint.tanH * away + km * 0.5
        guard let upwind else { return (.random(in: -edge...edge, using: &rng), away, km, .random(in: 0.15...0.75, using: &rng) * life, life) }
        return (upwind.x > 0 ? -edge : edge, away, km, 0.15 * life, life)
    }

    /// Puts cloud shadows on the ground: the two nearest visible clouds' footprints, moved away from the Sun by their
    /// height over the tangent of its elevation, so they slide and stretch as the Sun moves, and two from overhead.
    /// None on overcast days (the clouds are photos only on fair ones) or once the Sun is low and the light diffuse.
    private func castShadows(_ dt: Double = 0, drift: SIMD2<Double> = .zero) {
        var life = SIMD4<Float>.zero
        let sunUp = smoothstep(0.08, 0.2, sunNow.z)
        guard sunUp > 0, !photoCloudsShown.isEmpty else { shadowLife.vectorFloat4Value = life; return }
        let offset = SIMD2(dot(sunNow, viewpoint.right), dot(sunNow, viewpoint.forward)) / sunNow.z
        func living(_ f: Double) -> Double { smoothstep(0, 0.15, f) * (1 - smoothstep(0.8, 1, f)) }
        let nearest = photoCloudsShown.indices.sorted { photoCloudsShown[$0].away < photoCloudsShown[$1].away }.prefix(2)
        for (slot, i) in nearest.enumerated() {
            let cloud = photoCloudsShown[i], f = cloud.age / cloud.life
            let centre = SIMD2(cloud.across, cloud.away) - offset * (cloud.base + 0.3) // the cloud's middle, above the ground
            let km = cloud.km * (0.85 + 0.2 * smoothstep(0, 0.7, f))
            shadows[slot].vectorFloat4Value = SIMD4<Float>(Float(centre.x), Float(centre.y), Float(km * 0.45), Float(km * 0.35))
            life[slot] = Float(living(f) * sunUp)
        }
        if overhead.isEmpty { overhead = (0..<2).map { _ in overheadCloud(upwind: nil) } }
        for i in overhead.indices {
            overhead[i].across += drift.x * dt
            overhead[i].away += drift.y * dt
            overhead[i].age += dt
            let o = overhead[i], edge = viewpoint.tanH * o.away + o.km * 0.6
            if abs(o.across) > edge || o.away < -0.5 || o.away > 3.5 { overhead[i] = overheadCloud(upwind: drift) }
            else if o.age >= o.life { overhead[i] = overheadCloud(upwind: nil); overhead[i].age = 0 }
            let c = overhead[i]
            shadows[2 + i].vectorFloat4Value = SIMD4<Float>(Float(c.across), Float(c.away), Float(c.km * 0.45), Float(c.km * 0.35))
            life[2 + i] = Float(living(c.age / c.life) * sunUp)
        }
        shadowLife.vectorFloat4Value = life
    }

    /// Relights a photo cloud: its tones mapped from skylight (dark) to sunlight (bright), shadier toward the base.
    /// Near the Sun we see its shaded side, with light through its thin edges. A low Sun lights it from one side
    /// (`a_sun`: where the Sun is on the cloud's picture, how far beyond the cloud it is, and how low), and once the
    /// Sun has left the clouds the sky lights them. Far ones fade into the sky behind.
    private static let photoCloudShaderSource = """
    vec3 decode(vec3 c) { return c * c * 4.0; }
    vec2 nuv(vec2 p) { return (fract(p) * 256.0 + 0.5) / 257.0; }

    void main() {
        // Billowing (after the billowing research): two lookups of the cloud noise scrolling different ways and
        // summed, so the swell churns in place rather than sliding. The base stays flat and the tops move most, by at
        // most 0.85% of the width; much more and the displacement folds into double contours. The node is 4% bigger
        // than the photo so puffs can swell past its tight margin.
        vec2 uv = (v_tex_coord - 0.5) * 1.04 + 0.5;
        vec2 q = vec2(uv.x, uv.y * a_cloud.z) * 1.6 + a_cloud.xy;
        vec4 n1 = texture2D(u_noise, nuv(q + vec2(u_billow, 0.0)));
        vec4 n2 = texture2D(u_noise, nuv(q * 1.37 + vec2(0.5, 0.21 - u_billow)));
        vec2 d = vec2(n1.r + n2.a - 1.0, n1.a + n2.r - 1.0) * 0.010 * smoothstep(0.08, 0.6, uv.y);
        uv -= vec2(d.x, d.y / a_cloud.z);
        vec4 c = texture2D(u_texture, uv) * step(0.0, uv.x) * step(uv.x, 1.0) * step(0.0, uv.y) * step(uv.y, 1.0);
        vec3 packed = c.rgb / max(c.a, 0.001); // red: luminance, green: thickness (see packedCloud)
        // The cut leaves a faint veil of sky that glows at sunset, so the thinnest alpha is clipped. As a cloud forms
        // or dissolves, a clip on its thickness (a_cloud.w) rises: the edges and the base go first and the thick core
        // last, raggedly, as real cumulus evaporate.
        float h = packed.g - 0.25 * (n2.b - 0.5) - 0.15 * (1.0 - smoothstep(0.05, 0.5, uv.y));
        float a = c.a * smoothstep(0.03, 0.2, c.a) * smoothstep(a_cloud.w - 0.1, a_cloud.w + 0.25, h);
        float lum = packed.r;
        float tone = clamp((lum - a_lum.x) / max(a_lum.y - a_lum.x, 0.02), 0.0, 1.0);
        float v = 1.0 - uv.y;
        // A low Sun lights the side of a cloud toward it (a_sun.xy, on its picture), and the faces of its puffs that
        // turn toward it: the slope of the thickness times the alpha (blurred, and sharp at the edge) is a rough
        // outward normal, measured over 2% of the width (the GPU's own slopes came out as orange peel, and 0.8% on the
        // unblurred alpha came out mottled). In the picture's own units, so it mirrors with a mirrored cloud.
        float e = 0.02;
        vec4 cx = texture2D(u_texture, uv + vec2(e, 0.0)), cy = texture2D(u_texture, uv + vec2(0.0, e / a_cloud.z));
        vec2 nrm = -vec2(cx.g / max(cx.a, 0.05) - packed.g, cy.g / max(cy.a, 0.05) - packed.g) / e;
        float lean = length(nrm);
        float face = dot(nrm / max(lean, 0.0001), a_sun.xy / max(length(a_sun.xy), 0.0001)) * smoothstep(0.3, 3.0, lean) * smoothstep(0.1, 0.4, c.a);
        float side = clamp(0.5 + dot(vec2(uv.x - 0.5, (uv.y - 0.5) * a_cloud.z), a_sun.xy) * 1.8 + 0.5 * (1.0 - length(a_sun.xy))
                           + 0.35 * face * length(a_sun.xy), 0.0, 1.0);
        // Lit from above, as in the photo. A high Sun's light fills a cloud's shadows from inside; a low Sun's
        // (a_sun.w) doesn't, and they take the sky's colour; and it lights the side toward it, which at sunset is
        // the base as often as the top.
        float t = (mix(0.3, 0.08, a_sun.w) + mix(0.7, 0.92, a_sun.w) * tone) * mix(1.0 - 0.5 * v * v, 0.25 + 0.75 * side, a_sun.w);
        // Toward the Sun (a_back) we see a cloud's shaded side: its thick core takes the sky's light, and the Sun's
        // comes through where it is thin, a soft lining as wide as the cloud is thin there. It was a line along the
        // alpha's edge, the same width all round and round every hole: a keyline, on a body gone beige.
        float thin = 1.0 - smoothstep(0.2, 0.8, packed.g);
        t = mix(t, t * (0.3 + 0.7 * thin), a_back * 0.8);
        // A low Sun beyond the cloud (a_sun.z) lights the side of it toward the Sun and shines through its thin edges,
        // all round when it's straight behind. The body we see is in shade.
        float back = side * side * (0.12 + 0.88 * thin) * (0.55 + 0.45 * tone);
        vec3 col = mix(u_cloudAmb * (1.0 - 0.2 * a_back), u_cloudSun, t);
        vec3 rim = u_cloudSun * a_back * 0.8 * thin * thin * smoothstep(0.03, 0.3, a) * (1.0 - a_sun.z); // light through the thin edges
        vec2 screen = a_screen.xy + v_tex_coord * a_screen.zw;
        vec2 st = vec2(screen.x, max(screen.y - u_cam.w, 0.0) / (1.0 - u_cam.w));
        vec3 sky = mix(decode(texture2D(u_before, st).rgb), decode(texture2D(u_after, st).rgb), u_blend);
        // In shade, or with the Sun gone from the clouds (its light on them under twice the sky's), the sky lights a
        // cloud instead: the photo's bright parts stay the brighter ones, where mapped to a Sun that had set they
        // came out the darkest, like soot. The glow on the horizon lights it from below, and what sunlight is left
        // adds to that.
        vec2 below = vec2(screen.x, (u_cam.z + 0.03 - u_cam.w) / (1.0 - u_cam.w));
        vec3 glow = min(mix(decode(texture2D(u_before, below).rgb), decode(texture2D(u_after, below).rgb), u_blend), vec3(1.5));
        vec3 shade = u_cloudAmb * (0.45 + 0.47 * tone) * (1.0 - 0.3 * v * v) + glow * a_sun.w * 0.1 * (0.25 + 0.75 * v) * (0.4 + 0.6 * thin);
        vec3 bright = vec3(0.2126, 0.7152, 0.0722);
        float gone = 1.0 - smoothstep(0.5, 2.0, dot(u_cloudSun, bright) / max(dot(u_cloudAmb, bright), 0.000001));
        col = mix(col, shade + u_cloudSun * back, max(gone, a_sun.z)) + rim;
        col = mix(col, sky, a_far);
        col = mix(col, vec3(dot(col, vec3(0.2126, 0.7152, 0.0722))) * vec3(0.62, 0.85, 1.45), u_night);
        col = sqrt(1.0 - exp(-col));
        a *= 1.0 - 0.35 * a_far;
        gl_FragColor = vec4(col * a, a);
    }
    """

    // MARK: - Ground

    /// The ground's photo across the bottom of the screen, its top at `ground.top` of the height, cropped at the
    /// bottom on wide screens rather than squeezing the sky. Relit for the light and weather, and hazed with distance.
    private func addGround() {
        let photo = ground.photo.size(), aspect = photo.width / max(photo.height, 1), top = ground.top
        let width = max(size.width, size.height * top * aspect), height = width / aspect
        let land = SKSpriteNode(texture: ground.photo, size: CGSize(width: width, height: height))
        land.anchorPoint = CGPoint(x: 0.5, y: 1)
        land.position = CGPoint(x: size.width / 2, y: size.height * top)
        land.zPosition = 5
        let frame = SIMD4<Float>(Float((size.width - width) / 2 / size.width), Float((size.height * top - height) / size.height),
                                 Float(width / size.width), Float(height / size.height))
        let source = ground.place.shader(Self.groundShader) // the place's own numbers, then whatever the weather writes in
        land.shader = SKShader(source: fall == nil ? source : WeatherLive.veiled(source), uniforms: [
            SKUniform(name: "u_aux", texture: ground.aux), SKUniform(name: "u_frame", vectorFloat4: frame),
            skyBefore, skyAfter, skyBlend, cameraUniforms.lens, groundLight, groundHaze, groundColour, groundHazeLit, fog, deck, flashAmount, snowCover, backlit, mist, clock, shadowLife, shadowShade, billow, grassSeason, nightUniform,
            SKUniform(name: "u_noise", texture: CloudNoise.texture),
        ] + shadows)
        addChild(land)
        dressInWind(land)
    }

    /// Lights the photo's colours as linear light, fades them toward grey-blue in dim light, then hazes each point
    /// toward the sky just above the horizon over it, more with distance. Premultiplied, like SpriteKit's textures.
    /// Fort Ord's ground is drawn from it as it stands, another place's from a copy with its own numbers written in
    /// over these (`WeatherPlace.changes`): a line named there has to stay as it is here, which a test checks.
    static let groundShader = """
    vec3 decode(vec3 c) { return c * c * 4.0; }
    vec2 nuv(vec2 p) { return (fract(p) * 256.0 + 0.5) / 257.0; }

    // How much of a cloud's shadow falls on ground point g: an ellipse (s.xy centre, s.zw radii, km) with edges made
    // lumpy by n, a lookup of the billow noise.
    float footprint(vec2 g, vec4 s, float n) {
        vec2 d = (g - s.xy) / max(s.zw, vec2(0.01));
        return smoothstep(1.0, 0.55, length(d) + (n - 0.5) * 0.7);
    }

    void main() {
        vec4 photo = texture2D(u_texture, v_tex_coord);
        vec3 aux = texture2D(u_aux, v_tex_coord).rgb;
        vec2 screen = u_frame.xy + v_tex_coord * u_frame.zw;
        vec3 albedo = photo.rgb / max(photo.a, 0.004);
        // Grass out of season: the green of the open ground (not the trees or the soil) is regraded. Its own colour
        // gives way to the grass's average at its own lightness first, as far as the season is from green, so the
        // bluer grass in shade and the grey-green scrub turn to straw with the rest and not lavender.
        if (u_grass.a > 0.0) {
            float green = smoothstep(-0.03, 0.01, albedo.g - albedo.r) * smoothstep(0.04, 0.12, albedo.g - albedo.b)
                * (1.0 - smoothstep(0.3, 0.7, aux.g));
            // In patches, as grass greens up through last year's straw and dries out on the thin soil first.
            float patches = texture2D(u_noise, nuv(screen * vec2(7.0, 18.0))).r;
            vec3 even = dot(albedo, vec3(0.3, 0.59, 0.11)) * vec3(0.953, 1.1, 0.593); // linear R/G 0.75, B/G 0.29
            albedo = mix(albedo, mix(albedo, even, 0.7 * u_grass.a) * u_grass.rgb, clamp(green * (0.45 + 1.1 * patches), 0.0, 1.0));
        }
        // Snow on the ground: the open grass goes white, shaded by the photo's own light and shade so the hills keep
        // their form. Thin snow lies on the brighter grass first: under 5 cm the darkest fifth (tufts, dry stems, the
        // scrub) shows through. The oaks go charcoal-olive, with snow along the tops of their crowns (where the tree
        // mask thins going up) and on their brighter leaves.
        if (u_snow > 0.0) {
            float lum = dot(albedo, vec3(0.3, 0.59, 0.11));
            vec3 snowy = vec3(0.86, 0.89, 0.94) * clamp(pow(lum / 0.42, 0.55), 0.45, 1.08);
            float thr = mix(0.6, 0.385, smoothstep(0.0, 0.6, u_snow)) - smoothstep(0.85, 1.0, u_snow);
            float cover = smoothstep(thr - 0.05, thr + 0.05, lum) * min(u_snow * 3.0, 1.0);
            float above = texture2D(u_aux, v_tex_coord + vec2(0.0, 0.008)).g;
            float cap = max(smoothstep(0.1, 0.45, aux.g - above), smoothstep(0.32, 0.55, lum) * 0.6);
            vec3 trees = mix(mix(vec3(lum) * vec3(1.0, 1.04, 0.86), albedo, 0.25) * 0.68, snowy, cap * 0.8);
            float open = 1.0 - smoothstep(0.3, 0.7, aux.g);
            albedo = mix(mix(albedo, trees, min(u_snow * 1.5, 1.0) * 0.9), mix(albedo, snowy, cover), open);
        }
        vec3 land = albedo * albedo * (u_light + vec3(0.75, 0.8, 1.0) * u_flash * 0.15);
        // The photo's far ridges are pale with its own haze. Against a low Sun or a twilight glow they should be
        // dark layered silhouettes, so darken them with distance.
        land *= 1.0 - u_backlit * 0.5 * smoothstep(0.2, 0.9, aux.r);
        // Shadows of the nearest clouds, cast along the sunlight onto the hills below them: lumpy ellipses about each
        // cloud's size, where this pixel's ground lies (km across the view and away, from the depth map). Their lumps
        // churn on the clouds' billowing clock, so shadows and clouds keep in step.
        if (u_shadowLife.x + u_shadowLife.y + u_shadowLife.z + u_shadowLife.w > 0.0) {
            float away = (pow(32.0, aux.r) - 1.0) / 3.1;
            vec2 g = vec2((screen.x * 2.0 - 1.0) * u_cam.x * away, away);
            float n0 = 0.5 * (texture2D(u_noise, nuv((g - u_shadow0.xy) * 0.9 + vec2(0.13 + u_billow, 0.0))).g
                             + texture2D(u_noise, nuv((g - u_shadow0.xy) * 1.23 + vec2(0.5, 0.13 - u_billow))).g);
            float n1 = 0.5 * (texture2D(u_noise, nuv((g - u_shadow1.xy) * 0.9 + vec2(0.41 + u_billow, 0.0))).g
                             + texture2D(u_noise, nuv((g - u_shadow1.xy) * 1.23 + vec2(0.5, 0.41 - u_billow))).g);
            float n2 = 0.5 * (texture2D(u_noise, nuv((g - u_shadow2.xy) * 0.9 + vec2(0.67 + u_billow, 0.0))).g
                             + texture2D(u_noise, nuv((g - u_shadow2.xy) * 1.23 + vec2(0.5, 0.67 - u_billow))).g);
            float n3 = 0.5 * (texture2D(u_noise, nuv((g - u_shadow3.xy) * 0.9 + vec2(0.89 + u_billow, 0.0))).g
                             + texture2D(u_noise, nuv((g - u_shadow3.xy) * 1.23 + vec2(0.5, 0.89 - u_billow))).g);
            float shade = max(max(footprint(g, u_shadow0, n0) * u_shadowLife.x, footprint(g, u_shadow1, n1) * u_shadowLife.y),
                              max(footprint(g, u_shadow2, n2) * u_shadowLife.z, footprint(g, u_shadow3, n3) * u_shadowLife.w));
            land *= mix(vec3(1.0), u_shade, shade);
        }
        float lum = dot(land, vec3(0.2126, 0.7152, 0.0722));
        land = mix(vec3(lum) * vec3(0.62, 0.85, 1.45), land, u_colour); // the Purkinje shift: moonlit fields look blue-grey
        vec2 above = vec2(screen.x, (u_cam.z + 0.03 - u_cam.w) / (1.0 - u_cam.w));
        vec3 low = mix(decode(texture2D(u_before, above).rgb), decode(texture2D(u_after, above).rgb), u_blend);
        vec3 haze = low * u_hazeLit;
        haze = mix(vec3(dot(haze, vec3(0.2126, 0.7152, 0.0722))) * vec3(0.7, 0.85, 1.25), haze, u_hazeLit); // bluer as the glow leaves the low air
        float under = min(u_deck.a * 2.0, 0.95); // the low air under a storm is dark even where the far sky is clear
        // The deck's grey shifts blue by night as the sky shader shifts it: left warm, the far ridges under a night's
        // cloud were a brown band, lighter than the sky over them.
        vec3 grey = vec3(dot(min(haze, vec3(1.5)), vec3(0.3, 0.5, 0.2))) * 0.08 + u_deck.rgb * 0.9;
        grey = mix(grey, vec3(dot(grey, vec3(0.2126, 0.7152, 0.0722))) * vec3(0.62, 0.85, 1.45), u_night);
        haze = mix(min(haze, vec3(mix(40.0, 1.5, under))), grey, under);
        float far = (pow(32.0, aux.r) - 1.0) / 3.1; // 0 up close to 10 at the far mountains
        float through = exp(-u_haze * far);
        land = land * through + haze * (1.0 - through);
        // Fog swallows the far hills first. Rain's and snow's veil is the dark low air under their cloud. Real fog
        // (thicker than snow's 0.35) is the bank the sky shader draws, worked out as it does: from the low air's
        // light dimmed for the haze, a ridge in fog stood dark against a bright bank at a low Sun, and at night
        // it was lighter than the sky.
        vec3 fogCol = mix(haze, vec3(dot(haze, vec3(0.3, 0.5, 0.2))), 0.7) * 0.95;
        vec3 bank = vec3(dot(min(low, vec3(1.5)), vec3(0.3, 0.5, 0.2))) * 0.08 + u_deck.rgb * 0.9;
        bank = mix(min(low, vec3(mix(40.0, 1.5, u_deck.a))), bank, u_deck.a);
        bank = mix(bank, vec3(dot(bank, vec3(0.3, 0.5, 0.2))), 0.7) * 0.95;
        bank = mix(bank, vec3(dot(bank, vec3(0.2126, 0.7152, 0.0722))) * vec3(0.62, 0.85, 1.45), u_night);
        fogCol = mix(fogCol, bank, smoothstep(0.35, 0.5, u_fog));
        land = mix(land, fogCol, (1.0 - exp(-far * u_fog * 0.45)) * 0.97);
        // Mist lying in the valley floor, in drifting patches, stopping at the near slopes and below the ridges.
        if (u_mist > 0.0) {
            float band = exp(-pow((aux.r - 0.42) / 0.09, 2.0));
            vec2 mp = vec2(screen.x * 1.1 + u_clock * 0.0008, screen.y * 2.2);
            float patches = texture2D(u_noise, nuv(mp)).r * 0.7 + texture2D(u_noise, nuv(mp * 1.9 + 0.37)).a * 0.3;
            float mist = band * smoothstep(0.25, 0.75, patches) * u_mist;
            land = mix(land, mix(fogCol, haze, 0.5) * 1.05, clamp(mist, 0.0, 0.75));
        }
        gl_FragColor = vec4(sqrt(1.0 - exp(-land)), 1.0) * photo.a;
    }
    """

    // MARK: - Places

    /// The place it stands on.
    var place: WeatherPlace { ground.place }

    /// Moves to the place picked in Settings, where the scene stands on the Place menu's pick and not on a ground of
    /// its own: built again there, crossfading from the place it was.
    private func movePlace() {
        let place = WeatherPlace.chosen(among: knobs)
        guard followsPlace, place != ground.place else { return }
        ground = WeatherGround(place)
        viewpoint.horizon = ground.horizon(on: size)
        rebuild(wanted, fade: 4)
    }

    // MARK: - Wind

    /// Wind you can see on the land (WeatherWind.swift, docs/weather/wind.md): gusts crossing the grass, the nearer
    /// trees stirring and the nearest grass trembling, by the wind of the weather shown. Offered as unfinished
    /// (`offers(.wind)`); without it the land wears the ground's own shader and nothing here runs.
    private let landWind = WeatherWind()
    /// Settings' Wind (`WeatherWind.knob`), read only while the wind is offered.
    private let windKnob: Knob

    /// A live report's gusts, which the wind on the land shows and `drawn` leaves out: kept only while the wind is
    /// offered, so that without it a report that differs in its gusts alone is still no change at all.
    private func keepGusts() {
        guard live, Self.offers(.wind), let latest = LiveWeather.shared.latest else { return }
        report.gusts = latest.gusts
    }

    /// The wind of the weather shown, for the land: its mean and gusts (km/h), and the way it blows across the view
    /// and away from it, as the clouds drift and the rain leans.
    private var windOnLand: (mean: Double, gusts: Double, across: Double, away: Double) {
        let toward = conditions.windToward
        return (conditions.wind, conditions.gusts, simd_dot(toward, SIMD2(viewpoint.right.x, viewpoint.right.y)),
                simd_dot(toward, SIMD2(viewpoint.forward.x, viewpoint.forward.y)))
    }

    /// Gives the land the wind's shader, if the wind is offered.
    private func dressInWind(_ land: SKSpriteNode) {
        let wind = windOnLand
        landWind.dress(Self.offers(.wind) ? land : nil, map: ground.wind, mean: wind.mean, gusts: wind.gusts, across: wind.across, away: wind.away)
    }

    /// Moves the wind on the land on by `dt` seconds, and under calm skies sets the battery's rate by it: 15 fps
    /// as before up to a fresh breeze, 20 or 30 where the sprays move faster than that shows.
    private func blow(_ dt: Double) {
        let wind = windOnLand
        landWind.blow(dt, mean: wind.mean, gusts: wind.gusts, across: wind.across, away: wind.away)
        guard mainsRate != nil, let calm = Self.calmRate else { return }
        let rate = max(calm, landWind.batteryRate)
        if batteryRate != rate { batteryRate = rate }
    }

    // MARK: - Rain and snow

    /// Rain or snow in layers of depth, drawn by one shader over everything. Drops and flakes take the colour of the
    /// light around them, so like real rain they show against the hills but hardly against the sky.
    private func addPrecipitation() {
        let amount = conditions.precipitation
        guard amount.rain > 0 || amount.snow > 0 else { return }
        precipitation.vectorFloat4Value = [Float(amount.rain), Float(amount.snow), 0, 0]
        lean()
        let sheet = SKSpriteNode(color: .black, size: size)
        sheet.anchorPoint = .zero
        sheet.zPosition = 8
        // By their rate (`WeatherLive`), rain and snow each have a shader of their own.
        let rated: (source: String, uniforms: [SKUniform])? = !looks.rate ? nil
            : amount.snow > 0 ? (WeatherLive.snowShader, [flakes]) : (WeatherLive.rainShader, [rainStreaks, rainLook, rainSheets])
        sheet.shader = SKShader(source: shaderCommon + (rated?.source ?? Self.precipitationShader), uniforms: [
            SKUniform(name: "u_size", vectorFloat2: [Float(size.width), Float(size.height)]), clock, precipitation, rainColour, snowColour,
            flashAmount,
        ] + (rated?.uniforms ?? []))
        addChild(sheet)
        if let fall {
            falling = fall
            settle(0)
        }
    }

    /// How far rain and snow lean with the wind: rain slants at atan(wind / fall speed), about 7 m/s for raindrops,
    /// 30° in a 15 km/h wind blowing across.
    private func lean() {
        let across = simd_dot(conditions.windToward, SIMD2(viewpoint.right.x, viewpoint.right.y)) // + blowing to the right
        precipitation.vectorFloat4Value.z = Float(across * min(conditions.wind / 3.6 / 7, 1))
        precipitation.vectorFloat4Value.w = Float(across * conditions.wind / 10)
    }

    private static let precipitationShader = """
    void main() {
        vec2 pts = v_tex_coord * u_size;
        float t = u_clock;
        // Rain: four depths of streaks, sheared by the wind; far layers fine and dense, near ones long, soft and sparse.
        float rain = 0.0;
        if (u_precip.x > 0.0) {
            for (int i = 0; i < 4; i++) {
                float fi = float(i);
                float cell = 7.0 + fi * 9.0;
                vec2 p = pts + vec2(pts.y * u_precip.z, 0.0);
                p.y += t * (700.0 + fi * 350.0);
                vec2 g = vec2(cell, cell * (5.0 + fi * 2.0));
                vec2 id = floor(p / g);
                vec4 h = hash42(id + fi * 17.0);
                vec2 f = p / g - id;
                float w = (0.6 + fi * 0.5) / cell;
                float x = abs(f.x - 0.15 - 0.7 * h.x) / w;
                float y = f.y - h.y * 0.5;
                rain += step(h.z, u_precip.x * (0.55 - fi * 0.1)) * exp(-x * x) * smoothstep(0.0, 0.15, y) * smoothstep(0.5, 0.2, y) * (0.1 + 0.03 * fi);
            }
        }
        // Snow: five depths of flakes swaying down, the near ones big, soft and out of focus. Each stays inside its
        // cell, or it's clipped into a square.
        float snow = 0.0;
        if (u_precip.y > 0.0) {
            for (int i = 0; i < 5; i++) {
                float fi = float(i);
                float cell = 14.0 + fi * 16.0;
                vec2 p = pts + vec2(-t * u_precip.w * (2.0 + fi), t * (18.0 + fi * 14.0));
                vec2 id = floor(p / cell);
                vec4 h = hash42(id + fi * 31.0);
                float r = 0.8 + fi * fi * 0.35;
                float blur = 0.3 + fi * 0.12;
                float room = max(0.5 - r * (1.0 + blur) / cell - 0.08, 0.0);
                vec2 f = (fract(p / cell) - 0.5 - (h.xy - 0.5) * 2.0 * room * vec2(0.6, 1.0)) * cell;
                f.x += sin(t * (0.6 + h.z) + h.w * 6.28) * cell * room * 0.4;
                float d = length(f) / r;
                snow += step(h.w, u_precip.y * (0.7 - fi * 0.1)) * smoothstep(1.0 + blur, 1.0 - blur, d) * (0.8 - fi * 0.12);
            }
        }
        float a = clamp(rain, 0.0, 1.0);
        float b = clamp(snow, 0.0, 1.0);
        // A stroke of lightning lights the rain in the air as it lights the cloud.
        a = clamp(a * (1.0 + 1.5 * u_flash), 0.0, 1.0);
        vec3 col = (u_rainCol + vec3(0.85, 0.76, 0.86) * u_flash * 0.35) * a * (1.0 - b) + u_snowCol * b;
        gl_FragColor = vec4(col, a * (1.0 - b) + b);
    }
    """

    // MARK: - Lightning

    /// Now and then a flash inside the storm: one to four return strokes 40–80 ms apart that light the cloud from
    /// within around where it strikes (NOAA JetStream). Three in ten also show a branching bolt below the cloud; some
    /// are far off, lighting the horizon. Every 15–45 s, or 8–25 s in a heavy storm.
    private func addLightning() {
        let (least, most) = conditions.code == 95 ? (15.0, 45.0) : (8.0, 25.0)
        let strike = SKAction.run { [weak self] in self?.strike() }
        let pause = SKAction.wait(forDuration: (least + most) / 2, withRange: most - least)
        run(.sequence([.wait(forDuration: 3), .repeatForever(.sequence([strike, pause]))]), withKey: "lightning")
    }

    private var flash: (start: TimeInterval, strokes: [(at: Double, peak: Double)], bolt: SKSpriteNode?)?

    private func strike() {
        guard let start = lastUpdate else { return }
        let strokes = [(0.0, 1.0), (0.06, 0.7), (0.13, 0.9), (0.22, 0.5)].prefix(.random(in: 1...4))
            .map { (at: $0.0 + .random(in: -0.01...0.01), peak: $0.1) }
        let far = Double.random(in: 0...1) < 0.25
        let x = CGFloat.random(in: 0.1...0.9)
        flashPlace.vectorFloat3Value = [Float(x), Float(viewpoint.horizon + (far ? 0.02 : .random(in: 0.12...0.3))), far ? 0.08 : 0.02]
        var bolt: SKSpriteNode?
        if !far && Double.random(in: 0...1) < 0.3 {
            let height = size.height * CGFloat.random(in: 0.14...0.3)
            let node = SKSpriteNode(texture: Self.boltTexture(height: height), size: CGSize(width: height * 0.6, height: height))
            node.anchorPoint = CGPoint(x: 0.5, y: 0)
            node.position = CGPoint(x: x * size.width, y: size.height * (viewpoint.horizon - 0.03))
            node.zPosition = 4 // between the sky and the hills, which hide its foot
            node.blendMode = .add
            node.alpha = 0
            addChild(node)
            bolt = node
        }
        flash?.bolt?.removeFromParent()
        flash = (start, strokes, bolt)
    }

    /// Brightness of the flash `s` seconds in: each stroke decays in about 30 ms, with a glow of continuing current.
    private func flashBrightness(_ s: Double, _ strokes: [(at: Double, peak: Double)]) -> Double {
        strokes.reduce(s < 0.35 ? 0.08 : 0) { sum, stroke in s >= stroke.at ? sum + stroke.peak * exp(-(s - stroke.at) / 0.03) : sum }
    }

    /// A bolt by midpoint displacement with branches (after Reed & Wyvill 1994): a violet glow, a paler halo and a
    /// white core, fading out at the top where it leaves the cloud.
    private static func boltTexture(height: CGFloat) -> SKTexture {
        let size = CGSize(width: height * 0.6, height: height)
        var segments: [(CGPoint, CGPoint, CGFloat)] = [] // from, to, brightness
        func split(_ a: CGPoint, _ b: CGPoint, _ level: Int, _ brightness: CGFloat) {
            guard level > 0 else { segments.append((a, b, brightness)); return }
            let length = hypot(b.x - a.x, b.y - a.y)
            let mid = CGPoint(x: (a.x + b.x) / 2 + .random(in: -0.3...0.3) * length, y: (a.y + b.y) / 2 + .random(in: -0.1...0.1) * length)
            split(a, mid, level - 1, brightness)
            split(mid, b, level - 1, brightness)
            if Double.random(in: 0...1) < 0.35 * pow(0.6, Double(7 - level)) && brightness > 0.3 { // a fork, dimmer and shorter
                let angle = atan2(b.y - a.y, b.x - a.x) + (Bool.random() ? 1 : -1) * .random(in: 0.35...0.7)
                let reach = length * .random(in: 0.5...1.2)
                split(mid, CGPoint(x: mid.x + cos(angle) * reach, y: mid.y + sin(angle) * reach), max(level - 2, 1), brightness * 0.4)
            }
        }
        split(CGPoint(x: size.width * .random(in: 0.35...0.65), y: size.height), CGPoint(x: size.width * .random(in: 0.3...0.7), y: 0), 7, 1)
        return paint(size) { ctx in
            ctx.setLineCap(.round)
            for (width, alpha, colour) in [(14.0, 0.06, (0.6, 0.65, 1.0)), (5.0, 0.22, (0.75, 0.78, 1.0)), (1.4, 1.0, (0.97, 0.96, 1.0))] {
                for (a, b, brightness) in segments {
                    ctx.setStrokeColor(red: colour.0, green: colour.1, blue: colour.2, alpha: alpha * brightness)
                    ctx.setLineWidth(width * (0.5 + 0.5 * brightness))
                    ctx.move(to: a)
                    ctx.addLine(to: b)
                    ctx.strokePath()
                }
            }
            // fade the top into the cloud it comes from
            ctx.setBlendMode(.destinationOut)
            let fade = CGGradient(colorsSpace: nil, colors: [CGColor(gray: 0, alpha: 1), CGColor(gray: 0, alpha: 0)] as CFArray, locations: nil)!
            ctx.drawLinearGradient(fade, start: CGPoint(x: 0, y: size.height), end: CGPoint(x: 0, y: size.height * 0.75), options: [])
        }
    }

    // MARK: - Motion

    override func update(_ currentTime: TimeInterval) {
        let dt = CGFloat(min(max(currentTime - (lastUpdate ?? currentTime), 0), 0.1))
        lastUpdate = currentTime
        skyBlend.floatValue = min(skyBlend.floatValue + Float(dt) / 60, 1) // into the latest sky over a minute
        sinceTrack += dt
        if sinceTrack >= 1 {
            sinceTrack = 0
            track()
            // A bake a minute by the wall clock, not scene time, which stops while the view is covered or frozen: the
            // sky came back from that hours stale, and night lasted a minute or two under the morning Sun. One that
            // far behind is shown straight; a minute's change crossfades.
            let behind = abs(now.timeIntervalSince(skyDate))
            if dawn != east { // the view turns to the sunrise, or back to face the sunset
                east = dawn
                rebuild(wanted, fade: 8)
            } else if behind >= 60 && !baking { bakeSky(fade: behind < 120) }
        } else if starsUniform.floatValue > 0 { turnStars() }
        // A report's numbers ease in over a minute or so: fog by the visibility, cirrus, the snow lying.
        let ease = Float(1 - exp(-Double(dt) / 20))
        for (uniform, target) in [(fog, veil), (cirrus, conditions.clouds.cirrus), (snowCover, Float(conditions.snowCover))]
        where abs(target - uniform.floatValue) > 1e-4 {
            uniform.floatValue += (target - uniform.floatValue) * ease
        }
        clock.floatValue = (clock.floatValue + Float(dt)).truncatingRemainder(dividingBy: 3600)
        settle(Double(dt))
        // The deck drifts with the wind; its noise repeats every 200 km. Cirrus, higher up, drifts twice as fast.
        // Each drift is added to the point the shader samples, so it runs against the wind for the cloud to travel
        // with it: added along the wind, a grey sky crossed the screen against its own rain and the cumulus.
        let wind = conditions.windToward * (conditions.wind / 3600 * 0.6 * cloudSpeed * Double(dt))
        deckDrift -= wind
        deckDrift -= 200 * (deckDrift / 200).rounded(.down)
        let high = SIMD2(wind.x * 0.8 + wind.y * 0.6, wind.y * 0.8 - wind.x * 0.6) * SIMD2(0.012, 0.09) * 2
        cirrusDrift -= high
        cirrusDrift -= cirrusDrift.rounded(.down)
        cloudDrift.vectorFloat2Value = SIMD2<Float>(deckDrift)
        cirrusShift.vectorFloat2Value = SIMD2<Float>(cirrusDrift)
        billow.floatValue = (billow.floatValue + Float(Double(dt) * cloudSpeed / 200)).truncatingRemainder(dividingBy: 1)
        driftClouds(Double(dt))
        if landWind.dressed { blow(Double(dt)) }
        driftSky(Double(dt))
        if let (start, strokes, bolt) = flash {
            let brightness = flashBrightness(currentTime - start, strokes)
            flashAmount.floatValue = Float(brightness)
            bolt?.alpha = CGFloat(min(brightness * 1.5, 1))
            if currentTime - start > 0.8 { bolt?.removeFromParent(); flash = nil; flashAmount.floatValue = 0 }
        }
    }

    // MARK: - Live: rain and snow by their rate, haze by the visibility (WeatherLive.swift, docs/weather/live.md)

    /// Which of the looks drawn from the live report's numbers this scene was built with (`Unfinished.rate` and
    /// `.haze`), read as it's built so that no frame reads a default; `redraw` builds it again when one is switched.
    private var looks = (rate: false, haze: false)
    /// What is falling as it's drawn just now: mm of rain or cm of snow an hour, the air's °C, and the wind and its
    /// gusts across the view in km/h (+ to the right). Each eases toward the report's over about a minute, so a new
    /// report changes the rain without a jump and without building the scene again.
    private var falling = SIMD4<Double>.zero
    /// How far the snow has fallen and drifted and the rain's sheets have crossed, added up frame by frame so that a
    /// change of speed or of wind moves nothing at once.
    private var fallen = SIMD3<Double>.zero
    /// The ground's haze per km as it's drawn just now, easing toward the report's; 0.05 is clear air.
    private var haze = 0.05
    /// How much of a broken layer stands behind the cumulus as it's drawn just now, 0…1 (`Conditions.brokenSky`),
    /// easing toward the report's as the photographed sky does (`PhotoSky.drift`), so the light changes with it.
    private var layer = 0.0
    /// Whether the sky wears a broken layer just now: from the report that first has one until the last of it has
    /// opened to nothing (`relayer`, `settle`).
    private var layered: Bool { photoSky?.broken == true }
    /// The cloud layer as it's drawn just now: the weather's, with a broken layer as far in as it has eased.
    private var clouded: (cover: Float, base: Float, thickness: Float, deck: Float, cirrus: Float) {
        var clouds = conditions.clouds
        if layered { (clouds.cover, clouds.thickness, clouds.deck) = WeatherLive.layerClouds(layer, wet: conditions.showery) }
        return clouds
    }
    /// How much more even the light is under that layer than the cumulus alone make it (`Conditions.cloudiness`),
    /// and in a shower's burst, when the cloud that rains is over the Sun.
    private var shade: Double { layered ? 0.55 * layer + (conditions.showery ? 0.3 * showerLit : 0) : 0 }
    /// Seconds into the hour for a shower's bursts: the scene's clock, or `weather.shower` (0…1 of the five minutes
    /// from one lull to the next; 0.46 is the burst at its hardest, 0.75 the rainbow at its brightest) pinned for a
    /// picture or to see one without waiting.
    private var showerClock: Double { showerPin.map { $0 * 300 } ?? Double(clock.floatValue) }
    /// The cirrus the high cloud's light was last set for.
    private var veilLit: Float = 0
    /// How brightly the cirrus is lit just now, of what it always was (`WeatherLive.veilLight`): all of it, unless a
    /// mostly cloudy sky has a veil of high cloud, which is dimmer, and dimmer again while the Sun is in the view
    /// or just out of it (within about 55° of the way the view faces, and up).
    private func veilLight(under sun: Sky.Vector) -> Double {
        guard conditions.brokenSky != nil else { return 1 }
        veilLit = cirrus.floatValue
        let ahead = dot(Sky.Vector(sun.x, sun.y, 0), viewpoint.forward)
        return WeatherLive.veilLight(veilLit, glare: smoothstep(0.5, 0.8, ahead) * smoothstep(-0.05, 0.02, sun.z))
    }
    private var showerPin: Double?
    /// The burst the light is set for (`WeatherLive.gush`), in fiftieths, so that the light is the clock's alone
    /// and the same at any frame rate.
    private var showerLit = 0.0
    private var showerNow: Double { (WeatherLive.gush(showerClock) * 50).rounded() / 50 }
    private let bowLight = SKUniform(name: "u_bow", vectorFloat4: .zero)
    private var bow: SKSpriteNode?

    /// The rainbow's sprite over the picture, under the rain (`WeatherLive.bowShader`), hidden until there is a bow
    /// to see (`showBow`).
    private func addBow() {
        guard let land = children.first(where: { ($0 as? SKSpriteNode)?.texture === ground.photo }) else { return }
        let sprite = SKSpriteNode(color: .black, size: size), on = land.frame
        sprite.anchorPoint = .zero
        sprite.zPosition = 6
        sprite.shader = SKShader(source: WeatherLive.bowShader, uniforms: [
            cameraUniforms.lens, cameraUniforms.forward, cameraUniforms.right, sunDirection, bowLight, billow,
            SKUniform(name: "u_noise", texture: CloudNoise.texture), SKUniform(name: "u_aux", texture: ground.aux),
            SKUniform(name: "u_frame", vectorFloat4: [Float(on.minX / size.width), Float(on.minY / size.height),
                                                       Float(on.width / size.width), Float(on.height / size.height)]),
        ])
        addChild(sprite)
        bow = sprite
        showBow()
    }

    /// How bright the rainbow is just now. There is one only while the Sun is up and under 42° (higher, the whole
    /// bow is below the horizon), the point opposite it is ahead of the view (so in the morning, once the view has
    /// turned from the sunrise; in the evening the bow is behind us) and rain is falling in the Sun: brightest as a
    /// burst eases off. All of it changes over a minute or more, so the bow only ever comes and goes slowly, and
    /// its sprite is hidden while there is none.
    private func showBow() {
        guard let bow, let lit, let rate = conditions.rate else { return }
        let sun = lit.sun, peak = max(lit.sunColour.x, lit.sunColour.y, lit.sunColour.z, 1e-9)
        let up = smoothstep(0, 0.06, sun.z) * smoothstep(0.669, 0.6, sun.z) // sin 42° is 0.669
        let ahead = smoothstep(-0.05, 0.15, -simd_dot(sun, viewpoint.forward))
        let strength = up * ahead * WeatherLive.bowShows(showerClock) * smoothstep(0, 1.5, rate.falling) * 0.085
        bowLight.vectorFloat4Value = SIMD4<Float>(SIMD3<Float>(lit.sunColour / peak * strength), Float(smoothstep(4, 15, rate.falling * 2.5)))
        bow.isHidden = strength < 1e-4
    }
    /// The sky's sprite, the shader it has with the layer of noise, and where the sprite starts, kept so that a
    /// broken layer can come and go in it with nothing built again.
    private var skySprite: SKSpriteNode?, plainSky: SKShader?, skyBottom = 0.0

    /// Gives the sky's sprite the shader its weather wears: the photographed sky's in place of the layer of noise's
    /// (`PhotoSky.shader`); then, for rain and snow by their rate, with a thick veil that is the deck's grey
    /// (`WeatherLive.veiled`), and a broken layer with a soft edge (`WeatherLive.softEdged`).
    private func dressSky() {
        guard let sky = skySprite, let plain = plainSky else { return }
        sky.shader = photoSky?.shader(bottom: skyBottom, uniforms: plain.uniforms) ?? plain
        if fall != nil || layered, let worn = sky.shader, let source = worn.source {
            sky.shader = SKShader(source: WeatherLive.softEdged(fall == nil ? source : WeatherLive.veiled(source)), uniforms: worn.uniforms)
        }
    }

    /// The photographed sky's cover for the weather just taken. A broken layer the sky had none of comes in from
    /// nothing in the sky's own sprite, and one the weather has no more of opens to nothing before the sprite gets
    /// back the shader it had (`settle`): either way nothing is built again, and the cumulus stay where they are.
    private func relayer() {
        if let look = skyLook, look.cover < 1, photoSky == nil {
            photoSky = PhotoSky(.init(photo: look.photo, strength: look.strength, cover: WeatherLive.layerCover(0)), toward: conditions.windToward)
            dressSky()
        }
        photoSky?.cover = skyLook?.cover ?? (layered ? WeatherLive.layerCover(0) : 1)
    }
    private let rainStreaks = SKUniform(name: "u_rate", vectorFloat4: .zero), rainLook = SKUniform(name: "u_fall", vectorFloat4: .zero)
    private let rainSheets = SKUniform(name: "u_sheet", vectorFloat4: .zero), flakes = SKUniform(name: "u_flake", vectorFloat4: .zero)

    /// `c` with any numbers pinned for a picture, or to show a look without waiting for the weather, in place of its
    /// own: `weather.rate` (mm of rain an hour, or cm of snow), `weather.temperature` (°C), `weather.visibility`
    /// (km), `weather.cover` (% of the sky under cloud, as low cloud) and `weather.high` (% under high cloud). Only
    /// tests, snapshots and `defaults write` set them, and they count only while a live look is offered.
    private static func pinned(_ c: Conditions) -> Conditions {
        guard offers(.rate) || offers(.haze) || offers(.cover) else { return c }
        func pin(_ name: String) -> Double? { UserDefaults.standard.object(forKey: "weather." + name) as? Double }
        var c = c
        if let rate = pin("rate") { (c.rain, c.showers, c.snowfall, c.precipitationTotal) = (rate / 4, 0, rate / 4, rate / 4) }
        if let air = pin("temperature") { c.temperature = air }
        if let km = pin("visibility") { c.visibility = km * 1000 }
        if let cover = pin("cover") { (c.cloudCover, c.lowCloud, c.midCloud) = (cover, nil, nil) }
        if let high = pin("high") { c.highCloud = high }
        return c
    }

    /// How thick the fog is drawn (`u_fog`): the weather's own, or with the live looks rain's veil by its rate, and
    /// under a sky that is neither raining nor fogged, mist by the visibility.
    private var veil: Float {
        if looks.rate, let rate = conditions.rate {
            if conditions.kind == .snow { return Float(WeatherLive.snowVeil(rate.falling)) }
            // A storm keeps the thin veil it had, whatever its rate: a thick one covers the bright band under its base.
            // A shower's is thin: it falls from one cloud, with the hills in the Sun beyond it.
            return conditions.kind == .storm ? conditions.fog
                : Float(conditions.showery ? WeatherLive.rainVeil(rate.falling * WeatherLive.burst(showerClock)) * 0.3 : WeatherLive.rainVeil(rate.falling))
        }
        if looks.haze, conditions.dry { return Float(WeatherLive.air(visibility: conditions.visibility).mist) }
        return conditions.fog
    }

    /// The haze to draw: the ground's per km, and how much more than clear air's the sky pales by. Clear air unless
    /// haze goes by the visibility and nothing is falling or fogged: in rain, snow and fog the reported visibility
    /// is their own doing, and they draw it themselves.
    private var air: (haze: Double, sky: Double) {
        guard looks.haze, conditions.dry else { return (0.05, 0) }
        let air = WeatherLive.air(visibility: conditions.visibility)
        return (air.haze, air.sky)
    }

    /// What `falling` eases toward, or nil where nothing falls or rain and snow aren't drawn by their rate.
    private var fall: SIMD4<Double>? {
        guard looks.rate, let rate = conditions.rate else { return nil }
        let across = simd_dot(conditions.windToward, SIMD2(viewpoint.right.x, viewpoint.right.y))
        // Showers come in bursts and lulls (`WeatherLive.burst`).
        return [rate.falling * (conditions.showery ? WeatherLive.burst(showerClock) : 1), rate.air, across * conditions.wind,
                across * max(conditions.gusts, conditions.wind)]
    }

    /// Steps what the live looks draw by `dt` seconds: the haze, the rate of the rain or snow and the wind in it
    /// ease toward the report's, the wind swings up to its gusts and back, and the rain's or snow's shader is told.
    private func settle(_ dt: Double) {
        let ease = 1 - exp(-dt / 20)
        let broken = conditions.brokenSky, wanted = broken?.layer ?? 0, moving = abs(wanted - layer) > 1e-4
        if layered, moving || skyLook == nil {
            layer = moving ? layer + (wanted - layer) * ease : 0
            if !moving { photoSky = nil; dressSky() } // the last of a layer has gone: the sky it was
            let clouds = clouded
            cloudLayer.vectorFloat4Value = SIMD4<Float>(clouds.cover, clouds.base, clouds.thickness, clouds.deck)
            if let lit { light(by: lit) }
        }
        // A veil of high cloud is lit by how much of it is drawn, which eases: the light follows it in steps.
        if broken != nil, abs(cirrus.floatValue - veilLit) > 0.001, let lit { light(by: lit) }
        if looks.haze, abs(air.haze - haze) > 1e-6 {
            haze += (air.haze - haze) * ease
            groundHaze.floatValue = Float(haze)
        }
        if conditions.showery {
            // The light follows a shower's bursts, set again for each fiftieth of the way, and the rainbow with it.
            if showerNow != showerLit, let lit { showerLit = showerNow; light(by: lit) }
            showBow()
        }
        guard let fall else { return }
        falling += (fall - falling) * ease
        // ponytail: one swing of the wind for the whole sheet, by the clock. Good until the wind on the land is shown
        // with it (`Unfinished.wind`): then the rain should lean as that wind's gusts reach the viewer, from its field.
        let blowing = (falling[2] + (falling[3] - falling[2]) * WeatherLive.gust(Double(clock.floatValue))) / 3.6 // m/s across
        if conditions.kind == .snow {
            let look = WeatherLive.snow(falling[0], air: falling[1])
            fallen.x = (fallen.x + dt * look.speed).truncatingRemainder(dividingBy: 3600)
            fallen.y = (fallen.y + dt * blowing * 0.36).truncatingRemainder(dividingBy: 3600)
            flakes.vectorFloat4Value = [Float(look.size), Float(fallen.x), Float(fallen.y), Float(look.amount)]
        } else {
            // Rain leans by the wind over its fall speed, about 8.5 m/s for the big drops of the nearest layer.
            let look = WeatherLive.rain(falling[0]), lean = min(max(blowing / 8.5, -1.2), 1.2)
            fallen.z += dt * lean * 0.45
            fallen.z -= 50 * (fallen.z / 50).rounded(.down) // where the sheets' noise repeats
            rainStreaks.vectorFloat4Value = SIMD4<Float>(look.lowHalf.lowHalf)
            rainLook.vectorFloat4Value = SIMD4<Float>(look.lowHalf.highHalf)
            rainSheets.vectorFloat4Value = [Float(look[8]), Float(min(WeatherLive.rainExtinction(falling[0]) * 0.05, 0.1)), Float(fallen.z), Float(lean)]
        }
    }
}

private extension WeatherScene.Conditions {
    /// A sky of broken cloud, where this weather has one and it is offered (`Unfinished.cover`, on the photographed
    /// skies): codes 2 and 3, partly cloudy and overcast, which are only a threshold on the cloud cover at 50 and 80%.
    /// `lower` is the cloud below the cirrus as a share of the sky, the report's low and middle cloud together where
    /// it has them and all its cloud where it hasn't; `layer` how much of a broken layer stands behind the cumulus,
    /// nothing up to half the sky and all of it at 95%. From 95% it is the solid deck it always was, and a code 3
    /// that is high cloud alone (8% of overcast hours over 92 days, docs/weather/live.md) is cirrus over a few cumulus.
    var brokenSky: (lower: Double, layer: Double)? {
        guard showery || (WeatherScene.offers(.cover) && (code == 2 || code == 3)) else { return nil }
        var lower = cloudCover / 100
        if let low = lowCloud, let mid = midCloud { lower = min(1 - (1 - low / 100) * (1 - mid / 100), lower) }
        // Showers fall from broken cloud with the Sun between, whatever cover the hour's report gives.
        if showery { lower = min(max(lower, 0.6), 0.8) }
        return lower < 0.95 ? (lower, min(max((lower - 0.5) / 0.45, 0), 1)) : nil
    }

    /// Sunshine and showers: rain by a showers code (80 to 82), while that sky is offered (`Unfinished.showers`, on
    /// rain by its rate and the photographed skies). Drawn as rain is, under the broken sky of `brokenSky` with the
    /// cumulus and their towers, in bursts and lulls, with a rainbow where the Sun puts one.
    var showery: Bool {
        (80...82).contains(code) && WeatherScene.offers(.showers) && WeatherScene.offers(.rate)
    }

    /// The photographed sky a broken layer is drawn from, or nil where there is none of it.
    var brokenLook: PhotoSky.Look? {
        brokenSky.flatMap { $0.layer > 0 ? .init(photo: .stratocumulus, strength: 1.2, cover: WeatherLive.layerCover($0.layer)) : nil }
    }

    /// Whether nothing is falling and there's no fog: the weather whose haze goes by the reported visibility.
    var dry: Bool { [.clear, .partlyCloudy, .overcast].contains(kind) }

    /// What is falling, for rain and snow drawn by their rate: mm of rain or cm of snow an hour, and the air's °C;
    /// nil in dry weather. The rate is the report's for its last 15 minutes, or where it has none (a kind picked in
    /// Settings, or a code that speaks for the hour before) a standard for the code's light, moderate or heavy. Snow
    /// doesn't fall in air warmer than 3 °C, so a report that says so has no temperature (Settings' Snow) and gets −2.
    var rate: (falling: Double, air: Double)? {
        let step = intensity < 0.5 ? 0 : intensity < 0.8 ? 1 : 2, wet = max(rain + showers, precipitationTotal) * 4
        switch kind {
        case .drizzle: return (wet > 0 ? wet : [0.15, 0.3, 0.6][step], temperature)
        case .rain: return (wet > 0 ? wet : [1.2, 4, 12][step], temperature)
        case .storm: return (wet > 0 ? wet : code == 95 ? 6 : 15, temperature)
        case .snow: return (snowfall > 0 ? snowfall * 4 : [0.3, 1.2, 3][step], temperature > 3 ? -2 : temperature)
        default: return nil
        }
    }

    /// This report with the numbers of `c` that rain and snow drawn by their rate need besides: what is falling, and
    /// the gusts in it. Nothing where they aren't, or in dry weather, so a report that differs only in those is
    /// still no change at all.
    func keeping(_ c: Self) -> Self {
        guard WeatherScene.offers(.rate), rate != nil else { return self }
        var kept = self
        (kept.rain, kept.showers, kept.snowfall, kept.precipitationTotal, kept.gusts) = (c.rain, c.showers, c.snowfall, c.precipitationTotal, c.gusts)
        if kind == .snow { kept.temperature = c.temperature }
        return kept
    }
}

// MARK: - Weather kinds


private enum Kind {
    case clear, partlyCloudy, overcast, fog, drizzle, rain, snow, storm

    var name: String {
        switch self {
        case .clear: "Clear"
        case .partlyCloudy: "Partly cloudy"
        case .overcast: "Overcast"
        case .fog: "Fog"
        case .drizzle: "Drizzle"
        case .rain: "Rain"
        case .snow: "Snow"
        case .storm: "Thunderstorm"
        }
    }
}

extension WeatherScene.Conditions {
    /// The report in a line, for Settings: "Partly cloudy (WMO 2) · 18°C · 49% cloud · wind 12 km/h from ENE", in
    /// miles where `locale` measures in them and Fahrenheit and inches where it does.
    func summary(_ locale: Locale = .current) -> String {
        let miles = locale.measurementSystem != .metric, us = locale.measurementSystem == .us
        let points = ["N", "NNE", "NE", "ENE", "E", "ESE", "SE", "SSE", "S", "SSW", "SW", "WSW", "W", "WNW", "NW", "NNW"]
        var parts = ["\(kind.name) (WMO \(code))", us ? "\(Int((temperature * 1.8 + 32).rounded()))°F" : "\(Int(temperature.rounded()))°C",
                     "\(Int(cloudCover.rounded()))% cloud",
                     "wind \(miles ? "\(Int((wind / 1.609).rounded())) mph" : "\(Int(wind.rounded())) km/h") from \(points[Int((windFrom / 22.5).rounded()) % 16])"]
        if snowDepth > 0.005 { parts.append(us ? "\(Int((snowDepth / 0.0254).rounded())) in of snow" : "\(Int((snowDepth * 100).rounded())) cm of snow") }
        if visibility < 10000 { parts.append(miles ? String(format: "%.1f mi visibility", visibility / 1609) : String(format: "%.1f km visibility", visibility / 1000)) }
        return parts.joined(separator: " · ")
    }
}

private extension WeatherScene.Conditions {
    var kind: Kind {
        switch code {
        case 0, 1: .clear
        case 3: brokenSky == nil ? .overcast : .partlyCloudy // mostly cloudy, while that sky is offered
        case 45, 48: .fog
        case 51...57: .drizzle
        case 61...67, 80...82: .rain
        case 71...77, 85, 86: .snow
        case 95...99: .storm
        default: .partlyCloudy
        }
    }

    /// The cloud layer: how much of the sky it covers, its base and thickness in km, how flat a sheet it is (0 heaped
    /// cumulus, 1 a featureless deck), and high cirrus. After the cloud each kind of weather comes from: fair-weather
    /// cumulus, stratocumulus when overcast, stratus for drizzle, nimbostratus for rain and snow, cumulonimbus in storms.
    var clouds: (cover: Float, base: Float, thickness: Float, deck: Float, cirrus: Float) {
        let cirrus = Float(min(highCloud / 100, 1) * 0.7)
        switch kind {
        case .clear, .partlyCloudy: // the cumulus are photos; see addPhotoClouds
            guard let sky = brokenSky else { return (0, 1.4, 1, 0, cirrus) }
            // A mostly cloudy sky: a broken layer behind them, and high cloud that closes into a veil.
            let veil = WeatherLive.veil(highCloud), behind = WeatherLive.layerClouds(sky.layer)
            return sky.layer > 0 ? (behind.cover, 1.4, behind.thickness, behind.deck, veil) : (0, 1.4, 1, 0, veil)
        case .overcast: return (0.97, 1.0, 1.3, 0.75, 0)
        case .fog: return (1, 0.3, 0.6, 1, 0)
        case .drizzle: return (1, 0.5, 1.25, 0.95, 0)
        case .rain:
            guard showery, let layer = brokenSky?.layer else { return (1, 0.8, 2.2, 0.9, 0) }
            let behind = WeatherLive.layerClouds(layer, wet: true) // showers: broken cloud, as a mostly cloudy sky's
            return (behind.cover, 1.2, behind.thickness, behind.deck, 0)
        case .snow: return (1, 0.9, 1.3, 0.95, 0)
        case .storm: return (1, 1.0, 3.2, 0.6, 0)
        }
    }


    /// The way the wind blows, as a unit vector (east, north).
    var windToward: SIMD2<Double> {
        let toward = (windFrom + 180) * .pi / 180
        return [sin(toward), cos(toward)]
    }

    /// Snow lying on the ground, 0…1: a dusting at 1 cm, fully white by 5 cm.
    var snowCover: Double { min(max(snowDepth / 0.05, 0), 1) }

    /// How hard it's raining and snowing, 0…1 each.
    var precipitation: (rain: Double, snow: Double) {
        switch kind {
        case .drizzle: (0.3 * intensity + 0.1, 0)
        case .rain: (0.35 + 0.6 * intensity, 0)
        case .storm: (1, 0)
        case .snow: (0, 0.3 + 0.7 * intensity)
        default: (0, 0)
        }
    }

    /// How thick the fog or mist is, 0…1.
    var fog: Float {
        switch kind {
        case .fog: Float(min(max(1.6 - 0.4 * log10(max(visibility, 50)), 0.35), 0.9)) // 0.9 at 100 m, 0.4 at 1 km
        case .drizzle: 0.25
        case .rain, .storm: Float(0.1 + 0.15 * intensity)
        case .snow: Float(0.15 + 0.2 * intensity)
        default: 0
        }
    }

    /// How much the cloud evens out the light, 0 (clear) to 1 (a full deck).
    var cloudiness: Double {
        switch kind {
        case .clear: 0
        case .partlyCloudy: cloudCover / 100 * 0.2 // the rest is the clouds' own shadows
        case .rain where showery: 0.15 // sunshine and showers: the Sun is out between them
        default: 1
        }
    }

    /// How hard it's coming down, 0…1, from the code's light, moderate and heavy variants.
    var intensity: CGFloat {
        [51, 56, 61, 66, 71, 77, 80, 85].contains(code) ? 0.35 : [53, 63, 73, 81].contains(code) ? 0.65 : 1
    }
}

// MARK: - Skies

private extension WeatherScene.Conditions {
    /// The photographed sky a grey kind of weather wears, and how strongly its structure is drawn: lumpy
    /// stratocumulus when overcast; nimbostratus for drizzle (stratus, all but featureless), rain and snow; a heavy
    /// dark base in a storm. Fog keeps the layer of noise: it is in the cloud, with nothing to see.
    var photoSky: PhotoSky.Look? {
        switch kind {
        case .overcast: .init(photo: .stratocumulus, strength: 1.2)
        case .drizzle: .init(photo: .nimbostratus, strength: 0.7)
        case .rain: brokenLook ?? .init(photo: .nimbostratus, strength: 1.6) // showers' broken sky, while offered
        case .snow: .init(photo: .nimbostratus, strength: 1.1)
        case .storm: .init(photo: .base, strength: 3)
        default: brokenLook
        }
    }
}

private func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
    let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
    return t * t * (3 - 2 * t)
}
