import Metal
import SpriteKit
import Testing
@testable import Atrium

/// Space Tour's caption, painted with its shadow, sits Margin in from the edges at every Position, and on whole
/// pixels so the painted text stays sharp.
@MainActor @Test func spaceTourCaptionKeepsToItsPlace() throws {
    let defaults = UserDefaults.standard
    defer { ["solar.photo", "solar.captionPlace", "solar.captionMargin", "solar.factsSeen"].forEach(defaults.removeObject) }
    defaults.set("solar-pluto-true.heic", forKey: "solar.photo")
    defaults.set(60.0, forKey: "solar.captionMargin")
    let size = CGSize(width: 1512, height: 982), scene = spaceTour(size: size)
    let caption = try #require(scene.children.first { $0.zPosition == 101 })
    for place in 0..<6 {
        defaults.set(Double(place), forKey: "solar.captionPlace")
        let frame = caption.calculateAccumulatedFrame(), text = frame.insetBy(dx: 40, dy: 40) // the shadow reaches 40 pt out
        let x = [text.minX - 60, text.midX - size.width / 2, size.width - 60 - text.maxX][place % 3]
        let y = place < 3 ? size.height - 60 - text.maxY : text.minY - 60
        #expect(abs(x) <= 1 && abs(y) <= 1, "Position \(place): \(text)")
        #expect((frame.minX * 2).rounded() == frame.minX * 2 && (frame.minY * 2).rounded() == frame.minY * 2)
    }
}

