import Accelerate
import ImageIO
import SpriteKit

/// The tree that shades Dappled Light's wall, as the light sees it: four layers of real maple, oak or beech leaves
/// (ambientCG's scans, CC0), each a picture 3 m square that tiles. The sprays, 1.2 m out, are twigs off a few
/// branches, leaves alternate along each; the crown, at three depths behind them, clumps of smaller leaves along a
/// few limbs, thin enough at their hearts that gaps are left between the leaves.
///
/// Nothing here is blurred. `shade` sees each layer through the light's own image at that layer's distance, which
/// is what the Sun does: a leaf's edge softens by 0.0093 of its distance, and a gap smaller than that becomes a
/// round image of the Sun, a crescent in an eclipse. Made on another thread (about a second and a half of a core).
final class DappledTree: Sendable {
    /// Texels across each layer's picture, and the metres it spans.
    static let texels = 1024, metres = 3.0
    /// How far each layer is from the wall, metres: the sprays, then three depths of crown.
    static let depths = [1.2, 2.4, 4.5, 8.0]
    static let kinds = ["Maple", "Oak", "Beech"]
    /// Each kind's leaves in the atlas `dappled-leaves.png`, 16 cells of 256 px.
    static let cells = [Array(0..<6), Array(6..<10), Array(10..<16)]

    let kind: Int
    /// Each layer's leaves: 0 where there is none, else how soon the leaf there comes in as Leaf cover rises (255
    /// the first, and the twigs and limbs, which are always there).
    let ranks: [[UInt8]]
    /// The sprays' branches, apart: they stay still while the twigs and leaves move. How free each point of the
    /// sprays is to move (none where a twig leaves its branch, all at its tip), and each leaf's own way in a
    /// flutter (128 none). The crown's shadow from the sky, blurred about 12 cm.
    let wood: [UInt8], free: [UInt8], way: [UInt8], sky: [UInt8]

    /// The share of the leaves shown at a Leaf cover of 0 to 1: a third to all of them, two thirds as it comes.
    static func share(_ cover: Double) -> Double { 0.35 + 0.65 * min(max(cover, 0), 1) }

    init(kind: Int, seed: UInt64) {
        self.kind = kind
        let n = Self.texels, metres = Self.metres
        var rng = SplitMix(state: seed &+ UInt64(kind) &* 7919)
        let kinds = Self.cells[kind]
        // Each leaf as a small stencil (white paints), for filling its shape with a value.
        let atlas = CGImageSourceCreateWithURL(resource("dappled-leaves.png") as CFURL, nil).flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
        let stencils = (0..<16).map { cell -> CGImage? in
            let context = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 64, space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: CGImageAlphaInfo.none.rawValue)!
            context.interpolationQuality = .high
            if let leaf = atlas?.cropping(to: CGRect(x: cell % 4 * 256, y: cell / 4 * 256, width: 256, height: 256)) {
                context.draw(leaf, in: CGRect(x: 0, y: 0, width: 64, height: 64))
            }
            return context.makeImage()
        }

