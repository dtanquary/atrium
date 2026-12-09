import SpriteKit

/// A place for Weather to stand under its sky: a photograph of land with its sky cut out, and the numbers the scene
/// needs to draw that land in every kind of weather. Fort Ord's numbers are the ground shader's own, so it is drawn
/// from the shader's source as it stands, to the byte; where another place's differ, it is drawn from a copy of the
/// source with its own written in (`shader`). A copy, never a branch on a uniform, which every place would pay for
/// and which can move pixels where it never runs (Sources/CLAUDE.md, Gotchas). A new place is its two files in
/// Resources and one entry in `all`: docs/weather/places.md, Adding a place, says how each number here is found and
/// judged.
struct WeatherPlace: Sendable, Equatable {
    /// As the Place menu lists it.
    var name: String
    /// Its files in Resources: `<file>.heic`, the photograph with its sky cut out, and `<file>-aux.png`, as wide as
    /// half the photograph: red for how far away each point is, as log distance from 0 (nearest) to 1 (32 times
    /// further), and green where there are trees and bushes. The distances are the picture's and not always the
    /// land's: fog, haze and the clouds' shadows go by them, and flat ground seen from eye height is nearly all
    /// within 50 m, which leaves them nothing to act on, so a flat place's map is baked as its ground seen from
    /// higher up. Blue is water, 0 where a place has none: it is drawn as the land is, a still picture of itself (a
    /// trial of the sea as a mirror of the sky failed, 2026-12-03), and read only by a place with `openWater`.
    var file: String
    /// Its wind map in Resources, if one has been baked for it (`WeatherGround.wind`, docs/weather/wind.md): without
    /// one the wind crosses its ground as gusts and moves nothing.
    var wind: String?
    /// Where the photograph's top edge sits, as a fraction of the screen's height.
    var top = 0.56
    /// Where the sky's horizon is, just under the land's lowest skyline: as a fraction of the screen's height on every
    /// screen (`horizon`, Fort Ord's 0.45), or, where `level` is given, at that fraction of the photograph's own height
    /// down from its top edge, so the horizon stays where it is on the land on a screen of another shape, which draws
    /// the photograph larger or smaller. Flat land needs that: the Sun has to set on the field's edge on every screen.
    var horizon = 0.45
    var level: Double?
    /// What the photograph's values are multiplied by, so that its open ground is as bright as Fort Ord's (0.42 in the
    /// shader's `lum`). The shader squares them, so a photograph exposed a little darker comes out much darker, and
    /// the snow's and the seasons' thresholds are Fort Ord's.
    var brightness = 1.0
    /// The log distance the valley mist lies at, and half the depth of its band; nil for a place with no hollow for
    /// mist to lie in, which gets none.
    var mist: (at: Double, deep: Double)? = (0.42, 0.09)
    /// Its open ground's own colour, as red over green and blue over green in linear light, which the seasons regrade
    /// it from (Fort Ord's grass in May).
    var green = (rg: 0.75, bg: 0.29)
    /// What its open ground does with Follow my local seasons on.
    var year = Year.grass
    /// Whether its trees lose their leaves: with Follow my local seasons on they are then bare, grey-brown, from the
    /// oaks' leaf fall until their buds break, whatever the open ground is doing.
    var deciduous = false
    /// How far snow lying on its open ground is evened out, 0 shaded by the photograph's own light and shade, as on
    /// Fort Ord's hills, whose form it keeps, to 1 one flat white. A crop's leaves under snow shaded so read as
    /// frosted leaves, not a white field.
    var snowEven = 0.0
    /// The brightness (the shader's `lum`) under which its ground stays bare however deep the snow lies: 0 for land
    /// that deep snow covers whole, as it does Fort Ord's hills. On rock the dark faces are the steep ones, where
    /// snow doesn't lie: left bare, a canyon under snow is red walls with white ledges, not a white model of one.
    var snowBare = 0.0
    /// The most blue to green, in the photograph's values, that a point of its open ground can have and still be grass
    /// for the seasons to regrade: nil for no such limit, as on Fort Ord, where whatever is greener than it is blue is
    /// grass. A place with pale flowers in its grass needs one: regraded with a green that has little blue in it,
    /// white flower heads went blue in autumn and pink in winter.
    var grassBlue: Double?
    /// Whether the water its map marks (blue) is open water, a sea or a river that does not freeze, which snow does
    /// not lie on: false as on Fort Ord, whose map marks none.
    var openWater = false

