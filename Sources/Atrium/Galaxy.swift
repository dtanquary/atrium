import SpriteKit

@MainActor func galaxy(size: CGSize) -> SKScene { Galaxy(size: size) }

/// A spiral galaxy turning slowly in deep space. Each load rolls one after a real galaxy (or the kind pinned in
/// Settings) with its own tilt, orientation, spin and star field. Its arms are logarithmic spirals made of star
/// clouds, with dust lanes along their inner edges and pink star-forming knots just past them, around a glowing
/// bulge and, for barred kinds, a bar. The disc's own stars sparkle as it turns. Left running, it dissolves into
/// a new galaxy every few minutes.
final class Galaxy: SKScene, Trimmable, BatteryPaced {
    nonisolated static let rotation = Knob(key: "galaxy.rotation", label: "Rotation speed", range: 0...4, standard: 1,
                                           section: "Motion")
    nonisolated static let cycleMinutes = Knob(key: "galaxy.cycleMinutes", label: "New galaxy every", range: 0...30,
                                               standard: 10, section: "Colors", format: .minutes)
    /// Its own Brightness is the exposure before the stretch, so it takes only the rest of the shared grade.
    nonisolated static let knobs = [
        Knob(key: "galaxy.brightness", label: "Brightness", range: 0.4...1.8, standard: 1, section: "Look"),
    ] + gradeKnobs("galaxy").filter { $0.key != "galaxy.brightness" } + [
        Knob(key: "galaxy.dust", label: "Dust", range: 0...2, standard: 1, section: "Look"),
        Knob(key: "galaxy.stars", label: "Stars", range: 0...2, standard: 1, section: "Look"), // the sky's, not the galaxy's own
        framing, position, rotation, drift, supernovae, cycleMinutes,
    ]
    /// Now and then one star in the disc flares up over most of a minute and fades over ten.
    nonisolated static let supernovae = Knob(key: "galaxy.supernovae", label: "Supernovae", range: 0...1, standard: 1, section: "Motion", format: .toggle)
    /// How far the view drifts in and out and wanders as the galaxy turns; 0 holds it still.
    nonisolated static let drift = Knob(key: "galaxy.drift", label: "Drift", range: 0...2, standard: 1, section: "Motion")
    /// The whole galaxy fitted to the screen, or a close-up of its middle, twice the size, as Hubble frames M51.
    nonisolated static let framing = Knob(key: "galaxy.framing", label: "Framing", range: 0...1, standard: 0, section: "View",
                                          format: .choice(["Whole galaxy", "Close-up"]))
    /// Where across the screen it sits: to one side leaves the other clear, for a desktop's icons or windows.
    nonisolated static let position = Knob(key: "galaxy.position", label: "Position", range: 0...2, standard: 0, section: "View",
                                           format: .choice(["Center", "Left", "Right"]), order: [1, 0, 2])

    /// A kind of galaxy, after a real one.
    struct Kind {
        let name: String
        /// How many arms and how strong every other one is (below 1 for minor arms between the major ones), their
        /// pitch angle in degrees, the bar's length and the bulge's size in disc radii (0 for no bar), how ragged the
        /// arms are (0 grand design, 1 flocculent), how much dust, and how bright the smooth disc is between the arms
        /// outside the inner disc (0.84 was fitted to M51).
        let arms: Float, minor: Float, pitch: Float, bar: Float, bulge: Float, ragged: Float, dust: Float, disc: Float
        /// The tilt it's rolled within, in degrees from face-on, round the real one's.
        let tilt: ClosedRange<Float>
        /// Its bulge, old disc stars, young arm stars, and the hydrogen-alpha pink of its H II regions.
        let colours: [SIMD3<Float>]
        /// How strong its arms are beside the usual: Sombrero's barely show.
        var gain: Float = 1
        /// A ring in its disc: the ring's radius in disc radii, how strong its dust is, and how strong its star
        /// formation (all 0 for none). Andromeda's is the ring of young stars 10 kpc out; Sombrero's, the dust lane.
        var ring: SIMD3<Float> = .zero

        init(_ name: String, _ arms: Float, _ minor: Float, _ pitch: Float, _ bar: Float, _ bulge: Float, _ ragged: Float, _ dust: Float,
             _ disc: Float, _ tilt: ClosedRange<Float>, _ colours: [SIMD3<Float>], gain: Float = 1, ring: SIMD3<Float> = .zero) {
            (self.name, self.arms, self.minor, self.pitch, self.bar, self.bulge) = (name, arms, minor, pitch, bar, bulge)
            (self.ragged, self.dust, self.disc, self.tilt, self.colours, self.gain, self.ring) = (ragged, dust, disc, tilt, colours, gain, ring)
        }
    }

    /// The kinds, each after a real galaxy. The first six's colours were sampled from ESA/Hubble, ESO and NOIRLab
    /// portraits (M51 heic0506a, M101 heic0602a, M31 noao-m31, NGC 1300 opo0501a, M33 eso1424a) as the stretch shows
    /// them; the rest were set by eye from theirs (M81 heic0710a, M83 heic1403a, M74 heic0719a, M63 potw1536a, M104
    /// opo0328a), since sampling those by machine came out washed.
    nonisolated static let kinds = [
        Kind("Whirlpool", 2, 1, 19, 0, 0.05, 0.2, 1.3, 0.5, 15...25,         // M51 (i ≈ 20°): the classic grand design, strung with H II
             [[1.0, 0.91, 0.80], [0.94, 0.90, 0.87], [0.72, 0.86, 1.0], [1.0, 0.42, 0.50]]),
        Kind("Pinwheel", 4, 1, 27, 0, 0.03, 0.55, 0.8, 0.2, 10...25,        // M101 (i ≈ 18°): face-on, many open, lopsided arms
             [[1.0, 0.93, 0.86], [0.95, 0.93, 0.93], [0.70, 0.82, 1.0], [1.0, 0.50, 0.60]]),
        Kind("Andromeda", 2, 1, 10, 0, 0.17, 0.5, 1.2, 0.84, 72...77,       // M31 (i ≈ 77°): a broad cream bulge, dust in long arcs,
             [[1.0, 0.90, 0.78], [0.86, 0.78, 0.86], [0.74, 0.76, 1.0], [1.0, 0.50, 0.70]], ring: [0.62, 0.5, 0.8]), // a lumpy ring of young stars
        Kind("Milky Way", 4, 0.45, 13, 0.28, 0.09, 0.3, 1.2, 0.5, 0...35,   // ours, from outside: a short bar, two major arms off
                                                                       // its ends (Scutum-Centaurus, Perseus), two minor between
             [[1.0, 0.90, 0.76], [0.92, 0.88, 0.84], [0.72, 0.84, 1.0], [1.0, 0.45, 0.55]]),
        Kind("Great Barred", 2, 1, 17, 0.45, 0.05, 0.1, 1.0, 0.25, 40...50, // NGC 1300 (i ≈ 50°): a long bar with open arms off its ends
             [[1.0, 0.90, 0.84], [0.93, 0.90, 0.97], [0.72, 0.84, 1.0], [1.0, 0.50, 0.60]]),
        Kind("Triangulum", 2, 1, 30, 0, 0.015, 0.9, 0.6, 0.84, 50...56,     // M33 (i ≈ 55°): a flocculent patchwork, rich in H II
             [[1.0, 0.96, 0.90], [0.88, 0.90, 1.0], [0.74, 0.86, 1.0], [1.0, 0.50, 0.56]], gain: 0.6),
        Kind("Bode's", 2, 1, 14, 0, 0.12, 0.15, 0.9, 0.4, 55...62,          // M81 (i ≈ 59°): a big golden bulge, two thin blue arms
             [[1.0, 0.90, 0.74], [0.94, 0.88, 0.80], [0.72, 0.84, 1.0], [1.0, 0.45, 0.55]]),
        Kind("Southern Pinwheel", 4, 0.5, 15, 0.2, 0.05, 0.35, 1.4, 0.5, 15...28, // M83 (i ≈ 24°): a short bar, the most vivid pink and blue
             [[1.0, 0.90, 0.78], [0.94, 0.89, 0.88], [0.68, 0.80, 1.0], [1.0, 0.38, 0.52]]),
        Kind("Phantom", 2, 1, 16, 0, 0.04, 0.35, 1.0, 0.5, 3...12,          // M74 (i ≈ 6°): the textbook face-on grand design
             [[1.0, 0.93, 0.82], [0.92, 0.90, 0.95], [0.70, 0.84, 1.0], [1.0, 0.42, 0.55]]),
        Kind("Sunflower", 4, 1, 16, 0, 0.06, 0.85, 1.3, 0.84, 50...58,      // M63 (i ≈ 55°): flocculent, short arcs wound tight, dusty
             [[1.0, 0.90, 0.72], [0.93, 0.88, 0.90], [0.68, 0.80, 1.0], [1.0, 0.48, 0.52]], gain: 0.75),
        Kind("Sombrero", 2, 1, 8, 0, 0.3, 0.3, 0.9, 0.84, 82...85,          // M104 (i ≈ 84°): a huge bulge over a smooth disc with
             [[1.0, 0.95, 0.88], [0.96, 0.92, 0.86], [0.78, 0.86, 1.0], [1.0, 0.60, 0.60]], gain: 0.25, ring: [0.84, 2.0, 0.15]), // a dust lane round its rim
        Kind("Needle", 2, 1, 12, 0, 0.07, 0.4, 2.2, 0.84, 87.8...89,        // NGC 4565 (i ≈ 87°): edge-on, a dust lane down a thin disc
             [[1.0, 0.88, 0.70], [0.92, 0.86, 0.80], [0.74, 0.84, 1.0], [1.0, 0.50, 0.58]], gain: 0.6),
    ]