        func canvas(grey: Double = 0) -> CGContext {
            let context = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n, space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: CGImageAlphaInfo.none.rawValue)!
            if grey > 0 {
                context.setFillColor(gray: grey, alpha: 1)
                context.fill(CGRect(x: 0, y: 0, width: n, height: n))
            }
            context.scaleBy(x: Double(n) / metres, y: Double(n) / metres)
            context.setLineCap(.round)
            return context
        }
        func pixels(_ context: CGContext) -> [UInt8] {
            Array(UnsafeBufferPointer(start: context.data!.assumingMemoryBound(to: UInt8.self), count: n * n))
        }
        /// A leaf's shape filled with `value`, its stem's end at `at`, pointing along `angle`, `grown` times its
        /// size about its middle; wrapped, so the layer tiles.
        func leaf(_ context: CGContext, _ cell: Int, at: CGPoint, angle: Double, length: Double, value: Double, grown: Double = 1) {
            guard let stencil = stencils[cell] else { return }
            let side = length * 256 / 240
            for dx in [-metres, 0, metres] {
                for dy in [-metres, 0, metres] where at.x + dx > -0.3 && at.x + dx < metres + 0.3 && at.y + dy > -0.3 && at.y + dy < metres + 0.3 {
                    context.saveGState()
                    context.translateBy(x: at.x + dx, y: at.y + dy)
                    context.rotate(by: angle - .pi / 2)
                    let rect = CGRect(x: -side / 2 * grown, y: side * 0.47 - side / 2 * grown, width: side * grown, height: side * grown)
                    context.clip(to: rect, mask: stencil)
                    context.setFillColor(gray: value, alpha: 1)
                    context.fill(rect)
                    context.restoreGState()
                }
            }
        }
        func line(_ context: CGContext, from: CGPoint, to: CGPoint, width: Double, value: Double = 1) {
            context.setLineWidth(width)
            context.setStrokeColor(gray: value, alpha: 1)
            for dx in [-metres, 0, metres] {
                for dy in [-metres, 0, metres] {
                    context.move(to: CGPoint(x: from.x + dx, y: from.y + dy))
                    context.addLine(to: CGPoint(x: to.x + dx, y: to.y + dy))
                }
            }
            context.strokePath()
        }
        struct Mark { var cell: Int, at: CGPoint, angle: Double, length: Double, rank: Double, free = 1.0, way = 0.5 }
        func rank() -> Double { Double(Int.random(in: 1...254, using: &rng)) / 255 }

        // The sprays: twigs off a few branches, leaves alternate along each twig and one at its tip.
        let sprays = canvas(), branches = canvas(), freedom = canvas(), ways = canvas(grey: 0.5)
        var marks: [Mark] = [], twigs: [(from: CGPoint, to: CGPoint)] = []
        for _ in 0..<5 {
            var at = CGPoint(x: .random(in: 0..<metres, using: &rng), y: .random(in: 0..<metres, using: &rng))
            var heading = Double.random(in: 0..<(2 * .pi), using: &rng)
            for _ in 0..<7 {
                heading += .random(in: -0.5...0.5, using: &rng)
                let twig = Double.random(in: 0.18...0.4, using: &rng), side: Double = Bool.random(using: &rng) ? 1 : -1
                let out = heading + side * .random(in: 0.5...1.1, using: &rng)
                let tip = CGPoint(x: at.x + cos(out) * twig, y: at.y + sin(out) * twig)
                twigs.append((at, tip))
                var k = 0.25
                while k < 1 {
                    let node = CGPoint(x: at.x + cos(out) * twig * k, y: at.y + sin(out) * twig * k)
                    let flip: Double = Int(k * 10) % 2 == 0 ? 1 : -1
                    marks.append(Mark(cell: kinds.randomElement(using: &rng)!, at: node, angle: out + flip * .random(in: 0.5...1.0, using: &rng),
                                      length: .random(in: 0.08...0.13, using: &rng), rank: rank(), free: min(pow(k, 1.3) + 0.12, 1),
                                      way: .random(in: 0...1, using: &rng)))
                    k += .random(in: 0.14...0.24, using: &rng)
                }
                marks.append(Mark(cell: kinds.randomElement(using: &rng)!, at: tip, angle: out + .random(in: -0.2...0.2, using: &rng),
                                  length: .random(in: 0.09...0.13, using: &rng), rank: rank(), way: .random(in: 0...1, using: &rng)))
                let step = Double.random(in: 0.15...0.3, using: &rng)
                let next = CGPoint(x: at.x + cos(heading) * step, y: at.y + sin(heading) * step)
                line(branches, from: at, to: next, width: 0.012)
                at = next
            }
        }
        marks.sort { $0.rank < $1.rank } // the leaves that come in first drawn last, so they are never hidden by a later one
        // Grown shapes first, so the open wall beside a leaf or a twig moves with it; then each over its own place.
        for grown in [true, false] {
            for twig in twigs {
                for i in 0..<8 {
                    func point(_ t: Double) -> CGPoint { CGPoint(x: twig.from.x + (twig.to.x - twig.from.x) * t, y: twig.from.y + (twig.to.y - twig.from.y) * t) }
                    let (a, b) = (Double(i) / 8, Double(i + 1) / 8)
                    line(freedom, from: point(a), to: point(b), width: grown ? 0.03 : 0.006, value: pow(b, 1.3))
                }
            }
            for mark in marks {
                leaf(freedom, mark.cell, at: mark.at, angle: mark.angle, length: mark.length, value: mark.free, grown: grown ? 1.5 : 1)
                leaf(ways, mark.cell, at: mark.at, angle: mark.angle, length: mark.length, value: mark.way, grown: grown ? 1.5 : 1)
            }
        }
        for mark in marks { leaf(sprays, mark.cell, at: mark.at, angle: mark.angle, length: mark.length, value: mark.rank) }
        for twig in twigs { line(sprays, from: twig.from, to: twig.to, width: 0.004) }
        var layers = [pixels(sprays)]
        wood = pixels(branches)
        free = Self.blurred(pixels(freedom), radius: 2, passes: 2)
        way = Self.blurred(pixels(ways), radius: 2, passes: 2)

        // The crown, at three depths: each its limbs, a clump's radius, how many leaves deep a clump is when every
        // leaf is out, and its leaves' size (the furthest finer, so its gaps are pinholes).
        let plans: [(limbs: Int, radius: ClosedRange<Double>, deep: Double, size: Double)] = [
            (3, 0.08...0.2, 1.35, 1), (4, 0.12...0.28, 3.0, 0.85), (4, 0.15...0.35, 4.3, 0.6),
        ]
        for plan in plans {
            let context = canvas()
            var marks: [Mark] = [], limbs: [(from: CGPoint, to: CGPoint)] = []
            for _ in 0..<plan.limbs {
                var at = CGPoint(x: .random(in: 0..<metres, using: &rng), y: .random(in: 0..<metres, using: &rng))
                var heading = Double.random(in: 0..<(2 * .pi), using: &rng)
                for _ in 0..<6 {
                    let radius = Double.random(in: plan.radius, using: &rng)
                    // Three lobes to a clump, so its edge isn't a circle; each thins toward its own edge.
                    let lobes = (0..<3).map { _ -> CGPoint in
                        let (r, a) = (radius * Double.random(in: 0.2...0.55, using: &rng), Double.random(in: 0..<(2 * .pi), using: &rng))
                        return CGPoint(x: at.x + cos(a) * r, y: at.y + sin(a) * r)
                    }
                    for i in 0..<Int(plan.deep * .pi * radius * radius / (0.33 * 0.08 * 0.08 * plan.size * plan.size)) {
                        let r = radius * 0.75 * pow(Double.random(in: 0...1, using: &rng), 0.62), a = Double.random(in: 0..<(2 * .pi), using: &rng)
                        marks.append(Mark(cell: kinds.randomElement(using: &rng)!, at: CGPoint(x: lobes[i % 3].x + cos(a) * r, y: lobes[i % 3].y + sin(a) * r),
                                          angle: a + .random(in: -1...1, using: &rng), length: .random(in: 0.06...0.1, using: &rng) * plan.size, rank: rank()))
                    }
                    heading += .random(in: -0.9...0.9, using: &rng)
                    let step = radius * Double.random(in: 0.9...1.5, using: &rng)
                    let next = CGPoint(x: at.x + cos(heading) * step, y: at.y + sin(heading) * step)
                    limbs.append((at, next))
                    at = next
                }
            }
            marks.sort { $0.rank < $1.rank }
            for mark in marks { leaf(context, mark.cell, at: mark.at, angle: mark.angle, length: mark.length, value: mark.rank) }
            for limb in limbs { line(context, from: limb.from, to: limb.to, width: 0.01) }
            layers.append(pixels(context))
        }
        ranks = layers

        // The tree's shadow from the sky, for when there's no sun: every layer as it comes, blurred about 12 cm.
        // The sky, a huge source, would really blur a tree this far out over metres into an even grey; this keeps
        // it readable under cloud.
        let cut = Self.cut(0.5)
        let crown = (0..<n * n).map { i in layers.contains { $0[i] >= cut } ? UInt8(255) : 0 }
        let soft = Self.blurred(Self.blurred(crown, radius: 7, passes: 3), radius: 40, passes: 3)
        // (scaled so its densest tenth is 0.8 or more, whatever the roll: the shader takes shade from 0.1 to 0.8)
        let dense = max(Double(soft.sorted()[soft.count * 9 / 10]), 1)
        sky = soft.map { UInt8(min(Double($0) * 0.8 * 255 / dense, 255)) }
    }

    /// The rank a leaf has to have to show at a Leaf cover.
    private static func cut(_ cover: Double) -> UInt8 { UInt8(min(max(1 + 254 * (1 - share(cover)), 1), 255)) }

    // MARK: - Pictures that tile

    /// `image` with `pad` texels of itself round it, so a filter near an edge sees what tiles there.
    private static func padded(_ image: [UInt8], _ pad: Int) -> [UInt8] {
        let n = texels, m = n + 2 * pad
        var out = [UInt8](repeating: 0, count: m * m)
        for y in 0..<m {
            let row = ((y - pad) % n + n) % n * n
            for x in 0..<m { out[y * m + x] = image[row + ((x - pad) % n + n) % n] }
        }
        return out
    }

    private static func cropped(_ image: [UInt8], _ pad: Int) -> [UInt8] {
        let n = texels, m = n + 2 * pad
        var out = [UInt8](repeating: 0, count: n * n)
        for y in 0..<n { for x in 0..<n { out[y * n + x] = image[(y + pad) * m + x + pad] } }
        return out
    }

    /// A filter of vImage's over `image` as it tiles: `pad` is how far the filter reaches.
    private static func filtered(_ image: [UInt8], pad: Int, _ filter: (inout vImage_Buffer, inout vImage_Buffer) -> Void) -> [UInt8] {
        let m = texels + 2 * pad
        var from = padded(image, pad), to = [UInt8](repeating: 0, count: m * m)
        from.withUnsafeMutableBytes { source in
            to.withUnsafeMutableBytes { result in
                var a = vImage_Buffer(data: source.baseAddress, height: vImagePixelCount(m), width: vImagePixelCount(m), rowBytes: m)
                var b = vImage_Buffer(data: result.baseAddress, height: vImagePixelCount(m), width: vImagePixelCount(m), rowBytes: m)
                filter(&a, &b)
            }
        }
        return cropped(to, pad)
    }

    /// Box blurs `radius` texels either way; three passes are close to a Gaussian.
    static func blurred(_ image: [UInt8], radius: Int, passes: Int) -> [UInt8] {
        let side = UInt32(2 * radius + 1)
        return (0..<passes).reduce(image) { image, _ in
            filtered(image, pad: radius) { vImageBoxConvolve_Planar8(&$0, &$1, nil, 0, 0, side, side, 0, vImage_Flags(kvImageEdgeExtend)) }
        }
    }

    /// What is left of the open sky in `open` (255 open) once gaps under about `2 × radius` texels across are
    /// closed: an opening by a square.
    static func opened(_ open: [UInt8], radius: Int) -> [UInt8] {
        let side = vImagePixelCount(2 * radius + 1)
        let shrunk = filtered(open, pad: radius) { vImageMin_Planar8(&$0, &$1, nil, 0, 0, side, side, vImage_Flags(kvImageEdgeExtend)) }
        return filtered(shrunk, pad: radius) { vImageMax_Planar8(&$0, &$1, nil, 0, 0, side, side, vImage_Flags(kvImageEdgeExtend)) }
    }

    // MARK: - The light's image

    /// The light's own image as a blur, `radius` texels to its edge: the Sun's disc, darker at its limb; with the
    /// Moon over it (`mask.xy` its offset and `mask.z` its radius, in the Sun's radii), what is left; or the
    /// Moon's phase (`mask.w` the cosine of the phase angle, `term` toward its bright limb). Across and up are the
    /// sky's own, so a gap's image comes out turned over, as a pinhole's is.
    static func image(radius: Double, mask: SIMD4<Float>, term: SIMD2<Float>) -> [(dx: Int, dy: Int, weight: Float)] {
        let reach = Int(radius.rounded(.up)) + 1, sub = 4
        for whole in [false, true] { // nothing left of the source (totality): its whole disc, the light itself being out
            var taps: [(dx: Int, dy: Int, weight: Float)] = [], total = 0.0
            for ky in -reach...reach {
                for kx in -reach...reach {
                    var sum = 0.0
                    for sy in 0..<sub {
                        for sx in 0..<sub {
                            let q = SIMD2(Double(kx) + (Double(sx) + 0.5) / Double(sub) - 0.5, Double(ky) + (Double(sy) + 0.5) / Double(sub) - 0.5) / radius
                            let d2 = simd_length_squared(q)
                            guard d2 < 1 else { continue }
                            if !whole {
                                if mask.z > 0, simd_length(q - SIMD2(Double(mask.x), Double(mask.y))) < Double(mask.z) { continue }
                                if mask.w < 0.999 {
                                    let u = q.x * Double(term.x) + q.y * Double(term.y), v = -q.x * Double(term.y) + q.y * Double(term.x)
                                    if u + Double(mask.w) * max(1 - v * v, 0).squareRoot() < 0 { continue }
                                }
                            }
                            sum += 0.4 + 0.6 * (1 - d2).squareRoot() // limb darkening
                        }
                    }
                    if sum > 0 { taps.append((kx, ky, Float(sum))); total += sum }
                }
            }
            if total > 0 { return taps.map { ($0.dx, $0.dy, $0.weight / Float(total)) } }
        }
        return [(0, 0, 1)]
    }

    /// `picture` (0 or 255) seen through the light's image: at each point, the share of the light that passes
    /// where the picture is 255.
    private static func through(_ picture: [UInt8], _ image: [(dx: Int, dy: Int, weight: Float)]) -> [Float] {
        let n = texels
        var source = [Float](repeating: 0, count: n * n), out = [Float](repeating: 0, count: n * n)
        vDSP_vfltu8(picture, 1, &source, 1, vDSP_Length(n * n))
        source.withUnsafeBufferPointer { source in
            out.withUnsafeMutableBufferPointer { out in
                for tap in image {
                    var weight = tap.weight / 255
                    let dx = (tap.dx % n + n) % n
                    for y in 0..<n {
                        // rows are top first, so a step up the tree is a row back
                        let from = source.baseAddress! + ((y - tap.dy) % n + n) % n * n, to = out.baseAddress! + y * n
                        vDSP_vsma(from + dx, 1, &weight, to, 1, to, 1, vDSP_Length(n - dx))
                        if dx > 0 { vDSP_vsma(from, 1, &weight, to + (n - dx), 1, to + (n - dx), 1, vDSP_Length(dx)) }
                    }
                }
            }
        }
        return out
    }

    /// The tree's shade as three pictures' bytes, bottom row first.
    struct Shade: Sendable {
        /// The share of the light each layer hides: the sprays' twigs and leaves, then the crown's three depths,
        /// the further two with their pinholes counted as closed.
        let canopy: Data
        /// The sprays' branches' share; the crown's shadow from the sky; how free the sprays are; their leaves' ways.
        let extra: Data
        /// Four times the light through the pinholes of the crown's two further depths: round images of the
        /// light, which the shader lifts so they show.
        let pins: Data
    }

    /// The shade by a light whose image is `radii` texels to its edge at each layer (`image(radius:…)`), with
    /// the leaves of a Leaf cover out. About 0.1 s over a few cores; more when the light slants and its image is wide.
    func shade(cover: Double, radii: [Double], mask: SIMD4<Float>, term: SIMD2<Float>) -> Shade {
        let n = Self.texels, cut = Self.cut(cover)
        let images = radii.map { Self.image(radius: $0, mask: mask, term: term) }
        // What to see through which image: the sprays, their branches, the nearest crown; then each further depth's
        // open sky without its pinholes (gaps under about 0.9 of the light's image across), and its pinholes alone.
        var pictures: [(picture: [UInt8], layer: Int)] = [(ranks[0].map { $0 >= cut ? 255 : 0 }, 0), (wood, 0), (ranks[1].map { $0 >= cut ? 255 : 0 }, 1)]
        for layer in 2...3 {
            let open = ranks[layer].map { $0 >= cut ? UInt8(0) : 255 }
            let wide = Self.opened(open, radius: max(Int(0.45 * radii[layer]), 2))
            pictures.append((wide, layer))
            pictures.append((zip(open, wide).map { $0 & ~$1 }, layer))
        }
        var seen = [[Float]](repeating: [], count: pictures.count)
        seen.withUnsafeMutableBufferPointer { seen in
            nonisolated(unsafe) let seen = seen // each picture writes only its own place
            DispatchQueue.concurrentPerform(iterations: pictures.count) { i in seen[i] = Self.through(pictures[i].picture, images[pictures[i].layer]) }
        }
        var canopy = [UInt8](repeating: 255, count: n * n * 4), extra = canopy, pins = canopy
        func byte(_ v: Float) -> UInt8 { UInt8(min(max(v, 0), 1) * 255) }
        for row in 0..<n {
            for x in 0..<n {
                let (i, o) = ((n - 1 - row) * n + x, (row * n + x) * 4)
                (canopy[o], canopy[o + 1], canopy[o + 2], canopy[o + 3]) = (byte(seen[0][i]), byte(seen[2][i]), byte(1 - seen[3][i]), byte(1 - seen[5][i]))
                (extra[o], extra[o + 1], extra[o + 2], extra[o + 3]) = (byte(seen[1][i]), sky[i], free[i], way[i])
                (pins[o], pins[o + 1]) = (byte(4 * seen[4][i]), byte(4 * seen[6][i]))
            }
        }
        return Shade(canopy: Data(canopy), extra: Data(extra), pins: Data(pins))
    }
}

