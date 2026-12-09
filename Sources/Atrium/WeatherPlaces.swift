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
    /// higher up. Blue is kept for water, 0 everywhere so far: nothing reads it, and nothing is promised of it (a
    /// trial of the sea as a mirror of the sky failed, 2026-12-03).
    var file: String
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
    /// How far snow lying on its open ground is evened out, 0 shaded by the photograph's own light and shade, as on
    /// Fort Ord's hills, whose form it keeps, to 1 one flat white. A crop's leaves under snow shaded so read as
    /// frosted leaves, not a white field.
    var snowEven = 0.0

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
    static let fortOrd = WeatherPlace(name: "Fort Ord hills", file: "weather-ground")

    /// Every place, in the order the Place menu stores them by: a new one goes at the end.
    static let all = [fortOrd]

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

    /// Its open ground on day `day` of the year at `latitude`, as the ground shader's `u_grass`: what to multiply its
    /// colour by, and how far it is from green, 0 at its peak to 1 dormant.
    func season(day: Double, latitude: Double) -> SIMD4<Float> {
        let oak = Phenology.whiteOak.moved(latitude: latitude, warmer: 0)
        let greenness: Double
        switch year {
        case .grass: greenness = Phenology.greenness(day: day, oak)
        // Soybeans and maize in the Corn Belt, by the oak's year at 40° N (in full leaf on 16 May, turning from
        // 11 October): up from about 21 May, the rows closed by 25 June, yellowing from about 11 September and cut
        // by 6 October.
        case .crop: greenness = smoothstep(oak.full + 5, oak.full + 40, day) * (1 - smoothstep(oak.onset - 30, oak.onset - 5, day))
        case .none: return SIMD4(1, 1, 1, 0)
        }
        return SIMD4(grass(greenness: greenness), Float(1 - greenness))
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
        if let mist, mist != standard.mist! {
            changes.append(("(aux.r - 0.42) / 0.09", "(aux.r - \(number(mist.at))) / \(number(mist.deep))"))
        }
        if snowEven != standard.snowEven {
            let shade = "clamp(pow(lum / 0.42, 0.55), 0.45, 1.08)"
            changes.append((shade, "mix(\(shade), 1.0, \(number(snowEven)))"))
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
                  place: place)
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
