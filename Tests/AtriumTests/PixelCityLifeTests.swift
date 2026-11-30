import SpriteKit
import Testing
@testable import Atrium

// Pixel City's small life (docs/pixel-city/life.md): windows that change one at a time, the clock on the landmark and
// the wake behind the ferry and the freighter. `./test.sh PixelCity` runs these
// with the rest of Pixel City's.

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

/// The source of the water's shader, if the city has water.
@MainActor private func water(_ scene: PixelCity) -> String? {
    scene.children[0].children.compactMap { ($0 as? SKSpriteNode)?.shader?.source }.first
}

private let screen = CGSize(width: 1512, height: 982)

/// The moments single windows change at are the clock's own: the same for any two askers, one to every five
/// seconds, no two within a second, each lasting two to ten minutes.
@MainActor @Test func pixelCityWindowsTakeTurns() {
    let from = 1_795_000_000.0, turns = PixelCity.windowTurns(from: from, to: from + 3600)
    let starts = turns.map(\.from).filter { $0 >= from && $0 < from + 3600 }.sorted()
    #expect(starts.count == 720)
    #expect(zip(starts, starts.dropFirst()).allSatisfy { $1 - $0 >= 1 && $1 - $0 <= 9 })
    #expect(turns.allSatisfy { $0.to - $0.from >= 120 && $0.to - $0.from <= 600 })
    #expect(PixelCity.windowTurns(from: from + 100, to: from + 140).map(\.pick) == turns.filter { $0.to > from + 100 && $0.from <= from + 140 }.map(\.pick))
}

/// At night some windows are out of step with their neighbours and more change before the next repaint, each at a
/// moment of its own as the scene runs; by day none, and none at Pixel Spaceport. Nor with `city.life` stored 0,
/// the tests' seam, which holds the city still so that two paintings of one moment at night can be compared.
@MainActor @Test func pixelCityWindowsChangeOneAtATime() {
    for place in [0.0, 3, 4] {
        var due = 0 // which windows change goes by the date and the hour: over five evenings' worth there are always some
        for hour in [18.0, 20, 22, 0, 2] {
            with(["city.place": place, "city.previewTime": 1, "city.previewHour": hour]) {
                let scene = PixelCity(size: screen), changing = scene.windowsChanging
                #expect(scene.windowsOut > 3, "city \(Int(place)) at \(hour): \(scene.windowsOut) out")
                #expect(Set(changing.map(\.after)).count == changing.count && changing.allSatisfy { $0.after > 0 && $0.after <= 40 })
                due += changing.count
                // As the scene runs each shows or goes at its moment: 45 seconds, a tenth at a time.
                let sprites = scene.children[0].children.filter { abs($0.zPosition - 2.1) < 0.01 } // SpriteKit keeps it as a Float
                var hidden = sprites.map(\.isHidden), changes = 0
                for step in 0..<450 {
                    scene.update(Double(step) / 10)
                    let now = sprites.map(\.isHidden)
                    changes += zip(now, hidden).filter { $0 != $1 }.count
                    hidden = now
                }
                #expect(changes == changing.count && sprites.count == changing.count)
            }
        }
        #expect(due >= 3, "city \(Int(place)): \(due) due")
    }
    with(["city.previewTime": 1, "city.previewHour": 13]) {
        let scene = PixelCity(size: screen)
        #expect(scene.windowsOut == 0 && scene.windowsChanging.isEmpty)
    }
    let night: [String: Double] = ["city.life": 0, "city.previewTime": 1, "city.previewHour": 22]
    with(night) {
        let scene = PixelCity(size: screen)
        #expect(scene.windowsOut == 0 && scene.windowsChanging.isEmpty)
    }
    #expect(with(night) { painted(PixelCity(size: screen)) } == with(night) { painted(PixelCity(size: screen)) }) // and so paints one moment the same twice
    with(["spaceport.previewTime": 1, "spaceport.previewHour": 22]) {
        let scene = PixelCity(size: screen, spaceport: true)
        #expect(scene.windowsOut == 0 && scene.windowsChanging.isEmpty)
    }
}

