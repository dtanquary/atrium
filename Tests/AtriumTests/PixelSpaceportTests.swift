import SpriteKit
import Testing
@testable import Atrium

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

/// Every setting that leaves one rocket switched on, and that rocket alone.
@MainActor private func only(_ rocket: String, _ more: [String: Double] = [:]) -> [String: Double] {
    var settings = more
    for knob in PixelCity.spaceportKnobs where knob.key.hasPrefix("spaceport.rocket.") { settings[knob.key] = knob.key == "spaceport.rocket.\(rocket)" ? 1 : 0 }
    return settings
}

/// Steps a Spaceport on a tenth of a second at a time until its first lift-off, and gives the step that was.
@MainActor private func liftOff(_ scene: PixelCity) throws -> Int {
    for step in 0..<3_000 {
        scene.update(Double(step) / 10)
        if scene.movements == 1 { return step }
    }
    throw CancellationError()
}

/// Between launches nothing at the Spaceport steps more than 15 times a second, so it holds 30 fps on any power and
/// 15 on battery; from the engines' lighting to the end of the climb, and while a booster comes down, it has no
/// ceiling on mains power and 20 on battery.
@MainActor @Test func pixelSpaceportRestsBetweenLaunches() throws {
    let settings = only("falcon9")
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    scene.update(0)
    #expect(scene.batteryRate == 15 && scene.mainsRate == 30, "through the count: \(String(describing: scene.batteryRate)), \(String(describing: scene.mainsRate))")
    let since = try liftOff(scene)
    var rates: [Int: [Int?]] = [:]
    for step in since...(since + 700) {
        scene.update(Double(step) / 10)
        rates[step - since] = [scene.batteryRate, scene.mainsRate]
    }
    #expect(rates[50] == [20, nil], "in the climb: \(String(describing: rates[50]))")
    #expect(rates[400] == [15, 30], "once it has gone: \(String(describing: rates[400]))")
    #expect(rates[700] == [20, nil], "as its booster comes down: \(String(describing: rates[700]))")
}

/// Settings' Fleet menu flies a set of rockets whatever the switches say: the Space Race's five and nothing else,
/// and with Reusable, where every booster comes back, a landing or a catch after every lift-off.
@MainActor @Test(arguments: [(4, ["REDSTONE", "ATLAS", "TITAN II", "SATURN V", "SOYUZ"]), (3, ["FALCON 9", "F HEAVY", "STARSHIP", "N GLENN"])])
func pixelSpaceportFliesAFleet(_ pick: Int, of fleet: [String]) throws {
    let settings: [String: Double] = ["spaceport.launches": 3, "spaceport.fleet": Double(pick), "spaceport.rocket.saturn": 0, "spaceport.rocket.falcon9": 0]
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    var flown = Set<String>()
    for step in 0..<9_000 {
        scene.update(Double(step) / 10)
        flown.insert(scene.rocketName)
    }
    #expect(flown.isSubset(of: fleet) && flown.count >= 3, "\(flown.sorted())")
}

/// A Falcon's booster comes back into view on its entry burn, coasts with its engines out, and lights again for the
/// landing; Starship's booster, which makes no entry burn, never shows one.
@MainActor @Test(arguments: [("falcon9", true), ("starship", false)]) func pixelSpaceportBurnsOnEntry(of rocket: String, expected: Bool) throws {
    let settings = only(rocket)
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    let since = try liftOff(scene)
    var story: [String] = [] // what burns, each time it changes, from a minute after lift-off until something has come down
    for step in (since + 1)...(since + 1_000) {
        scene.update(Double(step) / 10)
        guard step > since + 600, scene.movements == 1 else { continue } // a landing or a catch is the second movement
        let now = scene.entryBurn ? "entry" : scene.burning.isEmpty ? "coast" : "landing"
        if story.last != now { story.append(now) }
    }
    #expect(story == (expected ? ["coast", "entry", "coast", "landing"] : ["coast", "landing"]), "\(story)")
}

/// A rocket of two stages with no strap-ons to shed drops its first stage near the top of the picture, 12.5 seconds
/// into the climb at a Falcon's pace. Three seconds on, its upper stage burns its own fuel, and a Falcon's booster
/// or Starship's, turned round, burns again to fly back. A minute after lift-off nothing of it is left in the sky.
@MainActor @Test(arguments: [("falcon9", "kerosene kerosene"), ("saturn", "hydrogen"), ("starship", "methane methane"), ("titan", "hypergolic"),
                             ("atlas", "kerosene"), ("newglenn", "hydrogen"), ("electron", "kerosene")])
func pixelSpaceportStages(_ rocket: String, burning: String) throws {
    let settings = only(rocket)
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    let since = try liftOff(scene)
    var parted: Int?, after = ""
    for step in (since + 1)...(since + 600) {
        scene.update(Double(step) / 10)
        if parted == nil, scene.staged { parted = step }
        if let parted, step == parted + 30 { after = scene.burning.joined(separator: " ") }
    }
    let at = try #require(parted, "\(rocket) never staged")
    #expect((100...170).contains(at - since) && after == burning && !scene.staged, "\(rocket) staged \(Double(at - since) / 10) s in, then burned \(after)")
}

/// By night a flame lights the sky and the lagoon: one light five seconds after a Falcon 9's lift-off at nine in the
/// evening, none once it has gone, and one again as its booster burns on its way down. By day there is never one.
@MainActor @Test(arguments: [(21.0, [1, 0, 1]), (12.8, [0, 0, 0])]) func pixelSpaceportLightsTheNight(at hour: Double, lights: [Int]) throws {
    let settings = only("falcon9", ["spaceport.previewTime": 1, "spaceport.previewHour": hour])
    defer { settings.keys.forEach(UserDefaults.standard.removeObject) }
    for (key, value) in settings { UserDefaults.standard.set(value, forKey: key) }
    let scene = PixelCity(size: CGSize(width: 800, height: 500), spaceport: true)
    let since = try liftOff(scene)
    var seen: [Int] = []
    for step in (since + 1)...(since + 640) {
        scene.update(Double(step) / 10)
        if [50, 400, 640].contains(step - since) { // in the climb, once it has gone, and on the booster's entry burn
            scene.didFinishUpdate()
            seen.append(scene.nightLights)
        }
    }
    #expect(seen == lights)
}
