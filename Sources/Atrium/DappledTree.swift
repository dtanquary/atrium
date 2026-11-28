import Accelerate
import ImageIO
import SpriteKit

/// The tree that shades Dappled Light's wall, as the light sees it: four layers of leaves, each a picture 3 m
/// square that tiles. The sprays, 1.2 m out, are twigs off a few branches with leaves along them; the crown, at
/// three depths behind them, clumps of smaller leaves along a few limbs, thin enough at their hearts that gaps are
/// left between the leaves. Maple, oak and beech are ambientCG's scans (CC0); birch, Japanese maple, bamboo, palm
/// and monstera are drawn (`drawn`), and bamboo, palm and monstera grow their own way (`Habit`).
///
/// Nothing here is blurred. `shade` sees each layer through the light's own image at that layer's distance, which
/// is what the Sun does: a leaf's edge softens by 0.0093 of its distance, and a gap smaller than that becomes a
/// round image of the Sun, a crescent in an eclipse. Made on another thread (about 0.6 s of a core).
final class DappledTree: Sendable {
    /// Texels across each layer's picture, and the metres it spans.
    static let texels = 1024, metres = 3.0
    /// How far each layer is from the wall, metres: the sprays, then three depths of crown.
    static let depths = [1.2, 2.4, 4.5, 8.0]

    /// How a kind grows: leaves along twigs and in clumps; bamboo's fans of narrow leaves off upright culms; a
    /// palm's fronds, leaflets down both sides of a bowed stalk; a big-leaved plant, a leaf to a long stalk.
    enum Habit { case broadleaf, fans, fronds, plant }
    /// A kind of tree: its leaves' cells of the atlas, how it grows, whether it keeps its leaves all year, how long
    /// its sprays' leaves are (metres) and its crown's against a maple's, how much of its length squared a leaf
    /// covers (a narrow blade little, so a clump needs more of them), and its twigs: how many a branch, and how far
    /// they hang (0 any way, 1 straight down).
    struct Kind: Sendable {
        var name: String, cells: [Int], habit = Habit.broadleaf, evergreen = false
        var leaf: ClosedRange<Double> = 0.08...0.13, crown = 1.0, fill = 0.33, twigs = 7, hang = 0.0
    }
    static let kinds = [
        Kind(name: "Maple", cells: Array(0..<6)), Kind(name: "Oak", cells: Array(6..<10)), Kind(name: "Beech", cells: Array(10..<16)),
        Kind(name: "Birch", cells: [16, 17], leaf: 0.05...0.075, crown: 0.7, twigs: 9, hang: 0.7),
        Kind(name: "Japanese maple", cells: [18, 19], leaf: 0.06...0.09, crown: 0.8, fill: 0.2, twigs: 8),
        Kind(name: "Bamboo", cells: [20, 21], habit: .fans, evergreen: true, leaf: 0.12...0.2, crown: 1.5, fill: 0.12),
        Kind(name: "Palm", cells: [22, 23], habit: .fronds, evergreen: true, leaf: 0.24...0.36),
        Kind(name: "Monstera", cells: [24, 25], habit: .plant, evergreen: true, leaf: 0.26...0.4),
    ]

    let kind: Int
    /// Each layer's leaves: 0 where there is none, else how soon the leaf there comes in as more leaves are out
    /// (254 the first; 255 the twigs, limbs and stalks, which are always there).
    let ranks: [[UInt8]]
    /// The sprays' branches, apart: they stay still while the twigs and leaves move. How free each point of the
    /// sprays is to move (none where a twig leaves its branch, all at its tip), and each leaf's own way in a
    /// flutter (128 none). The tree's shadow from the sky. And where each point of the sprays is from its own leaf's
    /// node, across and up, 128 none and 0.4 m to the whole range: a leaf turns about its node by it.
    let wood: [UInt8], free: [UInt8], way: [UInt8], sky: [UInt8], across: [UInt8], up: [UInt8]

    /// The share of the leaves shown at a Leaf cover of 0 to 1: a third to all of them, two thirds as it comes.
    static func share(_ cover: Double) -> Double { 0.35 + 0.65 * min(max(cover, 0), 1) }

