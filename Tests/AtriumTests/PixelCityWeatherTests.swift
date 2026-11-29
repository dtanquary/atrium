import SpriteKit
import Testing
@testable import Atrium

// Pixel City's weather (docs/pixel-city/weather.md): `./test.sh PixelCity` runs these with the city's other tests.

/// Runs `body` with these settings, and puts them back. `PixelCity.knobs` is read first: Settings' list of rows is
/// made once, from the `unfinished` switch as it stands then, and a test that sets the switch must not be what
/// decides it.
@MainActor private func with<T>(_ settings: [String: Double], _ body: () throws -> T) rethrows -> T {
    _ = PixelCity.knobs
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    return try body()
}

/// What a scene has painted: its sky and its city, as their pixels.
@MainActor private func paintings(_ scene: SKScene) -> [Data] {
    (scene.children.first?.children ?? []).compactMap { $0 as? SKSpriteNode }.filter { $0.zPosition == 0 || $0.zPosition == 2 }
        .compactMap { $0.texture?.cgImage().dataProvider?.data as Data? }
}

private let screen = CGSize(width: 800, height: 500) // Foothills' valley floor needs more than 100 rows
private let noon = ["city.previewTime": 1, "city.previewHour": 12.5]

/// While the weather is hidden as unfinished, a saved pick does nothing: Settings doesn't list the row, the scene
/// reads Clear skies, paints what it paints with no pick at all, and adds no rain. And shown or hidden, Clear skies
/// is the city as it was, with its eleven clouds, and Pixel Spaceport has no weather whatever is picked.
@MainActor @Test func pixelCityWeatherIsHiddenUnfinished() {
    if !UserDefaults.standard.bool(forKey: "unfinished") { // unhide: with the weather out of `unfinished`, this half goes
        #expect(PixelCity.shipped.map(\.key).filter { $0.hasPrefix("city.weather") }.isEmpty) // `knobs` is made once, by whichever test asked first
        let (plain, sprites) = with(noon) {
            let scene = PixelCity(size: screen)
            return (paintings(scene), scene.children.first?.children.count)
        }
        with(noon.merging(["city.weather": 4]) { $1 }) {
            let scene = PixelCity(size: screen)
            #expect(scene.elements == nil && !scene.rainFalling && scene.cloudsShowing == 11)
            #expect(scene.children.first?.children.count == sprites) // nothing added to the canvas
            #expect(paintings(scene) == plain && plain.count == 2)
        }
    }
    with(noon.merging(["unfinished": 1, "city.weather": 0]) { $1 }) {
        let scene = PixelCity(size: screen)
        #expect(scene.elements == nil && !scene.rainFalling && !scene.snowFalling && scene.cloudsShowing == 11)
    }
    let pad = with(["spaceport.previewTime": 1, "spaceport.previewHour": 12.5]) { paintings(PixelCity(size: screen, spaceport: true)) }
    with(["spaceport.previewTime": 1, "spaceport.previewHour": 12.5, "unfinished": 1, "city.weather": 5]) {
        let scene = PixelCity(size: screen, spaceport: true)
        #expect(scene.elements == nil && !scene.snowFalling && paintings(scene) == pad)
    }
}

