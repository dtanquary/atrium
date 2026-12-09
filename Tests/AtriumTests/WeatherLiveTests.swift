import CryptoKit
import Metal
import SpriteKit
import Testing
import UniformTypeIdentifiers
@testable import Atrium

// Weather's skies from the live report (docs/weather/live.md): `./test.sh WeatherLive` runs these.

/// Weather at a pinned moment, so two builds' pictures can be compared on any day: the Sun, the Moon and the stars
/// are that moment's at the tests' place, 40° N 90° W.
private final class WeatherAt: WeatherScene {
    private let moment: Date
    init(size: CGSize, conditions: Conditions?, at moment: Date) {
        self.moment = moment
        super.init(size: size, conditions: conditions)
    }
    required init?(coder: NSCoder) { fatalError("not used") }
    override var now: Date { moment }
}

/// A report from `code=63,rain=0.5,temp=-3`: the names are short for `LiveWeather.Conditions`' own, in its units.
private func report(_ text: Substring) -> LiveWeather.Conditions? {
    guard !text.isEmpty else { return nil }
    var c = LiveWeather.Conditions()
    for pair in text.split(separator: ",").map({ $0.split(separator: "=") }) where pair.count == 2 {
        let v = Double(pair[1]) ?? 0
        switch pair[0] {
        case "code": c.code = Int(v)
        case "cover": c.cloudCover = v
        case "wind": c.wind = v
        case "gusts": c.gusts = v
        case "from": c.windFrom = v
        case "high": c.highCloud = v
        case "depth": c.snowDepth = v
        case "vis": c.visibility = v
        case "total": c.precipitationTotal = v
        case "rain": c.rain = v
        case "showers": c.showers = v
        case "snowfall": c.snowfall = v
        case "temp": c.temperature = v
        case "low": c.lowCloud = v
        case "mid": c.midCloud = v
        default: Issue.record("no such number in a report: \(pair[0])")
        }
    }
    return c
}

/// A report's low and middle cloud parse (a real reply for 40° N 90° W, 2026-12-08), and a reply without them, as
/// every reply is while the mostly cloudy sky isn't offered, still counts, with none.
@MainActor @Test func weatherLiveParsesCloudLayers() throws {
    let reply = #"{"latitude":39.989697,"longitude":-90.00073,"current":{"time":"2026-12-09T03:30","interval":900,"weather_code":0,"cloud_cover":2,"cloud_cover_high":0,"wind_speed_10m":11.3,"wind_direction_10m":215,"wind_gusts_10m":16.2,"snow_depth":0.00,"visibility":26000.00,"precipitation":0.00,"rain":0.00,"showers":0.00,"snowfall":0.00,"temperature_2m":0.8,"relative_humidity_2m":68,"dew_point_2m":-4.4,"cloud_cover_low":2,"cloud_cover_mid":0}}"#
    let report = try #require(LiveWeather.conditions(from: Data(reply.utf8)))
    #expect(report.lowCloud == 2 && report.midCloud == 0 && report.highCloud == 0 && report.visibility == 26000)
    let bare = #"{"current":{"weather_code":3,"cloud_cover":100,"wind_speed_10m":5}}"#
    let without = try #require(LiveWeather.conditions(from: Data(bare.utf8)))
    #expect(without.lowCloud == nil && without.midCloud == nil)
}

/// With the `unfinished` default unset nothing of these looks shows: Settings lists the rows it always has, none of
/// the looks is offered, and the report is asked for the fifteen numbers it always was.
@MainActor @Test func weatherLiveIsHiddenUnlessUnfinished() {
    let defaults = UserDefaults.standard, before = defaults.object(forKey: "unfinished")
    defer { defaults.set(before, forKey: "unfinished") }
    defaults.removeObject(forKey: "unfinished")
    #expect(WeatherScene.Unfinished.allCases.allSatisfy { !WeatherScene.offers($0) })
    let rows = WeatherScene.settings("weather") // afresh: `WeatherScene.knobs` is as the default stood when first read
    #expect(rows.map(\.key) == ["weather.lock", "weather.cloudSpeed", "weather.previewTime", "weather.previewHour",
                                 "weather.seasons", "weather.sunrise"])
    #expect(rows[0].range == 0...8)
    #expect(LiveWeather.asked == "weather_code,cloud_cover,cloud_cover_high,wind_speed_10m,wind_direction_10m,wind_gusts_10m,snow_depth,"
        + "visibility,precipitation,rain,showers,snowfall,temperature_2m,relative_humidity_2m,dew_point_2m")
    defaults.set(true, forKey: "unfinished")
    #expect(LiveWeather.asked.hasSuffix(",cloud_cover_low,cloud_cover_mid") && LiveWeather.asked.split(separator: ",").count == 17)
}

