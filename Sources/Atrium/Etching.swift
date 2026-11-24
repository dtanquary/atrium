import LineRoute
import SpriteKit
import Synchronization

@MainActor func etching(size: CGSize) -> SKScene { Etching(size: size) }

/// A picture drawn in one unbroken line, as on the toy with two dials, whose stylus can never lift. An old print's
/// own outlines come first, then its shading as an engraver's hatching, the stylus going back along lines it has drawn
/// to get from place to place, which darkens them. A finished picture rests, clears as a shake would, unevenly and
/// leaving a ghost, and another begins over it as the ghost fades. It is drawn on paper, on parchment, on a
/// blueprint's sheet, or on the toy's own screen of grey powder, where the stylus scrapes the powder off the back
/// of the glass and the line is the dark inside showing through (`surfaces`).
///
/// A picture is a shipped route (`LineRoute`, made by docs/etching/bake.py), stamped once into two textures:
/// when each texel is first drawn, and when it is gone over again. The shader compares those with a clock, so a
/// frame costs the same however much is drawn. The clock is the wall's (`Cycle`): the picture goes on from where it
/// was after a relaunch or Shuffle, and every display shows the same moment of it.
/// docs/etching.md has the measurements of the real toy, the route's format and the sources.
final class Etching: SKScene, BatteryPaced {
    /// The set: each picture's name in the Picture menu, and its route's file (`etching-<file>.route`). Each one's
    /// source and licence is in Resources/etching-credits.tsv and docs/etching.md. The menu's pick is stored by
    /// place, so a new picture goes at the end and none is moved; the menu lists them by name (`listed`).
    nonisolated static let pictures: [(name: String, file: String)] = [
        ("The Great Wave", "wave"), ("The Rhinoceros", "rhinoceros"), ("A Flea", "flea"), ("Interlace", "interlace"),
        ("Flying Machine", "flyer"), ("Mishima Pass", "mishima"),
        ("Velocipede", "velocipede"), ("Airship", "airship"), ("Polyhedra", "polyhedra"), ("Kajikazawa", "kajikazawa"),
        ("Twelve-Pointed Stars", "stars"), ("Woven Bands", "bands"), ("Pont Neuf (Fine only)", "pontneuf"),
        ("Villa Rotonda", "rotonda"), ("An Ant", "ant"), ("Crystal Palace Fanlight", "fanlight"), ("Crystal Palace", "crystal"),
        ("Tycho's Observatory", "stjerneborg"), ("Reflecting Telescope", "telescope"), ("Printing Press", "press"), ("Waterworks", "waterworks"),
        ("Paddle Steamer", "steamer"), ("Air Balloons", "balloons"), ("Cayley's Flying Machine", "cayley"), ("Road Engine", "roadengine"),
        ("Ship Draught", "draught"), ("Bridge Centres", "centres"),
        ("Leonardo's Aerial Screw", "screw"), ("Leonardo's Bear", "bear"), ("Leonardo's Wing", "wing"), ("Ramelli's Fountain", "fountain"),
        ("Glass Furnaces", "furnaces"), ("Peacock Clock", "peacocks"), ("Dragon Engine", "dragon"),
        ("Leonardo's Clock Spring", "spring"), ("Leonardo's Fusee", "fusee"), ("Leonardo's Thread Twister", "twister"),
        ("Leonardo's Sector Gear", "sector"), ("Leonardo's Hammer Winch", "hammers"), ("Leonardo's Rack and Lever", "rack"),
        ("Venus Comb", "venuscomb"), ("Sea Serpent", "seaserpent"), ("Labyrinth Garden", "maze"), ("Nautilus", "nautilus"),
        ("Horse Skeleton", "horseskeleton"), ("Giant Clams", "clams"), ("Elephant", "elephant"), ("Fuji from the Sea (Fine only)", "fujiatsea"),
        ("Garabit Viaduct", "garabit"), ("Harbour Crane", "crane"), ("Locomotive", "buddicom"), ("Steam Plough", "plough"), ("Schooner", "schooner"),
        ("Lake House", "allerton"), ("Neuilly Machine", "neuilly"), ("Sawmill (Fine only)", "sawmill"), ("Crawler Tractor", "holt"),
        ("Bombing Airplane", "b17"), ("Elliptical Wing", "spitfire"), ("Jet Fighter", "p80"), ("Attack Bomber", "a20"), ("Airliner", "electra"),
        ("Twin-Tail Bomber", "b24"), ("Torpedo Boat", "mtb"),
        ("Crater Lake", "craterlake"), ("Sognefjord", "sognefjord"), ("Iceland", "iceland"), ("Mississippi Meanders", "mississippi"), ("Yosemite Valley", "yosemite"),
        ("T. rex Skull", "rexskull"), ("T. rex", "rex"), ("Stegosaurus", "stegosaurus"), ("Triceratops", "triceratops"), ("Ceratosaurus", "ceratosaurus"),
        ("Brontosaurus", "brontosaurus"), ("Claosaurus", "claosaurus"), ("Iguanodon", "iguanodonmarsh"), ("Brussels Iguanodon", "iguanodon"),
        ("Scelidosaurus", "scelidosaurus"), ("Cryptocleidus", "cryptocleidus"), ("Sea Dragons", "plesiosaurus"), ("Struthiomimus", "struthiomimus"),
        ("Flying Boat", "pby"),
        ("The Windmill", "windmill"), ("The Shell", "shell"), ("Six's Bridge", "sixbridge"), ("Black Lion Wharf", "blacklion"), ("Eagle Wharf", "eaglewharf"),
        ("River Landscape (Fine only)", "hirschvogel"), ("Breakers", "breakers"), ("Curling Wave", "curl"), ("Rapids", "rapids"), ("Wave Scales", "scales"),
        ("Whirlpools", "spirals"), ("Grand Canyon East (Fine only)", "sublimeeast"), ("Grand Canyon West (Fine only)", "sublimewest"), ("The Moon (Fine only)", "moon"),
        ("La Plata Mountains", "laplata"), ("Elk Mountains", "elk"), ("San Juan Mountains", "quartzite"),
    ]
    /// Who made each picture and when, by its file, in a few words: for the line Settings keeps under the Picture
    /// menu (`tell`). Where a licence asks for the holder to be named (Wellcome's, the Biblioteca Nacional de España's,
    /// Sjöhistoriska museet's) or the holder asks (Kartverket, the Historic American Engineering Record), it is here
    /// too. The makers of the aircraft are the people on the patents, not the companies, whose names are marks.
    /// Resources/etching-credits.tsv has each one in full.
    nonisolated static let by: [String: String] = [
        "wave": "Hokusai, c. 1830–32", "rhinoceros": "Albrecht Dürer, 1515", "flea": "Robert Hooke, Micrographia, 1665 · Wellcome Collection",
        "interlace": "Jules Bourgoin, 1879", "flyer": "O. and W. Wright, US patent, 1906", "mishima": "Hokusai, c. 1830–32",
        "velocipede": "P. Lallement, US patent, 1866", "airship": "F. Graf Zeppelin, US patent, 1899", "polyhedra": "Jost Amman after Wenzel Jamnitzer, 1568",
        "kajikazawa": "Hokusai, c. 1830–32", "stars": "Jules Bourgoin, 1879", "bands": "Jules Bourgoin, 1879",
        "pontneuf": "Louis Bretez and Claude Lucas, the Turgot map, 1739", "rotonda": "Andrea Palladio, 1570",
        "ant": "Robert Hooke, Micrographia, 1665 · Wellcome Collection", "fanlight": "Charles Downes, 1852", "crystal": "Charles Downes, 1852",
        "stjerneborg": "Tycho Brahe, 1598", "telescope": "engraver unknown, 1760s", "press": "Wilson Lowry after John Farey, 1819",
        "waterworks": "Defehrt after Goussier, the Encyclopédie, 18th century", "steamer": "J. Pass, 1827", "balloons": "Andrew Bell, c. 1784",
        "cayley": "Sir George Cayley, 1853", "roadengine": "G. B. Selden, US patent, 1895", "draught": "F. H. af Chapman, 1768",
        "centres": "J. Davis after Thomas Tredgold, 1820", "screw": "Leonardo da Vinci, c. 1487–90", "bear": "Leonardo da Vinci, c. 1482–85",
        "wing": "Leonardo da Vinci, c. 1485–90", "fountain": "Agostino Ramelli, 1588", "furnaces": "Georgius Agricola, De re metallica, 1556",
        "peacocks": "al-Jazari, a copy of 1315", "dragon": "Roberto Valturio, 1472",
        "spring": "Leonardo da Vinci, c. 1493–97 · Biblioteca Nacional de España", "fusee": "Leonardo da Vinci, c. 1493–97 · Biblioteca Nacional de España",
        "twister": "Leonardo da Vinci, c. 1493–97 · Biblioteca Nacional de España", "sector": "Leonardo da Vinci, c. 1493–97 · Biblioteca Nacional de España",
        "hammers": "Leonardo da Vinci, c. 1493–97 · Biblioteca Nacional de España", "rack": "Leonardo da Vinci, c. 1493–97 · Biblioteca Nacional de España",
        "venuscomb": "Wenceslaus Hollar, 1644–52", "seaserpent": "after Conrad Gessner, 1613", "maze": "after G.-L. Le Rouge, 1776",
        "nautilus": "Wenceslaus Hollar, 1644–52", "horseskeleton": "George Stubbs, 1766", "clams": "Wenceslaus Hollar, 1644–52",
        "elephant": "after Conrad Gessner, 1551", "fujiatsea": "Hokusai, c. 1835", "garabit": "Gustave Eiffel, 1888", "crane": "H. Mutlow, 1802",
        "buddicom": "Armengaud aîné, 1862", "plough": "C. J. Light, 1852", "schooner": "Historic American Engineering Record, National Park Service, 2009",
        "allerton": "Henry Lord Gay, c. 1884", "neuilly": "Jean-Rodolphe Perronet, 1782", "sawmill": "Johannes van Zyl, 1734",
        "holt": "B. Holt, US patent, 1907", "b17": "R. J. Minshall, US design patent, 1935", "spitfire": "NACA Wartime Report L-334, 1942",
        "p80": "C. L. Johnson, US design patent, 1944", "a20": "E. H. Heinemann and E. J. Englebert, US design patent, 1939",
        "electra": "H. L. Hibbard, US design patent, 1934", "b24": "I. M. Laddon, US design patent, 1941",
        "mtb": "Föreningen Sveriges Flotta, 1946 · Sjöhistoriska museet, CC BY-SA 4.0", "craterlake": "J. H. Renshawe, US Geological Survey, c. 1914",
        "sognefjord": "M. T. Kingo and H. N. Bergh, 1874 · Kartverket", "iceland": "Þorvaldur Thoroddsen, 1901", "mississippi": "Harold N. Fisk, 1944",
        "yosemite": "attributed to Clarence King, c. 1870", "rexskull": "H. F. Osborn, 1912", "rex": "H. F. Osborn, drawn by L. M. Sterling, 1906",
        "stegosaurus": "O. C. Marsh, 1896", "triceratops": "O. C. Marsh, 1896", "ceratosaurus": "O. C. Marsh, 1896", "brontosaurus": "O. C. Marsh, 1896",
        "claosaurus": "O. C. Marsh, 1896", "iguanodonmarsh": "O. C. Marsh after G. A. Boulenger, 1896", "iguanodon": "British Museum (Natural History), 1905",
        "scelidosaurus": "British Museum (Natural History), 1905", "cryptocleidus": "C. W. Andrews, 1910", "plesiosaurus": "W. D. Conybeare, 1824",
        "struthiomimus": "H. F. Osborn, 1917", "pby": "US Navy handbook AN 01-5MA-2, 1945",
        "windmill": "Rembrandt, 1641", "shell": "Rembrandt, 1650", "sixbridge": "Rembrandt, 1645", "blacklion": "James McNeill Whistler, 1859",
        "eaglewharf": "James McNeill Whistler, 1859", "hirschvogel": "Augustin Hirschvogel, 1546", "breakers": "Mori Yūzan, Hamonshū, 1903",
        "curl": "Mori Yūzan, Hamonshū, 1903", "rapids": "Mori Yūzan, Hamonshū, 1903", "scales": "Mori Yūzan, Hamonshū, 1903", "spirals": "Mori Yūzan, Hamonshū, 1903",
        "sublimeeast": "W. H. Holmes, US Geological Survey, 1882", "sublimewest": "W. H. Holmes, US Geological Survey, 1882",
        "moon": "Johannes Hevelius, Selenographia, 1647 · ETH-Bibliothek Zürich", "laplata": "W. H. Holmes, Hayden's atlas of Colorado, 1877",
        "elk": "W. H. Holmes, Hayden's atlas of Colorado, 1877", "quartzite": "W. H. Holmes, Hayden's atlas of Colorado, 1877",
    ]
    /// The kinds Random can be kept to, in the order of the Random draws from menu after Everything: each picture's
    /// file is in one of them, which a test holds, so a new picture has to be given one.
    nonisolated static let kinds: [Set<String>] = [
        ["rhinoceros", "flea", "ant", "bear", "elephant", "seaserpent", "venuscomb", "nautilus", "clams", "horseskeleton", "rexskull", "rex", "stegosaurus",
         "triceratops", "ceratosaurus", "brontosaurus", "claosaurus", "iguanodonmarsh", "iguanodon", "scelidosaurus", "cryptocleidus", "plesiosaurus", "struthiomimus", "shell"],
        ["velocipede", "roadengine", "press", "waterworks", "telescope", "stjerneborg", "rotonda", "fanlight", "crystal", "centres", "screw", "wing", "fountain",
         "furnaces", "peacocks", "dragon", "spring", "fusee", "twister", "sector", "hammers", "rack", "garabit", "crane", "buddicom", "plough", "allerton", "neuilly",
         "sawmill", "holt"],
        ["flyer", "airship", "balloons", "cayley", "steamer", "draught", "schooner", "b17", "spitfire", "p80", "a20", "electra", "b24", "mtb", "pby"],
        ["pontneuf", "craterlake", "sognefjord", "iceland", "mississippi", "yosemite", "maze", "moon"],
        ["wave", "mishima", "kajikazawa", "fujiatsea", "polyhedra", "interlace", "stars", "bands", "windmill", "sixbridge", "blacklion", "eaglewharf", "hirschvogel",
         "breakers", "curl", "rapids", "scales", "spirals", "sublimeeast", "sublimewest", "laplata", "elk", "quartzite"],
    ]
    /// The Picture menu's order, which is not the one its picks are stored by: Random, then every picture by its
    /// name, a leading "The", "A" or "An" left out of the comparison. Worked out from the names, so a new picture
    /// needs no placing.
    nonisolated static let listed: [Int] = {
        func sorting(_ name: String) -> String { ["The ", "A ", "An "].first { name.hasPrefix($0) }.map { String(name.dropFirst($0.count)) } ?? name }
        return [0] + pictures.indices.sorted { sorting(pictures[$0].name).localizedStandardCompare(sorting(pictures[$1].name)) == .orderedAscending }.map { $0 + 1 }
    }()
    /// The pictures that are whole or not at all, by their files: cut off at a display's edges one would lose what
    /// makes it (the Airship, both rounded ends of its hull; the Elephant's back and feet; the Schooner's topmasts
    /// and keel; the Crawler Tractor's tail wheel; the T. rex Skull's crest and jaw, and the whole T. rex's skull),
    /// so it is fitted inside whatever Fill the screen says.
    nonisolated static let whole: Set = ["airship", "elephant", "schooner", "holt", "rexskull", "rex"]
    /// The pictures that are the better at the standard line, by their files, which Auto draws there; it draws every
    /// other fine, where an engraving's hatching, a skeleton's ribs and a plan's close lines come out as themselves and
    /// not as doubled lines and boxes. These nine are bold outline with little or no shading, or a source too soft
    /// for the fine line to add anything: Bourgoin's three interlaces, whose straight bands the fine line draws in
    /// small steps; the Aerial Screw and the Bear, the same blotches thinner with more stray marks; Mississippi
    /// Meanders, which picks up section lines and lettering fine; and Cayley's machine, the Elliptical Wing and the
    /// Crawler Tractor, no better fine. Judged from every picture at both widths, side by side at 1:1 (docs/etching.md).
    nonisolated static let bold: Set = ["interlace", "stars", "bands", "screw", "bear", "mississippi", "cayley", "spitfire", "holt"]
    /// Which picture: Random, a different one each time, or one of the set over and over. Picking one clears the
    /// screen for it there and then.
    nonisolated static let picture = Knob(key: "etching.picture", label: "Picture", range: 0...Double(pictures.count), standard: 0, section: "Drawing",
                                          format: .choice(["Random"] + pictures.map(\.name)), order: listed)
    /// What Random draws from: every picture, or one of the `kinds`. Listed only while the Picture is Random. The
    /// picture on the screen is finished whatever is picked; the next comes from the pick.
    nonisolated static let from = Knob(key: "etching.from", label: "Random draws from", range: 0...Double(kinds.count), standard: 0, section: "Drawing",
                                       format: .choice(["Everything", "Animals and fossils", "Machines and buildings", "Aircraft and ships", "Maps", "Art and patterns"]),
                                       shownWhen: "etching.picture", shownAt: 0)
    /// The line's width: the toy's own, about 1/700 of the screen's width, or half that, which holds twice the
    /// detail each way, takes about twice as long, and looks more like a fine pen than the toy (`etching-<file>-fine.route`);
    /// or Auto, the width that suits each picture (`bold`), which is the standard. Stored by place, so Auto is the
    /// last, and listed first.
    nonisolated static let detail = Knob(key: "etching.detail", label: "Detail", range: 0...2, standard: 2, section: "Drawing",
                                         format: .choice(["Standard", "Fine", "Auto"]), order: [2, 0, 1])
    /// Whether a picture is drawn with the fine line under a pick of the Detail menu.
    static func fine(_ picture: Int, detail: Int) -> Bool { detail == 1 || detail == 2 && !bold.contains(pictures[picture].file) || fineOnly[picture] }
    /// How many times faster than a careful hand: at 1 the stylus crosses a fortieth of the screen's width a
    /// second as it draws and a picture takes up to an hour and a half (three, fine; four for the one that is
    /// fine only); at the top the longest is done in about four minutes.
    nonisolated static let speed = Knob(key: "etching.speed", label: "Speed", range: 1...60, standard: 1, section: "Pace", format: .times,
                                        hiddenWhen: "etching.pace", hiddenAt: 1)
    /// What sets the pace: the Speed slider, each picture taking its own time and then giving way to the next; or the
    /// day, one picture a day (`Day`), begun at sunrise where the Mac is and finished at sunset, to stand through the
    /// night. The day's picture goes by the date (`dayPicture`). Speed, the hold and the next switch are the slider's
    /// pace's, and are not listed under the day's.
    nonisolated static let pacing = Knob(key: "etching.pace", label: "Pace", range: 0...1, standard: 0, section: "Pace", format: .choice(["By the Speed slider", "One picture a day"]))
    /// Whether the cycle's clock stands still while no display shows the wallpaper (covered, asleep, held on its
    /// frame), so that no picture is drawn unseen. Off unless turned on: as it comes the drawing goes by the wall clock.
    nonisolated static let seen = Knob(key: "etching.seen", label: "Draw only while I can see it", range: 0...1, standard: 0, section: "Pace", format: .toggle,
                                       hiddenWhen: "etching.pace", hiddenAt: 1)
    /// How long a finished picture is left to be looked at before it clears, whatever the Speed: one of `holds`.
    /// The two longest came with the review of 2026-11-23: at 30 seconds a picture an hour in the drawing is on
    /// show finished for under a hundredth of its time. Stored by place, so they are the last.
    nonisolated static let hold = Knob(key: "etching.hold", label: "Hold when finished", range: 0...5, standard: 1, section: "Pace",
                                       format: .choice(["10 seconds", "30 seconds", "1 minute", "5 minutes", "15 minutes", "1 hour"]), hiddenWhen: "etching.pace", hiddenAt: 1)
    /// The seconds each of that menu's picks stands for, and the picked one's.
    nonisolated static let holds = [10.0, 30, 60, 300, 900, 3600]
    private static var rest: Double { holds[Int(hold.value)] }
    /// What the picture is drawn on, one of `surfaces`: paper, unless another is picked. Stored by place.
    nonisolated static let surface = Knob(key: "etching.surface", label: "Surface", range: 0...Double(surfaces.count - 1), standard: 0, section: "Surface",
                                          format: .choice(surfaces.map(\.name)))
    /// Which of the surface's two tones: the light one, the dark one, whichever suits the system's appearance, or
    /// light by day and dark by night, by the real Sun where the Mac is. Light is the standard, as every mock-up
    /// was, whatever the system is in. The pick is stored by place, so a new one goes at the end.
    nonisolated static let screen = Knob(key: "etching.screen", label: "Screen", range: 0...3, standard: 0, section: "Surface",
                                         format: .choice(["Light", "Dark", "Match System", "Follow Day and Night"]))
    /// Where `shade` goes with the Sun at an altitude in degrees, for Follow Day and Night: 0, the light tone, from
    /// 6° above the horizon, and 1, the dark one, from 6° below. `tint` eases `shade`, so the ground's darkness is
    /// a smoothstep between the two, dusk takes about an hour, and nothing steps.
    nonisolated static func nightfall(sun altitude: Double) -> Double { min(max(0.5 - altitude / 12, 0), 1) }
    /// The Sun's altitude in degrees at a wall-clock moment, where the Mac is (a guess from the time zone, without
    /// leave to know), worked out as Flowing Gradient's is. `etching.sun` stands in for it, for the tests and for
    /// pictures.
    private static func sun(at wall: Double) -> Double {
        if let asked = UserDefaults.standard.object(forKey: "etching.sun") as? Double { return asked }
        let here = Location.shared.coordinate, jd = Sky.julianDate(Date(timeIntervalSinceReferenceDate: wall))
        return asin((Sky.horizonMatrix(jd: jd, latitude: here.latitude, longitude: here.longitude) * Sky.sun(jd)).z) * 180 / .pi
    }
    /// Whether the picture is scaled up until it covers the display, what is over cut off at the edges, or is
    /// fitted inside it below the menu bar, with bare ground left beside it or above and below.
    nonisolated static let fill = Knob(key: "etching.fill", label: "Fill the screen", range: 0...1, standard: 1, section: "Drawing", format: .toggle)
    /// Whether the picture's name and its maker's line (`by`) are lettered small at the lower left of the sheet, in
    /// the line's own colour, as a print carries its makers' names under the image. Off unless turned on.
    nonisolated static let caption = Knob(key: "etching.caption", label: "Caption", range: 0...1, standard: 0, section: "Drawing", format: .toggle)
    /// A picture's caption: its name, and who made it and when.
    nonisolated static func lettered(_ picture: Int) -> String {
        "\(pictures[picture].name.replacingOccurrences(of: " (Fine only)", with: "")) · \(by[pictures[picture].file] ?? "")"
    }
    /// How a finished picture goes: it fades, sooner in some places than others and leaving a ghost, as it always
    /// has; or it is undrawn, the clock run back over the same twelve seconds, shading first and outlines last, down
    /// to its first stroke, and leaves no ghost. Stored by place.
    nonisolated static let ending = Knob(key: "etching.ending", label: "When finished", range: 0...1, standard: 0, section: "Pace", format: .choice(["Fade", "Unravel"]))
    /// Whether the line arrives at its full strength and dries to the pale of a first pass over `drying` seconds of
    /// drawing, so that the eye can find the stylus: on a display 3,000 pixels across the line is two wide and grows
    /// eighty a second. Off unless turned on: it has not been judged in motion.
    nonisolated static let wet = Knob(key: "etching.wet", label: "Wet ink", range: 0...1, standard: 0, section: "Surface", format: .toggle)
    static let drying = 4.0
    /// Whether a desktop that comes back is shown the picture drawn again from a bare sheet up to where it stands, in
    /// `replaying` seconds, before it carries on. The drawing goes by the wall clock whether or not anyone can see
    /// it, and a desktop is covered most of the day: this way a glance at it shows the thing the wallpaper is about.
    nonisolated static let replay = Knob(key: "etching.replay", label: "Replay when the desktop comes back", range: 0...1, standard: 1, section: "Pace", format: .toggle)
    /// Seconds a replay takes; seconds without a frame (covered, asleep) after which the desktop counts as having
    /// come back; and the least seconds from one replay to the next, so that going from window to window does not
    /// play it each time.
    static let replaying = 3.0, away = 30.0, between = 300.0
    nonisolated static let knobs = [picture, from, detail, fill, caption, pacing, speed, hold, seen, ending, replay, surface, screen, wet]

