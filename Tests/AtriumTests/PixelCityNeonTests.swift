import SpriteKit
import Testing
@testable import Atrium

// Pixel City's neon signs (docs/pixel-city/neon.md): `./test.sh PixelCity` runs these with the rest of Pixel City's.

/// Runs `body` with these settings, and puts them back. `PixelCity.knobs` is read first, as the app reads it at
/// launch: it is made once, and has to be made without the `unfinished` switch a test here may set.
@MainActor private func with<T>(_ settings: [String: Double], _ body: () throws -> T) rethrows -> T {
    _ = PixelCity.knobs
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    return try body()
}

/// What a repaint painted: the sky's picture and the city's, as bytes.
@MainActor private func painted(_ scene: PixelCity) -> [Data?] {
    scene.children[0].children.prefix(2).map { ($0 as? SKSpriteNode)?.texture?.cgImage().dataProvider?.data as Data? }
}

private let screen = CGSize(width: 1512, height: 982)

/// Neon signs are hidden while they are built: without the `unfinished` switch Settings lists the rows it listed
/// before, and a stored pick paints nothing, by day or by night, on the Waterfront or the Overlook.
@MainActor @Test func pixelCityNeonIsHiddenUnfinished() {
    #expect(PixelCity.shipped.map(\.key) == ["city.place", "city.shuffle", "city.shuffleMinutes", "city.looking", "city.traffic", "city.flightsDay",
                                            "city.flightsNight", "city.wind", "city.previewTime", "city.previewHour"])
    for (place, hour) in [(0.0, 21.0), (0, 13), (4, 21)] {
        let plain = with(["city.place": place, "city.previewTime": 1, "city.previewHour": hour]) { painted(PixelCity(size: screen)) }
        let picked = with(["city.place": place, "city.previewTime": 1, "city.previewHour": hour, "city.neon": 2, "city.clock": 1]) { painted(PixelCity(size: screen)) }
        #expect(plain == picked && plain[1] != nil)
    }
}

/// With the switch, Off is the city as it was and each palette paints its own signs: on the Waterfront and the
/// Overlook at night, and by day too, where they stand unlit. The sky's glow follows them only after dark.
@MainActor @Test func pixelCityNeonPaintsItsSigns() {
    for place in [0.0, 4] {
        let looks = [21.0, 13].map { hour in
            [0.0, 1, 2].map { neon in
                with(["unfinished": 1, "city.neon": neon, "city.clock": 0, "city.place": place, "city.previewTime": 1, "city.previewHour": hour]) { painted(PixelCity(size: screen)) }
            }
        }
        #expect(Set(looks[0].map { $0[1] }).count == 3 && Set(looks[0].map { $0[0] }).count == 3) // night: three cities, three skies
        #expect(looks[1][0][1] != looks[1][1][1] && looks[1][0][0] == looks[1][1][0])             // day: unlit signs under the same sky
    }
}

/// The signs are for the cities with buildings near enough to carry one. Elsewhere, and at Pixel Spaceport, the
/// setting paints nothing: with every other look that isn't ready switched off (`unfinishedOff`), the picture with
/// the signs picked is the one without the switch.
@MainActor @Test func pixelCityNeonKeepsToItsCities() {
    let picked = PixelCity.unfinishedOff.merging(["unfinished": 1, "city.neon": 2]) { $1 }
    for place in [1.0, 2, 3, 5] {
        for hour in [13.0, 21] {
            let settings = ["city.place": place, "city.previewTime": 1, "city.previewHour": hour, "city.wind": 0]
            let plain = with(settings) { painted(PixelCity(size: screen)) }
            #expect(with(settings.merging(picked) { $1 }) { painted(PixelCity(size: screen)) } == plain, "city \(Int(place)) at \(hour)")
        }
    }
    for hour in [13.0, 21] {
        let settings = ["spaceport.previewTime": 1, "spaceport.previewHour": hour]
        let plain = with(settings) { painted(PixelCity(size: screen, spaceport: true)) }
        #expect(with(settings.merging(picked) { $1 }) { painted(PixelCity(size: screen, spaceport: true)) } == plain)
    }
}

/// Signs follow the skyline's draw, which changes with the screen: every shape of screen has to lay out and paint,
/// with nothing off the canvas's edge to trap on, in both cities.
@MainActor @Test func pixelCityNeonFitsEveryScreen() {
    for size in [screen, CGSize(width: 1920, height: 1080), CGSize(width: 3440, height: 1440), CGSize(width: 1080, height: 1920), CGSize(width: 1280, height: 800)] {
        for place in [0.0, 4] {
            let settings = ["city.place": place, "city.previewTime": 1, "city.previewHour": 21]
            let plain = with(settings) { painted(PixelCity(size: size)) }
            #expect(with(settings.merging(["unfinished": 1, "city.clock": 0]) { $1 }) { painted(PixelCity(size: size)) } != plain)
        }
    }
}
