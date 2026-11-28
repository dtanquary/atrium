import AppKit
import Foundation
import Metal
import SpriteKit
import Testing
@testable import Atrium

/// Runs `body` with the defaults in `settings` set, then removes them.
@MainActor private func with(_ settings: [String: Any], _ body: () throws -> Void) rethrows {
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    try body()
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

/// Dappled Light's tree leaves gaps for the light: by the afternoon Sun's image, each depth of its crown hides some
/// of the wall and not all of it, the further two have pinholes (without them there are no round images of the Sun,
/// and no crescents in an eclipse), and the sprays' branches are there to stay still. More Leaf cover hides more.
@Test func dappledLightTreeLeavesGaps() {
    let tree = DappledTree(kind: 2, seed: 6), n = DappledTree.texels
    func shade(_ cover: Double) -> (hidden: [Double], pins: [Double], wood: Double) {
        let made = tree.shade(leaves: DappledTree.share(cover), radii: [2, 4.1, 7.6, 13.5], mask: [0, 0, 0, 1], term: [1, 0])
        func mean(_ data: Data, _ channel: Int) -> Double {
            stride(from: channel, to: data.count, by: 4 * 7).reduce(0.0) { $0 + Double(data[$1]) } / Double(n * n / 7) / 255
        }
        return ((0..<4).map { mean(made.canopy, $0) }, (0..<2).map { mean(made.pins, $0) }, mean(made.extra, 0))
    }
    let (thin, standard, full) = (shade(0), shade(0.5), shade(1))
    print("Dappled Light's tree hides \(standard.hidden) of the light by depth, its pinholes pass \(standard.pins.map { $0 / 2 }), its branches hide \(standard.wood)")
    for depth in 0..<4 {
        #expect(standard.hidden[depth] > 0.04 && standard.hidden[depth] < 0.7, "depth \(depth) hides \(standard.hidden[depth])")
        #expect(thin.hidden[depth] < standard.hidden[depth] && standard.hidden[depth] < full.hidden[depth], "depth \(depth) by Leaf cover")
    }
    #expect(standard.pins.allSatisfy { $0 > 0.004 }, "pinholes: \(standard.pins)")
    #expect(standard.wood > 0.002)
}

/// Dappled Light's twig, for every kind of tree and many rolls, has leaves and keeps them inside its square, at
/// their widest too (a leaf past the edge would cast a shadow cut off straight).
@Test func dappledLightTwigFits() {
    for kind in DappledTree.kinds.indices {
        for seed in 1...20 {
            var rng = SplitMix(state: UInt64(seed))
            let leaves = DappledLight.Twig.lay(kind: kind, using: &rng).leaves
            #expect(leaves.count >= 2 && leaves.count <= 8, "kind \(kind), seed \(seed): \(leaves.count) leaves")
            #expect(leaves.allSatisfy { DappledTree.kinds[kind].cells.contains($0.cell) })
            for leaf in leaves {
                // its square of the atlas, from 3% below its stem's end, 1.25 times as wide at the most it rolls
                let along = SIMD2(cos(leaf.angle), sin(leaf.angle)), across = SIMD2(-along.y, along.x) * (leaf.side / 2 * 1.25)
                for corner in [leaf.node - along * (0.03 * leaf.side) - across, leaf.node - along * (0.03 * leaf.side) + across,
                               leaf.node + along * (0.97 * leaf.side) - across, leaf.node + along * (0.97 * leaf.side) + across] {
                    #expect(corner.x > 0 && corner.x < DappledLight.Twig.span && corner.y > 0 && corner.y < DappledLight.Twig.span,
                            "kind \(kind), seed \(seed): a leaf reaches \(corner)")
                }
            }
        }
    }
}

