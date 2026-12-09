import AppKit
import CoreLocation
import CryptoKit
import Metal
import SpriteKit
import Testing
import UniformTypeIdentifiers
@testable import Atrium

// Wind's Place menu (docs/wind/places.md): `./test.sh WindPlaces` runs these.

/// Renders Wind at each of the looks in `WIND_SHOTS`, all in one queued run: `name:key=value,key=value;name:…`, where
/// the key `appearance` takes `light` or `dark` and every other is a setting, as `SNAPSHOT_DEFAULTS` takes them. Each
/// is saved to `SNAPSHOT_DIR` as `<name>.jpg` at a pixel a point, after `SNAPSHOT_SECONDS` (8), with its cost per
/// frame over the last second and a hash of its pixels at full size: with `WIND_SEED` set, two renders of the same
/// wind and map are the same to the byte, so equal hashes say a change left the picture alone.
///
///     WIND_SEED=1 WIND_SHOTS="standard:;night:wind.map=3;paper:appearance=light" SNAPSHOT_DIR=/some/dir ./test.sh --filter windShots
@MainActor @Test func windShots() throws {
    let env = ProcessInfo.processInfo.environment
    guard let looks = env["WIND_SHOTS"] else { return }
    let dir = URL(fileURLWithPath: env["SNAPSHOT_DIR"] ?? NSTemporaryDirectory() + "atrium-snapshots")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let device = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(device.makeCommandQueue())
    let size = CGSize(width: 1512, height: 982), (w, h) = (Int(size.width) * 2, Int(size.height) * 2)
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = .shared
    let frames = Int((Double(env["SNAPSHOT_SECONDS"] ?? "") ?? 8) * 30)
    defer { NSApplication.shared.appearance = nil }

    for look in looks.split(separator: ";") {
        let parts = look.split(separator: ":", maxSplits: 1), name = String(parts[0])
        let settings = (parts.count > 1 ? parts[1] : "").split(separator: ",").map { $0.split(separator: "=") }.filter { $0.count == 2 }
        NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        for pair in settings {
            if pair[0] == "appearance" {
                NSApplication.shared.appearance = NSAppearance(named: pair[1] == "light" ? .aqua : .darkAqua)
            } else {
                UserDefaults.standard.set(Double(pair[1]).map { $0 as Any } ?? String(pair[1]), forKey: String(pair[0]))
            }
        }
        defer { for pair in settings { UserDefaults.standard.removeObject(forKey: String(pair[0])) } }

        let renderer = SKRenderer(device: device)
        renderer.scene = wind(size: size)
        let texture = try #require(device.makeTexture(descriptor: descriptor)), pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        let clock = ProcessInfo.processInfo.systemUptime + 1 // after SKRenderer's first update, as the render test does
        var cpu = 0.0, gpu = 0.0
        for frame in 0...frames {
            let start = CFAbsoluteTimeGetCurrent()
            renderer.update(atTime: clock + Double(frame) / 30)
            let buffer = try #require(queue.makeCommandBuffer())
            renderer.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: buffer, renderPassDescriptor: pass)
            buffer.commit()
            buffer.waitUntilCompleted()
            if frame > frames - 30 {
                gpu += buffer.gpuEndTime - buffer.gpuStartTime
                cpu += CFAbsoluteTimeGetCurrent() - start - (buffer.gpuEndTime - buffer.gpuStartTime)
            }
        }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        texture.getBytes(&pixels, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        #expect(Set(stride(from: 0, to: pixels.count, by: 3988).map { pixels[$0] }).count > 8, "\(name) rendered as a flat image")
        let hash = SHA256.hash(data: pixels).prefix(6).map { String(format: "%02x", $0) }.joined()

        let full = try #require(pixels.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)?.makeImage()
        })
        let small = try #require(CGContext(data: nil, width: w / 2, height: h / 2, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                           bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        small.interpolationQuality = .high
        small.draw(full, in: CGRect(x: 0, y: 0, width: w / 2, height: h / 2))
        let url = dir.appendingPathComponent("\(name).jpg")
        let file = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(file, try #require(small.makeImage()), [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        #expect(CGImageDestinationFinalize(file))
        print(String(format: "windShots %@: hash %@, cpu≈%.2f ms, gpu %.2f ms per frame → %@", name, hash, cpu / 30 * 1000, gpu / 30 * 1000, url.path))
    }
}
