import ImageIO
import SpriteKit

@MainActor func fireflies(size: CGSize) -> SKScene { Fireflies(size: size) }

/// A broad meadow by night, a real photo relit under a sky full of stars (or one picked: an afterglow, blue hour, as
/// it first was, a moonlit night, or the real evening where you are), with fog drifting low over the grass and
/// softening the treeline. Fireflies glow as soft cream lights, each flying its own slow path and glowing every few seconds, so
/// the field twinkles the way a real one does: small and bright by the treeline, where the lens is focused, and
/// wider, fainter discs the nearer they fly.
final class Fireflies: SKScene, BatteryPaced {
    /// The sky it sits under: Night unless another is picked, where the glows show best, so that it looks its best to
    /// someone trying it at any hour (Dave; it was always blue hour until the skies were built, and for an hour that
    /// day it followed the evening, which waits at Afterglow all day). Following the evening, it is the sky for the
    /// real Sun's height where you are (`evening`).
    nonisolated static let sky = Knob(key: "fireflies.sky", label: "Sky", range: 0...4, standard: 2,
                                      format: .choice(["Afterglow", "Blue hour", "Night", "Moonlit", "Follow the evening"]))
    /// When they glow: each on its own clock, or in waves, rings of glows spreading over the field (`ring`).
    nonisolated static let rhythm = Knob(key: "fireflies.rhythm", label: "Rhythm", range: 0...1, standard: 0,
                                         format: .choice(["Each its own", "In waves"]))
    /// Whether a bat crosses the sky now and then (`flyBat`).
    nonisolated static let bats = Knob(key: "fireflies.bats", label: "A bat now and then", range: 0...1, standard: 1, format: .toggle)
    nonisolated static let knobs = [
        Knob(key: "fireflies.density", label: "Fireflies", range: 0.25...2, standard: 1, format: .times),
        Knob(key: "fireflies.fog", label: "Fog", range: 0...1, standard: 0.5),
        Knob(key: "fireflies.speed", label: "Speed", range: 0.25...2, standard: 1, format: .times),
        Knob(key: "fireflies.wind", label: "Wind", range: 0...1, standard: 0.5),
        sky, rhythm, bats,
    ]

    /// The colours a field can glow in. Cream is the one it always had; lemon green is what the common eastern
    /// firefly, Photinus pyralis, really is (about 563 nm), green is Photuris, amber the warm end of the family, and
    /// blue ghost Phausis reticulata, whose glow looks blue-white to eyes used to the dark. With no pick (Random),
    /// each scene built takes one.
    nonisolated static let colours: [(name: String, colour: SIMD3<Float>)] = [
        ("Cream", [0.996, 0.941, 0.612]), ("Lemon green", [0.86, 0.98, 0.45]), ("Green", [0.62, 1.0, 0.46]),
        ("Amber", [1.0, 0.80, 0.38]), ("Blue ghost", [0.62, 0.92, 0.88]),
    ]
    /// Each swatch is its glow coming up out of the dusk.
    static let palette = PaletteChoice(key: "fireflies.color", options: colours.map { ($0.name, [[0.05, 0.065, 0.11], $0.colour * 0.5, $0.colour],
                                                                                         [[0.05, 0.065, 0.11], $0.colour * 0.5, $0.colour]) },
                                       standard: "Cream", title: "Color")

    /// On battery it holds to its wallpaper's 20 fps, as it always did.
    let batteryRate: Int? = nil
    /// On mains power it holds to 30: nothing in it moves 2 device pixels a frame at that, where a higher rate would
    /// show (the fastest thing on screen is the nearest firefly, 3 m off, drifting 47 a second on a 14-inch MacBook
    /// Pro), until Speed is over 1.25×, and but for the few seconds a bat is crossing, which is quick.
    private(set) var mainsRate: Int? = 30 {
        didSet { if mainsRate != oldValue { NotificationCenter.default.post(name: .batteryRateChanged, object: self) } }
    }
    nonisolated static func ceiling(speed: Double, bat: Bool) -> Int? { speed > 1.25 || bat ? nil : 30 }

    /// One firefly, in metres: across from the middle of the view, up from the grass, and away from the eye.
    private struct Fly {
        let node: SKSpriteNode
        var x: CGFloat = 0, y: CGFloat = 0, d: CGFloat = 1
        var vx: CGFloat = 0, vd: CGFloat = 0 // its drift between flashes, m/s
        var lamp = -1 // which of the lights on the grass it has while it glows, or -1
        var lift: CGFloat = 0 // how far the photo's own ground stands above the ground plane under it
        var next: CGFloat // when its next glow starts
        let period: CGFloat
        let glow: CGFloat // how long it glows, in seconds
        let peak: CGFloat // how bright it gets, of 1
        let joins: Bool // whether it glows with the waves, when the field glows in them
    }

