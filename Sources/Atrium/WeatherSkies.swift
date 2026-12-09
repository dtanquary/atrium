import SpriteKit

/// A photographed sky as the grey deck of an overcast, rainy, snowy or stormy day, in place of the layer of noise
/// (docs/weather/skies.md): the low band of a real sky panorama, the whole horizon round and 45° up
/// (Resources/weather-sky-*.jpg, from CC0 skies of Poly Haven's, baked by docs/weather/skies-bake.py and credited in
/// weather-credits.tsv), kept as its structure alone, the cloud's brightness over its own smooth trend. The sky's
/// shader lights it as it lit the noise (`WeatherScene.skySource`: this gives the cloud layer its `density` and its
/// `lumps` and shares every other line), so it follows the hour, the sunset under the cloud, the lightning, the fog
/// and the night.
///
/// It is mapped by direction and fixed to the world, so its perspective is the photograph's own, and a view that
/// turns to face the sunrise sees the other side of the same sky. It moves as a flat deck does, fast overhead and
/// hardly at all on the horizon: each point of the view is taken to where it lies on the deck, moved against the
/// wind, and looked up where the photograph saw that point. Moved far, the photograph leans over, so two copies half
/// a cycle apart each travel `span` base heights and fade in and out as they go, and no more of the real difference
/// in speed between the top of the view and the horizon is kept than lets a copy live `cycle` seconds; the rest of
/// the wind's travel across the view is a plain turn of the whole sky.
@MainActor final class PhotoSky {
    /// The three skies: lumpy stratocumulus with brighter gaps (Farmland Overcast), soft nimbostratus (Mud Road) and
    /// a heavy, lumpy base (Overcast Soil).
    enum Photo: String, CaseIterable {
        case stratocumulus, nimbostratus, base

        /// Its picture, 4096 columns round the horizon and the first again after the last, so the join is smoothed
        /// over like any other two columns.
        var file: String { "weather-sky-\(rawValue).jpg" }
        /// The spread of its structure about 1, as the bake measured it.
        var spread: Double { switch self { case .stratocumulus: 0.212; case .nimbostratus: 0.076; case .base: 0.154 } }
        /// The structure that 50, 60, 70, 80, 90 and 95% of its sky is darker than, as the bake measured it: where
        /// a broken layer covering that much opens.
        var darker: [Double] {
            switch self {
            case .stratocumulus: [0.940, 0.992, 1.054, 1.137, 1.276, 1.384]
            case .nimbostratus: [0.995, 1.010, 1.028, 1.051, 1.095, 1.143]
            case .base: [0.977, 1.016, 1.061, 1.120, 1.210, 1.287]
            }
        }
    }

    /// What a kind of weather asks of it: which sky; how strongly its structure is drawn (a power of it, 1 as
    /// photographed); and how much of the sky it covers, 1 a solid deck, less a broken layer with the sky between.
    struct Look: Equatable {
        var photo: Photo, strength: Double, cover = 1.0
    }

    static let size = CGSize(width: 4096, height: 512)
    /// How far a copy travels in its life, in heights of the deck's base; the least it lives, in seconds, so that a
    /// faster wind keeps less of the shear and the sky never churns; and the height up the view (its tangent) at
    /// which the turn that stands in for the rest moves cloud at the true rate.
    static let span = 0.9, cycle = 170.0, reference = 0.08

    let photo: Photo, strength: Double, broken: Bool
    /// How much of the sky a broken layer covers. A change eases in over a minute or so, as a report's numbers do.
    var cover: Double
    private var shown: Double
    private let texture: SKTexture
    /// Each copy's place and weight (columns 0 and 1: east, north, weight), then the photograph's turn, what keeps
    /// their mix as strong as either, and the structure a broken layer opens above.
    private let move = SKUniform(name: "u_photoMove", matrixFloat3x3: matrix_identity_float3x3)
    private var offsets: [SIMD2<Double>], phase: Double, turn: Double

