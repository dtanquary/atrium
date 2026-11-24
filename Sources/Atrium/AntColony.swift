import AntNest
import SpriteKit
import Synchronization

@MainActor func antColony(size: CGSize) -> SKScene { AntColony(size: size) }

/// A colony of ants digging its nest in a thin tank seen from the side, with the display as its glass: a tank of
/// blue gel lit from below, of sand, or of earth. A farm lasts a day: at six in the morning the tank is whole and a few ants
/// are on top of it; they sink a shaft, branch it, open rooms, and carry what they dig up to lie round the mouths;
/// by the next morning the nest is finished, and another begins. The colony grows with its nest.
///
/// The nest is baked whole from the date (`Nest`, in the AntNest module): one map of when each cell is dug, as a
/// share of all the digging, so the shader shows the nest at any moment by comparing that map with one number and
/// a frame costs the same however much is dug. The number comes from the wall's clock (`farm`, `share`), so the
/// nest goes on from where it was after a relaunch or Shuffle, and every copy of the scene is at the same moment
/// of the same farm. (The nest itself is baked for a copy's own size, a tank as wide as its display: two displays
/// of one size show one nest, and two of different sizes, or Settings' preview, two nests of the one seed, each
/// as far dug as the other.) The ants are not what digs it: they are sent to the faces the map says are being worked
/// (`Colony`), and drawn as a body and its jointed legs, feet planted on the walls.
/// docs/ant-colony.md has the measurements of real ants and nests these follow, and the sources.
final class AntColony: SKScene {
    /// The tank's medium, every one Dave was shown: the blue gel lit from its base, deep and dim, or brighter with
    /// a bloom over each lamp; sand, dimmed and warm as a wallpaper wants it, or as white as the toy's; or earth.
    /// The last pick follows the system: White Sand in Light Mode and Gel in Dark, changed there and then like any
    /// other change of look (by choice there is no light gel or dark sand: White Sand is the bright one).
    /// And Garden is no tank: earth in section under a sky that follows the hour, with grass on top and the spoil
    /// as bare mounds in it, as a natural history book cuts the ground open. (Dave's rule for the others is that
    /// the display is a tank's glass; he asked for this one with the rest of the review of 2026-11-23, which listed
    /// it without recommending it for that reason.)
    nonisolated static let look = Knob(key: "antcolony.look", label: "Look", range: 0...6, standard: 0, section: "Tank",
                                       format: .choice(["Gel", "Bright Gel", "Sand", "White Sand", "Earth", "Match Appearance", "Garden"]), order: [0, 1, 2, 3, 4, 6, 5])
    /// The look Match Appearance stands for.
    @MainActor private static var matched: Int { systemIsDark ? 0 : 3 }
    /// How bright the tank and its ants are drawn, for a dimmer desktop than a look comes with, or a brighter one.
    nonisolated static let brightness = Knob(key: "antcolony.brightness", label: "Brightness", range: 0.5...1.3, standard: 1, section: "Tank")
    /// A time-lapse of the day so far whenever the wallpaper comes back: the nest dug from a whole tank to where it
    /// now stands, in three to eight seconds, and then the ants. At Speed 1 a face moves a few pixels a minute, so
    /// the nest is never seen to grow, which is what the wallpaper is of; and the nest is one map set against one
    /// number, so growing it again is that number counting up (`replay`).
    nonisolated static let lapse = Knob(key: "antcolony.lapse", label: "Time-Lapse on Return", range: 0...1, standard: 1, section: "Tank", format: .toggle)

    /// The gel in other colours, each a matrix that the blue gel's finished colour is put through. Most are the
    /// blue turned round the grey axis by so many degrees, as a television turns a hue (its lightness kept), and
    /// brightened a little where the turned blue reads as dark. Amber is the blue with its red and blue changed
    /// over, dimmed: turned, a blue never comes to orange with pale yellow rims. Blue is the gel as Dave chose it,
    /// and its shader is untouched: each other colour is a source of its own with its matrix written in.
    nonisolated static let gels: [(name: String, mix: simd_double3x3)] = [
        ("Blue", matrix_identity_double3x3), ("Aqua", turned(35, 1.12)), ("Green", turned(75, 1)),
        ("Amber", 0.8 * simd_double3x3(rows: [SIMD3(0, 0, 1), SIMD3(0, 1, 0), SIMD3(1, 0, 0)])),
        ("Rose", turned(-115, 1.1)), ("Magenta", turned(-75, 1)), ("Violet", turned(-40, 1))]
    /// Colours turned round the grey axis by `degrees`, and `gain` times as bright.
    nonisolated static func turned(_ degrees: Double, _ gain: Double) -> simd_double3x3 {
        let yiq = simd_double3x3(rows: [SIMD3(0.299, 0.587, 0.114), SIMD3(0.596, -0.274, -0.322), SIMD3(0.211, -0.523, 0.312)])
        let a = degrees * .pi / 180
        return gain * (yiq.inverse * simd_double3x3(rows: [SIMD3(1, 0, 0), SIMD3(0, cos(a), -sin(a)), SIMD3(0, sin(a), cos(a))]) * yiq)
    }
    /// A colour of the blue gel as it is in the gel at `index` of `gels`.
    nonisolated static func gel(_ colour: SIMD3<Double>, _ index: Int) -> SIMD3<Double> { simd_max(gels[index].mix * colour, SIMD3(repeating: 0)) }
    /// Each gel's colours, as swatches under Look while it is that gel: its depths, a tunnel and a tunnel's rim. A
    /// gel keeps its own pick; Random is another colour with each nest.
    nonisolated static let palettes = ["antcolony.gel", "antcolony.brightgel"].enumerated().map { look, key in
        PaletteChoice(key: key, options: gels.indices.map { k in
            let swatch = [SIMD3(0.03, 0.15, 0.55), SIMD3(0.149, 0.439, 0.925), SIMD3(0.690, 0.945, 0.984)].map { SIMD3<Float>(gel($0, k)) }
            return (gels[k].name, swatch, swatch)
        }, standard: "Blue", shownWhen: AntColony.look.key, shownAt: Double(look))
    }
    /// How fast a nest is dug: at 1 it takes the day, and at the top three hours. Moving it never moves the dig:
    /// the nest goes on from where it is at the new pace (`Cycle`). The ants walk no faster for it, so the faster
    /// the digging the more of it goes on with no ant at the face: the top is where a face that moves still has an
    /// ant digging at it two times in three at every hour of the day (measured: 79% of the time at 1, 70% at 8,
    /// and under two in three through the morning at 12; docs/ant-colony.md). At 8 the day's first shaft goes down
    /// an ant's length in thirteen seconds.
    nonisolated static let speed = Knob(key: "antcolony.speed", label: "Speed", range: 1...8, standard: 1, section: "Tank", format: .times)
    /// An ant's length: 13, 22 or 36 points (26, 44 or 72 of a Retina display's pixels). The tank is the display
    /// whatever the size, so smaller ants have a bigger nest to dig.
    nonisolated static let antSize = Knob(key: "antcolony.size", label: "Ant size", range: 0...2, standard: 1, section: "Ants",
                                          format: .choice(["Small", "Medium", "Large"]))
    /// How crowded the grown colony is: at 1, an ant to every 128 square ant lengths of tank, which is 24 on a
    /// 14-inch display at the middle size and 69 at the small one; and never more than ninety, or three hundred
    /// of the smallest ants.
    // ponytail: an ant is eighteen sprites, a length of leg each, and each is placed and turned every frame it
    // walks: ninety ants are 2 ms of a frame's CPU on the largest display. Past ninety, which only the smallest
    // ants reach, each is one sprite wearing one of thirteen pictures of itself in mid-stride (`Style.whole`): its
    // feet are then no longer planted on the wall it walks, which at 26 pixels an ant cannot be seen.
    nonisolated static let crowd = Knob(key: "antcolony.ants", label: "Colony size", range: 0.5...4, standard: 1, section: "Ants", format: .times)
    /// How much the ants do. At 1, as built: over half of them walking at any moment, by Dave's rule of lively
    /// over realistic. Lower, more of them rest, and for longer: at 0.3 a third walk and over half stand, which is
    /// near what is measured of real workers (idle 61% of the time). A face that moves is still dug at, and
    /// someone is still always walking.
    nonisolated static let activity = Knob(key: "antcolony.activity", label: "Activity", range: 0.3...1, standard: 1, section: "Ants", format: .times)
    /// From ten at night to six in the morning by the wall's clock, the ants do under half of what Activity asks.
    nonisolated static let night = Knob(key: "antcolony.night", label: "Quieter at Night", range: 0...1, standard: 0, section: "Ants", format: .toggle)
    /// Seeds, in the looks whose ants are harvesters (the sands and earth; in the gels the gel is the food): a
    /// handful dropped on the surface late in the morning and carried down, a seed at a time, to the first room
    /// dug, which is their store for the rest of the day (`Colony.larder`).
    nonisolated static let seeds = Knob(key: "antcolony.seeds", label: "Seeds at Midday", range: 0...1, standard: 1, section: "Ants", format: .toggle)
    nonisolated static let knobs = [look, brightness, speed, lapse, antSize, crowd, activity, night, seeds]

    /// How much of what Activity asks the ants do at a moment of the wall's clock with Quieter at Night on: all of
    /// it by day, 45% from ten at night until six, eased down over the hour before ten.
    nonisolated static func nightly(at wall: Double, calendar: Calendar = .current) -> Double {
        let hours = day(at: wall, calendar: calendar).hours // since six in the morning
        return 1 - 0.55 * simd_smoothstep(15, 16, hours)
    }

    /// An ant's length in points at each size, and in cells of the nest's map at every size.
    nonisolated private static let lengths = [13.0, 22.0, 36.0], antCells = 11.0
    /// The hour a day's first farm begins.
    nonisolated static let dawn = 6.0

    /// The share of the digging done `hours` after a farm began: 8% in the first hour, 23% in three, 44% by noon,
    /// 75% by six in the evening and 94% by midnight, the last of it through the small hours. Real ants dig faster
    /// still at first (half of a day's digging in its first hour, docs/ant-colony.md), which would leave most of
    /// the day with nothing happening.
    nonisolated static func share(after hours: Double) -> Double {
        let left = 1 - min(max(hours / 24, 0), 1)
        return 1 - left * left
    }

    /// The day a moment of the wall's clock belongs to (a day runs from six to six, or from the hour `dawn` to the
    /// next: Beehive's from ten at night), as a number like 20261012; the moment that day began, in seconds since the
    /// reference date; and the hours since.
    nonisolated static func day(at wall: Double, dawn: Double = dawn, calendar: Calendar = .current) -> (day: Int, six: Double, hours: Double) {
        if let known = lastDay.withLock({ $0 }), known.calendar == calendar, known.dawn == dawn, known.six <= wall, wall < known.until {
            return (known.day, known.six, (wall - known.six) / 3600)
        }
        let made = workDay(at: wall, dawn, calendar), until = workDay(at: made.six + 26 * 3600, dawn, calendar).six // the next six
        lastDay.withLock { $0 = (calendar, dawn, made.day, made.six, until) }
        return made
    }

    /// The last day `day(at:)` worked out, and the six that ends it: the calendar's work is about 1.5 µs, and the
    /// farm asks every frame.
    private static let lastDay = Mutex<(calendar: Calendar, dawn: Double, day: Int, six: Double, until: Double)?>(nil)

    /// `day(at:)` worked out by the calendar.
    private nonisolated static func workDay(at wall: Double, _ dawn: Double, _ calendar: Calendar) -> (day: Int, six: Double, hours: Double) {
        let morning = calendar.startOfDay(for: Date(timeIntervalSinceReferenceDate: wall - dawn * 3600))
        let parts = calendar.dateComponents([.year, .month, .day], from: morning), six = morning.timeIntervalSinceReferenceDate + dawn * 3600
        return ((parts.year ?? 0) * 10000 + (parts.month ?? 0) * 100 + (parts.day ?? 0), six, (wall - six) / 3600)
    }