    // The view, fitted to the photo: the eye's height above the grass, the horizon as a fraction of the height, and
    // the focal length in screen heights. On a screen wider than the photo, the photo is scaled up to fill the width,
    // and the view with it, and its top edge is raised by half the height it gains (`top`): scaled from its top edge
    // alone, all of that fell off the bottom, and a 21:9 screen kept only a strip of the far field under 55% of sky.
    // The meadow runs from just below the screen back to the treeline, in metres.
    private let eye = MeadowPhoto.eye, nearest = MeadowPhoto.nearest, treeline = MeadowPhoto.treeline
    private lazy var stretch = max(1, size.width / (size.height * MeadowPhoto.top * MeadowPhoto.aspect))
    private lazy var top = MeadowPhoto.top + min((stretch - 1) * MeadowPhoto.top / 2, 0.2)
    private lazy var horizon = onScreen(MeadowPhoto.horizon)
    private lazy var focal = MeadowPhoto.focal * stretch
    private let pool = 800 // twice the standard count, for the density knob
    /// The lens: the distance it's focused at, in metres, how fast a light off that distance spreads into a disc
    /// (its radius in screen heights for each 1/m between them), and the most it spreads one, in points: 10 pt at 6 m
    /// and 5 pt at 10 m on a 14-inch MacBook Pro, 18 pt from 4 m in, and under a point from 30 m back, so the far
    /// field stays small sharp lights. (At 0.075 with no limit, as it first was, the near ones were up to 66 pt
    /// across: "a bit too large", Dave.)
    private static let focus: CGFloat = 35, lens: CGFloat = 0.05, widest: CGFloat = 18
    /// The field's colour: the orbs, their halos and their light on the grass.
    private lazy var tint = SKUniform(name: "u_tint", vectorFloat3: {
        let pick = UserDefaults.standard.string(forKey: Self.palette.key) ?? Self.palette.standard
        return (Self.colours.first { $0.name == pick } ?? Self.colours.randomElement(using: &rng)!).colour
    }())
    // The sky in force, as the shaders take it (`Look`), and where the Moon stands, in points, with its weight.
    private let skyLook = SKUniform(name: "u_sky", matrixFloat4x4: Look.blueHour.sky), haze = SKUniform(name: "u_haze", vectorFloat4: Look.blueHour.haze)
    private let skylight = SKUniform(name: "u_light", vectorFloat4: Look.blueHour.light), mistColour = SKUniform(name: "u_mist", vectorFloat4: Look.blueHour.mist)
    private let moonlight = SKUniform(name: "u_moon", vectorFloat3: .zero)
    private let sky = SKSpriteNode(color: .black, size: .zero)
    private var skyUniforms: [SKUniform] = []
    private var moon: SKSpriteNode?
    /// Whether the sky's shader draws the faint dense stars: nil until it has one.
    private var dusty: Bool?
    /// How many fireflies are out, of the Fireflies setting's count: 1 but under a sky that follows the evening.
    private var busy: CGFloat = 1
    /// When the sky was last set, by SpriteKit's clock.
    private var looked: TimeInterval = 0
    private let fog = SKUniform(name: "u_fog", float: Float(Fireflies.knobs[1].value))
    private let wind = SKUniform(name: "u_wind", float: Float(Fireflies.knobs[3].value))
    // Eight lights on the grass from flies within 14 m, each a column: where it's centred (in the photo's texture
    // coordinates), the photo's width over its radius, and how bright it is. A fly takes one only as its glow starts
    // and keeps it to the end (`taken`), so no light pops in or out.
    let lamps = [SKUniform(name: "u_lamps0", matrixFloat4x4: .init()), SKUniform(name: "u_lamps1", matrixFloat4x4: .init())]
    private var light = [SIMD4<Float>](repeating: .zero, count: 8), taken = [Bool](repeating: false, count: 8)
    private(set) var photoFrame = CGRect.zero
    /// The photo's log distance down 64 columns, bottom row first, to lift flies over ground that rises above the plane.
    /// Trees (and the sky) read as farther than any fly, so none is lifted over them.
    private var columns: [[CGFloat]] = []

    private var flies: [Fly] = []
    /// The bat: when it next sets out, by the scene's clock, how long it takes to cross, and from where to where.
    var bat = (node: SKSpriteNode(), out: CGFloat(0), seconds: CGFloat(6), from: CGPoint.zero, to: CGPoint.zero)
    /// Where the field's busy patches fall, a phase across and one away: placed afresh for each scene.
    private var patches = CGPoint.zero
    /// The females' lights, each with when it next comes on: a small pool, since few answer at once.
    private var answers: [(node: SKSpriteNode, at: CGFloat)] = []
    private static let answer: CGFloat = 1.4 // how long a female's answer lasts, in seconds
    // "fireflies.seed" is for the tests, which want the same field twice; nothing else sets it.
    private var rng = SplitMix(state: UInt64(exactly: UserDefaults.standard.integer(forKey: "fireflies.seed")).flatMap { $0 == 0 ? nil : $0 }
                               ?? .random(in: 1...UInt64.max))
    private var time: TimeInterval = 0
    private var lastTime: TimeInterval?
    /// How many fireflies are glowing, and the females' lights that are on, each where it is on screen.
    var lit: Int { flies.count { !$0.node.isHidden } }
    var answering: [CGPoint] { answers.filter { !$0.node.isHidden }.map(\.node.position) }

