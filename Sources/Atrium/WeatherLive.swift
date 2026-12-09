import Foundation
import simd

/// Weather's skies from the numbers in the live report, where it went by the weather code alone: rain and snow by
/// how hard they are falling, and haze by how far you can see (docs/weather/live.md). Here are the mappings from the
/// report's numbers to what is drawn and the shaders for rain and snow drawn so; `WeatherScene` keeps the state
/// (`// MARK: - Live` in Weather.swift). From Dave's picks of 2026-12-08, hidden as unfinished until he says.
enum WeatherLive {
    /// The row of `table` at `x`: between the two rows round it, and held at the table's ends.
    static func between<Row: SIMD>(_ table: [(at: Double, row: Row)], _ x: Double) -> Row where Row.Scalar == Double {
        guard let i = table.firstIndex(where: { $0.at >= x }) else { return table[table.count - 1].row }
        guard i > 0 else { return table[0].row }
        let (a, b) = (table[i - 1], table[i])
        return a.row + (b.row - a.row) * ((x - a.at) / (b.at - a.at))
    }

    /// The Weather menu's picks for the skies that are built here, after the eight it has, so that a stored pick
    /// keeps its meaning: 9 a mostly cloudy sky (partly cloudy, 75% cover) and 10 sunshine and showers (moderate
    /// showers under 70%). Both are listed while either is offered, and neither otherwise: a 9 or 10 stored while
    /// they were then reads as the menu's last, Thunderstorm, as a knob's value is held to its range.
    static var picks: [String] { WeatherScene.offers(.cover) || WeatherScene.offers(.showers) ? ["Mostly cloudy", "Showers"] : [] }

    // MARK: A mostly cloudy sky

    /// The cover to ask of the photographed stratocumulus (`PhotoSky.Look.cover`) for a broken layer that is `layer`
    /// of the way from nothing to all there is of it. `PhotoSky` opens the layer where the photograph is brighter
    /// than a level it takes from the cover, on lines through the six it was measured at (50 to 95%) and on down the
    /// first of them; with the soft edge a broken layer has here (`softEdged`) cloud shows from well above that
    /// level, so the covers are measured, not worked out: the share of the sky's pixels the layer changed, by 10 of
    /// 255 and by 40, in renders at 16 covers at noon in December and in June (docs/weather/live.md, A mostly cloudy
    /// sky), which comes to 0.8 with all of it there. These are the covers where that share is 0.8 of `layer`, and the
    /// first is under the photograph's darkest with the edge taken off: nothing at all.
    static func layerCover(_ layer: Double) -> Double {
        between(zip([0, 0.02, 0.05, 0.1, 0.2, 0.3, 0.4, 0.5, 0.6, 0.7, 0.8, 0.9, 1],
                    [-1.9, -1, -0.82, -0.65, -0.5, -0.39, -0.3, -0.22, -0.12, -0.01, 0.17, 0.46, 0.95]).map { (at: $0, row: SIMD2($1, 0)) }, layer)[0]
    }

    /// High cloud as the sky's cirrus is asked for it (`u_high`) under a mostly cloudy sky: the streaks it always
    /// was up to four fifths of the sky (0.7 of the share), and from there closing into one thin sheet, whole when
    /// the report gives all the sky: an "overcast" of high cloud alone is that sheet, not a low grey ceiling.
    static func veil(_ high: Double) -> Float {
        Float(high > 80 ? 0.56 + (min(high, 100) - 80) * 0.022 : min(high / 100, 1) * 0.7)
    }

    /// How brightly the cirrus is lit, by how much of it is drawn: as it always was up to 0.56, falling to 0.3 of
    /// that by 0.78 (high cloud over nine tenths of the sky). The cirrus is lit as wisps are, each far brighter
    /// than the sky round it, and a sheet lit so was a blank white sky with blue slashes in it (rendered,
    /// 2026-12-09); cirrostratus is a milky veil with the blue behind it. The wisps are also 30 times as bright
    /// beside the Sun as away from it, and a sheet of that round a Sun in the view (`glare`, 0 to 1) burnt out a
    /// third of the sky: there it is lit a tenth as brightly again, which leaves a glow round the Sun and the
    /// sheet's fibres across the blue.
    static func veilLight(_ cirrus: Float, glare: Double = 0) -> Double {
        1 - (1 - 0.3 * (1 - 0.9 * glare)) * min(max((Double(cirrus) - 0.56) / 0.22, 0), 1)
    }

