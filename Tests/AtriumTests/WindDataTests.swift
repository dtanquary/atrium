import CoreGraphics
import CoreLocation
import Foundation
import SpriteKit
import Testing
@testable import Atrium

/// Wind runs at 30 fps on mains power, whatever Settings → Power picks there (60, or 120 on a fast display), and
/// at its wallpaper's 20 on battery: its scene holds the first on any power, its entry the second.
@MainActor @Test func windHolds30OnMainsPower() {
    let scene = WindScene(size: CGSize(width: 64, height: 64)), battery = allScenes.first { $0.name == "Wind" }?.batteryRate
    #expect(scene.mainsRate == 30 && scene.batteryRate == nil && battery == 20)
    let fps = { (pick: Double, fast: Bool) in
        Power.fps(pick: pick, plugged: fast ? 4 : 3, fast: fast, cap: battery, ceiling: scene.mainsRate, heat: .nominal)
    }
    #expect(fps(3, false) == 30 && fps(4, true) == 30) // mains power's 60 and 120
    #expect(fps(2, false) == 20 && fps(1, false) == 15 && fps(0, false) == 0) // battery's 30, its 15, and frozen
}

/// A made-up Open-Meteo reply for some points: `hours` of forecast from 1000 s, each point with the wind its place
/// in the grid gives it.
private func reply(_ points: [CLLocationCoordinate2D], places: [Int], hours: Int, wind: (Int) -> (speed: Double, from: Double)) -> [WindField.Point] {
    zip(points, places).map { point, place in
        WindField.Point(latitude: point.latitude, longitude: point.longitude, hourly: [
            "time": (0..<hours).map { 1000 + 3600 * Double($0) },
            "wind_speed_10m": [Double?](repeating: wind(place).speed, count: hours),
            "wind_direction_10m": [Double?](repeating: wind(place).from, count: hours),
        ])
    }
}

/// Half the continent has a grid of 47 × 31 points, twice a day with two days ahead; a region and a town are as they
/// were. Its 1,457 points go in four requests, none longer than a region's whole grid, which is also the most the
/// minute's share allows: first every other point of every other row, the whole view on the grid of before, and that
/// reply alone is a forecast for the same place. The four replies gathered are one reply in the grid's order, and
/// its forecast comes back from the cache as it went in.
@MainActor @Test func windGridForHalfTheContinent() throws {
    #expect(WindField.grid(0) == (12, 8) && WindField.grid(1) == (24, 16) && WindField.grid(2) == (47, 31))
    #expect(WindField.schedule(1) == (6 * 3600, 24) && WindField.schedule(2) == (12 * 3600, 48))
    #expect(WindField.requests(0) == [Array(0..<96)] && WindField.requests(1) == [Array(0..<384)])
    let requests = WindField.requests(2), (cols, rows) = WindField.grid(2)
    #expect(requests.map(\.count) == [384, 358, 358, 357] && requests.joined().sorted() == Array(0..<1457))
    #expect(requests.allSatisfy { $0.count <= WindCalls.limits.minute } && requests[0].count + requests[1].count > 600)
    #expect(requests[0].allSatisfy { $0 % cols % 2 == 0 && $0 / cols % 2 == 0 } && requests[0][1] == 2 && requests[0][24] == 2 * cols)

    let here = CLLocationCoordinate2D(latitude: 40, longitude: -90), points = WindField.points(around: here, zoom: 2)
    #expect(points.count == cols * rows)
    // each point blows from the west at as many m/s as its place in the grid, so a point out of place would show
    let replies = requests.map { request in reply(request.map { points[$0] }, places: request, hours: 49) { (Double($0), 270) } }
    let coarse = try #require(WindField.forecast(from: replies[0], cols: 24, rows: 16))
    #expect(abs(coarse.centre.latitude - 40) < 0.01 && abs(coarse.centre.longitude + 90) < 0.01)
    #expect(coarse.u[0][1] == 2 && coarse.u[0][24] == Float(2 * cols)) // the dense grid's every other point and row

    let gathered = WindField.gathered(replies, from: requests)
    #expect(gathered.count == 1457 && gathered[100].latitude == points[100].latitude)
    let forecast = try #require(WindField.forecast(from: JSONEncoder().encode(gathered), zoom: 2))
    #expect(forecast.cols == 47 && forecast.rows == 31 && forecast.times.count == 49 && forecast.u.count == 49)
    #expect(abs(forecast.centre.latitude - 40) < 0.01 && abs(forecast.centre.longitude + 90) < 0.01)
    #expect(forecast.u[48].enumerated().allSatisfy { abs($1 - Float($0)) < 0.001 } && forecast.v[48].allSatisfy { abs($0) < 0.001 })
    #expect(forecast.held == ["time", "wind_speed_10m", "wind_direction_10m"])
    // a reply for another grid is no forecast
    #expect(try WindField.forecast(from: JSONEncoder().encode(replies[0]), zoom: 2) == nil)

    // the cache: under a megabyte for two days of half the continent, the same forecast back, and nothing from a
    // file cut short or from the JSON the cache held before
    let kept = forecast.kept, back = try #require(WindField.Forecast(kept: kept))
    #expect(kept.count < 600_000 && back.u == forecast.u && back.v == forecast.v && back.times == forecast.times && back.held == forecast.held)
    #expect(back.cols == 47 && back.rows == 31 && back.centre.latitude == forecast.centre.latitude && back.centre.longitude == forecast.centre.longitude)
    #expect(WindField.Forecast(kept: kept.dropLast(8)) == nil)
    #expect(try WindField.Forecast(kept: JSONEncoder().encode(gathered)) == nil)
}