    /// A surface to draw on, in its light tone and its dark one: the bare ground and the line gone over (sRGB, as
    /// shares of 255), and the ground's tooth (`source`): a pixel's own noise and the soft tooth, each as one
    /// standard deviation of the ground's level, and how far a fibre is from it. A dark ground's tooth is the
    /// greater share of it, to be about as many levels. On three of the dark tones the line is the lighter of the
    /// two: chalk on charcoal paper, and the white line of a blueprint.
    struct Surface: Sendable {
        typealias Tones = (light: SIMD3<Float>, dark: SIMD3<Float>)
        var name: String
        var ground: Tones, line: Tones, tooth: Tones
        /// What else each tone has, each from 0 for none (`u_look` in the shader): how far the tooth breaks the line,
        /// as it does chalk's; a metal's sheen; a ruled grid under the picture; and a glow round the line.
        var look: (light: SIMD4<Float>, dark: SIMD4<Float>) = (.zero, .zero)

        /// This surface a share of the way to another, for easing from the one to the other.
        func mixed(with other: Surface, _ share: Float) -> Surface {
            func mix(_ a: Tones, _ b: Tones) -> Tones { (simd_mix(a.light, b.light, SIMD3(repeating: share)), simd_mix(a.dark, b.dark, SIMD3(repeating: share))) }
            return Surface(name: other.name, ground: mix(ground, other.ground), line: mix(line, other.line), tooth: mix(tooth, other.tooth),
                           look: (simd_mix(look.light, other.look.light, SIMD4(repeating: share)), simd_mix(look.dark, other.look.dark, SIMD4(repeating: share))))
        }
    }
    /// The looks' places in `Surface.look`.
    nonisolated private static func look(chalk: Float = 0, metal: Float = 0, grid: Float = 0, glow: Float = 0) -> SIMD4<Float> { [chalk, metal, grid, glow] }
    nonisolated private static func tone(_ r: Float, _ g: Float, _ b: Float) -> SIMD3<Float> { SIMD3(r, g, b) / 255 }
    /// The surfaces, in the Surface menu's order, which is stored by place: a new one goes at the end. Powder is
    /// the toy's own screen, whose levels docs/etching.md measures against photos of the real one.
    ///
    /// The four after Powder came with the review of 2026-11-23, and with them the looks: the dark tones of Paper and
    /// Parchment are chalk, whose line the tooth breaks a little (a blueprint's white line is printed, and is not).
    /// Copper Plate is the two states of an etcher's plate: bitten and inked, black lines in polished copper, and
    /// before that under its dark ground, where the needle leaves bright copper. Slate is pencil on pale slate and
    /// chalk on a blackboard. Drafting Film has a ruled grid under the line. Phosphor is a trace on a dark tube,
    /// amber as its "light" tone and green as its dark one, with a glow, and its newest line the brightest.
    nonisolated static let surfaces = [
        Surface(name: "Paper", ground: (tone(236, 230, 216), tone(58, 56, 53)), line: (tone(36, 33, 31), tone(228, 224, 214)), tooth: ([0.009, 0.008, 0.025], [0.020, 0.024, 0.05]),
                look: (look(), look(chalk: 0.45))),
        Surface(name: "Parchment", ground: (tone(216, 199, 165), tone(74, 58, 42)), line: (tone(62, 42, 27), tone(232, 216, 184)), tooth: ([0.011, 0.010, 0.032], [0.020, 0.024, 0.05]),
                look: (look(), look(chalk: 0.45))),
        Surface(name: "Blueprint", ground: (tone(226, 232, 238), tone(24, 60, 116)), line: (tone(38, 72, 138), tone(232, 240, 248)), tooth: ([0.009, 0.008, 0.025], [0.020, 0.024, 0.05])),
        Surface(name: "Powder", ground: (tone(152, 154, 151), tone(104, 106, 104)), line: (tone(50, 52, 54), tone(34, 35, 37)), tooth: ([0.009, 0.008, 0.025], [0.013, 0.015, 0.035])),
        Surface(name: "Copper Plate", ground: (tone(206, 140, 98), tone(40, 32, 29)), line: (tone(34, 24, 20), tone(232, 158, 108)), tooth: ([0.006, 0.004, 0], [0.024, 0.028, 0]),
                look: (look(metal: 1), look(metal: 1))),
        Surface(name: "Slate", ground: (tone(190, 194, 192), tone(38, 44, 46)), line: (tone(56, 58, 62), tone(236, 234, 226)), tooth: ([0.010, 0.010, 0.012], [0.022, 0.026, 0.02]),
                look: (look(chalk: 0.35), look(chalk: 0.6))),
        Surface(name: "Drafting Film", ground: (tone(231, 236, 232), tone(28, 38, 50)), line: (tone(38, 42, 50), tone(226, 232, 240)), tooth: ([0.006, 0.006, 0], [0.014, 0.016, 0]),
                look: (look(grid: 1), look(grid: 1))),
        Surface(name: "Phosphor", ground: (tone(20, 14, 9), tone(8, 14, 10)), line: (tone(255, 178, 66), tone(104, 255, 156)), tooth: ([0.03, 0.03, 0], [0.03, 0.03, 0]),
                look: (look(glow: 1), look(glow: 1))),
    ]

