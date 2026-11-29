import SpriteKit
import Testing
@testable import Atrium

// Pixel City's pixel size (`city.pixels`, docs/pixel-city/pixel-size.md): `./test.sh PixelCity` runs these with the rest.

private let screen = CGSize(width: 1512, height: 982)
private let shapes = [screen, CGSize(width: 1728, height: 1117), CGSize(width: 1920, height: 1080), CGSize(width: 3440, height: 1440), CGSize(width: 1080, height: 1920)]

/// Runs `body` with these settings, and with the hidden ones on show if `offered`, and puts them all back.
@MainActor private func with<T>(_ settings: [String: Double], offered: Bool = true, _ body: () throws -> T) rethrows -> T {
    let all = settings.merging(offered ? ["unfinished": 1] : [:]) { mine, _ in mine }, before = all.keys.map { ($0, UserDefaults.standard.object(forKey: $0)) }
    defer { for (key, value) in before { UserDefaults.standard.set(value, forKey: key) } }
    for (key, value) in all { UserDefaults.standard.set(value, forKey: key) }
    return try body()
}

/// A painting's pixels, four bytes each.
private func bytes(_ image: CGImage?) throws -> [UInt8] {
    let image = try #require(image), (w, h) = (image.width, image.height)
    var rgba = [UInt8](repeating: 0, count: w * h * 4)
    let context = try #require(CGContext(data: &rgba, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                         space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    return rgba
}

/// What the tests ask of a scene, taken while its settings are in force: a scene left alive lays itself out again
/// when they are put back.
private struct Facts {
    var columns = 0, rows = 0, sky: [UInt8] = [], city: [UInt8] = []
    var gaps = 0, middle = 0, plots = (count: 0, highest: 0), speeds: [Float] = [], widest = 0
}

@MainActor private func facts(_ settings: [String: Double], offered: Bool = true, size: CGSize = screen, spaceport: Bool = false) throws -> Facts {
    try with(settings, offered: offered) {
        let scene = PixelCity(size: size, spaceport: spaceport), w = scene.columns
        return Facts(columns: w, rows: scene.rows, sky: try bytes(scene.paintings[0]), city: try bytes(scene.paintings[1]),
                     gaps: max(scene.tallest(in: w * 10 / 100...w * 19 / 100), scene.tallest(in: w * 81 / 100...w * 90 / 100)),
                     middle: scene.tallest(in: w * 45 / 100...w * 60 / 100), plots: scene.plots,
                     speeds: Set(scene.cloudLooks.map(\.speed)).sorted(), widest: scene.cloudLooks.compactMap { $0.picture?.width }.max() ?? 0)
    }
}

/// Standard is 240 rows of art pixels to the screen's height, to the nearest whole point, as it always was. Fine is
/// three quarters of Standard's pixel, to the nearest whole pixel of the display and the finer of two as near: 3
/// points where Standard is 4, and 3.5 on a 16-inch MacBook Pro, where Standard is 5. It is never under 2 points, and
/// wherever Standard is 3 points or more it is finer by a quarter to a half.
@Test func pixelCityFineIsAThirdMoreRows() {
    let screens: [(height: CGFloat, scale: CGFloat, standard: CGFloat, fine: CGFloat)] = [
        (982, 2, 4, 3), (1117, 2, 5, 3.5), (1440, 2, 6, 4.5), (1080, 2, 5, 3.5), (1080, 1, 5, 4), (1440, 1, 6, 4), (1920, 2, 8, 6), (500, 2, 2, 2)]
    for screen in screens {
        #expect(PixelCity.artPixel(height: screen.height, fine: false, scale: screen.scale) == screen.standard, "\(screen)")
        #expect(PixelCity.artPixel(height: screen.height, fine: true, scale: screen.scale) == screen.fine, "\(screen)")
    }
    for height in stride(from: CGFloat(400), through: 2400, by: 7) {
        for scale in [CGFloat(1), 2] {
            let standard = PixelCity.artPixel(height: height, fine: false, scale: scale), fine = PixelCity.artPixel(height: height, fine: true, scale: scale)
            let old: CGFloat = max(2, (height / 240).rounded()) // the rule before there was a choice
            #expect(standard == old)
            #expect(fine >= 2 && fine * scale == (fine * scale).rounded())
            #expect(standard < 3 ? fine == 2 : (1.249...1.501).contains(standard / fine), "\(height) points at \(scale)x")
        }
    }
}