/// Wind counts its own Open-Meteo calls and keeps to its share of the free allowance: a fetch that would take the
/// last day past 8,000 calls, or the last hour past 4,000, is refused, and a request waits for a minute with room.
/// The count outlives a relaunch, forgets what is over a day old, and gives back a request that never arrived. It
/// is one count however many hold it: a field for each place would otherwise each spend a day of its own.
@Test func windCallsStayInsideTheAllowance() throws {
    let file = FileManager.default.temporaryDirectory.appending(path: "atrium-wind-calls-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: file) }
    let now = Date(timeIntervalSince1970: 1_800_000_000), dense = 1457
    let calls = WindCalls(file: file), another = WindCalls(file: file)
    #expect(calls.allows(dense, at: now) && calls.fits(384, at: now))

    // a fetch of half the continent: four requests, each in a minute of its own
    calls.add(384, at: now)
    #expect(!calls.fits(358, at: now + 30) && !calls.fits(358, at: now + 62) && calls.fits(358, at: now + 66))
    #expect(calls.fits(16, at: now + 30)) // a small one still fits beside it
    for (k, request) in [358, 358, 357].enumerated() { calls.add(request, at: now + 66 * Double(k + 1)) }
    #expect(calls.count(in: 3600, at: now + 300) == dense && calls.count(in: 65, at: now + 300) == 0)
    #expect(another.count(in: 3600, at: now + 300) == dense)

    // flipping through places: the hour allows a second and refuses a third, and takes it an hour later
    #expect(calls.allows(dense, at: now + 300))
    another.add(dense, at: now + 300)
    #expect(!calls.allows(dense, at: now + 600) && calls.allows(384, at: now + 600))
    #expect(calls.allows(dense, at: now + 3600 + 301))

    // the day: five fetches of half the continent, 7,285 calls, and the sixth is refused until the first is a day old
    for k in 1...3 { calls.add(dense, at: now + 4 * 3600 * Double(k)) }
    let evening = now + 16 * 3600
    #expect(calls.count(in: 86400, at: evening) == 5 * dense)
    #expect(!calls.allows(dense, at: evening) && calls.allows(384, at: evening) && !calls.allows(800, at: evening))
    #expect(!calls.allows(dense, at: now + 86400 - 60) && calls.allows(dense, at: now + 86400 + 301))

    // kept on disk, so a relaunch knows the day; and a request that never arrived is given back
    let relaunched = WindCalls(file: file)
    #expect(relaunched.count(in: 86400, at: evening) == 5 * dense)
    relaunched.add(384, at: evening)
    #expect(relaunched.count(in: 65, at: evening + 10) == 384)
    relaunched.add(-384, at: evening)
    #expect(relaunched.count(in: 65, at: evening + 10) == 0 && relaunched.count(in: 86400, at: evening) == 5 * dense)
    // what is over a day old is dropped as the next is counted, so the file stays a few lines
    relaunched.add(96, at: now + 3 * 86400)
    #expect(relaunched.made.count == 1 && WindCalls(file: file).count(in: 86400, at: now + 3 * 86400) == 96)
}

/// Not for every run: it spends the points of a zoom's grid, 1,457 for half the continent, of this Mac's 10,000
/// Open-Meteo calls a day.
///
///     WIND_FETCH=<folder> ./test.sh --filter windFetchesAsTheAppWould     # half the continent, a little over 3 minutes
///     WIND_FETCH=<folder> WIND_FETCH_ZOOM=1 ./test.sh --filter windFetchesAsTheAppWould     # a region, 384 calls
///
/// Fetches a zoom's grid around the stand-in place, 40° N 90° W, through the app's own fetch, with a count of its
/// own, and leaves the reply in the folder as one piece of JSON in the grid's order, for renders to be made from:
/// the whole grid with every hour asked for, every point counted, no two requests within a minute of each other,
/// and the forecast the app would keep the same as the reply's. With `WIND_FETCH_LOOKS=1` it asks as the app does
/// with `unfinished` set, for all that the looks being built draw from; run it alone then, as it holds that
/// setting while it waits.
@MainActor @Test func windFetchesAsTheAppWould() async throws {
    let env = ProcessInfo.processInfo.environment
    guard let folder = env["WIND_FETCH"] else { return }
    let looks = env["WIND_FETCH_LOOKS"] != nil, was = UserDefaults.standard.object(forKey: "unfinished")
    if looks { UserDefaults.standard.set(true, forKey: "unfinished") }
    defer { if looks { UserDefaults.standard.set(was, forKey: "unfinished") } }
    let zoom = Int(env["WIND_FETCH_ZOOM"] ?? "") ?? 2, here = CLLocationCoordinate2D(latitude: 40, longitude: -90)
    let count = FileManager.default.temporaryDirectory.appending(path: "atrium-wind-calls-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: count) }
    let cache = FileManager.default.temporaryDirectory.appending(path: "atrium-wind-\(UUID().uuidString).plist")
    defer { try? FileManager.default.removeItem(at: cache) }
    let points = WindField.points(around: here, zoom: zoom), start = Date()
    let reply = try #require(await WindField(calls: WindCalls(file: count)).fetch(points, zoom: zoom, into: cache))
    let took = Date().timeIntervalSince(start), data = try JSONEncoder().encode(reply)
    let file = URL(fileURLWithPath: folder).appending(path: "wind-zoom\(zoom)-40N90W-\(Int(Date().timeIntervalSince1970)).json")
    try data.write(to: file)
    let forecast = try #require(WindField.forecast(from: data, zoom: zoom)), kept = try #require(WindField.Forecast(kept: Data(contentsOf: cache)))
    #expect(forecast.times.count == WindField.schedule(zoom).hours + 1 && forecast.u.count == forecast.times.count)
    #expect(abs(forecast.centre.latitude - 40) < 0.2 && abs(forecast.centre.longitude + 90) < 0.2)
    #expect(forecast.u.joined().contains { $0 != 0 } && kept.u == forecast.u && kept.v == forecast.v && kept.times == forecast.times)
    #expect(forecast.held.isSuperset(of: WindField.variables(zoom)) && forecast.aloft.count == (looks && zoom > 0 ? 2 : 0) && kept.aloft.count == forecast.aloft.count)
    let made = WindCalls(file: count).made
    #expect(made.map { Int($0[1]) } == WindField.requests(zoom).map(\.count))
    #expect(zip(made, made.dropFirst()).allSatisfy { $1[0] - $0[0] > 60 })
    print(String(format: "WINDFETCH zoom %d: %d points in %d requests, %.0f s, %d variables, %d bytes kept, %d hours → %@",
                 zoom, points.count, made.count, took, forecast.held.count - 1, forecast.kept.count, forecast.times.count, file.path))
}

/// What brightness and colour take as a strong wind. On half the continent's grid one cell far above everything
/// round it (a mountain front) doesn't set it, or the whole map dims to make room for it, and a wind four
/// neighbouring points share does; nor does a wind more than a day ahead. The texture's own scale still covers
/// every value, so nothing is cut off. On a region's grid it is the strongest wind in the forecast, as it was.
@MainActor @Test func windStrongIgnoresOneCell() {
    func strong(cols: Int, rows: Int, hours: Int = 1, _ speed: (Int, Int) -> Float) -> (vmax: Float, strong: Float) {
        let u = (0..<hours).map { h in (0..<cols * rows).map { speed($0, h) } }, calm = [Float](repeating: 0, count: cols * rows)
        let forecast = WindField.Forecast(centre: CLLocationCoordinate2D(), cols: cols, rows: rows, times: (0..<hours).map { Double($0) * 3600 },
                                          u: u, v: [[Float]](repeating: calm, count: hours))
        let field = WindField.texels(forecast, at: Date(timeIntervalSince1970: 0))
        return (field.vmax, field.strong)
    }
    let spike = 12 * 47 + 20, block = [spike, spike + 1, spike + 47, spike + 48]
    #expect(strong(cols: 47, rows: 31) { place, _ in place == spike ? 25 : 10 } == (25, 10))
    #expect(strong(cols: 47, rows: 31) { place, _ in block.contains(place) ? 25 : 10 } == (25, 25))
    #expect(strong(cols: 47, rows: 31, hours: 49) { _, hour in hour == 40 ? 25 : 10 } == (25, 10)) // a blow two days off
    #expect(strong(cols: 47, rows: 31, hours: 49) { _, hour in hour == 20 ? 25 : 10 } == (25, 25))
    #expect(strong(cols: 24, rows: 16) { place, _ in place == 100 ? 25 : 10 } == (25, 25))
}

/// The rows Settings lists for Wind with none of the looks being built offered: today's.
private let rowsToday = ["wind.zoom", "wind.map", "wind.mapOpacity", "wind.mapBrightness", "wind.mapSaturation",
                         "wind.look", "wind.speed", "wind.length", "wind.density", "wind.wash"]

/// The Height menu, hidden as unfinished. Settings lists it under Zoom only while it is offered, and not at My town;
/// and only then does a region's or half the continent's request ask for the wind at 850 and 250 hPa, six of the
/// ten variables a point may ask for as one call. A town's never does. A reply with them is three fields, each
/// height drawn from its own, and the cache gives them back; a reply without them, or with no values for one,
/// draws the surface whatever is picked.
@MainActor @Test func windHeights() throws {
    #expect(!WindScene.offers(.height) && WindScene.rows(height: false).map(\.key) == rowsToday)
    #expect(WindScene.rows(height: true).map(\.key) == ["wind.zoom", "wind.height"] + rowsToday[1...])
    let menu = WindScene.height
    #expect(menu.standard == 0 && menu.format == .choice(["Surface", "Cloud level", "Jet stream"]) && menu.shownWhen == WindScene.zoom.key)
    #expect(!menu.shows(gate: 0, hide: 0) && menu.shows(gate: 1, hide: 0) && menu.shows(gate: 2, hide: 0)) // by Zoom's pick

    let surface = ["wind_speed_10m", "wind_direction_10m"]
    #expect((0...2).allSatisfy { WindField.variables($0, height: false) == surface } && WindField.variables(0, height: true) == surface)
    #expect(WindField.variables(2) == surface) // as it stands, with `unfinished` unset
    let asked = WindField.variables(2, height: true)
    #expect(asked.count == 6 && Array(asked.prefix(2)) == surface && WindField.variables(1, height: true) == asked)

    // from the west at 5 m/s at the surface, from the south at 20 at cloud level, from the east at 60 in the jet
    let points = WindField.points(around: CLLocationCoordinate2D(latitude: 40, longitude: -90), zoom: 1)
    var full = reply(points, places: Array(points.indices), hours: 25) { _ in (5, 270) }
    for k in full.indices {
        for (name, value) in [("wind_speed_850hPa", 20.0), ("wind_direction_850hPa", 180), ("wind_speed_250hPa", 60), ("wind_direction_250hPa", 90)] {
            full[k].hourly[name] = [Double?](repeating: value, count: 25)
        }
    }
    let forecast = try #require(WindField.forecast(from: full, cols: 24, rows: 16))
    #expect(forecast.held.isSuperset(of: asked) && forecast.aloft.count == 2)
    let fields = (0...3).map { WindField.texels(forecast.at(height: $0), at: Date(timeIntervalSince1970: 1000)) }
    #expect(zip(fields.map(\.vmax), [5, 20, 60, 5]).allSatisfy { abs($0 - $1) < 0.001 }) // a height it hasn't is the surface
    let middle = (WindField.texels.y / 2 * WindField.texels.x + WindField.texels.x / 2) * 4 // red is toward the east, green the north
    #expect(fields.map { $0.bytes[middle] } == [255, 128, 0, 255] && fields.map { $0.bytes[middle + 1] } == [128, 255, 128, 128])

    let back = try #require(WindField.Forecast(kept: forecast.kept))
    #expect(back.u == forecast.u && back.aloft.count == 2 && back.aloft[0].v == forecast.aloft[0].v && back.aloft[1].u == forecast.aloft[1].u)
    #expect(back.held == forecast.held)

    var hollow = full // a model with no wind at 250 hPa answers with no values
    for k in hollow.indices { hollow[k].hourly["wind_speed_250hPa"] = [Double?](repeating: nil, count: 25) }
    let without = try #require(WindField.forecast(from: hollow, cols: 24, rows: 16))
    #expect(without.aloft.isEmpty && without.at(height: 1).u == without.u && without.held.isSuperset(of: asked))
    let plain = try #require(WindField.forecast(from: reply(points, places: Array(points.indices), hours: 25) { _ in (5, 270) }, cols: 24, rows: 16))
    #expect(plain.aloft.isEmpty && !plain.held.isSuperset(of: asked) && WindField.Forecast(kept: plain.kept)?.aloft.isEmpty == true)
}

/// A fetch of half the continent that loses a request part of the way keeps what had landed, and the next fetch for
/// the same points asks only for the rest: the calls are spent either way. And a reply asked for after the hour has
/// turned, whose hours start an hour later, is moved onto the first reply's hours, so no point is drawn an hour
/// ahead of its neighbours.
@MainActor @Test func windFetchGoesOnFromWhatLanded() async throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "atrium-wind-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    let field = WindField(calls: WindCalls(file: folder.appending(path: "calls.json")))
    let points = WindField.points(around: CLLocationCoordinate2D(latitude: 40, longitude: -90), zoom: 2), requests = WindField.requests(2)
    // Open-Meteo, but its third answer is lost and its later ones come after the hour has turned. The wind at every
    // point blows from the west at as many m/s as hours have passed since 1000 s.
    var asked: [Int] = []
    field.transport = { some, _ in
        asked.append(some.count)
        guard asked.count != 3 else { return nil }
        let late = asked.count > 3 ? 1.0 : 0
        return some.map { WindField.Point(latitude: $0.latitude, longitude: $0.longitude, hourly: [
            "time": (0..<49).map { 1000 + 3600 * (Double($0) + late) }, "wind_speed_10m": (0..<49).map { Double($0) + late },
            "wind_direction_10m": [Double?](repeating: 270, count: 49),
        ]) }
    }
    #expect(await field.fetch(points, zoom: 2, into: folder.appending(path: "wind.plist")) == nil && asked == [384, 358, 358])
    #expect(!FileManager.default.fileExists(atPath: folder.appending(path: "wind.plist").path))
    let reply = try #require(await field.fetch(points, zoom: 2, into: folder.appending(path: "wind.plist")))
    #expect(asked == [384, 358, 358, 358, 357] && reply.count == 1457) // the two that had landed weren't asked again
    let forecast = try #require(WindField.Forecast(kept: Data(contentsOf: folder.appending(path: "wind.plist"))))
    #expect(forecast.times.first == 1000 && forecast.times.count == 49)
    let early = requests[0][7], later = requests[3][7] // a point of the first reply, and one of a reply that came after the hour
    #expect(forecast.u[5][early] == 5 && forecast.u[5][later] == 5 && forecast.u[48][later] == 48)
    #expect(forecast.u[0][early] == 0 && forecast.u[0][later] == 1) // before its first hour, its first
    // the third fetch starts from nothing
    #expect(await field.fetch(points, zoom: 2, into: folder.appending(path: "wind.plist")) != nil && asked.count == 9)
}

/// The isobars, hidden as unfinished and off unless turned on. Offered, their switch is listed under Height and not
/// at My town, and a region's or half the continent's request asks for the pressure at sea level, seven variables
/// with the heights' of the ten a point may ask for as one call. A reply's pressure is kept only if every point
/// and hour has it. Of a made-up round low every line is one closed ring at the radius its pressure is found at,
/// each tenth hPa is among them, and its middle is the one mark, a low.
@MainActor @Test func windIsobarsOfAMadeUpLow() throws {
    #expect(!WindScene.offers(.isobars) && WindScene.rows(height: false, isobars: false).map(\.key) == rowsToday)
    #expect(WindScene.rows(height: true, isobars: true).map(\.key) == ["wind.zoom", "wind.height", "wind.isobars"] + rowsToday[1...])
    let toggle = WindScene.isobars
    #expect(toggle.standard == 0 && toggle.format == .toggle && !toggle.shows(gate: 0, hide: 0) && toggle.shows(gate: 2, hide: 0))
    let surface = ["wind_speed_10m", "wind_direction_10m"]
    #expect(WindField.variables(2, height: false, isobars: true) == surface + ["pressure_msl"])
    #expect(WindField.variables(0, height: true, isobars: true) == surface && WindField.variables(1, height: true, isobars: true).count == 7)
    #expect(WindField.variables(1) == surface) // as it stands, with `unfinished` unset

    // 1013 hPa with a low 24.5 deep in the middle of half the continent's grid, round on the map
    let (cols, rows) = WindField.grid(2), points = WindField.points(around: CLLocationCoordinate2D(latitude: 40, longitude: -90), zoom: 2)
    var made = reply(points, places: Array(points.indices), hours: 3) { _ in (5, 270) }
    for k in made.indices {
        let x = Double(k % cols - cols / 2), y = Double(k / cols - rows / 2)
        made[k].hourly["pressure_msl"] = [Double?](repeating: 1013 - 24.5 * exp(-(x * x + y * y) / 60), count: 3)
    }
    let forecast = try #require(WindField.forecast(from: made, cols: cols, rows: rows))
    #expect(forecast.pressure.count == 3 && forecast.pressure[0].count == cols * rows && forecast.aloft.isEmpty)
    #expect(WindField.Forecast(kept: forecast.kept)?.pressure == forecast.pressure)
    var holed = made
    holed[40].hourly["pressure_msl"]?[1] = nil
    let without = try #require(WindField.forecast(from: holed, cols: cols, rows: rows))
    #expect(without.pressure.isEmpty && Isobars.fine(without, at: Date(timeIntervalSince1970: 1000)) == nil)

    let fine = try #require(Isobars.fine(forecast, at: Date(timeIntervalSince1970: 1000)))
    #expect(fine.count == 185 * 121)
    let middle = CGPoint(x: Double(cols / 2) * 4, y: Double(rows / 2) * 4) // four cells to a grid point each way
    for level in stride(from: Float(990), through: 1012, by: 2) {
        let lines = Isobars.lines(fine, at: level), radius = 4 * sqrt(-60 * log(Double(1013 - level) / 24.5))
        #expect(lines.count == 1 && lines.first?.first == lines.first?.last, "one closed ring at \(level) hPa")
        #expect(lines.joined().allSatisfy { abs(hypot($0.x - middle.x, $0.y - middle.y) - radius) < 0.5 }, "at \(level) hPa, \(radius) cells out")
        #expect((lines.first?.count ?? 0) > Int(2 * radius)) // a ring through its cells, not a few points
    }
    #expect(Isobars.lines(fine, at: 986).isEmpty && Isobars.lines(fine, at: 1014).isEmpty)
    let marks = Isobars.extremes(fine)
    #expect(marks.count == 1 && marks.first?.a == Int(middle.x) && marks.first?.b == Int(middle.y) && marks.first?.high == false)

    // the picture: transparent but for the lines and the mark, at the display's pixels
    let image = try #require(Isobars.image(fine, size: CGSize(width: 368, height: 240), pixels: 2, over: CGRect(x: 0, y: 0, width: 368, height: 240), dark: true))
    #expect(image.width == 736 && image.height == 480)
    let bytes = try #require(image.dataProvider?.data as Data?), alphas = stride(from: 3, to: bytes.count, by: 4).map { bytes[bytes.startIndex + $0] }
    let inked = alphas.filter { $0 > 0 }.count
    #expect(alphas[0] == 0 && inked > 2000 && inked < alphas.count / 4)
}

/// On the desktop the isobars are a layer between the map and the streaks, there only while they are offered, their
/// switch is on and the forecast has the pressure: not with `unfinished` set alone, and not at My town.
@MainActor @Test func windIsobarsAreOffUnlessTurnedOn() throws {
    _ = WindScene.knobs // what Settings lists is taken once: before `unfinished` is set here, as at a launch without it
    let defaults = UserDefaults.standard, keys = ["unfinished", "wind.isobars", "wind.zoom"], were = keys.map { defaults.object(forKey: $0) }
    let had = WindField.shared.forecast(zoom: 1)
    defer {
        for (key, was) in zip(keys, were) { defaults.set(was, forKey: key) }
        WindField.shared.show(had, zoom: 1)
    }
    let points = WindField.points(around: CLLocationCoordinate2D(latitude: 40, longitude: -90), zoom: 1)
    var made = reply(points, places: Array(points.indices), hours: 3) { _ in (5, 270) }
    for k in made.indices { made[k].hourly["pressure_msl"] = [Double?](repeating: 1000 + Double(k % 24), count: 3) }
    WindField.shared.show(try #require(WindField.forecast(from: made, cols: 24, rows: 16)), zoom: 1)
    defaults.set(1, forKey: "wind.zoom")

    let scene = WindScene(size: CGSize(width: 320, height: 200))
    let layers = { scene.children.map { $0 is SKEffectNode ? "streaks" : ($0 as? SKSpriteNode)?.texture == nil ? "bare" : "picture" } }
    let before = layers()
    #expect(before.count == 2 && before.last == "streaks")
    defaults.set(1, forKey: "wind.isobars") // not offered: `unfinished` is unset
    #expect(layers() == before)
    defaults.set(0, forKey: "wind.isobars")
    defaults.set(true, forKey: "unfinished") // offered, and still off
    #expect(layers() == before)
    defaults.set(1, forKey: "wind.isobars")
    #expect(layers() == [before[0], "picture", "streaks"])
    defaults.set(0, forKey: "wind.zoom") // a town has no pressure to draw
    #expect(layers().count == 2)
    defaults.set(1, forKey: "wind.zoom")
    #expect(layers().count == 3)
    defaults.set(0, forKey: "wind.isobars")
    #expect(layers() == before)
}

/// Four more palettes, hidden as unfinished: Ember, Sunset, Aurora and Brass. Until they are offered Settings lists
/// the six of before, Random draws from those six alone, and one of the four left in the defaults from a time it
/// was offered is no pick at all, so it is drawn as Random. Offered, each is listed after the six and picked by its
/// name, and Random reaches them. On the main actor, as the tests that set `unfinished` are: off it, the first line
/// read the switch while one of them had it on (the whole suite of 2026-12-09).
@MainActor @Test func windHiddenPalettesStayOutOfRandom() {
    let six = ["Midnight", "Sapphire", "Lagoon", "Amethyst", "Garnet", "Silver"], four = ["Ember", "Sunset", "Aurora", "Brass"]
    #expect(!WindScene.offers(.palettes) && WindScene.offered(more: false).map(\.name) == six)
    #expect(WindScene.offered(more: true).map(\.name) == six + four && WindScene.morePalettes.allSatisfy { $0.stops.count == 4 })
    let hidden = WindScene.morePalettes.map(\.stops), shown = WindScene.palettes.map(\.stops)
    #expect((0..<400).allSatisfy { _ in shown.contains(WindScene.stops(named: "", more: false)) }) // Random
    #expect((0..<100).allSatisfy { _ in shown.contains(WindScene.stops(named: "Ember", more: false)) })
    #expect(WindScene.stops(named: "Garnet", more: false) == shown[4] && WindScene.stops(named: "Garnet", more: true) == shown[4])
    #expect(four.indices.allSatisfy { WindScene.stops(named: four[$0], more: true) == hidden[$0] })
    #expect((0..<400).contains { _ in hidden.contains(WindScene.stops(named: "", more: true)) })
    #expect(WindScene.stops(named: "Ember", more: true) == [[0.45, 0.10, 0.06], [0.85, 0.28, 0.08], [1.00, 0.62, 0.20], [1.00, 0.93, 0.70]])
    // calm to strong, each brighter than the last: the shader's ramp runs through them in order
    let luma = { (c: SIMD3<Float>) in 0.2126 * c.x + 0.7152 * c.y + 0.0722 * c.z }
    #expect(WindScene.morePalettes.allSatisfy { palette in zip(palette.stops, palette.stops.dropFirst()).allSatisfy { luma($0) < luma($1) } })
}
