import SpriteKit
import simd

@MainActor func flowingGradient(size: CGSize) -> SKScene { FlowingGradient(size: size) }

/// Big, slowly drifting pools of colour that melt into one another with no visible edges, silk ribbons folding
/// through them, and a fine film grain. In Dark Mode the pools glow like coloured light in the dark; in Light Mode
/// they're watercolour washes on pale paper, with the silk as a white sheen. The mood follows the real Sun: warmer
/// around sunrise and sunset, deeper and cooler at night, a touch brighter at noon. Every knob is live in Settings,
/// and the palette can be pinned there; left on Random, it eases to another palette every few minutes.
final class FlowingGradient: SKScene, BatteryPaced {
    nonisolated static let cycleMinutes = Knob(key: "gradient.cycleMinutes", label: "Change colors every", range: 0...30,
                                               standard: 5, section: "Colors", format: .minutes)
    /// Its Settings. Each drives the shader uniform named `u_` plus the last part of its key.
    nonisolated static let knobs = [
        Knob(key: "gradient.brightness", label: "Brightness", range: 0.2...1.2, standard: 0.6, section: "Look"),
        Knob(key: "gradient.speed", label: "Flow speed", range: 0...3, standard: 2, section: "Look"),
        Knob(key: "gradient.poolSize", label: "Pool size", range: 0.5...1.8, standard: 1, section: "Look"),
        Knob(key: "gradient.ribbonsOn", label: "Show ribbons", range: 0...1, standard: 0, section: "Silk Ribbons",
             format: .toggle),
        Knob(key: "gradient.ribbons", label: "Strength", range: 0...1, standard: 0.5, section: "Silk Ribbons",
             shownWhen: "gradient.ribbonsOn"),
        Knob(key: "gradient.ribbonWidth", label: "Width", range: 0.3...2.5, standard: 1, section: "Silk Ribbons",
             shownWhen: "gradient.ribbonsOn"),
        Knob(key: "gradient.grain", label: "Amount", range: 0...1, standard: 0, section: "Film Grain"),
        Knob(key: "gradient.grainSize", label: "Size", range: 1...4, standard: 1.5, section: "Film Grain"),
        Knob(key: "gradient.followDay", label: "Follow the day", range: 0...1, standard: 0.7, section: "Time of Day"),
        Knob(key: "gradient.previewTime", label: "Preview a time of day", range: 0...1, standard: 0, section: "Time of Day",
             format: .toggle),
        Knob(key: "gradient.previewHour", label: "Time", range: 0...24, standard: 19, section: "Time of Day",
             format: .clock, shownWhen: "gradient.previewTime"),
        cycleMinutes,
    ]