    override func sceneDidLoad() {
        meadow()
        let shader = SKShader(source: shaderCommon + Self.flySource, uniforms: [tint])
        shader.attributes = [SKAttribute(name: "a_fly", type: .vectorFloat4)]
        let lamp = {
            let node = SKSpriteNode(color: .white, size: CGSize(width: 1, height: 1))
            node.shader = shader
            node.blendMode = .screen // light on the picture, not paint over it: two that overlap are brighter
            node.isHidden = true
            self.addChild(node)
            return node
        }
        patches = CGPoint(x: CGFloat.random(in: 0...(2 * .pi), using: &rng), y: CGFloat.random(in: 0...(2 * .pi), using: &rng))
        answers = (0..<40).map { _ in (lamp(), -10) }
        for i in 0..<pool {
            let node = lamp()
            // Each starts somewhere in its own cycle, some part-way through a glow, so the field is as full on the first
            // frame as it ever is: starting them all from now left the meadow empty for a second, and thin for three,
            // whenever it came up. No two glow alike: 2.2 to 3.8 s long, most at full brightness and some down to half.
            let period = CGFloat.random(in: 6...10, using: &rng), glow = CGFloat.random(in: 2.2...3.8, using: &rng)
            var fly = Fly(node: node, next: .random(in: -glow...(period - glow), using: &rng), period: period, glow: glow,
                          peak: 1 - 0.5 * pow(.random(in: 0...1, using: &rng), 2), joins: i % 3 != 0)
            spawn(&fly)
            if fly.joins, Self.rhythm.value > 0.5 { fly.next = ring(after: -fly.glow, fly.x, fly.d) }
            flies.append(fly)
        }
        // A bat 14 pt across, wings spread: flown flipped top to bottom and back, it beats them.
        bat.node = SKSpriteNode(texture: paint(CGSize(width: 16, height: 8)) { ctx in
            ctx.setFillColor(rgb(0.012, 0.014, 0.022, 0.92))
            let outline: [(CGFloat, CGFloat)] = [(0.3, 7.4), (2.6, 4.6), (4.2, 5.6), (5.8, 3.6), (7.1, 4.6), (8, 1.8), (8.9, 4.6), (10.2, 3.6), (11.8, 5.6),
                                                 (13.4, 4.6), (15.7, 7.4), (11.5, 7), (8.9, 5.8), (8.7, 7), (8, 6.2), (7.3, 7), (7.1, 5.8), (4.5, 7)]
            ctx.addLines(between: outline.map { CGPoint(x: $0.0, y: $0.1) })
            ctx.fillPath()
        }, size: CGSize(width: 14 * stretch, height: 7 * stretch))
        bat.node.zPosition = -890 // in front of the sky and the Moon, behind the trees
        bat.node.isHidden = true
        addChild(bat.node)
        sendBat(in: 40...100, from: 0)
        mainsRate = Self.ceiling(speed: Self.knobs[2].value, bat: !bat.node.isHidden)
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged), name: UserDefaults.didChangeNotification, object: nil)
    }

    /// A height in the photo, as a fraction of the screen height.
    private func onScreen(_ v: CGFloat) -> CGFloat { top - (MeadowPhoto.top - v) * stretch }

    @objc private func settingsChanged() {
        fog.floatValue = Float(Self.knobs[1].value)
        wind.floatValue = Float(Self.knobs[3].value)
        mainsRate = Self.ceiling(speed: Self.knobs[2].value, bat: !bat.node.isHidden)
        dressSky()
    }

    /// Puts the sky Settings asks for into the shaders: at once when it's picked, and every ten seconds under a sky
    /// that follows the evening.
    private func dressSky() {
        let look: Look = switch Int(Self.sky.value) {
        case 0: .afterglow
        case 1: .blueHour
        case 2: .night
        case 3: .moonlit
        default: .evening(Self.sunAltitude(at: Date()))
        }
        (skyLook.matrixFloat4x4Value, haze.vectorFloat4Value, skylight.vectorFloat4Value, mistColour.vectorFloat4Value) = (look.sky, look.haze, look.light, look.mist)
        busy = Self.sky.value == 4 ? CGFloat(look.mist.w) : 1
        // The faint dense stars cost a hash at every pixel of the sky, so only a sky dark enough to show them draws them.
        if case let dust = look.sky.columns.1.w > 0, dust != dusty {
            dusty = dust
            sky.shader = SKShader(source: shaderCommon + Self.skySource(dusty: dust), uniforms: skyUniforms)
        }
        let spot = CGPoint(x: size.width * 0.7, y: size.height * (onScreen(MeadowPhoto.skyline) + 0.12)), up = look.light.w > 0
        if up, moon == nil { // the full Moon, about twice as wide as the lens would draw it, as a low Moon looks
            let disc = SKSpriteNode(texture: Self.moonDisc(), size: CGSize(width: 26 * stretch, height: 26 * stretch))
            disc.position = spot
            disc.zPosition = -900
            addChild(disc)
            moon = disc
        }
        moon?.isHidden = !up
        moonlight.vectorFloat3Value = [Float(spot.x), Float(spot.y), look.light.w]
    }

    /// The Sun's height where you are, in degrees: under the horizon it's below 0. By the place Atrium already knows
    /// or guesses from the time zone, so following the evening never asks for your location. `fireflies.sun` stands
    /// in for it, for the tests and for pictures; nothing else sets it.
    private static func sunAltitude(at date: Date) -> Double {
        if let asked = UserDefaults.standard.object(forKey: "fireflies.sun") as? Double { return asked }
        let here = Location.shared.coordinate, jd = Sky.julianDate(date)
        return asin(normalize(Sky.horizonMatrix(jd: jd, latitude: here.latitude, longitude: here.longitude) * Sky.sun(jd)).z) * 180 / .pi
    }

    /// How far the sky has come through the evening with the Sun `altitude` degrees up: `dusk` is 1 for Afterglow,
    /// while the Sun is up and until it is 2° down, easing to 0, Blue hour, by 5° down; `dark` eases from 0 at 8° down
    /// to 1, Night, at 14°. So it is Blue hour from 5° to 8° down, and all day it waits at Afterglow.
    nonisolated static func evening(_ altitude: Double) -> (dusk: Double, dark: Double) {
        func ease(_ a: Double, _ b: Double) -> Double { let t = min(max((altitude - a) / (b - a), 0), 1); return t * t * (3 - 2 * t) }
        return (ease(-5, -2), 1 - ease(-14, -8))
    }

    /// The full Moon as it faces us, 128 pixels across, drawn once from The Moon's own map (NASA's CGI Moon Kit, the
    /// near side from 100° west to 100° east: `TheMoon`), each pixel looked up where a globe seen from far off has
    /// it. Warmed and dimmed toward its edge, as a low Moon is through the haze.
    private static func moonDisc() -> SKTexture {
        sharedTexture("fireflies-moon") {
            let n = 128, options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 512] as CFDictionary
            guard let source = CGImageSourceCreateWithURL(resource("moon-colour.heic") as CFURL, nil),
                  let map = CGImageSourceCreateThumbnailAtIndex(source, 0, options) else { return SKTexture() }
            let (w, h) = (map.width, map.height), space = CGColorSpace(name: CGColorSpace.sRGB)!, alpha = CGImageAlphaInfo.premultipliedLast.rawValue
            var from = [UInt8](repeating: 0, count: w * h * 4), disc = [UInt8](repeating: 0, count: n * n * 4)
            CGContext(data: &from, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: space, bitmapInfo: alpha)?
                .draw(map, in: CGRect(x: 0, y: 0, width: w, height: h))
            for j in 0..<n {
                for i in 0..<n {
                    let x = (Double(i) + 0.5) / Double(n) * 2 - 1, y = 1 - (Double(j) + 0.5) / Double(n) * 2, r = (x * x + y * y).squareRoot()
                    guard r < 1 else { continue }
                    let z = (1 - r * r).squareRoot(), edge = min((1 - r) * Double(n) / 2, 1) // a pixel of soft edge
                    let column = min(Int((atan2(x, z) / (200 * .pi / 180) + 0.5) * Double(w)), w - 1), row = min(Int((0.5 - asin(y) / .pi) * Double(h)), h - 1)
                    for (c, warmth) in [1.0, 0.94, 0.80].enumerated() {
                        let level = Double(from[(row * w + column) * 4 + c]) / 255 * 1.45 + 0.04
                        disc[(j * n + i) * 4 + c] = UInt8(min(level * warmth * (0.8 + 0.2 * z), 1) * edge * 255)
                    }
                    disc[(j * n + i) * 4 + 3] = UInt8(edge * 255)
                }
            }
            let image = CGContext(data: &disc, width: n, height: n, bitsPerComponent: 8, bytesPerRow: n * 4, space: space, bitmapInfo: alpha)?.makeImage()
            return image.map { SKTexture(cgImage: $0) } ?? SKTexture()
        }
    }

    /// The sky, from the lowest point it shows between the trees, then the meadow photo behind every firefly. Flies
    /// fly over the photo's own ground (`lift`), so no grass need be drawn in front of them.
    private func meadow() {
        let photo = MeadowPhoto.photo, base = onScreen(MeadowPhoto.sky)
        sky.size = CGSize(width: size.width, height: size.height * (1 - base))
        sky.anchorPoint = .zero
        sky.position = CGPoint(x: 0, y: size.height * base)
        sky.zPosition = -1000
        skyUniforms = [
            SKUniform(name: "u_size", vectorFloat2: [Float(size.width), Float(size.height)]), SKUniform(name: "u_base", float: Float(base)),
            SKUniform(name: "u_horizon", float: Float(onScreen(MeadowPhoto.skyline))), skyLook, haze, moonlight, fog, WallpaperTime.now,
        ]
        addChild(sky)
        dressSky()

        let width = size.height * MeadowPhoto.top * MeadowPhoto.aspect * stretch, height = width / MeadowPhoto.aspect
        photoFrame = CGRect(x: (size.width - width) / 2, y: size.height * top - height, width: width, height: height)
        let aux = MeadowPhoto.aux.cgImage(), rows = aux.height
        var rgba = [UInt8](repeating: 0, count: 64 * rows * 4)
        CGContext(data: &rgba, width: 64, height: rows, bitsPerComponent: 8, bytesPerRow: 64 * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.draw(aux, in: CGRect(x: 0, y: 0, width: 64, height: rows))
        columns = (0..<64).map { c in (0..<rows).reversed().map { let i = ($0 * 64 + c) * 4; return rgba[i + 1] > 127 ? CGFloat(rgba[i]) / 255 : 1 } }
        let ground = SKSpriteNode(texture: photo, size: CGSize(width: width, height: height))
        ground.anchorPoint = CGPoint(x: 0.5, y: 1)
        ground.position = CGPoint(x: size.width / 2, y: size.height * top)
        ground.zPosition = -500
        ground.shader = SKShader(source: shaderCommon + Self.groundSource, uniforms: lamps + [
            SKUniform(name: "u_aux", texture: MeadowPhoto.aux), fog, wind, tint, skylight, mistColour, WallpaperTime.now,
            SKUniform(name: "u_frame", vectorFloat2: [Float(size.height * top - height), Float(height)]),
            SKUniform(name: "u_ground", vectorFloat2: [Float(size.height * onScreen(MeadowPhoto.foot)),
                                                       Float(size.height * (onScreen(MeadowPhoto.skyline) - onScreen(MeadowPhoto.foot)))]),
        ])
        addChild(ground)
    }

    override func update(_ currentTime: TimeInterval) {
        time += frameTime(currentTime, &lastTime) * Self.knobs[2].value // Speed runs the scene's clock faster or slower
        if Self.sky.value == 4, abs(currentTime - looked) > 10 {
            looked = currentTime
            dressSky()
        }
        let t = CGFloat(time), active = Int(CGFloat(pool) / 2 * Self.knobs[0].value * busy), frame = CGRect(origin: .zero, size: size)
        for i in flies.indices where t >= flies[i].next {
            let u = (t - flies[i].next) / flies[i].glow
            // Over, or one too many for the Fireflies setting: but one already glowing as the setting falls finishes its glow.
            if u >= 1 || (i >= active && flies[i].node.isHidden) {
                if flies[i].lamp >= 0 { (light[flies[i].lamp], taken[flies[i].lamp], flies[i].lamp) = (.zero, false, -1) }
                rest(&flies[i])
                continue
            }
            // A slow glow while it drifts, rising a little as Photinus does at the end of its swoop: easing in over a
            // third of it, and out over nearly half. It hovers as it goes, a centimetre or so each way at its own pace.
            let fly = flies[i], s = u * fly.glow, alpha = smoothstep(0, 0.35, u) * (1 - smoothstep(0.55, 1, u)), pace = fly.period * 7
            let x = fly.x + fly.vx * s + 0.012 * sin(pace + 1.7 * s), d = fly.d + fly.vd * s
            let y = fly.y + 0.03 * (1.6 * u * u - 0.6 * u) + 0.012 * sin(2 * pace + 2.3 * s)
            fly.node.position = project(x, fly.lift + y, d)
            fly.node.alpha = alpha * fly.peak
            if fly.node.isHidden {
                fly.node.isHidden = false
                if u < 0.2 { answer(to: fly) }
            }
            // Light on the grass round it, or on the tops of the grass under it, half a metre round and a third as tall
            // on screen (blades stand up), fading the higher it flies: for the low ones within 14 m whose light shows.
            let ground = project(x, fly.lift + min(y, 0.3), d)
            if fly.lamp < 0, u < 0.5, alpha < 0.1, d < 14, y < 0.7, frame.contains(ground), let free = taken.firstIndex(of: false) {
                (taken[free], flies[i].lamp) = (true, free)
            }
            if case let lamp = flies[i].lamp, lamp >= 0 {
                light[lamp] = [Float((ground.x - photoFrame.minX) / photoFrame.width), Float((ground.y - photoFrame.minY) / photoFrame.height),
                               Float(photoFrame.width * d / (size.height * focal * 0.5)), Float(alpha * fly.peak / (1 + 4 * y * y))]
            }
        }
        lamps[0].matrixFloat4x4Value = simd_float4x4(light[0], light[1], light[2], light[3])
        lamps[1].matrixFloat4x4Value = simd_float4x4(light[4], light[5], light[6], light[7])
        flyBat(t)
        for answer in answers {
            let u = (t - answer.at) / Self.answer, off = u <= 0 || u >= 1
            if answer.node.isHidden != off { answer.node.isHidden = off }
            if !off { answer.node.alpha = 0.6 * smoothstep(0, 0.3, u) * (1 - smoothstep(0.5, 1, u)) }
        }
    }

    /// Plans the bat's next crossing, `wait` seconds after `t`: from either side of the sky to the other, at a height
    /// of its own each end, in five to eight seconds.
    private func sendBat(in wait: ClosedRange<CGFloat>, from t: CGFloat) {
        let left = Bool.random(using: &rng), skyline = onScreen(MeadowPhoto.skyline)
        let high = { self.size.height * (skyline + (1 - skyline) * .random(in: 0.25...0.8, using: &self.rng)) }
        bat.out = t + .random(in: wait, using: &rng)
        bat.seconds = .random(in: 5...8, using: &rng)
        bat.from = CGPoint(x: left ? -20 : size.width + 20, y: high())
        bat.to = CGPoint(x: left ? size.width + 20 : -20, y: high())
    }

    /// Flies the bat while one is out: small and dark against the dusk, across the sky in a few seconds, jinking
    /// after insects as it goes, its wings beating five times a second. One sets out every three to six minutes,
    /// as over any meadow at dusk, unless Settings says none. While it crosses, the scene asks for every frame the
    /// display has (`mainsRate`): it is the one quick thing in the picture.
    private func flyBat(_ t: CGFloat) {
        let across = (t - bat.out) / bat.seconds, flying = across >= 0 && across < 1 && Self.bats.value > 0.5
        if bat.node.isHidden == flying {
            bat.node.isHidden = !flying
            mainsRate = Self.ceiling(speed: Self.knobs[2].value, bat: flying)
        }
        if across >= 1 { sendBat(in: 180...360, from: t) }
        guard flying else { return }
        let jink = size.height * (0.03 * sin(across * 17 + bat.out) + 0.012 * sin(across * 41 + 2 * bat.out))
        bat.node.position = CGPoint(x: bat.from.x + (bat.to.x - bat.from.x) * across, y: bat.from.y + (bat.to.y - bat.from.y) * across + jink)
        bat.node.yScale = 0.15 + 0.85 * sin(t * 10 * .pi)
    }

    /// Now and then a female answers from the grass. In Photinus she sits on a stem and flashes once, about two
    /// seconds after a male who flashed over her: here, for two in five of the low glows within 30 m, a smaller,
    /// dimmer light on the grass tops within half a metre of him, coming on as his starts to fade.
    private func answer(to fly: Fly) {
        guard fly.y < 0.8, fly.d < 30, .random(in: 0...1, using: &rng) < 0.4,
              let free = answers.firstIndex(where: { CGFloat(time) > $0.at + Self.answer }) else { return }
        let x = fly.x + .random(in: -0.5...0.5, using: &rng), d = fly.d + .random(in: -0.5...0.5, using: &rng)
        let spot = project(x, lift(x, d) + 0.05, d)
        guard spot.y > 0 else { return } // under the screen's bottom edge
        answers[free].at = fly.next + 0.62 * fly.glow
        answers[free].node.position = spot
        dress(answers[free].node, light: 0.028, at: d)
    }

    /// Where a point in the meadow lands on screen.
    private func project(_ x: CGFloat, _ y: CGFloat, _ d: CGFloat) -> CGPoint {
        let f = size.height * focal
        return CGPoint(x: size.width / 2 + f * x / d, y: size.height * horizon + f * (y - eye) / d)
    }

    /// Puts a firefly somewhere new, heading any way. Most are spread evenly over the meadow's area, so there are many
    /// more far off than near, crowding toward the treeline as in photos of real fields; a third are spread evenly by
    /// distance, to fill the middle of the field. The field is patchy, as a real one is thick by a hedge or a damp
    /// hollow and thin beside it: busy and quiet patches about ten metres across (`patches`), three in ten kept even
    /// in the quietest. Most fly low over the grass; of those past 28 m, one in four flies higher, to 3.75 m by the
    /// treeline, up against the trees and never over the sky (0.045 m a metre keeps them under its lowest point).
    private func spawn(_ fly: inout Fly) {
        for _ in 0..<4 { // up to four tries, kept the more readily the busier the field is there
            fly.d = CGFloat.random(in: 0...1, using: &rng) < 0.35 ? .random(in: nearest...treeline, using: &rng)
                : sqrt(nearest * nearest + .random(in: 0...1, using: &rng) * (treeline * treeline - nearest * nearest))
            let reach = size.width / 2 / (size.height * focal) * fly.d * 1.1
            fly.x = .random(in: -reach...reach, using: &rng)
            if .random(in: 0...1, using: &rng) < 0.3 + 0.7 * (0.5 + 0.5 * sin(fly.x * 0.31 + patches.x) * sin(fly.d * 0.23 + patches.y)) { break }
        }
        fly.y = fly.d > 28 && .random(in: 0...1, using: &rng) < 0.25 ? .random(in: 1.75...(1.5 + 0.045 * fly.d), using: &rng)
            : 0.15 + 1.6 * pow(.random(in: 0...1, using: &rng), 2)
        let heading = CGFloat.random(in: 0...(2 * .pi), using: &rng), speed = CGFloat.random(in: 0.02...0.05, using: &rng)
        fly.vx = cos(heading) * speed
        fly.vd = sin(heading) * speed
        dress(&fly)
    }

    /// After a flash: dark again, flying on and turning a little until the next, or somewhere new once it's out of view.
    private func rest(_ fly: inout Fly) {
        fly.node.isHidden = true
        let gap = fly.period * .random(in: 0.85...1.15, using: &rng), turn = CGFloat.random(in: -0.8...0.8, using: &rng)
        fly.x += fly.vx * gap
        fly.d += fly.vd * gap
        fly.next += gap
        if fly.joins, Self.rhythm.value > 0.5 { fly.next = ring(after: CGFloat(time) + 0.5, fly.x, fly.d) + .random(in: -0.4...0.4, using: &rng) }
        (fly.vx, fly.vd) = (fly.vx * cos(turn) - fly.vd * sin(turn), fly.vx * sin(turn) + fly.vd * cos(turn))
        if fly.d < nearest || fly.d > treeline || abs(project(fly.x, 0, fly.d).x - size.width / 2) > size.width * 0.55 {
            spawn(&fly)
        } else {
            dress(&fly)
        }
    }

    /// When the next ring of glows reaches a spot `d` metres away and `x` across, after `t`: the field glowing in
    /// waves, after the fireflies that flash together and relay it across a hillside. Every nine seconds a ring sets
    /// out from a spot of its own somewhere in the field and spreads at 2.5 m/s, so it is a quarter of a minute
    /// crossing and two are always on their way. One firefly in three keeps its own clock besides, so the field is
    /// never empty between them.
    private func ring(after t: CGFloat, _ x: CGFloat, _ d: CGFloat) -> CGFloat {
        let beat: CGFloat = 9, dice = { (n: CGFloat) -> CGFloat in let v = sin(n * 127.1 + 311.7) * 43758.5453; return v - v.rounded(.down) }
        return (-1...3).map { back -> CGFloat in // the ring about to set out, and the four before it
            let n = (t / beat).rounded(.down) - CGFloat(back)
            return n * beat + hypot(x - (32 * dice(n) - 16), d - (10 + 32 * dice(n + 0.5))) / 2.5
        }.filter { $0 > t }.min()!
    }

    /// How much of a firefly's light gets through the fog at distance `d`, as the ground shader fogs the meadow there:
    /// by distance, and by the mist banked on the far field (without its wisps).
    private func clearness(_ d: CGFloat) -> CGFloat {
        let foot = size.height * onScreen(MeadowPhoto.foot), trees = size.height * (onScreen(MeadowPhoto.skyline) - onScreen(MeadowPhoto.foot))
        let bank = 0.7 * smoothstep(foot - 0.3 * trees, foot + 0.05 * trees, size.height * (horizon - focal * eye / d))
        return exp(-CGFloat(fog.floatValue) * (0.1 + 2.2 * pow(max(MeadowPhoto.depth(d), 0), 2) + bank))
    }

    /// How far the photo's own ground stands above the ground plane, in metres, `d` metres away at `x` across: where
    /// the field rises to the right, a fly on the plane would be inside it, over grass nearer than itself. Nothing
    /// where the ground is lower, and never over trees.
    func lift(_ x: CGFloat, _ d: CGFloat) -> CGFloat {
        let foot = project(x, 0, d), far = MeadowPhoto.depth(d)
        guard foot.y >= photoFrame.minY else { return 0 } // nearer than the photo's bottom edge: no ground of its own on screen to stand on
        let column = columns[min(max(Int((foot.x - photoFrame.minX) / photoFrame.width * 64), 0), 63)]
        let row = column.firstIndex { $0 >= far } ?? 0 // where the photo's ground is that far, up from its bottom
        return max(0, photoFrame.minY + (CGFloat(row) + 0.5) / CGFloat(column.count) * photoFrame.height - foot.y) * d / (size.height * focal)
    }

    /// Dresses a firefly for where it is now: lifted over the photo's own ground, and its light sized for its distance.
    private func dress(_ fly: inout Fly) {
        fly.lift = lift(fly.x, fly.d)
        let spread = (CGFloat.random(in: -1...1, using: &rng) + .random(in: -1...1, using: &rng) + .random(in: -1...1, using: &rng)) * 0.3
        dress(fly.node, light: 0.045 * exp(spread), at: fly.d)
    }

    /// Dresses a sprite as a light `d` metres off, its glow `light` metres in radius, through a lens focused far down
    /// the field (`focus`). In focus it is a small bright orb in a soft halo, shrinking with distance to a point by
    /// the treeline. Nearer than that it spreads into a wider disc (`lens`), and the same light over more of the
    /// picture is fainter. Deep in the mist its halo reaches further, as the shader spreads it.
    private func dress(_ node: SKSpriteNode, light: CGFloat, at d: CGFloat) {
        let f = size.height * focal, clear = clearness(d)
        let r = min(max(f * light / d, 1), 9), blur = min(f * Self.lens * abs(1 / d - 1 / Self.focus), Self.widest)
        let across = (r * r + blur * blur).squareRoot(), bloom = smoothstep(0.08, 0.45, 1 - clear)
        let extent = across * (1 + (2.4 + 3.4 * bloom) * (1 - 0.7 * blur / across)) + 1
        node.size = CGSize(width: extent * 2, height: extent * 2)
        node.zPosition = 100 - d
        node.setValue(SKAttributeValue(vectorFloat4: [Float(r), Float(extent), Float(blur), Float(clear)]), forAttribute: "a_fly")
    }

    /// The sky, in the colours of the look in force (`u_sky`, `u_haze`: see `Look`): one colour overhead easing to
    /// another at the treeline, a glow along the horizon, stronger to the right, under a paler band, the stars, and
    /// fog lightening it low down. The stars are fifteen or twenty at blue hour (at a fifteenth of this weight, as
    /// they first were, none stood out from the sky by more than 6 of 255); a `dusty` sky, one dark enough to show
    /// them, adds the faint dense ones. Round the Moon, when it's up (`u_moon`), the air glows.
    private static func skySource(dusty: Bool) -> String {
        """
        void main() {
            vec2 uv = vec2(v_tex_coord.x, u_base + v_tex_coord.y * (1.0 - u_base)); // on the screen: the sprite starts at u_base
            vec2 pts = uv * u_size;
            float h = clamp((uv.y - u_horizon) / (1.0 - u_horizon), 0.0, 1.0);
            vec3 c = mix(u_sky[1].xyz, u_sky[0].xyz, pow(h, 0.55));
            c += exp(-h * u_sky[2].w) * u_sky[2].xyz * (1.0 - u_sky[3].w * (1.0 - uv.x)) + exp(-h * 2.2) * u_sky[3].xyz;
            float up = smoothstep(u_haze.w, u_haze.w + 0.5, h) * (1.0 - 0.5 * u_fog);
            c += starField(pts, 20.0, 0.035, u_now) * up * u_sky[0].w;
            \(dusty ? "c += starField(pts + 300.0, 9.0, 0.10, u_now) * up * u_sky[1].w;" : "")
            c = mix(c, u_haze.xyz, u_fog * 0.6 * exp(-h * 6.0));
            float away = length(pts - u_moon.xy);
            c += u_moon.z * (vec3(0.07, 0.08, 0.10) * exp(-away / 55.0) + vec3(0.022, 0.028, 0.04) * exp(-away / 260.0));
            c = pow(c, vec3(1.0 / 2.2)) + (hash21(pts * 2.0) - 0.5) / 128.0;
            gl_FragColor = vec4(c, 1.0);
        }
        """
    }

    /// The meadow photo, albedo at half scale with its daylight taken out offline; here it's lit by the skylight of
    /// the look in force (`u_light`: a dim blue at blue hour), a little bluer and greyer as the eye sees in the dark,
    /// and fogged in that look's colour (`u_mist`). Fog is clear close by and thickens with the
    /// square of the log distance (the aux map's red). It hugs the ground, thinning up the trees
    /// (`u_ground` is where they stand and how tall they are, in points), in wisps that drift slowly.
    ///
    /// Mist also lies on the far field, pooling toward the foot of the trees by height on screen (`bank`), from about
    /// 25 m out, in broad banks that come and go with the wisps' own slow swell. By distance alone the fog jumped
    /// where the field meets the trees, as the depth map does, so the wheat stayed crisp to its far edge and stopped
    /// at a line with smooth fog behind it like a backdrop. Held to the open field by the aux map's green, it drew a
    /// hard-edged patch where the field runs behind the bushes, so it goes by height alone.
    ///
    /// A slight wind sways the field (the aux map's green; never the trees): broad gusts roll slowly across it and the
    /// grass leans with them, each patch rustling at its own rhythm, by up to a couple of points up close and fading
    /// to nothing in the distance. Where a gust passes, the leaning stalks catch a touch more light.
    ///
    /// Up to eight low fireflies within 14 m light the grass round them in their own colour (`u_lamps0`, `u_lamps1`):
    /// a soft pool on the blades, as much as a skylight and a half on the grass at its middle at the height of a glow.
    private static let groundSource = """
    void main() {
        vec2 aux = texture2D(u_aux, v_tex_coord).rg;
        float far = aux.r;
        float gust = noise(vec2(v_tex_coord.x * 5.0 - u_now * 0.06, v_tex_coord.y * 2.0 + 3.0));
        float rustle = sin(mod(u_now, 3600.0) * 1.6 + 30.0 * noise(v_tex_coord * vec2(60.0, 25.0))); // hourly: each patch's rhythm is its own
        float sway = u_wind * aux.g * (1.0 - far) * (1.0 - far);
        vec4 photo = texture2D(u_texture, v_tex_coord + vec2(sway * (0.3 + gust) * (0.6 * gust + 0.4 * rustle) * 0.0025, 0.0));
        vec3 albedo = 2.0 * pow(photo.rgb / max(photo.a, 0.004), vec3(2.2));
        vec3 col = albedo * u_light.xyz;
        col = mix(col, dot(col, vec3(0.2126, 0.7152, 0.0722)) * vec3(0.78, 0.92, 1.2), 0.15);
        col *= 1.0 + 0.12 * sway * (gust - 0.4);
        if (far < 0.43) { // nearer than 28 m: glowing flies within 14 m light the grass round them
            float lamp = 0.0;
            for (int i = 0; i < 4; i++) { // a pool a third as tall as it's wide on screen: 1.07 is 3 over the photo's aspect
                vec2 a = (v_tex_coord - u_lamps0[i].xy) * u_lamps0[i].z * vec2(1.0, 1.07);
                vec2 b = (v_tex_coord - u_lamps1[i].xy) * u_lamps1[i].z * vec2(1.0, 1.07);
                float qa = max(1.0 - dot(a, a), 0.0), qb = max(1.0 - dot(b, b), 0.0);
                lamp += u_lamps0[i].w * qa * qa * qa + u_lamps1[i].w * qb * qb * qb;
            }
            col += albedo * u_tint * 0.15 * lamp;
        }
        float y = u_frame.x + v_tex_coord.y * u_frame.y;
        float low = 1.0 - 0.85 * smoothstep(u_ground.x, u_ground.x + 0.7 * u_ground.y, y);
        vec2 w = vec2(v_tex_coord.x * 7.0 + u_now * 0.004, v_tex_coord.y * 20.0);
        float swell = noise(w * 0.5 + u_now * 0.01);
        float wisps = 0.6 + 0.8 * noise(w + vec2(2.0 * swell, 0.0));
        float bank = 0.7 * low * (0.55 + 0.9 * swell)
                   * smoothstep(u_ground.x - 0.3 * u_ground.y, u_ground.x + 0.05 * u_ground.y, y + (wisps - 1.0) * 0.14 * u_ground.y);
        float mist = 1.0 - exp(-u_fog * ((0.1 + 2.2 * far * far) * wisps * low + bank));
        col = mix(col, u_mist.xyz, mist);
        col = pow(col, vec3(1.0 / 2.2)) + (hash21(v_tex_coord * 4096.0) - 0.5) / 128.0;
        gl_FragColor = vec4(col, 1.0) * photo.a;
    }
    """

    /// A firefly as a light through a lens, screened onto the picture and faded by the node's alpha and by the fog in
    /// front of it (`a_fly.w`). `a_fly` is its radius in focus, the sprite's half-width, and how far the lens spreads
    /// it, all in points: together they make a disc `R` across, `k` of the way from sharp (0) to all spread (1).
    /// Sharp, it is a round orb, paler toward its middle, in a soft halo of its own colour out to 3.4 radii. Spread,
    /// it flattens into an even disc with a crisper edge, a touch brighter at its rim, as a lens draws a point of
    /// light it isn't focused on; its halo draws in, and it dims with its area, though not all the way (a disc four
    /// times the area keeps 55% of its brightness, not 25%), so the near ones stay lights and not ghosts.
    private static let flySource = """
    void main() {
        float r0 = a_fly.x, spread = a_fly.z;
        float R = sqrt(r0 * r0 + spread * spread), k = spread / R;
        vec2 q = (v_tex_coord - 0.5) * 2.0 * a_fly.y;
        float r = length(q);
        float soft = mix(0.42 * r0, 0.10 * R, k) + 0.5;
        float disc = smoothstep(R + soft, R - soft, r) * mix(1.0, r0 * r0 / (R * R), 0.6);
        float rim = 1.0 + 0.22 * k * smoothstep(0.45 * R, 0.95 * R, r);
        float core = (1.0 - k) * smoothstep(R * 0.95, R * 0.1, r);
        float bloom = smoothstep(0.08, 0.45, 1.0 - a_fly.w); // deep in the mist the halo spreads, to 6.8 radii at nearly twice the weight
        float reach = R * (1.0 + (2.4 + 3.4 * bloom) * (1.0 - 0.7 * k));
        float halo = (0.20 + 0.16 * bloom) * (1.0 - 0.4 * k) * pow(smoothstep(reach, R * 0.7, r), 2.0);
        vec3 light = mix(u_tint, vec3(1.0, 1.0, 0.96), 0.8 * core) * disc * rim + mix(u_tint, vec3(1.0), 0.25) * halo * (1.0 - disc);
        gl_FragColor = vec4(light, 1.0) * v_color_mix.a * a_fly.w;
    }
    """
}