    /// The sky shader's numbers for that layer: its cover (only ever above 0, which is what has the shader draw a
    /// layer at all; how much shows is the photograph's, `layerCover`), its thickness and how much of a deck it is
    /// lit as. Thin and heaped while there is little of it, so its patches are white; thicker and flatter as it
    /// closes, toward the grey of the solid deck it becomes at 95%.
    /// Shower cloud (`wet`) is thicker, so greyer, with all of it there.
    static func layerClouds(_ layer: Double, wet: Bool = false) -> (cover: Float, thickness: Float, deck: Float) {
        (Float(max(layer * 0.9, 0.01)), Float(0.5 + (wet ? 1 : 0.4) * layer), Float(0.15 + 0.25 * layer))
    }

    /// A photographed sky's shader with its broken layer's edge made soft. In the photograph's structure, which is
    /// spread 0.21 about 1, the layer thickens from nothing 0.35 above its level to all of it 0.2 below: a patch is
    /// thin and white at its margins and grey only in its core, as broken cloud is. At 0.08 and 0.04, the widths it
    /// comes with, every patch was one flat grey with a bright line round it.
    static func softEdged(_ shader: String) -> String {
        shader.replacingOccurrences(of: hardEdge, with: "smoothstep(u_photoMove[2].z + 0.35, u_photoMove[2].z - 0.2, raw)")
    }
    static let hardEdge = "smoothstep(u_photoMove[2].z + 0.08, u_photoMove[2].z - 0.04, raw)"

    // MARK: Sunshine and showers

    /// How hard a shower is falling `seconds` into the hour, as a share of its rate: a burst every five minutes, a
    /// minute and a half coming on, half a minute at its hardest, a minute and three quarters easing off, then a lull
    /// of thin rain until the next. No two running are as hard. Twelve to the hour, so the clock's wrap is no jump.
    static func burst(_ seconds: Double) -> Double { 0.2 + 2.3 * gush(seconds) }

    /// The burst alone, 0 in a lull to 1 at the hardest of the hardest.
    static func gush(_ seconds: Double) -> Double {
        let phase = seconds / 300 - (seconds / 300).rounded(.down), hard = [1, 0.55, 0.8, 0.45, 0.95, 0.65][Int(seconds / 300) % 6]
        return hard * simd_smoothstep(0.12, 0.42, phase) * (1 - simd_smoothstep(0.5, 0.85, phase))
    }

    /// How bright the rainbow is `seconds` into the hour, 0…1: faint through the lull and the burst's onset, when the
    /// cloud that rains is over the Sun too, and brightest as the burst eases off and the Sun comes back on rain
    /// still falling.
    static func bowShows(_ seconds: Double) -> Double {
        let phase = seconds / 300 - (seconds / 300).rounded(.down)
        return 0.3 + 0.7 * simd_smoothstep(0.45, 0.7, phase) * (1 - simd_smoothstep(0.85, 1, phase))
    }