    /// A picture's route at one of the two widths of line.
    private static func route(_ picture: Int, fine: Bool) -> Data? {
        try? Data(contentsOf: resource("etching-\(pictures[picture].file)\(fine || fineOnly[picture] ? "-fine" : "").route"))
    }
    /// Whether a picture ships with no route for the standard line, being a muddle at that width: it is drawn
    /// fine whatever Detail says, its name in the menu says so, and Random leaves it out while Detail is Standard.
    static let fineOnly: [Bool] = pictures.map { !FileManager.default.fileExists(atPath: resource("etching-\($0.file).route").path) }
    /// The pictures Random may draw under a pick of the Detail menu, and of Random draws from: all of them, but at
    /// Standard those with a route for that line, and of the one kind if one is picked.
    static func choices(detail: Int, from kind: Int = 0) -> [Int] {
        pictures.indices.filter { seconds[detail][$0] > 0 && (detail > 0 || !fineOnly[$0]) && (kind == 0 || kinds[kind - 1].contains(pictures[$0].file)) }
    }
    /// The next of Random's pictures: one of `deck`, the pictures not yet drawn in this pass, that is still among
    /// those `open` to it; or, once none is left, the first of a new pass through them all. So every picture comes
    /// before any comes twice, where a pick at random from all but the last left one in three of 83 pictures unseen
    /// after 83, three days of running, when there were 83. Nothing if none is open.
    static func dealt(from deck: inout [Int], open: [Int]) -> Int? {
        deck = deck.filter(open.contains)
        if deck.isEmpty { deck = open }
        guard let next = deck.randomElement() else { return nil }
        deck.removeAll { $0 == next }
        return next
    }
    /// What Settings says under the Picture menu while it is at Random: the picture on the screen, who made it, and
    /// how far along it is.
    nonisolated static func told(_ moment: Cycle.Moment) -> String {
        "\(lettered(moment.picture)) · \(moment.cleared > 0 ? "clearing" : moment.drawn >= 1 ? "finished" : "\(Int(moment.drawn * 100))% drawn")"
    }

