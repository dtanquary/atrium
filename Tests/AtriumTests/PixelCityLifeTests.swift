import SpriteKit
import Testing
@testable import Atrium

// Pixel City's small life (docs/pixel-city/life.md): windows that change one at a time, the clock on the landmark and
// the wake behind the ferry and the freighter. `./test.sh PixelCity` runs these
// with the rest of Pixel City's.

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

/// While the weather eases in after a report the city is painted again every two seconds, and every thirty at any
/// time: through a minute and a half of repaints two seconds apart, in rain, in fog and under clear skies, each
/// window due to change keeps the moment it was given, shows or goes exactly then, and leaves no sprite behind.
/// In fog its sprite goes into the fog with it, so there are as many as on a clear night, within what the fog hides.
@MainActor @Test func pixelCityWindowsKeepTheirMomentsThroughRepaints() {
    var seen: [String: Int] = [:]
    for (weather, pin) in [("clear", nil), ("rain", "rain 0.6 wet 1 cover 1 wind -0.3"), ("fog", "fog 1")] as [(String, String?)] {
        UserDefaults.standard.set(pin, forKey: "city.weatherPin")
        defer { UserDefaults.standard.removeObject(forKey: "city.weatherPin") }
        with(["unfinished": 1, "city.weather": pin == nil ? 0 : 1, "city.previewTime": 1, "city.previewHour": 22]) {
            let scene = PixelCity(size: screen)
            scene.update(0) // its clock starts here
            var time = 0.0, all = Set<String>(), before: [String: [Double]] = [:]
            for repaint in 0..<45 {
                let sprites = scene.children[0].children.filter { abs($0.zPosition - 2.1) < 0.01 }
                #expect(sprites.count == scene.windowsChanging.count, "\(weather): \(sprites.count) sprites for \(scene.windowsChanging.count) changes")
                // Soonest first, as the sprites were put on: two turns may have picked one window, which then has two.
                var due: [String: [Double]] = [:]
                for change in scene.windowsChanging { due["\(change.x),\(change.y)", default: []].append(time + change.after) }
                all.formUnion(due.keys)
                // A moment given at the last repaint and still to come is the same moment now.
                for (key, moments) in before {
                    for moment in moments where moment > time + 0.05 {
                        #expect(due[key]?.contains { abs($0 - moment) < 0.05 } == true, "\(weather): the window at \(key) was due at \(moment), now \(due[key] ?? [])")
                    }
                }
                before = due
                let hidden = sprites.map(\.isHidden), moments = scene.windowsChanging.map { time + $0.after }
                for _ in 0..<20 { // two seconds, a tenth at a time
                    time += 0.1
                    scene.update(time)
                }
                // Each has changed if its moment has come, and not otherwise. In the order they were put on, which is
                // the order of their moments, as `windowsChanging` lists them.
                for (i, sprite) in sprites.suffix(moments.count).enumerated() where abs(moments[i] - time) > 0.01 {
                    #expect((sprite.isHidden != hidden[sprites.count - moments.count + i]) == (moments[i] < time), "\(weather): change \(i), due at \(moments[i]), at \(time)")
                }
                UserDefaults.standard.set(22 + Double(repaint + 1) * 1e-6, forKey: "city.previewHour") // a repaint, as the easing weather makes
            }
            seen[weather] = all.count
        }
    }
    #expect((seen["clear"] ?? 0) >= 5 && (seen["rain"] ?? 0) >= 5 && (seen["fog"] ?? 0) >= 3, "\(seen)")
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
