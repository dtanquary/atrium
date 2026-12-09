import CanopyBake
import CoreLocation
import SpriteKit
import Synchronization
import simd

@MainActor func canopy(size: CGSize) -> SKScene { Canopy(size: size) }

/// Lying on the forest floor, looking straight up: a real bare stand, photographed straight up and keyed from its sky,
/// with scanned leaves grown on its twigs for the season at the real date and place, lit leaf by leaf by the light
/// through the leaves above them, against the real sky for this hour (`Atmosphere` through a camera pointed at the
/// zenith, 90° across the long side, head to the north), and at night the real stars and the Milky Way through the
/// gaps. docs/canopy.md has the plan and what is built.
///
/// The first sky is made with the scene; everything else is baked off the main thread (`bake`): the stand decoded and
/// its leaves grown and lit (`CanopyBake`, a target of its own built with -O), the sky for the moment, and the stars
/// once night comes. Each bake lands in the picture behind and fades in over the one in front: the first as the canopy
/// appears, then one every five minutes for the real time, the same seed so the same stand and leaves, so afternoon
/// turns to dusk, the stars come out and morning comes without a rebuild. The render tests, with no view, wait for
/// the first.
final class Canopy: SKScene, BatteryPaced {
    /// For pictures: a seed for the stand's mirroring and its leaves (unset or 0 for a new one each load), a day
    /// (`yyyy-MM-dd`) and an hour of the local clock (13.5 for half past one), each unset for now; and for films, the
    /// mean wind in m/s (`Breeze.mean`), which comes before Settings' and the real one. A day pinned wears its own
    /// leaves, whatever Settings hold, unless `canopy.local` is written out as 0 with it (`worn`).
    static let pins = (seed: "canopy.seed", date: "canopy.date", hour: "canopy.hour", wind: "canopy.wind")
    /// When it is in the picture (Dave, 2026-11-21: "settings that allow me to lock to system theme, day night, or
    /// lock to a time or season"): the real day and night where you are; by Light and Dark Mode, the day and the dusk
    /// (the blue hour, research-look.md's Dark Mode) or the night with its stars; or one time of day held (`holdHour`,
    /// on the clock). The scene follows a change within a second, with a new bake faded in (`tick`).
    nonisolated static let time = Knob(key: "canopy.time", label: "Time of day", range: 0...3, standard: 0, section: "Sky",
                                       format: .choice(["Follow the real day and night", "Day in Light Mode, dusk in Dark Mode",
                                                        "Day in Light Mode, night in Dark Mode", "Hold a time"]))
    nonisolated static let holdHour = Knob(key: "canopy.holdHour", label: "Time", range: 0...24, standard: 15, section: "Sky",
                                           format: .clock, shownWhen: "canopy.time", shownAt: 3)
    /// Whether the trees go through the year where you are, leaf-out to bare. Off unless chosen, and then they wear
    /// one season's leaves the year round, summer's unless another is picked (`season`, `worn`): Dave, 2026-12-02,
    /// of the bare months, "have the switch be 'follow my local seasons' and if false we just lock to 'summer
    /// leaves'", "and we default to off".
    nonisolated static let local = Knob(key: "canopy.local", label: "Follow my local seasons", range: 0...1, standard: 0,
                                        section: "Trees", format: .toggle)
    /// The season whose leaves the trees wear while they don't follow yours (his "lock to a time or season" of
    /// 2026-11-21). Only the leaves are that season's: the Sun, the sky and the length of the day stay the real
    /// day's (`worn`).
    nonisolated static let season = Knob(key: "canopy.leaves", label: "Season", range: 0...3, standard: 1, section: "Trees",
                                         format: .choice(["Spring", "Summer", "Autumn", "Winter"]), hiddenWhen: "canopy.local")
    /// How hard it blows (Dave, 2026-11-22: "go ahead and add the live wind icing"): the real wind where you are, its
    /// mean, its gusts and the way it blows (Open-Meteo's, `LiveWeather`), or one held (`held`). Whatever the real
    /// one, never less than Light (`blowing`).
    nonisolated static let wind = Knob(key: "canopy.breeze", label: "Wind", range: 0...4, standard: 0, section: "Sky",
                                       format: .choice(["Follow the real wind", "Light", "Breezy", "Windy", "Very windy"]))
    /// The winds Settings hold, m/s at 10 m: Beaufort 2 ("leaves rustle"), 3 (the breeze the motion was tuned in,
    /// "leaves and small twigs in constant motion"), 5 ("small trees in leaf begin to sway") and 6 ("large branches
    /// in motion"), each gusting to 1.6 times it.
    nonisolated static let held = [2, 4.3, 8, 12]
    nonisolated static let knobs = [time, holdHour, wind, local, season]
    /// The stand: Poly Haven's Schachen Forest straight up, its sky keyed out by docs/canopy/stand.swift, 1512 px to a
    /// unit of tan, spanning ±1.1 across and ±0.75 up.
    nonisolated static let stand = (name: "canopy-schachen.heic", perTan: 1512.0, extent: SIMD2<Double>(1.1, 0.75))
    /// How far the moment shown may fall behind the clock before it is baked again, and how long a new bake takes to
    /// fade in: the first, or one far behind (the view was covered for a while), quickly.
    static let every: TimeInterval = 300, fade: (slow: TimeInterval, quick: TimeInterval) = (8, 1.2)

    private let lens: Camera, seed: UInt64, place: CLLocationCoordinate2D?
    /// The picture in front, and the one behind that the next bake lands in and fades in from.
    private var front: Picture, back: Picture
    private let night: Night
    /// The wind as it blows just now, eased every frame towards the one to show (`blowing`: Settings' or the real
    /// one, looked up once a second), and the motion's uniforms, shared by both pictures, set every frame from it.
    private var breeze: Breeze, blowing: Blowing, eased: TimeInterval = 0
    /// When the report last put into Settings' line of the wind arrived (`canopy.status`).
    private var reported: Date?
    private let motion: Motion
    /// The leaves falling in autumn, over both pictures.
    let leaves: Leaves
    /// The ceiling on battery, by the fastest thing moving (`rate`): 10-20 by the breeze, never under 20 by day while
    /// the trees are in leaf (the leaves' tremble), none while a leaf falls.
    var batteryRate: Int? = 12 { didSet { batteryRateChanged(from: oldValue) } }
    /// Whether the latest bake's trees are in leaf (a twentieth of the stand or more).
    private var leafy = false
    /// The latest bake's map of whose leaf each pixel is, as a texture, with its key: the next bake's is the same
    /// unless leaves have come out or fallen since, and takes this one in place of sending 30 MB to the GPU again.
    private var owned: Kept?
    /// The first frame's time: the breeze and the motion run on a clock from it, so a seed's gusts come at the same
    /// moments of every run (for films to compare) and their sines stay exact however long the Mac has been up.
    private var began: TimeInterval?
    private var job: Job?, fading: (start: TimeInterval, length: TimeInterval)?, ticked: TimeInterval = -.infinity
    /// The moment the latest bake shows, and the Sun's height then; whether the canopy has landed yet.
    private var shown: (moment: Date, sun: Double, worn: Date?), landed = false

    /// `place` holds one for the tests; the scene follows `Location` without it.
    init(size: CGSize, place: CLLocationCoordinate2D? = nil) {
        let defaults = UserDefaults.standard, here = place ?? Location.shared.coordinate
        var seed = UInt64(max(defaults.integer(forKey: Self.pins.seed), 0))
        if seed == 0 { seed = .random(in: 1...UInt64(UInt32.max)) }
        let moment = Self.current(at: here), worn = Self.worn(moment, at: here)
        let camera = Camera(size: size), night = Night(), motion = Motion(camera: camera)
        let light = Light(camera: camera, date: moment, latitude: here.latitude, longitude: here.longitude)
        (lens, self.seed, self.place, self.night, shown) = (camera, seed, place, night, (moment, light.sun.z, worn))
        blowing = Self.blowing()
        (breeze, self.motion, leaves) = (Breeze(seed: seed, blowing), motion, Leaves())
        (front, back) = (Picture(camera: camera, night: night, motion: motion), Picture(camera: camera, night: night, motion: motion))
        super.init(size: size)

        backgroundColor = .black
        for picture in [front, back] {
            picture.sprite.size = size
            picture.sprite.anchorPoint = .zero
            addChild(picture.sprite)
        }
        back.sprite.isHidden = true
        for node in leaves.nodes { addChild(node) }
        front.show(light, nil, sunShows: 0) // the sky at once, the canopy as it lands
        bake(moment, worn: worn, light: light, priority: .userInitiated)
    }

    required init?(coder: NSCoder) { fatalError() }

    override func didMove(to view: SKView) {
        Location.shared.start()
    }

    override func update(_ currentTime: TimeInterval) {
        if let job, let baked = job.take(waiting: view == nil) {
            self.job = nil
            land(baked, at: currentTime)
        }
        if let fading { // the new picture over the old, at once in the tests
            let k = view == nil ? 1 : simd_smoothstep(0, 1, (currentTime - fading.start) / fading.length)
            back.sprite.alpha = k
            if k >= 1 { settle() }
        }
        if currentTime - ticked >= 1 {
            ticked = currentTime
            tick()
        }
        // a view held still (Low Power Mode, Pause) runs on until the picture is whole: it gets half a second for a
        // new scene or a change of appearance, and a bake takes a second to land and as long again to fade in
        if job != nil || fading != nil, let view = view as? WallpaperView, view.frozen { view.wake(for: 0.3) }
        let time = currentTime - (began ?? currentTime)
        began = began ?? currentTime
        breeze.ease(to: blowing, over: min(max(time - eased, 0), 0.5))
        eased = time
        motion.set(breeze, at: time, fps: view?.preferredFramesPerSecond ?? 30)
        leaves.step(time, breeze: breeze, camera: lens, size: size)
        batteryRate = Self.rate(fastest: breeze.fastest(time, bare: front.swings), night: front.starlight > 0.5, falling: leaves.falling > 0, leafy: leafy)
    }

    /// The lowest rate at which the fastest thing moves about 2 px a frame or less (at 2x on a 14" screen), which
    /// looks the same as 30 fps (`Breeze.fastest`, px a second); 10 at night, when black crowns move on a dark sky;
    /// never under 20 by day while the trees are in leaf, since each leaf trembles at up to 4.5 Hz; and no ceiling
    /// while a leaf falls, at 100-300 px a second.
    static func rate(fastest: Double, night: Bool, falling: Bool, leafy: Bool = false) -> Int? {
        if falling { return nil }
        if night { return 10 }
        return [10, 12, 15, 20, 30].first { fastest / Double($0) <= 2 && (!leafy || $0 >= 20) }
    }