    /// Screen widths the stylus crosses in a second at speed 1: an eighth of a turn of a dial a second on the toy.
    private static let pace = 1.0 / 40
    /// The share of the screen's height kept clear at the top: the menu bar's, which on a notched MacBook is 3.8%
    /// and would otherwise lie over the top of the picture's frame.
    nonisolated private static let bar = 0.04
    /// How long each picture takes at speed 1, in seconds, from its route's own clock, under each pick of the Detail
    /// menu: at the standard line's width, at the fine one's, and at its own; none for one that can't be read.
    static let seconds: [[Double]] = {
        let widths = [false, true].map { fine in
            pictures.indices.map { route($0, fine: fine).flatMap { LineRoute($0, walking: false) }.map { $0.clock / (Double($0.columns) * pace) } ?? 0 }
        }
        return widths + [pictures.indices.map { widths[fine($0, detail: 2) ? 1 : 0][$0] }]
    }()

    /// The textures' size for a display `across` by `down` pixels: a texel to each pixel up to a 4K display's, and
    /// past that a texel to a pixel and a half each way, which is softer by less than a pixel and keeps a 5K display's
    /// textures to 52 MB and a 6K one's to 72 (docs/etching.md, "Cost"). It was a texel to two pixels from 6.5 million
    /// pixels up until 2026-11-24, which took in the 16-inch MacBook Pro and every 4K display: their line was soft.
    nonisolated static func texels(across: Int, down: Int) -> (wide: Int, high: Int) {
        across * down > 9_000_000 ? (across * 2 / 3, down * 2 / 3) : (across, down)
    }

    /// Where a route's grid goes in textures `across` by `down` texels: the texels to a cell, the grid's top left
    /// corner in from the textures' own, and the texels at the top that the menu bar covers with line under them.
    /// Fitted, the whole grid is inside, below the menu bar's band and centred there (a frame, later, would give
    /// it a smaller rectangle here). Filling, the picture's own rectangle on the grid covers the textures, centred:
    /// what is over lies outside them, and its top is under the menu bar, and a step takes no time in either.
    /// The most a filled picture loses at each of two sides: a sixth, which is a little more than the most any loses
    /// on a 16 : 9 display (the Interlace, 15.9%). On a display of another shape, turned upright or twice as wide as
    /// it is high, a picture grown until it covered it kept the middle third of itself; it stops growing here and has
    /// bare ground beside it.
    nonisolated static let cut = 1.0 / 6
    /// Whether a picture fills the screen when Fill the screen is `asked` for: all do but those kept whole.
    nonisolated static func fills(_ picture: Int, asked: Bool) -> Bool { asked && !whole.contains(pictures[picture].file) }
    nonisolated static func placement(of route: LineRoute, across: Int, down: Int, fill: Bool) -> (scale: Double, dx: Double, dy: Double, covered: Double) {
        let (w, h) = (Double(across), Double(down)), rect = route.rect, top = bar * h
        guard fill else {
            let scale = min(w / Double(route.columns), (h - top) / Double(route.rows))
            return (scale, (w - Double(route.columns) * scale) / 2, top + (h - top - Double(route.rows) * scale) / 2, 0)
        }
        // (grown until it covers the display, or until it has lost `cut` of itself at each of two sides, whichever is first)
        let scale = min(max(w / Double(rect.w), h / Double(rect.h)), min(w / Double(rect.w), h / Double(rect.h)) / (1 - 2 * cut))
        return (scale, w / 2 - (Double(rect.x) + Double(rect.w) / 2) * scale, h / 2 - (Double(rect.y) + Double(rect.h) / 2) * scale, top)
    }

    /// Which picture is on the screen and how far along it is, by the wall clock: it is drawn, rests, clears, and
    /// the next begins. One of these is shared by every copy of the scene, each display and Settings' preview, and
    /// kept in the defaults, so that the picture goes on from where it was whatever builds a scene.
    struct Cycle: Equatable {
        /// The picture being drawn and the one before it, whose ghost is left, by their places in the set.
        var picture: Int, before: Int?
        /// The wall-clock moment, in seconds since the reference date, this picture would have been begun at speed
        /// `paced`, and the seconds it rests once drawn. Moving the Speed slider moves `began`, so the picture stays
        /// as far along as it is; another pick of the rest moves it only for a picture that is past resting.
        var began: Double, paced: Double, rested: Double
        /// The picture to follow, chosen as this one starts to clear so that every display clears to the same one.
        var following: Int?
        /// The Picture menu's pick when last looked at: 0 for Random.
        var picked: Int

        /// Seconds a clearing takes, whatever the speed: a soft fade, never a flash.
        static let clearing = 12.0
        /// Seconds of drawing, at speed 1, over which the ghost of the picture before fades away under the new one.
        static let ghosting = 360.0

        /// A moment of it: the picture and the one before; the share of it drawn; how far it has cleared (0 while
        /// it is drawn and rests); and the picture to follow, once it is clearing.
        struct Moment: Equatable {
            var picture: Int, before: Int?, drawn: Double, cleared: Double, following: Int?
        }

        /// The picture now takes `new` seconds at speed 1 where it took `old` (the other width of line): it stays
        /// the same share drawn, or as long rested.
        mutating func stretch(at wall: Double, from old: Double, to new: Double) {
            guard new != old else { return }
            let since = wall - began, drawing = old / paced
            began = since < drawing && drawing > 0 ? wall - since / drawing * new / paced : wall - new / paced - (since - drawing)
        }

        /// Moves on to the wall-clock moment `wall`, given the slider's speed, the seconds a finished picture rests,
        /// the menu's pick, each picture's seconds at speed 1 and a way to choose another picture than the one given.
        mutating func moment(at wall: Double, speed: Double, rest: Double, pick: Int, seconds: [Double], another: (Int) -> Int) -> Moment {
            func whole(_ picture: Int) -> Double { seconds[picture] / speed + rest + Self.clearing }
            if speed != paced { // as much is drawn, or as long rested, as was; it goes on from there at the new speed
                let since = wall - began, drawing = seconds[picture] / paced
                began = since < drawing ? wall - since * paced / speed : wall - seconds[picture] / speed - (since - drawing)
                paced = speed
            }
            if rest != rested { // a clearing goes on from where it is; a picture that has rested the new time clears from now
                let past = wall - began - seconds[picture] / speed
                if past >= rested { began += rested - rest } else if past > rest { began = wall - seconds[picture] / speed - rest }
                rested = rest
            }
            if pick != picked { // a picture picked by name follows at once: this one clears now
                picked = pick
                following = pick > 0 ? pick - 1 : nil
                let untilClearing = seconds[picture] / speed + rest
                if pick > 0, pick - 1 != picture, wall - began < untilClearing { began = wall - untilClearing }
            }
            var turns = 0
            while wall - began >= whole(picture) { // on to the next picture, as often as the clock says
                began += whole(picture)
                (before, picture, following) = (picture, following ?? (pick > 0 ? pick - 1 : another(picture)), nil)
                turns += 1
                if turns > 500 { began = wall } // away for weeks: begin afresh
            }
            let since = max(wall - began, 0), drawing = seconds[picture] / speed
            let cleared = min(max((since - drawing - rest) / Self.clearing, 0), 1)
            if cleared > 0, following == nil { following = pick > 0 ? pick - 1 : another(picture) }
            return Moment(picture: picture, before: before, drawn: drawing > 0 ? min(since / drawing, 1) : 1, cleared: cleared, following: cleared > 0 ? following : nil)
        }
    }