/// Each of Settings' picks by hand shows its weather at once, in every city: more clouds on a cloudy day, fog, rain
/// on a wet street, snow falling and lying, each a different picture from clear skies.
@MainActor @Test func pixelCityWeatherShowsEachPick() {
    for place in 0...5 {
        let settings = noon.merging(["unfinished": 1, "city.place": Double(place), "city.wind": 0]) { $1 }
        let clear = with(settings) { paintings(PixelCity(size: screen)) }
        for pick in 2...5 {
            with(settings.merging(["city.weather": Double(pick)]) { $1 }) {
                let scene = PixelCity(size: screen)
                #expect(scene.elements == PixelCity.Elements.picks[pick - 2], "city \(place), pick \(pick)")
                #expect(scene.rainFalling == (pick == 4) && scene.snowFalling == (pick == 5))
                #expect(scene.cloudsShowing > 11 || pick == 3, "city \(place), pick \(pick): \(scene.cloudsShowing) clouds")
                if pick > 2 { #expect(paintings(scene) != clear, "city \(place), pick \(pick)") } // a cloudy day's sky is the clear one
                for step in 0..<20 { scene.update(Double(step) / 30) }
            }
        }
    }
    // On a wide screen and a tall one, where the canvas is another shape: fog, rain and snow in every city.
    for size in [CGSize(width: 3440, height: 1440), CGSize(width: 1080, height: 1920)] {
        for place in 0...5 {
            for pick in 3...5 {
                with(noon.merging(["unfinished": 1, "city.place": Double(place), "city.wind": 0, "city.weather": Double(pick)]) { $1 }) {
                    #expect(PixelCity(size: size).elements == PixelCity.Elements.picks[pick - 2])
                }
            }
        }
    }
}

/// Switched back to Clear skies while it runs, the city is as it was: no rain, its eleven clouds, its own ceiling
/// on battery, as many sprites on the canvas, and the pictures a scene paints that never had weather.
@MainActor @Test func pixelCityWeatherGoesWhenSwitchedOff() {
    let settings = noon.merging(["unfinished": 1, "city.place": 1]) { $1 }
    let (plain, sprites) = with(settings.merging(["city.previewHour": 12.75]) { $1 }) {
        let scene = PixelCity(size: screen)
        return (paintings(scene), scene.children.first?.children.count)
    }
    with(settings.merging(["city.weather": 4]) { $1 }) {
        let scene = PixelCity(size: screen)
        #expect(scene.rainFalling && scene.cloudsShowing == 23 && scene.batteryRate == nil)
        UserDefaults.standard.set(0.0, forKey: "city.weather")
        UserDefaults.standard.set(12.75, forKey: "city.previewHour") // a setting the scene repaints on, whenever its list of them was made
        #expect(scene.elements == nil && !scene.rainFalling && scene.cloudsShowing == 11 && scene.batteryRate == 15)
        #expect(scene.children.first?.children.count == sprites && paintings(scene) == plain)
    }
}

/// Rain falls 80 and 120 pixels a second, which 15 frames a second can't show: while it rains the battery's
/// ceiling is lifted wherever a city has one, and given back with the rain. Snow needs nothing.
@MainActor @Test func pixelCityRainLiftsTheBatteryRate() {
    let foothills = noon.merging(["unfinished": 1, "city.place": 1]) { $1 }
    with(foothills.merging(["city.weather": 4]) { $1 }) {
        let scene = PixelCity(size: screen)
        #expect(scene.batteryRate == nil && scene.mainsRate == 30)
    }
    with(foothills.merging(["city.weather": 5]) { $1 }) {
        let scene = PixelCity(size: screen)
        #expect(scene.batteryRate == 15 && scene.mainsRate == 30)
    }
    with(noon.merging(["unfinished": 1, "city.place": 4, "city.weather": 4]) { $1 }) { // the Overlook sets its own at every repaint
        let scene = PixelCity(size: screen)
        #expect(scene.batteryRate == nil && scene.mainsRate == 60)
    }
    with(noon.merging(["unfinished": 1, "city.place": 5, "city.weather": 4, "city.wind": 0]) { $1 }) {
        let airport = PixelCity(size: screen)
        var rates = Set<[Int]>()
        for step in 0..<100 {
            airport.update(Double(step) / 10)
            rates.insert([airport.batteryRate ?? 0, airport.mainsRate ?? 0])
        }
        #expect(rates == [[0, 60]])
    }
}

/// A live report becomes weather: rain by the millimetre, snow by the centimetre, fog by its code or the visibility,
/// clouds by the cover, the wind across the way we look; and what the report can't say is kept from one to the next.
@MainActor @Test func pixelCityWeatherReadsAReport() {
    typealias Elements = PixelCity.Elements
    let dry = (wet: Float(0), snow: Float(0))
    let clear = Elements(LiveWeather.Conditions(code: 0, cloudCover: 0, wind: 0), kept: dry, facing: 180)
    #expect(clear == Elements(cover: 0))
    let rain = Elements(LiveWeather.Conditions(code: 63, cloudCover: 100, wind: 20, windFrom: 270, rain: 1), kept: dry, facing: 180)
    #expect(abs(rain.rain - 0.8) < 1e-5 && rain.snow == 0 && rain.wet == 1 && rain.cover == 1 && rain.deck == 0.85)
    #expect(abs(rain.wind + 0.5) < 1e-5) // from the west, looking south: toward the left
    #expect(Elements(LiveWeather.Conditions(code: 61, cloudCover: 100, wind: 0), kept: dry, facing: 180).rain == 0.3) // a code with no amount yet
    let snow = Elements(LiveWeather.Conditions(code: 73, cloudCover: 100, wind: 0, snowfall: 0.3), kept: dry, facing: 180)
    #expect(abs(snow.snow - 0.7) < 1e-5 && snow.rain == 0 && snow.settled == 0)
    #expect(Elements(LiveWeather.Conditions(code: 3, cloudCover: 90, wind: 0, snowDepth: 0.1), kept: dry, facing: 180).settled == 1)
    #expect(Elements(LiveWeather.Conditions(code: 45, cloudCover: 100, wind: 0), kept: dry, facing: 180).fog >= 0.7)
    #expect(Elements(LiveWeather.Conditions(code: 3, cloudCover: 100, wind: 0, visibility: 300), kept: dry, facing: 180).fog == 1)
    #expect(Elements(LiveWeather.Conditions(code: 1, cloudCover: 20, wind: 0), kept: (wet: 0.5, snow: 0.4), facing: 180) == Elements(cover: 0.2, settled: 0.4, wet: 0.5))

    // The street is wet while it rains and dry an hour and a half after; snow settles as it falls, stays in a
    // frost, melts in a thaw, and a dusting no report counted is gone in two days.
    let wet = Elements.kept(dry, after: 0.25, of: LiveWeather.Conditions(rain: 0.4))
    #expect(wet.wet == 1)
    #expect(abs(Elements.kept(wet, after: 0.75, of: LiveWeather.Conditions()).wet - 0.5) < 1e-5)
    #expect(Elements.kept(wet, after: 2, of: LiveWeather.Conditions()).wet == 0)
    let fallen = Elements.kept(dry, after: 1, of: LiveWeather.Conditions(snowfall: 0.75, temperature: -2)) // 3 cm in the hour
    #expect(abs(fallen.snow - 0.5) < 1e-5)
    #expect(Elements.kept(fallen, after: 1, of: LiveWeather.Conditions(temperature: -5)).snow > 0.47)
    #expect(Elements.kept(fallen, after: 2, of: LiveWeather.Conditions(temperature: 5)).snow == 0)
    #expect(Elements.kept(fallen, after: 30, of: LiveWeather.Conditions(temperature: -5)).snow == 0)

    // One report eases into the next: no element moves by more than the share given, and it ends on the new weather.
    var now = clear
    for _ in 0..<11 {
        let next = now.eased(toward: rain, by: 0.1)
        #expect(abs(next.rain - now.rain) <= 0.1001 && abs(next.cover - now.cover) <= 0.1001 && abs(next.wind - now.wind) <= 0.2001)
        now = next
    }
    #expect(now == rain)
}