    /// Which farm is on the tank and how long it has been going, by the wall clock. One of these is shared by
    /// every copy of the scene, each display and Settings' preview, and kept in the defaults, so that the farm
    /// goes on from where it was whatever builds a scene, at any Speed.
    ///
    /// A nest takes 24 hours divided by Speed. At Speed 1 a farm begins at six and only at six: from a fresh
    /// install it is exactly the day's wall-clock farm, and a nest finished early (Speed has been higher) stays
    /// finished, its ants about, until six. Above 1 the next farm begins as each ends. Moving Speed never moves
    /// the dig: as much is dug as was, and it goes on from there at the new pace. Beehive's combs follow one too,
    /// with days that begin at ten at night (`dawn`).
    struct Cycle: Equatable {
        /// The farm: the day it began on, and its turn in that day, 0 for the one that begins at six and 1 up for
        /// those that follow as each ends. A day and a turn are a farm's seed.
        var day: Int, turn: Int
        /// The wall-clock moment, in seconds since the reference date, this farm would have begun at speed
        /// `paced`. Moving the Speed slider moves it, so that the nest stays as far dug as it is.
        var began: Double, paced: Double
        /// The hour its days begin.
        var dawn: Double

        init(day: Int, turn: Int, began: Double, paced: Double, dawn: Double = AntColony.dawn) {
            (self.day, self.turn, self.began, self.paced, self.dawn) = (day, turn, began, paced, dawn)
        }

        /// The day's own farm, as far along as the wall clock has it, to go on at `speed`.
        init(at wall: Double, speed: Double, dawn: Double = AntColony.dawn, calendar: Calendar = .current) {
            let today = AntColony.day(at: wall, dawn: dawn, calendar: calendar)
            self.init(day: today.day, turn: 0, began: wall - today.hours * 3600 / max(speed, 1), paced: max(speed, 1), dawn: dawn)
        }

        /// Moves on to the wall-clock moment `wall`, given the slider's speed, and gives the hours the farm has
        /// been going, of its own 24 (more, for a finished nest waiting for six). A scene with a clock of its own
        /// (a test's, Settings' head start) is not `daily`: no farm of its is the day's, and its farms are told
        /// apart by their turn alone.
        mutating func hours(at wall: Double, speed slider: Double, daily: Bool = true, calendar: Calendar = .current) -> Double {
            let speed = max(slider, 1)
            if speed != paced { // as much is dug as was, a finished nest being finished; it goes on from there at the new speed
                began = wall - min(max(wall - began, 0) * paced, 86400) / speed
                paced = speed
            }
            let today = daily ? AntColony.day(at: wall, dawn: dawn, calendar: calendar) : nil
            if let today, speed == 1, today.day != day { (day, turn, began) = (today.day, 0, today.six) } // at six, the day's own farm
            var turns = 0
            while speed > 1, (wall - began) * speed >= 86400 { // above 1, on to the next farm as often as the clock says
                began += 86400 / speed
                let next = daily ? AntColony.day(at: began, dawn: dawn, calendar: calendar).day : day
                (day, turn, turns) = (next, daily && next != day ? 1 : turn + 1, turns + 1)
                if turns > 500, daily { self = Cycle(at: wall, speed: speed, dawn: dawn, calendar: calendar) } // away for weeks: the day's own farm, as far along as it is
            }
            return max(wall - began, 0) * speed / 3600
        }
    }

    /// The one cycle every copy of the scene follows, and what of it was last saved.
    private static var cycle: Cycle?, saved: Cycle?

    /// The shared cycle as it stands, moved on by nobody: the one in hand, or the one kept in the defaults (so a
    /// relaunch finds its place at any Speed: the farm, when it would have begun, and at what pace), or, on a
    /// fresh install, the day's own farm.
    private static func standing(at wall: Double) -> Cycle {
        let speed = Self.speed.value, defaults = UserDefaults.standard
        if let cycle { return cycle }
        if let farm = defaults.object(forKey: "antcolony.farm") as? Int, let began = defaults.object(forKey: "antcolony.began") as? Double {
            return Cycle(day: farm / 100, turn: farm % 100, began: began, paced: defaults.object(forKey: "antcolony.paced") as? Double ?? max(speed, 1))
        }
        return Cycle(at: wall, speed: speed)
    }

    /// The shared cycle's farm at `wall`, and the hours it has been going. This moves the cycle on, and saves it
    /// back whenever it has gone on to another farm or the slider has moved it.
    private static func moment(at wall: Double) -> (day: Int, turn: Int, hours: Double) {
        let defaults = UserDefaults.standard
        cycle = standing(at: wall)
        let hours = cycle!.hours(at: wall, speed: Self.speed.value)
        if cycle != saved {
            saved = cycle
            defaults.set(cycle!.day * 100 + cycle!.turn, forKey: "antcolony.farm")
            defaults.set(cycle!.began, forKey: "antcolony.began")
            defaults.set(cycle!.paced, forKey: "antcolony.paced")
        }
        return (cycle!.day, cycle!.turn, hours)
    }

    /// What a farm on the screen was baked for: its day and turn, the size of its ants, and how many of them.
    private struct Key: Equatable, Sendable {
        var day: Int, turn: Int, size: Int, most: Int
    }

    /// A farm as it comes off the thread that baked it: the nest, its ants some minutes into their work, and the
    /// map and the spoil's heights as the shader reads them. (What the shader is told of each cell's surroundings
    /// follows a moment later, as it does all day: a fifth of a second for the largest tank, while the picture is
    /// still fading up.)
    private struct Made: Sendable {
        var key: Key, nest: Nest, colony: Colony, map: Data, heap: Data
    }

    /// Something made on another thread, handed to the scene's next frame.
    private final class Landing<Thing: Sendable>: Sendable {
        private let thing = Mutex<Thing?>(nil), ready = DispatchSemaphore(value: 0)
        func arrive(_ made: Thing) { thing.withLock { $0 = made }; ready.signal() }
        /// What has arrived, once. `waiting` holds the caller until it has: for the render tests, which draw their
        /// frames faster than a nest can be baked.
        func take(waiting: Bool) -> Thing? {
            if waiting { ready.wait(); ready.signal() }
            return thing.withLock { made in defer { made = nil }; return made }
        }
    }

    /// How the ants are drawn: against the gel each is a shape with the light behind it; on sand and in earth it
    /// is a red harvester lit from above, its far legs darker, with a shadow on the pane behind it. `gain` dims
    /// the dim sand's ants with their sand.
    private struct Style: Hashable {
        var lit: Bool, length: Double, gain: Double, soil = false, gel = 0
        /// A queen: painted with a longer, deeper gaster and a heavier chest than a worker's (and drawn half again as long).
        var queen = false
        /// Drawn as one picture, legs and all, one of thirteen (`body`): for a tank of more ants than can each
        /// have eighteen sprites placed every frame.
        var whole = false

        func tone(_ r: Double, _ g: Double, _ b: Double, _ by: Double = 1) -> NSColor {
            NSColor(srgbRed: min(r * by * gain / 255, 1), green: min(g * by * gain / 255, 1), blue: min(b * by * gain / 255, 1), alpha: 1)
        }
        var limb: NSColor { lit ? tone(150, 80, 40, 0.8) : tone(5, 9, 16) }
        var farLimb: NSColor { lit ? tone(150, 80, 40, 0.5) : tone(5, 9, 16) }
        /// A grain in its jaws or dropped on the spoil: a crumb of the gel, of the sand, or of the soil (a little
        /// lighter than the soil is drawn, to show in a dark tunnel; it was the sand's, a white bead on brown earth,
        /// which read as an egg being carried).
        var grain: NSColor {
            let crumb = AntColony.gel(SIMD3(118, 172, 240), gel)
            return soil ? tone(185, 143, 95, 0.84) : lit ? tone(222, 212, 194) : tone(crumb.x, crumb.y, crumb.z)
        }
    }

    /// One ant's sprites: its body, the lengths of its legs (three to a leg for the largest ants, two for the
    /// others, whose feet are too small to show a bend) and four of its antennae, the grain it may carry and, on sand, its
    /// body's shadow. And how it stood when they were last placed, so that an ant standing still costs nothing.
    @MainActor private final class Figure {
        let node = SKNode(), body: SKSpriteNode, shadow: SKSpriteNode?, grain = SKSpriteNode(texture: AntColony.dot)
        let lines: [SKSpriteNode], joints: Int
        /// Its antennae's clock and whether it carried a grain, when they were last placed.
        var felt = -1.0, held: Bool?
        /// How it is drawn, and which of the sixteen ways its body is painted as lit from (`body`): from above, to begin with.
        let style: Style
        var light = 4
        /// What the sprite in its jaws is dressed as: a grain, or a seed.
        var cargo = Ant.Cargo.grain
        /// Drawn as one picture (`Style.whole`): which of the thirteen it wears, the twelve of a stride or the one standing.
        var frame = 12
        /// How wide each line is drawn, in points: a leg thinner than a pixel is drawn a pixel wide and that much
        /// fainter. Its width and its faintness are set once; only its place, turn and length change.
        let thick: [Double]
        var stood: (at: SIMD2<Double>, facing: SIMD2<Double>, turn: SIMD3<Double>, claws: [SIMD3<Double>])?

        init(_ style: Style, pixel: Double) {
            self.style = style
            let leg = style.length < 30 ? [0.034, 0.022] : [0.034, 0.024, 0.016]
            let wide = style.whole ? [] : ((0..<6).flatMap { _ in leg } + [0.020, 0.017, 0.020, 0.017]).map { $0 * style.length }
            (joints, thick) = (leg.count, wide.map { max($0, pixel) })
            lines = wide.map { _ in SKSpriteNode(texture: AntColony.line) }
            let side = AntColony.side(style.length)
            body = SKSpriteNode(texture: AntColony.body(style, frame: style.whole ? 12 : nil), size: CGSize(width: side, height: side))
            body.zPosition = 1
            shadow = style.lit ? SKSpriteNode(texture: AntColony.body(Style(lit: false, length: style.length, gain: 1)), size: body.size) : nil
            if let shadow {
                (shadow.alpha, shadow.zPosition) = (0.38, -1)
                node.addChild(shadow)
            }
            for (k, line) in lines.enumerated() {
                let near = k < 6 * joints ? k < 3 * joints : k < 6 * joints + 2 // the near side's go over the body, the far side's under it
                (line.color, line.colorBlendFactor, line.zPosition) = (near ? style.limb : style.farLimb, 1, near ? 2 : 0)
                (line.size, line.alpha) = (CGSize(width: 1, height: 2 * thick[k]), min(wide[k] / pixel, 1))
                node.addChild(line)
            }
            (grain.color, grain.colorBlendFactor, grain.zPosition) = (style.grain, 1, 3)
            grain.size = CGSize(width: 0.17 * style.length, height: 0.15 * style.length)
            node.addChild(body)
            node.addChild(grain)
        }
    }

    /// The side of the square a body is painted in, in points: 2.6 body lengths.
    private static func side(_ length: Double) -> Double { (2.6 * length).rounded(.up) }

