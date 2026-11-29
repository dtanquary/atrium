import SpriteKit
import Testing
@testable import Atrium

// Pixel City's small life (docs/pixel-city/life.md): windows that change one at a time, the clock on the landmark and
// the wake behind the ferry and the freighter. `./test.sh PixelCity` runs these
// with the rest of Pixel City's.

/// Runs `body` with these settings, and puts them back. The list of Settings' rows is read first, as the app reads
/// it at launch: it is made once, and has to be made without the `unfinished` switch a test here may set.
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

/// At night, with the switch that shows what is unfinished, some windows are out of step with their neighbours and
/// more change before the next repaint, each at a moment of its own as the scene runs; by day none, and none
/// without the switch, nor at Pixel Spaceport.
@MainActor @Test func pixelCityWindowsChangeOneAtATime() {
    for place in [0.0, 3, 4] {
        var due = 0 // which windows change goes by the date and the hour: over five evenings' worth there are always some
        for hour in [18.0, 20, 22, 0, 2] {
            with(["unfinished": 1, "city.place": place, "city.previewTime": 1, "city.previewHour": hour]) {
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
    with(["unfinished": 1, "city.previewTime": 1, "city.previewHour": 13]) {
        let scene = PixelCity(size: screen)
        #expect(scene.windowsOut == 0 && scene.windowsChanging.isEmpty)
    }
    with(["city.previewTime": 1, "city.previewHour": 22]) {
        let scene = PixelCity(size: screen)
        #expect(scene.windowsOut == 0 && scene.windowsChanging.isEmpty)
    }
    with(["unfinished": 1, "spaceport.previewTime": 1, "spaceport.previewHour": 22]) {
        let scene = PixelCity(size: screen, spaceport: true)
        #expect(scene.windowsOut == 0 && scene.windowsChanging.isEmpty)
    }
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
/// shape of screen, and nothing in the other cities. Hidden while it is built: without the `unfinished` switch a
/// stored 1 paints nothing.
@MainActor @Test func pixelCityClockIsOnTheLandmark() {
    for size in [screen, CGSize(width: 1920, height: 1080), CGSize(width: 3440, height: 1440), CGSize(width: 1080, height: 1920), CGSize(width: 1280, height: 800)] {
        let looks = [0.0, 1].map { clock in
            with(["unfinished": 1, "city.neon": 0, "city.clock": clock, "city.previewTime": 1, "city.previewHour": 13]) { painted(PixelCity(size: size)) }
        }
        #expect(looks[0][1] != looks[1][1] && looks[0][0] == looks[1][0])
    }
    for place in [1.0, 2, 3, 4, 5] {
        let looks = [0.0, 1].map { clock in
            with(["unfinished": 1, "city.neon": 0, "city.clock": clock, "city.place": place, "city.previewTime": 1, "city.previewHour": 13, "city.wind": 0]) { painted(PixelCity(size: screen)) }
        }
        #expect(looks[0] == looks[1])
    }
    let hidden = [0.0, 1].map { clock in with(["city.clock": clock, "city.previewTime": 1, "city.previewHour": 13]) { painted(PixelCity(size: screen)) } }
    #expect(hidden[0] == hidden[1])
}

/// The ferry and the freighter draw a wake in the water's shader, with the switch that shows what is unfinished:
/// without it the shader is the one it was, and no other city's water has one.
@MainActor @Test func pixelCityShipsLeaveAWake() throws {
    for (place, ship) in [(0.0, true), (2, true), (3, false), (5, false)] {
        let plain = try #require(with(["city.place": place, "city.wind": 0]) { water(PixelCity(size: screen)) })
        let shown = try #require(with(["unfinished": 1, "city.place": place, "city.wind": 0]) { water(PixelCity(size: screen)) })
        #expect(!plain.contains("u_foam") && shown.contains("u_foam") == ship && (shown == plain) == !ship)
    }
    let spaceport = try #require(water(PixelCity(size: screen, spaceport: true)))
    #expect(try #require(with(["unfinished": 1]) { water(PixelCity(size: screen, spaceport: true)) }) == spaceport)
}
