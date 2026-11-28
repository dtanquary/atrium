import SpriteKit
import Testing
@testable import Atrium

// Pixel City's tests: `SNAPSHOT_SCENE="Pixel City" ./test.sh PixelCity` runs them with its render.

/// Runs `body` with these settings, and puts them back.
@MainActor private func with<T>(_ settings: [String: Double], _ body: () throws -> T) rethrows -> T {
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    return try body()
}

/// The Sun's light lies on the water where there is water and the Sun shows: on Hillside Town's sea at noon, and
/// nowhere in Foothills, which has none.
@MainActor @Test func pixelCityGlittersUnderTheSun() {
    with(["city.place": 3, "city.previewTime": 1, "city.previewHour": 12]) { #expect(PixelCity(size: CGSize(width: 800, height: 500)).lightOnWater > 0.2) }
    with(["city.place": 1, "city.previewTime": 1, "city.previewHour": 12]) { #expect(PixelCity(size: CGSize(width: 800, height: 500)).lightOnWater == 0) }
}

/// Pixel City lays itself out again when Settings picks another city: every one must build, and going back to the
/// first must leave nothing of the others behind.
@MainActor @Test func pixelCitySwitchesCity() {
    defer { UserDefaults.standard.removeObject(forKey: "city.place") }
    let scene = pixelCity(size: CGSize(width: 800, height: 500))
    let nodes = (Array(0...Int(PixelCity.knobs[0].range.upperBound)) + [0]).map { view in
        UserDefaults.standard.set(Double(view), forKey: "city.place") // posts the change the scene listens for
        return scene.children[0].children.count
    }
    #expect(nodes.allSatisfy { $0 > 10 } && nodes.last == nodes.first)
}

/// Pixel City's clouds drift in three rows at three paces, and each is solid from its foot to its top in every
/// column: no sky shows through a hole in one, whatever the humps it was heaped from.
@MainActor @Test func pixelCityCloudsAreSolid() throws {
    let looks = PixelCity(size: CGSize(width: 1512, height: 982), spaceport: true).cloudLooks
    #expect(looks.count == 11 && Set(looks.map(\.speed)).count == 3)
    for look in looks {
        let picture = try #require(look.picture), (w, h) = (picture.width, picture.height)
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        let context = try #require(CGContext(data: &rgba, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                             space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(picture, in: CGRect(x: 0, y: 0, width: w, height: h))
        for x in 0..<w {
            let solid = (0..<h).map { rgba[($0 * w + x) * 4 + 3] > 0 }
            if let top = solid.firstIndex(of: true), let foot = solid.lastIndex(of: true) { #expect(!solid[top...foot].contains(false)) }
        }
    }
}

/// Pixel City's Moon is lit on the side the Sun is on: a waxing Moon on the right of an evening looking south, on the
/// left of an evening looking north from the southern hemisphere, and a waning one on the left of a morning.
@MainActor @Test func pixelCityMoonFacesTheSun() {
    #expect(PixelCity.litOnRight(sun: 250, moon: 180))
    #expect(!PixelCity.litOnRight(sun: 290, moon: 10))
    #expect(!PixelCity.litOnRight(sun: 110, moon: 200))
}

/// The Waterfront's walkers follow the hour's traffic: all ten out at the morning rush and one at most in the small
/// hours, and as some walk off the end of the street others come on, so the pavement never empties at the rush.
@MainActor @Test func pixelCityWalkersFollowTheHour() {
    let defaults = UserDefaults.standard
    defer { ["city.place", "city.previewTime", "city.previewHour"].forEach(defaults.removeObject) }
    defaults.set(0.0, forKey: "city.place")
    defaults.set(1.0, forKey: "city.previewTime")
    for (hour, most, least) in [(8.5, 10, 6), (3.5, 1, 0)] {
        defaults.set(hour, forKey: "city.previewHour")
        let scene = PixelCity(size: CGSize(width: 400, height: 250)) // a street 200 pixels long
        var counts: [Int] = []
        for frame in 0...1500 { // two and a half minutes at ten frames a second, long enough to cross it
            scene.update(Double(frame) / 10)
            if frame > 0 { counts.append(scene.walkersOut) }
        }
        #expect(counts.max() == most && counts.min()! >= least)
    }
}

/// Pixel City's automatic move goes to a different city every time and saves it, so Settings and every display
/// follow; in a view, it hands over to a new scene of that city.
@MainActor @Test func pixelCityMovesOn() {
    defer { UserDefaults.standard.removeObject(forKey: "city.place") }
    let view = WallpaperView(frame: CGRect(x: 0, y: 0, width: 400, height: 250))
    view.presentScene(PixelCity(size: view.frame.size))
    for _ in 0..<12 {
        let before = PixelCity.knobs[0].value, scene = view.scene as? PixelCity
        scene?.moveOn()
        #expect(PixelCity.knobs[0].value != before && view.scene !== scene && view.scene is PixelCity)
    }
}

/// With the automatic move on, Pixel City comes back as another city if the wait ran out while it was off the desktop
/// (the app's own Shuffle builds it afresh each time), and as the same one if it didn't.
@MainActor @Test func pixelCityMovesWhileAway() {
    defer { for key in ["city.place", "city.shuffle", "city.movedAt"] { UserDefaults.standard.removeObject(forKey: key) } }
    UserDefaults.standard.set(1.0, forKey: "city.shuffle")
    UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "city.movedAt")
    let before = PixelCity.knobs[0].value
    _ = PixelCity(size: CGSize(width: 400, height: 250))
    #expect(PixelCity.knobs[0].value == before)
    UserDefaults.standard.set(Date().timeIntervalSince1970 - 3600, forKey: "city.movedAt")
    _ = PixelCity(size: CGSize(width: 400, height: 250))
    #expect(PixelCity.knobs[0].value != before)
}

/// Pixel City's Airport keeps its aircraft going round: over twenty minutes of a day's flying there are landings and
/// take-offs, and never two aircraft on the runway at once.
@MainActor @Test func pixelCityAirportKeepsMoving() throws {
    guard case .choice(let cities) = PixelCity.knobs[0].format else { return }
    let settings = ["city.place": Double(try #require(cities.firstIndex(of: "Airport"))), "city.previewTime": 1, "city.previewHour": 12, "city.wind": 0]
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500))
    var crowded = false
    for step in 0..<12_000 { // a tenth of a second at a time
        scene.update(Double(step) / 10)
        crowded = crowded || scene.runwayCount > 1
    }
    #expect(scene.movements >= 8 && !crowded, "\(scene.movements) landings and take-offs")
}