/// The tree and its shade as last made, shared by every Dappled Light scene (each display's and Settings' copy):
/// they show the same tree by the same light. Made on another thread and handed over with `landed`; a scene with
/// no view, in the render tests, waits for it. Nothing is kept once no scene holds it.
@MainActor enum DappledShade {
    /// What a scene asks for: the kind of tree, the Leaf cover, and the light's image at each layer.
    struct Light: Equatable, Sendable {
        var kind: Int, cover: Double, radii: [Double], mask: SIMD4<Float>, term: SIMD2<Float>
        /// The same for lights whose shade couldn't be told apart: the image within 3%, the Moon's bite or phase
        /// within a fiftieth of the disc.
        var key: String {
            func steps(_ v: SIMD4<Float>) -> String { (0..<4).map { String(Int((v[$0] * 50).rounded())) }.joined(separator: ",") }
            let shaped = mask.z > 0 || mask.w < 0.999
            return "\(kind) \(Int((cover * 50).rounded())) " + radii.map { String(Int((log($0) / log(1.03)).rounded())) }.joined(separator: ",")
                + (shaped ? " " + steps(mask) + " " + steps(SIMD4(term.x, term.y, 0, 0)) : "")
        }
    }

    struct Made {
        let key: String, tree: DappledTree, canopy: SKTexture, extra: SKTexture, pins: SKTexture
    }

