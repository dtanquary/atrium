import Metal
import SpriteKit
import Synchronization
import Testing
import UniformTypeIdentifiers
@testable import Atrium

/// A view that isn't drawing (covered, locked, asleep) can't run a crossfade, which would leave the old scene in
/// place for the lock screen's still.
@MainActor @Test func coveredViewSwitchesSceneWithoutFading() {
    let view = WallpaperView(frame: CGRect(x: 0, y: 0, width: 64, height: 64))
    let old = SKScene(size: view.frame.size), new = SKScene(size: view.frame.size)
    view.presentScene(old)
    view.presentScene(new, transition: .crossFade(withDuration: 0.8))
    #expect(view.scene === new)
}

/// A view that has stopped drawing though it should be running gives way to a fresh one showing the wallpaper
/// built afresh, display link and all, held to the same battery cap.
@MainActor @Test func stoppedViewIsReplaced() {
    let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 64, height: 64), styleMask: .borderless, backing: .buffered, defer: false)
    let view = WallpaperView()
    window.contentView = view
    view.presentScene(SKScene(size: window.frame.size))
    view.isPaused = false
    view.lastDrawn = Date(timeIntervalSinceNow: -10)
    view.batteryRate = 20
    let fresh = SKScene(size: window.frame.size)
    view.watch { _ in fresh }
    #expect(window.contentView !== view)
    #expect((window.contentView as? WallpaperView)?.scene === fresh)
    #expect((window.contentView as? WallpaperView)?.batteryRate == 20)
}

/// The menu's Pause holds a view still whatever frame rate Settings → Power gives it, and Resume lets it run again.
@MainActor @Test func pauseFreezesTheWallpaper() {
    let defaults = UserDefaults.standard
    defer { WallpaperView.paused = false; Power.knobs.forEach { defaults.removeObject(forKey: $0.key) } }
    Power.knobs.forEach { defaults.set(3.0, forKey: $0.key) } // 60 fps on any power, so only Pause can freeze it
    let view = WallpaperView()
    WallpaperView.paused = true
    applyPowerState(to: [view])
    #expect(view.frozen)
    WallpaperView.paused = false
    applyPowerState(to: [view])
    #expect(!view.frozen)
}

/// While the displays sleep (Power Nap's dark wakes too) nothing draws and nothing is replaced; and a fresh view that
/// hasn't drawn yet is given longer than the one before it, so a state that draws nothing can't rebuild every 5 s.
@MainActor @Test func stoppedViewWaitsWhileScreensSleep() throws {
    let window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 64, height: 64), styleMask: .borderless, backing: .buffered, defer: false)
    let view = WallpaperView()
    window.contentView = view
    view.isPaused = false
    view.lastDrawn = Date(timeIntervalSinceNow: -60)
    WallpaperView.screensAsleep = true
    view.watch { SKScene(size: $0) }
    WallpaperView.screensAsleep = false
    #expect(window.contentView === view)
    view.watch { SKScene(size: $0) }
    let fresh = try #require(window.contentView as? WallpaperView)
    fresh.isPaused = false
    fresh.lastDrawn = Date(timeIntervalSinceNow: -6)
    fresh.watch { SKScene(size: $0) }
    #expect(window.contentView === fresh)
}

/// A view still paused in a window that's on show, its not drawing never judged since `watch` skips paused views,
/// is set going by the watchdog: a pause can outlast its cause if the occlusion change that ends it is missed.
@MainActor @Test func stalePauseEnds() {
    final class ShownWindow: NSWindow { override var occlusionState: NSWindow.OcclusionState { .visible } }
    let window = ShownWindow(contentRect: CGRect(x: 0, y: 0, width: 64, height: 64), styleMask: .borderless, backing: .buffered, defer: false)
    let view = WallpaperView()
    window.contentView = view
    view.isPaused = true
    view.lastDrawn = Date(timeIntervalSinceNow: -60)
    view.watch { SKScene(size: $0) }
    #expect(!view.isPaused && window.contentView === view) // running again, and given its time to draw before it's judged
}