    /// A day of One picture a day: its number, the days since the reference date by the Mac's calendar, and the
    /// wall-clock moments of its sunrise and sunset where the Mac is. The picture is begun at sunrise and drawn evenly
    /// until sunset; finished, it stands through the night, and clears in the twelve seconds before the next sunrise.
    struct Day: Equatable {
        var number: Int, dawn: Double, dusk: Double
        var span: Double { max(dusk - dawn, 1) }

        /// The moment at `wall`, somewhere in this day, given each day's picture by its number.
        func moment(at wall: Double, picture: (Int) -> Int) -> Cycle.Moment {
            guard wall >= dawn else { // yesterday's still, until it clears for today's
                let cleared = min(max((wall - dawn + Cycle.clearing) / Cycle.clearing, 0), 1)
                return .init(picture: picture(number - 1), before: picture(number - 2), drawn: 1, cleared: cleared, following: cleared > 0 ? picture(number) : nil)
            }
            return .init(picture: picture(number), before: picture(number - 1), drawn: min((wall - dawn) / span, 1), cleared: 0, following: nil)
        }
    }
    /// The picture of the day numbered `number`, among `choices`: by the date alone, so the same on every Mac with the
    /// same settings, and every one of them before any comes again. The days go in passes of as many days as there
    /// are choices, each pass in an order shuffled by its own number; one that would begin on the picture the last
    /// ended on begins on its second.
    nonisolated static func dayPicture(_ number: Int, among choices: [Int]) -> Int {
        guard choices.count > 2 else { return choices.isEmpty ? 0 : choices[abs(number) % choices.count] }
        func order(_ pass: Int) -> [Int] {
            var seed = UInt64(bitPattern: Int64(pass)) &* 0x9E37_79B9_7F4A_7C15 &+ 0x2545_F491_4F6C_DD1D, dealt = choices
            for i in stride(from: dealt.count - 1, to: 0, by: -1) { // SplitMix64, as `LineRoute.grain` has it
                seed &+= 0x9E37_79B9_7F4A_7C15
                var z = seed
                z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
                z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
                dealt.swapAt(i, Int((z ^ (z >> 31)) % UInt64(i + 1)))
            }
            return dealt
        }
        let pass = Int((Double(number) / Double(choices.count)).rounded(.down))
        var mine = order(pass)
        if mine[0] == order(pass - 1)[choices.count - 1] { mine.swapAt(0, 1) }
        return mine[number - pass * choices.count]
    }
    /// The day `wall` is in, with its sunrise and sunset: where the Sun crosses 0.833° below the horizon, looked for
    /// every five minutes from midnight and placed between two looks. Where it never does both (a polar summer or
    /// winter, or a test's fixed Sun), six in the morning and eight in the evening. Worked out again every ten minutes.
    private static var today: (day: Day, at: Double)?
    static func day(at wall: Double) -> Day {
        let date = Date(timeIntervalSinceReferenceDate: wall), midnight = Calendar.current.startOfDay(for: date).timeIntervalSinceReferenceDate
        let number = Int(((midnight + Double(TimeZone.current.secondsFromGMT(for: date))) / 86400).rounded())
        if let today, today.day.number == number, abs(wall - today.at) < 600 { return today.day }
        var (dawn, dusk, was): (Double?, Double?, Double) = (nil, nil, sun(at: midnight))
        for step in 1...288 {
            let at = midnight + Double(step) * 300, now = sun(at: at), crossed = at - 300 * (now + 0.833) / (now - was)
            if was < -0.833, now >= -0.833, dawn == nil { dawn = crossed }
            if was >= -0.833, now < -0.833, dawn != nil, dusk == nil { dusk = crossed }
            was = now
        }
        let day = if let dawn, let dusk, dusk - dawn > 3600 { Day(number: number, dawn: dawn, dusk: dusk) } else { Day(number: number, dawn: midnight + 6 * 3600, dusk: midnight + 20 * 3600) }
        today = (day, wall)
        return day
    }
    /// The Speed the stylus goes at for a picture `seconds` long at speed 1: the slider's, or under One picture a day
    /// whatever fits the picture between sunrise and sunset.
    private static func going(_ seconds: Double, at wall: Double) -> Double { pacing.value > 0.5 ? max(seconds, 1) / day(at: wall).span : speed.value }

    /// The wall-clock moment a copy of the scene last asked for the cycle's moment, and when that was last saved
    /// (`etching.seenAt`, every fifteen seconds while Draw only while I can see it is on, for a relaunch).
    private static var seenAt: Double?, seenSaved = 0.0

    /// The one cycle every copy of the scene follows, the Detail menu's pick it was last worked out for, and what of
    /// it was last saved.
    private static var cycle: Cycle?, detailed: Int?, saved: (picture: Int, before: Int?, began: Double) = (-1, nil, .nan), status = ""

    /// The shared cycle's moment at `wall`, read from the defaults the first time and saved back whenever it moves
    /// to another picture or a setting moves it.
    private static func moment(at wall: Double) -> Cycle.Moment {
        let speed = Self.speed.value, pick = Int(Self.picture.value), defaults = UserDefaults.standard
        let detail = Int(Self.detail.value), seconds = Self.seconds[detail]
        func place(_ key: String) -> Int? { defaults.string(forKey: key).flatMap { file in pictures.firstIndex { $0.file == file } } }
        func tell(_ moment: Cycle.Moment) -> Cycle.Moment {
            if told(moment) != status { // (a hundred and two lines to a picture)
                status = told(moment)
                defaults.set(status, forKey: "etching.status")
            }
            return moment
        }
        if pacing.value > 0.5 { // one picture a day: by the date and the Sun alone, with nothing kept
            let open = choices(detail: detail, from: Int(from.value))
            return tell(day(at: wall).moment(at: wall) { pick > 0 ? pick - 1 : dayPicture($0, among: open) })
        }
        // Random deals from a deck, kept by the pictures' files (`etching.deck`, a hundred short names at the most).
        func another(than picture: Int) -> Int {
            var deck = (defaults.string(forKey: "etching.deck") ?? "").split(separator: ",").compactMap { file in pictures.firstIndex { $0.file == file } }
            let next = dealt(from: &deck, open: choices(detail: detail, from: Int(from.value)).filter { $0 != picture })
            defaults.set(deck.map { pictures[$0].file }.joined(separator: ","), forKey: "etching.deck")
            return next ?? picture
        }
        if cycle == nil {
            if let picture = place("etching.drawing"), let began = defaults.object(forKey: "etching.began") as? Double {
                cycle = Cycle(picture: picture, before: place("etching.before"), began: began, paced: speed, rested: rest, following: nil, picked: pick)
            } else {
                cycle = Cycle(picture: pick > 0 ? pick - 1 : another(than: -1), before: nil, began: wall, paced: speed, rested: rest, following: nil, picked: pick)
            }
        }
        // Draw only while I can see it: the time since a copy of the scene last asked, if more than a frame or two
        // (every display covered or asleep, or the app not running), is time the picture was not seen, and comes off.
        if seen.value > 0.5 {
            if let last = seenAt ?? defaults.object(forKey: "etching.seenAt") as? Double, wall - last > 2 { cycle!.began += wall - last }
            if wall - seenSaved > 15 { (seenSaved, _) = (wall, defaults.set(wall, forKey: "etching.seenAt")) }
        } else if seenSaved != 0 {
            (seenSaved, _) = (0, defaults.removeObject(forKey: "etching.seenAt"))
        }
        seenAt = wall
        if let was = detailed, was != detail { cycle!.stretch(at: wall, from: Self.seconds[was][cycle!.picture], to: seconds[cycle!.picture]) }
        detailed = detail
        let moment = cycle!.moment(at: wall, speed: speed, rest: rest, pick: pick, seconds: seconds, another: another)
        if cycle!.picture != saved.picture || cycle!.before != saved.before || cycle!.began != saved.began {
            saved = (cycle!.picture, cycle!.before, cycle!.began)
            defaults.set(pictures[cycle!.picture].file, forKey: "etching.drawing")
            defaults.set(cycle!.before.map { pictures[$0].file } ?? "", forKey: "etching.before")
            defaults.set(cycle!.began, forKey: "etching.began")
        }
        return tell(moment)
    }

    /// A stamped route, handed from the thread that made it to the scene's next frame.
    private final class Landing: Sendable {
        private let stamped = Mutex<LineRoute.Stamped?>(nil), ready = DispatchSemaphore(value: 0)
        func arrive(_ made: LineRoute.Stamped?) { stamped.withLock { $0 = made }; ready.signal() }
        /// What has arrived, once. `waiting` holds the caller until it has: for the render tests, which draw their
        /// frames faster than a picture can be stamped.
        func take(waiting: Bool) -> LineRoute.Stamped? {
            if waiting { ready.wait(); ready.signal() }
            return stamped.withLock { made in defer { made = nil }; return made }
        }
    }

    /// What a pair of textures holds: a picture's line and the ghost of the one before it, each at the width the
    /// Detail menu's pick gives it, fitted or filling.
    private struct Held: Equatable {
        var picture: Int, ghost: Int?, detail: Int, fill: Bool
    }

