import SpriteKit
import RailLayout

@MainActor func pixelCity(size: CGSize) -> SKScene { PixelCity(size: size) }
/// Pixel Spaceport: the same scene pinned to its launch site, as a wallpaper of its own with its own settings.
@MainActor func pixelSpaceport(size: CGSize) -> SKScene { PixelCity(size: size, spaceport: true) }

/// A pixel-art city that follows the real sun and clock: dawn, day, dusk and night skies, windows lighting up and
/// going dark through the evening, traffic, a blinking beacon and the odd plane, with walls lit from wherever the
/// Sun really is. Everything lives on a low-resolution canvas measured in art pixels, scaled up with nearest
/// filtering. Settings picks the city (`City`): a downtown across water, one under mountains, a bridge over a bay,
/// a town up a hillside, the view over a sea of rooftops, or an airport with aircraft coming and going. The same
/// scene, pinned to a launch site whose rockets lift off and whose boosters come back, is Pixel Spaceport, a
/// wallpaper of its own (`spaceport`).
final class PixelCity: SKScene, BatteryPaced {
    private enum K: Int {
        case view, shuffle, shuffleMinutes, looking, flightsDay, flightsNight, wind, launches
        case falcon9, falconHeavy, starship, sls, shuttle, saturnV, ariane, titan, atlas, redstone, soyuz, longMarch, h3, lvm3, previewTime, previewHour
        case vulcan, newGlenn, electron, ariane6, live, fleet
        case traffic
        case seasons, previewDay, day
        case pixels
        case weather
        case neon, clock
    }
    /// Pixel City's settings, each with the name the scene reads it by.
    nonisolated private static let cityKnobs: [(K, Knob)] = [
        (.view, Knob(key: "city.place", label: "City", range: 0...Double(City.menu.count - 1), standard: 0, section: "City",
                     format: .choice(City.menu.map(\.name)))),
        (.shuffle, Knob(key: "city.shuffle", label: "Move to another city automatically", range: 0...1, standard: 0, section: "City", format: .toggle)),
        (.shuffleMinutes, Knob(key: "city.shuffleMinutes", label: "Move every", range: 1...60, standard: 10, section: "City", format: .minutes,
                               shownWhen: "city.shuffle")),
        (.looking, Knob(key: "city.looking", label: "Looking", range: 0...8, standard: 0, section: "City", format: .choice(["Toward the midday Sun", "North", "North-east", "East", "South-east", "South", "South-west", "West", "North-west"]))),
        (.traffic, Knob(key: "city.traffic", label: "Traffic", range: 0.25...3, standard: 1, section: "City", format: .times)),
        (.pixels, Knob(key: "city.pixels", label: "Pixel size", range: 0...1, standard: 0, section: "City", format: .choice(["Standard", "Fine"]))),
        (.weather, Knob(key: "city.weather", label: "Weather", range: 0...5, standard: 0, section: "Weather",
                        format: .choice(["Clear skies", "Follow the weather", "Cloudy", "Fog", "Rain", "Snow"]))),
        (.neon, Knob(key: "city.neon", label: "Neon signs", range: 0...2, standard: 1, section: "Details", format: .choice(["Off", "Warm", "Magenta and cyan"]))),
        (.clock, Knob(key: "city.clock", label: "Clock on the landmark", range: 0...1, standard: 1, section: "Details", format: .toggle,
                      shownWhen: "city.place", shownAt: 0)),
        (.flightsDay, Knob(key: "city.flightsDay", label: "Flights by day", range: 0.25...3, standard: 1, section: "Airport", format: .times)),
        (.flightsNight, Knob(key: "city.flightsNight", label: "Flights at night", range: 0.25...3, standard: 0.7, section: "Airport", format: .times)),
        (.wind, Knob(key: "city.wind", label: "Land and take off into the real wind", range: 0...1, standard: 1, section: "Airport", format: .toggle)),
        (.seasons, Knob(key: "city.seasons", label: "Follow the seasons", range: 0...1, standard: 1, section: "Seasons", format: .toggle)),
        (.previewTime, Knob(key: "city.previewTime", label: "Preview a time of day", range: 0...1, standard: 0, section: "Preview", format: .toggle)),
        (.previewHour, Knob(key: "city.previewHour", label: "Time", range: 0...24, standard: 19, section: "Preview", format: .clock,
                            shownWhen: "city.previewTime")),
        (.previewDay, Knob(key: "city.previewDay", label: "Preview a day of the year", range: 0...1, standard: 0, section: "Preview", format: .toggle)),
        (.day, Knob(key: "city.day", label: "Day", range: 0...364, standard: 290, section: "Preview", format: .date, shownWhen: "city.previewDay")),
    ]
    /// Pixel Spaceport's settings: how often it launches, which rockets fly (a fleet from the menu, or a switch for each
    /// rocket while the menu says Chosen below), and a view and a time preview of its own.
    nonisolated private static let launchKnobs: [(K, Knob)] = [
        (.launches, Knob(key: "spaceport.launches", label: "Launches", range: 0.25...3, standard: 1, section: "Launches", format: .times)),
        (.live, Knob(key: "spaceport.live", label: "Follow real launches", range: 0...1, standard: 0, section: "Launches", format: .toggle)),
        (.fleet, Knob(key: "spaceport.fleet", label: "Fleet", range: 0...4, standard: 0, section: "Rockets",
                      format: .choice(["Chosen below", "Everything", "Flying today", "Reusable", "The Space Race"]))),
        (.falcon9, Knob(key: "spaceport.rocket.falcon9", label: "Falcon 9", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.falconHeavy, Knob(key: "spaceport.rocket.heavy", label: "Falcon Heavy", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.starship, Knob(key: "spaceport.rocket.starship", label: "Starship", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.newGlenn, Knob(key: "spaceport.rocket.newglenn", label: "New Glenn", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.vulcan, Knob(key: "spaceport.rocket.vulcan", label: "Vulcan", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.electron, Knob(key: "spaceport.rocket.electron", label: "Electron", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.sls, Knob(key: "spaceport.rocket.sls", label: "SLS", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.shuttle, Knob(key: "spaceport.rocket.shuttle", label: "Space Shuttle", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.saturnV, Knob(key: "spaceport.rocket.saturn", label: "Saturn V", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.ariane6, Knob(key: "spaceport.rocket.ariane6", label: "Ariane 6", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.ariane, Knob(key: "spaceport.rocket.ariane", label: "Ariane 5", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.titan, Knob(key: "spaceport.rocket.titan", label: "Gemini-Titan", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.atlas, Knob(key: "spaceport.rocket.atlas", label: "Mercury-Atlas", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.redstone, Knob(key: "spaceport.rocket.redstone", label: "Mercury-Redstone", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.soyuz, Knob(key: "spaceport.rocket.soyuz", label: "Soyuz", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.longMarch, Knob(key: "spaceport.rocket.longmarch", label: "Long March 5", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.h3, Knob(key: "spaceport.rocket.h3", label: "H3", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.lvm3, Knob(key: "spaceport.rocket.lvm3", label: "LVM3", range: 0...1, standard: 1, section: "Rockets", format: .toggle, shownWhen: "spaceport.fleet", shownAt: 0)),
        (.looking, Knob(key: "spaceport.looking", label: "Looking", range: 0...8, standard: 0, section: "View", format: .choice(["Toward the midday Sun", "North", "North-east", "East", "South-east", "South", "South-west", "West", "North-west"]))),
        (.previewTime, Knob(key: "spaceport.previewTime", label: "Preview a time of day", range: 0...1, standard: 0, section: "Preview", format: .toggle)),
        (.previewHour, Knob(key: "spaceport.previewHour", label: "Time", range: 0...24, standard: 19, section: "Preview", format: .clock,
                            shownWhen: "spaceport.previewTime")),
    ]
    nonisolated static let knobs = cityKnobs.filter { offersUnfinished || !unfinished.contains($0.0) }.map(\.1), spaceportKnobs = launchKnobs.map(\.1)
    /// Settings that aren't ready to be seen, the looks Dave picked on 2026-11-28 while they are built: each reads 0,
    /// which has to draw the city exactly as it was before the setting, and Settings doesn't list it, unless the
    /// `unfinished` default is set, the switch that shows a wallpaper hidden as unfinished (Scenes.swift). Unhiding one
    /// is taking it out of this set.
    nonisolated private static let unfinished: Set<K> = [.seasons, .previewDay, .day, .pixels, .weather, .neon, .clock]
    /// Read each time, so a test or a snapshot can set it (`SNAPSHOT_DEFAULTS="unfinished=1,…"`); Settings' list of
    /// rows (`knobs`) takes it once, as it is at launch.
    nonisolated private static var offersUnfinished: Bool { UserDefaults.standard.bool(forKey: "unfinished") }
    /// Which wallpaper this scene is: Pixel City, with its menu of cities, or Pixel Spaceport, which is always the launch site.
    private let spaceport: Bool
    private var mine: [Knob] { spaceport ? Self.spaceportKnobs : Self.knobs }
    private func knob(_ k: K) -> Double {
        Self.unfinished.contains(k) && !Self.offersUnfinished ? 0 : (spaceport ? Self.launchKnobs : Self.cityKnobs).first { $0.0 == k }?.1.value ?? 0
    }
    private var settings: [Double] = []
    private var retired = false // it has handed over to a scene of another city, and is fading out
    private static var easing = false // the city is changing by itself, so take the fade slowly
    /// When the city last changed, for the automatic move. It's the wall clock, saved, not time counted by this scene:
    /// the app's own Shuffle, a relaunch or a rebuild all make a new scene, and the wait has to carry across them.
    private static let movedKey = "city.movedAt"

    private let w: Int, h: Int
    private var city = City.waterfront
    private var ground = 26 // the row the city stands on
    private var streetBase: Int { ground - 26 } // where there's a street, its bottom row: road and sidewalks fill the 26 above
    private var waterRows = 0 // rows of water along the bottom, in the cities that have it
    private let quay = 6 // rows of quay wall above the water
    private var crest: [Int] = [] // for each column, the row where the sky begins: the horizon the Sun and Moon rise over
    private var skyBase = 26 // the lowest of those, where the sky's gradient starts
    private var downtown: Float = 0.5 // how far across the city's centre is
    private var ridges: [[Float]] = [] // the Foothills' mountains, far to near: each ridge's height above the ground by column
    private var farHaze: Float = 1 // how much of the usual haze the far row of buildings takes
    private var slope: [Float] = [] // Hillside Town's hill: how far the land stands above the quay at each column
    private var boats: [(node: SKSpriteNode, rows: [String], hull: RGB)] = []
    // The Overlook's life: steam from its vents, a flock of pigeons wheeling over the roofs, lights on the far towers.
    private var steam: [SKSpriteNode] = []
    private var flock: [(node: SKSpriteNode, lag: Float, offset: SIMD2<Float>)] = []
    private var towerLights: [SKSpriteNode] = []
    // The Airport: its aircraft, the rows their wheels stand on, where the stands are, and which way the runway is in use.
    private var flights: [Flight] = []
    private var runway = 0, taxiway = 0, apron = 0
    private var stands: [Int] = []
    private var runwayWay: Float = 1
    private(set) var movements = 0 // landings and take-offs (or lift-offs) so far, for the tests
    // The Spaceport: its pad, the boosters that come back, the crane that takes them away and the smoke of it all;
    // the layer they are painted into, which the lagoon mirrors; and the figures on the countdown clock.
    private var pad = Pad(), boosters: [Booster] = [], crane = Crane(), plume: [Puff] = []
    private var pace = 1.0 // Settings' Launches, as of the last repaint: reading a setting costs too much to do every frame
    private var busy = 1.0 // Settings' Traffic, likewise: how many cars and walkers are out for the hour
    /// The ceiling on battery, set by the fastest thing on show, which should move no more than an art pixel a frame.
    /// The Spaceport: 15 fps between launches, where the crawler moves 5 art pixels a second, pelicans 7, and the smoke steps 15
    /// times a second; 20 from the engines' lighting to the end of the climb, and while a booster or the orbiter comes
    /// down, at up to 20 art pixels a second. Foothills, the Long Bridge and Hillside Town: 15, for far-off traffic at 7.7 and
    /// the plane at 7. The Overlook: 20 while its pigeons wheel at up to 17, 15 once they roost. The Airport: 15 while
    /// its aircraft stand and taxi, at 7, and none while one is at speed on the runway or in the air, at up to 36.
    /// The Waterfront has none: near cars at 22.
    private(set) var batteryRate: Int? { didSet { batteryRateChanged(from: oldValue) } }
    /// The ceiling on any power, mains too. Everything here moves a whole art pixel at a time, so a frame in which
    /// nothing has stepped is the last one drawn again: 30 fps wherever `batteryRate` is 15, where the picture changes
    /// 15 times a second at most (at the Spaceport between launches it is the smoke that steps, so 60 frames a second
    /// would draw each picture four times over), and 60 in the cities elsewhere, which holds a display that goes to
    /// 120. The Spaceport has none while an engine burns or anything flies.
    private(set) var mainsRate: Int? { didSet { if mainsRate != oldValue { NotificationCenter.default.post(name: .batteryRateChanged, object: self) } } }
    private var following = false, polledAt = Date.distantPast // Settings' Follow real launches, likewise; and when the schedule was last asked
    private var flewLive = false // the last lift-off was a real launch's, for the board's LIVE
    private var liftoffAt: TimeInterval = -1000, trailFrom: SIMD2<Float>?, flew = Rocket.falcon9 // the last to lift off
    private var launchLayer = SKSpriteNode(), launchTexture: SKMutableTexture?, launchShown: [Int] = []
    private var smoke = Bytes(1, 1, floor: 0), density: [Float] = [], smokeTime: Float = 0, smokeMoved = false, smokeSteps = 0
    private var smoked = 0..<0 // the rows of it the last painting reached, which are all the next has to clear
    private var countdown = SKSpriteNode(), counted = ("", ""), board = (false, false, false, -1, "") // its text, and what it was made from
    private var visitor = SKSpriteNode(), visiting: Flag?, hoist: Float = 0 // a visiting rocket's flag, and how far up its pole it is
    private var stars = SKSpriteNode(), flagLooks: [[SKTexture]] = [], flagFrame = -1 // the Stars and Stripes; both flags' ripples
    private var crowd = SKSpriteNode(), crowdLooks: [SKTexture] = [], cheered: TimeInterval = -100 // the people on the bank, and when they last cheered
    private var pelicans: [SKSpriteNode] = [], pelicanX: Float = 0, pelicanWay: Float = 0, nextPelicans: TimeInterval = 0 // a line of them over the lagoon
    private var orbiter = Orbiter() // the Shuttle's, when it glides home
    // The light a flame throws by night, added to what is there: up the sky behind the towers, and down the lagoon.
    private var glows: [SKSpriteNode] = [], glitters: [SKSpriteNode] = [], glitterLooks: [SKTexture] = []
    private var hazeColour = RGB.zero // the horizon's colour, which far-off things fade toward
    private let canvas = SKNode()
    private let sky = SKSpriteNode()      // sky, stars, Sun and Moon…
    private let backdrop = SKSpriteNode() // …and the city in front, so clouds and planes pass between the two
    private var mirrored: [SKUniform] = []   // the sky and city textures the water reflects…
    private var waterTints: [SKUniform] = [] // …and the colours of deep water and of the glints on it
    // The Sun's light on the water, or the Moon's: the column it falls in, how strong and how wide; its colour; and
    // where the two discs are in the sky, which the water leaves out of its mirror image.
    private var glitter: [SKUniform] = []
    private let steelwork = SKSpriteNode() // the Long Bridge, in a picture of its own over the water
    // …and the things that move, which aren't in those paintings: each aircraft or boat, the freighter, and a strip
    // the traffic is painted into. For each, its picture and where it is (see `reflect`).
    private var mirrors: [(picture: SKUniform, place: SKUniform)] = []
    private var trafficStrip: SKMutableTexture?, trafficShown: [Int] = []
    private var skyline: [Building] = []
    private var parks: [(x: Int, width: Int)] = []
    /// The stars over the skyline: Night Sky's catalogue (the Yale Bright Star Catalogue) to magnitude 4.
    nonisolated private static let brightStars = NightSky.catalogue.filter { $0.magnitude < 4.5 }
    private var clouds: [Cloud] = []
    /// Each cloud's picture as last painted, and how fast it drifts, for the tests.
    var cloudLooks: [(picture: CGImage?, speed: Float)] { clouds.map { ($0.node.texture?.cgImage(), $0.speed) } }
    private var cars: [Car] = []
    private var carLooks: [(day: SKTexture, night: SKTexture, length: Int, height: Int)] = []
    private var carPictures: [(day: Pixels, night: Pixels)] = [] // the same, as pixels, for the water to mirror
    private var carPace: Float = 1, carGap: Float = 36 // far-off traffic crawls, and runs closer together
    private var walkers: [Walker] = [] // the Waterfront's people on the far pavement
    private var walkerLooks: [[SKTexture]] = [] // each walker's two steps, painted in the light at every repaint
    var walkersOut: Int { walkers.filter { !$0.node.isHidden }.count } // for the tests
    var carsOut: Int { cars.filter { !$0.node.isHidden }.count }       // likewise, as are the next three
    var columns: Int { w }
    /// The height of the tallest building standing in these columns of the canvas, 0 if none does.
    func tallest(in columns: ClosedRange<Int>) -> Int {
        skyline.filter { $0.x <= columns.upperBound && $0.x + $0.width > columns.lowerBound }.map(\.height).max() ?? 0
    }
    /// How strong the Sun's or the Moon's light on the water is, 0 to 1: none where there is no water.
    var lightOnWater: Float { glitter.first?.vectorFloat4Value.y ?? 0 }
    private var plane = SKSpriteNode()
    private var planeLights = SKNode()
    private var beacon = SKNode()
    // Light on the waterfront's walls: what the sky gives every wall, and what the Sun or Moon adds to one facing it.
    private var ambient = RGB.one, keyFront = RGB.zero, keyLeft = RGB.zero, keyRight = RGB.zero, keyTop = RGB.zero
    private var behind = RGB.zero // the horizon's colour at our backs, which glass fronts mirror
    /// Half the compass the Sun crosses today, in degrees either side of `facing`, while we look toward the midday
    /// Sun (`sunArc(sinDeclination:latitude:facing:)`). Nil looking any other way, and where it doesn't rise or set today.
    private var sunArc: Double?
    private var facing = 180.0 // the compass bearing we look along
    private var sunAt = (elevation: 0.0, azimuth: 0.0)
    private var moonKey = (right: RGB.zero, left: RGB.zero, front: RGB.zero, top: RGB.zero)

    private var night: Float = 0 // 0 in daylight … 1 at full dark
    private var hour = 12.0      // local clock, 0–24
    private var clock: TimeInterval = 0
    private var lastUpdate: TimeInterval?
    private var redrawnAt = Date.distantPast // wall clock, so a wallpaper that was paused through sunset catches up on its first frame
    private var nextCar: [TimeInterval] = [0, 0]
    private var nextPlane = TimeInterval.random(in: 3...25)
    private var planeX: Float = 0, planeDirection: Float = 0
    private var ship = SKSpriteNode(), shipX: Float = 0, shipDirection: Float = 0, nextShip = TimeInterval.random(in: 20...90)
    var shipOut: Bool { !ship.isHidden } // for the tests
    // A shooting star: when the one in flight began (or -1), where from and which way; when the next is due, and how
    // long the wait is tonight, shorter on the nights of the year's showers.
    private var meteor = SKSpriteNode(), meteorAt: TimeInterval = -1, meteorFrom = SIMD2<Float>.zero, meteorWay: Float = 1
    private var nextMeteor = TimeInterval.random(in: 20...200), meteorEvery = 240.0
    private(set) var meteors = 0 // how many have fallen, for the tests
    // Hillside Town's lighthouse: its two beams, the pictures of them at each length they show as the lantern turns,
    // and which is up.
    private var beam = SKSpriteNode(), beamLooks: [SKTexture] = [], beamLook = -1
    var beamOut: Bool { !beam.isHidden && beam.texture != nil } // for the tests

    override convenience init(size: CGSize) { self.init(size: size, spaceport: false) }

    init(size: CGSize, spaceport: Bool) {
        self.spaceport = spaceport
        (batteryRate, mainsRate) = spaceport ? (15, 30) : (nil, nil)
        // Points per art pixel: Standard's, and this scene's own, which is finer if Settings says so (`artPixel`).
        let scale = NSScreen.screens.first { $0.frame.size == size }?.backingScaleFactor ?? 2
        let standard = Self.artPixel(height: size.height, fine: false, scale: scale)
        fine = !spaceport && Self.fineWanted
        let pixel = fine ? Self.artPixel(height: size.height, fine: true, scale: scale) : standard
        fit = Float(standard / pixel)
        w = Int((size.width / pixel).rounded(.up))
        h = Int((size.height / pixel).rounded(.up))
        super.init(size: size)
        canvas.setScale(pixel)
        addChild(canvas)
        moveIfDue() // it may have been away, or the app closed, for longer than the wait
        settings = mine.map(\.value)
        layOut()
        redraw()
        run(.repeatForever(.sequence([.wait(forDuration: 5), .run { [weak self] in self?.moveIfDue() }])))
        NotificationCenter.default.addObserver(self, selector: #selector(settingsChanged),
                                               name: UserDefaults.didChangeNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(weatherReported), name: LiveWeather.changed, object: nil)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    override func didMove(to view: SKView) {
        Location.shared.start()
        run(.repeatForever(.sequence([.run { [weak self] in self?.askTheWind() }, .wait(forDuration: 900)])))
    }

    /// Fetches the weather, for the wind, while the Airport is showing and Settings has it follow the real wind, and
    /// in any city while Settings has it follow the weather. It's the one request every weather wallpaper shares.
    private func askTheWind() {
        if (city == .airport && knob(.wind) > 0.5) || Int(knob(.weather)) == 1 { LiveWeather.shared.poll() }
    }

    /// Repaints when one of its own settings changes (the notification comes for every wallpaper's).
    @objc private func settingsChanged() {
        let picked = mine.map(\.value), resized = !spaceport && Self.fineWanted != fine // another pixel size needs another canvas
        guard picked != settings || resized, !retired else { return }
        let moved = !spaceport && picked[K.view.rawValue] != settings[K.view.rawValue]
        // Picking a city by hand, or changing whether and how often it moves, starts the wait over.
        let restart = !spaceport && [K.view, .shuffle, .shuffleMinutes].contains { picked[$0.rawValue] != settings[$0.rawValue] }
        settings = picked
        if restart, !Self.easing { UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.movedKey) }
        if moved || resized, let view { // another city: dissolve into a new scene of it with both still running, never a cut
            let fade = SKTransition.crossFade(withDuration: Self.easing ? 4 : 0.8)
            fade.pausesIncomingScene = false
            fade.pausesOutgoingScene = false
            let next = PixelCity(size: size)
            next.scaleMode = scaleMode
            retired = true
            return view.presentScene(next, transition: fade)
        }
        if moved { layOut() } // no view to fade in: the render tests
        if view != nil { askTheWind() } // in case that has just been switched on
        redraw()
    }

    /// Moves to another city if Settings has that on and the wait is up. Checked every few seconds, and when the
    /// scene is built: if Pixel City has been off the desktop for longer than the wait, it comes back as a new city.
    private func moveIfDue() {
        guard !spaceport, knob(.shuffle) > 0.5, !retired else { return }
        let now = Date().timeIntervalSince1970
        guard let moved = UserDefaults.standard.object(forKey: Self.movedKey) as? Double else {
            return UserDefaults.standard.set(now, forKey: Self.movedKey) // just switched on: the wait starts here
        }
        if now - moved >= knob(.shuffleMinutes).rounded() * 60 { moveOn() }
    }

    /// Moves to another city, picked at random. It saves the pick as Settings would, so every display's copy of the
    /// scene follows it and the City menu shows where we are.
    func moveOn() {
        guard !retired, !spaceport else { return }
        Self.easing = true
        defer { Self.easing = false }
        UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.movedKey)
        let others = City.menu.filter { $0.rawValue != Int(knob(.view)) } // any but the one saved, which a new scene hasn't laid out yet
        UserDefaults.standard.set(Double(others.randomElement()!.rawValue), forKey: Self.knobs[K.view.rawValue].key)
    }

    /// The compass bearing we look along: toward the midday Sun, where the Sun and Moon cross the sky, unless Settings
    /// picks one. That's south from north of the tropics and north from south of them; between them it's whichever
    /// side the Sun passes on today. Looking the other way puts the Sun at our backs, so it lights the buildings' fronts.
    private func heading(_ latitude: Double) -> Double {
        let pick = Int(knob(.looking))
        guard pick == 0 else { return Double(pick - 1) * 45 }
        return latitude >= Sky.raDec(Sky.sun(Sky.julianDate(now))).dec ? 180 : 0
    }

    /// How far across the screen the Sun lands when it is `dx` degrees right of `facing`, as a share of the width from
    /// the middle. The screen takes in 260 degrees of compass, and the Moon, the stars and the planets are spread
    /// evenly across it (`place`). Looking toward the midday Sun, the Sun's own path is framed: it comes up 12% in from
    /// one edge and goes down 12% in from the other all year, where the Waterfront keeps its skyline open. Spread
    /// evenly, its winter arc of 120 degrees rose and set behind downtown and hid there most of the afternoon, and
    /// its summer one of 240 ran edge to edge. Only the Sun, and the colours it gives the horizon: framing the night
    /// sky as well squeezed half of a winter's stars into the outer eighths of the screen.
    static func across(_ dx: Double, arc: Double?) -> Double {
        guard let arc else { return dx / 260 }
        let a = abs(dx)
        return (dx < 0 ? -1 : 1) * (a <= arc ? 0.38 * a / arc : 0.38 + 0.12 * (a - arc) / (130 - arc))
    }

    /// The other way round: how many degrees right of `facing` the column this far from the middle looks, for the
    /// Sun's light on the horizon.
    static func bearing(_ u: Double, arc: Double?) -> Double {
        guard let arc else { return u * 260 }
        let a = abs(u)
        return (u < 0 ? -1 : 1) * (a <= 0.38 ? a / 0.38 * arc : arc + (a - 0.38) / 0.12 * (130 - arc))
    }

    /// Half the compass the Sun crosses in a day, in degrees either side of the way we look, for `across`: from where
    /// it rises to where it sets, given the sine of its declination. At the horizon the cosine of its azimuth is that
    /// over the cosine of the latitude. Nil where it doesn't rise or set today; held between 55 and 120 degrees, so a
    /// polar winter's sliver of an arc isn't stretched across the whole screen.
    static func sunArc(sinDeclination: Double, latitude: Double, facing: Double) -> Double? {
        let rising = sinDeclination / cos(latitude * .pi / 180)
        guard abs(rising) < 1 else { return nil }
        return min(max(abs((acos(rising) * 180 / .pi - facing + 540).truncatingRemainder(dividingBy: 360) - 180), 55), 120)
    }

    /// Now, or today at the preview hour while previewing.
    private var now: Date {
        if knob(.previewDay) > 0.5 { return previewed }
        guard knob(.previewTime) > 0.5 else { return Date() }
        return Calendar.current.startOfDay(for: Date()).addingTimeInterval(knob(.previewHour) * 3600)
    }

    // MARK: - Pixel size

    /// Points to an art pixel on a screen this many points tall. Standard is the rule the city has always had: 240
    /// rows of art pixels to the screen's height, to the nearest whole point, so 4 points on a 982-point screen and
    /// 5 on a 16-inch MacBook Pro's 1117. Fine is three quarters of that, a third more rows on the same screen, to
    /// the nearest whole pixel of a display with `scale` pixels to the point and the finer of two as near: 3 points
    /// where Standard is 4, 3.5 where it is 5 on a Retina display (4 on one that isn't) and 4.5 where it is 6. So Fine
    /// is finer by a quarter to a half on any display. Never under 2 points: where Standard is 2, on a screen under
    /// 600 points tall, Fine is Standard.
    nonisolated static func artPixel(height: CGFloat, fine: Bool, scale: CGFloat) -> CGFloat {
        let standard = max(2, (height / 240).rounded())
        return fine ? max(2, (standard * 0.75 * scale - 0.5).rounded(.up) / scale) : standard
    }

    /// Whether Settings has Pixel City at Fine (`city.pixels`). Pixel Spaceport never is.
    private static var fineWanted: Bool {
        (offersUnfinished || !unfinished.contains(.pixels)) && (cityKnobs.first { $0.0 == .pixels }?.1.value ?? 0) > 0.5
    }
    /// The rows Settings lists while `unfinished` isn't set, whatever it is at this moment, for the tests: `knobs` is
    /// made once, from how it was set when something first asked.
    nonisolated static var shipped: [Knob] { cityKnobs.filter { !unfinished.contains($0.0) }.map(\.1) }
    /// The pixel size this scene was built at, which it keeps for good: another needs a canvas of another size.
    private let fine: Bool
    /// How many of this scene's art pixels make one of Standard's on the same screen: 1 at Standard, 4/3 at Fine on
    /// most screens. The city is laid out and moves in art pixels whatever their size, so at Fine it is a wider one
    /// seen from farther off; the sky is the same sky, so what is in it (the Sun and its glow, the Moon, the clouds
    /// and their drift, the far shore's hills) is scaled by this to keep its size on the screen. What is counted
    /// along a road or over the ground (the pools of cars, the walkers, Foothills' fields and houses, the Overlook's
    /// lamps) grows by it too, to stay as thick on a bigger canvas; and the ring the Overlook's pigeons wheel on, a
    /// share of the canvas's width, is divided by it, so they go no faster in art pixels than the frame rate allows.
    private let fit: Float
    /// A length in Standard's art pixels, in this scene's.
    private func fitted(_ pixels: Int) -> Int { Int((Float(pixels) * fit).rounded()) }
    var rows: Int { h } // for the tests, as `columns` is
    /// The span a row of clouds wraps round: the canvas and a cloud's width to spare at either end.
    private var cloudSpan: Int { w + fitted(140) }
    /// Hillside Town's terraces, 10 rows apart: thirteen, which reach the top of a hill half of Standard's canvas
    /// tall, and at Fine as many as reach the top of its taller one, where thirteen stopped under a bald hilltop.
    private var terraces: Int { fit > 1 ? h / 20 + 1 : 13 }
    /// The Overlook's bands of roofs, with one more between each pair at Fine, halfway between the two in where it
    /// stands and in the size of its buildings: bands are placed by the canvas's height and their buildings sized
    /// in art pixels, so on a taller canvas five of them stood in rows on bare street. The nearest keeps its feet
    /// behind our own parapet, which is 15 rows at any size.
    private func closer(_ bands: [(Float, ClosedRange<Int>, ClosedRange<Int>)]) -> [(Float, ClosedRange<Int>, ClosedRange<Int>)] {
        guard fit > 1 else { return bands }
        func between(_ a: ClosedRange<Int>, _ b: ClosedRange<Int>) -> ClosedRange<Int> { (a.lowerBound + b.lowerBound) / 2...(a.upperBound + b.upperBound) / 2 }
        var all = [bands[0]] + zip(bands, bands.dropFirst()).flatMap { a, b in [((a.0 + b.0) / 2, between(a.1, b.1), between(a.2, b.2)), b] }
        all[all.count - 1].0 = min(all[all.count - 1].0, 13.5 / Float(h))
        return all
    }
    /// How many buildings are laid out, and the highest row any of them stands on, for the tests.
    var plots: (count: Int, highest: Int) { (skyline.count, skyline.map { $0.base ?? ground }.max() ?? ground) }

    /// The sky and the city in front of it as last painted, for the tests.
    var paintings: [CGImage?] { [sky.texture?.cgImage(), backdrop.texture?.cgImage()] }

    // MARK: - Layout (once)

    /// Generates everything that never changes: skyline, stars, cloud shapes, the car pool, antenna and plane.
    /// Run again when Settings picks another city.
    private func layOut() {
        canvas.removeAllChildren()
        (skyline, parks, clouds, cars, walkers, walkerLooks) = ([], [], [], [], [], [])
        (plane, planeLights, beacon, mirrored, waterTints, mirrors, glitter) = (SKSpriteNode(), SKNode(), SKNode(), [], [], [], [])
        (trafficStrip, trafficShown, launchTexture, plume, boosters, pelicans) = (nil, [], nil, [], [], [])
        (nextCar, planeDirection, shipDirection, ship) = ([clock, clock], 0, 0, SKSpriteNode())
        (meteor, meteorAt, beam, beamLooks, beamLook) = (SKSpriteNode(), -1, SKSpriteNode(), [], -1)
        (falling, wetCars, cloudRanks, cloudsOut, dryRate) = ([nil, nil], [], [], [], nil) // the weather's, which went with the canvas
        city = spaceport ? .spaceport : City.menu.first { $0.rawValue == Int(knob(.view)) } ?? .waterfront
        if !spaceport { (batteryRate, mainsRate) = [.foothills, .bridge, .hillside].contains(city) ? (15, 30) : (city == .overlook ? 20 : nil, 60) }
        waterRows = city == .waterfront ? Int(Float(h) * 0.21) : 0
        switch city {
        case .waterfront: ground = waterRows + quay + 26
        case .foothills: ground = Int(Float(h) * 0.27)
        case .bridge:
            ground = Int(Float(h) * 0.32) // the far shore: the bay fills everything below it
            waterRows = ground
        case .hillside:
            ground = Int(Float(h) * 0.26) // the sea's horizon, out past the harbour
            waterRows = ground
        case .overlook: ground = Int(Float(h) * 0.54) // the far skyline's feet: rooftops fill everything below
        case .airport:
            waterRows = Int(Float(h) * 0.215) // a bay, with the airfield along its far shore
            ground = waterRows + 25           // the far skyline's feet, behind the terminal
        case .spaceport:
            waterRows = Int(Float(h) * 0.235) // a lagoon between us and the pads, deep enough to mirror a lift-off
            ground = waterRows + 3            // a low shore of scrub
        }
        crest = Array(repeating: ground, count: w)
        (ridges, downtown, farHaze, slope, boats, steam, flock, towerLights, flights) = ([], 0.5, 1, [], [], [], [], [], [])
        for (node, z) in [(sky, 0.0), (backdrop, 2)] {
            node.anchorPoint = .zero
            node.size = CGSize(width: w, height: h)
            node.zPosition = z
            canvas.addChild(node)
        }
        var rng = SeededRandom(state: 2026)
        let tower: (x: Int, y: Int)
        switch city {
        case .waterfront: tower = layOutWaterfront(&rng)
        case .foothills: tower = layOutFoothills(&rng)
        case .bridge: tower = layOutBridge(&rng)
        case .hillside: tower = layOutHillside(&rng)
        case .overlook: tower = layOutOverlook(&rng)
        case .airport: tower = layOutAirport(&rng)
        case .spaceport: tower = layOutSpaceport(&rng)
        }
        skyBase = crest.min() ?? ground
        beacon.position = CGPoint(x: CGFloat(tower.x) + 0.5, y: CGFloat(tower.y) + 0.5) // its lamp on that pixel, not astride four
        // A red aircraft light on a mast; on Hillside Town's lighthouse a white flash; on the Airport's tower the
        // beacon of a civil airfield, white and green by turns, 27 flashes a minute.
        let white = NSColor(red: 1, green: 0.96, blue: 0.8, alpha: 1), red = NSColor(red: 1, green: 0.25, blue: 0.2, alpha: 1)
        let flashes = city == .airport ? [white, NSColor(red: 0.3, green: 1, blue: 0.5, alpha: 1)] : [city == .hillside ? white : red]
        let (halo, lamp) = (SKSpriteNode(color: .clear, size: CGSize(width: 3, height: 3)), SKSpriteNode(color: .clear, size: CGSize(width: 1, height: 1)))
        beacon.addChild(halo)
        beacon.addChild(lamp)
        beacon.zPosition = city == .spaceport ? 4.4 : 5 // behind the Spaceport's smoke, which hides the tower it stands on
        if city == .hillside { // the lighthouse's lantern turns: `update` flashes it as each beam swings past us
            (halo.color, lamp.color) = (white.withAlphaComponent(0.3), white)
        } else {
            beacon.run(.repeatForever(.sequence(flashes.flatMap { flash in
                [.run { (halo.color, lamp.color) = (flash.withAlphaComponent(0.3), flash) }, .fadeAlpha(to: 1, duration: 0), .wait(forDuration: 0.25),
                 .fadeAlpha(to: 0.15, duration: 0), .wait(forDuration: flashes.count > 1 ? 1.95 : 1.25)]
            })))
        }
        canvas.addChild(beacon)

        // A shooting star now and then after dark: a streak twelve pixels long that falls two along for each one down,
        // its head at the lower end, behind the clouds.
        var streak = Pixels(12, 6)
        for i in 0..<6 { streak.fill(i * 2, 5 - i, 2, 1, rgb(255, 250, 236), [0.12, 0.2, 0.32, 0.5, 0.75, 1][i]) }
        meteor.texture = streak.texture()
        meteor.size = CGSize(width: 12, height: 6)
        meteor.anchorPoint = CGPoint(x: 1, y: 0) // its head
        meteor.zPosition = 0.5
        meteor.isHidden = true
        canvas.addChild(meteor)

        // Three rows of cloud, far to near: small flat ones low over the horizon, middling ones, and two big heaps
        // high up, each row drifting faster than the one behind it, so they slide past each other. A row keeps its
        // spacing, since all of it wraps round the same span. Their own draws, so nothing else laid out moves them.
        var weather = SeededRandom(state: 7 + UInt64(city.rawValue))
        let room = Float(h - skyBase)
        for (count, wide, tall, low, high, pace) in [(6, 18...40, 4...7, 0.06, 0.2, 0.2), (3, 50...75, 16...24, 0.3, 0.46, 0.5),
                                                     (2, 90...130, 30...40, 0.5, 0.66, 1.0)] as [(Int, ClosedRange<Int>, ClosedRange<Int>, Float, Float, Float)] {
            let start = Float.random(in: 0..<Float(cloudSpan), using: &weather), speed = pace * .random(in: 0.85...1.15, using: &weather) * fit
            for i in 0..<count {
                let (width, height) = (fitted(Int.random(in: wide, using: &weather)), fitted(Int.random(in: tall, using: &weather)))
                let x = (start + (Float(i) + .random(in: -0.15...0.15, using: &weather)) * Float(cloudSpan) / Float(count))
                let cloud = Cloud(width: width, height: height, density: cloudField(width, height, &weather),
                                  x: x.truncatingRemainder(dividingBy: Float(cloudSpan)) - Float(fitted(70)), speed: speed)
                cloud.node.anchorPoint = CGPoint(x: 0.5, y: 0)
                cloud.node.size = CGSize(width: width, height: height)
                cloud.node.position.y = CGFloat(min(skyBase + Int(room * .random(in: low...high, using: &weather)), h - height - 3))
                cloud.node.zPosition = 1 + CGFloat(pace) / 100 // nearer rows in front
                canvas.addChild(cloud.node)
                clouds.append(cloud)
            }
        }

        let paints = [rgb(196, 58, 52), rgb(58, 98, 186), rgb(222, 222, 216), rgb(236, 188, 48),
                      rgb(66, 138, 88), rgb(40, 40, 48), rgb(160, 166, 172)]
        let far = city != .waterfront && city != .hillside // traffic seen from miles off: a dash of paint, and at night just its lights
        carPictures = far ? paints.map { speck(2, body: $0) } + [speck(4, body: rgb(226, 226, 218))]
                          : paints.flatMap { paint in [sedan, hatchback, van, pickup].map { vehicle($0, body: paint) } } + [vehicle(bus, body: rgb(228, 150, 40))]
        carLooks = carPictures.map { ($0.day.texture(), $0.night.texture(), $0.day.w, $0.day.h) }
        (carPace, carGap) = far ? (0.35, 7) : (1, 36)
        let lanes = city == .bridge ? [deck + 1, deck + 2] : city == .overlook ? [ground + 6, ground + 7]
            : city == .airport ? [apron + 2, apron + 3] // the service road along the terminal, behind the stands
            : far ? [ground - 16, ground - 14] : [streetBase + 5, streetBase + 13]
        for lane in 0...1 {
            // The town's lanes are too steep for traffic, and an apron has a few vans and tugs, not a road's worth.
            for _ in 0..<fitted(city == .hillside || city == .spaceport ? 0 : city == .airport ? 3 : far ? 14 : 8) {
                let node = SKSpriteNode()
                node.anchorPoint = CGPoint(x: 0.5, y: 0)
                node.position.y = CGFloat(lanes[lane])
                node.zPosition = lane == 0 ? 4 : 3
                node.xScale = lane == 0 ? 1 : -1
                node.isHidden = true
                let beam = SKSpriteNode(texture: headlightBeam)
                beam.anchorPoint = CGPoint(x: 0, y: 0)
                beam.size = CGSize(width: 14, height: 4)
                beam.blendMode = .add // light on the road, not a grey shape in the air
                beam.zPosition = -0.5 // under the car ahead
                beam.isHidden = far
                node.addChild(beam)
                canvas.addChild(node)
                cars.append(Car(node: node, beam: beam, lane: lane))
            }
            // Start with a little traffic already on the road.
            for x in [Float(w) * 0.2, Float(w) * 0.65] where !cars.isEmpty { spawnCar(lane: lane, at: x + Float.random(in: -20...20)) }
        }

        if city == .waterfront { // people on the far pavement, between the kerb and the shop fronts
            for i in 0..<fitted(10) {
                let node = SKSpriteNode()
                node.anchorPoint = CGPoint(x: 0.5, y: 0)
                node.size = CGSize(width: 2, height: 7) // a head taller than the cars' roofs
                node.position.y = CGFloat(streetBase + (i % 2 == 0 ? 22 : 24))
                node.zPosition = i % 2 == 0 ? 2.8 : 2.7 // the row nearer the kerb in front
                node.isHidden = true
                canvas.addChild(node)
                walkers.append(Walker(node: node))
            }
        }

        plane.texture = art(["#...........",
                             "##..........",
                             "############",
                             "....###....."], ["#": rgb(222, 224, 230)])
        plane.size = CGSize(width: 12, height: 4)
        plane.anchorPoint = CGPoint(x: 0.5, y: 0)
        plane.zPosition = 1.5
        plane.isHidden = true
        for (x, y, colour, delay) in [(1, 0, NSColor.red, 0.0), (-6, 3, NSColor.white, 0.5)] {
            let light = SKSpriteNode(color: colour, size: CGSize(width: 1, height: 1))
            light.position = CGPoint(x: CGFloat(x) + 0.5, y: CGFloat(y) + 0.5)
            light.run(.sequence([.wait(forDuration: delay), .repeatForever(.sequence([
                .fadeAlpha(to: 1, duration: 0), .wait(forDuration: 0.12), .fadeAlpha(to: 0, duration: 0), .wait(forDuration: 1.1),
            ]))]))
            planeLights.addChild(light)
        }
        plane.addChild(planeLights)
        canvas.addChild(plane)
        if waterRows > 0 { addWater() }
        if city == .airport { for flight in flights { canvas.addChild(flight.node) } } // in front of the water
        if city == .spaceport { for node in [launchLayer, countdown, visitor, stars, crowd] + pelicans + glows + glitters { canvas.addChild(node) } }
        if city == .bridge {
            steelwork.anchorPoint = .zero
            steelwork.size = CGSize(width: w, height: towerTop + 8 - footings)
            steelwork.position.y = CGFloat(footings)
            steelwork.zPosition = 2.6 // over the water it stands in
            canvas.addChild(steelwork)
        }
        if city == .bridge || city == .waterfront {
            // A freighter crosses the bay in front of the bridge now and then, and a ferry the Waterfront's water, in
            // front of the city's image and clear of the Dock.
            let rows = city == .bridge ? freighter : ferry
            ship.anchorPoint = CGPoint(x: 0.5, y: 0)
            ship.size = CGSize(width: rows[0].count, height: rows.count)
            ship.position.y = CGFloat(city == .bridge ? ground - 36 : waterRows - 19)
            ship.zPosition = 3
            ship.isHidden = true
            canvas.addChild(ship)
        }
    }

    /// The Waterfront city: a downtown that peaks in the middle and low flanks with gaps in them, where the Sun and
    /// Moon rise and set in view. Three rows deep: windowless towers in the haze, a far row, and a near row of four
    /// kinds of building, with a park here and there. Returns the top of the landmark's spire, for the beacon.
    private func layOutWaterfront(_ rng: inout SeededRandom) -> (x: Int, y: Int) {
        rng = SeededRandom(state: 2030) // picked from a handful for its skyline, and for parks where the Sun sets
        let room = Float(h - ground) // the sky above the street: heights are shares of it
        func downtown(_ x: Int) -> Float { 1 - smoothstep(0.12, 0.3, abs(Float(x) / Float(w) - 0.5)) }
        let colours: [Kind: [RGB]] = [
            .deco: [rgb(184, 170, 148), rgb(160, 152, 144), rgb(196, 178, 146), rgb(146, 148, 158)],
            .glass: [rgb(96, 150, 176), rgb(92, 128, 184), rgb(118, 160, 156)],
            .brick: [rgb(156, 88, 70), rgb(130, 94, 80), rgb(176, 126, 90), rgb(116, 82, 86), rgb(164, 144, 114)],
            .slab: [rgb(184, 180, 170), rgb(164, 168, 176), rgb(196, 184, 162)],
        ]

        var x = 0
        while x < w { // towers too far off to show windows, behind downtown only
            let d = downtown(x)
            if d > 0.15 {
                skyline.append(Building(x: x, width: Int.random(in: 8...14, using: &rng),
                                        height: Int(room * (0.2 + 0.42 * d * Float.random(in: 0.6...1, using: &rng))),
                                        colour: rgb(150, 156, 170), far: true, floor: 3, pitch: 2,
                                        roof: [Roof.plain, .plain, .setback, .antenna].randomElement(using: &rng)!,
                                        seed: rng.next(), kind: .haze))
            }
            x += Int.random(in: 9...16, using: &rng)
        }

        x = -5
        while x < w {
            let width = Int.random(in: 12...24, using: &rng), d = downtown(x + width / 2)
            if d < 0.3, Float.random(in: 0..<1, using: &rng) < 0.5 { // open sky on the flanks
                x += Int.random(in: 10...22, using: &rng)
                continue
            }
            let kind = [Kind.deco, .glass, .slab, .slab].randomElement(using: &rng)!
            let height = room * (mix(0.14, 0.34, d) + Float.random(in: 0..<1, using: &rng) * mix(0.12, 0.24, d))
            skyline.append(Building(x: x, width: width, height: Int(height), colour: colours[kind]!.randomElement(using: &rng)!,
                                    far: true, floor: 3, pitch: 2, roof: Roof.allCases.dropLast().randomElement(using: &rng)!,
                                    seed: rng.next(), kind: kind))
            x += width + [0, 0, 3, 4].randomElement(using: &rng)! // touching or a real gap: a 1-pixel one reads as a glitch
        }

        x = -3
        while x < w {
            let d = downtown(x + 12)
            if d < 0.3, Float.random(in: 0..<1, using: &rng) < 0.4 {
                let width = Int.random(in: 11...18, using: &rng)
                parks.append((x, width))
                x += width
                continue
            }
            let kind = (d > 0.6 ? [Kind.deco, .glass, .glass, .slab] : d > 0.2 ? [.slab, .brick, .deco, .glass]
                        : [.brick, .brick, .brick, .slab]).randomElement(using: &rng)!
            let width = kind == .brick ? Int.random(in: 16...24, using: &rng) : Int.random(in: 20...30, using: &rng)
            var height = room * (mix(0.12, 0.26, d) + Float.random(in: 0..<1, using: &rng) * mix(0.07, 0.28, d))
            if kind == .brick { height = min(height, room * 0.2) } // walk-ups stay low
            skyline.append(Building(x: x, width: width, height: max(Int(height), 16), colour: colours[kind]!.randomElement(using: &rng)!,
                                    far: false, floor: kind == .brick ? 6 : kind == .slab ? 5 : 4, pitch: kind == .brick ? 5 : 3,
                                    roof: Roof.allCases.dropLast().randomElement(using: &rng)!, seed: rng.next(), kind: kind))
            x += width + [0, 0, 0, 3].randomElement(using: &rng)!
        }

        // The skyline stays open where the Sun rises and sets, 12% in from either edge all year (`across`), and for
        // the tenth of the screen it crosses in its lowest ten degrees: parks in the near row and nothing standing
        // behind them in the far one, so it comes up and goes down over the trees and the far shore.
        for gap in [w * 10 / 100...w * 19 / 100, w * 81 / 100...w * 90 / 100] {
            for b in skyline where b.x <= gap.upperBound && b.x + b.width > gap.lowerBound && !b.far { parks.append((b.x, b.width)) }
            skyline.removeAll { $0.x <= gap.upperBound && $0.x + $0.width > gap.lowerBound }
        }

        // The landmark: a stone tower right of centre, well above the rest, with the beacon on its spire.
        let middle = skyline.indices.filter { !skyline[$0].far && abs(skyline[$0].x - w * 11 / 20) < 36 }
        let landmark = middle.max { skyline[$0].width < skyline[$1].width } ?? skyline.count - 1
        skyline[landmark].kind = .deco
        skyline[landmark].colour = colours[.deco]![0]
        (skyline[landmark].floor, skyline[landmark].pitch) = (4, 3)
        skyline[landmark].height = Int(room * 0.66)
        skyline[landmark].roof = .antenna
        let tower = skyline[landmark]
        return (tower.x + tower.width / 2, ground + tower.height + 18)
    }

    /// The Foothills city: three mountain ridges, and under them a far-off band of buildings with a small downtown
    /// left of centre. Returns the top of the landmark's mast, for the beacon.
    private func layOutFoothills(_ rng: inout SeededRandom) -> (x: Int, y: Int) {
        rng = SeededRandom(state: 2041)
        let room = Float(h - ground)
        (downtown, farHaze) = (0.36, 0.45)

        /// A jagged line `relief` tall standing on `base` (shares of the sky above the ground): octaves of noise, the
        /// first two folded so the peaks come to points.
        func ridge(base: Float, relief: Float, period: Int) -> [Float] {
            var line = [Float](repeating: base * room, count: w)
            var (span, gain) = (period, relief * room)
            for octave in 0..<5 {
                let knots = (0...w / span + 1).map { _ in Float.random(in: 0...1, using: &rng) }
                for x in 0..<w {
                    let v = knots[x / span] + (knots[x / span + 1] - knots[x / span]) * Float(x % span) / Float(span)
                    line[x] += gain * (octave < 2 ? 1 - abs(2 * v - 1) : v - 0.5)
                }
                (span, gain) = (max(2, span / 2), gain * 0.5)
            }
            return line
        }
        ridges = [ridge(base: 0.36, relief: 0.22, period: 110), ridge(base: 0.22, relief: 0.17, period: 80),
                  ridge(base: 0.07, relief: 0.12, period: 64)]
        for x in 0..<w { crest[x] = ground + Int(ridges.map { $0[x] }.max()!) }

        return layOutBand(&rng, spread: 0.2, tallest: 0.3, suburbs: true)
    }

    /// A far-off band of the Waterfront's far-row buildings, with windowless towers behind: a downtown `spread` either
    /// side of `downtown`, its landmark `tallest` of the sky above the ground, and low buildings with open ground
    /// across the rest if there are `suburbs`. Returns the top of the landmark's mast.
    private func layOutBand(_ rng: inout SeededRandom, spread: Float, tallest: Float, suburbs: Bool) -> (x: Int, y: Int) {
        let room = Float(h - ground)
        func centre(_ x: Int) -> Float { 1 - smoothstep(0.03, spread, abs(Float(x) / Float(w) - downtown)) }
        var x = 0
        while x < w { // windowless towers behind downtown
            let d = centre(x)
            if d > 0.2 {
                skyline.append(Building(x: x, width: Int.random(in: 6...10, using: &rng),
                                        height: Int(room * 0.27 * d * Float.random(in: 0.5...1, using: &rng)),
                                        colour: rgb(150, 156, 170), far: true, floor: 3, pitch: 2,
                                        roof: [Roof.plain, .plain, .antenna].randomElement(using: &rng)!, seed: rng.next(), kind: .haze))
            }
            x += Int.random(in: 7...12, using: &rng)
        }
        let colours: [Kind: [RGB]] = [
            .deco: [rgb(190, 176, 152), rgb(168, 160, 150)], .glass: [rgb(96, 150, 176), rgb(92, 128, 184), rgb(118, 160, 156)],
            .slab: [rgb(188, 184, 172), rgb(170, 172, 178), rgb(198, 184, 160), rgb(170, 132, 112)],
        ]
        x = -3
        while x < w {
            let width = Int.random(in: 8...16, using: &rng), d = centre(x + width / 2)
            if !suburbs, d <= 0 { // nothing but hills beyond the town
                x += width
                continue
            }
            if d < 0.15, Float.random(in: 0..<1, using: &rng) < 0.45 { // open ground between the suburbs
                x += Int.random(in: 6...16, using: &rng)
                continue
            }
            let kind = (d > 0.5 ? [Kind.deco, .glass, .glass, .slab] : [.slab, .slab, .glass]).randomElement(using: &rng)!
            let height = room * (mix(0.03, 0.1, d) + Float.random(in: 0..<1, using: &rng) * mix(0.03, 0.17, d))
            skyline.append(Building(x: x, width: width, height: max(Int(height), 5), colour: colours[kind]!.randomElement(using: &rng)!,
                                    far: true, floor: 3, pitch: 2, roof: Roof.allCases.dropLast().randomElement(using: &rng)!,
                                    seed: rng.next(), kind: kind))
            x += width + [0, 0, 3].randomElement(using: &rng)!
        }
        let landmark = skyline.indices.filter { skyline[$0].kind != .haze }.max { skyline[$0].height < skyline[$1].height }!
        skyline[landmark].kind = .deco
        skyline[landmark].colour = colours[.deco]![0]
        skyline[landmark].height = Int(room * tallest)
        skyline[landmark].roof = .antenna
        let tower = skyline[landmark]
        return (tower.x + tower.width / 2, ground + tower.height + 18)
    }

    /// The Long Bridge: a bay with a suspension bridge across it, hills on the far shore rising to a headland on
    /// the right, and a small city at their left end. Returns the top of the left tower, for the beacon.
    private func layOutBridge(_ rng: inout SeededRandom) -> (x: Int, y: Int) {
        rng = SeededRandom(state: 2052)
        (downtown, farHaze) = (0.13, 0.7)
        for x in 0..<w { crest[x] = ground + hill(x) }
        _ = layOutBand(&rng, spread: 0.16, tallest: 0.26, suburbs: false)
        return (towers[0], towerTop + 4)
    }

    /// Hillside Town: houses terraced up a hill that rises to the left from a harbour, a church at the top, and the
    /// open sea to the right beyond a breakwater. Returns the lighthouse's lantern, for the beacon and its beams.
    private func layOutHillside(_ rng: inout SeededRandom) -> (x: Int, y: Int) {
        rng = SeededRandom(state: 2063)
        downtown = 0.25
        let quayTop = harbour + 4
        slope = (0..<w).map { x in
            let rise = 1 - smoothstep(0.06, 0.66, Float(x) / Float(w))
            return Float(h) * 0.5 * pow(rise, 0.85) + (4 * sin(Float(x) * 0.09) + 2.5 * sin(Float(x) * 0.23 + 1)) * rise
        }
        for x in 0..<w { crest[x] = max(ground, quayTop + Int(slope[x]) + 8) }
        let walls = [rgb(238, 224, 194), rgb(242, 238, 228), rgb(230, 190, 124), rgb(230, 172, 150), rgb(196, 210, 220),
                     rgb(218, 156, 112), rgb(236, 208, 160)]
        for level in stride(from: terraces - 1, through: 0, by: -1) { // the highest terrace first, so nearer houses overlap those behind
            let lift = 1 + level * 10
            var x = Int.random(in: -6...0, using: &rng)
            while x < w, slope[max(x, 0)] > max(Float(lift) - 2, 0.5) { // while the hill stands this high here
                let width = Int.random(in: 9...15, using: &rng), base = quayTop + lift + Int.random(in: -1...1, using: &rng)
                guard slope[min(x + width, w - 1)] > max(Float(lift) - 7, 0.5) else { break }
                if Float.random(in: 0..<1, using: &rng) < 0.2 { // a gap in the row, with a cypress in it
                    skyline.append(Building(x: x + 1, width: 3, height: Int.random(in: 9...14, using: &rng), colour: rgb(38, 72, 54), far: false,
                                            floor: 0, pitch: 0, roof: .plain, seed: rng.next(), kind: .cypress, base: base))
                    x += Int.random(in: 4...7, using: &rng)
                    continue
                }
                skyline.append(Building(x: x, width: width, height: Int.random(in: level < 3 ? 11...15 : 8...12, using: &rng),
                                        colour: walls.randomElement(using: &rng)!, far: false, floor: 4, pitch: 4,
                                        roof: [Roof.plain, .plain, .ledge, .setback].randomElement(using: &rng)!, seed: rng.next(),
                                        kind: .house, base: base))
                x += width
            }
        }
        // Fishing boats and a sailing boat or two at their moorings off the quay, each bobbing in its own time.
        let end = slope.firstIndex { $0 <= 0.5 } ?? w
        for i in 0..<6 {
            let node = SKSpriteNode(), rows = i % 3 == 1 ? sailboat : fishingBoat
            node.anchorPoint = CGPoint(x: 0.5, y: 0)
            node.size = CGSize(width: rows[0].count, height: rows.count)
            node.position = CGPoint(x: end * (22 + i * 12) / 100 + Int.random(in: -5...5, using: &rng), y: harbour - 6 - (i % 3) * 3)
            node.xScale = i % 2 == 0 ? 1 : -1
            node.zPosition = 3 + CGFloat(2 - i % 3) * 0.1 // nearer boats in front
            let pause = { SKAction.wait(forDuration: 1.6, withRange: 1.2) }
            node.run(.repeatForever(.sequence([pause(), .moveBy(x: 0, y: 1, duration: 0), pause(), .moveBy(x: 0, y: -1, duration: 0)])))
            canvas.addChild(node)
            boats.append((node, rows, [rgb(232, 232, 224), rgb(60, 110, 150), rgb(170, 60, 52), rgb(50, 120, 100)][i % 4]))
        }
        // The lighthouse's two beams at each length they show as the lantern turns: a shaft of warm light either side
        // of it, one pixel thick and fading in four flat steps, with a fainter pixel above and below along its outer
        // two thirds. Longest when they point across the screen, a stub when one points at us. (A wedge that widened
        // to seven pixels, the first try, read as a grey dumbbell on the lantern.)
        beamLooks = (1...16).map { k in
            let reach = k * 4
            var px = Pixels(reach * 2 + 1, 3)
            for dx in 1...reach {
                let a: Float = [0.42, 0.3, 0.2, 0.1][min(dx * 4 / reach, 3)]
                for x in [reach - dx, reach + dx] {
                    px.plot(x, 1, rgb(255, 238, 176), a)
                    if dx * 3 > reach { for y in [0, 2] { px.plot(x, y, rgb(255, 238, 176), a * 0.35) } }
                }
            }
            return px.texture()
        }
        beam.position = CGPoint(x: CGFloat(w * 84 / 100 + 2) + 0.5, y: CGFloat(quayTop + 25) + 0.5)
        beam.zPosition = 4.9
        beam.blendMode = .add // light in the air, which the stars show through
        beam.isHidden = true
        canvas.addChild(beam)
        return (w * 84 / 100 + 2, quayTop + 25) // the middle of the lantern
    }

    /// The Overlook: a far skyline on the horizon, and below it five bands of buildings seen from above, each a front
    /// wall with its flat roof behind, smaller and closer together the farther off. Returns the top of the far
    /// landmark's mast, for the beacon.
    private func layOutOverlook(_ rng: inout SeededRandom) -> (x: Int, y: Int) {
        rng = SeededRandom(state: 2074)
        downtown = 0.42
        let tower = layOutBand(&rng, spread: 0.3, tallest: 0.44, suburbs: true)
        let walls = [rgb(150, 92, 76), rgb(176, 150, 118), rgb(138, 134, 132), rgb(196, 182, 158), rgb(120, 96, 90), rgb(160, 120, 96)]
        // Each band, far to near: the row it stands on, and the least and greatest width and wall height.
        for (row, widths, heights) in closer([(0.5, 5...9, 3...8), (0.44, 8...14, 6...14), (0.34, 14...24, 10...24), (0.2, 22...36, 16...34),
                                              (0.055, 34...56, 24...48)]) {
            var x = -Int.random(in: 0...widths.lowerBound, using: &rng)
            while x < w {
                let width = Int.random(in: widths, using: &rng)
                skyline.append(Building(x: x, width: width, height: Int.random(in: heights, using: &rng), colour: walls.randomElement(using: &rng)!,
                                        far: widths.upperBound < 30, floor: widths.upperBound < 12 ? 2 : widths.upperBound < 30 ? 3 : 4,
                                        pitch: max(2, width * 2 / 5), roof: .plain, seed: rng.next(), kind: .block,
                                        base: Int(Float(h) * row) + Int.random(in: -2...2, using: &rng)))
                x += width + (Float.random(in: 0..<1, using: &rng) < 0.3 ? max(2, widths.lowerBound / 5) : 0) // a street, now and then
            }
        }
        // Steam: wisps from the two stacks on our own roof and from one on each of three roofs nearby.
        let blocks = skyline.indices.filter { skyline[$0].kind == .block && skyline[$0].pitch >= 9 }
        var stacks = [(w * 31 / 100 + 1, 27), (w * 58 / 100 + 1, 27)]
        for share in [0.18, 0.74, 0.93] as [Float] {
            guard let i = blocks.min(by: { abs(Float(skyline[$0].x) - share * Float(w)) < abs(Float(skyline[$1].x) - share * Float(w)) }) else { continue }
            skyline[i].roof = .antenna // marks a roof with a steaming stack, which `drawBlock` draws
            stacks.append((stack(on: skyline[i]).x, stack(on: skyline[i]).y + 5))
        }
        for (x, y) in stacks {
            // Each puff swells, thins and leans downwind as it climbs, a whole pixel at a time, then starts again.
            for puff in 0..<3 {
                let node = SKSpriteNode()
                node.anchorPoint = CGPoint(x: 0.5, y: 0)
                node.zPosition = 3
                node.isHidden = true
                node.colorBlendFactor = 1
                let frames = puffs.enumerated().flatMap { i, frame in
                    [SKAction.run { [weak node] in // the action is the node's own: held strongly, neither would ever go
                        guard let node else { return }
                        node.texture = frame
                        node.size = frame.size()
                        node.position = CGPoint(x: x + i, y: y + [0, 1, 4, 8, 13][i])
                        node.alpha = [0.55, 0.4, 0.28, 0.17, 0.08][i]
                        node.isHidden = false
                    }, .wait(forDuration: 0.9)]
                }
                node.run(.sequence([.wait(forDuration: Double(puff) * 1.6 + Double(x % 7) * 0.3),
                                    .repeatForever(.sequence(frames + [.run { [weak node] in node?.isHidden = true }, .wait(forDuration: 0.3)]))]))
                canvas.addChild(node)
                steam.append(node)
            }
        }
        // Pigeons: a flock that wheels over the middle roofs by day, each bird beating its wings in its own time.
        let wings = [art(["#.#", ".#."], ["#": .one]), art([".#.", "#.#"], ["#": .one])]
        for _ in 0..<9 {
            let node = SKSpriteNode(texture: wings[0])
            node.size = CGSize(width: 3, height: 2)
            node.zPosition = 3.5
            node.colorBlendFactor = 1
            node.run(.repeatForever(.animate(with: wings, timePerFrame: .random(in: 0.2...0.32))))
            canvas.addChild(node)
            flock.append((node, Float.random(in: 0...0.9, using: &rng),
                          SIMD2(Float.random(in: -9...9, using: &rng), Float.random(in: -4...4, using: &rng))))
        }
        // Red lights on three of the far skyline's taller buildings, each blinking in its own slow time.
        let tall = skyline.indices.filter { skyline[$0].kind != .block && skyline[$0].kind != .haze && skyline[$0].roof != .antenna }
            .sorted { skyline[$0].height > skyline[$1].height }.prefix(3)
        for (n, i) in tall.enumerated() {
            let node = SKSpriteNode(color: NSColor(red: 1, green: 0.25, blue: 0.2, alpha: 1), size: CGSize(width: 1, height: 1))
            node.anchorPoint = .zero
            node.position = CGPoint(x: skyline[i].x + skyline[i].width / 2, y: ground + skyline[i].height)
            node.zPosition = 5
            node.run(.repeatForever(.sequence([.fadeAlpha(to: 1, duration: 0), .wait(forDuration: 1.1),
                                               .fadeAlpha(to: 0, duration: 0), .wait(forDuration: 1.3 + Double(n) * 0.45)])))
            canvas.addChild(node)
            towerLights.append(node)
        }
        return tower
    }

    /// The Airport: an airfield along the far shore of a bay. Nearest the water is the runway, then a taxiway, then
    /// the apron and its stands in front of a low terminal, with the control tower and hangars to its left; the
    /// city it serves is far off on the horizon. Returns the top of the tower, for the beacon.
    private func layOutAirport(_ rng: inout SeededRandom) -> (x: Int, y: Int) {
        rng = SeededRandom(state: 2085)
        (downtown, farHaze) = (0.12, 0.8)
        (runway, taxiway, apron) = (waterRows + 6, waterRows + 14, waterRows + 18)
        stands = [36, 52, 68].map { w * $0 / 100 }
        for x in 0..<w { crest[x] = ground + hill(x) }
        for x in terminal { crest[x] = max(crest[x], apron + 17) } // the Sun sets behind the terminal's roof
        _ = layOutBand(&rng, spread: 0.14, tallest: 0.2, suburbs: true)

        (facing, runwayWay) = (heading(Location.shared.coordinate.latitude), 1)
        runwayWay = windWay
        for i in 0..<4 { // two on their stands, one a few seconds out on the approach, one away
            var f = Flight()
            change(&f)
            (f.way, f.stand, f.berth) = (runwayWay, min(i * 2, 2), i < 2 ? 1 : 0)
            (f.phase, f.x) = i < 2 ? (.parked, Float(stands[i * 2])) : (.away, 0)
            f.until = clock + [.random(in: 25...50), .random(in: 150...260), 4, .random(in: 70...120)][i]
            (f.lamp.texture, f.lamp.size) = (art([".#.", "###", ".#."], ["#": .one]), CGSize(width: 3, height: 3))
            (f.lamp.alpha, f.lamp.blendMode) = (0.4, .add)
            for light in [f.wingtip, f.beacon, f.strobe, f.lamp] { f.node.addChild(light) }
            let flash = { (on: Double, off: Double) in
                SKAction.repeatForever(.sequence([.fadeAlpha(to: 1, duration: 0), .wait(forDuration: on), .fadeAlpha(to: 0, duration: 0), .wait(forDuration: off)]))
            }
            f.beacon.run(.sequence([.wait(forDuration: Double(i) * 0.3), flash(0.12, 1)]))
            f.strobe.run(.sequence([.wait(forDuration: Double(i) * 0.3 + 0.5), flash(0.07, 1.3)]))
            f.node.isHidden = true
            flights.append(f)
        }
        return (controlTower, apron + 4 + 61)
    }

    // The Airport's buildings: the columns the terminal runs between, and the column the control tower stands at.
    private var terminal: Range<Int> { w * 31 / 100..<w * 75 / 100 }
    private var controlTower: Int { w * 26 / 100 }

    /// The live wind's speed along the runway in km/h, from the right when positive, or nil if Settings has the
    /// Airport ignore it or no report has come in. We look along `facing`, so the right is 90° on from that.
    private var windAlong: Float? {
        guard knob(.wind) > 0.5, let report = LiveWeather.shared.latest else { return nil }
        return Float(report.wind * cos((report.windFrom - facing - 90) * .pi / 180))
    }

    /// The way the runway should be in use, 1 for to the right: aircraft land and take off into the wind. It stays
    /// as it is until the wind along the runway reaches 9 km/h, the 5 knots at which a real airport goes by the wind
    /// (FAA AIM 4-3-6), and is to the right when there's no wind to go by.
    private var windWay: Float {
        guard let along = windAlong else { return 1 }
        return abs(along) < 9 ? runwayWay : along > 0 ? 1 : -1
    }

    /// How busy the Airport is: Settings' figure for the day or for the night, easing from one to the other between
    /// 5 and 7 in the morning and from 8 in the evening to midnight. Waits on a stand and away run down at this pace.
    private var flying: Double {
        let day = smoothstep(5, 7, Float(hour)) * (1 - smoothstep(20, 24, Float(hour)))
        return Double(mix(Float(knob(.flightsNight)), Float(knob(.flightsDay)), day))
    }

    /// For the tests: how many aircraft have the runway at this moment.
    var runwayCount: Int { flights.filter(\.onRunway).count }

    /// Where the steaming stack stands on one of the Overlook's roofs.
    private func stack(on b: Building) -> (x: Int, y: Int) {
        (b.x + b.width * 2 / 3, (b.base ?? ground) + b.height + b.pitch / 2)
    }

    /// A puff of steam at five ages: a dab at the vent, then a round cloud that swells as it thins. Round and whole:
    /// at this size a square reads as a stray block, and a puff with holes in it as a symbol.
    private lazy var puffs: [SKTexture] = [
        ["##"],
        [".##.", "####", ".##."],
        [".###.", "#####", "#####", ".###."],
        [".####.", "######", "######", "######", ".####."],
        ["..###..", ".#####.", "#######", "#######", ".#####.", "..###.."],
    ].map { art($0, ["#": .one]) }

    // The Long Bridge's shape: the columns its two towers stand at, the row of its roadway, and the row their tops reach.
    private var towers: [Int] { [w * 22 / 100, w * 78 / 100] }
    private var deck: Int { ground + 14 }
    private var harbour: Int { Int(Float(h) * 0.14) } // the waterline along Hillside Town's quay
    private var towerTop: Int { deck + (h - ground) * 36 / 100 }

    /// The row the bridge's main cable hangs at over this column: a parabola between the towers, and from each a
    /// nearly straight run down to an anchorage beyond the edge of the screen.
    private func cable(_ x: Int) -> Float {
        let (left, right) = (Float(towers[0]), Float(towers[1])), f = Float(x), high = Float(towerTop)
        if f < left { return mix(Float(deck + 1), high, pow(max(0, f + 30) / (left + 30), 1.25)) }
        if f > right { return mix(Float(deck + 1), high, pow(max(0, Float(w) + 30 - f) / (Float(w) + 30 - right), 1.25)) }
        let u = (f - (left + right) / 2) / ((right - left) / 2)
        return Float(deck + 4) + (high - Float(deck + 4)) * u * u
    }

    // Where the water mirrors about: the row what is nearest us stands in it at (the town's quay, short of the far
    // shore), and the rows of quay or sea wall mirrored first, below that. The Long Bridge stands in the bay short
    // of the far shore too, but in a picture of its own, mirrored from the waterline at its `footings`.
    private var mirrorLine: Int { city == .hillside ? harbour : waterRows }
    private var footings: Int { ground - 14 }
    private var wall: Int { city == .waterfront ? quay : city == .airport ? 4 : 0 }

    /// The water along the bottom: a shader that mirrors whatever stands above it (on the Waterfront, the quay and then
    /// the city), row by rippling row, and the things that move in front of that.
    private func addWater() {
        let node = SKSpriteNode(color: .black, size: CGSize(width: w, height: waterRows))
        node.anchorPoint = .zero
        node.zPosition = 2.5
        mirrored = [SKUniform(name: "u_sky", texture: nil), SKUniform(name: "u_city", texture: nil)]
        waterTints = [SKUniform(name: "u_deep", vectorFloat3: .zero), SKUniform(name: "u_glint", vectorFloat3: .zero)]
        glitter = [SKUniform(name: "u_glitter", vectorFloat4: .zero), SKUniform(name: "u_glitterColour", vectorFloat3: .zero),
                   SKUniform(name: "u_discs", vectorFloat4: [-99, -99, -99, -99])]
        // Aircraft or boats first, each at its own place in the list; then the freighter or the ferry, or the layer
        // everything at the Spaceport moves in; then the traffic's strip; last, and so behind them all, the Long Bridge.
        let things = flights.count + boats.count + ([.bridge, .spaceport, .waterfront].contains(city) ? 1 : 0) + (cars.isEmpty ? 0 : 1) + (city == .bridge ? 1 : 0)
        mirrors = (0..<things).map { (SKUniform(name: "u_thing\($0)", texture: nil), SKUniform(name: "u_place\($0)", vectorFloat4: [-999, 0, 1, 1])) }
        if let layer = launchTexture { // it stands on the shore, so it mirrors about the waterline
            mirrors[0].picture.textureValue = layer
            reflect(0, from: 0, foot: Float(mirrorLine), size: layer.size())
        }
        if !cars.isEmpty {
            // The strip is as tall as a bus on the Waterfront's street, where both lanes stand on the ground; one row
            // for the apron's vans; and on the Long Bridge the two rows of its deck, mirrored where the deck is.
            let rows = city == .waterfront ? bus.count : city == .bridge ? 2 : 1, strip = SKMutableTexture(size: CGSize(width: w, height: rows))
            trafficStrip = strip
            let i = things - (city == .bridge ? 2 : 1)
            mirrors[i].picture.textureValue = strip
            let foot = city == .bridge ? Float(footings) - Float(deck + 1 - footings) / 1.8 : Float(mirrorLine - wall)
            reflect(i, from: 0, foot: foot, size: strip.size())
        }
        if city == .bridge { reflect(things - 1, from: 0, foot: Float(footings), size: steelwork.size) } // from its own waterline, like a boat
        let wake = Self.offersLife && (city == .bridge || city == .waterfront) // unhide: a wake behind the ferry and the freighter
        foam = wake ? SKUniform(name: "u_foam", vectorFloat3: .zero) : nil
        node.shader = SKShader(source: Self.waterShader(things: things, fit: fit, wake: wake), uniforms: mirrored + waterTints + glitter + mirrors.flatMap { [$0.picture, $0.place] } + (foam.map { [$0] } ?? []) + [
            SKUniform(name: "u_canvas", vectorFloat2: [Float(w), Float(h)]),
            // The water's size; the line it mirrors about; and the rows of wall and then of street, which lies flat and
            // out of sight, above that.
            SKUniform(name: "u_water", vectorFloat4: [Float(w), Float(waterRows), Float(mirrorLine), Float(wall)]),
            SKUniform(name: "u_street", float: city == .waterfront ? 26 : city == .airport ? 18 : 0), // the airfield lies flat too
            WallpaperTime.now,
        ])
        canvas.addChild(node)
    }

    /// Tells the water's shader where one of the things it mirrors is: the column its picture starts from (its left
    /// edge, or its right when it's `turned` to face left), the water row its foot is mirrored at, and its size.
    /// Something floating is mirrored from its own waterline. Something on land is mirrored from the foot of the
    /// wall's image, as the buildings are, and lower by its height over the water's squash of 1.8 as it rises.
    private func reflect(_ i: Int, from x: Float, foot: Float, size: CGSize, turned: Bool = false, hidden: Bool = false) {
        guard mirrors.indices.contains(i) else { return }
        let place: SIMD4<Float> = hidden ? [-999, 0, 1, 1] : [x, foot, (turned ? -1 : 1) * Float(size.width), Float(size.height)]
        if mirrors[i].place.vectorFloat4Value != place { mirrors[i].place.vectorFloat4Value = place }
    }

    /// Paints the traffic into the strip the water mirrors, when any of it has moved: the far lane, then the near.
    private func mirrorTraffic() {
        guard let strip = trafficStrip else { return }
        let dark = night > 0.5, shown = cars.filter { !$0.node.isHidden }
        let now = shown.flatMap { [Int($0.x.rounded(.down)), $0.look, $0.lane] }
        guard now != trafficShown else { return }
        trafficShown = now
        var px = Pixels(Int(strip.size().width), Int(strip.size().height))
        for lane in [1, 0] {
            for car in shown where car.lane == lane {
                let look = dark ? carPictures[car.look].night : carPictures[car.look].day
                px.draw(look, x: Int(car.x.rounded(.down)) - look.w / 2, y: city == .bridge ? lane : 0, flipped: lane == 1)
            }
        }
        let bytes = px.bytes(topDown: false)
        strip.modifyPixelData { data, length in
            bytes.withUnsafeBytes { data?.copyMemory(from: $0.baseAddress!, byteCount: min(length, bytes.count)) }
        }
    }

    // ponytail: clouds and the high plane aren't mirrored: their images would fall off the bottom of the water, or
    // under the Dock. Mirror them like the rest if a city ever has deeper water.
    /// The water's shader, which mirrors the sky and the city and this many moving things. Those aren't in the
    /// city's painting, so each is mirrored from its own picture (`u_thing`), placed by `u_place`: the column it
    /// starts from, the water row its foot is mirrored at, and its size, the width negative when it faces left.
    private static func waterShader(things: Int, fit: Float, wake: Bool) -> String {
        // The wake of the ferry or the freighter, which is the first thing mirrored: dashes of paler water along its
        // waterline and the row under it, solid at the stern, fewer and fainter astern, and gone within two thirds of
        // its length. They stay where they are on the water, so they thin out as it draws away. Written into the
        // source only where there is a ship: a branch on a uniform can move pixels where it never runs.
        // Without one the source is what it was, to the byte.
        let wake = !wake ? "" : """

            float astern = (u_place0.x - p.x - shift - 0.5) * sign(u_place0.z);
            float under = u_place0.y - p.y;
            float trail = step(-3.0, astern) * step(-0.5, under) * step(under, 1.5) * max(0.0, 1.0 - max(astern, 0.0) / (abs(u_place0.z) * (0.66 - 0.3 * under)));
            float foam = step(0.85 - trail, fract(sin(floor((p.x + shift) / 2.0) * 12.9898 + p.y * 78.233) * 43758.5453));
            // In three flat steps, as pixel art fades; and always paler than the water it lies on, which at dusk mirrors
            // a sky brighter than anything the ground's light falls on.
            c = mix(c, max(u_foam, c + 0.2), foam * ceil(trail * 3.0) * 0.2);
        """
        let things = (0..<things).reversed().map { i in // the traffic's strip first, so what stands in front of it covers it
            "vec2 q\(i) = vec2((p.x + shift + 0.5 - u_place\(i).x) / u_place\(i).z, (floor((u_place\(i).y - 1.0 - p.y) * squash) + 0.5) / u_place\(i).w);"
                + " vec4 t\(i) = texture2D(u_thing\(i), q\(i)) * step(0.0, q\(i).x) * step(q\(i).x, 1.0) * step(0.0, q\(i).y) * step(q\(i).y, 1.0);"
                + " c = c * (1.0 - t\(i).a) + t\(i).rgb;"
        }.joined(separator: "\n")
        return """
        void main() {
            vec2 p = floor(v_tex_coord * u_water.xy);   // this art pixel, counted from the water's bottom left
            float line = p.y < u_water.z ? u_water.z : u_water.y; // the waterline this row mirrors
            float d = line - 1.0 - p.y;                 // rows below it
            float near = 1.0 - p.y / u_water.y;         // 0 at the far edge of the water, 1 nearest us
            // Ripples slide each row sideways by whole pixels, wider toward us.
            float wave = sin(d * 1.1 + u_now * 1.1) + sin(d * 0.43 - u_now * 0.6);
            float shift = floor(wave * (0.3 + near * 1.3) + 0.5);
            // The mirror image: the quay wall if there is one, then what stands beyond it, squashed. Water beyond the
            // nearest things mirrors only the foot of the far shore, not those things over again.
            float squash = p.y < u_water.z ? 1.8 : 0.7;
            float row = line + (d < u_water.w ? d : u_water.w + u_street + (d - u_water.w) * squash);
            // Sampled at the centre of a whole pixel: a shader's texture is smoothed between pixels, nearest filter or not.
            vec2 at = vec2(p.x + shift, floor(min(row, u_canvas.y - 1.0)));
            vec2 uv = (at + 0.5) / u_canvas;
            vec4 city = texture2D(u_city, uv);
            // Land across the water is painted a shade short of solid. It mirrors about the horizon, so the water this
            // side of the nearest shore doesn't mirror it a second time.
            city *= 1.0 - step(0.9, city.a) * step(city.a, 0.995) * step(p.y, u_water.z - 0.5);
            // The Sun's and the Moon's own discs aren't mirrored: water this rough shows them as the glitter below, and a
            // mirrored disc was a dull lump near the bottom of the screen. The sky beside the disc is read in its place.
            float disc = max(step(distance(at, u_discs.xy), \(7 * fit)), step(distance(at, u_discs.zw), \(9 * fit)));
            vec2 beside = vec2(disc * \(22 * fit) * (1.0 - 2.0 * step(u_canvas.x * 0.5, at.x)) / u_canvas.x, 0.0);
            vec3 c = texture2D(u_sky, uv + beside).rgb * (1.0 - city.a) + city.rgb;
            \(things)
            float bright = smoothstep(0.75, 1.0, max(c.r, max(c.g, c.b))); // the Sun, the Moon and lamps keep their shine
            c = mix(c, u_deep, (0.3 + 0.4 * near) * (1.0 - 0.7 * bright)) * (0.94 - 0.2 * near * (1.0 - bright));\(wake)
            // Glints: short dashes of sky on every other row, drifting.
            float cell = floor((p.x + floor(u_now * (0.6 + near))) / 5.0);
            float chance = fract(sin(cell * 12.9898 + d * 78.233) * 43758.5453);
            c += u_glint * step(0.93, chance) * mod(d, 2.0) * 0.12;
            // The glitter path: the Sun's light, or the Moon's, broken into dashes by the ripples, in a column under it
            // that is narrow at the far shore and widens toward us, thickest down its middle. Each row's dashes change
            // in that row's own time.
            float off = (p.x + shift - u_glitter.x) / (u_glitter.z * (1.0 + 2.5 * near));
            float column = u_glitter.y * max(0.0, 1.0 - off * off);
            float turn = mod(floor(u_now * 1.3 + fract(d * 0.37) * 5.0), 64.0);
            float spark = fract(sin(floor((p.x + shift) / 3.0) * 12.9898 + d * 78.233 + turn * 39.4) * 43758.5453);
            c = mix(c, u_glitterColour, step(1.0 - column * (1.0 - 0.45 * near) * (0.6 + 0.4 * mod(d, 2.0)), spark) * (0.45 + 0.55 * column));
            // Whatever the city's painting has standing in the water (a bridge's towers) shows over it.
            vec4 here = texture2D(u_city, (p + 0.5) / u_canvas);
            gl_FragColor = vec4(c * (1.0 - here.a) + here.rgb, 1.0);
        }
        """
    }

    // MARK: - Time of day (every 30 s)

    /// Repaints everything that follows the clock: sky, sun, moon, stars, buildings, windows and street lights,
    /// then recolours the clouds, cars and plane to match. Every 30 s by the wall clock, from `update(_:)`: an
    /// action's wait counts only while the view draws, so a wallpaper covered or frozen through sunset would show
    /// its daytime frame when uncovered and snap to night up to half a minute later.
    private func redraw() {
        redrawnAt = Date()
        let skyGlow = readNeon() // Settings' Neon signs, and what they do to the night sky's glow
        if spaceport { (pace, following) = (knob(.launches), knob(.live) > 0.5) } // a change in Settings repaints, so it still shows at once
        else { busy = knob(.traffic) }
        let now = now
        let spot = Location.shared.coordinate
        (season, streetTrees) = (knob(.seasons) > 0.5 ? Season(now, latitude: spot.latitude) : nil, [])
        // The Sun, the Moon and the stars where they really are (`Sky`), and how much of the Moon is lit.
        let jd = Sky.julianDate(now), turn = Sky.horizonMatrix(jd: jd, latitude: spot.latitude, longitude: spot.longitude)
        func seen(_ v: Sky.Vector) -> (elevation: Double, azimuth: Double) {
            let up = turn * v // east, north, up
            return (asin(min(max(up.z, -1), 1)) * 180 / .pi, (atan2(up.x, up.y) * 180 / .pi + 360).truncatingRemainder(dividingBy: 360))
        }
        let toSun = Sky.sun(jd), sun = seen(toSun)
        let moon = seen(Sky.moon(jd, latitude: spot.latitude, longitude: spot.longitude).direction), moonLit = Sky.moonPhase(jd).lit
        let parts = Calendar.current.dateComponents([.hour, .minute], from: now)
        hour = Double(parts.hour ?? 12) + Double(parts.minute ?? 0) / 60
        let el = Float(sun.elevation)
        night = smoothstep(4, -8, el)
        let (blue, sunward) = Self.skyColours(el, morning: hour < 12)
        var top = blue
        // Around a low Sun the horizon changes with the compass: orange under the Sun, and opposite it the pink band
        // over the Earth's shadow.
        let facing = heading(spot.latitude), low = smoothstep(-10, -2, el) * smoothstep(12, 3, el)
        self.facing = facing // for `place`, which a repaint asks hundreds of times
        // The Sun's path today, which `across` frames the view by.
        sunArc = Int(knob(.looking)) == 0 ? Self.sunArc(sinDeclination: toSun.z, latitude: spot.latitude, facing: facing) : nil
        let lilac = mix(top, rgb(226, 156, 176), 0.5)
        func horizonToward(_ azimuth: Double) -> RGB {
            mix(sunward, lilac, Float(1 - cos((azimuth - sun.azimuth) * .pi / 180)) / 2 * low * 0.85)
        }
        var horizons = (0..<w).map { horizonToward(facing + Self.bearing(Double($0) / Double(w) - 0.5, arc: sunArc)) }
        var horizon = horizons[w / 2]
        behind = horizonToward(facing + 180)
        overcast(&top, &horizons, &horizon)
        var px = Pixels(w, h)

        // Sky: banded and dithered like old pixel art, glowing around a low sun.
        let band: Float = 0.4 // how much of each band is dithered into the next
        let sunSpot = place(sun, framed: true)
        // A high Sun has a small round halo, two flat rings dithered only on their last pixel, in place of the low
        // Sun's wide oval: that oval's last ring, 0.4 of dither across a flat gradient, was a patch of loose dots.
        // The oval is gone by 12 degrees up and the halo comes in from 7: higher than that the oval was one pale flat
        // ring 100 pixels across, which showed as a dotted dome beside whatever building the Sun stood behind.
        let high = smoothstep(7, 16, el) * sunShows, rings = ((6 + 3.5 * high) * fit, (6 + 7 * high) * fit)
        let glow = (smoothstep(-10, 0, el) * 0.7 + 0.15 * smoothstep(0, 10, el)) * (1 - smoothstep(5, 12, el)) * sunShows
        let fringe = 0.4 * smoothstep(0.15, 0.5, glow) // the oval's dither, narrower as it fades, so its last ring stays solid
        let glowColour = mix(rgb(255, 128, 64), rgb(255, 214, 150), smoothstep(-2, 10, el))
        let reach = mix(1, 0.35, smoothstep(4, 20, el)) // a low sun lights a wide band of sky, a high one a small halo
        for y in 0..<h {
            let t = max(0, Float(y - skyBase) / Float(h - skyBase))
            for x in 0..<w {
                let d = bayer(x, y)
                var c = mix(horizons[x], top, pow(min(1, (t * 14 + (1 - band) / 2 + d * band).rounded(.down) / 14), 0.6))
                if night > 0 { // the city's own glow in the night sky, strongest over downtown
                    let u = Float(x) / Float(w) - downtown
                    let lift = night * exp(-t * 3) * (0.5 + 0.5 * exp(-u * u / 0.08))
                    c = mix(c, skyGlow.tint, (lift * skyGlow.gain + 0.42 + d * 0.16).rounded(.down) / 8)
                }
                if glow > 0 {
                    let gx = Float(x - sunSpot.x) / (90 * reach * fit), gy = Float(y - sunSpot.y) / (40 * reach * fit)
                    // Flat rings, dithered only where two meet: dithering all the way across left a halo of loose dots.
                    c = mix(c, glowColour, (glow * exp(-(gx * gx + gy * gy)) * 5 + 0.3 + d * fringe).rounded(.down) / 5)
                }
                if high > 0 {
                    let r = Float((x - sunSpot.x) * (x - sunSpot.x) + (y - sunSpot.y) * (y - sunSpot.y)).squareRoot()
                    func ring(_ edge: Float) -> Bool { r < edge - 1 || (r < edge && d >= 0.5) }
                    if ring(rings.1) { c = mix(c, glowColour, ring(rings.0) ? 0.24 : 0.12) }
                }
                px.plot(x, y, pointwiseMin(c, .one))
            }
        }

        let empty = hides > 0 ? px : nil // the sky with nothing in it yet, which cloud leaves showing
        let starlight = smoothstep(-5, -12, el)
        for star in Self.brightStars where starlight > 0 {
            let at = seen(star.direction)
            guard at.elevation > 0 else { continue }
            let p = place(at, over: skyBase), brightness = Float(min(1, max(0.5, 1.3 - 0.2 * star.magnitude)))
            // The city's glow drowns the stars near the horizon.
            let clear = smoothstep(0.1, 0.6, Float(p.y - skyBase) / Float(h - skyBase)) * 0.8
            let a = starlight * brightness * clear
            px.plot(p.x, p.y, rgb(255, 248, 232), a)
            if star.magnitude < 1.5 { // a small cross on the brightest 22: Sirius, Vega, Capella, Rigel, Betelgeuse, Aldebaran…
                for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { px.plot(p.x + dx, p.y + dy, rgb(200, 210, 255), a * 0.35) }
            }
        }

        // The planets where they stand tonight, steady and as bright as the brightest stars: Venus and Jupiter out
        // from early dusk with a cross of glare, low over the skyline or not; Mars, Saturn and Mercury with the stars.
        let planets: [(Sky.Planet, RGB, Float, Bool)] = [(.venus, rgb(255, 252, 238), 1, true), (.jupiter, rgb(255, 242, 216), 0.95, true),
                                                         (.mars, rgb(255, 176, 124), 0.9, false), (.saturn, rgb(248, 230, 176), 0.85, false),
                                                         (.mercury, rgb(240, 228, 214), 0.7, false)]
        for (planet, colour, brightness, bright) in planets {
            let at = seen(Sky.planet(planet, jd)), out = bright ? smoothstep(-1.5, -7, el) : starlight
            guard at.elevation > 0, out > 0 else { continue }
            let p = place(at, over: skyBase)
            let clear = max(smoothstep(0.1, 0.6, Float(p.y - skyBase) / Float(h - skyBase)) * 0.8, bright ? 0.7 : 0.35)
            px.plot(p.x, p.y, colour, out * brightness * clear)
            if bright { for (dx, dy) in [(1, 0), (-1, 0), (0, 1), (0, -1)] { px.plot(p.x + dx, p.y + dy, colour, out * brightness * clear * 0.4) } }
        }
        // A meteor about every four minutes, and more often on the nights of the year's showers (Night Sky's table of
        // them): every 40 s at the Geminids' peak.
        meteorEvery = 240 / (1 + NightSky.showers.reduce(0) { $0 + NightSky.hourly($1, sunLongitude: Sky.sunLongitude(jd)) } / 30)

        let moonSpot = place(moon)
        if moon.elevation > -3 {
            drawMoon(into: &px, at: moonSpot, lit: moonLit, right: Self.litOnRight(sun: sun.azimuth, moon: moon.azimuth),
                     alpha: mix(0.5, 1, night))
        }
        if sun.elevation > -4 {
            let colour = mix(rgb(255, 150, 80), rgb(255, 246, 214), smoothstep(0, 12, el))
            let r = fitted(6)
            for dy in -r...r { for dx in -r...r where Float(dx * dx + dy * dy) <= 38 * fit * fit { px.plot(sunSpot.x + dx, sunSpot.y + dy, colour) } }
        }

        cloudOver(&px, empty)
        sky.texture = px.texture()

        px = Pixels(w, h) // the city, clear wherever the sky shows through
        // The sky lights every wall evenly; the Sun, or the Moon after dark, lights the walls that face it.
        ambient = mix(mix(RGB(0.84, 0.86, 0.92), RGB(0.52, 0.48, 0.62), smoothstep(16, 0, el)), RGB(0.19, 0.2, 0.31), night)
        sunAt = sun
        moonKey = key(moon, rgb(120, 140, 200) * Float(2 * moonLit) * smoothstep(0, 10, Float(moon.elevation)) * night * 0.15)
        let sunKey = key(sun, Self.sunColour(el))
        (keyRight, keyLeft) = (sunKey.right + moonKey.right, sunKey.left + moonKey.left)
        (keyFront, keyTop) = (sunKey.front + moonKey.front, sunKey.top + moonKey.top)
        dimTheLight()
        switch city {
        case .waterfront, .bridge, .airport: drawHorizon(into: &px, zenith: top, horizon: horizon)
        case .foothills: drawMountains(into: &px, horizons: horizons)
        case .hillside:
            drawHorizon(into: &px, zenith: top, horizon: horizon)
            drawHill(into: &px)
        case .spaceport: break
        case .overlook:
            drawHorizon(into: &px, zenith: top, horizon: horizon)
            // The streets between the rooftops: tarmac by day, paler with distance; by night a dim warm glow, with
            // street lamps wherever a building doesn't hide them.
            var lamps = SeededRandom(state: 5)
            for y in 0..<ground {
                let far = Float(y) / Float(ground)
                px.fill(0, y, w, 1, mix(mix(lit(rgb(84, 86, 94), .zero), rgb(112, 78, 52), night * 0.4), horizon, far * 0.4))
            }
            for _ in 0..<Int(420 * fit * fit) where night > 0.15 {
                px.plot(Int.random(in: 0..<w, using: &lamps), Int.random(in: 14..<ground, using: &lamps), rgb(255, 214, 150), min(1, night * 1.6) * 0.85)
            }
            if neon > 0 { neonStreets(into: &px) }
        }
        let windowTime = now.timeIntervalSince1970 + (knob(.previewTime) > 0.5 ? clock : 0) // a previewed hour still runs
        planWindows(at: windowTime)
        for building in skyline {
            let bare = weather(before: building, &px)
            noting = turns[building.seed] != nil // one of its windows is out of step, or about to be
            let haze = horizons[min(max(building.x + building.width / 2, 0), w - 1)] // the horizon behind it
            switch building.kind {
            case .house, .cypress: drawHouse(building, into: &px)
            case .block: drawBlock(building, into: &px, zenith: top, horizon: haze)
            default: drawTower(building, into: &px, zenith: top, horizon: haze)
            }
            if noting { switchWindows(of: building, into: &px, at: windowTime) }
            // A far building's signs as it is painted, so nearer ones hide them; the Overlook's likewise.
            if neon > 0, building.kind == .block { neonBlock(building, into: &px, horizon: haze) }
            if neon > 0, building.far, building.kind != .block { neonSigns(building, into: &px, zenith: top, horizon: haze) }
            drawClock(on: building, into: &px) // the landmark's, before its weather: painted after, snow lay along its stage as on a ledge
            weather(on: building, &px, since: bare)
        }
        let lawn = (elements?.settled ?? 0) > 0 ? px.patch(0..<w, ground..<h) : nil
        if neon > 0 { // the Waterfront's near row last, so their light falls on the walls either side
            for building in skyline where !building.far && building.kind != .block {
                neonSigns(building, into: &px, zenith: top, horizon: horizons[min(max(building.x + building.width / 2, 0), w - 1)])
            }
        }
        drawParks(into: &px)
        weatherOverTheRows(&px, since: lawn)
        switch city {
        case .waterfront:
            drawStreet(into: &px)
            if let season { drawStreetTrees(into: &px, season) }
            drawQuay(into: &px)
            ship.texture = afloat(ferry, hull: rgb(38, 76, 92), dark: night > 0.5)
            mirrors.first?.picture.textureValue = ship.texture
        case .foothills: drawPlain(into: &px, horizons: horizons)
        case .bridge:
            // The bridge goes in a picture of its own: the water mirrors it from its footings, and the far shore
            // behind it from farther off. (Painted in with the shore, both mirrored from the footings, and the open
            // water between came out as a flat bar of the horizon's colour across the bay.)
            var span = Pixels(w, towerTop + 8 - footings, floor: footings)
            drawBridge(into: &span)
            fogBank(into: &span, foot: footings, top: deck, fade: 5)
            steelwork.texture = span.texture()
            mirrors.last?.picture.textureValue = steelwork.texture
            ship.texture = afloat(freighter, hull: rgb(44, 56, 76), dark: night > 0.5)
            mirrors.first?.picture.textureValue = ship.texture
        case .hillside:
            drawHarbour(into: &px)
            (beam.isHidden, beam.alpha) = (night < 0.3, CGFloat(min(1, night * 1.4))) // the beams show in the dark
            for (i, boat) in boats.enumerated() {
                boat.node.texture = afloat(boat.rows, hull: boat.hull, dark: night > 0.5)
                mirrors[i].picture.textureValue = boat.node.texture
            }
        case .overlook:
            drawRooftop(into: &px)
            // Steam takes the light it rises through: white by day, warm at dusk, a grey shadow by night.
            let vapour = pointwiseMin(RGB(0.93, 0.94, 0.96) * (ambient + keyTop * 0.35), .one)
            for node in steam { node.color = NSColor(red: CGFloat(vapour.x), green: CGFloat(vapour.y), blue: CGFloat(vapour.z), alpha: 1) }
            for light in towerLights { light.isHidden = night < 0.4 }
            for bird in flock { bird.node.isHidden = night > 0.35 } // they roost at dusk
            (batteryRate, mainsRate) = night > 0.35 ? (15, 30) : (20, 60) // and leave nothing faster than the traffic
        case .airport:
            drawAirfield(into: &px, zenith: top, horizon: horizon)
            for i in flights.indices { dress(i) }
        case .spaceport:
            drawSpaceport(into: &px, zenith: top, horizon: horizon)
            (hazeColour, launchShown) = (horizon, []) // its moving things are painted again in this light
            dressFlags()
            let bird = mix(rgb(54, 48, 46), rgb(20, 20, 28), night) // dark against the water
            for node in pelicans { node.color = NSColor(red: CGFloat(bird.x), green: CGFloat(bird.y), blue: CGFloat(bird.z), alpha: 1) }
            paintSmoke()
        }
        weatherOnTheGround(&px)
        // The Sun's light on the water, or after dark the Moon's: as much of it as shows of the disc, so none while a
        // tower hides it, and strongest when it is low.
        func showing(_ spot: (x: Int, y: Int), _ r: Int) -> Float {
            var (clear, all) = (0, 0)
            for dy in -r...r {
                for dx in -r...r where dx * dx + dy * dy <= r * r {
                    all += 1
                    if (0..<w).contains(spot.x + dx), spot.y + dy >= waterRows, px.alpha(spot.x + dx, spot.y + dy) < 0.5 { clear += 1 }
                }
            }
            return Float(clear) / Float(all)
        }
        if !glitter.isEmpty {
            let sunlight = showing(sunSpot, fitted(6)) * smoothstep(-1, 1.5, el) * mix(1, 0.35, smoothstep(8, 45, el))
            let moonlight = showing(moonSpot, fitted(8)) * night * Float(pow(moonLit, 0.6)) * smoothstep(0, 5, Float(moon.elevation)) * 0.8
                * mix(1, 0.35, smoothstep(8, 45, Float(moon.elevation)))
            glitter[0].vectorFloat4Value = sunlight >= moonlight ? [Float(sunSpot.x), sunlight, 5 * fit, 0] : [Float(moonSpot.x), moonlight, 5 * fit, 0]
            glitter[1].vectorFloat3Value = sunlight >= moonlight ? mix(rgb(255, 150, 80), rgb(255, 246, 214), smoothstep(0, 12, el)) : rgb(242, 240, 222)
            let away = (x: -99, y: -99), sunDisc = sun.elevation > -4 ? sunSpot : away, moonDisc = moon.elevation > -3 ? moonSpot : away
            glitter[2].vectorFloat4Value = [Float(sunDisc.x), Float(sunDisc.y), Float(moonDisc.x), Float(moonDisc.y)]
        }
        neonPavement(into: &px)
        if !changes.isEmpty { showWindows(over: px) }
        foam?.vectorFloat3Value = pointwiseMin(RGB(0.93, 0.95, 0.97) * (ambient + keyTop * 0.35), .one) // a wake, in the light it lies in
        backdrop.texture = px.texture()
        mirrored.first?.textureValue = sky.texture
        mirrored.last?.textureValue = backdrop.texture
        waterTints.first?.vectorFloat3Value = mix(top * 0.6, rgb(8, 22, 36), 0.35)
        waterTints.last?.vectorFloat3Value = horizon

        // Sprites that change colour with the light. Clouds are lit as the Spaceport's smoke is, so the two agree.
        let light = cloudLight()
        for cloud in clouds { cloud.node.texture = cloud.texture(light) } // solid, so they hide the stars
        for car in cars { car.node.texture = night > 0.5 ? carLooks[car.look].night : carLooks[car.look].day }
        trafficShown = [] // so the strip the water mirrors is painted again in this light
        for car in cars { car.beam.alpha = CGFloat(smoothstep(0.3, 0.8, night)) }
        // The walkers in the front's light, and a little of the street lamps' after dark.
        walkerLooks = walkers.indices.map { i in
            let (skin, shirt, legs) = (skins[i % skins.count], shirts[i * 3 % shirts.count], trousers[i * 5 % trousers.count])
            func paint(_ c: RGB) -> RGB { pointwiseMin(lit(c, keyFront) + c * rgb(255, 214, 150) * 0.3 * night, .one) }
            return steps.map { art($0, ["s": paint(skin), "c": paint(shirt), "p": paint(legs)]) }
        }
        for i in walkers.indices { walkers[i].at = .min } // so each takes its new look as it next moves
        plane.color = NSColor(red: 0.05, green: 0.06, blue: 0.1, alpha: 1) // a dark silhouette after sunset
        plane.colorBlendFactor = CGFloat(night * 0.85)
        planeLights.alpha = CGFloat(mix(0.4, 1, night))
        dressWeather()
    }

    /// The Sun's light on a wall at this elevation in degrees: orange and strong when low, paler when high, gone below the horizon.
    static func sunColour(_ el: Float) -> RGB {
        mix(rgb(255, 126, 54), rgb(255, 240, 214), smoothstep(0, 20, el)) * smoothstep(-1.5, 5, el) * mix(0.95, 0.62, smoothstep(0, 20, el))
    }

    /// What a light of this colour in the sky adds to walls that face right, left and toward us, and to roof edges:
    /// each by the cosine of the angle between the light and that wall.
    private func key(_ body: (elevation: Double, azimuth: Double), _ colour: RGB) -> (right: RGB, left: RGB, front: RGB, top: RGB) {
        let bearing = Float(body.azimuth - facing) * .pi / 180 // 0 straight ahead, positive to the right
        let height = Float(max(body.elevation, 0)) * .pi / 180
        return (colour * max(0, sin(bearing)) * cos(height), colour * max(0, -sin(bearing)) * cos(height),
                colour * max(0, -cos(bearing)) * cos(height), colour * (0.3 + 0.7 * sin(height)))
    }

    /// Sky colours (zenith, horizon) for a sun elevation in degrees, from deep night through twilight to day.
    static func skyColours(_ el: Float, morning: Bool) -> (RGB, RGB) {
        let stops: [(Float, RGB, RGB)] = [
            (-18, rgb(6, 8, 22), rgb(28, 24, 50)),
            (-10, rgb(12, 14, 40), rgb(48, 36, 84)),
            (-4, rgb(34, 40, 98), rgb(172, 92, 112)),
            (0, rgb(58, 78, 148), rgb(250, 142, 82)),
            (6, rgb(78, 128, 198), rgb(250, 198, 140)),
            (15, rgb(66, 136, 226), rgb(166, 210, 244)),
        ]
        guard let upper = stops.firstIndex(where: { $0.0 > el }) else { return (stops[5].1, stops[5].2) }
        guard upper > 0 else { return (stops[0].1, stops[0].2) }
        let (a, b) = (stops[upper - 1], stops[upper])
        let t = (el - a.0) / (b.0 - a.0)
        var horizon = mix(a.2, b.2, t)
        if morning { horizon = mix(horizon, rgb(250, 176, 190), 0.35 * smoothstep(-12, -2, el) * smoothstep(12, 2, el)) } // dawn runs pinker than dusk
        return (mix(a.1, b.1, t), horizon)
    }

    /// Where a sky position lands on the canvas, looking along `facing` (toward the equator, east is on the left up north).
    /// Stars go up from the sky's lowest row (`over`), and whatever stands in front of them hides them. The Sun is
    /// `framed` (`across`); the Moon, the stars and the planets are spread evenly.
    private func place(_ p: (elevation: Double, azimuth: Double), over floor: Int? = nil, framed: Bool = false) -> (x: Int, y: Int) {
        let dx = (p.azimuth - facing + 540).truncatingRemainder(dividingBy: 360) - 180
        let x = Int(Double(w) * (0.5 + Self.across(dx, arc: framed ? sunArc : nil)))
        // A low Sun or Moon gets more room than a high one, and they drop out of sight as soon as they set: behind the
        // skyline at that spot (`crest`), which they clear by the time they are 15 degrees up.
        let horizon = floor.map(Float.init) ?? mix(Float(crest[min(max(x, 0), w - 1)]), Float(crest.max() ?? ground), smoothstep(0, 15, Float(p.elevation)))
        let rise = p.elevation < 0 ? p.elevation * 12 * Double(fit) : pow(p.elevation / 70, 0.75) * Double(Float(h - 14) - horizon)
        return (x, Int(Double(horizon) + rise))
    }

    /// Whether the Moon is lit on its right on the canvas: the side the Sun is on, by their azimuths in degrees, which
    /// also turns it the right way round for the southern hemisphere and for any way Settings has us look.
    static func litOnRight(sun: Double, moon: Double) -> Bool { (sun - moon + 540).truncatingRemainder(dividingBy: 360) > 180 }

    /// The moon's disc with `lit` of it lit (0 new, 1 full), on the right or the left.
    private func drawMoon(into px: inout Pixels, at spot: (x: Int, y: Int), lit: Double, right: Bool, alpha: Float) {
        // ponytail: a thin crescent is drawn at least 1.6 pixels wide, or it breaks into specks at this size
        let r = fitted(8), k = min(Float(1 - 2 * lit), 1 - 1.6 / Float(r))
        for dy in -r...r {
            for dx in -r...r {
                let nx = Float(dx) / Float(r), ny = Float(dy) / Float(r)
                guard nx * nx + ny * ny <= 1.05 else { continue }
                let edge = k * (max(0, 1 - ny * ny)).squareRoot()
                let lit = right ? nx > edge : nx < -edge
                let crater = [(-4, 2), (-3, 2), (-4, 3), (-3, 3), (1, 4), (2, 4), (-1, -4), (0, -4), (-1, -3),
                              (4, -2), (4, -1), (-6, -1), (1, 0)].contains { $0 == (Int((Float(dx) / fit).rounded()), Int((Float(dy) / fit).rounded())) } // the maria, roughly
                if lit {
                    px.plot(spot.x + dx, spot.y + dy, crater ? rgb(200, 200, 186) : rgb(242, 240, 222), alpha)
                } else {
                    px.plot(spot.x + dx, spot.y + dy, rgb(40, 46, 72), alpha * 0.5 * night) // earthshine
                }
            }
        }
    }

    /// A wooden water tank on its legs, standing on a roof at `y`.
    private func drawTank(into px: inout Pixels, x: Int, y: Int, legs: RGB) {
        let wood = mix(rgb(120, 84, 60), rgb(24, 20, 24), night)
        px.fill(x, y, 1, 2, legs)
        px.fill(x + 3, y, 1, 2, legs)
        px.fill(x, y + 2, 4, 4, wood)
        px.fill(x + 1, y + 6, 2, 1, wood)
    }

    /// A wall of this colour in the waterfront's light: the sky's share, dimmed by `shade`, plus what the Sun or
    /// Moon adds to a wall facing them (`keyFront`, `keyLeft`, `keyRight` or `keyTop`).
    private func lit(_ colour: RGB, _ key: RGB, shade: Float = 1) -> RGB { pointwiseMin(colour * (ambient * shade + key), .one) }

    /// One waterfront building: its front, the sliver of side wall that perspective shows (wider toward the
    /// screen's edges, and sunlit or in shadow by where the Sun is), then the windows and roof of its kind.
    /// Lights come on a few neighbouring rooms at a time, so they fall in dashes rather than a scatter of squares.
    private func drawTower(_ b: Building, into px: inout Pixels, zenith: RGB, horizon: RGB) {
        var rng = SeededRandom(state: b.seed)
        let off = Float(b.x + b.width / 2) / Float(w) - 0.5
        let side = b.far ? min(1 + Int(abs(off) * 4), 2) : min(1 + Int(abs(off) * 9), 5)
        let onRight = off < 0 // left of centre, a building shows its right-hand wall
        let haze: Float = (b.kind == .haze ? 0.8 : b.far ? mix(0.42, 0.3, night) : 0) * farHaze, distance = mix(horizon, zenith, 0.3)
        func tone(_ c: RGB) -> RGB { mix(c, distance, haze) }
        let front = tone(lit(b.colour, keyFront)), flank = tone(lit(b.colour, onRight ? keyRight : keyLeft, shade: 0.72))
        let edge = tone(lit(b.colour, keyTop, shade: 1.1)), metal = tone(mix(rgb(70, 70, 80), rgb(14, 14, 22), night))
        let glass = tone(lit(b.colour * 0.45, .zero) + zenith * 0.2 + rgb(10, 14, 26) * night) // unlit windows mirror a little sky
        let base = ground, top = base + b.height, dark = night > 0.15, glow = min(1, night * 1.6)
        // Homes keep the evening's hours in warm light; offices empty out floor by floor, mostly in cool white.
        let homes = b.kind == .brick || (b.kind == .slab && rng.next() % 2 == 0)
        let warm = homes || b.kind == .deco || rng.next() % 3 == 0
        let share = officeShare
        // By day an unlit window is dark glass, a pane mirroring the sky or a blind drawn, run by run (60, 25 and
        // 15%), by a draw the run makes whatever the hour; they fade into the night's dark glass.
        let mirror = mix(tone(mix(mix(behind, zenith, 0.5), rgb(236, 240, 246), 0.2)), glass, 0.25), blind = tone(lit(mix(b.colour, rgb(240, 232, 214), 0.5), keyFront))
        func pane(_ unlit: RGB, _ r: Float) -> RGB { r < 0.6 ? unlit : mix(r < 0.85 ? mirror : blind, unlit, night) }

        /// A box: front wall, side wall and lit roof edge. Returns where its front wall starts and how wide that is.
        func block(_ x: Int, _ y: Int, _ width: Int, _ height: Int) -> (x: Int, width: Int) {
            let s = min(side, width / 3), fx = onRight ? x : x + s
            px.fill(fx, y, width - s, height, front)
            px.fill(onRight ? x + width - s : x, y, s, height, flank)
            px.fill(x, y + height - 1, width, 1, edge)
            if neon > 0, !b.far, b.kind != .haze { solid.append((x, y, width, height)) } // a wall a neon sign's light falls on
            return (fx, width - s)
        }
        /// One floor's windows from `x`: `count` of them `pitch` apart, each `width` by `rows`, lit in runs.
        /// With no `unlit` colour, dark windows are left as the wall behind them.
        func storey(_ x: Int, _ y: Int, count: Int, pitch: Int, width: Int, rows: Int, runs: ClosedRange<Int>, unlit: RGB?) {
            var i = 0
            while i < count {
                let run = Int.random(in: runs, using: &rng)
                let (r1, r2, r3) = (Float.random(in: 0..<1, using: &rng), Float.random(in: 0..<1, using: &rng), Float.random(in: 0..<1, using: &rng))
                let on = dark && (homes ? isLit(r1, r2, r3, home: 0.45) : r3 < share)
                let lamp = (warm ? mix(rgb(255, 190, 100), rgb(255, 226, 150), r1) : mix(rgb(176, 200, 232), rgb(226, 234, 240), r1)) * (0.6 + 0.4 * r2)
                if let colour = on ? mix(glass, tone(lamp), glow) : unlit.map({ pane($0, r2) }) {
                    for j in i..<min(i + run, count) { px.fill(x + j * pitch, y, width, rows, colour) }
                }
                if noting { panes.append(Pane(x: x + i * pitch, y: y, w: width, h: rows, count: min(run, count - i), pitch: pitch, on: on, lit: mix(glass, tone(lamp), glow), dark: unlit.map { pane($0, r2) })) }
                i += run
            }
        }

        switch b.kind {
        case .house, .cypress, .block: break // drawn elsewhere
        case .haze:
            _ = block(b.x, base, b.width, b.height)
            if b.roof == .setback, b.width >= 10 { _ = block(b.x + 2, top, b.width - 4, 6) }
            if b.roof == .antenna { px.fill(b.x + b.width / 2, top, 1, 9, front) }
            for _ in 0..<b.height / 5 { // a few lights, too far off to tell the windows apart
                let x = Int.random(in: 1..<b.width - 1, using: &rng), y = Int.random(in: 3..<max(4, b.height - 2), using: &rng)
                let r = Float.random(in: 0..<1, using: &rng)
                if dark, r < share { px.plot(b.x + x, base + y, rgb(255, 214, 150), glow * 0.6) }
            }

        case .deco:
            // Stone tiers stepping in to a crown, the windows in tall strips between piers.
            let step = b.far ? 2 : 3, strip = b.far ? 1 : 2
            let tiers: [Float] = b.width >= 7 * step ? [0.58, 0.26, 0.16] : b.width >= 5 * step ? [0.68, 0.32] : [1]
            var (x, y, width) = (b.x, base, b.width)
            for (i, part) in tiers.enumerated() {
                let height = i == tiers.count - 1 ? top - y : Int(Float(b.height) * part)
                let f = block(x, y, width, height)
                for cy in stride(from: y + (y == base && !b.far ? 9 : 2), through: y + height - 1 - b.floor, by: b.floor) {
                    storey(f.x + 1, cy, count: (f.width - 1) / (strip + 1), pitch: strip + 1, width: strip, rows: b.floor - 1, runs: 1...4, unlit: glass)
                }
                (x, y, width) = (x + step, y + height, width - 2 * step)
            }
            if !b.far { // a tall lit doorway under a band of pale stone
                px.fill(b.x, base + 7, b.width, 1, edge)
                px.fill(b.x + b.width / 2 - 2, base, 4, 6, dark ? mix(glass, rgb(255, 214, 150), glow * 0.8) : glass)
            }
            if b.roof == .antenna || b.roof == .setback { // the crown
                for _ in 0..<2 where width >= 3 {
                    _ = block(x, y, width, 2)
                    (x, y, width) = (x + step - 1, y + 2, width - 2 * (step - 1))
                }
            }
            if b.roof == .antenna { px.fill(b.x + b.width / 2, y, 1, top + 18 - y, metal) }

        case .glass:
            // A curtain wall mirroring the sky behind us, zenith at its top and horizon at its foot, a dark line at every floor.
            let f = block(b.x, base, b.width, b.height)
            let bay = b.far ? 3 : 5, tint = lit(b.colour, keyFront)
            for row in 0..<b.height - 1 {
                let pane = tone(mix(mix(behind, zenith, 0.25 + 0.75 * Float(row) / Float(b.height)) * 0.82, tint, 0.38))
                px.fill(f.x, base + row, f.width, 1, row % b.floor == b.floor - 1 ? pane * 0.74 : pane)
            }
            // By day it catches the bright sky in a band of panes two bays wide, stepping a bay every two floors.
            let glint = tone(mix(behind, rgb(250, 250, 252), 0.45)), bays = (f.width - 1) / bay, period = bays + 4
            for (k, cy) in stride(from: base + (b.far ? 0 : 8), through: top - 1 - b.floor, by: b.floor).enumerated() {
                for j in 0..<bays where night < 1 && (((onRight ? j : bays - 1 - j) - k / 2 + Int(b.seed % 97)) % period + period) % period < 2 {
                    px.fill(f.x + 1 + j * bay, cy, bay - 1, b.floor - 1, glint, 0.55 * (1 - night))
                }
                storey(f.x + 1, cy, count: bays, pitch: bay, width: bay - 1, rows: b.floor - 1, runs: 2...6, unlit: nil)
            }
            for mx in stride(from: f.x + bay, to: f.x + f.width - 1, by: bay) { px.fill(mx, base, 1, b.height - 1, .zero, 0.14) } // mullions
            if !b.far { px.fill(f.x + 1, base, f.width - 2, 6, dark ? mix(glass, rgb(255, 214, 160), glow * 0.45) : glass * 0.8) } // the lobby
            let crown = tone(mix(zenith * 0.82, tint, 0.38))
            switch b.roof {
            case .setback: _ = block(b.x + 3, top, b.width - 6, 4) // plant room
            case .tank: // a slanted top
                for i in 0..<f.width / 3 { px.fill(onRight ? f.x : f.x + (i + 1) * 2, top + i, f.width - (i + 1) * 2, 1, crown) }
            case .ledge: px.fill(b.x + b.width / 3, top, 1, 8, metal)
            default: break
            }

        case .slab:
            // Concrete with ribbon windows, standing on columns over an open ground floor.
            let f = block(b.x, base, b.width, b.height)
            let rows = b.far ? 1 : 2
            for cy in stride(from: base + (b.far ? 3 : 9), through: top - 2 - rows, by: b.floor) {
                storey(f.x + 1, cy, count: (f.width - 2) / 3, pitch: 3, width: 3, rows: rows, runs: 1...4, unlit: glass)
            }
            if !b.far {
                px.fill(f.x, base, f.width, 6, front * 0.5)
                for cx in stride(from: f.x, to: f.x + f.width, by: 6) { px.fill(cx, base, 1, 6, front) }
            }
            switch b.roof {
            case .setback: _ = block(b.x + b.width / 2, top, 8, 4) // lift room
            case .tank where !b.far: drawTank(into: &px, x: b.x + b.width / 3, y: top, legs: metal)
            default: break
            }

        case .brick:
            // A walk-up: sash windows with sills under a cornice, and a shop below a striped awning.
            let f = block(b.x, base, b.width, b.height)
            px.fill(b.x - 1, top - 1, b.width + 2, 1, edge)
            px.fill(b.x, top - 2, b.width, 1, front * 0.76)
            let count = (f.width - 4) / b.pitch + 1, escape = Int.random(in: 0..<max(1, count - 1) * 2, using: &rng) // a fire escape on half of them
            for cy in stride(from: base + 11, through: top - 6, by: b.floor) {
                for j in 0..<count { px.fill(f.x + 2 + j * b.pitch, cy - 1, 2, 1, edge) } // sills
                storey(f.x + 2, cy, count: count, pitch: b.pitch, width: 2, rows: 3, runs: 1...2, unlit: glass)
                if escape < count - 1 { // a landing under two windows, and the ladder between them
                    px.fill(f.x + 1 + escape * b.pitch, cy - 1, b.pitch + 4, 1, metal)
                    px.fill(f.x + 5 + escape * b.pitch, cy, 1, b.floor - 1, metal)
                }
            }
            let closes = 20 + Float.random(in: 0..<3, using: &rng) // open from 7 until some time after 8 in the evening
            let awning = [rgb(176, 58, 52), rgb(52, 112, 84), rgb(58, 92, 150), rgb(206, 160, 60)].randomElement(using: &rng)!
            let shop = dark && Float(hour) >= 7 && Float(hour) < closes ? mix(glass, rgb(255, 214, 150), glow * 0.8) : glass
            px.fill(f.x + 1, base, f.width - 2, 6, shop)
            px.fill(f.x + 1, base + 5, f.width - 2, 1, shop * 0.7)
            px.fill(f.x + f.width / 2 - 1, base, 3, 5, front * 0.55) // the door
            for cx in f.x..<f.x + f.width { px.fill(cx, base + 6, 1, 2, lit((cx - f.x) / 2 % 2 == 0 ? awning : rgb(232, 226, 210), keyFront)) }
            snow(on: &px, f.x, base + 8, f.width) // on the awning
            switch b.roof {
            case .tank: drawTank(into: &px, x: b.x + b.width / 3, y: top, legs: metal)
            case .setback: _ = block(b.x + 3, top, 6, 4) // the stair head
            default: px.fill(b.x + b.width - 6, top, 2, 3, flank) // a chimney
            }
        }

        // Red lights on the corners of the taller roofs.
        if !b.far, b.kind != .deco, b.height > (h - ground) * 2 / 5 {
            for x in [b.x, b.x + b.width - 1] { px.plot(x, top, rgb(255, 60, 50), night) }
        }
    }

    /// The share of office floors lit at this hour: half of them at dusk, a few all night.
    private var officeShare: Float {
        let evening = Float(hour < 12 ? hour + 24 : hour) // runs the evening on past midnight
        if hour >= 5 && hour < 12 { return mix(0.08, 0.45, smoothstep(5.5, 8, Float(hour))) }
        return mix(0.5, 0.08, smoothstep(18, 24, evening))
    }

    /// How high the far shore's hills stand at this column: low behind the Waterfront, rising to a headland on the
    /// right behind the Long Bridge, and only on the right, across the water, from Hillside Town.
    private func hill(_ x: Int) -> Int {
        let f = Float(x) / fit, across = Float(x) / Float(w) // the same hills on the screen at any pixel size
        let roll = (4.5 + 2.5 * sin(f * 0.023 + 1) + 1.6 * sin(f * 0.061 + 4) + 0.8 * sin(f * 0.13)) * fit
        switch city {
        case .bridge: return Int(roll * (1.7 + 3.2 * smoothstep(0.35, 0.95, across)))
        case .hillside: return Int(roll * 1.6 * smoothstep(0.55, 0.8, across)) // a headland across the water, right of the town
        default: return Int(roll)
        }
    }

    /// The far shore: hills in the haze, seen through the Waterfront's gaps and over its low roofs, and across the
    /// Long Bridge's bay.
    private func drawHorizon(into px: inout Pixels, zenith: RGB, horizon: RGB) {
        let land = snowy(mix(horizon * 0.82, zenith, 0.25), far: horizon)
        for x in 0..<w {
            px.fill(x, ground, 1, hill(x), land, city == .hillside ? 0.99 : 1) // see the water's shader for the 0.99
            if city == .bridge { px.fill(x, ground, 1, min(2, hill(x)), land * 0.8) } // the shore, darker at the water
        }
    }

    /// The Long Bridge: cables and their hangers, two towers standing in the bay, the roadway on its truss, and at
    /// night a string of lights along all of it.
    private func drawBridge(into px: inout Pixels) {
        let steel = rgb(100, 138, 134), base = ground - 12, lamp = rgb(255, 222, 160)
        let (front, shade, edge) = (lit(steel, keyFront), lit(steel * 0.6, .zero), lit(steel, keyTop, shade: 1.1))
        let dark = night > 0.15, glow = min(1, night * 1.6)
        var last = Int(cable(-1))
        for x in 0..<w {
            let y = Int(cable(x))
            px.fill(x, min(y, last), 1, abs(y - last) + 1, shade) // joined up where the cable runs steep
            if x % 6 == 0, y > deck + 2 {
                px.fill(x, deck + 1, 1, y - deck - 1, shade, 0.55) // a hanger…
                if dark { px.plot(x, y + 1, lamp, glow) }          // …and a light where it meets the cable
            }
            last = y
        }
        for tx in towers {
            let onRight = tx < w / 2 // as with the buildings, the side wall on show faces the middle of the screen
            let footing = lit(rgb(168, 162, 150), keyFront)
            px.fill(tx - 6, base - 2, 13, 5, footing)
            px.fill(tx - 6, base + 2, 13, 1, lit(rgb(190, 184, 170), keyTop))
            px.fill(tx - 6, base - 2, 13, 1, footing * 0.55)
            var (half, y) = (4, base + 3)
            for stage in 0..<3 { // the shaft narrows in three stages, with cross-braces as darker bands
                let height = stage == 2 ? towerTop + 2 - y : (towerTop - base) * 38 / 100
                px.fill(tx - half, y, half * 2 + 1, height, front)
                px.fill(onRight ? tx + half - 1 : tx - half, y, 2, height, lit(steel, onRight ? keyRight : keyLeft, shade: 0.72))
                px.fill(tx - half, y + height - 1, half * 2 + 1, 1, edge)
                for band in stride(from: y + 6, to: y + height - 3, by: 9) { px.fill(tx - half + 1, band, half * 2 - 1, 2, shade, 0.5) }
                (half, y) = (half - 1, y + height)
            }
            px.fill(tx - 1, y, 3, 2, edge)
            if dark { for i in 0..<30 { px.fill(tx - 3, deck + 2 + i, 7, 1, lamp, 0.32 * glow * (1 - Float(i) / 30)) } } // floodlit from the deck
            px.plot(tx, y + 2, rgb(255, 60, 50), night)
        }
        px.fill(0, deck - 5, w, 1, shade)
        for x in 0..<w { // the truss: verticals with a V between each pair
            let k = x % 6
            if k == 0 { px.fill(x, deck - 4, 1, 3, shade) }
            px.plot(x, deck - 1 - min(k, 6 - k), shade)
        }
        px.fill(0, deck - 1, w, 2, shade)
        px.fill(0, deck, w, 1, edge)
        for x in stride(from: 3, to: w, by: 8) where dark { px.plot(x, deck + 1, lamp, glow) }
    }

    /// A vessel from rows of characters, heading right. By night its hull is a shadow, and its windows and mast light
    /// show. The water mirrors it (see `reflect`).
    private func afloat(_ rows: [String], hull: RGB, dark: Bool) -> SKTexture {
        let dim = dark ? RGB(0.3, 0.32, 0.45) : .one
        return art(rows, [
            "H": hull * dim, "h": pointwiseMin(hull * 1.25 + 0.06, .one) * dim, "r": rgb(150, 52, 46) * dim,
            "W": rgb(226, 226, 218) * dim, "c": rgb(232, 230, 220) * dim, "s": rgb(240, 234, 214) * dim, "m": rgb(120, 124, 130) * dim,
            "a": rgb(172, 86, 62) * dim, "b": rgb(62, 130, 140) * dim, "d": rgb(196, 160, 72) * dim, "f": rgb(204, 78, 56) * dim,
            "w": dark ? rgb(255, 220, 140) : rgb(70, 90, 110), "l": dark ? rgb(255, 250, 230) : rgb(120, 124, 130),
        ])
    }

    /// Hillside Town's hill, under the houses: scrub with a lit edge and outcrops of rock, and the church at its top.
    private func drawHill(into px: inout Pixels) {
        var rng = SeededRandom(state: 91)
        let quayTop = harbour + 4, scrub = rgb(124, 132, 88), sunlight = keyTop * 0.4
        for x in 0..<w where slope[x] > 0.5 {
            let top = quayTop + Int(slope[x])
            px.fill(x, quayTop, 1, top - quayTop, lit(scrub, sunlight))
            px.fill(x, top - 1, 1, 1, lit(scrub, keyTop, shade: 1.1))
            if rng.next() % 9 == 0 { px.fill(x, top - Int.random(in: 3...9, using: &rng), 3, 1, lit(rgb(170, 158, 134), sunlight)) }
        }
        // The church: a nave under a tiled roof, and a bell tower with a pointed cap and a cross.
        let cx = w * 15 / 100, base = quayTop + Int(slope[cx]) - 9
        let wall = rgb(240, 234, 220), tile = lit(rgb(190, 98, 68), keyTop * 0.6)
        px.fill(cx + 6, base, 17, 10, lit(wall, keyFront))
        for r in 0..<4 { px.fill(cx + 5 + r * 2, base + 10 + r, 19 - r * 4, 1, tile) }
        px.fill(cx + 13, base, 3, 5, lit(rgb(110, 76, 56), .zero)) // its door
        px.fill(cx, base, 7, 28, lit(wall, keyFront))
        px.fill(cx + 5, base, 2, 28, lit(wall, keyRight, shade: 0.72))
        let bells = night > 0.15 ? mix(rgb(40, 36, 40), rgb(255, 214, 150), min(1, night * 1.6) * 0.8) : lit(rgb(70, 62, 60), .zero)
        for x in [cx + 1, cx + 3] { px.fill(x, base + 20, 1, 4, bells) } // the belfry's openings
        for r in 0..<4 { px.fill(cx - 1 + r, base + 28 + r * 2, 9 - r * 2, 2, tile) }
        px.fill(cx + 3, base + 36, 1, 3, lit(rgb(70, 62, 60), .zero))
        px.fill(cx + 2, base + 37, 3, 1, lit(rgb(70, 62, 60), .zero))
    }

    /// One of Hillside Town's houses: pale walls that take the Sun's colour, shuttered windows, a door, and a tiled
    /// roof that is hipped, gabled or flat. Or the cypress standing in a gap between two.
    private func drawHouse(_ b: Building, into px: inout Pixels) {
        var rng = SeededRandom(state: b.seed)
        let base = b.base ?? ground, top = base + b.height, dark = night > 0.15, glow = min(1, night * 1.6)
        let onRight = b.x + b.width / 2 < w / 2, side = onRight ? keyRight : keyLeft
        guard b.kind == .house else { // a cypress: a dark spindle, lit down the Sun's side
            for row in 0..<b.height {
                let wide = row > 1 && row < b.height - 3
                px.fill(b.x + (wide ? 0 : 1), base + row, wide ? 3 : 1, 1, lit(b.colour, .zero))
                if wide { px.plot(onRight ? b.x + 2 : b.x, base + row, lit(b.colour, side * 0.5 + keyTop * 0.2)) }
            }
            return
        }
        let tile = [rgb(196, 100, 70), rgb(176, 88, 62), rgb(206, 122, 84)].randomElement(using: &rng)!
        let shutter = lit([rgb(60, 110, 96), rgb(70, 96, 140), rgb(120, 78, 60), rgb(150, 60, 56)].randomElement(using: &rng)!, keyFront)
        let front = lit(b.colour, keyFront), glass = lit(b.colour * 0.4, .zero) + rgb(10, 14, 26) * night
        px.fill(b.x, base, b.width, b.height, front)
        px.fill(onRight ? b.x + b.width - 2 : b.x, base, 2, b.height, lit(b.colour, side, shade: 0.72))
        px.fill(b.x, base, b.width, 1, front * 0.7) // its shadow on the terrace
        let columns = (b.width - 3) / 4, door = Int.random(in: 0..<max(1, columns), using: &rng), shuttered = rng.next() % 2 == 0
        for storey in 0..<(b.height - 2) / 4 {
            for i in 0..<columns {
                let x = b.x + 2 + i * 4, y = base + 2 + storey * 4
                let (r1, r2, r3) = (Float.random(in: 0..<1, using: &rng), Float.random(in: 0..<1, using: &rng), Float.random(in: 0..<1, using: &rng))
                if storey == 0, i == door {
                    px.fill(x, base + 1, 2, 3, shutter * 0.7)
                    continue
                }
                let on = dark && isLit(r1, r2, r3, home: 0.5)
                px.fill(x, y, 2, 2, on ? mix(glass, mix(rgb(255, 190, 100), rgb(255, 226, 150), r1) * (0.6 + 0.4 * r2), glow) : glass)
                if noting { panes.append(Pane(x: x, y: y, w: 2, h: 2, count: 1, pitch: 4, on: on, lit: mix(glass, mix(rgb(255, 190, 100), rgb(255, 226, 150), r1) * (0.6 + 0.4 * r2), glow), dark: glass)) }
                if shuttered { px.fill(x - 1, y, 1, 2, shutter) }
            }
        }
        let roof = lit(tile, keyTop * 0.6), eaves = lit(tile * 0.74, .zero), ridge = lit(tile, keyTop, shade: 1.12)
        switch b.roof {
        case .setback: // flat, with a parapet
            px.fill(b.x, top, b.width, 1, lit(b.colour, keyTop, shade: 1.1))
        case .ledge: // a gable end toward us: wall up to the peak, under two slopes of tile
            for r in 0..<(b.width + 2) / 3 {
                let inset = r * 3 / 2
                px.fill(b.x + inset, top + r, b.width - inset * 2, 1, front)
                px.fill(b.x + inset - 1, top + r, 2, 1, roof)
                px.fill(b.x + b.width - inset - 1, top + r, 2, 1, eaves)
            }
        default: // hipped: eaves that overhang, then tiles stepping in to the ridge
            let rows = 3 + Int(rng.next() % 2)
            for r in 0..<rows { px.fill(b.x - 1 + r * 2, top + r, b.width + 2 - r * 4, 1, r == 0 ? eaves : r == rows - 1 ? ridge : roof) }
            if rng.next() % 3 == 0 { px.fill(b.x + 2, top + 1, 2, 3, lit(rgb(176, 156, 136), keyFront)) } // a chimney
        }
    }

    /// One of the Overlook's buildings, seen from above: its front wall with windows, its flat roof behind with a
    /// parapet, and whatever stands on the roof. Hazier the farther up the screen it stands.
    private func drawBlock(_ b: Building, into px: inout Pixels, zenith: RGB, horizon: RGB) {
        var rng = SeededRandom(state: b.seed)
        let base = b.base ?? ground, top = base + b.height, depth = b.pitch, dark = night > 0.15, glow = min(1, night * 1.6)
        let haze = Float(base) / Float(ground) * 0.5
        func tone(_ c: RGB) -> RGB { mix(c, horizon, haze) }
        let onRight = b.x + b.width / 2 < w / 2, side = min(1 + b.width / 12, 4), sideKey = onRight ? keyRight : keyLeft
        let front = tone(lit(b.colour, keyFront, shade: 0.8)), glass = tone(lit(b.colour * 0.4, .zero) + zenith * 0.16 + rgb(10, 14, 26) * night)
        px.fill(b.x, base, b.width, b.height, front)
        px.fill(onRight ? b.x + b.width - side : b.x, base, side, b.height, tone(lit(b.colour, sideKey, shade: 0.58)))
        let homes = rng.next() % 3 > 0, size = b.floor > 3 ? 2 : 1, share = officeShare
        for y in stride(from: base + 2, through: top - b.floor, by: b.floor) { // windows, lit a few neighbours at a time
            var x = b.x + 1 + (onRight ? 0 : side)
            while x < b.x + b.width - size - (onRight ? side : 0) {
                let run = Int.random(in: 1...3, using: &rng)
                let (r1, r2, r3) = (Float.random(in: 0..<1, using: &rng), Float.random(in: 0..<1, using: &rng), Float.random(in: 0..<1, using: &rng))
                let on = dark && (homes ? isLit(r1, r2, r3, home: 0.32) : r3 < share)
                let lamp = tone((homes ? mix(rgb(255, 190, 100), rgb(255, 226, 150), r1) : mix(rgb(160, 184, 216), rgb(200, 212, 224), r1)) * (0.55 + 0.4 * r2))
                for i in 0..<run where x + i * (size + 1) < b.x + b.width - size {
                    px.fill(x + i * (size + 1), y, size, b.floor - 1, on ? mix(glass, lamp, glow) : glass)
                }
                if noting { panes.append(Pane(x: x, y: y, w: size, h: b.floor - 1, count: min(run, max((b.x + b.width - size - x + size) / (size + 1), 1)), pitch: size + 1, on: on, lit: mix(glass, lamp, glow), dark: glass)) }
                x += run * (size + 1)
            }
        }
        // The roof: the sky lights it more than any wall, so by day it is the brightest thing in view.
        let surface = [rgb(92, 94, 104), rgb(150, 144, 132), rgb(128, 86, 72), rgb(104, 122, 112), rgb(160, 160, 156), rgb(116, 114, 118),
                       rgb(92, 94, 104), rgb(134, 128, 120)].randomElement(using: &rng)!
        let roof = tone(lit(surface, keyTop * 0.45))
        px.fill(b.x, top, b.width, depth, roof)
        px.fill(b.x, top, b.width, 1, tone(lit(surface, keyTop * 0.8, shade: 1.2))) // the parapet's near edge, lit
        px.fill(b.x, top + depth - 1, b.width, 1, roof * 0.82)                 // and its far one
        guard depth >= 5 else { return }
        let metal = tone(mix(rgb(70, 70, 80), rgb(14, 14, 22), night)), fromRight = keyRight.sum() >= keyLeft.sum()
        if b.roof == .antenna { // a steaming stack (its steam is a sprite: see `layOutOverlook`)
            let at = stack(on: b)
            px.fill(at.x - 1, at.y, 3, 4, tone(lit(rgb(126, 128, 134), keyFront)))
            px.fill(at.x - 2, at.y + 4, 5, 1, metal)
        }
        for slot in 0..<b.width / 11 { // what stands on it, each with a shadow away from the Sun
            let x = b.x + 3 + slot * 11 + Int.random(in: 0...3, using: &rng), y = top + 1 + Int.random(in: 0...max(0, depth - 5), using: &rng)
            let shadow = roof * 0.7
            switch rng.next() % 7 {
            case 0:
                px.fill(fromRight ? x - 3 : x + 4, y, 3, 2, shadow)
                drawTank(into: &px, x: x, y: y, legs: metal)
            case 1: // a stair head
                px.fill(fromRight ? x - 2 : x + 5, y, 2, 2, shadow)
                px.fill(x, y, 5, 3, front)
                px.fill(x, y + 3, 5, 2, roof)
                px.fill(x + 2, y, 1, 2, glass)
            case 2: // air conditioning
                px.fill(fromRight ? x - 1 : x + 3, y, 1, 1, shadow)
                px.fill(x, y, 3, 2, tone(lit(rgb(190, 192, 196), keyTop * 0.6)))
                px.fill(x, y, 3, 1, tone(lit(rgb(120, 124, 130), .zero)))
            case 3: // a skylight
                px.fill(x, y, 4, 2, dark && rng.next() % 2 == 0 ? mix(glass, rgb(255, 214, 150), glow * 0.7) : tone(zenith * 0.8 + 0.1))
            case 4: // a roof garden
                px.fill(x, y, 6, 3, tone(lit(rgb(84, 126, 80), keyTop * 0.5)))
                px.plot(x + 1, y + 1, tone(lit(rgb(130, 160, 96), keyTop * 0.5)))
                px.plot(x + 4, y + 2, tone(lit(rgb(130, 160, 96), keyTop * 0.5)))
            case 5: // solar panels
                px.fill(x, y, 6, 2, tone(lit(rgb(44, 60, 104), keyTop * 0.4)))
                for i in [1, 3, 5] { px.plot(x + i, y + 1, tone(lit(rgb(90, 112, 160), keyTop * 0.4))) }
            default: break // bare roof
            }
        }
    }

    /// The roof the Overlook looks out from, along the bottom of the screen where the Dock sits: a dark parapet, a
    /// big water tank at one end, an aerial and two vents.
    private func drawRooftop(into px: inout Pixels) {
        let wall = lit(rgb(64, 60, 66), keyFront), coping = lit(rgb(110, 104, 106), keyTop * 0.6, shade: 1.1), dark = lit(rgb(40, 38, 44), .zero)
        // Far off, an expressway on piers across the foot of the skyline, for the traffic.
        let concrete = mix(lit(rgb(150, 150, 146), keyTop * 0.4), behind, 0.45)
        px.fill(0, ground + 5, w, 1, concrete)
        for x in stride(from: 5, to: w, by: 13) { px.fill(x, ground + 1, 1, 4, concrete * 0.8) }
        px.fill(0, 0, w, 13, wall)
        px.fill(0, 13, w, 2, coping)
        for x in stride(from: 0, to: w, by: 16) { px.fill(x, 0, 1, 13, dark) } // joints
        let tx = w * 6 / 100 // the tank: staves and hoops on a steel frame
        for x in [tx + 2, tx + 12, tx + 22] { px.fill(x, 15, 1, 12, dark) }
        px.fill(tx, 26, 26, 1, dark)
        for row in 0..<22 { px.fill(tx, 27 + row, 26, 1, lit(rgb(124, 86, 62), keyFront, shade: row % 7 == 3 ? 0.55 : 0.85)) }
        px.fill(tx + (keyRight.sum() >= keyLeft.sum() ? 22 : 0), 27, 4, 22, lit(rgb(124, 86, 62), max(keyRight, keyLeft), shade: 0.7))
        for r in 0..<5 { px.fill(tx - 1 + r * 3, 49 + r, 28 - r * 6, 1, lit(rgb(96, 68, 52), keyTop * 0.5)) } // its conical lid
        for x in [w * 31 / 100, w * 58 / 100] { // two steaming stacks: a pipe with a rain cap
            px.fill(x, 15, 3, 9, lit(rgb(120, 124, 130), keyFront))
            px.fill(x + (keyRight.sum() >= keyLeft.sum() ? 2 : 0), 15, 1, 9, lit(rgb(120, 124, 130), max(keyRight, keyLeft), shade: 0.7))
            px.fill(x - 1, 25, 5, 1, dark)
            px.fill(x, 26, 3, 1, dark)
        }
        let ax = w * 44 / 100 // an aerial
        px.fill(ax, 15, 1, 18, dark)
        for (y, half) in [(30, 4), (27, 3), (24, 2)] { px.fill(ax - half, y, half * 2 + 1, 1, dark) }
    }

    /// Hillside Town's harbour, in front of the houses: the quay with its lamps, the breakwater and its lighthouse,
    /// and far out a couple of sails.
    private func drawHarbour(into px: inout Pixels) {
        let quayTop = harbour + 4, end = slope.firstIndex { $0 <= 0.5 } ?? w, pier = w * 86 / 100
        let stone = lit(rgb(176, 166, 146), keyFront), lamp = rgb(255, 222, 160), glow = min(1, night * 1.6)
        px.fill(0, harbour, end + 2, 4, stone)
        px.fill(0, quayTop - 1, end + 2, 1, lit(rgb(196, 188, 170), keyTop))
        px.fill(0, harbour, end + 2, 1, stone * 0.55)
        px.fill(end + 2, harbour, pier - end - 2, 3, stone * 0.8) // the breakwater, lower and rougher
        px.fill(end + 2, harbour, pier - end - 2, 1, stone * 0.5)
        for x in stride(from: end + 4, to: pier, by: 5) { px.plot(x, harbour + 3, stone * 0.7) }
        for x in stride(from: 9, to: end, by: 18) { // lamps along the quay
            px.fill(x, quayTop, 1, 5, lit(rgb(60, 62, 68), .zero))
            px.plot(x, quayTop + 5, mix(rgb(120, 120, 112), lamp, night))
            guard night > 0.3 else { continue }
            for dy in -2...2 { for dx in -2...2 where dx * dx + dy * dy <= 5 { px.plot(x + dx, quayTop + 5 + dy, lamp, 0.22 * night) } }
        }
        // The lighthouse at the breakwater's end: white with two red bands, a gallery and a lantern.
        let lx = w * 84 / 100, white = rgb(238, 236, 228)
        px.fill(lx - 1, harbour + 3, 7, 2, stone)
        for row in 0..<22 {
            let paint = (row / 5) % 2 == 1 ? rgb(190, 62, 54) : white
            px.fill(lx, harbour + 5 + row, 5, 1, lit(paint, keyFront))
            px.fill(lx + (lx < w / 2 ? 4 : 0), harbour + 5 + row, 1, 1, lit(paint, lx < w / 2 ? keyRight : keyLeft, shade: 0.72))
        }
        px.fill(lx - 1, harbour + 27, 7, 1, lit(rgb(60, 62, 68), .zero))
        px.fill(lx + 1, harbour + 28, 3, 3, mix(lit(rgb(90, 110, 120), .zero), lamp, glow * 0.6))
        px.fill(lx, harbour + 31, 5, 1, lit(rgb(170, 60, 52), keyTop * 0.5))
        px.fill(lx + 2, harbour + 32, 1, 2, lit(rgb(60, 62, 68), .zero))
        for x in [w * 72 / 100, w * 94 / 100] { // sails, hull down on the horizon
            px.fill(x, ground, 2, 1, lit(white * 0.7, .zero), 0.99) // 0.99, like the far shore: see the water's shader
            px.fill(x, ground + 1, 1, 3, lit(white, keyFront), 0.99)
            px.fill(x + 1, ground + 1, 1, 2, lit(white, keyFront), 0.99)
        }
    }

    /// The Airport, in front of the far skyline and nearest last: trees along the airfield's far side, the hangars,
    /// the terminal and the control tower, the apron under its floodlights, the taxiway, the runway and the sea wall.
    private func drawAirfield(into px: inout Pixels, zenith: RGB, horizon: RGB) {
        let field = waterRows, base = apron + 4, dark = night > 0.15, glow = min(1, night * 1.6), lamp = rgb(255, 226, 170)
        let metal = mix(rgb(84, 88, 98), rgb(16, 16, 24), night)
        // The ground: grass from the sea wall back to the trees, the apron's concrete, two strips of tarmac.
        let grass = snowy(lit(season?.grass(rgb(116, 134, 84)) ?? rgb(116, 134, 84), keyTop * 0.5))
        px.fill(0, field, w, ground - field, grass)
        var rng = SeededRandom(state: 85)
        var x = -2
        while x < w { // trees along the far side
            let r = Int.random(in: 2...4, using: &rng)
            // Two in three are broadleaves, with the season on.
            let leaf = season.flatMap { Self.chance(x, 1, 85) < 0.65 ? $0.dab(UInt64(x + 700), summer: rgb(62, 98, 60), wood: rgb(114, 104, 100)).colour : nil } ?? rgb(52, 84, 58)
            for dy in 0...r { px.fill(x - r + dy / 2, ground - 2 + dy, (r - dy / 2) * 2 + 1, 1, lit(leaf * (dy == r ? 1.2 : 1), keyTop * 0.3)) }
            x += Int.random(in: 3...7, using: &rng)
        }
        px.fill(0, taxiway + 2, w * 82 / 100, base - taxiway - 2, mix(lit(rgb(168, 166, 158), keyTop * 0.5), rgb(40, 40, 52), night * 0.8))

        // Hangars: a wide door under a shallow curved roof, one of them open and lit at night.
        for (i, hx) in [w * 3 / 100, w * 13 / 100].enumerated() {
            let wide = w * 9 / 100, wall = [rgb(176, 180, 186), rgb(160, 170, 160)][i]
            px.fill(hx, base, wide, 11, lit(wall, keyFront))
            for r in 0..<4 { px.fill(hx + r * r, base + 11 + r, wide - 2 * r * r, 1, lit(wall * 0.9, keyTop, shade: 1.05)) }
            let door = dark && i == 1 ? mix(lit(wall * 0.5, .zero), rgb(255, 214, 150), glow * 0.7) : lit(wall * 0.55, .zero)
            px.fill(hx + 4, base, wide - 8, 9, door)
            for dx in stride(from: hx + 4, to: hx + wide - 4, by: 5) { px.fill(dx, base, 1, 9, lit(wall * 0.42, .zero)) }
        }

        // The terminal: a long glass front under a white roof, with a taller hall in the middle.
        let (left, right) = (terminal.lowerBound, terminal.upperBound), hall = (left + right) / 2 - 24..<(left + right) / 2 + 24
        var lights = SeededRandom(state: 86)
        func glazing(_ x0: Int, _ x1: Int, _ y: Int, _ rows: Int, share: Float) {
            for row in 0..<rows { // mirroring the sky at our backs by day
                px.fill(x0, y + row, x1 - x0, 1, mix(mix(behind, zenith, 0.3 + 0.7 * Float(row) / Float(rows)) * 0.8, lit(rgb(110, 156, 176), keyFront), 0.4))
            }
            for bay in stride(from: x0, to: x1, by: 6) { // and lit from inside after dark, a few bays at a time
                let r = Float.random(in: 0..<1, using: &lights)
                if dark, r < share { px.fill(bay + 1, y, min(5, x1 - bay - 1), rows, mix(rgb(255, 206, 130), rgb(255, 232, 180), r / share), glow * (0.55 + 0.35 * r)) }
                px.fill(bay, y, 1, rows, .zero, 0.25)
            }
        }
        // It never closes, but half its lights go off in the small hours.
        let open: Float = hour >= 5 && hour < 23.5 ? 0.9 : 0.45
        px.fill(left, base, right - left, 2, lit(rgb(150, 150, 146), keyFront))
        glazing(left, right, base + 2, 8, share: open)
        px.fill(left - 2, base + 10, right - left + 4, 2, lit(rgb(232, 232, 226), keyFront, shade: 0.8))
        px.fill(left - 2, base + 12, right - left + 4, 1, lit(rgb(240, 240, 234), keyTop, shade: 1.1))
        px.fill(hall.lowerBound, base + 13, hall.count, 1, lit(rgb(150, 150, 146), keyFront))
        glazing(hall.lowerBound, hall.upperBound, base + 14, 5, share: open)
        for r in 0..<3 { px.fill(hall.lowerBound - 2 + r * 3, base + 19 + r, hall.count + 4 - r * 6, 1, lit(rgb(240, 240, 234), keyTop, shade: r == 2 ? 1.1 : 0.9)) }
        for vent in [left + 14, left + 30, right - 20] { px.fill(vent, base + 13, 6, 2, lit(rgb(170, 172, 176), keyFront, shade: 0.85)) }

        // The control tower: a concrete shaft, a cab of dark glass leaning out under its roof, and the beacon's mast.
        let tx = controlTower, concrete = rgb(196, 192, 182), onRight = tx < w / 2
        px.fill(tx - 2, base, 5, 44, lit(concrete, keyFront))
        px.fill(onRight ? tx + 2 : tx - 2, base, 1, 44, lit(concrete, onRight ? keyRight : keyLeft, shade: 0.72))
        for y in stride(from: base + 6, to: base + 40, by: 8) { px.fill(tx - 1, y, 1, 3, lit(concrete * 0.5, .zero)) }
        for (r, half) in [(44, 3), (45, 4), (46, 5)] { px.fill(tx - half, base + r, half * 2 + 1, 1, lit(concrete * 0.9, keyFront)) }
        let cab = mix(mix(behind, zenith, 0.6) * 0.5, rgb(20, 44, 40), 0.4)
        for r in 0..<5 { px.fill(tx - 6 - r / 2, base + 47 + r, 13 + r / 2 * 2, 1, dark ? mix(cab, rgb(150, 190, 160), glow * 0.22) : cab) }
        for mx in [tx - 3, tx, tx + 3] { px.fill(mx, base + 47, 1, 5, .zero, 0.35) }
        px.fill(tx - 9, base + 52, 19, 1, lit(rgb(232, 232, 226), keyTop, shade: 1.1))
        px.fill(tx - 4, base + 53, 9, 2, lit(concrete * 0.85, keyFront))
        px.fill(tx, base + 55, 1, 6, metal)
        px.fill(tx + 3, base + 55, 1, 3, metal)
        px.plot(tx + 3, base + 58, rgb(255, 60, 50), night)

        // Floodlights over the stands: a mast between each pair, and at night a pool of light on the apron under it.
        for mx in (stands + [stands.last! + stands[1] - stands[0]]).map({ $0 - (stands[1] - stands[0]) / 2 }) {
            px.fill(mx, base - 1, 1, 22, metal)
            px.fill(mx - 2, base + 21, 5, 1, metal)
            px.fill(mx - 2, base + 20, 5, 1, mix(rgb(200, 200, 196), lamp, night))
            guard night > 0.3 else { continue }
            for (rx, a) in [(30, 0.1), (20, 0.1), (11, 0.12)] as [(Int, Float)] {
                for dy in 0...5 { let reach = rx * (6 - dy) / 6; px.fill(mx - reach, apron - 1 + dy, reach * 2 + 1, 1, lamp, a * night) }
            }
            for dy in -1...1 { px.fill(mx - 3, base + 20 + dy, 7, 1, lamp, 0.25 * night) }
        }

        // The taxiway, with a yellow line down it and blue lights along its edges.
        let tarmac = mix(rgb(86, 88, 96), rgb(20, 20, 30), night)
        px.fill(0, taxiway - 1, w, 3, tarmac)
        px.fill(0, taxiway, w, 1, mix(rgb(214, 190, 90), tarmac, 0.55 + 0.3 * night))
        for lx in stride(from: 4, to: w, by: 10) where dark {
            px.plot(lx, taxiway - 1, rgb(70, 120, 255), glow)
            px.plot(lx + 5, taxiway + 1, rgb(70, 120, 255), glow * 0.8)
        }
        // A windsock on the grass beyond the apron: streaming downwind, fully out at 28 km/h (a real one's 15 knots)
        // and drooping as the wind drops; limp when there's no wind to go by.
        let along = windAlong ?? 0, reach = min(6, Int(abs(along) / 28 * 6)), sx = w * 91 / 100, top = taxiway + 11
        px.fill(sx, taxiway + 2, 1, 10, metal)
        for i in 0..<6 {
            let out = min(i, reach), down = i - out // so far along the wind, then hanging
            let paint = lit(i / 2 % 2 == 0 ? rgb(238, 120, 44) : rgb(238, 236, 228), keyFront)
            px.plot(sx + (along > 0 ? -1 - out : 1 + out), top - down, paint)
            if i < 3 { px.plot(sx + (along > 0 ? -1 - out : 1 + out), top - down - 1, paint) }
        }
        px.plot(sx, top + 1, mix(metal, lamp, night))
        // The grass between the runway and the taxiway: signs that light up.
        for sx in [w * 22 / 100, w * 47 / 100, w * 81 / 100] {
            px.fill(sx, taxiway - 3, 3, 1, mix(rgb(214, 190, 60), rgb(255, 220, 110), night))
            px.plot(sx + 3, taxiway - 3, mix(rgb(170, 50, 44), rgb(255, 70, 60), night))
        }
        // The runway: white lines along its edges and dashes down the middle, rubber where the wheels come down, and
        // at night white lights along both edges.
        let asphalt = mix(rgb(66, 68, 76), rgb(14, 14, 22), night), paint = mix(rgb(226, 226, 220), rgb(96, 98, 112), night)
        px.fill(0, field + 4, w, 6, asphalt)
        px.fill(0, field + 4, w, 1, paint, 0.55)
        px.fill(0, field + 9, w, 1, paint, 0.4)
        for dx in stride(from: 3, to: w, by: 14) { px.fill(dx, runway + 1, 7, 1, paint, 0.7) }
        for share in [0.3, 0.7] as [Float] { // the touchdown zones
            let cx = Int(Float(w) * share)
            px.fill(cx - 24, runway, 48, 2, .zero, 0.22)
            for dx in [-18, -6, 6, 18] { px.fill(cx + dx - 2, runway + 2, 4, 1, paint, 0.7) }
        }
        for lx in stride(from: 2, to: w, by: 12) where dark {
            px.plot(lx, field + 4, rgb(255, 244, 214), glow)
            px.plot(lx + 6, field + 9, rgb(255, 244, 214), glow * 0.7)
        }
        // The sea wall: rough stone, dark and wet where it meets the water.
        let stone = lit(rgb(132, 128, 120), keyFront)
        px.fill(0, field, w, 4, stone)
        px.fill(0, field + 3, w, 1, lit(rgb(160, 156, 146), keyTop))
        px.fill(0, field, w, 1, stone * 0.5)
        for sx in 0..<w where rng.next() % 3 == 0 { px.plot(sx, field + 1 + Int(rng.next() % 2), stone * 0.78) }
    }

    /// The parks in the waterfront's gaps: a hedge and a few round trees, lit from the Sun's side.
    private func drawParks(into px: inout Pixels) {
        let leaf = rgb(72, 118, 70), fromRight = keyRight.sum() >= keyLeft.sum()
        let (bright, mid, shade) = (lit(leaf, keyTop, shade: 1.1), lit(leaf * 0.85, .zero), lit(leaf * 0.62, .zero))
        for park in parks {
            var rng = SeededRandom(state: UInt64(park.x + 1000))
            px.fill(park.x, ground, park.width, 2, shade) // hedge
            var x = park.x + 4
            while x < park.x + park.width - 2 {
                let r = Int.random(in: 3...5, using: &rng), cy = ground + 3 + r + Int.random(in: 0...2, using: &rng)
                if let season { // the same tree, as the day of the year has it
                    drawTree(into: &px, season, x: x, foot: ground, cy: cy, r: r, seed: UInt64(x + 5000))
                    x += r * 2 - 1 + Int.random(in: 0...2, using: &rng)
                    continue
                }
                px.fill(x, ground, 1, cy - ground, lit(rgb(84, 62, 48), .zero))
                for dy in -r...r {
                    for dx in -r...r where dx * dx + dy * dy <= r * r + 1 {
                        let facing = Float(fromRight ? dx : -dx) + Float(dy) * 1.2 // toward the light, and up
                        px.plot(x + dx, cy + dy, facing > Float(r) * 0.5 ? bright : facing < -Float(r) * 0.6 ? shade : mid)
                    }
                }
                x += r * 2 - 1 + Int.random(in: 0...2, using: &rng)
            }
        }
    }

    // MARK: - Seasons

    /// The time of year whatever grows is drawn in, as of the last repaint: nil with Settings' Follow the seasons off,
    /// which draws the fixed summer the city had before it. Every repaint takes it afresh, so the picture follows the
    /// date through the weeks with nothing to rebuild, and everything in it turns over days.
    private var season: Season?
    /// The Waterfront's street trees as last painted, left to right, for whatever settles on them: each trunk's
    /// column and the row its foot stands on, its crown's middle row and radius, and how much of the crown is in
    /// leaf or blossom (0 bare to 1). Empty in every other city, and with Follow the seasons off.
    private(set) var streetTrees: [(x: Int, foot: Int, cy: Int, r: Int, cover: Float)] = []
    /// The city's painting as last repainted, everything but the sky and what moves, for the tests.
    var painted: CGImage? { backdrop.texture?.cgImage() }
    /// The keys of the rows Settings lists, with the looks that aren't ready hidden or offered, for the tests: `knobs`
    /// itself is worked out once, from the `unfinished` default as it was then.
    nonisolated static func rows(offeringUnfinished offered: Bool) -> [String] {
        cityKnobs.filter { offered || !unfinished.contains($0.0) }.map(\.1.key)
    }
    /// Every setting that isn't ready, at 0, for the tests: stored with `unfinished`, they draw the city as it was
    /// before any of them, whichever of them stand at something else by default.
    nonisolated static var unfinishedOff: [String: Double] {
        Dictionary(uniqueKeysWithValues: cityKnobs.filter { unfinished.contains($0.0) }.map { ($0.1.key, 0) } + [("city.life", 0)])
    }
    /// Whether the life that has no setting of its own is drawn (single windows changing, a ship's wake): with the
    /// looks that aren't ready, unless `city.life` is stored 0. Only the tests store it (`unfinishedOff`), to compare
    /// the city with what it was; it is no row in Settings, and goes when these are unhidden.
    nonisolated private static var offersLife: Bool { offersUnfinished && UserDefaults.standard.object(forKey: "city.life") as? Double != 0 }

    /// The day Settings previews, at the time of day it is now, or at the hour Settings previews: all of the date,
    /// so the Sun, the Moon and the stars are that day's as well as the trees. (Pixel Railway's moves its season only.)
    private var previewed: Date {
        let calendar = Calendar.current, today = Date(), midnight = calendar.startOfDay(for: today)
        let newYear = calendar.date(from: calendar.dateComponents([.year], from: today)) ?? midnight
        let day = calendar.date(byAdding: .day, value: Int(knob(.day)), to: newYear) ?? midnight
        return day.addingTimeInterval(knob(.previewTime) > 0.5 ? knob(.previewHour) * 3600 : today.timeIntervalSince(midnight))
    }

    /// A fixed random number in 0..<1 for a place and a seed.
    nonisolated static func chance(_ a: Int, _ b: Int, _ seed: UInt64) -> Float {
        var z = seed &+ UInt64(truncatingIfNeeded: a) &* 0x9E37_79B9_7F4A_7C15 &+ UInt64(truncatingIfNeeded: b) &* 0xD1B5_4A32_D192_ED03
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return Float((z ^ (z >> 31)) >> 40) / 16_777_216
    }

    /// The time of year for whatever grows: a white oak's calendar moved for the latitude (`Phenology`), as Pixel
    /// Railway takes its seasons, with its grass and two of its crops. Everything here is a smooth function of the
    /// day, the turn of the year included, so a city left running never steps from one picture to the next.
    struct Season {
        /// The day of the year as a northern tree sees it (half a year on south of the equator), with the time of
        /// day as a fraction.
        let day: Float
        /// The oak's buds break, its leaves reach full size, colour starts and peaks, and it's bare.
        let breaks: Float, full: Float, onset: Float, peak: Float, bare: Float
        /// How green the grass is, 0 dormant to 1.
        let green: Float
        /// Days since noon on 24 November by the calendar, whatever the hemisphere: the lights go up in the street
        /// trees over the week from then, and come down over the week from 2 January.
        let festive: Float
        /// A field of winter wheat and one of maize today.
        let wheat: RGB, maize: RGB
        /// The Foothills' two kinds of broadleaf stand among the conifers of its nearest ridge.
        private(set) var stands: [RGB] = []

        init(_ date: Date, latitude: Double) {
            // To the nearest degree, as Pixel Railway takes it: every location fix comes back a few metres different.
            let latitude = latitude.rounded(), oak = Phenology.whiteOak.moved(latitude: latitude, warmer: 0)
            let d = Phenology.day(date, latitude: latitude)
            (day, breaks, full) = (Float(d), Float(oak.breaks), Float(oak.full))
            (onset, peak, bare) = (Float(oak.onset), Float(oak.peak), Float(oak.bare))
            green = Float(Phenology.greenness(day: d, oak))
            let strung = Calendar.current.nextDate(after: date, matching: DateComponents(month: 11, day: 24, hour: 12),
                                                   matchingPolicy: .nextTime, direction: .backward)
            festive = strung.map { Float(date.timeIntervalSince($0) / 86400) } ?? 999
            // Pixel Railway's crop years (`RailSeason.field`), which are northern Illinois': moved with the oak's
            // spring in the first half of the year and its autumn in the second, the one easing into the other
            // through the summer (its own switch on 19 July un-harvests the wheat for a week).
            let moved = d - Double(mix(Float(oak.breaks - 115), Float(oak.bare - 318), smoothstep(160, 240, Float(d))))
            let fields = RailSeason(day: (moved + 365).truncatingRemainder(dividingBy: 365), breaks: 115, full: 144, onset: 278, peak: 301,
                                    bare: 318, green: 1, snow: false)
            (wheat, maize) = (fields.field(maize: false) / 255, fields.field(maize: true) / 255)
            stands = ([0.9, 0.6] as [Float]).map { dab(7, summer: rgb(78, 106, 74), wood: rgb(124, 112, 102), hue: $0, blossoms: false).colour }
        }

        /// A broadleaf on this day: the colour of its leaves and how much of its crown they fill (0 bare to 1), and
        /// the colour of its blossom and how much of the crown that fills. Each tree runs up to six days early or
        /// late and turns its own colour (wine, orange or yellow, as Pixel Railway's do, unless `hue` picks); one in
        /// three blossoms pink or white for a fortnight before its leaves break. A leaf that is `summer`'s green
        /// opens lime, and browns as it falls.
        func crown(_ seed: UInt64, summer: RGB, hue pick: Float? = nil, blossoms: Bool? = nil) -> (leaf: RGB, cover: Float, blossom: RGB, bloom: Float) {
            var d = day - (PixelCity.chance(1, 0, seed) - 0.5) * 12
            if d < breaks - 20 { d += 365 } // the start of the year is the end of the autumn before it
            let blossom = PixelCity.chance(4, 0, seed) < 0.6 ? rgb(236, 170, 192) : rgb(246, 204, 216)
            guard d > (full + onset) / 2 else {
                let bloom = blossoms ?? (PixelCity.chance(3, 0, seed) < 0.34) ? smoothstep(breaks - 14, breaks - 9, d) * (1 - smoothstep(breaks + 1, breaks + 7, d)) : 0
                return (mix(rgb(140, 156, 62), summer, smoothstep(full - 8, full + 20, d)), smoothstep(breaks, breaks + 18, d), blossom, bloom)
            }
            let h = pick ?? PixelCity.chance(2, 0, seed), hue = h < 0.4 ? rgb(164, 54, 40) : h < 0.75 ? rgb(206, 108, 36) : rgb(220, 172, 52)
            let turned = mix(mix(summer, hue, smoothstep(onset, peak, d)), rgb(152, 122, 90), 0.6 * smoothstep(peak, bare + 6, d))
            return (turned, 1 - smoothstep(peak - 4, bare, d), blossom, 0)
        }

        /// A broadleaf too small or too far off for a crown of its own, as one colour: its leaves', greyed toward
        /// its bare `wood` as they thin, or its blossom's; and how much of it is out, 0 bare to 1.
        func dab(_ seed: UInt64, summer: RGB, wood: RGB, hue: Float? = nil, blossoms: Bool? = nil) -> (colour: RGB, out: Float) {
            let c = crown(seed, summer: summer, hue: hue, blossoms: blossoms)
            return (mix(mix(wood, c.leaf, c.cover), c.blossom, c.bloom), max(c.cover, c.bloom))
        }

        /// Grass that is `lush` in summer: dormant straw greening with the season, olive through autumn's colour,
        /// which whatever is left of it keeps into the new year, until spring's begins.
        func grass(_ lush: RGB) -> RGB {
            let autumn = day > 200 ? smoothstep(onset - 10, peak, day) : day < breaks - 24 ? 1 : 0
            return mix(mix(rgb(160, 148, 104), lush, green), rgb(128, 136, 76), autumn * green)
        }

        /// A field of the Foothills' valley through its year, from the colour it has in the fixed summer: the pale
        /// gold is winter wheat and the tan maize; the two greens are pasture and meadow, which go as grass does.
        // ponytail: the crops are known by `drawPlain`'s own two colours; a field given another there goes as grass does
        func field(_ summer: RGB) -> RGB { summer == rgb(176, 166, 100) ? wheat : summer == rgb(152, 132, 88) ? maize : grass(summer) }

        /// How far up the Foothills' mountains the snow line stands, as a share of the sky above the ground (0.47 in
        /// the fixed picture): lowest at the start of March, when the winter's snow is deepest, and highest at the
        /// end of August, when only the tops keep any.
        var snowLine: Float { mix(0.2, 0.64, 0.5 - 0.5 * cos(2 * .pi * (day - 60) / 365)) }

        /// What stands on the Foothills' forested ridge at this column, this many rows up it, where the fixed
        /// picture has only conifers: one of the two broadleaf stands, or winter's snow lying in the trees above
        /// `snowAt`. Nil for the conifers themselves.
        func forest(_ x: Int, _ row: Int, snowAt: Float) -> RGB? {
            let f = Float(x), g = Float(row)
            if g > snowAt - 22 { return rgb(170, 184, 188) }
            guard sin(f * 0.09 + 1.3 * sin(g * 0.21)) * sin(g * 0.17 + f * 0.05 + 2) > 0.3 else { return nil }
            return stands[sin(f * 0.031 + g * 0.07) > 0 ? 0 : 1]
        }

        /// Whether this street tree carries a string of lights: through December by the calendar, each strung at
        /// noon on a day of its own in the week before and taken down at noon in the week after New Year's Day, so
        /// none ever appears or goes out in the dark.
        // ponytail: only a bare tree shows them, so there are none south of the equator, where December's are in leaf
        func strung(_ seed: UInt64) -> Bool {
            let own = (PixelCity.chance(5, 0, seed) * 7).rounded(.down)
            return festive >= own && festive < 39 + own
        }
    }

    /// A round tree as the season has it, its trunk standing at (`x`, `foot`) and its crown `r` round `cy`, lit from
    /// the Sun's side and from above as the parks' trees always were. Leaves come and go two pixels by two, in
    /// clumps (one at a time they read as dither, not as a thinning crown), and so does blossom, over a fan of bare
    /// limbs. One on the `street` takes a little of the street lamps' light after dark, as the walkers do, and in
    /// its weeks of the year carries a string of warm lights through its bare crown. Returns how much of the crown
    /// is out, 0 bare to 1.
    @discardableResult
    private func drawTree(into px: inout Pixels, _ season: Season, x: Int, foot: Int, cy: Int, r: Int, seed: UInt64,
                          leaf: RGB = rgb(72, 118, 70), street: Bool = false) -> Float {
        let fromRight = keyRight.sum() >= keyLeft.sum(), look = season.crown(seed, summer: leaf)
        // ponytail: the same lamp light on every street tree, however far it stands from a lamp, as the walkers have it
        let lamps = rgb(255, 214, 150) * (street ? 0.3 * night : 0)
        func tone(_ colour: RGB, _ key: RGB, shade: Float = 1) -> RGB { pointwiseMin(lit(colour, key, shade: shade) + colour * lamps, .one) }
        px.fill(x, foot, 1, cy - foot, tone(rgb(84, 62, 48), .zero))
        if look.cover < 1 {
            let twig = tone(rgb(98, 80, 68), .zero), limbs = r >= 5 ? 7 : 5
            for limb in 0..<limbs { // from a fork half way down the crown out to its rim, no two trees' quite alike
                let angle = (10 + 160 * (Float(limb) + (Self.chance(limb, 7, seed) - 0.5) * 0.5) / Float(limbs - 1)) * .pi / 180
                let reach = Float(r) * (0.8 + 0.2 * Self.chance(limb, 8, seed))
                let (ex, ey) = (reach * cos(angle), reach * sin(angle) + Float(r / 2))
                for step in 0...r * 2 {
                    let t = Float(step) / Float(r * 2), tx = x + Int((ex * t).rounded()), ty = cy - r / 2 + Int((ey * t).rounded())
                    px.plot(tx, ty, twig)
                }
            }
            // The lights, coming on through dusk: one pixel in five of the crown's upper three quarters, none beside
            // another (side by side or corner to corner they read as a checkerboard, not as points of light).
            let glow = street && season.strung(seed) ? smoothstep(0.2, 0.6, night) : 0, turn = Int(seed % 5)
            for dy in -r / 2...r where glow > 0 {
                for dx in -r...r where dx * dx + dy * dy <= r * r && (dx + 2 * dy + turn + 40) % 5 == 0 { px.plot(x + dx, cy + dy, rgb(255, 222, 150), glow) }
            }
        }
        guard max(look.cover, look.bloom) > 0 else { return 0 }
        // Blossom shades to a deeper pink, not to the grey a leaf's shade would make of it, which read as a boulder.
        let leaves = (tone(look.leaf, keyTop, shade: 1.1), tone(look.leaf * 0.85, .zero), tone(look.leaf * 0.62, .zero))
        let petals = (tone(mix(look.blossom, .one, 0.4), keyTop * 0.5), tone(look.blossom, keyTop * 0.2), tone(mix(look.blossom, rgb(184, 104, 140), 0.6), .zero))
        for dy in -r...r {
            for dx in -r...r where dx * dx + dy * dy <= r * r + 1 {
                let clump = look.cover >= 1 ? 0 : Self.chance((dx + 16) >> 1, (dy + 16) >> 1, seed)
                guard clump < max(look.cover, look.bloom) else { continue }
                let (bright, mid, shade) = clump < look.cover ? leaves : petals
                let facing = Float(fromRight ? dx : -dx) + Float(dy) * 1.2 // toward the light, and up
                px.plot(x + dx, cy + dy, facing > Float(r) * 0.5 ? bright : facing < -Float(r) * 0.6 ? shade : mid)
            }
        }
        return max(look.cover, look.bloom)
    }

    /// Trees along the Waterfront's far pavement, two between each pair of lamps, which `drawStreet` stands every
    /// 46 pixels from column 12 (sixteen trees across a 16:10 screen): its parks alone are too small for the year to
    /// show. They carry lights in December.
    private func drawStreetTrees(into px: inout Pixels, _ season: Season) {
        for lamp in stride(from: 12 - 46, to: w, by: 46) {
            for x in [lamp + 16, lamp + 32] {
                let r = Self.chance(x, 9, 31) < 0.6 ? 4 : 5, foot = streetBase + 23, cy = streetBase + 28 + r
                guard x + r >= 0, x - r < w else { continue }
                let cover = drawTree(into: &px, season, x: x, foot: foot, cy: cy, r: r, seed: UInt64(x + 9000), street: true)
                streetTrees.append((x, foot, cy, r, cover))
            }
        }
    }

    /// One of the valley's far-off trees as a broadleaf, where the fixed picture's are all evergreen: a dab three
    /// pixels wide in its season's colour, or a cross of bare twigs.
    private func drawFarTree(into px: inout Pixels, _ season: Season, x: Int, y: Int, light: RGB) {
        let look = season.dab(UInt64(x * 400 + y), summer: rgb(62, 104, 60), wood: rgb(98, 80, 68)), colour = lit(look.colour, light)
        px.fill(x + 1, y, 1, 3, colour)
        px.fill(x, y + 1, 3, 1, colour)
        if look.out >= 0.5 { px.fill(x, y, 3, 2, colour) }
    }

    /// The quay wall the waterfront's street runs along: dressed stone, dark and wet where it meets the water.
    private func drawQuay(into px: inout Pixels) {
        let stone = lit(rgb(150, 142, 130), keyFront)
        px.fill(0, waterRows, w, quay, stone)
        px.fill(0, waterRows + quay - 1, w, 1, lit(rgb(172, 164, 150), keyTop)) // coping
        px.fill(0, waterRows, w, 1, stone * 0.55)
        for course in 0...1 {
            for x in stride(from: course * 7, to: w, by: 14) { px.fill(x, waterRows + 1 + course * 2, 1, 2, stone * 0.82) }
        }
    }

    /// The Foothills' mountains, far ridge first, hazier with distance. A face is sunlit or in shade by which way it
    /// slopes, read from the ridge line above it over a span that widens downhill, so shadows run down from the
    /// peaks in streaks. The Sun counts as higher the higher up a face is: the tops glow after the valley is in shade.
    private func drawMountains(into px: inout Pixels, horizons: [RGB]) {
        let tallest = ridges[0].max() ?? 1, snowLine = Float(h - ground) * (season?.snowLine ?? 0.47)
        // What the Sun and Moon add to faces at each height above the ground.
        let light = (0...Int(tallest) + 1).map { row in
            let lift = 5 * Double(row) / Double(tallest), sun = key((sunAt.elevation + lift, sunAt.azimuth), Self.sunColour(Float(sunAt.elevation + lift)) * sunDim)
            return (right: sun.right + moonKey.right, left: sun.left + moonKey.left, front: sun.front + moonKey.front)
        }
        let rock = [rgb(98, 106, 128), rgb(96, 106, 116), rgb(66, 90, 78)], haze: [Float] = [0.36, 0.28, 0.14]
        // Even at noon one side of a peak is the brighter: the side the Sun is on.
        let fromRight = sin((sunAt.azimuth - facing) * .pi / 180) >= 0, (toward, away): (Float, Float) = (0.9, 0.68)
        for (k, ridge) in ridges.enumerated() {
            for x in 0..<w {
                let snowAt = (snowLine + 5 * sin(Float(x) * 0.21) + 3 * sin(Float(x) * 0.53 + 1) + Float(k) * 14) * snowLineKept
                for row in 0..<Int(ridge[x]) {
                    let below = ridge[x] - Float(row), reach = min(2 + Int(below * 0.3), 16)
                    let slope = ridge[min(x + reach, w - 1)] - ridge[max(x - reach, 0)] // downhill to the right when negative
                    var stone = k < 2 && Float(row) > snowAt - below * 0.25 ? rgb(234, 238, 248) : rock[k]
                    if k == 2, let season { stone = season.forest(x, row, snowAt: snowAt - below * 0.25) ?? stone }
                    let colour = slope < -Float(reach) * 0.25 ? lit(stone, light[row].right, shade: fromRight ? toward : away)
                        : slope > Float(reach) * 0.25 ? lit(stone, light[row].left, shade: fromRight ? away : toward)
                        : lit(stone, light[row].front, shade: 0.8)
                    px.plot(x, ground + row, mix(colour, horizons[x], haze[k]))
                }
            }
        }
    }

    /// The Foothills' valley floor in front of the city: fields, a highway, scattered houses and trees, and a dark
    /// line of pines along the bottom, where the Dock sits.
    private func drawPlain(into px: inout Pixels, horizons: [RGB]) {
        var rng = SeededRandom(state: 77)
        let grass = season?.grass(rgb(112, 134, 88)) ?? rgb(112, 134, 88), sunlight = keyTop * 0.5
        for y in 0..<ground { // paler and hazier toward the city, in six bands
            let far = (Float(y) / Float(ground) * 6).rounded(.down) / 6
            px.fill(0, y, w, 1, mix(lit(grass * mix(0.78, 1, far), sunlight), horizons[w / 2], far * far * 0.32))
        }
        for _ in 0..<Int(34 * fit * fit) { // fields
            let y = Int.random(in: 24..<ground - 3, using: &rng), far = Float(y) / Float(ground)
            var tint = [rgb(176, 166, 100), rgb(84, 116, 76), rgb(152, 132, 88), rgb(128, 150, 92)].randomElement(using: &rng)!
            if let season { tint = season.field(tint) }
            px.fill(Int.random(in: -20..<w, using: &rng), y, Int(Float(Int.random(in: 16...60, using: &rng)) * (1.6 - far)),
                    y > ground - 12 ? 1 : Int.random(in: 1...3, using: &rng), mix(lit(tint, sunlight), horizons[w / 2], far * far * 0.32))
        }
        let road = mix(rgb(74, 74, 82), rgb(18, 18, 26), night)
        px.fill(0, ground - 17, w, 4, road)
        px.fill(0, ground - 15, w, 1, pointwiseMin(road * 1.5, .one)) // the median
        for _ in 0..<Int(70 * fit * fit) { // houses and trees, thicker toward the city
            let y = ground - 2 - Int(pow(Float.random(in: 0..<1, using: &rng), 1.6) * Float(ground - 36))
            let x = Int.random(in: 0..<w, using: &rng), r = Float.random(in: 0..<1, using: &rng)
            guard y < ground - 18 || y > ground - 12 else { continue } // not on the road
            if r < 0.45, let season, Self.chance(x, y, 3) < 0.55 {
                drawFarTree(into: &px, season, x: x, y: y, light: sunlight)
            } else if r < 0.45 {
                px.fill(x, y, 3, 2, lit(rgb(40, 76, 56), sunlight))
                px.fill(x + 1, y + 2, 1, 1, lit(rgb(40, 76, 56), sunlight))
            } else {
                px.fill(x, y, 3, 2, lit([rgb(214, 206, 190), rgb(190, 170, 150), rgb(170, 176, 186)][Int(r * 30) % 3], keyFront))
                px.fill(x, y + 2, 3, 1, lit(rgb(120, 70, 60), sunlight))
                if night > 0.15, isLit(r, Float.random(in: 0..<1, using: &rng), Float(Int(r * 1000) % 100) / 100, home: 0.6) {
                    px.plot(x + 1, y, rgb(255, 206, 130), min(1, night * 1.6))
                }
            }
        }
        // Pines along the bottom: a rolling bank of them, each a stack of narrowing rows, lit on the Sun's side.
        let pine = rgb(34, 58, 48), fromRight = keyRight.sum() >= keyLeft.sum()
        let (sunny, shady) = (lit(pine, (fromRight ? keyRight : keyLeft) * 0.35 + sunlight * 0.3), lit(pine * 0.8, .zero))
        var x = -2
        while x < w + 4 {
            let f = Float(x), bank = 9 + Int(5 * sin(f * 0.021 + 2) + 3 * sin(f * 0.068))
            let height = Int.random(in: 13...24, using: &rng), half = Int.random(in: 3...5, using: &rng)
            px.fill(x - half - 2, 0, half * 2 + 5, bank + 2, shady)
            if let season, Self.chance(x, 0, 5) < 0.3 { // a broadleaf among the pines
                drawTree(into: &px, season, x: x, foot: bank, cy: bank + half + 5, r: half + 2, seed: UInt64(x + 300), leaf: rgb(60, 102, 58))
                x += Int.random(in: 4...7, using: &rng)
                continue
            }
            for row in 0..<height {
                let reach = half * (height - row) / height + (row % 4 == 0 && row < height - 5 ? 1 : 0) // boughs step out every few rows
                px.fill(x - reach, bank + row, reach, 1, fromRight ? shady : sunny)
                px.fill(x, bank + row, reach + 1, 1, fromRight ? sunny : shady)
            }
            x += Int.random(in: 4...7, using: &rng)
        }
    }

    /// Whether a window with these three random draws has its light on at the current hour. `home` is the share of
    /// rooms that keep the evening's hours.
    private func isLit(_ a: Float, _ b: Float, _ c: Float, home: Float) -> Bool {
        if c > 0.97 { return true } // stairwells and night owls
        let evening = Float(hour < 12 ? hour + 24 : hour) // runs the evening on past midnight
        if c < home && evening >= 16.5 + a * 4.5 && evening < 21 + b * 6 { return true } // home 16:30–21:00, bed 21:00–03:00
        return c < 0.3 && Float(hour) >= 5.5 + a * 1.5 && Float(hour) < 7.5 + b * 1.5 // early risers
    }

    /// Sidewalks, road markings and street lamps that pool light onto the road at night. On the waterfront the
    /// near sidewalk is the quayside, behind a railing.
    private func drawStreet(into px: inout Pixels) {
        let y0 = streetBase
        let walk = mix(rgb(150, 146, 140), rgb(36, 36, 50), night)
        let road = mix(rgb(62, 62, 70), rgb(20, 20, 30), night)
        let pole = mix(rgb(56, 58, 64), rgb(10, 10, 16), night)
        px.fill(0, y0 + 21, w, 5, walk)
        px.fill(0, y0 + 21, w, 1, walk * 0.72)
        for x in stride(from: 0, to: w, by: 12) { px.fill(x, y0 + 22, 1, 4, walk * 0.9) } // paving joints
        px.fill(0, y0 + 4, w, 17, road)
        px.fill(0, y0, w, 4, walk)
        px.fill(0, y0 + 3, w, 1, pointwiseMin(walk * 1.12, .one))
        for x in stride(from: 0, to: w, by: 10) { px.fill(x, y0 + 12, 5, 1, mix(rgb(214, 200, 120), rgb(84, 80, 56), night)) }
        snowOnTheStreet(&px, road: road)
        if city == .waterfront {
            for x in stride(from: 0, to: w, by: 6) { px.fill(x, y0, 1, 2, pole) }
            px.fill(0, y0 + 2, w, 1, pole)
        }

        let warm = rgb(255, 214, 140)
        for lx in stride(from: 12, to: w, by: 46) {
            px.fill(lx, y0 + 23, 1, 13, pole)
            px.fill(lx, y0 + 36, 4, 1, pole)
            px.fill(lx + 2, y0 + 35, 2, 1, mix(rgb(110, 110, 104), rgb(255, 238, 180), night))
            weather(onLamp: &px, x: lx, y: y0 + 36, light: warm)
            guard night > 0.3 else { continue }
            // A pool of light in three flat steps, brightest under the lamp.
            for (rx, ry, a) in [(13, 5, 0.1), (9, 3.5, 0.1), (5, 2, 0.12)] as [(Float, Float, Float)] {
                for dy in -6...6 {
                    for dx in -14...14 where (Float(dx) / rx) * (Float(dx) / rx) + (Float(dy) / ry) * (Float(dy) / ry) <= 1 {
                        px.plot(lx + 3 + dx, y0 + 19 + dy, warm, a * night)
                    }
                }
            }
            for dy in -2...2 { for dx in -2...3 where dx * dx + dy * dy <= 5 { px.plot(lx + 2 + dx, y0 + 35 + dy, warm, 0.25 * night) } }
        }
        wetTheStreet(&px)
    }

    // MARK: - Neon signs
    // Settings' Neon signs (docs/pixel-city/neon.md): words standing on roofs, billboards, signs down walls and lit
    // shop fronts on the Waterfront's buildings and the Overlook's, unlit by day, each coming on at its own moment
    // through dusk and going off through dawn, with their light on the walls, roofs and pavement beside them. All of
    // it is painted in the repaint, so the water mirrors it and a frame costs what it did. Nothing blinks.

    /// Which colours the signs wear, as of this repaint: 0 for none (Settings has them off, or the city has no
    /// building near enough to carry a sign), 1 warm, 2 magenta and cyan.
    private var neon = 0
    private var hues: [RGB] = [] // the signs' colours, as of this repaint
    private typealias Box = (x: Int, y: Int, w: Int, h: Int)
    private var solid: [Box] = [] // the Waterfront's near walls, which a sign's light falls on
    private var pools: [(x: Int, w: Int, c: RGB, a: Float)] = [] // each lit shop's light on the pavement
    private var wordTurn = [0, 0, 0], boardTurn = 0 // whose turn it is among the words and the billboards, so neighbours differ

    /// Reads Settings' Neon signs for this repaint, and returns the colour and strength of the night sky's glow over
    /// the city: its own mauve, pulled toward the signs' colours and a little stronger while they are offered.
    private func readNeon() -> (tint: RGB, gain: Float) {
        neon = [City.waterfront, .overlook].contains(city) ? Int(knob(.neon)) : 0
        (solid, pools, wordTurn, boardTurn, hues) = ([], [], [0, 0, 0], 0, neonColours)
        let own = rgb(104, 76, 112)
        return neon == 0 ? (own, 4.4) : (mix(own, neon == 1 ? rgb(138, 80, 78) : rgb(132, 62, 136), 0.4), 4.6)
    }

    /// The signs' colours: one listed twice is picked twice as often. Warm is the windows' own family; the other is
    /// magenta and cyan with a little violet.
    private var neonColours: [RGB] {
        neon == 1 ? [rgb(255, 180, 60), rgb(255, 72, 60), rgb(255, 128, 48), rgb(255, 180, 60), rgb(255, 72, 60), rgb(255, 180, 60), rgb(255, 128, 48), rgb(255, 72, 60)]
            : [rgb(255, 70, 170), rgb(70, 225, 255), rgb(255, 70, 170), rgb(70, 225, 255), rgb(170, 110, 255)]
    }

    /// A letter or a mark of a sign: its bottom left, and its rows of bits from the top, as `figures` has them.
    private typealias Glyph = (x: Int, y: Int, rows: [UInt8], wide: Int)
    /// Marks of no alphabet, three by three, for the small signs down a wall.
    private static let marks: [[UInt8]] = [[7, 5, 7], [5, 2, 5], [7, 2, 2], [4, 7, 1], [2, 5, 2], [7, 1, 7], [5, 7, 5], [6, 3, 6]]
    /// Emblems of nobody's, five by five, for a sign high on a glass tower: a ring, a diamond, a peak and a saltire.
    private static let emblems: [[UInt8]] = [[14, 17, 17, 17, 14], [4, 10, 17, 10, 4], [4, 4, 10, 10, 31], [17, 10, 4, 10, 17]]
    /// Billboards' pictures, 18 by 8 and 13 by 7: a cup, an arrow, chevrons. `a` is the ground, `b` and `c` the picture.
    private static let boards = [
        ["aaaaaaaaaaaaaaaaaa", "aaaabaabaaaaaaaaaa", "aaaaabaabaaacccaaa", "aaabbbbbbbaaaaaaaa",
         "aaabbbbbbbbaacccaa", "aaabbbbbbbbaaaaaaa", "aaaabbbbbaaaccccca", "aaaaaaaaaaaaaaaaaa"],
        ["aaaaaaaaaaaaaaaaaa", "aaaaaaaaaaabaaaaaa", "aaaaaaaaaaabbaaaaa", "aacccaabbbbbbbaaaa",
         "aacccaabbbbbbbaaaa", "aaaaaaaaaaabbaaaaa", "aaaaaaaaaaabaaaaaa", "aaaaaaaaaaaaaaaaaa"],
        ["aaaaaaaaaaaaaaaaaa", "aabbaaaccaaabbaaaa", "aaabbaaaccaaabbaaa", "aaaabbaaaccaaabbaa",
         "aaaabbaaaccaaabbaa", "aaabbaaaccaaabbaaa", "aabbaaaccaaabbaaaa", "aaaaaaaaaaaaaaaaaa"],
    ]
    private static let smallBoards = [
        ["aaaaaaaaaaaaa", "aaabaabaaaaaa", "aaaabaabaaaaa", "aabbbbbbaccca", "aabbbbbbbaaaa", "aaabbbbbaccca", "aaaaaaaaaaaaa"],
        ["aaaaaaaaaaaaa", "aaaaaaaabaaaa", "aaaaaaaabbaaa", "acabbbbbbbbaa", "aaaaaaaabbaaa", "aaaaaaaabaaaa", "aaaaaaaaaaaaa"],
        ["aaaaaaaaaaaaa", "abbaaccaabbaa", "aabbaaccaabba", "aaabbaaccaabb", "aabbaaccaabba", "abbaaccaabbaa", "aaaaaaaaaaaaa"],
    ]
    /// Plain trades for the lettered signs, by length: a roof takes the longest kind that fits it. No brand, no real
    /// business, and only letters the scene's lettering has (`figures`).
    private static let signWords = [["HOTEL", "RADIO", "BOOKS", "GRILL", "DINER", "PHOTO", "PIZZA", "OPERA", "SUSHI", "TACOS", "MUSIC", "BREAD"],
                                    ["OPEN", "CAFE", "CLUB", "DELI", "POOL", "SODA", "LOFT", "HATS", "MAPS"],
                                    ["BAR", "EAT", "TEA", "SPA", "ART", "GYM", "PUB"]]

    /// A sign's letter: the scene's own lettering (`figures`, the countdown board's), three pixels wide, but for an
    /// N four wide, since the board's reads as a lower-case one where it has no figures beside it.
    private func letter(_ ch: Character) -> (rows: [UInt8], wide: Int) { ch == "N" ? ([9, 13, 11, 9, 9], 4) : (figures[ch] ?? [0, 0, 0, 0, 0], 3) }

    private func span(_ word: String) -> Int { word.reduce(-1) { $0 + letter($1).wide + 1 } }

    /// Where each letter of a word goes: across from its bottom left, or stacked down a wall from its top. `tall`
    /// stretches the letters from five rows to seven, as a roof sign's are.
    private func letters(_ word: String, x: Int, y: Int, tall: Bool = false, down: Bool = false) -> [Glyph] {
        var at = 0
        return word.enumerated().map { i, ch in
            let (five, wide) = letter(ch), rows = tall ? [0, 1, 1, 2, 3, 3, 4].map { five[$0] } : five
            defer { at += wide + 1 }
            return down ? (x, y + (word.count - 1 - i) * (rows.count + 1), rows, wide) : (x + at, y, rows, wide)
        }
    }

    /// Paints a sign's tubes.
    private func tubes(_ glyphs: [Glyph], into px: inout Pixels, _ c: RGB) {
        for g in glyphs {
            for (r, bits) in g.rows.enumerated() {
                for i in 0..<g.wide where bits >> UInt8(g.wide - 1 - i) & 1 == 1 { px.plot(g.x + i, g.y + g.rows.count - 1 - r, c) }
            }
        }
    }

    /// A sign's light on what stands round it: within `reach` of the line from `a` to `b`, in two flat steps
    /// dithered a little where they meet (dithered ellipses, the first try, were blue puddles). Only on the walls
    /// of `clip`: on the Waterfront the near row's, since the far towers behind a sign are a long way from it.
    private func wash(into px: inout Pixels, from a: SIMD2<Float>, to b: SIMD2<Float>, reach: Float, _ c: RGB, _ strength: Float, clip: [Box]) {
        let k = strength / max(ambient.max(), 0.05) // paint here is its colour times `ambient`: this undoes that
        let lo = pointwiseMin(a, b) - reach, hi = pointwiseMax(a, b) + reach, ab = b - a, length = max((ab * ab).sum(), 0.0001)
        for box in clip {
            let (x0, x1) = (max(box.x, Int(lo.x.rounded(.down))), min(box.x + box.w - 1, Int(hi.x)))
            let (y0, y1) = (max(box.y, Int(lo.y.rounded(.down))), min(box.y + box.h - 1, Int(hi.y)))
            guard x0 <= x1, y0 <= y1 else { continue }
            for py in y0...y1 {
                for qx in x0...x1 {
                    let p = SIMD2(Float(qx) + 0.5, Float(py) + 0.5), t = min(max(((p - a) * ab).sum() / length, 0), 1)
                    let d = simd_distance(p, a + ab * t) / reach
                    guard d < 1 else { continue }
                    let step = min(2, ((1 - d) * 1.9 + 0.775 + bayer(qx, py) * 0.25).rounded(.down))
                    if step > 0 { px.light(qx, py, c * (k * step / 2)) }
                }
            }
        }
    }

    /// What a sign on a building with this seed is made of in this light: eight draws of its own, all made whatever
    /// the hour, so nothing reshuffles; its two colours through `tone` (its building's haze); whether it has come on,
    /// each at its own moment through dusk and off again through dawn; and its unlit tubes, steel and backing.
    private func signLook(_ seed: UInt64, tone: (RGB) -> RGB) -> (r: [Float], c1: RGB, c2: RGB, on: Bool, dull: RGB, metal: RGB, backing: RGB) {
        var rng = SeededRandom(state: seed ^ 0x51A7 ^ 0x9E37_79B9_7F4A_7C15) // the draw picked from eight for the Waterfront's skyline
        let r: [Float] = (0..<8).map { _ in Float.random(in: 0..<1, using: &rng) }
        let pick = Int(r[6] * Float(hues.count))
        return (r, tone(hues[pick]), tone(hues[(pick + 1 + Int(r[7] * Float(hues.count - 1))) % hues.count]), night > 0.3 + 0.45 * r[5],
                tone(lit(rgb(60, 58, 68), keyFront)), tone(mix(rgb(70, 70, 80), rgb(14, 14, 22), night)),
                tone(mix(lit(rgb(92, 90, 104), keyFront), rgb(12, 11, 18), night)))
    }

    /// Letters standing on a roof on two posts: the longest kind of word that fits the `room`, each in its turn, so
    /// neighbours differ (drawn at random, PIZZA came up five times). Their light falls down the wall under them.
    private func roofWord(into px: inout Pixels, x0: Int, room: Int, y: Int, tall: Bool, colour: RGB, dull: RGB, metal: RGB, on: Bool, clip: [Box]) {
        guard let kind = Self.signWords.firstIndex(where: { $0.contains { span($0) <= room } }) else { return }
        let list = Self.signWords[kind]
        while span(list[wordTurn[kind] % list.count]) > room { wordTurn[kind] += 1 }
        let word = list[wordTurn[kind] % list.count], wide = span(word)
        wordTurn[kind] += 1
        let x = min(max(x0 + (room - wide) / 2, 1), w - wide - 1) // never off the screen's edge
        if on { wash(into: &px, from: [Float(x), Float(y)], to: [Float(x + wide), Float(y)], reach: 6, colour, 0.5, clip: clip) }
        px.fill(x + 1, y, 1, 2, metal)
        px.fill(x + wide - 2, y, 1, 2, metal)
        tubes(letters(word, x: x, y: y + 2, tall: tall), into: &px, on ? colour : dull)
    }

    /// A billboard on two posts with its bottom left at (x, y), 20 by 10 or 15 by 9: a picture and a word by turns,
    /// each of those in its turn too. Lit from within after dark; by day a painted board in the front's light.
    private func billboard(small: Bool, into px: inout Pixels, x: Int, y: Int, c1: RGB, c2: RGB, on: Bool, metal: RGB, tone: (RGB) -> RGB) {
        let arts = small ? Self.smallBoards : Self.boards, n = boardTurn, (wide, tall) = (arts[0][0].count, arts[0].count)
        let x = min(max(x, 0), w - wide - 2) // never off the screen's edge
        let ink = (on ? [c1 * 0.24, c1, mix(c2, .one, 0.25)] : [lit(c1 * 0.4 + 0.2, keyFront), lit(c1 * 0.7 + 0.25, keyFront), lit(c2 * 0.6 + 0.3, keyFront)]).map(tone)
        boardTurn += 1
        var board = Pixels(wide, tall)
        if n % 2 == 0 {
            board = picture(arts[n / 2 % arts.count], ["a": ink[0], "b": ink[1], "c": ink[2]])
        } else {
            board.fill(0, 0, wide, tall, ink[0])
            let word = (small ? ["PIE", "ICE", "TOY", "HAM"] : ["FILM", "SHOP", "BIKE", "SOUP"])[n / 2 % 4] // none of them a roof's
            tubes(letters(word, x: (wide - span(word)) / 2, y: (tall - 5) / 2), into: &board, ink[1])
        }
        px.fill(x + wide / 4, y, 1, 2, metal)
        px.fill(x + 1 + wide * 3 / 4, y, 1, 2, metal)
        px.fill(x, y + 2, wide + 2, tall + 2, metal)
        px.draw(board, x: x + 1, y: y + 3)
    }

    /// The signs on one of the Waterfront's buildings, by its kind, or on a far skyline's: a far building's as it is
    /// painted, so nearer ones hide them; the near row's after every building, so their light falls on the walls
    /// either side.
    private func neonSigns(_ b: Building, into px: inout Pixels, zenith: RGB, horizon: RGB) {
        guard b.kind != .haze else { return } // too far off to carry anything
        let haze: Float = (b.far ? mix(0.42, 0.3, night) : 0) * farHaze, distance = mix(horizon, zenith, 0.3)
        func tone(_ c: RGB) -> RGB { mix(c, distance, haze) }
        let s = signLook(b.seed, tone: tone), r = s.r, (c1, c2, on) = (s.c1, s.c2, s.on)
        func glow(_ c: RGB) -> RGB { on ? c : s.dull }
        let base = ground, top = base + b.height, room = h - ground
        let off = Float(b.x + b.width / 2) / Float(w) - 0.5, onRight = off < 0
        let flank = min(b.far ? min(1 + Int(abs(off) * 4), 2) : min(1 + Int(abs(off) * 9), 5), b.width / 3)
        let fx = onRight ? b.x : b.x + flank, fw = b.width - flank // the front wall, as `drawTower` has it

        if b.far {
            let own = [(x: b.x, y: base, w: b.width, h: b.height)]
            if b.roof == .plain, b.kind != .deco, b.width >= 17, r[2] < 0.45 { // a billboard on its roof
                let x = b.x + (b.width - 15) / 2
                if on { wash(into: &px, from: [Float(x), Float(top)], to: [Float(x + 15), Float(top)], reach: 5, c1, 0.4, clip: own) }
                billboard(small: true, into: &px, x: x, y: top, c1: c1, c2: c2, on: on, metal: s.metal, tone: tone)
            } else if r[0] < 0.22 { // a lit band under the roof line
                let wide = min(b.width - (b.kind == .deco ? 10 : 4), 4 + Int(r[1] * 4)), x = b.x + (b.width - wide) / 2
                guard wide >= 3 else { return }
                if on { wash(into: &px, from: [Float(x), Float(top - 4)], to: [Float(x + wide), Float(top - 4)], reach: 4, c1, 0.35, clip: own) }
                px.fill(x, top - 5, wide, 2, glow(c1))
            }
            return
        }

        switch b.kind {
        case .brick:
            if r[0] < 0.85 { // the shop: a lit sign in its window, a tube along its fascia, its colour on the pavement
                if on { wash(into: &px, from: [Float(fx + 2), Float(base) + 8.5], to: [Float(fx + fw - 2), Float(base) + 8.5], reach: 4, c1, 0.45, clip: solid) }
                px.fill(r[1] < 0.5 ? fx + 2 : fx + fw - 6, base + 2, 4, 2, glow(c1))
                px.fill(fx + 2, base + 8, fw - 4, 1, glow(c1))
                if on { pools.append((fx, fw, c1, 1)) }
            }
            if r[2] < 0.65, b.height >= 22 { // a sign down the wall, in marks of no alphabet
                let n = min(4, (b.height - 14) / 4), tall = n * 4 + 1, x = onRight ? fx : fx + fw - 5, y = top - 4 - tall
                let marks: [Glyph] = (0..<n).map { (x + 1, y + 1 + (n - 1 - $0) * 4, Self.marks[Int((b.seed >> (8 + 3 * UInt64($0))) % 8)], 3) }
                if on { wash(into: &px, from: [Float(x) + 2.5, Float(y)], to: [Float(x) + 2.5, Float(y + tall)], reach: 7, c2, 0.6, clip: solid) }
                px.fill(x, y, 5, tall, s.backing)
                tubes(marks, into: &px, glow(c2))
            }
            if r[3] < 0.25, b.roof != .tank, b.roof != .setback {
                roofWord(into: &px, x0: b.x + 1, room: b.width - 7, y: top, tall: false, colour: c1, dull: s.dull, metal: s.metal, on: on, clip: solid)
            } else if r[3] > 0.7 { // or a billboard, in front of whatever stands on the roof
                let x = b.x + (b.width - 15) / 2
                if on { wash(into: &px, from: [Float(x), Float(top)], to: [Float(x + 15), Float(top)], reach: 6, mix(c2, c1, 0.25), 0.6, clip: solid) }
                billboard(small: true, into: &px, x: x, y: top, c1: c2, c2: c1, on: on, metal: s.metal, tone: tone)
            }
        case .slab, .glass:
            let mid = b.height < room * 9 / 20, slant = b.kind == .glass && b.roof == .tank
            let y = top + (b.kind == .glass && b.roof == .setback ? 4 : 0) // on the plant room, where there is one
            if mid, !slant, r[0] < 0.45 {
                roofWord(into: &px, x0: b.x + 1, room: b.width - 2, y: y, tall: true, colour: c1, dull: s.dull, metal: s.metal, on: on, clip: solid)
            } else if mid, !slant, b.width >= 22, r[1] < 0.5 {
                let x = b.x + (b.width - 20) / 2
                if on { wash(into: &px, from: [Float(x), Float(y)], to: [Float(x + 20), Float(y)], reach: 7, mix(c1, c2, 0.25), 0.6, clip: solid) }
                billboard(small: false, into: &px, x: x, y: y, c1: c1, c2: c2, on: on, metal: s.metal, tone: tone)
            }
            if b.kind == .glass, b.height > 30, r[2] < 0.4 { // an emblem high on the glass
                let x = fx + (fw - 7) / 2, y = top - 11
                if on { wash(into: &px, from: [Float(x) + 3.5, Float(y) + 3.5], to: [Float(x) + 3.5, Float(y) + 3.5], reach: 8, c2, 0.5, clip: solid) }
                px.fill(x, y, 7, 7, s.backing)
                tubes([(x + 1, y + 1, Self.emblems[Int(r[4] * 4)], 5)], into: &px, glow(c2))
            }
            if b.kind == .glass, r[7] < 0.5 { // a tube over the lobby
                px.fill(fx + 2, base + 6, fw - 4, 1, glow(c2))
                if on { pools.append((fx, fw, c2, 0.5)) }
            }
        case .deco:
            let tiers: [Float] = b.width >= 21 ? [0.58, 0.26, 0.16] : b.width >= 15 ? [0.68, 0.32] : [1] // as `drawTower` steps them
            let first = tiers.count == 1 ? b.height : Int(Float(b.height) * tiers[0])
            let fit = ["HOTEL", "CLUB", "CAFE", "BAR"].filter { $0.count * 6 + 1 <= first - 11 }.prefix(2)
            if b.roof != .antenna, !fit.isEmpty, r[2] < 0.6 { // a word down the stone, by the corner; never on the landmark
                let word = fit[Int(r[4] * Float(fit.count))], tall = word.count * 6 + 1, x = onRight ? fx + 1 : fx + fw - 6, y = base + first - 2 - tall
                if on { wash(into: &px, from: [Float(x) + 2.5, Float(y)], to: [Float(x) + 2.5, Float(y + tall)], reach: 6, c1, 0.5, clip: solid) }
                px.fill(x, y, 5, tall, s.backing)
                tubes(letters(word, x: x + 1, y: y + 1, down: true), into: &px, glow(c1))
            }
        default: break
        }
    }

    /// The signs on one of the Overlook's buildings: a billboard on its roof facing us, with its light on the roof
    /// in front of it, or letters on its parapet with theirs down the wall; a sign down the wall; on the far bands a
    /// dash of colour. And the street's own coloured light up the foot of its wall.
    private func neonBlock(_ b: Building, into px: inout Pixels, horizon: RGB) {
        let base = b.base ?? ground, top = base + b.height, depth = b.pitch, haze = Float(base) / Float(ground) * 0.5
        func tone(_ c: RGB) -> RGB { mix(c, horizon, haze) }
        let s = signLook(b.seed, tone: tone), r = s.r, (c1, c2, on) = (s.c1, s.c2, s.on)
        func glow(_ c: RGB) -> RGB { on ? c : s.dull }
        let wall = [(x: b.x, y: base, w: b.width, h: b.height)], roof = [(x: b.x, y: top, w: b.width, h: depth)]
        // On a finer canvas the same screen holds some three times the roofs, smaller, in nine bands for five: a sign
        // to the same share of them was three times the signs (35 for 12). A third of them carry one there.
        let few: Float = fit > 1 ? 1.0 / 3 : 1
        if night > 0.4, !b.far { // the street's signs light the foot of a near wall: one colour a stretch of street
            let street = tone(hues[(b.x / 48 + base / 9) % hues.count])
            wash(into: &px, from: [Float(b.x), Float(base)], to: [Float(b.x + b.width), Float(base)], reach: 6, street, 0.4, clip: wall)
        }
        guard b.roof != .antenna else { return } // a steaming stack has the roof
        if b.width < 14 { // far off: a dash of colour on the roof's edge
            if r[4] < 0.15 * few { px.fill(b.x + 1 + Int(r[1] * Float(max(b.width - 5, 1))), top, min(3, b.width - 2), 1, glow(c1)) }
            return
        }
        if depth >= 9, b.width >= 24, r[0] < 0.3 * few { // a billboard, its light on the roof in front of it
            let x = b.x + 2 + Int(r[1] * Float(b.width - 23)), y = top + depth / 2 - 1
            if on { wash(into: &px, from: [Float(x + 2), Float(y) + 2], to: [Float(x + 20), Float(y) + 2], reach: Float(depth) / 2 + 2, mix(c1, c2, 0.25), 0.7, clip: roof) }
            billboard(small: false, into: &px, x: x, y: y, c1: c1, c2: c2, on: on, metal: s.metal, tone: tone)
        } else if depth >= 7, b.width >= 17, b.width < 24, r[0] < 0.2 * few {
            let x = b.x + 1 + Int(r[1] * Float(b.width - 17)), y = top + depth / 2 - 1
            if on { wash(into: &px, from: [Float(x + 2), Float(y) + 2], to: [Float(x + 15), Float(y) + 2], reach: Float(depth) / 2 + 2, mix(c1, c2, 0.25), 0.7, clip: roof) }
            billboard(small: true, into: &px, x: x, y: y, c1: c1, c2: c2, on: on, metal: s.metal, tone: tone)
        } else if depth >= 5, r[2] < 0.25 * few { // letters standing on the parapet
            roofWord(into: &px, x0: b.x + 1, room: b.width - 2, y: top, tall: b.width >= 22, colour: c1, dull: s.dull, metal: s.metal, on: on, clip: wall)
        }
        if b.height >= 18, b.floor >= 3, r[4] < 0.3 * few { // a sign down the wall
            let n = min(5, (b.height - 6) / 4), tall = n * 4 + 1, onRight = b.x + b.width / 2 < w / 2, side = min(1 + b.width / 12, 4)
            let x = onRight ? b.x + 1 : b.x + b.width - 6 - (onRight ? side : 0), y = top - 2 - tall
            let marks: [Glyph] = (0..<n).map { (x + 1, y + 1 + (n - 1 - $0) * 4, Self.marks[Int((b.seed >> (8 + 3 * UInt64($0))) % 8)], 3) }
            if on { wash(into: &px, from: [Float(x) + 2.5, Float(y)], to: [Float(x) + 2.5, Float(y + tall)], reach: 7, c2, 0.6, clip: wall) }
            px.fill(x, y, 5, tall, s.backing)
            tubes(marks, into: &px, glow(c2))
        }
    }

    /// Coloured light in the Overlook's streets, wherever no building hides it, smaller the farther off: one pool to
    /// about 620 pixels of ground, so a finer canvas has as many to the eye.
    private func neonStreets(into px: inout Pixels) {
        guard night > 0.3 else { return }
        var rng = SeededRandom(state: 505)
        let strength = min(1, night * 1.6)
        for _ in 0..<w * ground / 620 {
            let x = Int.random(in: 0..<w, using: &rng), y = Int.random(in: 14..<ground, using: &rng), c = hues[Int(rng.next() % UInt64(hues.count))]
            let far = Float(y) / Float(ground), rx = mix(7, 2.5, far), ry = mix(3.5, 1.5, far)
            for dy in -4...4 {
                for dx in -8...8 {
                    let d = (Float(dx) / rx) * (Float(dx) / rx) + (Float(dy) / ry) * (Float(dy) / ry)
                    if d <= 1 { px.plot(x + dx, y + dy, c, (d < 0.35 ? 0.34 : 0.18) * strength * (1 - far * 0.4)) }
                }
            }
        }
    }

    /// Each lit shop's colour on the Waterfront's pavement in front of it, in two flat steps.
    private func neonPavement(into px: inout Pixels) {
        for pool in pools {
            px.fill(pool.x + 1, streetBase + 23, pool.w - 2, 3, pool.c, 0.2 * pool.a)
            px.fill(pool.x + 3, streetBase + 21, pool.w - 6, 2, pool.c, 0.1 * pool.a)
        }
    }

    // MARK: - Windows one at a time, and the landmark's clock
    // Small life from the doc's Ideas (docs/pixel-city/life.md). Lights used to change only at a repaint, a run of
    // neighbours at a time and every thirty seconds: now single windows change too, each at a moment of its own.

    /// A run of windows as the repaint painted it: where the first is, how many and how far apart, whether their
    /// light is on, and their colour lit and dark (none where a dark window is left as the wall behind it, as on glass).
    private struct Pane {
        var x: Int, y: Int, w: Int, h: Int, count: Int, pitch: Int, on: Bool, lit: RGB, dark: RGB?
    }
    private var noting = false      // whether the building being painted has a window out of step, so that its windows are noted
    private var panes: [Pane] = []  // those runs
    private var turns: [UInt64: [(from: Double, to: Double, pick: UInt64)]] = [:] // the windows out of step in each building, by its seed
    /// A window that changes before the next repaint: a sprite over it in its other `colour`, which shows or goes
    /// when the scene's clock reaches `at`. `was` is the painting under it as its building was painted.
    private var changes: [(node: SKSpriteNode, at: TimeInterval, was: [SIMD4<Float>], colour: RGB)] = []
    private var nextChange = 0
    private var foam: SKUniform? // the colour of a ship's wake, where the water draws one
    private(set) var windowsOut = 0 // how many windows are out of step with their run just now, for the tests
    /// And those that change before the next repaint: where, and in how many seconds.
    var windowsChanging: [(x: Int, y: Int, after: TimeInterval)] { changes.map { (Int($0.node.position.x), Int($0.node.position.y), $0.at - clock) } }

    /// When single windows change, by the clock alone, so every display's copy agrees: one in every five seconds,
    /// at its own moment in them and never within a second of the next, which then stays as it is for two to ten
    /// minutes and changes back. Those out of step at any time between `from` and `to`, in seconds since 1970, each
    /// with a number to pick its building and its window by.
    static func windowTurns(from: Double, to: Double) -> [(from: Double, to: Double, pick: UInt64)] {
        let every = 5.0, longest = 600.0
        return (Int((from - longest) / every)...Int(to / every)).compactMap { slot in
            var rng = SeededRandom(state: UInt64(slot) &* 0x2545_F491_4F6C_DD1D)
            let start = (Double(slot) + .random(in: 0.1..<0.9, using: &rng)) * every, end = start + .random(in: 120...longest, using: &rng)
            return end > from && start <= to ? (start, end, rng.next()) : nil
        }
    }

    /// Before a repaint paints the buildings: which windows are out of step at `t`, or will change in the forty
    /// seconds after it, shared among the buildings by the size of their walls, a far one's counting a third: its
    /// windows are a pixel or two, and half of it stands behind something nearer.
    private func planWindows(at t: Double) {
        changes.forEach { $0.node.removeFromParent() }
        (changes, nextChange, turns, panes, noting, windowsOut) = ([], 0, [:], [], false, 0)
        guard Self.offersLife, !spaceport, night > 0.15 else { return } // unhide: windows one at a time. Only in the dark, when they are lit
        let walls = skyline.filter { $0.kind != .haze && $0.kind != .cypress }
        var all = 0
        let upTo = walls.map { b -> Int in
            all += b.width * b.height / (b.far ? 3 : 1)
            return all
        }
        for turn in Self.windowTurns(from: t, to: t + 40) where all > 0 {
            let at = Int(turn.pick % UInt64(all))
            if let i = upTo.firstIndex(where: { $0 > at }) { turns[walls[i].seed, default: []].append(turn) }
        }
    }

    /// After a building is painted: each of its windows that is out of step is painted so. Every other turn puts a
    /// lit window out and the rest light a dark one, so about as many stay lit as the hour wants; where the
    /// building has none of the kind wanted, the turn takes one of the other. One that changes before the next
    /// repaint gets a sprite in its other colour instead, to show or go at that moment.
    // ponytail: a lit window on glass is never put out, since what is behind it isn't one colour. Keep the wall's
    // pixels from before the window was painted if glass towers ever look too steady.
    private func switchWindows(of b: Building, into px: inout Pixels, at t: Double) {
        defer {
            panes.removeAll(keepingCapacity: true)
            noting = false
        }
        for turn in turns[b.seed] ?? [] {
            // A window of the kind wanted, counted through the runs with nothing set aside: this runs for every
            // window out of step at every repaint.
            var lit = turn.pick >> 32 & 1 == 0
            func fits(_ p: Pane) -> Bool { p.on == lit && (!lit || p.dark != nil) }
            var some = panes.reduce(0) { $0 + (fits($1) ? $1.count : 0) }
            if some == 0 { (lit, some) = (!lit, panes.reduce(0) { $0 + ($1.on != lit && (lit || $1.dark != nil) ? $1.count : 0) }) }
            guard some > 0 else { continue }
            var at = Int((turn.pick >> 33) % UInt64(some))
            guard let p = panes.first(where: { if fits($0) { at -= $0.count }; return at < 0 }) else { continue }
            let x = p.x + (at + p.count) * p.pitch, colour = p.on ? p.dark ?? p.lit : p.lit
            guard x >= 0, x + p.w <= w, p.y >= 0, p.y + p.h <= h else { continue } // on a building that runs off the screen's edge
            if turn.from <= t, turn.to > t + 40 {
                px.fill(x, p.y, p.w, p.h, colour)
                windowsOut += 1
                continue
            }
            let node = SKSpriteNode()
            node.anchorPoint = .zero
            node.size = CGSize(width: p.w, height: p.h)
            node.position = CGPoint(x: x, y: p.y)
            node.zPosition = 2.1 // over the city's painting, under the water and all that moves
            node.isHidden = turn.from > t
            changes.append((node, clock + (turn.from > t ? turn.from : turn.to) - t, px.patch(x..<x + p.w, p.y..<p.y + p.h), colour))
        }
    }

    /// Once the city is painted: the sprites for the windows that change before the next repaint go on, soonest
    /// first, each given its picture now, through the same bytes as the painting, so its colour is the one a repaint
    /// gives. Fog has since faded its window toward the sky behind it (`veil`): how far is read off each pixel, by
    /// the channel that tells most, and the sprite goes as far. A window whose paint is anything else than that
    /// has been painted over by something nearer, or lit by a sign, and gets no sprite: it changes at a repaint.
    private func showWindows(over px: Pixels) {
        changes = changes.filter { change in
            let x0 = Int(change.node.position.x), y0 = Int(change.node.position.y), wide = Int(change.node.size.width)
            var look = Pixels(wide, change.was.count / wide)
            for (i, was) in change.was.enumerated() {
                let now = px[x0 + i % wide, y0 + i / wide], sky = skyBehind?[x0 + i % wide, y0 + i / wide] ?? was
                let k = (0..<3).max { abs(sky[$0] - was[$0]) < abs(sky[$1] - was[$1]) }!, span = sky[k] - was[k]
                let fogged = abs(span) > 0.02 ? min(max((now[k] - was[k]) / span, 0), 1) : 0
                guard simd_distance(was + (sky - was) * fogged, now) < 0.012 else { return false }
                look.plot(i % wide, i / wide, mix(change.colour, RGB(sky.x, sky.y, sky.z), fogged))
            }
            change.node.texture = look.texture()
            return true
        }.sorted { $0.at < $1.at }
        for change in changes {
            canvas.addChild(change.node)
            if !change.node.isHidden { windowsOut += 1 }
        }
    }

    /// The clock on the Waterfront's landmark, showing the hour the city is painted for: a pale dial eleven pixels
    /// across on the highest tier of the tower with room for it, lit from within after dark, with a hand for the
    /// hour and a longer one for the minute. It is painted with the city, every thirty seconds, so it is never more
    /// than that behind, and the water mirrors it. The other cities' landmarks are miles off, a few pixels wide.
    private func drawClock(on b: Building, into px: inout Pixels) {
        guard city == .waterfront, !b.far, b.kind == .deco, b.roof == .antenna, knob(.clock) > 0.5 else { return }
        let off = Float(b.x + b.width / 2) / Float(w) - 0.5, tiers: [Float] = b.width >= 21 ? [0.58, 0.26, 0.16] : b.width >= 15 ? [0.68, 0.32] : [1]
        var (x, y, width) = (b.x, ground, b.width), face: (x: Int, y: Int, left: Int, wide: Int)?
        for (i, part) in tiers.enumerated() { // as `drawTower` steps them, with the same sliver of side wall
            let height = i == tiers.count - 1 ? ground + b.height - y : Int(Float(b.height) * part), side = min(1 + Int(abs(off) * 9), 5, width / 3)
            if width - side >= 13, height >= 15 { face = ((off < 0 ? x : x + side) + (width - side) / 2, y + height - 8, off < 0 ? x : x + side, width - side) }
            (x, y, width) = (x + 3, y + height, width - 6)
        }
        guard let face else { return }
        let glow = min(1, night * 1.6)
        let dial = mix(lit(rgb(238, 230, 208), keyFront), rgb(250, 222, 158), glow), rim = mix(lit(rgb(104, 92, 78), keyFront), rgb(58, 44, 34), glow)
        let ink = mix(lit(rgb(48, 42, 42), keyFront), rgb(40, 28, 22), glow)
        px.fill(face.left, face.y - 6, face.wide, 13, lit(b.colour, keyFront)) // a plain stage of the tower's stone: windows showed either side of the dial like ears
        for dy in -5...5 {
            for dx in -5...5 where dx * dx + dy * dy <= 30 { px.plot(face.x + dx, face.y + dy, dx * dx + dy * dy > 20 ? rim : dial) }
        }
        for at in Self.hands(at: hour) { px.plot(face.x + at.x, face.y + at.y, ink) }
    }

    /// The pixels of a clock's two hands at this hour of the day, from the middle of its dial with y upward: the
    /// minute hand four pixels long, the hour hand a little over two.
    static func hands(at hour: Double) -> [(x: Int, y: Int)] {
        var pixels: [(x: Int, y: Int)] = []
        for (turn, length) in [(hour.truncatingRemainder(dividingBy: 1), 4.0), (hour / 12, 2.3)] {
            let across = sin(turn * 2 * .pi), up = cos(turn * 2 * .pi)
            for i in 0...Int(length * 2) { pixels.append((Int((across * Double(i) / 2).rounded()), Int((up * Double(i) / 2).rounded()))) }
        }
        return pixels
    }

    // MARK: - Weather

    /// What the weather is doing to the picture, each from 0 to 1: how much of the sky is in cloud (at a half, the
    /// eleven clouds the city has always had), rain and snow falling, fog, snow lying, how wet the street is, and the
    /// wind across the screen, from −1 to 1, to the right when positive.
    struct Elements: Equatable {
        var cover: Float = 0.5, rain: Float = 0, snow: Float = 0, fog: Float = 0, settled: Float = 0, wet: Float = 0, wind: Float = 0

        /// Settings' picks by hand, in its menu's order from Cloudy on: a cloudy day, fog, rain and snow.
        static let picks = [Elements(cover: 0.92), Elements(fog: 1), Elements(cover: 1, rain: 0.6, wet: 1, wind: -0.3),
                            Elements(cover: 1, snow: 0.6, settled: 1, wind: 0.25)]

        /// How much of the sky a deck of rain or snow cloud hides: never all of it, so a sunset still warms a wet evening.
        var deck: Float { max(smoothstep(0, 0.35, rain), smoothstep(0, 0.35, snow)) * 0.85 }

        /// The weather of a live report, looking along the compass bearing `facing`, with what the report can't say
        /// from `kept`: snow that has settled where its snow depth reads nothing, and a street still wet from rain
        /// that has stopped. Open-Meteo's rain, showers and snowfall are the amounts of the last quarter of an hour.
        init(_ report: LiveWeather.Conditions, kept: (wet: Float, snow: Float), facing: Double) {
            let wetter = Float(report.rain + report.showers) * 4, deeper = Float(report.snowfall) * 4 // mm and cm an hour
            let code = report.code, snowing = deeper > 0 || (71...77).contains(code) || code == 85 || code == 86
            let raining = wetter > 0 || (!snowing && ((51...67).contains(code) || (80...82).contains(code) || code >= 95))
            cover = Float(report.cloudCover) / 100
            rain = raining ? min(1, 0.3 + wetter / 8) : 0
            snow = snowing ? min(1, 0.3 + deeper / 3) : 0
            // Rain and snow take the far rows by themselves, so they count for half of what the visibility says.
            fog = max(code == 45 || code == 48 ? 0.7 : 0, smoothstep(4000, 400, Float(report.visibility))) * (raining || snowing ? 0.5 : 1)
            settled = max(kept.snow, smoothstep(0, 0.08, Float(report.snowDepth)))
            wet = raining ? 1 : kept.wet
            wind = min(max(-sin(Float(report.windFrom - facing) * .pi / 180) * Float(report.wind) / 40, -1), 1)
        }

        init(cover: Float = 0.5, rain: Float = 0, snow: Float = 0, fog: Float = 0, settled: Float = 0, wet: Float = 0, wind: Float = 0) {
            (self.cover, self.rain, self.snow, self.fog, self.settled, self.wet, self.wind) = (cover, rain, snow, fog, settled, wet, wind)
        }

        /// Weather written out by hand, as "rain 0.3 wet 1 cover 0.8", to pin a picture of what no pick in Settings
        /// shows (the doc's Checking it). Nil unless every other word is an element's name, with its amount after it.
        init?(pinned text: String?) {
            let names: [Substring: WritableKeyPath<Elements, Float>] = ["cover": \.cover, "rain": \.rain, "snow": \.snow, "fog": \.fog,
                                                                        "settled": \.settled, "wet": \.wet, "wind": \.wind]
            guard let words = text?.split(separator: " "), !words.isEmpty, words.count % 2 == 0 else { return nil }
            self.init()
            for i in stride(from: 0, to: words.count, by: 2) {
                guard let element = names[words[i]], let amount = Float(words[i + 1]) else { return nil }
                self[keyPath: element] = amount
            }
        }

        /// What is left lying `hours` after the last report, now that this one is in: the street is wet while it
        /// rains and dries in an hour and a half; snow settles 6 cm deep to cover everything, melts by the degree
        /// above freezing, and a dusting the report's snow depth never counted is gone in two days at the most.
        static func kept(_ was: (wet: Float, snow: Float), after hours: Float, of report: LiveWeather.Conditions) -> (wet: Float, snow: Float) {
            let fell = Float(report.snowfall) * 4 * hours
            return (report.rain + report.showers > 0 ? 1 : max(0, was.wet - hours / 1.5),
                    fell > 0 ? min(1, was.snow + fell / 6) : max(0, was.snow - hours * (max(0, Float(report.temperature)) * 0.08 + 1 / 48)))
        }

        /// A step from this weather toward `aim`, no element by more than `share` of its range, and onto `aim`
        /// itself at the last, so the easing ends.
        func eased(toward aim: Elements, by share: Float) -> Elements {
            func step(_ a: Float, _ b: Float, _ range: Float = 1) -> Float { abs(b - a) <= share * range ? b : a + (b > a ? share : -share) * range }
            return Elements(cover: step(cover, aim.cover), rain: step(rain, aim.rain), snow: step(snow, aim.snow), fog: step(fog, aim.fog),
                            settled: step(settled, aim.settled), wet: step(wet, aim.wet), wind: step(wind, aim.wind, 2))
        }
    }

    /// The weather showing, or nil under Settings' Clear skies, where nothing in this section paints or adds a thing
    /// and the city is as it was before it had weather; and the weather it is easing toward.
    private(set) var elements: Elements?
    private var aim = Elements()
    private var weatherPick = 0, easedAt = Date.distantPast, snapped = false, stale = false
    /// What the live report doesn't say, saved so it outlasts the app: when the last report was counted, and how wet
    /// the street and how deep the snow were then (`Elements.kept`). Three numbers, written once a report. And the
    /// key a picture's weather is pinned under, which only someone checking the wallpaper sets (`Elements(pinned:)`).
    private static let keptKeys = (at: "city.weatherAt", wet: "city.weatherWet", snow: "city.weatherSnow", pin: "city.weatherPin")
    /// Refresh Now on Pixel City's page in Settings, for Follow the weather: there once the weather is.
    static var weatherRefresh: Refresh? { offersUnfinished ? .weather : nil } // unhide: `.weather`, on the entry in Scenes.swift itself
    private var skyBehind: Pixels?  // the sky as last painted, for fog to fade things into and a wet street to mirror
    private var snowTone = RGB.one  // settled snow in the light of the moment
    private var sunDim: Float = 1   // how much of the Sun's and the Moon's light gets through the cloud
    private var scud = RGB.one      // the sky's own tone under a deck, which the clouds below it are darker than
    private var fogRow = 0          // which of the Waterfront's rows of buildings the repaint has reached
    private var lamps: [(x: Int, y: Int)] = [] // the street's lamps, as the repaint comes to them
    private var falling: [SKSpriteNode?] = [nil, nil], fallingLooks: [[SKUniform]] = [[], []] // rain and snow, in front of everything
    private var wetCars: [(car: Int, image: SKSpriteNode)] = [] // the far lane's cars in the wet road
    private var cloudRanks: [Float] = [], cloudsOut: [Bool] = [] // the cover each cloud comes out at, and whether it is out
    private var dryRate: Int?       // the battery's ceiling the city had before rain lifted it
    /// How many clouds are out, for the tests.
    var cloudsShowing: Int { cloudsOut.isEmpty ? clouds.count : cloudsOut.filter { $0 }.count }
    var rainFalling: Bool { falling[0] != nil } // likewise, as is the next
    var snowFalling: Bool { falling[1] != nil }

    /// Foothills and the Long Bridge take their fog as a bank with the sky clear over it: in the valley, and over the deck.
    private var banked: Bool { city == .foothills || city == .bridge }
    /// How much of the sky is hidden: by a deck of rain or snow cloud, or by fog where it isn't a bank.
    private var hides: Float { elements.map { max($0.deck, banked ? 0 : $0.fog * 0.92) } ?? 0 }
    /// Rain falls 80 and 120 pixels a second, three or four pixels a frame at 30 frames a second, which is a streak's
    /// own length: slower than that a streak jumps clear of where it was. So rain lifts the battery's ceiling
    /// wherever there is one. Snow falls 15 pixels a second at most and needs nothing.
    private var pouring: Bool { (elements?.rain ?? 0) > 0.02 }
    /// What is left of the Foothills' snow line with snow lying: all of it with none, and with the valley white the
    /// two rocky ridges are white to their feet. The forested foothills in front stay dark: white as well, the
    /// mountains were grey on grey.
    private var snowLineKept: Float { 1 - 0.94 * (elements?.settled ?? 0) }
    /// How much of the Sun's glow and halo shows in the sky: all of it but under a deck of rain or snow cloud. Fog
    /// keeps them, a pale Sun in the murk.
    private var sunShows: Float { 1 - min(1, (elements?.deck ?? 0) * 1.18) }

    /// A new live report: counts what it leaves lying, once however many copies of the scene are showing, and has the
    /// next frame begin easing toward it.
    @objc private func weatherReported() {
        guard weatherPick == 1, let report = LiveWeather.shared.latest, let at = LiveWeather.shared.updated?.timeIntervalSince1970 else { return }
        let saved = UserDefaults.standard, last = saved.double(forKey: Self.keptKeys.at)
        if at > last + 1 {
            let kept = Elements.kept((Float(saved.double(forKey: Self.keptKeys.wet)), Float(saved.double(forKey: Self.keptKeys.snow))),
                                     after: last > 0 ? Float(at - last) / 3600 : 0, of: report)
            for (key, value) in [(Self.keptKeys.at, at), (Self.keptKeys.wet, Double(kept.wet)), (Self.keptKeys.snow, Double(kept.snow))] {
                saved.setIfChanged(value, forKey: key)
            }
        }
        stale = true
    }

    /// The weather for this repaint: Settings' pick, or the live report with what was left lying. A pick by hand
    /// shows at once, as any setting does, and so does a new scene's first weather; a new report eases in over a
    /// minute and a half, a repaint every two seconds (`weatherMoves`), so nothing pops.
    private func forecast() {
        let pick = spaceport ? 0 : Int(knob(.weather))
        guard pick > 0 else { return (elements, weatherPick, sunDim, skyBehind) = (nil, 0, 1, nil) }
        let saved = UserDefaults.standard, kept = (wet: Float(saved.double(forKey: Self.keptKeys.wet)), snow: Float(saved.double(forKey: Self.keptKeys.snow)))
        aim = pick > 1 ? Elements.picks[min(pick, Elements.picks.count + 1) - 2] : Elements(pinned: saved.string(forKey: Self.keptKeys.pin))
            ?? LiveWeather.shared.latest.map { Elements($0, kept: kept, facing: facing) } ?? Elements(settled: kept.snow, wet: kept.wet)
        snapped = elements == nil || pick != weatherPick
        elements = snapped ? aim : elements?.eased(toward: aim, by: Float(Date().timeIntervalSince(easedAt)) / 90)
        (weatherPick, easedAt, stale) = (pick, Date(), false)
    }

    /// Each frame: while the weather is on its way to a new report, a repaint every two seconds; and the wet road's
    /// image of each car follows the car's own picture.
    private func weatherMoves() {
        guard let now = elements else { return }
        if stale || now != aim, abs(Date().timeIntervalSince(redrawnAt)) >= 2 { redraw() }
        for wet in wetCars where wet.image.texture !== cars[wet.car].node.texture {
            (wet.image.texture, wet.image.size) = (cars[wet.car].node.texture, cars[wet.car].node.size)
        }
    }

    /// The sky's colours under this weather. Rain and snow fall from a deck of cloud: the clear sky's own brightness
    /// with most of the colour gone, darker the harder it falls, and by night lit from below by the city. Fog has no
    /// sky in it at all, one pale tone. A cloudy day changes nothing here: its sky is the clear one, with more
    /// clouds in it, so a week of cloud still has its sunsets.
    private func overcast(_ top: inout RGB, _ horizons: inout [RGB], _ horizon: inout RGB) {
        forecast()
        guard let now = elements, hides > 0 else { return }
        let deck = now.deck, murk = banked ? 0 : now.fog * 0.92, wet = max(now.rain, now.snow * 0.5)
        func lum(_ c: RGB) -> Float { c.x * 0.3 + c.y * 0.59 + c.z * 0.11 }
        let high = mix(RGB(repeating: mix(lum(top), 0.74, 0.45 * (1 - wet) * (1 - night))) * RGB(0.96, 0.99, 1.07) * mix(1, 0.8, wet), rgb(46, 40, 60), night * 0.85)
        func low(_ c: RGB) -> RGB { mix(RGB(repeating: lum(c)) * RGB(0.97, 0.99, 1.05) * mix(1, 0.88, wet), rgb(84, 66, 90), night * 0.85) }
        func fogged(_ c: RGB) -> RGB { mix(mix(low(c), .one, 0.22), rgb(74, 62, 82), night * 0.9) }
        top = mix(mix(top, high, deck), fogged(horizon) * mix(1.04, 0.8, night), murk)
        horizons = horizons.map { mix(mix($0, low($0), deck), fogged($0), murk) }
        behind = mix(mix(behind, low(behind), deck), fogged(behind), murk)
        horizon = horizons[w / 2]
        scud = mix(top, horizon, 0.5)
    }

    /// Hides the stars, the planets, the Moon and the Sun behind the cloud or the fog, by fading the finished sky
    /// back toward the `empty` one painted before they went in; and keeps the sky for what is painted after.
    private func cloudOver(_ px: inout Pixels, _ empty: Pixels?) {
        if let empty { px.fade(toward: empty, min(1, hides * 1.18)) }
        skyBehind = elements == nil ? nil : px
    }

    /// Under cloud or in fog the light is the sky's alone, flat and a little dimmer, and the Sun and Moon reach the
    /// walls only as far as the cloud lets them. Settled snow is the brightest thing in the day's light, and by night
    /// takes the city's glow.
    private func dimTheLight() {
        guard let now = elements else { return }
        let hidden = hides, el = Float(sunAt.elevation), wet = max(now.rain, now.snow * 0.5)
        let flat = mix(mix(RGB(0.78, 0.8, 0.84), RGB(0.44, 0.44, 0.52), smoothstep(12, -2, el)) * mix(1, 0.88, wet), RGB(0.2, 0.2, 0.29), night)
        ambient = mix(ambient, flat, hidden)
        sunDim = (1 - 0.92 * now.deck) * (1 - (banked ? 0 : 0.85 * now.fog)) * (1 - 0.3 * smoothstep(0.6, 1, now.cover))
        (keyRight, keyLeft, keyFront, keyTop) = (keyRight * sunDim, keyLeft * sunDim, keyFront * sunDim, keyTop * sunDim)
        moonKey = (moonKey.right * sunDim, moonKey.left * sunDim, moonKey.front * sunDim, moonKey.top * sunDim)
        snowTone = pointwiseMin(rgb(238, 242, 250) * (ambient * 1.16 + keyTop * 0.6) + rgb(104, 76, 112) * 0.4 * night, .one)
        (fogRow, lamps) = (0, [])
    }

    /// Before a building is painted. On the Waterfront in fog, each row of buildings fades into it before the next
    /// goes in front, so the two far rows are gone and the near one stands clear of them. With snow lying, it
    /// returns what is painted where the building will stand, for `weather(on:_:since:)` to tell the building by.
    private func weather(before b: Building, _ px: inout Pixels) -> [SIMD4<Float>]? {
        guard let now = elements else { return nil }
        if now.fog > 0, city == .waterfront, let sky = skyBehind {
            let row = b.kind == .haze ? 0 : b.far ? 1 : 2
            if row > fogRow { px.veil(toward: sky) { _, _ in now.fog * 0.75 } }
            fogRow = row
        }
        return now.settled > 0 ? px.patch(plot(of: b).columns, plot(of: b).rows) : nil
    }

    /// The columns and rows a building is painted in, with room for a cornice either side and a crown or a spire above.
    private func plot(of b: Building) -> (columns: Range<Int>, rows: Range<Int>) {
        let base = min(max(b.base ?? ground, 0), h - 1), left = min(max(b.x - 2, 0), w)
        return (left..<max(left, min(w, b.x + b.width + 2)), base..<max(base, min(h, base + b.height + 26)))
    }

    /// Once a building is painted: snow on its roof, its ledges and whatever stands on it, fainter the farther off
    /// it is. A hipped roof of tiles is white all over, and so is a roof seen from above, the Overlook's, round
    /// whatever stands on it.
    private func weather(on b: Building, _ px: inout Pixels, since bare: [SIMD4<Float>]?) {
        guard let now = elements, let bare else { return }
        let at = plot(of: b), base = b.base ?? ground, top = base + b.height
        let far: Float = b.kind == .haze ? 0.35 : b.far ? 0.65 : b.kind == .block ? 1 - 0.6 * Float(base) / Float(ground) : 1
        let flat = b.kind == .block ? top + 1..<top + b.pitch : b.kind == .house && b.roof != .setback && b.roof != .ledge ? top..<h : nil
        px.settle(snowTone, min(1, now.settled * 1.4) * far, at.columns, at.rows, since: bare, all: flat, only: b.kind == .block ? px[b.x, top + 1] : nil)
    }

    /// Once the rows of buildings and the parks are in: snow on the parks' hedges and trees, and fog over what
    /// stands nearest. On the Waterfront the near row thins into the fog with height, in ten flat bands dithered
    /// where they meet (more than that was a crosshatch over the windows); in the other cities the farther up the
    /// screen a thing stands the farther off it is, so the fog takes it by the row, and whatever is painted after
    /// this (the harbour, the airfield, our own roof) is near enough to stand clear.
    private func weatherOverTheRows(_ px: inout Pixels, since lawn: [SIMD4<Float>]?) {
        guard let now = elements else { return }
        if let lawn { px.settle(snowTone, min(1, now.settled * 1.4), 0..<w, ground..<h, since: lawn) }
        guard now.fog > 0, !banked, let sky = skyBehind else { return }
        let fog = now.fog, ground = ground
        if city == .waterfront {
            let room = Float(h - ground)
            func band(_ y: Int) -> Float { min(10, (max(0, Float(y - ground) / room) * 17).rounded(.down)) }
            px.veil(toward: sky) { x, y in fog * (0.12 + 0.062 * (bayer(x, y) > 0.5 ? band(y + 1) : band(y))) }
        } else {
            let (near, far) = city == .hillside ? (harbour, harbour + h / 2) : (0, ground)
            px.veil(toward: sky) { _, y in fog * (y >= far ? 0.94 : mix(0.12, 0.85, (Float(y - near) / Float(far - near) * 8).rounded(.down) / 8)) }
        }
    }

    /// Once the ground is painted: the Foothills' valley under snow, and a bank of fog lying in it; the Long
    /// Bridge's bank again, behind the bridge, where it thins out over the water toward us; and the Overlook's far
    /// expressway, painted with our own roof, gone into the fog with the skyline it runs along.
    private func weatherOnTheGround(_ px: inout Pixels) {
        guard let now = elements else { return }
        if city == .bridge { fogBank(into: &px, foot: footings, top: deck, fade: 5) }
        if city == .overlook, now.fog > 0, let sky = skyBehind { px.veil(toward: sky) { [ground] _, y in y >= ground ? now.fog * 0.94 : 0 } }
        guard city == .foothills else { return }
        if now.settled > 0 {
            // Snow covers the grass and the fields, which keep a tenth of their own colour so the valley still has
            // its strips, and the roofs; not the highway, nor anything as dark as a tree against the grass.
            let grass = px[w / 2, ground - 1], snow = snowTone, amount = min(1, now.settled * 1.3) * 0.9
            let dark = (grass.x * 0.3 + grass.y * 0.59 + grass.z * 0.11) * 0.62
            px.retouch(0..<ground) { _, y, c in
                let lit = c.x - c.z > 0.3 && c.x > 0.6 // a window's lamp
                return y >= ground - 17 && y < ground - 13 || c.x * 0.3 + c.y * 0.59 + c.z * 0.11 < dark || lit ? c : mix(c, snow, amount)
            }
        }
        fogBank(into: &px, foot: ground - 3, top: ground + 1, fade: 4)
    }

    /// A colour of open ground under settled snow, which leaves a tenth of it showing; or of land seen far off,
    /// white hills hazed toward the `far` horizon.
    private func snowy(_ colour: RGB, far horizon: RGB? = nil) -> RGB {
        guard let now = elements, now.settled > 0 else { return colour }
        return mix(colour, horizon.map { mix(snowTone, $0, 0.45) } ?? snowTone, min(1, now.settled * 1.3) * (horizon == nil ? 0.9 : 0.85 / 1.3))
    }

    /// A line of settled snow, `width` pixels from `x` along the row `y`.
    private func snow(on px: inout Pixels, _ x: Int, _ y: Int, _ width: Int) {
        guard let now = elements, now.settled > 0 else { return }
        px.fill(x, y, width, 1, snowTone, min(1, now.settled * 1.4))
    }

    /// The street under snow: the pavements white, the road ploughed to slush with a white line along each kerb.
    private func snowOnTheStreet(_ px: inout Pixels, road: RGB) {
        guard let now = elements, now.settled > 0 else { return }
        let y0 = streetBase, a = min(1, now.settled * 1.4)
        px.fill(0, y0 + 21, w, 5, snowTone, a)
        px.fill(0, y0 + 21, w, 1, snowTone * 0.8, a)
        px.fill(0, y0 + 4, w, 17, mix(road, snowTone, 0.22), a)
        for y in [y0 + 4, y0 + 20] { px.fill(0, y, w, 1, snowTone * 0.9, a) }
        px.fill(0, y0, w, 4, snowTone, a)
    }

    /// A street lamp in the weather, its arm at (`x`, `y`): snow along the arm, and in fog by night a halo round the
    /// lamp, three flat rings of its light, each dithered only on its last pixel. It is noted for the wet street's
    /// streaks and for the rain to show in its light.
    private func weather(onLamp px: inout Pixels, x: Int, y: Int, light: RGB) {
        guard let now = elements else { return }
        lamps.append((x, y))
        snow(on: &px, x, y + 1, 4)
        for (r, a) in [(12, 0.05), (8, 0.08), (5, 0.12)] as [(Int, Float)] where now.fog > 0 && night > 0.3 {
            for dy in -r...r {
                for dx in -r...r where dx * dx + dy * dy <= (r - 1) * (r - 1) || (dx * dx + dy * dy <= r * r + 1 && bayer(x + dx, y + dy) > 0.5) {
                    px.plot(x + 2 + dx, y - 1 + dy, light, a * night * now.fog)
                }
            }
        }
    }

    /// A wet street. The far pavement and the road mirror what stands along them (shop fronts, lit windows, the sky
    /// in the gaps), stretched half as tall again as wet tarmac smears a reflection toward us, bright things keeping
    /// their brightness; and by night a long streak of light under each lamp. The pavement keeps its own colour,
    /// darker, with a faint image; the road is the mirror, and past its first rows every other row of the image
    /// thins, as the wet breaks a reflection into streaks. (An even mirror on both read as a glass floor.)
    private func wetTheStreet(_ px: inout Pixels) {
        guard let now = elements, now.wet > 0, city == .waterfront, let sky = skyBehind else { return }
        let y0 = streetBase, wet = min(1, now.wet * 1.5), source = px, depth = Float(ground - y0) * 1.7
        for y in y0 + 4..<ground {
            let d = ground - 1 - y, from = ground + d * 2 / 3, pavement = y >= y0 + 21
            let streak: Float = !pavement && d > 8 && y % 2 == 0 ? 0.4 : 1
            for x in 0..<w {
                let above = source[x, from], s = above.w < 0.5 ? sky[x, from] : above, under = source[x, y]
                let c = RGB(s.x, s.y, s.z), bright = smoothstep(0.6, 1, c.max())
                let share = (pavement ? 0.12 + 0.2 * bright : 0.3 + 0.42 * bright) * streak * (1 - Float(d) / depth)
                px.plot(x, y, mix(RGB(under.x, under.y, under.z) * mix(1, pavement ? 0.82 : 0.76, wet), c, wet * share))
            }
        }
        guard night > 0.3 else { return }
        for lamp in lamps {
            for (rows, a) in [(16...22, 0.16), (9...15, 0.42), (5...8, 0.2)] as [(ClosedRange<Int>, Float)] {
                for y in rows { px.fill(lamp.x + 2, y0 + y, 2, 1, rgb(255, 214, 140), a * night * wet) }
            }
        }
    }

    /// A bank of fog painted into a picture, so the water mirrors it, as dense as the fog is: over the Long
    /// Bridge's deck with the tower tops and the cables clear, and in the Foothills' valley with the town's towers
    /// and the mountains clear. Two banks, the one behind a little higher and in shade; each has a top of low round
    /// heaps a few rows above `top`, is thin along that top so what stands in it comes out of it by degrees, solid
    /// below, and under `foot` thins toward us in three flat steps of `fade` rows. Lit as the clouds are. (Fifty
    /// rows of it were a white slab.)
    private func fogBank(into px: inout Pixels, foot: Int, top: Int, fade: Int) {
        guard let now = elements, now.fog > 0, banked else { return }
        let tones = vapour().tones, top = top + Int(mix(2, 7, now.fog)), thick = min(1, now.fog * 1.5)
        var rng = SeededRandom(state: 404 + UInt64(city.rawValue))
        for (lift, body, rim) in [(5, mix(tones[1], tones[2], 0.55), mix(tones[1], tones[2], 0.2)), (0, tones[1], tones[0])] as [(Float, RGB, RGB)] {
            var line = [Float](repeating: Float(top) + lift - 4, count: w)
            var x = -10
            while x < w + 10 { // heaps along the top, wider than they are tall
                let r = Float.random(in: 7...18, using: &rng), cy = Float(top) + lift + .random(in: -3...2, using: &rng) - r * 0.5
                for i in stride(from: x - Int(r), through: x + Int(r), by: 1) where i >= 0 && i < w {
                    line[i] = max(line[i], cy + (r * r - Float(i - x) * Float(i - x)).squareRoot() * 0.5)
                }
                x += Int(r * .random(in: 0.9...1.7, using: &rng))
            }
            for x in 0..<w {
                let crown = Int(line[x])
                for y in (foot - fade * 3)...max(crown, foot - fade * 3) {
                    let depth = crown - y, step = y >= foot ? 3 : (y - (foot - fade * 3)) / fade
                    let thin: Float = depth < 2 ? 0.6 : depth < 5 ? 0.82 : 1
                    px.plot(x, y, depth == 0 ? rim : body, thick * thin * (step >= 3 ? 1 : [0.3, 0.55, 0.8][step]))
                }
            }
        }
        for _ in 0..<w / 36 { // fog lies in layers: a few long lenses of shade inside it
            let x = Int.random(in: -20..<w, using: &rng), y = Int.random(in: foot + 2...max(foot + 2, top - 6), using: &rng), length = Int.random(in: 24...70, using: &rng)
            px.fill(x, y, length, 1, mix(tones[1], tones[2], 0.45), thick)
            px.fill(x + 3, y + 1, length - 8, 1, mix(tones[1], tones[2], 0.45), thick)
        }
    }

    /// The clouds' light in this weather, with as many of them out as the cover asks for: the eleven the city has
    /// always had by half cover, in an order that keeps them spread along their rows, and past that up to twelve
    /// more, greyer as they close in. A cloud comes and goes in a slow fade, never a pop. None show in fog.
    private func cloudLight() -> (tones: [RGB], sunlit: [RGB], twilight: Float, shadow: Float, side: Int) {
        var light = vapour()
        guard let now = elements else {
            if !cloudRanks.isEmpty { // the weather has been switched off: back to the eleven
                for cloud in clouds[cloudsOut.count - 12..<cloudsOut.count] { cloud.node.removeFromParent() }
                clouds.removeLast(12)
                for cloud in clouds {
                    cloud.node.removeAction(forKey: "weather")
                    (cloud.node.alpha, cloud.node.isHidden) = (1, false)
                }
                (cloudRanks, cloudsOut) = ([], [])
            }
            return light
        }
        if cloudRanks.isEmpty { moreClouds() }
        let grey = smoothstep(0.5, 1, now.cover)
        light.tones = light.tones.enumerated().map { i, c in
            mix(c, RGB(repeating: c.x * 0.3 + c.y * 0.59 + c.z * 0.11) * RGB(0.96, 0.98, 1.03) * [0.95, 0.86, 0.76][i], grey * 0.8)
        }
        // Under a deck they are the darker scud below it: paler than the deck, they were outlined ghosts.
        if now.deck > 0 { light.tones = light.tones.enumerated().map { i, c in mix(c, scud * [0.98, 0.86, 0.76][i], now.deck / 0.85) } }
        light.twilight *= 1 - min(1, hides * 1.18)
        for (i, cloud) in clouds.enumerated() {
            let out = cloudRanks[i] <= now.cover && (banked || now.fog < 0.5)
            guard out != cloudsOut[i] || snapped else { continue }
            cloudsOut[i] = out
            cloud.node.removeAction(forKey: "weather")
            if snapped { (cloud.node.alpha, cloud.node.isHidden) = (1, !out) }
            else if out { cloud.node.run(.sequence([.fadeAlpha(to: 0, duration: 0), .unhide(), .fadeIn(withDuration: 6)]), withKey: "weather") }
            else { cloud.node.run(.sequence([.fadeOut(withDuration: 6), .hide()]), withKey: "weather") }
        }
        return light
    }

    /// Twelve more clouds for a sky more than half covered, in the same three rows as the eleven and drifting at
    /// the same paces, from draws of their own so nothing else laid out moves. Each cloud gets the cover it comes out at.
    // ponytail: the rows' sizes and paces are `layOut`'s, written out again: fold the two together if either changes.
    private func moreClouds() {
        var draws = SeededRandom(state: 99 + UInt64(city.rawValue))
        let room = Float(h - skyBase), own = clouds.count
        for (count, wide, tall, low, high, pace) in [(5, 26...60, 5...9, 0.1, 0.26, 0.2), (4, 60...96, 16...24, 0.3, 0.5, 0.5),
                                                     (3, 100...150, 30...40, 0.54, 0.7, 1.0)] as [(Int, ClosedRange<Int>, ClosedRange<Int>, Float, Float, Float)] {
            // Sized, spaced and paced by `fit`, as `layOut`'s are, so at Fine they are the eleven's size on the screen.
            let start = Float.random(in: 0..<Float(cloudSpan), using: &draws), speed = pace * .random(in: 0.85...1.15, using: &draws) * fit
            for i in 0..<count {
                let (width, height) = (fitted(Int.random(in: wide, using: &draws)), fitted(Int.random(in: tall, using: &draws)))
                let x = (start + (Float(i) + .random(in: -0.15...0.15, using: &draws)) * Float(cloudSpan) / Float(count))
                let cloud = Cloud(width: width, height: height, density: cloudField(width, height, &draws),
                                  x: x.truncatingRemainder(dividingBy: Float(cloudSpan)) - Float(fitted(70)), speed: speed)
                cloud.node.anchorPoint = CGPoint(x: 0.5, y: 0)
                cloud.node.size = CGSize(width: width, height: height)
                cloud.node.position = CGPoint(x: CGFloat(cloud.x.rounded(.down)), y: CGFloat(min(skyBase + Int(room * .random(in: low...high, using: &draws)), h - height - 3)))
                cloud.node.zPosition = 1 + CGFloat(pace) / 100 - 0.001 // behind the eleven of its row
                cloud.node.isHidden = true
                canvas.addChild(cloud.node)
                clouds.append(cloud)
            }
        }
        // The golden ratio's multiples fall evenly through a range in any number, so neighbours in a row come out far apart in cover.
        func spread(_ i: Int) -> Float { (Float(i) * 0.618034 + 0.31).truncatingRemainder(dividingBy: 1) }
        cloudRanks = (0..<own).map { 0.03 + 0.46 * spread($0) } + (0..<12).map { 0.52 + 0.44 * spread($0) }
        cloudsOut = Array(repeating: true, count: own) + Array(repeating: false, count: 12)
    }

    /// The last of a repaint: rain and snow falling in front of everything, the far lane's cars in the wet road, the
    /// Long Bridge's traffic lost in its fog, less of the Sun's glitter on the water under cloud, and the frame rate
    /// rain needs.
    private func dressWeather() {
        let now = elements ?? Elements()
        if !glitter.isEmpty, hides > 0 { glitter[0].vectorFloat4Value.y *= 1 - hides }
        // Rain is a pale streak and snow takes the light it falls through; both show in the street lamps' light by night.
        let tones = [pointwiseMin(rgb(226, 234, 246) * (ambient * 1.2) + rgb(40, 40, 60) * night, .one),
                     pointwiseMin(rgb(244, 246, 252) * (ambient * 1.25 + keyTop * 0.3) + rgb(36, 30, 44) * night, .one)]
        for (kind, amount) in [now.rain, now.snow].enumerated() {
            if amount <= 0 {
                falling[kind]?.removeFromParent()
                falling[kind] = nil
                continue
            }
            if falling[kind] == nil {
                let node = SKSpriteNode(color: .clear, size: CGSize(width: w, height: h))
                node.anchorPoint = .zero
                node.zPosition = 6
                // Its colour and strength; how thick it falls and how far the wind leans or carries it; and the street
                // lamps it shows in by night: the first one's column, their row, how far apart they stand and how bright.
                fallingLooks[kind] = [SKUniform(name: "u_tint", vectorFloat4: .zero), SKUniform(name: "u_fall", vectorFloat2: .zero),
                                      SKUniform(name: "u_lamp", vectorFloat4: .zero)]
                node.shader = SKShader(source: kind == 0 ? Self.rainShader : Self.snowShader,
                                       uniforms: fallingLooks[kind] + [SKUniform(name: "u_canvas", vectorFloat2: [Float(w), Float(h)]), WallpaperTime.now])
                canvas.addChild(node)
                falling[kind] = node
            }
            let tone = tones[kind], lit = lamps.count > 1 ? smoothstep(0.3, 0.8, night) : 0
            fallingLooks[kind][0].vectorFloat4Value = [tone.x, tone.y, tone.z, kind == 0 ? mix(0.42, 0.3, night) : 1]
            fallingLooks[kind][1].vectorFloat2Value = kind == 0 ? [amount * 0.09, now.wind * 0.5] : [amount * 0.4, now.wind * 6]
            fallingLooks[kind][2].vectorFloat4Value = lamps.count > 1 ? [Float(lamps[0].x) + 2.5, Float(lamps[0].y) - 1, Float(lamps[1].x - lamps[0].x), lit] : [0, -100, 46, 0]
        }
        // A car's image in the wet road: its own picture upside down under it, faint by day, and by night added to
        // the road as light, so its lamps keep their brightness. Only the far lane's: the near lane runs along the kerb.
        let wet = city == .waterfront ? min(1, now.wet * 1.5) : 0
        if wet > 0, wetCars.isEmpty {
            wetCars = cars.indices.filter { cars[$0].lane == 1 }.map { i in
                let image = SKSpriteNode()
                (image.anchorPoint, image.yScale, image.zPosition) = (CGPoint(x: 0.5, y: 0), -1, -0.4)
                cars[i].node.addChild(image)
                return (i, image)
            }
        }
        for car in wetCars {
            (car.image.isHidden, car.image.blendMode, car.image.alpha) = (wet <= 0, night > 0.5 ? .add : .alpha, CGFloat((night > 0.5 ? 0.4 : 0.28) * wet))
        }
        // The fog has the Long Bridge's deck and the Overlook's far expressway, and their traffic with them.
        let lost = CGFloat(city == .bridge ? 1 - min(1, now.fog * 1.5) : city == .overlook ? 1 - 0.94 * now.fog : 1)
        for car in cars where car.node.alpha != lost { car.node.alpha = lost }
        // Rain lifts the battery's ceiling while it falls, and gives it back after (the Airport sees to its own in `fly`).
        if city != .airport {
            if pouring, let own = batteryRate { (dryRate, batteryRate) = (own, nil) }
            else if !pouring, let own = dryRate { (dryRate, batteryRate) = (nil, batteryRate ?? own) }
        }
    }

    /// Rain, in two rows of streaks a pixel wide, the nearer longer and faster: 80 and 120 pixels a second. A
    /// streak keeps to its column, leant by the wind a pixel every few rows, and falls by whole pixels. By night it
    /// shows in the street lamps' light, a cone under each.
    // ponytail: the time wraps every 18 hours, when each streak jumps once; past a day and a half without the
    // rebuild a long-running wallpaper gets, `u_now` itself steps coarser than a frame. Count its own clock if that shows.
    private static let rainShader = """
    float streak(vec2 p, float t, float gap, float len, float speed, float slant, float density, float seed) {
        float col = p.x + floor(p.y * slant);
        float h = fract(sin(col * 12.9898 + seed) * 43758.5453);
        float y = p.y + mod(floor(t * speed * (0.85 + 0.3 * h)), gap * 512.0) + floor(h * gap * 7.0);
        float cell = floor(y / gap);
        float pick = fract(sin(col * 78.233 + cell * 37.719 + seed) * 43758.5453);
        return step(pick, density) * step(mod(y, gap), len - 0.5);
    }
    void main() {
        vec2 p = floor(v_tex_coord * u_canvas);
        float t = mod(u_now, 65536.0);
        float far = streak(p, t, 23.0, 3.0, 80.0, u_fall.y, u_fall.x, 3.0);
        float near = streak(p, t, 31.0, 5.0, 120.0, u_fall.y, u_fall.x * 0.7, 11.0);
        float lx = mod(p.x - u_lamp.x + u_lamp.z * 0.5, u_lamp.z) - u_lamp.z * 0.5;
        float dy = u_lamp.y - p.y;
        float cone = step(0.0, dy) * step(dy, 30.0) * step(abs(lx), 2.0 + dy * 0.45) * u_lamp.w;
        float a = min(1.0, max(near, far * 0.6) * u_tint.a * (1.0 + 2.5 * cone));
        vec3 c = mix(u_tint.rgb, vec3(1.0, 0.86, 0.6), cone * 0.8);
        gl_FragColor = vec4(c * a, a);
    }
    """

    /// Snow, in three rows of single pixels, far to near, at 6, 10 and 15 pixels a second: each flake falls by whole
    /// pixels in a cell of its own, swaying a pixel either way, and the wind carries all of them across.
    private static let snowShader = """
    float flake(vec2 p, float t, float cs, float speed, float drift, float density, float seed) {
        float y = p.y + mod(floor(t * speed), cs * 512.0);
        float cy = floor(y / cs);
        float sway = floor(sin(t * 0.7 + cy * 2.39 + seed) * 1.2 + 0.5);
        float x = p.x - sway - mod(floor(t * drift), cs * 512.0) + cs * 512.0;
        float cx = floor(x / cs);
        vec2 r = fract(sin(vec2(cx * 12.9898 + cy * 78.233 + seed, cx * 39.346 + cy * 11.135 + seed * 1.7)) * 43758.5453);
        vec2 at = floor(r * (cs - 0.01));
        float here = step(abs(x - cx * cs - at.x), 0.25) * step(abs(y - cy * cs - at.y), 0.25);
        return here * step(fract(r.x * 7.31 + r.y * 3.17), density);
    }
    void main() {
        vec2 p = floor(v_tex_coord * u_canvas);
        float far = flake(p, u_now, 8.0, 6.0, u_fall.y * 0.5, u_fall.x, 3.0);
        float mid = flake(p, u_now, 12.0, 10.0, u_fall.y * 0.8, u_fall.x, 11.0);
        float near = flake(p, u_now, 19.0, 15.0, u_fall.y, u_fall.x, 23.0);
        float lx = mod(p.x - u_lamp.x + u_lamp.z * 0.5, u_lamp.z) - u_lamp.z * 0.5;
        float dy = u_lamp.y - p.y;
        float cone = step(0.0, dy) * step(dy, 30.0) * step(abs(lx), 2.0 + dy * 0.45) * u_lamp.w;
        float a = min(1.0, max(near, max(mid * 0.7, far * 0.45)) * u_tint.a * (1.0 + 2.5 * cone));
        vec3 c = mix(u_tint.rgb, vec3(1.0, 0.9, 0.7), cone * 0.8);
        gl_FragColor = vec4(c * a, a);
    }
    """

    // MARK: - Motion (every frame)

    override func update(_ currentTime: TimeInterval) {
        let dt = Float(min(max(currentTime - (lastUpdate ?? currentTime), 0), 0.1))
        lastUpdate = currentTime
        clock += TimeInterval(dt)
        if abs(Date().timeIntervalSince(redrawnAt)) >= 30 { redraw() }
        weatherMoves()
        while nextChange < changes.count, clock >= changes[nextChange].at { // a window changes, by itself
            changes[nextChange].node.isHidden.toggle()
            nextChange += 1
        }
        // Following real launches: ask the shared schedule now and then; it fetches only when a fetch is due.
        if following, abs(Date().timeIntervalSince(polledAt)) >= 15 { (polledAt, _) = (Date(), LaunchSchedule.shared.poll()) }

        for i in cars.indices where !cars[i].node.isHidden {
            let direction: Float = cars[i].lane == 0 ? 1 : -1
            // Close up behind a slower car instead of driving through it.
            var speed = cars[i].cruise
            for j in cars.indices where j != i && cars[j].lane == cars[i].lane && !cars[j].node.isHidden {
                let gap = (cars[j].x - cars[i].x) * direction - (cars[i].length + cars[j].length) / 2
                if gap > 0 && gap < 6 { speed = min(speed, cars[j].speed) }
            }
            cars[i].speed = speed
            cars[i].x += direction * speed * dt
            cars[i].node.position.x = CGFloat(cars[i].x.rounded(.down))
            if cars[i].x < -30 || cars[i].x > Float(w + 30) { cars[i].node.isHidden = true }
        }
        for lane in 0...1 where !cars.isEmpty && clock >= nextCar[lane] { // with no traffic it would try every frame
            spawnCar(lane: lane, at: lane == 0 ? -20 : Float(w + 20))
        }

        mirrorTraffic()
        walk(dt)
        for (i, boat) in boats.enumerated() { // each from its own waterline, as it bobs
            let node = boat.node, turned = node.xScale < 0
            reflect(i, from: Float(node.position.x) + (turned ? 0.5 : -0.5) * Float(node.size.width), foot: Float(node.position.y),
                    size: node.size, turned: turned)
        }

        for i in clouds.indices {
            clouds[i].x += clouds[i].speed * dt
            if clouds[i].x > Float(w + fitted(70)) { clouds[i].x -= Float(cloudSpan) } // off the right edge and round to the left, as `layOut` spaced them
            let x = CGFloat(clouds[i].x.rounded(.down))
            if clouds[i].node.position.x != x { clouds[i].node.position.x = x } // a pixel every second or more
        }

        if planeDirection == 0, clock >= nextPlane, city != .spaceport { // nothing flies over a launch site
            planeDirection = Bool.random() ? 1 : -1
            planeX = planeDirection > 0 ? -10 : Float(w + 10)
            plane.position.y = CGFloat(Int(Float(h) * Float.random(in: 0.8...0.93)))
            plane.xScale = CGFloat(planeDirection)
            plane.isHidden = false
        }
        for bird in flock where !bird.node.isHidden { // one slow turn in 26 seconds, on a wide flat ring that itself drifts about;
            // roosting birds are left alone, as `redraw` shows them before this runs
            let t = Float(clock), turn = t * 2 * .pi / 26 + bird.lag
            let x = Float(w) * 0.5 + 34 * sin(t / 41) + Float(w) * 0.19 / fit * cos(turn) + bird.offset.x
            let y = Float(h) * 0.37 + 5 * sin(t / 29) + 9 * sin(turn) + bird.offset.y
            bird.node.position = CGPoint(x: CGFloat(x.rounded(.down)), y: CGFloat(y.rounded(.down)))
            // A wheeling flock flashes pale and dark as its birds bank toward the light and away.
            let shade = CGFloat(0.5 + 0.5 * sin(turn + 0.8)) * CGFloat(1 - night)
            bird.node.color = NSColor(white: 0.2 + 0.6 * shade, alpha: 1)
        }
        if city == .bridge || city == .waterfront { // the freighter, far off at 2.2 pixels a second, or the ferry, nearer at 4.5
            let off = Float(ship.size.width) / 2 + 5 // its middle, once all of it is out of sight
            if shipDirection == 0, clock >= nextShip {
                shipDirection = Bool.random() ? 1 : -1
                shipX = shipDirection > 0 ? -off : Float(w) + off
                ship.xScale = CGFloat(shipDirection)
                ship.isHidden = false
            }
            shipX += shipDirection * (city == .bridge ? 2.2 : 4.5) * dt
            ship.position.x = CGFloat(shipX.rounded(.down))
            reflect(0, from: shipX.rounded(.down) - shipDirection * Float(ship.size.width) / 2, foot: Float(ship.position.y), size: ship.size,
                    turned: shipDirection < 0, hidden: shipDirection == 0)
            if shipDirection != 0, shipX < -off - 2 || shipX > Float(w) + off + 2 {
                (shipDirection, ship.isHidden) = (0, true)
                nextShip = clock + (city == .bridge ? .random(in: 90...240) : .random(in: 150...330))
            }
        }
        if city == .hillside { // the lantern turns once in eight seconds, with two beams: one swings past us every four
            let turn = clock * .pi / 4, look = Int(abs(cos(turn)) * 15.99), flash: CGFloat = abs(sin(turn)) > 0.985 ? 1 : 0.15
            if beacon.alpha != flash { beacon.alpha = flash }
            if look != beamLook, !beam.isHidden { (beamLook, beam.texture, beam.size) = (look, beamLooks[look], beamLooks[look].size()) }
        }
        // A meteor falls 80 pixels a second for six tenths of one, fading over the last of it; the next comes after
        // tonight's wait, half as long again or half as short.
        if meteorAt >= 0 {
            let t = Float(clock - meteorAt), along = (t * 80).rounded(.down)
            meteor.position = CGPoint(x: CGFloat(meteorFrom.x + meteorWay * along), y: CGFloat(meteorFrom.y - (along / 2).rounded(.down)))
            meteor.alpha = CGFloat(min(1, (0.6 - t) * 5))
            if t >= 0.6 { (meteorAt, meteor.isHidden) = (-1, true) }
        } else if clock >= nextMeteor {
            nextMeteor = clock + meteorEvery * .random(in: 0.5...1.5)
            if night > 0.9 { // only in the dark
                (meteorAt, meteorWay, meteors) = (clock, Bool.random() ? 1 : -1, meteors + 1)
                meteorFrom = SIMD2(.random(in: Float(w) * 0.1...Float(w) * 0.9), Float(skyBase) + Float(h - skyBase) * .random(in: 0.5...0.95))
                (meteor.xScale, meteor.isHidden) = (CGFloat(meteorWay), false)
            }
        }
        if city == .airport { fly(dt) }
        if city == .spaceport {
            launch(dt)
            liven(dt)
            // From eight seconds before lift-off (the Shuttle's engines light at 6.6) to the end of the climb, and while
            // anything is on its way down, things move every frame; the rest of the round steps 15 times a second at most.
            let flying = (flightTime ?? -100) > -8 || boosters.contains { $0.phase == .fall || $0.phase == .burn }
                || orbiter.phase == .glide || orbiter.phase == .roll
            (batteryRate, mainsRate) = flying ? (20, nil) : (15, 30)
        }
        if planeDirection != 0 {
            planeX += planeDirection * 7 * dt
            plane.position.x = CGFloat(planeX.rounded(.down))
            if planeX < -12 || planeX > Float(w + 12) {
                planeDirection = 0
                plane.isHidden = true
                nextPlane = clock + .random(in: 40...120)
            }
        }
    }

    /// Moves the Waterfront's people along the far pavement at 2 to 3 pixels a second, a step a pixel, and brings
    /// them on from either end as the hour's traffic wants: ten at the rush hours, one or none in the small hours.
    // ponytail: walkers aren't mirrored in the water: the squash leaves them three rows. Paint them into the traffic's strip if that ever shows.
    private func walk(_ dt: Float) {
        guard !walkers.isEmpty else { return }
        var out = walkers.filter { !$0.node.isHidden }.count
        let wanted = min(walkers.count, Int((Float(traffic * busy) * Float(walkers.count)).rounded()))
        for i in walkers.indices {
            if walkers[i].node.isHidden {
                guard out < wanted, clock >= walkers[i].due else { continue }
                let way: Float = Bool.random() ? 1 : -1, anywhere = walkers[i].due < 0 // the first ones are already out
                (walkers[i].way, walkers[i].speed) = (way, .random(in: 2...3))
                walkers[i].x = anywhere ? .random(in: 0..<Float(w)) : way > 0 ? -2 : Float(w + 2)
                walkers[i].node.xScale = CGFloat(way)
                walkers[i].node.isHidden = false
                out += 1
            }
            walkers[i].x += walkers[i].way * walkers[i].speed * dt
            let x = Int(walkers[i].x.rounded(.down))
            if x != walkers[i].at, i < walkerLooks.count {
                walkers[i].at = x
                walkers[i].node.position.x = CGFloat(x)
                walkers[i].node.texture = walkerLooks[i][x & 1]
            }
            if walkers[i].x < -3 || walkers[i].x > Float(w + 3) {
                walkers[i].node.isHidden = true
                walkers[i].due = clock + .random(in: 2...12)
                out -= 1
            }
        }
    }

    /// Puts a parked car from the pool on the road at `x`, if the spot is clear, and schedules the next one.
    private func spawnCar(lane: Int, at x: Float) {
        guard !cars.contains(where: { $0.lane == lane && !$0.node.isHidden && abs($0.x - x) < carGap }),
              let i = cars.firstIndex(where: { $0.lane == lane && $0.node.isHidden }) else { return }
        let isBus = Float.random(in: 0..<1) < 0.1
        cars[i].look = isBus ? carLooks.count - 1 : Int.random(in: 0..<carLooks.count - 1)
        cars[i].cruise = (isBus ? .random(in: 11...14) : .random(in: 14...22)) * carPace
        cars[i].speed = cars[i].cruise
        cars[i].x = x
        let look = carLooks[cars[i].look]
        cars[i].length = Float(look.length)
        cars[i].node.texture = night > 0.5 ? look.night : look.day
        cars[i].node.size = CGSize(width: look.length, height: look.height)
        cars[i].beam.position = CGPoint(x: CGFloat(look.length) / 2 - 1, y: -1)
        cars[i].node.position.x = CGFloat(x.rounded(.down))
        cars[i].node.isHidden = false
        nextCar[lane] = clock + .random(in: 1.5...6) / (traffic * busy) * (city == .airport ? 6 : 1)
    }

    // MARK: - The Airport's aircraft

    /// Moves the Airport's aircraft on through their rounds: down the approach and along the runway, off its far
    /// end and back along the taxiway to a stand, a wait there, on along the taxiway to the runway's other end,
    /// and away. One at a time has the runway, and all of them land and take off the same way, into the wind.
    private func fly(_ dt: Float) {
        let out: Float = 70, taxi: Float = 7 // how far past the screen's edge is out of sight; taxiing speed
        func edge(_ way: Float) -> Float { way > 0 ? -out : Float(w) + out } // where something heading that way comes in
        func gone(_ x: Float, _ way: Float) -> Bool { way > 0 ? x > Float(w) + out : x < -out }
        var clear = !flights.contains { $0.onRunway }
        let pace = flying
        // The runway changes direction only once the airfield has emptied, as a real one's traffic pauses for it.
        if flights.allSatisfy({ $0.phase == .away }) { runwayWay = windWay }
        for i in flights.indices {
            var f = flights[i]
            // Aircraft on the taxiway all go the same way; one holds while another is close ahead of it.
            let near = flights.indices.filter { $0 != i && flights[$0].taxiing && abs(flights[$0].x - f.x) < 80 }
            let held = near.contains { (flights[$0].x - f.x) * -f.way > 0 }
            // Time on a stand and time away run down at Settings' pace, so moving a slider shows at once, not at the next wait.
            if f.phase == .away || f.phase == .parked, clock < f.until { f.until += Double(dt) * (1 - pace) }
            switch f.phase {
            case .away: // back when its wait is over, the runway is clear and there's a stand for it
                let free = stands.indices.filter { stand in !flights.contains { (1...5).contains($0.phase.rawValue) && $0.stand == stand } }
                guard clock >= f.until, clear, runwayWay == windWay, let stand = free.randomElement() else { break }
                change(&f)
                (f.phase, f.stand, f.way, f.x, f.speed) = (.approach, stand, runwayWay, edge(runwayWay), 26)
                (f.slope, f.gear, f.berth, clear) = (0, true, 0, false)
            case .approach: // down a steady slope to the touchdown point, easing off with the nose up at the last
                f.x += f.way * f.speed * dt
                let left = (Float(w) * (0.5 - 0.2 * f.way) - f.x) * f.way
                f.height = left > 40 ? left * 0.105 : max(0, 4.2 * left * left / 1600)
                f.slope = left > 40 ? 0 : 0.06
                if left <= 0 { (f.phase, f.until, movements) = (.rollout, clock + 1.5, movements + 1) }
            case .rollout: // the nose comes down, and it slows along the runway and off its far end
                if clock >= f.until { f.slope = 0 }
                f.speed = max(10, f.speed - 1.3 * dt)
                f.x += f.way * f.speed * dt
                if gone(f.x, f.way) { (f.phase, f.until, clear) = (.vacated, clock + .random(in: 10...20), true) }
            case .vacated:
                if clock >= f.until, near.isEmpty { (f.phase, f.x, f.speed) = (.taxiIn, edge(-f.way), taxi) }
            case .taxiIn: // back along the taxiway, slowing as it pulls off onto its stand
                let left = (Float(stands[f.stand]) - f.x) * -f.way
                f.berth = 1 - min(max(left / 30, 0), 1)
                if !held { f.x -= f.way * min(taxi, 2.5 + left * 0.15) * dt }
                if left <= 0.5 { (f.phase, f.x, f.berth, f.until) = (.parked, Float(stands[f.stand]), 1, clock + .random(in: 150...330)) }
            case .parked: // its engines start a few seconds before it moves off
                if clock >= f.until, near.isEmpty { (f.phase, f.speed) = (.taxiOut, 0) }
            case .taxiOut: // off its stand, and on along the taxiway to the runway's other end
                f.speed = min(taxi, f.speed + 2 * dt)
                if !held { f.x -= f.way * f.speed * dt }
                f.berth = max(0, 1 - abs(f.x - Float(stands[f.stand])) / 30)
                if gone(f.x, -f.way) { (f.phase, f.until) = (.crossing, clock + .random(in: 8...16)) }
            case .crossing:
                if clock >= f.until, clear { (f.phase, f.x, f.speed, clear) = (.lineUp, edge(f.way), taxi + 2, false) }
            case .lineUp: // onto the runway, and a pause at the start of its run
                if (Float(w) * (0.5 - 0.4 * f.way) - f.x) * f.way > 0 {
                    f.x += f.way * f.speed * dt
                    f.until = clock + 4
                } else if clock >= f.until { (f.phase, f.speed) = (.takeoff, 0) }
            case .takeoff: // faster and faster, then the nose lifts, it leaves the ground and the wheels go up
                f.speed = min(36, f.speed + 3.5 * dt)
                f.x += f.way * f.speed * dt
                // ponytail: the nose goes no higher than 1 in 6, where the art still slides in clean steps; steeper
                // and its stripes break into checks. Draw a climbing aircraft by hand if it should pitch like a real one.
                if f.speed > 24 { f.slope = min(1 / 6, f.slope + 0.1 * dt) }
                if f.slope > 0.08 { f.height += f.speed * (f.slope * 1.25 - 0.02) * dt }
                f.gear = f.height < 12
                if gone(f.x, f.way) || f.height > Float(h) {
                    movements += 1
                    (f.phase, f.until, f.height, clear) = (.away, clock + .random(in: 40...150), 0, true)
                }
            }
            let y = f.onRunway ? Float(runway) + f.height : Float(taxiway) + f.berth * Float(apron - taxiway)
            f.node.position = CGPoint(x: CGFloat(f.x.rounded(.down)), y: CGFloat(y.rounded(.down)))
            let running = f.phase != .parked || clock > f.until - 8
            let look = [f.phase.rawValue, Int(f.slope * 50), f.gear ? 1 : 0, Int(f.berth * 4), running ? 1 : 0]
            let changed = look != f.look
            f.look = look
            flights[i] = f
            if changed { dress(i) }
            let up = (f.onRunway ? f.height.rounded(.down) : 0) - Float(flights[i].below) // its picture's foot, above the ground
            reflect(i, from: f.x.rounded(.down) - f.facing * Float(f.wheels), foot: Float(mirrorLine - wall) - up / 1.8, size: f.node.size,
                    turned: f.facing < 0, hidden: f.node.isHidden)
        }
        // Only an aircraft at speed on the runway or in the air outruns 15 frames a second: one taxiing does 7 pixels
        // a second, the apron's vans 8.
        let fast = flights.contains { $0.onRunway && $0.speed > 15 } || pouring // rain falls faster than either
        if fast != (batteryRate == nil) { (batteryRate, mainsRate) = fast ? (nil, 60) : (15, 30) }
    }

    /// A new aircraft for a flight: mostly airliners, some turboprops and one wide-body at most, in a livery of our
    /// own that no other aircraft on the airfield is wearing.
    private func change(_ f: inout Flight) {
        let heavy = flights.contains { $0.rows == widebody && $0.node !== f.node }
        f.rows = [airliner, airliner, airliner, airliner, turboprop, turboprop, heavy ? airliner : widebody].randomElement()!
        let liveries = [rgb(34, 120, 132), rgb(204, 84, 52), rgb(44, 62, 120), rgb(226, 176, 52), rgb(120, 60, 110), rgb(70, 140, 84)]
        f.accent = liveries.filter { paint in !flights.contains { $0.accent == paint } }.randomElement() ?? liveries[0]
        f.wheels = Array(f.rows.last!).firstIndex(of: "o") ?? 0
    }

    /// Gives an aircraft the look of this moment: its pitch and wheels, the light it stands in, the way it faces
    /// and which of its lights are on. The water mirrors the same picture.
    private func dress(_ i: Int) {
        let f = flights[i], slope = Float(Int(f.slope * 50)) / 50
        func lift(_ x: Int) -> Int { Int((Float(x - f.wheels) * slope).rounded()) }
        /// The column of the first or last of a character in the art, and its row counted up from the wheels.
        func find(_ ch: Character, last: Bool = false) -> (x: Int, y: Int) {
            let found = f.rows.enumerated().compactMap { r, row -> (x: Int, y: Int)? in
                let line = Array(row)
                return (last ? line.lastIndex(of: ch) : line.firstIndex(of: ch)).map { ($0, f.rows.count - 1 - r) }
            }
            return (last ? found.max { $0.x < $1.x } : found.min { $0.x < $1.x }) ?? (0, 0)
        }
        func spot(_ x: Int, _ y: Int) -> CGPoint { CGPoint(x: CGFloat(x - f.wheels) + 0.5, y: CGFloat(y + lift(x)) + 0.5) }
        let nose = find("o", last: true), tip = find("S"), mid = f.rows[0].count / 2
        let back = f.rows.count - (f.rows.firstIndex { Array($0)[mid] != "." } ?? 0) // its back, halfway along
        let landing = [.approach, .lineUp, .takeoff].contains(f.phase)
        // The light it stands in: the sky's and the Sun's, and at night the apron's floodlights once it's on its stand.
        let light = mix(ambient + keyFront + keyTop * 0.25, RGB(0.8, 0.74, 0.62), night * Float(Int(f.berth * 4)) / 4 * 0.6)
        let (texture, below) = aircraft(f.rows, accent: f.accent, slope: slope, gear: f.gear, wheels: f.wheels, light: light,
                                        lamp: landing ? (nose.x, nose.y + 1) : nil)
        let size = texture.size()
        (f.node.texture, f.node.size) = (texture, size)
        f.node.anchorPoint = CGPoint(x: CGFloat(f.wheels) / size.width, y: CGFloat(below) / size.height)
        flights[i].below = below
        if mirrors.indices.contains(i) { mirrors[i].picture.textureValue = texture }
        (f.beacon.position, f.lamp.position) = (spot(mid, back), spot(nose.x, nose.y + 1))
        (f.wingtip.position, f.strobe.position) = (spot(tip.x, tip.y), spot(tip.x, tip.y))
        f.node.xScale = CGFloat(f.facing)
        f.node.zPosition = f.onRunway ? 4.6 : f.berth > 0.5 ? 4.2 : 4.4
        f.node.isHidden = [.away, .vacated, .crossing].contains(f.phase)
        f.wingtip.color = f.facing > 0 ? NSColor(red: 0.2, green: 1, blue: 0.4, alpha: 1) : NSColor(red: 1, green: 0.2, blue: 0.15, alpha: 1)
        f.wingtip.alpha = CGFloat(night)
        f.beacon.isHidden = f.phase == .parked && clock <= f.until - 8
        f.strobe.isHidden = !f.onRunway
        f.lamp.isHidden = !landing
    }

    /// An aircraft from rows of characters, nose to the right, in this `light`, with its nose up by `slope` pixels
    /// for each pixel along: every column slides up or down whole pixels about the main wheels, which is how pixel
    /// art draws a shallow line. Without `gear` its wheels are up. Its cabin lights show after dark, and a landing
    /// light at `lamp` (a column, and a row above the wheels) if it has one on. Returns the picture and how far it
    /// reaches below the wheels.
    private func aircraft(_ rows: [String], accent: RGB, slope: Float, gear: Bool, wheels: Int, light: RGB,
                          lamp: (x: Int, y: Int)?) -> (texture: SKTexture, below: Int) {
        func lift(_ x: Int) -> Int { Int((Float(x - wheels) * slope).rounded()) }
        let width = rows[0].count, below = max(0, -lift(0)), height = rows.count + below + max(0, lift(width - 1))
        var paints: [Character: RGB] = [
            "W": rgb(236, 238, 240), "g": rgb(170, 176, 186), "c": accent, "T": accent, "h": rgb(200, 204, 212), "S": rgb(206, 210, 218),
            "s": rgb(150, 156, 168), "e": rgb(110, 116, 128), "E": rgb(196, 200, 208), "p": rgb(60, 62, 70), "w": rgb(70, 96, 130), "k": rgb(52, 70, 96),
        ]
        if gear { (paints["l"], paints["o"]) = (rgb(90, 94, 104), rgb(30, 30, 36)) }
        var px = Pixels(width, height)
        for (r, row) in rows.enumerated() {
            for (x, ch) in row.enumerated() {
                let y = rows.count - 1 - r + below + lift(x)
                if let colour = paints[ch] { px.plot(x, y, pointwiseMin(colour * light, .one)) }
                if ch == "w" { px.plot(x, y, rgb(255, 220, 140), min(1, night * 1.6)) }
            }
        }
        if let lamp { px.plot(lamp.x, lamp.y + below + lift(lamp.x), rgb(255, 250, 235)) }
        return (px.texture(), below)
    }

    /// Relative traffic for the hour: quiet small hours, rush hours at 8 and 17.
    private var traffic: Double {
        let table = [0.15, 0.1, 0.08, 0.08, 0.1, 0.25, 0.6, 0.95, 1, 0.7, 0.6, 0.65,
                     0.7, 0.65, 0.65, 0.75, 0.9, 1, 0.9, 0.7, 0.55, 0.45, 0.35, 0.25]
        return table[Int(hour) % 24]
    }

    // MARK: - Art

    /// The pool of light a car throws on the road ahead: an ellipse lying on the tarmac, fading in three steps.
    private lazy var headlightBeam: SKTexture = {
        var px = Pixels(14, 4)
        for x in 0..<14 {
            for y in 0..<4 where (Float(x) - 6) * (Float(x) - 6) / 56 + (Float(y) - 1.5) * (Float(y) - 1.5) / 3.2 <= 1 {
                px.plot(x, y, rgb(255, 232, 170), x < 5 ? 0.34 : x < 10 ? 0.22 : 0.12)
            }
        }
        return px.texture()
    }()

    /// A vehicle drawn as `rows` and painted in `body`, by day and by night.
    private func vehicle(_ rows: [String], body: RGB) -> (day: Pixels, night: Pixels) {
        func look(_ dark: Bool) -> Pixels {
            let paint = dark ? body * RGB(0.46, 0.48, 0.62) : body
            return picture(rows, ["B": paint, "#": paint * 0.85, "d": paint * 0.65,
                                  "w": dark ? rgb(30, 36, 52) : rgb(150, 186, 216),
                                  "W": dark ? rgb(255, 220, 140) : rgb(150, 186, 216),
                                  "h": dark ? rgb(255, 250, 215) : rgb(232, 232, 218),
                                  "t": dark ? rgb(255, 50, 50) : rgb(150, 30, 30), "o": rgb(24, 24, 30)])
        }
        return (look(false), look(true))
    }

    /// A vehicle far off: a dash of paint by day, and by night only its tail light and headlight.
    private func speck(_ length: Int, body: RGB) -> (day: Pixels, night: Pixels) {
        (picture([String(repeating: "B", count: length)], ["B": body]),
         picture(["t" + String(repeating: ".", count: length - 2) + "h"], ["t": rgb(255, 50, 50), "h": rgb(255, 250, 215)]))
    }

    /// A cloud's field of density, rows from the bottom, as the Spaceport's smoke is one: a long low hump for its body
    /// and round humps heaped on it, highest over the middle, cut flat along the bottom row.
    private func cloudField(_ width: Int, _ height: Int, _ rng: inout SeededRandom) -> [Float] {
        var field = [Float](repeating: 0, count: width * height)
        func hump(_ cx: Float, _ cy: Float, _ rx: Float, _ ry: Float) {
            for y in 0..<height {
                for x in 0..<width {
                    let (dx, dy) = ((Float(x) + 0.5 - cx) / rx, (Float(y) + 0.5 - cy) / ry)
                    field[y * width + x] += max(0, 1 - dx * dx - dy * dy)
                }
            }
        }
        let (wide, tall) = (Float(width), Float(height))
        hump(wide / 2, 0, wide * 0.42, tall * 0.55)
        let count = Int(wide * 0.8 / max(2.5, tall * 0.25)) // about one a radius apart, so they run together
        for i in 0..<count { // spread along it, so the top domes
            let u = 0.1 + 0.8 * (Float(i) + .random(in: 0.2...0.8, using: &rng)) / Float(count), dome = sin(u * .pi) // 0 at the ends, 1 in the middle
            let r = max(2.5, tall * Float.random(in: 0.22...0.34, using: &rng) * (0.65 + 0.35 * dome))
            let (cx, cy) = (wide * u, min(tall * (0.15 + 0.5 * dome) * .random(in: 0.75...1, using: &rng), tall - r))
            hump(cx, cy, r, r)
            guard height >= 12 else { continue }
            // A smaller bulge on its upper edge, so a heap has lobes.
            let (turn, small) = (Float.random(in: 0.35...2.8, using: &rng), r * .random(in: 0.35...0.45, using: &rng))
            hump(cx + 0.8 * r * cos(turn), min(cy + 0.8 * r * sin(turn), tall - small), small, small)
        }
        return field
    }

    // MARK: - The Spaceport

    // The Spaceport's places: the column the rocket stands at, the row of the pad's padDeck (the top of its mound),
    // the row a rocket's foot stands at on the launch mount, the hangar's left wall, and the columns of the two
    // landing zones.
    private var padX: Int { w * 46 / 100 }
    private var padDeck: Int { ground + 6 }
    private var mount: Int { padDeck + 4 }
    private var hangarX: Int { padX - 139 }
    private var zones: [Int] { [w * 77 / 100, w * 89 / 100] }
    // Starship's own pad, between the hangar and the ramp: its column, and the row of its launch mount's top.
    private var starX: Int { padX - 69 }
    private var starMount: Int { ground + 13 }
    // The row Starship's ship hangs at in the tower's arms: held 22 rows up, under its forward flaps, where the arms rest.
    private var shipCatch: Int { ground + 25 }
    /// Where the rocket on the pad stands: the launch mount's, or Starship's.
    private var site: SIMD2<Float> { pad.rocket.kit.caught ? [Float(starX) + 0.5, Float(starMount)] : [Float(padX) + 0.5, Float(mount)] }
    /// The column a booster comes down at: one of the two landing zones, or (2) the arms of Starship's tower.
    private func landing(_ zone: Int) -> Int { zone < zones.count ? zones[zone] : starX }

    /// The Spaceport: a launch site across a lagoon, seen from the bank the public watches from. Everything of its
    /// that moves is painted into one layer over the land, which the lagoon mirrors. Returns the top of the tower's
    /// mast, for the beacon.
    private func layOutSpaceport(_ rng: inout SeededRandom) -> (x: Int, y: Int) {
        downtown = 0.46
        for x in 0..<w { crest[x] = ground + 4 }
        // A rocket on the pad well into its count, so there's something to see at once, and a booster from the last
        // flight waiting for the crane, unless the rocket is a Falcon Heavy, whose two boosters need both zones.
        (pad, crane, plume, liftoffAt, trailFrom, launchShown, orbiter) = (Pad(), Crane(), [], -1000, nil, [], Orbiter())
        // The same rockets are left to fly as in the last scene, in an order of this one's own.
        hangar = Self.lastHangar
        hangar.landers.shuffle()
        hangar.others.shuffle()
        (pace, following) = (knob(.launches), knob(.live) > 0.5)
        (pad.phase, pad.until, pad.rocket, pad.flown) = (.count, clock + 24 * pace, nextRocket(), Bool.random())
        boosters = pad.rocket.kit.lands == 2 ? [] : [Booster(phase: .landed, zone: 1, until: clock + 2)]
        pad.x = roll(pad.rocket.kit) // it has rolled all the way out, so its strongback or crawler has that far to go home
        let rows = h - waterRows, texture = SKMutableTexture(size: CGSize(width: w, height: rows))
        texture.filteringMode = .nearest
        (launchTexture, smoke, smoked, density) = (texture, Bytes(w, rows, floor: waterRows), 0..<0, [])
        launchLayer = SKSpriteNode(texture: texture)
        launchLayer.anchorPoint = .zero
        launchLayer.size = texture.size()
        launchLayer.position.y = CGFloat(waterRows)
        launchLayer.zPosition = 4.5
        countdown = SKSpriteNode()
        countdown.anchorPoint = .zero
        countdown.size = CGSize(width: 31, height: 11)
        countdown.position = CGPoint(x: w * 9 / 100, y: 14)
        countdown.zPosition = 3
        (counted, board) = (("", ""), (false, false, false, -1, ""))
        // The two flags, the people and the pelicans are sprites of their own, so that they can move.
        (visitor, stars, crowd) = (SKSpriteNode(), SKSpriteNode(), SKSpriteNode())
        for (flag, x) in [(visitor, 59), (stars, 45)] {
            flag.anchorPoint = .zero
            flag.size = CGSize(width: 9, height: 6)
            flag.position.x = CGFloat(w * 9 / 100 + x)
            flag.zPosition = 3
        }
        stars.position.y = 34
        crowd.anchorPoint = .zero
        crowd.size = CGSize(width: w, height: 18)
        crowd.zPosition = 3
        (visiting, hoist, flagFrame, cheered) = (pad.rocket.kit.flag, pad.rocket.kit.flag == nil ? 0 : 1, -1, -100)
        pelicans = (0..<4).map { i in
            let bird = SKSpriteNode(texture: pelicanLooks[0])
            bird.anchorPoint = CGPoint(x: 0.5, y: 0)
            bird.size = CGSize(width: 8, height: 8)
            bird.zPosition = 2.9 // over the water, behind the bank
            bird.colorBlendFactor = 1
            bird.isHidden = true
            // Each beats its wings a few times and glides, a beat behind the bird in front, as a line of pelicans does.
            let beats = SKAction.repeat(.animate(with: [pelicanLooks[1], pelicanLooks[0], pelicanLooks[2], pelicanLooks[0]], timePerFrame: 0.16), count: 3)
            bird.run(.sequence([.wait(forDuration: Double(i) * 0.35), .repeatForever(.sequence([beats, .wait(forDuration: 2.4)]))]))
            return bird
        }
        (pelicanWay, nextPelicans) = (0, clock + .random(in: 20...90))
        // A flame's light by night, one of each for the rocket on its way up and for each of two boosters coming
        // down. The glow sits under the backdrop, so the far shore and the steelwork stand dark against it, and over
        // the clouds, which take it; the glitter lies on the water above our bank, under the pelicans and the people.
        let glow = glowLook(radius: 120)
        glitterLooks = glitter(width: 40, rows: waterRows - 11)
        func light(_ texture: SKTexture, z: CGFloat) -> SKSpriteNode {
            let node = SKSpriteNode(texture: texture)
            (node.size, node.zPosition, node.blendMode, node.colorBlendFactor, node.isHidden) = (texture.size(), z, .add, 1, true)
            return node
        }
        (glows, glitters) = ((0..<3).map { _ in light(glow, z: 1.9) }, (0..<3).map { _ in light(glitterLooks[0], z: 2.6) })
        for glitter in glitters { (glitter.anchorPoint, glitter.position.y) = (CGPoint(x: 0.5, y: 1), CGFloat(waterRows)) }
        return (padX + 11, padDeck + 74)
    }

    /// The glow a flame throws up the night sky, in white, to be tinted with the flame's colour and added to the sky:
    /// round, fading out to its edge in eight steps, each dithered into the next as the sky's own bands are.
    private func glowLook(radius: Int) -> SKTexture {
        var px = Pixels(radius * 2, radius * 2)
        for y in 0..<radius * 2 {
            for x in 0..<radius * 2 {
                let (dx, dy) = (Float(x - radius) + 0.5, Float(y - radius) + 0.5)
                let fade = max(0, 1 - (dx * dx + dy * dy).squareRoot() / Float(radius))
                px.plot(x, y, .one, (fade * fade * 8 + bayer(x, y) - 0.5).rounded(.down) / 8)
            }
        }
        return px.texture()
    }

    /// The light a flame throws down the lagoon by night, in white: dashes on every other row under it, the path
    /// they make widening toward us and thinning out to its edges. Three of them, to flicker between.
    private func glitter(width: Int, rows: Int) -> [SKTexture] {
        var rng = SeededRandom(state: 31)
        return (0..<3).map { _ in
            var px = Pixels(width, rows)
            for y in stride(from: 0, to: rows, by: 2) {
                let near = 1 - Float(y) / Float(rows), half = 2.5 + near * (Float(width) / 2 - 3) // 0 at the far shore, 1 nearest us
                var x = 0
                while x < width {
                    let dash = Int.random(in: 1...3, using: &rng), off = abs(Float(x) + Float(dash) / 2 - Float(width) / 2) / half
                    if off < 1, Float.random(in: 0..<1, using: &rng) < (1 - off) * (1 - off) * 0.9 {
                        px.fill(x, y, dash, 1, .one, (0.35 + 0.65 * (1 - off)) * (1 - 0.5 * near))
                    }
                    x += dash + Int.random(in: 0...2, using: &rng)
                }
            }
            return px.texture()
        }
    }

    /// For the tests: how many flames' light shows in the sky and on the lagoon.
    var nightLights: Int { zip(glows, glitters).filter { !$0.isHidden && !$1.isHidden }.count }

    /// Shows the light the flames throw by night: for each rocket or booster burning, a glow up the sky round its
    /// flame and a path of glitter down the lagoon under it, in the colour of what it burns, as strong as the flame
    /// is big and the night dark, and flickering with it. Flames within a dozen pixels of each other (a rocket's
    /// core and its strap-ons) share one, brighter. The glow moves four pixels at a time, so its dither stays put.
    private func shine(_ fires: [(x: Float, y: Float, angle: Float, scale: Float, length: Float, wide: Float, power: Float, deck: Int, fuel: Fuel)], flicker: Int) {
        var lights: [(x: Float, y: Float, strength: Float, colour: RGB)] = []
        for fire in fires where fire.length > 1 && night > 0.05 {
            let mid = 0.4 * fire.length * fire.scale, (x, y) = (fire.x - sin(fire.angle) * mid, fire.y - cos(fire.angle) * mid)
            let strength = night * fire.fuel.glow.shine * min(1, fire.length * fire.wide / 90) * (0.45 + 0.55 * fire.scale)
            if let near = lights.firstIndex(where: { abs($0.x - x) + abs($0.y - y) < 14 }) {
                if strength > lights[near].strength { lights[near].colour = fire.fuel.glow.glare }
                lights[near].strength = min(max(lights[near].strength, strength) + min(lights[near].strength, strength) * 0.5, 1.3)
            } else {
                lights.append((x, y, strength, fire.fuel.glow.glare))
            }
        }
        let jitter = 0.92 + 0.16 * Float(flicker &* 2_654_435_761 % 5) / 4
        for (i, glow) in glows.enumerated() {
            let glitter = glitters[i]
            guard i < lights.count else {
                if !glow.isHidden { (glow.isHidden, glitter.isHidden) = (true, true) }
                continue
            }
            let light = lights[i], colour = NSColor(red: CGFloat(light.colour.x), green: CGFloat(light.colour.y), blue: CGFloat(light.colour.z), alpha: 1)
            glow.position = CGPoint(x: CGFloat((light.x / 4).rounded() * 4), y: CGFloat((light.y / 4).rounded() * 4))
            (glow.color, glow.alpha, glow.isHidden) = (colour, CGFloat(min(light.strength * 0.7 * jitter, 1)), false)
            glitter.position.x = CGFloat((light.x / 2).rounded() * 2)
            (glitter.color, glitter.alpha, glitter.isHidden) = (colour, CGFloat(min(light.strength * 0.7 * jitter, 1)), false)
            glitter.texture = glitterLooks[(flicker / 2 + i) % glitterLooks.count]
        }
    }

    /// The Spaceport's fixed things: scrub along the far shore, a far-off assembly building, the hangar rockets
    /// are readied in, a tank farm, the pad on its mound with its tower and masts, and two landing zones; and on
    /// our side of the lagoon the bank people watch from, with its countdown clock.
    private func drawSpaceport(into px: inout Pixels, zenith: RGB, horizon: RGB) {
        var rng = SeededRandom(state: 96)
        func haze(_ c: RGB, _ t: Float = 0.22) -> RGB { mix(c, horizon, t) }
        let field = waterRows, glow = min(1, night * 1.6), lamp = rgb(255, 226, 170), red = rgb(255, 60, 50)
        let scrub = haze(lit(rgb(84, 108, 76), keyTop * 0.3)), trees = haze(lit(rgb(56, 84, 62), keyTop * 0.2))
        let steel = mix(haze(lit(rgb(96, 100, 110), .zero), 0.15), rgb(18, 18, 28), night * 0.85)
        px.fill(0, field, w, ground - field, scrub)
        for x in 0..<w where rng.next() % 10 < 7 { px.plot(x, field, haze(lit(rgb(206, 194, 160), keyTop * 0.4))) } // shell sand at the water's edge
        px.fill(0, ground, w, 2, haze(trees, 0.25)) // the far tree line

        // A far-off assembly building, tall and blank, in the haze behind the hangar.
        let hx = hangarX, wall = rgb(206, 208, 212)
        func far(_ c: RGB) -> RGB { haze(c, 0.55) }
        px.fill(hx - 34, ground, 26, 40, far(lit(wall, keyFront)))
        px.fill(hx - 34, ground, 3, 40, far(lit(wall, keyLeft, shade: 0.8)))
        px.fill(hx - 11, ground, 3, 40, far(lit(wall, keyRight, shade: 0.8)))
        for dx in [6, 11, 16] { px.fill(hx - 34 + dx, ground, 2, 33, far(lit(wall * 0.6, .zero))) } // its tall doors
        px.fill(hx - 8, ground, 14, 13, far(lit(wall * 0.92, keyFront)))

        // Clumps of palmetto and low trees along the shore, cleared round the hangar, the pad and the landing zones.
        var x = -3
        while x < w {
            let r = Int.random(in: 2...5, using: &rng)
            let cleared = (hx - 16..<padX + 100).contains(x) || (zones[0] - 28..<zones[1] + 26).contains(x)
            if !cleared || rng.next() % 8 == 0 {
                for dy in 0...r { px.fill(x - r + dy / 2, ground - 1 + dy, (r - dy / 2) * 2 + 1, 1, trees * (dy == r ? 1.18 : 1)) }
            }
            x += Int.random(in: 4...11, using: &rng)
        }
        // The road along the shore: the transporter's way to the pad, and the crane's to the landing zones.
        px.fill(0, field + 1, w, 1, mix(haze(lit(rgb(178, 172, 156), keyTop * 0.4)), rgb(30, 30, 40), night * 0.7))
        // Beyond the pad it is the runway the Shuttle's orbiter comes home to: paler, with lights along it after dark.
        px.fill(padX + 60, field + 1, w, 1, mix(haze(lit(rgb(206, 204, 196), keyTop * 0.4)), rgb(40, 40, 52), night * 0.7))
        for x in stride(from: padX + 62, to: w, by: 12) where night > 0.15 { px.plot(x, field + 1, rgb(255, 244, 214), glow * 0.8) }

        // The hangar: a long white shed with a tall door at the pad end, lit inside after dark.
        px.fill(hx, ground, 50, 12, haze(lit(rgb(222, 224, 226), keyFront)))
        px.fill(hx, ground, 50, 1, haze(lit(rgb(120, 124, 132), .zero)))
        px.fill(hx, ground + 9, 50, 1, haze(lit(rgb(70, 110, 170), keyFront)))
        for r in 0..<3 { px.fill(hx - 1 + r * 4, ground + 12 + r, 52 - r * 8, 1, haze(lit(rgb(196, 200, 206), keyTop))) }
        px.fill(hx + 34, ground, 13, 9, mix(haze(lit(rgb(70, 74, 84), .zero)), rgb(255, 214, 150), glow * 0.75))
        for dx in stride(from: hx + 3, to: hx + 30, by: 6) { px.fill(dx, ground + 5, 2, 2, mix(haze(lit(rgb(90, 110, 130), .zero)), lamp, glow * 0.6)) }

        // The tank farm, beyond the pad: two tanks on their sides, and the liquid oxygen's sphere.
        let tank = haze(lit(rgb(236, 236, 232), keyFront + keyTop * 0.3))
        for tx in [padX + 66, padX + 76] {
            px.fill(tx, ground + 1, 8, 3, tank)
            px.fill(tx, ground + 1, 8, 1, tank * 0.78)
            for leg in [tx + 1, tx + 6] { px.plot(leg, ground, steel) }
        }
        for (dy, half) in [(1, 1), (2, 3), (3, 3), (4, 3), (5, 3), (6, 2), (7, 1)] {
            px.fill(padX + 92 - half, ground + dy, half * 2 + 1, 1, tank * (dy < 3 ? 0.8 : 1))
        }
        for leg in [padX + 90, padX + 94] { px.plot(leg, ground, steel) }

        // Starship's pad: a launch mount, a table on legs with the flame's way out under it, and beside it the
        // tower, taller than anything else here, whose arms lift the rocket on and catch its booster when that
        // comes back. The arms are painted with the things that move.
        let sx = starX, iron = mix(haze(lit(rgb(62, 64, 74), .zero), 0.12), rgb(14, 14, 22), night * 0.85)
        for leg in [sx - 7, sx - 6, sx + 5, sx + 6] { px.fill(leg, ground, 1, 10, iron) }
        px.fill(sx - 7, starMount - 3, 14, 3, iron)
        px.fill(sx - 7, starMount - 1, 14, 1, steel)
        for y in ground..<ground + 96 {
            for column in [sx - 14, sx - 13, sx - 10, sx - 9] { px.plot(column, y, iron) }
            if (y - ground) % 4 == 0 { px.fill(sx - 14, y, 6, 1, iron) }
        }
        px.fill(sx - 12, ground + 96, 2, 5, iron)
        for y in [ground + 30, ground + 62, ground + 94] { px.plot(sx - 9, y, mix(iron, red, night)) }

        // The pad: a mound with a long ramp on the hangar's side, the flame trench through it, and the launch mount.
        let earth = haze(lit(rgb(124, 132, 100), keyTop * 0.3), 0.15), concrete = haze(lit(rgb(196, 192, 180), keyTop * 0.5), 0.12)
        for r in 0..<6 { px.fill(padX - 55 + r * 5, ground + r, 96 - r * 7, 1, earth) }
        px.fill(padX - 25, padDeck - 1, 54, 1, concrete)
        px.fill(padX - 55, ground, 8, 1, concrete)
        for r in 0..<6 { px.fill(padX - 55 + r * 5, ground + r, 5, 1, concrete) } // the ramp's track
        px.fill(padX - 9, ground, 19, 4, mix(lit(rgb(52, 50, 52), .zero), rgb(12, 12, 18), night * 0.6))
        px.fill(padX - 4, padDeck, 9, 4, steel)

        // The tower beside the rocket: lattice steel with a padDeck every few rows, an arm out to the capsule, a mast.
        let tx = padX + 9
        for y in padDeck..<padDeck + 58 {
            let k = (y - padDeck) % 6
            px.plot(tx, y, steel)
            px.plot(tx + 4, y, steel)
            if k == 0 { px.fill(tx, y, 5, 1, steel) } else { px.plot(tx + (k < 4 ? k : 6 - k), y, steel, 0.8) }
        }
        px.fill(tx - 1, padDeck + 58, 7, 1, steel)
        px.fill(tx + 2, padDeck + 59, 1, 15, steel)
        px.fill(tx - 4, padDeck + 45, 4, 1, steel)
        for y in [padDeck + 18, padDeck + 36, padDeck + 54] { px.plot(tx + 4, y, mix(steel, red, night)) }
        // Lightning masts either side, and the water tower: a ball on a stem.
        for (mx, base) in [(padX - 27, padDeck), (padX + 31, ground)] {
            px.fill(mx, base, 1, 64, steel)
            for y in stride(from: 0, to: 14, by: 2) { px.plot(mx + (y % 4 == 0 ? 1 : -1), base + y, steel, 0.8) }
        }
        let wx = padX + 57
        px.fill(wx, ground, 2, 44, haze(lit(rgb(214, 216, 220), keyFront)))
        for (dy, half) in [(44, 2), (45, 4), (46, 5), (47, 5), (48, 5), (49, 4), (50, 2)] {
            px.fill(wx - half + 1, ground + dy, half * 2, 1, haze(lit(rgb(232, 232, 228) * (dy < 46 ? 0.82 : 1), keyFront + keyTop * 0.3)))
        }
        px.plot(wx, ground + 51, mix(steel, red, night))
        // Floodlights on the padDeck, which light the rocket after dark, and the pool of their light on the mound.
        for mx in [padX - 17, padX + 20] {
            px.fill(mx, padDeck, 1, 16, steel)
            px.fill(mx - 1, padDeck + 16, 3, 1, mix(rgb(200, 200, 196), lamp, night))
            for (dx, dy) in [(0, 1), (0, -1), (2, 0), (-2, 0), (1, 1), (-1, 1), (1, -1), (-1, -1)] { px.plot(mx + dx, padDeck + 16 + dy, lamp, 0.3 * night) }
        }
        for (reach, a) in [(34, 0.07), (22, 0.08), (12, 0.1)] as [(Int, Float)] where night > 0.3 {
            for dy in 0..<6 { px.fill(padX - reach * (6 - dy) / 6, ground + dy, reach * (6 - dy) / 6 * 2 + 1, 1, lamp, a * night) }
        }

        // The landing zones: a round of concrete seen edge on, lights round it at night; a hut and a mast between.
        for zone in zones {
            px.fill(zone - 17, ground, 35, 1, concrete)
            px.fill(zone - 17, ground - 1, 35, 1, concrete * 0.82)
            px.fill(zone - 3, ground, 7, 1, concrete * 0.7)
            for dx in [-17, -9, 9, 17] where night > 0.15 { px.plot(zone + dx, ground, rgb(255, 244, 214), glow) }
        }
        let between = (zones[0] + zones[1]) / 2
        px.fill(between - 3, ground, 7, 4, haze(lit(rgb(200, 200, 196), keyFront)))
        px.fill(between + 5, ground, 1, 14, steel)
        px.plot(between + 5, ground + 14, mix(steel, red, night))

        // Our side of the lagoon: a grass bank, in shadow against the water, and what stands on it.
        let grass = mix(lit(rgb(46, 66, 44), keyTop * 0.2), rgb(6, 8, 14), night * 0.6), shadow = grass * 0.5
        func top(_ x: Int) -> Int { 6 + Int(1.5 * sin(Float(x) * 0.05) + 1.2 * sin(Float(x) * 0.13 + 2)) }
        for x in 0..<w {
            px.fill(x, 0, 1, top(x), grass)
            if rng.next() % 10 < 3 { px.plot(x, top(x), grass * 0.85) }
        }
        // The countdown board: black, on two legs. Its figures and the rocket's name are a sprite of their own (`countdown`).
        let cx = w * 9 / 100
        px.fill(cx - 2, 12, 35, 15, rgb(10, 10, 14))
        for leg in [cx + 3, cx + 26] { px.fill(leg, 5, 2, 7, shadow) }
        // The Stars and Stripes on its pole, and a second pole for the flag of a rocket from abroad (`visitor`). A ground
        // light at each pole's foot comes on after dark, so the poles and the cloth take its warm light instead of going black.
        for pole in [cx + 44, cx + 58] {
            px.fill(pole, 5, 1, 36, mix(lit(rgb(200, 200, 204), .zero), rgb(200, 200, 204) * lamp * 0.4, night))
            px.plot(pole + 1, top(pole + 1) - 1, lamp, night)
            px.plot(pole + 2, top(pole + 1) - 1, lamp, 0.3 * night)
        }
        // People watching, in ones and twos, and a camera on its tripod. The people are a strip of their own (`crowd`),
        // in two looks: watching, and cheering, when some throw their arms up and the children jump.
        var (calm, cheer) = (Pixels(w, 18), Pixels(w, 18))
        for (at, who, joy) in [(96, person, true), (102, pointing, false), (112, person, false), (117, child, true), (121, person, true),
                               (250, person, false), (256, person, true), (268, pointing, false), (277, child, true), (281, person, true),
                               (296, person, false), (301, person, true), (316, pointing, false)] {
            let x = at * w / 378, figure = picture(who, ["#": shadow])
            calm.draw(figure, x: x, y: top(x) - 1)
            if !joy { cheer.draw(figure, x: x, y: top(x) - 1) }
            else if who == child { cheer.draw(figure, x: x, y: top(x)) }
            else { cheer.draw(picture(cheering, ["#": shadow]), x: x - 1, y: top(x) - 1) }
        }
        crowdLooks = [calm.texture(), cheer.texture()]
        crowd.texture = crowdLooks[0]
        let tripod = 131 * w / 378
        for i in 0...7 { for foot in [-3, 3] { px.plot(tripod + foot - foot * i / 7, 5 + i, shadow) } }
        px.fill(tripod - 1, 12, 4, 2, shadow)
        px.plot(tripod + 3, 13, shadow)
        // A cabbage palm at the right edge.
        px.fill(w - 20, 3, 2, 42, shadow)
        px.draw(picture(palm, ["#": shadow]), x: w - 28, y: 40)
    }

    /// The rockets Settings can switch on and off, each with its switch. A Falcon 9 under a capsule goes by the Falcon 9's.
    private static let fleet: [(rocket: Rocket, knob: K)] = [
        (.falcon9, .falcon9), (.heavy, .falconHeavy), (.starship, .starship), (.sls, .sls), (.shuttle, .shuttle), (.saturnV, .saturnV), (.ariane, .ariane),
        (.titan, .titan), (.atlas, .atlas), (.redstone, .redstone), (.soyuz, .soyuz), (.longMarch, .longMarch), (.h3, .h3), (.lvm3, .lvm3),
        (.vulcan, .vulcan), (.newGlenn, .newGlenn), (.electron, .electron), (.ariane6, .ariane6),
    ]
    /// The fleets Settings' Fleet menu offers in place of the switches, in the menu's order after Chosen below:
    /// everything; what was flying in 2026; those whose boosters come back, so that every lift-off has its landing;
    /// and the Space Race's, Mercury to Apollo and the Soyuz.
    private static let fleets: [[Rocket]] = [
        fleet.map(\.rocket),
        [.falcon9, .heavy, .starship, .newGlenn, .vulcan, .electron, .sls, .ariane6, .soyuz, .longMarch, .h3, .lvm3],
        [.falcon9, .heavy, .starship, .newGlenn],
        [.redstone, .atlas, .titan, .saturnV, .soyuz],
    ]
    // ponytail: with every rocket switched off it flies them all, so the pad is never left empty
    private static var rockets: [Rocket] {
        let pick = Int(launchKnobs.first { $0.0 == .fleet }?.1.value ?? 0)
        if fleets.indices.contains(pick - 1) { return fleets[pick - 1] }
        let on = fleet.filter { rocket in launchKnobs.first { $0.0 == rocket.knob }?.1.value ?? 1 > 0.5 }.map(\.rocket)
        return on.isEmpty ? fleet.map(\.rocket) : on
    }

    /// The next rocket out of the hangar, from those switched on. Rockets whose boosters come back to land and
    /// rockets that fly once take turns, so there is a landing after every other lift-off; within each kind every
    /// rocket flies once, in a shuffled order, before any flies again. One Falcon 9 in three is under a capsule.
    /// Each scene keeps its own order (`hangar`): two displays, or the desktop and the copy behind Settings, each
    /// get their turns of both kinds, where one order shared between them could deal one screen all the landings.
    /// A new scene takes up where the last one to pick left off (the app's Shuffle and a move between cities build
    /// a new one each time), so short visits don't keep seeing the same rocket.
    private struct Hangar { var landers: [Rocket] = [], others: [Rocket] = [], of: [Rocket] = [], landersTurn = Bool.random() }
    private static var lastHangar = Hangar()
    private var hangar = Hangar()
    private func nextRocket() -> Rocket {
        let fleet = Self.rockets
        if fleet != hangar.of { (hangar.landers, hangar.others, hangar.of) = ([], [], fleet) } // Settings has changed which fly
        let landers = fleet.filter { $0.kit.lands > 0 }, others = fleet.filter { $0.kit.lands == 0 }
        hangar.landersTurn = others.isEmpty || (!landers.isEmpty && !hangar.landersTurn)
        if hangar.landersTurn, hangar.landers.isEmpty { hangar.landers = landers.shuffled() }
        if !hangar.landersTurn, hangar.others.isEmpty { hangar.others = others.shuffled() }
        let pick = hangar.landersTurn ? hangar.landers.removeLast() : hangar.others.removeLast()
        Self.lastHangar = hangar
        return pick == .falcon9 && Int.random(in: 0..<3) == 0 ? .dragon : pick
    }

    /// The real launch the pad is for, or is to be cleared for, with Follow real launches on: the soonest in the
    /// schedule of a rocket drawn here whose T−0 is inside the next 10 minutes (or passed within the last minute, or
    /// is on hold), unless it's the one given up on. The window is 10 minutes because a rocket needs about two from
    /// the hangar to the end of its count, and a wallpaper holding a fuelled rocket for half an hour would look stuck.
    private var liveLaunch: (rocket: Rocket, net: Date, status: LaunchSchedule.Launch.Status)? {
        guard following else { return nil }
        let now = LaunchSchedule.now()
        for launch in LaunchSchedule.shared.launches {
            guard let kind = launch.kind, let rocket = Self.rocket(kind), launch.net != pad.passed else { continue }
            let left = launch.net.timeIntervalSince(now)
            if left > 600 { return nil } // soonest first: nothing inside the window
            if left > -60 || launch.status == .hold { return (rocket, launch.net, launch.status) }
        }
        return nil
    }
    /// The rocket a launch's kind names: the end of its switch's key, or "dragon" for a Falcon 9 under a capsule.
    private static func rocket(_ kind: String) -> Rocket? {
        if kind == "dragon" { return .dragon }
        guard let k = launchKnobs.first(where: { $0.1.key == "spaceport.rocket.\(kind)" })?.0 else { return nil }
        return fleet.first { $0.knob == k }?.rocket
    }

    /// For the tests: what the countdown board says, its clock line and its name line.
    var boardSays: (String, String) { counted }
    /// For the tests: the name the countdown board gives the rocket that is on the pad, or next to come out.
    var rocketName: String { pad.rocket.kit.name }

    /// For the tests: whether two boosters have been given the same landing zone (Starship's tower takes two in turn).
    var zoneShared: Bool { let zones = boosters.map(\.zone).filter { $0 < 2 }; return Set(zones).count < zones.count }
    /// For the tests: whether the crowd on the bank is cheering, and whether a line of pelicans is crossing the lagoon.
    var bankLife: (cheering: Bool, pelicans: Bool) { (crowd.texture != nil && crowd.texture === crowdLooks.last, pelicanWay != 0) }
    /// For the tests: what each flame burning now burns, the core's first.
    var burning: [String] { flames().filter { $0.length > 1 }.map { "\($0.fuel)" } }
    /// For the tests: whether Starship's ship is hanging in its tower's arms.
    var shipCaught: Bool { boosters.contains { $0.ship && $0.zone == 2 && $0.phase == .landed } }

    /// The sky through a wide lens: how many rows up something `z` pixels above the ground is drawn, and how big.
    /// It's true to size for the first 60, then squeezed, so a rocket dwindles to a spark as it climbs and its trail
    /// arcs over, instead of leaving the top of the picture full size.
    private func lens(_ z: Float) -> (rows: Float, scale: Float) {
        z < 60 ? (z, 1) : (60 + 90 * log(1 + (z - 60) / 90), 1 / (1 + (z - 60) / 90))
    }

    /// Where the rocket's path is `z` pixels up, and the size it's drawn at there: straight up to clear the tower,
    /// then leaning over to the right as it gathers speed (less far for the Redstone and the biggest: `Kit.arc`).
    private func path(z: Float) -> (x: Float, y: Float, scale: Float) {
        let (rows, scale) = lens(z)
        return (site.x + 0.0094 * pow(max(z - 70, 0), 1.8) * scale * pad.rocket.kit.arc, site.y + rows, scale)
    }

    /// How high a rocket is `t` seconds after lift-off, at a Falcon's pace.
    private func height(_ t: Float) -> Float { t > 0 ? 0.65 * t * t * (1 + t / 40) : 0 }

    /// How far a rocket rolls to the mount: from the hangar's door on its strongback, or from beyond the left edge
    /// on its crawler.
    private func roll(_ kit: Rocket.Kit) -> Float { kit.caught ? Float(starX + 16) : kit.standing ? Float(padX + 16) : Float(padX - hangarX - 34) }

    /// Where the rocket that has just lifted off is `t` seconds on: some climb more briskly than others.
    private func climb(_ t: Float) -> (x: Float, y: Float, scale: Float) { path(z: height(t * pad.rocket.kit.pace)) }

    /// The strap-on boosters the rocket has shed, if it has: where each is and how far it has turned over. They fall
    /// away 14 seconds (at a Falcon's pace) into the climb, just before it leaves the top of the picture, coast on
    /// up its path more slowly than the core, drift apart and tumble outward, and leave by the top too (`.climb`
    /// lasts long enough for that). Two fall to either side; four (a Soyuz's, a Long March 5's) spread into a cross
    /// behind the core: a pair to either side of the point they left, and a pair as far again behind, each swinging
    /// round to point out along its diagonal, nose first, as the Korolev cross shows them from the ground. (Seen
    /// from the side a true cross would put two of them beyond the nose.) None comes back but a Falcon Heavy's,
    /// which come in at the top again a minute later to land.
    private var shed: [(x: Float, y: Float, angle: Float, scale: Float)] {
        let kit = pad.rocket.kit, sep: Float = 14
        guard let parts = kit.sheds, pad.phase == .climb, pad.t * kit.pace > sep else { return [] }
        let since = pad.t - sep / kit.pace, speed = (1.3 * sep + 0.04875 * sep * sep) * kit.pace // the climb's rate when they fell away
        let at = path(z: height(sep) + speed * since - since * since), above = path(z: height(sep) + speed * since + 1)
        let along = atan2(above.x - at.x, above.y - at.y), apart = (4 + 6 * since) * at.scale
        if parts.count == 2 { return [-1, 1].map { side in (at.x + side * apart, at.y, along + side * 0.3 * since, at.scale) } }
        let (dx, dy) = (sin(along), cos(along)), swung = min(since / 2.5, 1)
        return [(-1, 1), (1, 1), (-1, -1), (1, -1)].map { (side, way) -> (x: Float, y: Float, angle: Float, scale: Float) in
            let s = Float(side) * 0.7 * apart, w = way > 0 ? 0 : -1.4 * apart, arm = Float(side) * (way > 0 ? 0.25 : 0.75) * .pi
            return (at.x + s * dy + w * dx, at.y - s * dx + w * dy, along + arm * swung, at.scale)
        }
    }

    /// For the tests: whether shed solid boosters are in the sky.
    var shedding: Bool { !shed.isEmpty }

    /// When a rocket that stages in view does so: seconds into its climb, at a Falcon's pace. Earlier than the
    /// strap-ons fall away (14), so that there are four seconds left to see the upper stage light and pull away.
    private static let stagingAt: Float = 12.5
    /// Seconds since the rocket on its way up staged, at a Falcon's pace (negative before it does), if it's one that
    /// stages in view (`Kit.stage`).
    private var staging: Float? {
        let kit = pad.rocket.kit
        return kit.stage != nil && pad.phase == .climb ? pad.t * kit.pace - Self.stagingAt : nil
    }
    /// The first stage a rocket has dropped, if it has: where its foot is, how far over it has turned, and the size
    /// it's drawn at. It coasts on up the rocket's path, slowing by 2 pixels a second each second for its first
    /// three, and falls away to one side of it, so that the stage above is seen to pull clear (riding straight
    /// behind, it read as one long rocket with a flame in its middle); it leaves by the top a few seconds after
    /// (`.climb` lasts long enough for that). One that flies back turns end over end about its middle in two seconds,
    /// to point its engines the way it's going, as a Falcon's does before its boostback burn, and falls away to the
    /// left, the launch site's side; any other falls below the path, to the right, and tumbles slowly.
    private var dropped: (x: Float, y: Float, angle: Float, scale: Float)? {
        guard let s = staging, s >= 0, let stage = pad.rocket.kit.stage else { return nil }
        let sep = Self.stagingAt, slowed = min(s, 3), speed = 1.3 * sep + 0.04875 * sep * sep
        let z = height(sep) + speed * s - slowed * slowed - 2 * slowed * (s - slowed)
        let at = path(z: z), above = path(z: z + 1), along = atan2(above.x - at.x, above.y - at.y), back = stage.back != nil
        let half = Float(stage.lower.count) * at.scale / 2, turned = along + (back ? .pi * smoothstep(0.2, 2.2, s) : 0.25 * s)
        let aside = (back ? -1 : 1) * (3 + 2 * slowed) * s * at.scale
        return (at.x + cos(along) * aside + (sin(along) - sin(turned)) * half, at.y - sin(along) * aside + (cos(along) - cos(turned)) * half, turned, at.scale)
    }
    /// For the tests: whether a rocket's first stage has fallen away and is in the sky.
    var staged: Bool { dropped != nil }

    /// How far the Shuttle has rolled about its tank, in radians: its roll programme, half a turn as it clears the
    /// tower (8 to 13 seconds into the climb at a Falcon's pace, done before its boosters fall away), so it flies
    /// heads down through the pitch downrange.
    private var roll: Float {
        guard pad.rocket == .shuttle, pad.phase == .climb else { return 0 }
        return .pi * smoothstep(8, 13, pad.t * pad.rocket.kit.pace)
    }

    /// Seconds from lift-off, negative through the count, while there's a rocket on the mount or on its way up.
    private var flightTime: Float? {
        pad.phase == .climb ? pad.t : pad.phase == .count ? -Float((pad.until - clock) / (pad.live ? 1 : pace)) : nil
    }

    /// Moves the Spaceport on through its round. A rocket rolls out to the pad, lying on a strongback from the hangar
    /// and then stood up, or standing on a crawler from the left; it fuels through a count and lifts off; and the
    /// strongback or crawler rolls back for the next. If its boosters come back, they do so a minute later, each to
    /// a landing zone, and a crane comes for each and carries it away. Starship's booster, and then its ship, come
    /// back to its tower instead, whose arms catch each and lower it onto the crawler to ride home.
    private func launch(_ dt: Float) {
        let kit = pad.rocket.kit
        // A rocket that comes out standing only has to settle; Starship is lifted onto its mount by the tower's arms.
        let rolled = roll(kit), raising: Float = kit.caught ? 10 : kit.standing ? 4 : 18
        // Time in the hangar and the count run down at the pace Settings gives, so a change shows at once.
        if pad.phase == .hangar || pad.phase == .count, clock < pad.until { pad.until += Double(dt) * (1 - pace) }
        pad.t += dt
        // A real launch inside its window (Follow real launches) has the pad: the rocket waiting in the hangar leaves
        // now as that rocket, and its count is the wall clock's, to the real T−0.
        let live = liveLaunch
        switch pad.phase {
        case .hangar:
            if let live, !pad.live { (pad.live, pad.rocket, pad.until) = (true, live.rocket, clock) }
            if clock >= pad.until {
                // The rocket was picked when the wait began, so the board could name it; Settings may have switched it off since.
                if !pad.live, !Self.rockets.contains(pad.rocket == .dragon ? .falcon9 : pad.rocket) { pad.rocket = nextRocket() }
                (pad.phase, pad.t, pad.x) = (.rollOut, 0, 0)
            }
        case .rollOut:
            pad.x = min(pad.x + 3.5 * dt, rolled)
            if pad.x >= rolled { (pad.phase, pad.t) = (.raise, 0) }
        case .raise:
            if pad.t >= raising { (pad.phase, pad.t, pad.until) = (.count, 0, clock + 70) }
        case .count:
            if pad.live {
                // The real count: to the T−0 as the feed last gave it, holding while it says On Hold. Held past 20
                // minutes, slipped out of the window or gone from the feed, the rocket is lowered and rolled back.
                guard let live, live.status != .hold || pad.t < 1200 else {
                    (pad.phase, pad.t, pad.live, pad.scrubbed, pad.passed) = (.lower, 0, false, true, live?.net)
                    break
                }
                // A hold freezes the count where it is, and never inside the last ten seconds, where the engines would light.
                pad.until = live.status == .hold ? clock + max(10, pad.until - clock) : clock + max(0, live.net.timeIntervalSince(LaunchSchedule.now()))
            }
            // Every booster needs a landing zone to come back to. If one from the last flight is still standing
            // on it, the count holds at ten seconds. Starship's come back to its tower.
            let free = zones.indices.filter { zone in !boosters.contains { $0.zone == zone } }, need = kit.caught ? 0 : kit.lands
            if free.count < need, pad.until - clock < 10 * pace { pad.until = clock + 10 * pace }
            if clock >= pad.until {
                (pad.phase, pad.t, liftoffAt, trailFrom, flew, flewLive, pad.live, cheered) = (.climb, 0, clock, nil, pad.rocket, pad.live, false, clock)
                movements += 1
                for (i, zone) in free.shuffled().prefix(need).sorted().enumerated() {
                    boosters.append(Booster(zone: zone, until: clock + 62 + Double(i) * 1.3, of: pad.rocket))
                }
                // Starship's booster, and a while after it its ship, in that order: the crawler takes them home one at a time.
                if kit.caught { boosters += [Booster(zone: 2, until: clock + 62), Booster(zone: 2, until: clock + 100, ship: true)] }
                if pad.rocket == .shuttle, orbiter.due == .infinity { orbiter.due = clock + 150 } // one may still be on the runway
            }
        case .lower:
            if pad.t >= raising { (pad.phase, pad.t) = (.rollBack, 0) }
        case .climb:
            if pad.t >= (kit.sheds == nil && kit.stage == nil ? 21 : 25) / kit.pace { (pad.phase, pad.t) = (kit.caught ? .recover : .rollBack, 0) } // out of sight, and the strongback is down
        case .recover:
            // Starship's crawler waits under the tower. Once its booster (or then its ship) has hung in the arms a
            // while they lower it onto the crawler, ten seconds' work, and it rides home.
            if boosters.first(where: { $0.zone == 2 }).map({ $0.phase == .landed && clock >= $0.until }) == true { pad.lowered += dt }
            if pad.lowered >= 10 { (pad.phase, pad.t) = (.rollBack, 0) }
        case .rollBack:
            pad.x = max(pad.x - 5 * dt, 0)
            if pad.x <= 0 {
                if kit.caught, let home = boosters.firstIndex(where: { $0.zone == 2 }) { boosters.remove(at: home) }
                if boosters.contains(where: { $0.zone == 2 }) { // Starship's ship is still at the tower: back out for it
                    (pad.phase, pad.t, pad.lowered) = (.fetch, 0, 0)
                } else {
                    (pad.phase, pad.until, pad.rocket, pad.flown, pad.lowered, pad.scrubbed) = (.hangar, clock + .random(in: 50...110), nextRocket(), Bool.random(), 0, false)
                }
            }
        case .fetch:
            pad.x = min(pad.x + 5 * dt, rolled)
            if pad.x >= rolled { (pad.phase, pad.t) = (.recover, 0) }
        }
        // A rocket from abroad has its flag run up the second pole, from its roll-out until its crawler is home again.
        let flag = pad.phase == .hangar ? nil : pad.rocket.kit.flag
        if let flag, hoist == 0 || flag != visiting {
            visiting = flag
            dressFlags()
        }
        hoist = min(max(hoist + (flag == nil ? -dt : dt) / 4, 0), 1)
        visitor.isHidden = hoist == 0
        visitor.position.y = CGFloat((8 + 26 * hoist).rounded(.down))

        for i in boosters.indices {
            var b = boosters[i]
            switch b.phase {
            case .away:
                if clock >= b.until { (b.phase, b.z, b.v) = (.fall, 330, b.ship ? -22 : -34) } // a ship on its belly falls slower
            case .fall, .burn:
                if b.z <= (b.ship ? 100 : 170) { b.phase = .burn }
                // The landing burn slows it at whatever rate stops it as it touches.
                if b.phase == .burn { b.v = min(b.v + b.v * b.v / (2 * max(b.z, 1)) * dt, -1.5) }
                b.z += b.v * dt
                if b.z <= 0 {
                    (b.phase, b.z, b.until) = (.landed, 0, clock + 14)
                    movements += 1
                    for _ in 0..<16 { dust(zone: b.zone) }
                }
            case .landed: break
            }
            boosters[i] = b
        }

        // The Shuttle's orbiter glides home two and a half minutes after its lift-off: steeply down from the right, a
        // flare, a roll-out along the runway behind its drag chute, a wait, and a tow back the way it came.
        let runway = Float(waterRows + 2)
        switch orbiter.phase {
        case .away:
            if clock >= orbiter.due { orbiter = Orbiter(phase: .glide, x: Float(w) + 70, y: runway + 62, v: 16) }
        case .glide:
            orbiter.x -= orbiter.v * dt
            orbiter.y -= min(11, (orbiter.y - runway) * 1.1 + 0.8) * dt // it sinks more gently as the ground comes up
            if orbiter.y <= runway {
                (orbiter.phase, orbiter.y) = (.roll, runway)
                movements += 1
            }
        case .roll:
            orbiter.v = max(orbiter.v - 3 * dt, 0)
            orbiter.x -= orbiter.v * dt
            if orbiter.v <= 0 { (orbiter.phase, orbiter.t) = (.stand, 0) }
        case .stand:
            orbiter.t += dt
            if orbiter.t >= 12 { orbiter.phase = .tow }
        case .tow:
            orbiter.x += 4 * dt
            if orbiter.x > Float(w) + 40 { orbiter.phase = .away }
        }

        // The crane: in from the right for the booster nearest that edge, down with the hook, up a little, and away.
        let reach: Float = 33 // its hook hangs this far to its left
        switch crane.phase {
        case .away:
            if let zone = boosters.filter({ $0.phase == .landed && clock >= $0.until && $0.zone < 2 }).map(\.zone).max() {
                (crane.phase, crane.zone, crane.x) = (.driveIn, zone, Float(w) + 40)
            }
        case .driveIn:
            crane.x = max(crane.x - 5 * dt, Float(zones[crane.zone]) + reach)
            if crane.x <= Float(zones[crane.zone]) + reach { (crane.phase, crane.t) = (.hook, 0) }
        case .hook:
            crane.t += dt
            if crane.t >= 9 { crane.phase = .carry }
        case .carry:
            crane.x += 4 * dt
            if crane.x > Float(w) + 45 {
                boosters.removeAll { $0.zone == crane.zone }
                crane.phase = .away
            }
        }

        // Smoke moves in steps of a fifteenth of a second, as hand-drawn smoke would.
        smokeTime += dt
        let had = !plume.isEmpty, before = smokeTime
        while smokeTime >= 1 / 15 {
            smokeTime -= 1 / 15
            puff()
            for i in plume.indices {
                var p = plume[i]
                p.age += 1 / 15
                let drag = exp(Float(-1) / 15 / 2.6)
                p.vx *= drag
                p.vy = p.vy * drag + 0.06 * (p.r > 3 ? 1 : 0.3) * max(0, 1 - p.age / 14) // big clouds are warm, and rise until they cool; then they hang
                let wind = 2.2 * (0.6 + 0.45 * sin(p.y / 31 + 1.3)) * min(1, p.age / 4) // it blows the way the clouds go, more at some heights
                p.x += (p.vx + wind) / 15
                p.y = max(p.y + p.vy / 15, Float(ground + 1))
                p.r = min(p.r + p.grow / 15, p.most)
                plume[i] = p
            }
            plume.removeAll { $0.age >= $0.life }
        }
        if smokeTime < before, had || !plume.isEmpty { smokeMoved = true }

        // The board on our bank: the rocket's name, and under it the time to the next lift-off, or since the last
        // for a minute and a half after it.
        let since = clock - liftoffAt
        var left: Double
        switch pad.phase {
        case .hangar: left = max(0, pad.until - clock) / pace + Double(rolled / 3.5 + raising) + 70 / pace
        case .rollOut: left = Double((rolled - pad.x) / 3.5 + raising) + 70 / pace
        case .raise: left = Double(raising - pad.t) + 70 / pace
        case .count: left = max(0, pad.until - clock) / pace
        case .lower, .climb, .recover, .rollBack, .fetch: left = 0
        }
        // A real launch's board counts the real time down from the roll-out, says HOLD and SCRUB when the feed does,
        // and trades the rocket's name for LIVE every three seconds, through the minute and a half after lift-off.
        if pad.live, let live { left = max(0, live.net.timeIntervalSince(LaunchSchedule.now())) }
        let up = !pad.scrubbed && (since < 95 || [.recover, .rollBack, .fetch].contains(pad.phase)), seconds = Int(up ? since : left.rounded(.up))
        var name = (up ? flew : pad.rocket).kit.name // while the clock counts up, the board keeps the rocket that just flew
        if up ? flewLive : pad.live, Int(clock / 3) % 2 == 1 { name = "LIVE" }
        let hold = pad.live && pad.phase == .count && live?.status == .hold
        guard (pad.scrubbed, hold, up, seconds, name) != board else { return } // the text is made only when it can change
        board = (pad.scrubbed, hold, up, seconds, name)
        let text = pad.scrubbed ? "SCRUB" : hold ? "HOLD"
            : "T" + (up ? "+" : "-") + String(format: "%02d:%02d", min(seconds / 60, 99), seconds % 60)
        if (text, name) != counted {
            counted = (text, name)
            var px = Pixels(31, 11)
            for (line, words, ink) in [(0, text, rgb(255, 176, 60)), (1, name, rgb(250, 236, 200))] {
                let from = (31 - (words.count * 4 - 1)) / 2
                for (i, figure) in words.enumerated() {
                    for (row, bits) in (figures[figure] ?? []).enumerated() {
                        for bit in 0..<3 where bits & (4 >> bit) != 0 { px.plot(from + i * 4 + bit, line * 6 + 4 - row, ink) }
                    }
                }
            }
            countdown.texture = px.texture()
        }
    }

    /// A flag's cloth in the light on the bank: the Sun's by day, and after dark the ground light's at its pole's foot.
    private func cloth(_ c: RGB) -> RGB { mix(lit(c, keyFront), c * rgb(255, 226, 170) * 0.45, night * 0.8) }

    /// Paints the Stars and Stripes and the visiting rocket's flag in the light on the bank, each in its four ripples.
    private func dressFlags() {
        flagLooks = [Flag.usa, visiting].map { flag in
            guard let flag else { return [] }
            let colours = flag.colours.mapValues(cloth)
            return (0..<4).map { frame in
                var px = Pixels(9, 6)
                for (y, row) in flag.rows.enumerated() {
                    for (x, c) in row.enumerated() { px.plot(x, 5 - y, (colours[c] ?? .zero) * Flag.fold(x, frame)) }
                }
                return px.texture()
            }
        }
        flagFrame = -1
    }

    /// Moves the life on the bank on: the flags ripple four times a second, streaming the way the wind blows the
    /// clouds; the crowd cheers for 20 seconds from a lift-off, some throwing their arms up and the children jumping,
    /// three times a second; and every few minutes by day a line of pelicans glides low across the lagoon at 7
    /// pixels a second, each with its reflection under it, and a line that has gone waits two to five minutes.
    private func liven(_ dt: Float) {
        let frame = Int(clock * 4) % 4
        if frame != flagFrame {
            flagFrame = frame
            stars.texture = flagLooks.first?[frame]
            if flagLooks.count > 1, !flagLooks[1].isEmpty { visitor.texture = flagLooks[1][frame] }
        }
        let joy = clock - cheered < 20 && Int(clock * 3) % 2 == 0 ? crowdLooks.last : crowdLooks.first
        if crowd.texture !== joy { crowd.texture = joy }

        if pelicanWay == 0, clock >= nextPelicans {
            guard night < 0.5 else { return nextPelicans = clock + .random(in: 60...180) } // they roost at night
            pelicanWay = Bool.random() ? 1 : -1
            pelicanX = pelicanWay > 0 ? -8 : Float(w + 8)
            let y = CGFloat(Int.random(in: 20...26))
            for (i, bird) in pelicans.enumerated() {
                (bird.position.y, bird.xScale, bird.isHidden) = (y + CGFloat(i % 2), CGFloat(pelicanWay), false)
            }
        }
        guard pelicanWay != 0 else { return }
        pelicanX += pelicanWay * 7 * dt
        for (i, bird) in pelicans.enumerated() {
            let x = CGFloat((pelicanX - pelicanWay * Float(i) * 13).rounded(.down))
            if bird.position.x != x { bird.position.x = x }
        }
        let last = pelicanX - pelicanWay * Float(pelicans.count - 1) * 13
        if last < -10 && pelicanWay < 0 || last > Float(w + 10) && pelicanWay > 0 {
            pelicanWay = 0
            for bird in pelicans { bird.isHidden = true }
            nextPelicans = clock + .random(in: 120...300)
        }
    }

    /// Paints the Spaceport's layer once a frame's moving is done: the smoke if it has moved, then everything over
    /// it. It's apart from `update` so that a test can run the round through by `update` alone, and paint only now
    /// and then: the smoke is slow to paint in a debug build.
    override func didFinishUpdate() {
        guard city == .spaceport else { return }
        if smokeMoved {
            paintSmoke()
            (smokeMoved, smokeSteps) = (false, smokeSteps + 1)
        }
        paintLaunch()
    }

    /// One puff of smoke or steam.
    private func puff(_ x: Float, _ y: Float, _ vx: Float, _ vy: Float, _ r: Float, _ grow: Float, _ most: Float, _ life: Float) {
        plume.append(Puff(x: x, y: y, vx: vx, vy: vy, r: r, grow: grow, most: most, life: life))
    }

    /// Dust and smoke thrown out along the ground by a booster's flame as it comes down on a landing zone.
    private func dust(zone: Int) {
        let side: Float = Bool.random() ? 1 : -1
        puff(Float(landing(zone)) + side * .random(in: 2...20), Float(ground) + .random(in: 1...4), side * .random(in: 4...18), .random(in: 0...4),
             .random(in: 1.5...3), 0.8, .random(in: 3...6), 9)
    }

    /// Lets off the smoke of a fifteenth of a second (puffs let off together live about as long as each other, or
    /// the last of a cloud to go are left hanging as round dots): cold vapour from a fuelled rocket; at lift-off the deluge's
    /// steam, out of both ends of the flame trench and up round the mount; the trail a climbing rocket leaves; and
    /// the dust under a landing booster.
    private func puff() {
        let x = site.x, foot = site.y, kit = pad.rocket.kit
        if let t = flightTime {
            if kit.cold, t < -3, Int.random(in: 0..<6) == 0 { // off its side, about two thirds of the way up
                puff(x - Float(kit.art[0].count) / 2 - 0.5, foot + Float(kit.art.count) * .random(in: 0.6...0.72), .random(in: -3 ... -2), -0.6, 1, 0.25, 2.4, 5)
            }
            if t > -2.6, t < 7.5 { // a small rocket raises a small cloud, which stays close in so that it holds together
                let size = 0.55 + 0.45 * min(kit.steam, 1), reach = 0.25 + 0.75 * pow(min(kit.steam, 1), 1.5)
                for side in [-1, 1] as [Float] {
                    for _ in 0..<Int(Float(t < 5 ? 2 : 1) * kit.steam + .random(in: 0..<1)) {
                        let big = Int.random(in: 0..<20) < 7
                        puff(x + side * .random(in: 6...12), Float(ground) + .random(in: 1...5), side * .random(in: 8...34) * (side > 0 ? 1.15 : 0.9) * reach,
                             .random(in: 0...9), .random(in: 2...3.2), .random(in: 0.9...1.8), (big ? .random(in: 8...12) : .random(in: 4...7)) * size, .random(in: 36...44))
                    }
                }
                if Int.random(in: 0..<5) < 3 { puff(x + .random(in: -6...6), foot, .random(in: -6...6) * reach, .random(in: 3...10) * reach, 2, 1.2, .random(in: 4...7) * size, 34) }
            }
            if t > 0.5 { // the trail, laid from where the flame ended a moment ago to where it ends now
                // That is back along the rocket's own axis, not straight below it: once it leans they aren't the same place.
                let now = climb(t), next = climb(t + 0.2), way = SIMD2(next.x - now.x, next.y - now.y)
                let back = -way / max((way * way).sum().squareRoot(), 0.001)
                var smoke = kit.smoke * (shedding ? 0.5 : 1), from = SIMD2(now.x, now.y), long = kit.flame.length, laid = true
                if let stage = kit.stage, let s = staging {
                    // A staged rocket lays nothing while no engine burns, which leaves the gap a real trail has there,
                    // and then a thinner trail from its upper stage's shorter flame; as they part, a puff where they joined.
                    laid = stage.coast == 0 || s < -0.3 || s > stage.coast + 0.2
                    if s >= 0 { (from, long, smoke) = (from - back * (Float(stage.lower.count) * now.scale), long * 0.6, max(smoke * 0.5, 0.62)) }
                    if s >= 0, s < kit.pace / 15 {
                        for _ in 0..<4 {
                            puff(from.x + .random(in: -1...1), from.y + .random(in: -1...1), .random(in: -3...3), .random(in: -3...3),
                                 1.2 * now.scale + 0.8, 0.5, 3.5 * now.scale + 2, 6)
                        }
                    }
                }
                let end = from + back * (long * 0.83 * now.scale)
                if !laid { trailFrom = nil }
                if laid, let from = trailFrom, end.y < Float(h) + 8 {
                    let steps = max(1, Int(((end - from) * (end - from)).sum().squareRoot() / 1.5))
                    for i in 0..<steps {
                        let at = from + (end - from) * ((Float(i) + .random(in: 0..<1)) / Float(steps))
                        guard at.y > foot + 1 else { continue }
                        let blown = back * (Float.random(in: 1...5) * now.scale)
                        puff(at.x + .random(in: -0.7...0.7), at.y, blown.x + .random(in: -1.2...1.2), blown.y,
                             (1.4 * now.scale + 1) * smoke, 0.24 * smoke, (3.2 * now.scale + 2.3) * smoke * .random(in: 0.85...1.2),
                             .random(in: 49...51) * (0.55 + 0.45 * now.scale)) // the far end goes first, and neighbours together
                    }
                }
                if laid { trailFrom = end }
            }
        }
        for b in boosters where b.phase == .burn && b.z < 45 {
            for _ in 0..<(b.z < 12 ? 2 : 1) { dust(zone: b.zone) }
        }
    }

    /// The light smoke and cloud are painted in: three flat tones in the sky's light and the Sun's (a rim lit from
    /// the Sun's side, which `side` gives, the body and a shaded underside), and the Sun's own colours for them
    /// after sunset, which reach whatever is high enough (by `twilight` at most): the Earth's shadow climbs as the
    /// Sun sinks, 26 rows a degree from the ground to the row `shadow`.
    private func vapour() -> (tones: [RGB], sunlit: [RGB], twilight: Float, shadow: Float, side: Int) {
        let steam = rgb(246, 246, 248), side = (keyRight - keyLeft).sum() >= 0 ? 1 : -1
        let tones = [pointwiseMin(steam * (ambient * 1.12 + keyTop * 0.5 + (keyRight + keyLeft) * 0.7), .one),
                     pointwiseMin(steam * (ambient * 0.98 + keyTop * 0.22), .one),
                     steam * ambient * 0.88 * RGB(0.92, 0.95, 1)]
        let el = Float(sunAt.elevation), twilight = smoothstep(3, 0, el) * smoothstep(-11, -7, el)
        let shadow = Float(ground) + max(0, -el - 0.2) * 26
        return (tones, [rgb(255, 232, 196), rgb(255, 186, 140), rgb(190, 120, 128)], twilight, shadow, side)
    }

    /// Paints the smoke into its own canvas. Every puff adds a round hump to a field of density; where that is
    /// thick enough there is cloud, drawn in three flat tones: a rim lit from the Sun's side, the body, and a
    /// shaded underside. It takes the light it is in: the Sun's after sunset if it's high enough to be above the
    /// Earth's shadow, a flame's near one, the pad's floodlights by night.
    private func paintSmoke() {
        let rows = smoke.h, base = waterRows, w = w
        if density.count != w * rows { (density, smoked) = (Array(repeating: 0, count: w * rows), 0..<0) }
        var (x0, x1, y0, y1) = (w, -1, rows, -1)
        let last = smoked
        var squares = [Float](repeating: 0, count: w) // across a puff, how far each column is from its middle, squared
        density.withUnsafeMutableBufferPointer { field in
            UnsafeMutableBufferPointer(rebasing: field[last.lowerBound * w..<last.upperBound * w]).update(repeating: 0)
            squares.withUnsafeMutableBufferPointer { squares in
                for p in plume {
                    let k = min(1, p.age / 0.4) * (1 - smoothstep(0.55, 1, p.age / p.life)), inverse = 1 / (p.r * p.r)
                    let left = max(Int(p.x - p.r) - 1, 0), right = min(Int(p.x + p.r) + 1, w - 1)
                    let low = max(Int(p.y - p.r) - 1 - base, 0), high = min(Int(p.y + p.r) + 1 - base, rows - 1)
                    guard left <= right, low <= high else { continue }
                    var dx = Float(left) + 0.5 - p.x
                    for j in 0...right - left { (squares[j], dx) = (dx * dx, dx + 1) }
                    for y in low...high {
                        let dy = Float(y + base) + 0.5 - p.y, up = dy * dy, row = y * w + left
                        for j in 0...right - left { // nothing to branch on, so several columns are done at a time
                            let d = 1 - (squares[j] + up) * inverse
                            field[row + j] += (d > 0 ? d : 0) * k
                        }
                    }
                    (x0, x1, y0, y1) = (min(x0, left), max(x1, right), min(y0, low), max(y1, high))
                }
            }
        }
        smoke.rgba.withUnsafeMutableBufferPointer { UnsafeMutableBufferPointer(rebasing: $0[last.lowerBound * w * 4..<last.upperBound * w * 4]).update(repeating: 0) }
        smoked = y0 <= y1 ? y0..<y1 + 1 : 0..<0
        guard x0 <= x1, y0 <= y1 else { return }

        let (tones, sunlit, twilight, shadow, side) = vapour()
        let fires = flames()
        // By night a flame lights far more than the smoke beside it: from its middle, out to 70 to 190 pixels by its
        // size, so the whole of a lift-off's cloud glows from above as the rocket climbs away, and dims as it goes.
        let glares = fires.map { fire -> (x: Float, y: Float, reach: Float, most: Float) in
            let size = min(1, fire.length * fire.wide / 90), mid = 0.4 * fire.length * fire.scale
            return (fire.x - sin(fire.angle) * mid, fire.y - cos(fire.angle) * mid, 70 + 120 * size, fire.length > 1 ? 0.85 * night * fire.fuel.glow.shine * size : 0)
        }
        let flood = night, floodlit: [Float] = [1, 0.9, 0.72] // the pad's floodlights are on all night, rocket or no rocket
        // The pad's floodlights, and the smaller lights round each landing zone, which light a landing's dust.
        let lamps: [(x: Float, y: Float, reach: Float, most: Float)] = [(site.x, site.y + 16, 40, 0.6)] + zones.map { (Float($0) + 0.5, Float(ground + 6), 30, 0.45) }
        var lights = tones
        density.withUnsafeBufferPointer { field in
            smoke.rgba.withUnsafeMutableBufferPointer { out in
                for y in y0...y1 {
                    let up = twilight * smoothstep(shadow - 14, shadow + 14, Float(y + base))
                    for tone in 0..<3 { lights[tone] = mix(tones[tone], sunlit[tone], up) }
                    for x in x0...x1 {
                        let d = field[y * w + x]
                        guard d >= 0.14 else { continue }
                        // A rim toward the light where the cloud is much thinner that way, shade where it is much
                        // thinner the other way: by the ratio, so the tones follow a thick cloud's lobes without
                        // half of it falling into shade.
                        let tx = min(max(x + 2 * side, 0), w - 1), ax = min(max(x - 2 * side, 0), w - 1)
                        let toward = y + 2 < rows ? field[(y + 2) * w + tx] : 0, away = y >= 2 ? field[(y - 2) * w + ax] : 0
                        let tone = 1 + d > 1.22 * (1 + toward) ? 0 : 1 + d > 1.3 * (1 + away) ? 2 : 1
                        var c = lights[tone]
                        for (fire, glare) in zip(fires, glares) {
                            let dx = Float(x) - fire.x, dy = (Float(y + base) - fire.y) * 1.2
                            var heat = (1 - (dx * dx + dy * dy).squareRoot() / 46) * fire.power
                            if glare.most > 0 {
                                let gx = Float(x) - glare.x, gy = Float(y + base) - glare.y, far = 1 - (gx * gx + gy * gy).squareRoot() / glare.reach
                                if far > 0 { heat = max(heat, far * far * glare.most) }
                            }
                            if heat > 0 { c = mix(c, fire.fuel.glow.smoke * (0.75 + 0.25 * c.sum() / 3), heat) }
                        }
                        if flood > 0 {
                            for lamp in lamps {
                                let dx = Float(x) - lamp.x, dy = (Float(y + base) - lamp.y) * 0.8
                                // Soft to its edge and short of full, so a lift-off's cloud, which fills it, glows rather than shows a disc.
                                let near = smoothstep(lamp.reach, 0, (dx * dx + dy * dy).squareRoot()) * flood * lamp.most
                                if near > 0 { c = mix(c, rgb(250, 246, 236) * floodlit[tone], near) }
                            }
                        }
                        let a: Float = d < 0.3 ? 0.4 : d < 0.5 ? 0.72 : 0.95, i = (y * w + x) * 4, k = a * 255
                        (out[i], out[i + 1], out[i + 2], out[i + 3]) = (UInt8(min(c.x, 1) * k), UInt8(min(c.y, 1) * k), UInt8(min(c.z, 1) * k), UInt8(k))
                    }
                }
            }
        }
    }

    /// Where Starship's booster or ship is as it comes back to its tower, and how far over it leans. Neither comes
    /// straight down, as a Falcon's booster does onto its legs: each falls out to the right of the arms (26 columns
    /// for the booster, 20 for the ship), slides in toward them through its landing burn, foot first and leaning back
    /// along its path, and straightens as it comes between them, the booster to hang over the mount and the ship
    /// higher, where the arms rest (`shipCatch`). The ship first falls on its belly, nose to the right and its black
    /// tiles down, swooping in from the left the way its nose points (`swoop`: 24 columns over its fall into view,
    /// 3 as the flip begins), and swings upright on its engines, into its lean, over the first of its burn.
    private func pose(caught b: Booster) -> (x: Float, y: Float, angle: Float, scale: Float) {
        let (out, slide, foot) = b.ship ? (Float(20), Float(80), Float(shipCatch)) : (26, 150, Float(starMount))
        func at(_ z: Float) -> SIMD2<Float> {
            let swoop = b.ship ? 24 * pow(max(z - 40, 0) / 220, 1.5) : 0
            return [Float(starX) + 0.5 + out * smoothstep(4, slide, z) - swoop, foot + lens(z).rows]
        }
        let here = at(b.z), above = at(b.z + 3), scale = lens(b.z).scale
        let lean = b.phase == .landed ? 0 : atan2(above.x - here.x, above.y - here.y)
        guard b.ship else { return (here.x, here.y, lean, scale) }
        // On its belly its middle is on the path, not its foot.
        let flat = smoothstep(55, 100, b.z), belly = sin(Float.pi / 2 * flat)
        return (here.x - 16 * scale * belly, here.y + 4 * scale * belly, mix(lean, .pi / 2, flat), scale)
    }

    /// The flames burning now: where each begins, which way its rocket leans, the size it's drawn at, how long and
    /// wide it is, how strongly it lights the smoke round it, the row it's hidden below (the pad's deck, whose
    /// trench takes the exhaust, so at ignition only the flame between the engines and the deck shows and the
    /// rest comes into view as the rocket climbs; the ground for Starship's mount and the landing zones), and
    /// what it burns, which colours it. The core comes first, for the rocket to be drawn at its angle.
    private func flames() -> [(x: Float, y: Float, angle: Float, scale: Float, length: Float, wide: Float, power: Float, deck: Int, fuel: Fuel)] {
        let k = 0.35 + 0.65 * night
        var fires: [(x: Float, y: Float, angle: Float, scale: Float, length: Float, wide: Float, power: Float, deck: Int, fuel: Fuel)] = []
        if let t = flightTime, t > (pad.rocket == .shuttle ? -6.6 : -2.6) {
            let at = climb(t), next = climb(t + 0.2), z = at.y - site.y, kit = pad.rocket.kit, deck = kit.caught ? ground : padDeck
            let angle = atan2(next.x - at.x, next.y - at.y), power = min(1, k * (z < 110 ? 1.2 : 0.8)) * max(0.2, 1 - z / 160)
            let (qx, qy) = (cos(angle), -sin(angle))
            if at.y >= Float(h) + 40 {
            } else if pad.rocket == .shuttle {
                // The Shuttle's three main engines light 6.6 seconds early, a short pale flame under the orbiter's
                // tail, three rows above the boosters' nozzles; the boosters light at zero, at once, and both swing
                // out from behind one another with the roll. The main engines alone burn on once they've gone.
                let (ax, ay) = (sin(angle), cos(angle)), roll = roll, main = -5 * cos(roll) * at.scale
                fires.append((at.x + qx * main + ax * 3 * at.scale, at.y + qy * main + ay * 3 * at.scale, angle, at.scale, 16 * smoothstep(-6.6, -4.4, t), 2, 0.3 * power, deck, .hydrogen))
                if t >= 0, !shedding {
                    for side in [-1, 1] as [Float] {
                        let off = side * 3.5 * sin(roll) * at.scale
                        fires.append((at.x + qx * off, at.y + qy * off, angle, at.scale, kit.flame.length, 3, 0.6 * power, deck, .solid))
                    }
                }
            } else if let strapped = kit.boosters, let parts = kit.sheds {
                // Strap-ons that burn something other than the core each burn their own plume, and the core's own
                // flame, shorter, burns between them: as the Shuttle's do, but never rolling. LVM3's core lights late.
                let lit = smoothstep(-2.6, -0.4, t), wide = Float(parts.booster[0].count), off = (Float(kit.art[0].count) - wide) / 2 * at.scale
                if !kit.late || t * kit.pace > 11 {
                    fires.append((at.x, at.y, angle, at.scale, kit.flame.length * 0.5 * lit * (kit.late ? smoothstep(11, 12, t * kit.pace) : 1),
                                  Float(kit.art[0].count) - 2 * wide - 1, (kit.fuel == .hydrogen ? 0.3 : 0.6) * power, deck, kit.fuel))
                }
                if !shedding {
                    for side in [-1, 1] as [Float] {
                        fires.append((at.x + qx * side * off, at.y + qy * side * off, angle, at.scale, kit.flame.length * lit, wide + 1, 0.6 * power, deck, strapped))
                    }
                }
            } else if let stage = kit.stage, let s = staging, s > -0.6 {
                // Staging. The first stage's engines cut, unless the next lights first; the stages part; and after a
                // coast the upper stage burns a smaller flame from higher up the drawing. Its entry is first, lit or
                // not, since the rocket is drawn at its angle. Starship's ship lights before they part, its flame
                // showing either side of the booster; and a stage that flies back lights again once it has turned.
                let up = Float(stage.lower.count) * at.scale, (ax, ay) = (sin(angle), cos(angle))
                let lit = stage.coast > 0 ? smoothstep(stage.coast, stage.coast + 0.5, s) : s >= 0 ? 1 : kit.caught ? smoothstep(-0.6, -0.2, s) : 0
                let (long, wide) = s < 0 ? (12, Float(kit.art[0].count) + 3) : (kit.flame.length * 0.6, max(2, kit.flame.wide * 0.6))
                fires.append((at.x + ax * up, at.y + ay * up, angle, at.scale, long * lit, wide, lit > 0 ? 0.7 * power : 0, deck, stage.fuel))
                if s < 0 {
                    let dying = stage.coast > 0 ? 1 - smoothstep(-0.5, -0.1, s) : 1
                    fires.append((at.x, at.y, angle, at.scale, kit.flame.length * dying, kit.flame.wide, power * dying, deck, kit.fuel))
                } else if let back = stage.back, s >= back, let low = dropped {
                    let burn = smoothstep(back, back + 0.3, s) * (1 - smoothstep(back + 3.5, back + 4, s)) // a boostback burn of four seconds
                    fires.append((low.x, low.y, low.angle, low.scale, 18 * burn, kit.caught ? 3 : 2, 0.5 * power * burn, deck, kit.fuel))
                }
            } else {
                fires.append((at.x, at.y, angle, at.scale, kit.flame.length * smoothstep(-2.6, -0.4, t), kit.flame.wide * (shedding ? 0.55 : 1), power, deck, kit.fuel))
            }
        }
        for b in boosters where b.phase == .burn || entering(b) {
            if b.zone == 2 { // Starship's booster, or its ship
                let at = pose(caught: b)
                fires.append((at.x, at.y + (b.ship ? 0 : at.scale), at.angle, at.scale, b.ship ? 20 : 26, b.ship ? 3 : 4, 0.9 * k, ground, .methane))
                continue
            }
            // The entry burn, on three engines, is longer and wider than the landing burn on one, and dies away as it ends.
            let (rows, scale) = lens(b.z), entry = b.phase == .fall
            fires.append((Float(zones[b.zone]) + 0.5, Float(ground + 1) + rows + scale, 0, scale, entry ? 26 * smoothstep(240, 252, b.z) : 18, entry ? 3 : 2,
                          (entry ? 0.6 : 0.9) * k, ground, b.of.kit.fuel))
        }
        return fires
    }

    /// Whether a booster on its way back to a landing zone is on its entry burn: as it comes into view at the top, a
    /// Falcon's or a New Glenn's burns for the first 90 pixels of its fall, about two and a half seconds, to slow
    /// itself into the air, then coasts down to its landing burn. (Starship's booster makes no such burn.)
    private func entering(_ b: Booster) -> Bool { b.phase == .fall && b.zone < 2 && b.z > 240 }
    /// For the tests: whether a booster is on its entry burn.
    var entryBurn: Bool { boosters.contains(where: entering) }

    /// Paints the Spaceport's moving things into their layer, when any of them has moved a pixel: the smoke, the
    /// glare round each flame, the strongback, the rocket and its flame, the boosters and the crane, each in the
    /// light it stands in.
    private func paintLaunch() {
        guard let texture = launchTexture else { return }
        let fires = flames(), flicker = fires.isEmpty ? 0 : Int(clock * 12)
        // Where the strongback or the crawler is, how far a strongback leans (0 upright, a quarter turn back when
        // it lies on its wheels), and where the rocket on it has its foot.
        let kit = pad.rocket.kit, art = kit.art, lying = -Float.pi / 2
        var hinge = site, lean: Float = 0
        // The ramp lifts whatever rolls up it 6 rows over 30 columns.
        func track(_ x: Float) -> Float { Float(ground) + 6 * min(max((x - Float(padX - 55)) / 30, 0), 1) }
        switch pad.phase {
        case .hangar: break
        case .rollOut, .rollBack, .fetch:
            let x = kit.standing ? pad.x - 16 : Float(hangarX + 34) + pad.x
            hinge = SIMD2(x.rounded(.down) + 0.5, (track(x) + 4).rounded(.down))
            lean = lying - atan2(track(x) - track(x - 40), 40) // a strongback rides on wheels at its foot and 40 columns behind
        case .raise:
            lean = lying * (1 - smoothstep(0, 18, pad.t))
            if kit.caught { hinge.y = mix(Float(ground + 4), Float(starMount), smoothstep(0, 10, pad.t)).rounded(.down) } // going up in the arms
        case .lower: // a scrubbed rocket going back down onto its strongback, or down out of the arms
            lean = lying * smoothstep(0, 18, pad.t)
            if kit.caught { hinge.y = mix(Float(starMount), Float(ground + 4), smoothstep(0, 10, pad.t)).rounded(.down) }
        case .recover: break
        case .count: lean = (flightTime ?? 0) > -20 ? -0.052 : 0 // it leans clear for the last of the count
        case .climb: lean = pad.t < 10 ? mix(-0.052, -0.66, smoothstep(0, 1.5, pad.t)) : mix(-0.66, lying, smoothstep(10, 21, pad.t))
        }
        let flying = pad.phase == .climb ? climb(pad.t) : nil
        // Starship's booster and then its ship, once caught: hanging in the arms, coming down in them, or riding home on
        // the crawler. The first at the tower is the one the crawler is there for.
        let held = boosters.firstIndex { $0.zone == 2 }, ship = held.map { boosters[$0].ship } ?? false
        let lowering = mix(Float(ship ? shipCatch : starMount), Float(ground + 4), smoothstep(0, 10, pad.lowered)).rounded(.down)
        let caught = pad.phase == .rollBack && kit.caught ? hinge : SIMD2(Float(starX) + 0.5, lowering)
        // The tower's arms rest low, where a crawler brings a rocket under them, and are at whatever they hold otherwise:
        // a booster 43 rows up, under its grid fins, or a ship 22 up, under its forward flaps. They catch the ship where
        // they rest, and go back up there once it has ridden out from between them.
        let holding = kit.caught && ![.hangar, .rollOut, .rollBack, .fetch].contains(pad.phase)
        var arms = Int(holding ? (pad.phase == .raise || pad.phase == .lower ? hinge.y : pad.phase == .recover ? lowering : Float(starMount)) + (ship ? 22 : 43) : Float(ground + 47))
        if ship, pad.phase == .rollBack { arms = Int(mix(Float(ground + 26), Float(ground + 47), smoothstep(4, 12, pad.t))) }
        var shown = [smokeSteps, flicker, pad.phase.rawValue, Int(hinge.x), Int(hinge.y), kit.standing ? 0 : Int(lean * 80), Int(crane.x), Int(crane.t * 2), crane.phase.rawValue, arms, Int(caught.y),
                     orbiter.phase.rawValue, Int(orbiter.x), Int(orbiter.y)]
        if let flying { shown += [Int(flying.x), Int(flying.y), Int(flying.scale * 60)] }
        if let low = dropped { shown += [Int(low.x * 2), Int(low.y * 2), Int(low.angle * 24)] }
        for b in boosters { shown += [b.phase.rawValue, Int(b.z * 2), Int(lens(b.z).scale * 40)] }
        guard shown != launchShown else { return }
        launchShown = shown
        shine(fires, flicker: flicker)

        var px = smoke
        for fire in fires where fire.length > 4 { // the glare round a flame
            let k = 0.35 + 0.65 * night, wide = 0.5 + fire.scale / 2
            let (glare, shine) = (fire.fuel.glow.glare, fire.fuel.glow.shine)
            for (r, a) in [(30, 0.045), (20, 0.07), (11, 0.11), (5, 0.16)] as [(Float, Float)] {
                let reach = Int(r * wide), cx = Int(fire.x), cy = Int(fire.y - 12 * fire.scale)
                for dy in -reach...reach { for dx in -reach...reach where dx * dx + dy * dy <= reach * reach { px.plot(cx + dx, cy + dy, glare, a * k * shine) } }
            }
        }
        let steel = mix(mix(lit(rgb(110, 114, 124), .zero), hazeColour, 0.12), rgb(22, 22, 32), night * 0.8)
        let dark = mix(lit(rgb(50, 50, 56), .zero), rgb(14, 14, 20), night * 0.7)
        let soot = pad.flown && kit.lands > 0 && pad.rocket != .dragon ? 18 : 0
        if pad.phase != .hangar {
            if kit.standing {
                // The crawler: a platform on two sets of tracks, with the rocket standing on it.
                let x = Int(hinge.x.rounded(.down)), y = kit.caught ? ground + 4 : Int(hinge.y) // Starship's stays on the ground
                px.fill(x - 8, y - 2, 17, 2, steel)
                for tread in [x - 7, x + 3] { px.fill(tread, y - 4, 5, 2, dark) }
            } else {
                px.clip = hangarX + 34..<w // what is still inside the hangar's door doesn't show
                // The strongback: a lattice spine beside the rocket, as long as most of it, with arms out to hold it.
                let (ax, ay) = (sin(lean), cos(lean)), (qx, qy) = (cos(lean), -sin(lean)), off = -Float(art[0].count) / 2 - 1.5
                let rolling = pad.phase == .rollOut || pad.phase == .rollBack, long = art.count - 7
                for i in 0..<long {
                    let f = Float(i), sx = hinge.x + ax * f + qx * off, sy = hinge.y + ay * f + qy * off
                    px.plot(Int(sx.rounded(.down)), Int(sy.rounded(.down)), steel)
                    if i % 2 == 0 { px.plot(Int((sx - qx).rounded(.down)), Int((sy - qy).rounded(.down)), steel, 0.85) }
                    if [long * 2 / 5, long - 4, long - 3].contains(i) { for k in 1...2 { px.plot(Int((sx + qx * Float(k)).rounded(.down)), Int((sy + qy * Float(k)).rounded(.down)), steel) } }
                    if rolling, i % 6 < 2 { px.plot(Int((sx - qx * 2).rounded(.down)), Int((sy - qy * 2).rounded(.down)), dark) } // its wheels
                }
            }
            if pad.phase.rawValue < Pad.Phase.climb.rawValue || pad.scrubbed { // still on its strongback or crawler, or on the mount; or going back unflown
                stamp(art, into: &px, x: hinge.x, y: hinge.y, angle: pad.phase == .count || kit.standing ? 0 : lean, paint: rocketPaint(flood: floodlit(hinge, by: site)), soot: soot)
            }
            px.clip = 0..<w
        }
        for (i, fire) in fires.enumerated() { // flames flicker, a dozen times a second
            let jitter = 0.9 + 0.2 * Float((flicker &+ i &* 7) &* 2_654_435_761 % 7) / 6
            flame(into: &px, x: fire.x, y: fire.y, angle: fire.angle, scale: fire.scale, length: fire.length * jitter, wide: fire.wide, deck: fire.deck, fuel: fire.fuel)
        }
        let shed = shed, parted = dropped
        if let parted, let stage = kit.stage, parted.y < Float(h) + 40 { // the first stage it has dropped
            stamp(stage.lower, into: &px, x: parted.x, y: parted.y, angle: parted.angle, scale: parted.scale, paint: rocketPaint(flood: 0), soot: soot)
        }
        if let flying, let fire = fires.first, flying.y < Float(h) + 40 {
            let art = pad.rocket == .shuttle ? shuttleStack(roll: roll, boosters: shed.isEmpty) : (shed.isEmpty ? nil : kit.sheds?.core) ?? (parted == nil ? nil : kit.stage?.upper) ?? art
            stamp(art, into: &px, x: flying.x, y: flying.y, angle: fire.angle, scale: flying.scale, paint: rocketPaint(flood: floodlit(SIMD2(flying.x, flying.y), by: site)), soot: soot, heat: 0.3 + 0.5 * night, by: shed.isEmpty ? kit.boosters ?? kit.fuel : kit.fuel)
        }
        if let parts = kit.sheds {
            for b in shed where b.y < Float(h) + 40 { stamp(parts.booster, into: &px, x: b.x, y: b.y, angle: b.angle, scale: b.scale, paint: rocketPaint(flood: 0), soot: soot) }
        }
        // The boosters: falling, burning down to the pad on their legs, standing there, or hanging from the crane's hook.
        let hookX = Int(crane.x.rounded(.down)) - 33, lifted = crane.phase == .hook ? max(0, min(crane.t - 5, 4)) : 4
        for (i, b) in boosters.enumerated() where b.phase != .away && b.zone == 2 { // Starship's: no legs, and they come down to the tower
            let at = pose(caught: b), p = b.phase == .landed && i == held ? caught : SIMD2(at.x, at.y)
            stamp(b.ship ? shipArt : superHeavyArt, into: &px, x: p.x, y: p.y, angle: at.angle, scale: at.scale,
                  paint: rocketPaint(flood: floodlit(p, by: [Float(starX) + 0.5, Float(starMount)])), heat: b.phase == .burn ? (b.ship ? 0.6 : 0.85) : 0, by: .methane)
        }
        // The tower's arms: a carriage on the tower and a beam out across the rocket, under its grid fins or the ship's flaps.
        let iron = mix(mix(lit(rgb(62, 64, 74), .zero), hazeColour, 0.12), rgb(14, 14, 22), night * 0.85)
        px.fill(starX - 15, arms - 2, 8, 5, iron)
        px.fill(starX - 8, arms, 16, 2, iron)
        for b in boosters where b.phase != .away && b.zone < 2 {
            let held = crane.phase.rawValue >= Crane.Phase.hook.rawValue && crane.zone == b.zone
            let (rows, scale) = lens(b.z), flying = b.phase == .fall || b.phase == .burn
            let x = held ? Float(hookX) + 0.5 : Float(zones[b.zone]) + 0.5, y = Float(ground + 1) + (held ? lifted.rounded(.down) : rows)
            let zone = SIMD2(Float(zones[b.zone]) + 0.5, Float(ground + 1)) // its lights, weaker than the pad's floodlights
            let legs = flying ? b.z < 26 : !(held && crane.phase == .carry)
            let (landed, falling) = b.of == .newGlenn ? (glennLandedArt, glennFallingArt) : (landedArt, fallingArt)
            stamp(legs ? landed : falling, into: &px, x: x, y: y, scale: scale, paint: rocketPaint(flood: 0.6 * floodlit([x, y], by: zone)), soot: 18, heat: b.phase == .burn || entering(b) ? 0.85 : 0, by: b.of.kit.fuel)
        }
        if orbiter.phase != .away {
            // The orbiter: the Shuttle's own drawing of it, laid on its belly, nose to the left; nose down in the
            // glide and up in the flare. On the ground it has its wheels, its chute while it's rolling, and a tug.
            let runway = Float(waterRows + 2), x = orbiter.x.rounded(.down), high = orbiter.y - runway
            let tilt: Float = orbiter.phase != .glide ? 0 : high > 9 ? 0.32 : -0.14
            stamp(orbiterArt, into: &px, x: x + 0.5, y: orbiter.y.rounded(.down) + 4, angle: -.pi / 2 - tilt, paint: rocketPaint(flood: 0))
            if high < 4 { for wheel in [-21, -6, -5] { px.plot(Int(x) + wheel, Int(orbiter.y) - 1, dark) } }
            if orbiter.phase == .roll, orbiter.v > 1.5 {
                px.line(Int(x) + 1, Int(runway) + 3, Int(x) + 6, Int(runway) + 4, dark, 0.7)
                px.fill(Int(x) + 6, Int(runway) + 3, 3, 3, lit(rgb(232, 96, 60), keyFront))
                px.fill(Int(x) + 7, Int(runway) + 3, 1, 3, lit(rgb(238, 238, 234), keyFront))
            }
            if orbiter.phase == .tow { px.fill(Int(x) + 2, Int(runway) - 1, 5, 3, lit(rgb(226, 170, 44), keyFront)) }
        }
        if crane.phase != .away {
            // The crane: a crawler with its boom up over the landing zone, and the hook on its line.
            let x = Int(crane.x.rounded(.down)), f = waterRows
            let paint = mix(mix(lit(rgb(226, 170, 44), keyFront), hazeColour, 0.15), rgb(40, 34, 30), night * 0.7)
            px.fill(x - 6, f + 1, 13, 2, dark)
            px.fill(x - 5, f + 3, 10, 4, paint)
            px.fill(x + 2, f + 5, 3, 3, paint * 0.8)
            px.fill(x + 3, f + 6, 2, 1, dark)
            px.fill(x + 4, f + 3, 3, 3, dark)
            px.line(x - 3, f + 6, hookX, f + 53, paint)
            px.line(x - 2, f + 6, hookX + 1, f + 53, paint * 0.75, every: 2)
            px.line(x + 3, f + 9, hookX, f + 53, dark, 0.7)
            px.fill(x + 3, f + 7, 1, 3, dark)
            // The hook hangs high until the crane is in place, comes down to the booster's top, and goes up with it.
            let drop = crane.phase == .driveIn ? 6 : crane.phase == .hook ? Int(mix(6, 18, crane.t / 5)) - Int(lifted) : 14
            px.line(hookX, f + 53, hookX, f + 53 - drop, dark, 0.9)
            px.fill(hookX - 1, f + 52 - drop, 3, 2, dark)
        }

        let bytes = px.rgba
        texture.modifyPixelData { data, length in
            bytes.withUnsafeBytes { data?.copyMemory(from: $0.baseAddress!, byteCount: min(length, bytes.count)) }
        }
    }

    /// How far into a light's reach a rocket standing at `p` is: all the way at the light, and out of it 80 pixels
    /// off, about the tower's height. So it rolls into the floodlights, climbs out of them and comes back down into
    /// them by degrees, never all at once.
    private func floodlit(_ p: SIMD2<Float>, by light: SIMD2<Float>) -> Float { 1 - smoothstep(0, 80, simd_distance(p, light)) }

    /// A rocket's paints in the light it stands in, in the order `bytes` numbers them: white on its lit side, its
    /// face and its shaded side; black; engine bells; a tank's orange foam and bare metal, each on the same three
    /// sides; red and grey; a cream on its three sides; and blue. After dark the pad's floodlights have it (`flood`),
    /// fully on the pad and less as it climbs away.
    private func rocketPaint(flood: Float) -> [RGB] {
        let sunRight = (keyRight - keyLeft).sum() >= 0, lamp = rgb(255, 248, 232), on = flood * night
        func sides(_ c: RGB) -> [RGB] {
            let left = lit(c, keyLeft + keyFront, shade: sunRight ? 0.86 : 1.05) * (sunRight ? 0.86 : 1)
            let right = lit(c, keyRight + keyFront, shade: sunRight ? 1.05 : 0.86) * (sunRight ? 1 : 0.86)
            return [mix(left, c * lamp, on), mix(lit(c, keyFront), c * lamp * 0.92, on), mix(right, c * lamp * 0.7, on)]
        }
        func flat(_ c: RGB) -> RGB { mix(lit(c, keyFront), c * lamp * 0.9, on) }
        return sides(rgb(238, 238, 234)) + [mix(lit(rgb(34, 34, 38), .zero), rgb(20, 20, 26), 0.3), lit(rgb(60, 58, 60), .zero)]
            + sides(rgb(224, 128, 58)) + sides(rgb(200, 206, 214)) + [flat(rgb(206, 56, 48)), flat(rgb(120, 124, 132))] + sides(rgb(236, 226, 190))
            + [flat(rgb(52, 96, 190))]
    }

    /// The rows or columns a turned rectangle can cover, so that `stamp` and `flame` look at no others: it starts
    /// at `at`, runs `along`, and is `across` to each side. A pixel to spare each way, and never beyond `reach`.
    private func span(_ at: Float, _ along: Float, _ across: Float, reach: Int) -> ClosedRange<Int> {
        let from = Int((at + min(0, along) - abs(across)).rounded(.down)) - 2, to = Int((at + max(0, along) + abs(across)).rounded(.up)) + 1
        return max(Int(at) - reach, from)...min(Int(at) + reach, to)
    }

    /// Paints a rocket with the middle of its foot at (`x`, `y`), leaning `angle` radians right of upright, at
    /// `scale`. Each pixel under it looks up the art it falls on, so it turns and shrinks without gaps. A booster
    /// that has flown is sooty toward its foot (`soot`: for how many rows up), and takes the light of the flame `by` it there (`heat`).
    private func stamp(_ art: [[UInt8]], into px: inout Bytes, x: Float, y: Float, angle: Float = 0, scale: Float = 1,
                       paint: [RGB], soot: Int = 0, heat: Float = 0, by fuel: Fuel = .kerosene) {
        let rows = art.count, wide = art[0].count, reach = Int(Float(rows + wide) * scale) + 2
        let (ax, ay) = (sin(angle), cos(angle)), (qx, qy) = (cos(angle), -sin(angle)), glare = fuel.foot
        let long = Float(rows) * scale, half = Float(wide) * scale / 2, columns = span(x, ax * long, qx * half, reach: reach)
        for py in span(y, ay * long, qy * half, reach: reach) {
            for column in columns {
                let rx = Float(column) + 0.5 - x, ry = Float(py) + 0.5 - y
                let along = (rx * ax + ry * ay) / scale, across = (rx * qx + ry * qy) / scale + Float(wide) / 2
                guard along >= 0, across >= 0, Int(along) < rows, Int(across) < wide else { continue }
                let j = Int(along), tone = Int(art[rows - 1 - j][Int(across)])
                guard tone < paint.count else { continue }
                var c = paint[tone]
                if tone < 3, j < soot { c *= mix(0.5, 0.92, Float(j) / Float(soot)) }
                if heat > 0, j < 14 { c = mix(c, glare * (0.55 + 0.45 * c.sum() / 3), heat * (1 - Float(j) / 14)) }
                px.plot(column, py, c)
            }
        }
    }

    /// A flame from (`x`, `y`) back along a rocket's axis: white-hot down its middle, its body outside and toward
    /// its tip in the colours of what it burns (`Fuel`). Nothing of it shows below the `deck` row, where the trench takes it.
    private func flame(into px: inout Bytes, x: Float, y: Float, angle: Float, scale: Float, length: Float, wide: Float, deck: Int, fuel: Fuel) {
        let (core, warm, cool, alpha) = fuel.colours
        let (ax, ay) = (-sin(angle), -cos(angle)), (qx, qy) = (cos(angle), -sin(angle))
        let n = max(2, length * scale), w0 = max(1, wide * scale), reach = Int(n + w0) + 3
        guard length > 1 else { return }
        let widest = w0 / 2 + scale + 0.35, columns = span(x, ax * n, qx * widest, reach: reach)
        for py in span(y, ay * n, qy * widest, reach: reach) where py >= deck {
            for column in columns {
                let rx = Float(column) + 0.5 - x, ry = Float(py) + 0.5 - y
                let along = rx * ax + ry * ay, across = abs(rx * qx + ry * qy)
                guard along >= 0, along < n else { continue }
                let u = along / n, half = (w0 / 2 + scale * sin(min(u * 4, 1) * .pi / 2)) * (1 - pow(u, 1.5)) + (u < 0.92 ? 0.35 : 0)
                guard across <= half else { continue }
                // A clean flame shows its shock diamonds: bright knots down its middle, one every 6 pixels at full size.
                let knot = 1 - abs(2 * (along / max(4, 6 * scale)).truncatingRemainder(dividingBy: 1) - 1)
                let hot = fuel.diamonds ? u < 0.7 && across < 0.3 + half * 0.6 * knot
                    : across < half * (0.62 - 0.5 * u) || (u < 0.25 && across < half - 0.9)
                px.plot(column, py, hot ? core : mix(warm, cool, u * 1.15 + (across > half - 0.8 ? 0.25 : 0)), hot && fuel.diamonds ? max(alpha, 0.9) : alpha)
            }
        }
        }
}

// MARK: - Supporting types

private enum Roof: CaseIterable { case plain, ledge, setback, tank, antenna }

/// The cities Settings can pick, in the menu's order. The pick is stored as its index, so add new ones at the end.
private enum City: Int, CaseIterable {
    /// Those Pixel City's menu offers. The launch site was one, until it became Pixel Spaceport, a wallpaper of its own.
    static var menu: [City] { allCases.filter { $0 != .spaceport } }
    case waterfront, foothills, bridge, hillside, overlook, airport, spaceport
    var name: String { ["Waterfront", "Foothills", "Long Bridge", "Hillside Town", "Overlook", "Airport", "Spaceport"][rawValue] }
}

/// What a building is: a windowless tower in the haze, a stone tower with setbacks, a glass curtain wall, a brick
/// walk-up over a shop, or a concrete slab with ribbon windows; in Hillside Town a house, or the cypress in a gap
/// between two; or one of the Overlook's buildings seen from above.
private enum Kind { case haze, deco, glass, brick, slab, house, cypress, block }

private struct Building {
    var x: Int, width: Int, height: Int
    var colour: RGB
    var far: Bool
    var floor: Int, pitch: Int // window spacing, vertical and horizontal
    var roof: Roof
    var seed: UInt64
    var kind: Kind
    var base: Int? // the row it stands on, for a house up a hillside; the ground otherwise
}

private struct Car {
    let node: SKSpriteNode
    let beam: SKSpriteNode
    let lane: Int // 0 near, heading right; 1 far, heading left
    var look = 0
    var x: Float = 0, cruise: Float = 0, speed: Float = 0, length: Float = 16
}

/// One of the Waterfront's people: which way and how fast they walk, the pixel they were last shown at, and when
/// they may come back on once they've walked off (below 0 for the first ones, which start anywhere along).
private struct Walker {
    let node: SKSpriteNode
    var x: Float = 0, way: Float = 1, speed: Float = 2.5, at = Int.min, due: TimeInterval = -1
}

/// The Spaceport's launch pad, and where its round has got to.
private struct Pad {
    /// In the hangar; rolling out to the pad on its transporter; being stood up; fuelling, through the count (or,
    /// a real launch scrubbed, being lowered again); climbing away, while the strongback is lowered behind it; for Starship, waiting for its booster
    /// (or then its ship) to be caught and lowered; the strongback or crawler rolling back; and Starship's crawler going back out for its ship.
    enum Phase: Int { case hangar, rollOut, raise, count, lower, climb, recover, rollBack, fetch }
    var phase = Phase.hangar
    var until: TimeInterval = 0 // when the wait in the hangar, or the count, ends
    var live = false            // this round is a real launch's (Follow real launches), counted down by the wall clock
    var scrubbed = false        // a real launch given up on: the rocket is going back to the hangar unflown
    var passed: Date?           // that launch's T−0, not to be taken up again unless it moves
    var t: Float = 0            // seconds into this phase
    var x: Float = 0            // how far the transporter has rolled from the hangar's door
    var lowered: Float = 0      // seconds the tower's arms have spent lowering Starship's booster to its crawler
    var rocket = Rocket.falcon9, flown = false // a booster that has flown before is sooty
}

/// The rockets the Spaceport flies.
private enum Rocket: Int {
    case falcon9, dragon, heavy, ariane, shuttle, sls, saturnV, titan, atlas, redstone, soyuz, longMarch, h3, lvm3, starship, vulcan, newGlenn, electron, ariane6

    /// What sets one rocket apart: its picture, and the name the countdown board gives it; how many of its
    /// boosters come back to land; whether it rolls out standing on a crawler, or lying on a strongback that stands
    /// it up; how long and wide its flame is at full size; how thick its trail and how much steam it raises at
    /// lift-off, against a Falcon 9's; how briskly it climbs; whether it's fuelled cold enough to shed vapour; and
    /// the flag it flies under, if not the Stars and Stripes. Starship alone has a pad of its own, where the tower's
    /// arms lift it onto the mount and catch its booster (`caught`). How far it leans over as it climbs is its
    /// `arc` (1 a Falcon's, 0 straight up): the biggest, drawn taller than the 60 rows the lens shows true to size
    /// (Starship, Saturn V, New Glenn, SLS), lean half as far, because at their size a Falcon's turn looked abrupt,
    /// and the Mercury-Redstone, which never went for orbit, sets its own `lean` of a third. Rockets with strap-on
    /// boosters shed them near the top of the picture (`shed`): `sheds` is the picture of the rocket without them,
    /// one booster by itself, and how many fall away (two to the sides, or four in a cross). None comes back but a
    /// Falcon Heavy's, which are the `Booster`s that land a minute later, as a New Glenn's does with its own picture.
    /// What its engines burn is its `fuel` (kerosene unless said); strap-ons that burn something else (`boosters`)
    /// each burn their own plume, with the core's flame between them, which for LVM3 lights only late in the climb.
    /// One with no strap-ons to shed drops its first stage in view instead, if it has two (`stage`).
    struct Kit {
        let art: [[UInt8]], name: String, lands: Int, standing: Bool
        let flame: (length: Float, wide: Float), smoke: Float, steam: Float, pace: Float, cold: Bool, flag: Flag?
        var caught = false, lean: Float? = nil, sheds: (core: [[UInt8]], booster: [[UInt8]], count: Int)? = nil
        var fuel = Fuel.kerosene, boosters: Fuel? = nil, late = false
        var stage: Stage? = nil
        /// How far it leans over as it climbs: `lean` if set, else half a Falcon's arc for anything over 60 rows tall.
        var arc: Float { lean ?? (art.count > 60 ? 0.5 : 1) }
    }
    /// How a rocket stages near the top of the picture: its drawing with the first stage's rows blanked (`upper`, so
    /// that it's painted from the same foot), those rows by themselves (`lower`), how long it coasts between the first
    /// stage's engines cutting and the next lighting (none for one that lights first: the Titan's fire in the hole,
    /// Starship's hot staging, and the Atlas, whose sustainer burns on as its booster engines fall away), what the
    /// upper stage burns, and how soon after parting the first stage lights again to fly back, if it does (`back`:
    /// such a stage turns end over end first; any other tumbles slowly).
    struct Stage {
        let upper: [[UInt8]], lower: [[UInt8]], coast: Float, fuel: Fuel, back: Float?
        init(_ art: [[UInt8]], upper rows: Int, coast: Float, fuel: Fuel, back: Float? = nil) {
            upper = art.enumerated().map { $0.offset < rows ? $0.element : Array(repeating: 255, count: $0.element.count) }
            (lower, self.coast, self.fuel, self.back) = (Array(art[rows...]), coast, fuel, back)
        }
    }
    var kit: Kit { Self.kits[rawValue] }
    private static let kits = [
        Kit(art: falconArt, name: "FALCON 9", lands: 1, standing: false, flame: (36, 3), smoke: 1, steam: 1, pace: 1, cold: true, flag: nil, stage: Stage(falconArt, upper: 15, coast: 0.8, fuel: .kerosene, back: 2)),
        Kit(art: dragonArt, name: "FALCON 9", lands: 1, standing: false, flame: (36, 3), smoke: 1, steam: 1, pace: 1, cold: true, flag: nil, stage: Stage(dragonArt, upper: 11, coast: 0.8, fuel: .kerosene, back: 2)),
        Kit(art: heavyArt, name: "F HEAVY", lands: 2, standing: false, flame: (36, 7), smoke: 1.25, steam: 1.15, pace: 1, cold: true, flag: nil,
            sheds: (bytes(falconRows.map { ".." + $0 + ".." }), bytes(heavySide), 2)), // its sides fall away in the climb, then come back as `Booster`s
        Kit(art: bytes(arianeRows), name: "ARIANE 5", lands: 0, standing: true, flame: (34, 6), smoke: 1.5, steam: 1, pace: 1.1, cold: true, flag: .france, sheds: strapOns(arianeRows, wide: 2), fuel: .hydrogen, boosters: .solid),
        Kit(art: shuttleStack(roll: 0), name: "SHUTTLE", lands: 0, standing: true, flame: (40, 7), smoke: 1.7, steam: 1.3, pace: 1.15, cold: true, flag: nil, sheds: (shuttleStack(roll: .pi, boosters: false), shuttleBoosterArt, 2), fuel: .hydrogen, boosters: .solid),
        Kit(art: bytes(slsRows), name: "SLS", lands: 0, standing: true, flame: (44, 9), smoke: 1.7, steam: 1.3, pace: 1.1, cold: true, flag: nil, sheds: strapOns(slsRows, wide: 3), fuel: .hydrogen, boosters: .solid),
        Kit(art: saturnArt, name: "SATURN V", lands: 0, standing: true, flame: (52, 7), smoke: 1.3, steam: 1.3, pace: 0.82, cold: true, flag: nil, stage: Stage(saturnArt, upper: 45, coast: 0.5, fuel: .hydrogen)),
        Kit(art: titanArt, name: "TITAN II", lands: 0, standing: false, flame: (16, 3), smoke: 0.75, steam: 0.3, pace: 1.05, cold: false, flag: nil, fuel: .hypergolic, stage: Stage(titanArt, upper: 12, coast: 0, fuel: .hypergolic)),
        Kit(art: atlasArt, name: "ATLAS", lands: 0, standing: false, flame: (20, 3), smoke: 0.85, steam: 0.35, pace: 1, cold: true, flag: nil, stage: Stage(atlasArt, upper: 20, coast: 0, fuel: .kerosene)),
        Kit(art: redstoneArt, name: "REDSTONE", lands: 0, standing: false, flame: (14, 2), smoke: 0.8, steam: 0.3, pace: 0.95, cold: true, flag: nil, lean: 0.33),
        Kit(art: bytes(soyuzRows), name: "SOYUZ", lands: 0, standing: false, flame: (26, 5), smoke: 1, steam: 0.7, pace: 1.05, cold: true, flag: .russia, sheds: strapOns(soyuzRows, wide: 2, count: 4)),
        Kit(art: bytes(longMarchRows), name: "CZ-5", lands: 0, standing: true, flame: (34, 6), smoke: 1.2, steam: 1.1, pace: 1, cold: true, flag: .china, sheds: strapOns(longMarchRows, wide: 2, count: 4), fuel: .hydrogen, boosters: .kerosene),
        Kit(art: bytes(h3Rows), name: "H3", lands: 0, standing: true, flame: (34, 6), smoke: 1.4, steam: 1, pace: 1.1, cold: true, flag: .japan, sheds: strapOns(h3Rows, wide: 2), fuel: .hydrogen, boosters: .solid),
        Kit(art: bytes(lvm3Rows), name: "LVM3", lands: 0, standing: true, flame: (30, 6), smoke: 1.6, steam: 1, pace: 1.05, cold: false, flag: .india, sheds: strapOns(lvm3Rows, wide: 2), fuel: .hypergolic, boosters: .solid, late: true),
        Kit(art: starshipArt, name: "STARSHIP", lands: 1, standing: true, flame: (56, 6), smoke: 0.9, steam: 1.5, pace: 0.9, cold: true, flag: nil, caught: true, fuel: .methane, stage: Stage(starshipArt, upper: 33, coast: 0, fuel: .methane, back: 0)),
        Kit(art: bytes(vulcanRows), name: "VULCAN", lands: 0, standing: true, flame: (36, 6), smoke: 1.5, steam: 1.1, pace: 1.05, cold: true, flag: nil, sheds: strapOns(vulcanRows, wide: 2, count: 4), fuel: .methane, boosters: .solid),
        Kit(art: bytes(newGlennRows), name: "N GLENN", lands: 1, standing: false, flame: (52, 7), smoke: 0.7, steam: 1.4, pace: 0.9, cold: true, flag: nil, fuel: .methane, stage: Stage(bytes(newGlennRows), upper: 27, coast: 0.6, fuel: .hydrogen)),
        Kit(art: electronArt, name: "ELECTRON", lands: 0, standing: false, flame: (12, 2), smoke: 0.7, steam: 0.3, pace: 1.1, cold: true, flag: nil, stage: Stage(electronArt, upper: 6, coast: 0.6, fuel: .kerosene)),
        Kit(art: bytes(ariane6Rows), name: "ARIANE 6", lands: 0, standing: true, flame: (34, 6), smoke: 1.5, steam: 1, pace: 1.1, cold: true, flag: .france, sheds: strapOns(ariane6Rows, wide: 2, count: 4), fuel: .hydrogen, boosters: .solid),
    ]
}

/// What an engine burns, which colours its flame and the light it throws. Kerosene burns bright yellow and orange
/// on the soot in it; a solid motor brighter and whiter still; methane burns cleaner, a white-blue core in a violet
/// sheath you can partly see through; hydrogen almost invisibly, white to blue; and the hypergolics of the Titan
/// and LVM3's core a thin, half-clear orange. (See Sources in pixel-spaceport.md.)
private enum Fuel {
    case kerosene, solid, methane, hydrogen, hypergolic
    /// The flame's white-hot middle, its body, its edge and tip, and how solid it is.
    var colours: (core: RGB, warm: RGB, cool: RGB, alpha: Float) {
        switch self {
        case .kerosene: (rgb(255, 252, 232), rgb(255, 220, 120), rgb(255, 120, 44), 1)
        case .solid: (rgb(255, 255, 244), rgb(255, 236, 168), rgb(255, 168, 84), 1)
        case .methane: (rgb(236, 242, 255), rgb(170, 166, 255), rgb(196, 132, 228), 0.85)
        case .hydrogen: (rgb(240, 246, 255), rgb(176, 204, 255), rgb(104, 144, 240), 0.6)
        case .hypergolic: (rgb(255, 222, 184), rgb(255, 170, 112), rgb(236, 112, 76), 0.5)
        }
    }
    /// The light it throws on the foot of the rocket burning it.
    var foot: RGB { self == .kerosene ? rgb(255, 170, 90) : glow.smoke }
    /// Whether it burns clean enough to show its shock diamonds.
    var diamonds: Bool { self == .methane || self == .hydrogen }
    /// The light it throws on the smoke round it, the colour of its glare, and how strong that glare is.
    var glow: (smoke: RGB, glare: RGB, shine: Float) {
        switch self {
        case .kerosene: (rgb(255, 168, 84), rgb(255, 150, 70), 1)
        case .solid: (rgb(255, 212, 146), rgb(255, 196, 116), 1)
        case .methane: (rgb(204, 176, 255), rgb(176, 150, 255), 0.6)
        case .hydrogen: (rgb(196, 214, 255), rgb(170, 190, 255), 0.2)
        case .hypergolic: (rgb(255, 160, 100), rgb(255, 140, 84), 0.5)
        }
    }
}

/// The flag a rocket from abroad flies under, nine pixels by six, as rows of letters and the colours they stand for;
/// and the Stars and Stripes, which always flies.
private enum Flag {
    case france, russia, china, japan, india, usa
    var rows: [String] {
        switch self {
        case .usa: ["uuuusssss", "uuuuwwwww", "uuuusssss", "wwwwwwwww", "sssssssss", "wwwwwwwww"]
        case .france: Array(repeating: "bbbwwwrrr", count: 6)
        case .russia: ["wwwwwwwww", "wwwwwwwww", "bbbbbbbbb", "bbbbbbbbb", "rrrrrrrrr", "rrrrrrrrr"]
        case .china: ["ryyrrrrrr", "ryyryrrrr", "rrrrrrrrr", "rrrrrrrrr", "rrrrrrrrr", "rrrrrrrrr"]
        case .japan: ["wwwwwwwww", "wwwrrrwww", "wwrrrrrww", "wwrrrrrww", "wwwrrrwww", "wwwwwwwww"]
        case .india: ["ooooooooo", "ooooooooo", "wwwwbwwww", "wwwwbwwww", "ggggggggg", "ggggggggg"]
        }
    }
    var colours: [Character: RGB] {
        ["b": rgb(44, 70, 150), "w": rgb(236, 236, 232), "r": rgb(206, 56, 60), "y": rgb(250, 214, 60), "o": rgb(240, 150, 50), "g": rgb(40, 130, 70),
         "s": rgb(196, 64, 60), "u": rgb(52, 70, 140)]
    }
    /// How much light column `x` of a flag catches in the `frame`th of four ripples: a fold in shadow travels out
    /// from the pole every four columns, with a half-shaded column behind it. (Sliding columns up and down instead
    /// turned the Stars and Stripes' one-pixel stripes into a checkerboard.)
    static func fold(_ x: Int, _ frame: Int) -> Float {
        guard x > 0 else { return 1 }
        return [0.74, 0.88, 1, 1][(x - frame + 8) % 4]
    }
}

/// A booster on its way back from a flight, or standing on its landing zone.
private struct Booster {
    /// Out of sight after lift-off; falling; slowing on its landing burn; and down, until the crane takes it away.
    enum Phase: Int { case away, fall, burn, landed }
    var phase = Phase.away
    var zone: Int
    var until: TimeInterval // when it comes back into sight, or when the crane may come for it
    var z: Float = 0, v: Float = 0 // its height over the landing zone, and how fast it is falling
    var ship = false               // Starship's upper stage, which comes home on its belly and is caught by the tower too
    var of = Rocket.falcon9        // whose it is: a New Glenn's comes home with its own picture
}

/// The Shuttle's orbiter on its way home: away; gliding in; rolling out along the runway; standing; and under tow.
private struct Orbiter {
    enum Phase: Int { case away, glide, roll, stand, tow }
    var phase = Phase.away
    var x: Float = 0, y: Float = 0 // its tail's column, and the row its belly is at
    var v: Float = 0, t: Float = 0 // its speed over the ground, and how long it has stood
    var due = TimeInterval.infinity // when the next one comes home
}

/// The crane that carries landed boosters away.
private struct Crane {
    /// Off to the right; driving in; lowering its hook and lifting; and carrying a booster off.
    enum Phase: Int { case away, driveIn, hook, carry }
    var phase = Phase.away
    var zone = 0
    var x: Float = 0, t: Float = 0
}

/// A puff of the Spaceport's smoke or steam: where it is and is going, its size and how big it will get, and its age.
private struct Puff {
    var x: Float, y: Float, vx: Float, vy: Float
    var r: Float, grow: Float, most: Float
    var age: Float = 0, life: Float
}

/// One of the Airport's aircraft, and where it is in its round.
@MainActor private struct Flight {
    /// Away; coming down the approach; rolling out; off the runway's end and round to the taxiway, out of sight;
    /// taxiing in; on its stand; taxiing out; round to the runway's other end; lining up; rolling and climbing away.
    enum Phase: Int { case away, approach, rollout, vacated, taxiIn, parked, taxiOut, crossing, lineUp, takeoff }
    let node = SKSpriteNode()
    let beacon = SKSpriteNode(color: NSColor(red: 1, green: 0.2, blue: 0.15, alpha: 1), size: CGSize(width: 1, height: 1)) // flashes while the engines run
    let strobe = SKSpriteNode(color: .white, size: CGSize(width: 1, height: 1)) // flashes on the runway and in the air
    let wingtip = SKSpriteNode(color: .green, size: CGSize(width: 1, height: 1)) // green on the right wing, red on the left
    let lamp = SKSpriteNode() // the landing light's glare
    var rows = airliner, accent = RGB.one
    var phase = Phase.away, until: TimeInterval = 0
    var way: Float = 1 // the way it lands and takes off: 1 to the right. It taxis the other way.
    var x: Float = 0, height: Float = 0, speed: Float = 0
    var slope: Float = 0, gear = true // how far its nose is up, in pixels per pixel along; whether its wheels are down
    var stand = 0, berth: Float = 0   // how far it has pulled off the taxiway onto its stand, 0…1
    var wheels = 0, below = 0         // the column its main wheels are in, and how far its picture reaches below them
    var look: [Int] = []              // what it was last dressed for

    var onRunway: Bool { [.approach, .rollout, .lineUp, .takeoff].contains(phase) }
    var taxiing: Bool { phase == .taxiIn || phase == .taxiOut }
    var facing: Float { taxiing || phase == .parked ? -way : way }
}

@MainActor private struct Cloud {
    let node = SKSpriteNode()
    let width: Int, height: Int
    var x: Float
    let speed: Float
    /// Which of smoke's three tones (see `vapour`) each pixel takes, rows from the bottom, or -1 where it's clear:
    /// with the Sun on the left, and on the right. Worked out once, so a repaint only colours them.
    let shapes: [[Int]]

    /// A cloud from its field of density: solid from its foot to its top in every column, with no holes. The rim
    /// is where it is much thinner two pixels up toward the Sun and the shade where it is much thinner two down and
    /// away, as the smoke's are, and the shade runs along the bottom fifth of it too, deeper under a tall heap.
    init(width: Int, height: Int, density: [Float], x: Float, speed: Float) {
        (self.width, self.height, self.x, self.speed) = (width, height, x, speed)
        let cloudy = (0..<width).map { x in (0..<height).filter { density[$0 * width + x] >= 0.14 } }
        let (feet, tops) = (cloudy.map { $0.first ?? height }, cloudy.map { $0.last ?? -1 })
        shapes = [-1, 1].map { side in
            var pick = [Int](repeating: -1, count: width * height)
            for y in 0..<height {
                for x in 0..<width where y >= feet[x] && y <= tops[x] {
                    let d = density[y * width + x]
                    let (tx, ax) = (min(max(x + 2 * side, 0), width - 1), min(max(x - 2 * side, 0), width - 1))
                    let toward = y + 2 < height ? density[(y + 2) * width + tx] : 0, away = y >= 2 ? density[(y - 2) * width + ax] : 0
                    let shade = 5 * (y - feet[x]) < tops[x] - feet[x] || 1 + d > 1.3 * (1 + away)
                    pick[y * width + x] = 1 + d > 1.22 * (1 + toward) ? 0 : shade ? 2 : 1
                }
            }
            // No lone pixels of rim or shade, which read as specks on something this still.
            for y in 1..<max(1, height - 1) {
                for x in 1..<max(1, width - 1) where pick[y * width + x] != 1 && pick[y * width + x] >= 0 {
                    let t = pick[y * width + x]
                    if ![pick[y * width + x - 1], pick[y * width + x + 1], pick[(y - 1) * width + x], pick[(y + 1) * width + x]].contains(t) { pick[y * width + x] = 1 }
                }
            }
            return pick
        }
    }

    /// The cloud in the light of the moment.
    func texture(_ light: (tones: [RGB], sunlit: [RGB], twilight: Float, shadow: Float, side: Int)) -> SKTexture {
        var px = Pixels(width, height)
        let (pick, foot) = (shapes[light.side > 0 ? 1 : 0], Float(node.position.y))
        for y in 0..<height {
            // In flat steps through the Earth's shadow, as a still thing in pixel art is, where moving smoke can be smooth.
            let up = (light.twilight * smoothstep(light.shadow - 14, light.shadow + 14, foot + Float(y)) * 4).rounded() / 4
            let tones = (0..<3).map { mix(light.tones[$0], light.sunlit[$0], up) }
            for x in 0..<width where pick[y * width + x] >= 0 { px.plot(x, y, tones[pick[y * width + x]]) }
        }
        return px.texture()
    }
}

// The Spaceport's rockets, drawn standing, from the nose down: white paint on the lit side (l), the face (w) and
// the shaded side (s), black (K) and engine bells (n). About a metre and a half to the pixel, and half as slender
// as the real ones, which would be two pixels wide. The other rockets add a tank's orange foam (p, q, r for its lit
// side, face and shaded side), bare metal (x, y, z), a cream (c, d, e), red (R), grey (g) and blue (B). `bytes` turns the
// letters into the numbers of `rocketPaint`'s paints, and anything else into 255, for nothing.
private func tall(_ parts: [(String, Int)]) -> [String] { parts.flatMap { Array(repeating: $0.0, count: $0.1) } }
private func bytes(_ rows: [String]) -> [[UInt8]] { rows.map { $0.utf8.map { UInt8(Array("lwsKnpqrxyzRgcdeB".utf8).firstIndex(of: $0) ?? 255) } } }
private let falconRows = tall([("..w..", 1), (".lws.", 2), ("lwwss", 7), (".lws.", 5), (".KKK.", 3), (".lws.", 21), (".KwK.", 5), (".KKK.", 2)])
private let falconArt = bytes(falconRows)
private let dragonArt = bytes(tall([("..w..", 1), (".lws.", 2), (".lKs.", 3)]) + falconRows[10...])
/// A Falcon Heavy: the same rocket between two more first stages under nose cones (`heavySide`, one of those by
/// itself, as it falls away in the climb).
private let heavySide = [".w.", ".w.", "lws", "lws"] + falconRows[18...].map { String($0.dropFirst().prefix(3)) }
private let heavyArt = bytes(falconRows.enumerated().map { i, row in
    let j = i - (falconRows.count - heavySide.count), core = j >= 0 ? heavySide[j] : "..."
    return row.first == "." ? core + row.dropFirst().prefix(3) + core : core.prefix(2) + row + core.dropFirst()
})
/// A booster by itself, coming home: its grid fins out, and its legs still folded or down.
private let fallingArt: [[UInt8]] = {
    var rows = falconRows[15...].map { "..." + $0 + "..." }
    rows[1] = "...KKKKK..."
    return bytes(rows)
}()
private let landedArt: [[UInt8]] = fallingArt.dropLast(6) + bytes(["....KwK....", "....KwK....", "...KlwsK...", "..K.lws.K..", ".K..KKK..K.", "K...n.n...K"])

// The rockets that fly once. They are to the Falcon's scale, but for the three small ones from the 1960s, which are
// drawn a fifth to a third taller than true (a Mercury-Redstone was 25 m, which would be 17 rows) and as wide as a
// Falcon, or they would be a line.
/// Mercury-Redstone: a black capsule under its red escape tower, on a white rocket with fins.
private let redstoneArt = bytes(tall([("..R..", 3), ("..K..", 1), (".KKK.", 2), (".lKs.", 1), (".KwK.", 1), (".lws.", 11), ("KlwsK", 2), (".KnK.", 1)]))
/// Mercury-Atlas: the same capsule on a steel balloon of a rocket, frosted white over its liquid oxygen, flared at the foot.
private let atlasArt = bytes(tall([("..R..", 3), ("..K..", 1), (".KKK.", 2), (".lws.", 7), (".xyz.", 7), ("xxyzz", 3), (".nKn.", 1)]))
/// Gemini-Titan II: a black capsule and its white adapter on two bare metal stages.
private let titanArt = bytes(tall([("..K..", 1), (".KKK.", 2), (".lws.", 3), (".xyz.", 6), (".KKK.", 1), (".xyz.", 12), (".n.n.", 1)]))
/// Ariane 5: a cream core under a long white fairing, between two white boosters.
private let arianeRows = tall([("...ww...", 1), ("..lwws..", 10), ("..gggg..", 1), ("..cdde..", 3), ("l.cdde.s", 1), ("lscddels", 18), ("nn.nn.nn", 1)])
/// A rocket drawn with strap-on boosters down its outer `wide` columns, as `shed` needs it once they have fallen
/// away: its core alone, and one booster as it stands in the stack, with how many fall away.
private func strapOns(_ rows: [String], wide: Int, count: Int = 2) -> (core: [[UInt8]], booster: [[UInt8]], count: Int) {
    let blank = String(repeating: ".", count: wide)
    let booster = rows.map { String($0.prefix(wide)) }.drop { $0 == blank }
    return (bytes(rows.map { blank + $0.dropFirst(wide).dropLast(wide) + blank }), bytes(Array(booster)), count)
}
/// Starship's booster by itself, as it comes back: bare steel under its grid fins and the dark ring the ship stood on.
private let superHeavyRows = tall([(".gKgKgK.", 2), ("gxyyyyzg", 1), (".xyyyyz.", 44), (".nnnnnn.", 1)])
private let superHeavyArt = bytes(superHeavyRows)
/// Starship: that booster under the ship, steel on one side and black tiles on the other, with its four flaps.
private let shipRows = tall([("...xK...", 1), ("..xyKK..", 2), (".xyyKKK.", 1), ("xxyyKKKK", 5), (".xyyKKK.", 15), ("xxyyKKKK", 8), (".xyyKKK.", 1)])
private let shipArt = bytes(shipRows)
private let starshipArt = bytes(shipRows + superHeavyRows)
/// Soyuz: a white fairing under its escape tower, a grey third stage, the core's orange band, and four tapered
/// boosters that make a skirt of its foot. (The colours are from memory of the older ones.)
private let soyuzRows = tall([("...w...", 3), ("..lws..", 6), ("..xyz..", 5), ("..g.g..", 1), ("..pqr..", 5), (".xxyzz.", 4), ("xxxyzzz", 8), ("n.nnn.n", 1)])
/// Long March 5: a white core with blue bands, between boosters with slanted noses.
private let longMarchRows = tall([("...ww...", 1), ("..lwws..", 9), ("..BBBB..", 1), ("..lwws..", 7), ("l.lwws.s", 1), ("lslwwsls", 8), ("BBlwwsBB", 1),
                                  ("lslwwsls", 8), ("nn.nn.nn", 1)])
/// H3: an orange core under a long white fairing, with two short white boosters at its foot.
private let h3Rows = tall([("...ww...", 1), ("..lwws..", 10), ("..gggg..", 1), ("..pqqr..", 18), ("l.pqqr.s", 1), ("lspqqrls", 9), ("nn.nn.nn", 1)])
/// LVM3: a white core with a dark upper stage under a bulbous fairing, between two big white boosters.
private let lvm3Rows = tall([("...ww...", 1), ("..lwws..", 6), ("..KKKK..", 3), ("..lwws..", 3), ("l.lwws.s", 1), ("lslwwsls", 14), ("nn.nn.nn", 1)])
/// Vulcan: a white core under a white fairing, a blue band at the fairing's foot and a red one for the lettering down
/// its side, between white solid boosters: four, in a cross, as the VC4 flies.
private let vulcanRows = tall([("...ww...", 1), ("..lwws..", 11), ("..BBBB..", 1), ("..lwws..", 4), ("..RRRR..", 1), ("..lwws..", 6), ("l.lwws.s", 1), ("lslwwsls", 14), ("nn.nn.nn", 1)])
/// New Glenn: white tanks under a white fairing, the interstage and the engine module in their brown thermal coat,
/// black fins at the top of the booster and black strakes at its foot. The booster is everything from the fins down.
private let newGlennRows = tall([("...w...", 1), ("..lws..", 2), (".lwwss.", 13), (".lwwss.", 11), (".pqqrr.", 2), ("KlwwssK", 3), (".lwwss.", 25), ("KlwwssK", 4), (".pqqrr.", 3), ("nn.n.nn", 1)])
/// A New Glenn's booster by itself, coming home, and down on its legs.
private let glennFallingArt = bytes(newGlennRows[29...].map { ".." + $0 + ".." })
private let glennLandedArt: [[UInt8]] = glennFallingArt.dropLast(6) + bytes(["..KlwwssK..", "..KlwwssK..", ".K.pqqrr.K.", ".K.pqqrr.K.", "K..pqqrr..K", "K..nn.nn..K"])
/// Electron: all black carbon fibre, drawn half as tall again as true (18 m would be 12 rows) and as wide as a Falcon,
/// with a white band for the lettering on its side.
private let electronArt = bytes(tall([("..K..", 1), (".KKK.", 3), (".KwK.", 1), (".KKK.", 11), (".n.n.", 1)]))
/// Ariane 6: a white core under a long white fairing with a black band, between white solid boosters: four, in a
/// cross, as the Ariane 64 flies.
private let ariane6Rows = tall([("...ww...", 1), ("..lwws..", 13), ("..KKKK..", 1), ("..lwws..", 16), ("l.lwws.s", 1), ("lslwwsls", 8), ("nn.nn.nn", 1)])
/// Saturn V: three stages stepping in to the spacecraft and its escape tower, white with black roll marks.
private let saturnArt = bytes(tall([
    ("....w....", 4), ("....g....", 2), ("....w....", 1), ("...lws...", 1), ("...xyz...", 4), ("...lws...", 2), ("..lwwss..", 3),
    ("..KKKKK..", 1), ("..lwwss..", 10), ("..KKKKK..", 1), (".lwwwwss.", 16), (".KKKKKKK.", 2),
    (".lwwwKKK.", 4), (".lwwwwss.", 7), (".KKKwwss.", 3), (".lwwwwss.", 6), (".lwwwKKK.", 3), ("KlwwwwssK", 2), ("..nn.nn..", 1),
]))
/// SLS: an orange core between two white boosters, with the spacecraft and its escape tower on top.
private let slsRows = tall([(".....w.....", 5), ("....lws....", 7), ("....pqr....", 2), ("...pqqrr...", 13), (".w.pqqrr.w.", 2), ("lwspqqrrlws", 33),
                            ("lwspnnnrlws", 1), (".n..n.n..n.", 1)])
/// The Space Shuttle, side on (`shuttleStack`): the orbiter with its black belly against the orange tank, its
/// tail fin out to the left, and a white booster in front of the tank.
private let orbiterRows = ["....KK.", "...wwK.", "...KwwK"] + Array(repeating: "...lwwK", count: 13)
    + ["..wlwwK", ".wwlwwK", ".wwlwwK", "wwKlwwK", "wKKlwwK", ".K.lwwK", "...KnnK", "....nn."]
/// The orbiter by itself, turned the other way: laid on its belly it then flies nose to the left with its fin up.
private let orbiterArt = bytes(orbiterRows.map { String($0.reversed()) })
/// The rest of the stack: the external tank (31 rows, 6 wide) and one solid booster (30 rows, 3 wide).
private let tankArt = bytes(["..qq..", ".pqqr."] + Array(repeating: "pqqqqr", count: 29))
private let shuttleBoosterArt = bytes(tall([(".w.", 1), ("lws", 28), (".n.", 1)]))
/// The Shuttle's stack, 37 rows by 20 columns with the tank's axis up the middle, rolled `roll` radians about
/// that axis: the orbiter swings from the tank's left round behind it to its right, mirrored, and its two boosters,
/// one in front of the tank and one hidden behind it, swing out to its sides and back. Each part's columns land
/// where its cross-section turns to (the orbiter's lie along a radius, a booster is round so only its middle moves),
/// laid down farthest first so the near parts cover the far. Without `boosters` once they have fallen away.
private func shuttleStack(roll: Float, boosters: Bool = true) -> [[UInt8]] {
    var rows = Array(repeating: Array(repeating: UInt8(255), count: 20), count: 37)
    let axis: Float = 10, (c, s) = (cos(roll), sin(roll))
    var parts: [(art: [[UInt8]], top: Int, depth: Float, column: (Int) -> Float)] = [
        (bytes(orbiterRows), 10, -5 * s, { axis - (axis - Float($0) - 0.5) * c }),
        (tankArt, 0, 0, { Float($0) + 7.5 }),
    ]
    if boosters {
        parts.append((shuttleBoosterArt, 7, 3.5 * c, { axis - 3.5 * s + Float($0) - 1 }))
        parts.append((shuttleBoosterArt, 7, -3.5 * c, { axis + 3.5 * s + Float($0) - 1 }))
    }
    for part in parts.sorted(by: { $0.depth < $1.depth }) {
        for (r, row) in part.art.enumerated() {
            for (i, byte) in row.enumerated() where byte != 255 {
                let x = Int(part.column(i).rounded(.down))
                if x >= 0, x < 20 { rows[part.top + r][x] = byte }
            }
        }
    }
    return rows
}

/// The countdown board's figures and letters, three pixels by five, as rows of bits from the top.
private let figures: [Character: [UInt8]] = [
    "0": [7, 5, 5, 5, 7], "1": [2, 6, 2, 2, 7], "2": [7, 1, 7, 4, 7], "3": [7, 1, 7, 1, 7], "4": [5, 5, 7, 1, 1], "5": [7, 4, 7, 1, 7],
    "6": [7, 4, 7, 5, 7], "7": [7, 1, 1, 1, 1], "8": [7, 5, 7, 5, 7], "9": [7, 5, 7, 1, 7], "T": [7, 2, 2, 2, 2], "-": [0, 0, 7, 0, 0],
    "+": [0, 2, 7, 2, 0], ":": [0, 2, 0, 2, 0],
    "A": [2, 5, 7, 5, 5], "C": [3, 4, 4, 4, 3], "D": [6, 5, 5, 5, 6], "E": [7, 4, 6, 4, 7], "F": [7, 4, 6, 4, 4], "H": [5, 5, 7, 5, 5],
    "I": [7, 2, 2, 2, 7], "L": [4, 4, 4, 4, 7], "N": [6, 5, 5, 5, 5], "O": [7, 5, 5, 5, 7], "R": [6, 5, 6, 5, 5], "S": [3, 4, 2, 1, 6],
    "U": [5, 5, 5, 5, 7], "V": [5, 5, 5, 5, 2], "Y": [5, 5, 2, 2, 2], "Z": [7, 1, 2, 4, 7], "M": [5, 7, 7, 5, 5], "P": [6, 5, 6, 4, 4], "G": [3, 4, 5, 5, 7], "B": [6, 5, 6, 5, 6],
    "K": [5, 5, 6, 5, 5], // for the neon signs' BOOKS
]

// The people on the Spaceport's bank, in silhouette, and the crown of its palm.
private let person = [".##.", ".##.", "####", "####", ".##.", ".##.", ".#.#", ".#.#"]
private let pointing = [".##..#", ".##.#.", "####..", "###...", ".##...", ".##...", ".#.#..", ".#.#.."]
private let child = ["##", "##", "##", "##", "##"]
/// Someone cheering, both arms up.
private let cheering = ["#....#", "#.##.#", "#.##.#", "######", "..##..", "..##..", "..##..", "..#.#.", "..#.#."]
/// A pelican, its head a little ahead of its middle, in white for its colour to be set: gliding with its wingtips
/// low, wings up and wings down, each with its reflection in the lagoon two rows under it, a third as strong.
@MainActor private let pelicanLooks: [SKTexture] = [["....##..", "########", "#......#"], ["#......#", ".#.##.#.", "..####.."],
                                                    ["..####..", ".#....#.", "#......#"]].map { rows in
    var px = Pixels(8, 8)
    for (y, row) in rows.enumerated() {
        for (x, c) in row.enumerated() where c == "#" {
            px.plot(x, 7 - y, .one)
            px.plot(x, y, .one, 0.3)
        }
    }
    return px.texture()
}
private let palm = [
    "......#...#.......",
    "...##..#.#..###...",
    "..#..#.###.#...#..",
    ".#..########....#.",
    "#..#.######.##...#",
    "#.#..######...#..#",
    "..#.#.####.#...#..",
    ".#..#..##...#..#..",
    ".#.....##....#....",
    ".......##.........",
]

private let sedan = [
    "....######......",
    "...#ww#wwww#....",
    "..#www#wwwww#...",
    "BBBBBBBBBBBBBBBh",
    "tBBBBBBBBBBBBBBB",
    "ddooodddddooodd.",
    "..ooo.....ooo...",
]

// More cars than the sedan, nose to the right like it, and an even number of pixels long so they sit on whole
// pixels about their middle.
private let hatchback = [
    "..######......",
    ".#www#www#....",
    "#wwww#wwww#...",
    "BBBBBBBBBBBBBh",
    "tBBBBBBBBBBBBB",
    "dooodddddoood.",
    ".ooo.....ooo..",
]

private let van = [
    "BBBBBBBBBBBBBB....",
    "BBBBBBBBBBBBBB#w..",
    "BBBBBBBBBBBBBB#ww.",
    "BBBBBBBBBBBBBB#www",
    "BBBBBBBBBBBBBBBBBh",
    "tBBBBBBBBBBBBBBBBB",
    "ddoooddddddddooodd",
    "..ooo........ooo..",
]

private let pickup = [
    ".........#####....",
    ".........#ww#ww#..",
    "B.......B#ww#www#.",
    "BBBBBBBBBBBBBBBBBh",
    "tBBBBBBBBBBBBBBBBB",
    "ddoooddddddddooodd",
    "..ooo........ooo..",
]

// The Waterfront's walkers, facing right: a head (s) a step ahead of a shirt (c) over trousers (p), one foot
// forward then the other; and the colours they come in.
private let steps = [[".s", "cc", "cc", "cc", "pp", "pp", "p."], [".s", "cc", "cc", "cc", "pp", "pp", ".p"]]
private let skins = [rgb(236, 196, 164), rgb(198, 146, 108), rgb(142, 98, 70), rgb(96, 64, 48)]
private let shirts = [rgb(196, 64, 56), rgb(58, 104, 178), rgb(230, 226, 214), rgb(232, 176, 52), rgb(64, 132, 90), rgb(40, 40, 48), rgb(214, 118, 150)]
private let trousers = [rgb(44, 52, 78), rgb(30, 30, 36), rgb(108, 108, 112), rgb(150, 128, 92)]

private let freighter = [
    "....l.........................",
    "...WWWW.......................",
    "...wWwW.......................",
    "...WWWW..aaaa.bbbb.dddd.aaaa..",
    "...wWwW..aaaa.bbbb.dddd.aaaa..",
    "HHHHHHHHHHHHHHHHHHHHHHHHHHHHHH",
    ".HHHHHHHHHHHHHHHHHHHHHHHHHHHH.",
    "..rrrrrrrrrrrrrrrrrrrrrrrrrr..",
]

// The Waterfront's ferry: a deck house (W) with windows (w) under a wheelhouse, a funnel (f) and a mast.
private let ferry = [
    "....................l.......................",
    "................ff..m.......................",
    "............WWWWffWWWWWWWWWWWW..............",
    "............WwWwffwWwWwWwWwWwW..............",
    "......cccccccccccccccccccccccccccccccc......",
    "......WwwWwwWwwWwwWwwWwwWwwWwwWwwWwwWW......",
    "......WwwWwwWwwWwwWwwWwwWwwWwwWwwWwwWW......",
    "hhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhhh",
    ".HHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH.",
    "..HHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHHH..",
    "...rrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrrr...",
]

private let fishingBoat = [
    "....m.......",
    "....m.......",
    "...ccc......",
    "...cwc......",
    "hhhhhhhhhhhh",
    ".HHHHHHHHHH.",
    "..HHHHHHHH..",
]

private let sailboat = [
    "....m.....",
    "....ms....",
    "....mss...",
    "....msss..",
    "....m.....",
    "hhhhhhhhhh",
    ".HHHHHHHH.",
]

private let bus = [
    ".BBBBBBBBBBBBBBBBBBBBBBBB.",
    "BBBBBBBBBBBBBBBBBBBBBBBBBB",
    "BWWWBWWWBWWWBWWWBWWWBwwwwB",
    "BWWWBWWWBWWWBWWWBWWWBwwwwB",
    "BBBBBBBBBBBBBBBBBBBBBBBBBB",
    "BBBBBBBBBBBBBBBBBBBBBBBBBh",
    "tBBBBBBBBBBBBBBBBBBBBBBBBB",
    "dddddddddddddddddddddddddd",
    "ddoooddddddddddddddooodddd",
    "..ooo..............ooo....",
]

// The Airport's aircraft, nose to the right. T is the fin and c the stripe along the side, both in the airline's
// colour; w the cabin's windows and k the flight deck's; S and s the wing; e an engine; l and o legs and wheels.
private let airliner = [
    ".TTT......................................",
    ".TTTT.....................................",
    ".TTTTT....................................",
    "..TTTTT...................................",
    "..TTTTTT..................................",
    "...TTTTTT.................................",
    "...TTTTTTTT...............................",
    "WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW......",
    "hhhhhWWwWwwwwwwwwwWwwwwwwwwWwwwwwwWWkkW...",
    "..WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW.",
    ".....ccccccccSSSSSSSSSccccccccccccccccccc.",
    ".........ggggggggsssssssssgggggggggggg....",
    "..................ll..eeeeeE.......l......",
    ".................ooo...............o......",
]

private let turboprop = [
    "hhhhh.........................",
    "..TT..........................",
    "..TTT.........................",
    "...TTT......SSSSSSSSS.........",
    "...TTTT......eeeeeeeEp........",
    "WWWWWWWWWWWWWWWWWWWWWpWWW.....",
    ".WWWwwwwwwwwwwwwwwwwwpwwWkkW..",
    "...WWWWWWWWWWWWWWWWWWpWWWWWWW.",
    ".....cccccccccccccccccccccccc.",
    ".......ggggggggggggggpggggg...",
    ".............oo..........o....",
]

private let widebody = [
    "..TTT.......................................................",
    "..TTTT......................................................",
    "..TTTTT.....................................................",
    "...TTTTT....................................................",
    "...TTTTTT...................................................",
    "....TTTTTT..................................................",
    "....TTTTTTT.................................................",
    "....TTTTTTTT................................................",
    ".....TTTTTTTTT..............................................",
    ".WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW.......",
    "WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW.....",
    "hhhhhhhhWwwWwwwwwwwwwwWwwwwwwwwwwwwwWwwwwwwwwwwwwWwwwwWkkkW.",
    "...WWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",
    ".....WWWWWWWWWWWWWWSSSSSSSSSSSSWWWWWWWWWWWWWWWWWWWWWWWWWWWWW",
    "........ccccccccccccccSSSSSSSSSSSScccccccccccccccccccccccc..",
    "............ggggggggggggggsssssssssssgggggggggggggggggg.....",
    "........................ll.....eeeeeeeE............l........",
    ".......................oooo....eeeeeeeE............o........",
    ".......................oooo.................................",
]

// MARK: - Pixel canvas

typealias RGB = SIMD3<Float>

// Private, and repeated in PixelWindowSeat.swift: Fireflies has an `rgb` of CGFloats that makes a CGColor, and a call with
// whole numbers anywhere else (`rgb(1, 1, 1)`) would quietly pick this one instead if it could see it.
private func rgb(_ r: Int, _ g: Int, _ b: Int) -> RGB { RGB(Float(r), Float(g), Float(b)) / 255 }
func mix(_ a: RGB, _ b: RGB, _ t: Float) -> RGB { a + (b - a) * min(max(t, 0), 1) }
func mix(_ a: Float, _ b: Float, _ t: Float) -> Float { a + (b - a) * min(max(t, 0), 1) }
func smoothstep(_ edge0: Float, _ edge1: Float, _ x: Float) -> Float {
    let t = min(max((x - edge0) / (edge1 - edge0), 0), 1)
    return t * t * (3 - 2 * t)
}

/// 4×4 ordered-dither threshold in 0..<1, for banded pixel-art gradients.
func bayer(_ x: Int, _ y: Int) -> Float {
    let matrix: [Float] = [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
    return (matrix[(y & 3) * 4 + (x & 3)] + 0.5) / 16
}

/// Pixel art from rows of characters, top row first; characters missing from `palette` are transparent.
private func picture(_ rows: [String], _ palette: [Character: RGB]) -> Pixels {
    var px = Pixels(rows[0].count, rows.count)
    for (r, row) in rows.enumerated() {
        for (x, ch) in row.enumerated() { if let c = palette[ch] { px.plot(x, rows.count - 1 - r, c) } }
    }
    return px
}

private func art(_ rows: [String], _ palette: [Character: RGB]) -> SKTexture { picture(rows, palette).texture() }

/// A small straight-alpha RGBA canvas, origin bottom-left like SpriteKit, that becomes a nearest-filtered texture.
/// `floor` is the row its bottom row stands for, where it is a band of a bigger canvas painted by that canvas's rows
/// (the Long Bridge's): `plot`, `fill` and `alpha` count from there.
struct Pixels {
    let w: Int, h: Int, floor: Int
    private var rgba: [SIMD4<Float>]

    init(_ w: Int, _ h: Int, floor: Int = 0) {
        (self.w, self.h, self.floor) = (w, h, floor)
        rgba = Array(repeating: .zero, count: w * h)
    }

    mutating func plot(_ x: Int, _ y: Int, _ c: RGB, _ a: Float = 1) {
        let y = y - floor
        guard x >= 0, y >= 0, x < w, y < h, a > 0 else { return }
        let i = y * w + x, below = rgba[i]
        let alpha = a + below.w * (1 - a)
        let colour = (c * a + RGB(below.x, below.y, below.z) * below.w * (1 - a)) / alpha
        rgba[i] = SIMD4(colour, alpha)
    }

    mutating func fill(_ x: Int, _ y: Int, _ width: Int, _ height: Int, _ c: RGB, _ a: Float = 1) {
        for yy in y..<y + max(height, 0) { for xx in x..<x + max(width, 0) { plot(xx, yy, c, a) } } // plot clips
    }

    /// How solid the pixel at (`x`, `y`) is: 0 where nothing is painted, and off the canvas.
    func alpha(_ x: Int, _ y: Int) -> Float { x >= 0 && y >= floor && x < w && y - floor < h ? rgba[(y - floor) * w + x].w : 0 }

    /// Light of this colour falling on whatever is painted here (a neon sign's): it brightens the paint by its own
    /// colour, does nothing where the sky shows, and leaves a window with its lamp on its own colour.
    mutating func light(_ x: Int, _ y: Int, _ c: RGB) {
        guard x >= 0, y >= 0, x < w, y < h, rgba[y * w + x].w > 0 else { return }
        let p = rgba[y * w + x], paint = RGB(p.x, p.y, p.z), dim = 1 - smoothstep(0.25, 0.6, paint.max())
        rgba[y * w + x] = SIMD4(pointwiseMin(paint + pointwiseMin(paint, RGB(repeating: 0.3)) * c * dim, .one), p.w)
    }

    /// Paints another canvas onto this one with its bottom left at (`x`, `y`), mirrored left to right if `flipped`.
    mutating func draw(_ other: Pixels, x: Int, y: Int, flipped: Bool = false) {
        for j in 0..<other.h {
            for i in 0..<other.w {
                let p = other.rgba[j * other.w + i]
                plot(x + (flipped ? other.w - 1 - i : i), y + j, RGB(p.x, p.y, p.z), p.w)
            }
        }
    }

    /// Premultiplied RGBA bytes, rows from the top as an image has them, or from the bottom as a mutable texture does.
    func bytes(topDown: Bool) -> [UInt8] {
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        for y in 0..<h {
            for x in 0..<w {
                let p = rgba[y * w + x], o = ((topDown ? h - 1 - y : y) * w + x) * 4
                let premultiplied = pointwiseMin(SIMD3(p.x, p.y, p.z), .one) * p.w * 255
                (bytes[o], bytes[o + 1], bytes[o + 2], bytes[o + 3]) = (UInt8(premultiplied.x), UInt8(premultiplied.y), UInt8(premultiplied.z), UInt8(p.w * 255))
            }
        }
        return bytes
    }

    func texture() -> SKTexture {
        let bytes = bytes(topDown: true)
        let image = CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4,
                            space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                            provider: CGDataProvider(data: Data(bytes) as CFData)!,
                            decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
        let texture = SKTexture(cgImage: image)
        texture.filteringMode = .nearest
        return texture
    }
}

/// What the weather needs of the canvas: to read a pixel, to fade one picture toward another, and to find what has
/// been painted since a copy was taken.
extension Pixels {
    /// The pixel at (`x`, `y`), or the nearest one inside.
    subscript(x: Int, y: Int) -> SIMD4<Float> { rgba[min(max(y - floor, 0), h - 1) * w + min(max(x, 0), w - 1)] }

    /// Fades every pixel toward the same pixel of `other`, a canvas of the same size.
    mutating func fade(toward other: Pixels, _ amount: Float) {
        for i in rgba.indices { rgba[i] += (other.rgba[i] - rgba[i]) * amount }
    }

    /// Fades everything painted so far toward the sky behind it, by `amount` at each pixel: fog.
    mutating func veil(toward sky: Pixels, _ amount: (Int, Int) -> Float) {
        for y in 0..<h {
            for x in 0..<w where rgba[y * w + x].w > 0 {
                let i = y * w + x, p = rgba[i], s = sky.rgba[i]
                rgba[i] = SIMD4(mix(RGB(p.x, p.y, p.z), RGB(s.x, s.y, s.z), amount(x, y)), p.w)
            }
        }
    }

    /// Changes the colour of every painted pixel in these rows to what `colour` makes of it, given its column, row and colour.
    mutating func retouch(_ rows: Range<Int>, _ colour: (Int, Int, RGB) -> RGB) {
        for y in rows.clamped(to: floor..<floor + h) {
            for x in 0..<w where rgba[(y - floor) * w + x].w > 0 {
                let i = (y - floor) * w + x, p = rgba[i]
                rgba[i] = SIMD4(colour(x, y, RGB(p.x, p.y, p.z)), p.w)
            }
        }
    }

    /// What is painted in these columns and rows, which have to be on the canvas, to tell later what has been
    /// painted over it (`settle`).
    func patch(_ columns: Range<Int>, _ rows: Range<Int>) -> [SIMD4<Float>] {
        rows.flatMap { y in rgba[(y - floor) * w + columns.lowerBound..<(y - floor) * w + columns.upperBound] }
    }

    /// Snow, lying on whatever has been painted in these columns and rows since `before` was copied from them
    /// (`patch`). It lies on the topmost pixel of that in each column, where it is more than a wire or a mast (two
    /// pixels deep, with a neighbour beside it), and in the rows `all` on every pixel of it under that, or only on
    /// those of the colour `only`.
    mutating func settle(_ snow: RGB, _ amount: Float, _ columns: Range<Int>, _ rows: Range<Int>, since before: [SIMD4<Float>],
                         all: Range<Int>? = nil, only: SIMD4<Float>? = nil) {
        guard !columns.isEmpty, !rows.isEmpty else { return }
        func painted(_ x: Int, _ y: Int) -> Bool {
            columns.contains(x) && rows.contains(y) && rgba[(y - floor) * w + x] != before[(y - rows.lowerBound) * columns.count + x - columns.lowerBound]
        }
        for x in columns {
            guard let top = rows.reversed().first(where: { painted(x, $0) }) else { continue }
            for y in (all ?? 0..<0).clamped(to: rows) where y < top && painted(x, y) && (only == nil || rgba[(y - floor) * w + x] == only) { plot(x, y, snow, amount) }
            if painted(x, top - 1), painted(x - 1, top) || painted(x + 1, top) { plot(x, top, snow, amount) }
        }
    }
}

/// A canvas of premultiplied bytes with its rows from the bottom, as a mutable texture takes them. The Spaceport
/// paints its moving things into one many times a second, which `Pixels`' floats would make slow. `floor` is the
/// canvas row its bottom row stands for, and nothing is painted outside the columns of `clip`.
private struct Bytes {
    let w: Int, h: Int, floor: Int
    var rgba: [UInt8]
    var clip: Range<Int>

    init(_ w: Int, _ h: Int, floor: Int) {
        (self.w, self.h, self.floor, clip) = (w, h, floor, 0..<w)
        rgba = Array(repeating: 0, count: w * h * 4)
    }

    mutating func plot(_ x: Int, _ y: Int, _ c: RGB, _ a: Float = 1) {
        let row = y - floor
        // Past the left edge too, whatever the clip: on a portrait display the hangar's clip starts below 0, and the
        // roll-out's strongback wrapped round onto the right edge of the row below.
        guard x >= max(clip.lowerBound, 0), x < min(clip.upperBound, w), row >= 0, row < h, a > 0 else { return }
        let i = (row * w + x) * 4, keep = 1 - a, k = a * 255
        rgba[i] = UInt8(min(max(c.x, 0), 1) * k + Float(rgba[i]) * keep)
        rgba[i + 1] = UInt8(min(max(c.y, 0), 1) * k + Float(rgba[i + 1]) * keep)
        rgba[i + 2] = UInt8(min(max(c.z, 0), 1) * k + Float(rgba[i + 2]) * keep)
        rgba[i + 3] = UInt8(k + Float(rgba[i + 3]) * keep)
    }

    mutating func fill(_ x: Int, _ y: Int, _ width: Int, _ height: Int, _ c: RGB, _ a: Float = 1) {
        for yy in y..<y + max(height, 0) { for xx in x..<x + max(width, 0) { plot(xx, yy, c, a) } }
    }

    /// A line one pixel wide, or dotted: only every so many of its pixels.
    mutating func line(_ x0: Int, _ y0: Int, _ x1: Int, _ y1: Int, _ c: RGB, _ a: Float = 1, every: Int = 1) {
        let n = max(abs(x1 - x0), abs(y1 - y0), 1)
        for i in stride(from: 0, through: n, by: every) {
            let t = Float(i) / Float(n)
            plot(x0 + Int((Float(x1 - x0) * t).rounded()), y0 + Int((Float(y1 - y0) * t).rounded()), c, a)
        }
    }
}

/// Seeded random numbers (SplitMix64), so the skyline comes out the same on every redraw and every display.
struct SeededRandom: RandomNumberGenerator {
    var state: UInt64

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}