/// A wall that faces the Sun leans back under a high one, so the light never slants more than 40° from square to it:
/// at a midsummer midday at 40°N the Sun is 73° up, which raked an upright wall and drew every shadow out. A wall
/// that faces a compass point stands upright, and takes the Sun as it comes.
@MainActor @Test func dappledLightLeansBack() {
    let midsummer: [String: Any] = ["dappled.previewTime": 1.0, "dappled.previewHour": 13.0, "dappled.date": "2026-06-21", "dappled.weather": 1.0,
                                    "latitude": 40.0, "longitude": -90.0]
    with(midsummer) {
        let square = DappledLight(size: CGSize(width: 320, height: 200)).from.z
        #expect(square > cos(40.5 * .pi / 180) && square < cos(39.5 * .pi / 180), "facing the Sun: the cosine of the slant is \(square)")
    }
    with(midsummer.merging(["dappled.facing": 1.0]) { $1 }) {
        let south = DappledLight(size: CGSize(width: 320, height: 200)).from.z
        #expect(south < 0.4, "facing south: the cosine of the slant is \(south)")
    }
}

/// A shade asked for by a scene on the desktop is made on another thread and handed over: nothing comes back at
/// once, `landed` is posted when it's made, and it is there for whoever takes it as that is posted (it is let go
/// if nobody does).
@MainActor @Test func dappledLightShadeLands() async throws {
    @MainActor final class Taken { var made: DappledShade.Made? }
    let light = DappledShade.Light(kind: 1, leaves: 0.37, radii: [2, 4.1, 7.6, 13.5], mask: [0, 0, 0, 1], term: [1, 0]), taken = Taken()
    let watch = NotificationCenter.default.addObserver(forName: DappledShade.landed, object: nil, queue: nil) { _ in
        MainActor.assumeIsolated { taken.made = taken.made ?? DappledShade.shade(for: light, waiting: false) }
    }
    defer { NotificationCenter.default.removeObserver(watch) }
    #expect(DappledShade.shade(for: light, waiting: false) == nil)
    for _ in 0..<600 where taken.made == nil { try await Task.sleep(for: .milliseconds(50)) }
    let made = try #require(taken.made)
    #expect(made.key == light.key && made.tree.kind == 1 && made.canopy.size().width == CGFloat(DappledTree.texels))
}

/// On a screen, where nothing waits for it, the scene starts on its bare wall and takes its tree's shade when it
/// lands: within a few seconds of being shown in a view, it is dressed.
@MainActor @Test func dappledLightDressesInAView() async throws {
    // (Only a Leaf cover nothing else asks for, so the shade has to be made: while this waits other tests run, and a
    // time of day held here would be theirs too.)
    let settings: [String: Double] = ["dappled.cover": 0.41]
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let size = CGSize(width: 480, height: 300)
    let window = NSWindow(contentRect: CGRect(origin: CGPoint(x: 40, y: 40), size: size), styleMask: [.borderless], backing: .buffered, defer: false)
    let view = SKView(frame: CGRect(origin: .zero, size: size))
    window.contentView = view
    window.orderFrontRegardless()
    defer { window.orderOut(nil) }
    let scene = DappledLight(size: size)
    view.presentScene(scene)
    #expect(!scene.dressed)
    for _ in 0..<300 where !scene.dressed { try await Task.sleep(for: .milliseconds(50)) }
    #expect(scene.dressed)
}

/// Every kind of tree grows, the drawn ones too: its sprays and each depth of its crown have leaves on them, its
/// leaves' cells of the atlas aren't blank, and with no leaves out (winter) wood is still there to cast a shadow
/// where the tree sheds, and less of it than in leaf.
@Test func dappledLightEveryKindGrows() throws {
    let atlas = try #require(DappledTree.atlas()), n = DappledTree.texels
    #expect(atlas.width == 1024 && atlas.height == 2048)
    for (kind, sort) in DappledTree.kinds.enumerated() {
        let tree = DappledTree(kind: kind, seed: 3)
        for depth in 0..<4 {
            let leafy = tree.ranks[depth].filter { $0 > 0 && $0 < 255 }.count, wood = tree.ranks[depth].filter { $0 == 255 }.count
            #expect(leafy > n * n / 100 && wood > 200, "\(sort.name), depth \(depth): \(leafy) texels of leaf, \(wood) of wood")
        }
        #expect(tree.across.contains { $0 > 140 } && tree.up.contains { $0 < 116 }, "\(sort.name): no leaf knows where its node is")
    }
}

