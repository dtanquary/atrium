import AppKit
import CoreLocation
import CryptoKit
import Metal
import SpriteKit
import Testing
import UniformTypeIdentifiers
@testable import Atrium

// Wind's Place menu (docs/wind/places.md): `./test.sh WindPlaces` runs these.

/// An Open-Meteo reply for a grid of points, shaped like a real one: a steady wind from `from` over three hours about
/// now, with the variables the heights and the isobars ask for beside the surface's, which a parser may want.
private func reply(_ points: [CLLocationCoordinate2D], from: Double = 270, speed: Double = 10) -> Data {
    let now = (Date().timeIntervalSince1970 / 3600).rounded(.down) * 3600, times = "[\(now - 3600),\(now),\(now + 3600)]"
    let three = { (value: Double) in "[\(value),\(value),\(value)]" }
    let hourly = ["wind_speed_10m": three(speed), "wind_direction_10m": three(from), "wind_speed_850hPa": three(speed * 2),
                  "wind_direction_850hPa": three(from), "wind_speed_250hPa": three(speed * 5), "wind_direction_250hPa": three(from),
                  "pressure_msl": three(1013), "temperature_2m": three(10), "temperature_850hPa": three(0)]
        .map { #""\#($0)":\#($1)"# }.sorted().joined(separator: ",")
    return Data(("[" + points.map { #"{"latitude":\#($0.latitude),"longitude":\#($0.longitude),"hourly":{"time":\#(times),\#(hourly)}}"# }
        .joined(separator: ",") + "]").utf8)
}

/// A folder of its own for a test's forecasts, deleted after: no test writes into the app's caches.
private func scratch() throws -> URL {
    let folder = FileManager.default.temporaryDirectory.appending(path: "atrium-wind-places-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
    return folder
}

/// Until the Place menu is offered, Wind's page lists its Zoom as it always did and nothing else, and a place left
/// in the settings from a time it was offered counts for nothing: the field is the one for where you are.
@MainActor @Test func windPlacesStayHiddenUntilOffered() {
    #expect(WindPlace.rows(WindScene.zoom, offered: false).map(\.key) == ["wind.zoom"])
    let hidden = WindPlace.rows(WindScene.zoom, offered: false)[0]
    #expect(hidden.shownWhen == nil && hidden.hiddenWhen == nil && hidden.format == WindScene.zoom.format)
    // offered: Place, then the Zoom that goes with the pick, each under the one label
    let offered = WindPlace.rows(WindScene.zoom, offered: true)
    #expect(offered.map(\.key) == ["wind.place", "wind.zoom", "wind.placeZoom"] && offered.map(\.label) == ["Place", "Zoom", "Zoom"])
    for place in 0...WindPlace.all.count { // exactly one Zoom shows at any pick
        #expect(offered[1...].filter { $0.shows(gate: Double(place), hide: Double(place)) }.count == 1)
    }
    #expect(offered[1].shows(gate: 0, hide: 0) && offered[2].shows(gate: 3, hide: 3))
    #expect(WindPlace.knob.standard == 0 && WindPlace.knob.format == .choice(["My location"] + WindPlace.all.map(\.name)))

    let defaults = UserDefaults.standard, before = (defaults.object(forKey: "unfinished"), defaults.object(forKey: "wind.place"),
                                                    defaults.object(forKey: "wind.zoom"), defaults.object(forKey: "wind.placeZoom"), WindPlace.pickedAt)
    defer {
        for (key, value) in [("unfinished", before.0), ("wind.place", before.1), ("wind.zoom", before.2), ("wind.placeZoom", before.3)] { defaults.set(value, forKey: key) }
        _ = WindField.shared
        WindPlace.pickedAt = before.4
    }
    defaults.removeObject(forKey: "unfinished")
    defaults.set(3.0, forKey: "wind.place")
    defaults.set(0.0, forKey: "wind.zoom")
    #expect(!WindScene.offers(.places) && WindPlace.picked == 0 && WindField.shared.place == 0 && WindScene.zoomPicked == 0)
    defaults.set(true, forKey: "unfinished")
    #expect(WindScene.offers(.places) && WindPlace.picked == 3 && WindField.shared.place == 3)
    #expect(WindScene.zoomPicked == 2) // a place's own Zoom, half the continent unless changed, not the town left at home
    defaults.set(0.0, forKey: "wind.placeZoom")
    #expect(WindScene.zoomPicked == 1)
    defaults.set(true, forKey: "wind.without.places")
    #expect(WindPlace.picked == 0 && WindField.shared.place == 0)
    defaults.removeObject(forKey: "wind.without.places")
}

/// Each place's centre puts the wind it is known for in the frame: landmarks at its edges are on a 14-inch display's
/// screen at half the continent, and the land its region is about is on it close up. No place's map or grid of
/// points comes within reach of the date line or the pole, on a display on its side or stood on end.
@MainActor @Test func windPlacesFrameTheirWind() {
    let marks: [(wide: [(Double, Double)], close: [(Double, Double)])] = [
        ([(53.3, -6.3), (50, -35), (60.4, 5.3), (48.4, -4.5)], [(51.45, -9.8), (55.38, -7.37), (53.4, -3), (54.6, -5.9)]), // Dublin, mid-ocean, Bergen, Brest; Mizen Head, Malin Head, Liverpool, Belfast
        ([(36.1, -5.35), (35.2, 24.9), (45.4, 12.3), (43.3, 5.4), (32.9, 13.2)], [(38.1, 13.4), (37.5, 15.1), (40.6, 14.3)]), // Gibraltar, Crete, Venice, Marseille, Tripoli; Palermo, Catania, Capri
        ([(31.6, 130.6), (45.4, 141.7), (37.6, 127), (35, 155)], [(35.7, 139.7), (37.9, 139), (36.6, 136.6)]), // Kagoshima, Wakkanai, Seoul, the Pacific; Tokyo, Niigata, Kanazawa
        ([(-55.98, -67.27), (-60, -65), (-41.5, -72.9), (-51.7, -57.9)], [(-53.15, -70.9), (-51, -73), (-51.6, -69.2)]), // Cape Horn, the Drake Passage, Puerto Montt, Stanley; Punta Arenas, Torres del Paine, Río Gallegos
        ([(13.2, -59.5), (20.4, -86.9), (10.4, -75.5), (23.1, -82.4)], [(18.5, -69.9), (18.5, -72.3), (19.9, -73.4)]), // Barbados, Cozumel, Cartagena, Havana; Santo Domingo, Port-au-Prince, the Windward Passage
        ([(19.7, -155.1), (22, -159.4), (28, -170), (14, -145)], [(19.7, -155.1), (22, -159.4), (21.3, -157.9)]), // Hilo, Lihue, open ocean either side; Hilo, Lihue, Honolulu
        ([(59.8, -43.9), (64.1, -21.9), (69.2, -51.1), (62, -6.8)], [(64.1, -21.9), (65.7, -18.1), (65.3, -14)]), // Cape Farewell, Reykjavik, Ilulissat, the Faroes; Reykjavik, Akureyri, Seydisfjordur
        ([(-33.9, 18.4), (-45, 20), (-29.9, 31), (-40, 5)], [(-33.9, 18.4), (-34.8, 20), (-34.36, 18.47)]), // Cape Town, the Forties, Durban; Cape Town, Cape Agulhas, the Cape of Good Hope
        ([(13.1, 80.3), (22.3, 91.8), (11.6, 92.7), (7, 81)], [(22.57, 88.36), (22.3, 91.8), (21.6, 88.3)]), // Chennai, Chittagong, Port Blair, Sri Lanka; Kolkata, Chittagong, the Sundarbans
        ([(35.2, -101.8), (46.8, -100.8), (39.7, -105), (41.3, -96)], [(39.7, -104.9), (38.9, -99.3), (41.1, -100.8)]), // Amarillo, Bismarck, Denver, Omaha; Denver, Hays, North Platte
    ]
    #expect(marks.count == WindPlace.all.count)
    let screen = CGSize(width: 1512, height: 982)
    for (place, mark) in zip(WindPlace.all, marks) {
        for (zoom, centre, landmarks) in [(2, place.wide, mark.wide), (1, place.close, mark.close)] {
            #expect(WindPlace.centre(WindPlace.all.firstIndex { $0.name == place.name }! + 1, zoom: zoom)?.latitude == centre.latitude)
            let map = WindMap(centre: centre, kmAcross: WindField.spans[zoom], size: screen)
            for (lat, lon) in landmarks {
                let at = map.point(lon, lat)
                #expect(CGRect(origin: .zero, size: screen).contains(at), "\(place.name) at zoom \(zoom) leaves out \(lat), \(lon): \(at)")
            }
            // the grid is 1.2 of the screen's longer side across, whichever way up the display is
            let points = WindField.points(around: centre, zoom: zoom), reach = points.map { abs($0.longitude - centre.longitude) }.max()!
            #expect(reach < 60 && abs(centre.longitude) + reach < 179, "\(place.name) at zoom \(zoom) reaches \(reach)° from \(centre.longitude)")
            #expect(points.allSatisfy { abs($0.latitude) < 80 }, "\(place.name) at zoom \(zoom) reaches \(points.map(\.latitude).max()!)° N")
            // stood on end, the map runs half the zoom's span toward the pole
            let poleward = WindMap.northing(centre.latitude) + (centre.latitude < 0 ? -0.5 : 0.5) * WindField.spans[zoom] / WindMap.radius(at: centre.latitude)
            #expect(abs(WindMap.latitude(northing: poleward)) < 80, "\(place.name) at zoom \(zoom), stood on end, reaches \(WindMap.latitude(northing: poleward))°")
        }
    }
    #expect(WindPlace.centre(0, zoom: 2) == nil && WindPlace.centre(WindPlace.all.count + 1, zoom: 2) == nil) // My location, and a pick past the list
}

/// A place keeps its own forecast: what one place has fetched is never shown or counted as another's or as home's,
/// and a place come back to while its forecast is still good asks for nothing. One only just picked asks for a first
/// look, a town's grid in one request, and keeps it; once it has stayed the look counts as stale and it asks in full,
/// in the requests home's forecast comes in, as it does at launch or with Refresh Now.
@MainActor @Test func windPlacesKeepTheirOwnForecasts() async throws {
    let folder = try scratch(), settled = WindPlace.pickedAt
    defer {
        try? FileManager.default.removeItem(at: folder)
        WindPlace.pickedAt = settled
    }
    let look = WindPlace.first.cols * WindPlace.first.rows, japan = try #require(WindPlace.all.firstIndex { $0.name == "Japan" }) + 1
    var asked: [Int] = []
    /// A field for a place whose requests are answered here, and counted.
    func field(_ place: Int) -> WindField {
        let field = WindField(place: place, folder: folder)
        field.transport = { points, _ in
            asked.append(points.count)
            return try? JSONDecoder().decode([WindField.Point].self, from: reply(points))
        }
        return field
    }
    for zoom in [1, 2] {
        let full = WindField.grid(zoom).cols * WindField.grid(zoom).rows, centre = try #require(WindPlace.centre(japan, zoom: zoom))
        WindPlace.pickedAt = Date()
        var place = field(japan)
        // nothing fetched yet: the made-up breeze, over Japan, and a first look wanted on the coarser grid
        #expect(place.forecast(zoom: zoom).times == [0] && place.forecast(zoom: zoom).centre.longitude == centre.longitude)
        let first = try #require(place.wanted(zoom: zoom))
        #expect(first.count == look && look < full)
        #expect(first.map(\.longitude).min()! < centre.longitude && first.map(\.longitude).max()! > centre.longitude)
        #expect(place.wanted(zoom: zoom, force: true)?.count == full) // Refresh Now asks in full

        // the look lands in one request and is kept: a new field for the place reads it, centred there, and asks for nothing more
        asked = []
        #expect(await place.fetch(first, zoom: zoom, into: place.file(zoom)) != nil && asked == [look])
        place = field(japan)
        let kept = place.forecast(zoom: zoom)
        #expect(kept.cols == WindPlace.first.cols && kept.rows == WindPlace.first.rows && kept.times.count == 3)
        #expect(abs(kept.centre.latitude - centre.latitude) < 0.01 && abs(kept.centre.longitude - centre.longitude) < 0.01)
        #expect(abs(kept.u[1][0] - 10) < 0.01 && abs(kept.v[1][0]) < 0.01)
        WindPlace.pickedAt = Date() // again: it is one value for every test, and another may have set it while this one waited
        #expect(place.wanted(zoom: zoom) == nil && place.updated(zoom: zoom) != nil)

        // another place, and home, have nothing of it
        for other in [0, japan + 1] {
            let elsewhere = WindField(place: other, folder: folder)
            #expect(elsewhere.forecast(zoom: zoom).times == [0] && elsewhere.updated(zoom: zoom) == nil && elsewhere.wanted(zoom: zoom) != nil)
            #expect(elsewhere.file(zoom) != place.file(zoom) && elsewhere.file(zoom).deletingLastPathComponent().path == folder.path)
        }

        // once the place has stayed its look is stale: asked in full, as home's forecast is, and kept in the look's place
        WindPlace.pickedAt = Date(timeIntervalSinceNow: -WindPlace.settle - 60)
        let whole = try #require(place.wanted(zoom: zoom))
        asked = []
        #expect(whole.count == full && whole[0].latitude == first[0].latitude) // the same view
        // and where it comes in several requests, the first of them, the view at half the detail, takes over from the look
        var shown: [Int] = []
        let watch = NotificationCenter.default.addObserver(forName: WindField.changed, object: nil, queue: nil) { _ in
            MainActor.assumeIsolated { shown.append(place.forecast(zoom: zoom).cols) }
        }
        #expect(await place.fetch(whole, zoom: zoom, into: place.file(zoom)) != nil && asked == WindField.requests(zoom).map(\.count))
        NotificationCenter.default.removeObserver(watch)
        #expect(zoom == 1 || shown.contains(24)) // (other tests' forecasts land meanwhile, so not a count of them)
        place = field(japan)
        #expect(place.forecast(zoom: zoom).cols == WindField.grid(zoom).cols && place.wanted(zoom: zoom) == nil)

        // aged past its term: a look again if the place has only just been picked, in full if it was before launch
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -WindField.schedule(zoom).every - 60)], ofItemAtPath: place.file(zoom).path)
        WindPlace.pickedAt = Date()
        #expect(field(japan).wanted(zoom: zoom)?.count == look)
        WindPlace.pickedAt = nil
        #expect(field(japan).wanted(zoom: zoom)?.count == full)
    }
    // home asks on its own grid whatever was just picked, as it did before there were places
    WindPlace.pickedAt = Date()
    #expect(WindField(place: 0, folder: folder).wanted(zoom: 2)?.count == WindField.grid(2).cols * WindField.grid(2).rows)

    // every place and zoom has a file of its own, twenty in all, beside home's
    let files = (0...WindPlace.all.count).flatMap { place in [1, 2].map { WindField(place: place, folder: folder).file($0).lastPathComponent } }
    #expect(Set(files).count == files.count && files.count == 2 * WindPlace.all.count + 2)
}

