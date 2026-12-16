import SpriteKit

@MainActor func spaceTour(size: CGSize) -> SKScene { PhotoTour(size: size) }

/// A set of Space Tour's photos: its views from `<prefix>-photos.tsv`, its facts from `<prefix>-facts.tsv`, and what
/// the tour has shown of them under `<prefix>.…`. The Solar System's are worlds; deep space's are nebulae, galaxies and
/// the rest. The settings are the tour's, shared by both, and keep Solar System Tour's `solar.` keys.
struct Tour: Sendable {
    /// One view, a row of the photos table. `body` is what the tour moves between (a world, a nebula) and `group` what
    /// Show holds it on (the same world; a kind of object). A `disc` is a whole world on black, shown whole and never
    /// larger than its pixels allow; a `closeup` always fills the screen; a `surface` view is a close-up from the ground,
    /// which a switch can leave out; `live` is `TheSun` or `TheMoon`. `focus` is where the zoom heads, as fractions of
    /// the photo's width and height from its top left; `zoom` is how far, or 0 for the Zoom setting. `pixels` is the
    /// photo's width and height as the table has them, to choose by before it is opened (zero for a live view).
    struct View: Sendable {
        enum Kind: String, Sendable { case disc, closeup, surface, live }
        let file: String, body: String, group: String, caption: String, kind: Kind
        let focus: SIMD2<Double>, zoom: Double
        var pixels = SIMD2<Double>()
    }

    static let solarSystem = Tour(prefix: "solar", show: "solar.body")
    static let deepSpace = Tour(prefix: "deep", show: "deep.show")
    /// The set a view is from.
    static func of(_ view: View) -> Tour { view.file.hasPrefix("deep-") ? deepSpace : solarSystem }

    let prefix: String
    let views: [View]
    /// What the tour moves between, and what Show can hold it on, in the table's order.
    let bodies: [String], groups: [String]
    let facts: [String: [String]]
    /// The group the tour is held on, by name, while Photos of is at one of the two sets; empty tours them all.
    let showKey: String
    var held: String { [1, 2].contains(Tour.which.value) ? UserDefaults.standard.string(forKey: showKey) ?? "" : "" }

    /// Which photos: both sets, or one, each with a grid under it to hold the tour on one of its groups, or some of
    /// the Solar System's worlds (`shortcuts`).
    static let which = Knob(key: "solar.tour", label: "Photos of", range: 0...Double(2 + shortcuts.count), standard: 0, section: "Show",
                            format: .choice(["Everything", "The Solar System", "Deep space"] + shortcuts.map(\.name)))
    /// Photos of's picks after the sets, each the worlds of the Solar System it keeps the tour to: the two with a live
    /// view, a pick away rather than a tile among 48, and the two families the grid's one world at a time can't say.
    /// A test keeps every name a world of the table, and every moon the table gains among the moons.
    static let shortcuts: [(name: String, bodies: [String])] = [
        ("The planets", ["Mercury", "Venus", "Earth", "Mars", "Jupiter", "Saturn", "Uranus", "Neptune"]),
        ("The Sun", ["The Sun"]),
        ("The Moon", ["The Moon"]),
        ("All the moons", ["The Moon", "Phobos", "Io", "Europa", "Ganymede", "Callisto", "Pan", "Daphnis", "Atlas", "Mimas", "Enceladus",
                           "Tethys", "Dione", "Helene", "Rhea", "Titan", "Hyperion", "Iapetus", "Phoebe", "Miranda", "Ariel", "Umbriel",
                           "Titania", "Oberon", "Proteus", "Triton", "Charon", "Nix"]),
    ]
    /// The worlds Photos of keeps the tour to, while it is at one of `shortcuts`.
    static var only: [String]? { shortcuts.indices.contains(Int(which.value) - 3) ? shortcuts[Int(which.value) - 3].bodies : nil }
    /// The picks of Photos of that show nothing of a world: deep space, and each of `shortcuts` without it.
    static func picks(without body: String) -> Knob.Picks {
        Knob.Picks([2] + shortcuts.indices.filter { !shortcuts[$0].bodies.contains(body) }.map { Double($0 + 3) })
    }
    /// The order of the tour: shuffled, or a journey outward from the Sun (`journey`).
    static let order = Knob(key: "solar.order", label: "Order", range: 0...1, standard: 0, section: "Tour",
                            format: .choice(["Shuffled", "Outward from the Sun"]))
    static let seconds = Knob(key: "solar.seconds", label: "Each view for", range: 20...300, standard: 60, section: "Tour", format: .seconds)
    static let zoom = Knob(key: "solar.zoom", label: "Zoom", range: 1...1.6, standard: 1.25, section: "Tour", format: .times)
    /// Fill the screen with every photo that's big enough (the default), or show each whole, worlds on black.
    static let framing = Knob(key: "solar.framing", label: "Framing", range: 0...1, standard: 0, section: "Tour",
                              format: .choice(["Fill the screen", "Show the whole photo"]))
    /// Views from the ground, all of them the Solar System's and none of them the Sun's: hidden at Deep space and The Sun.
    static let surface = Knob(key: "solar.surface", label: "Views from the surface", range: 0...1, standard: 1, section: "Tour",
                              format: .toggle, hiddenWhen: which.key, hiddenAt: [2, 4])
    static let brightness = Knob(key: "solar.brightness", label: "Brightness", range: 0.4...1.2, standard: 1, section: "Tour", format: .times)
    /// Dims the brightest photos (sunlit ground, Jupiter's cloud tops) toward the rest, each by its own glare.
    static let soften = Knob(key: "solar.soften", label: "Soften bright photos", range: 0...1, standard: 1, section: "Tour", format: .toggle)
    /// The caption: which lines, how many facts and how they're laid out, where, how big, and how far from the edges.
    static let captionLines = Knob(key: "solar.captionLines", label: "Show", range: 0...3, standard: 3, section: "Caption",
                                   format: .choice(["Nothing", "The name", "The name and a line on the photo", "The name, the photo and facts"]))
    static let factCount = Knob(key: "solar.factCount", label: "Facts", range: 0...2, standard: 1, section: "Caption",
                                format: .choice(["One at a time", "Two at a time", "Three at a time"]), shownWhen: captionLines.key)
    static let factLayout = Knob(key: "solar.factLayout", label: "Facts laid out", range: 0...1, standard: 0, section: "Caption",
                                 format: .choice(["On one line", "One per line"]), shownWhen: captionLines.key)
    static let captionPlace = Knob(key: "solar.captionPlace", label: "Position", range: 0...5, standard: 3, section: "Caption",
                                   format: .choice(["Top left", "Top center", "Top right", "Bottom left", "Bottom center", "Bottom right"]),
                                   shownWhen: captionLines.key)
    static let captionSize = Knob(key: "solar.captionSize", label: "Size", range: 0.6...2, standard: 1, section: "Caption", format: .times,
                                  shownWhen: captionLines.key)
    static let captionMargin = Knob(key: "solar.captionMargin", label: "Margin", range: 16...240, standard: 52, section: "Caption",
                                    format: .points, shownWhen: captionLines.key)
    static let knobs = [which, order, seconds, zoom, framing, surface, brightness, soften, captionLines, factCount, factLayout, captionPlace, captionSize, captionMargin]