    /// Posted when a shade a scene asked for has been made.
    static let landed = Notification.Name("dappled.shade")
    /// This launch's tree; `dappled.seed` (any whole number but 0, for the tests and pictures) rolls the same one
    /// every time.
    private static let rolled = UInt64.random(in: 1...UInt64.max)
    static var seed: UInt64 {
        let pinned = UserDefaults.standard.integer(forKey: "dappled.seed")
        return pinned > 0 ? UInt64(pinned) : rolled
    }

    private static weak var tree: DappledTree?
    private static weak var canopy: SKTexture?, extra: SKTexture?, pins: SKTexture?
    private static var made = "", treeSeed: UInt64 = 0, making = false, next: Light?

    /// The shade for `light`, if it's the last made and still held; else it is made, at once if `waiting` and
    /// otherwise on another thread, `landed` saying when.
    static func shade(for light: Light, waiting: Bool) -> Made? {
        if light.key == made, treeSeed == seed, let tree, let canopy, let extra, let pins {
            return Made(key: made, tree: tree, canopy: canopy, extra: extra, pins: pins)
        }
        let seed = seed, grown = tree.flatMap { $0.kind == light.kind && treeSeed == seed ? $0 : nil }
        if waiting {
            let tree = grown ?? DappledTree(kind: light.kind, seed: seed)
            return keep(tree, seed, light, tree.shade(cover: light.cover, radii: light.radii, mask: light.mask, term: light.term))
        }
        guard !making else { next = light; return nil }
        making = true
        Task.detached(priority: .userInitiated) {
            let tree = grown ?? DappledTree(kind: light.kind, seed: seed)
            let shade = tree.shade(cover: light.cover, radii: light.radii, mask: light.mask, term: light.term)
            await MainActor.run {
                making = false
                // (held here while the scenes that asked take it)
                let held = keep(tree, seed, light, shade)
                NotificationCenter.default.post(name: landed, object: nil)
                _ = held
                if let wanted = next, wanted.key != made { _ = Self.shade(for: wanted, waiting: false) }
                next = nil
            }
        }
        return nil
    }