/// `poll` from end to end, with the network stood in for: a place only just picked asks for its look once, however
/// many displays ask, keeps it, and as it lands the places' forecasts that have run out are deleted.
@MainActor @Test func windPlacePollsThroughToDisk() async throws {
    let folder = try scratch(), settled = WindPlace.pickedAt
    defer {
        try? FileManager.default.removeItem(at: folder)
        WindPlace.pickedAt = settled
    }
    WindPlace.pickedAt = Date()
    let field = WindField(place: 2, folder: folder), old = WindField(place: 4, folder: folder).file(2)
    try Data(count: 10).write(to: old)
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -WindPlace.keep - 60)], ofItemAtPath: old.path)
    var asked: [Int] = []
    field.transport = { points, _ in
        asked.append(points.count)
        return try? JSONDecoder().decode([WindField.Point].self, from: reply(points))
    }
    field.poll(zoom: 2)
    field.poll(zoom: 2)
    for _ in 0..<500 where FileManager.default.fileExists(atPath: old.path) { try await Task.sleep(for: .milliseconds(10)) }
    #expect(asked == [WindPlace.first.cols * WindPlace.first.rows] && !FileManager.default.fileExists(atPath: old.path))
    WindPlace.pickedAt = Date() // again: it is one value for every test, and in the whole suite this one waited 29 minutes for its turn
    #expect(field.forecast(zoom: 2).cols == WindPlace.first.cols && field.updated(zoom: 2) != nil && field.wanted(zoom: 2) == nil)
}

