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

/// Pixel City lays itself out again when Settings picks another city: every one must build, and going back to the
/// first must leave nothing of the others behind.
@MainActor @Test func pixelCitySwitchesCity() {
    defer { UserDefaults.standard.removeObject(forKey: "city.place") }
    let scene = pixelCity(size: CGSize(width: 800, height: 500))
    let nodes = (Array(0...Int(PixelCity.knobs[0].range.upperBound)) + [0]).map { view in
        UserDefaults.standard.set(Double(view), forKey: "city.place") // posts the change the scene listens for
        return scene.children[0].children.count
    }
    #expect(nodes.allSatisfy { $0 > 10 } && nodes.last == nodes.first)
}

/// Pixel City's clouds drift in three rows at three paces, and each is solid from its foot to its top in every
/// column: no sky shows through a hole in one, whatever the humps it was heaped from.
@MainActor @Test func pixelCityCloudsAreSolid() throws {
    let looks = PixelCity(size: CGSize(width: 1512, height: 982), spaceport: true).cloudLooks
    #expect(looks.count == 11 && Set(looks.map(\.speed)).count == 3)
    for look in looks {
        let picture = try #require(look.picture), (w, h) = (picture.width, picture.height)
        var rgba = [UInt8](repeating: 0, count: w * h * 4)
        let context = try #require(CGContext(data: &rgba, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                             space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(picture, in: CGRect(x: 0, y: 0, width: w, height: h))
        for x in 0..<w {
            let solid = (0..<h).map { rgba[($0 * w + x) * 4 + 3] > 0 }
            if let top = solid.firstIndex(of: true), let foot = solid.lastIndex(of: true) { #expect(!solid[top...foot].contains(false)) }
        }
    }
}

/// Pixel City's Moon is lit on the side the Sun is on: a waxing Moon on the right of an evening looking south, on the
/// left of an evening looking north from the southern hemisphere, and a waning one on the left of a morning.
@MainActor @Test func pixelCityMoonFacesTheSun() {
    #expect(PixelCity.litOnRight(sun: 250, moon: 180))
    #expect(!PixelCity.litOnRight(sun: 290, moon: 10))
    #expect(!PixelCity.litOnRight(sun: 110, moon: 200))
}

/// The Waterfront's walkers follow the hour's traffic: all ten out at the morning rush and one at most in the small
/// hours, and as some walk off the end of the street others come on, so the pavement never empties at the rush.
@MainActor @Test func pixelCityWalkersFollowTheHour() {
    let defaults = UserDefaults.standard
    defer { ["city.place", "city.previewTime", "city.previewHour"].forEach(defaults.removeObject) }
    defaults.set(0.0, forKey: "city.place")
    defaults.set(1.0, forKey: "city.previewTime")
    for (hour, most, least) in [(8.5, 10, 6), (3.5, 1, 0)] {
        defaults.set(hour, forKey: "city.previewHour")
        let scene = PixelCity(size: CGSize(width: 400, height: 250)) // a street 200 pixels long
        var counts: [Int] = []
        for frame in 0...1500 { // two and a half minutes at ten frames a second, long enough to cross it
            scene.update(Double(frame) / 10)
            if frame > 0 { counts.append(scene.walkersOut) }
        }
        #expect(counts.max() == most && counts.min()! >= least)
    }
}

/// Pixel City's automatic move goes to a different city every time and saves it, so Settings and every display
/// follow; in a view, it hands over to a new scene of that city.
@MainActor @Test func pixelCityMovesOn() {
    defer { UserDefaults.standard.removeObject(forKey: "city.place") }
    let view = WallpaperView(frame: CGRect(x: 0, y: 0, width: 400, height: 250))
    view.presentScene(PixelCity(size: view.frame.size))
    for _ in 0..<12 {
        let before = PixelCity.knobs[0].value, scene = view.scene as? PixelCity
        scene?.moveOn()
        #expect(PixelCity.knobs[0].value != before && view.scene !== scene && view.scene is PixelCity)
    }
}

/// With the automatic move on, Pixel City comes back as another city if the wait ran out while it was off the desktop
/// (the app's own Shuffle builds it afresh each time), and as the same one if it didn't.
@MainActor @Test func pixelCityMovesWhileAway() {
    defer { for key in ["city.place", "city.shuffle", "city.movedAt"] { UserDefaults.standard.removeObject(forKey: key) } }
    UserDefaults.standard.set(1.0, forKey: "city.shuffle")
    UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: "city.movedAt")
    let before = PixelCity.knobs[0].value
    _ = PixelCity(size: CGSize(width: 400, height: 250))
    #expect(PixelCity.knobs[0].value == before)
    UserDefaults.standard.set(Date().timeIntervalSince1970 - 3600, forKey: "city.movedAt")
    _ = PixelCity(size: CGSize(width: 400, height: 250))
    #expect(PixelCity.knobs[0].value != before)
}