/// Until Fine is ready to be seen, Settings lists the rows it always did, and a stored Fine draws Standard: the
/// canvas the old rule gives on any shape of screen, and the same two paintings to the byte. Offered and left at
/// Standard, the same again. Pixel Spaceport is Standard whatever is stored.
@MainActor @Test func pixelCityOffersFineOnlyUnfinished() throws {
    // `knobs` itself is made once, from whether `unfinished` was set when something first asked, which may have been
    // a render with the hidden settings on: `shipped` is the same list with it unset, and never has more rows.
    #expect(PixelCity.shipped.map(\.key) == ["city.place", "city.shuffle", "city.shuffleMinutes", "city.looking", "city.traffic", "city.flightsDay",
                                            "city.flightsNight", "city.wind", "city.previewTime", "city.previewHour"])
    #expect(PixelCity.knobs.count >= PixelCity.shipped.count && PixelCity.knobs.filter { PixelCity.shipped.map(\.key).contains($0.key) }.map(\.key) == PixelCity.shipped.map(\.key))
    let dusk = ["city.previewTime": 1.0, "city.previewHour": 16.3, "spaceport.previewTime": 1, "spaceport.previewHour": 16.3]
    for size in shapes {
        let pixel = max(2, (size.height / 240).rounded()), (wide, tall) = (Int((size.width / pixel).rounded(.up)), Int((size.height / pixel).rounded(.up)))
        let before = try facts(dusk, offered: false, size: size)
        #expect(before.columns == wide && before.rows == tall && before.city.contains { $0 > 0 })
        for (pixels, offered) in [(1.0, false), (0, true)] { // stored but hidden, and offered but left at Standard
            // the other looks that aren't ready are held off too: some stand on by default once they are offered
            let scene = try facts(dusk.merging(PixelCity.unfinishedOff) { a, _ in a }.merging(["city.pixels": pixels]) { $1 }, offered: offered, size: size)
            #expect(scene.columns == wide && scene.rows == tall && scene.sky == before.sky && scene.city == before.city, "\(pixels) at \(size)")
        }
    }
    let pad = try facts(dusk, offered: false, spaceport: true), fine = try facts(dusk.merging(["city.pixels": 1]) { a, _ in a }, spaceport: true)
    #expect(pad.columns == 378 && pad.rows == 246 && fine.columns == 378 && fine.rows == 246 && fine.sky == pad.sky && fine.city == pad.city)
}