    /// Seven pool colours (for Dark Mode, as light) over a background. Slots 4 and 6 are the warm ones that swell
    /// at golden hour. Light Mode derives its washes from the same hues with `pastel`, so there the dark ones are
    /// washes like the rest.
    nonisolated static let palettes: [(name: String, base: SIMD3<Float>, pools: [SIMD3<Float>])] = [
        ("Midnight", [0.02, 0.025, 0.09], [[0.07, 0.12, 0.42], [0.24, 0.12, 0.60], [0.02, 0.48, 0.55], [0.40, 0.70, 1.20],
                                          [0.62, 0.12, 0.55], [0.36, 0.18, 0.78], [0.70, 0.30, 0.30]]),
        ("Aurora", [0.01, 0.03, 0.05], [[0.02, 0.20, 0.22], [0.05, 0.45, 0.30], [0.02, 0.50, 0.60], [0.40, 1.10, 0.80],
                                       [0.45, 0.15, 0.70], [0.10, 0.30, 0.70], [0.60, 0.20, 0.60]]),
        ("Sunset", [0.05, 0.02, 0.05], [[0.25, 0.06, 0.28], [0.40, 0.10, 0.45], [0.75, 0.20, 0.35], [1.10, 0.48, 0.30],
                                       [0.85, 0.15, 0.40], [0.30, 0.10, 0.55], [1.00, 0.30, 0.24]]),
        ("Ocean", [0.01, 0.03, 0.07], [[0.02, 0.10, 0.35], [0.05, 0.20, 0.60], [0.02, 0.45, 0.55], [0.40, 0.90, 1.10],
                                      [0.15, 0.35, 0.85], [0.10, 0.55, 0.45], [0.30, 0.45, 0.90]]),
        ("Blush", [0.05, 0.03, 0.04], [[0.30, 0.10, 0.20], [0.50, 0.18, 0.35], [0.75, 0.35, 0.40], [1.10, 0.69, 0.65],
                                      [0.85, 0.30, 0.45], [0.40, 0.20, 0.45], [1.00, 0.44, 0.35]]),
        ("Graphite", [0.02, 0.02, 0.025], [[0.12, 0.13, 0.16], [0.22, 0.23, 0.28], [0.18, 0.22, 0.26], [0.55, 0.60, 0.70],
                                          [0.30, 0.28, 0.30], [0.20, 0.20, 0.30], [0.40, 0.36, 0.34]]),
        // The dark ones: big pools a little over black in one family of hues, and one brighter pool (slot 3) for the
        // glow, none of it light: Moonlight's glow is a grey, the others' a deep colour.
        ("Moonlight", [0.006, 0.010, 0.028], [[0.013, 0.031, 0.115], [0.035, 0.053, 0.195], [0.018, 0.088, 0.195], [0.62, 0.68, 0.80],
                                              [0.085, 0.12, 0.34], [0.026, 0.062, 0.23], [0.16, 0.23, 0.48]]),
        ("Nocturne", [0.004, 0.006, 0.030], [[0.008, 0.016, 0.12], [0.04, 0.022, 0.22], [0.010, 0.045, 0.22], [0.16, 0.26, 1.00],
                                             [0.20, 0.07, 0.46], [0.012, 0.028, 0.19], [0.24, 0.10, 0.46]]),
        ("Abyss", [0.000, 0.009, 0.016], [[0.00, 0.035, 0.07], [0.009, 0.053, 0.14], [0.00, 0.125, 0.14], [0.05, 0.85, 0.72],
                                          [0.05, 0.085, 0.31], [0.00, 0.088, 0.115], [0.03, 0.38, 0.48]]),
        ("Garnet", [0.020, 0.0045, 0.009], [[0.09, 0.009, 0.027], [0.18, 0.018, 0.054], [0.135, 0.0135, 0.081], [1.05, 0.15, 0.27],
                                            [0.42, 0.035, 0.135], [0.117, 0.0135, 0.045], [0.45, 0.075, 0.115]]),
        ("Velvet", [0.014, 0.0045, 0.025], [[0.054, 0.016, 0.10], [0.108, 0.027, 0.18], [0.144, 0.022, 0.135], [0.72, 0.30, 0.95],
                                            [0.36, 0.06, 0.29], [0.054, 0.027, 0.20], [0.44, 0.11, 0.38]]),
        ("Forest", [0.004, 0.014, 0.009], [[0.009, 0.053, 0.031], [0.013, 0.097, 0.053], [0.009, 0.115, 0.088], [0.22, 0.78, 0.28],
                                           [0.05, 0.25, 0.115], [0.009, 0.08, 0.07], [0.14, 0.46, 0.19]]),
    ]

    /// A Light Mode wash of a colour: its hue at full strength, mixed a little over halfway to white.
    nonisolated static func pastel(_ c: SIMD3<Float>) -> SIMD3<Float> {
        simd_mix(c / max(c.max(), 0.001), .one, SIMD3(repeating: 0.55))
    }

    /// Swatches for Settings: indigo, highlight and the two warm slots of each palette, in both looks.
    nonisolated static let paletteOptions = palettes.map { palette in
        let swatch = [1, 3, 4, 6].map { palette.pools[$0] }
        return (name: palette.name, dark: swatch, light: swatch.map(pastel))
    }

    /// A palette's background then its seven pools, as `u_base` and `u_c0`…`u_c6` take them: light in Dark Mode,
    /// washes on paper tinted toward the second pool in Light Mode.
    private static func look(_ palette: (name: String, base: SIMD3<Float>, pools: [SIMD3<Float>])) -> [SIMD3<Float>] {
        systemIsDark ? [palette.base] + palette.pools
                     : [simd_mix(.one, pastel(palette.pools[1]), SIMD3(repeating: 0.06))] + palette.pools.map(pastel)
    }