    /// The grid under Show's menu at `pick`: every group, each with its thumbnail (`<prefix>-thumb-<name>.jpg`).
    func showChoice(at pick: Double) -> PaletteChoice {
        PaletteChoice(key: showKey, options: groups.map { ($0, [[0.05, 0.07, 0.2], [0.3, 0.2, 0.45]], [[0.05, 0.07, 0.2], [0.3, 0.2, 0.45]]) },
                      photos: Dictionary(uniqueKeysWithValues: groups.map { ($0, (thumb($0), thumb($0))) }), title: "Show",
                      shownWhen: Tour.which.key, shownAt: pick)
    }
    func thumb(_ group: String) -> String { "\(prefix)-thumb-\(group.lowercased().replacingOccurrences(of: " ", with: "-")).jpg" }

    init(prefix: String, show: String) {
        func rows(_ file: String) -> [[String]] {
            ((try? String(contentsOf: resource(file), encoding: .utf8)) ?? "").split(separator: "\n").filter { !$0.hasPrefix("#") }
                .map { $0.split(separator: "\t", omittingEmptySubsequences: false).map(String.init) }
        }
        func unique(_ names: [String]) -> [String] { names.reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }
        self.prefix = prefix
        views = rows("\(prefix)-photos.tsv").compactMap { f in
            guard f.count >= 8, let kind = View.Kind(rawValue: f[6]) else { return nil }
            let n = f[7].split(separator: ",").compactMap { Double($0) }
            let across = f.count > 9 ? f[9].split(separator: "x").compactMap { Double($0) } : []
            return View(file: f[0], body: f[1], group: f.count > 8 && !f[8].isEmpty ? f[8] : f[1], caption: f[5], kind: kind,
                        focus: n.count >= 2 ? [n[0], n[1]] : [0.5, 0.5], zoom: n.count >= 3 ? n[2] : 0,
                        pixels: across.count == 2 ? [across[0], across[1]] : .zero)
        }
        bodies = unique(views.map(\.body))
        groups = unique(views.map(\.group))
        facts = rows("\(prefix)-facts.tsv").reduce(into: [:]) { if $1.count == 2 { $0[$1[0], default: []].append($1[1]) } }
        showKey = show
    }

    /// A screen the tour shows on: its size in points, and its pixels per point.
    struct Screen: Sendable {
        var size = SIMD2<Double>(1512, 982), pixelScale = 2.0
    }

    /// The most a photo is ever magnified, in screen pixels per photo pixel: past this it would look soft.
    static let maxMagnification = 1.5

    /// How a photo of `pixels` sits on `screen`: the scales of its widest and tightest moments, in points per photo
    /// pixel, and whether it covers the screen throughout or is shown whole on black. With Framing on Fill (`fill`),
    /// every photo covers, unless covering would magnify it past the limit; then, as with Show the whole photo, a
    /// whole world fits 86% of the height, a little smaller and sharper if the photo is small. Close-ups always cover
    /// when they can. One that only just covers is at the limit already: it zooms by 8% all the same, since a picture
    /// that fits the screen's shape can't pan either and would sit still for its whole minute.
    static func fit(_ view: View, pixels: SIMD2<Double>, on screen: Screen, zoom: Double, fill: Bool) -> (covers: Bool, wide: Double, tight: Double) {
        let z = view.zoom > 0 ? view.zoom : zoom, limit = maxMagnification / screen.pixelScale
        // Filling, a whole world stays 5% in from its edges: its black margin, or the fade baked into a deep-sky photo.
        let edge = view.kind == .disc ? 0.05 * pixels.min() : 0
        let cover = (screen.size / (pixels - 2 * edge)).max()
        if view.kind != .disc || fill, cover <= limit * 1.05 { return (true, cover, max(min(cover * z, limit), cover * min(z, 1.08))) }
        let tight = min((SIMD2(0.94, 0.86) * screen.size / pixels).min() * z, limit)
        return (false, tight / z, tight)
    }

    /// Whether a view is small on `screen`: a photo that can't cover it and, shown whole at its largest, takes under a
    /// third of it (Voyager's Umbriel, Huygens on Titan: sixteen views on a 14-inch MacBook Pro, more on a bigger
    /// display). Small views come up a third as often and stay half as long.
    static func small(_ view: View, on screen: Screen) -> Bool {
        guard view.kind != .live, view.pixels.x > 0 else { return false }
        let fit = fit(view, pixels: view.pixels, on: screen, zoom: zoom.value, fill: framing.value < 0.5)
        return !fit.covers && view.pixels.x * view.pixels.y * fit.tight * fit.tight < screen.size.x * screen.size.y / 3
    }

    /// The journey outward: every body of both sets, nearest first, each with how far it is in the caption's words
    /// (`tour-journey.tsv`). Where the journey has got to is kept by name under `journeyKey`.
    static let journey: [(body: String, far: String)] = ((try? String(contentsOf: resource("tour-journey.tsv"), encoding: .utf8)) ?? "")
        .split(separator: "\n").filter { !$0.hasPrefix("#") }.compactMap { row in
            let f = row.split(separator: "\t").map(String.init)
            return f.count == 2 ? (f[0], f[1]) : nil
        }
    private static let stops = Dictionary(journey.enumerated().map { ($1.body, $0) }, uniquingKeysWith: { first, _ in first })
    static let journeyKey = "solar.journey"
    /// How far away a body is, as the caption says it on the journey.
    static func far(_ body: String) -> String? { stops[body].map { journey[$0].far } }

    /// The tour's next view for a scene on `screen`. Shuffled: from the set Show is at, or with Everything, the Solar
    /// System's or deep space's at even odds, so neither drowns out the other. On the journey: the next view of the
    /// next body outward among those Show allows, one view a stop, and from the nearest again after the farthest; a
    /// copy that keeps its own place (`stop`: Settings', so the page doesn't take the desktop's stops) goes on from
    /// there and leaves the shared one alone. `<prefix>.photo` pins one photo by file name, for trying one out.
    static func next(after last: View?, on screen: Screen = Screen(), from stop: String? = nil) -> View? {
        let both = [solarSystem, deepSpace]
        if let pinned = both.lazy.compactMap({ tour in UserDefaults.standard.string(forKey: tour.prefix + ".photo").flatMap { file in
            tour.views.first { $0.file == file } } }).first { return pinned }
        let pick = Int(which.value), sets = pick == 0 ? both : pick == 2 ? [deepSpace] : [solarSystem]
        guard order.value > 0.5 else { return sets.randomElement()?.pickNext(after: last, on: screen) }
        func place(_ body: String) -> Int { stops[body] ?? journey.count } // a body the table lacks comes last: a test keeps there from being one
        let ahead = sets.flatMap { tour in
            let (usable, bodies) = tour.allowed()
            return bodies.map { (tour: tour, body: $0, usable: usable) }
        }.sorted { place($0.body) < place($1.body) }
        let at = stops[stop ?? UserDefaults.standard.string(forKey: journeyKey) ?? ""] ?? -1
        guard let to = ahead.first(where: { place($0.body) > at }) ?? ahead.first else { return nil }
        if stop == nil { UserDefaults.standard.setIfChanged(to.body, forKey: journeyKey) }
        return to.tour.visit(to.body, of: to.usable, after: last, on: screen)
    }