/// At Fine every city builds and paints on any shape of screen, on a canvas a third finer; the Waterfront still
/// leaves the Sun its gaps; Hillside Town's terraces reach the top of its taller hill (thirteen stopped 40 rows
/// short); and the Overlook has roofs enough to fill its taller canvas (five bands left bare street between them).
@MainActor @Test func pixelCityFineIsAWiderCity() throws {
    for size in shapes {
        for city in 0...5 {
            let standard = try facts(["city.place": Double(city), "city.pixels": 0], size: size), fine = try facts(["city.place": Double(city), "city.pixels": 1], size: size)
            let step = Double(fine.rows) / Double(standard.rows)
            #expect((1.24...1.51).contains(step) && abs(Double(fine.columns) / Double(standard.columns) - step) < 0.02, "city \(city) at \(size)")
            #expect(fine.city.contains { $0 > 0 })
            if city == 0 { #expect(fine.gaps == 0 && fine.middle > 80, "at \(size)") }
            // The hill is half the canvas tall and stands on the quay, 14% of the way up and 4 rows more.
            if city == 3 { #expect(fine.plots.highest > fine.rows * 64 / 100 - 16 && standard.plots.highest > standard.rows * 64 / 100 - 16, "at \(size)") }
            if city == 4 { #expect(fine.plots.count > standard.plots.count * 2, "at \(size)") }
        }
    }
    let fine = try facts(["city.pixels": 1])
    #expect(fine.columns == 504 && fine.rows == 328)
}

/// The sky is the same sky at Fine, so what is in it keeps its size on the screen: the Sun's disc covers a third
/// more art pixels each way, the clouds are a third bigger and drift a third more art pixels a second.
@MainActor @Test func pixelCitySkyKeepsItsSizeAtFine() throws {
    let noon = ["city.previewTime": 1.0, "city.previewHour": 12.5]
    func disc(_ sky: [UInt8]) -> Int { // the Sun's own colour, high in the sky
        stride(from: 0, to: sky.count, by: 4).filter { sky[$0] > 250 && sky[$0 + 1] > 240 && sky[$0 + 2] > 205 }.count
    }
    let standard = try facts(noon.merging(["city.pixels": 0]) { a, _ in a }), fine = try facts(noon.merging(["city.pixels": 1]) { a, _ in a })
    let step = Float(fine.rows) / Float(standard.rows) // 4/3
    let (sun, fineSun) = (disc(standard.sky), disc(fine.sky))
    #expect(sun > 100 && abs(Float(fineSun) / Float(sun) - step * step) < 0.2, "\(sun) and \(fineSun) art pixels of Sun")
    #expect(fine.speeds.count == 3, "\(fine.speeds)")
    for (speed, pace) in zip(fine.speeds, [0.2, 0.5, 1] as [Float]) { #expect((pace * step * 0.84...pace * step * 1.16).contains(speed)) }
    #expect((90...130).contains(standard.widest) && (120...174).contains(fine.widest))
}

/// A change of pixel size needs a canvas of another size, so in a view it hands over to a new scene, as a change of
/// city does. Pixel Spaceport takes no notice.
@MainActor @Test func pixelCityChangesSizeInANewScene() {
    with(["city.pixels": 0]) {
        let view = WallpaperView(frame: CGRect(origin: .zero, size: screen))
        view.presentScene(PixelCity(size: screen))
        for (pick, rows) in [(1.0, 328), (0, 246), (1, 328)] {
            let scene = view.scene
            UserDefaults.standard.set(pick, forKey: "city.pixels") // posts the change the scene listens for
            #expect(view.scene !== scene && (view.scene as? PixelCity)?.rows == rows)
        }
        UserDefaults.standard.set(0.0, forKey: "city.pixels")
        let pad = PixelCity(size: screen, spaceport: true)
        view.presentScene(pad)
        UserDefaults.standard.set(1.0, forKey: "city.pixels")
        #expect(view.scene === pad && pad.rows == 246)
    }
}

/// The frame-rate ceilings hold at Fine as at Standard: every city has the same ones, and while one is in force
/// nothing on show moves more than an art pixel across in a frame at that rate, so no step of it is skipped. (The
/// city's speeds are in art pixels a second at any size; the Overlook's pigeons, whose ring is a share of the
/// canvas's width, wheel on one a third smaller at Fine.)
@MainActor @Test func pixelCityHoldsItsRatesAtFine() {
    /// The most columns anything moved in one frame over `seconds`, at the ceiling in force as each frame began.
    func farthest(_ scene: PixelCity, seconds: Double) -> (step: CGFloat, rates: Set<[Int]>) {
        var (time, most, rates, last) = (0.0, CGFloat(0), Set<[Int]>(), [ObjectIdentifier: CGFloat]())
        while time < seconds {
            let capped = scene.batteryRate != nil
            time += 1 / Double(scene.batteryRate ?? 30)
            scene.update(time)
            rates.insert([scene.batteryRate ?? 0, scene.mainsRate ?? 0])
            var seen: [ObjectIdentifier: CGFloat] = [:]
            // All but a meteor, a streak gone in half a second. A step of more than 8 is a cloud wrapping round.
            for node in scene.children[0].children where !node.isHidden && node.zPosition != 0.5 {
                seen[ObjectIdentifier(node)] = node.position.x
                if capped, scene.batteryRate != nil, let before = last[ObjectIdentifier(node)], abs(node.position.x - before) <= 8 { most = max(most, abs(node.position.x - before)) }
            }
            last = seen
        }
        return (most, rates)
    }
    let cities: [(place: Double, hour: Double, rates: Set<[Int]>)] = [(0, 12, [[0, 60]]), (1, 12, [[15, 30]]), (2, 12, [[15, 30]]), (3, 22, [[15, 30]]),
                                                                    (4, 12.8, [[20, 60]]), (4, 22, [[15, 30]]), (5, 12, [[15, 30], [0, 60]])]
    for pixels in [0.0, 1] {
        for city in cities {
            with(["city.pixels": pixels, "city.place": city.place, "city.previewTime": 1, "city.previewHour": city.hour, "city.wind": 0, "city.traffic": 3]) {
                let moved = farthest(PixelCity(size: screen), seconds: 120)
                #expect(moved.rates == city.rates && moved.step <= 1, "city \(Int(city.place)) at \(city.hour), pixel size \(Int(pixels)): \(moved)")
            }
        }
    }
}
