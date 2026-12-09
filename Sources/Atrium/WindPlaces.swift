import CoreLocation
import Foundation

/// Somewhere else to watch the wind: Wind's Place menu (docs/wind/places.md). My location, stored as 0, is Wind as it
/// was before the menu. Each place after it is a part of the world known for its wind, with a centre for half the
/// continent, chosen so that the wind it is known for is in the frame, and one for its region, on the land or the
/// strait worth a closer look. None reaches the date line.
struct WindPlace {
    let name: String
    /// The middle of the map at half the continent, and at the region.
    let wide: CLLocationCoordinate2D, close: CLLocationCoordinate2D

    init(_ name: String, _ wide: (Double, Double), _ close: (Double, Double)) {
        self.name = name
        self.wide = CLLocationCoordinate2D(latitude: wide.0, longitude: wide.1)
        self.close = CLLocationCoordinate2D(latitude: close.0, longitude: close.1)
    }

    /// In the menu's order after My location, which is also how a pick is stored: a new place goes at the end.
    static let all = [
        WindPlace("North Atlantic", (55, -12), (53.5, -6.2)), // the storm track from mid-ocean to Norway; Ireland and the Irish Sea
        WindPlace("Mediterranean", (40.5, 14.5), (38.5, 14.5)), // Gibraltar to Cyprus: mistral, bora, sirocco, meltemi; Sicily and the Tyrrhenian
        WindPlace("Japan", (36.5, 138), (36.5, 138)), // Korea to the Pacific storm track, the winter monsoon between; Honshu's waist
        WindPlace("Patagonia", (-52, -68), (-52.5, -70)), // the Roaring Forties to the Drake Passage; the Strait of Magellan
        WindPlace("Caribbean", (16, -73), (18.8, -71.3)), // the trades from the Lesser Antilles to Yucatán; Hispaniola, which splits them
        WindPlace("Hawaii", (21, -157), (20.6, -157.5)), // the trades across the open Pacific; the islands and their channels
        WindPlace("Iceland and Greenland", (64, -31), (64.9, -18.8)), // Cape Farewell's tip jets and the Denmark Strait; Iceland
        WindPlace("Cape of Good Hope", (-38, 20), (-34.2, 19.2)), // southern Africa over the Roaring Forties; the Cape itself
        WindPlace("Bay of Bengal", (15, 88), (21.3, 89.5)), // India to Myanmar, the monsoon and its cyclones; the head of the bay
        WindPlace("Great Plains", (40, -99), (39.5, -101.5)), // the Rockies to the Great Lakes; the High Plains under the Front Range
    ]

    static let knob = Knob(key: "wind.place", label: "Place", range: 0...Double(all.count), standard: 0, section: "Map",
                           format: .choice(["My location"] + all.map(\.name)))
    /// The Zoom menu while a place is picked. A town is somebody's own, and 100 km of open ocean is nothing to look
    /// at, so a place has its region and half its continent; where you are keeps its own Zoom, town and all.
    static let zoom = Knob(key: "wind.placeZoom", label: "Zoom", range: 0...1, standard: 1, section: "Map",
                           format: .choice(["Region", "Half the continent"]), hiddenWhen: knob.key, hiddenAt: 0)

    /// The top of Wind's Map section: its Zoom alone until the menu is offered, then Place, and under it whichever
    /// Zoom goes with the pick.
    static func rows(_ zoom: Knob, offered: Bool) -> [Knob] {
        guard offered else { return [zoom] }
        var mine = zoom
        (mine.shownWhen, mine.shownAt) = (knob.key, 0)
        return [knob, mine, Self.zoom]
    }

    /// The place picked: 0 where you are, which it always is until the menu is offered.
    static var picked: Int { WindScene.offers(.places) ? Int(knob.value) : 0 }

    /// The middle of a place's map at a zoom; nil for My location.
    static func centre(_ place: Int, zoom: Int) -> CLLocationCoordinate2D? {
        guard all.indices.contains(place - 1) else { return nil }
        return zoom == 2 ? all[place - 1].wide : all[place - 1].close
    }

    // MARK: What a place costs

    /// A place's first look is asked on this grid, a town's, not the zoom's own. Open-Meteo counts every point as a
    /// call, and half the continent's grid is 1,457 of them: stepping through all ten places at that would be nearly
    /// two days' allowance. And it lets no more than 600 through in a minute, of which Wind takes 400 (`WindCalls`):
    /// four looks of 96 fit a minute, where a look on the grid half the continent had before 2026-12-08, 384, was
    /// one a minute, with the made-up breeze over every place flipped to sooner.
    static let first = (cols: 12, rows: 8)
    /// How long a place stays picked before its forecast is asked in full (flipping through the menu is over by
    /// then, and the hour has room for two in full beside every place's look), how soon one with nothing real to
    /// show asks again, and how long a place's forecast is kept on disk: its hours have run out by then.
    static let settle: TimeInterval = 10 * 60, retry: TimeInterval = 90, keep: TimeInterval = 2 * 86400