    enum Year: Sendable {
        /// Grass: dormant straw through the winter, green from three weeks before the oaks' buds break until the
        /// hard freezes (`Phenology.greenness`).
        case grass
        /// A row crop: stubble from harvest until the next crop closes over the rows, about six weeks after the oaks
        /// are in full leaf, and yellowing from three weeks before the oaks begin to turn.
        case crop
        /// Nothing: desert, rock, evergreens.
        case none
    }

    static func == (a: WeatherPlace, b: WeatherPlace) -> Bool { a.file == b.file }

    /// Fort Ord's green hills and oak woodland (BLM, public domain), Weather's own since it had a photograph: stored
    /// as 0, and what anyone sees who has never opened the menu.
    static let fortOrd = WeatherPlace(name: "Fort Ord hills", file: "weather-ground", wind: "weather-ground-wind.png")

    /// A soybean field in Iroquois County, Illinois, in July, to a far tree line and a farm (Nyttend, public domain).
    /// Flat: its map's distances are its ground seen from 80 m up, about 47 times its own, so weather has ground to
    /// cross; and mist lies only on its far third, under the tree line. Its wind map goes by the field's own
    /// distances, not those: its leaves tremble in tufts out to 120 m, and the tree line and the farm stay still.
    static let illinois = WeatherPlace(name: "Illinois fields", file: "weather-ground-illinois", wind: "weather-ground-illinois-wind.png", top: 0.34, level: 0.158, brightness: 1.20,
                                       mist: (0.75, 0.12), green: (rg: 0.65, bg: 0.21), year: .crop, deciduous: true, snowEven: 0.93)

    /// Saguaros and creosote scrub in Sonoran Desert National Monument, Arizona, on a cloudy January morning, to blue
    /// mountains (Bob Wick, Bureau of Land Management, public domain). One saguaro stands well into the sky, so the
    /// photograph's top edge sits high. Desert: nothing follows the seasons, and no mist lies on it. The mountains
    /// are as far as the map goes, found by their colour (`bake.py --backdrop`), so a saguaro stands clear of them in haze.
    static let sonoran = WeatherPlace(name: "Sonoran Desert", file: "weather-ground-sonoran", top: 0.78, level: 0.555, brightness: 1.69,
                                      mist: nil, year: .none)

    /// A flat-topped butte and its broken neighbours on the shortgrass prairie in or near Thunder Basin National
    /// Grassland, Wyoming, in late July, to a flat far horizon (Lance Cheung, U.S. Department of Agriculture, public
    /// domain). Flat: its map's distances are its ground seen from 80 m up, with the buttes standing on it at their own
    /// and their slopes run down to it (`bake.py --downhill`). Shortgrass with almost no green in it, so nothing follows
    /// the seasons, and the dawn's mist lies out on the far flat behind the butte.
    static let thunderBasin = WeatherPlace(name: "Thunder Basin", file: "weather-ground-thunder-basin", top: 0.5, level: 0.311, brightness: 1.45,
                                           mist: (0.78, 0.10), year: .none)

    /// Vermilion Cliffs National Monument, Arizona, in February: red rock walls round a dry wash, the far wall about
    /// 4 km off (Bob Wick, Bureau of Land Management, CC BY 2.0). Bare rock and desert scrub: nothing in it follows
    /// the seasons, and it has no wind map, since nothing in it is near and leafy enough to move.
    static let vermilion = WeatherPlace(name: "Vermilion Cliffs", file: "weather-ground-vermilion", top: 0.68, level: 0.412, brightness: 1.46,
                                        mist: nil, year: .none, snowBare: 0.32)

    /// The Flint Hills, Kansas, in July: tallgrass prairie in flower, shrubs along a draw, and low grass hills to a
    /// ridge about 3 km off (Greg Kramos, U.S. Fish and Wildlife Service, public domain). Photographed in the warm
    /// light of a low Sun, which the bake takes out (`--balance`): the scene lights the grass itself. Deep snow
    /// leaves the dark between the stems bare, so the grass and the shrubs stand out of it. Its wind map moves the
    /// near grass in tufts; it has no trees to move.
    static let flint = WeatherPlace(name: "Flint Hills", file: "weather-ground-flint", wind: "weather-ground-flint-wind.png", top: 0.40, level: 0.151, brightness: 1.12,
                                    mist: (0.52, 0.07), green: (rg: 0.81, bg: 0.20), year: .grass, snowEven: 0.3, snowBare: 0.25)

    /// Midewin National Tallgrass Prairie, Illinois, in September: goldenrod and big bluestem in flower to a far line
    /// of woods (USDA Forest Service photograph by Jamille St Hilaire, public domain). Flat: its map's distances are
    /// its ground seen from 110 m up, and mist lies on its far field, under the woods. Its near ground is dark between
    /// its stems and its far field pale, so it is drawn brighter by less than its open ground's median asks (2.0),
    /// which would burn the far field white.
    static let midewin = WeatherPlace(name: "Midewin prairie", file: "weather-ground-midewin", top: 0.5, level: 0.126, brightness: 1.4,
                                      mist: (0.72, 0.12), green: (rg: 0.73, bg: 0.10), deciduous: true, grassBlue: 0.5)