/// Soften bright photos leaves a photo at a mean level of 110 of 255 or less as it is, and dims a brighter one by
/// (110 / mean)^0.7.
@Test func spaceTourSoftensOnlyBrightPhotos() throws {
    func flat(_ level: CGFloat) throws -> CGImage {
        let context = try #require(CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 0,
                                             space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        context.setFillColor(CGColor(srgbRed: level / 255, green: level / 255, blue: level / 255, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
        return try #require(context.makeImage())
    }
    #expect(PhotoTour.glare(try flat(40)) == 1)
    #expect(PhotoTour.glare(try flat(105)) == 1)
    #expect(abs(PhotoTour.glare(try flat(176)) - pow(110.0 / 176, 0.7)) < 0.01)
}

/// Held on the live Moon, Space Tour asks for 10 fps on battery once the caption has faded in, and hides the photo
/// layer over it; a photo keeps 20 for its pan.
@MainActor @Test func spaceTourRestsOnTheMoon() throws {
    let defaults = UserDefaults.standard
    defer { ["solar.photo", "solar.factsSeen"].forEach(defaults.removeObject) }
    let renderer = SKRenderer(device: try #require(MTLCreateSystemDefaultDevice()))
    for (photo, rate) in [("live-the-moon", 10), ("solar-pluto-true.heic", 20)] {
        defaults.set(photo, forKey: "solar.photo")
        let scene = try #require(spaceTour(size: CGSize(width: 1512, height: 982)) as? PhotoTour)
        #expect(scene.batteryRate == 20) // the caption is still to fade in
        renderer.scene = scene
        let clock = ProcessInfo.processInfo.systemUptime + 1 // after SKRenderer's own first update, as in the render test
        for frame in 0...180 { renderer.update(atTime: clock + Double(frame) / 30) }
        #expect(scene.batteryRate == rate, "\(photo)")
        #expect(scene.children.first { $0.zPosition == 100 }?.isHidden == (rate == 10))
    }
}

/// A photo alone on screen, its caption in, is drawn as often as its own drift needs and no oftener, on any power:
/// half a screen pixel a frame at the most. Through the caption's fade (and a dissolve) it keeps 30 a second at the
/// least, and over a live view the display's own rate.
@MainActor @Test func spaceTourDrawsAPhotoAsOftenAsItMoves() throws {
    #expect([3, 4, 6, 8, 12, 15, 16, 40].map { PhotoTour.rate(speed: $0) } == [15, 15, 20, 20, 30, 30, nil, nil])
    let defaults = UserDefaults.standard
    defer { ["solar.photo", "solar.factsSeen"].forEach(defaults.removeObject) }
    let renderer = SKRenderer(device: try #require(MTLCreateSystemDefaultDevice()))
    for photo in ["solar-pluto-true.heic", "solar-mars-jezero.heic", "live-the-moon"] {
        defaults.set(photo, forKey: "solar.photo")
        let scene = try #require(spaceTour(size: CGSize(width: 1512, height: 982)) as? PhotoTour)
        renderer.scene = scene
        let clock = ProcessInfo.processInfo.systemUptime + 1 // after SKRenderer's own first update, as in the render test
        renderer.update(atTime: clock)
        #expect(scene.mainsRate.map { $0 >= 30 } ?? true, "\(photo)") // the caption is still to fade in
        for frame in 1...180 { renderer.update(atTime: clock + Double(frame) / 30) }
        #expect(scene.mainsRate == scene.drift.flatMap { PhotoTour.rate(speed: $0) }, "\(photo)")
        #expect((scene.drift == nil) == (photo == "live-the-moon"))
        if let drift = scene.drift { #expect(drift > 1 && drift < 80, "\(photo): \(drift) px a second") }
    }
}

/// A photo that only just covers the screen is at the sharpness limit already, and zooms by 8% all the same rather
/// than sit still for its minute (with Zoom at 1 nothing zooms); a bigger one zooms by the Zoom setting; and one too
/// small to cover is shown whole on black, at the limit at its largest.
@Test func spaceTourZoomsEveryPhoto() {
    let screen = Tour.Screen() // 1512 × 982 points at 2x
    let view = Tour.View(file: "", body: "", group: "", caption: "", kind: .closeup, focus: [0.5, 0.5], zoom: 0)
    let snug = Tour.fit(view, pixels: [2048, 1330], on: screen, zoom: 1.25, fill: true) // covers at 1.48 screen pixels to one of its own
    #expect(snug.covers && abs(snug.tight / snug.wide - 1.08) < 1e-9)
    #expect(Tour.fit(view, pixels: [2048, 1330], on: screen, zoom: 1, fill: true).tight == snug.wide)
    let big = Tour.fit(view, pixels: [6000, 4000], on: screen, zoom: 1.25, fill: true)
    #expect(big.covers && abs(big.tight / big.wide - 1.25) < 1e-9)
    let small = Tour.fit(view, pixels: [628, 315], on: screen, zoom: 1.25, fill: true)
    #expect(!small.covers && small.tight == 0.75 && abs(small.tight / small.wide - 1.25) < 1e-9)
}

/// A change of Framing (as of Zoom, Views from the surface or Show) has the tour choose a view made with it half a
/// second later, to dissolve to as soon as it is cut, where it would have waited for the view after next. (No waiting
/// for the cut here: a test that waits lets its settings into whichever test runs meanwhile.)
@MainActor @Test func spaceTourTakesASettingAtOnce() throws {
    let defaults = UserDefaults.standard
    defer { ["solar.framing", "solar.seen", "solar.recent", "deep.seen", "deep.recent", "solar.factsSeen", "deep.factsSeen"].forEach(defaults.removeObject) }
    let scene = try #require(spaceTour(size: CGSize(width: 1512, height: 982)) as? PhotoTour)
    let renderer = SKRenderer(device: try #require(MTLCreateSystemDefaultDevice()))
    renderer.scene = scene
    let clock = ProcessInfo.processInfo.systemUptime + 1 // after SKRenderer's own first update, as in the render test
    var frame = 0
    func run(_ seconds: Double) {
        for _ in 0..<Int(seconds * 30) { frame += 1; renderer.update(atTime: clock + Double(frame) / 30) }
    }
    func chosen() -> [String] { ["solar.recent", "deep.recent"].flatMap { defaults.stringArray(forKey: $0) ?? [] } }
    run(2)
    let before = chosen() // the first view only: the next isn't chosen until six seconds in
    defaults.set(1.0, forKey: "solar.framing")
    run(0.3)
    #expect(chosen() == before) // not yet: a slider is still being dragged
    run(0.7)
    #expect(chosen() != before)
}

/// The photo tables say how big each photo is, which the tour chooses by before a photo is opened: each matches its
/// file (prep.py writes them; a photo swapped by hand would leave one stale).
@Test func spaceTourTablesHaveEachPhotosSize() throws {
    for view in Tour.solarSystem.views + Tour.deepSpace.views where view.kind != .live {
        let source = try #require(CGImageSourceCreateWithURL(resource(view.file) as CFURL, nil), "\(view.file)")
        let properties = try #require(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        #expect(view.pixels == [properties[kCGImagePropertyPixelWidth] as? Double ?? 0, properties[kCGImagePropertyPixelHeight] as? Double ?? 0], "\(view.file)")
    }
}

/// The Sun and the Moon are live at every other visit, with their photos in turn between, on a tour of many worlds
/// and with the tour held on one of them alike.
@MainActor @Test func spaceTourShowsTheLiveSunEveryOtherVisit() {
    let tour = Tour.solarSystem
    for body in ["The Sun", "The Moon"] {
        let own = tour.views.filter { $0.body == body }, photos = own.filter { $0.kind != .live }
        let turns = tour.playlist(own, on: Tour.Screen())
        #expect(turns.count == 2 * photos.count && turns.indices.allSatisfy { (turns[$0].kind == .live) == ($0 % 2 == 0) }, "\(body)")
        #expect(Set(turns.map(\.file)) == Set(own.map(\.file)))
    }
}

/// Photos of's picks past the two sets keep the tour to the worlds they name, shuffled or on the journey, whatever
/// world the grid last held it on, with the Sun or the Moon live at every other view when it is the only one. Each
/// names worlds the table has, and All the moons every moon in it. In Settings the Sun's and the Moon's own rows show
/// only at a pick with that world, and Views from the surface only at one with a view from the ground.
@MainActor @Test func spaceTourKeepsToTheWorldsPhotosOfNames() {
    let defaults = UserDefaults.standard, tour = Tour.solarSystem
    defer { ["solar.tour", "solar.body", "solar.order", Tour.journeyKey, "solar.seen", "solar.recent"].forEach(defaults.removeObject) }
    #expect(Tour.which.format == .choice(["Everything", "The Solar System", "Deep space", "The planets", "The Sun", "The Moon", "All the moons"]))
    defaults.set("Saturn", forKey: "solar.body")
    for (i, shortcut) in Tour.shortcuts.enumerated() {
        #expect(shortcut.bodies.allSatisfy(tour.bodies.contains), "\(shortcut.name)")
        defaults.set(Double(i + 3), forKey: "solar.tour")
        defaults.set(0.0, forKey: "solar.order")
        var last: Tour.View?
        let shuffled = (0..<40).compactMap { _ in last = Tour.next(after: last); return last }
        let worlds = Set(shuffled.map(\.body))
        #expect(shuffled.count == 40 && worlds.isSubset(of: shortcut.bodies) && (worlds.count > 1) == (shortcut.bodies.count > 1), "\(shortcut.name)")
        if shortcut.bodies.count == 1 {
            #expect(zip(shuffled, shuffled.dropFirst()).allSatisfy { ($0.kind == .live) != ($1.kind == .live) }, "\(shortcut.name)")
        }
        defaults.set(1.0, forKey: "solar.order")
        defaults.removeObject(forKey: Tour.journeyKey)
        last = nil
        let pass = shortcut.bodies.compactMap { _ in last = Tour.next(after: last); return last?.body }
        #expect(pass == Tour.journey.map(\.body).filter(shortcut.bodies.contains), "\(shortcut.name)")
    }
    // The journey gives a moon's distance from its planet, and every other world's from the Sun (the Sun's, from Earth).
    let moons = Tour.journey.filter { tour.bodies.contains($0.body) && $0.body != "The Sun" && !$0.far.contains("from the Sun") }.map(\.body)
    #expect(Tour.shortcuts.first { $0.name == "All the moons" }?.bodies == moons)

    let picks = Array(stride(from: 0.0, through: Tour.which.range.upperBound, by: 1))
    func shows(_ knob: Knob) -> [Double] { picks.filter { knob.shows(gate: 1, hide: $0) } }
    let rows = allScenes.first { $0.name == "Space Tour" }?.knobs ?? []
    let sun = rows.filter { $0.section == "The Sun" }, moon = rows.filter { $0.section == "The Moon" }
    #expect(!sun.isEmpty && sun.allSatisfy { shows($0) == [0, 1, 4] })
    #expect(!moon.isEmpty && moon.allSatisfy { shows($0) == [0, 1, 5, 6] })
    let ground = Set(tour.views.filter { $0.kind == .surface }.map(\.body))
    #expect(shows(Tour.surface) == picks.filter { $0 < 2 || $0 > 2 && !ground.isDisjoint(with: Tour.shortcuts[Int($0) - 3].bodies) })
}

/// A view from the ground keeps its subject in frame from one end of its motion to the other, a fifth of the screen in
/// from each edge, or as far in as the photo's own edge lets it be. Buzz Aldrin's began on the dust below his boots,
/// his head out of the picture, and eight others began without what their caption names (2026-12-15). A panorama,
/// which shows a stretch at random, and a photo shown whole are left out.
@MainActor @Test func spaceTourKeepsAGroundViewsSubjectInFrame() throws {
    let defaults = UserDefaults.standard, size = SIMD2(1512.0, 982.0)
    defer { ["solar.photo", "solar.factsSeen"].forEach(defaults.removeObject) }
    let screen = Tour.Screen(size: size, pixelScale: Double(NSScreen.main?.backingScaleFactor ?? 2))
    var held = 0
    for view in Tour.solarSystem.views where view.kind == .surface {
        let fit = Tour.fit(view, pixels: view.pixels, on: screen, zoom: Tour.zoom.value, fill: true)
        guard fit.covers, view.pixels.x * fit.wide <= 2.2 * size.x else { continue }
        defaults.set(view.file, forKey: "solar.photo")
        let scene = try #require(spaceTour(size: CGSize(width: size.x, height: size.y)) as? PhotoTour)
        let subject = view.focus * view.pixels
        #expect(scene.ends.count == 2, "\(view.file)")
        for end in scene.ends {
            let frame = size / end.z, corner = SIMD2(end.x, end.y) - frame / 2 // the frame, in photo pixels
            let near = simd_min(subject - corner, corner + frame - subject) / frame // how far in from the nearer edge, each way
            let can = simd_min(simd_min(subject, view.pixels - subject) / frame, SIMD2(0.2, 0.2))
            #expect(near.x >= can.x - 0.005 && near.y >= can.y - 0.005, "\(view.file): its subject is \(near) of the screen from the edges")
        }
        held += 1
    }
    #expect(held > 20, "\(held) views from the ground checked")
    #expect(PhotoTour.keeping([500, 500], inFrameAt: [2000, 400], of: [1000, 800]) == [800, 400])
}

/// A view that can't take a third of the screen comes up a third as often: among its world's other views it has one
/// turn to their three, and a world with nothing else (Umbriel) is a third as likely to be next as one with a single
/// big view. The live Sun and Moon come up several times as often as their one turn in 7 and in 25 gave them.
@MainActor @Test func spaceTourShowsSmallViewsLess() throws {
    let defaults = UserDefaults.standard, tour = Tour.solarSystem, screen = Tour.Screen() // a 14-inch MacBook Pro
    defer { ["solar.tour", "solar.seen", "solar.recent"].forEach(defaults.removeObject) }
    func views(_ body: String) -> [Tour.View] { tour.views.filter { $0.body == body } }
    let titan = views("Titan"), turns = tour.playlist(titan, on: screen)
    #expect(titan.contains { Tour.small($0, on: screen) } && titan.contains { !Tour.small($0, on: screen) })
    for view in titan { #expect(turns.filter { $0.file == view.file }.count == (Tour.small(view, on: screen) ? 1 : 3), "\(view.file)") }
    let umbriel = views("Umbriel")
    #expect(umbriel.count == 1 && Tour.small(umbriel[0], on: screen) && tour.playlist(umbriel, on: screen).map(\.file) == umbriel.map(\.file))
    #expect(!Tour.small(umbriel[0], on: Tour.Screen(size: [400, 260], pixelScale: 1))) // it is small only on a screen it can't fill a third of
    #expect([views("Umbriel"), views("Phobos"), views("Saturn")].map { Tour.weight($0, on: screen) } == [1, 6, 9])

    defaults.set(1.0, forKey: "solar.tour")
    var last: Tour.View?, live = 0
    for _ in 0..<3000 {
        last = Tour.next(after: last, on: screen)
        if last?.kind == .live { live += 1 }
    }
    #expect(live > 45, "\(live) live views in 3000") // about 87, where it was about 15
}

/// A small view stays half as long, and never less than two dissolves.
@Test func spaceTourKeepsASmallViewHalfAsLong() {
    #expect(PhotoTour.stay(60, small: false) == 60 && PhotoTour.stay(60, small: true) == 30)
    #expect(PhotoTour.stay(20, small: true) == 12)
}

/// The journey's table has every world and object the photos show, each once, so none is left to the end of a pass.
@Test func spaceTourJourneyKnowsEveryBody() {
    let bodies = Tour.solarSystem.bodies + Tour.deepSpace.bodies, stops = Tour.journey.map(\.body)
    #expect(Set(bodies).subtracting(stops).isEmpty, "no row for \(Set(bodies).subtracting(stops).sorted())")
    #expect(Set(stops).count == stops.count && Set(stops).subtracting(bodies).isEmpty, "rows for nothing: \(Set(stops).subtracting(bodies).sorted())")
    #expect(stops.first == "The Sun" && Tour.far("Jupiter") == "778 million km from the Sun")
    #expect(Tour.journey.allSatisfy { !$0.far.isEmpty })
}

/// With Order at Outward from the Sun the tour visits every body once a pass, nearest first, the Solar System and
/// then deep space, and begins again; Show keeps it to one set or one kind of object, in the same order; and a copy
/// that keeps its own place takes none of the shared journey's stops.
@MainActor @Test func spaceTourJourneysOutward() {
    let defaults = UserDefaults.standard
    let keys = ["solar.order", "solar.tour", "deep.show", Tour.journeyKey, "solar.seen", "solar.recent", "deep.seen", "deep.recent"]
    defer { keys.forEach(defaults.removeObject) }
    keys.forEach(defaults.removeObject)
    defaults.set(1.0, forKey: "solar.order")
    func pass(_ count: Int) -> [String] {
        var last: Tour.View?
        return (0..<count).compactMap { _ in last = Tour.next(after: last); return last?.body }
    }
    let all = Tour.journey.map(\.body)
    #expect(pass(all.count + 2) == all + all.prefix(2))
    #expect(Tour.next(after: nil, from: "Jupiter")?.body == "Io")
    #expect(defaults.string(forKey: Tour.journeyKey) == all[1]) // Io was the copy's own stop, not the journey's

    defaults.set(2.0, forKey: "solar.tour")
    let deep = all.filter(Tour.deepSpace.bodies.contains)
    #expect(pass(3) == Array(deep.prefix(3))) // on from Mercury: the nearest of deep space
    defaults.set("Galaxies", forKey: "deep.show")
    let galaxies = Tour.deepSpace.views.filter { $0.group == "Galaxies" }.map(\.body)
    #expect(pass(4).allSatisfy(galaxies.contains))
}

/// On the journey the caption says how far each body is, so its facts leave out the ones that say it too.
@MainActor @Test func spaceTourFactsLeaveTheDistanceToTheJourney() {
    let defaults = UserDefaults.standard
    defer { ["solar.order", "deep.factsSeen"].forEach(defaults.removeObject) }
    let all = Tour.deepSpace.facts["Crab Nebula"] ?? []
    #expect(all.contains { $0.contains("light-years away") })
    defaults.set(1.0, forKey: "solar.order")
    let shown = (0..<all.count).flatMap { _ in Tour.deepSpace.nextFacts("Crab Nebula", count: 1) }
    #expect(!shown.isEmpty && !shown.contains { $0.contains("light-years away") })
}