    /// Companion galaxies seen beside some kinds, as in their photos: radius, brightness, how round (1) or flattened
    /// it looks, and where it is, in galaxy radii. One that `rides` sits at the end of the strongest arm, `at.x`
    /// radii out, and goes round with it: M51's NGC 5195, joined to M51 by that arm and partly behind it. The others
    /// keep a place along and across the major axis while the disc turns beside them: M31's compact M32 just off its
    /// disc, and the larger, fainter M110 further out.
    nonisolated static let companions: [String: [(at: SIMD2<Float>, radius: Float, brightness: Float, round: Float, rides: Bool)]] = [
        "Whirlpool": [([1.2, 0], 0.15, 1.3, 0.85, true)],
        "Andromeda": [([0.12, -0.5], 0.025, 1.5, 0.8, false), ([-0.3, 0.85], 0.1, 0.25, 0.5, false)],
    ]

    private let knobUniforms: [String: SKUniform]
    private let phase = SKUniform(name: "u_phase", float: 0)
    private let centre = SKUniform(name: "u_centre", vectorFloat2: [0.77, 0.5])
    private let radius = SKUniform(name: "u_radius", vectorFloat2: [0.4, 0.4])
    private let seed = SKUniform(name: "u_seed", vectorFloat4: [0, 0, 0, 0])
    /// Where `frame` puts it, at rest: the view's drift is applied to this each frame (`place`).
    private var rest: (centre: SIMD2<Float>, radius: Float) = ([0.77, 0.5], 0.4)
    /// How long the view has been drifting, in seconds, which the galaxy that takes over carries on from, so the
    /// stars they share don't jump; and how far it drifts (the Drift slider).
    private(set) var drifted = 0.0
    private var driftAmount = 1.0
    /// A supernova: where in the turning disc and how bright, for the shader; how long the one alight has been
    /// (nil for none), and how long until the next, in seconds; and what places and times them.
    private let nova = SKUniform(name: "u_nova", vectorFloat4: [0, 0, 0, 0])
    private var novaLit: Double?
    private var novaIn = 0.0
    private var chance = SplitMix(state: 1)
    private var novae = true
    /// The first companion, for the shader, and where in the turning disc it rides, if it does.
    private let companion = SKUniform(name: "u_comp0", vectorFloat4: [0, 0, 1, 0])
    private var rider: SIMD2<Float>?
    private var spin: Float = 1
    /// How the arms run, to put a supernova on or near one: how many, the cotangent of their pitch, where they start.
    private var arms: (count: Float, wind: Float, from: Float) = (2, 3, 0.1)
    /// How bright the supernova is now, 0 to 1, for the tests.
    var supernova: Float { nova.vectorFloat4Value.z }
    /// How this galaxy's roll has it lie, which `frame` turns into a centre and a size for the screen and Settings:
    /// the cosine of its tilt, the angle of its long axis, how much of the screen's height it may take (0.9 to 1.1),
    /// where it sits in the room left over (each way, -1 to 1), and how far out its light reaches, in its radii.
    private var lie: (tilt: Float, angle: Float, fill: Float, offset: SIMD2<Float>, extent: Float) = (1, 0, 1, .zero, 1.25)
    /// The kind it rolled, and where its sky is taken from, in points: the galaxy that takes over from it keeps the
    /// sky and rolls another kind.
    private(set) var kind = ""
    private(set) var sky: SIMD2<Float> = .zero
    let trim = TrimNode()
    private var turnRate = 1.0
    /// On battery it holds to 12 fps (`BatteryPaced`), or 20 with Rotation over 2×: a point a radius out moves 7.5
    /// device pixels a second at 1× on a 14-inch MacBook Pro (3024 × 1964), so 1.25 a frame at 2× and 12 fps, and
    /// 1.5 at 4× and 20, where 12 would move it 2.5.
    private(set) var batteryRate: Int? = 12 { didSet { batteryRateChanged(from: oldValue) } }
    /// On mains power it holds to 60 fps, so a 120 Hz display draws half the frames: at 60 the outermost arm moves
    /// half a pixel a frame at most (Rotation 4× on a 6K display), and the stars twinkle at 0.41 Hz.
    let mainsRate: Int? = 60
    nonisolated static func batteryRate(rotation: Double) -> Int { rotation > 2 ? 20 : 12 }
    private var lastUpdate: TimeInterval?
    private var scheduledCycle: Double?

