import Accelerate
import Metal
import SpriteKit

@MainActor func blackHole(size: CGSize) -> SKScene { BlackHole(size: size) }

/// How light bends round a black hole that doesn't spin, as two small tables that depend on nothing but the hole
/// itself, so one pair serves every view. A ray stays in one plane and its shape depends on one number, `e`, one over
/// how far off centre it was aimed: (du/dφ)² = e² − u²(1 − u), with u one over the distance. The method is Eric
/// Bruneton's ("Real-time High-Quality Rendering of Non-Rotating Black Holes", 2020, arxiv.org/abs/2010.08735), cut
/// down for a camera that stays far out; docs/black-hole.md has it step by step.
///
/// Lengths are in Schwarzschild radii: the horizon is at 1, light circles at 1.5, the innermost stable orbit (the
/// disc's inner edge) is at 3, and a ray aimed nearer than √27/2 is swallowed.
enum Bending {
    /// A ray is swallowed when e² is more than this.
    static let swallowed = 4.0 / 27
    /// Table A is this many columns of `e` by rows of angle; table B this many values of `e`.
    static let raysSize = (across: 256, up: 128), turnsSize = 1024
    /// Table B holds the turn less a quarter circle (what a straight line would make), over this.
    static let turnsScale = 8.0

    /// A little more than a ray from infinity turns through before it's nearest the hole or inside the innermost
    /// orbit, whichever comes first: table A's rows run from no turn to this. (Bruneton's bound, as is table A's
    /// column for `e`, 1/(1 + 6e²): github.com/ebruneton/black_hole_shader, functions.glsl, BSD 3-Clause.)
    static func furthestTurn(_ e2: Double) -> Double { (1 + e2) / (1.0 / 3 + 2 * e2 * e2.squareRoot()) }

    /// One over the distance along a ray from infinity after it has turned through each of `turns` (rising), by
    /// Runge-Kutta on u″ = 1.5u² − u. Stops counting at 2, long since swallowed.
    static func ray(_ e: Double, at turns: [Double]) -> [Double] {
        var (u, slope, turned) = (0.0, e, 0.0)
        func bend(_ u: Double) -> Double { 1.5 * u * u - u }
        return turns.map { turn in
            guard u < 2 else { return 2 }
            let steps = max(1, Int(((turn - turned) / 0.002).rounded(.up))), h = (turn - turned) / Double(steps)
            for _ in 0..<steps where u < 2 {
                let (a1, b1) = (slope, bend(u))
                let (a2, b2) = (slope + 0.5 * h * b1, bend(u + 0.5 * h * a1))
                let (a3, b3) = (slope + 0.5 * h * b2, bend(u + 0.5 * h * a2))
                let (a4, b4) = (slope + h * b3, bend(u + h * a3))
                u += h / 6 * (a1 + 2 * a2 + 2 * a3 + a4)
                slope += h / 6 * (b1 + 2 * b2 + 2 * b3 + b4)
            }
            turned = turn
            return min(u, 2)
        }
    }

    /// The turn a ray that escapes has made, from infinity, by the time it's nearest the hole. That nearest point,
    /// uA, is the smallest positive root of e² = u²(1 − u) (Bruneton's eq. 9); writing u = uA(1 − s²) takes the
    /// square-root blow-up there out of ∫ du/√(e² − u² + u³), which is then summed at 2,000 midpoints.
    static func turnToNearest(_ e2: Double) -> Double {
        let nearest = 1.0 / 3 + 2.0 / 3 * sin(asin(min(max(2 * e2 / swallowed - 1, -1), 1)) / 3), n = 2000
        return (0..<n).reduce(0.0) { sum, i in
            let s = (Double(i) + 0.5) / Double(n), u = nearest * (1 - s * s)
            return sum + 2 * nearest.squareRoot() / (-(u * u + (nearest - 1) * u + nearest * (nearest - 1))).squareRoot()
        } / Double(n)
    }

    /// Where table B keeps a ray's `e`, 0 to 1: stretched so the turn's logarithmic blow-up at the shadow's edge
    /// (column 0) becomes a gentle curve (Bruneton's stretch, over half its range).
    static func turnsColumn(_ e2: Double) -> Double { 1 - 2 * (max(-log(max(1 - e2 / swallowed, 1e-30)), 0) / 50).squareRoot() }

    /// Table A, one over the distance (capped at ½, over ½) for each `e` across and angle up, rows from no turn.
    static let rays: [Double] = {
        let (w, h) = raysSize
        var table = [Double](repeating: 0, count: w * h)
        for i in 0..<w {
            let x = Double(i) / Double(w - 1), rows = (0..<h).map { Double($0) / Double(h - 1) }
            // A ray aimed dead at the hole (x = 0, e infinite) comes to u = e sin φ, half its row in these
            // coordinates; one infinitely far off (x = 1) never comes near.
            let column = x == 0 ? rows.map { $0 / 2 } : x == 1 ? rows.map { _ in 0 }
                : ray(((1 / x - 1) / 6).squareRoot(), at: rows.map { $0 * furthestTurn((1 / x - 1) / 6) })
            for j in 0..<h { table[j * w + i] = min(column[j], 0.5) * 2 }
        }
        return table
    }()

    /// Table B, the turn to the nearest point for each `e` (see `turnsColumn`), less a quarter circle, over `turnsScale`.
    static let turns: [Double] = (0..<turnsSize).map { i in
        let x = Double(i) / Double(turnsSize - 1)
        guard x < 1 else { return 0 }
        let fromEdge = (1 - x) / 2
        return min(max((turnToNearest(swallowed * (1 - exp(-50 * fromEdge * fromEdge))) - .pi / 2) / turnsScale, 0), 1)
    }

    /// A table as RGBA bytes for a texture, each value 0...1 spread over `bytes` channels so the GPU's own smoothing
    /// between entries still gives the right answer: the first holds the value rounded to a byte, each next one
    /// what that rounding left over, centred on a half. The shader adds them back: hi + (lo − ½)/255, and so on.
    static func packed(_ table: [Double], bytes: Int) -> [UInt8] {
        var out = [UInt8](repeating: 255, count: table.count * 4)
        for (i, value) in table.enumerated() {
            var rest = value * 255
            for c in 0..<bytes {
                let byte = rest.rounded()
                out[i * 4 + c] = UInt8(min(max(byte, 0), 255))
                rest = (rest - byte + 0.5) * 255
            }
        }
        return out
    }
}

/// The colour of a glowing body by its temperature, as a screen shows it: Planck's spectrum through the eye's three
/// responses (the CIE 1931 curves in Wyman, Sloan & Shirley's analytic fit, jcgt.org/published/0002/02/01) to sRGB,
/// its strongest channel at full. Below about 1,900 K the true colour is redder than a screen can show and is
/// clipped to its nearest.
enum BlackBody {
    /// Where the colour sits on the CIE chart (x, y).
    static func chromaticity(_ kelvin: Double) -> SIMD2<Double> {
        let c = seen(kelvin)
        return [c.x, c.y] / (c.x + c.y + c.z)
    }

    /// CIE X, Y, Z of the glow, to any scale.
    private static func seen(_ kelvin: Double) -> SIMD3<Double> {
        func lobe(_ nm: Double, _ peak: Double, _ below: Double, _ above: Double) -> Double {
            let t = (nm - peak) / (nm < peak ? below : above)
            return exp(-0.5 * t * t)
        }
        return stride(from: 380.0, through: 780, by: 5).reduce(SIMD3<Double>.zero) { sum, nm in
            let glow = 1 / (pow(nm / 500, 5) * (exp(1.4388e7 / (nm * kelvin)) - 1)) // Planck, wavelength in nm
            return sum + glow * SIMD3(1.056 * lobe(nm, 599.8, 37.9, 31.0) + 0.362 * lobe(nm, 442.0, 16.0, 26.7) - 0.065 * lobe(nm, 501.1, 20.4, 26.2),
                                      0.821 * lobe(nm, 568.8, 46.9, 40.5) + 0.286 * lobe(nm, 530.9, 16.3, 31.1),
                                      1.217 * lobe(nm, 437.0, 11.8, 36.0) + 0.681 * lobe(nm, 459.0, 26.0, 13.8))
        }
    }

    /// The colour as sRGB values, the strongest 1.
    static func colour(_ kelvin: Double) -> SIMD3<Double> {
        let c = seen(kelvin)
        var rgb = SIMD3(3.2406 * c.x - 1.5372 * c.y - 0.4986 * c.z, -0.9689 * c.x + 1.8758 * c.y + 0.0415 * c.z,
                        0.0557 * c.x - 0.2040 * c.y + 1.0570 * c.z)
        rgb = pointwiseMax(rgb, .zero) / rgb.max()
        func encoded(_ c: Double) -> Double { c <= 0.0031308 ? 12.92 * c : 1.055 * pow(c, 1 / 2.4) - 0.055 }
        return [encoded(rgb.x), encoded(rgb.y), encoded(rgb.z)]
    }

    /// The shader's table of them: 256 colours from `coldest` to `hottest`, evenly spaced in the temperature's log.
    static let coldest = 500.0, hottest = 40000.0
    static let table: [UInt8] = (0..<256).flatMap { i in
        let c = colour(coldest * pow(hottest / coldest, Double(i) / 255))
        return [c.x, c.y, c.z, 1].map { UInt8(($0 * 255).rounded()) }
    }
}

/// A black hole with a thin disc of glowing gas turning round it, all of it bent by the hole's gravity: the far side
/// of the disc lifts into a hump over the shadow, its underside shows as a ring below, and the side turning toward
/// us is the brighter. Seen nearly edge on, from afar or from low over the disc (`View`). The gas is hottest a little out from the disc's inner
/// edge and cools outward, and its colour is that of a glowing body at each temperature; the three disc colours
/// are three temperatures. Streaks in it are knots of gas drawn out by the disc's own shear: the inside laps the
/// outside, so each knot winds into an arc, and new ones are born as the old thin away.
final class BlackHole: SKScene, BatteryPaced {
    /// The view: how far out the camera is, how far it's tilted from the disc's axis (90° is edge on), where the
    /// disc ends, and the field of view across the screen. The size slider is the field.
    struct View: Equatable {
        var distance = 40.0, tilt = 84.0, outer = 11.0, field = 56.0
        /// Where the hole sits on the screen, from the left and from the bottom: the middle, from afar.
        var centre = SIMD2(0.5, 0.5)
        /// Whether the disc is a deck of cloud that runs out past the camera (see `over`), and how fast its clock
        /// runs for a given Speed.
        var deck = false, pace = 1.0

        /// From low over the disc, after Ryan Smith's animation of a black hole seen from just above its disc
        /// (docs/black-hole.md, Over the disc). The camera is as far out as from afar but 2.5° above the disc's
        /// plane, not 6, and the disc runs out to 200 radii, five times as far as the camera: so it passes under
        /// the camera and fills the lower half of the picture as a floor of cloud, with the hole up and to the
        /// left. The picture's middle is moved there; the camera isn't turned, so the hole is still dead ahead
        /// of it and every ray is worked out as from afar. The disc's clock runs at 0.6: at the same Speed the
        /// cloud under the camera crosses the bottom of a 3,024 px screen at some 50 px a second, 6 to 18 from
        /// the horizon to mid distance, a drift and not the reference's rush (which is 25 times that).
        static let over = View(distance: 40, tilt: 87.5, outer: 200, field: 40, centre: [0.3, 0.64], deck: true, pace: 0.6)
    }