    private let sprite = SKSpriteNode()
    /// The caption (`caption`), lettered over the sprite's lower left corner.
    private let lettering = SKLabelNode(fontNamed: "Baskerville-Italic")
    private let clock = SKUniform(name: "u_clock", float: 0), show = SKUniform(name: "u_show", float: 0), clear = SKUniform(name: "u_clear", float: 0)
    /// How much of the ghost is left.
    private let ghost = SKUniform(name: "u_ghost", float: 1)
    private let texels = SKUniform(name: "u_tex", vectorFloat2: [1, 1])
    /// How long the line stays wet, in the clock's units: none unless Wet ink is on.
    private let wetness = SKUniform(name: "u_wet", float: 0)
    /// A texel that was never drawn and holds no ghost, until a route is stamped.
    private let when = SKUniform(name: "u_when", texture: SKTexture(data: Data([255, 255, 255, 0]), size: CGSize(width: 1, height: 1)))
    private let more = SKUniform(name: "u_more", texture: SKTexture(data: Data([255, 255, 0, 255]), size: CGSize(width: 1, height: 1))) // (never gone over, no ghost)
    /// The bare ground, the line gone over, and the ground's tooth, as `tint` sets them.
    private let ground = SKUniform(name: "u_ground", vectorFloat3: .zero), ink = SKUniform(name: "u_ink", vectorFloat3: .zero), tooth = SKUniform(name: "u_tooth", vectorFloat3: .zero)
    /// The surface's looks (`Surface.look`): chalk, metal, grid and glow.
    private let look = SKUniform(name: "u_look", vectorFloat4: .zero)
    /// The looks that cost a frame something, which a shader has only if its surface does (`dress`).
    struct Looks: OptionSet {
        let rawValue: Int
        static let metal = Looks(rawValue: 1), grid = Looks(rawValue: 2), glow = Looks(rawValue: 4)
    }
    /// Every uniform, for the next shader built; whether the textures have fewer texels than the display has pixels;
    /// and the looks the sprite's shader was built with.
    private var uniforms: [SKUniform] = [], spread = false, dressed: Looks?
    /// The textures' size, and the grid's fit in them: texels to a cell of the standard grid of 1024 by 640.
    private var wide = 1, high = 1
    /// What the textures hold; this picture's cover, at their size, for the next one's ghost; a stamp being made;
    /// and one made ahead for the picture to follow.
    private var held: Held?, cover: Data?, stamping: (of: Held, landing: Landing)?, made: (of: Held, stamped: LineRoute.Stamped)?
    /// The wall-clock moment the picture last went in on a bare screen: it fades up from there.
    private var shownAt: Double?, bare = true
    /// The wall-clock moment the picture on the screen stopped being the cycle's, part-way through: it fades out from
    /// there, as it stands, and the cycle's goes in after it. None when one picture hands over to the next cleared.
    private var hiddenAt: Double?, stoodCleared = 0.0
    /// A replay (`replay`): the wall-clock moment the one that is running began, whether one is waiting for its
    /// picture's textures, and when the last began.
    private var replayFrom: Double?, replayDue = false, replayed: Double?
    /// What the shader was last given: the share of the picture drawn, and how far the picture is faded up. For the tests.
    var given: (drawn: Double, show: Double) { (Double(clock.floatValue) * 256 / LineRoute.end, Double(show.floatValue)) }
    /// 20 fps on battery while the line is drawn (its tip goes 76 px a second, 3.8 a frame at 20); 10 once the
    /// picture is done, through its rest and its 12 s clearing, where nothing moves but fades. None above Speed 1.5,
    /// where the tip would jump (30 pixels a frame at Speed 8), nor through anything that moves faster (`rates`).
    var batteryRate: Int? = 20 { didSet { batteryRateChanged(from: oldValue) } }
    /// And on mains power 30 while the line is drawn at Speed 1, where the tip goes 1.3 to 1.8 pixels a frame at 60
    /// and under one at 120: at 30 it goes 2.5 to 3.6, less than the 3.8 the battery's 20 was judged by. 10 while a
    /// finished picture rests (`rates`).
    private(set) var mainsRate: Int? = 30 { didSet { if mainsRate != oldValue { NotificationCenter.default.post(name: .batteryRateChanged, object: self) } } }
    /// The most frames a second the picture can show, on battery and on mains power, none where it wants all there
    /// are. `moving` is a replay, an unravelling, a change of tone or of surface, or a picture fading up or out; a picture
    /// resting has nothing moving at all; one clearing is a twelve-second fade; and one being drawn needs them by how
    /// fast the tip goes, which is the Speed: at 1 it crosses 76 to 109 pixels a second on a 14-inch screen.
    nonisolated static func rates(speed: Double, drawn: Double, cleared: Double, moving: Bool) -> (battery: Int?, mains: Int?) {
        if moving { return (nil, nil) }
        if cleared > 0 { return (10, 30) }
        if drawn >= 1 { return (10, 10) }
        return speed <= 1.5 ? (20, 30) : speed <= 3 ? (nil, 60) : (nil, nil)
    }
    /// What the tests and the pictures of it ask for as a scene is built: the share drawn (`etching.drawn`), how
    /// far cleared (`etching.cleared`), and whether another picture's ghost lies under it (`etching.ghost`).
    /// With any of them the scene keeps a cycle of its own, begun at its first frame, and saves nothing.
    private var asked: (drawn: Double, cleared: Double, ghost: Bool)?, own: Cycle?
    /// How far the ground is from its light tone, 0, to its dark one, 1, on its way to the one Settings asks for;
    /// how far the line is, which crosses by itself (`update`); and the system's appearance, watched, for Match
    /// System.
    private var shade = 0.0, inked = 0.0, dark = false, appearance: NSKeyValueObservation?, lastWall: Double?
    /// Whether the ground or the line is on its way to another tone or surface: a held view is kept going until it is there.
    private var easing = false
    /// The surface on the screen, which is the one picked in Settings but for the two seconds after another is
    /// picked: then it is part of the way there (`turned`, from 0 to 1) from what was on the screen at that moment.
    private var shown = surfaces[0], from = surfaces[0], picked = 0, turned = 1.0
    /// For Follow Day and Night: where the Sun last put the shade, the wall-clock moment it was looked up (none
    /// while another pick is the one chosen), and whether the Mac has been asked where it is.
    private var night = 0.0, sunAt: Double?, located = false
    /// The shade Settings asks for: Light's or Dark's, Dark Mode's under Match System, or the Sun's.
    private var wanted: Double {
        switch Int(Self.screen.value) {
        case 0: 0
        case 1: 1
        case 2: dark ? 1 : 0
        default: night
        }
    }

    private static let grain: SKTexture = {
        let tile = SKTexture(data: LineRoute.grain(), size: CGSize(width: 512, height: 512))
        tile.filteringMode = .linear
        return tile
    }()

    override func sceneDidLoad() {
        picked = min(Int(Self.surface.value), Self.surfaces.count - 1)
        (shown, from) = (Self.surfaces[picked], Self.surfaces[picked])
        dark = systemIsDark
        night = Self.screen.value > 2.5 ? Self.nightfall(sun: Self.sun(at: Date.timeIntervalSinceReferenceDate)) : 0
        shade = wanted
        inked = shade > 0.5 ? 1 : 0
        tint()
        appearance = NSApplication.shared.observe(\.effectiveAppearance) { [weak self] _, _ in MainActor.assumeIsolated { self?.dark = systemIsDark } }
        let factor = NSScreen.screens.first { $0.frame.size == size }?.backingScaleFactor ?? 2
        let pixels = SIMD2(Double(size.width * factor).rounded(), Double(size.height * factor).rounded())
        (wide, high) = Self.texels(across: Int(pixels.x), down: Int(pixels.y))
        sprite.size = size
        sprite.anchorPoint = .zero
        spread = wide != Int(pixels.x)
        uniforms = [SKUniform(name: "u_px", vectorFloat2: [Float(pixels.x), Float(pixels.y)]), SKUniform(name: "u_grain", texture: Self.grain),
                    texels, when, more, clock, show, clear, ghost, ground, ink, tooth, wetness, look]
        dress()
        addChild(sprite)
        lettering.fontSize = min(max(size.width / 115, 10), 15)
        (lettering.horizontalAlignmentMode, lettering.verticalAlignmentMode) = (.left, .baseline)
        (lettering.position, lettering.zPosition, lettering.alpha) = (CGPoint(x: lettering.fontSize * 2.2, y: lettering.fontSize * 1.6), 1, 0)
        addChild(lettering)

        let defaults = UserDefaults.standard, hooks = ["etching.drawn", "etching.cleared", "etching.ghost"].map { defaults.object(forKey: $0) as? Double }
        if hooks.contains(where: { $0 != nil }) { asked = (min(max(hooks[0] ?? 0, 0), 1), min(max(hooks[1] ?? 0, 0), 1), (hooks[2] ?? 0) > 0.5) }
    }

    /// Gives the sprite the shader for the surface on the screen: the one with that surface's looks written into it
    /// and no others. Part-way from one surface to another it has both's. Building one is a few milliseconds, at a
    /// change of Surface.
    private func dress() {
        let has = simd_max(shown.look.light, shown.look.dark), needed = Looks(rawValue: (has.y > 0 ? 1 : 0) | (has.z > 0 ? 2 : 0) | (has.w > 0 ? 4 : 0))
        guard needed != dressed else { return }
        dressed = needed
        sprite.shader = SKShader(source: shaderCommon + Self.source(spread: spread, looks: needed), uniforms: uniforms)
    }

    /// Asks where the Mac is, once, and only while the Screen follows the Sun: the first time, macOS asks leave.
    private func locate() {
        guard !located, view != nil, Self.screen.value > 2.5 || Self.pacing.value > 0.5 else { return }
        located = true
        Location.shared.start()
    }

    override func didMove(to view: SKView) { locate() }

