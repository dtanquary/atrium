import SpriteKit
import Testing
@testable import Atrium

// Pixel City's small life (docs/pixel-city/life.md): windows that change one at a time. `./test.sh PixelCity` runs these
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