    /// A sky starting at a part of its photograph of its own, wherever it is turned to, in a wind blowing `toward`
    /// (east, north). `weather.seed` pins the part, as it pins the cumulus (only the tests and snapshots set it).
    init(_ look: Look, toward: SIMD2<Double>) {
        (photo, strength, broken, cover, shown) = (look.photo, look.strength, look.cover < 1, look.cover, look.cover)
        let seed = UserDefaults.standard.integer(forKey: "weather.seed")
        var rng = SplitMix(state: seed > 0 ? UInt64(seed) &+ 0x5EED : .random(in: 1...UInt64.max))
        (turn, phase) = (.random(in: 0..<1, using: &rng), .random(in: 0..<1, using: &rng))
        offsets = [toward * ((phase - 0.5) * Self.span), toward * (((phase + 0.5).truncatingRemainder(dividingBy: 1) - 0.5) * Self.span)]
        // Made from its name, nothing is read until it is asked for, and it is asked for here on a thread of
        // SpriteKit's, while the rest of the scene is built: made from the picture, it was decoded on the spot,
        // 10 ms of the main thread.
        texture = sharedTexture(look.photo.file) { SKTexture(imageNamed: resource(look.photo.file).path) }
        texture.preload {}
        set()
    }

    /// Whether this is the sky `look` asks for, so that a scene built again for the same weather (the view turning
    /// at dawn, heavier rain) keeps the sky it had.
    func wears(_ look: Look) -> Bool { look.photo == photo && look.strength == strength && (look.cover < 1) == broken }

    /// The sky's shader with this sky as its cloud layer. `uniforms` are the scene's own for the sky, and `bottom`
    /// where the sky's sprite starts.
    func shader(bottom: Double, uniforms: [SKUniform]) -> SKShader {
        let parts = WeatherScene.skySource
        // A power of something spread about 1 has a higher mean: taken back out, so the sky is as bright as it was.
        let norm = 1 + strength * (strength - 1) / 2 * photo.spread * photo.spread
        let source = (Self.lookup + (broken ? "" : Self.solid) + parts.start + Self.density + parts.light + Self.lumps + parts.end)
            .replacingOccurrences(of: "SKY_BOTTOM", with: String(format: "%.6f", bottom))
            .replacingOccurrences(of: "PHOTO_W", with: String(format: "%.1f", Self.size.width))
            .replacingOccurrences(of: "PHOTO_V", with: String(format: "%.6f", 0.5 / Self.size.height))
            .replacingOccurrences(of: "PHOTO_K", with: String(format: "%.3f", strength))
            .replacingOccurrences(of: "PHOTO_NORM", with: String(format: "%.4f", norm))
            .replacingOccurrences(of: "PHOTO_D", with: broken ? "smoothstep(u_photoMove[2].z + 0.08, u_photoMove[2].z - 0.04, raw)" : "1.0")
        let unused: Set = broken ? ["u_drift"] : ["u_drift", "u_stars", "u_turn", "u_high", "u_highCol", "u_cirrusDrift"]
        return SKShader(source: shaderCommon + moonShade + source,
                        uniforms: uniforms.filter { !unused.contains($0.name) } + [SKUniform(name: "u_photo", texture: texture), move])
    }

    /// Moves the sky with the wind: `toward` the way it blows (east, north), `rate` in heights of the deck's base a
    /// second, and `across` how much of it is across the view, to the right.
    func drift(toward: SIMD2<Double>, rate: Double, across: Double, dt: Double) {
        let kept = min(1, Self.span / max(rate * Self.cycle, 1e-9)), step = rate * kept * dt, before = phase
        for copy in 0..<2 { offsets[copy] += toward * step }
        phase += step / Self.span
        // Each copy starts again upwind while it is out of sight, the two half a cycle apart.
        if phase >= 1 { phase -= 1; offsets[0] = toward * ((phase - 0.5) * Self.span) }
        if before < 0.5, phase >= 0.5 { offsets[1] = toward * ((phase - 1) * Self.span) }
        turn += rate * across * (1 - kept) * Self.reference * dt / (2 * .pi)
        turn -= turn.rounded(.down)
        shown += (cover - shown) * (1 - exp(-dt / 20))
        set()
    }