    /// The ground, its tooth and the line, for the surface on the screen and where each is between its two tones.
    private func tint() {
        func eased(_ tones: Surface.Tones, _ along: Double) -> SIMD3<Float> { simd_mix(tones.light, tones.dark, SIMD3(repeating: Float(simd_smoothstep(0, 1, along)))) }
        ground.vectorFloat3Value = eased(shown.ground, shade)
        tooth.vectorFloat3Value = eased(shown.tooth, shade)
        ink.vectorFloat3Value = eased(shown.line, inked)
        look.vectorFloat4Value = simd_mix(shown.look.light, shown.look.dark, SIMD4(repeating: Float(simd_smoothstep(0, 1, shade))))
        let line = ink.vectorFloat3Value
        lettering.fontColor = NSColor(srgbRed: CGFloat(line.x), green: CGFloat(line.y), blue: CGFloat(line.z), alpha: 1)
    }

    /// Starts stamping a picture's route over its ghost, off the main thread. The ghost's cover is the one the
    /// scene has if that picture is on the screen now; otherwise its route is stamped first, for the cover alone.
    private func stamp(_ wanted: Held) {
        let landing = Landing(), (across, down) = (wide, high)
        let places = [wanted.picture, wanted.ghost], files = places.map { place in place.flatMap { Self.route($0, fine: Self.fine($0, detail: wanted.detail)) } }
        let known = wanted.ghost == held?.picture && wanted.detail == held?.detail && wanted.fill == held?.fill ? cover : nil
        stamping = (wanted, landing)
        Task.detached(priority: .userInitiated) {
            func stamped(_ which: Int, over ghost: Data?) -> LineRoute.Stamped? {
                guard let place = places[which], let route = files[which].flatMap({ LineRoute($0) }) else { return nil }
                let at = Self.placement(of: route, across: across, down: down, fill: Self.fills(place, asked: wanted.fill))
                return route.stamp(width: across, height: down, scale: at.scale, dx: at.dx, dy: at.dy, covered: at.covered, over: ghost)
            }
            landing.arrive(stamped(0, over: known ?? stamped(1, over: nil)?.cover))
            // A view held on its frame (Low Power Mode, Pause) draws for half a second after it is given a scene, and
            // two stamps and the fade can take longer (0.36 to 0.45 s and 0.4 s, for a dense pair on a 14-inch screen):
            // it was held bare, or faint. So it is set going again from here, since a held view calls no `update`.
            await MainActor.run { [weak self] in
                if let view = self?.view as? WallpaperView, view.frozen { view.wake(for: 0.6) }
            }
        }
    }

    override func update(_ currentTime: TimeInterval) {
        // The wall's clock, by way of the frame's own time: the two run together, but the tests' frames come
        // faster than real ones and their pictures have to be of their own moments.
        let wall = currentTime + Date.timeIntervalSinceReferenceDate - ProcessInfo.processInfo.systemUptime
        let passed = min(max(wall - (lastWall ?? wall), 0), 0.1)
        // A desktop come back, or a scene's first frame in a view: the picture is played from a bare sheet (not in the
        // render tests, which have no view, nor in a view held on its frame, where it would stop part-way).
        if wall - (lastWall ?? -.infinity) > Self.away, view != nil, (view as? WallpaperView)?.frozen != true, Self.replay.value > 0.5,
           wall - (replayed ?? -.infinity) > Self.between { replayDue = true }
        lastWall = wall
        if Self.screen.value < 2.5 {
            sunAt = nil
        } else if wall - (sunAt ?? -.infinity) >= 30 { // in which the Sun climbs or sinks an eighth of a degree at the most
            locate()
            (night, sunAt) = (Self.nightfall(sun: Self.sun(at: wall)), wall)
        }
        // To another tone, or another surface, over two seconds, under the picture, as Meander goes to the system's
        // other mode. The ground goes by the shade. The line has its own way across, to the dark tone's once the
        // shade is past a half and to the light tone's short of it: on three surfaces it is darker than the ground
        // in one tone and lighter in the other, and going by the shade it would be the ground's own colour, and the
        // picture gone, half-way through, which at dusk is a quarter of an hour.
        // ponytail: crossing, the line still passes through the ground's colour, for an instant of its two seconds;
        // take it round by another colour, or dip the whole picture, if that blink is ever seen at sunset.
        func toward(_ aim: Double, from value: Double) -> Double { abs(aim - value) <= passed / 2 ? aim : value + (aim > value ? passed / 2 : -passed / 2) }
        let chosen = min(Int(Self.surface.value), Self.surfaces.count - 1), lined = shade > 0.5 ? 1.0 : 0.0
        if chosen != picked { (from, picked, turned) = (shown, chosen, 0) }
        if shade != wanted || inked != lined || turned < 1 {
            // (a held view is given half a second to draw a change of appearance; the ground takes two, and the line,
            // which sets out half-way through, three)
            if !easing, let view = view as? WallpaperView, view.frozen { view.wake(for: 3.2) }
            easing = true
            (shade, inked, turned) = (toward(wanted, from: shade), toward(lined, from: inked), toward(1, from: turned))
            shown = from.mixed(with: Self.surfaces[picked], Float(simd_smoothstep(0, 1, turned)))
            tint()
            dress()
        } else {
            easing = false
        }

        let speed = Self.speed.value, rest = Self.rest, pick = Int(Self.picture.value), detail = Int(Self.detail.value), seconds = Self.seconds[detail]
        if let asked, own == nil {
            let picture = pick > 0 ? pick - 1 : 0, count = Self.pictures.count, drawing = seconds[picture] / speed
            let since = asked.cleared > 0 ? drawing + rest + asked.cleared * Cycle.clearing : asked.drawn * drawing
            own = Cycle(picture: picture, before: asked.ghost ? (picture + 1) % count : nil, began: wall - since, paced: speed, rested: rest,
                        following: asked.cleared > 0 ? (picture + 2) % count : nil, picked: pick)
        }
        let moment = own?.moment(at: wall, speed: speed, rest: rest, pick: pick, seconds: seconds) { ($0 + 1) % Self.pictures.count } ?? Self.moment(at: wall)
        let going = own == nil ? Self.going(seconds[moment.picture], at: wall) : speed // (the day's pace, under One picture a day)
        if Self.pacing.value > 0.5 { locate() }

        // The textures for this moment, and, once the picture is clearing, the ones for the picture to follow, so
        // that it can begin on the frame the clearing ends.
        let fill = Self.fill.value > 0.5
        let now = Held(picture: moment.picture, ghost: moment.before, detail: detail, fill: fill), next = moment.following.map { Held(picture: $0, ghost: moment.picture, detail: detail, fill: fill) }
        if let job = stamping, let stamped = job.landing.take(waiting: view == nil && job.of == now) {
            (made, stamping) = ((job.of, stamped), nil)
        }
        if held != now, let ready = made, ready.of == now, wall - (hiddenAt ?? -.infinity) >= 0.25 {
            when.textureValue = SKTexture(data: ready.stamped.when, size: CGSize(width: ready.stamped.width, height: ready.stamped.height))
            more.textureValue = SKTexture(data: ready.stamped.more, size: CGSize(width: ready.stamped.width, height: ready.stamped.height))
            texels.vectorFloat2Value = [Float(ready.stamped.width), Float(ready.stamped.height)]
            (held, cover, made) = (now, ready.stamped.cover, nil)
            lettering.text = Self.lettered(now.picture)
            if bare { shownAt = wall }
            if let view = view as? WallpaperView, view.frozen { view.wake(for: 0.5) } // (a held view, for the fade: see `stamp`)
        }
        if let wanted = held != now ? now : next, stamping?.of != wanted, made?.of != wanted { stamp(wanted) }
        // (the same picture at the other width of line, or the other fit, stays up, as far drawn, until its own textures land)
        // The picture on the screen is no longer the cycle's, which moved on while nothing was drawn (a desktop covered
        // for an hour, a Mac asleep): it fades out as it stands, over a quarter of a second, where it cut to a bare
        // sheet. One picture handing over to the next, cleared, does so at once, as it always did.
        let stood = !bare
        bare = held?.picture != now.picture || held?.ghost != now.ghost
        if bare, stood { hiddenAt = stoodCleared < 0.98 ? wall : nil }
        if !bare { hiddenAt = nil }

        var drawn = moment.drawn
        if replayDue, !bare {
            (replayDue, replayFrom) = (false, moment.cleared == 0 && drawn > 0.01 ? wall : nil)
            if replayFrom != nil { replayed = wall }
        }
        if let from = replayFrom {
            let along = (wall - from) / Self.replaying
            if along < 1 { drawn *= simd_smoothstep(0, 1, along) } else { replayFrom = nil }
        }
        // Unravelled, a finished picture is undrawn through its clearing's twelve seconds, and neither it nor the next
        // has a ghost: there is no powder to have kept one.
        let unravel = Self.ending.value > 0.5
        if unravel, moment.cleared > 0 { drawn *= 1 - simd_smoothstep(0, 1, moment.cleared) }
        let moving = replayFrom != nil || unravel && moment.cleared > 0 || easing || wall - (shownAt ?? -.infinity) < 0.5 || hiddenAt != nil
        (batteryRate, mainsRate) = Self.rates(speed: going, drawn: moment.drawn, cleared: moment.cleared, moving: moving)
        if !bare { // (a picture fading out keeps the moment it stood at)
            clock.floatValue = Float(drawn * LineRoute.end / 256)
            clear.floatValue = unravel ? 0 : Float(moment.cleared)
            ghost.floatValue = unravel ? 0 : Float(1 - simd_smoothstep(0, 1, moment.drawn * seconds[moment.picture] / Cycle.ghosting))
            stoodCleared = moment.cleared
            // (a glowing trace's newest line is its brightest, whatever Wet ink says, and stays so twice as long)
            let glows = Double(look.vectorFloat4Value.w), wetFor = max(Self.wet.value > 0.5 ? Self.drying : 0, glows * Self.drying * 2)
            wetness.floatValue = Float(wetFor * going / max(seconds[moment.picture], 1) * LineRoute.end / 256)
        }
        show.floatValue = bare ? Float(1 - min(max((wall - (hiddenAt ?? -.infinity)) / 0.25, 0), 1))
            : replayFrom != nil ? 1 : Float(simd_smoothstep(0, 1, (wall - (shownAt ?? wall)) / 0.4))
        lettering.alpha = Self.caption.value > 0.5 ? CGFloat(show.floatValue) * CGFloat(1 - stoodCleared) * 0.72 : 0
    }