    private static func keep(_ tree: DappledTree, _ seed: UInt64, _ light: Light, _ shade: DappledTree.Shade) -> Made {
        let textures = [shade.canopy, shade.extra, shade.pins].map { data -> SKTexture in
            let texture = SKTexture(data: data, size: CGSize(width: DappledTree.texels, height: DappledTree.texels))
            texture.filteringMode = .linear
            return texture
        }
        (Self.tree, treeSeed, made) = (tree, seed, light.key)
        (canopy, extra, pins) = (textures[0], textures[1], textures[2])
        return Made(key: made, tree: tree, canopy: textures[0], extra: textures[1], pins: textures[2])
    }
}

/// How Dappled Light's tree moves, after Canopy's (docs/canopy/research-motion.md): worked out on the CPU every
/// frame into a small texture the shader reads once a layer. A grid of corners over the wall, 0.4 m apart, each
/// moving on its own by four sines on each axis at random frequencies in four bands, amplitudes falling as
/// f^-0.65: broadband, with no common period, so nothing swings back on a beat. A block of corners for each layer
/// of the tree, so the layers slide over each other and the gaps between them open and close; and one more,
/// faster, for the leaves' own flutter. Each value 16 bits over ±0.2 m, across in red and green and up in blue
/// and alpha, which a linear filter blends exactly.
@MainActor final class DappledMotion {
    /// Metres between corners; corners across and up (the wall is 2.4 m across, and as tall as a portrait screen
    /// makes it); the blocks.
    nonisolated static let cell = 0.4, across = 8, up = 14, blocks = 5
    let field: SKMutableTexture
    private let corners: [(f: SIMD4<Double>, amp: SIMD4<Double>, across: SIMD4<Double>, up: SIMD4<Double>, comes: Double, when: Double)]
    private var texels = [UInt8](repeating: 128, count: DappledMotion.across * DappledMotion.up * DappledMotion.blocks * 4)
    private let half: SIMD2<Double>, rows: Int
    /// Which way the wind crosses the wall, and the phases of its swell, gusts and streaks.
    private let downwind: SIMD2<Double>, phases: [Double]

