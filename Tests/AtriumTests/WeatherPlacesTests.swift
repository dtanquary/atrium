import Foundation
import ImageIO
import Metal
import SpriteKit
import Testing
import UniformTypeIdentifiers
@testable import Atrium

// Weather's places (docs/weather/places.md): `./test.sh WeatherPlaces` runs these.

/// Holds `key` at `value` (nil for unset) while `body` runs, and puts back what it held.
@MainActor private func with(_ key: String, _ value: Any?, _ body: () throws -> Void) rethrows {
    let before = UserDefaults.standard.object(forKey: key)
    UserDefaults.standard.set(value, forKey: key)
    defer { UserDefaults.standard.set(before, forKey: key) }
    try body()
}

/// Until places are offered nothing of them shows: Settings lists the rows it always did, and a place stored by a
/// build that offered them is not gone to. Offered, the menu is the last row, after whatever other unfinished looks
/// add, with Fort Ord stored as 0 and the standard pick.
@MainActor @Test func weatherPlacesAreHiddenUntilOffered() throws {
    let rows = ["weather.lock", "weather.cloudSpeed", "weather.previewTime", "weather.previewHour", "weather.seasons", "weather.sunrise"]
    try with("weather.place", 1.0) {
        with("unfinished", nil) {
            #expect(WeatherScene.settings("weather").map(\.key) == rows)
            #expect(WeatherPlace.chosen(among: WeatherScene.settings("weather")) == .fortOrd)
        }
        try with("unfinished", true) {
            let without = WeatherScene.settings("weather").map(\.key).filter { $0 != "weather.place" }
            with("weather.without.places", true) { #expect(WeatherScene.settings("weather").map(\.key) == without) }
            let menu = try #require(WeatherScene.settings("weather").last)
            #expect(menu.key == "weather.place" && menu.standard == 0 && menu.label == "Place")
            #expect(menu.format == .choice(WeatherPlace.all.map(\.name)))
            #expect(WeatherPlace.chosen(among: WeatherScene.settings("weather")) == WeatherPlace.all[min(1, WeatherPlace.all.count - 1)])
        }
    }
    #expect(WeatherPlace.all.first == .fortOrd && WeatherPlace.all[0].name == "Fort Ord hills")
}

/// A scene stands on the place picked in the menu, and goes to another as it is picked; one given a ground of its own
/// stays on it. And a place's horizon stays at its level on the land on a screen of any shape, where Fort Ord's is at
/// 0.45 of every screen.
@MainActor @Test func weatherPlacesFollowTheMenu() throws {
    let size = CGSize(width: 1512, height: 982), other = try #require(WeatherPlace.all.dropFirst().first)
    with("unfinished", true) {
        with("weather.place", 1.0) {
            let scene = WeatherScene(size: size), own = WeatherScene(size: size, ground: .fortOrd)
            #expect(scene.place == other && own.place == .fortOrd)
            #expect(abs(scene.viewpoint.horizon - WeatherGround(other).horizon(on: size)) < 1e-9)
            UserDefaults.standard.set(0.0, forKey: "weather.place")
            #expect(scene.place == .fortOrd && scene.viewpoint.horizon == 0.45 && own.place == .fortOrd)
        }
    }
    for place in WeatherPlace.all.dropFirst() {
        let ground = WeatherGround(place), level = try #require(place.level, "\(place.name) has no level")
        for screen in [size, CGSize(width: 2560, height: 1080), CGSize(width: 1080, height: 1920)] {
            let photo = ground.photo.size(), wide = max(screen.width, screen.height * ground.top * photo.width / photo.height)
            let shown = wide * photo.height / photo.width / screen.height // the photograph's height, in screens
            #expect(abs(ground.horizon(on: screen) - (Double(ground.top) - level * Double(shown))) < 1e-9)
            #expect(ground.horizon(on: screen) > 0.1 && ground.horizon(on: screen) < Double(ground.top))
        }
    }
    #expect(WeatherGround.fortOrd.horizon(on: CGSize(width: 2560, height: 1080)) == 0.45)
    // Fort Ord picked in the menu is the ground the scene always had, its wind map with it.
    let picked = WeatherGround(.fortOrd), own = WeatherGround.fortOrd
    #expect(picked.photo === own.photo && picked.aux === own.aux && picked.top == own.top && picked.horizon == own.horizon && picked.wind == own.wind)
}

/// Fort Ord's ground is drawn from the ground shader as it stands, and each line another place writes its own
/// number into is in it once: a line reworded there would leave that place drawn with Fort Ord's number and nothing
/// to say so.
@MainActor @Test func weatherPlacesChangeLinesTheShaderHas() {
    #expect(WeatherPlace.fortOrd.changes.isEmpty && WeatherPlace.fortOrd.shader(WeatherScene.groundShader) == WeatherScene.groundShader)
    let other = WeatherPlace(name: "", file: "", brightness: 1.2, mist: (0.6, 0.1), green: (0.6, 0.2), year: .crop, deciduous: true, snowEven: 0.5)
    #expect(other.changes.count == 5)
    for place in WeatherPlace.all + [other] {
        for change in place.changes {
            #expect(WeatherScene.groundShader.components(separatedBy: change.from).count == 2, "\(place.name): \(change.from)")
            #expect(change.to != change.from)
        }
    }
}

/// Every place has its photograph and its map, a credit for the photograph (Settings → About lists the file's
/// lines), a name and files of its own, and adds about 2 MB to the app or less (Fort Ord's own are 2.35 MB).
@Test func weatherPlacesHaveTheirFiles() throws {
    let credits = try String(contentsOf: resource("weather-credits.tsv"), encoding: .utf8).split(separator: "\n").map { $0.split(separator: "\t")[0] }
    var total = 0
    for place in WeatherPlace.all {
        let sizes = try ["\(place.file).heic", "\(place.file)-aux.png"].map { name in
            #expect(credits.contains { $0 == name }, "\(name) has no credit")
            return try #require(try resource(name).resourceValues(forKeys: [.fileSizeKey]).fileSize, "\(name) is missing")
        }
        #expect(sizes[0] + sizes[1] < 2_400_000, "\(place.name) is \(sizes[0] + sizes[1]) bytes")
        total += sizes[0] + sizes[1]
    }
    #expect(Set(WeatherPlace.all.map(\.name)).count == WeatherPlace.all.count && Set(WeatherPlace.all.map(\.file)).count == WeatherPlace.all.count)
    print(String(format: "Weather's places: %d, %.2f MB in the app", WeatherPlace.all.count, Double(total) / 1e6))
}

/// Renders Weather at each look in the file `WEATHER_SHEET` names, as a JPEG in `SNAPSHOT_DIR` to look at, with a
/// line for each in `sheet.tsv` there: its name, a hash of its pixels (two builds drew the same picture where the
/// hashes match), what a frame cost, and how long the scene took to build and to draw its first frame, which is when a
/// place's files are read. A look is a line, `<name> <settings> [<width>x<height>]`: the settings as
/// `SNAPSHOT_DEFAULTS` takes them (`-` for none), the size in points (1512x982, a 14-inch MacBook Pro, unless given),
/// drawn at 2x. `date=2026-12-24T04:00:00Z` among the settings is no setting: it pins the moment the scene shows, where
/// a preview hour is that hour on the day of the render, so a pinned look draws the same picture on any day (and
/// can have a Moon: on the day this was written there was none). A place is passed by sheets of these, looked at
/// (docs/weather/places.md, Adding a place):
///
///     WEATHER_SHEET=/some/looks.txt SNAPSHOT_DIR=/some/dir ./test.sh --filter weatherPlacesSheet
@MainActor @Test func weatherPlacesSheet() throws {
    let env = ProcessInfo.processInfo.environment
    guard let list = env["WEATHER_SHEET"] else { return }
    let dir = URL(fileURLWithPath: env["SNAPSHOT_DIR"] ?? NSTemporaryDirectory() + "atrium-snapshots")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let device = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(device.makeCommandQueue())
    var table = ""
    for line in try String(contentsOfFile: list, encoding: .utf8).split(separator: "\n") where !line.hasPrefix("#") {
        let words = line.split(separator: " ")
        guard words.count >= 2 else { continue }
        let points = words.count > 2 ? words[2].split(separator: "x").compactMap { Double($0) } : [1512, 982]
        let size = CGSize(width: points[0], height: points[1]), (w, h) = (Int(points[0]) * 2, Int(points[1]) * 2)
        var settings = words[1].split(separator: ",").map { $0.split(separator: "=") }.filter { $0.count == 2 }
        let date = settings.first { $0[0] == "date" }.flatMap { ISO8601DateFormatter().date(from: String($0[1])) }
        settings.removeAll { $0[0] == "date" }
        for pair in settings { UserDefaults.standard.set(Double(pair[1]).map { $0 as Any } ?? String(pair[1]), forKey: String(pair[0])) }
        defer { for pair in settings { UserDefaults.standard.removeObject(forKey: String(pair[0])) } }

        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        let texture = try #require(device.makeTexture(descriptor: descriptor))
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        let renderer = SKRenderer(device: device)
        if let date { WeatherAt.date = date }
        let began = CFAbsoluteTimeGetCurrent()
        renderer.scene = date == nil ? weather(size: size) : WeatherAt(size: size)
        let built = CFAbsoluteTimeGetCurrent() - began
        // Four seconds at 30 fps, as the render test runs a scene, the last second timed.
        let clock = ProcessInfo.processInfo.systemUptime + 1
        WallpaperTime.restart()
        var cpu = 0.0, gpu = 0.0, first = 0.0
        for frame in 0...120 {
            let start = CFAbsoluteTimeGetCurrent()
            WallpaperTime.set(clock + Double(frame) / 30)
            renderer.update(atTime: clock + Double(frame) / 30)
            let buffer = try #require(queue.makeCommandBuffer())
            renderer.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: buffer, renderPassDescriptor: pass)
            buffer.commit()
            buffer.waitUntilCompleted()
            if frame == 0 { first = CFAbsoluteTimeGetCurrent() - start }
            if frame > 90 {
                gpu += buffer.gpuEndTime - buffer.gpuStartTime
                cpu += CFAbsoluteTimeGetCurrent() - start - (buffer.gpuEndTime - buffer.gpuStartTime)
            }
        }
        var pixels = [UInt32](repeating: 0, count: w * h)
        texture.getBytes(&pixels, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        #expect(Set(stride(from: 0, to: pixels.count, by: 997).map { pixels[$0] }).count > 20, "\(words[0]) rendered as a flat image")
        let hash = pixels.reduce(UInt64(14695981039346656037)) { ($0 ^ UInt64($1)) &* 1099511628211 } // FNV-1a, a pixel at a time
        let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                            provider: CGDataProvider(data: Data(bytes: pixels, count: w * h * 4) as CFData)!,
                            decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        let file = try #require(CGImageDestinationCreateWithURL(dir.appendingPathComponent("\(words[0]).jpg") as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(file, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        #expect(CGImageDestinationFinalize(file))
        table += String(format: "%@\t%016llx\t%.2f\t%.2f\t%.0f\t%.0f\n", String(words[0]), hash, cpu / 30 * 1000, gpu / 30 * 1000, built * 1000, first * 1000)
    }
    try ("# look\thash of its pixels\tCPU ms a frame\tGPU ms a frame\tms to build the scene\tms for its first frame\n" + table)
        .write(to: dir.appendingPathComponent("sheet.tsv"), atomically: true, encoding: .utf8)
}

/// Weather at a moment of the test's choosing, for pictures that don't change with the day they are rendered on.
private final class WeatherAt: WeatherScene {
    static var date = Date()
    override var now: Date { Self.date }
}