    /// The rainbow, added to the picture over the sky and the far hills: the primary bow 42° round the point opposite
    /// the Sun, red outside, with Alexander's dark band outside it and the sky a little brighter inside; in a hard
    /// shower the secondary at 51°, its colours the other way round and under half as bright. Shown only where there
    /// is rain to make it: nothing on ground nearer than the rain (the land's own depth), and in patches that drift
    /// with the cloud. `u_bow` is its light (the Sun's colour times how bright it is) and the secondary's share.
    static let bowShader = """
    vec2 nuv(vec2 p) { return (fract(p) * 256.0 + 0.5) / 257.0; }
    float band(float x, float c, float w) { float d = (x - c) / w; return exp(-d * d); }
    vec3 bowColour(float x) { return vec3(band(x, 0.8, 0.24) + 0.3 * band(x, 0.02, 0.13), band(x, 0.5, 0.21), band(x, 0.2, 0.22)); }
    void main() {
        vec2 uv = v_tex_coord;
        vec3 rd = normalize(u_right * ((uv.x * 2.0 - 1.0) * u_cam.x) + u_fwd + vec3(0.0, 0.0, (uv.y - u_cam.z) * 2.0 * u_cam.y));
        float ang = acos(clamp(dot(rd, -u_sun), -1.0, 1.0)) * 57.29578;
        vec3 light = bowColour((ang - 40.3) / 2.2) * smoothstep(39.3, 40.3, ang) * smoothstep(43.4, 42.4, ang);
        light += u_bow.a * 0.4 * bowColour((53.7 - ang) / 3.4) * smoothstep(49.3, 50.3, ang) * smoothstep(54.8, 53.6, ang);
        light += vec3(0.2) * smoothstep(41.4, 39.8, ang) * exp(-max(40.3 - ang, 0.0) / 13.0);
        vec2 g = (uv - u_frame.xy) / u_frame.zw;
        float far = g.y < 1.0 ? (pow(32.0, texture2D(u_aux, g).r) - 1.0) / 3.1 : 10.0;
        float patch = texture2D(u_noise, nuv(uv * vec2(0.5, 0.8) + vec2(u_billow, 0.3))).r;
        float there = (1.0 - exp(-far * 0.3)) * (0.5 + 0.8 * smoothstep(0.3, 0.7, patch));
        light = mix(light, vec3(dot(light, vec3(0.3, 0.5, 0.2))), 0.2);
        gl_FragColor = vec4(light * u_bow.rgb * there, 0.0);
    }
    """

    // MARK: Rain

    /// How rain of `mmPerHour` is drawn, laid out as the rain shader's uniforms take it. The shader has five layers of
    /// streaks, each a size of drop at a distance, from fine slow dashes to long fast streaks, and a layer's grid and
    /// speed never change, so a change of rate moves no streak: it only changes how many there are. The first five
    /// numbers are the share of each layer's cells that hold a streak, finest first; then a streak's length as a
    /// share of its cell, and its width and brightness as multiples of plain rain's; then how much the rain comes
    /// in sheets, 0…1. Drizzle is all fine dashes, a downpour mostly long bright streaks: Marshall and Palmer's
    /// drops have a median of 0.9·R^0.21 mm by volume at R mm/h, and a drop D mm across falls at 3.78·D^0.67 m/s
    /// (Atlas and Ulbrich 1977), so harder rain is bigger drops falling faster. The numbers themselves are a look.
    static func rain(_ mmPerHour: Double) -> SIMD16<Double> { between(rains, log10(max(mmPerHour, 0.05))) }

    private static let rains: [(at: Double, row: SIMD16<Double>)] = [
        //            streaks in each layer             length width bright  sheets
        (log10(0.2), [0.75, 0.35, 0.05, 0.00, 0.00,     0.35, 0.80, 0.90,   0.00, 0, 0, 0, 0, 0, 0, 0]),
        (log10(2.0), [0.35, 0.50, 0.30, 0.05, 0.00,     0.45, 0.90, 1.10,   0.00, 0, 0, 0, 0, 0, 0, 0]),
        (log10(8.0), [0.30, 0.50, 0.50, 0.30, 0.05,     0.50, 1.00, 1.40,   0.40, 0, 0, 0, 0, 0, 0, 0]),
        (log10(25.0), [0.30, 0.50, 0.55, 0.42, 0.18,    0.62, 1.10, 1.70,   0.85, 0, 0, 0, 0, 0, 0, 0]),
        (log10(60.0), [0.30, 0.50, 0.60, 0.52, 0.32,    0.72, 1.20, 1.90,   1.00, 0, 0, 0, 0, 0, 0, 0]),
    ]

    /// What light loses to rain of `mmPerHour`, per km: 0.25·R^0.63, the visibility in widespread rain that Atlas
    /// (1953) gives, 11.6·R^-0.63 km, turned back into an extinction. Taken from the mock-up's reading of a thesis
    /// that quotes the paper, not from the paper.
    static func rainExtinction(_ mmPerHour: Double) -> Double { 0.25 * pow(max(mmPerHour, 0), 0.63) }