    private var here: CLLocationCoordinate2D { place ?? Location.shared.coordinate }

    /// Once a second: the wind to show looked up, and the real one asked for while it is followed on a screen
    /// (`LiveWeather` fetches at most every 14½ minutes, however often it is asked); the stars turned to where the
    /// sky is now (a second's turn is a twelfth of a pixel at the zenith),
    /// and a new bake once the moment has moved on five minutes (the clock's, or Settings' or the system's appearance
    /// changed) or the trees are to wear another day's leaves (`worn`), except in the dark of night, when nothing but the stars changes and they turn by themselves.
    private func tick() {
        blowing = Self.blowing()
        if view != nil, Self.wind.value < 0.5 {
            LiveWeather.shared.poll()
            if let report = LiveWeather.shared.latest, let at = LiveWeather.shared.updated, at != reported {
                reported = at
                UserDefaults.standard.setIfChanged(Self.line(report, at: at), forKey: "canopy.status")
            }
        }
        let moment = Self.current(at: here), worn = Self.worn(moment, at: here)
        let toHorizon = Sky.horizonMatrix(jd: Sky.julianDate(moment), latitude: here.latitude, longitude: here.longitude)
        if night.held { night.turn(toHorizon) }
        guard job == nil, fading == nil, worn != shown.worn || abs(moment.timeIntervalSince(shown.moment)) >= Self.every else { return }
        let sun = normalize(toHorizon * Sky.sun(Sky.julianDate(moment))).z
        // the Sun 18° down then and now, the same night: the same picture (another season's is not)
        if worn == shown.worn, max(sun, shown.sun) < -0.31, abs(moment.timeIntervalSince(shown.moment)) < 43_200 { return }
        bake(moment, worn: worn)
    }

    /// Bakes the light, the canopy (in the leaves of the day `worn`, if not the moment's own) and (if night comes and
    /// they aren't held) the stars for `moment`, off the main thread; and the bare branches' swing, until it is had.
    private func bake(_ moment: Date, worn: Date?, light: Light? = nil, priority: TaskPriority = .utility) {
        let job = Job(), (camera, seed, here, dark, shapes) = (lens, seed, here, !night.held, leaves.nodes.first?.texture == nil)
        let pivots = !motion.pivoted
        self.job = job
        Task.detached(priority: priority) { [owned] in
            job.arrive(Self.bake(moment: moment, worn: worn, latitude: here.latitude, longitude: here.longitude, camera: camera, seed: seed,
                                 light: light, night: dark, shapes: shapes, pivots: pivots, kept: owned))
        }
    }

    /// Lays a bake in the picture behind and starts it fading in.
    private func land(_ baked: Baked, at time: TimeInterval) {
        if let stars = baked.textures.stars, let photo = baked.textures.photo { night.hold(stars, photo) }
        if night.held {
            night.turn(Sky.horizonMatrix(jd: Sky.julianDate(baked.moment), latitude: here.latitude, longitude: here.longitude))
        }
        if let pivots = baked.textures.pivots { motion.take(pivots: pivots) }
        back.show(baked.light, baked.textures, sunShows: baked.made.sunShows, leafy: baked.made.leafy)
        leaves.take(baked.textures.leaves)
        leaves.season(baked.worn ?? baked.moment, latitude: here.latitude, light: baked.light)
        back.sprite.alpha = 0
        back.sprite.isHidden = false
        (back.sprite.zPosition, front.sprite.zPosition) = (1, 0)
        let quick = !landed || baked.worn != shown.worn || abs(baked.moment.timeIntervalSince(shown.moment)) > 900
        fading = (time, quick ? Self.fade.quick : Self.fade.slow)
        (shown, landed, leafy) = ((baked.moment, baked.light.sun.z, baked.worn), true, baked.made.leafy > 0.05)
        owned = Kept(key: baked.made.idsKey, texture: baked.textures.ids)
    }

    /// The new picture is in: the old one lets go of its textures and goes behind, and by day the night's go too.
    private func settle() {
        front.clear()
        front.sprite.isHidden = true
        (front, back, fading) = (back, front, nil)
        if front.starlight == 0 { night.release() }
    }

    /// The moment to show now: the pins' for pictures, if either is set, else Settings'.
    static func current(at here: CLLocationCoordinate2D) -> Date {
        let defaults = UserDefaults.standard
        let (day, hour) = (defaults.string(forKey: pins.date), defaults.object(forKey: pins.hour) as? Double)
        if day != nil || hour != nil { return moment(day: day, hour: hour) }
        let pick = Int(time.value)
        return moment(time: pick, holdHour: holdHour.value, dark: (pick == 1 || pick == 2) && systemIsDark,
                      latitude: here.latitude, longitude: here.longitude)
    }

    /// The day whose leaves the trees wear at `moment`, now, where it isn't the moment's own. A day pinned for a
    /// picture wears its own, so every recipe that pins one shows that day's trees, unless the switch is written out
    /// with it (`canopy.local=0`, for a picture of the leaves held under that day's sky).
    static func worn(_ moment: Date, at here: CLLocationCoordinate2D) -> Date? {
        let defaults = UserDefaults.standard
        if defaults.string(forKey: pins.date) != nil, defaults.object(forKey: local.key) == nil { return nil }
        return worn(at: moment, local: local.value > 0.5, season: Int(season.value) + 1, latitude: here.latitude)
    }

    /// The day whose leaves the trees wear at `moment`, where it isn't the moment's own: with the local seasons not
    /// followed, a day of the season held (1 spring to 4 winter, `day(of:in:latitude:)`), midsummer's unless chosen.
    /// The Sun and the sky stay the moment's own, so the real day and night are kept: in December summer's leaves
    /// are lit from low down, and it is dark by five.
    nonisolated static func worn(at moment: Date, local: Bool, season: Int, latitude: Double) -> Date? {
        local || !(1...4).contains(season) ? nil : day(of: season, in: moment, latitude: latitude)
    }

    /// A day of a season (1 spring to 4 winter) in `now`'s year, by the trees' own calendar where you are
    /// (`Phenology`, half a year on south of the equator): spring with the leaves nearly all out and still pale,
    /// midsummer, autumn at its peak of colour, midwinter.
    nonisolated static func day(of season: Int, in now: Date, latitude: Double) -> Date? {
        let calendar = Calendar.current
        guard let year = calendar.dateInterval(of: .year, for: now) else { return nil }
        let c = Phenology.whiteOak.moved(latitude: latitude, warmer: 0), length = year.duration / 86400
        let d = [c.full - 4, 196, c.peak, 15][season - 1] - 1
        let day = latitude < 0 ? (d + length / 2).truncatingRemainder(dividingBy: length) : d
        return calendar.startOfDay(for: year.start + day * 86400 + 43_200)
    }

    /// A wind to show: its mean and its gusts, m/s at 10 m as Open-Meteo gives them (gusting to 1.6 times the mean
    /// unless said, as the breeze the motion was tuned in did), and for the real one the way it blows on the screen
    /// (radians anticlockwise from the right), where a wind with none of its own takes the seed's.
    struct Blowing: Equatable {
        var mean: Double, gust: Double, heading: Double?

        init(mean: Double = 4.3, gust: Double? = nil, heading: Double? = nil) {
            (self.mean, self.gust, self.heading) = (mean, gust ?? mean / 0.62, heading)
        }
    }

    /// The wind to show now.
    static func blowing() -> Blowing {
        blowing(pick: Int(wind.value), report: LiveWeather.shared.latest, pin: UserDefaults.standard.object(forKey: pins.wind) as? Double)
    }

    /// The wind to show: the pin's for films, if set; one held in Settings (`held`); or the real one where you are
    /// (`report`: its mean and gusts in km/h, and where it blows from, clockwise from north), and until a report
    /// comes the breeze that stood in for it. The real one is never shown as less than Light, a mean of 2 m/s
    /// gusting to 3.2 (Dave, 2026-11-18: "just have there always be at least some subtle wind"), nor as steadier than
    /// gusts of 1.3 times its mean, so there is always a gust to cross the view. Looking straight up with north at
    /// the top, east is to the left (`Camera.ray`): a west wind blows across the screen from right to left.
    nonisolated static func blowing(pick: Int, report: LiveWeather.Conditions?, pin: Double? = nil) -> Blowing {
        if let pin { return Blowing(mean: pin) }
        if held.indices.contains(pick - 1) { return Blowing(mean: held[pick - 1]) }
        guard let report else { return Blowing() }
        let mean = max(report.wind / 3.6, Breeze.calm), from = report.windFrom * .pi / 180
        return Blowing(mean: mean, gust: max(report.gusts / 3.6, mean * 1.3, Breeze.calm / 0.62), heading: atan2(-cos(from), sin(from)))
    }

    /// The last report of the wind in a line, for Settings under Wind while it follows the real one ("Live: wind 15 mph
    /// from W, gusting to 26 mph · updated 1:16 AM"), in the units the reader's region uses for wind; and that it is
    /// shown as Light, where the real one is less. Its own line, not the shared report's: that one leads with the rain
    /// and the cloud, which this sky doesn't show.
    nonisolated static func line(_ report: LiveWeather.Conditions, at time: Date, locale: Locale = .current) -> String {
        func speed(_ kmh: Double) -> String {
            Measurement(value: kmh, unit: UnitSpeed.kilometersPerHour)
                .formatted(.measurement(width: .abbreviated, usage: .wind, numberFormatStyle: .number.precision(.fractionLength(0))).locale(locale))
        }
        let from = ["N", "NE", "E", "SE", "S", "SW", "W", "NW"][Int((report.windFrom / 45).rounded()) & 7]
        return "Live: wind \(speed(report.wind)) from \(from), gusting to \(speed(report.gusts))"
            + (report.wind / 3.6 < Breeze.calm ? " (shown as Light)" : "") + " · updated \(time.formatted(date: .omitted, time: .shortened))"
    }