/// Pixel City's Airport keeps its aircraft going round: over twenty minutes of a day's flying there are landings and
/// take-offs, and never two aircraft on the runway at once.
@MainActor @Test func pixelCityAirportKeepsMoving() throws {
    guard case .choice(let cities) = PixelCity.knobs[0].format else { return }
    let settings = ["city.place": Double(try #require(cities.firstIndex(of: "Airport"))), "city.previewTime": 1, "city.previewHour": 12, "city.wind": 0]
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500))
    var crowded = false
    for step in 0..<12_000 { // a tenth of a second at a time
        scene.update(Double(step) / 10)
        crowded = crowded || scene.runwayCount > 1
    }
    #expect(scene.movements >= 8 && !crowded, "\(scene.movements) landings and take-offs")
}

/// Pixel Spaceport keeps going round: over twenty minutes at twice its usual pace there are lift-offs and
/// landings, and no booster is sent back to a landing zone the last one is still standing on. Its layer is painted
/// every two seconds, not every step: its smoke is slow to paint in a debug build.
@MainActor @Test func pixelSpaceportKeepsLaunching() throws {
    let settings: [String: Double] = ["spaceport.previewTime": 1, "spaceport.previewHour": 12, "spaceport.launches": 2]
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    var shared = false, flown = Set<String>()
    for step in 0..<12_000 { // a tenth of a second at a time
        scene.update(Double(step) / 10)
        if step % 20 == 0 { scene.didFinishUpdate() }
        shared = shared || scene.zoneShared
        flown.insert(scene.rocketName)
    }
    #expect(scene.movements >= 8 && !shared && flown.count >= 4, "\(scene.movements) lift-offs and landings, of \(flown.sorted())")
}

/// The Spaceport flies only the rockets Settings has switched on: with every switch off but one, that one every time.
@MainActor @Test func pixelSpaceportFliesTheRocketsPicked() throws {
    var settings: [String: Double] = ["spaceport.launches": 3]
    for knob in PixelCity.spaceportKnobs where knob.key.hasPrefix("spaceport.rocket.") { settings[knob.key] = knob.key == "spaceport.rocket.saturn" ? 1 : 0 }
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    var flown = Set<String>()
    for step in 0..<6_000 {
        scene.update(Double(step) / 10)
        flown.insert(scene.rocketName)
    }
    #expect(flown == ["SATURN V"] && scene.movements >= 3, "\(scene.movements) lift-offs, of \(flown.sorted())")
}