    /// The Olympic coast at Kalaloch, Washington, in March: a grey sand beach and its driftwood under a bluff of
    /// wind-shaped spruce, with the sea and far headlands at its left (National Park Service photograph, public
    /// domain). Its map's distances are a flat beach's seen from 45 m up, with the bluff standing on it: nearer than
    /// the model's own, which hazed the bluff's colour away on a clear day. The sea is drawn as the land is, a still
    /// picture of water: its map marks it, and snow does not lie on it. Nothing here has a year (sand, driftwood,
    /// evergreens), and mist lies out on the far beach and the sea.
    static let olympic = WeatherPlace(name: "Olympic coast", file: "weather-ground-olympic", top: 0.755, level: 0.417, brightness: 1.26,
                                      mist: (0.68, 0.1), year: .none, openWater: true)

    /// Every place, in the order the Place menu stores them by: a new one goes at the end.
    static let all = [fortOrd, illinois, sonoran, thunderBasin, vermilion, flint, midewin, olympic]

    /// The Place menu, under `prefix`, while places are offered (`WeatherScene.Unfinished`); nothing otherwise.
    static func knobs(_ prefix: String) -> [Knob] {
        guard WeatherScene.offers(.places) else { return [] }
        return [Knob(key: "\(prefix).place", label: "Place", range: 0...Double(all.count - 1), standard: 0, section: "Hills",
                     format: .choice(all.map(\.name)))]
    }

    /// The place picked by the Place menu among a scene's `knobs`: Fort Ord's where they have none (places aren't
    /// offered), or nothing else is picked.
    static func chosen(among knobs: [Knob]) -> WeatherPlace {
        knobs.first { $0.key.hasSuffix(".place") }.map { all[Int($0.value)] } ?? fortOrd
    }

    /// Its land on day `day` of the year at `latitude`, as the ground shader's `u_grass`: what to multiply its open
    /// ground's colour by, and how far that is from green, 0 at its peak to 1 dormant. Where the trees are deciduous
    /// the last is halved, to make room above it for how bare they are, in hundredths: the shader has no uniform
    /// to spare, and a place's copy of it reads the two apart (`changes`).
    func season(day: Double, latitude: Double) -> SIMD4<Float> {
        let oak = Phenology.whiteOak.moved(latitude: latitude, warmer: 0)
        let greenness: Double
        switch year {
        case .grass: greenness = Phenology.greenness(day: day, oak)
        // Soybeans and maize in the Corn Belt, by the oak's year at 40° N (in full leaf on 16 May, turning from
        // 11 October): up from about 21 May, the rows closed by 25 June, yellowing from about 11 September and cut
        // by 6 October.
        case .crop: greenness = smoothstep(oak.full + 5, oak.full + 40, day) * (1 - smoothstep(oak.onset - 30, oak.onset - 5, day))
        case .none: greenness = 1
        }
        let tint = year == .none ? SIMD3<Float>(1, 1, 1) : grass(greenness: greenness)
        guard deciduous else { return SIMD4(tint, Float(1 - greenness)) }
        // ponytail: bare or in leaf, with no autumn colour between; the oak's own (Phenology) is there to take.
        let leaf = smoothstep(oak.breaks, oak.full, day) * (1 - smoothstep(oak.peak, oak.bare, day))
        return SIMD4(tint, Float((1 - greenness) * 0.5 + ((1 - leaf) * 100).rounded(.down)))
    }

    /// What to multiply its open ground by for `greenness`, as `WeatherScene.grass(greenness:)` does Fort Ord's: to
    /// dormant straw (R/G 1.30, B/G 0.58 and 1.6 times as bright) from its own green.
    func grass(greenness g: Double) -> SIMD3<Float> {
        let rg = 1.30 + (0.70 - 1.30) * g, bg = 0.58 + (0.30 - 0.58) * g, bright = 1.6 + (1.0 - 1.6) * g
        let scale = bright * (0.2126 * green.rg + 0.7152 + 0.0722 * green.bg) / (0.2126 * rg + 0.7152 + 0.0722 * bg)
        return SIMD3<Float>(SIMD3(rg / green.rg, 1, bg / green.bg) * scale).squareRoot()
    }