    /// The moment Settings ask for at `now`: today (a season held changes the leaves alone, `worn`), at an hour on
    /// its clock: now's (`time` 0), the one held (3), or by Light and Dark Mode the Sun's own that day (`sunHour`):
    /// the day, and in Dark Mode the dusk (1) or the night (2).
    nonisolated static func moment(time: Int, holdHour: Double, dark: Bool, latitude: Double, longitude: Double, now: Date = Date()) -> Date {
        let calendar = Calendar.current, start = calendar.startOfDay(for: now)
        let hour: Double = switch time {
        case 1, 2: sunHour(dark ? (time == 1 ? .dusk : .night) : .day, from: start, latitude: latitude, longitude: longitude)
        case 3: holdHour
        default: now.timeIntervalSince(start) / 3600
        }
        return calendar.date(byAdding: .second, value: Int(hour * 3600), to: start) ?? start
    }

    enum SunAt { case day, dusk, night }

    /// The hour of the day beginning at `start` at which the Sun stands as asked, where you are, every five minutes
    /// of it tried: an hour past its highest, for the day; 6° down in the evening, or as near that as it comes, for
    /// the dusk; and its lowest, for the night.
    nonisolated static func sunHour(_ at: SunAt, from start: Date, latitude: Double, longitude: Double) -> Double {
        let high = (0..<288).map { k -> Double in
            let jd = Sky.julianDate(start + Double(k) * 300)
            return normalize(Sky.horizonMatrix(jd: jd, latitude: latitude, longitude: longitude) * Sky.sun(jd)).z
        }
        let noon = high.indices.max { high[$0] < high[$1] } ?? 144
        switch at {
        case .day: return Double(noon) / 12 + 1
        case .dusk: return Double((noon..<288).min { abs(high[$0] + 0.105) < abs(high[$1] + 0.105) } ?? 216) / 12
        case .night: return Double(high.indices.min { high[$0] < high[$1] } ?? 0) / 12
        }
    }

