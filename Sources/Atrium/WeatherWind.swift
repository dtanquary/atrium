import SpriteKit

/// Wind you can see on Weather's land (docs/weather/wind.md; Dave, 2026-12-08: "wind you can see build it"), by what
/// Canopy's wind taught: nothing bends the picture as one sheet, every piece moves on its own, and the wood stays
/// still. Gusts cross the open grass as bands of lighter grass that follow the ground, broad and slow far off and
/// finer near; each nearer tree and bush stirs spray by spray, leaning and paling in a gust, its trunk held; and the
/// nearest grass trembles in tufts. All of it by the wind of the weather shown, its mean, its gusts and the way it
/// blows, never less than a light breeze (`Canopy.Breeze.calm`: Dave, 2026-11-18, "just have there always be at
/// least some subtle wind"), or by one Settings hold (`knob`).
///
/// It is the ground's shader with the wind written into it (`source`): a second source, so without it the ground's
/// own is untouched, and one uniform (`u_wind`) set every frame from here. Which piece a point belongs to is the
/// ground's wind map (`WeatherGround.wind`); a ground without one shows the gusts' bands alone.
@MainActor final class WeatherWind {
    /// How hard it blows: as the weather shown has it (the live report's wind, or a locked kind's own 15 km/h), or
    /// one of Canopy's four held (`Canopy.held`: 2, 4.3, 8 and 12 m/s, each gusting to 1.6 times it), which the
    /// clouds' drift and the rain's lean then follow too.
    nonisolated static func knob(_ prefix: String) -> Knob {
        Knob(key: "\(prefix).wind", label: "Wind", range: 0...4, standard: 0, section: "Weather",
             format: .choice(["As the weather has it", "Light", "Breezy", "Windy", "Very windy"]))
    }

    /// A wind for pictures and films, km/h gusting to 1.6 times it, which comes before Settings': only tests and
    /// snapshots set it.
    nonisolated static let pin = "weather.windSpeed"

    /// `weather` in the wind Settings hold (`pick`, the knob's), or the pin's; as it is at pick 0.
    nonisolated static func held(_ weather: LiveWeather.Conditions, pick: Int, pin: Double? = nil) -> LiveWeather.Conditions {
        guard let mean = pin ?? (Canopy.held.indices.contains(pick - 1) ? Canopy.held[pick - 1] * 3.6 : nil) else { return weather }
        var weather = weather
        (weather.wind, weather.gusts) = (mean, mean / 0.62)
        return weather
    }

    /// The wind for the ground's shader, as a matrix's columns: the way it blows on the ground (across the view to
    /// the right, and away from it), how far the gusts have travelled (km) and the pieces' clock (0 to 1); how much
    /// lighter a gust's top leaves the grass, how far the sprays swing in a lull and at a gust's top (texels of the
    /// wind map) and how much paler a crown is at the top; how far a tree leans as a body in a lull and at the top
    /// (texels for each texel it stands above its foot) and how much a spray's light changes as its leaves turn, in
    /// a lull and at the top.
    let uniform = SKUniform(name: "u_wind", matrixFloat4x4: simd_float4x4())
    /// Whether the land wears the wind's shader, as of the last build: only then is it moved on.
    private(set) var dressed = false
    /// The wind shown, eased towards the weather's (`Canopy.Breeze`: two thirds of the way in five seconds), and its
    /// heading on the ground, anticlockwise from the view's right.
    private var breeze = Canopy.Breeze(seed: 1, Canopy.Blowing(heading: 0))
    private var travel = 0.0, clock = 0.0

    /// Gives `land` the shader it wears with the wind written into it, by `map`, the ground's wind map if it has one
    /// (one whose file isn't there counts as none), and starts the wind as the weather has it. With no land (the
    /// wind isn't offered), or if the wind can't be written into the source, the land keeps the shader it has and
    /// nothing moves.
    func dress(_ land: SKSpriteNode?, map: String?, mean: Double, gusts: Double, across: Double, away: Double) {
        dressed = false
        guard let land, let shader = land.shader, let ground = shader.source else { return }
        let texture = map.map(Self.map).flatMap { $0.size().width > 0 ? $0 : nil }
        guard let source = Self.source(ground, map: texture?.size()) else { return }
        land.shader = SKShader(source: source, uniforms: shader.uniforms + [uniform] + (texture.map { [SKUniform(name: "u_windMap", texture: $0)] } ?? []))
        dressed = true
        breeze = Canopy.Breeze(seed: 1, Self.blowing(mean: mean, gusts: gusts, across: across, away: away))
        blow(0, mean: mean, gusts: gusts, across: across, away: away)
    }