/// The settings that pick the moment and the season do: a time held is that hour today, Light Mode's is an afternoon
/// with the Sun up and Dark Mode's a night with it down; and winter bares a tree that sheds but not a palm.
@MainActor @Test func dappledLightFollowsItsSettings() {
    let place: [String: Any] = ["latitude": 40.0, "longitude": -90.0, "dappled.date": "2026-07-15", "dappled.weather": 1.0]
    /// What a scene made with `settings` shows, read while they are set (taking them away again changes the scene).
    func up(_ settings: [String: Any]) -> Bool {
        var up = false
        with(place.merging(settings) { $1 }) {
            let scene = DappledLight(size: CGSize(width: 320, height: 200))
            up = scene.lightUp
        }
        return up
    }
    func leaves(_ settings: [String: Any]) -> Double {
        var out = -1.0
        with(place.merging(settings) { $1 }) { out = DappledLight(size: CGSize(width: 320, height: 200)).leavesOut }
        return out
    }
    #expect(up(["dappled.time": 2.0, "dappled.holdHour": 15.0]))
    #expect(!up(["dappled.time": 2.0, "dappled.holdHour": 1.0, "dappled.night": 0.0]))
    NSApplication.shared.appearance = NSAppearance(named: .aqua)
    #expect(up(["dappled.time": 1.0]))
    NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
    #expect(!up(["dappled.time": 1.0, "dappled.night": 0.0]))
    NSApplication.shared.appearance = nil
    #expect(leaves(["dappled.tree": 1.0, "dappled.season": 4.0]) == 0)
    #expect(leaves(["dappled.tree": 1.0, "dappled.season": 2.0]) == 1)
    #expect(leaves(["dappled.tree": 7.0, "dappled.season": 4.0]) == 1) // a palm
    #expect(leaves(["dappled.tree": 1.0, "dappled.season": 0.0]) == 1) // the real season, mid-July
    #expect(leaves(["dappled.tree": 1.0, "dappled.season": 0.0, "dappled.date": "2027-01-15"]) == 0)
}

/// Through a window, the patch of light spans the share of the screen's width that Window size asks: on an oak floor
/// through blinds at midday, under a bare tree, three quarters of the columns of the picture have light in them as it
/// comes, and half at 0.5.
@MainActor @Test func dappledLightWindowFillsTheScreen() throws {
    let device = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(device.makeCommandQueue())
    let size = CGSize(width: 600, height: 390), (w, h) = (1200, 780)
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = .shared
    let texture = try #require(device.makeTexture(descriptor: descriptor))
    let midday: [String: Any] = ["latitude": 40.0, "longitude": -90.0, "dappled.date": "2026-09-26", "dappled.previewTime": 1.0, "dappled.previewHour": 13.5,
                                 "dappled.weather": 1.0, "dappled.surface": 6.0, "dappled.window": 3.0, "dappled.tree": 1.0, "dappled.season": 4.0,
                                 "dappled.twig": 0.0, "dappled.passing": 0.0, "dappled.seed": 6.0]
    for (asked, settings) in [(0.75, midday), (0.5, midday.merging(["dappled.windowSize": 0.5]) { $1 })] {
        try with(settings) {
            let renderer = SKRenderer(device: device)
            renderer.scene = DappledLight(size: size)
            let pass = MTLRenderPassDescriptor()
            pass.colorAttachments[0].texture = texture
            pass.colorAttachments[0].loadAction = .clear
            pass.colorAttachments[0].storeAction = .store
            let start = ProcessInfo.processInfo.systemUptime + 1
            for frame in 0...3 {
                renderer.update(atTime: start + Double(frame) / 30)
                let buffer = try #require(queue.makeCommandBuffer())
                renderer.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: buffer, renderPassDescriptor: pass)
                buffer.commit()
                buffer.waitUntilCompleted()
            }
            var pixels = [UInt32](repeating: 0, count: w * h)
            texture.getBytes(&pixels, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
            let brightest = (0..<w).map { x in stride(from: 0, to: h, by: 3).map { Int(pixels[$0 * w + x] >> 8 & 255) }.max()! }
            let middle = (brightest.max()! + brightest.min()!) / 2, lit = Double(brightest.filter { $0 > middle }.count) / Double(w)
            #expect(abs(lit - asked) < 0.05, "Window size \(asked): \(lit) of the columns are lit")
        }
    }
}