    /// Which view: Dave's own from afar, or `View.over`.
    nonisolated static let view = Knob(key: "blackhole.view", label: "View", range: 0...1, standard: 0, section: "Look", format: .choice(["From afar", "Over the disc"]))

    nonisolated static let size = Knob(key: "blackhole.size", label: "Size", range: 0.65...3, standard: 1, section: "Look", format: .times)
    nonisolated static let speed = Knob(key: "blackhole.speed", label: "Speed", range: 0...4, standard: 1, section: "Motion", format: .times)
    /// The disc's light spread round it, as a lens spreads anything this bright: 1 is the soft glow Dave picked from
    /// a sheet (tile M), 0 none at all, and then the picture is to the byte what it was before there was one.
    nonisolated static let glow = Knob(key: "blackhole.glow", label: "Glow", range: 0...2, standard: 1, section: "Look")
    /// How far each star swells and fades on its own slow rhythm: at 1 by up to 0.87 of a magnitude either way, at
    /// the standard by half a magnitude, at 0 not at all. Seen from space no star twinkles; this is so that the sky
    /// isn't a still photograph behind a turning disc.
    nonisolated static let twinkle = Knob(key: "blackhole.twinkle", label: "Twinkle", range: 0...1, standard: 0.6, section: "Sky")
    /// How fast the camera goes round the hole about the disc's axis. The disc looks the same from all the way
    /// round, so what that does is turn the whole sky behind it, stars and Milky Way as one, with stars passing
    /// behind the hole and being swept round its ring. At 1 the camera goes round as a body in orbit at its distance
    /// would while the disc turns at its own 1: once in 36.5 minutes. 0, the standard, is a sky that stands still.
    nonisolated static let drift = Knob(key: "blackhole.drift", label: "Drift", range: 0...4, standard: 0, section: "Sky", format: .times)
    /// Brightness is the exposure before the stretch, as Galaxy's is. Beaming is how much of the Doppler shift
    /// shows: at 1 the side coming toward us is as much hotter and brighter as relativity makes it.
    nonisolated static let knobs = [
        view,
        size,
        Knob(key: "blackhole.brightness", label: "Brightness", range: 0.4...1.8, standard: 1, section: "Look"),
        glow,
        Knob(key: "blackhole.beaming", label: "Beaming", range: 0...1, standard: 1, section: "Look"),
        Knob(key: "blackhole.streaks", label: "Streaks", range: 0...1, standard: 0.7, section: "Look"),
        speed,
        Knob(key: "blackhole.stars", label: "Stars", range: 0...2, standard: 1, section: "Sky"),
        twinkle,
        Knob(key: "blackhole.milkyway", label: "Milky Way", range: 0...2, standard: 1, section: "Sky"),
        drift,
    ]

    /// The disc's colours, each the temperature of its hottest ring in kelvin, and the exposure that suits it, from
    /// afar and over the disc. There the orange takes more, so that the rings round the hole burn white over a deck
    /// left deep red, and the two hotter ones less than from afar, or their deck is a floor of white.
    nonisolated static let heats: [(name: String, kelvin: Double, exposure: Double, over: Double)] = [
        ("Orange", 3300, 1, 1.6), ("White-gold", 6200, 2, 1.6), ("Blue-white", 15000, 1.6, 1.1),
    ]
    /// Their swatches: the gas's colour out in the disc, at its hottest ring, and on the side coming toward us.
    static let palette = PaletteChoice(key: "blackhole.heat", options: heats.map { heat in
        let swatches = [0.6, 1, 1.25].map { SIMD3<Float>(BlackBody.colour(heat.kelvin * $0)) }
        return (heat.name, swatches, swatches)
    }, standard: "Orange", title: "Disc")

    /// Disc time is in the hole's own unit, the time light takes to cross its radius. The inner edge goes round in
    /// 2π√54 of them, and at speed 1 in 45 seconds: Dave picked three minutes from a mock-up's film, and on his
    /// desktop only noticed it turning at four times that. For scale, the same orbit round the Milky Way's own
    /// black hole takes 33 minutes.
    private static let unitsPerSecond = 2 * Double.pi * 54.0.squareRoot() / 45
    /// How long a generation of streaks lasts, in that unit (58 seconds at speed 1). Three overlap, a third of a
    /// life apart. The shader's weights have the same 60 written in.
    private static let life = 60.0
    /// How long the camera takes to go once round at drift 1, in seconds: by Kepler, the inner edge's 45 times the
    /// camera's distance over the inner edge's 3 radii, to the power 1.5.
    private static let orbit = 45 * pow(View().distance / 3, 1.5)

    private static let rays = table(Bending.packed(Bending.rays, bytes: 2), Bending.raysSize.across, Bending.raysSize.up)
    private static let turns = table(Bending.packed(Bending.turns, bytes: 3), Bending.turnsSize, 1)
    private static let heat = table(BlackBody.table, 256, 1)

    private static func table(_ bytes: [UInt8], _ across: Int, _ up: Int) -> SKTexture {
        let texture = SKTexture(data: Data(bytes), size: CGSize(width: across, height: up))
        texture.filteringMode = .linear
        return texture
    }

    /// No glow: one black texel.
    private static let noHalo = table([0, 0, 0, 255], 1, 1)
    private static let device = MTLCreateSystemDefaultDevice(), queue = device?.makeCommandQueue()
    private static let renderer = device.map { SKRenderer(device: $0) }

    /// The picture of a disc alone that every scene's glow is made from. There is one for all of them, since a
    /// scene of its own for each would compile the shader again each time (0.15 s).
    private static let disc = BlackHole(size: CGSize(width: 756, height: 492), alone: true)

    /// `whole`'s disc's own light, spread as a lens spreads anything this bright: the glow Dave picked from a sheet
    /// (docs/black-hole/glow.py is that picture as numbers). The disc is drawn alone and small, offscreen, by the
    /// desktop's own shader, so there is one account of its light. What that shows is taken as light (its values to
    /// the 2.2), blurred at two widths (60% at 14 px in radius on a 3,024 px picture, 40% at 60 px) and handed back
    /// 378 across, as cube roots so the faint end keeps its steps; the shader adds it at 0.45.
    ///
    /// The glow doesn't follow the streaks, which would mean making it every frame. It is made from the disc with
    /// its streaks shuffled (each pixel reads them somewhere of its own), at four moments of them, each drawn half
    /// a pixel aside from the last: sixteen looks at the disc for each texel, so knots and lanes even out to what
    /// they average and the disc's edge is placed finer than the grid.
    // ponytail: so a knot gets no more glow than the lane beside it, where the recipe's, made from one frame, gave
    // it a little more; the turning shows about a seventh less for it (two frames 5 s apart differ by 19.5 of 255
    // on the disc, against 22.8). If that is missed, scale the glow by the pixel's own light over the average there.
    // ponytail: the recipe's glow stops dead about 130 px out, because it was blurred in whole bytes. This one
    // fades out by there (half a byte of light is taken off, softly), so it reaches as far and no further.
    private static func spread(_ whole: BlackHole) -> SKTexture {
        guard let device, let queue, let renderer else { return noHalo }
        let (w, h) = (378, max(Int((378 * whole.size.height / whole.size.width).rounded()), 1)), (pw, ph) = (2 * w, 2 * h), moments = 4
        disc.show(whole, across: pw, up: ph)
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: pw, height: ph, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        guard let target = device.makeTexture(descriptor: descriptor) else { return noHalo }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = target
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 1)
        pass.colorAttachments[0].storeAction = .store
        renderer.scene = disc

        // red, green and blue planes of light, top row first
        var light = [Float](repeating: 0, count: 3 * w * h), pixels = [UInt8](repeating: 0, count: pw * ph * 4)
        // Over the disc only the brightest light is spread, what the picture shows above 0.7 of full (the rings round
        // the hole): spread from all of it, the deck glowed over the whole of itself, a brown wash that filled its
        // shadows. From afar the knee is 0 and the sums are what they were.
        let knee = whole.seen.deck ? 0.7 : 0
        let toLight = (0..<256).map { Float(pow(max(Double($0) / 255 - knee, 0) / (1 - knee), 2.2)) / Float(4 * moments) }
        for moment in 0..<moments {
            disc.hold(moment)
            disc.children.first?.position = CGPoint(x: Double(moment % 2) / 2 - 0.25, y: Double(moment / 2) / 2 - 0.25)
            renderer.update(atTime: CACurrentMediaTime())
            guard let buffer = queue.makeCommandBuffer() else { return noHalo }
            renderer.render(withViewport: CGRect(x: 0, y: 0, width: pw, height: ph), commandBuffer: buffer, renderPassDescriptor: pass)
            buffer.commit()
            buffer.waitUntilCompleted()
            target.getBytes(&pixels, bytesPerRow: pw * 4, from: MTLRegionMake2D(0, 0, pw, ph), mipmapLevel: 0)
            light.withUnsafeMutableBufferPointer { light in
                for y in 0..<ph { for x in 0..<pw {
                    let from = (y * pw + x) * 4, to = y / 2 * w + x / 2   // the target's bytes run blue, green, red
                    light[to] += toLight[Int(pixels[from + 2])]
                    light[w * h + to] += toLight[Int(pixels[from + 1])]
                    light[2 * w * h + to] += toLight[Int(pixels[from])]
                } }
            }
        }
        renderer.scene = nil