    /// The wind to show for a weather's mean wind and gusts (km/h) blowing `across` the view and `away` from it:
    /// Canopy's, so never less than a light breeze nor steadier than gusts of 1.3 times its mean.
    nonisolated static func blowing(mean: Double, gusts: Double, across: Double, away: Double) -> Canopy.Blowing {
        var wind = Canopy.blowing(pick: 0, report: LiveWeather.Conditions(wind: mean, gusts: gusts))
        wind.heading = atan2(away, across)
        return wind
    }

    /// How far the gusts travel before `travel` starts again, km, and what each size of them takes to repeat along
    /// the wind (`gusts` in the shader: the gusts' 1.2 km, and the waves' 0.16 km and the ripples' 0.03 km, which
    /// keep a quarter and a half of the travel back): a whole number of each, so nothing jumps as it wraps.
    nonisolated static let lap = 48.0, repeats = [1.2, 0.16 / 0.75, 0.03 / 0.5]

    /// Moves the wind on by `dt` seconds: it eases towards the weather's, the gusts travel on downwind at 1.75
    /// times the mean wind (as Canopy's cross its view), and the pieces' clock runs on, round in 30 s (each piece's
    /// pace is a whole number of turns of it, so it too wraps unseen).
    func blow(_ dt: Double, mean: Double, gusts: Double, across: Double, away: Double) {
        breeze.ease(to: Self.blowing(mean: mean, gusts: gusts, across: across, away: away), over: dt)
        travel = (travel + breeze.mean * 1.75e-3 * dt).truncatingRemainder(dividingBy: Self.lap)
        clock = (clock + dt / 30).truncatingRemainder(dividingBy: 1)
        let (u, lull, top) = (breeze.mean, breeze.mean * 0.56, breeze.gust)
        uniform.matrixFloat4x4Value = simd_float4x4(columns: (
            SIMD4(Float(breeze.downwind.x), Float(breeze.downwind.y), Float(travel), Float(clock)),
            SIMD4(Float(Self.sheen(u)), Float(Self.reach(lull)), Float(Self.reach(top)), Float(Self.pale(u))),
            SIMD4(Float(Self.lean(lull)), Float(Self.lean(top)), Float(Self.flicker(lull)), Float(Self.flicker(top))), .zero))
    }

    /// How much lighter the top of a gust leaves the open grass, by the mean wind (m/s): 0.06 in a light breeze, 0.15
    /// at 15 km/h and 0.28 at 30, where the tops measure 11 to 16% lighter, the stronger of the two Dave was shown.
    nonisolated static func sheen(_ u: Double) -> Double { 0.35 * (1 - exp(-pow(max(u, 0) / 6, 1.5))) }

    /// How far a spray swings each way in a wind of `u` m/s, texels of the wind map across (RMS; 0.55 of it up and
    /// down), for one about 250 m off: as Canopy's twigs and leaves rustle (`Breeze.rustle`, U^0.67), and never
    /// over three times the breeze's, so no spray is thrown clear of its neighbours.
    nonisolated static func reach(_ u: Double) -> Double { 0.55 * min(Canopy.Breeze.rustle(u) / Canopy.Breeze.leafReach, 3) }

    /// How far a tree leans as a body, texels for each texel it stands above its foot: as the wind's speed squared
    /// (Jackson et al. 2021, as Canopy's crowns), nothing to see in a breeze and plain in a gale.
    nonisolated static func lean(_ u: Double) -> Double { 0.08 * min(u * u / 196, 1.5) }

    /// How much paler a crown is at the top of a gust, as its leaves turn over.
    nonisolated static func pale(_ u: Double) -> Double { 0.06 * min(max(u, 0) / 8, 1) }