    /// The fog the sky and the ground draw for rain of `mmPerHour` (`u_fog`; the ground loses 0.45 of it per km): all
    /// of a little rain's own extinction, and never more than 1 a km, which leaves the near slopes in a downpour
    /// where the true number left a blank grey screen.
    static func rainVeil(_ mmPerHour: Double) -> Double { (1 - exp(-rainExtinction(mmPerHour))) / 0.45 }

    /// Weather's sky shader or its ground shader for rain and snow drawn by their rate: where the veil is thick
    /// (the fog bank the two draw from 0.35 to 0.5 of `u_fog`) it takes the deck's own grey, the same right across.
    /// As written, the bank takes a twelfth of its light from the clear sky's horizon in its own column, the sunset
    /// showing under the deck: right for the thin veil rain had, but a heavy rain's veil is most of the picture, and
    /// at a low Sun it stood pale and pink in pillars, far lighter than the cloud it fell from. 1.7 times the
    /// deck's grey is about what the bank comes to at noon. A second source, so that nothing changes while this is
    /// hidden.
    static func veiled(_ shader: String) -> String {
        shader.contains(bankLight) ? shader.replacingOccurrences(of: bankLight, with: "bank = u_deck.rgb * 1.7;")
            : shader.replacingOccurrences(of: thinVeil, with: "vec3 veil = mix(haze, u_deck.rgb * 1.7, smoothstep(0.35, 0.5, u_fog)); "
                + "vec3 fogCol = mix(veil, vec3(dot(veil, vec3(0.3, 0.5, 0.2))), 0.7) * 0.95;")
    }
    /// The lines `veiled` rewrites: the sky's fog colour, and the horizon's light in the ground's bank.
    static let thinVeil = "vec3 fogCol = mix(haze, vec3(dot(haze, vec3(0.3, 0.5, 0.2))), 0.7) * 0.95;"
    static let bankLight = "bank = mix(min(low, vec3(mix(40.0, 1.5, u_deck.a))), bank, u_deck.a);"

    /// How hard the wind blows `seconds` into the hour, from 0 at its mean to 1 at the reported gusts: a gust every
    /// twelve seconds or so, some of them missed. Whole numbers of swings to the hour, so the clock's wrap is no jump.
    static func gust(_ seconds: Double) -> Double {
        max(sin(seconds * 2 * .pi * 300 / 3600) * sin(seconds * 2 * .pi * 137 / 3600 + 1), 0)
    }

    /// Rain by its rate: `u_rate` is the share of the first four layers' cells that hold a streak, `u_fall` the fifth's
    /// and a streak's length, width and brightness (`rain(_:)`), `u_sheet` how much it comes in sheets, the film of
    /// rain too far off to see as streaks, how far the sheets have crossed, and the lean.
    static let rainShader = """
    // One layer of rain: streaks one to a cell of a grid that falls at its own speed, sheared by the wind. `fi` is
    // the layer, 0 the finest and slowest; `share` how many of its cells hold a streak; `look` a streak's length as
    // a share of its cell and its width as a multiple. Fine drops fall slower, so the wind leans them further.
    float streaks(vec2 pts, float t, float fi, float share, float lean, vec2 look) {
        float cell = 5.0 + fi * (2.0 + fi * 1.45);
        vec2 g = vec2(cell, cell * (3.0 + fi * (1.25 + 0.19 * fi)));
        vec2 p = pts + vec2(pts.y * lean * (1.8 - 0.2 * fi), 0.0);
        p.y += t * (200.0 + fi * (150.0 + 56.0 * fi));
        vec2 id = floor(p / g);
        vec4 h = hash42(id + fi * 17.0);
        vec2 f = p / g - id;
        float x = abs(f.x - 0.15 - 0.7 * h.x) * cell / ((0.5 + fi * 0.45) * look.y);
        float y = f.y - h.y * (1.0 - look.x);
        return smoothstep(h.z, h.z + 0.06, share) * exp(-x * x) * smoothstep(0.0, 0.3 * look.x, y) * smoothstep(look.x, 0.4 * look.x, y)
            * (0.09 + 0.03 * fi);
    }

    void main() {
        vec2 pts = v_tex_coord * u_size;
        float t = u_clock;
        // Heavier rain comes in sheets: bands of more of it that lean as the rain does and cross with the wind.
        float band = noise(vec2((pts.x + pts.y * u_sheet.w) * 0.0021 - u_sheet.z, pts.y * 0.0011 + t / 18.0));
        float sheet = 1.0 + u_sheet.x * (smoothstep(0.25, 0.75, band) * 1.2 - 0.3); // a lull is still rain
        float rain = streaks(pts, t, 0.0, u_rate.x * sheet, u_sheet.w, u_fall.yz) + streaks(pts, t, 1.0, u_rate.y * sheet, u_sheet.w, u_fall.yz)
            + streaks(pts, t, 2.0, u_rate.z * sheet, u_sheet.w, u_fall.yz) + streaks(pts, t, 3.0, u_rate.w * sheet, u_sheet.w, u_fall.yz)
            + streaks(pts, t, 4.0, u_fall.x * sheet, u_sheet.w, u_fall.yz);
        float a = clamp(rain * u_fall.w, 0.0, 1.0);
        // Rain too far off to see as streaks is a film over everything, thicker in the sheets.
        a += (1.0 - a) * clamp(u_sheet.y * sheet, 0.0, 0.6);
        // A stroke of lightning lights the rain in the air as it lights the cloud.
        a = clamp(a * (1.0 + 1.5 * u_flash), 0.0, 1.0);
        gl_FragColor = vec4((min(u_rainCol * 1.2, vec3(1.0)) + vec3(0.85, 0.76, 0.86) * u_flash * 0.35) * a, a);
    }
    """

