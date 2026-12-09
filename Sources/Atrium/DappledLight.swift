import Accelerate
import CoreLocation
import SpriteKit

@MainActor func dappledLight(size: CGSize) -> SKScene { DappledLight(size: size) }

/// Sunlight through a tree onto a plaster wall, lit by the real Sun where you are. The tree is layers of real leaves
/// (`DappledTree`), each seen through the light's own image at its distance: a leaf near the wall casts a sharp
/// shadow, one far out a soft one, and every gap smaller than the Sun's image there is a pinhole camera, so the
/// bright spots are images of the Sun: round, 0.0093 × the gap's distance across, stretched by the angle the light
/// meets the wall, and crescents during a real eclipse. It moves as a tree does (`DappledMotion`): the wood still,
/// twigs bending from their branches, each layer and each near leaf on its own. Cloud cover and wind can come from
/// the live weather; by night, a warm streetlight or moonlight at the real phase. The wall can be plaster,
/// limewash, brick or painted siding, or an oak floor in the open or by a window.
/// Made for Light Mode; in Dark Mode the white plaster is charcoal.
final class DappledLight: SKScene, BatteryPaced, Trimmable {
    /// What the light falls on: scans from Poly Haven and ambientCG (CC0, credited in dappled-credits.tsv). The
    /// albedo is greyscale, tinted by `colour` in linear light (`dark` in Dark Mode), or with none in its own colours.
    /// Its relief is the slope across and up (`-nx`, `-ny`) and, for relief deep enough to shade itself, `depth`
    /// metres of height (`-height`). It tiles every `tile` metres. A floor lies flat, the light coming from the top
    /// of the screen.
    struct Surface {
        let name: String, albedo: String, relief: String
        var colour: SIMD3<Float>?, dark: SIMD3<Float>?
        var tile: SIMD2<Float> = [2, 2]
        var depth: Float = 0
        var floor = false
    }
    nonisolated static let surfaces = [
        // Warm white stucco; in Dark Mode the same stucco in charcoal (the colour of Poly Haven's Plastered Wall 05),
        // which Dave picked over a dim white wall, dark green or terracotta.
        Surface(name: "White plaster", albedo: "plaster-albedo", relief: "plaster", colour: [0.693, 0.658, 0.630], dark: [0.060, 0.066, 0.074]),
        Surface(name: "Terracotta limewash", albedo: "limewash-albedo", relief: "plaster", colour: [0.530, 0.201, 0.142]), // F&B Red Earth
        Surface(name: "Clay plaster", albedo: "clay-albedo", relief: "clay", colour: [0.384, 0.290, 0.220]), // the scan's own colour
        Surface(name: "Whitewashed brick", albedo: "brick-albedo", relief: "brick", depth: 0.012),
        // Lap siding: each board's lip shades a line under it, wider the higher the Sun.
        Surface(name: "Sage siding", albedo: "siding-albedo", relief: "siding", colour: [0.216, 0.339, 0.276], tile: [2, 1], depth: 0.015),
        Surface(name: "Dusty blue siding", albedo: "siding-albedo", relief: "siding", colour: [0.344, 0.459, 0.573], tile: [2, 1], depth: 0.015),
        Surface(name: "Oak floor", albedo: "oak-albedo", relief: "oak", colour: [0.592, 0.379, 0.198], tile: [1.2, 1.2], floor: true),
    ]

    nonisolated static let knobs = [
        Knob(key: "dappled.surface", label: "Surface", range: 0...Double(surfaces.count - 1), standard: 0, section: "Wall",
             format: .choice(surfaces.map(\.name))),
        Knob(key: "dappled.facing", label: "Wall faces", range: 0...8, standard: 0, section: "Wall",
             format: .choice(["Toward the Sun", "South", "South-west", "West", "North-west", "North", "North-east", "East", "South-east"])),
        Knob(key: "dappled.window", label: "Through a window", range: 0...3, standard: 0, section: "Wall",
             format: .choice(["No", "Six panes", "Arched", "Blinds"])),
        // How much of the screen's width the window's patch of light spans (Dave, 2026-11-28: at half of it the
        // views were too small, "the dappled light being like 75% or a setting variable").
        Knob(key: "dappled.windowSize", label: "Window size", range: 0.4...1, standard: 0.75, section: "Wall",
             hiddenWhen: "dappled.window", hiddenAt: 0),
        Knob(key: "dappled.tree", label: "Tree", range: 0...Double(DappledTree.kinds.count), standard: 0, section: "Tree",
             format: .choice(["A new one each launch"] + DappledTree.kinds.map(\.name))),
        // Summer unless changed: followed, the real season leaves a bare tree and no dapples for five months of the year.
        Knob(key: "dappled.season", label: "Season", range: 0...4, standard: 2, section: "Tree",
             format: .choice(["Follow the real season", "Spring", "Summer", "Autumn", "Winter"])),
        Knob(key: "dappled.cover", label: "Leaf cover", range: 0...1, standard: 0.5, section: "Tree"),
        Knob(key: "dappled.twig", label: "Leaves near the wall", range: 0...1, standard: 1, section: "Tree", format: .toggle),
        Knob(key: "dappled.passing", label: "A falling leaf or a bird now and then", range: 0...1, standard: 1, section: "Tree", format: .toggle),
        // Clear by default, so a first look on a cloudy day still shows the dapples.
        Knob(key: "dappled.weather", label: "Weather", range: 0...3, standard: 1, section: "Light",
             format: .choice(["Live where you are", "Clear", "Partly cloudy", "Overcast"])),
        Knob(key: "dappled.wind", label: "Wind", range: 0...5, standard: 0, section: "Light",
             format: .choice(["As the weather has it", "Still", "Light", "Breezy", "Windy", "Very windy"])),
        Knob(key: "dappled.time", label: "Time of day", range: 0...2, standard: 0, section: "Light",
             format: .choice(["Follow the real day and night", "Day in Light Mode, night in Dark Mode", "Hold a time"])),
        Knob(key: "dappled.holdHour", label: "Time", range: 0...24, standard: 15, section: "Light", format: .clock,
             shownWhen: "dappled.time", shownAt: 2),
        Knob(key: "dappled.night", label: "At night", range: 0...1, standard: 1, section: "Light",
             format: .choice(["Moonlight", "Streetlight"])),
        Knob(key: "dappled.previewEclipse", label: "Preview an eclipse", range: 0...1, standard: 0, section: "Preview",
             format: .toggle),
    ]
    private enum K: Int { case surface, facing, window, windowSize, tree, season, cover, twig, passing, weather, wind, time, holdHour, night, previewEclipse }
    private static func knob(_ k: K) -> Double { knobs[k.rawValue].value }
    /// The winds Settings hold, m/s (Canopy's: Beaufort 2, 3, 5 and 6), none for the weather's own and 0 for still.
    private static let winds: [Double?] = [nil, 0, 2, 4.3, 8, 12]

    typealias V = SIMD3<Double>
    /// Metres of wall across the screen, and how far the twig near the wall is from it (the tree's layers are
    /// `DappledTree.depths`). Over a floor, or indoors by a window, the tree is nearer, `floorNear` of its distances:
    /// the light meets both at a slant, and the long way through a tree 8 m off would blur every shadow away.
    private static let wallWidth = 2.4, near = 0.25, floorNear = 0.35
    /// The most the light may slant from square to a wall that faces the Sun, degrees: past it the wall leans back
    /// to keep it there. A wall stood upright meets a summer midday Sun (73° up at 40°N) at a rake that draws every
    /// shadow out into a smear, for the five hours either side of noon.
    private static let slant = 40.0
    /// How high the Sun has to be, degrees, to take over from the night's light: just clear of the horizon. The two
    /// change places over a quarter of a degree either side (a minute or two), the shade soft between them.
    private static let daybreak = 1.15
    /// The least the light that casts the shadows stands over the sky's light on the wall. The point of the
    /// wallpaper is the dappled light, so it is never left too faint to see, however true that would be: a
    /// streetlight under a bright twilight sky, a half Moon, the Sun's first red light.
    private static let least = 2.5
    /// How squarely the Sun (or the Moon) has to meet a wall to cast its shadows, as a cosine (6° off skimming it):
    /// short of that, behind a wall that faces a compass point or only grazing it, the streetlight does, by day too,
    /// and the two change places a little either side (Dave, 2026-11-28: "always some dapples").
    private static let skim = 0.11
    /// The least of the Sun's direct light that cloud lets through: under an overcast sky, and while a cloud is
    /// over the Sun on a partly cloudy day, a weak sun still casts soft dapples (Dave, the same day).
    private static let dimmest = 0.3