    private func set() {
        let w = pow(sin(.pi * phase), 2), norm = 1 / (w * w + (1 - w) * (1 - w)).squareRoot()
        // ponytail: straight lines between the six covers the bake measured, and on past both ends; a layer thinner
        // than half the sky, or one that closes up above 95%, wants more of the photograph's quantiles
        let darker = photo.darker, tenths = (shown - 0.5) * 10, low = min(max(Int(tenths), 0), 3)
        let gap = shown < 0.9 ? darker[low] + (darker[low + 1] - darker[low]) * (tenths - Double(low))
                              : darker[4] + (darker[5] - darker[4]) * (shown - 0.9) * 20
        move.matrixFloat3x3Value = simd_float3x3(columns: (
            [Float(offsets[0].x), Float(offsets[0].y), Float(2 * w)], [Float(offsets[1].x), Float(offsets[1].y), Float(2 * (1 - w))],
            [Float(turn), Float(norm), Float(gap)]))
    }

    /// Where the photograph saw the point of the deck that lies q base heights (east, north) from overhead: across by
    /// its bearing, turned by `turn`, and up by its elevation, 0 to 45 degrees.
    private static let lookup = """
    vec2 photoUV(vec2 q, float turn) {
        return vec2((fract(atan(q.x, q.y) / 6.2832 - turn) * PHOTO_W + 0.5) / (PHOTO_W + 1.0),
                    clamp(atan(1.0, length(q)) / 0.7854, PHOTO_V, 1.0 - PHOTO_V));
    }

    """

    /// A solid deck hides the stars and the cirrus: their parts of the shader compile to nothing, and their uniforms
    /// aren't passed, which leaves the shader room under the 30 or so it can take.
    private static let solid = """
    #define u_stars 0.0
    #define u_turn mat3(1.0)
    #define u_high 0.0
    #define u_highCol vec3(0.0)
    #define u_cirrusDrift vec2(0.0)

    """

    /// The cloud layer's density, in place of the noise's (`WeatherScene.skySource.density`).
    private static let density = """
                // The deck's structure from the photograph, twice: each copy moved its own way with the wind
                // (PhotoSky). Far off the two are the same clouds, so they add as they are; overhead they are
                // different ones, and their mix is kept as strong as either (u_photoMove[2].y).
                vec2 onDeck = rd.xy / max(rd.z, 0.01);
                float s1 = texture2D(u_photo, photoUV(onDeck - u_photoMove[0].xy, u_photoMove[2].x)).r - 0.5;
                float s2 = texture2D(u_photo, photoUV(onDeck - u_photoMove[1].xy, u_photoMove[2].x)).r - 0.5;
                float raw = max(1.0 + (s1 * u_photoMove[0].z + s2 * u_photoMove[1].z) * mix(1.0, u_photoMove[2].y, smoothstep(0.0, 0.12, rd.z)), 0.05);
                // Drawn stronger or gentler by a power of it. By day a deck's thick parts are its dark ones, lit
                // from above; by night it is lit from below, by the towns under it, and the thick, low parts are
                // the bright ones.
                float structure = pow(raw, PHOTO_K) / PHOTO_NORM;
                structure = mix(structure, 1.0 / structure, u_night * 1.6);
                // A solid deck is as thick everywhere; a broken layer is cloud where the photograph is dark, and
                // opens where it is brightest.
                float d = PHOTO_D;
                float du = d;
                float ds = d;

    """

    /// The underside's lumps, in place of the noise's (`WeatherScene.skySource.lumps`).
    private static let lumps = """
                // The photograph's own light and dark are the underside's lumps, and lightning shows through its
                // thin parts, softly.
                flashTex = 0.15 + 1.7 * smoothstep(0.55, 1.45, raw);
                base *= structure * exp(-0.6 * (u_cloud.z - 1.0));

    """
}
