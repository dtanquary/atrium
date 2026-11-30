import SpriteKit
import Testing
@testable import Atrium

// Pixel City's neon signs (docs/pixel-city/neon.md): `./test.sh PixelCity` runs these with the rest of Pixel City's.

/// Runs `body` with these settings, and puts them back.
@MainActor private func with<T>(_ settings: [String: Double], _ body: () throws -> T) rethrows -> T {
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    return try body()
}

/// What a repaint painted: the sky's picture and the city's, as bytes.
@MainActor private func painted(_ scene: PixelCity) -> [Data?] {
    scene.children[0].children.prefix(2).map { ($0 as? SKSpriteNode)?.texture?.cgImage().dataProvider?.data as Data? }
}

private let screen = CGSize(width: 1512, height: 982)

/// Off, Warm and Magenta and cyan are three pictures of the Waterfront and of the Overlook: at night three cities
/// under three skies, since the sky's glow follows the signs, and by day, where the signs stand unlit, a city with
/// them and one without under the same sky. (`city.life` 0 holds still the single windows, which change by the
/// clock, so that the paintings of one moment at night differ only by the signs.)
@MainActor @Test func pixelCityNeonPaintsItsSigns() {
    for place in [0.0, 4] {
        let looks = [21.0, 13].map { hour in
            [0.0, 1, 2].map { neon in
                with(["city.neon": neon, "city.clock": 0, "city.life": 0, "city.place": place, "city.previewTime": 1, "city.previewHour": hour]) { painted(PixelCity(size: screen)) }
            }
        }
        #expect(Set(looks[0].map { $0[1] }).count == 3 && Set(looks[0].map { $0[0] }).count == 3) // night: three cities, three skies
        #expect(looks[1][0][1] != looks[1][1][1] && looks[1][0][0] == looks[1][1][0])             // day: unlit signs under the same sky
    }
}

/// The signs are for the cities with buildings near enough to carry one. In the other four the setting changes
/// nothing, by day or by night: with the signs picked, the picture is the one with them off.
@MainActor @Test func pixelCityNeonKeepsToItsCities() {
    for place in [1.0, 2, 3, 5] {
        for hour in [13.0, 21] {
            let settings = ["city.life": 0, "city.place": place, "city.previewTime": 1, "city.previewHour": hour, "city.wind": 0]
            let off = with(settings.merging(["city.neon": 0]) { $1 }) { painted(PixelCity(size: screen)) }
            #expect(with(settings.merging(["city.neon": 2]) { $1 }) { painted(PixelCity(size: screen)) } == off, "city \(Int(place)) at \(hour)")
        }
    }
}

/// Signs follow the skyline's draw, which changes with the screen: every shape of screen has to lay out and paint,
/// with nothing off the canvas's edge to trap on, in both cities, and carry something the city without signs doesn't.
@MainActor @Test func pixelCityNeonFitsEveryScreen() {
    for size in [screen, CGSize(width: 1920, height: 1080), CGSize(width: 3440, height: 1440), CGSize(width: 1080, height: 1920), CGSize(width: 1280, height: 800)] {
        for place in [0.0, 4] {
            let settings = ["city.life": 0, "city.clock": 0, "city.place": place, "city.previewTime": 1, "city.previewHour": 21]
            let off = with(settings.merging(["city.neon": 0]) { $1 }) { painted(PixelCity(size: size)) }
            #expect(with(settings.merging(["city.neon": 1]) { $1 }) { painted(PixelCity(size: size)) } != off)
        }
    }
}