    /// The moment of the pins for pictures: now, or the pinned day and hour of the local clock.
    nonisolated static func moment(day: String?, hour: Double?) -> Date {
        let calendar = Calendar.current, now = Date()
        var start = calendar.startOfDay(for: now)
        let parts = day?.split(separator: "-").compactMap { Int($0) } ?? []
        if parts.count == 3, let pinned = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) { start = pinned }
        let hours = hour ?? now.timeIntervalSince(calendar.startOfDay(for: now)) / 3600
        return calendar.date(byAdding: .second, value: Int(hours * 3600), to: start) ?? start
    }

    fileprivate static let clear = SKTexture(data: Data(count: 4), size: CGSize(width: 1, height: 1))
    /// A pivot map of nothing: every point its own pivot.
    fileprivate static let still = SKTexture(data: Data([128, 8, 0, 0]), size: CGSize(width: 1, height: 1))

    /// How bare the trees are for the motion, 0 in leaf to 1 bare, from the share of the stand in leaf: bare, the
    /// branches swing whole (`motionSource`), and with more than `bareBelow` of the stand in leaf they rustle as in summer.
    nonisolated static func bare(leafy: Double) -> Double { 1 - simd_smoothstep(0.03, bareBelow, leafy) }
    nonisolated static let bareBelow = 0.2

    /// A bake's ids as a texture, by their key (`CanopyBake.Made.idsKey`).
    struct Kept: @unchecked Sendable { // made off the main thread, then only handed over
        let key: UInt64, texture: SKTexture
    }

    /// One bake: the moment, its light and canopy, and their textures, made off the main thread too.
    struct Baked: Sendable {
        let moment: Date, worn: Date?, light: Light, made: CanopyBake.Made, textures: Textures
    }

    /// A bake's textures: the sky, the canopy, its cover and its sway map, the nearest leaves, whose leaf each point
    /// is (`CanopyBake.ids`), the falling leaves' shapes if asked for, and the night's if asked for and it is night,
    /// the stars' grid and Night Sky's photograph of the Milky Way (a 6000 × 3000 HEIC, 160 ms to decode); and how the
    /// bare branches swing (`CanopyBake.pivots`), if asked for and the trees are bare enough to (`bareBelow`).
    struct Textures: @unchecked Sendable { // made off the main thread, then only handed over
        let sky: SKTexture, canopy: SKTexture, cover: SKTexture, sway: SKTexture, near: SKTexture, ids: SKTexture
        let stars: SKTexture?, photo: SKTexture?, leaves: [SKTexture], pivots: SKTexture?
    }

    /// Everything about one moment that takes time, off the main thread: the light (unless given), the canopy grown
    /// and lit by it for the season then (or the day `worn`'s), and the night's textures if `night` and the Sun is low enough for stars.
    /// `kept`: the last bake's ids, taken again if this bake's are the same.
    // ponytail: each bake grows the whole canopy again (0.8 s, about 2 s of CPU across the cores, every five minutes
    // while the light changes) when only its light has; keep the grown layers between bakes (about 120 MB) if that
    // shows on the battery
    nonisolated static func bake(moment: Date, worn: Date? = nil, latitude: Double, longitude: Double, camera: Camera, seed: UInt64, light: Light?,
                                 night: Bool, shapes: Bool = false, pivots: Bool = false, kept: Kept? = nil) -> Baked {
        let light = light ?? Light(camera: camera, date: moment, latitude: latitude, longitude: longitude)
        let made = CanopyBake(stand: resource(stand.name), leaves: resource("dappled-leaves.png"), perTan: stand.perTan,
                              extent: camera.extent, portrait: camera.portrait, sun: light.sun, sunlight: light.sunlight, zenith: light.zenith,
                              season: CanopySeason(date: worn ?? moment, latitude: latitude), seed: seed).make(swingsBelow: pivots ? bareBelow : 0)
        func texture(_ data: Data, _ width: Int, _ height: Int, _ filter: SKTextureFilteringMode = .linear) -> SKTexture {
            let texture = SKTexture(data: data, size: CGSize(width: width, height: height))
            texture.filteringMode = filter
            return texture
        }
        let dark = night && light.starlight > 0
        let textures = Textures(sky: texture(Data(light.sky), Light.width, Light.height), canopy: texture(made.canopy, made.width, made.height),
                                cover: texture(made.cover, made.coverWidth, made.coverHeight), sway: texture(made.sway, made.coverWidth, made.coverHeight),
                                near: texture(made.near, made.width, made.height),
                                ids: kept.flatMap { $0.key == made.idsKey ? $0.texture : nil } ?? texture(made.ids, made.width, made.height, .nearest),
                                stars: dark ? texture(Data(starGrid()), grid.width, grid.height, .nearest) : nil,
                                photo: dark ? SKTexture(image: NSImage(contentsOf: resource("sky-milky-way.heic")) ?? NSImage()) : nil,
                                leaves: shapes ? Leaves.shapes() : [],
                                pivots: made.pivots.isEmpty ? nil : texture(made.pivots, made.pivotsWidth, made.pivotsHeight))
        return Baked(moment: moment, worn: worn, light: light, made: made, textures: textures)
    }

    /// What a bake hands over, once. `waiting` holds the caller until it has: for the render tests, which draw their
    /// frames faster than a canopy is grown.
    private final class Job: Sendable {
        private let made = Mutex<Baked?>(nil), ready = DispatchSemaphore(value: 0)
        func arrive(_ thing: Baked) { made.withLock { $0 = thing }; ready.signal() }
        func take(waiting: Bool) -> Baked? {
            if waiting { ready.wait(); ready.signal() }
            return made.withLock { m in defer { m = nil }; return m }
        }
    }

    /// One whole picture: a sprite over the screen, with the sky, canopy and light of one bake and the night's stars.
    @MainActor private final class Picture {
        let sprite = SKSpriteNode(color: .white, size: .zero) // its alpha reaches the shader as v_color_mix.a
        private let sky = SKUniform(name: "u_sky", texture: Canopy.clear), canopy = SKUniform(name: "u_canopy", texture: Canopy.clear),
                    cover = SKUniform(name: "u_cover", texture: Canopy.clear), sway = SKUniform(name: "u_sway", texture: Canopy.clear),
                    near = SKUniform(name: "u_near", texture: Canopy.clear), ids = SKUniform(name: "u_ids", texture: Canopy.clear)
        private let sun = SKUniform(name: "u_sun", vectorFloat3: .zero), disc = SKUniform(name: "u_disc", vectorFloat3: .zero),
                    glow = SKUniform(name: "u_glow", vectorFloat3: .zero), stars = SKUniform(name: "u_night", float: 0),
                    bare = SKUniform(name: "u_bare", float: 0)

        /// Its shaders, each sharing its uniforms: by day, and by night (with the stars); and each again for trees
        /// bare enough that their branches swing (`motionSource`), so a picture in leaf is drawn by the source it
        /// always was.
        private let shaders: [SKShader]

        init(camera: Camera, night: Night, motion: Motion) {
            let own = [sky, canopy, cover, sway, sun, disc, glow, near, ids, bare] + motion.uniforms
            let (day, dark) = (own + [WallpaperTime.now], own + [stars] + night.uniforms)
            shaders = [(false, false), (true, false), (false, true), (true, true)].map { starry, swings in
                SKShader(source: camera.defines + Canopy.source(night: starry, bare: swings), uniforms: starry ? dark : day)
            }
            sprite.shader = shaders[0]
        }

        /// Whether its trees are bare enough that their branches swing.
        var swings: Bool { bare.floatValue > 0 }

        /// How strongly the stars show in it: 0 by day, 1 in the dark of night.
        var starlight: Float { stars.floatValue }

        /// A bake's light and textures; with no textures, the sky alone, made here, as the scene starts.
        func show(_ light: Light, _ textures: Textures?, sunShows: Double, leafy: Double = 1) {
            bare.floatValue = Float(Canopy.bare(leafy: leafy))
            if let textures {
                (sky.textureValue, canopy.textureValue, cover.textureValue, sway.textureValue) = (textures.sky, textures.canopy, textures.cover, textures.sway)
                (near.textureValue, ids.textureValue) = (textures.near, textures.ids)
            } else {
                sky.textureValue = SKTexture(data: Data(light.sky), size: CGSize(width: Light.width, height: Light.height))
                sky.textureValue?.filteringMode = .linear
            }
            // the Sun, where it is up: a soft disc and a glow, as much as shows through the canopy where it stands
            let shows = light.sun.z > 0 ? sunShows : 0
            sun.vectorFloat3Value = SIMD3<Float>(Float(-light.sun.x), Float(light.sun.y), Float(light.sun.z))
            disc.vectorFloat3Value = SIMD3<Float>(light.sunlight * 4 * shows)
            glow.vectorFloat3Value = SIMD3<Float>(light.sunlight * 0.05 * shows)
            stars.floatValue = Float(light.starlight)
            let shader = shaders[(light.starlight > 0 ? 1 : 0) + (swings ? 2 : 0)]
            if sprite.shader !== shader { sprite.shader = shader }
        }

        func clear() { for map in [sky, canopy, cover, sway, near, ids] { map.textureValue = Canopy.clear } }
    }

    /// The motion's uniforms, shared by both pictures, set every frame from the breeze: step (b2)'s, from footage
    /// (docs/canopy/research-motion.md, Model 2), the wood still, the twigs and leaves rustling by how free they are,
    /// and the nearest leaves moving on their own over the rest; and step (b3)'s, each leaf and spray moving as a
    /// piece of its own and the gusts crossing the view. Its uniforms: the twigs' rustle and how hard the leaves
    /// tremble, corner by corner (`field`); where each leaf and spray is just now, by its id (`own`); the clock wrapped
    /// hourly, how far the crowns sway (px at 2x on a 14" screen) and how far the limbs are freed (`wind`); and how
    /// much of the leaves' tremble the frame rate can show.
    @MainActor final class Motion {
        let wind = SKUniform(name: "u_wind", vectorFloat4: .zero), flutter = SKUniform(name: "u_flutter", float: 0)
        /// The rustle, a corner every 200 px of the stand (`Camera.field`), each moving on its own, in px at 2x on a 14"
        /// screen: the canopy's corners in the first quarter, the nearest leaves' in the second (every 400 px: the nearer half
        /// of that block's corners are used), each across in red and green
        /// and up in blue and alpha as 16 bits over ±64 px (high byte, low byte: a linear filter blends the two exactly,
        /// and SpriteKit read a half-float texture as bytes); in the third how hard the leaves over that corner
        /// tremble, half of `Breeze.tremble` for the wind there; and in the fourth how far the bare branches that pivot
        /// by that corner are turned, px for each 100 px out, as 16 bits over ±64: the wind's push in red and green
        /// (the corner's two slow sines) and a branch's own sway in blue and alpha (its two quick ones). The shader reads it once a pixel for each, blended smoothly
        /// between corners. Worked out here every frame, a few thousand sines: in the shader, at every pixel, it cost
        /// 2.5 ms of GPU a frame.
        let field: SKMutableTexture, cells: (x: Int, y: Int), fieldMap: SKUniform
        /// Where each leaf and each spray is just now in the breeze, by its id (`CanopyBake.ids`): 512 across, a leaf's
        /// in the left half (how far across and up it is from its place, 32 to a px about 128, and its light, 127 to
        /// all of it about 128), a spray's in the right (how far it is from its place); id 0, no leaf, stays put. Worked out here every frame, some 1,300
        /// sines, so the shader can blend the four leaves round a pixel with reads alone and a leaf can keep a pace of
        /// its own.
        let own: SKMutableTexture, ownMap: SKUniform
        /// Each corner's four frequencies (Hz) and amplitudes, and its phases across and up, for the canopy and the nearest leaves.
        private let corners: [(f: SIMD4<Double>, amp: SIMD4<Double>, across: SIMD4<Double>, up: SIMD4<Double>)]
        /// Each leaf id's tremble: its pace (2-4.5 Hz) and phase, which way and how far (about 1, RMS), and the pace
        /// and phase its strength comes and goes at (0.15-0.45 Hz); each spray id's swing: its pace (0.5-1.4 Hz) and
        /// phase, which way and how far.
        private let leaves: [(f: Double, phase: Double, way: SIMD2<Double>, comes: Double, when: Double)]
        private let sprays: [(f: Double, phase: Double, way: SIMD2<Double>)]
        private var texels: [UInt8], places = [UInt8](repeating: 128, count: 512 * 4)
        /// The stand's middle, px.
        private let middle: SIMD2<Double>
        /// Where each point of the stand swings from when its twigs are bare (`CanopyBake.pivots`): the same for every
        /// bake of a seed, so taken from the first.
        let pivotMap = SKUniform(name: "u_pivot", texture: Canopy.still)
        private(set) var pivoted = false
        func take(pivots: SKTexture) { (pivotMap.textureValue, pivoted) = (pivots, true) }
        var uniforms: [SKUniform] { [fieldMap, ownMap, pivotMap, wind, flutter] }

        /// Four sines on each axis at each corner, at random frequencies in 0.05-0.12, 0.13-0.3, 0.35-0.8 and 0.9-1.6
        /// Hz, amplitudes falling as f^-0.65, so about 82% of the displacement is below 0.5 Hz and 18% in 0.5-2 Hz,
        /// broadband with no common period (research-motion.md: 69-99% and 10-30% in a breeze); scaled so a field's
        /// RMS is about 0.74 of the reach.
        init(camera: Camera) {
            cells = camera.field
            middle = Canopy.stand.perTan * camera.extent
            field = SKMutableTexture(size: CGSize(width: cells.x * 4, height: cells.y))
            field.filteringMode = .linear
            fieldMap = SKUniform(name: "u_field", texture: field)
            own = SKMutableTexture(size: CGSize(width: 512, height: 1))
            own.filteringMode = .nearest
            ownMap = SKUniform(name: "u_own", texture: own)
            texels = [UInt8](repeating: 128, count: cells.x * cells.y * 16)
            let (low, wide) = (SIMD4<Double>(0.05, 0.13, 0.35, 0.9), SIMD4<Double>(0.07, 0.17, 0.45, 0.7))
            corners = (0..<cells.x * cells.y * 2).map { _ in
                let f = low + wide * SIMD4((0..<4).map { _ in Double.random(in: 0..<1) })
                func phases() -> SIMD4<Double> { SIMD4((0..<4).map { _ in Double.random(in: 0..<2 * .pi) }) }
                return (f, SIMD4(f.indices.map { pow(f[$0], -0.65) / 6.17 }), phases(), phases())
            }
            func way() -> SIMD2<Double> { SIMD2(Double.random(in: -0.5...0.5), Double.random(in: -0.5...0.5)) * 2.45 } // 1 on average (RMS)
            func phase() -> Double { Double.random(in: 0..<2 * .pi) }
            leaves = (0..<256).map { _ in (Double.random(in: 2...4.5), phase(), way(), Double.random(in: 0.15...0.45), phase()) }
            sprays = (0..<256).map { _ in (Double.random(in: 0.5...1.4), phase(), way()) }
        }

        /// `fps`: the rate the view draws at; the leaves' tremble, at 2-4.5 Hz, fades out below 15 fps.
        func set(_ breeze: Breeze, at time: TimeInterval, fps: Int) {
            let n = cells.x * cells.y
            for i in 0..<n {
                // the wind over this corner as the gusts cross the view, so how far its twigs reach and its leaves tremble
                let spot = SIMD2(Double(i % cells.x), Double(i / cells.x)) * 200, u = breeze.wind(time, at: spot - middle)
                let at = (i / cells.x * cells.x * 4 + i % cells.x) * 4
                for k in [i, i + n] { // the canopy's corner, then the nearest leaves', further and twice as far apart
                    let c = corners[k], w = 2 * .pi * c.f * time
                    var (x, y) = (0.0, 0.0)
                    for s in 0..<4 { (x, y) = (x + c.amp[s] * sin(w[s] + c.across[s]), y + c.amp[s] * sin(w[s] + c.up[s])) }
                    let r = k < n ? Breeze.rustle(u) : Breeze.rustle(breeze.wind(time, at: spot * 2 - middle)) * Breeze.nearer
                    let o = at + (k < n ? 0 : cells.x * 4)
                    for (c, v) in [x * r, y * r].enumerated() {
                        let bits = UInt16(min(max((v + 64) / 128 * 65535, 0), 65535).rounded())
                        (texels[o + c * 2], texels[o + c * 2 + 1]) = (UInt8(bits >> 8), UInt8(bits & 255))
                    }
                    if k < n { // and how far the bare branches that pivot by this corner are turned: the wind's push, and their own sway
                        let turn = Breeze.swing(u), s = SIMD4(sin(w[0] + c.across[0]), sin(w[1] + c.across[1]), sin(w[2] + c.across[2]), sin(w[3] + c.across[3]))
                        for (c, v) in [(0.3 * s[0] + 0.45 * s[1]) * turn, (0.6 * s[2] + 0.3 * s[3]) * turn].enumerated() {
                            let bits = UInt16(min(max((v + 64) / 128 * 65535, 0), 65535).rounded())
                            (texels[at + cells.x * 12 + c * 2], texels[at + cells.x * 12 + c * 2 + 1]) = (UInt8(bits >> 8), UInt8(bits & 255))
                        }
                    }
                }
                let leaf = UInt8(Breeze.tremble(u) / 2 * 255 + 0.5), o = at + cells.x * 8
                (texels[o], texels[o + 1], texels[o + 2], texels[o + 3]) = (leaf, leaf, leaf, leaf)
            }
            texels.withUnsafeBytes { buffer in
                nonisolated(unsafe) let bytes = buffer // taken before modifyPixelData returns (Meander's send)
                field.modifyPixelData { data, length in data?.copyMemory(from: bytes.baseAddress!, byteCount: min(length, bytes.count)) }
            }
            // each leaf and spray where it is now (id 0 left where it is)
            func byte(_ v: Double) -> UInt8 { UInt8(min(max(v + 128, 0), 255).rounded()) }
            for id in 1..<256 {
                let l = leaves[id], s = sprays[id]
                let comes = 0.55 + 0.45 * sin(2 * .pi * l.comes * time + l.when), turn = 2 * .pi * l.f * time + l.phase
                let tremble = l.way * (Breeze.own.leaf * comes * sin(turn)), swing = s.way * (Breeze.own.spray * sin(2 * .pi * s.f * time + s.phase))
                (places[id * 4], places[id * 4 + 1]) = (byte(tremble.x * 32), byte(tremble.y * 32))
                places[id * 4 + 2] = byte(Breeze.own.light * comes * sin(turn + 1) * 127)
                (places[(256 + id) * 4], places[(256 + id) * 4 + 1]) = (byte(swing.x * 32), byte(swing.y * 32))
            }
            places.withUnsafeBytes { buffer in
                nonisolated(unsafe) let bytes = buffer
                own.modifyPixelData { data, length in data?.copyMemory(from: bytes.baseAddress!, byteCount: min(length, bytes.count)) }
            }
            let u = breeze.wind(time)
            wind.vectorFloat4Value = SIMD4(Float(time.truncatingRemainder(dividingBy: 3600)), 0, Float(Breeze.crowns(u)), Float(Breeze.limbsFree(u)))
            flutter.floatValue = Float(simd_smoothstep(10, 15, Double(fps)))
        }
    }

    /// Leaves falling, in the weeks they really fall: a few at once, more in a gust, each let go 7-9.5 m up and falling
    /// about 0.5 m/s with a falling leaf's swing, carried along by the breeze more than falling at the viewer,
    /// tumbling and turning over, and faded out before it comes nearer than 5.5 m. An 18 cm cell of the leaf scans
    /// (the leaf a little less), 14-25 points on a 14" screen, a little large for an oak's or a beech's: near, below the crowns, since 4-12 px leaves in the
    /// canopy's own bronze couldn't be seen (the round-1 film). Lit as a turned leaf with the light behind it. Plain sprites, their colour set as
    /// each is let go; only those in the air are posed, and none off the screen.
    @MainActor final class Leaves {
        static let pool = 12, across = 0.18, sink = 0.5
        let nodes: [SKSpriteNode]
        /// Each leaf in the air: when it was let go, where (metres across and up from straight overhead, and high),
        /// its own phase and spin.
        private var air: [(born: TimeInterval, at: SIMD2<Double>, high: Double, phase: Double, spin: Double)?]
        /// How many leaves fall at once on average, from the season (0 outside the weeks they fall), and their colours.
        private(set) var rate = 0.0
        private var tints: [SKColor] = [], last: TimeInterval?

        init() {
            nodes = (0..<Self.pool).map { _ in
                let node = SKSpriteNode(color: .white, size: CGSize(width: 1, height: 1)) // sized by its scale
                (node.colorBlendFactor, node.zPosition, node.isHidden) = (1, 2, true)
                return node
            }
            air = Array(repeating: nil, count: Self.pool)
        }

        /// The scans' oak and beech leaves, made off the main thread with a bake (the atlas's decode took 7 ms).
        nonisolated static func shapes() -> [SKTexture] {
            let atlas = NSImage(contentsOf: resource("dappled-leaves.png"))?.cgImage(forProposedRect: nil, context: nil, hints: nil)
            return (6..<16).compactMap { atlas?.cropping(to: CGRect(x: $0 % 4 * 256, y: $0 / 4 * 256, width: 256, height: 256)) }.map { SKTexture(cgImage: $0) }
        }

        /// Gives the leaves their shapes, the first time a bake brings them.
        func take(_ shapes: [SKTexture]) {
            guard nodes.first?.texture == nil, !shapes.isEmpty else { return }
            for (k, node) in nodes.enumerated() { node.texture = shapes[k % shapes.count] }
        }

        /// How many fall, from how fast the leaves are coming down this week (`CanopySeason`'s share down, a day either
        /// side): about one on the screen at a time as the colour starts, four as half come down, six in the last days;
        /// and their colour, from the light: a turned leaf, the Sun through it and the sky round it, as the canopy's are
        /// lit. None by night, when they couldn't be seen.
        func season(_ moment: Date, latitude: Double, light: Light) {
            let (a, b) = (CanopySeason(date: moment - 86_400, latitude: latitude), CanopySeason(date: moment + 86_400, latitude: latitude))
            let perDay = (b.fallen - a.fallen) / 2
            rate = light.sun.z > -0.03 && perDay > 0.001 ? min(4 * perDay / 0.03, 6) : 0
            let sun = SIMD3<Float>(light.sunlight) / .pi, sky = SIMD3<Float>(light.zenith)
            tints = [0x88743E, 0x9F894D, 0x9D9F40, 0xD29143, 0xB0743A].map { hex in
                let c = SIMD3<Float>(pow(Float(hex >> 16 & 255) / 255, 2.2), pow(Float(hex >> 8 & 255) / 255, 2.2), pow(Float(hex & 255) / 255, 2.2))
                let l = c / dot(c, SIMD3(0.2126, 0.7152, 0.0722)) * (sun * 0.7 + sky * 0.9) * 0.12
                let v = (SIMD3<Float>(repeating: 1) - exp(-l)).squareRoot() // the shader's tone curve
                return SKColor(red: CGFloat(v.x), green: CGFloat(v.y), blue: CGFloat(v.z), alpha: 1)
            }
        }

        /// How many are in the air.
        var falling: Int { air.reduce(0) { $0 + ($1 == nil ? 0 : 1) } }

        /// Lets go a leaf now and then, by the season's rate and the breeze's gusts, and poses those in the air.
        func step(_ time: TimeInterval, breeze: Breeze, camera: Camera, size: CGSize) {
            let dt = min(max(time - (last ?? time), 0), 0.5)
            last = time
            // carried further in more wind than the breeze's 4.3 m/s, and less in less
            let strength = breeze.strength(time), windy = min(max(breeze.mean / 4.3, 0.6), 2.5)
            let wind = breeze.downwind * ((0.3 + 0.9 * strength) * windy)
            // on average `rate` at once, each about 5.5 s in the air; three times as many at the top of a gust, and
            // up to twice as many on a windy day
            let gust = (0.4 + 2.6 * simd_smoothstep(0.6, 1, strength)) * min(windy, 2)
            if rate > 0, !tints.isEmpty, nodes.first?.texture != nil, Double.random(in: 0..<1) < rate * gust / 5.5 * dt, let free = air.firstIndex(where: { $0 == nil }) {
                let high = Double.random(in: 7...9.5)
                // somewhere over the screen, upwind of where it will drift to
                let spot = SIMD2(Double.random(in: -1...1) * camera.tan.x, Double.random(in: -1...1) * camera.tan.y) * high - wind * 3
                air[free] = (time, spot, high, .random(in: 0..<2 * .pi), .random(in: 0.5...1.2) * (Bool.random() ? 1 : -1))
                nodes[free].color = tints.randomElement()!
            }
            for k in air.indices {
                guard let leaf = air[k] else { continue }
                let age = time - leaf.born, node = nodes[k]
                // falling about 0.5 m/s, swinging as a falling leaf does, drifting with the breeze
                let high = leaf.high - Self.sink * age - 0.15 * sin(2.4 * age + leaf.phase)
                let at = leaf.at + wind * age + 0.3 * SIMD2(sin(1.3 * age + leaf.phase), cos(1.1 * age + leaf.phase))
                let fade = min(age / 1.5, 1) * simd_smoothstep(5.5, 6.5, high)
                let point = CGPoint(x: size.width / 2 + at.x / high * camera.scale, y: size.height / 2 + at.y / high * camera.scale)
                let side = Self.across / high * camera.scale
                guard fade > 0 || age < 1.5, point.x > -side, point.y > -side, point.x < size.width + side, point.y < size.height + side else {
                    air[k] = nil
                    node.isHidden = true
                    continue
                }
                node.isHidden = false
                node.position = point
                let turn = cos(1.6 * age + leaf.phase) // turning over, never quite edge on
                (node.xScale, node.yScale) = (side * (turn < 0 ? min(turn, -0.2) : max(turn, 0.2)), side)
                node.zRotation = leaf.spin * age + leaf.phase
                node.alpha = fade * 0.95
            }
        }
    }

    /// The wind over the stand: a mean wind and its gusts (m/s at 10 m, as Open-Meteo gives them), the way it blows,
    /// and a strength that swells and eases, 0.35 to 1, as gusts and lulls that cross the view downwind. Which wind
    /// is Settings' to say (`Canopy.blowing`: the real one where you are, or one held; the breeze the motion was
    /// tuned in, Beaufort 3 from the seed's heading, until a report comes); `ease` moves it there. It sets how far
    /// the twigs rustle and the leaves tremble, whether the limbs move and whether the crowns sway
    /// (research-motion.md, Settings it implies).
    struct Breeze {
        /// How far a leaf moves as a piece of its own at 4.3 m/s, px at 2x on a 14" screen: its own tremble and its
        /// spray's swing (RMS over the leaves; up to 1.7 times it), and how much its light changes as it turns. With
        /// these the motion of neighbouring 16 px blocks is as unlike as a real maple's in a breeze (docs/canopy.md,
        /// (b3)); at 1.6 px each the leaves' edges smeared.
        static let own = (leaf: 1.0, spray: 1.2, light: 0.45)
        /// The hardest the leaves tremble, against the breeze's 1: past it (about 8 m/s) only the twigs and the crowns
        /// move further, so a leaf never moves so far from its neighbours that the picture between them tears.
        static let most = 1.3
        /// How far the twigs and leaves rustle at 4.3 m/s, and the crowns sway at 12 m/s, in px at 2x
        /// on a 14" screen (the shader's fields have an RMS of about 0.74 of it, research-motion's breeze an RMS drift
        /// of 2-4 px after 1 s).
        static let leafReach = 7.5, crownReach = 5.0
        /// How much further the nearest leaves move: nearer, and higher in the wind. With their corners 400 px apart
        /// the picture between two corners is stretched or squeezed by about 5% (RMS; the canopy's, 200 px apart, 6%):
        /// at twice as far on corners 150 px apart it was 16%, up to 45% in a gust, and the sprays drew out into
        /// streaks.
        static let nearer = 1.6
        /// The mean wind and its gusts just now, m/s, and the way it blows over the stand, as an angle and as a
        /// direction, x right and y up.
        private(set) var mean: Double, gust: Double, heading: Double, downwind: SIMD2<Double>
        /// The seed's heading, for a wind with none of its own.
        let seeded: Double, phases: [Double]

        init(seed: UInt64, mean: Double = 4.3) { self.init(seed: seed, Blowing(mean: mean)) }

        init(seed: UInt64, _ wind: Blowing) {
            (mean, gust) = (wind.mean, wind.gust)
            var state = seed
            func next() -> Double { // SplitMix64's step, as the bake's
                state &+= 0x9E37_79B9_7F4A_7C15
                var z = (state ^ (state >> 30)) &* 0xBF58_476D_1CE4_E5B9
                z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
                return Double((z ^ (z >> 31)) >> 11) / Double(1 << 53)
            }
            seeded = next() * 2 * .pi
            heading = wind.heading ?? seeded
            downwind = SIMD2(cos(heading), sin(heading))
            phases = (0..<10).map { _ in next() * 2 * .pi } // the swell's and the gusts' are the last two, the streaks' the first two
        }

        /// Moves the wind towards the one to show over `dt` seconds, two thirds of the way in five and nearly all in
        /// a quarter of a minute, as a real wind picks up and drops and so a change in Settings shows soon; the
        /// heading turns the shorter way round. The gusts' pattern keeps its place at the stand's middle and slides
        /// by a second or two at its edges as it turns or its pace changes.
        mutating func ease(to wind: Blowing, over dt: TimeInterval) {
            let k = 1 - exp(-dt / 5)
            mean += (wind.mean - mean) * k
            gust += (wind.gust - gust) * k
            heading += ((wind.heading ?? seeded) - heading).remainder(dividingBy: 2 * .pi) * k
            downwind = SIMD2(cos(heading), sin(heading))
        }

        /// How hard it blows at `time` (seconds) over a point of the stand (px from its middle), 0.35 to 1: a swell
        /// over about a minute and gusts over a quarter of one, each reaching a point downwind later as it crosses the
        /// view (`pace`), and streaks a few seconds long that differ across the wind, over about 2,600 px.
        func strength(_ time: TimeInterval, at point: SIMD2<Double> = .zero) -> Double {
            let t = time - dot(point, downwind) / pace, across = dot(point, SIMD2(-downwind.y, downwind.x))
            let streak = 0.13 * sin(2 * .pi * (t / 6.7 + across / 2600) + phases[0]) * (0.6 + 0.4 * sin(2 * .pi * (t / 23 - across / 4100) + phases[1]))
            return min(max(0.62 + 0.22 * sin(2 * .pi * t / 61 + phases[8]) + 0.16 * sin(2 * .pi * t / 17 + phases[9]) + streak, 0.35), 1)
        }

        /// How fast a gust crosses the view, px a second at 2x on a 14" screen: 900 in the breeze (the footage's one
        /// crossing was at about 930; a gust travels at about 1.75 times the wind at the crowns' height), in
        /// proportion to the wind, as far as the strongest held (2,500).
        var pace: Double { 210 * min(max(mean, Self.calm), 12) }

        /// The wind at `time` over a point, m/s: the mean at the strength's middle (0.62), up to its gusts at the top
        /// of one and down to 0.56 of the mean in a lull, but never below `calm` nor over `gale`.
        func wind(_ time: TimeInterval, at point: SIMD2<Double> = .zero) -> Double {
            let s = strength(time, at: point)
            return min(max(s < 0.62 ? mean * s / 0.62 : mean + (gust - mean) * (s - 0.62) / 0.38, Self.calm), Self.gale)
        }

        /// The most wind it ever shows, m/s: the gusts of the strongest wind held (12 m/s, to 19.4), as far as the
        /// motion has been looked at; in a real gale the twigs would reach further than the picture between them
        /// can be bent without drawing the sprays out.
        static let gale = 20.0

        /// The least wind it ever shows, m/s: Beaufort 2, "leaves rustle", so the canopy never looks still, whatever the
        /// wind, in still air and by night too (Dave, 2026-11-18: "just have there always be at least some subtle wind").
        static let calm = 2.0

        /// How far the twigs and leaves rustle in a wind of `u` m/s: growing as U^0.67, since a cherry tree's foliage
        /// moved "only by a factor of about 4" from 1 to 8 m/s (Tadrist et al. 2018 §3).
        static func rustle(_ u: Double) -> Double { leafReach * pow(max(u, 0) / 4.3, 0.67) }

        /// How hard the leaves tremble in a wind of `u` m/s, 1 at 4.3 and never over `most`: from 1.2 m/s and most of
        /// it by 2.6 (Tadrist: leaf flutter starts at 1.35 m/s and saturates at 2.6), then growing about half as fast
        /// as the rustle does, so a gust crossing the view still shows in the leaves: 0.5 at the floor, 0.8 in a
        /// lull of the breeze and 1.2 in its gusts.
        static func tremble(_ u: Double) -> Double { min(simd_smoothstep(1.2, 2.6, u) * (0.45 + 0.55 * rustle(u) / leafReach), most) }

        /// How far the crowns sway as bodies: not below Beaufort 5 (8.7 m/s, "small trees in leaf begin to sway"),
        /// then as U² (Jackson et al. 2021: deflection linear in the wind speed squared).
        static func crowns(_ u: Double) -> Double { crownReach * simd_smoothstep(8, 10.5, u) * (u / 12) * (u / 12) }

        /// How far a bare branch is turned about its pivot in a wind of `u` m/s, px for each 100 px out from it at
        /// the most its sway comes to (`Motion.set` sums four sines to 1.65 of it): 2 at 4.3 m/s, growing as U^1.5
        /// and never over 5. Steeper than the leaves' rustle, since wood without leaves hardly stirs in a light wind
        /// and swings whole in a strong one (docs/canopy.md, step (b4): the two clips; a tree's deflection goes as
        /// U², Jackson et al. 2021).
        static func swing(_ u: Double) -> Double { min(2 * pow(max(u, 0) / 4.3, 1.5), 5) }

        /// How far the limbs are freed, 0 to 1: from Beaufort 4, "small branches moved".
        static func limbsFree(_ u: Double) -> Double { simd_smoothstep(5.5, 9, u) }

        /// The fastest thing moving, px a second at 2x on a 14" screen: the 95th percentile of the leaves' rustle (2
        /// times its reach a second, the field simulated), twice that for the nearest leaves, and the crowns' sway at
        /// 0.3 Hz. The leaves' own tremble isn't counted: `Canopy.rate` keeps 20 fps for it. `bare`: or, if faster,
        /// the tip of a bare branch 250 px long, 8 px a second for each px of `swing` (2.5 times it far, its four
        /// sines' paces weighed as `Motion.set` weighs them, six tenths of their sum).
        func fastest(_ time: TimeInterval, bare: Bool = false) -> Double {
            let u = wind(time)
            return max(2 * Self.rustle(u) * Self.nearer, bare ? 8 * Self.swing(u) : 0) + 2.7 * Self.crowns(u)
        }
    }

    /// The night's textures, shared by both pictures and held only while one shows stars: Night Sky's photograph of
    /// the Milky Way and the stars' grid (`starGrid`), with the turns that take a direction through the lens to each.
    @MainActor private final class Night {
        let photo = SKUniform(name: "u_photo", texture: Canopy.clear), stars = SKUniform(name: "u_stars", texture: Canopy.clear)
        let toPhoto = SKUniform(name: "u_toPhoto", matrixFloat3x3: matrix_identity_float3x3)
        let toStars = SKUniform(name: "u_toStars", matrixFloat3x3: matrix_identity_float3x3)
        private(set) var held = false
        var uniforms: [SKUniform] { [photo, stars, toPhoto, toStars, WallpaperTime.now] }

        /// Takes the bake's, or the copies already shared (another display's, or Night Sky's photograph).
        func hold(_ grid: SKTexture, _ milkyWay: SKTexture) {
            stars.textureValue = sharedTexture("canopy-stars") { grid }
            photo.textureValue = sharedTexture("sky-milky-way.heic") { milkyWay }
            held = true
        }

        func release() { (photo.textureValue, stars.textureValue, held) = (Canopy.clear, Canopy.clear, false) }

        /// Turns both to the sky as it stands: the lens's directions (west, north, up) to the horizon's (east, north,
        /// up), back to J2000, and on to the photograph's frame and the stars'.
        func turn(_ toHorizon: simd_double3x3) {
            let toSky = toHorizon.transpose * simd_double3x3(diagonal: [-1, 1, 1])
            func float(_ m: simd_double3x3) -> simd_float3x3 {
                simd_float3x3(columns: (SIMD3<Float>(m.columns.0), SIMD3<Float>(m.columns.1), SIMD3<Float>(m.columns.2)))
            }
            toStars.matrixFloat3x3Value = float(NightSky.toStars * toSky)
            toPhoto.matrixFloat3x3Value = float(NightSky.toPhoto * toSky)
        }
    }

    /// The stars' grid: a row every half degree of latitude in the frame of Night Sky's fainter stars (`NightSky.toStars`),
    /// each with as many cells as keep them at least half a degree wide, so a star has a quarter of a degree (3.3 points
    /// at the middle of a 14" screen, more toward its edges) round it to shine in. A cell holds the brightest star in it: the Yale catalogue's
    /// to V 5.3 and the HYG database's from there to V 7, as Night Sky splits them. Its bytes are where in the cell the
    /// star sits (across, up), how bright it is (255 for V −1.5 down to 1 for V 7; 0 for no star) and its B−V (0 for
    /// −0.4 up to 255 for 2).
    // ponytail: a star that shares a cell with a brighter one is dropped, a few in a hundred and nearly all faint ones
    nonisolated static func starGrid() -> [UInt8] {
        let (w, h) = grid
        var cells = [UInt8](repeating: 0, count: w * h * 4)
        func add(_ round: Double, _ up: Double, _ magnitude: Double, _ colour: UInt8) {
            let y = min(max(up, 0) * Double(h), Double(h) - 0.001), across = Self.cells(row: y.rounded(.down))
            let x = min(max(round, 0) * across, across - 0.001)
            let at = (Int(y) * w + Int(x)) * 4, bright = UInt8(min(max((7 - magnitude) / 8.5 * 254 + 1, 1), 255))
            guard bright > cells[at + 2] else { return }
            cells[at..<at + 4] = [UInt8((x - x.rounded(.down)) * 256), UInt8((y - y.rounded(.down)) * 256), bright, colour]
        }
        for star in NightSky.catalogue where star.magnitude <= 5.3 {
            let s = NightSky.toStars * star.direction
            add(atan2(s.x, s.z) / (2 * .pi) + 0.5, asin(min(max(s.y, -1), 1)) / .pi + 0.5, star.magnitude,
                UInt8(min(max((star.bv + 0.4) / 2.4, 0), 1) * 255))
        }
        for star in NightSky.starFile() where star.magnitude > 5.3 && star.magnitude <= 7 {
            add(star.round, star.up, star.magnitude, star.colour)
        }
        return cells
    }

    nonisolated static let grid = (width: 720, height: 360)

    /// How many cells a row of the stars' grid holds: as many as keep them half a degree wide at its edge farther from
    /// the equator. The shader works out the same number; with 719.5 none of the 360 comes within a three-hundredth of
    /// a whole number, so the two can't disagree.
    nonisolated static func cells(row: Double) -> Double {
        max((719.5 * cos(min(abs(row - 179.5) + 0.5, 180) * .pi / 360)).rounded(.down), 1)
    }

    /// The shader, by day, or at `night` with the Milky Way and the stars in the gaps: two sources, so that the day's
    /// frame never pays for the night's (behind a branch on a uniform, it cost three times as much).
    static func source(night: Bool, bare: Bool) -> String {
        shaderCommon + rustleSource + """
        float lumi(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }
        void main() {
            vec2 uv = v_tex_coord;
            vec2 t = (uv * 2.0 - 1.0) * TAN;                 // tan units: x right (west), y up (north)
            vec2 q0 = t / (2.0 * EXTENT) + 0.5;              // the stand's picture
        \(motionSource(bare: bare))
            // the veil: by day, the sky in a gap paled toward silver near the leaves, as a bright gap in a crown looks
            float near = texture2D(u_cover, q).r;
            vec3 gap = mix(sky, vec3(0.86, 0.89, 0.97) * lumi(sky), 0.55 * smoothstep(0.08, 0.7, near)\(night ? " * (1.0 - u_night)" : ""));
            // the Sun: a soft disc where it shows, and a glow round it, no starburst
            vec3 d = normalize(vec3(t, 1.0));
            float ang = acos(clamp(dot(d, u_sun), -1.0, 1.0));
            gap += u_disc * (1.0 - smoothstep(0.004, 0.006, ang)) + u_glow * exp(-ang / 0.05);
        \(night ? Self.nightSource : "")
            vec3 col = gap * (1.0 - a) + canopy + u_glow * 0.25 * exp(-ang / 0.2);
            col = min(sqrt(1.0 - exp(-col)), vec3(240.0 / 255.0)); // Weather's film-like roll-off, roughly sRGB
            gl_FragColor = vec4(col + (fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - 0.5) / 255.0, 1.0)
                * v_color_mix.a;
        }
        """
    }

    /// The motion (docs/canopy/research-motion.md, Model 2): the wood still, and each point free to move as far as the
    /// freedom map says (`CanopyBake.freedom`), by a field of its own about a spray and its twig across; in a strong
    /// wind the limbs freed too and the crowns swaying as bodies. The nearest leaves are a picture of their own, moved
    /// twice as far by a field of their own over the rest, so gaps open and close inside the crowns and the leaves in
    /// front change. And step (b3): where that brings a leaf, the leaf moves as one piece (`pieces`), by its spray's
    /// swing and its own tremble, its light changing with it, as hard as the wind over it blows.
    ///
    /// `bare`, step (b4): for trees with few leaves or none (`Canopy.bare`), where the rustle bent the twigs like
    /// rubber with nothing to hide it. A branch swings whole about where it leaves solid wood (`CanopyBake.pivots`),
    /// keeping its shape and its length, turned by the wind's push where its pivot is and by a sway of its own; no
    /// further than a third of the way to the next branch, since one picture can't show two crossing. Written into
    /// the source only for such trees: a branch on a uniform is paid for either way, and moved pixels where it never
    /// ran (Sources/CLAUDE.md).
    private static func motionSource(bare: Bool) -> String { """
        vec2 p = q0 * STAND;                             // stand px, as px at 2x on a 14" screen
        vec4 loose = texture2D(u_sway, q0);              // how free: the twigs (r), with the limbs (g); along the trees (b)
        float m = mix(loose.r, loose.g, u_wind.w);
        vec2 crowns = loose.b * u_wind.z * sway(p / 700.0, u_wind.x);
        vec2 fc = p / 200.0, fi = floor(fc), ff = fract(fc);
        fc = fi + ff * ff * (3.0 - 2.0 * ff) + 0.5;              // the corners blended smoothly, by the filter
        vec2 fs = vec2(4.0 * FIELD.x, FIELD.y);
        vec4 rustle = texture2D(u_field, fc / fs);
        float gust = 2.0 * texture2D(u_field, (fc + vec2(2.0 * FIELD.x, 0.0)) / fs).r * u_flutter; // how hard the leaves here tremble
        vec2 twig = m * ((rustle.xz * 65280.0 + rustle.yw * 255.0) / 512.0 - 64.0);
    \(bare ? swingSource : "")
        vec2 q = q0 - (twig + crowns) / STAND;
    \(pieces("A", at: "q", of: "rb"))
        vec3 sky = texture2D(u_sky, uv).rgb;
        sky = sky * sky * 4.0;
        vec4 c = texture2D(u_canopy, q0 - (twig + crowns + gust * offA) / STAND);
        vec3 canopy = c.rgb * c.rgb * 2.0 * (1.0 + gust * lightA);
        float a = c.a;
        // the nearest leaves, in front of the wood, on twigs of their own: nearly as free beside a limb as away from
        // it, so a spray slides over the limb whole (held back there, it stretched like rubber)
        float mn = 0.8 + 0.2 * m;
        vec2 gc = p / 400.0, gi = floor(gc), gf = fract(gc);     // their corners twice as far apart
        vec4 nr = texture2D(u_field, (gi + gf * gf * (3.0 - 2.0 * gf) + 0.5 + vec2(FIELD.x, 0.0)) / fs);
        vec2 twigN = mn * ((nr.xz * 65280.0 + nr.yw * 255.0) / 512.0 - 64.0);
        vec2 qn = q0 - (twigN + crowns) / STAND;
    \(pieces("B", at: "qn", of: "ga"))
        vec4 n = texture2D(u_near, q0 - (twigN + crowns + gust * offB) / STAND);
        canopy = n.rgb * n.rgb * 2.0 * (1.0 + gust * lightB) + canopy * (1.0 - n.a);
        a = n.a + a * (1.0 - n.a);
    """ }

    /// The bare branches' swing, for `motionSource`.
    private static let swingSource = """
        vec2 block = floor(q0 * IDS / 2.0) + 0.5;                // unsmoothed: a branch ends where the next begins
        vec3 pv = floor(texture2D(u_pivot, block / PIVOTS).rgb * 255.0 + 0.5);
        // from its pivot to here, px: to the block's middle as baked, and on to this point of it
        vec2 arm = vec2(pv.r * 16.0 + floor(pv.g / 16.0), mod(pv.g, 16.0) * 256.0 + pv.b) / 4.0 - 512.0;
        arm = dot(arm, arm) > 0.0 ? arm + q0 * IDS - block * 2.0 : arm;
        // turned by the wind's push where its pivot is, and by its own sway, from corners a third as far apart (the
        // field folded back on itself), so neighbours part
        vec2 rc = (p - arm) / 200.0, ri = floor(rc), rf = fract(rc);
        vec4 push = texture2D(u_field, (ri + rf * rf * (3.0 - 2.0 * rf) + 0.5 + vec2(3.0 * FIELD.x, 0.0)) / fs);
        vec2 fold = FIELD - 1.0, sc = fold - abs(mod(rc * 3.0, 2.0 * fold) - fold), si = floor(sc), sf = fract(sc);
        vec4 own = texture2D(u_field, (si + sf * sf * (3.0 - 2.0 * sf) + 0.5 + vec2(3.0 * FIELD.x, 0.0)) / fs);
        float turn = ((push.x * 65280.0 + push.y * 255.0 + own.z * 65280.0 + own.w * 255.0) / 512.0 - 128.0) / 100.0;
        // as a body as far as 250 px out, and beyond that no further for being longer
        vec2 swing = turn * min(1.0, 250.0 / max(length(arm), 1.0)) * vec2(-arm.y, arm.x);
        // and never as far as the next branch: it comes to rest within a third of its room, however hard it is
        // pushed (all of it, and the picture between the two was squeezed to a smear)
        float give = texture2D(u_pivot, q0 * IDS / (2.0 * PIVOTS)).a * 63.75 * 0.35;
        twig = mix(twig, swing * give / sqrt(give * give + dot(swing, swing) + 0.0001), u_bare);
    """

    /// The shader's lines for a leaf as a piece of its own: whose leaf is at the point `at` of a picture (its id and
    /// its spray's in channels `of` of `CanopyBake.ids`), and from `Motion.own` how far that leaf is from its place
    /// in the breeze (`off`, px: its own tremble and its spray's swing) and its light (`light`), each named with `x`
    /// after it. Read for the four pixels of ids round the point and blended as a linear filter would,
    /// since ids can't be: a leaf's inside then moves as one piece and its edge is bent into its neighbour's over a
    /// pixel, not cut, which showed as ragged edges.
    private static func pieces(_ x: String, at: String, of: String) -> String {
        let taps = [("00", "0.5, 0.5"), ("10", "1.5, 0.5"), ("01", "0.5, 1.5"), ("11", "1.5, 1.5")].map { tap, corner in """
                vec2 e\(tap)\(x) = texture2D(u_ids, (i\(x) + vec2(\(corner))) / IDS).\(of) * 255.0 + 0.5;
                vec4 l\(tap)\(x) = texture2D(u_own, vec2(e\(tap)\(x).x / 512.0, 0.5)), s\(tap)\(x) = texture2D(u_own, vec2((e\(tap)\(x).y + 256.0) / 512.0, 0.5));
            """ }.joined(separator: "\n")
        return """
                vec2 c\(x) = \(at) * IDS - 0.5, i\(x) = floor(c\(x)), w\(x) = c\(x) - i\(x);
            \(taps)
                vec4 l\(x) = mix(mix(l00\(x), l10\(x), w\(x).x), mix(l01\(x), l11\(x), w\(x).x), w\(x).y);
                vec4 s\(x) = mix(mix(s00\(x), s10\(x), w\(x).x), mix(s01\(x), s11\(x), w\(x).x), w\(x).y);
                vec2 off\(x) = ((l\(x).xy + s\(x).xy) * 255.0 - 256.0) / 32.0;
                float light\(x) = (l\(x).z * 255.0 - 128.0) / 127.0;
            """
    }

    /// The crowns' sway as bodies in a strong wind (`sway`), besides the rustle (`Motion.field`): a grid of 700 px
    /// cells whose corners move on their own and blend smoothly between, a sine on each axis at 0.15-0.3 Hz, on the
    /// clock wrapped hourly with every frequency a whole number of cycles an hour, so the wrap can't be seen.
    private static let rustleSource = """
        vec2 swayAt(vec2 i, float now) {
            vec4 h = hash42(i + 91.0);
            return sin(6.2831853 * (fract(floor((0.15 + 0.15 * h.xy) * 3600.0) / 3600.0 * now) + h.zw));
        }
        vec2 sway(vec2 c, float now) {
            vec2 i = floor(c), f = fract(c);
            f = f * f * (3.0 - 2.0 * f);
            return mix(mix(swayAt(i, now), swayAt(i + vec2(1.0, 0.0), now), f.x), mix(swayAt(i + vec2(0.0, 1.0), now), swayAt(i + vec2(1.0, 1.0), now), f.x), f.y);
        }

    """

    /// The night's part of the shader: the Milky Way and the stars added to the sky in the gaps.
    private static let nightSource = """
        // the Milky Way, Night Sky's photograph with its own stars taken out, as it shows with the Sun well down
        // (the least of four reads round the pixel, which takes out the few bright stars the photograph keeps:
        // drawn beside ours, a tenth of a degree off, they looked like tails)
        vec3 g = u_toPhoto * d;
        vec2 at = vec2(0.5 - atan(g.y, g.x) / 6.2831853, 0.5 + asin(clamp(g.z, -1.0, 1.0)) / 3.1415927);
        vec2 e = vec2(2.5 / 6000.0, 2.5 / 3000.0);
        vec3 photo = min(min(texture2D(u_photo, at + e).rgb, texture2D(u_photo, at - e).rgb),
                         min(texture2D(u_photo, at + vec2(e.x, -e.y)).rgb, texture2D(u_photo, at - vec2(e.x, -e.y)).rgb));
        vec3 shine = (1.0 - exp(-1.5 * max(photo - 0.05, 0.0))) * MILKY * u_night;
        // the stars: any near enough to light this pixel is in one of the two cells nearest it in each of the two
        // rows nearest it, a quarter of a degree round it (`room`, in points); each drawn round on the screen
        // where its own direction lands
        float room = 0.0043 * SCALE;
        vec3 s = u_toStars * d;
        float round = atan(s.x, s.z) / 6.2831853 + 0.5;
        float row = (asin(clamp(s.y, -1.0, 1.0)) / 3.1415927 + 0.5) * 360.0;
        for (int k = 0; k < 4; k++) {
            float r = clamp(floor(row - 0.5) + floor(float(k) / 2.0), 0.0, 359.0);
            float across = max(floor(719.5 * cos(min(abs(r - 179.5) + 0.5, 180.0) * 0.0087266463)), 1.0);
            float cell = mod(floor(round * across - 0.5) + mod(float(k), 2.0), across);
            vec4 star = texture2D(u_stars, (vec2(cell, r) + 0.5) / vec2(720.0, 360.0));
            if (star.b > 0.0) {
                float lon = ((cell + (star.r * 255.0 + 0.5) / 256.0) / across - 0.5) * 6.2831853;
                float lat = ((r + (star.g * 255.0 + 0.5) / 256.0) / 360.0 - 0.5) * 3.1415927;
                vec3 w = vec3(cos(lat) * sin(lon), sin(lat), cos(lat) * cos(lon)) * u_toStars;
                float off = length(w.xy / w.z - t) * SCALE;               // points on the screen
                float m = 7.0 - (star.b * 255.0 - 1.0) / 254.0 * 8.5;    // its magnitude
                float bv = star.a * 2.4 - 0.4;
                vec3 hue = mix(mix(vec3(0.72, 0.8, 1.0), vec3(1.0, 0.97, 0.92), smoothstep(-0.2, 0.5, bv)),
                               vec3(1.0, 0.8, 0.6), smoothstep(0.6, 1.6, bv));
                float size = clamp(1.0 - 0.1 * m, 0.45, 1.0);
                float h = fract(star.r * 13.7 + star.g * 7.3);
                float twinkle = 0.8 + 0.2 * sin(mod(u_now, 3600.0) * (1.0 + 3.0 * h) + h * 50.0); // hourly: a jump in a twinkle can't be seen
                float halo = 0.25 * smoothstep(3.5, 0.0, m) * exp(-off / 1.3);
                shine += hue * clamp(1.15 - 0.13 * m, 0.15, 0.75) * (exp(-off * off / (2.0 * size * size)) + halo)
                    * smoothstep(room, 0.67 * room, off) * twinkle * u_night;
            }
        }
        vec3 v = min(shine, 0.97);
        gap += -log(1.0 - v * v);                      // so that it shows at about `shine` once tone-mapped
    """
}

