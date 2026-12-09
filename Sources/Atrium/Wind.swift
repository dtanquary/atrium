import CoreImage
import CoreLocation
import SpriteKit

@MainActor func wind(size: CGSize) -> SKScene { WindScene(size: size) }

/// The live wind around you, drawn as streaks flowing along it, after the hint.fm wind map and earth.nullschool.
/// The wind comes from `WindField` as a small texture. There are no particles on the CPU: every pixel traces the
/// wind upstream and asks whether a streak has just passed it (see `source`).
final class WindScene: SKScene, BatteryPaced {
    /// On battery, its wallpaper's 20 fps.
    let batteryRate: Int? = nil
    /// Trial, until Dave has compared the two on his own screen: `defaults write com.dtanquary.atrium wind.cap30 -bool
    /// true` holds it to 30 fps on mains power too, within 5 s and with no relaunch. A streak's head moves 1 to 5
    /// device pixels a frame at 30, along its own line.
    private(set) var mainsRate: Int? { didSet { if mainsRate != oldValue { NotificationCenter.default.post(name: .batteryRateChanged, object: self) } } }
    // half the continent nearly always has a low or a front in it, where a region on an ordinary day blows one way;
    // it's also what the menu's tile and the site show
    nonisolated static let zoom = Knob(key: "wind.zoom", label: "Zoom", range: 0...2, standard: 2, section: "Map",
                                       format: .choice(["My town", "My region", "Half the continent"]))
    // a new key: the old one (None, Coastline, Shaded relief) would land on the wrong choices
    nonisolated static let background = Knob(key: "wind.map", label: "Background", range: 0...6, standard: 2, section: "Map",
                                             format: .choice(["None", "Shaded relief", "Earth by day", "Earth at night",
                                                              "Terrain and sea floor", "Satellite, yesterday", "Satellite, live"]),
                                             order: backgrounds(live: offers(.satellite)))
    nonisolated static let opacity = Knob(key: "wind.mapOpacity", label: "Opacity", range: 0...1, standard: 0.35, section: "Map",
                                          shownWhen: background.key)
    nonisolated static let brightness = Knob(key: "wind.mapBrightness", label: "Brightness", range: 0.3...2, standard: 1, section: "Map",
                                             shownWhen: background.key)
    nonisolated static let saturation = Knob(key: "wind.mapSaturation", label: "Saturation", range: 0...1.5, standard: 0.4, section: "Map",
                                             shownWhen: background.key)
    nonisolated static let look = Knob(key: "wind.look", label: "Look", range: 0...1, standard: 1, section: "Streaks",
                                       format: .choice(["Comets", "Brush strokes"]))
    nonisolated static let speed = Knob(key: "wind.speed", label: "Speed", range: 0.25...4, standard: 1, section: "Streaks", format: .times)
    nonisolated static let length = Knob(key: "wind.length", label: "Streak length", range: 0.25...2, standard: 1, section: "Streaks", format: .times)
    nonisolated static let density = Knob(key: "wind.density", label: "Density", range: 0.1...1, standard: 0.6, section: "Streaks")
    /// A faint pool of the palette's colour where it blows, under the streaks, after nullschool's overlay of speed.
    nonisolated static let wash = Knob(key: "wind.wash", label: "Speed wash", range: 0...0.25, standard: 0.1, section: "Streaks")
    nonisolated static let knobs = WindPlace.rows(zoom, offered: offers(.places)) + [background, opacity, brightness, saturation, look, speed, length, density, wash]

    /// What is being built from Dave's picks of 2026-12-08 (docs/wind.md), each offered only while the `unfinished`
    /// default is set, the switch that shows a wallpaper hidden as unfinished (Scenes.swift): without it Settings lists
    /// none of their rows or picks, and Wind draws and fetches exactly as it did before them. One can be left out alone
    /// with `wind.without.<its name>`, to see the rest without it. Unhiding one is taking its case out of here.
    enum Unfinished: String, CaseIterable { case height, isobars, satellite, places, palettes }
    /// Read each time, so a test or a snapshot can set it (`SNAPSHOT_DEFAULTS="unfinished=1,…"`); what Settings lists
    /// takes it once, as it is at launch.
    nonisolated static func offers(_ look: Unfinished) -> Bool {
        UserDefaults.standard.bool(forKey: "unfinished") && !UserDefaults.standard.bool(forKey: "wind.without.\(look.rawValue)")
    }

    /// Calm to strong, for Dark Mode; Light Mode draws the same hues as ink.
    nonisolated static let palettes: [(name: String, stops: [SIMD3<Float>])] = [
        ("Midnight", [[0.16, 0.20, 0.62], [0.36, 0.28, 0.86], [0.30, 0.66, 1.00], [0.80, 0.94, 1.00]]),
        ("Sapphire", [[0.08, 0.22, 0.60], [0.10, 0.45, 0.85], [0.30, 0.75, 0.98], [0.85, 0.96, 1.00]]),
        ("Lagoon", [[0.04, 0.26, 0.42], [0.04, 0.52, 0.62], [0.30, 0.82, 0.78], [0.86, 1.00, 0.92]]),
        ("Amethyst", [[0.26, 0.12, 0.52], [0.50, 0.24, 0.80], [0.80, 0.46, 0.92], [1.00, 0.86, 0.96]]),
        ("Garnet", [[0.36, 0.08, 0.26], [0.70, 0.18, 0.34], [0.96, 0.50, 0.40], [1.00, 0.88, 0.72]]),
        ("Silver", [[0.30, 0.32, 0.36], [0.52, 0.55, 0.60], [0.76, 0.79, 0.84], [1.00, 1.00, 1.00]]),
    ]
    nonisolated static let paletteOptions = palettes.map { ($0.name, Array($0.stops[1...]), Array($0.stops[..<3])) }

    private let field = SKMutableTexture(size: CGSize(width: WindField.texels.x, height: WindField.texels.y))
    private let uniforms = (clock: SKUniform(name: "u_clock", float: 0), vmax: SKUniform(name: "u_vmax", float: 10),
                            rect: SKUniform(name: "u_rect", vectorFloat4: .zero), trail: SKUniform(name: "u_trail", float: 2),
                            density: SKUniform(name: "u_density", float: 0.6), brush: SKUniform(name: "u_brush", float: 1),
                            pace: SKUniform(name: "u_pace", float: 5), wash: SKUniform(name: "u_wash", float: 0.1), ref: SKUniform(name: "u_ref", float: 8))
    /// The background's kind (1 relief, 2 day, 3 night) and its sliders.
    private let ground = (kind: SKUniform(name: "u_kind", float: 0), opacity: SKUniform(name: "u_opacity", float: 0.35),
                          brightness: SKUniform(name: "u_brightness", float: 1), saturation: SKUniform(name: "u_saturation", float: 0.4))
    private var clockTime: Double = 0, lastUpdate: TimeInterval?, sinceField: TimeInterval = 0
    private var zoomShown = -1, backgroundShown = -1, placeShown = -1, mapCentre = CLLocationCoordinate2D()
    private let dark = systemIsDark, base: SIMD3<Float>
    /// The display's pixels to a point, which the map is drawn at.
    private lazy var pixels = Double(NSScreen.screens.first { $0.frame.size == size }?.backingScaleFactor ?? 2)
    private let map = SKSpriteNode()
    private lazy var mapShader = SKShader(source: Self.mapSource, uniforms: [
        SKUniform(name: "u_base", vectorFloat3: base), SKUniform(name: "u_dark", float: dark ? 1 : 0),
        ground.kind, ground.opacity, ground.brightness, ground.saturation,
    ])

