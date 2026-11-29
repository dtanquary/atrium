import simd
import SpriteKit
import Testing
@testable import Atrium

// Pixel City's seasons (docs/pixel-city/seasons.md): `./test.sh PixelCity` runs them with the rest of Pixel City's tests.

private let screen = CGSize(width: 1512, height: 982)
/// Days of the year as Settings' Day stores them (0 for 1 January): 20 January, 18 April, 15 July, 31 October and 16 December.
private let (january, april, july, october, december) = (19.0, 107.0, 195.0, 303.0, 349.0)

/// Runs `body` with these settings, and puts them back.
@MainActor private func with<T>(_ settings: [String: Double], _ body: () throws -> T) rethrows -> T {
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    return try body()
}

/// The city's painting with these settings (everything a repaint draws but the sky), as its bytes, four to a pixel.
@MainActor private func painting(_ settings: [String: Double], spaceport: Bool = false) throws -> Data {
    try with(settings) { try #require(PixelCity(size: screen, spaceport: spaceport).painted?.dataProvider?.data) as Data }
}

/// A moment of this year at 40° N or wherever: `day` as Settings stores it, at `hour`.
private func moment(_ day: Double, hour: Double = 12) -> Date {
    let calendar = Calendar.current, year = calendar.date(from: calendar.dateComponents([.year], from: Date()))!
    return calendar.date(byAdding: .day, value: Int(day), to: year)!.addingTimeInterval(hour * 3600)
}

/// Until the seasons are ready to be seen, Settings lists the rows it always has; nothing stored under the seasons'
/// keys changes a pixel of any city by day or by night, and with the hidden settings on show, Follow the seasons
/// switched off draws the same city again. Pixel Spaceport has no seasons, whatever is stored.
@MainActor @Test func pixelCitySeasonsStayHidden() throws {
    let shipped = ["city.place", "city.shuffle", "city.shuffleMinutes", "city.looking", "city.traffic", "city.flightsDay", "city.flightsNight",
                   "city.wind", "city.previewTime", "city.previewHour"]
    let offered = PixelCity.rows(offeringUnfinished: true)
    #expect(PixelCity.rows(offeringUnfinished: false) == shipped)
    #expect(offered.filter(shipped.contains) == shipped && ["city.seasons", "city.previewDay", "city.day"].allSatisfy(offered.contains))

    let stored = ["city.seasons": 1.0, "city.previewDay": 1, "city.day": october]
    for city in 0...5 {
        for hour in [12.0, 22] {
            let at = ["city.place": Double(city), "city.previewTime": 1, "city.previewHour": hour], before = try painting(at)
            #expect(try painting(at.merging(stored) { $1 }) == before, "city \(city) at \(hour) changed with the seasons hidden")
            #expect(try painting(at.merging(PixelCity.unfinishedOff) { $1 }.merging(["unfinished": 1]) { $1 }) == before, "city \(city) at \(hour) changed with the seasons off")
        }
    }
    let pad = ["spaceport.previewTime": 1.0, "spaceport.previewHour": 12]
    #expect(try painting(pad.merging(stored) { $1 }.merging(["unfinished": 1]) { $1 }, spaceport: true) == painting(pad, spaceport: true))
}

/// With the seasons on, the Waterfront, Foothills and the Airport are painted by the day of the year, in all four
/// seasons; the Long Bridge, Hillside Town and the Overlook, which have nothing that turns, are left as they were.
/// The previewed day is that day in full: its Sun as well as its trees.
@MainActor @Test func pixelCityFollowsTheSeasons() throws {
    for day in [january, april, july, october] {
        for city in 0...5 {
            let at = ["unfinished": 1.0, "city.place": Double(city), "city.previewTime": 1, "city.previewHour": 12, "city.previewDay": 1, "city.day": day]
            let turns = [0, 1, 5].contains(city)
            #expect((try painting(at.merging(["city.seasons": 1]) { $1 }) != painting(at.merging(["city.seasons": 0]) { $1 })) == turns,
                    "city \(city) on day \(day)")
        }
    }
    let noon = ["unfinished": 1.0, "city.seasons": 0, "city.place": 3, "city.previewTime": 1, "city.previewHour": 12, "city.previewDay": 1]
    #expect(try painting(noon.merging(["city.day": january]) { $1 }) != painting(noon.merging(["city.day": july]) { $1 }))
}

/// The Waterfront's street trees stand two between each pair of lamps, sixteen across a 16:10 screen and more across
/// a wider one, in full leaf in July and bare in January; there are none with the seasons off, nor in another city.
@MainActor @Test func pixelCityPlantsItsStreet() {
    let on = ["unfinished": 1.0, "city.seasons": 1, "city.place": 0, "city.previewTime": 1, "city.previewHour": 12, "city.previewDay": 1, "city.day": july]
    for size in [screen, CGSize(width: 3440, height: 1440)] {
        with(on) {
            let scene = PixelCity(size: size), trees = scene.streetTrees, w = scene.columns
            #expect(trees.filter { (0..<w).contains($0.x) }.count == (w - 28 + 45) / 46 + (w - 44 + 45) / 46)
            #expect(trees.allSatisfy { [16, 32].contains(($0.x - 12 + 460) % 46) && $0.cover == 1 && $0.cy - $0.r > $0.foot })
            #expect(zip(trees, trees.dropFirst()).allSatisfy { $1.x - $0.x >= 14 })
        }
    }
    #expect(with(on) { PixelCity(size: screen).streetTrees.filter { $0.x >= 0 }.count } == 16)
    #expect(with(on.merging(["city.day": january]) { $1 }) { PixelCity(size: screen).streetTrees.allSatisfy { $0.cover == 0 } })
    #expect(with(on.merging(["city.seasons": 0]) { $1 }) { PixelCity(size: screen).streetTrees.isEmpty })
    #expect(with(on.merging(["city.place": 1]) { $1 }) { PixelCity(size: screen).streetTrees.isEmpty })
}

