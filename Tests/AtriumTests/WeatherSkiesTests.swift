import CryptoKit
import Metal
import SpriteKit
import Testing
import UniformTypeIdentifiers
@testable import Atrium

// The photographed grey skies' tests (docs/weather/skies.md): `./test.sh WeatherSkies` runs them.

/// Runs `body` with these defaults set (nil: not set), and puts back what was there.
@MainActor private func with(_ values: [String: Any?], _ body: () throws -> Void) rethrows {
    let before = values.keys.map { ($0, UserDefaults.standard.object(forKey: $0)) }
    defer { for (key, value) in before { UserDefaults.standard.set(value, forKey: key) } }
    for (key, value) in values { UserDefaults.standard.set(value, forKey: key) }
    try body()
}

/// Until Dave says, a photographed sky is drawn only with `unfinished` set: without it every kind of weather wears
/// the sky it always did and nothing of a photograph is made (the renders compared pixel for pixel are in
/// docs/weather/skies.md). With it the grey kinds wear one, and not fog, which is inside the cloud, nor a blue day.
@MainActor @Test func weatherSkiesAreOfferedOnlyAsUnfinished() throws {
    // clear, partly cloudy, overcast, fog, drizzle, rain, snow, thunderstorm
    let grey = [0: false, 2: false, 3: true, 45: false, 51: true, 61: true, 71: true, 95: true]
    func photographed(_ code: Int) -> Bool {
        let scene = WeatherScene(size: CGSize(width: 320, height: 200), conditions: .init(code: code, cloudCover: code == 2 ? 50 : 100, wind: 15, windFrom: 250))
        return scene.children.contains { ($0 as? SKSpriteNode)?.shader?.uniformNamed("u_photo") != nil }
    }
    with(["unfinished": nil, "weather.without.skies": nil]) {
        for code in grey.keys { #expect(!photographed(code), "weather \(code) wears a photograph while hidden") }
    }
    with(["unfinished": true, "weather.without.skies": nil]) {
        for (code, wears) in grey { #expect(photographed(code) == wears, "weather \(code)") }
    }
    with(["unfinished": true, "weather.without.skies": true]) { #expect(!photographed(3), "left out, and still drawn") }
}

/// The photographed sky travels with the wind, as the cumulus and the rain do, and as the layer of noise does since
/// 2026-12-03 (`weatherCloudLayersDriftWithTheWind`): each copy's place on the deck moves the way the wind blows,
/// and the whole sky turns to the right in a wind from the left (the view faces the sunset, south of west or north
/// of it by the season, so a wind from 160° crosses it left to right all year).
@MainActor @Test func weatherSkiesDriftWithTheWind() throws {
    try with(["unfinished": true, "weather.without.skies": nil, "weather.seed": 3]) {
        let scene = WeatherScene(size: CGSize(width: 320, height: 200), conditions: .init(code: 3, cloudCover: 100, wind: 15, windFrom: 160))
        let found = scene.children.compactMap { ($0 as? SKSpriteNode)?.shader?.uniformNamed("u_photoMove") }.first
        let move = try #require(found)
        scene.update(10); scene.update(10.05) // the first frame only starts the clock
        let before = move.matrixFloat3x3Value
        scene.update(10.1)
        let after = move.matrixFloat3x3Value, moved = after - before
        let wind = SIMD2<Float>(sin(340 * .pi / 180), cos(340 * .pi / 180)) // from 160°, so toward 340°: (east, north)
        for copy in 0..<2 { #expect(simd_dot(SIMD2(moved[copy].x, moved[copy].y), wind) > 0, "copy \(copy) moved \(moved[copy])") }
        #expect(moved[2].x > 0, "the sky turned \(moved[2].x)")
    }
}

/// Built again for the same weather (heavier rain; the turn to face the sunrise is the same rebuild) the scene keeps
/// the sky it had, so the picture doesn't jump. Another kind of weather wears another, and a blue day none.
@MainActor @Test func weatherSkiesKeepTheirSkyThroughARebuild() throws {
    try with(["unfinished": true, "weather.without.skies": nil]) {
        func weather(_ code: Int) -> WeatherScene.Conditions { .init(code: code, cloudCover: code == 0 ? 5 : 100, wind: 15, windFrom: 250) }
        let scene = WeatherScene(size: CGSize(width: 320, height: 200), conditions: weather(61))
        func sky() -> SKUniform? { scene.children.compactMap { ($0 as? SKSpriteNode)?.shader?.uniformNamed("u_photoMove") }.first }
        let rain = sky()
        #expect(rain != nil)
        scene.take(weather(65)) // heavier rain: built again
        #expect(sky() === rain)
        scene.take(weather(3))
        let overcast = sky()
        #expect(overcast != nil && overcast !== rain)
        scene.take(weather(0))
        #expect(sky() == nil)
    }
}

/// Stepped 15 times a second or 120, the sky is in the same place two cycles on; and a copy of the photograph only
/// ever starts again upwind while it weighs nothing, so no frame shows it jump, in a wind that veers as it goes.
@MainActor @Test func weatherSkiesMoveTheSameAtAnyFrameRate() throws {
    func run(fps: Double) throws -> simd_float3x3 {
        let sky = PhotoSky(.init(photo: .base, strength: 3), toward: [0.6, 0.8])
        let move = try #require(sky.shader(bottom: 0.3, uniforms: []).uniformNamed("u_photoMove"))
        var last = move.matrixFloat3x3Value
        for frame in 0..<Int(400 * fps) {
            let bearing = 0.6435 + Double(frame) / fps * 0.004, toward = SIMD2(sin(bearing), cos(bearing))
            sky.drift(toward: toward, rate: 0.015, across: 0.7, dt: 1 / fps)
            let now = move.matrixFloat3x3Value
            for copy in 0..<2 where simd_length(SIMD2(now[copy].x - last[copy].x, now[copy].y - last[copy].y)) > Float(0.015 / fps * 3) {
                #expect(now[copy].z < 0.001, "copy \(copy) jumped at a weight of \(now[copy].z), frame \(frame) at \(fps) fps")
            }
            last = now
        }
        return last
    }
    try with(["weather.seed": 3]) {
        let (slow, fast) = (try run(fps: 15), try run(fps: 120))
        for column in 0..<3 { #expect(simd_length(slow[column] - fast[column]) < 0.002, "column \(column): \(slow[column]) and \(fast[column])") }
    }
}

/// A broken layer opens where the photograph is brightest, and less of it the more of the sky it covers.
@MainActor @Test func weatherSkiesBrokenLayerClosesWithCover() throws {
    let gaps = try stride(from: 0.4, through: 0.96, by: 0.04).map { cover in
        let sky = PhotoSky(.init(photo: .stratocumulus, strength: 1.2, cover: cover), toward: [1, 0])
        return try #require(sky.shader(bottom: 0.3, uniforms: []).uniformNamed("u_photoMove")).matrixFloat3x3Value[2].z
    }
    #expect(zip(gaps, gaps.dropFirst()).allSatisfy { $0 < $1 }, "\(gaps)")
}

/// Each sky's picture is there, the size its shader is told (with the wrapped column), and credited in About, which
/// lists weather-credits.tsv. Prints what making one costs the main thread, and how long its picture takes to
/// decode off it.
@MainActor @Test func weatherSkiesPicturesAreThereAndCredited() throws {
    let credits = try String(contentsOf: resource("weather-credits.tsv"), encoding: .utf8)
    for photo in PhotoSky.Photo.allCases {
        let source = try #require(CGImageSourceCreateWithURL(resource(photo.file) as CFURL, nil))
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        #expect(properties?[kCGImagePropertyPixelWidth] as? Int == Int(PhotoSky.size.width) + 1)
        #expect(properties?[kCGImagePropertyPixelHeight] as? Int == Int(PhotoSky.size.height))
        #expect(credits.contains("\n\(photo.file)\t"), "\(photo.file) has no credit")

        let began = CFAbsoluteTimeGetCurrent()
        let sky = PhotoSky(.init(photo: photo, strength: 1), toward: [1, 0]), shader = sky.shader(bottom: 0.3, uniforms: [])
        let made = CFAbsoluteTimeGetCurrent() - began
        let texture = try #require(shader.uniformNamed("u_photo")?.textureValue)
        nonisolated(unsafe) var decoded = 0.0
        texture.preload { decoded = CFAbsoluteTimeGetCurrent() - began }
        let limit = Date().addingTimeInterval(5)
        while decoded == 0, Date() < limit { RunLoop.current.run(until: Date().addingTimeInterval(0.002)) }
        print(String(format: "SKIES %@: made in %.2f ms on the main thread, its picture decoded %.1f ms after", photo.rawValue, made * 1000, decoded * 1000))
        #expect(decoded > 0, "\(photo.file) never loaded")
    }
}

/// Weather at a moment that doesn't move, so a look renders to the same bytes on another day. A `cover` under 1
/// gives any weather a broken layer of photographed stratocumulus covering that much, which none asks for yet.
private final class PinnedWeather: WeatherScene {
    nonisolated(unsafe) static var moment = Date()
    nonisolated(unsafe) static var cover = 1.0
    override var now: Date { Self.moment }
    override var skyLook: PhotoSky.Look? {
        Self.cover < 1 && Self.offers(.skies) ? .init(photo: .stratocumulus, strength: 1.2, cover: Self.cover) : super.skyLook
    }
}

/// A flat, plain ground whose horizon is the true one, to see a sky down to its foot, as another place's might show it.
@MainActor private var flatGround: WeatherGround {
    let side = 64, land = 51 // rows of land under 13 of sky: the horizon at 0.45 of the screen, the photo's top at 0.56
    var bytes = [UInt8](repeating: 0, count: side * side * 4)
    for texel in 0..<side * land { bytes.replaceSubrange(texel * 4..<texel * 4 + 4, with: [70, 92, 58, 255]) }
    let size = CGSize(width: side, height: side)
    return WeatherGround(photo: SKTexture(data: Data(bytes), size: size),
                         aux: SKTexture(data: Data([UInt8](repeating: 128, count: side * side * 4)), size: size), top: 0.56, horizon: 0.45)
}

/// Renders Weather at a list of looks in one queued run, to judge them and to compare two versions of the code: each
/// at a pinned moment (8 December 2026 at the look's `hour`, at the tests' 40°N 90°W), so the same look on another
/// day matches to the byte, which its line's hash shows. Does nothing unless `SKIES_LOOKS` is set.
///
///     SKIES_LOOKS="overcast:weather.lock=3,hour=12;storm-dusk:weather.lock=8,hour=16.4,unfinished=1" \
///         SKIES_DIR=/some/dir ./test.sh --filter weatherSkiesLooks
///
/// A look is `name:key=value,…`, and they are parted by `;`. Its own keys: `hour` (12), `seconds` rendered before the
/// picture is taken (4), `png=1` for a PNG beside the JPEG, `w`, `h` (1512 × 982 points) and `scale` (2),
/// `movie=<seconds>` for that long of frames after the picture, `fps` of them a second (10), half size, as
/// `name-0000.jpg`, `cover` for a broken layer of that much stratocumulus, `flat=1` for a flat, plain ground in place
/// of the hills, and `code` (a WMO weather code) with `wind` (15 km/h) and `from` (250°) for weather of that kind in
/// a wind of one's own in place of the live weather or the lock's. Every other key is a setting, put back afterwards. Each line gives the cost of a frame, as the render test does, how long the scene took to build
/// and its first frame to draw (the pictures are decoded by then), and the textures the GPU holds for it.
@MainActor @Test func weatherSkiesLooks() throws {
    let env = ProcessInfo.processInfo.environment
    guard let list = env["SKIES_LOOKS"] else { return }
    let dir = URL(fileURLWithPath: env["SKIES_DIR"] ?? NSTemporaryDirectory() + "atrium-snapshots")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let device = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(device.makeCommandQueue())
    let midnight = try #require(Calendar.current.date(from: DateComponents(year: 2026, month: 12, day: 8)))
    for look in list.split(separator: ";") {
        let parts = look.split(separator: ":", maxSplits: 1), name = String(parts[0])
        var own: [String: Double] = [:], settings: [String: String] = [:]
        for pair in (parts.count > 1 ? parts[1] : "").split(separator: ",").map({ $0.split(separator: "=", maxSplits: 1) }) where pair.count == 2 {
            if ["hour", "seconds", "png", "w", "h", "scale", "movie", "fps", "cover", "flat", "code", "wind", "from"].contains(pair[0]) { own[String(pair[0])] = Double(pair[1]) }
            else { settings[String(pair[0])] = String(pair[1]) }
        }
        for (key, value) in settings { UserDefaults.standard.set(Double(value).map { $0 as Any } ?? value, forKey: key) }
        defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
        PinnedWeather.moment = midnight.addingTimeInterval((own["hour"] ?? 12) * 3600)
        PinnedWeather.cover = own["cover"] ?? 1
        let size = CGSize(width: own["w"] ?? 1512, height: own["h"] ?? 982), scale = own["scale"] ?? 2
        let (w, h) = (Int(size.width * scale), Int(size.height * scale))
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        let texture = try #require(device.makeTexture(descriptor: descriptor))
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store

        let held = device.currentAllocatedSize, began = CFAbsoluteTimeGetCurrent()
        let renderer = SKRenderer(device: device)
        let pinned = own["code"].map { WeatherScene.Conditions(code: Int($0), cloudCover: 100, wind: own["wind"] ?? 15, windFrom: own["from"] ?? 250) }
        renderer.scene = PinnedWeather(size: size, conditions: pinned, ground: own["flat"] == 1 ? flatGround : .fortOrd)
        let built = CFAbsoluteTimeGetCurrent() - began
        let seconds = own["seconds"] ?? 4, frames = Int(seconds * 30), movie = Int((own["movie"] ?? 0) * 30)
        let every = max(Int(30 / (own["fps"] ?? 10)), 1), clock = ProcessInfo.processInfo.systemUptime + 1
        WallpaperTime.restart()
        let writes = DispatchGroup()
        var cpu = 0.0, gpu = 0.0, first = 0.0
        for frame in 0...frames + movie {
            let start = CFAbsoluteTimeGetCurrent()
            WallpaperTime.set(clock + Double(frame) / 30)
            renderer.update(atTime: clock + Double(frame) / 30)
            let buffer = try #require(queue.makeCommandBuffer())
            renderer.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: buffer, renderPassDescriptor: pass)
            buffer.commit()
            buffer.waitUntilCompleted()
            if frame == 0 { first = CFAbsoluteTimeGetCurrent() - start }
            if frame > frames - 30, frame <= frames {
                gpu += buffer.gpuEndTime - buffer.gpuStartTime
                cpu += CFAbsoluteTimeGetCurrent() - start - (buffer.gpuEndTime - buffer.gpuStartTime)
            }
            if frame == frames {
                let pixels = pixels(of: texture, w, h)
                #expect(Set(stride(from: 0, to: pixels.count, by: 997).map { pixels[$0] }).count > 20, "\(name) rendered as a flat image")
                let hash = SHA256.hash(data: pixels.withUnsafeBytes { Data($0) }).prefix(6).map { String(format: "%02x", $0) }.joined()
                save(pixels, w, h, to: dir.appendingPathComponent("\(name).jpg"), type: .jpeg)
                if own["png"] == 1 { save(pixels, w, h, to: dir.appendingPathComponent("\(name).png"), type: .png) }
                print(String(format: "SKIES %@: cpu≈%.2f ms, gpu %.2f ms a frame, built in %.0f ms, first frame %.0f ms, textures %.1f MB, pixels %@",
                             name, cpu / 30 * 1000, gpu / 30 * 1000, built * 1000, first * 1000,
                             Double(device.currentAllocatedSize - held) / 1_048_576, hash))
            } else if frame > frames, (frame - frames) % every == 0 {
                let pixels = pixels(of: texture, w, h), url = dir.appendingPathComponent(String(format: "%@-%04d.jpg", name, (frame - frames) / every))
                DispatchQueue.global().async(group: writes) { save(pixels, w, h, to: url, type: .jpeg, shrunk: 2) }
            }
        }
        writes.wait()
    }
}

private func pixels(of texture: MTLTexture, _ w: Int, _ h: Int) -> [UInt32] {
    var pixels = [UInt32](repeating: 0, count: w * h)
    texture.getBytes(&pixels, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
    return pixels
}

/// Saves a render's pixels as a JPEG or a PNG, `shrunk` times smaller each way.
private func save(_ pixels: [UInt32], _ w: Int, _ h: Int, to url: URL, type: UTType, shrunk: Int = 1) {
    let info = CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
    var image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGBitmapInfo(rawValue: info), provider: CGDataProvider(data: Data(bytes: pixels, count: w * h * 4) as CFData)!,
                        decode: nil, shouldInterpolate: true, intent: .defaultIntent)!
    if shrunk > 1, let context = CGContext(data: nil, width: w / shrunk, height: h / shrunk, bitsPerComponent: 8, bytesPerRow: 0,
                                           space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: info) {
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: 0, y: 0, width: w / shrunk, height: h / shrunk))
        image = context.makeImage() ?? image
    }
    let destination = CGImageDestinationCreateWithURL(url as CFURL, type.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.9] as CFDictionary)
    CGImageDestinationFinalize(destination)
}