/// Renders every wallpaper offscreen at Retina size, saves a PNG to look at, and prints what a frame costs.
/// Fails if a scene comes out as one flat colour (e.g. a shader that didn't compile).
///
///     swift test                                                  # all scenes → $TMPDIR/atrium-snapshots
///     SNAPSHOT_SCENE="Night Sky" SNAPSHOT_SECONDS=20 swift test   # one scene, further into its animation
///     SNAPSHOT_DEFAULTS="gradient.ribbons=1,gradient.previewTime=1" swift test  # with Settings values
///     SNAPSHOT_APPEARANCE=light swift test                                      # in Light Mode
///     SNAPSHOT_SCENE="Fish Tank" SNAPSHOT_MOVIE=6 swift test    # then 6 s of frames at 15 fps, for a GIF
///     SNAPSHOT_MOVIE_FPS=30 …                                    # or at 30 fps, for the website's video
///
/// Only sceneDidLoad/init content shows up here: SKRenderer never calls didMove(to:).
@MainActor @Test func everySceneRenders() throws {
    let env = ProcessInfo.processInfo.environment
    let dir = URL(fileURLWithPath: env["SNAPSHOT_DIR"] ?? NSTemporaryDirectory() + "atrium-snapshots")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let seconds = Double(env["SNAPSHOT_SECONDS"] ?? "") ?? 4
    if let look = env["SNAPSHOT_APPEARANCE"] { NSApplication.shared.appearance = NSAppearance(named: look == "light" ? .aqua : .darkAqua) }
    let settings = (env["SNAPSHOT_DEFAULTS"] ?? "").split(separator: ",").map { $0.split(separator: "=") }
    for pair in settings where pair.count == 2 {
        UserDefaults.standard.set(Double(pair[1]).map { $0 as Any } ?? String(pair[1]), forKey: String(pair[0])) // numbers or names
    }
    defer { for pair in settings { UserDefaults.standard.removeObject(forKey: String(pair[0])) } }

    let device = try #require(MTLCreateSystemDefaultDevice())
    let queue = try #require(device.makeCommandQueue())
    let size = CGSize(width: 1512, height: 982) // 14" MacBook Pro, in points
    let (w, h) = (Int(size.width) * 2, Int(size.height) * 2)
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = .shared

    for wallpaper in allScenes where env["SNAPSHOT_SCENE"].map({ $0 == wallpaper.name }) ?? true {
        let name = wallpaper.name
        let renderer = SKRenderer(device: device)
        renderer.scene = wallpaper.make(size)
        let texture = try #require(device.makeTexture(descriptor: descriptor))
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store

        // Run every frame at 30 fps so actions and emitters advance normally; time the last 30.
        // SKRenderer's first update runs on the system clock, so frame times must start after it or every later
        // update counts as the past and update(_:) barely runs.
        let frames = Int(seconds * 30), clock = ProcessInfo.processInfo.systemUptime + 1
        WallpaperTime.restart() // shaders' u_now counts from each scene's first frame, as it would on the desktop
        let movie = Int((Double(env["SNAPSHOT_MOVIE"] ?? "") ?? 0) * 30)
        let every = env["SNAPSHOT_MOVIE_FPS"] == "30" ? 1 : 2 // save every frame, or every other one for 15 fps
        let writes = DispatchGroup()
        var cpu = 0.0, gpu = 0.0
        for frame in 0...frames + movie {
            // Movie frames run in real time, so anything on the wall clock (the time of day) keeps pace with the scene.
            while frame > frames, ProcessInfo.processInfo.systemUptime < clock + Double(frame) / 30 { Thread.sleep(forTimeInterval: 0.002) }
            let start = CFAbsoluteTimeGetCurrent()
            WallpaperTime.set(clock + Double(frame) / 30)
            renderer.update(atTime: clock + Double(frame) / 30)
            let buffer = try #require(queue.makeCommandBuffer())
            renderer.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: buffer, renderPassDescriptor: pass)
            buffer.commit()
            buffer.waitUntilCompleted()
            if frame > frames, frame % every == 0 {
                let pixels = read(texture, w, h), url = dir.appendingPathComponent(String(format: "%@-%03d.png", name, (frame - frames) / every))
                DispatchQueue.global().async(group: writes) { save(pixels, w, h, to: url) }
            }
            if frame > frames - 30, frame <= frames {
                let gpuTime = buffer.gpuEndTime - buffer.gpuStartTime
                gpu += gpuTime
                cpu += CFAbsoluteTimeGetCurrent() - start - gpuTime
            }
        }

        writes.wait()
        let pixels = read(texture, w, h)
        let colours = Set(stride(from: 0, to: pixels.count, by: 997).map { pixels[$0] })
        #expect(colours.count > 20, "\(name) rendered as a flat image")

        let url = dir.appendingPathComponent("\(name).png")
        save(pixels, w, h, to: url)

        print(String(format: "%@: cpu≈%.2f ms, gpu %.2f ms per frame → %@", name, cpu / 30 * 1000, gpu / 30 * 1000, url.path))
    }
}

private func read(_ texture: MTLTexture, _ w: Int, _ h: Int) -> [UInt32] {
    var pixels = [UInt32](repeating: 0, count: w * h)
    texture.getBytes(&pixels, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
    return pixels
}

private func save(_ pixels: [UInt32], _ w: Int, _ h: Int, to url: URL) {
    let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                        space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue),
                        provider: CGDataProvider(data: Data(bytes: pixels, count: w * h * 4) as CFData)!,
                        decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    let destination = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)!
    CGImageDestinationAddImage(destination, image, nil)
    CGImageDestinationFinalize(destination)
}

