import SpriteKit
import Testing
@testable import Atrium

/// Runs `body` on a field that is the same every time, seed 2, with `more` settings for as long.
@MainActor private func pinned(_ more: [String: Double] = [:], _ body: () -> Void) {
    let settings = ["fireflies.seed": 2].merging(more) { $1 }
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    body()
}

/// The light near fireflies cast on the grass comes and goes with their glow: at 15 fps no light jumps by more than
/// the glow itself moves in a frame (a light handed to a fly mid-glow would pop in), and the eight are used.
@MainActor @Test func grassLightNeverPops() {
    pinned {
        let scene = Fireflies(size: CGSize(width: 1512, height: 982))
        let strengths = { scene.lamps.flatMap { lamp in (0..<4).map { lamp.matrixFloat4x4Value[$0].w } } }
        var last = strengths(), brightest: Float = 0
        for frame in 0..<(15 * 40) {
            scene.update(Double(frame) / 15)
            let now = strengths()
            #expect(zip(now, last).allSatisfy { abs($0 - $1) < 0.15 }, "a light popped at frame \(frame)")
            brightest = max(brightest, now.max() ?? 0)
            last = now
        }
        #expect(brightest > 0.5)
    }
}

/// Fireflies fly over the photo's own ground: where the field rises above the ground plane (far off, to the right)
/// they're lifted, not left inside it over nearer grass, and where trees stand in the way (the left, past 40 m)
/// they aren't lifted over them, nor nearer than the photo's bottom edge, where there's no ground of its own on screen.
@MainActor @Test func firefliesFlyOverTheField() {
    let scene = Fireflies(size: CGSize(width: 1512, height: 982))
    let across = { (fraction: CGFloat, d: CGFloat) in (fraction - 0.5) * 1512 / (982 * 1.424) * d } // metres, by the lens
    #expect(scene.lift(across(0.95, 30), 30) > 0.3)
    #expect(scene.lift(across(0.05, 45), 45) == 0)
    #expect(scene.lift(across(0.3, 20), 20) == 0)
    #expect(scene.lift(0, 4) == 0)
}

/// The meadow comes up with its fireflies out: as many glow on the first frame as ever do, not an empty field that
/// fills (none glowed for the first second, and it took three to fill).
@MainActor @Test func firefliesAreOutFromTheFirstFrame() {
    pinned {
        let scene = Fireflies(size: CGSize(width: 1512, height: 982))
        scene.update(0)
        let first = scene.lit
        var later = 0
        for frame in 1...(30 * 20) {
            scene.update(Double(frame) / 30)
            later += scene.lit
        }
        #expect(first > 100 && first * 4 > later / (30 * 20) * 3, "\(first) glowing on the first frame, \(later / (30 * 20)) on average after")
    }
}

/// A wider screen keeps its meadow: the photo fits a 1512 × 982 screen as it always did, and on a 21:9 one, where it
/// is scaled up to fill the width, the height it gains is shared between sky and field (scaled from its top edge
/// alone it lost its bottom 36%, the near field).
@MainActor @Test func firefliesKeepTheMeadowOnAWideScreen() {
    let fitted = Fireflies(size: CGSize(width: 1512, height: 982)).photoFrame
    #expect(abs(fitted.maxY - 982 * 0.549) < 0.5 && abs(fitted.minY) < 1 && abs(fitted.width - 1512) < 1)
    let wide = Fireflies(size: CGSize(width: 3440, height: 1440)).photoFrame
    #expect(abs(wide.width - 3440) < 1 && -wide.minY / wide.height < 0.19 && wide.maxY / 1440 < 0.72)
}

/// Females answer from the grass: over a minute some of their lights come on, each on the field below the horizon
/// (never in the air against the trees), and never more than the pool of them.
@MainActor @Test func aFemaleAnswersFromTheGrass() {
    pinned {
        let scene = Fireflies(size: CGSize(width: 1512, height: 982))
        var most = 0, shown = 0
        for frame in 0..<(15 * 60) {
            scene.update(Double(frame) / 15)
            let answers = scene.answering
            (most, shown) = (max(most, answers.count), shown + answers.count)
            #expect(answers.allSatisfy { $0.y > 0 && $0.y < 982 * 0.3585 }, "an answer off the field at frame \(frame)")
        }
        #expect(shown > 100 && most < 40, "\(shown) answer-frames, \(most) at once")
    }
}

