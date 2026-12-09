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
    /// 30 fps on any power: a streak's head moves 1 to 4 device pixels a frame at 30 (up to 6 over a town), along its
    /// own line with a continuous tail behind it, and 60 only doubled the cost (docs/wind.md, Performance).
    let mainsRate: Int? = 30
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
    /// Which wind: the surface's, at 10 m; the wind about 1.5 km up, at 850 hPa, which carries the low cloud and the
    /// weather with it; or about 10 km up, at 250 hPa, the jet stream. Not for a town, which the wind higher up
    /// crosses as one even stream. (`Unfinished.height`.)
    nonisolated static let height = Knob(key: "wind.height", label: "Height", range: 0...2, standard: 0, section: "Map",
                                         format: .choice(["Surface", "Cloud level", "Jet stream"]), shownWhen: zoom.key)
    /// A streak's pace at each height against the surface's: the wind at cloud level runs about twice as fast as the
    /// surface's and the jet stream's seven times, and at the surface's pace the jet's streaks crossed the screen in
    /// a second.
    nonisolated static let paces: [Float] = [1, 0.45, 0.15]
    /// Lines of equal pressure over the map, with the highs and lows marked (`Isobars`): off unless turned on, and
    /// not for a town, which is narrower than the gap between two lines. (`Unfinished.isobars`.)
    nonisolated static let isobars = Knob(key: "wind.isobars", label: "Isobars", range: 0...1, standard: 0, section: "Map",
                                          format: .toggle, shownWhen: zoom.key)
    nonisolated static let knobs = rows()

    /// The rows Settings lists, with those of the looks being built only while they are offered.
    nonisolated static func rows(height: Bool = offers(.height), isobars: Bool = offers(.isobars), places: Bool = offers(.places)) -> [Knob] {
        WindPlace.rows(zoom, offered: places) + (height ? [Self.height] : []) + (isobars ? [Self.isobars] : [])
            + [background, opacity, brightness, saturation, look, speed, length, density, wash]
    }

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
    /// Four warmer ones, from Dave's picks of 2026-12-08: a fire, a dusk, the northern lights and a ship's
    /// instruments. Listed, and among Random's, only while they are offered (`Unfinished.palettes`).
    nonisolated static let morePalettes: [(name: String, stops: [SIMD3<Float>])] = [
        ("Ember", [[0.45, 0.10, 0.06], [0.85, 0.28, 0.08], [1.00, 0.62, 0.20], [1.00, 0.93, 0.70]]),
        ("Sunset", [[0.30, 0.12, 0.50], [0.80, 0.22, 0.50], [1.00, 0.55, 0.30], [1.00, 0.92, 0.70]]),
        ("Aurora", [[0.30, 0.14, 0.50], [0.12, 0.55, 0.50], [0.40, 0.95, 0.55], [0.92, 1.00, 0.85]]),
        ("Brass", [[0.35, 0.24, 0.08], [0.70, 0.50, 0.14], [0.96, 0.78, 0.34], [1.00, 0.96, 0.80]]),
    ]
    /// The palettes there are to pick from.
    nonisolated static func offered(more: Bool = offers(.palettes)) -> [(name: String, stops: [SIMD3<Float>])] {
        palettes + (more ? morePalettes : [])
    }
    /// A palette's stops by its name, of those offered; any other name, the empty one for Random among them, is one
    /// of them at random. So Random never lands on a palette that isn't listed, and nor does one stored while it was.
    nonisolated static func stops(named name: String, more: Bool = offers(.palettes)) -> [SIMD3<Float>] {
        let all = offered(more: more)
        return (all.first { $0.name == name } ?? all.randomElement()!).stops
    }
    nonisolated static let paletteOptions = offered().map { ($0.name, Array($0.stops[1...]), Array($0.stops[..<3])) }

    private let field = SKMutableTexture(size: CGSize(width: WindField.texels.x, height: WindField.texels.y))
    private let uniforms = (clock: SKUniform(name: "u_clock", float: 0), vmax: SKUniform(name: "u_vmax", float: 10),
                            rect: SKUniform(name: "u_rect", vectorFloat4: .zero), trail: SKUniform(name: "u_trail", float: 2),
                            density: SKUniform(name: "u_density", float: 0.6), brush: SKUniform(name: "u_brush", float: 1),
                            pace: SKUniform(name: "u_pace", float: 5), wash: SKUniform(name: "u_wash", float: 0.1), ref: SKUniform(name: "u_ref", float: 8))
    /// The background's kind (1 relief, 2 day, 3 night) and its sliders.
    private let ground = (kind: SKUniform(name: "u_kind", float: 0), opacity: SKUniform(name: "u_opacity", float: 0.35),
                          brightness: SKUniform(name: "u_brightness", float: 1), saturation: SKUniform(name: "u_saturation", float: 0.4))
    private var clockTime: Double = 0, lastUpdate: TimeInterval?, sinceField: TimeInterval = 0
    private var zoomShown = -1, backgroundShown = -1, heightShown = 0, placeShown = -1, mapCentre = CLLocationCoordinate2D()
    /// The isobars' layer, between the map and the streaks, while their switch is on; and what it was drawn from.
    private var lines: SKSpriteNode?, linesWanted = false, linesDrawn = ""
    private let dark = systemIsDark, base: SIMD3<Float>
    /// The display's pixels to a point, which the map is drawn at.
    private lazy var pixels = Double(NSScreen.screens.first { $0.frame.size == size }?.backingScaleFactor ?? 2)
    private let map = SKSpriteNode()
    private lazy var mapShader = SKShader(source: Self.mapSource, uniforms: [
        SKUniform(name: "u_base", vectorFloat3: base), SKUniform(name: "u_dark", float: dark ? 1 : 0),
        ground.kind, ground.opacity, ground.brightness, ground.saturation,
    ])
    /// The map's shader at a place in Dark Mode, with the picture's pale land held down (`WindPlace.held`): a copy,
    /// since the map's own is not to change by a bit.
    private lazy var heldShader = SKShader(source: WindPlace.held(Self.mapSource), uniforms: mapShader.uniforms)

    override init(size: CGSize) {
        let stops = Self.stops(named: UserDefaults.standard.string(forKey: "wind.palette") ?? "Midnight") // empty is Random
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
        let height = Self.offers(.height) ? Int(Self.height.value) : 0, lined = Self.offers(.isobars) && Self.isobars.value > 0.5
        let climbed = height != heightShown || lined != linesWanted
        (heightShown, linesWanted) = (height, lined)
        guard wanted.zoom != zoomShown || wanted.background != backgroundShown || wanted.place != placeShown else {
            if climbed { showField() }
            return
        }
        let rezoom = wanted.zoom != zoomShown || wanted.place != placeShown // another place is another map and another grid, as a zoom is
        (zoomShown, backgroundShown, placeShown) = wanted
        drawMap()
        fetchEarth()
        if rezoom {
            // the grid is 1.2 of the screen's longer side across and 0.8 up, centred on you
            let across = Float(max(size.width, size.height))
            uniforms.rect.vectorFloat4Value = [Float(size.width) / 2 - 0.6 * across, Float(size.height) / 2 - 0.4 * across, 1.2 * across, 0.8 * across]
            if view != nil { poll() } // not from init: the render tests would fetch, from a guessed place, into the app's cache
        }
        if rezoom || climbed { showField() }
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
        map.shader = map.texture == nil ? nil : WindPlace.holds(drawn, place: placeShown, dark: dark) ? heldShader : mapShader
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
    static let mapSource = """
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

    /// The wind now, blended between forecast hours, into the texture: at the Height picked where the forecast has
    /// it, and the surface's where it hasn't (a town's never has, nor one fetched before the menu was offered).
    private func showField() {
        let forecast = WindField.shared.forecast(zoom: zoomShown), centre = forecast.centre
        if centre.latitude != mapCentre.latitude || centre.longitude != mapCentre.longitude {
            drawMap()
            fetchEarth()
        }
        let level = heightShown <= forecast.aloft.count ? heightShown : 0
        let shown = forecast.at(height: level), (bytes, vmax, strong) = WindField.texels(shown, at: Date())
        uniforms.vmax.floatValue = vmax
        // pt/s per m/s: faster close up, as nullschool does, or a town looks frozen; and slower for the faster winds higher up
        uniforms.pace.floatValue = [14, 8, 5][zoomShown] * Self.paces[level]
        // what counts as strong: the forecast's strongest wind, or a fresh breeze if it has none. A town's wind is
        // much the same across the screen, so there it takes a strong breeze: a gentle day is drawn gentle, where
        // against its own modest best every day was drawn at full brightness. Higher up a fresh breeze is as much
        // faster as the pace is slower. At a place it is what all but a hundredth of the forecast stays under
        // (`WindPlace.strong`).
        uniforms.ref.floatValue = max(placeShown == 0 ? strong : WindPlace.strong(shown), (zoomShown == 0 ? 12 : 8) / Self.paces[level])
        field.modifyPixelData { data, length in bytes.withUnsafeBytes { data?.copyMemory(from: $0.baseAddress!, byteCount: min(length, $0.count)) } }
        drawIsobars(forecast)
    }

    /// The isobars for now, while their switch is on and the forecast has the pressure (a town's never has): drawn
    /// again when the zoom, the forecast or the minute has changed, a minute being a third of a point of a low's
    /// travel, and shared by every display of a size. Gone with the switch.
    private func drawIsobars(_ forecast: WindField.Forecast) {
        guard linesWanted, !forecast.pressure.isEmpty else {
            lines?.removeFromParent()
            (lines, linesDrawn) = (nil, "")
            return
        }
        let now = Date(), rect = uniforms.rect.vectorFloat4Value
        let drawn = "wind isobars \(zoomShown) \(forecast.times[0]) \(forecast.centre.latitude) \(forecast.centre.longitude) "
            + "\(Int(now.timeIntervalSince1970 / 60)) \(size.width) \(size.height) \(pixels) \(dark)"
        guard drawn != linesDrawn else { return }
        linesDrawn = drawn
        let texture = sharedTexture(drawn) { [size, pixels, dark] in
            Isobars.fine(forecast, at: now).flatMap {
                Isobars.image($0, size: size, pixels: pixels, over: CGRect(x: Double(rect.x), y: Double(rect.y), width: Double(rect.z), height: Double(rect.w)), dark: dark)
            }.map { SKTexture(cgImage: $0) } ?? SKTexture()
        }
        if lines == nil {
            let layer = SKSpriteNode()
            layer.anchorPoint = .zero
            insertChild(layer, at: children.firstIndex { $0 is SKEffectNode } ?? children.count)
            lines = layer
        }
        lines?.texture = texture
        lines?.size = size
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
            // a place asks for its forecast as soon as it may, where home waits for its five minutes: the breeze it
            // shows until its first lands is made up, and its first look is for the full grid once it has stayed. The
            // forecast alone: the map's pictures keep to the five minutes
            if placeShown != 0, view != nil { WindField.shared.poll(zoom: zoomShown) }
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
/// widths by 0.8 at the zoom's span: the next 24 hours, fetched every 6 hours for the zoom on screen (or now, with
/// Refresh Now), serving every display. For a town or a region it is Open-Meteo's best model for the
/// place (HRRR's 3 km in the US); for half the continent, where the points are 90 km apart, it is NOAA's global GFS
/// alone: the best-model mix changes model at each one's border (HRRR stops in mid-Canada) and a point of a 3 km
/// model that falls on a lake or an estuary reads twice its neighbours, so the map was blotches the size of a grid
/// cell and rings round them, where GFS's 13 km cells give the lows, fronts and lake winds as they lie (both rendered
/// from the same hour, 2026-12-03). Open-Meteo counts each point as one of its free 10,000 calls a
/// day, so the grid is as coarse as each zoom allows: 12 × 8 for a town (points 9 km apart, as fine as the models
/// there), and 24 × 16 for a region, where 12 × 8 lost real structure: a low's tight spiral became a broad bend,
/// and a region's eddies and fast lanes over lakes smoothed away (both checked side by side, 2026-09-30). Half the
/// continent has 47 × 31 since 2026-12-08, points 90 km apart where they were 180: GFS has the wind over each
/// Great Lake and the edge of a front to show there. Its 1,457 points are fetched twice a day with 48 hours ahead,
/// in four requests a minute apart (`requests`). That's at most 384, 1,536 or 2,914 calls a day, and `WindCalls`
/// keeps the count. The wind blends from hour to hour, keeps going offline, and the last forecast for each zoom is
/// cached on disk so it shows at once. While the Height menu is offered a region's and half the continent's
/// requests ask for the wind at 850 and 250 hPa too, and while the isobars are for the pressure at sea level, at no
/// more calls: a point is one call for up to ten variables.
@MainActor final class WindField {
    /// The field of the place picked in Settings (`WindPlace.field`): where you are, or one of the places, each with
    /// forecasts and a last try of its own. Anything counted across them all can't be kept in one of these.
    static var shared: WindField { WindPlace.field }
    /// Which place this is the field of: 0 for where you are.
    let place: Int
    private let folder: URL

    /// The count of calls is the one beside the forecasts, whichever place this is, unless a test hands in its own.
    init(place: Int = 0, folder: URL = WindField.folder, calls: WindCalls? = nil) {
        (self.place, self.folder) = (place, folder)
        self.calls = calls ?? WindCalls(file: folder.appending(path: "wind-calls.json"))
    }
    /// Posted when a new forecast lands.
    static let changed = Notification.Name("WindField.changed")
    static let texels = (x: 93, y: 61)
    /// Kilometres across the screen at each zoom.
    static let spans: [Double] = [100, 800, 3500]
    /// How soon Refresh Now can ask again.
    static let cooldown: TimeInterval = 15 * 60

    /// The grid's columns and rows at a zoom.
    static func grid(_ zoom: Int) -> (cols: Int, rows: Int) { [(12, 8), (24, 16), (47, 31)][zoom] }

    /// How long a zoom's forecast serves before the next, and the hours ahead it asks for. Half the continent's
    /// grid is four times a region's, so it comes half as often with twice as far ahead.
    static func schedule(_ zoom: Int) -> (every: TimeInterval, hours: Int) { zoom == 2 ? (12 * 3600, 48) : (6 * 3600, 24) }

    /// The grid's points, by their place in it, in the requests they are asked for in. Open-Meteo allows 600 calls a
    /// minute and a point is a call, so half the continent's 1,457 go in four requests, a minute apart
    /// (`WindCalls`): first every other point of every other row, which is the 24 × 16 grid of before 2026-12-08,
    /// the whole view at half the detail, shown as soon as it lands if there is nothing real to show; then the rest
    /// in three. None is longer than the 384 points Open-Meteo has always taken from Wind as one address.
    static func requests(_ zoom: Int) -> [[Int]] {
        let (cols, rows) = grid(zoom), all = Array(0..<cols * rows)
        guard zoom == 2 else { return [all] }
        let coarse = all.filter { $0 % cols % 2 == 0 && $0 / cols % 2 == 0 }, rest = all.filter { $0 % cols % 2 == 1 || $0 / cols % 2 == 1 }
        let size = (rest.count + 2) / 3
        return [coarse] + stride(from: 0, to: rest.count, by: size).map { Array(rest[$0..<min($0 + size, rest.count)]) }
    }

    /// Hourly wind at each grid point, west to east then south to north, in m/s toward east and north, around `centre`.
    struct Forecast {
        var centre: CLLocationCoordinate2D, cols: Int, rows: Int, times: [Double] = [], u: [[Float]] = [], v: [[Float]] = []
        /// What its reply held, by Open-Meteo's names.
        var held: Set<String> = []
        /// The wind higher up, as `u` and `v`, where the reply has it: at 850 hPa, then at 250.
        var aloft: [(u: [[Float]], v: [[Float]])] = []
        /// The pressure at sea level in hPa, at each hour and point, where the reply has it at every one.
        var pressure: [[Float]] = []

        /// The forecast with the wind at a height as its wind: 0 the surface, 1 cloud level, 2 the jet stream.
        func at(height: Int) -> Forecast {
            guard height > 0, height <= aloft.count else { return self }
            var higher = self
            (higher.u, higher.v) = aloft[height - 1]
            return higher
        }

        /// One of its values at a moment, at each point: blended between the forecast hours either side of it.
        func blend(_ hours: [[Float]], at date: Date) -> [Float] {
            let t = date.timeIntervalSince1970
            let h = max((times.lastIndex { $0 <= t } ?? 0), 0), next = min(h + 1, times.count - 1)
            let f = Float(next > h ? min(max((t - times[h]) / (times[next] - times[h]), 0), 1) : 0)
            return zip(hours[h], hours[next]).map { $0 + ($1 - $0) * f }
        }
    }
    private var forecasts: [Int: Forecast] = [:]
    private var lastTry: [Int: Date] = [:], fetching: Set<Int> = []
    private let calls: WindCalls
    /// What a fetch that failed part of the way had landed, and when its first reply came: the next fetch for the
    /// same points goes on from there, since those calls are spent (1,100 of them by half the continent's fourth
    /// request).
    private var landed: [Int: (first: CLLocationCoordinate2D, replies: [[Point]], at: Date)] = [:]
    /// What answers a request in place of Open-Meteo, in a test.
    var transport: (([CLLocationCoordinate2D], Int) async -> [Point]?)?

    /// This place's forecast for a zoom, beside the one for where you are (`WindPlace.file`).
    func file(_ zoom: Int) -> URL { WindPlace.file(folder.appending(path: Self.cache(zoom).lastPathComponent), place: place) }
    /// The middle of this place's map: where you are, or the place's own centre for the zoom.
    private func centre(_ zoom: Int) -> CLLocationCoordinate2D { WindPlace.centre(place, zoom: zoom) ?? Location.shared.coordinate }
    /// Lets go of the forecasts in memory, as its place is left: they are on disk.
    func forget() { forecasts = [:] }

    /// What a zoom's request asks for at each point and hour, by Open-Meteo's names: the wind at 10 m, and for a
    /// region and half the continent the wind at 850 and 250 hPa while the Height menu is offered, and the pressure
    /// at sea level while the isobars are. Whether or not they are picked: a pick then shows at once, and all of it
    /// is seven of the ten variables a point may ask for as one call.
    static func variables(_ zoom: Int, height: Bool = WindScene.offers(.height), isobars: Bool = WindScene.offers(.isobars)) -> [String] {
        ["wind_speed_10m", "wind_direction_10m"]
            + (zoom > 0 && height ? ["wind_speed_850hPa", "wind_direction_850hPa", "wind_speed_250hPa", "wind_direction_250hPa"] : [])
            + (zoom > 0 && isobars ? ["pressure_msl"] : [])
    }

    /// Where a zoom's last forecast is kept (`Forecast.kept`). `-3` since 2026-12-08, when half the continent's grid
    /// went to 47 × 31 and the cache from the reply's own JSON to a property list. The replies kept before, as
    /// `wind-<zoom>.json` until 2026-12-03 and `wind-<zoom>-2.json` after, are deleted as their successors land.
    private static func cache(_ zoom: Int) -> URL { folder.appending(path: "wind-\(zoom)-3.plist") }

    /// Fetches the forecast for a zoom once what we have is as old as its `schedule` allows, for somewhere else or
    /// without something `variables` now asks for, at most every 10 minutes however many displays ask; or now with `force` (Refresh Now), if the last try was over
    /// `cooldown` ago. Not at all while the day's or the hour's share of Open-Meteo's allowance is spent
    /// (`WindCalls`): what is cached shows on. Posts `changed` once a new one has landed.
    func poll(zoom: Int, force: Bool = false) {
        // not while one is on its way: a request can wait minutes for its turn (`ask`), longer than a place waits to ask again
        guard !fetching.contains(zoom), let points = wanted(zoom: zoom, force: force) else { return }
        lastTry[zoom] = Date()
        fetching.insert(zoom)
        let file = file(zoom), folder = folder
        Task {
            await fetch(points, zoom: zoom, into: file)
            fetching.remove(zoom)
            WindPlace.prune(folder)
        }
    }

    /// Asks Open-Meteo for a zoom's points, a request at a time as `requests` splits them, and keeps the forecast, in
    /// memory and on disk; or for a place's first look, in one. Half the continent takes a little over three minutes, its requests a minute apart. Gives
    /// up at a request that fails, keeping what had landed, and the next fetch for the same points within three
    /// hours goes on from there: a lid closed or an hour's allowance spent part of the way doesn't cost the calls
    /// twice. Returns the replies as one, for a test to keep.
    @discardableResult func fetch(_ points: [CLLocationCoordinate2D], zoom: Int, into file: URL) async -> [Point]? {
        // fewer points than the zoom's grid: a place's first look, one request on a grid of its own (`WindPlace.first`),
        // which leaves what a fetch in full had landed for that fetch to go on from
        let look = points.count != Self.grid(zoom).cols * Self.grid(zoom).rows
        let requests = look ? [Array(points.indices)] : Self.requests(zoom), (cols, rows) = look ? WindPlace.first : Self.grid(zoom)
        var replies: [[Point]] = [], began = Date()
        if !look {
            if let had = landed[zoom], had.first.latitude == points[0].latitude, had.first.longitude == points[0].longitude,
               abs(Date().timeIntervalSince(had.at)) < 3 * 3600 {
                (replies, began) = (had.replies, had.at)
            }
            landed[zoom] = nil
        }
        for request in requests.dropFirst(replies.count) {
            let asked = request.map { points[$0] }
            guard let reply = if let transport { await transport(asked, zoom) } else { await ask(asked, zoom: zoom) } else {
                if !replies.isEmpty { landed[zoom] = (points[0], replies, began) }
                return nil
            }
            replies.append(reply)
            // nothing real to show yet, or only a place's first look, which is coarser still: the first of several
            // requests is the whole view on a grid half as fine
            if (forecasts[zoom]?.cols ?? 0) < (cols + 1) / 2, requests.count > 1, let coarse = Self.forecast(from: reply, cols: (cols + 1) / 2, rows: (rows + 1) / 2) {
                show(coarse, zoom: zoom)
            }
        }
        let landed = await Task.detached { [replies] () -> ([Point], Forecast, Data)? in
            let reply = Self.gathered(replies, from: requests)
            return Self.forecast(from: reply, cols: cols, rows: rows).map { (reply, $0, $0.kept) }
        }.value
        guard let (reply, forecast, data) = landed else { return nil }
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? data.write(to: file)
        for earlier in ["wind-\(zoom).json", "wind-\(zoom)-2.json"] { // the replies kept before 2026-12-08
            try? FileManager.default.removeItem(at: file.deletingLastPathComponent().appending(path: earlier))
        }
        show(forecast, zoom: zoom)
        return reply
    }

    /// Takes a forecast as a zoom's and tells the scenes showing it.
    func show(_ forecast: Forecast, zoom: Int) {
        forecasts[zoom] = forecast
        NotificationCenter.default.post(name: Self.changed, object: nil)
    }

    /// The replies to a zoom's `requests` as one reply, in the grid's order and on the first reply's hours. A
    /// reply's hours run from the hour it was asked in, so one asked after the hour has turned (one fetch in twenty
    /// of half the continent's straddles it, and one that went on from an earlier try may be hours on) starts later:
    /// each of its values is moved to the hour it is for, or its points would be drawn an hour ahead of the rest.
    nonisolated static func gathered(_ replies: [[Point]], from requests: [[Int]]) -> [Point] {
        var merged = [Point?](repeating: nil, count: requests.joined().count)
        let start = replies.first?.first?.hourly["time"]?.first ?? nil
        for (request, reply) in zip(requests, replies) {
            let own = reply.first?.hourly["time"]?.first ?? nil
            let late = start.flatMap { start in own.map { Int((($0 - start) / 3600).rounded()) } } ?? 0
            for (place, point) in zip(request, reply) {
                merged[place] = late == 0 ? point : Point(latitude: point.latitude, longitude: point.longitude, hourly: point.hourly.mapValues { hours in
                    hours.indices.map { hours[min(max($0 - late, 0), hours.count - 1)] }
                })
            }
        }
        return merged.compactMap { $0 }
    }

    /// A request's turn: waits until the minute has room for its points (`WindCalls`), then counts them and gives when;
    /// or nil if by then the day or the hour has none. Asked here as each request goes and not only as its fetch began
    /// (`wanted`): a fetch begun while another's requests were still waiting their turn (a place's, home's, the other
    /// zoom's) saw the count without them, and together they would have passed it.
    func turn(_ count: Int) async -> Date? {
        while !calls.fits(count) { try? await Task.sleep(for: .seconds(5)) }
        guard calls.allows(count) else { return nil }
        let sent = Date()
        calls.add(count, at: sent)
        return sent
    }

    /// One request: the hourly wind at some points, sent at its `turn`, and not at all if the count has no room. Tried
    /// a second time if it fails, since Open-Meteo refused a connection now and then in the trial of 2026-12-03, and
    /// nil if that fails too. Decoded off the main thread: a reply is up to a megabyte.
    private func ask(_ points: [CLLocationCoordinate2D], zoom: Int) async -> [Point]? {
        var url = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
        url.queryItems = [
            URLQueryItem(name: "latitude", value: points.map { String(format: "%.2f", $0.latitude) }.joined(separator: ",")), // ~1 km, as Weather
            URLQueryItem(name: "longitude", value: points.map { String(format: "%.2f", $0.longitude) }.joined(separator: ",")),
            URLQueryItem(name: "hourly", value: Self.variables(zoom).joined(separator: ",")),
            URLQueryItem(name: "past_hours", value: "1"), URLQueryItem(name: "forecast_hours", value: "\(Self.schedule(zoom).hours)"),
            URLQueryItem(name: "wind_speed_unit", value: "ms"), URLQueryItem(name: "timeformat", value: "unixtime"),
            URLQueryItem(name: "cell_selection", value: "nearest"),
        ] + (zoom == 2 || place != 0 ? [URLQueryItem(name: "models", value: "gfs_global")] : []) // one model for half a continent, see the type's note, and for a place's region
        guard let sent = await turn(points.count) else { return nil }
        for wait in [0, 20] {
            try? await Task.sleep(for: .seconds(wait))
            guard let (data, response) = try? await URLSession.shared.data(from: url.url!), (response as? HTTPURLResponse)?.statusCode == 200,
                  let reply = await Task.detached(operation: { try? JSONDecoder().decode([Point].self, from: data) }).value,
                  reply.count == points.count else { continue }
            return reply
        }
        calls.add(-points.count, at: sent) // it never arrived, so Open-Meteo didn't count it either
        return nil
    }

    /// The grid's points `poll` would ask for now, or nil while it should not: what it has is still good and for
    /// here, it asked too lately, or the day's or the hour's share of the allowance is spent. A place with nothing
    /// real to show asks again after `WindPlace.retry`; one only just picked asks for its first look, on a coarser
    /// grid (`WindPlace.grid`), and once it has stayed that look counts as stale.
    func wanted(zoom: Int, force: Bool = false) -> [CLLocationCoordinate2D]? {
        let here = centre(zoom), had = forecast(zoom: zoom), centre = had.centre, grid = WindPlace.grid(zoom, place: place, force: force)
        let spacing = Self.spans[zoom] / 111 / Double(min(Self.grid(zoom).cols, 24)) // degrees, roughly: a 24th of the view, a 12th of a town
        let moved = abs(centre.latitude - here.latitude) > spacing || abs(remainder(centre.longitude - here.longitude, 360)) > spacing
        // made up (nothing on disk, or a cache from another grid, which forecast(zoom:) doesn't keep) counts as stale
        let stale = forecasts[zoom] == nil || abs(Date().timeIntervalSince(updated(zoom: zoom) ?? .distantPast)) > Self.schedule(zoom).every
            || !had.held.isSuperset(of: Self.variables(zoom)) || had.cols < grid.cols
        let since = abs(Date().timeIntervalSince(lastTry[zoom] ?? .distantPast))
        let wait = place != 0 && forecasts[zoom] == nil ? WindPlace.retry : 600
        guard force ? since > Self.cooldown : since > wait && (stale || moved) else { return nil }
        let points = Self.points(around: here, zoom: zoom, grid: grid)
        return calls.allows(points.count) ? points : nil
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

    /// A point of an Open-Meteo reply: the model's cell nearest the one asked for, and each hourly variable asked
    /// for under Open-Meteo's name for it.
    struct Point: Codable {
        var latitude: Double, longitude: Double, hourly: [String: [Double?]]
    }

    /// A forecast from an Open-Meteo reply for a zoom's grid of points.
    static func forecast(from reply: Data, zoom: Int) -> Forecast? {
        let (cols, rows) = grid(zoom)
        return (try? JSONDecoder().decode([Point].self, from: reply)).flatMap { forecast(from: $0, cols: cols, rows: rows) }
    }

    /// A forecast from a reply's points, in the order of a grid of `cols` by `rows`.
    nonisolated static func forecast(from points: [Point], cols: Int, rows: Int) -> Forecast? {
        guard points.count == cols * rows, let times = points.first?.hourly["time"]?.compactMap({ $0 }), !times.isEmpty else { return nil }
        // the middle of the grid; the reply's points are the model's cells nearest the ones asked for
        let first = points[0].longitude
        var forecast = Forecast(centre: CLLocationCoordinate2D(
            latitude: WindMap.latitude(northing: points.map { WindMap.northing($0.latitude) }.reduce(0, +) / Double(points.count)), // the map's middle row
            longitude: first + points.map { remainder($0.longitude - first, 360) }.reduce(0, +) / Double(points.count)),
            cols: cols, rows: rows, times: times, held: Set(points[0].hourly.keys))
        (forecast.u, forecast.v) = wind(points, at: "10m", hours: times.count)
        let higher = ["850hPa", "250hPa"].map { wind(points, at: $0, hours: times.count) }
        // all or nothing: a model without them answers with no values, which would be drawn as a dead calm
        if higher.allSatisfy({ $0.u.joined().contains { $0 != 0 } }) { forecast.aloft = higher }
        let pressure = times.indices.map { h in points.compactMap { ($0.hourly["pressure_msl"]?.dropFirst(h).first ?? nil).map { Float($0) } } }
        if pressure.allSatisfy({ $0.count == points.count }) { forecast.pressure = pressure }
        return forecast
    }

    /// The wind at one of a reply's heights, by Open-Meteo's name for it: its speed and the direction it comes from
    /// as components toward east and north, at each hour and point. Calm where the reply has no value.
    private nonisolated static func wind(_ points: [Point], at height: String, hours: Int) -> (u: [[Float]], v: [[Float]]) {
        var u = [[Float]](repeating: [Float](repeating: 0, count: points.count), count: hours), v = u
        for (p, point) in points.enumerated() {
            let speeds = point.hourly["wind_speed_" + height] ?? [], froms = point.hourly["wind_direction_" + height] ?? []
            for h in 0..<min(hours, speeds.count, froms.count) {
                let speed = speeds[h] ?? 0, from = (froms[h] ?? 0) * .pi / 180
                u[h][p] = Float(-speed * sin(from))
                v[h][p] = Float(-speed * cos(from))
            }
        }
        return (u, v)
    }

    /// The forecast for a zoom, from memory or the disk cache, or a made-up breeze with a low to the north-east.
    func forecast(zoom: Int) -> Forecast {
        if let known = forecasts[zoom] { return known }
        // a place's is kept on whichever grid it was asked on, its first look's or the zoom's own
        if let data = try? Data(contentsOf: file(zoom)), let cached = Forecast(kept: data), place != 0 || (cached.cols, cached.rows) == Self.grid(zoom) {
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
    /// and in blue how hard it converges there, which the shader took four more reads a pixel to find. `strong` is
    /// what brightness and colour take as a strong wind: `vmax`, but for half the continent's finer grid.
    static func texels(_ forecast: Forecast, at date: Date) -> (bytes: [UInt8], vmax: Float, strong: Float) {
        let u = forecast.blend(forecast.u, at: date), v = forecast.blend(forecast.v, at: date)
        var vmax: Float = 3
        for k in forecast.u.indices { for i in forecast.u[k].indices { vmax = max(vmax, hypot(forecast.u[k][i], forecast.v[k][i])) } }
        // A grid finer than 24 × 16 finds single cells far above everything round them (the Rocky Mountain Front at
        // 25 m/s on a night when nothing else passed 19), and the whole map scaled to one of those was a third dimmer
        // than the grid of before drew it. So there a strong wind is the strongest that four neighbouring points
        // share, over the forecast's first day, which is as far as a forecast ran before.
        var strong = vmax
        if forecast.cols > 24 {
            strong = 3
            for k in forecast.u.indices.prefix(25) {
                let speed = zip(forecast.u[k], forecast.v[k]).map { hypot($0, $1) }
                for j in 0..<forecast.rows - 1 { for i in 0..<forecast.cols - 1 {
                    let at = j * forecast.cols + i
                    strong = max(strong, min(speed[at], speed[at + 1], speed[at + forecast.cols], speed[at + forecast.cols + 1]))
                } }
            }
        }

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
        return (bytes, vmax, strong)
    }

    /// Catmull–Rom interpolation of a grid of `size` columns and rows at a point in grid units, clamped at the edges.
    nonisolated static func catmullRom(_ grid: [Float], _ size: (cols: Int, rows: Int), _ x: Float, _ y: Float) -> Float {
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