    // MARK: Snow

    /// How snow of `cmPerHour` is drawn in air at `air` °C: the share of the flakes' cells that hold one (1 is the
    /// heavy snow the shader was written for), and a flake's size and fall speed as multiples of that snow's. Flakes
    /// are 2 mm crystals in hard cold, 5 mm aggregates a little under freezing and 8 mm wet clumps at it (Stewart
    /// et al. 2015, as `GlassWeather.flakeSize`), and wet clumps fall about twice as fast as crystals. The same
    /// water as smaller flakes is more of them.
    static func snow(_ cmPerHour: Double, air: Double) -> (amount: Double, size: Double, speed: Double) {
        let size = between([(-12, SIMD2(0.55, 0)), (-6, SIMD2(0.7, 0)), (-2.5, SIMD2(0.9, 0)), (0.5, SIMD2(1.3, 0))], air).x
        let amount = min(max(0.45 + 0.5 * log10(max(cmPerHour, 0.02) / 0.1), 0.3), 1.4) * (1.45 - 0.45 * size)
        return (amount, size, 0.6 + 0.78 * (size - 0.4))
    }

    /// The fog the sky and the ground draw for snow of `cmPerHour`. A look, not a measurement: observers grade snow
    /// by a visibility of a kilometre and less, which drawn true is a white screen at every rate. This runs from
    /// flurries that leave the far ridge plain to heavy snow that takes it and half of the middle one.
    static func snowVeil(_ cmPerHour: Double) -> Double {
        between([(-1, SIMD2(0.12, 0)), (log10(0.5), SIMD2(0.22, 0)), (log10(1.5), SIMD2(0.32, 0)), (log10(4), SIMD2(0.45, 0)),
                 (log10(8), SIMD2(0.55, 0))], log10(max(cmPerHour, 0.02))).x
    }