    /// When the place on show was picked, if it was in this run of the app: one picked before launch is where the
    /// user has settled.
    @MainActor static var pickedAt: Date?
    @MainActor private static var fields: [Int: WindField] = [:], shown: Int?

    /// The grid a place asks its next forecast on: its first look's while it has only just been picked, and the
    /// zoom's own once it has stayed, at launch, or when asked for by hand.
    @MainActor static func grid(_ zoom: Int, place: Int, force: Bool) -> (cols: Int, rows: Int) {
        let full = WindField.grid(zoom)
        guard place != 0, !force, let pickedAt, Date().timeIntervalSince(pickedAt) < settle else { return full }
        return (min(first.cols, full.cols), min(first.rows, full.rows))
    }

    /// The field of the place picked. Each place has its own, kept once made, so what it has fetched and when it last
    /// asked are never another place's; the one left lets go of its forecasts, which are on disk.
    @MainActor static var field: WindField {
        let place = picked
        if let shown, shown != place {
            fields[shown]?.forget()
            pickedAt = Date()
        }
        shown = place
        if let field = fields[place] { return field }
        let field = WindField(place: place)
        fields[place] = field
        return field
    }

    /// Where a place's forecast is kept, beside the one for where you are, whose name it takes.
    static func file(_ home: URL, place: Int) -> URL {
        place == 0 ? home : home.deletingLastPathComponent().appending(path: home.deletingPathExtension().lastPathComponent + "-p\(place)." + home.pathExtension)
    }

    /// Deletes the places' forecasts that arrived over two days ago. Run as any forecast of Wind's lands, so what the
    /// places keep on disk is at most a file for each place and zoom, twenty, and none of them for long.
    static func prune(_ folder: URL, now: Date = Date()) {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        for file in files where file.lastPathComponent.wholeMatch(of: /wind-.*-p\d+\.plist/) != nil {
            guard let landed = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate,
                  now.timeIntervalSince(landed) > keep else { continue }
            try? FileManager.default.removeItem(at: file)
        }
    }

    /// What counts as strong at a place, for the streaks' colour and brightness: the speed that all but a hundredth of
    /// its forecast's first day stays under, every point and hour, to a quarter of a metre a second. Where you are
    /// takes the strongest (`WindField.texels`); at a place that was one cell of a squall on the grid's edge, off the
    /// screen (27 m/s south of Sri Lanka in the forecast of 2026-12-08), which left the monsoon's 8 m/s across the
    /// whole Bay of Bengal drawn dim under it. Counted, not sorted: it is asked every 5 s, of 36,000 speeds.
    static func strong(_ forecast: WindField.Forecast) -> Float {
        var counts = [Int](repeating: 0, count: 401)
        for (u, v) in zip(forecast.u, forecast.v).prefix(25) { for (u, v) in zip(u, v) { counts[min(Int(hypot(u, v) * 4), 400)] += 1 } }
        var above = counts.reduce(0, +) / 100
        for step in counts.indices.reversed() {
            above -= counts[step]
            if above < 0 { return Float(step) / 4 }
        }
        return 0
    }

    /// The made-up breeze for a place south of the equator, mirrored north to south: its low turns clockwise, as
    /// lows do there.
    static func southern(_ breeze: WindField.Forecast) -> WindField.Forecast {
        guard breeze.centre.latitude < 0 else { return breeze }
        var mirrored = breeze
        let flip = { (field: [Float], sign: Float) in
            stride(from: breeze.rows - 1, through: 0, by: -1).flatMap { j in field[j * breeze.cols..<(j + 1) * breeze.cols].map { $0 * sign } }
        }
        mirrored.u = breeze.u.map { flip($0, 1) }
        mirrored.v = breeze.v.map { flip($0, -1) }
        return mirrored
    }
}

extension WindScene {
    /// The zoom picked, as `WindField.spans` counts them: the Zoom menu's where you are, and at a place its own menu's,
    /// which has no town.
    nonisolated static var zoomPicked: Int { WindPlace.picked == 0 ? Int(zoom.value) : 1 + Int(WindPlace.zoom.value) }
}

extension WindField {
    /// Where Wind keeps what it has fetched: the app's caches, or the folder `WIND_CACHE` names, for a render from
    /// forecasts and tiles that aren't the app's own (the tests never fetch, and never write into the app's).
    nonisolated static let folder = ProcessInfo.processInfo.environment["WIND_CACHE"].map { URL(fileURLWithPath: $0) }
        ?? URL.cachesDirectory.appending(path: "com.dtanquary.atrium")
}
