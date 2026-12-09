import CoreGraphics
import CoreLocation
import Foundation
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
/// The count outlives a relaunch, forgets what is over a day old, and gives back a request that never arrived.
@Test func windCallsStayInsideTheAllowance() throws {
    let file = FileManager.default.temporaryDirectory.appending(path: "atrium-wind-calls-\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: file) }
    let now = Date(timeIntervalSince1970: 1_800_000_000), dense = 1457
    var calls = WindCalls(file: file)
    #expect(calls.allows(dense, at: now) && calls.fits(384, at: now))

    // a fetch of half the continent: four requests, each in a minute of its own
    calls.add(384, at: now)
    #expect(!calls.fits(358, at: now + 30) && !calls.fits(358, at: now + 62) && calls.fits(358, at: now + 66))
    #expect(calls.fits(16, at: now + 30)) // a small one still fits beside it
    for (k, request) in [358, 358, 357].enumerated() { calls.add(request, at: now + 66 * Double(k + 1)) }
    #expect(calls.count(in: 3600, at: now + 300) == dense && calls.count(in: 65, at: now + 300) == 0)

    // flipping through places: the hour allows a second and refuses a third, and takes it an hour later
    #expect(calls.allows(dense, at: now + 300))
    calls.add(dense, at: now + 300)
    #expect(!calls.allows(dense, at: now + 600) && calls.allows(384, at: now + 600))
    #expect(calls.allows(dense, at: now + 3600 + 301))

    // the day: five fetches of half the continent, 7,285 calls, and the sixth is refused until the first is a day old
    for k in 1...3 { calls.add(dense, at: now + 4 * 3600 * Double(k)) }
    let evening = now + 16 * 3600
    #expect(calls.count(in: 86400, at: evening) == 5 * dense)
    #expect(!calls.allows(dense, at: evening) && calls.allows(384, at: evening) && !calls.allows(800, at: evening))
    #expect(!calls.allows(dense, at: now + 86400 - 60) && calls.allows(dense, at: now + 86400 + 301))

    // kept on disk, so a relaunch knows the day; and a request that never arrived is given back
    var relaunched = WindCalls(file: file)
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
/// and the forecast the app would keep the same as the reply's.
@MainActor @Test func windFetchesAsTheAppWould() async throws {
    let env = ProcessInfo.processInfo.environment
    guard let folder = env["WIND_FETCH"] else { return }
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
    let made = WindCalls(file: count).made
    #expect(made.map { Int($0[1]) } == WindField.requests(zoom).map(\.count))
    #expect(zip(made, made.dropFirst()).allSatisfy { $1[0] - $0[0] > 60 })
    print(String(format: "WINDFETCH zoom %d: %d points in %d requests, %.0f s, %d bytes kept, %d hours → %@",
                 zoom, points.count, made.count, took, forecast.kept.count, forecast.times.count, file.path))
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