    // MARK: - Leaves

    /// The leaves' atlas, white on black, 4 cells across and 8 down, 256 px each: the scans in the top half
    /// (`dappled-leaves.png`), the drawn leaves below. Each leaf's stem ends 3% up the middle of its cell.
    static func atlas() -> CGImage? {
        let context = CGContext(data: nil, width: 1024, height: 2048, bitsPerComponent: 8, bytesPerRow: 1024, space: CGColorSpaceCreateDeviceGray(),
                                bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        if let scans = CGImageSourceCreateWithURL(resource("dappled-leaves.png") as CFURL, nil).flatMap({ CGImageSourceCreateImageAtIndex($0, 0, nil) }) {
            context.draw(scans, in: CGRect(x: 0, y: 1024, width: 1024, height: 1024))
        }
        for cell in 16..<26 {
            context.saveGState()
            context.translateBy(x: Double(cell % 4 * 256), y: Double(2048 - (cell / 4 + 1) * 256))
            context.scaleBy(x: 256, y: 256)
            drawn(cell, in: context)
            context.restoreGState()
        }
        return context.makeImage()
    }

    /// A leaf with no scan, in a unit square, its stem's end at (0.5, 0.03) and its tip up.
    private static func drawn(_ cell: Int, in context: CGContext) {
        /// A narrow leaf from `base` to `tip`, `wide` of its length to each side at `at` of the way, bowed by `bow`.
        func lance(_ base: CGPoint, _ tip: CGPoint, wide: Double, at: Double = 0.38, bow: Double = 0) {
            let a = CGPoint(x: tip.x - base.x, y: tip.y - base.y), n = CGPoint(x: -a.y, y: a.x)
            func point(_ along: Double, _ out: Double) -> CGPoint { CGPoint(x: base.x + a.x * along + n.x * (out + bow), y: base.y + a.y * along + n.y * (out + bow)) }
            context.move(to: base)
            context.addCurve(to: tip, control1: point(at * 0.6, wide * 1.25), control2: point(at + 0.3, wide * 0.95))
            context.addCurve(to: base, control1: point(at + 0.3, -wide * 0.95), control2: point(at * 0.6, -wide * 1.25))
            context.fillPath()
        }
        func stalk(to y: Double) {
            context.setLineWidth(0.02)
            context.move(to: CGPoint(x: 0.5, y: 0.03))
            context.addLine(to: CGPoint(x: 0.5, y: y))
            context.strokePath()
        }
        context.setFillColor(gray: 1, alpha: 1)
        context.setStrokeColor(gray: 1, alpha: 1)
        context.setLineCap(.round)
        let other = cell % 2 == 1
        switch cell {
        case 16, 17: // birch: a small pointed leaf, widest near its wedge of a base, on a long stalk
            stalk(to: 0.24)
            lance(CGPoint(x: 0.5, y: 0.22), CGPoint(x: 0.5, y: 0.97), wide: other ? 0.3 : 0.34, at: 0.22, bow: other ? 0.02 : -0.015)
        case 18, 19: // Japanese maple: seven narrow lobes from the stalk's end, or five
            stalk(to: 0.26)
            let lobes: [(angle: Double, length: Double)] = other
                ? [(-100, 0.3), (-52, 0.52), (0, 0.7), (52, 0.52), (100, 0.3)]
                : [(-118, 0.24), (-78, 0.42), (-38, 0.6), (0, 0.71), (38, 0.6), (78, 0.42), (118, 0.24)]
            for lobe in lobes {
                let a = lobe.angle * .pi / 180
                lance(CGPoint(x: 0.5, y: 0.25), CGPoint(x: 0.5 + sin(a) * lobe.length, y: 0.25 + cos(a) * lobe.length), wide: 0.17, at: 0.45)
            }
        case 20, 21: // bamboo: a long blade to a fine point
            lance(CGPoint(x: 0.5, y: 0.03), CGPoint(x: 0.5, y: 0.97), wide: 0.08, at: 0.32, bow: other ? 0.035 : -0.02)
        case 22, 23: // a palm's leaflet, narrower still
            lance(CGPoint(x: 0.5, y: 0.03), CGPoint(x: 0.5, y: 0.97), wide: 0.042, at: 0.3, bow: other ? -0.03 : 0.02)
        default: // monstera: a heart, slit from its edge toward the midrib, with a few holes
            stalk(to: 0.2)
            for side in [-1.0, 1.0] {
                context.move(to: CGPoint(x: 0.5, y: 0.2))
                context.addCurve(to: CGPoint(x: 0.5 + side * 0.42, y: 0.48), control1: CGPoint(x: 0.5 + side * 0.2, y: 0.03), control2: CGPoint(x: 0.5 + side * 0.48, y: 0.2))
                context.addCurve(to: CGPoint(x: 0.5, y: 0.97), control1: CGPoint(x: 0.5 + side * 0.38, y: 0.76), control2: CGPoint(x: 0.5 + side * 0.14, y: 0.9))
                context.fillPath()
            }
            context.setFillColor(gray: 0, alpha: 1)
            for side in [-1.0, 1.0] {
                for (i, y) in (other ? [0.3, 0.46, 0.62] : [0.26, 0.4, 0.54, 0.68]).enumerated() {
                    let rise = 0.1 + 0.02 * Double(i)
                    context.move(to: CGPoint(x: 0.5 + side * 0.09, y: y))
                    context.addLine(to: CGPoint(x: 0.5 + side * 0.6, y: y + rise + 0.035))
                    context.addLine(to: CGPoint(x: 0.5 + side * 0.6, y: y + rise - 0.03))
                    context.fillPath()
                    if i < 2 { context.fillEllipse(in: CGRect(x: 0.5 + side * 0.1 - 0.02, y: y + 0.075, width: 0.04, height: 0.028)) }
                }
            }
        }
    }

    init(kind: Int, seed: UInt64) {
        self.kind = kind
        let n = Self.texels, metres = Self.metres, sort = Self.kinds[kind]
        var rng = SplitMix(state: seed &+ UInt64(kind) &* 7919)
        // Each leaf as a small stencil (white paints), for filling its shape with a value.
        let atlas = Self.atlas()
        let stencils = sort.cells.map { cell -> CGImage? in
            let context = CGContext(data: nil, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 64, space: CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: CGImageAlphaInfo.none.rawValue)!
            context.interpolationQuality = .high
            if let leaf = atlas?.cropping(to: CGRect(x: cell % 4 * 256, y: cell / 4 * 256, width: 256, height: 256)) {
                context.draw(leaf, in: CGRect(x: 0, y: 0, width: 64, height: 64))
            }
            return context.makeImage()
        }

        func canvas(grey: Double = 0, colour: Bool = false) -> CGContext {
            let context = CGContext(data: nil, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * (colour ? 4 : 1),
                                    space: colour ? CGColorSpaceCreateDeviceRGB() : CGColorSpaceCreateDeviceGray(),
                                    bitmapInfo: colour ? CGImageAlphaInfo.noneSkipLast.rawValue : CGImageAlphaInfo.none.rawValue)!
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
        /// A leaf, its stem's end at `at`, pointing along `angle`, `length` long, one of the kind's (`cell`); when
        /// it comes in, how free it is, its way in a flutter.
        struct Mark { var cell: Int, at: CGPoint, angle: Double, length: Double, rank: Double, free = 1.0, way = 0.5 }
        /// A leaf's shape filled with a colour, `grown` times its size about its middle; wrapped, so the layer tiles.
        func leaf(_ context: CGContext, _ mark: Mark, _ colour: CGColor, grown: Double = 1) {
            guard let stencil = stencils[mark.cell] else { return }
            let side = mark.length * 256 / 240
            for dx in [-metres, 0, metres] {
                for dy in [-metres, 0, metres] where mark.at.x + dx > -0.5 && mark.at.x + dx < metres + 0.5 && mark.at.y + dy > -0.5 && mark.at.y + dy < metres + 0.5 {
                    context.saveGState()
                    context.translateBy(x: mark.at.x + dx, y: mark.at.y + dy)
                    context.rotate(by: mark.angle - .pi / 2)
                    let rect = CGRect(x: -side / 2 * grown, y: side * 0.47 - side / 2 * grown, width: side * grown, height: side * grown)
                    context.clip(to: rect, mask: stencil)
                    context.setFillColor(colour)
                    context.fill(rect)
                    context.restoreGState()
                }
            }
        }
        func grey(_ value: Double) -> CGColor { CGColor(gray: value, alpha: 1) }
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
        func rank() -> Double { Double(Int.random(in: 1...253, using: &rng)) / 255 }
        func cell() -> Int { Int.random(in: 0..<sort.cells.count, using: &rng) }
        func anywhere() -> CGPoint { CGPoint(x: .random(in: 0..<metres, using: &rng), y: .random(in: 0..<metres, using: &rng)) }
        func step(_ from: CGPoint, _ heading: Double, _ length: Double) -> CGPoint { CGPoint(x: from.x + cos(heading) * length, y: from.y + sin(heading) * length) }
        /// A stalk that moves: a line from `from` to `to`, none of it free where it starts and `free` of it at its end.
        struct Stalk { var from: CGPoint, to: CGPoint, width: Double, free = 1.0 }
        /// A palm's frond from `at` along `heading`: its stalk in pieces, bowing, and leaflets down both sides,
        /// longest in its middle, lying forward toward its tip.
        func frond(at: CGPoint, heading: Double, long: Double, rank: Double) -> (stalks: [Stalk], marks: [Mark]) {
            var (stalks, marks, here, way): ([Stalk], [Mark], CGPoint, Double) = ([], [], at, heading)
            let bow = Double.random(in: -0.5...0.5, using: &rng), pieces = Int(long / 0.03), most = Double.random(in: sort.leaf, using: &rng)
            for i in 0..<pieces {
                let s = Double(i) / Double(pieces), next = step(here, way, long / Double(pieces))
                stalks.append(Stalk(from: here, to: next, width: 0.012 - 0.008 * s, free: pow(s + 1 / Double(pieces), 1.3) * 0.9))
                if s > 0.1 {
                    for side in [-1.0, 1.0] {
                        marks.append(Mark(cell: cell(), at: next, angle: way + side * (1.05 - 0.6 * s) + .random(in: -0.08...0.08, using: &rng),
                                          length: most * (0.35 + 0.65 * sin(.pi * (0.1 + 0.85 * s))), rank: min(rank + .random(in: 0...0.02, using: &rng), 253.0 / 255),
                                          free: min(pow(s, 1.3) * 0.9 + 0.1, 1), way: .random(in: 0...1, using: &rng)))
                    }
                }
                (here, way) = (next, way + bow / Double(pieces))
            }
            return (stalks, marks)
        }

        // The sprays, by how the kind grows: what stays still (`branches`), the stalks that move, and the leaves.
        let sprays = canvas(), branches = canvas(), freedom = canvas(), ways = canvas(grey: 0.5), ids = canvas(colour: true)
        ids.setShouldAntialias(false)
        ids.interpolationQuality = .none
        var marks: [Mark] = [], stalks: [Stalk] = []
        switch sort.habit {
        case .broadleaf:
            // Twigs off a few wandering branches, leaves alternate along each twig and one at its tip.
            for _ in 0..<5 {
                var at = anywhere(), heading = Double.random(in: 0..<(2 * .pi), using: &rng)
                for _ in 0..<sort.twigs {
                    heading += .random(in: -0.5...0.5, using: &rng)
                    let twig = Double.random(in: 0.18...0.4, using: &rng), side: Double = Bool.random(using: &rng) ? 1 : -1
                    var out = heading + side * .random(in: 0.5...1.1, using: &rng)
                    out += sort.hang * (-.pi / 2 - out).remainder(dividingBy: 2 * .pi)
                    let tip = step(at, out, twig)
                    stalks.append(Stalk(from: at, to: tip, width: 0.004))
                    var k = 0.25
                    while k < 1 {
                        let flip: Double = Int(k * 10) % 2 == 0 ? 1 : -1
                        marks.append(Mark(cell: cell(), at: step(at, out, twig * k), angle: out + flip * .random(in: 0.5...1.0, using: &rng),
                                          length: .random(in: sort.leaf, using: &rng), rank: rank(), free: min(pow(k, 1.3) + 0.12, 1), way: .random(in: 0...1, using: &rng)))
                        // (a side shoot under each leaf, which is what a bare twig keeps)
                        stalks.append(Stalk(from: marks.last!.at, to: step(marks.last!.at, marks.last!.angle, .random(in: 0.03...0.07, using: &rng)), width: 0.002,
                                            free: marks.last!.free))
                        k += .random(in: 0.14...0.24, using: &rng)
                    }
                    marks.append(Mark(cell: cell(), at: tip, angle: out + .random(in: -0.2...0.2, using: &rng), length: .random(in: sort.leaf, using: &rng),
                                      rank: rank(), way: .random(in: 0...1, using: &rng)))
                    let next = step(at, heading, .random(in: 0.15...0.3, using: &rng))
                    line(branches, from: at, to: next, width: 0.012)
                    at = next
                }
            }
        case .fans:
            // Upright culms with a ring at each node, and off them thin branches that droop, a fan of blades at
            // each one's end and along it.
            for _ in 0..<2 {
                let x = Double.random(in: 0..<metres, using: &rng)
                line(branches, from: CGPoint(x: x, y: 0), to: CGPoint(x: x, y: metres), width: 0.024)
                var y = Double.random(in: 0...0.3, using: &rng)
                while y < metres {
                    line(branches, from: CGPoint(x: x - 0.003, y: y), to: CGPoint(x: x + 0.003, y: y), width: 0.012)
                    for _ in 0..<Int.random(in: 0...2, using: &rng) {
                        var (at, way) = (CGPoint(x: x, y: y), Double.random(in: 0.3...1.2, using: &rng) * (Bool.random(using: &rng) ? 1 : -1) + .pi / 2)
                        let long = Double.random(in: 0.35...0.7, using: &rng)
                        for i in 0..<6 {
                            let next = step(at, way, long / 6), s = Double(i + 1) / 6
                            stalks.append(Stalk(from: at, to: next, width: 0.005 - 0.003 * s, free: pow(s, 1.3)))
                            if i % 2 == 1 {
                                for _ in 0..<Int.random(in: 3...5, using: &rng) {
                                    marks.append(Mark(cell: cell(), at: next, angle: way - 0.5 * sin(way) + .random(in: -0.9...0.9, using: &rng) - 0.4,
                                                      length: .random(in: sort.leaf, using: &rng), rank: rank(), free: pow(s, 1.3), way: .random(in: 0...1, using: &rng)))
                                }
                            }
                            (at, way) = (next, way - 0.12 * cos(way) - 0.1) // drooping
                        }
                    }
                    y += .random(in: 0.22...0.3, using: &rng)
                }
            }
        case .fronds:
            for _ in 0..<3 {
                let made = frond(at: anywhere(), heading: .random(in: 0..<(2 * .pi), using: &rng), long: .random(in: 1...1.5, using: &rng), rank: rank())
                stalks += made.stalks
                marks += made.marks
            }
        case .plant:
            // A few big leaves, each at the end of a long stalk from one of two crowns.
            for _ in 0..<2 {
                let crown = anywhere()
                for _ in 0..<Int.random(in: 3...4, using: &rng) {
                    let way = Double.random(in: 0..<(2 * .pi), using: &rng), end = step(crown, way, .random(in: 0.35...0.8, using: &rng))
                    stalks.append(Stalk(from: crown, to: end, width: 0.008))
                    marks.append(Mark(cell: cell(), at: end, angle: way + .random(in: -0.5...0.5, using: &rng), length: .random(in: sort.leaf, using: &rng),
                                      rank: rank(), way: .random(in: 0...1, using: &rng)))
                }
            }
        }
        marks.sort { $0.rank < $1.rank } // the leaves that come in first drawn last, so they are never hidden by a later one
        // Grown shapes first, so the open wall beside a leaf or a stalk moves with it; then each over its own place.
        for grown in [true, false] {
            for stalk in stalks {
                for i in 0..<8 {
                    func point(_ t: Double) -> CGPoint { CGPoint(x: stalk.from.x + (stalk.to.x - stalk.from.x) * t, y: stalk.from.y + (stalk.to.y - stalk.from.y) * t) }
                    let (a, b) = (Double(i) / 8, Double(i + 1) / 8)
                    line(freedom, from: point(a), to: point(b), width: grown ? 0.03 : stalk.width + 0.002, value: stalk.free * pow(b, 1.3))
                }
            }
            for (i, mark) in marks.enumerated() {
                leaf(freedom, mark, grey(mark.free), grown: grown ? 1.5 : 1)
                leaf(ways, mark, grey(mark.way), grown: grown ? 1.5 : 1)
                leaf(ids, mark, CGColor(red: Double((i + 1) & 255) / 255, green: Double((i + 1) >> 8) / 255, blue: 0, alpha: 1), grown: grown ? 1.5 : 1)
            }
        }
        for mark in marks { leaf(sprays, mark, grey(mark.rank)) }
        for stalk in stalks { line(sprays, from: stalk.from, to: stalk.to, width: stalk.width) }
        var layers = [pixels(sprays)]
        wood = pixels(branches)
        free = Self.blurred(pixels(freedom), radius: 2, passes: 2)
        way = Self.blurred(pixels(ways), radius: 2, passes: 2)
        // Where each point is from its own leaf's node, by whose leaf it is.
        var (span, rise) = ([UInt8](repeating: 128, count: n * n), [UInt8](repeating: 128, count: n * n))
        let whose = UnsafeBufferPointer(start: ids.data!.assumingMemoryBound(to: UInt8.self), count: n * n * 4), texel = metres / Double(n)
        for y in 0..<n {
            for x in 0..<n {
                let id = Int(whose[(y * n + x) * 4]) | Int(whose[(y * n + x) * 4 + 1]) << 8
                guard id > 0, id <= marks.count else { continue }
                let node = marks[id - 1].at // rows are top first
                let dx = ((Double(x) + 0.5) * texel - node.x).remainder(dividingBy: metres), dy = ((Double(n - y) - 0.5) * texel - node.y).remainder(dividingBy: metres)
                (span[y * n + x], rise[y * n + x]) = (UInt8(min(max(dx / 0.4 + 0.5, 0), 1) * 255), UInt8(min(max(dy / 0.4 + 0.5, 0), 1) * 255))
            }
        }
        (across, up) = (Self.blurred(span, radius: 2, passes: 2), Self.blurred(rise, radius: 2, passes: 2))

        // The crown, at three depths: each its limbs, a clump's radius, how many leaves deep a clump is when every
        // leaf is out, and its leaves' size (the furthest finer, so its gaps are pinholes).
        // And how thick its wood is against the nearest's: limbs further up the tree are thicker, and blurred as
        // they are from there, thin ones would leave nothing of a bare tree.
        let plans: [(limbs: Int, radius: ClosedRange<Double>, deep: Double, size: Double, wood: Double)] = [
            (3, 0.08...0.2, 1.35, 1, 1), (4, 0.12...0.28, 3.0, 0.85, 2), (4, 0.15...0.35, 4.3, 0.6, 3.2),
        ]
        /// A bough from `from`: it forks twice, each fork shorter, thinner and off to one side, so a bare clump is
        /// branching wood and not spokes.
        func bough(_ limbs: inout [Stalk], from: CGPoint, heading: Double, long: Double, width: Double, forks: Int) {
            let end = step(from, heading, long)
            limbs.append(Stalk(from: from, to: end, width: width))
            guard forks > 0 else { return }
            for side in [-1.0, 1.0] {
                bough(&limbs, from: end, heading: heading + side * .random(in: 0.25...0.8, using: &rng), long: long * .random(in: 0.6...0.85, using: &rng),
                      width: width * 0.7, forks: forks - 1)
            }
        }
        for plan in plans {
            let context = canvas()
            var marks: [Mark] = [], limbs: [Stalk] = []
            switch sort.habit {
            case .broadleaf, .fans:
                for _ in 0..<plan.limbs {
                    var at = anywhere(), heading = Double.random(in: 0..<(2 * .pi), using: &rng)
                    for _ in 0..<6 {
                        let radius = Double.random(in: plan.radius, using: &rng), size = plan.size * sort.crown
                        // Three lobes to a clump, so its edge isn't a circle; each thins toward its own edge, and has
                        // its own twigs, which are what is left of it in winter.
                        let lobes = (0..<3).map { _ in step(at, .random(in: 0..<(2 * .pi), using: &rng), radius * .random(in: 0.2...0.55, using: &rng)) }
                        for lobe in lobes {
                            let toward = atan2(lobe.y - at.y, lobe.x - at.x)
                            limbs.append(Stalk(from: at, to: lobe, width: 0.008 * plan.wood))
                            bough(&limbs, from: lobe, heading: toward + .random(in: -0.5...0.5, using: &rng), long: radius * 0.32, width: 0.006 * plan.wood, forks: 2)
                        }
                        for i in 0..<Int(plan.deep * .pi * radius * radius / (sort.fill * 0.08 * 0.08 * size * size)) {
                            let r = radius * 0.75 * pow(Double.random(in: 0...1, using: &rng), 0.62), a = Double.random(in: 0..<(2 * .pi), using: &rng)
                            // (bamboo's blades hang)
                            let angle = sort.habit == .fans ? -.pi / 2 + .random(in: -1.1...1.1, using: &rng) : a + .random(in: -1...1, using: &rng)
                            marks.append(Mark(cell: cell(), at: step(lobes[i % 3], a, r), angle: angle, length: .random(in: 0.06...0.1, using: &rng) * size, rank: rank()))
                        }
                        heading += .random(in: -0.9...0.9, using: &rng)
                        let next = step(at, heading, radius * .random(in: 0.9...1.5, using: &rng))
                        limbs.append(Stalk(from: at, to: next, width: 0.011 * plan.wood))
                        at = next
                    }
                }
                if sort.habit == .fans {
                    let x = Double.random(in: 0..<metres, using: &rng)
                    limbs.append(Stalk(from: CGPoint(x: x, y: 0), to: CGPoint(x: x, y: metres), width: 0.022))
                }
            case .fronds:
                for _ in 0..<plan.limbs + 3 {
                    let made = frond(at: anywhere(), heading: .random(in: 0..<(2 * .pi), using: &rng), long: .random(in: 1...1.5, using: &rng), rank: rank())
                    limbs += made.stalks
                    marks += made.marks
                }
            case .plant:
                for _ in 0..<plan.limbs {
                    let crown = anywhere()
                    for _ in 0..<Int.random(in: 4...6, using: &rng) {
                        let way = Double.random(in: 0..<(2 * .pi), using: &rng), end = step(crown, way, .random(in: 0.35...0.8, using: &rng))
                        limbs.append(Stalk(from: crown, to: end, width: 0.008))
                        marks.append(Mark(cell: cell(), at: end, angle: way + .random(in: -0.5...0.5, using: &rng), length: .random(in: sort.leaf, using: &rng), rank: rank()))
                    }
                }
            }
            marks.sort { $0.rank < $1.rank }
            for mark in marks { leaf(context, mark, grey(mark.rank)) }
            for limb in limbs { line(context, from: limb.from, to: limb.to, width: limb.width) }
            layers.append(pixels(context))
        }
        ranks = layers

        // The tree's shadow from the sky, for when there's no sun: every layer in summer leaf blurred about 12 cm,
        // and the nearer two about 3 cm over it, so something of the tree's own shape is left. The sky, a huge
        // source, would really blur a tree this far out over metres into an even grey; this keeps it readable
        // under cloud. Each scaled so its densest tenth is all of it, whatever the roll.
        let cut = Self.cut(Self.share(0.5))
        func soft(_ depths: Range<Int>, _ radius: Int) -> [Double] {
            let shade = Self.blurred((0..<n * n).map { i in layers[depths].contains { $0[i] >= cut } ? UInt8(255) : 0 }, radius: radius, passes: 3)
            let dense = max(Double(shade.sorted()[shade.count * 9 / 10]), 1)
            return shade.map { min(Double($0) / dense, 1) }
        }
        let (far, near) = (soft(0..<4, 20), soft(0..<2, 5))
        sky = (0..<n * n).map { UInt8(max(0.8 * far[$0], 0.55 * near[$0]) * 255) }
    }

    /// The rank a leaf has to have to show when `leaves` of them are out: none of them at 0, the twigs still.
    private static func cut(_ leaves: Double) -> UInt8 { UInt8(min(max(1 + 254 * (1 - leaves), 1), 255)) }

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
        /// The share of the light each layer hides: the sprays' twigs and leaves, then the crown's three depths.
        let canopy: Data
        /// The sprays' branches' share; the crown's shadow from the sky; how free the sprays are; their leaves' ways.
        let extra: Data
        /// Twice the light through the pinholes of the crown's two further depths: round images of the
        /// light, which the shader lifts so they show; and where each point of the sprays is from its leaf's node.
        let pins: Data
    }

    /// The shade by a light whose image is `radii` texels to its edge at each layer (`image(radius:…)`), with
    /// `leaves` of the leaves out, 0 to 1 (the Leaf cover's share, less the season's). About 0.1 s over a few
    /// cores; more when the light slants and its image is wide.
    func shade(leaves: Double, radii: [Double], mask: SIMD4<Float>, term: SIMD2<Float>) -> Shade {
        let n = Self.texels, cut = Self.cut(leaves)
        let images = radii.map { Self.image(radius: $0, mask: mask, term: term) }
        // What to see through which image: the sprays, their branches, the nearest crown; then each further depth's
        // open sky, and its pinholes alone (gaps under about 0.9 of the light's image across).
        var pictures: [(picture: [UInt8], layer: Int)] = [(ranks[0].map { $0 >= cut ? 255 : 0 }, 0), (wood, 0), (ranks[1].map { $0 >= cut ? 255 : 0 }, 1)]
        for layer in 2...3 {
            let open = ranks[layer].map { $0 >= cut ? UInt8(0) : 255 }
            let wide = Self.opened(open, radius: max(Int(0.45 * radii[layer]), 2))
            pictures.append((open, layer))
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
                (pins[o], pins[o + 1], pins[o + 2], pins[o + 3]) = (byte(2 * seen[4][i]), byte(2 * seen[6][i]), across[i], up[i])
            }
        }
        return Shade(canopy: Data(canopy), extra: Data(extra), pins: Data(pins))
    }
}