    /// The views Settings allow now, and the bodies the tour moves between: the worlds Photos of names, or those of
    /// the group it is held on, or all.
    private func allowed() -> (views: [View], bodies: [String]) {
        var usable = Tour.surface.value > 0.5 ? views : views.filter { $0.kind != .surface }
        if let only = Tour.only { return (usable, bodies.filter(only.contains)) }
        let held = held
        // Held on a world seen only from the ground (Eros, Dimorphos), the switch gives way rather than show nothing.
        if groups.contains(held), !usable.contains(where: { $0.group == held }) { usable = views }
        return (usable, unique((groups.contains(held) ? usable.filter { $0.group == held } : usable).map(\.body)))
    }

    /// A body's views in the order its visits show them: its photos in the table's order, three times round, with
    /// each small one (`small`) in only one of the three, unless all of them are small. One with a live view shows it
    /// every other visit: at one visit in seven the live Sun came up once in 260 views of the Solar System, and the
    /// live Moon once in 900. The same with the tour held on the Sun or the Moon, where the live view is what it was
    /// picked for and one turn among the Moon's 25 photos left it 25 minutes away.
    func playlist(_ own: [View], on screen: Screen) -> [View] {
        let photos = own.filter { $0.kind != .live }, small = photos.filter { Tour.small($0, on: screen) }.map(\.file)
        let turns = small.isEmpty || small.count == photos.count ? photos
            : (0..<3).flatMap { round in photos.filter { small.firstIndex(of: $0.file).map { $0 % 3 == round } ?? true } }
        guard let live = own.first(where: { $0.kind == .live }) else { return turns }
        return turns.isEmpty ? [live] : turns.flatMap { [live, $0] }
    }

    /// The next body and which of its views: one in the group held in Settings, or else one not seen lately, likelier
    /// the more views it has (up to three times, a small view counting for a third of one); then that body's next
    /// view (`visit`).
    func pickNext(after last: View?, on screen: Screen = Screen()) -> View? {
        let (usable, candidates) = allowed()
        let recent = UserDefaults.standard.stringArray(forKey: prefix + ".recent") ?? []
        // Two live views never meet: both show through, so their dissolve would be a double exposure.
        let live = Set(views.filter { $0.kind == .live }.map(\.body))
        let fresh = candidates.filter { !recent.suffix(candidates.count / 2).contains($0) && $0 != last?.body && !(last?.kind == .live && live.contains($0)) }
        let weighted = (fresh.isEmpty ? candidates : fresh).flatMap { body in
            Array(repeating: body, count: Tour.weight(usable.filter { $0.body == body }, on: screen))
        }
        return weighted.randomElement().flatMap { visit($0, of: usable, after: last, on: screen) }
    }

    /// How likely a body with these views is to be next, in thirds of a view: three for each, one for a small one, and
    /// nine at the most.
    static func weight(_ own: [View], on screen: Screen) -> Int { min(own.reduce(0) { $0 + (small($1, on: screen) ? 1 : 3) }, 9) }

    /// A body's next view, in the order of its `playlist`, remembered across launches.
    private func visit(_ body: String, of usable: [View], after last: View?, on screen: Screen) -> View? {
        let defaults = UserDefaults.standard, own = playlist(usable.filter { $0.body == body }, on: screen)
        guard !own.isEmpty else { return nil }
        var seen = defaults.dictionary(forKey: prefix + ".seen") as? [String: Int] ?? [:]
        var index = seen[body, default: 0] % own.count
        if own.count > 1, own[index].file == last?.file { index = (index + 1) % own.count }
        seen[body] = index + 1
        defaults.setIfChanged(seen, forKey: prefix + ".seen")
        let recent = defaults.stringArray(forKey: prefix + ".recent") ?? []
        defaults.setIfChanged(Array((recent.filter { $0 != body } + [body]).suffix(bodies.count / 2)), forKey: prefix + ".recent")
        return own[index]
    }

    /// `count` of a body's facts, the next in its own shuffled order (the same order every launch), so none repeats
    /// until all have shown. Where it's got to is kept per body under `<prefix>.factsSeen`. On the journey the caption
    /// says how far the body is, so the facts that say it too are left out.
    func nextFacts(_ body: String, count wanted: Int) -> [String] {
        let far = Tour.order.value > 0.5
        guard let all = facts[body]?.filter({ !far || !$0.contains("light-years away") && !$0.contains("light-years from Earth") }),
              !all.isEmpty else { return [] }
        var rng = SplitMix(state: body.utf8.reduce(0xCBF2_9CE4_8422_2325) { ($0 ^ UInt64($1)) &* 0x100_0000_01B3 }) // FNV-1a: stable, unlike hashValue
        let order = Array(all.indices).shuffled(using: &rng)
        var seen = UserDefaults.standard.dictionary(forKey: prefix + ".factsSeen") as? [String: Int] ?? [:]
        let start = seen[body, default: 0], count = min(wanted, all.count)
        seen[body] = (start + count) % all.count
        UserDefaults.standard.setIfChanged(seen, forKey: prefix + ".factsSeen")
        return (0..<count).map { all[order[(start + $0) % all.count]] }
    }

    private func unique(_ names: [String]) -> [String] { names.reduce(into: []) { if !$0.contains($1) { $0.append($1) } } }
}

/// Space Tour: a slow tour of the best photos spacecraft and telescopes have taken, of the Solar System and deep space.
/// Each drifts and zooms for a minute, then dissolves into the next. The tour moves from body to body rather than
/// photo to photo, so Saturn comes round no more often than Io, and each visit shows the next of its photos. The Sun
/// and the Moon are live: today's Sun from SDO (`TheSun`) and the Moon as it is right now (`TheMoon`), run inside this
/// scene. Settings can keep the tour to one set or to some of the Solar System's worlds, and hold it on one group of
/// a set.
final class PhotoTour: SKScene, BatteryPaced {
    typealias View = Tour.View

    override init(size: CGSize) {
        still = UserDefaults.standard.object(forKey: "solar.at") as? Double
        super.init(size: size)
    }

    required init?(coder: NSCoder) { fatalError("not used") }

    /// Seconds each dissolve takes; a view's motion runs on through its dissolve into the next.
    nonisolated private static let fade = 6.0
    /// How far in a close-up or a view from the ground shown whole on black fades out, as a fraction of its short side,
    /// so its edges melt into the black rather than showing a lighter square (Dimorphos from 68 km, whose background is
    /// a dark grey; on a 5K screen, Juno's close-ups of Jupiter).
    nonisolated private static let wholeEdge = 0.06