/// What the places keep on disk is bounded: a place's forecast is deleted two days after it arrived, by when its
/// hours have run out, as any forecast lands. Home's, and anything else in the folder, is left alone.
@MainActor @Test func windPlacesForecastsAreDeletedAfterTwoDays() throws {
    let folder = try scratch()
    defer { try? FileManager.default.removeItem(at: folder) }
    let home = WindField(place: 0, folder: folder).file(2), old = WindField(place: 4, folder: folder).file(2), fresh = WindField(place: 5, folder: folder).file(1)
    let other = folder.appending(path: "clouds.jpg")
    for file in [home, old, fresh, other] { try Data(count: 10).write(to: file) }
    for file in [home, old, other] { try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -WindPlace.keep - 60)], ofItemAtPath: file.path) }
    WindPlace.prune(folder)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() == [other, home, fresh].map(\.lastPathComponent).sorted())
}

/// The rule the Place menu is built to (Open-Meteo counts every point as a call, and gives 10,000 a day): stepping
/// through every place in one sitting, at both zooms, costs under 4,000 calls, and a day's forecasts at a place are a
/// day's at home, the same grid on the same schedule. The day a place is picked has its look on top, 96 calls. And
/// every place's calls go on Wind's one count (`WindCalls`): with the hour's share spent no place asks, nor home.
@MainActor @Test func windPlacesCostLessThanADayAtHome() throws {
    let folder = try scratch(), settled = WindPlace.pickedAt
    defer {
        try? FileManager.default.removeItem(at: folder)
        WindPlace.pickedAt = settled
    }
    let look = WindPlace.first.cols * WindPlace.first.rows
    var sitting = 0
    for zoom in [1, 2] {
        let full = WindField.grid(zoom).cols * WindField.grid(zoom).rows, day = Int(86400 / WindField.schedule(zoom).every) * full
        WindPlace.pickedAt = Date() // each place as it is picked, with nothing kept for it
        let steps = try (1...WindPlace.all.count).map { try #require(WindField(place: $0, folder: folder).wanted(zoom: zoom)).count }
        #expect(steps.allSatisfy { $0 == look })
        sitting += steps.reduce(0, +)
        // a place that has stayed, or that the app was launched on, asks for what home does, when home would
        for pickedAt in [Date(timeIntervalSinceNow: -WindPlace.settle - 60), nil] {
            WindPlace.pickedAt = pickedAt
            #expect(try (1...WindPlace.all.count).allSatisfy { try #require(WindField(place: $0, folder: folder).wanted(zoom: zoom)).count == full })
        }
        print("windPlaces: at zoom \(zoom) a look is \(look) calls and stepping through \(steps.count) places \(steps.reduce(0, +)); a day at a place or at home \(day), the day a place is picked \(day + look)")
    }
    #expect(sitting < 4000, "stepping through every place at both zooms costs \(sitting) calls")

    WindPlace.pickedAt = Date()
    let calls = WindCalls(file: folder.appending(path: "wind-calls.json"))
    calls.add(WindCalls.limits.hour - look)
    #expect(WindField(place: 3, folder: folder).wanted(zoom: 2)?.count == look) // the last look the hour has room for
    calls.add(1)
    #expect((0...WindPlace.all.count).allSatisfy { WindField(place: $0, folder: folder).wanted(zoom: 2) == nil })
}

/// Picking a place and then another can't spend two fetches past the count: each field asks the count as its fetch
/// begins, and a request is counted only as it goes, so two begun together are both let begin. The count is asked
/// again at each request's turn, and the one whose turn comes with no room left is not sent and not counted.
@MainActor @Test func windPlacesTakeTurnsOnOneCount() async throws {
    let folder = try scratch(), settled = WindPlace.pickedAt
    defer { try? FileManager.default.removeItem(at: folder) }
    let calls = WindCalls(file: folder.appending(path: "wind-calls.json")), look = WindPlace.first.cols * WindPlace.first.rows
    calls.add(WindCalls.limits.hour - look - 1, at: Date(timeIntervalSinceNow: -120)) // the hour has room for one look, the minute for both
    let one = WindField(place: 1, folder: folder), other = WindField(place: 2, folder: folder)
    WindPlace.pickedAt = Date()
    let begun = [one, other].map { $0.wanted(zoom: 2)?.count }
    WindPlace.pickedAt = settled // put back before this test first waits: it is one value for every test
    #expect(begun == [look, look])
    let first = await one.turn(look), second = await other.turn(look)
    #expect(first != nil && second == nil && calls.count(in: 3600) == WindCalls.limits.hour - 1)
    #expect(one.wanted(zoom: 2) == nil && other.wanted(zoom: 2) == nil && WindField(place: 0, folder: folder).wanted(zoom: 2) == nil)
}

/// Not for every run, and not while live fetching is off (Dave, 2026-12-08): it spends this Mac's Open-Meteo calls,
/// 96 for a place's first look and the zoom's grid for a fetch in full. Not run yet (docs/wind/places.md, Still open).
///
///     WIND_PLACE_FETCH=<folder> ./test.sh --filter windPlaceFetchesAsTheAppWould                     # the North Atlantic's first look, 96 calls in one request
///     WIND_PLACE_FETCH=<folder> WIND_PLACE_FULL=1 ./test.sh --filter windPlaceFetchesAsTheAppWould   # as once it has stayed: 1,457 calls, a little over 3 minutes
///
/// `WIND_PLACE=3` is another place, by its number in the menu, and `WIND_PLACE_ZOOM=1` its region (384 calls in
/// full). Fetches the place's forecast through the app's own request, with a count of its own, checks what the app
/// keeps of it, and leaves the reply in the folder under the name `windShots` reads with `WIND_CACHE`
/// (`wind-2-3-p1.json`), for pictures to be made from.
@MainActor @Test func windPlaceFetchesAsTheAppWould() async throws {
    let env = ProcessInfo.processInfo.environment
    guard let out = env["WIND_PLACE_FETCH"] else { return }
    let place = Int(env["WIND_PLACE"] ?? "") ?? 1, zoom = Int(env["WIND_PLACE_ZOOM"] ?? "") ?? 2
    let grid = env["WIND_PLACE_FULL"] != nil ? WindField.grid(zoom) : WindPlace.first, folder = try scratch()
    defer { try? FileManager.default.removeItem(at: folder) }
    let field = WindField(place: place, folder: folder), centre = try #require(WindPlace.centre(place, zoom: zoom)), start = Date() // never My location
    let reply = try #require(await field.fetch(WindField.points(around: centre, zoom: zoom, grid: grid), zoom: zoom, into: field.file(zoom)))
    let kept = try #require(WindField.Forecast(kept: Data(contentsOf: field.file(zoom))))
    #expect(reply.count == grid.cols * grid.rows && (kept.cols, kept.rows) == grid && kept.times.count == WindField.schedule(zoom).hours + 1)
    #expect(abs(kept.centre.latitude - centre.latitude) < 0.5 && abs(remainder(kept.centre.longitude - centre.longitude, 360)) < 0.5)
    #expect(kept.u.count == kept.times.count && kept.u.joined().contains { $0 != 0 } && kept.held.isSuperset(of: WindField.variables(zoom)))
    let made = WindCalls(file: folder.appending(path: "wind-calls.json")).made.map { Int($0[1]) }
    #expect(made == (reply.count == WindPlace.first.cols * WindPlace.first.rows ? [reply.count] : WindField.requests(zoom).map(\.count)))
    let file = URL(fileURLWithPath: out).appending(path: field.file(zoom).deletingPathExtension().lastPathComponent + ".json")
    try JSONEncoder().encode(reply).write(to: file)
    print(String(format: "WINDPLACEFETCH %@ at zoom %d: %d points in %d requests, %.0f s, strong %.1f m/s → %@", WindPlace.all[place - 1].name, zoom,
                 reply.count, made.count, Date().timeIntervalSince(start), WindPlace.strong(kept), file.path))
}

/// A place with no forecast yet is never an empty picture: it shows the made-up breeze, as home does, centred on the
/// place, blowing everywhere, and south of the equator with its low turning the way lows do there.
@MainActor @Test func windPlaceWithoutAForecastStillBlows() throws {
    let folder = try scratch()
    defer { try? FileManager.default.removeItem(at: folder) }
    /// The breeze's turning, summed over the grid: positive is anticlockwise.
    func turning(_ breeze: WindField.Forecast) -> Float {
        var sum: Float = 0
        for j in 1..<breeze.rows - 1 { for i in 1..<breeze.cols - 1 {
            let at = { (di: Int, dj: Int) in (j + dj) * breeze.cols + i + di }
            sum += breeze.v[0][at(1, 0)] - breeze.v[0][at(-1, 0)] - breeze.u[0][at(0, 1)] + breeze.u[0][at(0, -1)]
        } }
        return sum
    }
    for (index, place) in WindPlace.all.enumerated() {
        for zoom in [1, 2] {
            let breeze = WindField(place: index + 1, folder: folder).forecast(zoom: zoom), centre = zoom == 2 ? place.wide : place.close
            #expect(breeze.centre.latitude == centre.latitude && breeze.centre.longitude == centre.longitude)
            #expect(breeze.u[0].count == breeze.cols * breeze.rows && zip(breeze.u[0], breeze.v[0]).allSatisfy { hypot($0, $1) > 0.5 }, "\(place.name) has still air")
            #expect(turning(breeze) * Float(centre.latitude) > 0, "\(place.name)'s low turns the wrong way")
            let texels = WindField.texels(breeze, at: Date())
            #expect(texels.vmax > 5 && Set(stride(from: 0, to: texels.bytes.count, by: 4).map { texels.bytes[$0] }).count > 20)
        }
    }
    // home's breeze is as it was, north or south
    let north = WindField.Forecast(centre: CLLocationCoordinate2D(latitude: 40, longitude: -90), cols: 2, rows: 2, times: [0], u: [[1, 2, 3, 4]], v: [[5, 6, 7, 8]])
    #expect(WindPlace.southern(north).u == north.u && WindPlace.southern(north).v == north.v)
    var south = north
    south.centre.latitude = -40
    #expect(WindPlace.southern(south).u == [[3, 4, 1, 2]] && WindPlace.southern(south).v == [[-7, -8, -5, -6]])
}

/// One cell of a squall doesn't set a place's scale: what counts as strong there is the speed all but a hundredth of
/// the forecast stays under, where the field's own encoding still runs to the very strongest.
@MainActor @Test func windPlacesScaleToTheirWindNotOneSquall() {
    let steady = [[Float]](repeating: [Float](repeating: 8, count: 216), count: 2), none = [[Float]](repeating: [Float](repeating: 0, count: 216), count: 2)
    var forecast = WindField.Forecast(centre: WindPlace.all[8].wide, cols: 18, rows: 12, times: [0, 3600], u: steady, v: none)
    forecast.u[0][5] = 27
    #expect(WindPlace.strong(forecast) == 8 && WindField.texels(forecast, at: Date(timeIntervalSince1970: 0)).vmax == 27)
    #expect(WindPlace.strong(WindField.Forecast(centre: forecast.centre, cols: 0, rows: 0)) == 0)
    // the forecast's first day alone, as far as a forecast ran before 2026-12-08: a gale two days off doesn't dim tonight
    let later = WindField.Forecast(centre: forecast.centre, cols: 18, rows: 12, times: (0..<27).map { Double($0) * 3600 },
                                   u: [[Float]](repeating: steady[0], count: 25) + [[Float]](repeating: [Float](repeating: 40, count: 216), count: 2),
                                   v: [[Float]](repeating: none[0], count: 27))
    #expect(WindPlace.strong(later) == 8)
    // what it costs, every 5 s: a day of half the continent's grid
    let (cols, rows) = WindField.grid(2), day = (0..<25).map { hour in (0..<cols * rows).map { Float(($0 * 7 + hour * 13) % 23) } }
    let full = WindField.Forecast(centre: forecast.centre, cols: cols, rows: rows, times: (0..<25).map { Double($0) * 3600 }, u: day, v: day)
    let began = CFAbsoluteTimeGetCurrent()
    #expect(WindPlace.strong(full) > 22)
    print(String(format: "windPlaces: the scale of a day's forecast, %d speeds, took %.2f ms", 25 * cols * rows, (CFAbsoluteTimeGetCurrent() - began) * 1000))
}

/// A map across the date line has every column of tiles: those past the last come from the map's other edge, each
/// keeping its own number to be drawn by, where there was a bare strip. None of the places needs it.
@MainActor @Test func windMapCrossesTheDateLine() {
    let size = CGSize(width: 1512, height: 982)
    for longitude in [178.0, -178, 180] {
        let map = WindMap(centre: CLLocationCoordinate2D(latitude: -41, longitude: longitude), kmAcross: 3500, size: size)
        let tiles = map.earthTiles(Imagery.layers(2)), columns = Set(tiles.map(\.column)).sorted(), rows = Set(tiles.map(\.row))
        #expect(tiles.allSatisfy { $0.level == 5 } && tiles.count == columns.count * rows.count)
        #expect(columns == Array(columns.first!...columns.last!) && columns.count >= 5) // 9° tiles, 46° of longitude across
        #expect(columns.first! < 0 || columns.last! > 39) // past the map's edge, as numbered
        let named = Set(tiles.map { Int($0.remote.deletingPathExtension().lastPathComponent)! })
        #expect(named.isSubset(of: Set(0...39)) && named.contains(0) && named.contains(39) && named.count == columns.count)
        // drawn where they belong: the tile numbered one past the edge sits to the right of the last
        let west = { (column: Int) in map.point(Double(column) * 9 - 180, -41).x }
        #expect(zip(columns, columns.dropFirst()).allSatisfy { west($1) > west($0) })
    }
    // and the wind's grid over it: asked for inside ±180°, and its middle found from a reply that jumps from 180° to −180°
    let points = WindField.points(around: CLLocationCoordinate2D(latitude: -41, longitude: 178), zoom: 2)
    let centre = WindField.forecast(from: reply(points), zoom: 2)?.centre
    #expect(points.allSatisfy { abs($0.longitude) <= 180 } && points.contains { $0.longitude < 0 })
    #expect(centre.map { abs(remainder($0.longitude - 178, 360)) < 0.01 && abs($0.latitude + 41) < 0.01 } == true)
    for place in WindPlace.all {
        for (zoom, centre) in [(2, place.wide), (1, place.close)] {
            let tiles = WindMap(centre: centre, kmAcross: WindField.spans[zoom], size: size, pixels: 2).earthTiles(Imagery.layers(2))
            #expect(!tiles.isEmpty && tiles.allSatisfy { $0.column >= 0 && $0.column < Int(360 / (288 / pow(2, Double($0.level)))) }, "\(place.name) reaches the date line")
        }
    }
}

/// The live satellite (docs/wind/satellite.md) takes its view from the map as drawn, so it follows a place: the
/// Caribbean, Hawaii and the Great Plains get a picture at both zooms, from the satellite on their side of the
/// Americas, and the places the GOES satellites can't see get yesterday's satellite, which stands in. No place is
/// too close for it, having no town. Patagonia is 66° from GOES-East against the 70° it sees to, so it isn't held here.
@MainActor @Test func windPlacesUnderTheLiveSatellite() {
    let size = CGSize(width: 1512, height: 982)
    let seen = [5: "GOES-East", 6: "GOES-West", 10: "GOES-East"], unseen = [1, 2, 3, 7, 8, 9]
    for (index, place) in WindPlace.all.enumerated() {
        for (zoom, centre) in [(2, place.wide), (1, place.close)] {
            let live = LiveClouds(WindMap(centre: centre, kmAcross: WindField.spans[zoom], size: size, pixels: 2))
            #expect(live != .tooClose, "\(place.name)")
            if let satellite = seen[index + 1] {
                guard case .picture(let picture) = live else { Issue.record("\(place.name) at zoom \(zoom) has no live picture"); continue }
                #expect(picture.satellite == satellite, "\(place.name)")
            } else if unseen.contains(index + 1) {
                #expect(live == .outOfSight, "\(place.name)")
            }
        }
    }
}

/// At a place in Dark Mode the map's pale land is held down (ice, snow, sand), by a second copy of the map's shader
/// source that differs from the first in one expression: Dark Mode's half of an image's line. Where you are wears
/// the first, as it did before there were places, and so do Light Mode, the backgrounds that are no picture of the
/// ground, and the satellites', whose pale is cloud. And the bend as the GPU draws it: what is darker than its start
/// is left alone, nothing is brightened or turned over, there is no step in it, and white comes down to a grey.
@MainActor @Test func windPlacesHoldPaleLandDown() throws {
    let plain = WindScene.mapSource, held = WindPlace.held(plain), line = "mix(u_base, t, u_opacity)"
    #expect(plain.components(separatedBy: line).count == 2 && plain.contains("u_dark > 0.5 ? \(line) :"))
    let body = String(held[try #require(held.range(of: "void main()")).lowerBound...])
    #expect(held.hasPrefix("float held(float y)") && body != plain)
    #expect(body.replacingOccurrences(of: "t * held(dot(t, vec3(0.2126, 0.7152, 0.0722)))", with: "t") == plain)

    #expect(WindPlace.holds(2, place: 7, dark: true) && WindPlace.holds(4, place: 1, dark: true))
    #expect(!WindPlace.holds(2, place: 0, dark: true) && !WindPlace.holds(4, place: 0, dark: true)) // where you are
    #expect(!WindPlace.holds(2, place: 7, dark: false) && !WindPlace.holds(4, place: 7, dark: false)) // Light Mode
    #expect([0, 1, 3, 5, 6].allSatisfy { !WindPlace.holds($0, place: 7, dark: true) }) // no map, relief, the night's lights, the satellites

    /// A ramp of the 256 greys drawn through a source as an image in Dark Mode, at full Opacity over black: the greys that come out.
    func drawn(_ source: String) throws -> [Int] {
        let device = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(device.makeCommandQueue())
        let ramp = SKTexture(data: Data((0..<256).flatMap { [UInt8($0), UInt8($0), UInt8($0), 255] }), size: CGSize(width: 256, height: 1))
        ramp.filteringMode = .nearest
        let scene = SKScene(size: CGSize(width: 256, height: 2)), sprite = SKSpriteNode(texture: ramp, size: scene.size)
        sprite.anchorPoint = .zero
        sprite.shader = SKShader(source: source, uniforms: [
            SKUniform(name: "u_base", vectorFloat3: .zero), SKUniform(name: "u_dark", float: 1), SKUniform(name: "u_kind", float: 1),
            SKUniform(name: "u_opacity", float: 1), SKUniform(name: "u_brightness", float: 1), SKUniform(name: "u_saturation", float: 1),
        ])
        scene.addChild(sprite)
        let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: 256, height: 2, mipmapped: false)
        descriptor.usage = [.renderTarget, .shaderRead]
        descriptor.storageMode = .shared
        let texture = try #require(device.makeTexture(descriptor: descriptor)), pass = MTLRenderPassDescriptor(), renderer = SKRenderer(device: device)
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        renderer.scene = scene
        renderer.update(atTime: ProcessInfo.processInfo.systemUptime + 1)
        let buffer = try #require(queue.makeCommandBuffer())
        renderer.render(withViewport: CGRect(x: 0, y: 0, width: 256, height: 2), commandBuffer: buffer, renderPassDescriptor: pass)
        buffer.commit()
        buffer.waitUntilCompleted()
        var pixels = [UInt8](repeating: 0, count: 256 * 2 * 4)
        texture.getBytes(&pixels, bytesPerRow: 256 * 4, from: MTLRegionMake2D(0, 0, 256, 2), mipmapLevel: 0)
        return (0..<256).map { Int(pixels[$0 * 4 + 1]) }
    }
    let before = try drawn(plain), after = try drawn(held), knee = WindPlace.knee
    #expect(before.enumerated().allSatisfy { abs($1 - $0) <= 1 }, "the map's own source should draw the ramp as it is: \(before)")
    #expect(after.enumerated().allSatisfy { grey, out in out <= grey + 1 && (Double(grey) > knee.from * 255 || abs(out - grey) <= 1) })
    #expect(zip(after, after.dropFirst()).allSatisfy { (0...1).contains($1 - $0) }, "\(after)")
    // above the bend a line through its middle, a fifth as steep: white to 122 of 255
    let white = (knee.from + knee.to) / 2 + knee.slope * (1 - (knee.from + knee.to) / 2)
    #expect(abs(Double(after[255]) - white * 255) <= 1.5 && after[255] < 128, "white is drawn as \(after[255])")
    print("windPlaces: held down, the greys 64, 128, 192 and 255 are drawn as \(after[64]), \(after[128]), \(after[192]) and \(after[255])")
}

/// With `WIND_PLACES_LIST` naming a file, writes what a look at every place needs fetched, a line each: the map's
/// tiles (`tile`, its address, where the app keeps it) for Earth by day on a 14-inch display, the live satellite's
/// picture of the view where the GOES satellites see it (`live`, likewise), and a trial request for
/// its first look (`forecast`, the address, and where `windShots` reads the reply from: beside where the place keeps
/// its forecast, as `.json`) on the first look's grid, or the one `WIND_PLACES_GRID` gives (`24x16`). The request is
/// this test's, for trials outside the app: the nine variables Wind's heights and isobars ask for, 48 hours, GFS.
/// With `WIND_CACHE` naming a folder too, the files are in it and not in the app's caches (docs/wind/places.md).
/// `WIND_PLACE` lists one place alone, by its number in the menu, and `WIND_PLACES_BACKGROUND` another background's
/// tiles than Earth by day's (4 the terrain, 5 yesterday's satellite).
@MainActor @Test func windPlacesList() throws {
    let env = ProcessInfo.processInfo.environment
    guard let list = env["WIND_PLACES_LIST"] else { return }
    let size = (env["WIND_PLACES_GRID"] ?? "").split(separator: "x").compactMap { Int($0) }
    let grid = size.count == 2 ? (cols: size[0], rows: size[1]) : WindPlace.first
    var lines: [String] = []
    for (index, place) in WindPlace.all.enumerated() where env["WIND_PLACE"].map({ Int($0) == index + 1 }) ?? true {
        for (zoom, centre) in [(2, place.wide), (1, place.close)] {
            let map = WindMap(centre: centre, kmAcross: WindField.spans[zoom], size: CGSize(width: 1512, height: 982), pixels: 2)
            lines += map.earthTiles(Imagery.layers(Int(env["WIND_PLACES_BACKGROUND"] ?? "") ?? 2)).map { "tile\t\($0.remote.absoluteString)\t\($0.file.path)" }
            // and the live satellite's picture of the view, where the GOES satellites see it (docs/wind/satellite.md)
            if case .picture(let picture) = LiveClouds(map) {
                lines.append("live\t\(picture.address.absoluteString)\t\(WindField.folder.appending(path: "wind-live/\(picture.name)").path)")
            }
            let points = WindField.points(around: centre, zoom: zoom, grid: grid)
            var url = URLComponents(string: "https://api.open-meteo.com/v1/forecast")!
            url.queryItems = [
                URLQueryItem(name: "latitude", value: points.map { String(format: "%.2f", $0.latitude) }.joined(separator: ",")),
                URLQueryItem(name: "longitude", value: points.map { String(format: "%.2f", $0.longitude) }.joined(separator: ",")),
                URLQueryItem(name: "hourly", value: "wind_speed_10m,wind_direction_10m,wind_speed_850hPa,wind_direction_850hPa,wind_speed_250hPa,wind_direction_250hPa,pressure_msl,temperature_2m,temperature_850hPa"),
                URLQueryItem(name: "past_hours", value: "1"), URLQueryItem(name: "forecast_hours", value: "48"),
                URLQueryItem(name: "wind_speed_unit", value: "ms"), URLQueryItem(name: "timeformat", value: "unixtime"),
                URLQueryItem(name: "cell_selection", value: "nearest"), URLQueryItem(name: "models", value: "gfs_global"),
            ]
            lines.append("forecast\t\(url.url!.absoluteString)\t\(WindField(place: index + 1).file(zoom).deletingPathExtension().appendingPathExtension("json").path)")
        }
    }
    try Data((Set(lines).sorted().joined(separator: "\n") + "\n").utf8).write(to: URL(fileURLWithPath: list))
}

/// Renders Wind at each of the looks in `WIND_SHOTS`, all in one queued run: `name:key=value,key=value;name:…`, where
/// the key `appearance` takes `light` or `dark` and every other is a setting, as `SNAPSHOT_DEFAULTS` takes them. Each
/// is saved to `SNAPSHOT_DIR` as `<name>.jpg` at a pixel a point, after `SNAPSHOT_SECONDS` (8), with its cost per
/// frame over the last second, how long the scene took to build, and a hash of its pixels at full size: with
/// `WIND_SEED` set, two renders of the same wind and map are the same to the byte, so equal hashes say a change left
/// the picture alone. With `WIND_CACHE`, a place's reply saved beside where it keeps its forecast (`windPlacesList`)
/// is first kept as that forecast, as the app would have kept it, on whichever grid its points make; and so is one
/// saved for where you are (`wind-2-3.json`, `wind-1-3.json`), which the published pictures are drawn from
/// (docs/wind.md, Checking it).
///
///     WIND_SEED=1 WIND_SHOTS="standard:;night:wind.map=3;paper:appearance=light" SNAPSHOT_DIR=/some/dir ./test.sh --filter windShots
@MainActor @Test func windShots() throws {
    let env = ProcessInfo.processInfo.environment
    guard let looks = env["WIND_SHOTS"] else { return }
    let dir = URL(fileURLWithPath: env["SNAPSHOT_DIR"] ?? NSTemporaryDirectory() + "atrium-snapshots")
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let device = try #require(MTLCreateSystemDefaultDevice()), queue = try #require(device.makeCommandQueue())
    let size = CGSize(width: 1512, height: 982), (w, h) = (Int(size.width) * 2, Int(size.height) * 2)
    let descriptor = MTLTextureDescriptor.texture2DDescriptor(pixelFormat: .bgra8Unorm, width: w, height: h, mipmapped: false)
    descriptor.usage = [.renderTarget, .shaderRead]
    descriptor.storageMode = .shared
    let frames = Int((Double(env["SNAPSHOT_SECONDS"] ?? "") ?? 8) * 30)
    // with `WIND_CACHE`, the live satellite's pictures are that folder's too, not the app's
    let live = LiveClouds.folder
    if env["WIND_CACHE"] != nil { LiveClouds.folder = WindField.folder.appending(path: "wind-live") }
    defer {
        NSApplication.shared.appearance = nil
        LiveClouds.folder = live
    }
    if env["WIND_CACHE"] != nil {
        for place in 0...WindPlace.all.count { // 0 is where you are: its reply is `wind-2-3.json`, for the published pictures
            for zoom in [1, 2] {
                let file = WindField(place: place).file(zoom)
                guard let data = try? Data(contentsOf: file.deletingPathExtension().appendingPathExtension("json")),
                      let points = try? JSONDecoder().decode([WindField.Point].self, from: data),
                      let (cols, rows) = [WindPlace.first, (18, 12), (24, 16), WindField.grid(zoom)].first(where: { $0.cols * $0.rows == points.count }),
                      let forecast = WindField.forecast(from: points, cols: cols, rows: rows) else { continue }
                try forecast.kept.write(to: file)
            }
        }
    }

    for look in looks.split(separator: ";") {
        let parts = look.split(separator: ":", maxSplits: 1), name = String(parts[0])
        let settings = (parts.count > 1 ? parts[1] : "").split(separator: ",").map { $0.split(separator: "=") }.filter { $0.count == 2 }
        NSApplication.shared.appearance = NSAppearance(named: .darkAqua)
        for pair in settings {
            if pair[0] == "appearance" {
                NSApplication.shared.appearance = NSAppearance(named: pair[1] == "light" ? .aqua : .darkAqua)
            } else {
                UserDefaults.standard.set(Double(pair[1]).map { $0 as Any } ?? String(pair[1]), forKey: String(pair[0]))
            }
        }
        defer { for pair in settings { UserDefaults.standard.removeObject(forKey: String(pair[0])) } }

        let renderer = SKRenderer(device: device), began = CFAbsoluteTimeGetCurrent()
        renderer.scene = wind(size: size)
        let built = CFAbsoluteTimeGetCurrent() - began
        let texture = try #require(device.makeTexture(descriptor: descriptor)), pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].storeAction = .store
        let clock = ProcessInfo.processInfo.systemUptime + 1 // after SKRenderer's first update, as the render test does
        var cpu = 0.0, gpu = 0.0
        for frame in 0...frames {
            let start = CFAbsoluteTimeGetCurrent()
            renderer.update(atTime: clock + Double(frame) / 30)
            let buffer = try #require(queue.makeCommandBuffer())
            renderer.render(withViewport: CGRect(x: 0, y: 0, width: w, height: h), commandBuffer: buffer, renderPassDescriptor: pass)
            buffer.commit()
            buffer.waitUntilCompleted()
            if frame > frames - 30 {
                gpu += buffer.gpuEndTime - buffer.gpuStartTime
                cpu += CFAbsoluteTimeGetCurrent() - start - (buffer.gpuEndTime - buffer.gpuStartTime)
            }
        }
        var pixels = [UInt8](repeating: 0, count: w * h * 4)
        texture.getBytes(&pixels, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        #expect(Set(stride(from: 0, to: pixels.count, by: 3988).map { pixels[$0] }).count > 8, "\(name) rendered as a flat image")
        let hash = SHA256.hash(data: pixels).prefix(6).map { String(format: "%02x", $0) }.joined()

        let full = try #require(pixels.withUnsafeMutableBytes { raw in
            CGContext(data: raw.baseAddress, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue)?.makeImage()
        })
        let small = try #require(CGContext(data: nil, width: w / 2, height: h / 2, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                           bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
        small.interpolationQuality = .high
        small.draw(full, in: CGRect(x: 0, y: 0, width: w / 2, height: h / 2))
        let url = dir.appendingPathComponent("\(name).jpg")
        let file = try #require(CGImageDestinationCreateWithURL(url as CFURL, UTType.jpeg.identifier as CFString, 1, nil))
        CGImageDestinationAddImage(file, try #require(small.makeImage()), [kCGImageDestinationLossyCompressionQuality: 0.85] as CFDictionary)
        #expect(CGImageDestinationFinalize(file))
        print(String(format: "windShots %@: hash %@, cpu≈%.2f ms, gpu %.2f ms per frame, built in %.0f ms → %@", name, hash, cpu / 30 * 1000, gpu / 30 * 1000, built * 1000, url.path))
    }
}