    override init(size: CGSize) {
        let name = UserDefaults.standard.string(forKey: "wind.palette") ?? "Midnight" // empty is Random
        let stops = (Self.palettes.first { $0.name == name } ?? Self.palettes.randomElement()!).stops
        // a night sky tinted by the palette's calmest colour, or paper
        base = dark ? stops[0] * 0.2 + 0.055 : simd_mix(SIMD3(0.955, 0.953, 0.94), stops[1], SIMD3(repeating: 0.04))
        super.init(size: size)
        field.filteringMode = .linear
        backgroundColor = SKColor(red: CGFloat(base.x), green: CGFloat(base.y), blue: CGFloat(base.z), alpha: 1)
        map.anchorPoint = .zero
        map.size = size
        addChild(map)

        // drawn at half resolution: an effect node renders its children at their own scale, then scales the result up
        let half = SKEffectNode()
        half.shouldEnableEffects = true
        half.setScale(2)
        let streaks = SKSpriteNode(color: .clear, size: CGSize(width: size.width / 2, height: size.height / 2))
        streaks.anchorPoint = .zero
        streaks.shader = SKShader(source: Self.source, uniforms: [
            SKUniform(name: "u_size", vectorFloat2: [Float(size.width), Float(size.height)]),
            SKUniform(name: "u_field", texture: field), uniforms.clock, uniforms.vmax, uniforms.rect, uniforms.trail, uniforms.density, uniforms.brush, uniforms.pace, uniforms.wash, uniforms.ref,
            SKUniform(name: "u_dark", float: dark ? 1 : 0), SKUniform(name: "u_noise", texture: Self.noise),
        ] + stops.indices.map { SKUniform(name: "u_c\($0)", vectorFloat3: stops[$0]) })
        half.addChild(streaks)
        addChild(half)
        applyKnobs()
        NotificationCenter.default.addObserver(self, selector: #selector(applyKnobs), name: UserDefaults.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(forecastLanded), name: WindField.changed, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(cloudsLanded), name: LiveClouds.changed, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    @objc private func forecastLanded() { showField() }

    override func didMove(to view: SKView) {
        guard action(forKey: "poll") == nil else { return }
        Location.shared.start()
        run(.sequence([.wait(forDuration: 2), // give a remembered location fix a moment to land
                       .repeatForever(.sequence([.run { [weak self] in self?.poll() }, .wait(forDuration: 300)]))]),
            withKey: "poll")
        fetchEarth()
    }

    @objc private func applyKnobs() {
        uniforms.brush.floatValue = Float(Self.look.value)
        uniforms.trail.floatValue = Float(2 * Self.length.value)
        // a town's streaks run three times as far across the screen as half a continent's, so fewer of them make as
        // much ink: at the full count they were an even haze with the map lost under it
        uniforms.density.floatValue = Float(Self.density.value) * (Self.zoomPicked == 0 ? 0.4 : 1)
        uniforms.wash.floatValue = Float(Self.wash.value) * (dark ? 1 : 0.5) // ink on paper reads stronger
        ground.opacity.floatValue = Float(Self.opacity.value)
        ground.brightness.floatValue = Float(Self.brightness.value)
        ground.saturation.floatValue = Float(Self.saturation.value)
        let wanted = (zoom: Self.zoomPicked, background: Self.picked, place: WindPlace.picked)
        guard wanted.zoom != zoomShown || wanted.background != backgroundShown || wanted.place != placeShown else { return }
        let rezoom = wanted.zoom != zoomShown || wanted.place != placeShown // another place is another map and another grid, as a zoom is
        (zoomShown, backgroundShown, placeShown) = wanted
        drawMap()
        fetchEarth()
        if rezoom {
            // the grid is 1.2 of the screen's longer side across and 0.8 up, centred on you
            let across = Float(max(size.width, size.height))
            uniforms.rect.vectorFloat4Value = [Float(size.width) / 2 - 0.6 * across, Float(size.height) / 2 - 0.4 * across, 1.2 * across, 0.8 * across]
            uniforms.pace.floatValue = [14, 8, 5][zoomShown] // pt/s per m/s: faster close up, as nullschool does, or a town looks frozen
            showField()
            if view != nil { poll() } // not from init: the render tests would fetch, from a guessed place, into the app's cache
        }
    }

    /// The zoom's span runs along the screen's longer side, so a display stood on end shows the same map turned, with
    /// the wind's grid covering all but its top and bottom tenth, and not a narrow one with wind for under half of it.
    private var place: WindMap {
        WindMap(centre: mapCentre, kmAcross: WindField.spans[zoomShown] * size.width / max(size.width, size.height), size: size, pixels: pixels)
    }

    /// The relief or Earth image for the zoom and where you are, from what's on disk. A plain sprite of the
    /// background colour without one (SKRenderer, in the tests, ignores backgroundColor). Blue Marble's land, by day
    /// or as terrain, is sharpened in Dark Mode at the region and continent zooms, where it's drawn at about its own
    /// resolution: laid at a third over a ground about as dark, it read as flat charcoal with only the lakes showing.
    private func drawMap() {
        childNode(withName: "veil")?.removeFromParent() // a live picture still fading out (Satellite, live, below)
        mapCentre = WindField.shared.forecast(zoom: zoomShown).centre
        let detail = dark && zoomShown > 0 && [2, 4].contains(backgroundShown)
        map.texture = backgroundShown == 1 ? place.shadedRelief() : clouds() ?? place.earth(Imagery.layers(drawn), detail: detail)
        map.shader = map.texture == nil ? nil : mapShader
        map.color = backgroundColor
        ground.kind.floatValue = backgroundShown == 1 ? 0 : backgroundShown == 3 ? 2 : 1 // shade, an image, or lights
    }

    /// Downloads the Earth tiles the view is missing, while on screen, then draws them.
    private func fetchEarth() {
        guard view != nil else { return }
        if case .picture(let wanted)? = live {
            LiveClouds.fetch(wanted, for: place)
            if cloudsFetched != nil { return } // one picture and no tiles; until a first one is up, yesterday's stand in
        }
        if drawn == 5 { Imagery.forgetOtherDays() }
        let missing = place.earthTiles(Imagery.layers(drawn)).filter { !FileManager.default.fileExists(atPath: $0.file.path) }
        guard !missing.isEmpty else { return }
        EarthTiles.shared.fetch(missing.map { ($0.remote, $0.file) }) { [weak self] in
            if self?.cloudsFetched == nil { self?.drawMap() } // not over a live picture that landed first, or its fade is cut
        }
    }

    // MARK: - Satellite, live

    /// The Background menu's picks as Settings lists them: the live satellite only while it is offered.
    nonisolated static func backgrounds(live: Bool) -> [Int]? { live ? nil : Array(0...5) }
    /// The Background picked. The live satellite, stored while it was offered and not offered now, is yesterday's.
    nonisolated static var picked: Int {
        let pick = Int(background.value)
        return pick == 6 && !offers(.satellite) ? 5 : pick
    }
    /// The line under the Background menu while the live satellite is picked (`LiveClouds.status`), kept by the
    /// scene under this key.
    nonisolated static let statusKey = "wind.status"
    nonisolated static var status: (key: String, below: String)? { offers(.satellite) ? (statusKey, background.key) : nil }

    /// What the live satellite has for the view on screen; nil with any other background.
    private var live: LiveClouds? { backgroundShown == 6 ? LiveClouds(place) : nil }

    /// The Background whose tiles are drawn and fetched: the one picked, or the one that stands in for the live
    /// satellite where it has no picture: Earth by day in a town, and yesterday's satellite out of the satellites'
    /// sight, and until a first picture lands (at once, or never on a hotspot).
    private var drawn: Int { live.map { $0 == .tooClose ? 2 : 5 } ?? backgroundShown }

    /// When the live picture on the map was fetched; nil while there is none on it.
    private var cloudsFetched: Date?

    /// The live picture for the view on screen, from the newest on disk that covers it; nil with another background
    /// or without one. It also keeps the line that says so under the Background menu.
    private func clouds() -> SKTexture? {
        cloudsFetched = nil
        guard let live else { return nil }
        let newest = LiveClouds.newest(serving: place)
        UserDefaults.standard.setIfChanged(live.status(fetched: newest?.fetched), forKey: Self.statusKey)
        guard case .picture = live, let newest, let texture = place.clouds(newest.picture, in: LiveClouds.folder, dark: dark) else { return nil }
        cloudsFetched = newest.fetched
        return texture
    }

    /// A new picture has been kept. The map takes it, and what was showing (the last picture, or the plain ground
    /// before a first one) fades out over it in eight seconds: cloud moves 10 to 50 points in the half hour between
    /// two pictures, and a slow fade never snaps.
    @objc private func cloudsLanded() {
        guard let live, case .picture = live else { return }
        guard let newest = LiveClouds.newest(serving: place), newest.fetched != cloudsFetched else {
            // nothing new for this display (another's picture, or a try a hotspot turned away): only the line under the menu
            return UserDefaults.standard.setIfChanged(live.status(fetched: cloudsFetched), forKey: Self.statusKey)
        }
        let before = map.texture
        drawMap()
        guard map.texture != nil else { return }
        // a view held on its frame (Low Power Mode, the menu's Pause) draws the new picture and is held again: a fade would never play
        if let view = view as? WallpaperView, view.frozen { return view.wake(for: 0.5) }
        let veil = before.map { SKSpriteNode(texture: $0, size: size) } ?? SKSpriteNode(color: backgroundColor, size: size)
        let fade = SKUniform(name: "u_fade", float: 1)
        veil.name = "veil"
        veil.anchorPoint = .zero
        // the map's own shader, in a copy that fades: a copy, since the map's is not to change by a bit
        if before != nil {
            veil.shader = SKShader(source: Self.mapSource.replacingOccurrences(of: "vec4(c, 1.0)", with: "vec4(c, 1.0) * u_fade"), uniforms: mapShader.uniforms + [fade])
        }
        insertChild(veil, at: (children.firstIndex(of: map) ?? 0) + 1)
        veil.run(.sequence([.customAction(withDuration: 8) { node, elapsed in
            let t = Float(elapsed / 8)
            fade.floatValue = 1 - t * t * (3 - 2 * t)
            if before == nil { node.alpha = CGFloat(fade.floatValue) } // the plain ground has no shader to fade it
        }, .removeFromParent()]))
    }

    // MARK: -

    /// The background under the streaks, with Brightness and Saturation applied to the image. `u_kind` 0 is relief:
    /// light and shade on the background colour (grey 205 is level ground or water), Opacity its strength. 1 is an
    /// image (Earth by day, terrain, the satellite), laid over the background at the Opacity, or in Light Mode printed
    /// on the paper lightened, since dark greens at a third turned the paper muddy. 2 is the night's lights, added, or
    /// in Light Mode printed as ink: tinted amber, with two and a half times the Saturation, so that the standard 0.4
    /// leaves them their own colour (at 0.4 of it they were lavender grey on the navy ground).
    private static let mapSource = """
    void main() {
        vec3 raw = texture2D(u_texture, v_tex_coord).rgb;
        vec3 t = raw * u_brightness;
        // the night's lights are sodium amber, and keep their colour at the Saturation that greys the day's land
        if (u_kind > 1.5) { t *= vec3(1.0, 0.84, 0.58); }
        t = max(mix(vec3(dot(t, vec3(0.2126, 0.7152, 0.0722))), t, u_kind > 1.5 ? u_saturation * 2.5 : u_saturation), 0.0);
        vec3 c;
        if (u_kind < 0.5) {
            float s = clamp((raw.r - 0.804) * 5.0, -1.0, 1.0) * u_opacity / 0.35;
            c = u_dark > 0.5 ? u_base * (1.4 + 0.9 * s) * u_brightness : u_base + s * 0.06 * u_brightness;
        } else if (u_kind < 1.5) {
            c = u_dark > 0.5 ? mix(u_base, t, u_opacity) : u_base * mix(vec3(1.0), min(t * 2.2, vec3(1.0)), u_opacity);
        } else {
            c = u_dark > 0.5 ? u_base + t * u_opacity : u_base * (1.0 - t * u_opacity);
        }
        gl_FragColor = vec4(c, 1.0);
    }
    """

    private func poll() {
        WindField.shared.poll(zoom: zoomShown)
        fetchEarth() // tiles that failed offline
    }

    /// The wind now, blended between forecast hours, into the texture.
    private func showField() {
        mainsRate = UserDefaults.standard.bool(forKey: "wind.cap30") ? 30 : nil // read here, every 5 s, so `defaults write` shows while it runs
        let centre = WindField.shared.forecast(zoom: zoomShown).centre
        if centre.latitude != mapCentre.latitude || centre.longitude != mapCentre.longitude {
            drawMap()
            fetchEarth()
        }
        let (bytes, vmax) = WindField.shared.texels(zoom: zoomShown, at: Date())
        uniforms.vmax.floatValue = vmax
        // what counts as strong: the forecast's strongest wind, or a fresh breeze if it has none. A town's wind is
        // much the same across the screen, so there it takes a strong breeze: a gentle day is drawn gentle, where
        // against its own modest best every day was drawn at full brightness. At a place it is what all but a hundredth
        // of the forecast stays under, not its one strongest cell (`WindPlace.strong`).
        let strong = placeShown == 0 ? vmax : WindPlace.strong(WindField.shared.forecast(zoom: zoomShown))
        uniforms.ref.floatValue = max(strong, zoomShown == 0 ? 12 : 8)
        field.modifyPixelData { data, length in bytes.withUnsafeBytes { data?.copyMemory(from: $0.baseAddress!, byteCount: min(length, $0.count)) } }
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = frameTime(currentTime, &lastUpdate)
        // every streak's period divides an hour, so the clock wraps there without a jump
        clockTime = (clockTime + dt * Self.speed.value).truncatingRemainder(dividingBy: 3600)
        uniforms.clock.floatValue = Float(clockTime)
        sinceField += dt
        if sinceField > 5 {
            sinceField = 0
            showField()
            // a place asks as soon as it may, where home waits for its five minutes: its first forecast can be refused
            // (Open-Meteo's limit by the minute, while stepping through the places), and the breeze it shows till then is made up
            if placeShown != 0, view != nil { poll() }
        }
    }

    /// Four random bytes for each cell of the shader's lattice, 256² cells, read unfiltered. `WIND_SEED` fixes them, so
    /// that two renders of the same wind can be compared byte for byte.
    private static let noise: SKTexture = {
        var roll = SplitMix(state: UInt64(ProcessInfo.processInfo.environment["WIND_SEED"] ?? "") ?? .random(in: 0...UInt64.max))
        let texture = SKTexture(data: Data((0..<256 * 256 * 4).map { _ in UInt8.random(in: 0...255, using: &roll) }), size: CGSize(width: 256, height: 256))
        texture.filteringMode = .nearest
        return texture
    }()

    /// Stateless particles, a take on oriented line integral convolution. Streaks start from spots on a lattice of
    /// 5 pt cells, turned 23° so it lines up with no wind (`u_noise` says which cells have one, where, and its
    /// phase). Each spot sends a streak downstream once a `period`, which lives `life` seconds. Each pixel walks up
    /// to 64 steps of 0.8–1.5 pt upstream along the wind, adding up the time the air takes to reach it (`tau`). A
    /// spot the walk passes within a point of says when its latest streak's head went by here, and the pixel glows
    /// by how recently that was: a comet with a fading tail, 1 pt wide, that speeds up and bends exactly with the
    /// wind. Spots keep more than half a step plus a line's width from their cell's edges, so a walk can't miss one.
    /// On screen 1 m/s is 5 pt/s times the Speed setting, which only changes how fast `u_clock` runs, so moving
    /// the slider never makes streaks jump; the streaks look the same at any speed.
    static let source = shaderCommon + """
    void main() {
        vec2 pts = v_tex_coord * u_size;
        vec4 field = texture2D(u_field, (pts - u_rect.xy) / u_rect.zw);
        vec2 here = (field.rg - 0.5) * 2.0 * u_vmax;
        float windHere = length(here);
        // Comets live 2.25 tails and their whole tail fades as they die; brush strokes stop after 0.45–1.5 tails
        // and the stroke then fades where it lies, as hint.fm's do
        float life = (u_brush > 0.5 ? 1.5 : 2.25) * u_trail, reach = 96.0;
        float period = 3600.0 / floor(3600.0 / (life + (u_brush > 0.5 ? 3.0 * u_trail : 0.5))); // divides an hour, where the clock wraps
        float cellSize = 5.0, margin = 0.28;
        mat2 turn = mat2(0.921, 0.389, -0.389, 0.921);
        // where the wind converges particles would crowd together, so streaks there are brighter, and dimmer where it
        // spreads: how much it does is in the field's blue (`WindField.texels`)
        float gain = 2.2 * (1.0 + 0.8 * (field.b * 2.0 - 1.0));
        vec2 q = pts;
        vec2 vel = vec2(0.0);
        float tau = 0.0, dist = 0.0, sum = 0.0, film = 0.0;
        for (int k = 0; k < 64; k++) {
            if (k - 4 * (k / 4) == 0) { vel = (texture2D(u_field, (q - u_rect.xy) / u_rect.zw).rg - 0.5) * 2.0 * u_vmax * u_pace; }
            float speed = max(length(vel), 0.3);
            vec2 dir = vel / speed;
            float h = clamp(speed * 0.06, 0.8, 1.5);
            vec2 cell = floor(turn * (q - dir * (h * 0.5)) / cellSize);
            vec4 r = texture2D(u_noise, fract((cell + 0.5) / 256.0));
            if (r.x < u_density * 0.3) {
                vec2 spot = (cell + margin + (1.0 - 2.0 * margin) * r.yz) * cellSize * turn;
                vec2 rel = spot - q;
                float along = -dot(rel, dir);
                if (along >= 0.0 && along < h) {
                    float ts = tau + along / speed;
                    float x = u_clock + period * r.w - ts;
                    float a = x - period * floor(x / period);
                    float lived = life * (0.3 + 0.7 * fract(r.w * 13.7));
                    float passed = u_brush > 0.5 ? smoothstep(lived, lived * 0.85, ts) : step(ts, life);
                    float b = exp(-a / u_trail) * smoothstep(0.0, 0.4, ts) * (u_brush > 0.5
                            ? passed * smoothstep(reach, reach * 0.7, dist + along)
                            : smoothstep(life, life * 0.6, ts + a) * smoothstep(reach, reach * 0.7, dist + along + a * windHere * u_pace));
                    float bright = 0.55 + 0.45 * r.x / (u_density * 0.3);
                    // how much of this pixel the line covers, a point wide: the streak's brightness is worked out
                    // first and the cover multiplies it, so a line lying between two rows of pixels is two rows at
                    // half strength and not two at three quarters, which beaded shallow lines into dashes
                    float line = max(1.0 - length(rel + dir * along), 0.0);
                    sum += line * (1.0 - exp(-gain * b * bright));
                    // a faint film where streaks have passed, like the residue 8-bit fading leaves on the references
                    film += line * bright * exp(-a / (6.0 * u_trail)) * passed;
                }
            }
            tau += h / speed;
            dist += h;
            q -= dir * h;
            if (tau > life) { break; } // no streak lives long enough to have come from further upstream
        }
        // colour and brightness by speed, against `u_ref`, the strongest wind in the forecast (hint.fm scales to the day's too)
        float s = sqrt(clamp(windHere / u_ref, 0.0, 1.0)) * 3.0;
        // brightness saturates at half of that, as hint.fm's does, so every day has highlights
        float fast = clamp(windHere / (0.5 * u_ref), 0.0, 1.0);
        // a soft wash of the speed's colour, so windy regions sit in a faint pool of it and calm ones stay dark
        float glow = min(sum, 1.0) * (0.4 + 0.6 * fast) + 0.06 * min(film, 1.0) + u_wash * fast * fast;
        glow = min(glow, 1.0);
        vec3 c = s < 1.0 ? mix(u_c0, u_c1, s) : (s < 2.0 ? mix(u_c1, u_c2, s - 1.0) : mix(u_c2, u_c3, s - 2.0));
        if (u_dark < 0.5) { c = c / max(max(c.r, c.g), c.b) * (0.6 - 0.08 * s); } // ink, deeper where it's windier
        gl_FragColor = vec4(c * glow, glow);
    }
    """
}

/// The 10 m wind on a grid around you, from Open-Meteo's hourly forecast (free, no key, CC BY 4.0), over 1.2 screen
/// widths by 0.8 at the zoom's span, in one request: the next 24 hours, fetched every 6 hours for the zoom on screen
/// (or now, with Refresh Now), serving every display. For a town or a region it is Open-Meteo's best model for the
/// place (HRRR's 3 km in the US); for half the continent, where the points are 180 km apart, it is NOAA's global GFS
/// alone: the best-model mix changes model at each one's border (HRRR stops in mid-Canada) and a point of a 3 km
/// model that falls on a lake or an estuary reads twice its neighbours, so the map was blotches the size of a grid
/// cell and rings round them, where GFS's 13 km cells give the lows, fronts and lake winds as they lie (both rendered
/// from the same hour, 2026-12-03). Open-Meteo counts each point as one of its free 10,000 calls a
/// day, so the grid is as coarse as each zoom allows: 12 × 8 for a town (points 9 km apart, as fine as the models
/// there), and 24 × 16 for a region or half the continent, where 12 × 8 lost real structure: a low's tight spiral
/// became a broad bend, and a region's eddies and fast lanes over lakes smoothed away (both checked side by side,
/// 2026-09-30). That's at most 384 or 1,536 calls a day. The wind blends from hour to hour, keeps going offline, and
/// the last reply for each zoom is cached on disk so it shows at once.
@MainActor final class WindField {
    /// The field of the place picked in Settings (`WindPlace.field`): where you are, or one of the places, each with
    /// forecasts and a last try of its own. Anything counted across them all can't be kept in one of these.
    static var shared: WindField { WindPlace.field }
    /// Which place this is the field of: 0 for where you are.
    let place: Int
    private let folder: URL

    init(place: Int = 0, folder: URL = WindField.folder) { (self.place, self.folder) = (place, folder) }
    /// Posted when a new forecast lands.
    static let changed = Notification.Name("WindField.changed")
    static let texels = (x: 93, y: 61)
    /// Kilometres across the screen at each zoom.
    static let spans: [Double] = [100, 800, 3500]
    /// How long a forecast serves before the next, and how soon Refresh Now can ask again.
    static let every: TimeInterval = 6 * 3600, cooldown: TimeInterval = 15 * 60

    /// The grid's columns and rows at a zoom.
    static func grid(_ zoom: Int) -> (cols: Int, rows: Int) { zoom == 0 ? (12, 8) : (24, 16) }

    /// Hourly wind at each grid point, west to east then south to north, in m/s toward east and north, around `centre`.
    struct Forecast {
        var centre: CLLocationCoordinate2D, cols: Int, rows: Int, times: [Double] = [], u: [[Float]] = [], v: [[Float]] = []
    }
    private var forecasts: [Int: Forecast] = [:]
    private var lastTry: [Int: Date] = [:]

    /// Where a zoom's last reply is kept. `-2` since 2026-12-03, when the grid's rows moved onto the map's Mercator
    /// and half the continent went to one model: the replies before, named without it, are for other points.
    private static func cache(_ zoom: Int) -> URL { folder.appending(path: "wind-\(zoom)-2.json") }
    /// This place's, beside it (`WindPlace.file`).
    func file(_ zoom: Int) -> URL { WindPlace.file(folder.appending(path: Self.cache(zoom).lastPathComponent), place: place) }
    /// The middle of this place's map: where you are, or the place's own centre for the zoom.
    private func centre(_ zoom: Int) -> CLLocationCoordinate2D { WindPlace.centre(place, zoom: zoom) ?? Location.shared.coordinate }
    /// Lets go of the forecasts in memory, as its place is left: they are on disk.
    func forget() { forecasts = [:] }

    /// Fetches the forecast for a zoom once what we have is `every` old or for somewhere else, at most every 10 minutes
    /// however many displays ask; or now with `force` (Refresh Now), if the last try was over `cooldown` ago. Posts
    /// `changed` once a new one has landed.
    func poll(zoom: Int, force: Bool = false) {
        guard let points = wanted(zoom: zoom, force: force) else { return }
        let file = self.file(zoom), folder = folder
        lastTry[zoom] = Date()
        var url = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        url.queryItems = [
            URLQueryItem(name: "latitude", value: points.map { String(format: "%.2f", $0.latitude) }.joined(separator: ",")), // ~1 km, as Weather
            URLQueryItem(name: "longitude", value: points.map { String(format: "%.2f", $0.longitude) }.joined(separator: ",")),
            URLQueryItem(name: "hourly", value: "wind_speed_10m,wind_direction_10m"),
            URLQueryItem(name: "past_hours", value: "1"), URLQueryItem(name: "forecast_hours", value: "24"),
            URLQueryItem(name: "wind_speed_unit", value: "ms"), URLQueryItem(name: "timeformat", value: "unixtime"),
            URLQueryItem(name: "cell_selection", value: "nearest"),
        ] + (zoom == 2 || place != 0 ? [URLQueryItem(name: "models", value: "gfs_global")] : []) // one model for half a continent, see the type's note, and for a place's region
        Task {
            guard let (data, _) = try? await URLSession.shared.data(from: url.url!), let forecast = Self.forecast(from: data, zoom: zoom)
            else { return }
            try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try? data.write(to: file)
            try? FileManager.default.removeItem(at: file.deletingLastPathComponent().appending(path: "wind-\(zoom).json")) // the reply before 2026-12-03
            forecasts[zoom] = forecast
            WindPlace.prune(folder)
            NotificationCenter.default.post(name: Self.changed, object: nil)
        }
    }

    /// The grid's points `poll` would ask for now, or nil while it should not: what it has is still good and for
    /// here, or it asked too lately. A place with nothing real to show asks again after `WindPlace.retry`, and takes
    /// its first forecast on a coarser grid (`WindPlace.grid`).
    func wanted(zoom: Int, force: Bool = false) -> [CLLocationCoordinate2D]? {
        let here = centre(zoom), centre = forecast(zoom: zoom).centre
        let spacing = Self.spans[zoom] / 111 / Double(Self.grid(zoom).cols) // degrees, roughly
        let moved = abs(centre.latitude - here.latitude) > spacing || abs(remainder(centre.longitude - here.longitude, 360)) > spacing
        // made up (nothing on disk, or a cache from another grid, which forecast(zoom:) doesn't keep) counts as stale
        let stale = forecasts[zoom] == nil || abs(Date().timeIntervalSince(updated(zoom: zoom) ?? .distantPast)) > Self.every
        let since = abs(Date().timeIntervalSince(lastTry[zoom] ?? .distantPast))
        let wait = place != 0 && forecasts[zoom] == nil ? WindPlace.retry : 600
        guard force ? since > Self.cooldown : since > wait && (stale || moved) else { return nil }
        return Self.points(around: here, zoom: zoom, grid: WindPlace.grid(zoom, place: place, force: force))
    }

    /// When the forecast on disk for a zoom arrived.
    func updated(zoom: Int) -> Date? {
        (try? file(zoom).resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate
    }

    /// When Refresh Now can next fetch a zoom.
    func available(zoom: Int) -> Date { (lastTry[zoom] ?? .distantPast) + Self.cooldown }

    /// The grid's points around a place, even on the map (`WindMap`'s Mercator): west to east, then south to north.
    static func points(around here: CLLocationCoordinate2D, zoom: Int, grid: (cols: Int, rows: Int)? = nil) -> [CLLocationCoordinate2D] {
        let km = spans[zoom], radius = WindMap.radius(at: here.latitude), middle = WindMap.northing(here.latitude), (cols, rows) = grid ?? Self.grid(zoom)
        return (0..<rows).flatMap { j in (0..<cols).map { i in
            let x = (Double(i) / Double(cols - 1) - 0.5) * 1.2 * km, y = (Double(j) / Double(rows - 1) - 0.5) * 0.8 * km
            return CLLocationCoordinate2D(latitude: WindMap.latitude(northing: middle + y / radius),
                                          longitude: remainder(here.longitude + x / radius * 180 / .pi, 360))
        } }
    }

    /// A forecast from an Open-Meteo reply for a zoom's grid of points.
    static func forecast(from reply: Data, zoom: Int) -> Forecast? {
        struct Point: Decodable {
            struct Hourly: Decodable {
                let time: [Double], speed: [Double?], from: [Double?]
                enum CodingKeys: String, CodingKey { case time, speed = "wind_speed_10m", from = "wind_direction_10m" }
            }
            let latitude: Double, longitude: Double, hourly: Hourly
        }
        // the zoom's own grid, or the coarser one a place's first forecast is asked on
        guard let points = try? JSONDecoder().decode([Point].self, from: reply),
              let (cols, rows) = [grid(zoom), WindPlace.first].first(where: { $0.cols * $0.rows == points.count }),
              let times = points.first?.hourly.time, !times.isEmpty else { return nil }
        // the middle of the grid; the reply's points are the model's cells nearest the ones asked for
        let first = points[0].longitude
        var forecast = Forecast(centre: CLLocationCoordinate2D(
            latitude: WindMap.latitude(northing: points.map { WindMap.northing($0.latitude) }.reduce(0, +) / Double(points.count)), // the map's middle row
            longitude: first + points.map { remainder($0.longitude - first, 360) }.reduce(0, +) / Double(points.count)),
            cols: cols, rows: rows, times: times)
        for h in times.indices {
            var u = [Float](), v = [Float]()
            for point in points {
                let speed = h < point.hourly.speed.count ? point.hourly.speed[h] ?? 0 : 0
                let from = (h < point.hourly.from.count ? point.hourly.from[h] ?? 0 : 0) * .pi / 180
                u.append(Float(-speed * sin(from)))
                v.append(Float(-speed * cos(from)))
            }
            forecast.u.append(u)
            forecast.v.append(v)
        }
        return forecast
    }

    /// The forecast for a zoom, from memory or the disk cache, or a made-up breeze with a low to the north-east.
    func forecast(zoom: Int) -> Forecast {
        if let known = forecasts[zoom] { return known }
        if let data = try? Data(contentsOf: file(zoom)), let cached = Self.forecast(from: data, zoom: zoom) {
            forecasts[zoom] = cached
            return cached
        }
        var u = [Float](), v = [Float](), (cols, rows) = Self.grid(zoom)
        for j in 0..<rows { for i in 0..<cols {
            let x = Float(i) / Float(cols - 1) * 1.5 - 1.0, y = Float(j) / Float(rows - 1) - 0.7
            let r2 = x * x + y * y, swirl = 9 * exp(-r2 * 2.2)
            u.append(5 - y * swirl - x * 1.5)
            v.append(x * swirl + 1.5 * sin(x * 2.5))
        } }
        let breeze = Forecast(centre: centre(zoom), cols: cols, rows: rows, times: [0], u: [u], v: [v])
        return place == 0 ? breeze : WindPlace.southern(breeze)
    }

    /// The wind at a moment, blended between forecast hours, smoothly upsampled (Catmull–Rom) to `texels` as
    /// RGBA bytes: east and north in red and green, 0.5 for calm, ±1 for `vmax`, the strongest wind in the forecast;
    /// and in blue how hard it converges there, which the shader took four more reads a pixel to find.
    func texels(zoom: Int, at date: Date) -> (bytes: [UInt8], vmax: Float) { Self.texels(forecast(zoom: zoom), at: date) }

    static func texels(_ forecast: Forecast, at date: Date) -> (bytes: [UInt8], vmax: Float) {
        let t = date.timeIntervalSince1970, times = forecast.times
        let h = max((times.lastIndex { $0 <= t } ?? 0), 0), next = min(h + 1, times.count - 1)
        let f = Float(next > h ? min(max((t - times[h]) / (times[next] - times[h]), 0), 1) : 0)
        let u = zip(forecast.u[h], forecast.u[next]).map { $0 + ($1 - $0) * f }
        let v = zip(forecast.v[h], forecast.v[next]).map { $0 + ($1 - $0) * f }
        var vmax: Float = 3
        for k in forecast.u.indices { for i in forecast.u[k].indices { vmax = max(vmax, hypot(forecast.u[k][i], forecast.v[k][i])) } }

        let (tx, ty) = texels
        var bytes = [UInt8](repeating: 255, count: tx * ty * 4), fine = (u: [Float](repeating: 0, count: tx * ty), v: [Float](repeating: 0, count: tx * ty))
        for y in 0..<ty { for x in 0..<tx {
            let gx = (Float(x) + 0.5) / Float(tx) * Float(forecast.cols - 1), gy = (Float(y) + 0.5) / Float(ty) * Float(forecast.rows - 1)
            let o = (y * tx + x) * 4, size = (forecast.cols, forecast.rows)
            fine.u[y * tx + x] = catmullRom(u, size, gx, gy)
            fine.v[y * tx + x] = catmullRom(v, size, gx, gy)
            bytes[o] = UInt8((min(max(0.5 + 0.5 * fine.u[y * tx + x] / vmax, 0), 1) * 255).rounded())
            bytes[o + 1] = UInt8((min(max(0.5 + 0.5 * fine.v[y * tx + x] / vmax, 0), 1) * 255).rounded())
        } }
        // where the wind converges, particles would crowd together: how much it does, against its own speed, from
        // -1 where it spreads to 1 (0.5 is neither), for the streaks to brighten by
        for y in 0..<ty { for x in 0..<tx {
            let (l, r, d, t) = (y * tx + max(x - 1, 0), y * tx + min(x + 1, tx - 1), max(y - 1, 0) * tx + x, min(y + 1, ty - 1) * tx + x)
            let converging = -(fine.u[r] - fine.u[l] + fine.v[t] - fine.v[d]) / max(hypot(fine.u[y * tx + x], fine.v[y * tx + x]), 1)
            bytes[(y * tx + x) * 4 + 2] = UInt8((min(max(0.5 + 0.5 * converging, 0), 1) * 255).rounded())
        } }
        return (bytes, vmax)
    }

    /// Catmull–Rom interpolation of a grid of `size` columns and rows at a point in grid units, clamped at the edges.
    private static func catmullRom(_ grid: [Float], _ size: (cols: Int, rows: Int), _ x: Float, _ y: Float) -> Float {
        let (cols, rows) = size
        func weights(_ t: Float) -> [Float] {
            [((-t + 2) * t - 1) * t / 2, ((3 * t - 5) * t * t + 2) / 2, ((-3 * t + 4) * t + 1) * t / 2, (t - 1) * t * t / 2]
        }
        let ix = Int(x), iy = Int(y), wx = weights(x - Float(ix)), wy = weights(y - Float(iy))
        var sum: Float = 0
        for b in 0..<4 {
            let row = min(max(iy + b - 1, 0), rows - 1) * cols
            for a in 0..<4 { sum += wx[a] * wy[b] * grid[row + min(max(ix + a - 1, 0), cols - 1)] }
        }
        return sum
    }
}

/// The map under the streaks, drawn once per zoom and place in the wind's own projection: Mercator, at the centre's
/// scale, so `kmAcross` fills the width there, north is up everywhere and shapes are true (a low is round wherever it
/// sits; in a plate carrée one at the top of half a continent was drawn a fifth too wide, and the streaks, which run
/// by the compass, crossed the coasts under them 5° off). Natural Earth's shaded relief ships with the app; NASA's
/// Earth imagery is downloaded as needed and kept on disk.
struct WindMap {
    let centre: CLLocationCoordinate2D, kmAcross: Double, size: CGSize
    /// The texture's pixels to a point: the display's own, so the map is as sharp as the screen.
    var pixels = 1.0

    /// Natural Earth's 1:10m shaded relief (SR_HR, 60 px a degree, public domain, naturalearthdata.com), 3×3 median
    /// filtered and cut into 15° greyscale HEIC tiles: four Int32 (15, 24 columns, 12 rows, pixels a degree), then an
    /// Int32 offset and length for each tile from the north-west, row by row; a length of 0 is open sea. Level ground
    /// and water are grey 205, lit slopes lighter and shaded ones darker. HEIC, since JPEG's blocks showed as a grid
    /// of faint boxes once magnified.
    private static let relief = try? Data(contentsOf: resource("wind-relief.bin"), options: .alwaysMapped)

    /// Kilometres to a radian of longitude, and of Mercator's northing, at a latitude.
    static func radius(at latitude: Double) -> Double { 6378.1 * max(cos(latitude * .pi / 180), 0.05) }
    /// Mercator's northing for a latitude, in radians, and back. Past 88° it runs away to the pole, so it stops there.
    static func northing(_ latitude: Double) -> Double { log(tan(.pi / 4 + min(max(latitude, -88), 88) * .pi / 360)) }
    static func latitude(northing: Double) -> Double { (2 * atan(exp(northing)) - .pi / 2) * 180 / .pi }

    /// Points to a radian of longitude or northing.
    private var scale: Double { Double(size.width) / kmAcross * Self.radius(at: centre.latitude) }

    func point(_ lon: Double, _ lat: Double) -> CGPoint {
        CGPoint(x: size.width / 2 + remainder(lon - centre.longitude, 360) * .pi / 180 * scale,
                y: size.height / 2 + (Self.northing(lat) - Self.northing(centre.latitude)) * scale)
    }

    /// The view's extent in tiles `degrees` across, numbered from 180° W and 90° N.
    private func tiles(_ degrees: Double) -> (columns: ClosedRange<Int>, rows: ClosedRange<Int>) {
        let halfLon = Double(size.width) / 2 / scale * 180 / .pi, up = Double(size.height) / 2 / scale, middle = Self.northing(centre.latitude)
        let west = Int(floor((centre.longitude - halfLon + 180) / degrees)), east = Int(floor((centre.longitude + halfLon + 180) / degrees))
        let north = Int(floor((90 - Self.latitude(northing: middle + up)) / degrees)), south = Int(floor((90 - Self.latitude(northing: middle - up)) / degrees))
        return (west...max(east, west), max(north, 0)...max(south, north, 0))
    }

    /// A context at `pixels` a point, with tiles drawn into it at their places. A tile is even in latitude and the
    /// map isn't, so each is drawn as strips no more than 40 points tall, which keeps it within a tenth of a point of
    /// true at any zoom.
    func draw(grey: Bool, fill: CGFloat, tiles: [(degrees: Double, column: Int, row: Int, image: CGImage)]) -> CGImage? {
        let (w, h) = (Int(Double(size.width) * pixels), Int(Double(size.height) * pixels))
        guard let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: grey ? CGColorSpaceCreateDeviceGray() : CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: grey ? CGImageAlphaInfo.none.rawValue : CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        context.setFillColor(CGColor(gray: fill, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        context.interpolationQuality = .high
        context.setShouldAntialias(false) // tiles meet on whole pixels: anti-aliased edges left a faint dark seam, which sharpening drew out
        for tile in tiles {
            let west = Double(tile.column) * tile.degrees - 180, north = 90 - Double(tile.row) * tile.degrees
            let x = point(west, 0).x * pixels, width = tile.degrees * .pi / 180 * scale * pixels
            let strips = max(Int(ceil((point(west, north).y - point(west, north - tile.degrees).y) / 40)), 1)
            // each strip's edges on whole pixels, the source's and the map's, so strips meet without a seam
            let edges = (0...strips).map { k in
                (source: tile.image.height * k / strips, y: (point(west, north - tile.degrees * Double(k) / Double(strips)).y * pixels).rounded())
            }
            for (top, bottom) in zip(edges, edges.dropFirst()) where top.y > bottom.y {
                guard let strip = tile.image.cropping(to: CGRect(x: 0, y: top.source, width: tile.image.width, height: bottom.source - top.source)) else { continue }
                context.draw(strip, in: CGRect(x: x, y: bottom.y, width: width, height: top.y - bottom.y))
            }
        }
        return context.makeImage()
    }

    /// The shaded relief as a greyscale texture.
    func shadedRelief() -> SKTexture? {
        guard let data = Self.relief else { return nil }
        return data.withUnsafeBytes { raw in
            let int = { Int(raw.load(fromByteOffset: $0 * 4, as: Int32.self)) }
            let (degrees, cols) = (Double(int(0)), int(1))
            let span = tiles(degrees)
            let images: [(Double, Int, Int, CGImage)] = span.rows.filter { $0 < int(2) }.flatMap { j in span.columns.compactMap { i in
                let tile = j * cols + (i % cols + cols) % cols
                let (start, length) = (int(4 + tile * 2), int(5 + tile * 2))
                guard length > 0, let source = CGImageSourceCreateWithData(Data(raw[start..<start + length]) as CFData, nil),
                      let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
                return (degrees, i, j, image)
            } }
            return draw(grey: true, fill: 206.0 / 255, tiles: images).map { SKTexture(cgImage: $0) }
        }
    }

    /// The Earth tiles the view needs, coarsest layer first, each layer at the level that gives about a pixel of the
    /// texture to each of its own, or its finest; a finer layer only where the coarser one runs out of detail at a
    /// pixel a point (Landsat in a town: over a region it would be a second, patchier Earth).
    func earthTiles(_ layers: [Imagery]) -> [(level: Int, column: Int, row: Int, base: Bool, remote: URL, file: URL)] {
        let perDegree = scale / Self.radius(at: centre.latitude) * 111.32 // points a degree of latitude, at the centre
        let wanted = max(Int(ceil(log2(perDegree * 288 / 512))), 0), sharp = max(Int(ceil(log2(perDegree * pixels * 288 / 512))), 0)
        var found: [(Int, Int, Int, Bool, URL, URL)] = []
        for (k, layer) in layers.enumerated() where k == 0 || layer.over || wanted > layers[k - 1].finest {
            let level = min(layer.sharp ? sharp : wanted, layer.finest), degrees = 288 / pow(2, Double(level))
            let span = tiles(degrees), count = (columns: Int(ceil(360 / degrees)), rows: Int(ceil(180 / degrees)))
            // a view across the date line takes its columns from the map's other edge, and keeps their own numbers to
            // be drawn by: from level 2 up, well below any zoom's, the columns fill 360° exactly
            for j in span.rows where j < count.rows { for i in span.columns {
                let tile = layer.tile(level: level, row: j, column: (i % count.columns + count.columns) % count.columns)
                found.append((level, i, j, k == 0, tile.remote, tile.file))
            } }
        }
        return found
    }

    /// NASA's Earth imagery from the tiles on disk; nil before any have downloaded. With `detail`, sharpened, which
    /// brings out rivers, towns, lake shores and ridges and leaves the mean brightness where it was, so the streaks
    /// still lead.
    /// `ponytail:` drawn on the main thread, 170 ms for half a continent on a Retina display (50 tiles); off it if
    /// switching to Wind is ever seen to hitch.
    func earth(_ layers: [Imagery], detail: Bool = false) -> SKTexture? {
        let images: [(Double, Int, Int, CGImage)] = earthTiles(layers).compactMap { tile in
            guard let source = CGImageSourceCreateWithURL(tile.file as CFURL, nil),
                  let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
            try? FileManager.default.setAttributes([.modificationDate: Date()], ofItemAtPath: tile.file.path) // drawn now: the last to go (`EarthTiles.prune`)
            // a finer layer's black is where it has no data (Landsat's sea), so the layer under it shows there
            return (288 / pow(2, Double(tile.level)), tile.column, tile.row,
                    tile.base ? image : image.copy(maskingColorComponents: [0, 6, 0, 6, 0, 6]) ?? image)
        }
        guard !images.isEmpty, var image = draw(grey: false, fill: 0, tiles: images) else { return nil }
        // a layer magnified many times over with nothing finer on top (the night's lights in a town, 7 points to each
        // of their pixels) is blurred by half a pixel of its own, or its lights are squares
        let magnified = scale / Self.radius(at: centre.latitude) * 111.32 * 288 / 512 / pow(2, Double(layers[0].finest))
        if layers.count == 1, magnified > 2 {
            let soft = CIImage(cgImage: image).clampedToExtent().applyingGaussianBlur(sigma: 0.5 * magnified * pixels)
            image = Self.imaging.createCGImage(soft, from: CGRect(x: 0, y: 0, width: image.width, height: image.height)) ?? image
        }
        return SKTexture(cgImage: detail ? Self.sharpened(image, radius: 8 * pixels) ?? image : image) // 8 points wide
    }

    /// An image sharpened by an unsharp mask `radius` pixels wide: edges and small features stand out, and the
    /// brightness of any area larger than that stays where it was.
    static func sharpened(_ image: CGImage, radius: Double = 8) -> CGImage? {
        let sharp = CIImage(cgImage: image).applyingFilter("CIUnsharpMask", parameters: [kCIInputRadiusKey: radius, kCIInputIntensityKey: 1.5])
        return imaging.createCGImage(sharp, from: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    }

    private static let imaging = CIContext(options: [.cacheIntermediates: false])
}

/// NASA imagery from GIBS, the Global Imagery Browse Services (public domain; no key), in geographic tiles of 512 px:
/// a level-n tile is 288/2ⁿ degrees across, counted from 180° W and 90° N. Most of it never changes, so tiles are kept
/// until there are 200 MB of them (`EarthTiles.prune`); the satellite's are kept for its one day.
struct Imagery {
    let name: String, path: String, format: String, finest: Int
    /// Drawn over the layer under it at every zoom, not only where that one runs out of detail.
    var over = false
    /// Fetched a level finer on a Retina display, where it has one, for a pixel of its own to each of the screen's.
    /// Not the night's lights, soft glows whose PNG tiles are 400 KB each, nor the satellite's clouds.
    var sharp = true

    /// Blue Marble Next Generation: a cloud-free Earth, 500 m a pixel.
    static let blueMarble = Imagery(name: "day", path: "BlueMarble_NextGeneration/default/500m", format: "jpeg", finest: 7)
    /// Landsat, from the Global Web-Enabled Landsat Data (NASA and USGS, 2000): 30 m a pixel, for the town zoom, where
    /// Blue Marble's pixels are 7 points across. Its sea is black.
    static let landsat = Imagery(name: "landsat", path: "Landsat_WELD_CorrectedReflectance_TrueColor_Global_Annual/default/2000-12-01/31.25m",
                                 format: "jpeg", finest: 11)
    /// Black Marble: the city lights at night, from VIIRS in 2016, 500 m a pixel.
    static let blackMarble = Imagery(name: "night", path: "VIIRS_Black_Marble/default/2016-01-01/500m", format: "png", finest: 7, sharp: false)

    /// Blue Marble's shaded relief with the sea floor: a physical map, 500 m a pixel.
    static let terrain = Imagery(name: "terrain", path: "BlueMarble_ShadedRelief_Bathymetry/default/500m", format: "jpeg", finest: 7)
    /// Yesterday as NOAA-20's VIIRS saw it, with its real clouds (NASA LANCE corrected reflectance, 250 m a pixel):
    /// today's is still being filled in, pass by pass. Its black gaps between passes show Blue Marble under it.
    static var satellite: Imagery {
        Imagery(name: "satellite/\(yesterday)", path: "VIIRS_NOAA20_CorrectedReflectance_TrueColor/default/\(yesterday)/250m",
                format: "jpeg", finest: 8, over: true, sharp: false)
    }
    private static var yesterday: String { Date(timeIntervalSinceNow: -86400).ISO8601Format(.iso8601.year().month().day()) }

    /// Deletes the satellite's earlier days.
    static func forgetOtherDays() {
        let folder = WindField.folder.appending(path: "earth/satellite")
        for day in (try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? [] where day != yesterday {
            try? FileManager.default.removeItem(at: folder.appending(path: day))
        }
    }

    /// The layers for a Background choice, coarsest first: a finer layer adds detail at the town zoom.
    static func layers(_ background: Int) -> [Imagery] {
        [[], [], [blueMarble, landsat], [blackMarble], [terrain, landsat], [blueMarble, satellite]][min(max(background, 0), 5)]
    }

    /// A tile's address, and where it's kept.
    func tile(level: Int, row: Int, column: Int) -> (remote: URL, file: URL) {
        (URL(string: "https://gibs.earthdata.nasa.gov/wmts/epsg4326/best/\(path)/\(level)/\(row)/\(column).\(format)")!,
         WindField.folder.appending(path: "earth/\(name)/\(level)/\(row)-\(column).\(format)"))
    }
}

/// Downloads GIBS tiles to disk, once each however many displays ask, and tells everyone who asked when a batch lands.
@MainActor final class EarthTiles {
    static let shared = EarthTiles()
    private var pending: Set<URL> = []
    private var waiting: [@MainActor () -> Void] = []

    func fetch(_ tiles: [(remote: URL, file: URL)], done: @escaping @MainActor () -> Void) {
        waiting.append(done)
        let wanted = tiles.filter { !pending.contains($0.file) }
        guard !wanted.isEmpty else { return }
        pending.formUnion(wanted.map(\.file))
        Task {
            await withTaskGroup(of: Void.self) { group in
                for tile in wanted {
                    group.addTask {
                        guard let (data, response) = try? await URLSession.shared.data(from: tile.remote),
                              (response as? HTTPURLResponse)?.statusCode == 200 else { return }
                        try? FileManager.default.createDirectory(at: tile.file.deletingLastPathComponent(), withIntermediateDirectories: true)
                        try? data.write(to: tile.file)
                    }
                }
            }
            Task.detached(priority: .utility) { Self.prune() }
            pending.subtract(wanted.map(\.file))
            let calls = waiting
            waiting = []
            for call in calls { call() }
        }
    }

    /// Tiles are kept until there are 200 MB of them, about nine places at every zoom and background on a Retina
    /// display. Past that the ones drawn longest ago go, down to 150 MB, and are fetched again if their place is
    /// ever shown: `WindMap.earth` marks each tile it draws.
    nonisolated static func prune(_ folder: URL = WindField.folder.appending(path: "earth"), over limit: Int = 200_000_000) {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        let files = (FileManager.default.enumerator(at: folder, includingPropertiesForKeys: Array(keys))?.allObjects as? [URL] ?? []).compactMap { file -> (file: URL, size: Int, drawn: Date)? in
            guard let values = try? file.resourceValues(forKeys: keys), values.isRegularFile == true,
                  let size = values.fileSize, let drawn = values.contentModificationDate else { return nil }
            return (file, size, drawn)
        }
        var total = files.reduce(0) { $0 + $1.size }
        guard total > limit else { return }
        for old in files.sorted(by: { $0.drawn < $1.drawn }) where total > limit * 3 / 4 {
            try? FileManager.default.removeItem(at: old.file)
            total -= old.size
        }
    }
}