    /// A view on screen: its photo cut to what the motion shows (`texture`, and `region` of the photo in its pixels,
    /// y down), and the motion from `from` to `to`, each a centre in photo pixels and a scale in points per photo pixel.
    /// Live views have no photo; `scene` is theirs.
    private struct Shown {
        let view: View
        var texture: SKTexture?, region = CGRect.zero
        var from = SIMD3<Double>(), to = SIMD3<Double>()
        /// How far in from the texture's edges it fades to black, in texels: 0 but for a photo shown whole on black.
        var feather = 0.0
        /// What Soften bright photos dims it by (`glare`).
        var gain = 1.0
        /// Whether it takes under a third of the screen (`Tour.small`), and so stays half as long.
        var small = false
        /// How far the fastest thing in it moves from one end of its motion to the other, in screen pixels.
        var travel = 0.0
        var scene: SKScene?
        /// When it began to show, in scene seconds; nil while it waits its turn.
        var start: Double?

        init(view: View, start: Double? = nil) { self.view = view; self.start = start }
        init(_ cut: Cut) {
            view = cut.view
            texture = SKTexture(cgImage: cut.image)
            region = cut.region
            (from, to, feather, gain, small, travel) = (cut.from, cut.to, cut.feather, cut.gain, cut.small, cut.travel)
        }
    }

    /// A photo planned and cut in the background, ready for `Shown`.
    private struct Cut: @unchecked Sendable { // ponytail: CGImage is immutable, so safe to hand across
        let view: View, image: CGImage, region: CGRect, from: SIMD3<Double>, to: SIMD3<Double>, feather: Double, gain: Double, small: Bool, travel: Double
    }

    // SpriteKit leaves a texture uniform undeclared while it's nil, so both start black.
    private let aUniform = SKUniform(name: "u_a", texture: PhotoTour.black), bUniform = SKUniform(name: "u_b", texture: PhotoTour.black)
    private static let black = SKTexture(data: Data(repeating: 0, count: 4), size: CGSize(width: 1, height: 1))
    /// Per view: texel offset x, y, texels per point and the edge fade in texels; and the texture's width and height.
    private let aPlace = SKUniform(name: "u_pa", vectorFloat4: .zero), bPlace = SKUniform(name: "u_pb", vectorFloat4: .zero)
    private let aSize = SKUniform(name: "u_sa", vectorFloat2: [1, 1]), bSize = SKUniform(name: "u_sb", vectorFloat2: [1, 1])
    /// How far the dissolve to `next` has got, and whether each is a photo (1) or a live view showing through (0).
    private let fadeUniform = SKUniform(name: "u_fade", float: 0)
    private let opaqueUniform = SKUniform(name: "u_opaque", vectorFloat2: [1, 1])
    /// What each is dimmed by, with Soften bright photos on.
    private let gainUniform = SKUniform(name: "u_gain", vectorFloat2: [1, 1])
    private let brightnessUniform = SKUniform(name: "u_brightness", float: 1)

    private var current: Shown?
    private var next: Shown?
    private var loading = false
    /// Counts the cuts begun, so one begun before Show changed is dropped.
    private var cuts = 0
    /// The settings a view is chosen and framed by (what Show keeps the tour to, Zoom, Framing, Views from the surface),
    /// and when a change of them moves the tour on to a view made with the new ones: half a second after the last
    /// change, so a slider dragged through twenty values asks for one view, not twenty.
    private var shownHolds = ""
    private var rush: Double?
    private var holds: String {
        "\(Tour.which.value) \(Tour.solarSystem.held) \(Tour.deepSpace.held) \(Tour.zoom.value) \(Tour.framing.value) \(Tour.surface.value) \(Tour.order.value)"
    }
    /// Whether the tour is on its journey outward, to tell when it sets out.
    private var journeying = false
    /// Where this copy's own journey has got to, for a copy that fills no display (Settings', the render test's): it
    /// sets out from where the desktop's is and takes none of its stops. Nil on a display, which keeps the shared one.
    private lazy var ownStop: String? = NSScreen.screens.contains { $0.frame.size == size } ? nil
        : UserDefaults.standard.string(forKey: Tour.journeyKey) ?? ""
    private var time = 0.0
    private var lastUpdate: TimeInterval?
    private let caption = SKNode()
    /// The photos, in one full-screen shader over the live views.
    private let photos = SKSpriteNode(color: .black, size: .zero)
    /// Its ceiling on battery: 20 fps for the photos' pans, the dissolves and the caption's fades, and less for a photo
    /// that drifts slowly enough (`rate`); with a live view alone on screen, 15 for the Sun (its plasma moves about
    /// 7 px a second, its eruptions up to 17) and 10 for the Moon, lit again once a minute and turning with the sky
    /// by a few degrees an hour.
    var batteryRate: Int? = 20 { didSet { batteryRateChanged(from: oldValue) } }
    /// Its ceiling on any power: what the photo on screen needs by its own drift (`rate`), and 30 at the least through
    /// a dissolve or the caption's fade. None over a live view, or for a photo that pans fast.
    private(set) var mainsRate: Int? { didSet { if mainsRate != oldValue { NotificationCenter.default.post(name: .batteryRateChanged, object: self) } } }
    /// `defaults write com.dtanquary.atrium solar.fullRate -bool true` leaves every photo at the display's own rate,
    /// to compare with; read as the scene is built.
    private let fullRate = UserDefaults.standard.bool(forKey: "solar.fullRate")
    /// The two ends of the motion of the photo showing, each a centre in photo pixels and a scale in points per photo
    /// pixel: for a test of the framing. Empty over a live view.
    var ends: [SIMD3<Double>] { current.flatMap { $0.scene == nil ? [$0.from, $0.to] : nil } ?? [] }
    /// How fast the fastest thing in the photo showing moves, in screen pixels a second; nil over a live view.
    var drift: Double? { current.flatMap { $0.scene == nil ? $0.travel / (stay($0) + Self.fade) : nil } }

    /// The frames a second a photo needs for a drift of `speed` screen pixels a second to look as it does at the
    /// display's own rate: half a pixel a frame at 30, and less at 20 (0.4) and 15 (0.27), since a step shows more the
    /// longer it is held. Nil is the display's own rate, for a pan across a long photo.
    nonisolated static func rate(speed: Double) -> Int? { speed <= 4 ? 15 : speed <= 8 ? 20 : speed <= 15 ? 30 : nil }
    /// The view the caption is for, its facts (kept so a change of layout doesn't move them on), and the Settings it was
    /// laid out with.
    private var captionView: View?
    private var shownFacts: [String] = []
    private var captionLayout: [Double] = []
    private var captionSettings: [Double] {
        [Tour.captionLines, Tour.factCount, Tour.factLayout, Tour.captionPlace, Tour.captionSize, Tour.captionMargin, Tour.order].map(\.value)
    }
    private weak var host: SKView?
    /// Screen pixels per point, for how sharp a photo can be shown: those of the display this scene fills (a second
    /// display can differ from the main one), or for a copy that fills none (Settings', the render test's), the main
    /// display's.
    private lazy var pixelScale = Double(NSScreen.screens.first { $0.frame.size == size }?.backingScaleFactor ?? NSScreen.main?.backingScaleFactor ?? 2)
    private var screen: Tour.Screen { Tour.Screen(size: SIMD2(Double(size.width), Double(size.height)), pixelScale: pixelScale) }