/// One of the skies the meadow can sit under, as the numbers its shaders take. `sky`'s columns are the colour overhead
/// with the stars' weight; the colour at the treeline with the weight of the faint, dense stars that only a dark sky
/// shows; the glow along the horizon with how fast it fades upward; and the paler band above the glow with how much
/// weaker the glow is at the left edge. `haze` is the fog's colour against the sky, with the height the stars start
/// at (0 the treeline, 1 the top). `light` is the skylight on the field, with the Moon's weight. `mist` is the fog's
/// colour on the ground, with how many fireflies are out, of the Fireflies setting's count, when the sky follows
/// the evening: they come out at sunset, are thickest at blue hour, and thin a little into the night.
private struct Look {
    var sky: simd_float4x4, haze: SIMD4<Float>, light: SIMD4<Float>, mist: SIMD4<Float>

    /// Twenty minutes after sunset: a warm band behind the trees under a paler, greener one, and only the first stars.
    static let afterglow = Look(sky: .init([0.014, 0.030, 0.080, 0.12], [0.075, 0.085, 0.105, 0], [0.34, 0.13, 0.035, 6], [0.02, 0.05, 0.05, 0.45]),
                                haze: [0.09, 0.085, 0.09, 0.35], light: [0.046, 0.050, 0.052, 0], mist: [0.075, 0.075, 0.085, 0.7])
    /// As it first always was: deep blue overhead, paler toward the treeline, the last faint warmth along it.
    static let blueHour = Look(sky: .init([0.010, 0.017, 0.048, 0.3], [0.055, 0.07, 0.10, 0], [0.05, 0.028, 0.016, 7], [0, 0, 0, 0.3]),
                               haze: [0.05, 0.062, 0.085, 0.1], light: [0.03, 0.036, 0.042, 0], mist: [0.04, 0.05, 0.07, 1])
    /// The standard: moonless and full of stars, the field under it nearly black, so the glows carry the picture.
    static let night = Look(sky: .init([0.0025, 0.004, 0.012, 0.7], [0.012, 0.016, 0.030, 0.22], [0.010, 0.008, 0.008, 6], [0, 0, 0, 0]),
                            haze: [0.02, 0.026, 0.04, 0.02], light: [0.013, 0.017, 0.024, 0], mist: [0.018, 0.024, 0.036, 0.8])
    /// A full Moon low over the trees, the mist lit by it.
    static let moonlit = Look(sky: .init([0.006, 0.011, 0.030, 0.14], [0.030, 0.042, 0.070, 0], [0, 0, 0, 6], [0, 0, 0, 0]),
                              haze: [0.05, 0.065, 0.095, 0.1], light: [0.036, 0.046, 0.062, 1], mist: [0.055, 0.07, 0.10, 1])

