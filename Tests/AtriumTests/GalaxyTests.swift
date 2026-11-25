import Foundation
import Metal
import SpriteKit
import Testing
@testable import Atrium

/// A pinned Galaxy (`galaxy.seed` 2: the largest centred roll) of `kind`, drawn at 2x after a second, as luma 0-255
/// a pixel, row by row.
@MainActor private func galaxyLuma(_ kind: String, size: CGSize = CGSize(width: 756, height: 491), probe: Bool = false) throws -> (luma: [Double], w: Int, h: Int) {
    UserDefaults.standard.set(2.0, forKey: "galaxy.seed")
    UserDefaults.standard.set(kind, forKey: "galaxy.kind")
    defer { for key in ["galaxy.seed", "galaxy.kind"] { UserDefaults.standard.removeObject(forKey: key) } }
    let device = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(device.makeCommandQueue())
    let (w, h) = (Int(size.width) * 2, Int(size.height) * 2)
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = .shared
    let texture = try #require(device.makeTexture(descriptor: descriptor))
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = texture
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].storeAction = .store
    let renderer = SKRenderer(device: device)
    renderer.scene = Galaxy(size: size, probe: probe)
    let start = ProcessInfo.processInfo.systemUptime + 1
    WallpaperTime.restart()
    for frame in 0...30 {
        WallpaperTime.set(start + Double(frame) / 30)
        renderer.update(atTime: start + Double(frame) / 30)
    }
    let buffer = try #require(queue.makeCommandBuffer())
    renderer.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: buffer, renderPassDescriptor: pass)
    buffer.commit()
    buffer.waitUntilCompleted()
    var pixels = [UInt32](repeating: 0, count: w * h)
    texture.getBytes(&pixels, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
    return (pixels.map { 0.114 * Double($0 & 255) + 0.587 * Double($0 >> 8 & 255) + 0.299 * Double($0 >> 16 & 255) }, w, h)
}

/// It holds itself to 60 fps on mains power, whatever the display can do, and on battery to 12, or 20 once Rotation
/// is fast enough for 12 to show.
@MainActor @Test func galaxyHoldsItsFrameRates() {
    defer { UserDefaults.standard.removeObject(forKey: Galaxy.rotation.key) }
    #expect(Galaxy.batteryRate(rotation: 0) == 12 && Galaxy.batteryRate(rotation: 2) == 12 && Galaxy.batteryRate(rotation: 2.1) == 20)
    let scene = Galaxy(size: CGSize(width: 400, height: 300))
    #expect(scene.batteryRate == 12 && scene.mainsRate == 60)
    #expect(Power.fps(pick: 4, plugged: 4, fast: true, cap: scene.batteryRate, ceiling: scene.mainsRate, heat: .nominal) == 60)
    #expect(Power.fps(pick: 2, plugged: 4, fast: true, cap: scene.batteryRate, ceiling: scene.mainsRate, heat: .nominal) == 12)
    UserDefaults.standard.set(4.0, forKey: Galaxy.rotation.key)
    #expect(scene.batteryRate == 20)
}