/// Renders Weather as each line of a file of looks asks, for judging a look and for proving that a change leaves the
/// rest alone: `WEATHER_LIVE_LOOKS=<file> SNAPSHOT_DIR=<dir> ./test.sh --filter weatherLiveLooks`. A line is
///
///     name; settings; report; moment; seconds; movie
///
/// `settings` are defaults as the render test takes them (`unfinished=1,weather.seed=3`), `report` the weather
/// (`code=63,cover=100,rain=0.5`; empty for what Settings picks, `weather.lock`), `moment` a local time at the tests'
/// place (`2026-12-08T12:00`), `seconds` how far in the picture is taken (4), and `movie` how many seconds of frames
/// follow it at 15 fps. Each look's picture is saved as a JPEG, and `looks.tsv` gets its name, the SHA-256 of its
/// pixels and what a frame cost, so two runs of the same file compare pixel for pixel by their hashes.
@MainActor @Test func weatherLiveLooks() throws {
    let env = ProcessInfo.processInfo.environment
    guard let file = env["WEATHER_LIVE_LOOKS"] else { return }
    let dir = URL(fileURLWithPath: env["SNAPSHOT_DIR"] ?? NSTemporaryDirectory() + "atrium-snapshots")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let device = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(device.makeCommandQueue())
    let size = CGSize(width: 1512, height: 982), (w, h) = (Int(size.width) * 2, Int(size.height) * 2)
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = .shared
    let texture = try #require(device.makeTexture(descriptor: descriptor))
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = texture
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].storeAction = .store
    let moments = ISO8601DateFormatter()
    var table = ""

    for line in try String(contentsOfFile: file, encoding: .utf8).split(separator: "\n") where !line.hasPrefix("#") {
        let parts = line.split(separator: ";", omittingEmptySubsequences: false).map { $0.trimmingCharacters(in: .whitespaces)[...] }
        guard parts.count >= 4, let moment = moments.date(from: parts[3] + ":00-06:00") else { Issue.record("not a look: \(line)"); continue }
        let name = String(parts[0]), seconds = parts.count > 4 ? Double(parts[4]) ?? 4 : 4, movie = parts.count > 5 ? Double(parts[5]) ?? 0 : 0
        let settings = parts[1].split(separator: ",").map { $0.split(separator: "=") }.filter { $0.count == 2 }
        for pair in settings { UserDefaults.standard.set(Double(pair[1]) ?? 0, forKey: String(pair[0])) }
        defer { for pair in settings { UserDefaults.standard.removeObject(forKey: String(pair[0])) } }

        let renderer = SKRenderer(device: device)
        renderer.scene = WeatherAt(size: size, conditions: report(parts[2]), at: moment)
        // As the render test runs a scene: every frame at 30 fps, the last 30 before the picture timed.
        let frames = Int(seconds * 30), clock = ProcessInfo.processInfo.systemUptime + 1
        WallpaperTime.restart()
        var cpu = 0.0, gpu = 0.0
        for frame in 0...frames + Int(movie * 30) {
            let start = CFAbsoluteTimeGetCurrent()
            WallpaperTime.set(clock + Double(frame) / 30)
            renderer.update(atTime: clock + Double(frame) / 30)
            let buffer = try #require(queue.makeCommandBuffer())
            renderer.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: buffer, renderPassDescriptor: pass)
            buffer.commit()
            buffer.waitUntilCompleted()
            if frame > frames - 30, frame <= frames {
                gpu += buffer.gpuEndTime - buffer.gpuStartTime
                cpu += CFAbsoluteTimeGetCurrent() - start - (buffer.gpuEndTime - buffer.gpuStartTime)
            }
            guard frame == frames || (frame > frames && (frame - frames) % 2 == 0) else { continue }
            var pixels = [UInt32](repeating: 0, count: w * h)
            texture.getBytes(&pixels, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
            let data = Data(bytes: pixels, count: w * h * 4)
            let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                                space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                                provider: CGDataProvider(data: data as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
            let still = frame == frames
            let url = dir.appendingPathComponent(still ? "\(name).jpg" : String(format: "%@-%03d.jpg", name, (frame - frames) / 2))
            let destination = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
            CGImageDestinationAddImage(destination, image, [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
            CGImageDestinationFinalize(destination)
            guard still else { continue }
            #expect(Set(stride(from: 0, to: pixels.count, by: 997).map { pixels[$0] }).count > 20, "\(name) rendered as a flat image")
            let hash = SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
            table += String(format: "%@\t%@\t%.2f\t%.2f\n", name, hash, cpu / 30 * 1000, gpu / 30 * 1000)
            print(String(format: "%@: cpu≈%.2f ms, gpu %.2f ms per frame", name, cpu / 30 * 1000, gpu / 30 * 1000))
        }
    }
    try table.write(to: dir.appendingPathComponent("looks.tsv"), atomically: true, encoding: .utf8)
}