    private let wall = SKSpriteNode()
    let trim = TrimNode()
    /// The screen's size in points, metres to a point, and how far the colours have shifted for the night.
    private let frame2 = SKUniform(name: "u_view", vectorFloat4: .zero)
    /// The wall as the light sees it (`light()`), and each layer's place there.
    private let toLight = SKUniform(name: "u_S", vectorFloat4: [1, 0, 0, 1])
    private let shiftA = SKUniform(name: "u_shiftA", vectorFloat4: .zero), shiftB = SKUniform(name: "u_shiftB", vectorFloat4: .zero)
    private let canopy = SKUniform(name: "u_canopy", texture: nil), extra = SKUniform(name: "u_extra", texture: nil), pins = SKUniform(name: "u_pins", texture: nil)
    private let direct = SKUniform(name: "u_light", vectorFloat3: .zero), ambient = SKUniform(name: "u_amb", vectorFloat3: .zero)
    private let direction = SKUniform(name: "u_dir", vectorFloat3: [0, 0, 1])
    /// How strong the sky's shadow of the tree is, how far the tree's shade has faded in, how much cloud is over
    /// the Sun, and the Leaf cover.
    private let wind = SKUniform(name: "u_wind", vectorFloat4: .zero)
    /// The twig's base on the wall, the way it reaches, and whether it shows; its stem; and its leaves, four to a
    /// matrix: each one's node, the way it points now and how wide it shows (`leafA`, `leafC`), and its size, its
    /// cell of the atlas and how soft its edge is (`leafB`, `leafD`).
    private let twigPose = SKUniform(name: "u_twigPose", vectorFloat4: .zero), stem = SKUniform(name: "u_twig", texture: nil)
    private let leafA = SKUniform(name: "u_leafA", matrixFloat4x4: matrix_float4x4()), leafB = SKUniform(name: "u_leafB", matrixFloat4x4: matrix_float4x4())
    private let leafC = SKUniform(name: "u_leafC", matrixFloat4x4: matrix_float4x4()), leafD = SKUniform(name: "u_leafD", matrixFloat4x4: matrix_float4x4())
    private let tint = SKUniform(name: "u_wall", vectorFloat3: .zero)
    private let albedo = SKUniform(name: "u_albedo", texture: nil), relief = SKUniform(name: "u_relief", texture: nil)
    /// The surface's tile size in metres, the depth of its relief, and 1 where its albedo rides in its relief's alpha.
    private let surfaceShape = SKUniform(name: "u_surface", vectorFloat4: .zero)
    /// The window the light comes through (0 none, 1 six panes, 2 arched, 3 blinds); 1 where it lights a wall from
    /// the wall to one side, 0 a floor from the wall past the top of the screen; and half its width and its height,
    /// metres.
    private let windowShape = SKUniform(name: "u_window", vectorFloat4: .zero)
    /// What passes now and then: a falling leaf (where it is, the way it points, how wide it shows; its size, its
    /// cell of the atlas, how soft its edge and how dark its shadow) and a bird (where, its half-span as it flaps
    /// and how dark; the way it flies).
    private let passing = SKUniform(name: "u_passing", matrixFloat4x4: matrix_float4x4())

    /// The light as of the last `light()`: direct light at the wall (normal to the rays) and skylight, before
    /// clouds, and the exposure the eye has settled on.
    private var lit = (direct: V.zero, sky: V.zero, overcastSky: V.zero, exposure: 1.0)
    /// 20 fps on battery while direct light (the Sun's, the Moon's or the streetlight's) casts the leaves' shadows,
    /// whose sway moves about 42 px a second in a light breeze; 10 with none, which is now only the moment the
    /// night's light and the Sun change places.
    var batteryRate: Int? = 20 { didSet { batteryRateChanged(from: oldValue) } }
    /// With no direct light only the sky's soft shade sways, a few centimetres over metres of blur: 20 fps shows
    /// it as well as any rate, on mains power too.
    private(set) var mainsRate: Int? { didSet { if mainsRate != oldValue { NotificationCenter.default.post(name: .batteryRateChanged, object: self) } } }
    private var conditions = LiveWeather.Conditions(code: 1, cloudCover: 10, wind: 8)
    private var sinceLight = 0.0, clock = 0.0, lastUpdate: TimeInterval?
    /// Where the twig's shadow starts, as a fraction of the wall across and up from its middle, and which way it
    /// reaches (radians, 0 straight up): hanging in from the top right or top left, or reaching in from either side.
    private static let twigPlaces: [(at: SIMD2<Double>, angle: Double)] = [([0.42, 0.33], 2.55), ([-0.42, 0.33], -2.55),
                                                                         ([0.5, -0.12], 0.95), ([-0.5, -0.08], -0.95)]
    /// This scene's place for the twig, rolled when it's built (pinned by `dappled.seed`), and its base in the plane of
    /// its leaves, fixed when the surface is picked so its shadow starts there.
    private let twigPlace = { (seed: Int) in twigPlaces[seed > 0 ? seed % twigPlaces.count : .random(in: 0..<twigPlaces.count)] }(
        UserDefaults.standard.integer(forKey: "dappled.seed"))
    private var twigBase = SIMD2<Double>.zero
    private var surface = surfaces[0]
    /// The albedo's tint in linear light, over the texture's mean, and whether it's the charcoal wall of Dark Mode.
    private var wallColour = SIMD3<Float>(repeating: 1), charcoal = false
    private let dark = systemIsDark

    /// The kind of tree: Settings' pick, or this launch's own.
    private static var kind: Int {
        let pick = Int(knob(.tree).rounded())
        return pick > 0 ? min(pick, DappledTree.kinds.count) - 1 : Int(DappledShade.seed % UInt64(DappledTree.kinds.count))
    }
    /// The tree's shade as it's drawn now, with the tree it was made of; the light `light()` last asked a shade
    /// for; and how far the shade has faded in since the first landed.
    private var shade: DappledShade.Made?, asked: DappledShade.Light?, presence = 0.0
    /// Whether a shade has landed and is drawn (for the tests).
    var dressed: Bool { shade != nil }
    private let motion: DappledMotion
    /// The twig near the wall, a sprig of the tree's own kind, and how each of its leaves moves: four paces (three
    /// of a swing and one of a tremble, Hz) with their phases as it turns about its node and as it rolls.
    private var twig: Twig
    private var leafWays: [(f: SIMD4<Double>, turn: SIMD4<Double>, roll: SIMD4<Double>, rank: Double)] = []
    /// The share of the leaves the season has out (`light()`), and whether they are coming down.
    private(set) var leavesOut = 1.0, leavesFall = false
    /// Whether the Sun is up at the moment shown, how high it is (degrees), and how far the light that casts the
    /// shadows stands over the sky's on the wall (for the tests).
    private(set) var lightUp = false, sunHeight = 0.0, contrast = 0.0
    /// False for the moment two lights are changing places (the night's and the Sun's, or the streetlight's and a Sun
    /// coming round onto the wall), when the light is let fall (for the tests).
    private(set) var settled = true
    /// The window Settings pick. (Before there was one for any surface, "Oak floor by a window" was the eighth surface.)
    private static var window: Int {
        if UserDefaults.standard.object(forKey: "dappled.window") == nil, UserDefaults.standard.double(forKey: "dappled.surface") > 6.5 { return 1 }
        return Int(knob(.window).rounded())
    }
    /// Indoors the window is in the wall to this side, -1 the left: rolled with the scene.
    private let windowSide: Double
    /// A leaf falling past (since when, from where, how fast it drifts, the phases of its swing, turn and roll, its
    /// cell and size), a bird flying past, and when the next of each is due, by the scene's clock.
    private var falling: (since: Double, from: SIMD2<Double>, drift: Double, swing: Double, spin: Double, roll: Double, cell: Int, side: Double)?
    private var flying: (since: Double, from: SIMD2<Double>, to: SIMD2<Double>, takes: Double)?
    private var nextFall = 0.0, nextBird = 0.0
    private var twigWay: (f: SIMD4<Double>, phase: SIMD4<Double>) = (.zero, .zero)
    private var rng: SplitMix