    /// `half`: half the wall's width and height, metres.
    init(half: SIMD2<Double>, seed: UInt64) {
        self.half = half
        rows = min(Int((half.y * 2 / Self.cell).rounded(.up)) + 2, Self.up)
        field = SKMutableTexture(size: CGSize(width: Self.across * Self.blocks, height: Self.up))
        field.filteringMode = .linear
        var rng = SplitMix(state: seed &* 77 &+ 5)
        let (slow, wide) = (SIMD4<Double>(0.05, 0.13, 0.35, 0.9), SIMD4<Double>(0.07, 0.17, 0.45, 0.7))
        let (fast, wider) = (SIMD4<Double>(1.2, 2.0, 3.2, 4.5), SIMD4<Double>(0.8, 1.2, 1.3, 1.5))
        func four(_ range: Range<Double>) -> SIMD4<Double> { SIMD4((0..<4).map { _ in Double.random(in: range, using: &rng) }) }
        corners = (0..<Self.across * Self.up * Self.blocks).map { i in
            let flutter = i >= Self.across * Self.up * 4
            let f = (flutter ? fast : slow) + (flutter ? wider : wide) * four(0..<1)
            let amp = SIMD4(f.indices.map { pow(f[$0], -0.65) })
            // (scaled so a corner's travel on each axis is about its layer's reach, RMS)
            return (f, amp / (amp * amp).sum().squareRoot() * 1.35, four(0..<2 * .pi), four(0..<2 * .pi),
                    .random(in: 0.15...0.45, using: &rng), .random(in: 0..<2 * .pi, using: &rng))
        }
        let way = Double.random(in: -0.4...0.4, using: &rng) + (Bool.random(using: &rng) ? 0 : .pi)
        downwind = SIMD2(cos(way), sin(way))
        phases = (0..<4).map { _ in Double.random(in: 0..<2 * .pi, using: &rng) }
    }