/// A rocket with strap-on boosters sheds them near the top of the picture, and a minute after its lift-off the only
/// movement is still that lift-off: none has come back to land (a Falcon Heavy's are still on their way).
@MainActor @Test(arguments: ["sls", "shuttle", "ariane", "soyuz", "longmarch", "h3", "lvm3", "heavy", "vulcan", "ariane6"]) func pixelSpaceportShedsTheBoosters(of rocket: String) throws {
    var settings: [String: Double] = ["spaceport.launches": 3]
    for knob in PixelCity.spaceportKnobs where knob.key.hasPrefix("spaceport.rocket.") { settings[knob.key] = knob.key == "spaceport.rocket.\(rocket)" ? 1 : 0 }
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    var step = 0, liftoff: Int?
    while liftoff == nil, step < 3_000 {
        scene.update(Double(step) / 10)
        if scene.movements == 1 { liftoff = step }
        step += 1
    }
    let since = try #require(liftoff)
    for step in since..<(since + 600) {
        scene.update(Double(step) / 10)
        if step == since + 150 { #expect(scene.shedding, "\(rocket)'s boosters haven't fallen away 15 seconds in") } // they fall away 14 seconds in, at a Falcon's pace
    }
    #expect(!scene.shedding && scene.movements == 1, "\(scene.movements) movements a minute after \(rocket)'s lift-off")
}

/// Each rocket's flames burn what its engines do: five seconds after lift-off a kerosene rocket burns one flame,
/// Starship methane, SLS its hydrogen core between two solid boosters, Long March 5 between two kerosene ones, and
/// LVM3 only its two solids, its core lighting before they fall away.
@MainActor @Test(arguments: [("falcon9", 5, "kerosene"), ("starship", 5, "methane"), ("sls", 5, "hydrogen solid solid"),
                             ("longmarch", 5, "hydrogen kerosene kerosene"), ("lvm3", 5, "solid solid"), ("lvm3", 12.5, "hypergolic solid solid")])
func pixelSpaceportBurnsEachRocketsFuel(of rocket: String, at seconds: Double, burning: String) throws {
    var settings: [String: Double] = [:]
    for knob in PixelCity.spaceportKnobs where knob.key.hasPrefix("spaceport.rocket.") { settings[knob.key] = knob.key == "spaceport.rocket.\(rocket)" ? 1 : 0 }
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    var step = 0, liftoff: Int?
    while liftoff == nil, step < 3_000 {
        scene.update(Double(step) / 10)
        if scene.movements == 1 { liftoff = step }
        step += 1
    }
    let since = try #require(liftoff)
    for step in since...(since + Int(seconds * 10)) { scene.update(Double(step) / 10) }
    #expect(scene.burning.joined(separator: " ") == burning)
}

/// The Spaceport's bank comes alive: its crowd cheers in the 20 seconds after a lift-off and at no other time, and
/// by day a line of pelicans crosses the lagoon within ten minutes.
@MainActor @Test func pixelSpaceportBankComesAlive() throws {
    let settings: [String: Double] = ["spaceport.previewTime": 1, "spaceport.previewHour": 12, "spaceport.launches": 3]
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    var cheered = false, outOfTurn: [String] = [], pelicans = false
    for step in 0..<6_000 {
        scene.update(Double(step) / 10)
        let (cheering, flying) = scene.bankLife, board = scene.boardSays.0
        if cheering, !board.hasPrefix("T+00:") || Int(board.suffix(2)) ?? 99 > 20 { outOfTurn.append(board) }
        (cheered, pelicans) = (cheered || cheering, pelicans || flying)
    }
    #expect(cheered && outOfTurn.isEmpty && pelicans, "cheered \(cheered), out of turn at \(outOfTurn.prefix(3)), pelicans \(pelicans)")
}

/// Starship has a pad of its own at the Spaceport: with only it switched on, it lifts off, its booster and then its
/// ship come back to the tower's arms again and again, and nothing else is ever on the pad.
@MainActor @Test func pixelSpaceportCatchesStarship() throws {
    var settings: [String: Double] = ["spaceport.launches": 3]
    for knob in PixelCity.spaceportKnobs where knob.key.hasPrefix("spaceport.rocket.") { settings[knob.key] = knob.key == "spaceport.rocket.starship" ? 1 : 0 }
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    var flown = Set<String>(), ships = 0, held = false
    for step in 0..<7_200 {
        scene.update(Double(step) / 10)
        if step % 20 == 0 { scene.didFinishUpdate() }
        flown.insert(scene.rocketName)
        if scene.shipCaught, !held { ships += 1 }
        held = scene.shipCaught
    }
    #expect(flown == ["STARSHIP"] && scene.movements >= 4 && ships >= 2, "\(scene.movements) lift-offs and catches, \(ships) of them ships, of \(flown.sorted())")
}

/// New Glenn's booster comes back to a landing zone like a Falcon's: with only it switched on, it lifts off and
/// lands again and again, and nothing else is ever on the pad.
@MainActor @Test func pixelSpaceportLandsNewGlenn() throws {
    var settings: [String: Double] = ["spaceport.launches": 3]
    for knob in PixelCity.spaceportKnobs where knob.key.hasPrefix("spaceport.rocket.") { settings[knob.key] = knob.key == "spaceport.rocket.newglenn" ? 1 : 0 }
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    var flown = Set<String>()
    for step in 0..<7_200 {
        scene.update(Double(step) / 10)
        if step % 20 == 0 { scene.didFinishUpdate() }
        flown.insert(scene.rocketName)
    }
    #expect(flown == ["N GLENN"] && scene.movements >= 4, "\(scene.movements) lift-offs and landings, of \(flown.sorted())")
}

/// The Shuttle's orbiter comes home to the Spaceport's runway after each of its flights: with only the Shuttle
/// switched on, seven and a half minutes at the Spaceport's busiest see three lift-offs and two landings.
@MainActor @Test func pixelSpaceportBringsTheOrbiterHome() throws {
    var settings: [String: Double] = ["spaceport.launches": 3]
    for knob in PixelCity.spaceportKnobs where knob.key.hasPrefix("spaceport.rocket.") { settings[knob.key] = knob.key == "spaceport.rocket.shuttle" ? 1 : 0 }
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    for step in 0..<4_500 {
        scene.update(Double(step) / 10)
        if step % 20 == 0 { scene.didFinishUpdate() }
    }
    #expect(scene.rocketName == "SHUTTLE" && scene.movements >= 5, "\(scene.movements) lift-offs and landings")
}

/// With Follow real launches on and a real Falcon 9 due in four minutes, the pad is cleared for it as soon as the
/// Saturn V's round is done (the only rocket switched on, so the Falcon can only be the real one): it lifts off within
/// two seconds of the real T−0 by the schedule's clock, and the board says LIVE on the way.
@MainActor @Test func pixelSpaceportFollowsARealLaunch() throws {
    var settings: [String: Double] = ["spaceport.launches": 3, "spaceport.live": 1]
    for knob in PixelCity.spaceportKnobs where knob.key.hasPrefix("spaceport.rocket.") { settings[knob.key] = knob.key == "spaceport.rocket.saturn" ? 1 : 0 }
    defer { settings.keys.forEach(UserDefaults.standard.removeObject); LaunchSchedule.now = { Date() }; LaunchSchedule.shared.set([]) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let start = Date(), net = start + 240
    var now = start
    LaunchSchedule.now = { now }
    LaunchSchedule.shared.set([.init(rocket: "Falcon 9 Block 5", mission: "Starlink Group 15-25", net: net, status: .go)], at: start)
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    var liftoff: Date?, moved = 0, said = Set<String>()
    for step in 0..<3_000 { // five minutes, a tenth of a second at a time
        now = start + Double(step) / 10
        scene.update(Double(step) / 10)
        if scene.rocketName == "FALCON 9" { said.insert(scene.boardSays.1) }
        if scene.movements > moved { moved = scene.movements; if liftoff == nil, scene.rocketName == "FALCON 9" { liftoff = now } }
    }
    let at = try #require(liftoff, "no Falcon 9 lifted off; the board said \(said)")
    #expect(abs(at.timeIntervalSince(net)) < 2 && said.contains("LIVE") && said.contains("FALCON 9"), "lifted off \(at.timeIntervalSince(net)) s from T−0; the board said \(said)")
}

/// Each display runs its own Spaceport, and so does the copy behind Settings. On every one of them, rockets that
/// come back and rockets that fly once still take turns: none is dealt all of one kind.
@MainActor @Test func pixelSpaceportTakesTurnsOnEveryDisplay() throws {
    let settings: [String: Double] = ["spaceport.launches": 3]
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scenes = [PixelCity(size: CGSize(width: 800, height: 500), spaceport: true), PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)]
    var flown: [[String]] = [[], []]
    for step in 0..<9_000 {
        for (i, scene) in scenes.enumerated() {
            scene.update(Double(step) / 10)
            if flown[i].last != scene.rocketName { flown[i].append(scene.rocketName) }
        }
    }
    let back = ["FALCON 9", "F HEAVY", "STARSHIP", "N GLENN"]
    for names in flown {
        #expect(names.count >= 4 && zip(names, names.dropFirst()).allSatisfy { back.contains($0) != back.contains($1) }, "\(names)")
    }
}

/// Every Dappled Light surface finds its scans, and its albedo isn't the blank stand-in for a missing one.
@MainActor @Test func dappledLightSurfacesLoad() {
    for surface in DappledLight.surfaces {
        let maps = [surface.albedo, surface.relief + "-nx", surface.relief + "-ny"] + (surface.depth > 0 ? [surface.relief + "-height"] : [])
        for map in maps { #expect(FileManager.default.fileExists(atPath: resource("dappled-\(map).heic").path), "\(surface.name): \(map)") }
        let mean = DappledLight.textures(surface).mean
        #expect(mean > 0.05 && abs(mean - 0.216) > 0.01, "\(surface.name): mean albedo \(mean)") // 0.216 is all 128s
    }
}

/// Dappled Light's canopy carries its clumps in alpha, spread over most of 0…1, for the crown's gaps to gather in: lost
/// (a texture made through a CGImage drops alpha), every gap would be as likely anywhere, a field of polka dots again.
@MainActor @Test func dappledLightCanopyClumps() throws {
    let image = DappledLight.canopy.cgImage()
    let (w, h) = (image.width, image.height)
    var bytes = [UInt8](repeating: 0, count: w * h * 4)
    let context = try #require(CGContext(data: &bytes, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                                         space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
    context.setBlendMode(.copy)
    context.draw(image, in: CGRect(x: 0, y: 0, width: w, height: h))
    let alpha = stride(from: 3, to: bytes.count, by: 4 * 97).map { bytes[$0] }.sorted()
    let (low, high) = (alpha[alpha.count / 10], alpha[alpha.count * 9 / 10])
    #expect(low < 90 && high > 165, "clumps' alpha p10 \(low), p90 \(high)")
}

/// Dappled Light's twig, for every kind of tree and many rolls, keeps inside its texture (a leaf past the edge would
/// cast a shadow cut off straight) and has leaves on it.
@MainActor @Test func dappledLightTwigFits() throws {
    let atlas = try #require(NSImage(contentsOf: resource("dappled-leaves.png"))?.cgImage(forProposedRect: nil, context: nil, hints: nil))
    let cells = (0..<16).compactMap { atlas.cropping(to: CGRect(x: $0 % 4 * 256, y: $0 / 4 * 256, width: 256, height: 256)) }
    for (kind, leaves) in [Array(cells[0..<6]), Array(cells[6..<10]), Array(cells[10..<16])].enumerated() {
        for seed in 1...20 {
            var rng = SplitMix(state: UInt64(seed))
            let context = DappledLight.twig(kind, of: leaves, using: &rng), n = context.width
            let pixels = UnsafeBufferPointer(start: context.data!.assumingMemoryBound(to: UInt8.self), count: n * n)
            let edge = (0..<n).flatMap { [pixels[$0], pixels[(n - 1) * n + $0], pixels[$0 * n], pixels[$0 * n + n - 1]] }
            let cover = Double(pixels.filter { $0 > 127 }.count) / Double(n * n)
            #expect(edge.max()! == 0 && cover > 0.03, "kind \(kind), seed \(seed): edge \(edge.max()!), cover \(cover)")
        }
    }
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