/// Dappled Light is never without its light: every ten minutes of a winter day and a midsummer one, on a plaster
/// wall, on an oak floor through a window (where the Sun at the horizon used to light nothing for an hour at each end
/// of the day) and on a wall indoors, by streetlight or moonlight at night, whatever casts the shadows stands well over
/// the sky's light on the wall; and on walls that face a compass point, where the streetlight stands in for a Sun
/// behind them. But for the moment two lights change places (`settled`).
@MainActor @Test func dappledLightIsNeverWithoutItsLight() {
    let looks: [(String, [String: Any])] = [("a plaster wall", [:]), ("a plaster wall by moonlight", ["dappled.night": 0.0]),
                                            ("an oak floor through a window", ["dappled.surface": 6.0, "dappled.window": 1.0]),
                                            ("a wall indoors", ["dappled.window": 2.0]),
                                            // a wall that faces north never has the Sun on it at 40°N in November: the streetlight's
                                            ("a wall facing north", ["dappled.facing": 5.0]), ("a wall facing west", ["dappled.facing": 3.0]),
                                            ("an oak floor through a window facing east", ["dappled.surface": 6.0, "dappled.window": 1.0, "dappled.facing": 7.0])]
    for day in ["2026-11-28", "2026-06-21"] {
        for (name, look) in looks {
            let settings: [String: Any] = ["latitude": 40.0, "longitude": -90.0, "dappled.date": day, "dappled.previewTime": 1.0, "dappled.previewHour": 0.0,
                                           "dappled.weather": 1.0, "dappled.seed": 6.0]
            with(settings.merging(look) { $1 }) {
                let scene = DappledLight(size: CGSize(width: 320, height: 200))
                var faint: [String] = []
                for step in 0..<144 {
                    UserDefaults.standard.set(Double(step) / 6, forKey: "dappled.previewHour") // the scene follows the change
                    if scene.settled, scene.contrast < 2.4 { faint.append(String(format: "%.2f h: %.2f", Double(step) / 6, scene.contrast)) }
                }
                #expect(faint.isEmpty, "\(name) on \(day): \(faint.prefix(6))")
            }
        }
    }
}

/// A floor's light still moves with the Sun: on a winter day at 40°N, where the Sun never climbs past 27°, the light
/// through a window meets the floor more steeply at noon than at 7:45 or 4 by eight degrees or more (held to one
/// height below 25°, as it was for a day, the window's patch and every shadow stood still from sunrise to sunset),
/// and it is never so low that the floor goes unlit.
@MainActor @Test func dappledLightFloorFollowsTheSun() {
    func height(_ hour: Double) -> Double {
        var up = 0.0
        with(["latitude": 40.0, "longitude": -90.0, "dappled.date": "2026-11-28", "dappled.previewTime": 1.0, "dappled.previewHour": hour,
              "dappled.weather": 1.0, "dappled.surface": 6.0, "dappled.window": 1.0]) {
            up = asin(DappledLight(size: CGSize(width: 320, height: 200)).from.z) * 180 / .pi
        }
        return up
    }
    let (morning, noon, afternoon) = (height(7.75), height(12), height(16))
    #expect(noon - morning > 8 && noon - afternoon > 8, "the light is \(morning)°, \(noon)° and \(afternoon)° up at 7:45, noon and 4")
    #expect(morning > 20 && afternoon > 20 && noon < 50)
}