    /// The shader: the textures of when each texel is first drawn and gone over again, against the clock, on the
    /// ground. A texture a shader reads is smoothed whatever its filtering is set to, and a time smoothed between
    /// a drawn texel and a bare one is a time when nothing happened, so every read is at a texel's centre. With a
    /// texel to each pixel that is one read of each texture; with fewer texels than pixels (`spread`) it is the four
    /// round the pixel, each compared with the clock on its own and only then mixed.
    private static func source(spread: Bool, looks: Looks) -> String {
        let read = spread ? """
            vec2 q = v_tex_coord * u_tex - 0.5, f = fract(q), b = floor(q);
            float line = 0.0, cover = 0.0, ghost = 0.0;
            for (float j = 0.0; j < 1.5; j += 1.0) {
                for (float i = 0.0; i < 1.5; i += 1.0) {
                    vec2 tc = (clamp(b + vec2(i, j), vec2(0.0), u_tex - 1.0) + 0.5) / u_tex;
                    vec4 w = texture2D(u_when, tc), m = texture2D(u_more, tc);
                    float share = mix(1.0 - f.x, f.x, i) * mix(1.0 - f.y, f.y, j);
                    float drawn = step(when24(w), u_clock), fresh = drawn * clamp(u_wet - u_clock + when24(w), 0.0, u_wet) / max(u_wet, 0.000001);
                    line += share * w.a * (0.62 * drawn + 0.38 * max(step(again24(m), u_clock), fresh));
                    cover += share * w.a;
                    ghost += share * m.b;
                }
            }
        """ : """
            vec2 tc = (floor(v_tex_coord * u_tex) + 0.5) / u_tex;
            vec4 w = texture2D(u_when, tc), m = texture2D(u_more, tc);
            // (wet, a line just drawn is at its full strength for u_wet of the clock, drying to the pale of one pass)
            float drawn = step(when24(w), u_clock), fresh = drawn * clamp(u_wet - u_clock + when24(w), 0.0, u_wet) / max(u_wet, 0.000001);
            float line = w.a * (0.62 * drawn + 0.38 * max(step(again24(m), u_clock), fresh));
            float cover = w.a, ghost = m.b;
        """
        // The looks' own lines, written into the source only for a surface that has them: left in behind a test of
        // `u_look`, the eight reads of the glow were made on every surface, and a frame on Paper cost 0.57 ms for 0.30.
        // The glow reads eight texels, or four where the picture is already read four times a pixel (a 5K display).
        let taps = spread ? 4 : 8
        let grid = """
            vec2 fine = abs(fract((px + 0.5) / 48.0 + 0.5) - 0.5) * 48.0, coarse = abs(fract((px + 0.5) / 240.0 + 0.5) - 0.5) * 240.0;
            float ruled = u_look.z * 0.09 * (max(step(fine.x, 0.75), step(fine.y, 0.75)) + max(step(coarse.x, 0.75), step(coarse.y, 0.75)));
            tone = mix(mix(u_ground, u_ink, ruled), u_ink, a);
        """, metal = """
            float band = (v_tex_coord.x * 0.8 + v_tex_coord.y - 0.95) * 3.0;
            float polish = (texture2D(u_grain, vec2(px.x / 4096.0, (px.y + 0.5) / 512.0)).r - 0.5) * 0.10 + (n.w - 0.5) * 0.02;
            float sheen = u_look.y * (0.10 * (v_tex_coord.y - v_tex_coord.x) + 0.07 * exp(-band * band) + polish);
            tone += max(u_ground, u_ink) * sheen * (u_ground.r > u_ink.r ? 1.0 - a : a);
        """, glow = """
            float halo = 0.0;
            vec2 here = floor(v_tex_coord * u_tex), per = u_tex / u_px;
            for (float k = 0.0; k < \(taps).0 - 0.5; k += 1.0) {
                vec2 off = vec2(cos(k * 6.2832 / \(taps).0), sin(k * 6.2832 / \(taps).0)) * (mod(k, 2.0) < 0.5 ? 3.0 : 6.5) * per;
                vec4 t = texture2D(u_when, (clamp(here + floor(off + 0.5), vec2(0.0), u_tex - 1.0) + 0.5) / u_tex);
                halo += t.a * step(when24(t), u_clock);
            }
            tone += u_ink * u_look.w * 0.5 * (halo / \(taps).0) * (1.0 - a) * (1.0 - gone) * u_show;
        """
        return """
        // When a texel was first drawn, from three of its bytes, in 65,536ths of the picture's clock to a 256th of
        // one; and when it was gone over again, the same from the other texture's (its blue is the ghost).
        float when24(vec4 w) { return floor(w.r * 255.0 + 0.5) * 256.0 + floor(w.g * 255.0 + 0.5) + floor(w.b * 255.0 + 0.5) / 256.0; }
        float again24(vec4 m) { return floor(m.r * 255.0 + 0.5) * 256.0 + floor(m.g * 255.0 + 0.5) + floor(m.a * 255.0 + 0.5) / 256.0; }

        void main() {
        \(read)
            // The ground's tooth, at the display's own pixels whatever their size, so nothing in it is ever
            // magnified: a pixel's own noise; a soft tooth two or three pixels across; and sparse fibres a pixel
            // wide, one to a cell of each of two lattices of unlike pitch. The soft tooth is the grain tile's red,
            // read a texel to a pixel, twice, and from another part of the tile in each cell of each lattice, so
            // that nothing repeats. A pixel far from its cell's fibre skips the working out: most of them, and
            // half the cost. Nothing is larger than a fibre but the light from the upper left, of 2% each way.
            vec2 px = floor(v_tex_coord * u_px), at = px + 0.5, cell = floor(at / 53.0);
            vec4 n = hash42(px), h = hash42(cell + 17.0);
            float soft = texture2D(u_grain, (mod(px + floor(h.zw * 512.0), 512.0) + 0.5) / 512.0).r - 1.004, fibres = 0.0;
            vec2 d = at - (cell + 0.16 + 0.68 * h.xy) * 53.0;
            if (dot(d, d) < 72.0) {
                vec2 along = normalize(vec2(h.z, fract(h.z * 64.0)) - 0.5);
                float reach = 3.0 + 4.0 * fract(h.w * 16.0);
                fibres += (step(0.5, h.w) * 2.0 - 1.0) * max(0.0, 1.0 - length(d - along * clamp(dot(d, along), -reach, reach)));
            }
            at += 400.0;
            cell = floor(at / 61.0);
            h = hash42(cell + 130.0);
            soft += texture2D(u_grain, (mod(px + floor(h.zw * 512.0), 512.0) + 0.5) / 512.0).r;
            d = at - (cell + 0.16 + 0.68 * h.xy) * 61.0;
            if (dot(d, d) < 72.0) {
                vec2 along = normalize(vec2(h.z, fract(h.z * 64.0)) - 0.5);
                float reach = 3.0 + 4.0 * fract(h.w * 16.0);
                fibres += (step(0.5, h.w) * 2.0 - 1.0) * max(0.0, 1.0 - length(d - along * clamp(dot(d, along), -reach, reach)));
            }
            float tooth = u_tooth.x * (n.x + n.y - 1.0) * 2.449 + u_tooth.y * soft * 5.635 + u_tooth.z * fibres;
            // A line drawn once is pale and one gone over is the line's own tone. Clearing lays the ground back,
            // sooner in some places than others (by the tile's slow unevenness, stretched over the screen: a
            // pattern in time, never seen at rest), down to a faint ghost of the whole line, which then fades
            // away under the next picture's first minutes (u_ghost).
            float slow = (texture2D(u_grain, v_tex_coord).g - 0.502) * 0.0765;
            float gone = smoothstep(0.0, 0.4, u_clear - 0.6 * clamp(0.5 + slow * 20.0, 0.0, 1.0));
            float a = max(mix(line, 0.08 * cover, gone), 0.08 * ghost * u_ghost * (1.0 - gone)) * u_show;
            // The tooth is the ground's: a line darker than the ground takes it in its own measure, so its tone
            // is even, and one lighter than the ground takes no more levels of it than the ground has.
            // The surface's looks. Chalk: the tooth breaks the line. Then, each only in a shader built for a surface
            // that has it: a grid, lines a pixel wide every 48 and again every 240, a tenth of the way to the line's
            // colour; metal, a light across the plate, a soft band of it and the grain of its polish, on whichever
            // of the ground and the line is the copper; and a glow, the line's light spread about it, from texels
            // on two rings.
            a *= 1.0 - u_look.x * clamp(0.5 + soft * 2.2 + (n.z - 0.5) * 0.9, 0.0, 1.0);
            vec3 tone = mix(u_ground, u_ink, a);
        \(looks.contains(.grid) ? grid : "")
        \(looks.contains(.metal) ? metal : "")
        \(looks.contains(.glow) ? glow : "")
            gl_FragColor = vec4(tone * (1.0 + 0.02 * (v_tex_coord.y - v_tex_coord.x)) + tooth * min(tone, u_ground), 1.0);
        }
        """
    }
}