    override init(size: CGSize) {
        let seed = DappledShade.seed
        rng = SplitMix(state: seed &* 31 &+ 1)
        motion = DappledMotion(half: SIMD2(Self.wallWidth / 2, Self.wallWidth / 2 * size.height / size.width), seed: seed)
        twig = Twig(kind: Self.kind, using: &rng)
        windowSide = Bool.random(using: &rng) ? 1 : -1
        (nextFall, nextBird) = (.random(in: 8...40, using: &rng), .random(in: 60...240, using: &rng))
        // (`dappled.fallAt` and `dappled.birdAt`, seconds from the scene's start, set the first of each for the tests and pictures)
        if let at = UserDefaults.standard.object(forKey: "dappled.fallAt") as? Double { nextFall = at }
        if let at = UserDefaults.standard.object(forKey: "dappled.birdAt") as? Double { nextBird = at }
        super.init(size: size)
        wall.size = size
        wall.anchorPoint = .zero
        // Nothing of the tree until its shade lands (`dress`): the wall in plain light.
        let none = SKTexture(data: Data(count: 4), size: CGSize(width: 1, height: 1))
        (canopy.textureValue, extra.textureValue, pins.textureValue) = (none, none, none)
        frame2.vectorFloat4Value = [Float(size.width), Float(size.height), Float(Self.wallWidth / size.width), 0]
        wall.shader = SKShader(source: shaderCommon + Self.shaderSource, uniforms: [
            frame2, albedo, relief, surfaceShape, canopy, extra, pins, SKUniform(name: "u_field", texture: motion.field),
            stem, SKUniform(name: "u_leaves", texture: Self.leaves), toLight, shiftA, shiftB, direct, ambient, direction, wind,
            twigPose, leafA, leafB, leafC, leafD, tint, windowShape, passing,
        ])
        trim.content.addChild(wall)
        addChild(trim)
        conditions = wanted
        grow()
        pickSurface()
        pose()
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged), name: UserDefaults.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged), name: LiveWeather.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(shadeLanded), name: DappledShade.landed, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func didMove(to view: SKView) {
        guard action(forKey: "poll") == nil else { return }
        Location.shared.start()
        run(.sequence([.wait(forDuration: 2), // give a remembered location fix a moment to land
                       .repeatForever(.sequence([.run { Self.ask() }, .wait(forDuration: 900)]))]),
            withKey: "poll")
    }

    /// Asks for the live weather while Settings' Weather follows it (pick 0). A set kind draws nothing of the report
    /// (`wanted`), and the menu stands at Clear: asking all the same was 96 requests a day for nothing, for everyone
    /// who never touched it. Asked again as Settings change, so picking Live fetches at once.
    private static func ask() {
        if Int(knob(.weather)) == 0 { LiveWeather.shared.poll() }
    }

    @objc private func settingsChanged() {
        if view != nil { Self.ask() }
        conditions = wanted
        if Self.kind != twig.kind {
            twig = Twig(kind: Self.kind, using: &rng)
            grow()
        }
        if Self.surfaces[surfaceIndex].name != surface.name { pickSurface() } else { light() }
    }

    /// Puts the twig into the shader, and rolls how each of its leaves moves.
    private func grow() {
        stem.textureValue = twig.stem
        func four(_ range: Range<Double>) -> SIMD4<Double> { SIMD4((0..<4).map { _ in Double.random(in: range, using: &rng) }) }
        leafWays = twig.leaves.map { _ in
            (SIMD4(.random(in: 0.12...0.3, using: &rng), .random(in: 0.4...0.9, using: &rng), .random(in: 1.1...1.9, using: &rng), .random(in: 2.6...5, using: &rng)),
             four(0..<2 * .pi), four(0..<2 * .pi), .random(in: 0..<1, using: &rng))
        }
        twigWay = (SIMD4(.random(in: 0.08...0.16, using: &rng), .random(in: 0.2...0.4, using: &rng), .random(in: 0.5...0.9, using: &rng), .random(in: 1...1.5, using: &rng)),
                   four(0..<2 * .pi))
    }

    /// Takes the shade `light()` last asked for, if it isn't the one drawn: at once if it's made, or `waiting`
    /// (a scene with no view, in the render tests); else when it lands. With no direct light any shade of this tree
    /// will do, since only its shadow from the sky shows.
    private func dress(waiting: Bool) {
        guard let asked, asked.key != shade?.key else { return }
        if lit.direct == .zero, let shade, shade.tree.kind == asked.kind { return }
        guard let made = DappledShade.shade(for: asked, waiting: waiting) else { return }
        (canopy.textureValue, extra.textureValue, pins.textureValue) = (made.canopy, made.extra, made.pins)
        shade = made
    }

    /// A shade has landed: take it, and set a view that is held on its frame going for the fade.
    @objc private func shadeLanded() {
        let had = shade?.key
        dress(waiting: false)
        if shade?.key != had, let view = view as? WallpaperView, view.isPaused { view.wake(for: 1.5) }
    }

    private var surfaceIndex: Int { min(max(Int(Self.knob(.surface).rounded()), 0), Self.surfaces.count - 1) }

    /// Puts the chosen surface into the shader and works out the light on it, with the twig's shadow back on screen.
    private func pickSurface() {
        surface = Self.surfaces[surfaceIndex]
        let textures = Self.textures(surface)
        albedo.textureValue = textures.albedo
        relief.textureValue = textures.relief
        surfaceShape.vectorFloat4Value = [surface.tile.x, surface.tile.y, surface.depth, surface.colour != nil ? 1 : 0]
        charcoal = dark && surface.dark != nil
        wallColour = ((charcoal ? surface.dark : nil) ?? surface.colour).map { $0 / textures.mean } ?? [1, 1, 1]
        light()
        twigBase = twigPlace.at * SIMD2(Self.wallWidth, Self.wallWidth * size.height / size.width) - shift(Self.near)
    }

    /// The live weather, or what Settings locks it to. Before the first report, a mostly clear day with a breeze.
    private var wanted: LiveWeather.Conditions {
        switch Int(Self.knob(.weather)) {
        case 1: LiveWeather.Conditions(code: 0, cloudCover: 0, wind: 8)
        case 2: LiveWeather.Conditions(code: 2, cloudCover: 45, wind: 12)
        case 3: LiveWeather.Conditions(code: 3, cloudCover: 100, wind: 12)
        default: LiveWeather.shared.latest ?? LiveWeather.Conditions(code: 1, cloudCover: 10, wind: 8)
        }
    }

    /// The moment shown: now; or by Light and Dark Mode, today's afternoon or its night; or today at the time held.
    /// `dappled.previewTime=1` with `dappled.previewHour` pins an hour for pictures, before any of those, and
    /// `dappled.date` (yyyy-MM-dd) the day, so a picture can be taken again in another season.
    private var now: Date {
        let defaults = UserDefaults.standard, format = DateFormatter()
        format.dateFormat = "yyyy-MM-dd"
        let day = Calendar.current.startOfDay(for: defaults.string(forKey: "dappled.date").flatMap(format.date(from:)) ?? Date())
        if defaults.double(forKey: "dappled.previewTime") > 0.5 {
            return day.addingTimeInterval((defaults.object(forKey: "dappled.previewHour") as? Double ?? 13) * 3600)
        }
        switch Int(Self.knob(.time).rounded()) {
        case 1: return day.addingTimeInterval(Self.sunHour(dark: dark, on: day, at: Location.shared.coordinate) * 3600)
        case 2: return day.addingTimeInterval(Self.knob(.holdHour) * 3600)
        default: return defaults.string(forKey: "dappled.date") == nil ? Date() : day.addingTimeInterval(Date().timeIntervalSince(Calendar.current.startOfDay(for: Date())))
        }
    }

    /// The hour of `day` that Light or Dark Mode shows, by the Sun there: the afternoon moment it is nearest 35° up
    /// (an hour past its highest where it never gets so high), or the night at its lowest. Found by trying every
    /// ten minutes, once a day and place.
    private static var sunHours: (key: String, hour: Double)?
    private static func sunHour(dark: Bool, on day: Date, at place: CLLocationCoordinate2D) -> Double {
        let key = "\(dark) \(day.timeIntervalSinceReferenceDate) \(Int(place.latitude * 10)) \(Int(place.longitude * 10))"
        if let sunHours, sunHours.key == key { return sunHours.hour }
        let ups = (0..<144).map { step -> Double in
            let jd = Sky.julianDate(day.addingTimeInterval(Double(step) * 600))
            return asin(normalize(Sky.horizonMatrix(jd: jd, latitude: place.latitude, longitude: place.longitude) * Sky.sun(jd)).z) * 180 / .pi
        }
        let noon = ups.indices.max { ups[$0] < ups[$1] } ?? 72
        let step = dark ? ups.indices.min { ups[$0] < ups[$1] } ?? 0
            : ups[noon] < 35 ? min(noon + 6, 143) : (noon..<144).min { abs(ups[$0] - 35) < abs(ups[$1] - 35) } ?? noon
        sunHours = (key, Double(step) / 6)
        return Double(step) / 6
    }

    // MARK: - The light

    /// The wall's frame in (east, north, up): the way it faces, and right and up as seen looking at it. Toward the Sun,
    /// it turns to face `light` (the Sun, or the Moon by moonlight), so the light falls whenever that's up, and leans
    /// back under a high one so the light never slants more than `slant` from square. Indoors, by a window, it stands
    /// upright and 50° round from the light, which comes in at a slant from the window in the wall to one side. A
    /// floor faces up, with the way the wall would face (the window's, or the light's) at the top of the screen.
    private func wallFrame(facing light: V) -> (out: V, right: V, up: V) {
        let choice = Self.knob(.facing).rounded()
        let level = SIMD2(light.x, light.y)
        let out = choice < 0.5 && length(level) > 1e-6 ? V(normalize(level).x, normalize(level).y, 0)
            : V(sin((135 + 45 * choice) * .pi / 180), cos((135 + 45 * choice) * .pi / 180), 0)
        if surface.floor { return (V(0, 0, 1), V(out.y, -out.x, 0), out) }
        if Self.window > 0, choice < 0.5 {
            let turn = windowSide * 50 * .pi / 180, round = V(out.x * cos(turn) - out.y * sin(turn), out.x * sin(turn) + out.y * cos(turn), 0)
            return (round, V(-round.y, round.x, 0), V(0, 0, 1))
        }
        let lean = choice < 0.5 ? max(asin(min(max(light.z, -1), 1)) - Self.slant * .pi / 180, 0) : 0
        return (out * cos(lean) + V(0, 0, 1) * sin(lean), V(-out.y, out.x, 0), V(0, 0, 1) * cos(lean) - out * sin(lean))
    }

    /// The light as a surface that faces it takes it: from where it is round the sky, its height squeezed into what
    /// suits the surface, which turns to it as a wall leans back. A floor: 22° up with the light on the horizon,
    /// 38° at a winter noon's 27°, 48° at a midsummer one's 73°. The real Sun skims a floor for an hour at each end
    /// of a winter day, lighting nothing (Dave's screenshot at sunrise, 2026-11-28: "basically no dappled light at
    /// all"), and a high summer one squeezes a window's patch to a strip. A wall indoors: 8° to 42°, or the
    /// window's patch stands on end. Squeezed and not held between two heights: held, a winter Sun that never
    /// clears the lower one left the patch and every shadow where they were from sunrise to sunset. A wall outdoors
    /// takes the light as it is (`wallFrame` leans it back), and so does any surface that faces a compass point.
    private func aimed(_ light: V) -> V {
        let level = SIMD2(light.x, light.y)
        guard Self.knob(.facing).rounded() < 0.5, surface.floor || Self.window > 0, light.z > -0.02, length(level) > 1e-6 else { return light }
        let (low, more, ease) = surface.floor ? (22.0, 30.0, 35.0) : (8.0, 40.0, 40.0)
        let up = max(asin(min(light.z, 1)) * 180 / .pi, 0)
        let high = (low + more * (1 - exp(-up / ease))) * .pi / 180, flat = normalize(level) * cos(high)
        return V(flat.x, flat.y, sin(high))
    }

    /// The light falling from `from` (a unit vector in the wall's frame: right, up, out), in wall metres: how far the
    /// shadow of something `depth` metres out from the wall lands from it.
    private(set) var from = V(0, 0.5, 0.87)
    private func shift(_ depth: Double) -> SIMD2<Double> { -SIMD2(from.x, from.y) * depth / max(from.z, 0.25) }

    /// Works out where the light comes from and how strong and what colour it is, from the real Sun, Moon and weather.
    /// Runs every second and on any change in Settings or the weather.
    private func light() {
        let date = now, jd = Sky.julianDate(date), here = Location.shared.coordinate
        let toHorizon = Sky.horizonMatrix(jd: jd, latitude: here.latitude, longitude: here.longitude)
        let sun = normalize(toHorizon * Sky.sun(jd))
        let moonSeen = Sky.moon(jd, latitude: here.latitude, longitude: here.longitude)
        let moon = normalize(toHorizon * moonSeen.direction)
        let air = Atmosphere.shared
        let altitude = asin(sun.z) * 180 / .pi
        // What casts the shadows: the Sun from just clear of the horizon; before that the night's light, the Moon if
        // it's asked for, up and more than a sliver, else the streetlight, which so stays on through twilight.
        let isNight = altitude < Self.daybreak, window = Self.window
        let byMoon = isNight && Self.knob(.night) < 0.5 && moon.z > 0.05 && (1 - dot(moon, sun)) / 2 > 0.1
        (lightUp, sunHeight) = (altitude > 0, altitude)
        // Below the horizon neither light shows, so turning from the Sun to the Moon there can't be seen.
        let wallFrame = self.wallFrame(facing: byMoon ? moon : sun)
        func onWall(_ v: V) -> V { V(dot(v, wallFrame.right), dot(v, wallFrame.up), dot(v, wallFrame.out)) }

        // Skylight on the wall: blue by day, fading through twilight to the glow of towns. Photos of leaf shadows on
        // walls put sunlit wall at 7–8 times the shade by day, 4 at golden hour.
        let skyDay = V(0.80, 0.88, 1.0) * 0.075 * sqrt(max(sun.z, 0) + 0.02)
        let skyDusk = V(0.72, 0.79, 1.0) * 0.0106 * exp(min(altitude, 0) / 3.2)
        var sky = (altitude > 0 ? skyDay : skyDusk) + V(0.9, 0.85, 0.8) * 3e-7
        var overcastSky = V(0.93, 0.95, 1.0) * (0.3 * pow(max(sun.z + 0.05, 0), 0.8) + 0.004 * exp(min(altitude, 0) / 3.2)) + V(1, 0.8, 0.6) * 5e-7

        // The source of direct light: the Sun by day; by night the Moon (its phase cut into each image) or a lamp.
        var toward = sun, radius = 0.2666 * .pi / 180 / (1 - 0.0167 * cos((357.53 + 0.98560028 * (jd - 2451545)) * .pi / 180))
        var strength = pow(air.sunlight(0.2, sun.z), V(repeating: 2)) // the low air is hazier than the model's, so twice the path
        var mask = SIMD4<Float>(0, 0, 0, 1)
        var term = SIMD2<Float>(1, 0), lamp = false
        /// The streetlight, warm: up to the left of a wall outdoors; through a window, from where its patch of light
        /// fills the screen as the Sun's does (45° up over a floor, in from the window's side of a wall).
        func streetlight() {
            let at: V = surface.floor ? V(-0.2, 0.7, 0.68) : window > 0 ? V(-0.72 * windowSide, 0.3, 0.6) : V(-0.55, 0.35, 0.76)
            toward = normalize(wallFrame.right * at.x + wallFrame.up * at.y + wallFrame.out * at.z)
            radius = 0.008 // a 20 cm globe 12 m away
            strength = V(1.0, 0.55, 0.2) * 0.002 // sodium orange
            (mask, term, lamp) = (SIMD4(0, 0, 0, 1), SIMD2(1, 0), true)
            sky += strength * 0.06
        }
        if !isNight {
            // The Moon over the Sun, seen from here; or a partial eclipse to preview.
            let moonRadius = asin(1737.4 / moonSeen.km)
            let (e1, e2) = basis(sun)
            var offset = SIMD2(dot(moon, e1), dot(moon, e2)) / radius
            var ratio = moonRadius / radius
            let preview = Self.knob(.previewEclipse) > 0.5
            if preview { (offset, ratio) = (SIMD2(0.55, 0.45), 1.02) }
            if (preview || dot(moon, sun) > 0.99) && length(offset) < 1 + ratio {
                mask = SIMD4(Float(offset.x), Float(offset.y), Float(ratio), 1)
                let covered = Self.overlap(1, ratio, length(offset)) / .pi
                strength *= 1 - covered
                sky *= 1 - 0.97 * covered
                overcastSky *= 1 - 0.97 * covered
            }
        } else if !byMoon {
            streetlight()
        } else {
            // Moonlight: a 2.5-millionth of sunlight at full, falling off faster than the lit fraction, and each
            // gap's image is the Moon's phase.
            let lit = (1 - dot(moon, sun)) / 2
            toward = moon
            radius = asin(1737.4 / moonSeen.km)
            strength = air.sunlight(0.2, moon.z) * 2.5e-6 * pow(lit, 2.5)
            sky += strength * 0.15
            let (e1, e2) = basis(moon)
            let toSun = SIMD2(dot(sun, e1), dot(sun, e2))
            term = SIMD2<Float>(normalize(toSun))
            mask = SIMD4(0, 0, 0, Float(-dot(sun, moon)))
        }

        var aim = lamp ? toward : aimed(toward), seen = onWall(aim)
        /// Whether the source is in front of the wall, above the horizon, and on the window's side.
        func falls() -> Bool { seen.z > 0.02 && (lamp || toward.z > -0.01) && (window == 0 || (surface.floor ? seen.y > 0.02 : abs(seen.x) > 0.05)) }
        // Where the Sun or the Moon is behind the wall or only skims it, the streetlight casts the shadows (`skim`).
        var turn = 1.0
        if !lamp {
            let square = falls() ? seen.z : 0
            turn = square < Self.skim ? smoothstep(Self.skim, Self.skim - 0.02, square) : smoothstep(Self.skim, Self.skim + 0.02, square)
            if square < Self.skim {
                streetlight()
                (aim, seen) = (toward, onWall(toward))
            }
        }
        from = seen
        let lights = falls()
        // The window is as wide as its patch of light should be on the screen, and two thirds as tall: on a floor
        // the patch is the window's own width; on a wall it is that times the light's slant along the wall to the
        // side, tan 50° where the wall faces the Sun.
        let wide = Self.knob(.windowSize) * Self.wallWidth / (surface.floor ? 1 : tan(50 * .pi / 180))
        windowShape.vectorFloat4Value = [Float(window), surface.floor ? 0 : 1, Float(wide / 2), Float(wide * 2 / 3)]
        let cosine = max(seen.z, 0)
        let fade = smoothstep(0.02, 0.12, cosine) // grazing light fades rather than stopping at an edge
        // Sunlight bounced off the ground and everything around warms the shade, most at golden hour when the sky is dim.
        if !isNight, !lamp { sky += strength * 0.05 * pow(1 - max(sun.z, 0), 3) }
        // Never too faint to see (`least`), and the night's light and the Sun change places through a soft moment.
        let weights = V(0.2126, 0.7152, 0.0722), cast = dot(strength * cosine, weights), shade = dot(sky, weights)
        if lights, cast > 0 { strength *= max(1, Self.least * shade / cast) }
        let cross = turn * (isNight ? smoothstep(Self.daybreak, Self.daybreak - 0.25, altitude) : smoothstep(Self.daybreak, Self.daybreak + 0.25, altitude))
        strength *= cross
        settled = cross > 0.999
        lit = (lights ? strength * fade : .zero, sky, overcastSky, 1)
        contrast = shade > 0 ? dot(lit.direct * cosine, weights) / shade : 0
        let shadowless = lit.direct == .zero
        (batteryRate, mainsRate) = (shadowless ? 10 : 20, shadowless ? 20 : nil)

        // The wall as the light sees it: across and up the plane square to the rays, where the tree's silhouette is
        // its own size and the light's image round, so on the wall both stretch with the slant; and each layer's
        // place there, which slides as the light moves, the far layers most.
        let (e1, e2) = basis(aim)
        toLight.vectorFloat4Value = SIMD4<Float>([dot(wallFrame.right, e1), dot(wallFrame.up, e1), dot(wallFrame.right, e2), dot(wallFrame.up, e2)].map(Float.init))
        let slide = SIMD2(dot(wallFrame.out, e1), dot(wallFrame.out, e2))
        let depths = DappledTree.depths.map { $0 * (surface.floor || window > 0 ? Self.floorNear : 1) }, at = depths.map { slide * $0 }
        shiftA.vectorFloat4Value = SIMD4<Float>(Float(at[0].x), Float(at[0].y), Float(at[1].x), Float(at[1].y))
        shiftB.vectorFloat4Value = SIMD4<Float>(Float(at[2].x), Float(at[2].y), Float(at[3].x), Float(at[3].y))
        // The light's image at each layer, in the tree's texels: its angular radius times the way to the wall. Held
        // to 22 texels (6 cm) where a slanting light would make it wider.
        let texel = Double(DappledTree.texels) / DappledTree.metres
        // The leaves the season has out: all of an evergreen's and of summer's; the real season's by a white oak's
        // calendar where you are (`Phenology`), from its buds' breaking to full size and from its colour's start to bare.
        let sort = DappledTree.kinds[Self.kind], season = Int(Self.knob(.season).rounded())
        let calendar = Phenology.whiteOak.moved(latitude: here.latitude, warmer: 0), dayOfYear = Phenology.day(date, latitude: here.latitude)
        let coming = dayOfYear > 200 ? 0.15 * smoothstep(calendar.onset, calendar.peak, dayOfYear) + 0.85 * smoothstep(calendar.peak, calendar.bare, dayOfYear) : 0
        leavesOut = sort.evergreen ? 1 : [dayOfYear > 200 ? 1 - coming : smoothstep(calendar.breaks, calendar.full, dayOfYear), 0.6, 1, 0.5, 0][min(max(season, 0), 4)]
        leavesFall = !sort.evergreen && (season == 3 || (season == 0 && coming > 0.02 && coming < 0.98))
        asked = DappledShade.Light(kind: Self.kind, leaves: DappledTree.share(Self.knob(.cover)) * leavesOut, radii: depths.map { min($0 / max(cosine, 0.25) * radius * texel, 22) },
                                   mask: mask, term: term)
        direction.vectorFloat3Value = SIMD3<Float>(seen)
        frame2.vectorFloat4Value.w = Float(smoothstep(-3, -10, altitude) * (lamp ? 0.3 : 1)) // lamplight stays warm

        // The eye adapts: the wall's brightness follows the light only as its 0.18th power, and dims further at night.
        let cloudy = conditions.sunshine == .overcast
        let scene = (cloudy ? overcastSky + lit.direct * cosine * 0.5 * Self.dimmest : sky + lit.direct * cosine * 0.5)
        let luminance = max(dot(scene, V(0.2126, 0.7152, 0.0722)), 1e-9)
        // Lamplight is bright for its size, so the eye stays dimmer; but not on the charcoal wall, where that left
        // the lamp's patch too dark to see.
        let streetlight = lamp && !charcoal ? 0.25 : 0.0
        lit.exposure = 1.8 * pow(luminance / 0.33, -0.82) / 0.33 * (1 - (0.5 + streetlight) * smoothstep(-3, -10, altitude))
        // A charcoal wall would go black by night, so in Dark Mode the glow of the sky is five times as strong on it.
        if charcoal {
            let glow = 1 + 4 * smoothstep(-3, -10, altitude)
            (lit.sky, lit.overcastSky) = (lit.sky * glow, lit.overcastSky * glow)
        }
        tint.vectorFloat3Value = wallColour
    }

    /// Two unit vectors square to `v` and to each other, the first level, for measuring offsets in the sky around it.
    private func basis(_ v: V) -> (V, V) {
        let e1 = normalize(cross(V(0, 0, 1), v) + V(1e-9, 0, 0))
        return (e1, cross(v, e1))
    }

    /// The area two circles of radius `a` and `b` share, their centres `d` apart.
    private static func overlap(_ a: Double, _ b: Double, _ d: Double) -> Double {
        if d >= a + b { return 0 }
        if d <= abs(a - b) { return .pi * min(a, b) * min(a, b) }
        let x = (d * d + a * a - b * b) / (2 * d), y = sqrt(max(a * a - x * x, 0))
        return a * a * acos(x / a) + b * b * acos((d - x) / b) - d * y
    }

    // MARK: - Motion

    override func update(_ currentTime: TimeInterval) {
        let dt = frameTime(currentTime, &lastUpdate)
        clock += dt
        sinceLight += dt
        if sinceLight >= 1 { sinceLight = 0; light() }
        dress(waiting: view == nil)
        if shade != nil { presence = view == nil ? 1 : min(presence + dt / 1.2, 1) }
        pose()
    }

    /// Sets what changes every frame: the clouds over the Sun, the tree's motion, and the twig and its leaves.
    private func pose() {
        // Clouds: on a partly cloudy day the Sun goes in and out, softening the dapples into diffuse light as a cloud
        // thickens over it, for as much of the time as the sky is covered.
        let sunny: Double
        switch conditions.sunshine {
        case .clear: sunny = 1
        case .overcast: sunny = Self.dimmest
        case .partlyCloudy: sunny = max(smoothstep(conditions.cloudCover / 100 - 0.12, conditions.cloudCover / 100 + 0.12, Self.slowNoise(clock / 70)), Self.dimmest)
        }
        let sky = lit.sky * sunny + lit.overcastSky * (1 - sunny)
        direct.vectorFloat3Value = SIMD3<Float>(lit.direct * sunny * lit.exposure)
        ambient.vectorFloat3Value = SIMD3<Float>(sky * lit.exposure)
        // The sky's shadow of the tree is all there is to see with no direct light; under it, a quarter as strong,
        // or its soft edge shows as a band across the leaves' own shade.
        let skyShade = lit.direct == .zero ? 1 : 1 - 0.75 * sunny
        wind.vectorFloat4Value = SIMD4<Float>(Float(skyShade), Float(presence * presence * (3 - 2 * presence)), Float(1 - sunny),
                                              Float(Self.knob(.cover) * (0.3 + 0.7 * leavesOut)))

        // The wind, m/s, never quite still; each layer's reach in a light breeze, the further up the tree the more;
        // and a leaf's own flutter, which a slow frame rate can't show.
        let held = Self.winds[min(max(Int(Self.knob(.wind).rounded()), 0), Self.winds.count - 1)], sway = held == 0 ? 0.0 : 1.0
        let mean = min(max(held ?? conditions.wind / 3.6, DappledMotion.calm), DappledMotion.gale)
        let quick = smoothstep(12, 30, Double(view?.preferredFramesPerSecond ?? 60))
        motion.set(time: clock, mean: mean, reaches: [1, 1.3, 1.6, 1.9].map { min($0 * 0.011 * sway, 0.05) }, flutter: 0.0025 * sway * quick)

        // The twig turns about its base, and each of its leaves about its own node, rolling as it goes, so its
        // shadow swings, narrows and widens on its own: three slow paces and a tremble that comes with the wind.
        let spot = twigPlace.at * SIMD2(Self.wallWidth, Self.wallWidth * size.height / size.width)
        let u = mean * motion.gust(clock, at: spot, mean: mean)
        let reach = DappledMotion.reach(u) * sway, flutter = DappledMotion.flutter(u) * sway * quick
        func sum(_ f: SIMD4<Double>, _ phase: SIMD4<Double>, _ amp: SIMD4<Double>) -> Double {
            (0..<4).reduce(0) { $0 + amp[$1] * sin(2 * .pi * f[$1] * clock + phase[$1]) }
        }
        let angle = twigPlace.angle + 0.012 * reach * sum(twigWay.f, twigWay.phase, SIMD4(1, 0.62, 0.4, 0.3))
        let base = twigBase + shift(Self.near)
        twigPose.vectorFloat4Value = SIMD4<Float>(Float(base.x), Float(base.y), Float(angle), Float(Self.knob(.twig)))
        var (a, b) = ([SIMD4<Float>](repeating: .zero, count: 8), [SIMD4<Float>](repeating: .zero, count: 8))
        for (k, leaf) in twig.leaves.enumerated().prefix(8) {
            let way = leafWays[k], swing = 0.07 * reach, tremble = 0.035 * flutter
            let turn = sum(way.f, way.turn, SIMD4(0.75 * swing, 0.5 * swing, 0.3 * swing, tremble))
            let roll = min(max(1 + 2.2 * sum(way.f, way.roll, SIMD4(0.7 * swing, 0.5 * swing, 0.4 * swing, 1.2 * tremble)), 0.45), 1.25)
            a[k] = SIMD4(Float(leaf.node.x), Float(leaf.node.y), Float(leaf.angle - .pi / 2 + turn), Float(leaf.squash * leaf.side * roll))
            b[k] = SIMD4(way.rank < leavesOut ? Float(leaf.side) : 0, Float(leaf.cell), Float(leaf.soft), 0) // (a side of 0 is no leaf)
        }
        leafA.matrixFloat4x4Value = matrix_float4x4(columns: (a[0], a[1], a[2], a[3]))
        leafB.matrixFloat4x4Value = matrix_float4x4(columns: (b[0], b[1], b[2], b[3]))
        leafC.matrixFloat4x4Value = matrix_float4x4(columns: (a[4], a[5], a[6], a[7]))
        leafD.matrixFloat4x4Value = matrix_float4x4(columns: (b[4], b[5], b[6], b[7]))

        // Now and then, while direct light casts shadows and the air moves: a leaf comes down past the wall, half a
        // metre a second with a falling leaf's swing, turning and rolling, its shadow soft for being well off the
        // wall (every few seconds while the season's leaves fall, every minute or two otherwise); and, a few
        // minutes apart, a bird crosses in about a second, a soft blot with a wingbeat.
        var past = [SIMD4<Float>](repeating: .zero, count: 4)
        let half = SIMD2(Self.wallWidth / 2, Self.wallWidth / 2 * size.height / size.width), sort = DappledTree.kinds[twig.kind]
        let shadows = Self.knob(.passing) > 0.5 && lit.direct != .zero && sunny > 0.5 && sway > 0
        if falling == nil, shadows, clock > nextFall, leavesOut > 0.05, sort.habit == .broadleaf || sort.habit == .fans {
            let long = (sort.leaf.lowerBound + sort.leaf.upperBound) / 2 * 1.15
            falling = (clock, SIMD2(.random(in: -half.x...half.x, using: &rng), half.y + 0.25), mean * .random(in: 0.03...0.1, using: &rng) * (motion.downwind.x < 0 ? -1 : 1),
                       .random(in: 0..<2 * .pi, using: &rng), .random(in: 0.5...1.2, using: &rng) * (Bool.random(using: &rng) ? 1 : -1),
                       .random(in: 2...4, using: &rng), sort.cells.randomElement(using: &rng)!, long * 256 / 240)
        }
        if let leaf = falling {
            let t = clock - leaf.since, at = leaf.from + SIMD2(leaf.drift * t + 0.12 * sin(2 * .pi * 0.4 * t + leaf.swing), -0.45 * t)
            if at.y < -half.y - 0.3 {
                falling = nil
                nextFall = clock + (leavesFall ? .random(in: 5...14, using: &rng) : .random(in: 50...140, using: &rng))
            } else {
                past[0] = SIMD4(Float(at.x), Float(at.y), Float(leaf.spin * t + leaf.swing), Float(leaf.side * (0.3 + 0.7 * abs(cos(leaf.roll * t)))))
                past[1] = SIMD4(Float(leaf.side), Float(leaf.cell), 0.38, Float(0.9 * min(t / 0.4, 1)))
            }
        }
        if flying == nil, shadows, quick > 0.5, clock > nextBird {
            let side: Double = Bool.random(using: &rng) ? 1 : -1
            flying = (clock, SIMD2(-side * (half.x + 0.3), .random(in: -half.y...half.y, using: &rng)),
                      SIMD2(side * (half.x + 0.3), .random(in: -half.y...half.y, using: &rng)), .random(in: 0.7...1.1, using: &rng))
        }
        if let bird = flying {
            let t = (clock - bird.since) / bird.takes
            if t >= 1 {
                flying = nil
                nextBird = clock + .random(in: 150...420, using: &rng)
            } else {
                let at = bird.from + (bird.to - bird.from) * t + SIMD2(0, 0.15 * sin(.pi * t)), way = normalize(bird.to - bird.from)
                past[2] = SIMD4(Float(at.x), Float(at.y), Float(0.13 * (0.5 + 0.5 * abs(sin(2 * .pi * 9 * (clock - bird.since))))), 0.6)
                past[3] = SIMD4(Float(way.x), Float(way.y), 0, 0)
            }
        }
        passing.matrixFloat4x4Value = matrix_float4x4(columns: (past[0], past[1], past[2], past[3]))
    }

    /// Smooth value noise over time, 0…1.
    private static func slowNoise(_ t: Double) -> Double {
        func hash(_ i: Double) -> Double { let s = sin(i * 127.1 + 311.7) * 43758.5453; return s - s.rounded(.down) }
        let i = t.rounded(.down), f = t - i, u = f * f * (3 - 2 * f)
        return hash(i) * (1 - u) + hash(i + 1) * u
    }

    // MARK: - Textures

    /// The last surface's textures, shared by every display and the Settings preview while any shows them; only one
    /// surface's at a time, since each is 32 MB, and let go with the last scene.
    private static var loaded: (key: String, mean: Float)?
    private static weak var loadedAlbedo: SKTexture?, loadedRelief: SKTexture?

    /// A surface's albedo, and its relief packed as slope across in red, slope up in green and height in blue, from
    /// greyscale HEICs (a colour HEIC's chroma subsampling ruins packed channels); and the albedo's mean in linear
    /// light, which the tint is divided by. A surface with a tint has a grey albedo, which rides in the relief's
    /// alpha: the two are then one texture.
    static func textures(_ surface: Surface) -> (albedo: SKTexture, relief: SKTexture, mean: Float) {
        let key = surface.albedo + "+" + surface.relief
        if let loaded, loaded.key == key, let albedo = loadedAlbedo, let relief = loadedRelief { return (albedo, relief, loaded.mean) }
        func image(_ name: String) -> CGImage? {
            NSImage(contentsOf: resource("dappled-\(name).heic"))?.cgImage(forProposedRect: nil, context: nil, hints: nil)
        }
        let colour = image(surface.albedo)
        let (w, h) = (colour?.width ?? 1, colour?.height ?? 1)
        /// Draws `image` into 8-bit pixels, four to a pixel in colour or one in grey.
        func pixels(_ image: CGImage?, colour: Bool) -> [UInt8] {
            var bytes = [UInt8](repeating: 128, count: w * h * (colour ? 4 : 1))
            guard let image else { return bytes }
            bytes.withUnsafeMutableBytes { buffer in
                CGContext(data: buffer.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * (colour ? 4 : 1),
                          space: colour ? CGColorSpaceCreateDeviceRGB() : CGColorSpaceCreateDeviceGray(),
                          bitmapInfo: colour ? CGImageAlphaInfo.noneSkipLast.rawValue : CGImageAlphaInfo.none.rawValue)!
                    .draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
            }
            return bytes
        }
        func texture(_ bytes: [UInt8]) -> SKTexture {
            var bytes = bytes
            return SKTexture(cgImage: CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                                space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!.makeImage()!)
        }

        let albedo = pixels(colour, colour: true)
        let linear = (0..<256).map { pow(Double($0) / 255, 2.2) }
        var sum = 0.0
        for i in stride(from: 0, to: albedo.count, by: 4) {
            sum += 0.2126 * linear[Int(albedo[i])] + 0.7152 * linear[Int(albedo[i + 1])] + 0.0722 * linear[Int(albedo[i + 2])]
        }
        var relief = [UInt8](repeating: 255, count: w * h * 4)
        let maps = ["nx", "ny"] + (surface.depth > 0 ? ["height"] : [])
        for (channel, map) in maps.enumerated() {
            let plane = pixels(image(surface.relief + "-" + map), colour: false)
            for i in 0..<w * h { relief[i * 4 + channel] = plane[i] }
        }
        let mean = Float(sum / Double(w * h))
        let result: (albedo: SKTexture, relief: SKTexture, mean: Float)
        if surface.colour != nil {
            // A grey albedo rides in the relief's alpha: one texture of 16 MB where two were 32. Bottom row first,
            // as SKTexture(data:) wants it (made through a CGImage it would lose its alpha).
            var packed = [UInt8](repeating: 0, count: w * h * 4)
            for y in 0..<h {
                for x in 0..<w {
                    let (i, o) = ((y * w + x) * 4, ((h - 1 - y) * w + x) * 4)
                    (packed[o], packed[o + 1], packed[o + 2], packed[o + 3]) = (relief[i], relief[i + 1], relief[i + 2], albedo[i])
                }
            }
            let both = SKTexture(data: Data(packed), size: CGSize(width: w, height: h))
            both.filteringMode = .linear
            result = (both, both, mean)
        } else {
            result = (texture(albedo), texture(relief), mean)
        }
        (loaded, loadedAlbedo, loadedRelief) = ((key, result.mean), result.albedo, result.relief)
        return result
    }

    /// The leaves' atlas (`DappledTree.atlas`: the scans and the drawn leaves, 4 cells by 8), a little soft, so each
    /// leaf of the twig can have an edge as sharp as its distance from the wall makes it: the shader takes the
    /// picture's middle grey as the leaf's edge, and how fast it passes through it as how sharp.
    private static var leaves: SKTexture {
        sharedTexture("dappled-leaves-soft") {
            let (w, h) = (1024, 2048)
            var bytes = [UInt8](repeating: 0, count: w * h), soft = bytes
            let context = CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w, space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: CGImageAlphaInfo.none.rawValue)!
            if let atlas = DappledTree.atlas() { context.draw(atlas, in: CGRect(x: 0, y: 0, width: w, height: h)) }
            for _ in 0..<2 {
                bytes.withUnsafeMutableBytes { from in
                    soft.withUnsafeMutableBytes { to in
                        var a = vImage_Buffer(data: from.baseAddress, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w)
                        var b = vImage_Buffer(data: to.baseAddress, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w)
                        vImageBoxConvolve_Planar8(&a, &b, nil, 0, 0, 7, 7, 0, vImage_Flags(kvImageEdgeExtend))
                    }
                }
                swap(&bytes, &soft)
            }
            let texture = SKTexture(cgImage: CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                                       space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!.makeImage()!)
            texture.filteringMode = .linear
            return texture
        }
    }

    /// The twig near the wall, a sprig of the tree's own kind: a gently bowed stem growing up from the middle of the
    /// bottom edge of a square 0.9 m across, tapering, and its leaves, each placed by the shader so each can move as
    /// a piece: maple's in two opposite pairs, oak's five crowding toward the tip, beech's and birch's alternate and
    /// smaller with one at the tip, a Japanese maple's in three pairs, bamboo's a fan at the tip, a palm's the end of
    /// a frond, a monstera's two big leaves. They're shade leaves, low in the tree and bigger than the crown's.
    struct Twig {
        /// A leaf: where its stem's end is, the way it points, the side of its square of the atlas in metres, how
        /// much narrower it shows for tilting out of the wall's plane, its cell of the atlas, and how soft its edge
        /// is (the nearer the wall, the sharper).
        struct Leaf { var node: SIMD2<Double>, angle: Double, side: Double, squash: Double, cell: Int, soft: Double }
        static let span = 0.9
        let kind: Int, stem: SKTexture, leaves: [Leaf]

        /// The stem's course (its base, the point it bows toward and its tip) and the leaves on it.
        static func lay(kind: Int, using rng: inout SplitMix) -> (stem: (base: CGPoint, bend: CGPoint, tip: CGPoint), leaves: [Leaf]) {
            let length = [0.38, 0.33, 0.45, 0.44, 0.38, 0.36, 0.42, 0.3][kind] * .random(in: 0.9...1.1, using: &rng), lean = Double.random(in: -0.25...0.25, using: &rng)
            let base = CGPoint(x: span / 2, y: 0.01), tip = CGPoint(x: span / 2 + sin(lean) * length, y: 0.01 + cos(lean) * length)
            let bend = CGPoint(x: (base.x + tip.x) / 2 + .random(in: -0.08...0.08, using: &rng), y: (base.y + tip.y) / 2)
            // Where each leaf is along the stem, its turn toward the tip, and its length.
            var placed: [(t: Double, turn: Double, length: Double)] = []
            switch kind {
            case 0:
                for (t, turn) in [(0.5, 0.75), (1.0, 0.45)] {
                    for side in [-1.0, 1.0] { placed.append((t, side * (turn + .random(in: -0.15...0.15, using: &rng)), .random(in: 0.2...0.25, using: &rng))) }
                }
            case 1:
                for (t, turn) in [(0.4, 0.8), (0.62, -0.75), (0.8, 0.6), (0.92, -0.5), (1.0, 0.1)] {
                    placed.append((t, turn + .random(in: -0.15...0.15, using: &rng), .random(in: 0.17...0.21, using: &rng)))
                }
            case 4:
                for (t, turn) in [(0.45, 0.85), (0.72, 0.7), (1.0, 0.4)] {
                    for side in [-1.0, 1.0] { placed.append((t, side * (turn + .random(in: -0.15...0.15, using: &rng)), .random(in: 0.09...0.12, using: &rng))) }
                }
            case 5:
                for (t, turn) in [(0.55, 0.7), (0.78, -0.65), (1.0, -0.9), (1.0, -0.45), (1.0, 0), (1.0, 0.45), (1.0, 0.9)] {
                    placed.append((t, turn + .random(in: -0.12...0.12, using: &rng), .random(in: 0.16...0.22, using: &rng)))
                }
            case 6:
                for (i, t) in [0.45, 0.62, 0.79, 0.96].enumerated() {
                    for side in [-1.0, 1.0] { placed.append((t, side * (0.95 - 0.13 * Double(i)), .random(in: 0.2...0.26, using: &rng) * (1 - 0.1 * Double(i)))) }
                }
            case 7:
                placed = [(0.6, .random(in: 0.35...0.55, using: &rng) * (Bool.random(using: &rng) ? 1 : -1), .random(in: 0.22...0.26, using: &rng)),
                          (1, .random(in: -0.15...0.15, using: &rng), .random(in: 0.26...0.3, using: &rng))]
            default: // beech, and birch smaller
                for (i, t) in [0.3, 0.48, 0.66, 0.84].enumerated() {
                    placed.append((t, (i % 2 == 0 ? 1 : -1) * .random(in: 0.55...0.85, using: &rng), .random(in: 0.13...0.16, using: &rng) * (kind == 3 ? 0.62 : 1)))
                }
                placed.append((1, .random(in: -0.2...0.2, using: &rng), kind == 3 ? 0.09 : 0.145))
            }
            let leaves = placed.map { t, turn, length in
                let node = along((base, bend, tip), t)
                return Leaf(node: SIMD2(node.at.x, node.at.y), angle: node.heading + turn, side: length * 256 / 240, squash: .random(in: 0.5...1, using: &rng),
                            cell: DappledTree.kinds[kind].cells.randomElement(using: &rng)!, soft: .random(in: 0.07...0.4, using: &rng))
            }
            return ((base, bend, tip), leaves)
        }

        /// A point `t` of the way along a stem, and the way it's heading there.
        private static func along(_ stem: (base: CGPoint, bend: CGPoint, tip: CGPoint), _ t: Double) -> (at: CGPoint, heading: Double) {
            let (a, b, c) = ((1 - t) * (1 - t), 2 * (1 - t) * t, t * t)
            let dx = (1 - t) * (stem.bend.x - stem.base.x) + t * (stem.tip.x - stem.bend.x), dy = (1 - t) * (stem.bend.y - stem.base.y) + t * (stem.tip.y - stem.bend.y)
            return (CGPoint(x: a * stem.base.x + b * stem.bend.x + c * stem.tip.x, y: a * stem.base.y + b * stem.bend.y + c * stem.tip.y), atan2(dy, dx))
        }

        init(kind: Int, using rng: inout SplitMix) {
            self.kind = kind
            let laid = Self.lay(kind: kind, using: &rng), n = 512
            leaves = laid.leaves
            let context = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: CGImageAlphaInfo.none.rawValue)!
            context.scaleBy(x: Double(n) / Self.span, y: Double(n) / Self.span)
            context.setStrokeColor(gray: 1, alpha: 1)
            context.setLineCap(.round)
            for i in 0..<16 { // 7 mm at its base to 2.5 at its tip
                context.setLineWidth(0.007 - 0.0045 * Double(i) / 16)
                context.move(to: Self.along(laid.stem, Double(i) / 16).at)
                context.addLine(to: Self.along(laid.stem, Double(i + 1) / 16).at)
                context.strokePath()
            }
            stem = SKTexture(cgImage: context.makeImage()!)
            stem.filteringMode = .linear
        }
    }

    // MARK: - Shader

    private static let shaderSource: String = {
        /// The motion of one block of corners at this point, metres.
        func moved(_ block: Int, _ name: String) -> String { """
                vec4 f\(name) = texture2D(u_field, (fc + vec2(\(block * DappledMotion.across).0, 0.0)) / vec2(\(DappledMotion.across * DappledMotion.blocks).0, \(DappledMotion.up).0));
                vec2 \(name) = (f\(name).xz * 65280.0 + f\(name).yw * 255.0) / 65535.0 * 0.4 - 0.2;
            """ }
        /// One leaf of the twig: turned about its node into its own square of the atlas, as wide as it shows now.
        func leaf(_ k: Int) -> String {
            let (a, b, i) = k < 4 ? ("u_leafA", "u_leafB", k) : ("u_leafC", "u_leafD", k - 4)
            return """
                        if (\(b)[\(i)].x > 0.0) {
                            vec4 a = \(a)[\(i)];
                            vec4 b = \(b)[\(i)];
                            vec2 d = tl - a.xy;
                            float cl = cos(a.z);
                            float sl = sin(a.z);
                            vec2 c = vec2((cl * d.x + sl * d.y) / a.w + 0.5, (cl * d.y - sl * d.x) / b.x + 0.03);
                            if (c.x > 0.02 && c.x < 0.98 && c.y > 0.02 && c.y < 0.98) {
                                float row = floor(b.y * 0.25 + 0.01);
                                float v = texture2D(u_leaves, (vec2(b.y - 4.0 * row, 7.0 - row) + c) * vec2(0.25, 0.125)).r;
                                twig = max(twig, smoothstep(0.5 - b.z, 0.5 + b.z, v));
                            }
                        }
                """
        }
        return """
        void main() {
            vec2 p = (v_tex_coord - 0.5) * u_view.xy * u_view.z;   // metres on the wall from the middle of the screen

            // The surface: albedo, and the slope of its grain for the light to rake across.
            vec2 st = fract(p / u_surface.xy);
            vec4 paint = texture2D(u_albedo, st);   // a grey albedo rides in the relief's alpha
            vec3 albedo = pow(u_surface.w > 0.5 ? vec3(paint.a) : paint.rgb, vec3(2.2)) * u_wall;
            vec4 rel = texture2D(u_relief, st);
            vec2 slope = rel.rg * 2.0 - 1.0;
            vec3 normal = vec3(slope, sqrt(max(1.0 - dot(slope, slope), 0.0)));

            // The motion's corners round this point, blended smoothly by the filter (DappledMotion).
            vec2 fc = v_tex_coord * u_view.xy * u_view.z / \(DappledMotion.cell);
            vec2 fi = floor(fc);
            vec2 ff = fract(fc);
            fc = fi + ff * ff * (3.0 - 2.0 * ff) + 0.5;
        \(moved(2, "m2"))

            // What the direct light reaches, past the tree and the relief's own shade: none of it is worked out when
            // there's no direct light (overcast, the source behind the wall or set), when it would all be multiplied by 0.
            float sunlit = 0.0;
            if (u_light.r + u_light.g + u_light.b > 0.0) {
                // Deep relief (siding's laps, brick's mortar) shades itself: march toward the light up through its height.
                float relit = 1.0;
                if (u_surface.z > 0.0) {
                    vec2 run = u_dir.xy / max(u_dir.z, 0.08) * u_surface.z * 0.125;
                    for (int k = 1; k <= 8; k++) {
                        float hk = texture2D(u_relief, fract((p + run * float(k)) / u_surface.xy)).b;
                        relit = min(relit, smoothstep(-0.04, 0.04, rel.b + float(k) * 0.125 - hk));
                    }
                }

                // The wall as the light sees it, and each layer of the tree there, already seen through the light's
                // own image at its distance (DappledTree.shade). The sprays: their branches still, their twigs bending
                // from them by how free each point is, each leaf with a flutter of its own way.
                vec2 s = vec2(dot(u_S.xy, p), dot(u_S.zw, p));
        \(moved(0, "m0"))
        \(moved(1, "m1"))
        \(moved(3, "m3"))
        \(moved(4, "m4"))
                vec2 t0 = (s - u_shiftA.xy) / 3.0 + vec2(0.71, 0.29);
                vec4 extra = texture2D(u_extra, fract(t0));
                // (each leaf also turns about its own node, by where this point is from it)
                vec2 from = (texture2D(u_pins, fract(t0)).ba - 0.5) * 0.4;
                float own = extra.a * 2.0 - 1.0;
                vec2 d0 = extra.b * m0 + own * (0.5 * m4 + 30.0 * m4.x * vec2(-from.y, from.x));
                float sprays = texture2D(u_canopy, fract(t0 - d0 / 3.0)).r;
                // The crown's three depths, each moving on its own, so the gaps between them open and close. The
                // further two's pinholes make round images of the light, a crisp disc each but faint (a pinhole
                // passes little); they're lifted so they show, as the eye, used to the shade, picks them out.
                float c1 = texture2D(u_canopy, fract((s - u_shiftA.zw - m1) / 3.0 + vec2(0.13, 0.61))).g;
                vec2 t2 = fract((s - u_shiftB.xy - m2) / 3.0 + vec2(0.47, 0.83));
                vec2 t3 = fract((s - u_shiftB.zw - m3) / 3.0 + vec2(0.89, 0.17));
                // (The lift is for a pinhole alone, a few percent of sunlight: most at a tenth, and none where narrow gaps
                // run together and pass a good share of it, as between a palm's leaflets or the leaves of a thin crown.)
                float pin2 = texture2D(u_pins, t2).r * 0.5;
                float pin3 = texture2D(u_pins, t3).g * 0.5;
                float through2 = min(1.0 - texture2D(u_canopy, t2).b + 5.0 * pin2 * exp(-10.0 * pin2), 1.0);
                float through3 = min(1.0 - texture2D(u_canopy, t3).a + 11.5 * pin3 * exp(-10.0 * pin3), 1.0);
                float far = (1.0 - c1) * through2 * through3;
                far = mix(far, 0.3 + 0.7 * far, u_wind.z);   // behind thin cloud the dapples blur into the shade

                // The twig near the wall: its stem, and each leaf turned about its own node.
                vec2 local = p - u_twigPose.xy;
                float ca = cos(u_twigPose.z);
                float sa = sin(u_twigPose.z);
                vec2 uv = vec2(ca * local.x + sa * local.y, -sa * local.x + ca * local.y) / \(Twig.span) + vec2(0.5, 0.0);
                float twig = 0.0;
                if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
                    vec2 tl = uv * \(Twig.span);
                    twig = texture2D(u_twig, uv).r;
        \((0..<8).map(leaf).joined(separator: "\n"))
                    twig *= u_twigPose.w;
                }

                // Now and then a leaf falls past, turning, or a bird crosses: a soft blot with a wingbeat.
                float past = 0.0;
                if (u_passing[1].w > 0.0) {
                    vec4 a = u_passing[0];
                    vec4 b = u_passing[1];
                    vec2 d = p - a.xy;
                    float cl = cos(a.z);
                    float sl = sin(a.z);
                    vec2 c = vec2((cl * d.x + sl * d.y) / a.w + 0.5, (cl * d.y - sl * d.x) / b.x + 0.5);
                    if (c.x > 0.02 && c.x < 0.98 && c.y > 0.02 && c.y < 0.98) {
                        float row = floor(b.y * 0.25 + 0.01);
                        past = b.w * smoothstep(0.5 - b.z, 0.5 + b.z, texture2D(u_leaves, (vec2(b.y - 4.0 * row, 7.0 - row) + c) * vec2(0.25, 0.125)).r);
                    }
                }
                if (u_passing[2].w > 0.0) {
                    vec4 bird = u_passing[2];
                    vec2 d = p - bird.xy;
                    float along = dot(d, u_passing[3].xy);
                    float span = dot(d, vec2(-u_passing[3].y, u_passing[3].x));
                    past = max(past, bird.w * max(exp(-(span * span / (bird.z * bird.z) + along * along / 0.0016)), exp(-dot(d, d) / 0.003)));
                }

                float tree = far * (1.0 - sprays) * (1.0 - extra.r) * (1.0 - twig) * (1.0 - past);
                sunlit = (1.0 - u_wind.y * (1.0 - tree)) * relit;
            }
            // The crown also hides part of the sky: a soft shadow straight back from where the tree really is (a little low,
            // since the sky is brightest overhead), which is all there is to see under cloud or with the Sun behind the wall.
            vec2 cs = p - m2 * 0.6 + vec2(0.0, 0.2);   // looking 0.2 m up the tree puts its shadow 0.2 m low
            float hidden = smoothstep(0.1, 0.8, texture2D(u_extra, fract(cs / 3.0 + vec2(0.47, 0.83))).g + u_wind.w - 0.5);
            vec3 amb = u_amb * (1.0 - 0.5 * hidden * u_wind.x * u_wind.y);
            if (u_window.x > 0.5) {
                // Through a window (`wide` to each side of its middle, `tall`): follow the ray toward the light back to
                // the window's wall, and see if it passes through. For a floor that wall is past the top of the screen,
                // the window's sill 0.8 m up; for a wall, it is the wall to the side the light comes from, the window's
                // middle 1.5 m along it or more. The view is centred on the patch of light, wherever the Sun puts it.
                float wide = u_window.z;
                float tall = u_window.w;
                vec3 d = u_dir;
                float t = 0.0;
                vec2 a = vec2(0.0);                                  // across the window from its middle, and up from its sill
                float lit = 1.0;
                if (u_window.y < 0.5) {
                    if (d.y < 0.02) { d = vec3(0.0, 0.8, 0.6); lit = 0.0; }
                    float tc = (0.8 + 0.5 * tall) / d.z;             // along the ray from mid-screen to the window's middle
                    t = (tc * d.y - p.y) / d.y;
                    a = vec2(p.x + (t - tc) * d.x, t * d.z - 0.8);
                } else {
                    if (abs(d.x) < 0.05) { d = vec3(-0.7, 0.3, 0.65); lit = 0.0; }
                    float along = max(1.5, wide + 0.3);
                    float tc = along / d.z;
                    t = (tc * d.x - p.x) / d.x;
                    a = vec2(t * d.z - along, p.y + (t - tc) * d.y + 0.5 * tall);
                }
                float soft = 0.0047 * t * length(d) + 0.002;        // the Sun's half-width blurs the edges by the distance
                float inside = smoothstep(-soft, soft, wide - abs(a.x)) * smoothstep(-soft, soft, a.y) * smoothstep(-soft, soft, tall - a.y);
                if (u_window.x < 1.5) {
                    // three panes by two, their bars 4 cm
                    vec2 pane = vec2(wide / 1.5, tall * 0.5);
                    vec2 m = abs(fract(vec2(a.x / pane.x + 0.5, a.y / pane.y)) - 0.5) * pane;
                    inside *= smoothstep(0.02 - soft, 0.02 + soft, min(m.x, m.y));
                } else if (u_window.x < 2.5) {
                    // arched: straight to the spring of a half-round top, a bar up its middle and across the spring, two
                    // spokes; taller than the others by a quarter of its half-width, about the same middle
                    float spring = wide * 0.8333;
                    vec2 b = vec2(a.x, a.y + 0.5 * (spring + wide - tall));
                    vec2 q = b - vec2(0.0, spring);
                    float edge = b.y < spring ? wide - abs(b.x) : wide - length(q);
                    float bar = min(abs(b.x), abs(q.y));
                    if (q.y > 0.0) { bar = min(bar, abs(abs(q.x) - q.y) * 0.7071); }
                    inside = smoothstep(-soft, soft, edge) * smoothstep(-soft, soft, b.y) * smoothstep(0.02 - soft, 0.02 + soft, bar);
                } else {
                    // blinds: slats every 5 cm, a little under two thirds of the light between them
                    inside *= smoothstep(0.009 - soft, 0.009 + soft, abs(fract(a.y / 0.05) - 0.5) * 0.05);
                }
                sunlit *= inside * lit;
                // The room is lit by the sky through the window: dimmer and warmer than outdoors, brightest where the light
                // comes in, with the tree's soft shadow from the sky across it, which is all there is under cloud.
                float glow = smoothstep(-0.25, 0.25, wide - abs(a.x)) * smoothstep(-0.3, 0.2, a.y) * smoothstep(-0.3, 0.2, tall - a.y);
                amb = u_amb * vec3(1.0, 0.9, 0.78) * (0.25 + 0.9 * glow * (1.0 - 0.5 * hidden * u_wind.x * u_wind.y));
            }
            vec3 light = amb + u_light * sunlit * max(dot(normal, u_dir), 0.0);
            vec3 col = sqrt(1.0 - exp(-albedo * light));
            col = mix(col, dot(col, vec3(0.3, 0.6, 0.1)) * vec3(0.8, 0.9, 1.15), u_view.w * 0.6); // blue by moonlight
            col += (hash21(v_tex_coord * u_view.xy * 2.0) - 0.5) / 255.0;
            gl_FragColor = vec4(col, 1.0);
        }
        """
    }()
}

private extension LiveWeather.Conditions {
    enum Sunshine { case clear, partlyCloudy, overcast }
    /// How the sky lets the Sun through: clear, broken cloud it goes in and out of, or none at all.
    var sunshine: Sunshine {
        switch code {
        case 0, 1: cloudCover > 30 ? .partlyCloudy : .clear
        case 2: .partlyCloudy
        default: code >= 80 && code <= 82 ? .partlyCloudy : .overcast // showers come and go; fog, drizzle, rain and snow don't
        }
    }
}

private func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
    let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
    return t * t * (3 - 2 * t)
}