/// The tree and its shade as last made, shared by every Dappled Light scene (each display's and Settings' copy):
/// they show the same tree by the same light. Made on another thread and handed over with `landed`; a scene with
/// no view, in the render tests, waits for it. Nothing is kept once no scene holds it.
@MainActor enum DappledShade {
    /// What a scene asks for: the kind of tree, the share of its leaves out, and the light's image at each layer.
    struct Light: Equatable, Sendable {
        var kind: Int, leaves: Double, radii: [Double], mask: SIMD4<Float>, term: SIMD2<Float>
        /// The same for lights whose shade couldn't be told apart: the image within 3%, the Moon's bite or phase
        /// within a fiftieth of the disc.
        var key: String {
            func steps(_ v: SIMD4<Float>) -> String { (0..<4).map { String(Int((v[$0] * 50).rounded())) }.joined(separator: ",") }
            let shaped = mask.z > 0 || mask.w < 0.999
            return "\(kind) \(Int((leaves * 100).rounded())) " + radii.map { String(Int((log($0) / log(1.03)).rounded())) }.joined(separator: ",")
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
            return keep(tree, seed, light, tree.shade(leaves: light.leaves, radii: light.radii, mask: light.mask, term: light.term))
        }
        guard !making else { next = light; return nil }
        making = true
        Task.detached(priority: .userInitiated) {
            let tree = grown ?? DappledTree(kind: light.kind, seed: seed)
            let shade = tree.shade(leaves: light.leaves, radii: light.radii, mask: light.mask, term: light.term)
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
    let downwind: SIMD2<Double>
    private let phases: [Double]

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