    /// The body from the side, head to the right and feet down, its middle at the middle of its square: gaster,
    /// the two nodes of the waist, mesosoma, head and jaws (`Build`), carried nose up. Against the gel it is flat
    /// and dark; on sand each part is dark below, its own red, lighter above and glinting, with the gaster's
    /// bands and an eye. Painted once for each style, and for a lit one once for each of sixteen ways the light may
    /// fall on it, a sixteenth of a turn apart, `light` of them round from its head: the lamp is up and to the
    /// left of the tank, not of the ant, so an ant on a wall or a ceiling is lit on the side that faces it. (One
    /// painting, lit from its own back, carried its highlight round with it.) 4 is from above its back.
    ///
    /// With a `frame` it is the whole ant, for one drawn as a single picture (`Style.whole`): the body with its legs
    /// and antennae as they are at that twelfth of a stride on the level, or standing for 12, the far side's
    /// under the body and the near side's over it, by the gait the colony walks its ants by (`Ant.figure`).
    private static func body(_ style: Style, light: Int = 4, frame: Int? = nil) -> SKTexture {
        if let made = bodies[style]?[light * 16 + (frame ?? 15)] { return made }
        let lamp = (x: cos(Double(light) * .pi / 8), y: sin(Double(light) * .pi / 8))
        let side = side(style.length)
        let texture = paint(CGSize(width: side, height: side)) { context in
            context.translateBy(x: side / 2, y: side / 2)
            context.scaleBy(x: style.length, y: style.length)
            let limbs = frame.map { Ant.figure(walking: $0 < 12 ? Double($0) / 12 : nil).limbs(bodyLength: 1) }
            /// A leg or an antenna as lines between its joints, each as wide as its share of the body's length, or
            /// half a point and that much fainter where that is less.
            func strokes(_ joints: [SIMD2<Double>], _ wide: [Double], _ colour: NSColor) {
                context.setLineCap(.round)
                for k in 0..<joints.count - 1 {
                    let width = wide[min(k, wide.count - 1)] * style.length
                    context.setStrokeColor(colour.withAlphaComponent(min(width / 0.5, 1)).cgColor)
                    context.setLineWidth(max(width, 0.5) / style.length)
                    context.move(to: CGPoint(x: joints[k].x, y: joints[k].y))
                    context.addLine(to: CGPoint(x: joints[k + 1].x, y: joints[k + 1].y))
                    context.strokePath()
                }
            }
            if let limbs {
                for leg in limbs.legs[3...] { strokes([leg[0], leg[1], leg[3]], [0.034, 0.022], style.farLimb) }
                strokes(limbs.antennae[1], [0.020, 0.017], style.farLimb)
            }
            defer {
                if let limbs {
                    for leg in limbs.legs[..<3] { strokes([leg[0], leg[1], leg[3]], [0.034, 0.022], style.limb) }
                    strokes(limbs.antennae[0], [0.020, 0.017], style.limb)
                }
            }
            context.saveGState()
            defer { context.restoreGState() }
            context.rotate(by: Build.pitch * .pi / 180)
            func blob(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ tilt: Double, _ colour: NSColor) {
                context.saveGState()
                context.translateBy(x: x, y: y)
                context.rotate(by: tilt * .pi / 180)
                context.setFillColor(colour.cgColor)
                context.fillEllipse(in: CGRect(x: -a, y: -b, width: 2 * a, height: 2 * b))
                context.restoreGState()
            }
            func part(_ x: Double, _ y: Double, _ a: Double, _ b: Double, _ tilt: Double, _ rgb: (Double, Double, Double)) {
                guard style.lit else { blob(x, y, a, b, tilt, style.tone(5, 9, 16)); return }
                // (each lighter blob sits toward the lamp inside the last, narrower along the lamp's way than across it)
                let (lx, ly, across, along) = (lamp.x, lamp.y, lamp.y * lamp.y, lamp.x * lamp.x)
                blob(x, y, a, b, tilt, style.tone(rgb.0, rgb.1, rgb.2, 0.5))
                blob(x + 0.18 * a * lx, y + 0.18 * b * ly, (0.94 - 0.14 * along) * a, (0.94 - 0.14 * across) * b, tilt, style.tone(rgb.0, rgb.1, rgb.2, 0.82))
                blob(x + (0.04 * across + 0.44 * lx) * a, y + 0.44 * b * ly, (0.70 - 0.26 * along) * a, (0.70 - 0.26 * across) * b, tilt, style.tone(rgb.0, rgb.1, rgb.2, 1.08))
                blob(x + (0.16 * across + 0.62 * lx) * a, y + 0.62 * b * ly, (0.28 - 0.15 * along) * a, (0.28 - 0.15 * across) * b, tilt, style.tone(236, 196, 150).withAlphaComponent(0.5))
            }
            // (measured off a harvester ant in a toy farm: its mesosoma and head, and its darker gaster)
            let (red, dark) = ((150.0, 72.0, 30.0), (122.0, 54.0, 24.0))
            for node in Build.waist { part(node.x, node.y, node.r, node.r, 0, red) }
            let (long, deep, heavy) = style.queen ? (1.36, 1.28, 1.2) : (1, 1, 1)
            part(Build.gaster.x - (long - 1) * Build.gaster.a * 0.8, Build.gaster.y, Build.gaster.a * long, Build.gaster.b * deep, Build.gaster.tilt, dark)
            part(Build.chest.x, Build.chest.y, Build.chest.a * (1 + (heavy - 1) / 2), Build.chest.b * heavy, Build.chest.tilt, red)
            part(Build.head.x, Build.head.y, Build.head.a, Build.head.b, Build.head.tilt, red)
            blob(Build.head.x + Build.head.a * 0.78, Build.head.y - Build.head.b * 0.75, 0.035, 0.022, -50, style.lit ? style.tone(122, 54, 24, 0.7) : style.tone(5, 9, 16))
            if style.lit {
                blob(Build.head.x + 0.02, Build.head.y + 0.012, 0.02, 0.017, 0, style.tone(122, 54, 24, 0.35))
                context.setStrokeColor(style.tone(122, 54, 24, 0.6).cgColor)
                context.setLineWidth(0.012)
                for f in [-0.25, 0.22] {
                    context.move(to: CGPoint(x: Build.gaster.x + f * Build.gaster.a, y: Build.gaster.y + 0.85 * Build.gaster.b))
                    context.addLine(to: CGPoint(x: Build.gaster.x + (f - 0.05) * Build.gaster.a, y: Build.gaster.y - 0.85 * Build.gaster.b))
                }
                context.strokePath()
            }
        }
        if bodies[style] == nil, bodies.count >= 8 { bodies.removeAll() } // (Brightness makes a new style at each step of its slider)
        bodies[style, default: [:]][light * 16 + (frame ?? 15)] = texture
        return texture
    }
    /// The bodies painted, by style and then by the lamp's place and the stride's (a lit ant drawn whole has 208
    /// of them, and three hundred ants ask for one each every few frames).
    private static var bodies: [Style: [Int: SKTexture]] = [:]

    /// A length of leg: a band half the texture's height, so that a sprite twice as high as the leg is wide has
    /// soft sides (a sprite's own edge is not smoothed).
    private static let line: SKTexture = paint(CGSize(width: 2, height: 4)) { context in
        context.setFillColor(.white)
        context.fill(CGRect(x: 0, y: 1, width: 2, height: 2))
    }
    private static let dot: SKTexture = paint(CGSize(width: 8, height: 8)) { context in
        context.setFillColor(.white)
        context.fillEllipse(in: CGRect(x: 0.5, y: 0.5, width: 7, height: 7))
    }
    /// A seed: a grass seed's pale husk, darker beneath and at its point, with a line of light along it. It lies
    /// 0.27 of an ant long.
    private static let seed: SKTexture = paint(CGSize(width: 16, height: 10)) { context in
        context.setFillColor(NSColor(srgbRed: 0.50, green: 0.37, blue: 0.20, alpha: 1).cgColor)
        context.fillEllipse(in: CGRect(x: 0.5, y: 0.5, width: 15, height: 9))
        context.setFillColor(NSColor(srgbRed: 0.74, green: 0.63, blue: 0.43, alpha: 1).cgColor)
        context.fillEllipse(in: CGRect(x: 1.2, y: 2.0, width: 13, height: 7))
        context.setFillColor(NSColor(srgbRed: 0.92, green: 0.85, blue: 0.66, alpha: 0.8).cgColor)
        context.fillEllipse(in: CGRect(x: 3.5, y: 5.6, width: 8, height: 2))
    }
    private static let grain: SKTexture = {
        let tile = SKTexture(data: Nest.grain(), size: CGSize(width: 256, height: 256))
        tile.filteringMode = .linear
        return tile
    }()

    private static let scatter = SKTexture(data: Nest.scatter(), size: CGSize(width: 512, height: 512))

    /// The tank changes only when the dig moves a step, the surroundings arrive, the look changes or it fades, so
    /// it is drawn into a texture and that is shown until then (`shouldRasterize`: SpriteKit draws it afresh when
    /// any of its shader's uniforms is set, even to the value it had, so each is set only when it changes).
    private let tank = SKEffectNode(), medium = SKSpriteNode(), swarm = SKNode()
    /// The share dug, in steps (`update`); how many times that share a cell's rank is from it, for the shader to
    /// open a cell over the digging of the twenty before it; and the whole picture's fade up when a farm lands.
    private let dug = SKUniform(name: "u_dug", float: 0), fade = SKUniform(name: "u_fade", float: 1), show = SKUniform(name: "u_show", float: 0)
    /// Brightness, as the shader has it; and for the garden the hour of its sky, 0 to 24, in whole minutes.
    private let bright = SKUniform(name: "u_bright", float: 1), hour = SKUniform(name: "u_hour", float: 12)
    /// The tank in cells and the row of its ground line, for the shader.
    private let cells = SKUniform(name: "u_cells", vectorFloat3: [1, 1, 0])
    /// The nest's map, the spoil's heights and the surroundings: a single texel each until a nest lands, by when
    /// nothing is shown.
    private let map = SKUniform(name: "u_map", texture: SKTexture(data: Data([255, 255, 255, 255]), size: CGSize(width: 1, height: 1)))
    private let heap = SKUniform(name: "u_heap", texture: SKTexture(data: Data([0, 0, 255, 255]), size: CGSize(width: 1, height: 1)))
    private let near = SKUniform(name: "u_near", texture: nowhere)
    /// The surroundings of a cell deep in the medium, as one texel: what the shader has until a nest's own arrive.
    private static let nowhere = SKTexture(data: Data([255, 255, 128, 255]), size: CGSize(width: 1, height: 1))
    /// A cell and a pixel in points, and each look's shader, made when first wanted.
    private var cell = 2.0, pixel = 0.5, shaders: [Int: SKShader] = [:]
    /// Each gel's colour as Settings has it, by its place in `gels`; nil is Random, another with each nest.
    private var colours: [Int?] = [0, 0]
    /// The farm on the screen, and its ants' sprites, in the style they were made in, and the grains they have dropped.
    private var key: Key?, nest: Nest?, colony: Colony?, figures: [Figure] = [], crumbs: [SKSpriteNode] = [], style: Style?
    /// The seeds on the surface and in the store, and how many of each when they were last laid out.
    private var grains: [SKSpriteNode] = [], laid = (pile: -1, stored: -1)
    /// In earth and in the garden: the queen, and her brood, with how many of them when they were last laid out.
    private var queen: Figure?, brood: [SKSpriteNode] = [], hatched = -1
    /// A farm being baked; the surroundings being worked out for a later share of the digging; and the share the
    /// shader has them for, in 4000ths.
    private var baking: (key: Key, landing: Landing<Made>)?, shading: (quantum: Int, landing: Landing<Data>)?, shaded = -1
    /// The ants being moved on after a gap, off the main thread, and the sixtieth of a second they will be at.
    private var catching: (landing: Landing<Colony>, due: Int)?
    /// The surroundings the shader has, as bytes, for the next to be worked out from (`Nest.surroundings(at:after:at:)`).
    private var surrounded: Data?
    /// The time-lapse of the day so far, while one runs: when it began by the wall's clock and how long it lasts.
    /// One runs when this scene's first farm lands (but not with Match the lock screen on, whose still is taken a
    /// second and a half after a switch of wallpaper and would be of a nest half grown, without its ants), when a
    /// frame comes five minutes or more after the last (the desktop uncovered, the display awake), and when the
    /// switch is turned on, so that Settings shows what it does. Never in the render tests, nor on its own behind
    /// Settings' page. `back` is when the last one ended and the ants began to show again, and `seen` the last frame.
    private var replay: (began: Double, lasts: Double)?, back = 0.0, seen = 0.0, lapsing = false, lapseAsked = false, preview = false
    /// The farm before, as a picture of the tank and its ants taken as the next one landed, drawn over the new farm
    /// and fading for a second and a half; and when it was taken. (A finished farm gave way to the next through
    /// black. This needs no second tank: the old one is a still by then, since its ants would have stopped with it.)
    private var ghost: SKSpriteNode?, ghosted = 0.0
    /// When the ants on the screen were last set going: by the wall's clock, in the farm's own hours, and at what
    /// speed; the sixtieths of a second they have been stepped through since; and when the picture last faded up.
    private var since = (wall: 0.0, hours: 0.0, speed: 1.0), ticked = 0, shown = 0.0
    /// What the tests and the pictures of it ask for as a scene is built: the farm of another day
    /// (`antcolony.day`, a number like 20261012) and the hours it has been going at the scene's first frame
    /// (`antcolony.hour`). With either the scene keeps a cycle of its own, begun at its first frame by the frame's
    /// clock, and saves nothing.
    /// And `antcolony.replay`, anything but 0: a time-lapse from the scene's first farm, wherever the scene is drawn.
    private var asked: (day: Int?, hour: Double?) = (nil, nil), own: Cycle?, lapseWanted = false
    /// The most frames a second it wants on battery (`BatteryPaced`), by the size of its ants. The fastest ant
    /// walks 1.75 body lengths a second, so at 20 frames a second a Small ant steps 2.3 pixels of a Retina display,
    /// a Medium one 3.9 and a Large one 6.3, which shows: 15 for Small (3 pixels a frame, and a quarter fewer
    /// frames), 20 for Medium, and 30, the battery's own rate, for Large (4.2).
    private(set) var batteryRate: Int? = 20 { didSet { batteryRateChanged(from: oldValue) } }