    /// How much a spray's light changes as its leaves turn (RMS), with as much again of glitter from leaf to leaf
    /// (half as much again near by, a quarter far off): by how hard leaves tremble (`Breeze.tremble`), so none in
    /// the lull of a light breeze.
    nonisolated static func flicker(_ u: Double) -> Double { 0.04 * Canopy.Breeze.tremble(u) }

    /// The fastest thing moving in a wind of `u` m/s gusting to `gust`, px a second at 2x on a 14" screen (1.48 to
    /// a texel of Fort Ord's map): the nearest sprays at the top of a gust (1.5 times the reach, at the 95th
    /// percentile of their speed, 8.6 times the reach a second by the baked noise) and the top of a crown 80 texels
    /// tall swaying as a body (3.6 times 0.4 of its lean a second). 18 px a second at 15 km/h, 35 at 30 and 52 at
    /// 50, so at 30 fps nothing steps 2 px. The gusts' bands are soft, and aren't counted.
    nonisolated static func fastest(gust: Double) -> Double { 1.48 * (8.6 * 1.5 * reach(gust) + 3.6 * 0.4 * 80 * lean(gust)) }

    /// The ceiling on battery that shows the wind there is: about 2 px a frame or less.
    var batteryRate: Int {
        let speed = Self.fastest(gust: breeze.gust)
        return speed <= 30 ? 15 : speed <= 40 ? 20 : 30
    }

    /// A ground's wind map (baked by docs/weather/windmap.py). Shared, and let go with the last scene showing it.
    static func map(_ name: String) -> SKTexture {
        sharedTexture(name) {
            guard let map = bytes(name) else { return SKTexture() }
            return SKTexture(data: map.data, size: CGSize(width: map.width, height: map.height), flipped: true)
        }
    }