    private let knobUniforms: [String: SKUniform]
    private let phase = SKUniform(name: "u_phase", float: 0)
    private let golden = SKUniform(name: "u_golden", float: 0)
    private let night = SKUniform(name: "u_night", float: 0)
    private let noon = SKUniform(name: "u_noon", float: 0)
    /// Whether it has asked where the Mac is: once, and only while Follow the day is above nothing.
    private(set) var located = false
    private let colours = (["u_base"] + (0..<7).map { "u_c\($0)" }).map { SKUniform(name: $0, vectorFloat3: .zero) }
    /// The seven pools' centres, two to a column, laid out by `layPools` so the shader doesn't work them out per pixel.
    private let centres = SKUniform(name: "u_pools", matrixFloat4x4: matrix_identity_float4x4)
    /// Each pool's Lissajous path, `aspect·(0.5 + 0.6·sin(t·a + turn.x))` across and `0.5 + 0.6·cos(t·b + turn.y)` up,
    /// its turns rolled at each load.
    private static let paths: [(a: Double, b: Double)] = [
        (0.45, 0.55), (0.70, 0.50), (0.50, 0.80), (0.60, 0.40), (0.35, 0.65), (0.55, 0.30), (0.28, 0.47),
    ]
    /// This load's turn of each pool's path across and up, so the figures they trace differ from load to load.
    private let turns: [SIMD2<Double>]
    private var time = 0.0 // the phase, kept in Double: see update(_:)
    private var flowSpeed = 1.0
    /// 20 fps on battery while the pools alone move: they are edgeless, so a step of up to 8 px a frame shows as
    /// under 1.5% of brightness. The ribbons' sharp strands want the battery's full rate.
    var batteryRate: Int? = 20 { didSet { batteryRateChanged(from: oldValue) } }
    private var lastUpdate: TimeInterval?
    private var scheduledCycle: Double?
    private var paletteName = ""