/// Each galaxy is fitted to the screen: a face-on one takes the height it always took, a tilted one lies along the
/// longer side and spans it, and none runs off the sides, on a laptop's screen, an ultrawide or a display stood on end.
@Test func galaxyFitsTheScreen() {
    for aspect: Float in [1512.0 / 982, 16.0 / 9, 3440.0 / 1440, 1080.0 / 1920] {
        for position in 0...2 {
            for (tilt, angle) in [(Float(1), Float(0.9)), (0.95, 2.5), (cos(45 * Float.pi / 180), 0.3), (cos(53 * Float.pi / 180), -0.35), (cos(75 * Float.pi / 180), 0.2)] {
                let lying = aspect < 1 ? angle + .pi / 2 : angle // along the longer side, as a roll has it
                for fill: Float in [0.9, 1.1] {
                    let (centre, radius) = Galaxy.frame(tilt: tilt, angle: lying, fill: fill, offset: [1, -1], aspect: aspect, position: position)
                    let short = 1.25 * (tilt * tilt + 0.0225 * (1 - tilt * tilt)).squareRoot()
                    let across = radius * (1.5625 * cos(lying) * cos(lying) + short * short * sin(lying) * sin(lying)).squareRoot()
                    let up = radius * (1.5625 * sin(lying) * sin(lying) + short * short * cos(lying) * cos(lying)).squareRoot()
                    #expect(centre.x - across >= -0.001 && centre.x + across <= aspect + 0.001, "off the side at aspect \(aspect), tilt \(tilt)")
                    #expect(up <= 0.55 + 0.001 && centre.y - up >= -0.051 && centre.y + up <= 1.051, "off the top at aspect \(aspect), tilt \(tilt)")
                    #expect(radius <= 0.6)
                }
            }
        }
    }
    // a face-on disc on a laptop's screen is the size it always was, and Andromeda spans the screen
    #expect(abs(Galaxy.frame(tilt: 1, angle: 1, fill: 0.9, offset: .zero, aspect: 1.54).radius - 0.36) < 0.001)
    #expect(abs(Galaxy.frame(tilt: 1, angle: 1, fill: 1.1, offset: .zero, aspect: 1.54).radius - 0.44) < 0.001)
    #expect(Galaxy.frame(tilt: cos(75 * Float.pi / 180), angle: 0.2, fill: 1, offset: .zero, aspect: 1.54).radius > 0.55)
    #expect(Galaxy.frame(tilt: 1, angle: 0, fill: 1, offset: .zero, aspect: 1.54, closeUp: true).radius > 0.8)
    // one tilted enough to have a long axis lies within 20 degrees of the screen's; a face-on one any way
    #expect(Galaxy.spread(tilt: cos(45 * Float.pi / 180)) < 0.36 && Galaxy.spread(tilt: cos(20 * Float.pi / 180)) > 3.1)
}

/// The galaxy that takes over from another keeps its sky, so the stars hold still through the dissolve, and is of
/// another kind, where one in twelve would have been the same again.
@MainActor @Test func galaxyHandsOverItsSky() {
    var last = Galaxy(size: CGSize(width: 400, height: 300))
    for _ in 0..<24 {
        let next = Galaxy(size: CGSize(width: 400, height: 300), after: last)
        #expect(next.sky == last.sky && next.kind != last.kind)
        last = next
    }
    #expect(Galaxy(size: CGSize(width: 400, height: 300)).sky != last.sky)
}

/// The view's drift is gentle, is nothing at all with Drift at 0, and carries on through a hand-over, so the sky the
/// two galaxies share doesn't jump.
@MainActor @Test func galaxyDriftsGently() {
    #expect(Galaxy.camera(1234, amount: 0).zoom == 1 && Galaxy.camera(1234, amount: 0).pan == .zero)
    for t in stride(from: 0.0, to: 3600, by: 7) {
        let (zoom, pan) = Galaxy.camera(t, amount: 2)
        #expect(abs(zoom - 1) <= 0.1001 && abs(pan.x) <= 0.0401 && abs(pan.y) <= 0.0241)
    }
    let last = Galaxy(size: CGSize(width: 400, height: 300))
    #expect(Galaxy(size: CGSize(width: 400, height: 300), after: last).drifted == last.drifted)
}

/// A supernova comes up in under a minute, fades over ten and is gone at twelve; one is alight when asked for, and
/// none with Supernovae off.
@MainActor @Test func galaxyLightsASupernova() {
    #expect(Galaxy.novaLight(0) == 0 && Galaxy.novaLight(45) > 0.99 && Galaxy.novaLight(20) < Galaxy.novaLight(45))
    #expect(Galaxy.novaLight(200) < 0.4 && Galaxy.novaLight(600) < 0.03 && Galaxy.novaLight(720) == 0)
    defer { for key in ["galaxy.nova", Galaxy.supernovae.key] { UserDefaults.standard.removeObject(forKey: key) } }
    #expect(Galaxy(size: CGSize(width: 400, height: 300)).supernova == 0)
    UserDefaults.standard.set(45.0, forKey: "galaxy.nova")
    let scene = Galaxy(size: CGSize(width: 400, height: 300))
    #expect(scene.supernova > 0.99)
    UserDefaults.standard.set(0.0, forKey: Galaxy.supernovae.key)
    #expect(scene.supernova == 0)
}