    override func sceneDidLoad() {
        pixel = 1 / (NSScreen.screens.first { $0.frame.size == size }?.backingScaleFactor ?? 2)
        medium.anchorPoint = CGPoint(x: 0, y: 1)
        medium.position = CGPoint(x: 0, y: size.height)
        medium.isHidden = true
        tank.shouldRasterize = true
        tank.addChild(medium)
        addChild(tank)
        swarm.zPosition = 1
        addChild(swarm)
        backgroundColor = .black

        let defaults = UserDefaults.standard
        asked = ((defaults.object(forKey: "antcolony.day") as? Double).map { Int($0) }, defaults.object(forKey: "antcolony.hour") as? Double)
        lapseWanted = (defaults.object(forKey: "antcolony.replay") as? Double ?? 0) != 0
        settingsChanged()
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged), name: UserDefaults.didChangeNotification, object: nil)
    }

    /// What Settings holds that is not a knob: each gel's colour, by name (a name no gel has, as an older or a
    /// newer version's might be, is the standard).
    @objc private func settingsChanged() {
        let lapses = Self.lapse.value > 0.5
        if lapses, !lapsing, key != nil { lapseAsked = true }
        lapsing = lapses
        colours = Self.palettes.map { choice in
            let name = UserDefaults.standard.string(forKey: choice.key) ?? choice.standard
            return name.isEmpty ? nil : Self.gels.firstIndex { $0.name == name } ?? 0
        }
    }

    /// The shader for a look, by its place in the Look menu, and for a gel in the colour at `colour` of `gels`.
    private func shader(_ look: Int, _ colour: Int) -> SKShader {
        if let made = shaders[look * 16 + colour] { return made }
        let made = SKShader(source: shaderCommon + Self.source(look, gel: colour), uniforms: [
            cells, SKUniform(name: "u_bl", float: Float(Self.antCells)), SKUniform(name: "u_px", float: Float(size.width / pixel)),
            SKUniform(name: "u_grain", texture: Self.grain), map, heap, near, dug, fade, show, bright]
            + (look < 4 ? [SKUniform(name: "u_scatter", texture: Self.scatter)] : []) + (look == 5 ? [hour] : []))
        shaders[look * 16 + colour] = made
        return made
    }

    /// Starts baking a farm, with `share` of its digging done, off the main thread: the nest (36 ms for a 14-inch
    /// display at the middle size), its ants three minutes into their work, and the textures. The map has eleven
    /// cells to an ant's length across the display, and as many rows as cover it.
    private func bake(_ key: Key, share: Double) {
        let landing = Landing<Made>(), cols = max(Int((size.width / (Self.lengths[key.size] / Self.antCells)).rounded()), 8)
        let rows = max(Int((size.height / (size.width / Double(cols))).rounded(.up)), 8), seed = UInt64(key.day * 100 + key.turn)
        baking = (key, landing)
        Task.detached(priority: .userInitiated) {
            let nest = Nest(seed: seed, cols: cols, rows: rows, bodyLength: Self.antCells)
            var colony = Colony(nest: nest, most: key.most, seed: seed, share: share)
            colony.fastForward(key.most > 90 ? 60 : 180) // (a minute for the largest colonies, whose three would be a second of black)
            landing.arrive(Made(key: key, nest: nest, colony: colony, map: nest.bytes(), heap: nest.heights()))
            // A view held on its frame (Low Power Mode, Pause) draws for half a second after it is given a scene,
            // which a nest may not land and fade up within: it would be held black, or half lit. So it is set going
            // again for long enough, here and not from `update`, which a held view no longer calls.
            await MainActor.run { [weak self] in
                if let self, let view = self.view as? WallpaperView, view.frozen { view.wake(for: 0.8) }
            }
        }
    }

    /// Where a point of the tank, in cells from its top left, is in the scene.
    private func point(_ at: SIMD2<Double>) -> CGPoint { CGPoint(x: at.x * cell, y: size.height - at.y * cell) }

    override func update(_ currentTime: TimeInterval) {
        // The wall's clock, by way of the frame's own time: the two run together, but the tests' frames come
        // faster than real ones and their pictures have to be of their own moments.
        let wall = currentTime + Date.timeIntervalSinceReferenceDate - ProcessInfo.processInfo.systemUptime
        let speed = max(Self.speed.value, 1), size = min(max(Int(Self.antSize.value), 0), 2), look = Int(Self.look.value)
        if asked.day != nil || asked.hour != nil, own == nil {
            let today = Self.day(at: wall)
            own = Cycle(day: asked.day ?? today.day, turn: 0, began: currentTime - (asked.hour ?? today.hours) * 3600 / speed, paced: speed)
        }
        var now = (day: 0, turn: 0, hours: 0.0)
        if own != nil {
            let hours = own!.hours(at: currentTime, speed: speed, daily: false)
            now = (own!.day, own!.turn, hours)
        } else { now = Self.moment(at: wall) }
        let share = Self.share(after: now.hours)
        defer { seen = wall }

        // The farm for this moment: baked when the scene is made, when a farm gives way to the next, and when
        // Settings asks for another size of ant or another number of them (an ant, grown, to every 128 square ant
        // lengths of tank, times Colony size, and ninety at the most, or three hundred of the smallest).
        // (a farm gives way to the next through a picture of itself, `ghost`; through black where there is no view
        // to take one from)
        let room = Double(self.size.width * self.size.height) / (Self.lengths[size] * Self.lengths[size])
        let wanted = Key(day: now.day, turn: now.turn, size: size, most: min(max(Int((room / 128 * Self.crowd.value).rounded()), 4), size == 0 ? 300 : 90))
        if key != wanted, baking == nil { bake(wanted, share: share) }
        // (a view held on its frame draws for under a second at a time: nothing that takes longer is begun in one)
        let held = (view as? WallpaperView)?.frozen ?? false
        if let job = baking, let made = job.landing.take(waiting: view == nil) {
            // (the farm on the screen, if there is one, as a picture to fade from: taken before anything of the new one is set)
            if key != nil, !held, let old = view?.texture(from: self) {
                ghost?.removeFromParent()
                let still = SKSpriteNode(texture: old, size: self.size)
                (still.anchorPoint, still.zPosition, ghost, ghosted) = (.zero, 5, still, wall)
                addChild(still)
            }
            let extent = CGSize(width: made.nest.cols, height: made.nest.rows)
            map.textureValue = SKTexture(data: made.map, size: extent)
            heap.textureValue = SKTexture(data: made.heap, size: CGSize(width: made.nest.cols, height: Nest.levels + 1))
            (near.textureValue, surrounded) = (Self.nowhere, nil)
            fade.floatValue = Float(made.nest.dug) / 10
            cells.vectorFloat3Value = [Float(made.nest.cols), Float(made.nest.rows), Float(made.nest.ground)]
            cell = Double(self.size.width) / Double(made.nest.cols)
            medium.size = CGSize(width: self.size.width, height: Double(made.nest.rows) * cell)
            // (the same nest with another number of ants goes on as it was; another nest fades up)
            if key?.day != made.key.day || key?.turn != made.key.turn || key?.size != made.key.size { shown = ghosted == wall ? 0 : wall } // (up from black, unless from the farm before)
            if key == nil, lapseWanted || (lapsing && view != nil && !preview && LockScreen.knob.value < 0.5) { lapseAsked = true }
            (key, nest, colony, baking, shading, shaded, catching) = (made.key, made.nest, made.colony, nil, nil, -1, nil)
            (since, ticked) = ((wall, now.hours, speed), 0)
        }
        if let still = ghost {
            let left = CGFloat(1 - simd_smoothstep(0, 1, (wall - ghosted) / 1.5))
            if left > 0 { still.alpha = left } else { still.removeFromParent(); ghost = nil }
        }
        // (while the next farm is baked, the one on the screen stays as it was)
        guard let nest, var colony, let key, key.day == wanted.day, key.turn == wanted.turn else { return }
        if batteryRate != [15, 20, 30][key.size] { batteryRate = [15, 20, 30][key.size] }
        defer { self.colony = colony }

        // The ants, in sixtieths of a second counted from when they were set going, each with the share dug at
        // its own moment, so that they are where they are whatever the frame rate; set going again from here
        // when Speed changes the pace. After a gap (the display asleep, the wallpaper covered) they are moved on
        // without being watched, by two minutes at the most, on another thread: it is 40 ms for the standard
        // colony and 176 ms for ninety ants, which on this one held the first frames of an uncovered desktop, and
        // the menu with them. The ants stand as they were for the frame or two until those moved on arrive.
        if speed != since.speed || abs(now.hours - since.hours - (wall - since.wall) * speed / 3600) > 0.01 { (since, ticked, catching) = ((wall, now.hours, speed), 0, nil) }
        colony.activity = Self.activity.value * (Self.night.value > 0.5 ? Self.nightly(at: wall) : 1)
        colony.feeding = Self.seeds.value > 0.5 && (look == 5 ? Self.matched : look) >= 2
        colony.court = look == 4 || look == 6
        let due = Int(((wall - since.wall) * 60).rounded())
        if let job = catching, let moved = job.landing.take(waiting: false) { (colony, ticked, catching) = (moved, job.due, nil) }
        if catching == nil, due - ticked > 30 {
            let landing = Landing<Colony>(), seconds = min(Double(due - ticked) / 60, 120), from = colony
            catching = (landing, due)
            Task.detached(priority: .userInitiated) {
                var on = from
                on.fastForward(seconds, share: share)
                landing.arrive(on)
            }
            if view == nil, let moved = landing.take(waiting: true) { (colony, ticked, catching) = (moved, due, nil) } // (the tests' pictures are of their own moments)
        } else if catching == nil, due > ticked {
            for tick in (ticked + 1)...due {
                let hours = since.hours + Double(tick) * speed / 216_000
                colony.step(share: Self.share(after: hours), soon: Self.share(after: hours + speed / 60))
            }
            ticked = due
        }

        // What the shader is told of each cell's surroundings goes a 4000th of the digging at a time, worked out
        // off the main thread (13 ms).
        // The time-lapse: the share drawn runs from nothing to the share dug as the farm's own clock would have
        // run it, and the surroundings are worked out for a moment ahead, since they land a frame or two late.
        if lapsing, view != nil, !preview, seen > 0, wall - seen > 300 { lapseAsked = true }
        if lapseAsked {
            lapseAsked = false
            if share > 0.03, !held {
                replay = (wall, 3 + 5 * share)
                (near.textureValue, surrounded, shaded, shading) = (Self.nowhere, nil, -1, nil) // (or the tank, bare again, wears the glow of every tunnel to come)
            }
        }
        var (drawn, ahead) = (share, share)
        if let lapse = replay {
            let gone = (wall - lapse.began) / lapse.lasts
            if gone >= 1 { (replay, back) = (nil, wall) } else {
                (drawn, ahead) = (Self.share(after: min(now.hours, 24) * gone), Self.share(after: min(now.hours, 24) * min(gone + 0.05 / lapse.lasts, 1)))
            }
        }
        let quantum = Int(ahead * 4000)
        if let job = shading, let data = job.landing.take(waiting: view == nil && job.quantum == quantum) {
            near.textureValue = SKTexture(data: data, size: CGSize(width: nest.cols, height: nest.rows))
            (shaded, shading, surrounded) = (job.quantum, nil, data)
        }
        if shaded != quantum, shading == nil {
            let landing = Landing<Data>()
            shading = (quantum, landing)
            // (from the last, where there is one and a view: only what the digging since has changed. The render
            // tests work the whole out each time, so that a picture does not depend on the ones before it.)
            if view != nil, let last = surrounded, shaded >= 0 {
                let before = Double(shaded) / 4000
                Task.detached(priority: .utility) { landing.arrive(nest.surroundings(at: Double(quantum) / 4000, after: last, at: before)) }
            } else {
                Task.detached(priority: .utility) { landing.arrive(nest.surroundings(at: Double(quantum) / 4000)) }
            }
            if view == nil, let data = landing.take(waiting: true) { // (the tests' pictures are of their own moments)
                near.textureValue = SKTexture(data: data, size: CGSize(width: nest.cols, height: nest.rows))
                (shaded, shading, surrounded) = (quantum, nil, data)
            }
        }

        // The look: its shader, and the ants to suit it (shapes against the gel, lit in sand and in earth, and
        // dimmed with the dim sand).
        let pick = look == 5 ? Self.matched : look == 6 ? 5 : min(max(look, 0), 4) // (0 to 4 as the menu has them, and 5 the garden)
        if pick == 5 {
            // The garden's sky is the wall clock's, whatever Speed is, a minute at a time (the tank is drawn again
            // for each); a scene asked for another day or hour, a test's or a still's, wears that farm's own hour.
            let clock = ((own != nil ? now.hours : Self.day(at: wall).hours) + Self.dawn).truncatingRemainder(dividingBy: 24)
            if hour.floatValue != Float((clock * 60).rounded() / 60) { hour.floatValue = Float((clock * 60).rounded() / 60) }
        }
        // (a gel's colour: the one picked, or on Random another with each nest)
        let colour = pick < 2 ? colours[pick] ?? (key.day * 100 + key.turn) % Self.gels.count : 0
        if medium.shader !== shader(pick, colour) { medium.shader = shader(pick, colour) }
        let brightness = Self.brightness.value
        if bright.floatValue != Float(brightness) { bright.floatValue = Float(brightness) }
        medium.isHidden = false
        // The dig as the shader shows it moves in whole steps, so the tank is drawn again only when it has moved:
        // a cell at a time, or as many as the farm digs in half a second at its fastest at this Speed (a large tank
        // at Speed 8), whichever is more. Rounded up, so a cell an ant may stand in is never shown less dug.
        let whole = Double(max(nest.dug, 1)), step = replay == nil ? max((whole * speed / 86400).rounded(.down), 1) : 1
        let stepped = Float(min((drawn * whole / step).rounded(.up) * step / whole, 1))
        if dug.floatValue != stepped { dug.floatValue = stepped }
        let showing = Float(simd_smoothstep(0, 1, (wall - shown) / 0.4 + (view == nil ? 1 : 0)))
        if show.floatValue != showing { show.floatValue = showing }
        // (the ants are not shown while the nest is dug again under them, and come back as it ends)
        let ants = CGFloat(show.floatValue) * (replay != nil ? 0 : CGFloat(simd_smoothstep(0, 1, (wall - back) / 0.8)))
        if swarm.alpha != ants { swarm.alpha = ants }

        // The ants and the grains they have dropped, made afresh when the look or the size changes.
        let wantedStyle = Style(lit: pick >= 2, length: Self.lengths[key.size], gain: (pick == 2 ? 0.86 : 1) * brightness, soil: pick >= 4, gel: colour, whole: key.most > 90)
        if style != wantedStyle {
            swarm.removeAllChildren()
            (figures, crumbs, grains, laid, queen, brood, hatched, style) = ([], [], [], (-1, -1), nil, [], -1, wantedStyle)
        }
        while figures.count < colony.ants.count {
            figures.append(Figure(wantedStyle, pixel: pixel))
            swarm.addChild(figures.last!.node)
        }
        for (n, figure) in figures.enumerated() {
            if figure.node.isHidden != (n >= colony.ants.count) { figure.node.isHidden = n >= colony.ants.count }
            if n < colony.ants.count { pose(figure, as: colony.ants[n], bodyLength: nest.bodyLength, length: wantedStyle.length) }
        }
        while crumbs.count < colony.grains.count {
            let crumb = SKSpriteNode(texture: Self.dot, color: wantedStyle.grain, size: CGSize(width: 0.17 * wantedStyle.length, height: 0.15 * wantedStyle.length))
            crumb.colorBlendFactor = 1
            crumbs.append(crumb)
            swarm.addChild(crumb)
        }
        for (n, crumb) in crumbs.enumerated() {
            if crumb.isHidden != (n >= colony.grains.count) { crumb.isHidden = n >= colony.grains.count }
            guard n < colony.grains.count else { continue }
            let grain = colony.grains[n]
            let lies = point(SIMD2(grain.x, Double(nest.ground) - nest.surface(grain.x, at: share) - 0.07 * nest.bodyLength))
            let shows = CGFloat(min((45 - (colony.time - grain.at)) / 5, 1)) // it lies 45 seconds, and is then part of the heap
            if crumb.position != lies { crumb.position = lies }
            if crumb.alpha != shows { crumb.alpha = shows }
        }
        // The seeds, laid out again when one more is in the store: under the ants, each turned a little its own way.
        let lying = colony.seeds(at: share)
        if lying != laid {
            let places = colony.seedPlaces(at: share), all = places.pile + places.stored
            while grains.count < all.count {
                let seed = SKSpriteNode(texture: Self.seed, color: wantedStyle.tone(255, 255, 255), size: CGSize(width: 0.27 * wantedStyle.length, height: 0.17 * wantedStyle.length))
                (seed.colorBlendFactor, seed.zPosition, seed.zRotation) = (1, -0.5, CGFloat(grains.count * 37 % 11 - 5) * 0.09) // (over the tank, which is a step below the ants, and under their bodies)
                grains.append(seed)
                swarm.addChild(seed)
            }
            for (n, seed) in grains.enumerated() {
                seed.isHidden = n >= all.count
                if n < all.count { seed.position = point(all[n]) }
            }
            laid = lying
        }
        // The queen in her room, where the colony has one, a worker's figure half again as long with a queen's
        // body; and her brood on the floor behind her, pale eggs and larvae, laid out again when there are more.
        if let her = colony.queen(at: share) {
            if queen == nil {
                let figure = Figure(Style(lit: true, length: wantedStyle.length * 1.5, gain: wantedStyle.gain, soil: true, queen: true), pixel: pixel)
                figure.node.zPosition = -0.2
                swarm.addChild(figure.node)
                queen = figure
            }
            queen?.node.isHidden = false
            pose(queen!, as: her, bodyLength: nest.bodyLength * 1.5, length: wantedStyle.length * 1.5)
            let young = colony.brood(at: share)
            if young.count != hatched {
                while brood.count < young.count {
                    let egg = SKSpriteNode(texture: Self.dot, color: wantedStyle.tone(240, 233, 214), size: .zero)
                    (egg.colorBlendFactor, egg.zPosition) = (1, -0.4)
                    brood.append(egg)
                    swarm.addChild(egg)
                }
                for (n, egg) in brood.enumerated() {
                    egg.isHidden = n >= young.count
                    guard n < young.count else { continue }
                    egg.position = point(young[n].at)
                    egg.size = CGSize(width: 0.22 * young[n].size * wantedStyle.length, height: 0.13 * young[n].size * wantedStyle.length)
                }
                hatched = young.count
            }
        } else if queen != nil || !brood.isEmpty {
            queen?.node.isHidden = true
            brood.forEach { $0.isHidden = true }
            hatched = -1
        }
    }

    /// Puts an ant's sprites where it is: the body turned the way it faces, shortened as it turns about and turned
    /// over as it rolls, its nose dipped as it digs; each length of leg and antenna between its joints; and its
    /// shadow, where it has one, down and to the right on the pane behind.
    private func pose(_ figure: Figure, as ant: Ant, bodyLength: Double, length: Double) {
        // An ant that stands as it did is left alone: nearly half of them at any moment, each of which had its body,
        // shadow and grain placed again where they were and its legs worked out and thrown away. Its antennae,
        // which are never still, are placed when their clock moves, which for an ant standing is every fourth
        // sixtieth of a second (`Colony`).
        let stance = (ant.position, ant.forward, SIMD3(ant.flat, ant.yaw, ant.nod), ant.claws)
        let still = figure.stood.map { $0.at == stance.0 && $0.facing == stance.1 && $0.turn == stance.2 && $0.claws == stance.3 } ?? false
        if still, figure.felt == ant.feel, figure.held == ant.carrying { return }
        defer { (figure.stood, figure.felt, figure.held) = (stance, ant.feel, ant.carrying) }
        if still, figure.style.whole { // (its antennae are in its picture)
            if figure.held != ant.carrying { figure.grain.isHidden = !ant.carrying }
            return
        }
        if still { // only its antennae, or the grain it has just dropped or taken up
            if figure.held != ant.carrying {
                figure.grain.isHidden = !ant.carrying
                if ant.carrying { figure.grain.position = point(ant.mouth(bodyLength: bodyLength)) }
            }
            var next = 6 * figure.joints
            for antenna in ant.antennae(bodyLength: bodyLength) { draw(figure, antenna, &next) }
            return
        }
        let forward = CGVector(dx: ant.forward.x, dy: -ant.forward.y), up = CGVector(dx: ant.up.x, dy: -ant.up.y)
        let left: CGFloat = forward.dx * up.dy - forward.dy * up.dx >= 0 ? 1 : -1 // whether up is to the left of the way it faces
        figure.body.position = point(ant.position)
        figure.body.zRotation = atan2(forward.dy, forward.dx) - left * 3 * ant.nod
        if figure.style.lit {
            // (the lamp is up and to the left of the tank: which way that is for a body turned and, on a wall to
            // its other side, drawn flipped; a sixteenth of a turn of the lamp moves a highlight under a pixel)
            let turned = atan2(forward.dy, forward.dx), flipped: CGFloat = left * (ant.flat < 0 ? -1 : 1)
            let lamp = CGVector(dx: -0.5 * cos(turned) + 0.86 * sin(turned), dy: (0.5 * sin(turned) + 0.86 * cos(turned)) * flipped)
            let light = (Int((atan2(lamp.dy, lamp.dx) / (.pi / 8)).rounded()) + 16) % 16
            if figure.light != light, !figure.style.whole {
                figure.body.texture = Self.body(figure.style, light: light)
                figure.light = light
            }
            if figure.style.whole { stride(figure, ant, light: light) }
        } else if figure.style.whole { stride(figure, ant, light: 4) }
        // (end on it is a third as long as it is from the side; rolled over it is as thick seen from above)
        // (each scale is set only when it changes, which is only while it turns about or rolls: a set costs a KVO notice)
        let xScale = max(cos(ant.yaw), 0.3), yScale = left * (ant.flat < 0 ? -1 : 1) * max(abs(ant.flat), 0.85)
        if figure.body.xScale != xScale { figure.body.xScale = xScale }
        if figure.body.yScale != yScale { figure.body.yScale = yScale }
        if let shadow = figure.shadow {
            // (on the glass it is a pane's depth further from the pane its shadow falls on)
            let off = 1 + (1 - abs(ant.flat))
            shadow.position = CGPoint(x: figure.body.position.x + 0.10 * length * off, y: figure.body.position.y - 0.18 * length * off)
            shadow.zRotation = figure.body.zRotation
            if shadow.xScale != xScale { shadow.xScale = xScale }
            if shadow.yScale != yScale { shadow.yScale = yScale }
        }
        if figure.held != ant.carrying { figure.grain.isHidden = !ant.carrying }
        if ant.carrying {
            if figure.cargo != ant.cargo { // a seed in its jaws, or a grain again
                let seed = ant.cargo == .seed
                (figure.grain.texture, figure.grain.color) = (seed ? Self.seed : Self.dot, seed ? figure.style.tone(255, 255, 255) : figure.style.grain)
                figure.grain.size = CGSize(width: (seed ? 0.27 : 0.17) * length, height: (seed ? 0.17 : 0.15) * length)
                figure.cargo = ant.cargo
            }
            figure.grain.position = point(ant.mouth(bodyLength: bodyLength))
            if ant.cargo == .seed { figure.grain.zRotation = figure.body.zRotation + .pi / 2 } // (held across its jaws)
        }

        // Its legs and its antennae, unless they are in its picture.
        guard !figure.style.whole else { return }
        let limbs = ant.limbs(bodyLength: bodyLength)
        var next = 0
        for leg in limbs.legs { draw(figure, figure.joints == 3 ? leg : [leg[0], leg[1], leg[3]], &next) }
        next = 6 * figure.joints
        for antenna in limbs.antennae { draw(figure, antenna, &next) }
    }

    /// Dresses an ant that is one picture in the one for where it is in its stride, or the one standing, lit as `light`.
    private func stride(_ figure: Figure, _ ant: Ant, light: Int) {
        let frame = ant.state == .walk ? min(Int(ant.stride * 12), 11) : 12
        guard figure.frame != frame || figure.light != light else { return }
        figure.body.texture = Self.body(figure.style, light: light, frame: frame)
        (figure.frame, figure.light) = (frame, light)
    }

    /// Puts a figure's next lines along a leg or an antenna, a line between each joint and the next.
    private func draw(_ figure: Figure, _ joints: [SIMD2<Double>], _ next: inout Int) {
        for k in 0..<joints.count - 1 where next < figure.lines.count {
            let (a, b) = (point(joints[k]), point(joints[k + 1])), line = figure.lines[next]
            line.position = CGPoint(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            line.zRotation = atan2(b.y - a.y, b.x - a.x)
            line.size.width = hypot(b.x - a.x, b.y - a.y) + figure.thick[next] // its length (size: no KVO, as a scale has)
            next += 1
        }
    }

    /// The shader for a look. All begin the same way, with what is dug and what is buried.
    ///
    /// A texture a shader reads is smoothed whatever its filtering is set to, and a rank smoothed between a dug
    /// cell and one never dug is a rank nothing has. So the map is read at the centres of the cells round the
    /// pixel, each is compared with the share dug on its own (open by the time an ant may stand in it, and opening
    /// over the digging of the twenty cells before that, so a face creeps and never jumps a cell), and only then
    /// are they mixed: the sixteen round it with cubic weights in the gels and in earth (`sixteenCells`), the four
    /// in sand (`fourCells`); the edge is a pixel and a half soft by the mix's own slope. The spoil's top is its height
    /// read from `u_heap`. What cannot be had from a read or two (how near a wall is, and which way it faces) is
    /// in `u_near`. In sand the place the map is read at is the middle of the grain the pixel is in, so that a
    /// grain is there whole or not at all, and an edge is a crumbling one; in earth it is pushed about by the
    /// soil's own grain, half a grain deep.
    ///
    /// Each look is its own source, the two gels and the two sands as well: a variant behind a uniform can move
    /// pixels where it never runs (Sources/CLAUDE.md).
    private static func source(_ look: Int, gel: Int = 0) -> String {
        let place = [grains(Self.crumb, at: "mix(cell, home * \(Self.crumb) * u_bl, step(cell.y, ground) * step(home.y * \(Self.crumb) * u_bl, ground))"),
                     grains(Self.crumb, at: "mix(cell, home * \(Self.crumb) * u_bl, step(cell.y, ground) * step(home.y * \(Self.crumb) * u_bl, ground))"),
                     grains("0.10", at: "home * 0.10 * u_bl"), grains("0.10", at: "home * 0.10 * u_bl"),
                     "    vec2 at = cell + 0.035 * u_bl * n.rg * step(ground + 0.5, cell.y);",
                     "    vec2 at = cell + 0.035 * u_bl * n.rg * step(ground + 0.5, cell.y);"][look]
        let dug = look == 2 || look == 3 ? fourCells : sixteenCells
        let picture = [gelLook, brightGelLook,
                       sandLook(sand: "vec3(0.860, 0.790, 0.680)", pane: "vec3(0.557, 0.502, 0.431)", tone: "0.66"),
                       sandLook(sand: "vec3(0.905, 0.868, 0.800)", pane: "vec3(0.560, 0.562, 0.560)", tone: "1.12"), earthLook, gardenLook][look]
        // A gel of another colour is the blue gel with its finished colour turned (`gels`), written into its source.
        let to = Self.gels[gel].mix.columns
        let turned = look > 1 || gel == 0 ? "" : "    colour = max(colour.r * vec3(\(to.0.x), \(to.0.y), \(to.0.z)) + colour.g * vec3(\(to.1.x), \(to.1.y), \(to.1.z)) + colour.b * vec3(\(to.2.x), \(to.2.y), \(to.2.z)), 0.0);"
        return """
        float sq(float x) { return x * x; }

        void main() {
            // This pixel in cells from the tank's top left; pixels to a cell, and to one of the pixels this was
            // drawn for (an ant 44 of them long).
            vec2 cell = vec2(v_tex_coord.x, 1.0 - v_tex_coord.y) * u_cells.xy;
            float ground = u_cells.z, ppc = u_px / u_cells.x, px = u_bl * ppc / 44.0;

            // Grain: a tile of noise, a texel of it to a 44th of an ant, and the same tile far larger for slow blots.
            // The tile is read a little off its place, by the slow blots, so that it never lines up with itself a
            // tile on: laid edge to edge it showed as a quilt, twelve times across a 14-inch display (the soil
            // matched itself 0.96 a tile across and under 0.1 anywhere else). And where a texel is more than a pixel
            // (the largest ants) the tile is read again, finer, so the medium is as sharp as the ants on it.
            vec2 g = cell / u_bl * 44.0;
            vec4 slow = (texture2D(u_grain, fract(g / 6144.0)) - 0.5) * 6.0;
            vec2 drift = 14.0 * slow.ba;
            float finer = 0.6 * clamp(px - 1.0, 0.0, 1.0);
            vec4 n = (texture2D(u_grain, fract((g + drift) / 256.0)) - 0.5) * 6.0;
            n = (n + finer * (texture2D(u_grain, fract((vec2(g.y, -g.x) * 1.93 - 3.0 * drift + 77.0) / 256.0)) - 0.5) * 6.0) / sqrt(1.0 + finer * finer);
            vec4 h = hash42(floor(g));

        \(place)
        \(dug)
            // Buried: under the spoil's top at this column, at this share of the digging; and what of that was
            // carried up, not poured.
            vec2 level = vec2(at.x / u_cells.x, (u_dug * 256.0 + 0.5) / 257.0);
            vec4 h0 = texture2D(u_heap, level), h1 = texture2D(u_heap, level + vec2(1.0 / u_px, 0.0)), h2 = texture2D(u_heap, vec2(level.x, 0.5 / 257.0));
            vec3 top = (vec3(h0.r, h1.r, h2.r) * 65280.0 + vec3(h0.g, h1.g, h2.g) * 255.0) / 65535.0 * 64.0;
            float buried = clamp(0.5 + (top.x - (ground - at.y)) * ppc / sqrt(1.0 + sq((top.y - top.x) * ppc)) / 1.5, 0.0, 1.0);
            float spoil = above * clamp((ground - at.y - top.z) * ppc, 0.0, 1.0);
            solid = mix(solid, buried, above);

            vec4 q = texture2D(u_near, vec2(cell.x, u_cells.y - cell.y) / u_cells.xy);
            float close = q.r, wide = q.g, lit = q.b * 2.0 - 1.0, hug = q.a;
            float x = v_tex_coord.x, down = 1.0 - v_tex_coord.y;

        \(picture)
        \(turned)
            colour *= (1.0 - 0.38 * (sq(x - 0.5) + sq(down - 0.5))) * u_bright;
            // Half a level of noise to each pixel, so that a slow fade lands on no staircase: the gel's dark air
            // stood in bands up to 42 pixels high, each one level of 255 from the next.
            colour += (hash42(floor(vec2(x, down * u_cells.y / u_cells.x) * u_px) + 31.0).x - 0.5) / 255.0;
            gl_FragColor = vec4(clamp(colour, 0.0, 1.0) * u_show, 1.0);
        }
        """
    }

    /// What is dug, in sand: the four cells round the place the map is read at, a grain's middle (none of them above
    /// the ground line), each open or not, mixed; a grain is there whole or not at all, so its steps never show.
    private static let fourCells = """
            // Dug: the four cells round that place (none of them above the ground line), each open or not.
            vec2 p = vec2(at.x, max(at.y, ground + 0.5)) - 0.5, base = floor(p), f = p - base;
            vec4 open;
            for (int k = 0; k < 4; k++) {
                vec2 corner = base + vec2(mod(float(k), 2.0), floor(float(k) / 2.0)) + 0.5;
                vec4 t = texture2D(u_map, vec2(corner.x, u_cells.y - corner.y) / u_cells.xy);
                float rank = (floor(t.r * 255.0 + 0.5) * 256.0 + floor(t.g * 255.0 + 0.5)) / 32767.5;
                open[k] = clamp((rank - u_dug) * u_fade - 1.0, -1.0, 1.0);
            }
            float above = step(at.y, ground);
            float s = mix(mix(open[0], open[1], f.x), mix(open[2], open[3], f.x), f.y);
            vec2 slope = vec2(mix(open[1] - open[0], open[3] - open[2], f.y), mix(open[2] - open[0], open[3] - open[1], f.x)) / ppc;
            float solid = clamp(0.5 + s / max(length(slope), 0.000001) / 1.5, 0.0, 1.0);
    """

    /// What is dug, in the gels and in earth: the sixteen cells round the pixel (none of them above the ground
    /// line), each open or not, mixed with cubic B-spline weights, and its slope from the same weights, so that a
    /// wall is a smooth curve. With four cells mixed in straight lines a wall stepped and bumped at the size of a
    /// cell under its bright rim (6.5 pixels at Large).
    private static let sixteenCells = """
            vec2 p = at - 0.5, base = floor(p), f = p - base, e = 1.0 - f;
            vec4 wx = vec4(e.x * e.x * e.x, (3.0 * f.x - 6.0) * f.x * f.x + 4.0, ((-3.0 * f.x + 3.0) * f.x + 3.0) * f.x + 1.0, f.x * f.x * f.x) / 6.0;
            vec4 wy = vec4(e.y * e.y * e.y, (3.0 * f.y - 6.0) * f.y * f.y + 4.0, ((-3.0 * f.y + 3.0) * f.y + 3.0) * f.y + 1.0, f.y * f.y * f.y) / 6.0;
            vec4 dx = vec4(-e.x * e.x, (3.0 * f.x - 4.0) * f.x, (-3.0 * f.x + 2.0) * f.x + 1.0, f.x * f.x) / 2.0;
            vec4 dy = vec4(-e.y * e.y, (3.0 * f.y - 4.0) * f.y, (-3.0 * f.y + 2.0) * f.y + 1.0, f.y * f.y) / 2.0;
            float s = 0.0;
            vec2 slope = vec2(0.0);
            for (int j = 0; j < 4; j++) {
                float row = max(base.y + float(j) - 0.5, ground + 0.5);
                for (int i = 0; i < 4; i++) {
                    vec4 t = texture2D(u_map, vec2(base.x + float(i) - 0.5, u_cells.y - row) / u_cells.xy);
                    float rank = (floor(t.r * 255.0 + 0.5) * 256.0 + floor(t.g * 255.0 + 0.5)) / 32767.5;
                    float open = clamp((rank - u_dug) * u_fade - 1.0, -1.0, 1.0);
                    s += wx[i] * wy[j] * open;
                    slope += vec2(dx[i] * wy[j], wx[i] * dy[j]) * open;
                }
            }
            float above = step(at.y, ground);
            slope /= ppc;
            float solid = clamp(0.5 + s / max(length(slope), 0.000001) / 1.5, 0.0, 1.0);
    """

    /// The gel as Dave chose it from the mock-ups, after the toy's gel tanks: a deep blue slab lit by lamps in its
    /// base, glowing brighter toward them; a tunnel is a frosted, paler tube with light gathered into a bright
    /// line at its edge, a halo in the gel beside it, a sheen and beads along its wet wall; small bubbles hang in
    /// the gel; what is dug lies on top as pale crumbs; and the air above is dark but for the glow that leaks up,
    /// against which an ant on the heap is a shape.
    private static let gelLook = """
            float lamps = exp(-sq((x - 0.13) / 0.10)) + exp(-sq((x - 0.37) / 0.10)) + exp(-sq((x - 0.62) / 0.10)) + exp(-sq((x - 0.87) / 0.10));
            float d = clamp((cell.y - ground) / (u_cells.y - ground), 0.0, 1.0);
    \(gelShafts)
            float glow = (0.40 + 0.46 * pow(d, 1.5) + 0.78 * lamps * pow(d, 2.4)) * (1.0 + 0.05 * shaft.b + 0.03 * shaft.r);

            // The gel, with the light gathered beside a tunnel, and its bubbles: one to a square in six, a dark ring
            // with a glint on the lamps' side.
            vec3 body = vec3(0.035, 0.212, 0.808) * glow + vec3(0.235, 0.471, 0.980) * 0.09 * (1.0 - d);
            body += vec3(0.275, 0.667, 1.0) * 0.34 * pow(clamp((1.0 - wide) * 2.0, 0.0, 1.0), 1.6) * (0.5 + 0.7 * glow);
            float square = 0.9 * u_bl;
            vec2 box = floor(cell / square);
            vec4 b = hash42(box + 7.0), b2 = hash42(box + 91.0);
            float radius = u_bl * mix(mix(0.018, 0.05, b2.y), mix(0.05, 0.11, b2.y), step(0.85, b2.x)) * ppc;
            vec2 off = (cell - (box + 0.15 + 0.7 * b.xy) * square) * ppc;
            float has = step(b.z, 0.17) * step(ground + 0.3 * u_bl, cell.y);
            float ring = exp(-sq((length(off) - radius) / (0.8 * px))) * min(1.0, radius / (2.0 * px)) * has;
            float glint = exp(-sq(length(off + vec2(0.3, -0.45) * radius) / max(0.45 * radius, 0.7 * px))) * has;
            body = body * (1.0 - 0.5 * ring) + vec3(0.745, 0.922, 1.0) * 0.55 * glint * (0.4 + glow);

            // A tunnel: frosted, paler toward its walls, with the bright line at its edge, a sheen and beads.
            float frost = 1.0 + 0.10 * n.r + 0.045 * n.b + 0.04 * n.a, by = clamp(wide * 2.0, 0.0, 1.0);
            vec3 tube = (vec3(0.149, 0.439, 0.925) * glow * (0.80 + 0.34 * clamp(wide * 2.4, 0.0, 1.0)) + 0.04) * frost;
            float sparks = step(0.990 - 0.05 * by * by, h.x);
            float sheen = clamp(1.0 - abs(wide - 0.30) / 0.14, 0.0, 1.0) * sq(clamp(0.5 + 0.6 * n.b, 0.0, 1.0)) * (0.65 + 0.35 * lit);
            float rim = pow(clamp(1.0 - abs(close - 0.42) / 0.30, 0.0, 1.0), 1.5);
            float beads = clamp(n.b - 0.7, 0.0, 1.6) * pow(by, 1.5);
            tube += vec3(0.690, 0.945, 0.984) * (0.50 * rim + 0.30 * sheen + 0.32 * sparks + 0.42 * beads) * (0.45 + 0.75 * glow);

            // Above the ground: the dark air with the glow that hugs the heap, and where no spoil lies the gel's top
            // catching the light as a tunnel's wall does; and the crumbs (`gelCrumbs`).
            float height = clamp((ground - cell.y) / (3.0 * u_bl), 0.0, 4.0);
            vec3 air = vec3(0.063, 0.133, 0.337) * exp(-height * 1.6) * (0.55 + 0.6 * lamps) + vec3(0.220, 0.463, 0.910) * 0.75 * pow(hug, 1.15) * (0.7 + 0.5 * lamps) + vec3(0.008, 0.012, 0.031);
            body += vec3(0.690, 0.945, 0.984) * 0.50 * exp(-sq((cell.y - ground) * ppc / 2.0)) * (0.45 + 0.75 * glow);
    \(gelCrumbs)
            vec3 colour = mix(mix(tube, air, above), mix(body, crumbs, above), solid) * 0.85;
            colour += 0.010 * exp(-sq((x - 0.30 - 0.38 * down) / 0.06)) * vec3(0.784, 0.882, 1.0); // a reflection in the glass
    """

    /// How the gel's light varies from place to place: the slow blots drawn ten times as tall as they are wide, so
    /// that they are faint shafts of the lamps' light coming up through clear gel. (Drawn round, they were clouds,
    /// and the gel looked foggy.)
    private static let gelShafts = """
            vec4 shaft = (texture2D(u_grain, fract(vec2(g.x / 3072.0, g.y / 30720.0))) - 0.5) * 6.0;
    """

    /// What is dug in the gels, lying on top as crumbs: each a pale bead of gel lit from the lamps below, a few with
    /// a glint, brighter toward the heap's surface where the glow reaches, with a dark gap round it; at the heap's
    /// edge the gap is the air, so the crumbs on top stand out one by one.
    private static let gelCrumbs = """
            vec4 more = hash42(floor(middle) + 53.0);
            float size = 0.24 + 0.32 * mine.b, bead = clamp((size - away) * \(crumb) * u_bl * ppc / 1.3 + 0.5, 0.0, 1.0);
            float under = dot((gp - middle) / size, vec2(-0.30, 0.95));
            vec3 gem = vec3(0.400, 0.650, 0.980) * (0.48 + 0.08 * more.w + 0.14 * under + 0.05 * n.b + 0.25 * clamp((1.0 - close) * 2.0, 0.0, 1.0)) * (0.8 + 0.5 * lamps)
                + vec3(0.745, 0.922, 1.0) * 0.40 * step(0.94, more.y) * clamp(1.0 - 3.0 * length((gp - middle) / size - vec2(-0.25, 0.4)), 0.0, 1.0);
            vec3 crumbs = mix(mix(air, vec3(0.300, 0.500, 0.950) * 0.26 * (0.8 + 0.5 * lamps), smoothstep(0.35, 0.75, close)), gem, bead);
    """

    /// The gel nearer its photograph (docs/ant-colony.md, photograph 6), and brighter than the mock-ups were: a
    /// bloom of faint rays over each lamp, and tubes that are the gel's own blue a little paler, with bubbles
    /// frothing at their walls.
    private static let brightGelLook = """
            // The lamps in the base: their light through the gel, and the bloom over each, a hot core with rays.
            float d = clamp((cell.y - ground) / (u_cells.y - ground), 0.0, 1.0), lamps = 0.0, cores = 0.0, bloom = 0.0;
    \(gelShafts)
            for (int k = 0; k < 4; k++) {
                float across = x - 0.13 - 0.2467 * float(k), slant = across / (1.12 - d);
                float lamp = exp(-sq(across / 0.10)), core = exp(-sq(across / 0.040));
                float rays = 0.88 + 0.24 * (0.5 + 0.5 * sin(slant * 70.0 + 4.0 * sin(slant * 17.0 + float(k))));
                lamps += lamp;
                cores += core;
                bloom += (0.70 * lamp * pow(d, 2.2) + 1.1 * core * pow(d, 4.5)) * rays;
            }
            float glow = (0.46 + 0.48 * pow(d, 1.5) + 0.60 * lamps * pow(d, 2.4)) * (1.0 + 0.05 * shaft.b + 0.03 * shaft.r);

            // The gel, bluer and brighter in the bloom, with the light gathered beside a tunnel, and its bubbles:
            // one to a square in four, a dark ring with a glint on the lamps' side.
            vec3 body = vec3(0.035, 0.212, 0.808) * glow + vec3(0.235, 0.471, 0.980) * 0.09 * (1.0 - d) + vec3(0.10, 0.58, 1.0) * bloom + vec3(0.80, 0.95, 1.0) * 0.9 * cores * pow(d, 9.0);
            body += vec3(0.275, 0.667, 1.0) * 0.34 * pow(clamp((1.0 - wide) * 2.0, 0.0, 1.0), 1.6) * (0.5 + 0.7 * glow);
            float square = 0.9 * u_bl;
            vec2 box = floor(cell / square);
            vec4 b = hash42(box + 7.0), b2 = hash42(box + 91.0);
            float radius = u_bl * mix(mix(0.018, 0.05, b2.y), mix(0.05, 0.11, b2.y), step(0.85, b2.x)) * ppc;
            vec2 off = (cell - (box + 0.15 + 0.7 * b.xy) * square) * ppc;
            float has = step(b.z, 0.25) * step(ground + 0.3 * u_bl, cell.y);
            float ring = exp(-sq((length(off) - radius) / (0.8 * px))) * min(1.0, radius / (2.0 * px)) * has;
            float glint = exp(-sq(length(off + vec2(0.3, -0.45) * radius) / max(0.45 * radius, 0.7 * px))) * has;
            body = body * (1.0 - 0.5 * ring) + vec3(0.745, 0.922, 1.0) * 0.55 * glint * (0.4 + glow);

            // A tunnel is a tube of air in glass: the gel behind it shows through, a little paler; its wall is
            // torn into bubbles that catch the light, larger ones at the wall and a fine froth either side of it,
            // with a line of light at the very rim and a sheen along the tube.
            float by = clamp(wide * 2.0, 0.0, 1.0), wet = 0.45 + 0.75 * glow + 0.6 * bloom;
            vec3 tube = (body * 1.04 + vec3(0.06, 0.17, 0.36) * (0.25 + 0.5 * glow)) * (1.0 + 0.03 * n.r + 0.05 * n.b);
            vec2 big = cell / (0.15 * u_bl), small = cell / (0.08 * u_bl);
            vec4 b4 = hash42(floor(big) + 5.0), s4 = hash42(floor(small) + 9.0);
            float span = length(fract(big) - 0.25 - 0.5 * b4.xy), reach = 0.16 + 0.14 * b4.w;
            float blister = (exp(-sq((span - reach) / 0.045)) * 0.7 + exp(-sq(length(fract(big) - 0.25 - 0.5 * b4.xy + vec2(0.3, -0.4) * reach) / 0.07))) * step(b4.z, 0.62);
            float fine = max(0.0, 1.0 - length(fract(small) - 0.25 - 0.5 * s4.xy) * 3.0) * step(s4.z, 0.8);
            float nearby = clamp(1.0 - abs(close - 0.40) / 0.34, 0.0, 1.0);
            float froth = nearby * (0.9 * blister + 0.9 * fine), inside = 0.5 * blister * step(b4.w, 0.3) + 0.3 * fine * step(s4.w, 0.2);
            float sparks = step(0.992 - 0.04 * by * by, h.x);
            float sheen = clamp(1.0 - abs(wide - 0.30) / 0.14, 0.0, 1.0) * sq(clamp(0.5 + 0.6 * n.b, 0.0, 1.0)) * (0.65 + 0.35 * lit);
            float rim = pow(clamp(1.0 - abs(close - 0.42) / 0.30, 0.0, 1.0), 1.5);
            tube += vec3(0.72, 0.95, 1.0) * (0.30 * rim + 0.30 * sheen + 0.30 * sparks + 1.25 * froth + inside) * wet;
            body += vec3(0.72, 0.95, 1.0) * 0.8 * froth * wet;

            // Above the ground: the dark air with the glow that hugs the heap, the gel's top lit where no spoil lies,
            // and the crumbs.
            float height = clamp((ground - cell.y) / (3.0 * u_bl), 0.0, 4.0);
            vec3 air = vec3(0.063, 0.133, 0.337) * exp(-height * 1.6) * (0.55 + 0.6 * lamps) + vec3(0.220, 0.463, 0.910) * 0.75 * pow(hug, 1.15) * (0.7 + 0.5 * lamps) + vec3(0.008, 0.012, 0.031);
            body += vec3(0.72, 0.95, 1.0) * 0.50 * exp(-sq((cell.y - ground) * ppc / 2.0)) * wet;
    \(gelCrumbs)

            vec3 colour = mix(mix(tube, air, above), mix(body, crumbs, above), solid) * 0.85;
            colour += 0.010 * exp(-sq((x - 0.30 - 0.38 * down) / 0.06)) * vec3(0.784, 0.882, 1.0); // a reflection in the glass
    """

    /// The sand's grains, and the gels' crumbs on the spoil: `across` of an ant across, scattered one to a square
    /// with no lattice to them (a lattice shows as a weave when the picture is drawn at half size). The scatter is
    /// baked once into a tile that repeats every 64 squares (`Nest.scatter`), read at a texel's middle: one read
    /// gives the grain a pixel is in, where its middle is, which is where the map is then read (`at`: in sand
    /// everywhere, in the gels only above the ground, so a tunnel there does not crumble), and how big it is.
    /// The tile is read `shift` off its place, a few grains this way or that by the slow blots, so that its grains
    /// never line up with themselves a tile on (the sand matched itself 0.68 every 282 pixels, and showed the same
    /// dark flecks at each); `home` is a grain's middle on the tank, where the map is read for it.
    /// (Looking through the nine squares round the pixel for it cost 3.7 ms of GPU on a 6K display.)
    private static func grains(_ across: String, at: String) -> String {
        """
            vec2 shift = 3.0 * slow.ba;
            vec2 gp = cell / (\(across) * u_bl) + shift, within = fract(gp / 64.0) * 64.0, texel = (floor(within * 8.0) + 0.5) / 8.0;
            vec4 mine = texture2D(u_scatter, texel / 64.0);
            vec2 middle = gp - within + texel + (mine.rg - 0.5) * 3.0, home = middle - shift;
            float away = length(gp - middle);
            vec2 at = \(at);
    """
    }
    /// A crumb of gel on the spoil, as a share of an ant's length.
    private static let crumb = "0.14"

    /// Sand between two panes an ant's length apart, lit by one lamp up and to the left: grains lit from the
    /// lamp's side, a few of them dark and a few glinting; a tunnel is a trough, its wall curving back from the
    /// front pane to the back one, dark under its upper lip and lit on its floor, and in its middle the back pane
    /// shows with the lip's shadow across it and loose grains lying on it, most of them along the floors. `sand`
    /// and `pane` are the colours of a grain and of the pane behind, and `tone` how bright the whole is: the
    /// mock-ups' warm sand at two thirds, or the toy's white sand as photographed (photograph 1).
    private static func sandLook(sand: String, pane: String, tone: String) -> String {
        """
            // A grain: a bead as big as its neighbour lets it be, brighter on the lamp's side, a few of them dark
            // and a few glinting; and between the beads the shadowed ones behind.
            vec3 sand = \(sand) * (1.0 - clamp(slow.b - 0.6, 0.0, 2.0) * vec3(0.0, 0.018, 0.045));
            // (each lies its own way and is up to a third again as long as it is wide, never past the round bead its
            // neighbour leaves room for; one in fourteen is amber and one in twelve grey, as sand's other minerals are)
            vec4 more = hash42(floor(middle) + 53.0);
            vec2 lie = vec2(cos(6.2832 * more.z), sin(6.2832 * more.z)), out = gp - middle;
            float far = length(vec2(dot(out, lie), dot(out, vec2(-lie.y, lie.x)) * (1.0 + 0.3 * fract(more.w * 9.7))));
            float size = 0.24 + 0.32 * mine.b, bead = clamp((size - far) * 0.10 * u_bl * ppc / 1.3 + 0.5, 0.0, 1.0);
            float lamp = dot((gp - middle) / size, vec2(-0.5, -0.86));
            float shade = (0.90 + 0.11 * more.w + 0.12 * lamp) * (1.0 + 0.035 * n.b + 0.03 * slow.r) * (1.0 - 0.30 * step(more.x, 0.03));
            vec3 kind = mix(mix(vec3(1.0), vec3(1.03, 0.92, 0.79), step(0.93, fract(more.x * 7.31))), vec3(0.80, 0.82, 0.86), step(0.917, fract(more.y * 5.17)));
            vec3 grain = sand * kind * shade + 0.30 * step(0.955, more.y) * clamp(1.0 - 3.0 * length((gp - middle) / size - vec2(-0.3, -0.4)), 0.0, 1.0);
            vec3 between = sand * (0.74 + 0.04 * n.b);
            float edge = clamp((1.0 - close) * 2.0, 0.0, 1.0); // the sand's last grains before a tunnel
            grain *= 1.0 - 0.16 * edge * clamp(-lit, 0.0, 1.0) + 0.08 * edge * clamp(lit, 0.0, 1.0);

            // The trough: the wall as it curves back, then the back pane and the room behind it, with the upper
            // lip's shadow across it; and the grains left lying, most of them along the floors.
            float depth = clamp((0.5 - wide) / 0.40, 0.0, 1.0);
            vec3 wall = sand * (0.74 + 0.26 * lit) * (1.0 - 0.50 * depth) * (0.80 + 0.20 * bead) * (1.0 + 0.05 * n.r);
            float lip = texture2D(u_near, vec2(cell.x - 0.20 * u_bl, u_cells.y - cell.y + 0.36 * u_bl) / u_cells.xy).r;
            vec3 room = \(pane) * (1.0 + 0.06 * slow.b + 0.02 * n.b) * (1.05 - 0.25 * down);
            vec3 hollow = mix(wall, room * (1.0 - 0.38 * lip), pow(depth, 1.5));
            float floors = clamp(wide * 2.4, 0.0, 1.0) * (0.35 + 0.65 * clamp(lit, 0.0, 1.0));
            float loose = step(more.z, 0.03 + 0.55 * sq(floors)) * bead * (1.0 - above);
            hollow = mix(hollow, grain * 0.93, loose);
            // The air above the sand: the same pane, dimmer toward the lid.
            hollow = mix(hollow, room * (1.0 - 0.45 * clamp((ground - cell.y) / ground, 0.0, 1.0)), step(cell.y, ground) * (1.0 - loose));

            // A grain that is there shows as its bead; round the bead, the shadowed sand behind it, or at an edge
            // the tunnel.
            vec3 face = mix(mix(hollow, between, smoothstep(0.35, 0.75, close)), grain, bead);
            vec3 colour = mix(hollow, face, solid) * (1.12 - 0.42 * length(vec2((x - 0.22) * 1.1, down + 0.05))) * \(tone);
            colour += 0.014 * (exp(-sq((x - 0.30 - 0.38 * down) / 0.06)) + 0.5 * exp(-sq((x - 0.43 - 0.38 * down) / 0.02))) * vec3(1.0, 0.957, 0.882); // reflections in the pane
        """
    }

    /// Earth, after a home-made nest in fine yellow-brown soil (photograph 8): the soil too fine to show a grain,
    /// in clumps, lit from the upper left; a tunnel is dark, the soil behind it in the shadow of its upper lip,
    /// with crumbs left on the pane beside its walls and a little light on its floor; the room above is dark.
    /// The ants are not dimmed with it, or they would not be seen in its tunnels.
    private static let earthLook = soilLook + """
            hollow = mix(hollow, vec3(0.078, 0.075, 0.078) * (1.25 - 0.5 * down), step(cell.y, ground));

            vec3 colour = mix(hollow, face, solid) * 0.60;
            colour += 0.012 * exp(-sq((x - 0.25 - 0.35 * down) / 0.07)) * vec3(1.0, 0.957, 0.882); // a reflection in the pane
    """

    /// The soil of Earth and of the garden, and a tunnel in it.
    private static let soilLook = """
            vec3 soil = vec3(0.725, 0.561, 0.373) * (1.0 - clamp(slow.b - 0.5, 0.0, 2.0) * vec3(0.03, 0.045, 0.06));
            vec3 face = soil * (1.0 + 0.085 * n.r + 0.05 * n.b + 0.03 * slow.r) * (1.0 + 0.07 * n.g + 0.04 * n.a) * (1.0 + 0.04 * spoil);
            float edge = clamp((1.0 - close) * 2.0, 0.0, 1.0); // the soil's last crumbs before a tunnel
            face *= 1.0 - 0.20 * edge * clamp(-lit, 0.0, 1.0) + 0.08 * edge * clamp(lit, 0.0, 1.0);

            float depth = clamp((0.5 - wide) / 0.40, 0.0, 1.0);
            float lip = texture2D(u_near, vec2(cell.x - 0.16 * u_bl, u_cells.y - cell.y + 0.30 * u_bl) / u_cells.xy).r;
            vec3 back = vec3(0.361, 0.275, 0.180) * (1.0 + 0.04 * n.r + 0.05 * slow.b) * (1.0 - 0.5 * lip) * (1.0 + 0.45 * clamp(lit, 0.0, 1.0) * clamp(wide * 2.4, 0.0, 1.0));
            vec3 wall = soil * (0.60 + 0.22 * lit) * (1.0 - 0.45 * depth) * (1.0 + 0.06 * n.r);
            vec3 hollow = mix(wall, back, pow(depth, 1.2));
            float left = 0.55 * pow(clamp(close * 1.6, 0.0, 1.0), 1.5); // how thick the crumbs lie: thickest at the wall
            hollow = mix(hollow, face * 0.78, smoothstep(0.0, 0.5, n.r + 0.6 * n.b - 2.3 + 5.0 * left) * clamp(left * 12.0, 0.0, 1.0));

    """

    /// The garden: Earth's soil in section, darker for a few body lengths under the turf where the humus is, with
    /// fine roots hanging in it; grass on the ground, none where the spoil lies, so that the mounds are bare earth
    /// in a lawn; and over it a sky by the hour (`u_hour`): pale by day, warm and low at each end of it, dark with
    /// stars by night, when the soil is dimmer too.
    private static let gardenLook = soilLook + """
            float sun = cos((u_hour - 13.0) * 0.2618); // 1 at one in the afternoon, -1 at one at night
            float day = smoothstep(-0.12, 0.30, sun), low = exp(-sq(sun / 0.24)), dim = 0.62 + 0.38 * day;
            float up = clamp((ground - cell.y) / ground, 0.0, 1.0);
            vec3 sky = mix(mix(vec3(0.050, 0.065, 0.150), vec3(0.520, 0.660, 0.800), day) + vec3(0.800, 0.380, 0.140) * 0.50 * low * (1.0 - up),
                           mix(vec3(0.012, 0.018, 0.055), vec3(0.180, 0.350, 0.600), day), pow(up, 0.75));
            sky += (1.0 - day) * step(0.9982, h.x) * (0.3 + 0.7 * h.y) * smoothstep(0.05, 0.4, up); // stars
            face *= 0.70 + 0.30 * smoothstep(0.0, 3.5 * u_bl, cell.y - ground + 0.2 * u_bl * slow.g);
            hollow = mix(hollow, sky / (0.60 * dim), step(cell.y, ground));
            vec3 colour = mix(hollow, face, solid) * 0.60 * dim;

            // Grass and roots: a blade to each sixth of a body length, each its own height and lean, standing on
            // the ground as it is at this column; and under one blade in five a root.
            float turf = clamp(1.0 - (top.x - top.z - 0.7 * u_bl) / (0.7 * u_bl), 0.0, 1.0), gap = 0.15 * u_bl; // (it stands through a little spoil)
            float rise = ground - cell.y - top.x, fall = cell.y - ground + top.z, blades = 0.0, tip = 0.0, roots = 0.0;
            for (int k = -3; k <= 3; k++) {
                float id = floor(cell.x / gap) + float(k);
                vec4 r = hash42(vec2(id, 11.0));
                float foot = (id + 0.5 + 0.4 * (r.y - 0.5)) * gap;
                float tall = u_bl * (0.6 + 1.5 * r.x * r.x) * turf, t = rise / max(tall, 0.001);
                float blade = clamp((0.05 * u_bl * (1.0 - 0.85 * t) - abs(cell.x - foot - (r.z - 0.5) * 0.5 * tall * t * t)) * ppc + 0.5, 0.0, 1.0) * step(0.0, rise) * step(t, 1.0);
                tip = mix(tip, t * (0.7 + 0.3 * r.w), step(blades, blade) * step(0.001, blade));
                blades = max(blades, blade);
                float deep = u_bl * (0.8 + 2.4 * r.x), s = fall / deep;
                float bend = 0.22 * u_bl * sin(fall / (0.5 * u_bl) + 6.2832 * r.y) * s;
                roots = max(roots, clamp((0.03 * u_bl * (1.0 - s) - abs(cell.x - foot - bend)) * ppc + 0.5, 0.0, 1.0) * step(0.0, fall) * step(s, 1.0) * step(r.w, 0.2) * turf);
            }
            colour = mix(colour, colour * 1.35 + vec3(0.05, 0.04, 0.02) * dim, roots * solid * 0.55);
            colour = mix(colour, mix(vec3(0.075, 0.170, 0.050), vec3(0.380, 0.560, 0.190), tip) * (0.26 + 0.74 * day), blades);
    """
}

extension AntColony: BatteryPaced {}

extension AntColony: HeadStart {
    /// For the copy Settings runs behind its page: early in a farm the tank is all but whole and at its end
    /// nothing is being dug, and neither shows what Look, Ant size or Colony size do. So when under three tenths of the
    /// digging is done, or over nine, that copy is given three in the afternoon of the day's first farm (three
    /// fifths dug), and goes on from there at Speed's pace, by a clock of its own. The desktop's copy keeps the
    /// wall's clock, and this never touches the cycle they share: it looks at a copy of it, so opening the page
    /// moves nothing on the desktop.
    func headStart() {
        preview = true
        let wall = Date.timeIntervalSinceReferenceDate
        var shared = Self.standing(at: wall)
        let hours = asked.hour ?? shared.hours(at: wall, speed: Self.speed.value)
        if !(0.3...0.9).contains(Self.share(after: hours)) { asked.hour = 9 }
    }
}