    /// A wind map's picture as its bytes are, four to a texel from the top left (the fourth unused): two of them
    /// carry the distance in 16 bits, which any colour matching on the way in would break.
    nonisolated static func bytes(_ name: String) -> (data: Data, width: Int, height: Int)? {
        guard let file = CGImageSourceCreateWithURL(resource(name) as CFURL, nil), let image = CGImageSourceCreateImageAtIndex(file, 0, nil),
              let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width * 4,
                                      space: image.colorSpace ?? CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue),
              let data = context.data
        else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        return (Data(bytes: data, count: image.width * image.height * 4), image.width, image.height)
    }

    /// The ground's shader (`ground`, its source) with the wind written into it; nil if the lines it is written in
    /// by aren't there. With a wind map (`map`, its size: two maps one over the other) the photo and its aux map are
    /// read where the wind has moved each piece from (`wtc`), the wind's start going in at the top of `main` and its
    /// light just before the land is lit. Without one nothing moves, and the gusts' bands lie by the aux map's own
    /// distances, without their finest ripples (those would step along its 8 bits' terraces) and at 0.57 of their
    /// strength, the lighter of the two Dave was shown: those distances bend towards each tree's own round it, so a
    /// band draws a pale ring round a bush as it passes, which he wanted gone before the stronger went out.
    nonisolated static func source(_ ground: String, map: CGSize?) -> String? {
        let (top, lit) = ("void main() {\n", "    vec3 land = albedo * albedo")
        guard ground.contains(top), ground.contains(lit) else { return nil }
        guard let map else {
            let coarse = gusts.replacingOccurrences(of: "wSeen.z > 0.0", with: "false")
            let lighter = light.replacingOccurrences(of: "u_wind[1].x", with: "(u_wind[1].x * 0.57)")
            return ground.replacingOccurrences(of: top, with: functions + top)
                .replacingOccurrences(of: lit, with: "    float wDepth = aux.r;\n" + coarse + "    float wOver = wGust;\n    float wLight = 0.0;\n" + lighter + lit)
        }
        let size = String(format: "vec2(%.1f, %.1f)", map.width, map.height / 2)
        return ground.replacingOccurrences(of: "v_tex_coord", with: "wtc")
            .replacingOccurrences(of: top, with: functions + top + (start + gusts + pieces).replacingOccurrences(of: "WIND_SIZE", with: size))
            .replacingOccurrences(of: lit, with: light + lit)
    }

    private nonisolated static let functions = """
    // Wind you can see (WeatherWind.swift). How far off a point of the land is, km, by its log distance: the ground's own law.
    float windAway(float d) { return (pow(32.0, d) - 1.0) / 3.1; }
    // How far the baked noise's red is from its middle, in its own spread: it runs 0.44 +- 0.12, not 0.5.
    float windDev(float n) { return (n - 0.44) / 0.118; }


    """

    /// The top of `main` with a wind map: its upper half, read smoothed, is the land's distance in 16 bits and how
    /// free this point is to move.
    private nonisolated static let start = """
        vec3 wA = texture2D(u_windMap, vec2(v_tex_coord.x, 0.5 + 0.5 * clamp(v_tex_coord.y, 0.002, 1.0))).rgb;
        float wDepth = (wA.r * 65280.0 + wA.g * 255.0) / 65535.0;

    """

    /// The gusts over a point of the land `wDepth` away (log distance): `u_wind[0]` is the way the wind blows on the
    /// ground, how far the gusts have travelled and the pieces' clock.
    private nonisolated static let gusts = """
        // Where this point's ground lies, km across the view and away, and the gusts over it: the baked noise read
        // along the wind and across it at three sizes, each travelling downwind at a pace of its own, so the pattern
        // changes as it goes: gusts 150-300 m long, waves 20-40 m with their crests across the wind, and ripples a
        // few metres long. Each is read only where a pixel covers little enough ground to show it, so far hills show
        // broad slow bands and near ones the finer ripples in them.
        float wAway = windAway(wDepth);
        float wX = ((u_frame.x + v_tex_coord.x * u_frame.z) * 2.0 - 1.0) * u_cam.x;
        vec2 wG = vec2(wX * wAway, wAway);
        float wS = dot(wG, u_wind[0].xy) - u_wind[0].z;
        float wC = dot(wG, vec2(-u_wind[0].y, u_wind[0].x));
        float wFoot = length(fwidth(wG));
        vec3 wSeen = 1.0 - vec3(smoothstep(0.03, 0.12, wFoot), smoothstep(0.004, 0.016, wFoot), smoothstep(0.0008, 0.003, wFoot));
        float wBig = windDev(texture2D(u_noise, nuv(vec2(wS / 1.2, wC / 0.8))).r) * wSeen.x;
        float wMid = 0.0;
        float wFine = 0.0;
        if (wSeen.y > 0.0) { wMid = windDev(texture2D(u_noise, nuv(vec2((wS + u_wind[0].z * 0.25) / 0.16, wC / 0.32) + 0.37)).r) * wSeen.y; }
        if (wSeen.z > 0.0) { wFine = windDev(texture2D(u_noise, nuv(vec2((wS + u_wind[0].z * 0.5) / 0.03, wC / 0.06) + 0.71)).r) * wSeen.z; }
        float wGust = smoothstep(-0.2, 1.4, 0.8 * wBig + 0.6 * wMid); // 0 in a lull to 1 at the top of a gust

    """

    /// What moves, by the wind map's lower half, read at a texel's middle: which tree, which piece of it (a spray, or
    /// a tuft of the nearest grass) and how far it stands above the tree's foot. Ends by naming `wtc`, where the
    /// photo and its aux map are read from.
    private nonisolated static let pieces = """
        vec2 wMove = vec2(0.0);
        float wOver = wGust;  // the gust over the leaves here
        float wLight = 0.0;   // how much lighter this spray is just now, as its leaves turn
        if (wA.b > 0.0) { // not the wood, the far woods or the open hills
            vec2 wCell = (floor(v_tex_coord * WIND_SIZE) + 0.5) / WIND_SIZE;
            vec3 wB = floor(texture2D(u_windMap, vec2(wCell.x, 0.5 * wCell.y)).rgb * 255.0 + 0.5);
            float wTree = step(0.5, wB.r);
            float wNear = wAway;
            float wLean = 0.0;
            if (wTree > 0.5) {
                // A tree takes the gust at its foot, all of it together, so it starts to move as the band reaches the
                // grass beside it. (The grass round it keeps its own: given the foot's, a pale ring stood round a
                // bush on a slope as a gust passed.) As a body it leans downwind in the gust and sways at a pace of
                // its own about its foot: the noise read along a row of its own.
                wNear = windAway(wB.r / 255.0);
                vec2 wF = vec2(wX * wNear, wNear);
                float wFs = dot(wF, u_wind[0].xy) - u_wind[0].z;
                float wFc = dot(wF, vec2(-u_wind[0].y, u_wind[0].x));
                wOver = smoothstep(-0.2, 1.4, 0.8 * windDev(texture2D(u_noise, nuv(vec2(wFs / 1.2, wFc / 0.8))).r)
                    + 0.6 * windDev(texture2D(u_noise, nuv(vec2((wFs + u_wind[0].z * 0.25) / 0.16, wFc / 0.32) + 0.37)).r));
                float wSway = windDev(texture2D(u_noise, nuv(vec2(wB.r * 0.7548777 + u_wind[0].w * 4.0, wB.r * 0.5698403))).r);
                wLean = mix(u_wind[2].x, u_wind[2].y, wOver) * (0.6 * u_wind[0].x * wOver + (0.2 + 0.2 * abs(u_wind[0].x)) * wSway) * wB.b;
            }
            // Each spray and tuft is a piece of its own: it wanders about its place as the noise read along a row of
            // its own goes by, a swing at about 0.7-1.3 Hz with a smaller tremble to 5 Hz on it, and leans downwind
            // in the gust. Further for what is nearer, and a third as far for a tuft; none under snow.
            float wId = wB.g + wB.r * 3.7;
            vec4 wOwn = texture2D(u_noise, nuv(vec2(wId * 0.7548777 + u_wind[0].w * (4.0 + mod(wB.g, 3.0)), wId * 0.5698403)));
            float wClose = clamp(0.25 / max(wAway, 0.05), 0.25, 1.5);
            float wReach = mix(u_wind[1].y, u_wind[1].z, wOver) * wClose * mix(0.35 * (1.0 - u_snow), 1.0, wTree);
            wMove = (vec2(wLean, 0.0) + (vec2(wOwn.a - 0.51, 0.55 * (wOwn.r - 0.44)) / 0.128 + vec2(0.8 * u_wind[0].x * wOver, 0.0)) * wReach) * wA.b;
            // Its light changes as its leaves turn, and the leaves glitter, texel by texel of the map: not the wood.
            float wGlit = texture2D(u_noise, nuv(wCell * WIND_SIZE * 0.0731 + vec2(u_wind[0].w * 3.0, wId * 0.37))).b;
            wLight = (wOwn.b - 0.5 + (wGlit - 0.5) * wClose) / 0.136 * mix(u_wind[2].z, u_wind[2].w, wOver) * wTree * wA.b;
        }
        vec2 wtc = v_tex_coord - wMove / WIND_SIZE;

    """

    /// The wind's light, just before the land is lit.
    private nonisolated static let light = """
        // Wind you can see. Gusts on the open grass: where the blades lie over they catch the sky, lighter and paler,
        // with the finer ripples inside the gust near by; between gusts the photo is as it was, a touch darker. Each
        // size counts where it can be seen. Not on the trees, the scrub or the soil, nor under snow.
        vec3 wRaw = photo.rgb / max(photo.a, 0.004);
        float wLeaf = smoothstep(0.3, 0.7, aux.g);
        float wGrass = smoothstep(-0.03, 0.01, wRaw.g - wRaw.r) * smoothstep(0.04, 0.12, wRaw.g - wRaw.b) * (1.0 - wLeaf) * (1.0 - u_snow);
        float wBand = smoothstep(-0.1, 1.5, (0.6 * wBig + 0.6 * wMid + 0.53 * wFine) / sqrt(0.36 * (wSeen.x + wSeen.y + 0.78 * wSeen.z) + 0.02)) - 0.1;
        albedo *= 1.0 + u_wind[1].x * wBand * wGrass;
        albedo = mix(albedo, vec3(dot(albedo, vec3(0.3, 0.59, 0.11))) * vec3(1.03, 1.0, 0.88), clamp(u_wind[1].x * 0.6 * max(wBand, 0.0) * wGrass, 0.0, 0.4));
        // The leaves: a crown a little paler as the gust turns its leaves over, and each spray's own light as it stirs.
        albedo *= 1.0 + wLeaf * (wLight + u_wind[1].w * (wOver - 0.4));

    """
}