    /// Part of the way from one sky to another.
    static func blend(_ a: Look, _ b: Look, _ t: Float) -> Look {
        Look(sky: a.sky + t * (b.sky - a.sky), haze: a.haze + t * (b.haze - a.haze), light: a.light + t * (b.light - a.light),
             mist: a.mist + t * (b.mist - a.mist))
    }

    /// The sky for the Sun `altitude` degrees up, as `Fireflies.evening` counts the evening.
    static func evening(_ altitude: Double) -> Look {
        let (dusk, dark) = Fireflies.evening(altitude)
        return blend(blend(blueHour, afterglow, Float(dusk)), night, Float(dark))
    }
}

/// The meadow photo: "Field at dusk" by Tristan Ferne (CC BY 2.0), a young wheat field running to a leafy treeline,
/// cut and baked offline: sky cut out, daylight and colour cast taken out, stored as albedo at half scale. Its aux
/// map holds log distance in red (Depth Anything V2; 0 nearest, 1 at 32 times as far) and open field in green.
/// Heights are fractions of the height up from the bottom, with the photo's top edge at `top` on a 1512×982 screen
/// (a wider one raises it: `Fireflies.top`).
@MainActor private enum MeadowPhoto {
    static var photo: SKTexture { sharedTexture("fireflies-meadow.heic") }
    static var aux: SKTexture { sharedTexture("fireflies-meadow-aux.png") }
    static let aspect = { let size = photo.size(); return size.width / max(size.height, 1) }()
    /// The photo's top edge, the treeline's top (median) and its foot, and the ground plane's horizon; and the lowest the
    /// sky shows between the trees (the photo is opaque from 0.463 down).
    static let top: CGFloat = 0.549, skyline: CGFloat = 0.487, foot: CGFloat = 0.317, horizon: CGFloat = 0.3585, sky: CGFloat = 0.46
    /// Fitted from the lens (16 mm on a GF1) and the ground plane `v = horizon − 0.3387/D` over the open field, for
    /// an eye 1.5 m up: the focal length in screen heights, and metres per unit of the depth map's distance `D`.
    static let focal: CGFloat = 1.424, eye: CGFloat = 1.5, scale: CGFloat = 6.3
    /// Where fireflies fly: from just in front of the bottom edge (about 6 m away) back to the treeline's foot.
    static let nearest: CGFloat = 3, treeline: CGFloat = 50
    /// Metres as the aux map's log distance.
    static func depth(_ d: CGFloat) -> CGFloat { d <= 0 ? -1 : log(max(d / scale, 1e-3)) / log(32) }
}