extension Canopy {
    typealias V3 = SIMD3<Double>

    /// The lens: a pinhole straight up, 90° across the long side, head to the north (screen right is west). For a
    /// portrait screen the stand is turned a quarter, so its long side runs up the screen.
    struct Camera: Sendable {
        var tan: SIMD2<Double>, extent: SIMD2<Double>, portrait: Bool
        /// Points on the screen to a unit of tan.
        var scale: Double
        /// The rustle's corners across and up the stand (`Motion.field`), one every 200 px, and one past each end.
        var field: (x: Int, y: Int) { (Int(stand.perTan * 2 * extent.x / 200) + 2, Int(stand.perTan * 2 * extent.y / 200) + 2) }
        init(size: CGSize) {
            portrait = size.height > size.width
            let long = Double(max(size.width, size.height))
            tan = [Double(size.width) / long, Double(size.height) / long]
            extent = portrait ? [stand.extent.y, stand.extent.x] : stand.extent
            scale = long / 2
        }
        /// The direction (east, north, up) through a point of the screen, 0…1 each way, y up.
        func ray(_ u: Double, _ v: Double) -> V3 { normalize(V3(-(u * 2 - 1) * tan.x, (v * 2 - 1) * tan.y, 1)) }

        /// The lens as the shader takes it, and how bright the Milky Way is drawn.
        var defines: String {
            """
            #define TAN vec2(\(tan.x), \(tan.y))
            #define EXTENT vec2(\(extent.x), \(extent.y))
            #define SCALE \(scale)
            #define STAND vec2(\(stand.perTan * 2 * extent.x), \(stand.perTan * 2 * extent.y))
            #define FIELD vec2(\(field.x).0, \(field.y).0)
            #define IDS vec2(\(Int(stand.perTan * 2 * extent.x)).0, \(Int(stand.perTan * 2 * extent.y)).0)
            #define PIVOTS vec2(\(Int(stand.perTan * 2 * extent.x) / 2).0, \(Int(stand.perTan * 2 * extent.y) / 2).0)
            #define MILKY 0.5

            """
        }
    }