/// Nothing steps: through a whole year and over its turn, six hours at a time, no tree's colour or cover, nor the
/// grass, the fields, the forest's stands or the snow line, moves by more than a tenth of its range, at five
/// latitudes either side of the equator (south of 36 degrees autumn runs on past the year's end). And the year is
/// the right way round: bare in January and full in July at 40° N, the other way about at 35° S, turned in October,
/// the grass greenest in summer and the snow lowest at the end of winter.
@Test func pixelCitySeasonsTurnOverDays() {
    let leaf = SIMD3<Float>(72, 118, 70) / 255, wood = SIMD3<Float>(98, 80, 68) / 255
    func looks(_ s: PixelCity.Season) -> [SIMD3<Float>] {
        (0..<12).flatMap { seed -> [SIMD3<Float>] in
            let tree = s.dab(UInt64(seed), summer: leaf, wood: wood)
            return [tree.colour, SIMD3(repeating: tree.out)]
        } + [s.grass(leaf), s.wheat, s.maize, SIMD3(repeating: s.snowLine)] + s.stands
    }
    for latitude in [28.0, 34, 40, 50, -35] {
        var last = looks(PixelCity.Season(moment(0, hour: 0), latitude: latitude))
        for step in 1...(366 * 4 + 8) {
            let next = looks(PixelCity.Season(moment(0, hour: 0).addingTimeInterval(Double(step) * 21600), latitude: latitude))
            let moved = zip(last, next).map { simd_reduce_max(simd_abs($0 - $1)) }.max() ?? 0
            #expect(moved < 0.1, "a step of \(moved) at \(latitude) degrees, \(Double(step) / 4) days into the year")
            last = next
        }
    }
    let north = [january, april, july, october].map { PixelCity.Season(moment($0), latitude: 40) }
    let south = [january, july].map { PixelCity.Season(moment($0), latitude: -35) }
    let trees = (0..<12).map { UInt64($0) }
    #expect(trees.allSatisfy { north[0].dab($0, summer: leaf, wood: wood).out == 0 && simd_reduce_max(simd_abs(north[2].dab($0, summer: leaf, wood: wood).colour - leaf)) < 1e-4 })
    #expect(trees.allSatisfy { south[0].dab($0, summer: leaf, wood: wood).out == 1 && south[1].dab($0, summer: leaf, wood: wood).out == 0 })
    #expect(trees.allSatisfy { let turned = north[3].dab($0, summer: leaf, wood: wood).colour; return turned.x > turned.z * 2 && turned.x > leaf.x * 1.5 })
    #expect(trees.contains { north[1].crown($0, summer: leaf).bloom > 0.5 } && trees.contains { north[1].crown($0, summer: leaf).bloom == 0 })
    func green(_ c: SIMD3<Float>) -> Float { c.y - c.x }
    #expect(green(north[2].grass(leaf)) > green(north[0].grass(leaf)) + 0.1 && simd_reduce_max(simd_abs(north[2].grass(leaf) - leaf)) < 1e-4)
    #expect(north[0].snowLine < north[3].snowLine - 0.1 && north[2].snowLine > 0.47 && north[0].snowLine < 0.47)
    #expect(north[2].wheat.x > north[1].wheat.x + 0.2) // ripe in July, green in April
}

/// The street trees carry their lights through December and not in November's third week or January's: each is
/// strung, and taken down, at a noon of its own, so none comes on or goes out in the dark; and on a December night
/// the Waterfront's painting has their points of light in it, where a January night's has none.
@MainActor @Test func pixelCityStringsLightsInDecember() throws {
    let trees = (0..<24).map { UInt64(9000 + $0 * 16) }
    #expect(trees.allSatisfy { PixelCity.Season(moment(december), latitude: 40).strung($0) })
    #expect(trees.allSatisfy { PixelCity.Season(moment(334, hour: 13), latitude: 40).strung($0) && PixelCity.Season(moment(364, hour: 23), latitude: 40).strung($0) })
    #expect(!trees.contains { PixelCity.Season(moment(322), latitude: 40).strung($0) || PixelCity.Season(moment(january), latitude: 40).strung($0) })
    for day in stride(from: 0.0, to: 365, by: 1) { // from four in the afternoon to eight the next morning, every night of the year
        #expect(trees.allSatisfy { PixelCity.Season(moment(day, hour: 16), latitude: 40).strung($0) == PixelCity.Season(moment(day, hour: 32), latitude: 40).strung($0) },
                "a string of lights changed in the night after day \(day)")
    }

    let night = ["unfinished": 1.0, "city.seasons": 1, "city.place": 0, "city.previewTime": 1, "city.previewHour": 21, "city.previewDay": 1]
    func lights(_ day: Double) throws -> Int {
        let bytes = try painting(night.merging(["city.day": day]) { $1 })
        return stride(from: 0, to: bytes.count, by: 4).filter { bytes[$0] == 255 && (221...222).contains(bytes[$0 + 1]) && (149...150).contains(bytes[$0 + 2]) }.count
    }
    #expect(try lights(december) >= lights(january) + 16 * 5)
}