    /// Snow by its rate and the air's temperature: `u_flake` is a flake's size as a multiple, how far the snow has
    /// fallen and drifted (so its speed and the wind can change without a jump), and the share of cells that hold one.
    static let snowShader = """
    void main() {
        vec2 pts = v_tex_coord * u_size;
        float t = u_clock;
        // Five depths of flakes swaying down, the near ones big, soft and out of focus. Each stays inside its cell,
        // or it's clipped into a square.
        float snow = 0.0;
        for (int i = 0; i < 5; i++) {
            float fi = float(i);
            float cell = 14.0 + fi * 16.0;
            vec2 p = pts + vec2(-u_flake.z * (2.0 + fi), u_flake.y * (18.0 + fi * 14.0));
            vec2 id = floor(p / cell);
            vec4 h = hash42(id + fi * 31.0);
            float r = max((0.8 + fi * fi * 0.35) * u_flake.x, 0.65);
            float blur = 0.3 + fi * 0.12;
            float room = max(0.5 - r * (1.0 + blur) / cell - 0.08, 0.0);
            vec2 f = (fract(p / cell) - 0.5 - (h.xy - 0.5) * 2.0 * room * vec2(0.6, 1.0)) * cell;
            f.x += sin(t * (0.6 + h.z) + h.w * 6.28) * cell * room * 0.4;
            float d = length(f) / r;
            snow += smoothstep(h.w, h.w + 0.06, u_flake.w * (0.7 - fi * 0.1)) * smoothstep(1.0 + blur, 1.0 - blur, d) * (0.8 - fi * 0.12);
        }
        float b = clamp(snow, 0.0, 1.0);
        gl_FragColor = vec4(u_snowCol * b, b);
    }
    """

    // MARK: Haze

    /// The air where you can see `metres`, as the report gives it: what the ground's haze takes out of the light per
    /// km (`u_haze`; 0.05 is the clear air Weather always drew, about 80 km), how much more than that the sky pales
    /// by (`hazed`), and how much mist there is (`u_fog`, as fog's own). The reported figure is drawn doubled, by
    /// Koschmieder's 3.912 over the distance, since it runs low: 22 km on an ordinary day, which taken straight was
    /// hazier than Weather had ever looked (Dave's pick, 2026-12-08). Haze has to meet fog without a jump, and fog
    /// at a kilometre is drawn far thinner than it is, so the ground's haze stops thickening at 10 km reported and
    /// from there down to 1 km gives way to mist, which reaches fog's own thickness there.
    static func air(visibility metres: Double) -> (haze: Double, sky: Double, mist: Double) {
        let extinction = 3.912 / (2 * max(metres, 50) / 1000)
        let misty = min(max(1 - log10(max(metres, 50) / 1000), 0), 1) // 0 at 10 km and beyond, 1 at 1 km and nearer
        let mist = min(max(1.6 - 0.4 * log10(max(metres, 50)), 0), 0.9)  // fog's own curve, which is 0 at 10 km
        return (min(max(extinction, 0.05), 0.2) - 0.15 * misty, min(max(extinction, 0.05), 0.4) - 0.05, mist)
    }

    /// How much of a light `up` the sky (the sine of its height) comes through haze of `more` per km than clear air:
    /// the low air's own, 1.2 km deep (the scale height the sky's bake gives its aerosols).
    static func through(_ more: Double, up: Double) -> Double { exp(-more * 1.2 / max(up + 0.015, 0.015)) }

    /// The sky's light `light` in a direction `up` (the sine of its height), paled by haze of `more` per km than
    /// clear air. It goes toward the horizon's own light in its column, `horizon`, low down, and toward its own
    /// brightened higher up (the horizon's alone, carried up its column, stood over a low Sun as a pillar), with
    /// up to half its colour gone: a pale sky, a paler horizon, and a wide glow round a low Sun.
    static func hazed(_ light: SIMD3<Double>, horizon: SIMD3<Double>, up: Double, by more: Double) -> SIMD3<Double> {
        // No brighter than the baked sky holds (4), as the shaders read it back.
        let own = simd_min(light, SIMD3(repeating: 4)) * 1.5, low = exp(-max(up, 0) * 7)
        let from = own + (simd_min(horizon, SIMD3(repeating: 4)) - own) * low
        // Less of the colour goes low down, where the ground's haze takes its own from: a low Sun's is gold.
        let grey = 0.5 - 0.4 * low
        let pale = from + (SIMD3(repeating: simd_dot(from, SIMD3(0.3, 0.5, 0.2)) * 1.05) - from) * grey
        let hazed = pale + (light - pale) * through(more, up: up)
        // Kept in what the baked sky holds by dimming, since clipping each colour at it turned a low Sun's glow white.
        return hazed * min(4 / max(hazed.max(), 1e-9), 1)
    }
}