    /// The lines of the ground shader that this place has its own numbers in: each as it stands in the source, and as
    /// this place has it. None for Fort Ord.
    var changes: [(from: String, to: String)] {
        let standard = Self.fortOrd
        func number(_ value: Double) -> String { String(format: "%.4f", value) }
        var changes: [(String, String)] = []
        if brightness != standard.brightness {
            let line = "vec3 albedo = photo.rgb / max(photo.a, 0.004);"
            changes.append((line, String(line.dropLast()) + " * \(number(brightness));"))
        }
        if green != standard.green { // the grass's average at its own lightness, as the photograph's values
            let r = green.rg.squareRoot(), b = green.bg.squareRoot(), sum = 0.3 * r + 0.59 + 0.11 * b
            changes.append(("vec3(0.953, 1.1, 0.593)", "vec3(\(number(r / sum)), \(number(1 / sum)), \(number(b / sum)))"))
        }
        let regrade = "albedo = mix(albedo, mix(albedo, even, 0.7 * u_grass.a) * u_grass.rgb, clamp(green * (0.45 + 1.1 * patches), 0.0, 1.0));"
        var regraded = regrade
        // A crop's leaves shine with the sky: regraded with 30% of each one's own colour left, they went lavender.
        if year == .crop { regraded = regraded.replacingOccurrences(of: "0.7 * u_grass.a", with: "0.95 * u_grass.a") }
        if deciduous {
            regraded = regraded.replacingOccurrences(of: "u_grass.a", with: "fract(u_grass.a) * 2.0")
                + " albedo = mix(albedo, vec3(dot(albedo, vec3(0.3, 0.59, 0.11))) * vec3(1.07, 1.0, 0.93), 0.0085 * floor(u_grass.a) * smoothstep(0.3, 0.7, aux.g));"
        }
        if regraded != regrade { changes.append((regrade, regraded)) }
        if let grassBlue {
            let greener = "smoothstep(0.04, 0.12, albedo.g - albedo.b)"
            changes.append((greener, greener + " * (1.0 - smoothstep(\(number(grassBlue - 0.1)), \(number(grassBlue + 0.1)), albedo.b / max(albedo.g, 0.01)))"))
        }
        if openWater {
            let cover = "smoothstep(thr - 0.05, thr + 0.05, lum) * min(u_snow * 3.0, 1.0)"
            changes.append((cover, cover + " * (1.0 - aux.b)"))
        }
        if let mist, mist != standard.mist! {
            changes.append(("(aux.r - 0.42) / 0.09", "(aux.r - \(number(mist.at))) / \(number(mist.deep))"))
        }
        if snowEven != standard.snowEven {
            let shade = "clamp(pow(lum / 0.42, 0.55), 0.45, 1.08)"
            // Evened out, it is the snow's own surface: drifts, by where the ground lies, fading out with distance.
            let drifts = "texture2D(u_noise, nuv(vec2((screen.x * 2.0 - 1.0) * u_cam.x, 1.0) * (pow(32.0, aux.r) - 1.0) * 0.55)).r"
            let even = "0.93 + 0.3 * (1.0 - smoothstep(0.5, 0.9, aux.r)) * (\(drifts) - 0.5)"
            changes.append((shade, "mix(\(shade), \(even), \(number(snowEven)))"))
        }
        if snowBare != standard.snowBare { // deep snow's line stops here, where it went on down to cover everything
            let deep = "- smoothstep(0.85, 1.0, u_snow);"
            changes.append((deep, "- \(number(0.385 - snowBare)) * smoothstep(0.85, 1.0, u_snow);"))
        }
        return changes
    }

    /// The ground shader for this place: `source` itself for Fort Ord's, a copy with its own numbers for another.
    func shader(_ source: String) -> String { changes.reduce(source) { $0.replacingOccurrences(of: $1.from, with: $1.to) } }
}

extension WeatherGround {
    /// `place`'s ground, from its files. Its textures are shared by every copy of the scene and let go with the last
    /// one showing them, so only the place on show is ever in memory.
    init(_ place: WeatherPlace) {
        self.init(photo: sharedTexture("\(place.file).heic"), aux: sharedTexture("\(place.file)-aux.png"), top: place.top, horizon: place.horizon,
                  place: place, wind: place.wind)
    }

    /// Where the sky's horizon is on a screen of `size`, as a fraction of its height (`WeatherPlace.level`).
    func horizon(on size: CGSize) -> Double {
        guard let level = place.level else { return horizon }
        let photo = photo.size(), aspect = photo.width / max(photo.height, 1)
        return Double(top) - level * Double(max(size.width, size.height * top * aspect) / aspect / size.height)
    }
}

private func smoothstep(_ edge0: Double, _ edge1: Double, _ x: Double) -> Double {
    let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
    return t * t * (3 - 2 * t)
}