    /// How long a view stays before the next dissolves in: Each view for, half that for a small one, and never less
    /// than two dissolves.
    nonisolated static func stay(_ seconds: Double, small: Bool) -> Double { max(seconds * (small ? 0.5 : 1), fade * 2) }
    private func stay(_ shown: Shown) -> Double { Self.stay(Tour.seconds.value, small: shown.small) }
    /// Holds the motion at this point, 0 to 1, for snapshots of a photo's start or end (`solar.at`).
    private let still: Double?

    override func sceneDidLoad() {
        backgroundColor = .black
        let sprite = photos
        sprite.size = size
        sprite.anchorPoint = .zero
        // A child's zPosition adds to its parent's, so a live scene's own layers (The Moon's sky is at 2) would draw
        // over a photo at 1 and pop instead of fading. 100 is above anything they use.
        sprite.zPosition = 100
        sprite.blendMode = .alpha // live views show through where the shader leaves it clear
        sprite.shader = SKShader(source: shaderCommon + Self.shader, uniforms: [
            SKUniform(name: "u_size", vectorFloat2: [Float(size.width), Float(size.height)]),
            aUniform, bUniform, aPlace, bPlace, aSize, bSize, fadeUniform, opaqueUniform, gainUniform, brightnessUniform,
        ])
        addChild(sprite)
        caption.zPosition = 101
        caption.position = CGPoint(x: 44, y: 60)
        caption.alpha = 0
        addChild(caption)
        shownHolds = holds
        journeying = Tour.order.value > 0.5
        applyKnobs()
        NotificationCenter.default.addObserver(self, selector: #selector(applyKnobs), name: UserDefaults.didChangeNotification, object: nil)

        // The first view straight away, so the wallpaper never opens on black, then the next in the background.
        guard let first = pick(after: nil) else { return }
        var shown = Shown(view: first)
        let fills = Tour.framing.value < 0.5
        if first.kind == .live { shown.scene = liveScene(first) } else if let cut = Self.cut(first, on: screen, zoom: Tour.zoom.value, fill: fills) { shown = Shown(cut) }
        shown.start = 0
        show(shown, in: 0)
        current = shown
        showCaption(first)
        if let still { time = still * (stay(shown) + Self.fade) }
    }

    override func didMove(to view: SKView) {
        host = view
        for live in [current?.scene, next?.scene].compactMap({ $0 }) { live.didMove(to: view) }
    }

    @objc private func applyKnobs() {
        brightnessUniform.floatValue = Float(Tour.brightness.value)
        gainUniform.vectorFloat2Value = [gain(current), gain(next)]
        if holds != shownHolds {
            shownHolds = holds
            // Switched on, the journey sets out from the Sun, or from the nearest thing Show keeps it to.
            if (Tour.order.value > 0.5) != journeying {
                journeying.toggle()
                if journeying {
                    if ownStop != nil { ownStop = "" }
                    UserDefaults.standard.removeObject(forKey: Tour.journeyKey)
                }
            }
            moveOn()
        }
        let layout = captionSettings
        guard layout != captionLayout, let view = captionView else { return } // any defaults change lands here; most aren't ours
        captionLayout = layout
        if Tour.captionLines.value > 2.5, shownFacts.count != Int(Tour.factCount.value) + 1 {
            shownFacts = Tour.of(view).nextFacts(view.body, count: Int(Tour.factCount.value) + 1)
        }
        layoutCaption()
        if caption.alpha == 0, !caption.hasActions(), next?.start == nil { fadeInCaption() } // turned back on mid-view
    }

    override func update(_ currentTime: TimeInterval) {
        let dt = frameTime(currentTime, &lastUpdate)
        defer { rest() }
        if still == nil { time += dt }
        for live in [current?.scene, next?.scene].compactMap({ $0 }) { live.update(currentTime) }
        guard let current, let began = current.start else { return }
        place(current, in: 0)
        let due = rush.map { time >= $0 } // nil unless a change of settings is moving the tour on
        if next == nil, !loading, due ?? (time - began > Self.fade) { load() }
        guard var next else { return }
        if next.start == nil {
            guard due ?? (time - began >= stay(current)) else { return }
            rush = nil
            next.start = time
            next.scene?.isHidden = false
            self.next = next
            hideCaption()
        }
        place(next, in: 1)
        let fade = min((time - (next.start ?? time)) / Self.fade, 1)
        fadeUniform.floatValue = Float(fade * fade * (3 - 2 * fade))
        guard fade >= 1 else { return }
        // The dissolve is done: the next view becomes the current one.
        if current.scene !== next.scene { current.scene?.removeFromParent() }
        show(next, in: 0)
        fadeUniform.floatValue = 0
        self.current = next
        self.next = nil
        showCaption(next.view)
        NotificationCenter.default.post(name: .pictureChanged, object: self)
    }

    /// Draws no more than what's on screen can show. Over a live view alone the photo layer, clear over it but for a
    /// dissolve, is hidden, and the rate on battery comes down once the caption has faded in. A photo alone, its
    /// caption in, runs at the rate its own drift needs on any power; a dissolve or the caption's fade, a change all
    /// over the screen, at 30 at the least on mains and 20 on battery.
    private func rest() {
        let dissolving = next?.start != nil, settled = !dissolving && !caption.hasActions()
        let live = current?.view.kind == .live && !dissolving
        photos.isHidden = live
        let alone = live && settled ? current?.scene : nil
        // What each view on screen needs: a live view, like a fast pan, the display's own rate (nil).
        let needs = [current, dissolving ? next : nil].compactMap { $0 }.map { shown in
            shown.scene == nil && !fullRate ? Self.rate(speed: shown.travel / (stay(shown) + Self.fade)) : nil
        }
        let photo = needs.contains(nil) ? nil : needs.compactMap { $0 }.max()
        mainsRate = photo.map { settled ? $0 : max($0, 30) }
        batteryRate = alone is TheMoon ? 10 : alone is TheSun ? 15 : settled ? min(photo ?? 20, 20) : 20
    }

    /// A setting that views are chosen or framed by changed: drops the view that was next and dissolves to one made
    /// with the new settings as soon as it's ready, unless a dissolve is already under way.
    private func moveOn() {
        guard next?.start == nil else { return }
        if let scene = next?.scene, scene !== current?.scene { scene.removeFromParent() }
        next = nil
        cuts += 1
        loading = false
        rush = time + 0.5 // ponytail: the view dropped has had its turn; put it back if skipping one per change is ever noticed
    }

    /// Picks the next view and cuts its photo in the background, or builds its live scene, hidden until its turn.
    private func load() {
        guard let view = pick(after: current?.view) else { return }
        if view.kind == .live {
            var shown = Shown(view: view)
            shown.scene = current?.view.file == view.file ? current?.scene : liveScene(view)
            shown.scene?.isHidden = current?.scene !== shown.scene
            show(shown, in: 1)
            next = shown
            return
        }
        loading = true
        cuts += 1
        let screen = screen, zoom = Tour.zoom.value, fill = Tour.framing.value < 0.5, cutting = cuts
        Task { [weak self] in
            let cut = await Task.detached { Self.cut(view, on: screen, zoom: zoom, fill: fill) }.value
            guard let self, cuts == cutting else { return }
            loading = false
            guard let cut else { return }
            let shown = Shown(cut)
            show(shown, in: 1)
            next = shown
        }
    }

    /// The tour's next view for this copy, which on the journey keeps its own place if it fills no display.
    private func pick(after last: View?) -> View? {
        let view = Tour.next(after: last, on: screen, from: ownStop)
        if ownStop != nil, journeying, let view { ownStop = view.body }
        return view
    }

    /// A live view's scene, run inside this one: the host passes it each frame and the move to a view.
    private func liveScene(_ view: View) -> SKScene {
        let scene: SKScene = view.body == "The Moon" ? TheMoon(size: size) : TheSun(size: size)
        scene.zPosition = 0
        addChild(scene)
        if let host { scene.didMove(to: host) }
        return scene
    }

    /// Puts a view's texture in slot 0 (showing) or 1 (dissolving in).
    private func show(_ shown: Shown, in slot: Int) {
        (slot == 0 ? aUniform : bUniform).textureValue = shown.texture ?? Self.black
        let size = shown.texture?.size() ?? CGSize(width: 1, height: 1)
        (slot == 0 ? aSize : bSize).vectorFloat2Value = [Float(size.width), Float(size.height)]
        opaqueUniform.vectorFloat2Value[slot] = shown.view.kind == .live ? 0 : 1
        gainUniform.vectorFloat2Value[slot] = gain(shown)
        place(shown, in: slot)
    }

    private func gain(_ shown: Shown?) -> Float { Tour.soften.value > 0.5 ? Float(shown?.gain ?? 1) : 1 }

    /// Moves a photo along its path: the centre in a straight line, the scale evenly in ratio, over the view's time
    /// and its dissolve out.
    private func place(_ shown: Shown, in slot: Int) {
        guard let texture = shown.texture else { return }
        let u = min(max((time - (shown.start ?? time)) / (stay(shown) + Self.fade), 0), 1)
        let centre = shown.from.xy + (shown.to.xy - shown.from.xy) * u
        let k = shown.from.z * pow(shown.to.z / shown.from.z, u) // points per photo pixel
        let s = Double(texture.size().width) / shown.region.width // texels per photo pixel
        let x = (centre.x - Double(size.width) / 2 / k - shown.region.minX) * s
        let y = (shown.region.maxY - centre.y - Double(size.height) / 2 / k) * s // the texture's rows run bottom up
        (slot == 0 ? aPlace : bPlace).vectorFloat4Value = [Float(x), Float(y), Float(s / k), Float(shown.feather)]
    }

    /// A new view's caption, with its next facts, faded in once the view has arrived.
    private func showCaption(_ view: View) {
        captionView = view
        shownFacts = Tour.captionLines.value > 2.5 ? Tour.of(view).nextFacts(view.body, count: Int(Tour.factCount.value) + 1) : []
        captionLayout = captionSettings
        layoutCaption()
        fadeInCaption()
    }

    private func fadeInCaption() {
        guard Tour.captionLines.value > 0.5 else { return }
        caption.run(.sequence([.wait(forDuration: 1.5), .customAction(withDuration: 3) { [weak self] _, t in
            self?.setCaption(Double(t) / 3)
        }]))
    }

    /// Lays out the caption as Settings ask: the name (26 pt), on the journey how far away it is (13 pt), a line on the
    /// photo (13 pt) and facts (12 pt, on one line or one per line), all scaled by Size, in a corner or the middle of the top or bottom edge, Margin from the edges.
    /// It's painted once a view, each line over a soft shadow of itself thickened, which keeps the dimmer lines readable
    /// on a sunlit photo (Apollo's ground, the Moon's pale sky) and darkens nothing much beyond the words.
    private func layoutCaption() {
        caption.removeAllChildren()
        guard let view = captionView, Tour.captionLines.value > 0.5 else { caption.removeAllActions(); setCaption(0); return }
        var rows: [(text: String, size: CGFloat, weight: NSFont.Weight, alpha: CGFloat)] = [(view.body, 26, .semibold, 0.82)]
        if Tour.order.value > 0.5, let far = Tour.far(view.body) { rows.append((far, 13, .medium, 0.72)) }
        if Tour.captionLines.value > 1.5 { rows.append((liveCaption(view) ?? view.caption, 13, .regular, 0.6)) }
        if Tour.captionLines.value > 2.5, !shownFacts.isEmpty {
            rows += (Tour.factLayout.value > 0.5 ? shownFacts : [shownFacts.joined(separator: "  ·  ")]).map { ($0, 12, .regular, 0.45) }
        }
        let scale = CGFloat(Tour.captionSize.value), place = Int(Tour.captionPlace.value), column = place % 3
        let fonts = rows.map { NSFont.systemFont(ofSize: $0.size * scale, weight: $0.weight) }
        func line(_ i: Int, alpha: CGFloat) -> CTLine {
            CTLineCreateWithAttributedString(NSAttributedString(string: rows[i].text, attributes: [
                .font: fonts[i], NSAttributedString.Key(kCTForegroundColorAttributeName as String): CGColor(gray: 1, alpha: alpha)]))
        }
        let lines = rows.indices.map { line($0, alpha: rows[$0].alpha) }, widths = lines.map { CGFloat(CTLineGetTypographicBounds($0, nil, nil, nil)) }
        var baselines: [CGFloat] = [0]
        for i in rows.indices.dropFirst() { baselines.append(baselines[i - 1] - (rows[i - 1].size * 0.3 + rows[i].size * 1.3) * scale) } // the last line's descent, then this one's height
        let wide = widths.max() ?? 0, bottom = baselines.last! + fonts.last!.descender
        let block = CGRect(x: [0, -wide / 2, -wide][column], y: bottom, width: wide, height: fonts[0].ascender - bottom)
        let pad = 40 * scale // the shadow's reach: three times its blur, and the thickening
        let canvas = CGSize(width: (block.width + 2 * pad).rounded(.up), height: (block.height + 2 * pad).rounded(.up))
        func origin(_ i: Int) -> CGPoint { CGPoint(x: pad + [0, (wide - widths[i]) / 2, wide - widths[i]][column], y: pad + baselines[i] - bottom) }
        // The shadow: each line thickened (drawn nine times, a little apart), off the canvas so that only its shadow lands,
        // under the line. Being soft, it's painted at a pixel to two points, a sixteenth of the text's pixels.
        // A shadow's offset and blur are in pixels.
        let shade: CGFloat = 0.5, backing = CGContext(data: nil, width: Int(canvas.width * shade), height: Int(canvas.height * shade), bitsPerComponent: 8,
                                             bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        backing.scaleBy(x: shade, y: shade)
        backing.setShadow(offset: CGSize(width: -canvas.width * shade, height: 0), blur: 9 * scale * shade, color: CGColor(gray: 0, alpha: 0.55))
        backing.beginTransparencyLayer(auxiliaryInfo: nil) // one shadow for all the copies
        for i in rows.indices {
            let opaque = line(i, alpha: 1), r = rows[i].size * scale * 0.15
            for k in 0..<9 { // thickened: the line, and copies round it
                let a = Double(k) * .pi / 4, out = k < 8 ? r : 0
                backing.textPosition = CGPoint(x: origin(i).x + canvas.width + out * cos(a), y: origin(i).y + out * sin(a))
                CTLineDraw(opaque, backing)
            }
        }
        backing.endTransparencyLayer()
        let text = paint(canvas) { ctx in
            for i in rows.indices {
                ctx.textPosition = origin(i)
                CTLineDraw(lines[i], ctx)
            }
        }
        let sprite = SKSpriteNode(texture: text, size: canvas), under = SKSpriteNode(texture: SKTexture(cgImage: backing.makeImage()!), size: canvas)
        for node in [under, sprite] {
            node.anchorPoint = .zero
            node.position = CGPoint(x: block.minX - pad, y: block.minY - pad)
            caption.addChild(node)
        }
        let margin = CGFloat(Tour.captionMargin.value), pixel = CGFloat(pixelScale)
        caption.position = CGPoint(x: [margin, size.width / 2, size.width - margin][column],
                                   y: place < 3 ? size.height - margin - block.maxY : margin - block.minY)
        // On whole screen pixels, so the painted text lands a texel to a pixel and stays sharp.
        let corner = CGPoint(x: caption.position.x + sprite.position.x, y: caption.position.y + sprite.position.y)
        caption.position.x += ((corner.x * pixel).rounded() - corner.x * pixel) / pixel
        caption.position.y += ((corner.y * pixel).rounded() - corner.y * pixel) / pixel
    }

    private func hideCaption() {
        let from = Double(caption.alpha)
        caption.run(.customAction(withDuration: 1.5) { [weak self] _, t in self?.setCaption(from * (1 - Double(t) / 1.5)) })
    }

    private func setCaption(_ alpha: Double) { caption.alpha = CGFloat(alpha) }

    /// What the live views show today: a real flare on the Sun, and the Moon's phase unless it's real time.
    private func liveCaption(_ view: View) -> String? {
        guard view.kind == .live else { return nil }
        if view.body == "The Sun" { return SunImages.shared.flare.flatMap { $0.isNow() ? "\(view.caption) · \($0.caption)" : nil } }
        guard view.body == "The Moon", TheMoon.knobs[0].value > 0.5,
              case .choice(let names) = TheMoon.knobs[0].format else { return nil }
        return "\(names[Int(TheMoon.knobs[0].value)]), from the Moon's real maps"
    }

    // MARK: Framing

    /// Plans a photo's motion for a screen of `size` points and cuts out what it shows, scaled so the widest moment is
    /// one texel to a screen pixel (or the photo's own pixels, if it has fewer): after that it only ever magnifies, so
    /// fine detail like Saturn's ringlets never shimmers. A photo that covers the screen (`Tour.fit`) pans toward its
    /// focus, from the far side of it, or for a view from the ground from no further than keeps the focus in frame
    /// (`keeping`); one shown whole on black drifts halfway toward it. Half zoom in, half out.
    private nonisolated static func cut(_ view: View, on screen: Tour.Screen, zoom: Double, fill: Bool) -> Cut? {
        guard let source = CGImageSourceCreateWithURL(resource(view.file) as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil) else { return nil }
        let (w, h) = (Double(image.width), Double(image.height))
        let (sw, sh) = (screen.size.x, screen.size.y), pixelScale = screen.pixelScale
        let focus = view.focus * SIMD2(w, h), middle = SIMD2(w, h) / 2
        let (covers, wide, tight) = Tour.fit(view, pixels: SIMD2(w, h), on: screen, zoom: zoom, fill: fill)
        var fromCentre: SIMD2<Double>, toCentre: SIMD2<Double>
        func jitter(_ k: Double) -> SIMD2<Double> { SIMD2(.random(in: -1...1) * sw, .random(in: -1...1) * sh) * 0.04 / k }
        // A small photo from the ground (Huygens on Titan, Eros from 250 m) is shown whole, as a world on black would be,
        // and being a photo to its edges, fades out there: a whole world sits in its own black margin already.
        let faded = !covers && view.kind != .disc
        if covers {
            let edge = view.kind == .disc ? 0.05 * min(w, h) : 0
            // Inside the photo at scale k: the centre can't come nearer an edge than half the screen.
            func inside(_ c: SIMD2<Double>, _ k: Double) -> SIMD2<Double> {
                simd_clamp(c, SIMD2(sw, sh) / (2 * k) + edge, SIMD2(w, h) - SIMD2(sw, sh) / (2 * k) - edge)
            }
            // A photo more than twice the screen's width (a rover's panorama) shows a different stretch each visit.
            var target = focus
            if w * wide > 2.2 * sw { target.x = .random(in: 0...w) }
            toCentre = inside(target, tight)
            fromCentre = middle * 2 - target + jitter(wide) // from the far side, so a wide photo pans across
            // A view from the ground has a subject (an astronaut, a lander, a mountain) with bare ground on the far side of
            // it: it starts no further off than leaves the subject in frame (Buzz Aldrin's began on the dust below his boots).
            if view.kind == .surface, target == focus { fromCentre = Self.keeping(focus, inFrameAt: fromCentre, of: SIMD2(sw, sh) / wide) }
            fromCentre = inside(fromCentre, wide)
            // but never more than 0.6 of a screen's width in one view, so it stays slow.
            let reach = 0.6 * sw / wide, d = fromCentre - toCentre
            if simd_length(d) > reach { fromCentre = inside(toCentre + d * (reach / simd_length(d)), wide) }
        } else {
            toCentre = middle + (focus - middle) * 0.5 // only halfway, so the world stays whole and near the middle
            fromCentre = middle + jitter(wide)
        }
        var from: SIMD3<Double> = [fromCentre.x, fromCentre.y, wide], to: SIMD3<Double> = [toCentre.x, toCentre.y, tight]
        if Bool.random() { swap(&from, &to) }
        // The fastest thing on screen: the centre's path at the tighter scale, and a corner's way out as the scale grows.
        let travel = (simd_length(toCentre - fromCentre) * tight + log(tight / wide) * simd_length(SIMD2(sw, sh)) / 2) * pixelScale

        // Only the part of the photo the motion ever shows: the two ends' views cover everything between.
        func seen(_ f: SIMD3<Double>) -> CGRect {
            CGRect(x: f.x - sw / 2 / f.z, y: f.y - sh / 2 / f.z, width: sw / f.z, height: sh / f.z)
        }
        // A faded photo is cut whole, so its fade runs along its own edges.
        let region = faded ? CGRect(x: 0, y: 0, width: w, height: h) : seen(from).union(seen(to)).insetBy(dx: -4, dy: -4).integral
            .intersection(CGRect(x: 0, y: 0, width: w, height: h))
        let s = min(wide * pixelScale, 1) // texels per photo pixel
        let (tw, th) = (max(Int((region.width * s).rounded(.up)), 1), max(Int((region.height * s).rounded()), 1))
        guard !region.isEmpty, let part = image.cropping(to: region),
              let context = CGContext(data: nil, width: tw, height: th, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)
        else { return nil }
        context.interpolationQuality = .high
        context.draw(part, in: CGRect(x: 0, y: 0, width: tw, height: th))
        guard let cutImage = context.makeImage() else { return nil }
        return Cut(view: view, image: cutImage, region: CGRect(x: region.minX, y: region.minY, width: Double(tw) / s, height: Double(th) / s),
                   from: from, to: to, feather: faded ? wholeEdge * Double(min(tw, th)) : 0, gain: glare(cutImage),
                   small: !covers && w * h * tight * tight < sw * sh / 3, travel: travel)
    }

    /// A view's centre, moved no further than keeps `subject` in a frame of `size` and a fifth of it in from each edge
    /// (all in photo pixels).
    nonisolated static func keeping(_ subject: SIMD2<Double>, inFrameAt centre: SIMD2<Double>, of size: SIMD2<Double>) -> SIMD2<Double> {
        simd_clamp(centre, subject - 0.3 * size, subject + 0.3 * size)
    }

    /// What to dim a photo by so the brightest don't glare: 1 up to a mean level of 110 of 255 (as most are), then
    /// (110 / mean)^0.7, so Apollo 15's sunlit Mount Hadley, the brightest at 176, comes down by 28% to about 127,
    /// and a crescent on black is left as it is. The mean is of the part the motion shows, drawn 32 pixels square.
    nonisolated static func glare(_ image: CGImage) -> Double {
        guard let small = CGContext(data: nil, width: 32, height: 32, bitsPerComponent: 8, bytesPerRow: 128, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return 1 }
        small.interpolationQuality = .medium
        small.draw(image, in: CGRect(x: 0, y: 0, width: 32, height: 32))
        let v = UnsafeBufferPointer(start: small.data!.assumingMemoryBound(to: UInt8.self), count: 32 * 32 * 4)
        let mean = stride(from: 0, to: v.count, by: 4).reduce(0.0) { $0 + 0.2126 * Double(v[$1]) + 0.7152 * Double(v[$1 + 1]) + 0.0722 * Double(v[$1 + 2]) } / 1024
        return mean > 110 ? pow(110 / mean, 0.7) : 1
    }

    /// Both views, each sampled with Catmull-Rom in nine bilinear taps (Sigg and Hadwiger's trick), which stays sharp
    /// as the photo slowly magnifies where plain bilinear would blur and pulse; black outside each photo, and a photo
    /// shown whole fading to it over its last `u_pa.w` texels (a smoothstep each way, as prep.py's `feather`). Live views
    /// leave their part clear.
    private static let shader = """
    vec3 crTaps(float t) { // the three tap positions along one axis, in texels
        float c = floor(t - 0.5) + 0.5, f = t - c;
        float w1 = 1.0 + f * f * (-2.5 + 1.5 * f), w2 = f * (0.5 + f * (2.0 - 1.5 * f));
        return vec3(c - 1.0, c + w2 / (w1 + w2), c + 2.0);
    }
    vec3 crWeights(float t) {
        float f = t - floor(t - 0.5) - 0.5;
        return vec3(f * (-0.5 + f * (1.0 - 0.5 * f)), 1.0 + f * f * (-2.5 + 1.5 * f) + f * (0.5 + f * (2.0 - 1.5 * f)),
                    f * f * (-0.5 + 0.5 * f));
    }
    float insideOf(vec2 t, vec2 size) { return step(0.0, t.x) * step(0.0, t.y) * step(t.x, size.x) * step(t.y, size.y); }
    float edgeFade(vec2 t, vec2 size, float width) { // 1 where width is 0
        vec2 e = clamp(min(t, size - t) / max(width, 0.001), 0.0, 1.0);
        return mix(1.0, e.x * e.x * (3.0 - 2.0 * e.x) * e.y * e.y * (3.0 - 2.0 * e.y), step(0.001, width));
    }

    void main() {
        vec2 pts = v_tex_coord * u_size;
        vec2 ta = u_pa.xy + pts * u_pa.z;
        vec3 px = crTaps(ta.x) / u_sa.x, py = crTaps(ta.y) / u_sa.y, wx = crWeights(ta.x), wy = crWeights(ta.y);
        vec3 a = (texture2D(u_a, vec2(px.x, py.x)).rgb * wx.x + texture2D(u_a, vec2(px.y, py.x)).rgb * wx.y + texture2D(u_a, vec2(px.z, py.x)).rgb * wx.z) * wy.x
               + (texture2D(u_a, vec2(px.x, py.y)).rgb * wx.x + texture2D(u_a, vec2(px.y, py.y)).rgb * wx.y + texture2D(u_a, vec2(px.z, py.y)).rgb * wx.z) * wy.y
               + (texture2D(u_a, vec2(px.x, py.z)).rgb * wx.x + texture2D(u_a, vec2(px.y, py.z)).rgb * wx.y + texture2D(u_a, vec2(px.z, py.z)).rgb * wx.z) * wy.z;
        a *= insideOf(ta, u_sa) * edgeFade(ta, u_sa, u_pa.w);
        vec3 b = vec3(0.0);
        if (u_fade > 0.0) {
            vec2 tb = u_pb.xy + pts * u_pb.z;
            px = crTaps(tb.x) / u_sb.x; py = crTaps(tb.y) / u_sb.y; wx = crWeights(tb.x); wy = crWeights(tb.y);
            b = (texture2D(u_b, vec2(px.x, py.x)).rgb * wx.x + texture2D(u_b, vec2(px.y, py.x)).rgb * wx.y + texture2D(u_b, vec2(px.z, py.x)).rgb * wx.z) * wy.x
              + (texture2D(u_b, vec2(px.x, py.y)).rgb * wx.x + texture2D(u_b, vec2(px.y, py.y)).rgb * wx.y + texture2D(u_b, vec2(px.z, py.y)).rgb * wx.z) * wy.y
              + (texture2D(u_b, vec2(px.x, py.z)).rgb * wx.x + texture2D(u_b, vec2(px.y, py.z)).rgb * wx.y + texture2D(u_b, vec2(px.z, py.z)).rgb * wx.z) * wy.z;
            b *= insideOf(tb, u_sb) * edgeFade(tb, u_sb, u_pb.w);
        }
        float oa = u_opaque.x * (1.0 - u_fade), ob = u_opaque.y * u_fade;
        vec3 col = max(a, 0.0) * (oa * u_gain.x) + max(b, 0.0) * (ob * u_gain.y); // premultiplied: a live view shows through the rest
        float alpha = oa + ob;
        col *= u_brightness;
        col += (hash21(pts * 2.0) - 0.5) / 255.0 * alpha;
        gl_FragColor = vec4(max(col, 0.0), alpha);
    }
    """
}

private extension SIMD3 where Scalar == Double {
    var xy: SIMD2<Double> { SIMD2(x, y) }
}

extension Knob {
    /// The same knob under another Settings section, named for its world, for the Sun's and the Moon's live views in
    /// Space Tour: hidden while Photos of shows nothing of that world.
    func `in`(_ section: String) -> Knob {
        var knob = self
        (knob.section, knob.hiddenWhen, knob.hiddenAt) = (section, Tour.which.key, Tour.picks(without: section))
        return knob
    }
}