        func blurred(_ radius: Double) -> [Float] {
            let reach = Int((3 * radius).rounded(.up)), bell = (-reach...reach).map { Float(exp(-Double($0 * $0) / (2 * radius * radius))) }
            let kernel = bell.map { $0 / bell.reduce(0, +) }
            var out = [Float](repeating: 0, count: 3 * w * h)
            light.withUnsafeMutableBufferPointer { from in out.withUnsafeMutableBufferPointer { to in
                for plane in 0..<3 {
                    var a = vImage_Buffer(data: from.baseAddress! + plane * w * h, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w * 4)
                    var b = vImage_Buffer(data: to.baseAddress! + plane * w * h, height: vImagePixelCount(h), width: vImagePixelCount(w), rowBytes: w * 4)
                    vImageSepConvolve_PlanarF(&a, &b, nil, 0, 0, kernel, UInt32(kernel.count), kernel, UInt32(kernel.count), 0, 0, vImage_Flags(kvImageEdgeExtend))
                }
            } }
            return out
        }
        let near = blurred(14.0 / 3024 * Double(w)), far = blurred(60.0 / 3024 * Double(w))
        var bytes = [UInt8](repeating: 255, count: w * h * 4)
        for y in 0..<h { for x in 0..<w {
            let at = y * w + x, to = ((h - 1 - y) * w + x) * 4   // a texture's rows run from the bottom
            var glow = SIMD3<Float>(0.6 * near[at] + 0.4 * far[at], 0.6 * near[w * h + at] + 0.4 * far[w * h + at], 0.6 * near[2 * w * h + at] + 0.4 * far[2 * w * h + at])
            glow *= glow.max() / (glow.max() + 0.5 / 255)
            for c in 0..<3 { bytes[to + c] = UInt8(min(max(cbrt(glow[c]) * 255 + 0.5, 0), 255)) }
        } }
        return table(bytes, w, h)
    }

    /// The gas's knots as they are born, before any shear: four octaves of noise, one in each channel from coarse
    /// to fine, 512 across for one turn of the disc and 512 up for 0.4π in the log of the distance. The coarsest
    /// has 10 cells round and 12 up, each next octave twice that, so a knot is born six times as long round the
    /// disc as it is deep, a streak already: no frame shows round blobs, and the outer edge, where shear is seven
    /// times slower than at the inner, still reads as streaks. It repeats both ways, with one more row and column
    /// that are the first again, so smoothing never meets a seam.
    private static let gas: SKTexture = {
        let (w, h) = (512, 512)
        func hash(_ x: Int, _ y: Int, _ octave: Int) -> Double {
            var n = UInt32(truncatingIfNeeded: x &* 374761393 &+ y &* 668265263 &+ octave &* 2246822519)
            n = (n ^ (n >> 13)) &* 1274126177
            return Double(n ^ (n >> 16)) / Double(UInt32.max)
        }
        var bytes = [UInt8](repeating: 0, count: (w + 1) * (h + 1) * 4)
        for y in 0...h { for x in 0...w { for octave in 0..<4 {
            let (round, deep) = (10 << octave, 12 << octave)
            let (u, v) = (Double(x % w) / Double(w) * Double(round), Double(y % h) / Double(h) * Double(deep))
            let (i, j) = (Int(u), Int(v))
            let (s, t) = ((u - Double(i)) * (u - Double(i)) * (3 - 2 * (u - Double(i))), (v - Double(j)) * (v - Double(j)) * (3 - 2 * (v - Double(j))))
            let value = (hash(i, j, octave) * (1 - s) + hash((i + 1) % round, j, octave) * s) * (1 - t)
                + (hash(i, (j + 1) % deep, octave) * (1 - s) + hash((i + 1) % round, (j + 1) % deep, octave) * s) * t
            bytes[(y * (w + 1) + x) * 4 + octave] = UInt8(value * 255)
        } } }
        return table(bytes, w + 1, h + 1)
    }()

    /// The deck's clouds over the disc (Resources/blackhole-clouds.lzfse, which docs/black-hole/clouds.py bakes):
    /// how high a cloud stands (red), how much of the hole's light reaches its top past the cloud between (green),
    /// how open it is to the sky, 0.5 on the level and less in a crease (blue), and how high again with the small
    /// heads blurred away (alpha), for where a pixel takes in several of them. 1,024 texels each way, and it
    /// repeats both ways, with one more row and column that are the first again, so smoothing never meets a seam.
    /// Shared, and let go with the last scene over the disc: 4 MB the view from afar never needs.
    private static func clouds() -> SKTexture {
        sharedTexture("blackhole-clouds") {
            let side = 1024, packed = try? Data(contentsOf: resource("blackhole-clouds.lzfse")) as NSData
            let planes = ((try? packed?.decompressed(using: .lzfse)) as Data?).map { [UInt8]($0) } ?? []
            guard planes.count == 4 * side * side else { return noHalo }
            var bytes = [UInt8](repeating: 0, count: (side + 1) * (side + 1) * 4)
            for y in 0...side { for x in 0...side { for plane in 0..<4 {
                bytes[(y * (side + 1) + x) * 4 + plane] = planes[(plane * side + y % side) * side + x % side]
            } } }
            return table(bytes, side + 1, side + 1)
        }
    }
    /// How much faster than the deck's clouds their small billows go round: they travel over the big shapes, so
    /// the deck churns and doesn't pass as one cast.
    private static let churn = 0.08

    /// The sky's frame, for the stars and the Milky Way alike: longitude across and latitude up, with 0, 0 straight
    /// through the hole from the camera. docs/black-hole/sky.py bakes both files already turned to it.
    nonisolated static let skyCells = (across: 2048, up: 1024)

    /// The real stars (the HYG catalogue to magnitude 11, Resources/blackhole-stars.lzfse) as a grid the shader can
    /// find a star in: one cell every 0.18° of the sky, holding at most one star, the brightest that falls in it.
    // ponytail: 4,589 of the 115,562 stars (4%) share a cell with a brighter one and are dropped, mostly faint ones
    // in the Milky Way's crowds. A grid twice as fine would keep nearly all, for four times the 8 MB.
    /// A cell's bytes are where in it the star sits (across, up), how bright it is (0 for no star, then 255 for
    /// magnitude −1.5 down to 1 for 11) and where the black-body table keeps its colour. A function, not a constant,
    /// so the 8 MB isn't held for good: Saturn's Rings makes its own texture of it, through `sharedTexture`.
    nonisolated static func starCells() -> [UInt8] {
        let (w, h) = skyCells
        var cells = [UInt8](repeating: 0, count: w * h * 4)
        let packed = try? Data(contentsOf: resource("blackhole-stars.lzfse")) as NSData
        let bytes = ((try? packed?.decompressed(using: .lzfse)) as Data?).map { [UInt8]($0) } ?? [], count = bytes.count / 6
        func place(_ run: Int, _ i: Int, _ size: Int) -> Double {
            min(Double(Int(bytes[run * 2 * count + 2 * i]) | Int(bytes[run * 2 * count + 2 * i + 1]) << 8) / 65535 * Double(size), Double(size) - 0.001)
        }
        for i in 0..<count {
            let (x, y) = (place(0, i, w), place(1, i, h)), at = (Int(y) * w + Int(x)) * 4
            let bright = UInt8(max(255 - Int(bytes[4 * count + i]), 1))
            guard bright > cells[at + 2] else { continue }
            // its colour: B−V (the byte is −0.4...2) to kelvin by Ballesteros's formula (2012), to the table's place for it
            let bv = Double(bytes[5 * count + i]) / 255 * 2.4 - 0.4, kelvin = 4600 * (1 / (0.92 * bv + 1.7) + 1 / (0.92 * bv + 0.62))
            let hue = log(kelvin / BlackBody.coldest) / log(BlackBody.hottest / BlackBody.coldest) * 255
            cells[at..<at + 4] = [UInt8((x - x.rounded(.down)) * 256), UInt8((y - y.rounded(.down)) * 256), bright, UInt8(min(max(hue, 0), 255))]
        }
        return cells
    }

    private static let catalogue = table(starCells(), skyCells.across, skyCells.up)

    /// The Milky Way with its own stars taken out (ESO/S. Brunier's panorama, Resources/blackhole-glow.heic), stored
    /// lighter than it is. It has smaller copies of itself for where the hole squeezes the whole sky into a few pixels.
    private static let galaxy: SKTexture = {
        let texture = SKTexture(image: NSImage(contentsOf: resource("blackhole-glow.heic")) ?? NSImage())
        texture.usesMipmaps = true
        return texture
    }()

    private let knobUniforms: [String: SKUniform]
    /// The picture's size, the view and the disc's colour, as the shader takes them ("u_size", "u_view", "u_peak").
    private let extent: SKUniform, aim: SKUniform, peak: SKUniform
    /// The disc's colour, from `heats`.
    private let heat: (name: String, kelvin: Double, exposure: Double, over: Double)
    /// The view given to hold to, if one was, and the view as it stands (Settings' own otherwise).
    private let held: View?
    private var seen: View
    private let lens = SKUniform(name: "u_lens", float: 0.5)
    /// Where the stars' rhythms stand: 0 to 1 over two minutes of the app's clock, round and round. Every star's
    /// rhythms are whole numbers of beats to that, so the number the shader sees stays small and nothing jumps
    /// when it comes round.
    private let beat = SKUniform(name: "u_beat", float: 0)
    /// How far round the hole the camera has gone, in turns (0 to 1), and that as the shader takes it: the turn
    /// about the disc's axis that carries a direction in the camera's frame to the frame the sky is kept in. With
    /// it goes how far the sky turned in this frame, in radians: a star is drawn as the streak it left in that time,
    /// so one that crosses several pixels a frame slides and doesn't hop, whatever the frame rate.
    private var turned: Double
    private let skyTurn = SKUniform(name: "u_sky", matrixFloat3x3: matrix_identity_float3x3), shutter = SKUniform(name: "u_shutter", float: 0)
    private var axis: SIMD3<Float>
    /// Whether the shader is the one that can turn the sky (see `source`). It isn't until the sky first has to turn,
    /// so a sky that never does is drawn by the shader it always was.
    private var drifts = false
    private let age = SKUniform(name: "u_age", vectorFloat3: .zero)
    /// How far round the deck's clouds have gone, in turns, and how far their small billows have gone on past them
    /// (see `clouds` in `source`): they go round `churn` faster, 8 parts in 100.
    private let deckTurn = SKUniform(name: "u_deck", vectorFloat2: .zero)
    /// Over the disc, the clouds that are big on screen, drawn again at half the resolution and laid over the
    /// picture: a ray through them is followed in steps too short to pay for on every pixel (see `clouds` in
    /// `source`). Its sprite reaches up the picture only as far as the hole's centre, since the deck's near side
    /// comes no higher. From afar it is hidden and has no shader.
    private let near = TrimNode(), nearSprite = SKSpriteNode(color: .clear, size: .zero)
    private let seedRound = SKUniform(name: "u_seedRound", vectorFloat3: .zero), seedDeep = SKUniform(name: "u_seedDeep", vectorFloat3: .zero)
    /// The glow: the disc's light, spread (see `spread`), and how much that texture must be stretched to fit when
    /// Size has changed since it was made.
    private let halo = SKUniform(name: "u_halo", texture: BlackHole.noHalo), haloFit = SKUniform(name: "u_haloFit", float: 1)
    /// What the glow was made for (the lens, Brightness, Beaming and Streaks), and when on the scene's clock; and
    /// when any scene last made one, so that two of them (the desktop's and the one behind Settings) take turns.
    private var haloFor: [Float] = [], haloMade: TimeInterval = 0
    private static var glowMade: TimeInterval = 0
    /// Whether this is the picture of a disc alone, drawn offscreen for a scene's glow (`disc`), or the test pattern.
    private let alone: Bool, checks: Bool
    /// Where the disc's clock stands, and where in the endless run of streak generations this scene began.
    private var discTime: Double
    private var firstGeneration: Int
    private var lastUpdate: TimeInterval?
    /// The ceiling on battery. The fastest thing on screen is the disc's inner edge, seen edge on in front: about 30
    /// device pixels a second at the standard Size and Speed, and Size times Speed that. So 15 fps while that is 2 px
    /// a frame or less at 15 (Size times Speed at most 1) with the sky still, and 20 past it or once Drift is on: at
    /// Drift 4× and 15 the stars are 2.4 px dashes and the Milky Way's glow steps as far each frame. Over the disc
    /// there is no ceiling under battery's own 30: the cloud under the camera crosses some 50 px a second at the
    /// standard Size and Speed (`View.over`), 1.7 a frame at 30 and 2.5 at 20.
    private(set) var batteryRate: Int? = 20 { didSet { batteryRateChanged(from: oldValue) } }

    /// `checks` draws the prototype's test pattern in place of the picture, for the test that compares the two:
    /// checks on the disc in distance and angle, and 5° squares on the sky (docs/black-hole/proto/render.py). With
    /// a `view` the picture holds to it; without, it's Dave's view at the size Settings gives. With a `start` the
    /// streaks begin there (the disc's clock, and which generation of them), so two scenes can show the same
    /// picture; without, each begins at random. `alone` makes this the picture of a disc alone, for a glow: whichever
    /// scene's `show` last gave it, with no sky and no glow of its own, its fine streaks left as they are however
    /// small it is drawn, and standing still wherever `hold` puts them. `turned` is how far round the hole the camera
    /// has already gone, in turns: the sky is turned that far to begin with.
    init(size: CGSize, view: View? = nil, checks: Bool = false, start: (time: Double, generation: Int)? = nil, turned: Double = 0, alone: Bool = false) {
        // Size, Speed and Drift are worked out here, not in the shader (and "u_size" is the scene's own).
        knobUniforms = Dictionary(uniqueKeysWithValues: Self.knobs.filter { ![Self.view.key, Self.size.key, Self.speed.key, Self.drift.key].contains($0.key) }.map {
            ($0.key, SKUniform(name: "u_" + $0.key.split(separator: ".").last!, float: Float($0.standard)))
        })
        held = view
        (self.alone, self.checks) = (alone, checks)
        let picked = UserDefaults.standard.string(forKey: Self.palette.key) ?? Self.palette.standard
        heat = Self.heats.first { $0.name == picked } ?? Self.heats.randomElement()!
        let view = view ?? (Self.view.value > 0.5 ? View.over : View()), tilt = Float(view.tilt * .pi / 180)
        seen = view
        extent = SKUniform(name: "u_size", vectorFloat2: [Float(size.width), Float(size.height)])
        aim = SKUniform(name: "u_view", vectorFloat4: [Float(1 / view.distance), sin(tilt), cos(tilt), Float(1 / view.outer)])
        peak = SKUniform(name: "u_peak", vectorFloat2: [Float(heat.kelvin), Float(view.deck ? heat.over : heat.exposure)])
        discTime = start?.time ?? .random(in: 0..<Self.life)
        firstGeneration = start?.generation ?? .random(in: 0..<10000)
        (self.turned, axis) = (turned, [0, sin(tilt), -cos(tilt)])
        super.init(size: size)

        let sprite = SKSpriteNode(color: .black, size: size)
        sprite.anchorPoint = .zero
        addChild(sprite)
        if !alone {
            nearSprite.anchorPoint = .zero
            near.content.addChild(nearSprite)
            near.scale = 0.5
            addChild(near)
        }
        dress()

        guard !alone else { return }
        applySettings()
        turnDisc(by: 0)
        turnSky(by: 0)
        makeGlow()
        NotificationCenter.default.addObserver(self, selector: #selector(applySettings),
                                               name: UserDefaults.didChangeNotification, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Gives the picture its shader as things stand, and over the disc the near clouds theirs (`near`).
    private func dress() {
        (children.first as? SKSpriteNode)?.shader = shader()
        near.isHidden = alone || !seen.deck
        nearSprite.size = CGSize(width: size.width, height: size.height * seen.centre.y)
        nearSprite.shader = near.isHidden ? nil : shader(near: true)
    }

    /// The scene's shader as things stand: the one that can turn the sky once `drifts` is set, and until then the
    /// one that can't, with no word of it. With `near`, the one that draws the deck's near clouds and nothing else.
    private func shader(near: Bool = false) -> SKShader {
        SKShader(source: shaderCommon + Self.source(alone: alone, drifts: drifts, view: seen, near: near), uniforms: [
            SKUniform(name: "u_rays", texture: Self.rays), SKUniform(name: "u_turns", texture: Self.turns),
            SKUniform(name: "u_heat", texture: Self.heat), SKUniform(name: "u_gas", texture: Self.gas),
            SKUniform(name: "u_catalogue", texture: Self.catalogue), SKUniform(name: "u_galaxy", texture: Self.galaxy), halo,
            SKUniform(name: "u_checks", float: checks ? 1 : 0),
            extent, aim, peak, lens, age, seedRound, seedDeep, haloFit, beat,
        ] + (drifts ? [skyTurn, shutter] : []) + (seen.deck ? [deckTurn, SKUniform(name: "u_cloud", texture: Self.clouds())] : []) + knobUniforms.values)
    }

    override func update(_ currentTime: TimeInterval) {
        guard !alone else { return }
        let seconds = frameTime(currentTime, &lastUpdate)
        turnDisc(by: seconds * Self.speed.value * seen.pace)
        if drifts || Self.drift.value > 0 { turnSky(by: seconds * Self.drift.value) }
        beat.floatValue = Float((WallpaperTime.elapsed / 120).truncatingRemainder(dividingBy: 1))
        // The glow is made again when a slider that changes the disc has moved, but no more than seven times a
        // second, and never two scenes' in one frame, so dragging one never waits on it (it takes 10 ms).
        if glowSettings != haloFor, abs(currentTime - haloMade) > 0.15, abs(currentTime - Self.glowMade) > 0.05 {
            makeGlow()
            (haloMade, Self.glowMade) = (currentTime, currentTime)
        }
    }

    /// Takes the camera on round the hole by `seconds` of its orbit at drift 1, and tells the shader how far the sky
    /// has turned. It goes the way the gas does, so the sky passes from left to right. The first time the sky has
    /// turned at all, the scene changes to the shader that can turn it (it compiles then, once: about 0.15 s).
    private func turnSky(by seconds: Double) {
        turned = (turned + seconds / Self.orbit).truncatingRemainder(dividingBy: 1)
        skyTurn.matrixFloat3x3Value = simd_float3x3(simd_quatf(angle: Float(-2 * .pi * turned), axis: axis))
        shutter.floatValue = Float(2 * .pi * seconds / Self.orbit)
        guard turned != 0, !drifts else { return }
        drifts = true
        dress()
    }

    /// Moves the disc's clock on by `seconds` at speed 1, and tells the shader each streak generation's age and
    /// which stretch of the noise it's cut from. A generation is born with no weight, counts most at half its life
    /// and has faded out by the end of it, when the next takes its place from another part of the noise. The deck's
    /// clouds go round as one, at the rate of an orbit at the camera's own distance.
    private func turnDisc(by seconds: Double) {
        discTime += seconds * Self.unitsPerSecond
        let turn = discTime / (2 * .pi * (2 * pow(seen.distance, 3)).squareRoot())
        deckTurn.vectorFloat2Value = [Float(turn.truncatingRemainder(dividingBy: 1)), Float((turn * Self.churn).truncatingRemainder(dividingBy: 1))]
        var (ages, round, deep) = (SIMD3<Float>.zero, SIMD3<Float>.zero, SIMD3<Float>.zero)
        for k in 0..<3 {
            let lived = discTime / Self.life + Double(k) / 3, generation = firstGeneration + Int(lived) * 3 + k
            ages[k] = Float((lived - lived.rounded(.down)) * Self.life)
            // two random numbers from the generation's own number (the fractional parts of its multiples of two irrationals)
            round[k] = Float((Double(generation) * 0.6180339887).truncatingRemainder(dividingBy: 1))
            deep[k] = Float((Double(generation) * 0.7548776662).truncatingRemainder(dividingBy: 1))
        }
        (age.vectorFloat3Value, seedRound.vectorFloat3Value, seedDeep.vectorFloat3Value) = (ages, round, deep)
    }

    /// Pushes the Settings sliders into the shader. Size is the field of view: the hole is `size` times as wide.
    @objc private func applySettings() {
        for knob in Self.knobs { knobUniforms[knob.key]?.floatValue = Float(knob.value) }
        let view = held ?? (Self.view.value > 0.5 ? View.over : View())
        if view != seen {
            let tilt = Float(view.tilt * .pi / 180)
            (seen, axis, haloFor) = (view, [0, sin(tilt), -cos(tilt)], [])
            aim.vectorFloat4Value = [Float(1 / view.distance), sin(tilt), cos(tilt), Float(1 / view.outer)]
            peak.vectorFloat2Value = [Float(heat.kelvin), Float(view.deck ? heat.over : heat.exposure)]
            dress()
            turnSky(by: 0)
        }
        batteryRate = seen.deck ? 30 : Self.size.value * Self.speed.value <= 1 && Self.drift.value == 0 ? 15 : 20
        lens.floatValue = Float(tan(seen.field * .pi / 360) / (held == nil ? Self.size.value : 1))
        if haloFor.isEmpty, !alone, lastUpdate != nil { makeGlow() }
        // Until the glow is made again for a new Size, the one there is stretched to fit: it follows the disc at once.
        if let made = haloFor.first { haloFit.floatValue = lens.floatValue / made }
    }

    /// The sliders the glow depends on, with the lens. (A new disc colour rebuilds the scene.)
    private static let glowKeys = ["blackhole.brightness", "blackhole.beaming", "blackhole.streaks"]
    private var glowSettings: [Float] { [lens.floatValue] + Self.glowKeys.map { knobUniforms[$0]?.floatValue ?? 0 } }

    /// Makes the glow for the settings as they stand, unless Glow is off: then it waits until it is wanted.
    private func makeGlow() {
        guard !checks, Self.glow.value > 0 else { return }
        halo.textureValue = Self.spread(self)
        haloFor = glowSettings
        haloFit.floatValue = 1
    }

    /// Makes this picture of a disc alone a picture of `whole`'s, so many pixels across and up: its view, its
    /// colour and the sliders its glow depends on, everything else at nothing (no sky, no glow of its own).
    private func show(_ whole: BlackHole, across: Int, up: Int) {
        size = CGSize(width: across, height: up)
        (children.first as? SKSpriteNode)?.size = size
        if seen != whole.seen {
            seen = whole.seen
            dress()
        }
        // the whole picture's own shape, which this one's may miss by a pixel
        (extent.vectorFloat2Value, aim.vectorFloat4Value, peak.vectorFloat2Value) = (whole.extent.vectorFloat2Value, whole.aim.vectorFloat4Value, whole.peak.vectorFloat2Value)
        lens.floatValue = whole.lens.floatValue
        for (key, uniform) in knobUniforms { uniform.floatValue = Self.glowKeys.contains(key) ? whole.knobUniforms[key]?.floatValue ?? 0 : 0 }
    }

    /// Holds a picture of a disc alone at one of a few fixed moments of its streaks, each of the three generations
    /// at another age and from another stretch of the noise.
    private func hold(_ moment: Int) {
        (discTime, firstGeneration) = (Self.life * (Double(moment) * 0.6180339887).truncatingRemainder(dividingBy: 1), moment * 37)
        turnDisc(by: 0)
    }

    /// The shader. `alone` gives the one that draws the disc for its glow (see `spread`), which differs in two lines:
    /// they are written in here, not switched by a uniform, so that the desktop's shader is to the letter what it
    /// would be without them. (A line that never runs still changed how the rest was compiled, and with it the
    /// last bit of a few pixels.) `drifts` gives the one that can turn the sky, written in the same way and for the
    /// same reason: given the turn as a uniform that was no turn at all, one pixel in six million came out a step off.
    /// `near`, over the disc, gives the one that draws the clouds that are big on screen and nothing else, for the
    /// sprite laid over the picture at half its resolution (see `clouds` below).
    private static func source(alone: Bool, drifts: Bool, view: View, near: Bool = false) -> String {
        let (sky, back) = drifts ? ("home", " * u_sky") : ("sky", "")
        let deck = view.deck, centre = deck ? "vec2(\(view.centre.x), \(view.centre.y))" : "0.5"
        // The near clouds' sprite is only as tall as the hole's centre stands in the picture, which is as high as
        // the deck's near side comes: where it is in the picture is its own place brought down by that.
        let place = deck && near ? "(v_tex_coord * vec2(1.0, \(view.centre.y)))" : "v_tex_coord"
        // What follows is written in over the disc (`View.over`) and is nothing from afar, where the source is to
        // the letter what it was before there was a second view.
        //
        // Far from the hole a ray is hardly bent and its distance has a closed form, to the second order in the
        // hole's size: within 0.02% of the ray's own for one that passes 3.5 radii out or more and has turned less
        // than 0.8. The deck takes it there in place of table A's: the table is coarse for rays that pass far out,
        // and the deck under the camera is seen so close that its steps showed. `near` is how much of it to take.
        func weak(_ n: String, _ near: String) -> String { deck ? """
            float weak\(n) = e * sin(turn\(n)) + 0.5 * e2 * (1.0 - cos(turn\(n))) * (1.0 - cos(turn\(n)));
            u\(n) = mix(u\(n), weak\(n), \(near));
            """ : "" }
        // How much of the deck's far side one pixel takes in, for its clouds: `calm` in the log of the distance and
        // `span` in turns, as `grain` and `wide` are for the streaks, but from the closed form. Table A's bytes
        // step, and a slope taken across them is ragged from one 2 × 2 block of pixels to the next: the clouds'
        // fine detail came and went with it, in dots.
        let slopes = deck ? """
            float calm1 = fwidth(log(max(weak1, 1e-4)));
            float span1 = (length(fwidth(on1 * max(u1, 1e-4))) + calm1) / 6.2831853;
            """ : ""
        // The deck's clouds where a ray meets it (`n`: before its nearest point to the hole, which is the deck from
        // under the camera out to some 37 radii in front of it, or after, the rest): `relief`, what they add to the
        // gas, and `bands`, how much of the streaks is left under them.
        //
        // They are baked (`clouds()`): a square of cloud tops, heaps of round heads torn by eddies, laid so that
        // 273 of its largest heads go round the disc where the streaks have 10 cells. And they stand up: the deck
        // is `tall` thick, 0.8 radii at the camera's distance and thinner toward the hole in proportion, and a
        // cloud's top is somewhere in it, higher where the streaks are bright (`swell`), so banks of cloud rise
        // and sink as the streaks pass under them. On the big heads ride small billows, the same square read
        // three times as fine (`puff`, less on a head's shut-in side), which go round a little faster than the
        // clouds they are on (`u_deck.y`): they travel over the big shapes, so the deck churns as it passes.
        //
        // The ray is followed down through the deck from its top (`sunk`, 0 there and 1 on the disc). A cloud has
        // no hard face: over the last of the way down to its top it thickens from nothing (`gap`, 1 where that
        // begins, 0 at the top), and how much of that the ray crossed between two steps is exact for a top that
        // runs straight between them (`crossed`), so an edge is as soft whatever the steps. That last of the way
        // is `soft`: 0.028 of the deck's depth, or four times what one pixel takes in of it where that is more,
        // which is what leaves the edge a pixel wide on screen (it shows over about a third of `soft`); narrower,
        // one cloud's edge against another came out in stairs, and at half the resolution in stairs twice the
        // size. A step is a share of the way down to the top under it, and never less than a share of `soft`,
        // and the ray stops once nothing shows through what it has crossed (`through`). What it met is summed by
        // how much each step hid (`met`: the light there, how open, how deep), taken where the ray was 0.35 of
        // the way into the edge.
        //
        // A step that is too long lands deep in a cloud and takes its light from where it landed, in terraces:
        // contour lines over every slope. Steps short enough to leave none are some 30 to a ray, 4.3 ms of GPU a
        // frame on every pixel of the deck. So the clouds are drawn twice. The picture itself follows only the
        // rays to clouds that are small on screen, in long steps whose terraces are finer than a pixel. A second
        // sprite at half the resolution (`near`) draws only the clouds that are big on screen, in short steps, and
        // is laid over the picture. `big` is which, by how much of a cloud one pixel takes in, and where it is
        // between 0 and 1 the two are faded into each other. A cloud that is big on screen is soft at any
        // resolution; small ones at half resolution came out stair-stepped, which is why they are left to the
        // picture. (`alone`, for the glow, follows every ray in long steps.)
        //
        // Across, a cloud is a set share of a turn. Along, it is read by `deckAt`, which stretches a cloud by its
        // distance from the point under the camera (`foot` from the hole): that leaves clouds as tall on screen
        // however far off they are, 2.5 times as wide as tall under the camera, and the ray crossing the same two
        // or so of the square's largest heads on its way down wherever it is.
        // (The 4: nothing nearer than 4.9 radii is in view at the standard size, and without it clouds as far from
        // the hole as the camera is, off to the sides, were squeezed to nothing.) The ray is taken as straight
        // from the camera, and as a straight line in the clouds' own (round, along) too.
        // ponytail: the stretch is by the distance along a line through the hole, which is the line of sight only
        // straight ahead. Off to the sides a ray runs across the stretched heads and would cross many more of
        // them than its steps can follow (they overshot, and far clouds came out speckled), so there the deck
        // is taken as thinner, by as much as keeps the ray to 2.5 heads: clouds stand their full height toward
        // the hole and under the camera, less to the sides from mid distance, and lie flat where the ray is
        // square to the way to the hole. Clouds that stood up everywhere would have to be laid out round the
        // camera's foot, and then could not turn about the hole.
        //
        // The light is the hole's, low over the deck from ahead. On the square that is one way everywhere, so how
        // much of it reaches each top past the cloud between is baked with the heights, and how open each place
        // is (a crease between two billows is shut in). `shade` is those two and a little for the height. In a
        // cloud's soft edge the light counts for up to 2.2 times as much, since it comes through a thin edge
        // toward the camera, and what that makes over 1 is `flare`, which heats the gas there: a lit crest
        // has a rim. Tops glow orange out of a deck left deep red, as the reference's do.
        //
        // A cloud's small heads fade as they shrink toward a pixel, into the square's heights with those blurred
        // away, and the clouds after them, and so with the billows (`coarse`, `level`, `coarser`, `blurred`): read
        // one by one where a pixel takes in several, the far clouds came out speckled. That is by
        // `grain`: how far the pixel reaches over the clouds' (round, along). Its `print` on the deck is `off`, its
        // distance from the camera, wide, and that times off over the camera's height long, away from the camera;
        // `radial` is how nearly that way is the way to the hole, and `lead` how fast `along` runs against the log
        // of the distance. It is worked out from where the ray lands and not by a slope across pixels, which is
        // ragged from one 2 × 2 block to the next: as shading that showed as dots, and as heights it broke the
        // far cloud tops up in dots too. (0.46 is the square's mean height, and 0.43 its mean light.)
        //
        // Where the ray lands is taken from the closed form everywhere (`calm`, and `on` by it), a few parts in a
        // hundred out near the hole, where the clouds are faint: table A's bytes step, and a cloud top a step
        // nearer or further is seen a good way up or down the screen, so far clouds came out hatched.
        //
        // The big clouds go round as one (`u_deck.x`), not by Kepler as the streaks do: a square sheared apart
        // could not be lit beforehand. So a cloud keeps its shape, and changes as the streaks under it swell and
        // sink and as its billows pass over it.
        //
        // Past the ray's nearest point to the hole (`n` 1) they are left lying flat, one reading of the gas's noise
        // as light and dark. That limit has flattened the nearer clouds by there, so the two meet without a seam.
        //
        // The clouds begin 8 radii from the hole and are whole from 16, as the streaks fall to 0.15 of theirs:
        // streaks left whole ruled the clouds in stripes that didn't follow their shape.
        let (which, steps, share, least) = near ? ("big > 0.0", 72, "0.17", "0.16") : ("big < 1.0", 40, "0.2", "0.25")
        let big = alone ? "0.0" : "1.0 - smoothstep(0.02, 0.03, 273.0 * grain\(near ? " / 2.0" : ""))"
        func clouds(_ n: String) -> String { !deck ? "" : n == "0" ? """
            float foot = u_view.y / u_view.x;
            float pitch = 2.5 * u_view.z / (6.2831853 * u_view.y);
            float calm = max(weak0, 1e-4);
            vec2 on = on0 * u0 / calm;
            float out = smoothstep(1.0, 1.7, -log(3.0 * calm));
            vec2 back = vec2(0.0, foot) - on;
            float past = (1.0 / calm - foot) / 4.0;
            float lead = pitch * (1.0 + 0.25 / (calm * sqrt(past * past + 1.0)));
            float aside = length(back);
            float off = sqrt(aside * aside + u_view.z * u_view.z / (u_view.x * u_view.x));
            vec2 print = pixel * off * calm * vec2(off * u_view.x / u_view.z, 1.0);
            float radial = min(abs(dot(back, on)) * calm / max(aside, 1e-4), 1.0);
            float grain = max((print.x * sqrt(1.0 - radial * radial) + print.y * radial) / 6.2831853, lead * (print.x * radial + print.y)) * fine;
            // how much of the clouds' small heads, and of the clouds, a pixel is too far off to show, and the same
            // of the billows on them
            float coarse = smoothstep(0.2, 0.55, 1092.0 * grain);
            float level = smoothstep(0.2, 0.55, 273.0 * grain);
            float coarser = smoothstep(0.2, 0.55, 3276.0 * grain);
            float blurred = smoothstep(0.2, 0.55, 819.0 * grain);
            float swell = 0.08 + 0.2 * pattern;
            float big = \(big);
            float shade = 0.5;
            float flare = 0.0;
            if (out > 0.0 && \(which)) {
                float tall = 0.8 * out * u_view.x / (u_view.z * calm * foot);
                vec2 low = deckAt(on, foot, pitch, u_deck.x);
                vec2 high = deckAt(on + tall * back, foot, pitch, u_deck.x);
                high.x -= floor(high.x - low.x + 0.5);
                float thin = min(2.5 / (273.0 * length(high - low)), 1.0);
                high = mix(low, high, thin);
                // how deep a cloud's soft edge is: four times what a pixel takes in of the deck's depth, at least
                float soft = clamp(4.0 * print.x / (calm * tall * thin * aside), 0.028, 0.2);
                float puff = 0.26 * (1.0 - blurred);
                float sunk = 0.0;
                float stride = 0.0;
                float through = 1.0;
                float gapWas = 4.0;
                vec3 was = vec3(1.0, 0.5, 0.0);
                vec3 met = vec3(0.0);
                for (int k = 0; k < \(steps); k++) {
                    if (through < 0.05) { break; }
                    vec2 at = mix(high, low, min(sunk, 1.0));
                    vec4 c = texture2D(u_cloud, heapAt(at.x, at.y, vec2(25.0, 11.0)));
                    float over = 1.0 - sunk - swell - 0.62 * mix(mix(c.r, c.a, coarse), 0.46, level);
                    // the billows are read only where the ray is near enough for them to count
                    vec4 f = vec4(0.46, 1.0, 0.5, 0.46);
                    bool close = over < 0.54 * puff + 1.5 * soft;
                    if (close) { f = texture2D(u_cloud, heapAt(at.x + 0.37 + u_deck.y, at.y + 0.11, vec2(75.0, 33.0))); }
                    float gap = (over - puff * (mix(f.r, f.a, coarser) - 0.46) * (0.3 + 0.7 * c.b)) / soft;
                    float mist = abs(gap - gapWas) > 1e-4 ? (crossed(gap) - crossed(gapWas)) / (gap - gapWas) : clamp(1.0 - gap, 0.0, 1.0);
                    // past its soft edge a cloud lets nothing through
                    float hides = gap < -0.5 ? through : through * (1.0 - exp(-5.0 * mist * stride / soft));
                    // too far off for its small heads, a cloud is lit by how high it stands
                    float lit = mix(mix(c.g, clamp(0.43 + 1.6 * (c.a - 0.46), 0.0, 1.0), coarse), 0.43, level) * mix(1.0, f.g, 0.6 * (1.0 - max(blurred, coarser)));
                    vec3 now = vec3(lit * (1.0 + 1.2 * clamp(gap, 0.0, 1.0)), mix(c.b, 0.5, coarse) + (f.b - 0.5) * (1.0 - max(blurred, coarser)) * (0.35 + 0.65 * lit), sunk);
                    met += hides * mix(was, now, abs(gap - gapWas) > 1e-4 ? clamp((gapWas - 0.35) / (gapWas - gap), 0.0, 1.0) : 0.5);
                    through -= hides;
                    was = now;
                    gapWas = gap;
                    stride = max(\(share) * (close ? gap * soft : over - 0.54 * puff), \(least) * soft);
                    sunk += stride;
                }
                met += through * was;
                shade = 0.12 + 0.22 * (1.0 - met.z) + 0.3 * (met.y - 0.5) + 0.5 * min(met.x, 1.0);
                flare = 0.3 * max(met.x - 1.0, 0.0) * out;
            }
            \(near ? "veil = big * min(out * 20.0, 1.0);" : "")
            float relief = (2.0 * shade - 1.0) * out;
            float bands = mix(1.0, 0.15, out);
            """ : """
            float pitch = 2.5 * u_view.z / (6.2831853 * u_view.y);
            float out = smoothstep(1.0, 1.7, deep);
            vec4 lumps = (1.0 - smoothstep(vec4(0.2), vec4(0.55), 273.0 * max(span1, calm1 * pitch) * fine * vec4(1.0, 2.0, 4.0, 8.0))) * vec4(1.0, 0.85, 0.7, 0.55);
            float relief = 0.8 * billows(texture2D(u_gas, cloudAt(round + u_deck.x, -pitch * log(u1), vec2(25.0, 11.0))), lumps) * out;
            float bands = mix(1.0, 0.15, out);
            """ }
        // In a sky that drifts, the Milky Way's picture is mended where its two ends meet. They are the same line on
        // the sky and don't quite match (a step of 4 of 255, grey against mauve), which never showed while that
        // line stayed behind the camera; a drifting sky brings it across the screen. So half the difference between
        // the ends at this height is taken off one side and put on the other, fading out over 11° from the join.
        let mend = drifts ? """
            vec3 ends = texture2D(u_galaxy, vec2(0.0, lat / 3.1415927 + 0.5)).rgb - texture2D(u_galaxy, vec2(1.0, lat / 3.1415927 + 0.5)).rgb;
            float along = lon / 6.2831853 + 0.5;
            galaxy -= ends * (along < 0.5 ? 0.5 : -0.5) * max(1.0 - min(along, 1.0 - along) / 0.03, 0.0);
            """ : ""
        // In a sky that drifts, a star is drawn as the streak it left in this frame, so that one crossing several
        // pixels a frame slides and doesn't hop: `smear` is how far its image went over the screen (the sky turns
        // about the disc's axis, so a star moves along axis x sky), a pixel's distance from the star becomes its
        // distance from that streak, and the star's light is thinned by as much as the streak is longer than the
        // star is wide.
        // ponytail: the thinning takes every star to be 0.9 px in radius. The few bright ones are up to twice that,
        // and lose a little too much as they streak; give `thin` the star's own width if one is seen to dim.
        let smear = drifts ? """
            vec3 slide = cross(axis, sky) * u_shutter;
            vec2 smear = vec2(dot(slide, ring) * alongPx, (y.x * slide.y - y.y * slide.x) * roundPx);
            float thin = 1.0 / (1.0 + length(smear) / 1.6);
            """ : ""
        let streak = drifts ? """
            vec2 from = step.x * eastPx + step.y * northPx;
            from -= smear * clamp(dot(from, smear) / max(dot(smear, smear), 1e-12), -0.5, 0.5);
            """ : ""
        let (reach, thinned) = drifts ? ("length(from)", " * thin") : ("length(step.x * eastPx + step.y * northPx)", "")
        let deckSource = deck ? """
    // Where the deck's clouds are read in the gas's noise. `lattice` is two whole numbers that turn and scale the
    // disc's (round, along) onto the noise: whole, so its repeats still meet round the disc.
    vec2 cloudAt(float round, float along, vec2 lattice) {
        return (fract(vec2(lattice.x * round + lattice.y * along, lattice.x * along - lattice.y * round)) * vec2(512.0, 512.0) + 0.5) / vec2(513.0, 513.0);
    }

    // Where the deck's baked clouds are read (`clouds()` in BlackHole.swift), as `cloudAt` reads the noise.
    vec2 heapAt(float round, float along, vec2 lattice) {
        return (fract(vec2(lattice.x * round + lattice.y * along, lattice.x * along - lattice.y * round)) * 1024.0 + 0.5) / 1025.0;
    }

    // How much of a cloud's soft edge lies above a place `gap` up it (1 where the edge begins, 0 at the cloud's top,
    // less inside): the edge thickens evenly from nothing to whole, and this is that, summed from far above.
    float crossed(float gap) {
        float edge = clamp(gap, 0.0, 1.0);
        return min(gap, 1.0) - 0.5 * edge * edge;
    }

    // The clouds from the noise's four octaves, each counted by its `weights`. Four parts in ten of each octave
    // is its fold about its middle, which draws a crease along the valleys between billows.
    float billows(vec4 n, vec4 weights) {
        return dot(mix(n - 0.5, abs(2.0 * n - 1.0) - 0.33, 0.4), weights);
    }

    // Where a point of the deck (across, toward the camera) is in the clouds' own (round, along): see `clouds`.
    vec2 deckAt(vec2 p, float foot, float pitch, float turned) {
        float r = length(p);
        float past = (r - foot) / 4.0;
        return vec2(atan(p.y, p.x) / 6.2831853 + turned, pitch * (sign(past) * log(abs(past) + sqrt(past * past + 1.0)) + log(r)));
    }

    // How hot the deck is at a distance: `discHeat`, with two changes to the light before its fourth root is taken.
    // A tail is added (nothing at the inner edge, 4 parts in 10 of the light at 12 radii and half at 35): a thin
    // disc's own light is all but gone by 20 radii, and the deck has to be seen at 40. And past 12 radii the whole
    // falls off by the distance to the 1.5 more, so the deck cools from orange where the streaks end to deep red
    // under the camera, as the reference's does: at 35 radii it is 0.28 as hot as the hottest ring, 900 K to the
    // orange's 3,300, which is redder than a screen can show.
    float deckHeat(float u) {
        float x = sqrt(2.0 / u);
        float flux = x - 2.4494897 + 0.8660254 * log((x + 1.7320508) * 0.7174389 / ((x - 1.7320508) * 4.1815405));
        float own = max(flux, 0.0) * 8726.7 / (x * x * x * x * x * (x * x - 3.0));
        float tail = 8.0 * pow(3.0 * u, 2.5) * (1.0 - 3.0 * u) * (1.0 - 3.0 * u);
        return sqrt(sqrt((own + tail) * pow(min(12.0 * u, 1.0), 1.5)));
    }

    // The deck's light where a ray meets it, as `discLight` is the disc's. The deck is whole, its dark lanes too,
    // so no sky shows through a valley between clouds; it thins out over the last fifth of its radius, which is
    // far off in the horizon's haze.
    vec4 deckLight(vec3 hue, float seen, float gas, float u, float outer) {
        float there = clamp((1.0 / u - 3.0) / 0.12, 0.0, 1.0) * clamp((1.0 - outer / u) / 0.2, 0.0, 1.0);
        float glow = seen * seen;
        return vec4(hue * (glow * glow * there), there);
    }

    """ : ""
        // Over the disc the clouds join the streaks in the gas (the Streaks slider is both), and a fifth of the
        // Doppler shift shows at Beaming 1: at all of it the deck burns out to the left of the hole and is lost to
        // the right, and the reference's ring is as bright all the way round.
        let (heatOf, lightOf) = deck ? ("deckHeat", "deckLight") : ("discHeat", "discLight")
        let (banded, beamed, flared) = deck ? (" * bands + relief * u_streaks", " * 0.2", " * (1.0 + flare)") : ("", "", "")
        return deckSource + """
    // Where table A keeps a ray's distance: its e across, how far it has turned up (see Bending in BlackHole.swift).
    vec2 raysAt(float e2, float turn) {
        float furthest = (1.0 + e2) / (1.0 / 3.0 + 2.0 * e2 * sqrt(e2));
        return vec2((255.0 / (1.0 + 6.0 * e2) + 0.5) / 256.0, (clamp(turn / furthest, 0.0, 1.0) * 127.0 + 0.5) / 128.0);
    }

    // One over the distance, from table A's two bytes.
    float inverseRadius(vec4 t) { return (t.r + (t.g - 0.5) / 255.0) * 0.5; }

    // Which of table B's 1,024 entries keeps a ray's turn to its nearest point (a whole number is an entry's own
    // value), and that turn from an entry's three bytes.
    float turnsAt(float e2) { return clamp(1.0 - 2.0 * sqrt(max(-log(max(1.0 - e2 * 6.75, 1e-12)), 0.0) / 50.0), 0.0, 1.0) * 1023.0; }
    float turnToNearest(vec4 t) { return (t.r + (t.g - 0.5) / 255.0 + (t.b - 0.5) / 65025.0) * 8.0 + 1.5707963; }

    // How hot the disc is at a distance (one over it, u), against its hottest ring: the fourth root of the light a
    // thin disc gives off (Novikov & Thorne; Page & Thorne 1974), nothing at the inner edge and most at 4.8 radii.
    float discHeat(float u) {
        float x = sqrt(2.0 / u);
        float flux = x - 2.4494897 + 0.8660254 * log((x + 1.7320508) * 0.7174389 / ((x - 1.7320508) * 4.1815405));
        return sqrt(sqrt(max(flux, 0.0) * 8726.7 / (x * x * x * x * x * (x * x - 3.0))));
    }

    // Where the black-body table keeps a temperature's colour.
    vec2 heatAt(float kelvin) { return vec2((clamp(log(kelvin / 500.0) / 4.3820266, 0.0, 1.0) * 255.0 + 0.5) / 256.0, 0.5); }

    // Where the gas's noise is read: `round` in turns of the disc, `deep` in the log of the distance.
    vec2 gasAt(float round, float deep) {
        return (fract(vec2(round, deep / 1.2566371)) * vec2(512.0, 512.0) + 0.5) / vec2(513.0, 513.0);
    }

    // One generation's streaks, about ±0.3, from the noise's four octaves (coarse to fine). `cells` is how many of the
    // coarsest octave's cells a pixel spans; an octave fades out as its cells shrink toward a pixel, so fine streaks
    // seen edge on, or wound tight by age, melt into the glow instead of flickering.
    float streaks(vec4 n, float cells) {
        vec4 keep = 1.0 - smoothstep(vec4(0.2), vec4(0.55), cells * vec4(1.0, 2.0, 4.0, 8.0));
        return dot((n - 0.5) * keep, vec4(1.0, 0.7, 0.5, 0.35));
    }

    // A star's light `off` pixels from where it's drawn. `code` is the grid's byte for its brightness (1 at magnitude
    // −1.5, falling to 0 at 11) and `gain` the Stars slider times how far the hole has magnified it. A magnitude 9
    // star peaks at 0.22 before the stretch; brighter ones are wider as well as brighter. `room` is how far round a
    // star the pixels are sure to find it in the grid: its light is gone by there, and where the hole squeezes the
    // sky so hard that there's no room for it, it shrinks and dims instead of showing as a cut-off square.
    float starLight(float off, float code, float room, float gain) {
        float bright = 0.22 * exp(11.51 * code - 1.842) * gain;
        float fits = min(0.85 * (1.0 + 0.25 * log(1.0 + bright)), room / 2.2);
        float drawn = max(fits, 0.55);
        return bright * (fits * fits / (drawn * drawn)) * exp(-off * off / (drawn * drawn)) * (1.0 - smoothstep(0.6 * room, room, off));
    }

    // How much hotter or cooler a streak is than the disc round it (`gas` 0 to 1; no change at a half): a knot of
    // gas shines up to 12 times as bright as a lane between knots, and since brightness goes as the fourth power of
    // temperature, a knot is a quarter hotter than the disc round it and so whiter, a lane a third cooler and redder.
    float streakHeat(float gas) { return sqrt(sqrt((0.1 + 1.1 * pow(gas, 1.6)) / 0.46)); }

    // The light of the disc where a ray meets it, already times its opacity, and that opacity. `hue` is the gas's
    // colour there, `seen` its temperature against the hottest ring's as it reaches us, `gas` its streaks (0 to 1).
    // The disc thins out over the last 42% of its radius, lanes sooner than knots, so its rim is broken into wisps and
    // not feathered; and it stops short at the innermost orbit.
    vec4 discLight(vec3 hue, float seen, float gas, float u, float outer) {
        float fade = clamp((1.0 - outer / u) / 0.42, 0.0, 1.0);
        float there = clamp((1.0 / u - 3.0) / 0.12, 0.0, 1.0) * clamp(fade * sqrt(fade) * (0.7 + 2.6 * gas), 0.0, 1.0);
        float glow = seen * seen;
        return vec4(hue * (glow * glow * there), there);
    }

    void main() {
        \(deck && near ? "float veil = 0.0;   // how much of this pixel is a near cloud" : "")
        // The pixel's ray in the camera's frame (right, up, toward the hole), as a direction y round the hole on
        // screen and the sine of its angle off the hole. u_view: one over the camera's distance, the sine and
        // cosine of the tilt, one over the disc's outer edge.
        vec2 q = (\(place) - \(centre)) * vec2(2.0, 2.0 * u_size.y / u_size.x) * u_lens;
        float off2 = dot(q, q);
        vec2 y = q / max(sqrt(off2), 1e-6);
        float uc = u_view.x;
        float e = uc * sqrt(1.0 - uc) * sqrt(1.0 + off2) / max(sqrt(off2), 1e-5);
        float e2 = e * e;
        bool escapes = e2 < 0.14814815;
        // How many pixels out from the shadow's edge this one is, and how much of it lies outside: what lies beyond
        // the edge (the hairline, the finer images of the disc and the sky) is drawn by that share, so the edge is
        // smooth and not a staircase of whole pixels.
        // (fwidth is the sum of the slopes across and up: 4/π too much on average, taken off here.)
        // (Only near the edge: at the shadow's middle e2 grows without end and its slope can't place the edge.)
        float edge = (0.14814815 - e2) / max(fwidth(e2) * 0.785, 1e-12);
        float outside = e2 < 0.3 ? clamp(0.5 + edge, 0.0, 1.0) : 0.0;
        // The turn it has already made on its way in from infinity to the camera (first order in the hole's size,
        // good to 1e-5 with the camera 30 radii or more out), then to its nearest point.
        float w = sqrt(max(e2 - uc * uc, 1e-12));
        float toCamera = asin(min(uc / e, 1.0)) - 0.5 * uc * uc * uc * uc / (w * (2.0 * e2 - uc * uc + 2.0 * e * w));
        // Table B is read at the entries either side and mixed here: the GPU's own smoothing places a reading only
        // to about a 35th of an entry, which put the sky a tenth of a pixel out.
        float column = turnsAt(min(e2, 0.14814815));
        float entry = min(floor(column), 1022.0);
        float before = turnToNearest(texture2D(u_turns, vec2((entry + 0.5) / 1024.0, 0.5)));
        float after = turnToNearest(texture2D(u_turns, vec2((entry + 1.5) / 1024.0, 0.5)));
        float toNearest = mix(before, after, column - entry);
        // How much further round a ray one pixel over goes, in radians. Toward the shadow's edge it grows without
        // end, and with every half-turn more comes another, thinner image of the disc. It is table B's slope times
        // how far `column` moves for a step in e2, worked out here, times e2's slope across the pixel: the slope of
        // `column` itself grows too fast there for the GPU's, which it takes once for each 2 × 2 block of pixels, so
        // the hairline round the shadow (below) came out a pixel wide in one block and two in the next.
        // (fwidth is the sum of the slopes across and up: 4/π too much on average, taken off here.)
        float rest = max(1.0 - e2 * 6.75, 1e-9);
        float perE2 = 1023.0 * 6.75 / (50.0 * sqrt(max(-log(rest), 1e-9) / 50.0) * rest);
        float crowding = 2.0 * abs(after - before) * perE2 * fwidth(e2) * 0.785;
        float furthest = (1.0 + e2) / (1.0 / 3.0 + 2.0 * e2 * sqrt(e2));
        // The disc's plane cuts the ray's plane along a line this far round from the camera.
        float cut = mod(atan(-u_view.z, u_view.y * y.y), 3.1415927);

        // The ray can meet the disc once before its nearest point and once after: the second is found by mirroring
        // about the nearest point. The second holds the disc's far side arching over the hole (no half-turns), its
        // underside (one) and every finer ring.
        // ponytail: table A is left to the GPU's own smoothing, which puts the disc about a 20th of a pixel out. Read
        // its four entries and mix them here, as table B's two are, if the streaks ever look stepped (6 more reads).
        // ponytail: the light is taken to cross the disc in no time; the delay would only warp the streaks a little.
        float turn0 = toCamera + cut;
        float u0 = inverseRadius(texture2D(u_rays, raysAt(e2, turn0)));
        \(weak("0", "max(1.0 - smoothstep(0.55, 0.85, turn0), 1.0 - smoothstep(0.0025, 0.0051, e2))"))
        bool hit0 = turn0 < furthest && (!escapes || turn0 < toNearest) && u0 <= 1.0 / 3.0 && u0 >= u_view.w;
        float left = 2.0 * toNearest - toCamera - cut;
        float turn1 = mod(left, 3.1415927);
        float halfTurns = floor(left / 3.1415927);
        float u1 = inverseRadius(texture2D(u_rays, raysAt(e2, turn1)));
        \(weak("1", "1.0 - smoothstep(0.0025, 0.0051, e2)"))
        bool hit1 = escapes && left > 0.0 && turn1 < toNearest && turn1 < furthest && u1 <= 1.0 / 3.0 && u1 >= u_view.w;

        // Where it leaves for the sky, if it escapes.
        float away = 2.0 * toNearest - toCamera;
        vec3 sky = vec3(sin(away) * y, -cos(away));
        // The disc's plane in the camera's frame: across the screen, and toward the camera.
        vec3 across = vec3(1.0, 0.0, 0.0);
        vec3 near = vec3(0.0, -u_view.z, -u_view.y);
        vec3 axis = vec3(0.0, u_view.y, -u_view.z);
        // Where each meeting is in the disc, and how much of the disc one pixel takes in there: `deep` in the log
        // of the distance, `wide` in turns. (Worked out for every pixel, since a slope can't be taken inside a branch.)
        float round1 = cut + halfTurns * 3.1415927;
        vec2 on0 = vec2(sin(cut) * y.x, cos(cut) * u_view.y - sin(cut) * y.y * u_view.z) / max(u0, 1e-4);   // across, toward the camera
        vec2 on1 = vec2(sin(round1) * y.x, cos(round1) * u_view.y - sin(round1) * y.y * u_view.z) / max(u1, 1e-4);
        float deep0 = -log(3.0 * max(u0, 1e-4));
        float deep1 = -log(3.0 * max(u1, 1e-4));
        float grain0 = fwidth(deep0);
        float grain1 = fwidth(deep1);
        float wide0 = length(fwidth(on0)) * u0 / 6.2831853;
        float wide1 = length(fwidth(on1)) * u1 / 6.2831853;
        \(slopes)
        // The sky where the ray leaves for, as longitude and latitude in the scene's frame, and the Milky Way there.
        // (Read for every pixel: a texture with smaller copies of itself can't be read inside a branch either.)
        // (When the sky drifts, `home` is that direction in the frame the sky is kept in: the camera's, turned
        // about the disc's axis by as far as the camera has gone round the hole.)
        \(drifts ? "vec3 home = u_sky * sky;" : "")
        float lon = atan(\(sky).x, \(sky).z);
        float lat = asin(clamp(\(sky).y, -1.0, 1.0));
        vec3 galaxy = texture2D(u_galaxy, vec2(lon / 6.2831853 + 0.5, lat / 3.1415927 + 0.5)).rgb;
        \(mend)
        float pixel = fwidth(q.x);   // one pixel, in the units of q

        vec3 col = vec3(0.0);
        if (u_checks > 0.5) {
            // the prototype's checks: on the first part of the disc met, in distance and angle; on the sky, 5° squares
            vec2 on = hit0 ? on0 : on1;
            float disc = 0.25 + 0.75 * mod(floor(length(on) * 1.5) + floor(atan(on.x, on.y) / 0.2617994), 2.0);
            float squares = 0.12 + 0.3 * mod(floor(atan(dot(sky, across), dot(sky, near)) * 11.459156)
                                             + floor(asin(clamp(dot(sky, axis), -1.0, 1.0)) * 11.459156), 2.0);
            col = vec3(hit0 || hit1 ? disc : escapes ? squares : 0.0);
        } else {
            // The gas turns about the disc's axis so that the left comes toward us. `lean` is how far the light's
            // own turning about the hole goes with the gas's: it sets the Doppler shift, the same for every image.
            float lean = -y.x * u_view.y;
            // each streak generation's weight: none at birth and at the end, most at half its life
            vec3 weight = (1.0 - cos(u_age * (6.2831853 / 60.0))) / 3.0;
            vec4 light = vec4(0.0);   // rgb, and how much of what lies behind is hidden
            // Drawn alone and small for the glow, the disc keeps its fine streaks however many a pixel spans (`fine`
            // is 0 then): melted into their middle they would lose the knots, which is most of their light. And
            // each pixel then reads the streaks at a place of its own, picked at random: the streaks are the same
            // kind of thing all round the disc, so that is a fair sample of them, and the blur sees their average
            // with no knot left in it to leave its mark on the glow.
            float fine = \(alone ? "0.0" : "1.0");
            \(alone ? "vec2 astray = hash42(v_tex_coord * 7919.0 + u_age.xy).xy * vec2(1.0, 1.2566371);" : "")

            if (hit1) {
                float spin = sqrt(0.5 * u1 * u1 * u1) / 6.2831853;   // turns a unit of time, by Kepler
                float round = atan(on1.y, on1.x) / 6.2831853;
                float deep = deep1;
                \(alone ? "round += astray.x; deep += astray.y;" : "")
                vec3 run = spin * u_age;                              // how far each generation's gas has run since birth
                vec3 cells = 10.0 * (wide1 + 1.5 * run * grain1) * fine;
                float pattern = dot(weight, vec3(streaks(texture2D(u_gas, gasAt(round + run.x + u_seedRound.x, deep + u_seedDeep.x)), max(cells.x, grain1 * 9.6 * fine)),
                                                 streaks(texture2D(u_gas, gasAt(round + run.y + u_seedRound.y, deep + u_seedDeep.y)), max(cells.y, grain1 * 9.6 * fine)),
                                                 streaks(texture2D(u_gas, gasAt(round + run.z + u_seedRound.z, deep + u_seedDeep.z)), max(cells.z, grain1 * 9.6 * fine))));
                \(clouds("1"))
                float gas = smoothstep(0.0, 1.0, 0.5 + pattern * 2.1 * u_streaks\(banded));
                float seen = pow(sqrt(1.0 - 1.5 * u1) / (1.0 - sqrt(0.5 * u1 * u1 * u1) * lean / e), u_beaming\(beamed)) * \(heatOf)(u1) * streakHeat(gas);
                light = \(lightOf)(texture2D(u_heat, heatAt(seen * u_peak.x)).rgb, seen, gas, u1, u_view.w);
            }
            // At the shadow's edge the images of the disc pile up thinner than pixels. Drawn one by one they come out
            // as stray dots, so there they give way to what they average to: a quarter of every half-turn is lit,
            // and it comes to 0.14 of the disc's light at 5 radii. That is the hairline round the shadow.
            // ponytail: 0.14 was worked out for the disc from afar, 3 to 11 radii. Over the disc it is taken as it
            // is, of a deck with more light further out; work it out for 200 radii if the hairline looks faint there.
            // `piled` is how much of the pixel lies where they do, its outer edge drawn as smooth as the shadow's:
            // `crowding` falls as one over the distance from the edge, so it passes 1 at `edge` times `crowding`
            // pixels out (about one, at every size). Inside the shadow's edge it is all hairline, by `outside`.
            float piled = escapes ? clamp(0.5 + edge * (crowding - 1.0), 0.0, 1.0) : 1.0;
            if (outside > 0.0 && piled > 0.0) {
                float seen = pow(0.83666 / (1.0 - 0.063246 * lean / e), u_beaming\(beamed)) * 0.998 * streakHeat(0.5);
                light = mix(light, vec4(0.14 * \(lightOf)(texture2D(u_heat, heatAt(seen * u_peak.x)).rgb, seen, 0.5, 0.2, u_view.w).rgb, 0.2), piled);
            }
            light.rgb *= outside;
            if (hit0) {
                float spin = sqrt(0.5 * u0 * u0 * u0) / 6.2831853;
                float round = atan(on0.y, on0.x) / 6.2831853;
                float deep = deep0;
                \(alone ? "round += astray.x; deep += astray.y;" : "")
                vec3 run = spin * u_age;
                vec3 cells = 10.0 * (wide0 + 1.5 * run * grain0) * fine;
                float pattern = dot(weight, vec3(streaks(texture2D(u_gas, gasAt(round + run.x + u_seedRound.x, deep + u_seedDeep.x)), max(cells.x, grain0 * 9.6 * fine)),
                                                 streaks(texture2D(u_gas, gasAt(round + run.y + u_seedRound.y, deep + u_seedDeep.y)), max(cells.y, grain0 * 9.6 * fine)),
                                                 streaks(texture2D(u_gas, gasAt(round + run.z + u_seedRound.z, deep + u_seedDeep.z)), max(cells.z, grain0 * 9.6 * fine))));
                \(clouds("0"))
                float gas = smoothstep(0.0, 1.0, 0.5 + pattern * 2.1 * u_streaks\(banded));
                float seen = pow(sqrt(1.0 - 1.5 * u0) / (1.0 - sqrt(0.5 * u0 * u0 * u0) * lean / e), u_beaming\(beamed)) * \(heatOf)(u0) * streakHeat(gas)\(flared);
                vec4 front = \(lightOf)(texture2D(u_heat, heatAt(seen * u_peak.x)).rgb, seen, gas, u0, u_view.w);
                light = vec4(front.rgb + (1.0 - front.a) * light.rgb, 1.0 - (1.0 - front.a) * (1.0 - light.a));
            }

            // Behind the disc, where the ray gets away: the Milky Way's glow (stored as its value to the 0.6) and the
            // catalogue's stars.
            vec3 behind = vec3(0.0);
            if (escapes && light.a < 0.996) {
                behind = pow(galaxy, vec3(3.667)) * (3.2 * u_milkyway);
                // How the hole stretches the sky here. Leaving at an angle `away` round the hole, a ray one step
                // further out on screen leaves `outward` times that step further round; so a step on the sky along
                // the ring's radius, or round the ring, is this many pixels on screen.
                float tand = sqrt(off2);
                float sind = tand / sqrt(1.0 + off2);
                float swing = max(-log(max(1.0 - e2 * 6.75, 1e-12)), 1e-9);
                float outward = 2.0 * (after - before) * 1023.0 * 6.75 / (50.0 * sqrt(swing / 50.0) * max(1.0 - e2 * 6.75, 1e-9)) * 2.0 * e2 / tand
                              - 1.0 / sqrt((1.0 + off2) * max(1.0 - uc - sind * sind, 1e-6));
                float side = abs(sin(away)) < 1e-4 ? 1e-4 : sin(away);   // (nought dead behind the hole, where a star is a ring)
                float alongPx = (1.0 + off2) / (outward * pixel);
                float roundPx = tand / (side * pixel);
                float magnified = min(sind / abs(outward * side), 6.0);
                // a cell east, and a cell north, as pixels on screen
                // (in a sky that drifts, east and north are worked out in its own frame and brought back to the camera's)
                float level = sqrt(max(1.0 - \(sky).y * \(sky).y, 1e-6));
                vec3 ring = vec3(cos(away) * y, sin(away));
                vec3 east = vec3(\(sky).z, 0.0, -\(sky).x) / level\(back);
                vec3 north = vec3(-\(sky).y * \(sky).x, level * level, -\(sky).y * \(sky).z) / level\(back);
                vec2 eastPx = vec2(dot(east, ring) * alongPx, (y.x * east.y - y.y * east.x) * roundPx) * (0.0030680 * level);
                vec2 northPx = vec2(dot(north, ring) * alongPx, (y.x * north.y - y.y * north.x) * roundPx) * 0.0030680;
                float room = 0.5 * abs(eastPx.x * northPx.y - eastPx.y * northPx.x) / max(max(length(eastPx), length(northPx)), 1e-6);
                \(smear)
                // the four cells round this pixel's place on the sky: any star near enough to light it is in one
                // ponytail: the stretch is taken at the pixel, which keeps a star round except right at the ring
                // dead behind the hole, where one or two come out as short dashes. Fine while the sky stands still;
                // in a sky that drifts, stars pass through there all the time, and are streaks there anyway.
                vec2 place = vec2(lon / 6.2831853 + 0.5, lat / 3.1415927 + 0.5) * vec2(2048.0, 1024.0);
                vec2 corner = floor(place - 0.5);
                for (int k = 0; k < 4; k++) {
                    vec2 cell = corner + vec2(mod(float(k), 2.0), floor(float(k) / 2.0));
                    vec4 star = texture2D(u_catalogue, (vec2(mod(cell.x, 2048.0), clamp(cell.y, 0.0, 1023.0)) + 0.5) / vec2(2048.0, 1024.0));
                    if (star.b > 0.0) {
                        vec2 step = cell + (star.rg * 255.0 + 0.5) / 256.0 - place;
                        vec3 hue = mix(vec3(1.0), texture2D(u_heat, vec2((star.a * 255.0 + 0.5) / 256.0, 0.5)).rgb, 0.7);
                        // Its twinkle: two slow rhythms of its own, 3 to 8 seconds long (15 to 39 beats to u_beat's
                        // two minutes), each starting where it likes. They are the star's, not the pixel's: picked by
                        // its cell in the grid, so both of a star's images keep time. Together they move its
                        // brightness code by up to 0.0695 either way, which is 0.87 of a magnitude.
                        vec4 own = hash42(vec2(mod(cell.x, 2048.0), clamp(cell.y, 0.0, 1023.0)));
                        float swell = sin(6.2831853 * (floor(15.0 + 25.0 * own.x) * u_beat + own.z)) + sin(6.2831853 * (floor(15.0 + 25.0 * own.y) * u_beat + own.w));
                        \(streak)
                        behind += hue * starLight(\(reach), star.b + 0.03475 * u_twinkle * swell, room, u_stars * magnified\(thinned));
                    }
                }
                behind *= outside;
            }
            // Galaxy's stretch, asinh on brightness with the colour kept: it lifts the disc's faint outer part, holds
            // the bright side without bleaching it and leaves black black. Brightness here is the strongest channel,
            // not Galaxy's weighted sum, so the three disc colours expose alike; and the curve reaches full short of
            // the brightest gas, where red clips first, then green, and past that it burns out to white, as the
            // hot side did in the mock-ups (about 6% of the disc there).
            vec3 x = light.rgb * (u_brightness * u_peak.y * 8.0) + (1.0 - light.a) * behind;
            float most = max(x.r, max(x.g, x.b)) + 0.0001;
            float stretched = log(20.0 * most + sqrt(400.0 * most * most + 1.0)) / 5.8; // asinh(20 most) / asinh(165)
            col = mix(min(x * stretched / most, 1.0), vec3(1.0), smoothstep(0.88, 1.2, stretched));
            // The glow: the disc's own light, spread (`spread` in BlackHole.swift makes u_halo from this same shader,
            // and keeps it as cube roots). It is light, so it is added as light: the picture's values to the 2.2.
            float shines = step(0.0005, most);
            if (u_glow > 0.0) {
                vec3 halo = texture2D(u_halo, (\(place) - \(centre)) * u_haloFit + \(centre)).rgb;
                vec3 spread = 0.45 * u_glow * halo * halo * halo;
                col = pow(pow(col, vec3(2.2)) + spread, vec3(1.0 / 2.2));
                shines = max(shines, step(5e-6, max(spread.r, max(spread.g, spread.b))));
            }
            // dithered against banding, but not where nothing shines: the shadow stays exactly black
            col += (hash21(\(place) * u_size * 2.0) - 0.5) / 128.0 * shines;
        }
        gl_FragColor = vec4(col, 1.0)\(deck && near ? " * veil" : "");
    }
    """
    }
}
