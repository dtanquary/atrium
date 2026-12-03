import Metal
import SpriteKit
import Synchronization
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

/// A change of Framing (as of Zoom, Views from the surface or Show) moves the tour on within seconds to a view made
/// with it, not at the end of the minute.
@MainActor @Test func spaceTourTakesASettingAtOnce() async throws {
    let defaults = UserDefaults.standard
    defer { ["solar.photo", "solar.framing", "solar.factsSeen"].forEach(defaults.removeObject) }
    defaults.set("solar-pluto-true.heic", forKey: "solar.photo")
    let scene = try #require(spaceTour(size: CGSize(width: 1512, height: 982)) as? PhotoTour)
    let renderer = SKRenderer(device: try #require(MTLCreateSystemDefaultDevice()))
    renderer.scene = scene
    let moved = Mutex(false)
    let token = NotificationCenter.default.addObserver(forName: .pictureChanged, object: scene, queue: nil) { _ in moved.withLock { $0 = true } }
    defer { NotificationCenter.default.removeObserver(token) }
    let clock = ProcessInfo.processInfo.systemUptime + 1 // after SKRenderer's own first update, as in the render test
    var frame = 0
    func run(_ seconds: Double) {
        for _ in 0..<Int(seconds * 30) { frame += 1; renderer.update(atTime: clock + Double(frame) / 30) }
    }
    run(2)
    defaults.set(1.0, forKey: "solar.framing")
    run(1) // half a second after the change the next view is asked for,
    try await Task.sleep(for: .seconds(2)) // cut in the background,
    run(8) // and dissolved to, which takes six seconds
    #expect(moved.withLock { $0 })
}