    /// The least wind it ever shows, m/s (Dave of Canopy, 2026-11-18: "just have there always be at least some
    /// subtle wind"), and the most: past it the twigs would reach further than the picture between two corners
    /// can be bent without drawing the leaves out.
    static let calm = 1.5, gale = 10.0

    /// How hard it blows at `time` over a point of the wall (metres from its middle), against the mean: a swell
    /// over a minute and gusts over a quarter of one, each crossing the wall downwind at 1.75 times the wind, with
    /// streaks a few seconds long that differ across it: 0.56 in a lull to 1.6 at the top of a gust (Canopy's
    /// `Breeze.strength`).
    func gust(_ time: Double, at point: SIMD2<Double>, mean: Double) -> Double {
        let t = time - simd_dot(point, downwind) / (1.75 * mean), across = simd_dot(point, SIMD2(-downwind.y, downwind.x))
        let streak = 0.13 * sin(2 * .pi * (t / 6.7 + across / 3.4) + phases[0]) * (0.6 + 0.4 * sin(2 * .pi * (t / 23 - across / 5.3) + phases[1]))
        let s = min(max(0.62 + 0.22 * sin(2 * .pi * t / 61 + phases[2]) + 0.16 * sin(2 * .pi * t / 17 + phases[3]) + streak, 0.35), 1)
        return s < 0.62 ? s / 0.62 : 1 + 0.6 * (s - 0.62) / 0.38
    }