/// A sky that follows the evening is Afterglow while the Sun is up and just down, Blue hour from 5° to 8° under the
/// horizon, and Night from 14° under, easing between.
@Test func firefliesFollowTheEvening() {
    #expect(Fireflies.evening(30) == (1, 0) && Fireflies.evening(-2) == (1, 0))
    #expect(Fireflies.evening(-5) == (0, 0) && Fireflies.evening(-8) == (0, 0))
    #expect(Fireflies.evening(-14) == (0, 1) && Fireflies.evening(-40) == (0, 1))
    #expect(Fireflies.evening(-3.5) == (0.5, 0) && Fireflies.evening(-11) == (0, 0.5))
}

/// Glowing in waves, the field swells and thins as the rings cross it, and is never empty between them: a third of
/// the fireflies keep their own clocks, and two rings are always on their way (a first try, every one on the ring
/// and a ring at a time, left it all but dark for two seconds in nine).
@MainActor @Test func firefliesInWavesNeverLeaveTheFieldEmpty() {
    pinned([Fireflies.rhythm.key: 1]) {
        let scene = Fireflies(size: CGSize(width: 1512, height: 982))
        var least = Int.max, most = 0
        for frame in 0..<(15 * 120) {
            scene.update(Double(frame) / 15)
            (least, most) = (min(least, scene.lit), max(most, scene.lit))
        }
        #expect(least >= 50 && most > least * 2, "between \(least) and \(most) glowing")
    }
}

/// The sky is Night unless another is picked, with every firefly the Fireflies setting counts out at any hour. Under
/// a sky that follows the evening the fireflies follow too: all of them at blue hour, and in the afternoon, waiting
/// at Afterglow, seven in ten, never none.
@MainActor @Test func firefliesComeOutWithTheEvening() {
    #expect(Fireflies.sky.standard == 2)
    var out: [String: Int] = [:]
    for (name, settings) in [("night", [:]), ("dusk", [Fireflies.sky.key: 4, "fireflies.sun": -6.5]), ("day", [Fireflies.sky.key: 4, "fireflies.sun": 30])] {
        pinned(settings) {
            let scene = Fireflies(size: CGSize(width: 1512, height: 982))
            var lit = 0
            for frame in 0..<(15 * 60) {
                scene.update(Double(frame) / 15)
                lit += scene.lit
            }
            out[name] = lit / (15 * 60)
        }
    }
    let (night, dusk, day) = (out["night"] ?? 0, out["dusk"] ?? 0, out["day"] ?? 0)
    #expect(night == dusk && day > 60 && day * 10 > dusk * 6 && day * 10 < dusk * 8, "\(night) out by night, \(dusk) at blue hour, \(day) in the afternoon")
}

/// The frames a second it asks for: its wallpaper's 20 on battery, and 30 on mains power, where a higher rate can't
/// be seen in anything it does, until Speed is over 1.25× and the nearest fireflies step 2 px a frame at 30, and but
/// for the seconds a bat is crossing the sky.
@MainActor @Test func firefliesAskForTheFramesTheyCanShow() {
    #expect(Fireflies.ceiling(speed: 0.25, bat: false) == 30 && Fireflies.ceiling(speed: 1.25, bat: false) == 30)
    #expect(Fireflies.ceiling(speed: 1.3, bat: false) == nil && Fireflies.ceiling(speed: 1, bat: true) == nil)
    defer { UserDefaults.standard.removeObject(forKey: "fireflies.speed") }
    let scene = Fireflies(size: CGSize(width: 1512, height: 982))
    #expect(scene.batteryRate == nil && scene.mainsRate == 30)
    UserDefaults.standard.set(2.0, forKey: "fireflies.speed")
    #expect(scene.mainsRate == nil)
    UserDefaults.standard.set(1.0, forKey: "fireflies.speed")
    #expect(scene.mainsRate == 30)
}

/// A bat crosses the sky and is gone: out over the trees from one side to the other, never under the treeline's
/// top, with every frame asked for while it flies and 30 again once it's home, and the next one minutes off.
@MainActor @Test func aBatCrossesTheSky() {
    let scene = Fireflies(size: CGSize(width: 1512, height: 982))
    scene.update(0)
    #expect(scene.bat.node.isHidden && scene.bat.out >= 40)
    (scene.bat.out, scene.bat.seconds) = (1, 6)
    var seen = 0
    for frame in 1...(30 * 8) {
        scene.update(Double(frame) / 30)
        guard !scene.bat.node.isHidden else { continue }
        seen += 1
        #expect(scene.mainsRate == nil && scene.bat.node.position.y > 982 * 0.5, "at frame \(frame)")
    }
    #expect(seen > 30 * 5 && scene.bat.node.isHidden && scene.mainsRate == 30 && scene.bat.out > 180)
}