    override init(size: CGSize) {
        knobUniforms = Dictionary(uniqueKeysWithValues: Self.knobs.map {
            ($0.key, SKUniform(name: "u_" + $0.key.split(separator: ".").last!, float: Float($0.standard)))
        })
        // Each load starts somewhere new along new paths, so no two open on the same picture or walk the same way.
        // GRADIENT_SEED pins the roll, for before-and-after renders.
        var roll = SplitMix(state: UInt64(ProcessInfo.processInfo.environment["GRADIENT_SEED"] ?? "") ?? .random(in: 0...UInt64.max))
        turns = Self.paths.map { _ in SIMD2(.random(in: 0..<2 * .pi, using: &roll), .random(in: 0..<2 * .pi, using: &roll)) }
        time = .random(in: 0..<600, using: &roll) // the warp's start too
        super.init(size: size)
        phase.floatValue = Float(time)
        // The pinned palette, or a random one on Random (the default).
        let chosen = UserDefaults.standard.string(forKey: "gradient.palette") ?? ""
        let palette = Self.palettes.first { $0.name == chosen } ?? Self.palettes.randomElement()!
        paletteName = palette.name
        for (uniform, colour) in zip(colours, Self.look(palette)) { uniform.vectorFloat3Value = colour }

        let sprite = SKSpriteNode(color: .black, size: size)
        sprite.anchorPoint = .zero
        sprite.shader = SKShader(source: shaderCommon + Self.source, uniforms: [
            SKUniform(name: "u_size", vectorFloat2: [Float(size.width), Float(size.height)]),
            SKUniform(name: "u_lightMode", float: systemIsDark ? 0 : 1),
            phase, golden, night, noon, centres,
        ] + colours + knobUniforms.values.filter { Self.source.contains($0.name) }) // only those it reads: a shader takes about 30 uniforms
        addChild(sprite)
        layPools()

        applySettings()
        NotificationCenter.default.addObserver(self, selector: #selector(applySettings),
                                               name: UserDefaults.didChangeNotification, object: nil)
        run(.repeatForever(.sequence([.wait(forDuration: 60), .run { [weak self] in self?.applySettings() }])))
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func didMove(to view: SKView) { locate() }

    /// Asks where the Mac is, once, and only while Follow the day is above nothing: the first time, macOS asks leave.
    private func locate() {
        guard !located, view != nil, Self.knobs[8].value > 0 else { return }
        located = true
        Location.shared.start()
    }

    override func update(_ currentTime: TimeInterval) {
        defer { lastUpdate = currentTime }
        guard let last = lastUpdate else { return }
        // Integrated rather than u_time * speed, so moving the speed slider never makes the pools jump. Summed in
        // Double: a Float stops moving once a frame's step is under half its precision (after ~5 days at 60 fps).
        // The pools are laid out from the Double, so they never step; the warp and the ribbons take it as a Float.
        // ponytail: so after about a week on screen without a rebuild (refreshIfStale rebuilds within 3 days) the
        // warp moves in steps; give it a wrapped clock of its own if a scene ever runs that long
        time += min(max(currentTime - last, 0), 0.5) * 0.04 * flowSpeed
        phase.floatValue = Float(time)
        layPools()
    }

    /// Puts each pool's centre on its path at the current phase, into `u_pools`.
    private func layPools() {
        let aspect = Double(size.width / size.height)
        let c: [SIMD2<Float>] = zip(Self.paths, turns).map { path, turn in
            let x = aspect * (0.5 + 0.6 * sin(time * path.a + turn.x))
            let y = 0.5 + 0.6 * cos(time * path.b + turn.y)
            return SIMD2(Float(x), Float(y))
        } + [.zero]
        let column = { (k: Int) in SIMD4(lowHalf: c[2 * k], highHalf: c[2 * k + 1]) }
        centres.matrixFloat4x4Value = simd_float4x4(column(0), column(1), column(2), column(3))
    }

    /// Pushes the Settings sliders and the Sun's mood into the shader, and (re)schedules the colour cycle when its
    /// timing changes. Runs on any settings change and every minute.
    @objc private func applySettings() {
        for knob in Self.knobs { knobUniforms[knob.key]?.floatValue = Float(knob.value) }
        flowSpeed = Self.knobs[1].value
        batteryRate = Self.knobs[3].value > 0.5 ? nil : 20
        let chosen = UserDefaults.standard.string(forKey: "gradient.palette") ?? ""
        let pinned = Self.palettes.contains { $0.name == chosen } // like init, anything else is Random
        let minutes = pinned ? 0 : Self.cycleMinutes.value.rounded()
        if minutes != scheduledCycle {
            scheduledCycle = minutes
            removeAction(forKey: "cycle")
            if minutes > 0 {
                run(.repeatForever(.sequence([.wait(forDuration: minutes * 60), .run { [weak self] in self?.cycle() }])),
                    withKey: "cycle")
            }
        }

        locate()
        var date = Date()
        if Self.knobs[9].value > 0.5 { // previewing a time of day
            date = Calendar.current.startOfDay(for: date).addingTimeInterval(Self.knobs[10].value * 3600)
        }
        let here = Location.shared.coordinate, jd = Sky.julianDate(date)
        let sun = Sky.horizonMatrix(jd: jd, latitude: here.latitude, longitude: here.longitude) * Sky.sun(jd)
        let altitude = asin(sun.z) * 180 / .pi
        golden.floatValue = Float(exp(-pow((altitude - 2) / 8, 2))) // peaks with the Sun on the horizon
        night.floatValue = Float(1 - simd_smoothstep(-18, -4, altitude))
        noon.floatValue = Float(simd_smoothstep(15, 55, altitude))
    }

    /// Eases the background and every pool to another palette over a minute, while the pools keep drifting.
    // ponytail: a straight RGB blend, like Lava Lamp's; blend in a perceptual space if the middle ever looks muddy
    private func cycle() {
        let next = Self.palettes.filter { $0.name != paletteName }.randomElement()!
        paletteName = next.name
        let from = colours.map(\.vectorFloat3Value), to = Self.look(next)
        run(.customAction(withDuration: 60) { [colours] _, elapsed in
            let k = Float(simd_smoothstep(0, 1, Double(elapsed) / 60))
            for (i, uniform) in colours.enumerated() { uniform.vectorFloat3Value = simd_mix(from[i], to[i], SIMD3(repeating: k)) }
        })
    }

    private static let source = """
    // A soft gaussian glow centred on c.
    float pool(vec2 p, vec2 c, float r) { float d = length(p - c) / r; return exp(-d * d); }

    // A silk ribbon along a slow wave: fine strands that spread apart and pinch together as the ribbon twists, so
    // bright folds travel along it, wrapped in a soft glow.
    float ribbon(vec2 p, float t, float y0, float amp, float freq, float phase, float width) {
        float y = y0 + amp * sin(p.x * freq + t + phase) + 0.05 * sin(p.x * freq * 2.7 - t * 1.4 + phase);
        float twist = cos(p.x * freq * 0.8 - t * 0.9 + phase * 1.7);
        float d = p.y - y;
        float thin = 0.006 * width + 0.003;
        float strands = 0.0;
        for (int k = 0; k < 5; k++) {
            float e = (d - (float(k) - 2.0) * 0.03 * width * twist) / thin;
            strands += exp(-e * e);
        }
        float g = d / (0.07 * width * (0.35 + 0.65 * abs(twist)));
        return strands * 0.18 * (0.4 + 0.6 * (1.0 - abs(twist))) + 0.25 * exp(-g * g);
    }

    void main() {
        float aspect = u_size.x / u_size.y;
        vec2 p = v_tex_coord * vec2(aspect, 1.0);
        float t = u_phase;
        // bend the plane with slow, broad noise so pools smear into each other instead of sliding as circles
        vec2 q = p + 0.5 * (vec2(noise(p * 0.9 + t), noise(p * 0.9 - t + 5.2)) - 0.5);
        float r = u_poolSize;

        // Mood from the Sun: golden hour feeds the coral and magenta, night deepens and cools, noon lifts it.
        float golden = u_golden * u_followDay;
        float night = u_night * u_followDay;
        float noon = u_noon * u_followDay;

        // Seven pools, each drifting on its own path (laid out in Swift, two centres to a column of u_pools);
        // slots 4 and 6 are the warm ones that swell at golden hour.
        float w0 = pool(q, u_pools[0].xy, 0.85 * r);
        float w1 = pool(q, u_pools[0].zw, 0.70 * r);
        float w2 = pool(q, u_pools[1].xy, 0.62 * r);
        float w3 = pool(q, u_pools[1].zw, 0.50 * r);
        float w4 = pool(q, u_pools[2].xy, 0.50 * r) * (1.0 + 0.8 * golden);
        float w5 = pool(q, u_pools[2].zw, 0.60 * r);
        float w6 = pool(q, u_pools[3].xy, 0.42 * r) * (1.0 + 2.0 * golden);
        float silk = 0.0;
        if (u_ribbonsOn > 0.5) { // off by default, and then not worked out at all
            silk = u_ribbons * (ribbon(q, t * 1.3, 0.62, 0.16, 1.6, 0.0, u_ribbonWidth)
                                + 0.8 * ribbon(q, t * 1.1, 0.36, 0.13, 2.1, 2.4, u_ribbonWidth));
        }
        vec3 col;
        if (u_lightMode < 0.5) {
            // Dark Mode: the pools add up like coloured light, so overlaps glow into new hues with no edge, and a
            // soft exposure curve keeps bright overlaps from clipping while the gaps stay dark.
            vec3 light = u_base + u_c0 * w0 + u_c1 * w1 + u_c2 * w2 + u_c3 * w3 + u_c4 * w4 + u_c5 * w5 + u_c6 * w6;
            light *= mix(vec3(1.0), vec3(0.85, 0.9, 1.15), night) * mix(vec3(1.0), vec3(1.12, 0.97, 0.88), golden);
            light += silk * (light * 2.5 + vec3(0.05, 0.06, 0.12)); // silk: light folding through, tinted by what's beneath
            float exposure = u_brightness * (1.0 - 0.35 * night) * (1.0 + 0.25 * noon);
            col = 1.0 - exp(-light * exposure);
            col *= 1.0 - 0.45 * length(v_tex_coord - 0.5); // vignette
        } else {
            // Light Mode: each pool is a watercolour wash on pale paper, absorbing the light its colour lacks, so
            // overlaps deepen into new hues. Night deepens the washes a little; golden hour warms the paper.
            vec3 ink = (1.0 - u_c0) * w0 + (1.0 - u_c1) * w1 + (1.0 - u_c2) * w2 + (1.0 - u_c3) * w3
                     + (1.0 - u_c4) * w4 + (1.0 - u_c5) * w5 + (1.0 - u_c6) * w6;
            col = u_base * exp(-ink * (0.3 / u_brightness) * (1.0 + 0.3 * night - 0.15 * noon));
            col *= mix(vec3(1.0), vec3(1.03, 0.99, 0.94), golden) * mix(vec3(1.0), vec3(0.95, 0.97, 1.02), night);
            col = mix(col, vec3(1.0), clamp(silk * 0.9, 0.0, 0.8)); // silk: a white sheen
            col *= 1.0 - 0.12 * length(v_tex_coord - 0.5); // soft vignette
        }

        // Film grain: fine and fixed, stronger in the lights like real film; it also hides 8-bit banding.
        float g = hash42(floor(v_tex_coord * u_size * 2.0 / u_grainSize)).x - 0.5; // hash21 tiled every 50 by 100 grains
        col += g * (1.0 / 128.0 + u_grain * (0.02 + 0.1 * dot(col, vec3(0.3, 0.5, 0.2))));
        gl_FragColor = vec4(col, 1.0);
    }
    """
}