    /// How far twigs and leaves reach in a wind of `u` m/s, against a light breeze's (2.2): as U^0.67, since a
    /// cherry tree's foliage moved "only by a factor of about 4" from 1 to 8 m/s (Tadrist et al. 2018).
    static func reach(_ u: Double) -> Double { pow(min(max(u, 0), gale) / 2.2, 0.67) }
    /// How hard leaves flutter: from 1.2 m/s and most of it by 2.6 (Tadrist: flutter starts at 1.35 m/s and
    /// saturates at 2.6), then half as fast as the reach, never over 1.3.
    static func flutter(_ u: Double) -> Double { min(simd_smoothstep(1.2, 2.6, u) * (0.45 + 0.55 * reach(u)), 1.3) }

    /// Sets every corner for `time`: `mean` the wind in m/s; `reaches` how far each layer moves in a light breeze
    /// and `flutter` how far a leaf does on its own, metres.
    func set(time: Double, mean: Double, reaches: [Double], flutter: Double) {
        for i in 0..<Self.across * rows {
            let (column, row) = (i % Self.across, i / Self.across)
            let u = mean * gust(time, at: SIMD2(Double(column), Double(row)) * Self.cell - half, mean: mean)
            for block in 0..<Self.blocks {
                let c = corners[(block * Self.up + row) * Self.across + column], w = 2 * .pi * c.f * time
                var (x, y) = (0.0, 0.0)
                for s in 0..<4 { (x, y) = (x + c.amp[s] * sin(w[s] + c.across[s]), y + c.amp[s] * sin(w[s] + c.up[s])) }
                let r = block < 4 ? reaches[block] * Self.reach(u) : flutter * Self.flutter(u) * (0.55 + 0.45 * sin(2 * .pi * c.comes * time + c.when))
                let o = (row * Self.across * Self.blocks + block * Self.across + column) * 4
                for (k, v) in [x * r, y * r].enumerated() {
                    let bits = UInt16(min(max((v + 0.2) / 0.4 * 65535, 0), 65535).rounded())
                    (texels[o + k * 2], texels[o + k * 2 + 1]) = (UInt8(bits >> 8), UInt8(bits & 255))
                }
            }
        }
        texels.withUnsafeBytes { buffer in
            nonisolated(unsafe) let bytes = buffer // taken before modifyPixelData returns (Meander's send)
            field.modifyPixelData { data, length in data?.copyMemory(from: bytes.baseAddress!, byteCount: min(length, bytes.count)) }
        }
    }
}