/// The noise worked out in Swift (to put a companion on its arm) is the noise the shader reads from the texture:
/// across a cell, at the lattice's wrap, and below zero.
@MainActor @Test func galaxyNoiseMatchesItsTexture() throws {
    let device = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(device.makeCommandQueue())
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 8, height: 8, mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = .shared
    let texture = try #require(device.makeTexture(descriptor: descriptor))
    let pass = MTLRenderPassDescriptor()
    pass.colorAttachments[0].texture = texture
    pass.colorAttachments[0].loadAction = .clear
    pass.colorAttachments[0].storeAction = .store
    for at in [SIMD2<Float>(3.2, 7.7), [255.4, 0.3], [0.6, 255.8], [-12.6, 300.9], [100.5, 100.5], [41.25, 190.75]] {
        let scene = SKScene(size: CGSize(width: 8, height: 8))
        let sprite = SKSpriteNode(color: .black, size: scene.size) // painted all over with the noise at one place
        sprite.anchorPoint = .zero
        sprite.texture = GalaxyNoise.texture
        sprite.shader = SKShader(source: Galaxy.lookup + "void main() { gl_FragColor = vec4(vec3(N(u_at)), 1.0); }", uniforms: [SKUniform(name: "u_at", vectorFloat2: at)])
        scene.addChild(sprite)
        let renderer = SKRenderer(device: device)
        renderer.scene = scene
        let buffer = try #require(queue.makeCommandBuffer())
        renderer.render(withViewport: CGRect(x: 0, y: 0, width: 8, height: 8), commandBuffer: buffer, renderPassDescriptor: pass)
        buffer.commit()
        buffer.waitUntilCompleted()
        var pixels = [UInt32](repeating: 0, count: 64)
        texture.getBytes(&pixels, bytesPerRow: 32, from: MTLRegionMake2D(0, 0, 8, 8), mipmapLevel: 0)
        #expect(abs(Float(pixels[27] & 255) / 255 - GalaxyNoise.value(at)) < 0.012, "at \(at): the shader read \(Float(pixels[27] & 255) / 255), Swift worked out \(GalaxyNoise.value(at))")
    }
}

/// No single black pixels on the disc: `pow` of an arm profile's base, rounded a hair below 0 between the arms, used
/// to give not-a-number there, which draws black (70-220 a frame at full size before its base was clamped).
@MainActor @Test(arguments: Galaxy.kinds.map(\.name))
func galaxyHasNoBlackSpecks(kind: String) throws {
    let (luma, w, h) = try galaxyLuma(kind)
    var specks = 0
    for y in 1..<h - 1 {
        for x in 1..<w - 1 where luma[y * w + x] < 25 {
            let around = [-w - 1, -w, -w + 1, -1, 1, w - 1, w, w + 1].reduce(0.0) { $0 + luma[y * w + x + $1] } / 8
            if around > 70 { specks += 1 }
        }
    }
    #expect(specks == 0, "\(kind) has \(specks) black specks")
}

/// Every H II complex is whole. A complex kept by something that changes across it is cut along a straight edge (the
/// giants of 2026-11-15 were, about one in 15-20); its glow is smooth, so drawn alone no lit pixel of one can have a
/// dark one beside it unless it has been cut.
@MainActor @Test(arguments: Galaxy.kinds.map(\.name))
func galaxyComplexesAreWhole(kind: String) throws {
    let (glow, w, h) = try galaxyLuma(kind, probe: true)
    var cut = 0, lit = 0
    for y in 1..<h - 1 {
        for x in 1..<w - 1 where glow[y * w + x] > 64 {
            lit += 1
            if [-w, -1, 1, w].contains(where: { glow[y * w + x + $0] < 5 }) { cut += 1 }
        }
    }
    print("\(kind): \(lit) lit pixels of complexes, \(cut) at a cut")
    #expect(cut == 0, "\(kind) has \(cut) pixels of H II complexes at a cut edge")
}