    /// A galaxy rolled afresh, or the one to take over from `last`: under the same sky, so the stars hold still
    /// through the dissolve and only the galaxy changes, and of another kind. `probe`, for the tests, draws only the
    /// glow of the H II complexes, white on black.
    init(size: CGSize, after last: Galaxy? = nil, probe: Bool = false) {
        knobUniforms = Dictionary(uniqueKeysWithValues: Self.knobs.map {
            ($0.key, SKUniform(name: "u_" + $0.key.split(separator: ".").last!, float: Float($0.standard)))
        })
        super.init(size: size)
        // ("galaxy.seed" is for the tests, which want the same roll twice; nothing else sets it.)
        let pinned = UInt64(max(UserDefaults.standard.integer(forKey: "galaxy.seed"), 0))
        var rng = SplitMix(state: pinned > 0 ? pinned : .random(in: 1...UInt64.max))
        let kind = Self.kinds.first { $0.name == UserDefaults.standard.string(forKey: "galaxy.kind") }
            ?? Self.kinds.filter { $0.name != last?.kind }.randomElement(using: &rng)!
        self.kind = kind.name
        sky = last?.sky ?? [.random(in: 0...9700, using: &rng), .random(in: 0...9700, using: &rng)]
        drifted = last?.drifted ?? .random(in: 0...3600, using: &rng)
        let tilt = cos(Float.random(in: kind.tilt, using: &rng) * .pi / 180)
        // A tilted galaxy lies along the screen's longer side, give or take 20°, so it can fill it; one seen nearly
        // face-on can point any way. (Until 2026-11-25 one tilted 40° to 55° could stand up to 90° off level, and
        // then ran off the top and bottom of a screen it took half the width of.)
        let along: Float = size.width >= size.height ? 0 : .pi / 2
        let angle = along + Float.random(in: -1...1, using: &rng) * Self.spread(tilt: tilt) + (Bool.random(using: &rng) ? .pi : 0)
        lie = (tilt, angle, .random(in: 0.9...1.1, using: &rng), [.random(in: -1...1, using: &rng), .random(in: -1...1, using: &rng)], 1.25)
        spin = Bool.random(using: &rng) ? 1 : -1

        seed.vectorFloat4Value = [.random(in: 0...100, using: &rng), .random(in: 0...100, using: &rng), sky.x, sky.y]
        arms = (kind.arms, 1 / tan(kind.pitch * .pi / 180), max(kind.bar, kind.bulge * 1.6))
        // A companion that rides an arm: where that arm's crest is at its distance, as the shader will draw it; and
        // room in the frame for it wherever round the galaxy it has got to (its middle at the screen's edge at
        // worst, on the largest roll: room for all of it always would draw M51 itself a fifth smaller).
        if let first = Self.companions[kind.name]?.first, first.rides {
            let from = SIMD2(seed.vectorFloat4Value.x, seed.vectorFloat4Value.y)
            rider = Self.crest(at: first.at.x, arms: kind.arms, minor: kind.minor, wind: arms.wind, from: arms.from, ragged: kind.ragged, seed: from)
            lie.extent = max(lie.extent, first.at.x * 1.1)
        }
        chance = SplitMix(state: rng.next())
        novaIn = .random(in: 180...600, using: &chance)
        // ("galaxy.nova" is for the tests and for looking at one: it lights one at once, that many seconds old.)
        let old = UserDefaults.standard.double(forKey: "galaxy.nova")
        if old > 0 { lightNova(old: old) }

        let sprite = SKSpriteNode(color: .black, size: size)
        sprite.anchorPoint = .zero
        sprite.texture = GalaxyNoise.texture // the shader's noise, read as u_texture
        let source = probe ? Self.source.replacingOccurrences(of: "gl_FragColor = vec4(col, 1.0);", with: "gl_FragColor = vec4(vec3(probe), 1.0);") : Self.source
        sprite.shader = SKShader(source: shaderCommon + Self.lookup + source, uniforms: [
            SKUniform(name: "u_size", vectorFloat2: [Float(size.width), Float(size.height)]),
            seed, centre, radius,
            SKUniform(name: "u_pa", vectorFloat2: [cos(angle), sin(angle)]),
            SKUniform(name: "u_tilt", float: tilt),
            SKUniform(name: "u_spin", float: spin),
            SKUniform(name: "u_shape", vectorFloat4: [kind.arms, 1 / tan(kind.pitch * .pi / 180), kind.bar, kind.bulge]),
            SKUniform(name: "u_arms", vectorFloat4: [kind.ragged, kind.dust, kind.minor, kind.disc]),
            SKUniform(name: "u_more", vectorFloat4: [kind.gain, kind.ring.x, kind.ring.y, kind.ring.z]),
            SKUniform(name: "u_core", vectorFloat3: kind.colours[0]), SKUniform(name: "u_disc", vectorFloat3: kind.colours[1]),
            SKUniform(name: "u_young", vectorFloat3: kind.colours[2]), SKUniform(name: "u_knots", vectorFloat3: kind.colours[3]),
            phase, nova, WallpaperTime.now,
        ] + companions(of: kind.name) + knobUniforms.values.filter { Self.source.contains($0.name) }) // only those it reads: a shader takes about 30 uniforms
        trim.content.addChild(sprite)
        addChild(trim)

        applySettings()
        NotificationCenter.default.addObserver(self, selector: #selector(applySettings),
                                               name: UserDefaults.didChangeNotification, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// How far either side of the screen's longer side a galaxy's long axis may lie, in radians, by the cosine of
    /// its tilt: 20° once it's tilted enough to have a long axis worth the name, any way at all when nearly face-on.
    nonisolated static func spread(tilt: Float) -> Float {
        let faceOn = min(max((tilt - 0.78) / 0.12, 0), 1)
        return 0.35 + (.pi - 0.35) * faceOn * faceOn * (3 - 2 * faceOn)
    }

    /// Where a galaxy sits on a screen `aspect` wide for 1 high, and how big it's drawn: its centre in screen heights
    /// from the bottom left, and its radius in screen heights. Its light reaches `extent` radii out along its long
    /// axis and less across, by its tilt and the disc's thickness; the radius is the largest that lets that ellipse
    /// take `fill` of the screen's height (a face-on disc's limit: 0.36 to 0.44, as it always was) and no more than
    /// 0.86 of the width it has, which is what a tilted one meets first. So Andromeda, a quarter as tall as it's
    /// long, spans the screen where it used to span 60% of it. Never over 0.56, for the GPU's sake: the frame's cost
    /// goes by how much of the screen is galaxy, and at 0.9 and 0.6 the tilted kinds ran just over 2 ms. `position` is 0 for the middle of the screen, 1 for a third of the way in from the left and 2 from
    /// the right, where the room is the narrower side's. A close-up is 2.1 times the size, its middle anywhere in
    /// the screen's own middle.
    nonisolated static func frame(tilt: Float, angle: Float, fill: Float, offset: SIMD2<Float>, extent: Float = 1.25, aspect: Float,
                                  position: Int = 0, closeUp: Bool = false) -> (centre: SIMD2<Float>, radius: Float) {
        let long = extent, short = extent * (tilt * tilt + 0.0225 * (1 - tilt * tilt)).squareRoot() // as the shader's rt
        let (c, s) = (cos(angle), sin(angle))
        let across = (long * long * c * c + short * short * s * s).squareRoot(), up = (long * long * s * s + short * short * c * c).squareRoot()
        let x = aspect * [0.5, 1.0 / 3, 2.0 / 3][min(max(position, 0), 2)], room = min(x, aspect - x)
        let radius = min(fill * 0.5 / up, 0.86 * room / across, 0.56)
        if closeUp { return ([x + offset.x * 0.1 * aspect, 0.5 + offset.y * 0.08], min(radius * 2.1, 1)) }
        return ([x + offset.x * min(0.06 * aspect, max(room - across * radius, 0)), 0.5 + offset.y * min(0.04, max(0.5 - up * radius, 0))], radius)
    }

    /// Two companion slots for the shader, each (x, y, radius, brightness), and how round they are; an empty slot
    /// has no brightness.
    private func companions(of kind: String) -> [SKUniform] {
        let found = Self.companions[kind] ?? []
        let slots = (0..<2).map { i in i < found.count ? found[i] : (at: SIMD2<Float>(0, 0), radius: Float(1), brightness: Float(0), round: Float(1), rides: false) }
        companion.vectorFloat4Value = [slots[0].at.x, slots[0].at.y, slots[0].radius, slots[0].brightness]
        return [companion, SKUniform(name: "u_comp1", vectorFloat4: [slots[1].at.x, slots[1].at.y, slots[1].radius, slots[1].brightness]),
                SKUniform(name: "u_round", vectorFloat2: [slots[0].round, slots[1].round])]
    }

    /// Where the crest of a galaxy's strongest arm lies `radius` out, in the turning disc: worked out as the shader
    /// draws it, the arm's wander included (the same noise, read from `GalaxyNoise`), since a companion put where
    /// the spiral alone runs could be 0.4 of a radius off its arm.
    nonisolated static func crest(at radius: Float, arms: Float, minor: Float, wind: Float, from: Float, ragged: Float, seed: SIMD2<Float>) -> SIMD2<Float> {
        func hash(_ x: Float, _ y: Float) -> Float { // shaderCommon's hash21
            var p = SIMD2(x * 123.34, y * 456.21)
            p -= p.rounded(.down)
            p += SIMD2(repeating: (p * (p + 45.32)).sum())
            return p.x * p.y - (p.x * p.y).rounded(.down)
        }
        // the arm the shader makes strongest
        let strongest = (0..<Int(arms)).max { a, b in
            func strength(_ n: Int) -> Float { (0.6 + 0.4 * hash(Float(n), seed.x)) * (n % 2 == 1 ? minor : 1) }
            return strength(a) < strength(b)
        } ?? 0
        let swirl = log(max(radius, from * 0.35) / from) * wind
        // how far off the crest a place at `angle` round the disc is, in the arm's phase
        func off(_ angle: Float) -> Float {
            let q = radius * SIMD2(cos(angle + swirl), sin(angle + swirl)), p = q * 2.2 + seed, p1 = p * 2.03 + SIMD2(1.7, 9.2)
            let warp = 0.5 * GalaxyNoise.value(p) + 0.25 * GalaxyNoise.value(p1) + 0.125 * GalaxyNoise.value(p1 * 2.03 + SIMD2(1.7, 9.2)) + 0.047 - 0.5
            return arms * (angle + swirl) + warp * (2 + 5 * ragged) - 2 * .pi * Float(strongest)
        }
        // the crossing nearest where the spiral alone would put it
        let plain = 2 * .pi * Float(strongest) / arms - swirl
        var best = plain
        for step in 0..<480 {
            let a = plain - 1.2 + Float(step) * 0.005, b = a + 0.005
            let (fa, fb) = (off(a), off(b))
            if fa * fb <= 0, abs(a - plain) < abs(best - plain) || best == plain { best = a + 0.005 * fa / (fa - fb) }
        }
        return radius * SIMD2(cos(best), sin(best))
    }

    override func update(_ currentTime: TimeInterval) {
        defer { lastUpdate = currentTime }
        guard let last = lastUpdate else { return }
        // One turn every 12 minutes at speed 1. Integrated, so moving the slider never makes it jump.
        // ponytail: the disc turns as one piece; real discs shear (inner parts faster), which would wind the
        // pattern up forever unless blended between two phases, flow-map style

        let elapsed = min(max(currentTime - last, 0), 0.5)
        phase.floatValue = Float((Double(phase.floatValue) + elapsed * 2 * .pi / 720 * turnRate).truncatingRemainder(dividingBy: 2 * .pi))
        drifted += elapsed
        place()
        if let lit = novaLit {
            novaLit = lit + elapsed
            nova.vectorFloat4Value.z = novae ? Self.novaLight(lit + elapsed) : 0
            if lit + elapsed > 720 { (novaLit, novaIn) = (nil, .random(in: 240...840, using: &chance)) }
        } else if novae {
            novaIn -= elapsed
            if novaIn <= 0 { lightNova() }
        }
    }

    /// A supernova's light `t` seconds after it lit, 0 to 1: up over the first 45 seconds, then fading by a factor
    /// of e every two and a half minutes, and gone at twelve. (A real one takes weeks up and months down; this is
    /// one to catch at a glance, and miss if you blink for a quarter of an hour.)
    nonisolated static func novaLight(_ t: Double) -> Float {
        guard t > 0, t < 720 else { return 0 }
        let up = min(t / 45, 1)
        return Float(up * up * (3 - 2 * up) * exp(-max(t - 45, 0) / 150) * min((720 - t) / 60, 1))
    }

    /// Lights a supernova somewhere in the disc, 0.3 to 0.9 of a radius out, on or near an arm: where the arm's
    /// spiral runs at that radius, give or take a quarter of a radian (the arm's own wander isn't known here, only
    /// in the shader, and a supernova a little off an arm is no stranger than one on it).
    private func lightNova(old: Double = 0) {
        let r = Float.random(in: 0.3...0.9, using: &chance)
        let angle = -log(r / arms.from) * arms.wind + 2 * .pi * Float(Int.random(in: 0..<Int(arms.count), using: &chance)) / arms.count
            + .random(in: -0.25...0.25, using: &chance)
        nova.vectorFloat4Value = [r * cos(angle), r * sin(angle), novae ? Self.novaLight(old) : 0, 0]
        novaLit = old
    }

    /// The view's slow drift `t` seconds on: how far it's zoomed, in and out by 5% every ten minutes, and how far it
    /// has wandered, in screen heights (2% across and 1.2% up, at paces of their own), each times `amount`. At its
    /// fastest a point a radius out moves under half a device pixel a second on a 14-inch MacBook Pro, a sixteenth
    /// of what the turning moves it: felt over minutes, not seen.
    nonisolated static func camera(_ t: Double, amount: Double) -> (zoom: Float, pan: SIMD2<Float>) {
        (Float(1 + 0.05 * amount * sin(2 * .pi * t / 600)),
         [Float(0.02 * amount * sin(2 * .pi * t / 780 + 1)), Float(0.012 * amount * sin(2 * .pi * t / 540 + 2))])
    }

    /// Puts the galaxy and the sky where the view's drift has them now, and a companion that rides an arm where the
    /// turning has it: the galaxy larger or smaller about the
    /// middle of the screen and moved with it, and the sky's offset to match (the shader zooms the sky by the
    /// galaxy's radius now over its radius at rest).
    private func place() {
        let (zoom, pan) = Self.camera(drifted, amount: driftAmount)
        let middle = SIMD2(Float(size.width / size.height) / 2, 0.5)
        centre.vectorFloat2Value = middle + (rest.centre - middle) * zoom + pan
        radius.vectorFloat2Value = [rest.radius * zoom, rest.radius]
        let points = SIMD2(Float(size.width), Float(size.height))
        let offset = points / 2 - pan * Float(size.height) / zoom + sky
        seed.vectorFloat4Value = [seed.vectorFloat4Value.x, seed.vectorFloat4Value.y, offset.x, offset.y]
        if let rider {
            // round with the disc, then onto the screen's frame as the shader's e: along and across the major axis
            let (c, s) = (cos(phase.floatValue), sin(phase.floatValue))
            companion.vectorFloat4Value.x = c * rider.x - s * rider.y
            companion.vectorFloat4Value.y = (s * rider.x + c * rider.y) * lie.tilt * spin
        }
    }

    /// Pushes the Settings sliders into the shader, and (re)schedules the next galaxy when its timing changes.
    @objc private func applySettings() {
        for knob in Self.knobs { knobUniforms[knob.key]?.floatValue = Float(knob.value) }
        let framed = Self.frame(tilt: lie.tilt, angle: lie.angle, fill: lie.fill, offset: lie.offset, extent: lie.extent, aspect: Float(size.width / size.height),
                                position: Int(Self.position.value), closeUp: Self.framing.value > 0.5)
        rest = framed
        driftAmount = Self.drift.value
        novae = Self.supernovae.value > 0.5
        if !novae { nova.vectorFloat4Value.z = 0 }
        place()
        turnRate = Self.rotation.value
        batteryRate = Self.batteryRate(rotation: turnRate)
        let pinned = !(UserDefaults.standard.string(forKey: "galaxy.kind") ?? "").isEmpty
        let minutes = pinned ? 0 : Self.cycleMinutes.value.rounded()
        guard minutes != scheduledCycle else { return }
        scheduledCycle = minutes
        removeAction(forKey: "cycle")
        guard minutes > 0 else { return }
        run(.sequence([.wait(forDuration: minutes * 60), .run { [weak self] in self?.handOver() }]), withKey: "cycle")
    }

    /// Dissolves into a newly rolled galaxy with both still turning, so there's never a cut.
    // ponytail: the dissolve renders both galaxies, about double the GPU cost while it lasts
    private func handOver() {
        let fade = SKTransition.crossFade(withDuration: 90)
        fade.pausesIncomingScene = false
        fade.pausesOutgoingScene = false
        view?.presentScene(Galaxy(size: size, after: self), transition: fade)
    }

    /// The shader's noise lookup (the comment at the top of `source` says why it's a macro).
    nonisolated static let lookup = "#define N(p) texture2D(u_texture, ((p) - 256.0 * floor((p) / 256.0) - fract(p) + fract(p) * fract(p) * (3.0 - 2.0 * fract(p)) + 0.5) / 257.0).r\n"

    private static let source = """
    // Value noise, 0 to 1, read from the sprite's own texture (`GalaxyNoise`): one smoothed read in place of hashing a
    // cell's four corners, which was most of what a frame cost. Only main() can read a texture, so it's a macro and
    // the fbms are written out where they're used. The texture is 256 cells square with its first row and column
    // again at the end, so a read wraps without a seam.
    // (the macro itself is `lookup`, above)

    // v turned anticlockwise by a.
    vec2 turn(vec2 v, float a) {
        float c = cos(a);
        float s = sin(a);
        return vec2(c * v.x - s * v.y, s * v.x + c * v.y);
    }

    // One layer of background stars on a grid turned by `a`, so layers of different sizes never line up into a
    // lattice, kept where `keep` allows. Mostly faint: only the big, sparse layers hold bright stars, with a soft halo.
    // Colours run from orange dwarfs through white to blue giants.
    vec3 starLayer(vec2 pts, float cell, mat2 a, float keep, float t) {
        vec2 q = a * pts / cell;
        vec4 h = hash42(floor(q));
        if (h.x > keep) { return vec3(0.0); }
        vec4 k = hash42(floor(q) + 57.0);
        vec2 d = (fract(q) - 0.5 - (h.yz - 0.5) * 0.7) * cell;
        float mag = pow(h.w, 6.0) * min(cell / 17.0, 1.0);
        float r = 0.4 + 1.1 * mag;
        float glow = exp(-dot(d, d) / (r * r)) + 0.3 * mag * exp(-length(d) / (0.06 * cell));
        float twinkle = 0.88 + 0.12 * sin(mod(t, 3600.0) * (0.6 + 2.0 * k.x) + k.y * 40.0); // hourly, as in starField
        vec3 tint = mix(mix(vec3(0.72, 0.82, 1.0), vec3(1.0, 0.97, 0.94), smoothstep(0.0, 0.3, k.z)),
                        vec3(1.0, 0.72, 0.5), smoothstep(0.55, 1.0, k.z));
        return tint * glow * (0.12 + 2.0 * mag) * twinkle;
    }

    // A faint, far-off galaxy: a tiny tilted smudge in about one cell in eight.
    float farGalaxy(vec2 pts, float cell) {
        vec2 id = floor(pts / cell);
        vec4 h = hash42(id + 71.0);
        if (h.x > 0.12) { return 0.0; }
        vec4 k = hash42(id + 13.0);
        vec2 d = turn((fract(pts / cell) - 0.5 - (h.yz - 0.5) * 0.6) * cell, k.x * 6.28);
        d.y /= 0.2 + 0.8 * k.y;
        float l = length(d) / (1.0 + 2.5 * h.w);
        return 0.12 * exp(-l * l) + 0.04 * exp(-l * 1.5);
    }

    // One star per cell of the turning disc, kept with probability `keep`, drawn as a round point on screen about
    // 1.5 px across, like the photos' resolved stars: `m` takes a step in the disc to screen points. `turn` turns the
    // grid, so layers with different cells and angles never line up. A star can sit anywhere in 95% of its cell:
    // jitter over the whole cell cancels the grid's own spacing out of the pattern (at 80% it kept a visible lattice
    // in dense arms). Returns (brightness, a random number for its colour).
    vec2 discStar(vec2 g, float cell, mat2 turn, float seed, float keep, mat2 m) {
        vec2 q = turn * g / cell;
        vec4 h = hash42(floor(q) + seed);
        if (h.x > keep) { return vec2(0.0); }
        vec2 local = (fract(q) - 0.5 - (h.yz - 0.5) * 0.95) * cell;
        float d = length(m * (local * turn)); // local * turn turns it back into the disc's frame
        float mag = pow(h.w, 2.5);
        return vec2(exp(-d * d * (4.5 - 2.5 * mag)) * (0.3 + 1.6 * mag), h.x / max(keep, 0.0001)); // h.x is uniform below keep
    }

    // An elliptical companion galaxy: a broad, smooth cloud of old stars with a small bright middle. `o` is (x, y,
    // radius, brightness) along and across the major axis, in galaxy radii; `round` flattens it across.
    float companion(vec2 e, vec4 o, float round) {
        vec2 v = e - o.xy;
        float rc = length(vec2(v.x, v.y / round)) / max(o.z, 0.001);
        return o.w * (exp(-2.5 * rc) + 0.6 * exp(-rc * rc * 30.0));
    }

    void main() {
        float aspect = u_size.x / u_size.y;
        vec2 p = v_tex_coord * vec2(aspect, 1.0);
        // The sky, in points: its own offset (which a hand-over passes on), seen through the view's slow drift, so
        // the stars zoom and wander with the galaxy (u_radius is the galaxy's radius now, and at rest).
        vec2 pts = (v_tex_coord - 0.5) * u_size * (u_radius.y / u_radius.x) + u_seed.zw;

        // Behind it all, seen through the disc: stars in two layers of different sizes and angles, bunched into
        // loose clusters and thinner patches, and far-off galaxies. The bunching is a slow noise read at the middle
        // of each star's own cell, so a star is whole or absent: read at the pixel, its edge cut stars in two.
        mat2 askew = mat2(0.76, 0.64, -0.64, 0.76);
        float crowd = 0.25 + 1.5 * smoothstep(0.2, 0.8, N((floor(pts / 5.0) + 0.5) / 32.0));
        float crowd2 = 0.25 + 1.5 * smoothstep(0.2, 0.8, N(((floor(askew * pts / 17.0) + 0.5) * askew) * 17.0 / 160.0));
        vec3 col = vec3(0.031, 0.035, 0.043) // a Hubble frame's sky sits at 4-27/255, not black
                 + starLayer(pts, 5.0, mat2(1.0, 0.0, 0.0, 1.0), 0.16 * crowd * u_stars, u_now)
                 + starLayer(pts, 17.0, askew, 0.3 * crowd2 * u_stars, u_now)
                 + vec3(1.0, 0.9, 0.8) * farGalaxy(pts, 110.0) * min(u_stars, 1.0);

        // Screen to galaxy: e runs along the major axis, and undoing the tilt gives d in the disc's plane (mirrored
        // for clockwise spin), in galaxy radii. g turns with the disc, so the pattern stands still in it.
        vec2 c = (p - u_centre) / u_radius.x;
        vec2 e = vec2(u_pa.x * c.x + u_pa.y * c.y, u_pa.x * c.y - u_pa.y * c.x);
        vec2 d = vec2(e.x, e.y * u_spin / u_tilt);
        float r = length(d);
        // the disc has a little thickness, so steep tilts fade to a soft ellipse instead of a sharp one
        float rt = length(vec2(e.x, e.y / sqrt(u_tilt * u_tilt + 0.0225 * (1.0 - u_tilt * u_tilt))));
        vec3 light = vec3(0.0);
        vec3 absorb = vec3(1.0);
        vec3 vivid = vec3(0.0); // H II light added after the stretch
        float probe = 0.0;      // for the tests: the H II complexes' glow alone
        // Everything in the disc fades out by rt = 1.4 (the disc, and the stars, knots and dust it gates); beyond it
        // there's only sky. A steeply tilted galaxy also has a rounder glow around it (below), out to rh = 1.6, so it
        // gets a rounder region to draw in. (Drawing to rt = 1.6 cost the largest rolls about 0.2 ms for no light.)
        float rh = length(vec2(e.x, e.y / mix(u_tilt, 1.0, 0.3)));
        if (u_tilt < 0.5 ? rh < 1.6 : rt < 1.4) {
            vec2 g = turn(d, -u_phase);
            float arms = u_shape.x;
            float bar = u_shape.z;
            float bulgeR = u_shape.w;
            float ragged = u_arms.x;
            float r0 = max(bar, bulgeR * 1.6); // the arms start at the bar's ends, or the bulge's edge
            float los = min(1.0 / u_tilt, 4.5); // light's path through the disc grows with tilt
            // Seen within about 3° of edge-on (Needle), a line of sight runs the length of the disc: through every
            // lane on the way, so its dust is one dark band down the middle and not lanes, and across texture that,
            // squashed forty to one, would read as brushed metal.
            float edgeOn = smoothstep(0.08, 0.04, u_tilt);
            // Tilted past about 60°, the disc's squashed so hard that arm edges and dust lanes turn razor-thin on
            // screen, where the real one (M31) is a soft glow: its disc is thick and its arms smear together.
            // `steep` softens arms, lanes and filaments and adds a thick-disc glow, for such kinds only.
            float steep = smoothstep(0.5, 0.25, u_tilt);

            // Swirled space: turning each radius by its log winds straight rays into logarithmic spirals, so the arms
            // are rays here and noise sampled here is sheared along them into streaks and lanes. The dust noise gets
            // a swirl wound no tighter than a 45° pitch, so its texture is stretched no more than about 2:1, as in the
            // photos, instead of into brushed streaks (8:1 at M51's 19°, 47:1 at M31's 8°).
            float lr = log(max(r, r0 * 0.35) / r0);
            vec2 q = turn(g, lr * u_shape.y);
            vec2 qn = turn(g, lr * min(u_shape.y, 1.0));
            vec2 w0 = q * 2.2 + u_seed.xy;
            vec2 w1 = w0 * 2.03 + vec2(1.7, 9.2);
            float warp = 0.5 * N(w0) + 0.25 * N(w1) + 0.125 * N(w1 * 2.03 + vec2(1.7, 9.2)) + 0.047 - 0.5;
            // The angle round the swirled disc, cut half-way between two arms (for 2 or 4 of them), so what's laid
            // out along the arms further down has its seam where there's none of it.
            float aq = atan(q.y, q.x) + 3.1416 / arms;
            aq -= 6.2832 * step(3.1416, aq);
            float ph = arms * aq - 3.1416 + warp * (2.0 + 5.0 * ragged);
            // Each arm has its own strength, so the pattern is lopsided like real ones. Stars stream through the arms
            // the way the disc turns: gas piles up into dust on the arm's inner edge, new stars light hydrogen pink
            // right beside it, and the young blue stars run just past the crest.
            // Every other arm is a minor one for kinds like the Milky Way.
            float armN = mod(floor(ph / 6.2832 + 0.5), arms);
            float armAmp = (0.6 + 0.4 * hash21(vec2(armN, u_seed.x))) * mix(1.0, u_arms.z, mod(armN, 2.0));
            float soft = mix(1.0, 0.4, steep);
            float crest = pow(max(0.5 + 0.5 * cos(ph), 0.0), (4.0 - 2.0 * ragged) * soft) * armAmp;
            float young = pow(max(0.5 + 0.5 * cos(ph - 0.35), 0.0), 8.0 * soft) * armAmp;
            float hii = pow(max(0.5 + 0.5 * cos(ph + 0.2), 0.0), 10.0 * soft) * armAmp;
            // Ragged arms break up. Flocculent kinds (M33) go further, to a patchwork of short arm segments: noise in
            // swirled space is already sheared into spiral streaks, so its peaks make them, and young stars and H II
            // regions follow the patches instead of whole arms.
            float n5 = N(q * 5.0 + u_seed.yx);
            float floc = ragged * ragged;
            // The most flocculent kinds (M33, M63) take their patchwork mostly from the disc itself, as blobs: taken
            // from swirled space alone it's sheared into long feathers, which is right only for arms that hold together.
            float loose = smoothstep(0.4, 0.8, floc);
            crest *= mix(1.0, smoothstep(0.3, 0.7, n5), ragged) * u_more.x;
            young *= u_more.x;
            // Tilted steeply, a tight spiral shows as a stack of even bands, like a record. So there its arms come and
            // go by a slow noise across the whole disc, and band after band is no longer the same.
            crest *= mix(1.0, 0.35 + 1.3 * N(g * 2.6 + u_seed.xy), steep);
            if (floc > 0.1) { // only ragged kinds pay for the patchwork
                float patches = smoothstep(0.45, 0.8, n5 * mix(0.6, 0.45, loose) + N(mix(q * 11.0, g * 9.0, loose) - u_seed.xy) * mix(0.4, 0.55, loose)) * armAmp;
                crest = mix(crest, max(crest * 0.35, patches), floc);
                young = mix(young, patches, floc);
                hii = mix(hii, patches, floc);
            }
            // A ring in the disc, for the kinds with one (u_more: its radius, dust and star formation): lumpy round
            // its length, with young stars and H II regions wherever it's lit.
            float ringAt = (r - u_more.y) / 0.07;
            float ring = exp(-ringAt * ringAt);
            float ringLit = ring * u_more.w * (0.4 + 1.2 * n5);
            crest = max(crest, ringLit * 0.7);
            young = max(young, ringLit);
            hii = max(hii, ringLit);
            // star clouds: lumpy in the disc itself, not swirled, so the arms read as clusters rather than brush strokes.
            // They and the fine texture below keep their size on screen as the galaxy is drawn larger (a close-up, or
            // a tilted one fitted to a wide screen): at twice the size they went as soft as a picture out of focus.
            float grown = max(u_radius.y / 0.44, 1.0);
            float lumps = N(g * 16.0 * grown + u_seed.xy) * 0.5 + N(mat2(0.8, 0.6, -0.6, 0.8) * g * 47.0 * grown - u_seed.xy) * 0.5;
            float clump = smoothstep(0.2, 0.9, lumps);

            // Light comes from a smooth exponential disc that the arms brighten two to three times over, as in Hubble
            // images, not from arms on a dark disc. That soft, bright disc with no edge is what reads as a photograph.
            float inArms = smoothstep(r0 * 0.8, r0 * 1.5, r) * mix(1.0, smoothstep(1.25, 0.9, r), steep); // no bright rim
            // The smooth disc of old stars ends sooner on one side than the other, and raggedly, never as a clean
            // ellipse; and the arms run on past it (`reachA`, a longer scale length, out to where everything ends), so
            // the last turn of an arm lies on dark sky, as in the photos. Ending together at one ellipse, disc and
            // arms read as a plate.
            float rim = 1.0 - 0.14 * (0.5 - 0.5 * dot(g, vec2(cos(u_seed.x), sin(u_seed.x))) / max(r, 0.001)) - 0.16 * N(g * 2.3 + u_seed.yx);
            float disc = exp(-rt / 0.4) * smoothstep(mix(1.3, 1.45, loose), mix(0.75, 0.9, loose), rt / rim); // photos drop off faster from about 3/4
            // of the way out (a flocculent kind's disc runs as far as its patches do: they'd float on black)
            float reachA = exp(-rt / 0.5) * 0.86 * smoothstep(1.4, 0.95, rt);
            // The star clouds mottle the arms only a little (at ±47% they read as cotton wool), and the arms come up
            // to their full light over the first 0.3 of a radius past where they start: at full light from the bulge's
            // edge they left it as two white commas, where the photos' inner arms are drawn by their dust.
            float arm = crest * inArms * (0.75 + 0.45 * clump) * mix(0.45, 1.0, smoothstep(r0, r0 + 0.3, r));

            // Dust: braided lanes on the arms' inner edges, feathers leaving them at a pitch 35° steeper, a web of
            // thin filaments everywhere down to the nucleus, and for barred kinds, lanes along the bar's leading edges.
            vec2 fr = vec2(0.0);
            {
                vec2 fp = qn * 6.0 + u_seed.xy * 1.3 + 3.0;
                float fa = 0.5;
                float fw = 1.0;
                for (int i = 0; i < 5; i++) {
                    float n = N(fp);
                    fr.x += fa * n;
                    float rr = 1.0 - abs(2.0 * n - 1.0);
                    rr *= rr;
                    fr.y += fa * rr * fw;
                    fw = clamp(rr * 2.0, 0.0, 1.0);
                    fp = mat2(1.6, 1.2, -1.2, 1.6) * fp + vec2(1.7, 9.2);
                    fa *= 0.5;
                }
            }
            float dt = fr.x;
            float lp = ph + 0.45 + (dt - 0.5) * 2.5;
            float lc = max(0.5 + 0.5 * cos(lp), 0.0);
            float along = lc > 0.6 ? N(qn * 40.0 + u_seed.xy) : 0.5; // only matters near a lane
            float patchy = smoothstep(0.25, 0.8, lumps + dt - 0.5);
            float band = pow(lc, 14.0 * mix(1.0, 0.7, steep));
            float lane = band * patchy * mix(0.45, 1.0, smoothstep(0.3, 0.7, along)); // thicker and thinner along its length
            // That soft band alone reads as airbrushed beside a photo, whose lanes are dark strands with hard edges,
            // braided along the arm. So: three octaves of ridges laid out in the arm's own coordinates (across it by
            // the lane's phase, along it by the log of the radius, two and a half times as far along as across), added to the
            // band's profile and cut at a level. Down its middle the lane is whole; toward its edges only the ridges
            // clear the level, so it frays into strands. (Ridges alone made scattered eyelashes, and a band cut at a
            // level with none, a ribbon of torn paper.)
            float sinPitch = 1.0 / sqrt(1.0 + u_shape.y * u_shape.y);
            vec2 sp = vec2(lp * 24.0 * sinPitch / arms, lr * 9.6 / sinPitch) + u_seed.yx * 2.1;
            float strands = 0.0;
            {
                float sa = 0.5;
                float sw = 1.0;
                for (int i = 0; i < 3; i++) {
                    float n = N(sp);
                    float rr = 1.0 - abs(2.0 * n - 1.0);
                    rr *= rr;
                    strands += sa * rr * sw;
                    sw = clamp(rr * 2.0, 0.0, 1.0);
                    sp = mat2(1.6, 1.2, -1.2, 1.6) * sp + vec2(1.7, 9.2);
                    sa *= 0.5;
                }
                strands /= 0.875;
            }
            float seam = smoothstep(0.0, 0.3 / arms, 3.1416 - abs(aq)); // nothing laid along the arms across the cut
            float reach = pow(lc, 10.0); // strands stray this far from the lane and no further: the arm's inner third
            float braid = smoothstep(0.55, 0.9, band * 0.7 * (0.5 + 0.5 * patchy) + reach * 0.12 + strands - 0.4 + (fr.y - 0.5) * 0.4)
                        * smoothstep(0.15, 0.6, reach) * seam;
            // Inside that faint band, the photos' lanes have narrow dark cores, 3–8 px wide, set by distance in the
            // disc rather than by phase, and broken into pieces along the lane (unbroken, they read as ink cracks).
            // They're widened on steep tilts, which would otherwise squash them to hairlines.
            float perp = r / arms / sqrt(1.0 + u_shape.y * u_shape.y); // disc radii across the arm per radian of phase
            float lw = (0.004 + 0.006 * lumps) * (1.0 + 1.5 * steep);
            float l1 = (lp - 6.2832 * floor(lp / 6.2832 + 0.5)) * perp / lw;
            float core = exp(-l1 * l1) * smoothstep(0.3, 0.7, along) * smoothstep(0.25, 0.8, lumps + dt - 0.5);
            float tp = 1.0 / u_shape.y;              // tan(pitch)
            float kf = (1.0 - tp * 0.7) / (tp + 0.7); // cot(pitch + 35°)
            float fu = 18.0 * (aq - (u_shape.y - kf) * lr) / 6.2832 + (dt - 0.5) * 0.8;
            float phw = ph - 6.2832 * floor(ph / 6.2832 + 0.5);
            float feather = pow(0.5 + 0.5 * cos(6.2832 * fu), 8.0) * step(0.45, hash21(vec2(mod(floor(fu + 0.5), 18.0), u_seed.y)))
                          * smoothstep(-1.8, -0.3, phw) * smoothstep(0.7, 0.4, phw) * smoothstep(0.3, 0.55, dt);
            float web = smoothstep(0.25, 0.7, fr.y) * mix(1.0, 0.4, steep); // the 45° swirl thins it, so a lower threshold
            // and its crisp threads (not from the strands: laid out by the log of the radius they shrink toward
            // the middle, and engraved fine rings round the nucleus)
            float fine = smoothstep(0.5, 0.64, fr.y) * mix(1.0, 0.35, steep); // (squashed flat, they pooled round the nucleus)
            // The bar's own lanes, as in NGC 1300: thin, one down each half's leading edge, starting beside the nucleus,
            // bowing out along the bar and into the arm at its end, and wandering a little. (They were two straight
            // strokes 20 to 40 px wide.)
            float ax = abs(g.x) / max(bar, 0.001);
            float barY = (g.y - sign(g.x) * bar * (0.03 + 0.2 * ax * ax * ax + 0.07 * (dt - 0.5) * smoothstep(0.1, 0.4, ax))) / (0.005 + 0.008 * lumps);
            float barLane = step(0.001, bar) * exp(-barY * barY) * smoothstep(0.04, 0.2, ax) * smoothstep(1.15, 0.95, ax) * (0.45 + 0.9 * smoothstep(0.25, 0.6, fr.y + 0.15));
            float barZone = mix(1.0, smoothstep(bar * 0.7, bar * 1.1, r), step(0.001, bar)); // only its own lanes
            float dust = ((lane * 0.2 + braid * (0.25 + 1.3 * strands) + core * 0.4) * (1.0 - 0.7 * floc) * u_more.x // (faint arms have faint lanes)
                          + feather * 0.7 * (1.0 - ragged) * (0.4 + 1.2 * strands)) * smoothstep(r0 * 0.5, r0 * 0.95, r)
                       + barLane * 1.1 + (web * 0.1 + fine * 0.35) * (0.25 + 0.9 * crest + 0.8 * smoothstep(0.45, 0.1, r)) * smoothstep(0.015, 0.06, r) * barZone
                       + sqrt(ring) * u_more.z * (0.35 + 0.5 * patchy + 1.1 * strands * seam); // (a lane wider than its stars, in strands
                       // that run round it: cut from the web's ridges it pooled into stains)
            dust = mix(dust, 0.4 * dust + 0.45 * smoothstep(1.25, 0.2, r), edgeOn);
            dust *= smoothstep(1.3, 0.5, r) * u_arms.y * u_dust * los;
            // Dust sits in a thin layer in the midplane: it reddens what's behind it, while a third of the old disc's
            // stars lie in front, so lanes redden rather than go black.
            absorb = exp(-dust * vec3(0.65, 0.8, 1.0)); // rust, as the photos' lanes measure
            vec3 screen = mix(absorb, vec3(1.0), 0.3);

            // the bar: a flat-ended bar of old stars in the disc
            float bx = g.x / max(bar, 0.001);
            float by = g.y / max(bar * 0.3, 0.001);
            bx *= bx;
            float barLight = step(0.001, bar) * exp(-bx * bx - by * by);

            // older, yellower stars toward the middle; bluer in the arms and the outskirts. A tilted disc looks
            // brighter, since each line of sight passes through more of it.
            vec3 old = mix(u_core, u_disc, smoothstep(0.05, 0.7, r));
            vec3 tint = mix(old, u_young, clamp(arm * 0.7 + 0.6 * smoothstep(0.4, 1.1, r), 0.0, 1.0)); // teal outskirts
            float boost = sqrt(los);
            // the thick disc's glow: rounder and broader than the thin disc, so a steep galaxy sits in a soft haze
            float haze = exp(-rh / 0.45) * smoothstep(1.6, 1.0, rh) * steep;
            // Photos have fine texture everywhere, about ±25% at 1–10 px, where a smooth disc reads as airbrushed.
            // (A third octave at 3 px was dropped for cost: the grain below covers that scale.)
            float tex = mix(0.7 + 0.6 * (0.55 * lumps + 0.45 * N(mat2(0.6, -0.8, 0.8, 0.6) * g * 110.0 * grown + u_seed.yx)), 1.0, edgeOn * 0.85);
            // The smooth disc between the arms is as bright as the kind's own photo has it outside the inner disc (M101's
            // gaps go nearly black), and the arms gain what it loses, so their crests keep their light.
            float level = mix(0.84, u_arms.w, smoothstep(0.05, 0.45, r));
            light = (tint * (disc * level * tex + haze * 0.12) + u_core * barLight * 0.9) * boost * screen
                  + (tint * reachA * (3.5 + (0.84 - u_arms.w) * 1.33) * arm * tex + u_young * young * inArms * clump * reachA * 1.2) * boost * absorb;

            // Resolved stars twinkling in the disc as it turns, drawn as pinpoints on screen: a fine grain of stars
            // that follows the light, and blue giants just past the crests.
            float pt = 1.0 / (u_radius.x * u_size.y);
            // (The cells stars and knots sit in are sized by the radius at rest, `pt0`: sized by the radius now, every
            // star would jump to another place as the view drifts in and out.)
            float pt0 = 1.0 / (u_radius.y * u_size.y);
            mat2 m = mat2(1.0, 0.0, 0.0, u_tilt) * mat2(cos(u_phase), sin(u_phase), -sin(u_phase), cos(u_phase)) / pt;
            // The grain comes from two layers, on grids of different sizes turned 37° apart like the background sky's,
            // bunched into clusters along the arms by the lumpy star-cloud noise, as real stars form in associations.
            float crowd = clamp(crest * inArms * 4.0 * smoothstep(1.4, 0.9, r) + disc * 0.6, 0.0, 1.0) * (0.45 + 1.1 * clump);
            vec2 s1 = discStar(g, 2.8 * pt0 / u_tilt, mat2(1.0, 0.0, 0.0, 1.0), 3.0, min(crowd * 0.75, 0.8), m);
            vec2 s1b = discStar(g, 3.9 * pt0 / u_tilt, mat2(0.8, 0.6, -0.6, 0.8), 17.0, min(crowd * 0.9, 0.9), m);
            if (s1b.x > s1.x) { s1 = s1b; }
            float giants = clamp(young * inArms * clump * 2.0, 0.0, 0.3) * smoothstep(1.4, 1.0, r);
            vec2 s2 = giants > 0.002 ? discStar(g, 11.0 * pt0 / u_tilt, mat2(0.5, -0.87, 0.87, 0.5), 11.0, giants, m) : vec2(0.0); // only near the arms
            light += (mix(old, u_young, smoothstep(0.05, 0.4, crest)) * s1.x * min(disc * 1.5 + reachA * 3.0 * arm, 0.3) + u_young * s2.x * 0.5) * absorb;

            // H II regions: in complexes, strung along the arm's inner edge between the dust lane and the crest,
            // dimmer toward the outskirts. Each is a young cluster in its hydrogen glow, one per cell where the arm
            // allows, round on screen like discStar, 0.8 to 3.2 points across and mostly small.
            vec2 k = vec2(0.0);
            float near = inArms * smoothstep(1.2, 0.8, r);
            if (hii * near > 0.0002) { // they only sit in a band along each arm, so skip the lookups elsewhere
                float cell = mix(16.0, 11.0, steep) * pt0 / u_tilt; // closer and smaller on a steep tilt, where the cells run long
                vec4 h = hash42(floor(g / cell) + 41.0);
                float size = (0.8 + 2.4 * pow(h.w, 3.0)) * mix(1.0, 0.7, steep);
                // Small knots can sit almost anywhere in their cell, big ones nearer its middle so they stay inside it
                // (16 is the cell's narrowest width on screen); a fixed ±15% made the chains along the arms evenly spaced.
                vec2 local = (fract(g / cell) - 0.5 - (h.yz - 0.5) * clamp(0.95 - 3.0 * size / mix(16.0, 11.0, steep), 0.3, 0.9)) * cell;
                float l = length(m * local) / size;
                if (l < 2.0) { // only pixels its glow reaches pay for deciding it
                    // A knot is kept or not by what's at its centre, so it's the same all across: kept by each pixel's
                    // own place on the arm, and in ragged kinds by the patchwork, which is sheared along the arms and
                    // changes fast across them, the threshold crossed knots and sliced them into half-moons and
                    // slivers. Only the slow warp and fade with radius are taken from the pixel.
                    vec2 gc = g - local;
                    vec2 qc = turn(gc, log(max(length(gc), r0 * 0.35) / r0) * u_shape.y);
                    // (Where a ragged arm breaks, so do its knots: without that they were sprinkled across the gaps.)
                    float n5c = N(qc * 5.0 + u_seed.yx);
                    float hiiC = pow(max(0.5 + 0.5 * cos(arms * atan(qc.y, qc.x) + warp * (2.0 + 5.0 * ragged) + 0.2), 0.0), 10.0 * soft) * armAmp
                               * mix(1.0, smoothstep(0.3, 0.7, n5c), ragged);
                    if (floc > 0.1) {
                        hiiC = mix(hiiC, smoothstep(0.45, 0.8, n5c * mix(0.6, 0.45, loose) + N(mix(qc * 11.0, gc * 9.0, loose) - u_seed.xy) * mix(0.4, 0.55, loose)) * armAmp, floc);
                    }
                    float ringC = (length(gc) - u_more.y) / 0.07;
                    hiiC = max(hiiC, exp(-ringC * ringC) * u_more.w * (0.4 + 1.2 * n5c));
                    float groups = smoothstep(0.3, 0.7, N(gc * 9.0 + u_seed.yx));
                    float keep = clamp(hiiC * near * groups * 12.0 * (1.0 + 1.5 * floc), 0.0, 0.9); // flocculent kinds are rich in them
                    // (glow, cluster): the hydrogen glow is a lumpy cloud round its cluster, not a disc, its edge pushed
                    // out and in by two slow waves round it (value noise there made crosses, on its grid), laid out in
                    // the disc so they turn with it; as bright as the knot is big, and faded by its margin, for what
                    // still varies across it.
                    float th = atan(local.y, local.x);
                    float lg = l * (1.0 + 0.12 * sin(2.0 * th + h.y * 40.0) + 0.1 * sin(3.0 * th + h.z * 40.0));
                    k = vec2(exp(-lg * lg * 2.0), exp(-l * l * 8.0)) * (0.3 + 0.7 * h.w) * smoothstep(0.0, 0.15, keep - h.x);
                }
            }
            // H II complexes: the few big star-forming clouds a spiral has (NGC 604 in M33, NGC 5461 in M101), each a
            // cluster in a cloud of three lobes, 5 to 13 points across. One candidate in most cells of a coarse grid
            // of its own, turned from the knots', and kept by what the arm is at its centre and by nothing else: its
            // place on the arm, the arm's warp and strength there, where a ragged arm breaks, the patchwork. So a
            // complex is whole or absent. (The giants of 2026-11-15 were kept through the knots' band test and by the
            // warp at the pixel, both of which change across something this size, and were cut along straight edges.)
            // Only pixels a glow reaches pay for deciding it.
            vec2 k2 = vec2(0.0);
            if (near > 0.0) {
                float cell2 = mix(44.0, 28.0, steep) * pt0 / u_tilt;
                mat2 across = mat2(0.6, 0.8, -0.8, 0.6);
                vec2 gq = across * g / cell2;
                vec4 h2 = hash42(floor(gq) + 77.0);
                if (h2.x < 0.8) {
                    float size2 = (2.5 + 4.0 * h2.w * h2.w) * mix(1.0, 0.65, steep);
                    vec2 local2 = ((fract(gq) - 0.5 - (h2.yz - 0.5) * 0.3) * cell2) * across; // back in the disc's frame
                    vec2 u2 = m * local2 / size2;
                    if (dot(u2, u2) < 6.8) {
                        vec2 gc2 = g - local2;
                        float rc = length(gc2);
                        vec2 qc2 = turn(gc2, log(max(rc, r0 * 0.35) / r0) * u_shape.y);
                        vec2 c0 = qc2 * 2.2 + u_seed.xy;
                        vec2 c1 = c0 * 2.03 + vec2(1.7, 9.2);
                        float warpC = 0.5 * N(c0) + 0.25 * N(c1) + 0.125 * N(c1 * 2.03 + vec2(1.7, 9.2)) + 0.047 - 0.5;
                        float phC = arms * atan(qc2.y, qc2.x) + warpC * (2.0 + 5.0 * ragged);
                        float armC = mod(floor(phC / 6.2832 + 0.5), arms);
                        float ampC = (0.6 + 0.4 * hash21(vec2(armC, u_seed.x))) * mix(1.0, u_arms.z, mod(armC, 2.0));
                        float n5c2 = N(qc2 * 5.0 + u_seed.yx);
                        float hiiC2 = pow(max(0.5 + 0.5 * cos(phC + 0.2), 0.0), 10.0 * soft) * ampC * mix(1.0, smoothstep(0.3, 0.7, n5c2), ragged);
                        if (floc > 0.1) {
                            hiiC2 = mix(hiiC2, smoothstep(0.45, 0.8, n5c2 * mix(0.6, 0.45, loose) + N(mix(qc2 * 11.0, gc2 * 9.0, loose) - u_seed.xy) * mix(0.4, 0.55, loose)) * ampC, floc);
                        }
                        float ringC2 = (rc - u_more.y) / 0.07;
                        hiiC2 = max(hiiC2, exp(-ringC2 * ringC2) * u_more.w * (0.4 + 1.2 * n5c2));
                        float nearC = smoothstep(r0 * 0.8, r0 * 1.5, rc) * smoothstep(1.2, 0.8, rc);
                        float kept = smoothstep(0.05, 0.15, hiiC2 * nearC * (1.0 + floc) * (0.4 + 0.6 * smoothstep(0.3, 0.7, N(gc2 * 9.0 + u_seed.yx))) - 0.25 * h2.x);
                        // its lobes are laid out in the disc, so they turn with it
                        float a1 = h2.y * 6.2832;
                        vec2 o1 = m * (vec2(cos(a1), sin(a1)) * pt);
                        vec2 o2 = m * (vec2(cos(a1 + 2.3), sin(a1 + 2.3)) * pt) * 0.9;
                        float cloud = 0.8 * exp(-dot(u2, u2) * 2.0) + 0.8 * exp(-dot(u2 - o1, u2 - o1) * 2.6) + 0.7 * exp(-dot(u2 - o2, u2 - o2) * 3.2);
                        float cluster = exp(-dot(u2, u2) * 10.0) + 0.5 * exp(-dot(u2 - o1 * 0.8, u2 - o1 * 0.8) * 16.0);
                        k2 = vec2(cloud, cluster) * kept * (0.55 + 0.45 * h2.w);
                        probe = k2.x;
                    }
                }
            }
            // Hubble images keep H-alpha saturated, so part of the pink glow goes on after the stretch.
            float fade = 0.25 + 0.75 * smoothstep(1.2, 0.3, r);
            light += (u_knots * (k.x * 1.5 + k2.x * 1.1) + mix(u_young, vec3(1.0), 0.5) * (k.y * 1.5 + k2.y * 1.2)) * sqrt(absorb) * fade;
            vivid = u_knots * (k.x * 0.7 + k2.x * 0.3) * sqrt(absorb) * fade;
            // A supernova, now and then (u_nova: where in the turning disc, and how bright): one star that for a
            // few minutes outshines everything round it: a bright point in a soft glow, with the short spikes a
            // telescope gives a star that bright, so it can't be taken for one of the sky's. (As a plain point the
            // size of a star it was one more star.)
            vec2 nv = m * (g - u_nova.xy);
            float nd = dot(nv, nv);
            float flare = u_nova.z * exp(-nd * 0.3);
            float spikes = u_nova.z * 0.5 * (exp(-abs(nv.x) - abs(nv.y) * 0.09) + exp(-abs(nv.y) - abs(nv.x) * 0.09));
            light += vec3(0.86, 0.93, 1.0) * (flare * 10.0 + spikes * 3.0 + u_nova.z * 1.2 * exp(-sqrt(nd) * 0.22)) * sqrt(absorb);
            vivid += vec3(0.9, 0.95, 1.0) * (flare * 0.9 + spikes * 0.5);
        }
        // The bulge: a rounder cloud of old stars and a bright nucleus, broad and bright enough for the stretch below
        // (fitted to M51's profile). The disc cuts through its middle, so half its light comes through the dust, more
        // on the near side when the galaxy is tilted. It's outside the branch so its faint outskirts never meet its edge.
        float bulgeW = u_shape.w * 1.7; // its light spreads wider than the size the arms start from
        float rb = length(vec2(e.x, e.y / mix(u_tilt, 1.0, 0.6))) / bulgeW;
        float bulge = 20.0 * exp(-3.67 * sqrt(rb)) + 1.5 * exp(-rb * rb * 60.0);
        float behind = clamp(0.5 - 0.5 * e.y / bulgeW * sqrt(1.0 - u_tilt * u_tilt) / u_tilt, 0.0, 1.0);
        light += u_core * bulge * (1.0 - behind + behind * absorb);
        // companions, behind the disc's dust where they overlap it (most kinds have none)
        if (u_comp0.w > 0.0) {
            light += u_core * (companion(e, u_comp0, u_round.x) + companion(e, u_comp1, u_round.y)) * absorb;
        }

        // Hubble-style stretch: asinh on brightness lifts the faint outer disc and holds the core without bleaching
        // its colour; the brightest parts pale toward white, as on a real sensor. K = 20 fits M51's radial profile
        // within 5% from 0.1 to 0.7 of its radius (K = 6 was off by 15%).
        vec3 x = light * u_brightness;
        float lum = dot(x, vec3(0.3, 0.5, 0.2)) + 0.0001;
        float stretched = log(20.0 * lum + sqrt(400.0 * lum * lum + 1.0)) / 6.17; // asinh(20 lum) / asinh(240)
        vec3 photo = min(x * stretched / lum, 1.0);
        col = col * absorb + mix(photo, vec3(stretched), 0.5 * smoothstep(0.55, 1.0, stretched)); // highlights pale
        col += vivid * u_brightness;
        // Photos carry grain everywhere, stronger where it's brighter (shot noise), and faint in the sky. It's
        // fixed to the screen, like a sensor's, while the galaxy turns beneath it.
        vec4 grain = hash42(floor(v_tex_coord * u_size * 2.0));
        col += (grain.x + grain.y - 1.0) * (0.008 + 0.02 * sqrt(stretched));
        col += vec3(1.0, 0.92, 0.85) * brightStar(pts, 180.0, u_now) * min(u_stars, 1.0); // foreground stars, in our own galaxy
        col = grade(col, 0.3, u_hue, u_saturation, u_contrast, 1.0);
        col += (hash21(v_tex_coord * u_size * 2.0) - 0.5) / 128.0;
        gl_FragColor = vec4(col, 1.0);
    }
    """
}

/// The value noise Galaxy's shader reads: random values on a lattice 256 cells square. Hashing the four corners of a
/// cell in the shader, 13 times a pixel, was about 0.8 ms of a 1.9 ms frame; one smoothed read of this texture each
/// took 22-24% off the frame (Pinwheel 1.91 to 1.46 ms, 2026-11-24).
enum GalaxyNoise {
    /// The lattice, row by row: the same at every launch, so a pinned roll (`galaxy.seed`) draws the same galaxy.
    static let lattice: [UInt8] = {
        var rng = SplitMix(state: 7)
        return (0..<256 * 256).map { _ in UInt8.random(in: 0...255, using: &rng) }
    }()

    /// The noise at `p`, as the shader's `N` reads it from the texture: the lattice's four values round `p`, smoothed.
    static func value(_ p: SIMD2<Float>) -> Float {
        let cell = p.rounded(.down), f = p - cell, u = f * f * (SIMD2(repeating: 3) - 2 * f)
        func at(_ dx: Int, _ dy: Int) -> Float {
            let x = (Int(cell.x) + dx) & 255, y = (Int(cell.y) + dy) & 255
            return Float(lattice[y * 256 + x]) / 255
        }
        let low = at(0, 0) + (at(1, 0) - at(0, 0)) * u.x, high = at(0, 1) + (at(1, 1) - at(0, 1)) * u.x
        return low + (high - low) * u.y
    }

    /// The lattice as a texture, its first row and column again at the end so a read wraps without a seam. 264 KB,
    /// shared by every Galaxy on show.
    @MainActor static var texture: SKTexture {
        sharedTexture("galaxy-noise") {
            var pixels = [UInt8](repeating: 255, count: 257 * 257 * 4)
            for y in 0..<257 {
                for x in 0..<257 {
                    let value = lattice[(y % 256) * 256 + x % 256]
                    for channel in 0..<3 { pixels[(y * 257 + x) * 4 + channel] = value }
                }
            }
            let texture = SKTexture(data: Data(pixels), size: CGSize(width: 257, height: 257))
            texture.filteringMode = .linear
            return texture
        }
    }
}