/// Picking another lighting in Settings hands the view a new tank lit that way, once the changes settle (a dragged
/// slider makes many), and the one fading out doesn't present another on the next change.
@MainActor @Test func fishTankFollowsLightingSetting() async throws {
    let view = WallpaperView(frame: CGRect(x: 0, y: 0, width: 320, height: 200))
    let before = UserDefaults.standard.object(forKey: "tank.look")
    defer { UserDefaults.standard.set(before, forKey: "tank.look") }
    UserDefaults.standard.set(0.0, forKey: "tank.look")
    let first = FishTank(size: view.frame.size)
    view.presentScene(first)
    UserDefaults.standard.set(1.0, forKey: "tank.look")
    UserDefaults.standard.set(2.0, forKey: "tank.look")
    #expect(view.scene === first)
    // Other tests hold the main actor for seconds at a time, so give the handover as long as it takes.
    for _ in 0..<100 where view.scene === first { try await Task.sleep(for: .seconds(0.1)) }
    #expect(view.scene !== first && view.scene is FishTank)
    let second = view.scene
    NotificationCenter.default.post(name: UserDefaults.didChangeNotification, object: nil)
    try await Task.sleep(for: .seconds(0.6))
    #expect(view.scene === second)
}

/// The lights-out span runs from the off hour to the on hour, across midnight if need be; the same hour twice is never.
@MainActor @Test func fishTankLightsOutSpan() {
    #expect(FishTank.lightsOut(at: 23, off: 22, on: 8) && FishTank.lightsOut(at: 3.5, off: 22, on: 8))
    #expect(!FishTank.lightsOut(at: 8, off: 22, on: 8) && !FishTank.lightsOut(at: 12, off: 22, on: 8))
    #expect(FishTank.lightsOut(at: 2, off: 1, on: 6) && !FishTank.lightsOut(at: 0.5, off: 1, on: 6))
    #expect(!FishTank.lightsOut(at: 9, off: 9, on: 9))
}

/// Full Speed on Battery shows on only once it's been set, so turning mains power down doesn't show it stuck on.
@MainActor @Test func fullSpeedOnBatteryOnlyOnceSet() {
    let defaults = UserDefaults.standard
    defer { Power.knobs.forEach { defaults.removeObject(forKey: $0.key) } }
    defaults.removeObject(forKey: Power.battery.key)
    defaults.set(2.0, forKey: Power.plugged.key)
    #expect(!Power.fullSpeedOnBattery)
    defaults.set(2.0, forKey: Power.battery.key)
    #expect(Power.fullSpeedOnBattery)
}

/// Settings → Power's standard picks run 60 fps plugged in, 30 on battery and freeze in Low Power Mode. 120 fps runs
/// only with a display that goes above 60 Hz, and a pick stored past the menu's end (120 kept from a ProMotion
/// display, or a `defaults write`) runs at the fastest the menu offers rather than crashing.
@MainActor @Test func powerPicksToFrameRates() {
    func fps(_ pick: Double, fast: Bool = false) -> Int { Power.fps(pick: pick, plugged: 3, fast: fast, cap: nil, heat: .nominal) }
    #expect(fps(Power.plugged.standard) == 60)
    #expect(fps(Power.battery.standard) == 30)
    #expect(fps(Power.lowPower.standard) == 0)
    #expect(fps(Power.plugged.standard, fast: true) == 60)
    #expect(fps(4, fast: true) == 120)
    #expect(fps(4) == 60)
    #expect(fps(9, fast: true) == 120 && fps(-1, fast: true) == 0)
    #expect(Power.plugged.range.upperBound == (Power.fastDisplay ? 4 : 3))
}