/// What the city shows of its windows: its painting, with the sprites of the windows that have changed since laid
/// over it, as bytes from the top row down.
@MainActor private func shown(_ scene: PixelCity) throws -> [UInt8] {
    let image = try #require(scene.painted), (w, h) = (image.width, image.height)
    var bytes = [UInt8](try #require(image.dataProvider?.data as Data?))
    for case let sprite as SKSpriteNode in scene.children[0].children where abs(sprite.zPosition - 2.1) < 0.01 && !sprite.isHidden {
        let look = [UInt8](try #require(sprite.texture?.cgImage().dataProvider?.data as Data?))
        let (x, y, wide, tall) = (Int(sprite.position.x), Int(sprite.position.y), Int(sprite.size.width), Int(sprite.size.height))
        for j in 0..<tall {
            for i in 0..<wide where look[((tall - 1 - j) * wide + i) * 4 + 3] > 0 { // a sprite is clear where something stands in front of its window
                for c in 0..<4 { bytes[((h - 1 - y - j) * w + x + i) * 4 + c] = look[((tall - 1 - j) * wide + i) * 4 + c] }
            }
        }
    }
    return bytes
}

/// While the weather eases in after a report the city is painted again every two seconds, and every thirty at any
/// time. Through repaints two seconds apart, under clear skies, in rain and in fog: there are as many sprites as
/// windows due to change and none is left over; each shows or goes exactly when its moment comes; and no window
/// changes at a repaint, which is the point of them: what the city shows just before one is what it shows just
/// after. In fog a sprite goes into the fog with its window, to within a shade.
/// That holds of every pixel on the Overlook. On the Waterfront it holds above the street lamps: a window's pixel
/// in a lamp's halo (wider in fog) has light painted over it after its building, where its sprite is clear, and the
/// wet street mirrors the windows only as each repaint paints it. Neon signs are off for the same reason.
@MainActor @Test func pixelCityWindowsKeepTheirMomentsThroughRepaints() throws {
    var seen: [String: Int] = [:]
    for place in [4.0, 0] {
        for (weather, pin) in [("clear", nil), ("rain", "rain 0.6 wet 1 cover 1 wind -0.3"), ("fog", "fog 1")] as [(String, String?)] {
            UserDefaults.standard.set(pin, forKey: "city.weatherPin")
            defer { UserDefaults.standard.removeObject(forKey: "city.weatherPin") }
            try with(["city.place": place, "city.weather": pin == nil ? 0 : 1, "city.neon": 0, "city.traffic": 1, "city.previewTime": 1, "city.previewHour": 22]) {
                let scene = PixelCity(size: screen), (columns, rows) = (scene.columns, scene.rows)
                // The Waterfront's buildings stand on the row above its water, quay and street: its lamps' light reaches 12 rows up them, and 26 in fog.
                let above = place == 0 ? Int(Float(rows) * 0.21) + 32 + (pin == "fog 1" ? 26 : 12) : 0
                scene.update(0) // its clock starts here
                var time = 0.0, windows = Set<String>()
                for repaint in 0..<(place == 0 ? 20 : 45) {
                    let sprites = scene.children[0].children.filter { abs($0.zPosition - 2.1) < 0.01 }, changes = scene.windowsChanging
                    #expect(sprites.count == changes.count, "\(weather): \(sprites.count) sprites for \(changes.count) changes")
                    windows.formUnion(changes.map { "\($0.x),\($0.y)" })
                    let hidden = sprites.map(\.isHidden), moments = changes.map { time + $0.after }
                    for _ in 0..<20 { // two seconds, a tenth at a time
                        time += 0.1
                        scene.update(time)
                    }
                    // Each has changed if its moment has come, and not otherwise: they are put on soonest first, the
                    // order `windowsChanging` lists them in.
                    for (i, sprite) in sprites.prefix(moments.count).enumerated() where abs(moments[i] - time) > 0.01 {
                        #expect((sprite.isHidden != hidden[i]) == (moments[i] < time), "\(weather): change \(i), due at \(moments[i]), at \(time)")
                    }
                    let before = try shown(scene)
                    UserDefaults.standard.set(1 + Double(repaint + 1) * 1e-9, forKey: "city.traffic") // a repaint, as the easing weather makes, with nothing else changed
                    let after = try shown(scene), shade = weather == "fog" ? 2 : 0
                    guard before != after else { continue }
                    let moved = Set(before.indices.filter { abs(Int(before[$0]) - Int(after[$0])) > shade }.map { $0 / 4 }).filter { rows - 1 - $0 / columns >= above }.sorted()
                    let places = moved.prefix(6).map { "(\($0 % columns), \(rows - 1 - $0 / columns)) \(Array(before[$0 * 4..<$0 * 4 + 3])) to \(Array(after[$0 * 4..<$0 * 4 + 3]))" }.joined(separator: " ")
                        + " sprites " + sprites.compactMap { $0 as? SKSpriteNode }.filter { abs(Int($0.position.x) - (moved.first ?? 0) % columns) < 4 }.map { "\(Int($0.position.x)),\(Int($0.position.y)) \($0.size) hidden \($0.isHidden)" }.joined(separator: "; ")
                    #expect(moved.isEmpty && before.count == after.count, "city \(Int(place)), \(weather): \(moved.count) pixels changed at the repaint \(time) s in, at \(places)")
                }
                seen["\(Int(place)) \(weather)"] = windows.count
            }
        }
    }
    #expect(seen.count == 6 && seen.allSatisfy { $0.value >= ($0.key.hasSuffix("fog") ? 2 : 3) }, "\(seen)")
}

/// The clock's hands: at three the minute hand stands straight up and the hour hand lies to the right, at half
/// past nine the minute hand hangs straight down and the hour hand points left, and every pixel is inside the dial.
@MainActor @Test func pixelCityClockTellsTheTime() {
    let three = PixelCity.hands(at: 3), halfPastNine = PixelCity.hands(at: 21.5)
    #expect(three.contains { $0 == (0, 4) } && three.contains { $0 == (2, 0) } && !three.contains { $0.x < 0 || $0.y < 0 })
    #expect(halfPastNine.contains { $0 == (0, -4) } && halfPastNine.contains { $0.x == -2 } && !halfPastNine.contains { $0.x > 0 })
    for hour in stride(from: 0.0, to: 24, by: 0.05) { #expect(PixelCity.hands(at: hour).allSatisfy { $0.x * $0.x + $0.y * $0.y <= 20 }) }
}

/// The clock is the Waterfront's, whose landmark is near enough to carry one: its switch paints it there, on any
/// shape of screen, under the same sky, and changes nothing in the other cities.
@MainActor @Test func pixelCityClockIsOnTheLandmark() {
    for size in [screen, CGSize(width: 1920, height: 1080), CGSize(width: 3440, height: 1440), CGSize(width: 1080, height: 1920), CGSize(width: 1280, height: 800)] {
        let looks = [0.0, 1].map { clock in
            with(["city.clock": clock, "city.previewTime": 1, "city.previewHour": 13]) { painted(PixelCity(size: size)) }
        }
        #expect(looks[0][1] != looks[1][1] && looks[0][0] == looks[1][0])
    }
    for place in [1.0, 2, 3, 4, 5] {
        let looks = [0.0, 1].map { clock in
            with(["city.clock": clock, "city.place": place, "city.previewTime": 1, "city.previewHour": 13, "city.wind": 0]) { painted(PixelCity(size: screen)) }
        }
        #expect(looks[0] == looks[1])
    }
}

/// The ferry and the freighter draw a wake in the water's shader, and no other city's water has one, nor Pixel
/// Spaceport's. With `city.life` stored 0, the tests' seam, there is none anywhere.
@MainActor @Test func pixelCityShipsLeaveAWake() throws {
    for (place, ship) in [(0.0, true), (2, true), (3, false), (5, false)] {
        let shader = try #require(with(["city.place": place, "city.wind": 0]) { water(PixelCity(size: screen)) })
        let still = try #require(with(["city.life": 0, "city.place": place, "city.wind": 0]) { water(PixelCity(size: screen)) })
        #expect(shader.contains("u_foam") == ship && !still.contains("u_foam") && (shader == still) == !ship)
    }
    #expect(!(try #require(water(PixelCity(size: screen, spaceport: true)))).contains("u_foam"))
}