    /// The light at one moment: the sky as a small picture (stored as sqrt(v / 4), 128 × 96), and the Sun's light and
    /// the zenith's, all times the exposure, which holds the zenith's brightest channel at about 175 of 255 by day and
    /// lets it go dark at night as Weather's does.
    struct Light: Sendable {
        static let width = 128, height = 96
        var sky: [UInt8], sun: V3, sunlight: V3, zenith: V3

        /// How strongly the stars show: from none with the Sun 4° down to all of them at 14.5°, as in Weather.
        var starlight: Double { simd_smoothstep(-0.07, -0.25, sun.z) }

        init(camera: Camera, date: Date, latitude: Double, longitude: Double) {
            let air = Atmosphere.shared, jd = Sky.julianDate(date)
            let sun = normalize(Sky.horizonMatrix(jd: jd, latitude: latitude, longitude: longitude) * Sky.sun(jd))
            // a floor of airglow and starlight, so a moonless night is the deep blue of Night Sky's, not black
            let glow = V3(0.06, 0.25, 1.3) * 5e-8, balance = Self.balance(sun.z)
            let zenith = air.march(h0: 0.3, dir: V3(0, 0, 1), lights: [(sun, 1)]).light, up = zenith + glow
            let luminance = dot(up, V3(0.2126, 0.7152, 0.0722)) + 2e-7
            let night = min(max((-0.03 - sun.z) / 0.17, 0), 1)
            let exposure = min(0.62 / (up.max() + 2e-7), 0.7 * pow(luminance, -0.88) * pow(0.05, -0.12) * (1 - 0.5 * night))
            var pixels = [UInt8](repeating: 255, count: Self.width * Self.height * 4)
            pixels.withUnsafeMutableBufferPointer { buffer in
                nonisolated(unsafe) let buffer = buffer // each row writes only its own pixels
                DispatchQueue.concurrentPerform(iterations: Self.height) { j in
                    for i in 0..<Self.width {
                        let d = camera.ray((Double(i) + 0.5) / Double(Self.width), (Double(j) + 0.5) / Double(Self.height))
                        let l = (air.march(h0: 0.3, dir: d, lights: [(sun, 1)]).light * balance + glow) * exposure
                        for c in 0..<3 { buffer[(j * Self.width + i) * 4 + c] = UInt8(min(sqrt(max(l[c], 0) / 4), 1) * 255) }
                    }
                }
            }
            (sky, self.sun, sunlight, self.zenith) = (pixels, sun, air.sunlight(0.3, sun.z) * balance * exposure, (zenith * balance + glow) * exposure)
        }