/// A wallpaper's battery cap holds it down only while it runs slower than on mains power: on battery or in Low Power
/// Mode, not plugged in nor with Full Speed on Battery (battery at mains power's pick); and it never unfreezes.
@MainActor @Test func batteryCapOnlyBelowMainsPower() {
    func fps(_ pick: Double, _ plugged: Double, fast: Bool = false, cap: Int) -> Int {
        Power.fps(pick: pick, plugged: plugged, fast: fast, cap: cap, heat: .nominal)
    }
    #expect(fps(2, 3, cap: 15) == 15) // battery, 30 → 15
    // a scene's own ceiling holds on any power, mains too, and with Full Speed on Battery; it never raises or unfreezes
    func held(_ pick: Double, _ plugged: Double, fast: Bool = false, cap: Int? = nil, to ceiling: Int) -> Int {
        Power.fps(pick: pick, plugged: plugged, fast: fast, cap: cap, ceiling: ceiling, heat: .nominal)
    }
    #expect(held(3, 3, to: 30) == 30 && held(4, 4, fast: true, to: 30) == 30 && held(2, 2, to: 10) == 10 && held(2, 3, cap: 20, to: 30) == 20)
    #expect(held(1, 3, to: 30) == 15 && held(0, 3, to: 30) == 0 && Power.fps(pick: 3, plugged: 3, fast: false, cap: nil, ceiling: nil, heat: .nominal) == 60)
    #expect(fps(2, 3, cap: 45) == 30) // a cap never raises
    #expect(fps(3, 3, cap: 15) == 60) // plugged in, or Full Speed on Battery
    #expect(fps(4, 4, fast: true, cap: 15) == 120)
    #expect(fps(3, 4, fast: true, cap: 30) == 30) // 60 on battery below 120 plugged in
    #expect(fps(4, 4, cap: 30) == 60) // a stale 120 on both is the same rate
    #expect(fps(0, 3, cap: 15) == 0) // Low Power Mode's Freeze stays frozen
}

/// A hot Mac runs at 30 fps at most while macOS calls its heat serious, and 15 at critical, on any power, after any
/// battery cap; heat never raises a rate or unfreezes.
@MainActor @Test func heatCapsTheFrameRate() {
    #expect(Power.fps(pick: 4, plugged: 4, fast: true, cap: nil, heat: .fair) == 120)
    #expect(Power.fps(pick: 4, plugged: 4, fast: true, cap: nil, heat: .serious) == 30)
    #expect(Power.fps(pick: 3, plugged: 3, fast: false, cap: nil, heat: .critical) == 15)
    #expect(Power.fps(pick: 1, plugged: 3, fast: false, cap: nil, heat: .serious) == 15)
    #expect(Power.fps(pick: 2, plugged: 3, fast: false, cap: 20, heat: .serious) == 20)
    #expect(Power.fps(pick: 0, plugged: 3, fast: false, cap: nil, heat: .critical) == 0)
}

/// Held on a world seen only from the ground, with Views from the surface off, Space Tour still shows it
/// rather than nothing.
@MainActor @Test func tourHeldOnGroundOnlyWorldShowsIt() {
    let defaults = UserDefaults.standard
    defer { ["solar.tour", "solar.body", "solar.surface", "solar.seen", "solar.recent"].forEach(defaults.removeObject) }
    defaults.set(1.0, forKey: "solar.tour")
    defaults.set("Eros", forKey: "solar.body")
    defaults.set(0.0, forKey: "solar.surface")
    #expect(Tour.next(after: nil)?.group == "Eros")
}

/// Space Tour's Show keeps to the photos it's set to, shows both with Everything, and ignores a world held for the
/// Solar System while it's at Everything.
@MainActor @Test func spaceTourKeepsToShow() {
    let defaults = UserDefaults.standard
    defer { ["solar.tour", "solar.body", "solar.seen", "solar.recent", "deep.seen", "deep.recent"].forEach(defaults.removeObject) }
    func sets(_ pick: Double) -> Set<String> {
        defaults.set(pick, forKey: "solar.tour")
        return Set((0..<60).compactMap { _ in Tour.next(after: nil).map { Tour.of($0).prefix } })
    }
    defaults.set("Saturn", forKey: "solar.body")
    #expect(sets(0) == ["solar", "deep"])
    #expect(sets(1) == ["solar"])
    #expect(sets(2) == ["deep"])
    defaults.set(0.0, forKey: "solar.tour")
    #expect(!(0..<30).allSatisfy { _ in Tour.next(after: nil)?.body == "Saturn" })
}

/// Knob values are cached for scenes that read them every frame, but a change shows at once, to a scene's own
/// handler for the change too.
@MainActor @Test func knobValueFollowsChanges() {
    let knob = Knob(key: "test.knob", label: "", range: 0...1, standard: 0.25), defaults = UserDefaults.standard
    defer { defaults.removeObject(forKey: knob.key) }
    #expect(knob.value == 0.25)
    let seen = Mutex<Double?>(nil)
    let token = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: nil) { _ in
        seen.withLock { $0 = knob.value }
    }
    defer { NotificationCenter.default.removeObserver(token) }
    defaults.set(0.75, forKey: knob.key)
    #expect(knob.value == 0.75)
    #expect(seen.withLock { $0 } == 0.75)
    defaults.set(5.0, forKey: knob.key) // kept to its range, as a menu's pick indexes an array
    #expect(knob.value == 1)
    defaults.removeObject(forKey: knob.key)
    #expect(knob.value == 0.25)
}