private func smoothstep(_ a: CGFloat, _ b: CGFloat, _ x: CGFloat) -> CGFloat {
    let t = min(max((x - a) / (b - a), 0), 1)
    return t * t * (3 - 2 * t)
}

// MARK: - Shared by the nature scenes (Fireflies, Murmuration, Fish Tank)

/// Seconds since the previous frame, clamped so a paused or restarted clock (wake from sleep, a new time base) can't
/// produce a huge or negative jump.
func frameTime(_ now: TimeInterval, _ last: inout TimeInterval?) -> TimeInterval {
    defer { last = now }
    guard let last else { return 1.0 / 30 }
    return min(max(now - last, 0), 0.1)
}

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(srgbRed: r, green: g, blue: b, alpha: a)
}

/// A round glow fading out from the centre, for light sources drawn with additive blending.
func radialGlow(diameter: CGFloat, stops: [(CGFloat, CGColor)]) -> SKTexture {
    paint(CGSize(width: diameter, height: diameter)) { ctx in
        let gradient = CGGradient(colorsSpace: CGColorSpace(name: CGColorSpace.sRGB), colors: stops.map(\.1) as CFArray,
                                  locations: stops.map(\.0))!
        let c = CGPoint(x: diameter / 2, y: diameter / 2)
        ctx.drawRadialGradient(gradient, startCenter: c, startRadius: 0, endCenter: c, endRadius: diameter / 2, options: [])
    }
}

/// A small white dot with a soft edge: stars, embers, birds.
func softDot() -> SKTexture {
    radialGlow(diameter: 8, stops: [(0, rgb(1, 1, 1)), (0.45, rgb(1, 1, 1, 0.9)), (1, rgb(1, 1, 1, 0))])
}