        /// A camera's white balance for the Sun's height `z` (its sine): none by day, and from the Sun on the horizon
        /// to 4° down, red cut to 0.16 and green to 0.7. With only three wavelengths the physical sky's zenith turns
        /// violet in the blue hour, (107, 93, 151) with the Sun 6° down, where photos show a deep blue (research-look.md
        /// §2's Blue hour, hues 208-228°). Murmuration's `evenings` met the same. Applied to the sunlit sky and the
        /// light it gives the leaves, after the exposure is set, so only the hue changes; not to the night's floor of
        /// airglow, already tuned blue.
        static func balance(_ z: Double) -> V3 { V3(1, 1, 1) + (V3(0.16, 0.7, 1) - V3(1, 1, 1)) * simd_smoothstep(0, -0.07, z) }
    }
}

extension CanopySeason {
    /// The season at `date` where you are, from white oak's calendar moved to the latitude (`Phenology`). The same
    /// order runs through it all, so the leaves that turn first fall first.
    init(date: Date, latitude: Double) {
        self.init()
        let c = Phenology.whiteOak.moved(latitude: latitude, warmer: 0), d = Phenology.day(date, latitude: latitude)
        func ramp(_ a: Double, _ b: Double) -> Double { min(max((d - a) / (b - a), 0), 1) }
        if d < 200 {
            out = ramp(c.breaks, c.full)
            size = 0.55 + 0.45 * ramp(c.breaks, c.full)
            pale = 1 - ramp(c.full - 10, c.full + 20)
        } else {
            turned = simd_smoothstep(c.onset - 6, c.peak, d)
            fallen = d < c.peak ? 0.15 * ramp(c.onset, c.peak) : d < c.half ? 0.15 + 0.35 * ramp(c.peak, c.half) : 0.5 + 0.5 * ramp(c.half, c.bare)
        }
    }
}
