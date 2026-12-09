import CoreLocation
import Foundation

/// Wind's count of its own Open-Meteo calls. Every grid point asked for is one call, and the free allowance, 10,000
/// a day, 5,000 an hour and 600 a minute, is shared by every wallpaper that asks for weather, so Wind keeps to a
/// share of each. A fetch that would take the last day past 8,000 or the last hour past 4,000 isn't made, and what
/// is cached shows on: flipping through zooms and places can't spend the day. And a request waits until the last
/// minute has had no more than 400 with it, which spreads half the continent's 1,457 points over three minutes.
/// Kept on disk beside the forecasts, under a kilobyte, so a relaunch doesn't forget the day; and read from there
/// each time it is asked, so however many fields there come to be (one for each place) they keep the one count.
struct WindCalls {
    static let limits = (day: 8000, hour: 4000, minute: 400)
    private let file: URL

    init(file: URL = URL.cachesDirectory.appending(path: "com.dtanquary.atrium/wind-calls.json")) { self.file = file }

    /// When each request went, in seconds since 1970, and the points it asked for: the last day's.
    // ponytail: the file is read at each question, a few a minute while a fetch waits and one each five minutes
    // otherwise. In memory, shared, if it is ever asked each frame.
    var made: [[Double]] { (try? JSONDecoder().decode([[Double]].self, from: Data(contentsOf: file))) ?? [] }

    /// The calls made in the `seconds` up to `now`.
    func count(in seconds: TimeInterval, at now: Date = Date()) -> Int {
        Int(made.filter { $0.count == 2 && abs(now.timeIntervalSince1970 - $0[0]) < seconds }.reduce(0) { $0 + $1[1] })
    }

    /// Whether a fetch of `calls` points keeps the day and the hour inside their limits.
    func allows(_ calls: Int, at now: Date = Date()) -> Bool {
        count(in: 86400, at: now) + calls <= Self.limits.day && count(in: 3600, at: now) + calls <= Self.limits.hour
    }

    /// Whether a request of `calls` points can go now. The minute is counted as 65 s: a request is counted here as
    /// it leaves and there as it arrives.
    func fits(_ calls: Int, at now: Date = Date()) -> Bool { count(in: 65, at: now) + calls <= Self.limits.minute }

    /// Counts a request of `calls` points sent at `now`; or takes one back that never arrived, with the time it
    /// was sent and its points below zero.
    func add(_ calls: Int, at now: Date = Date()) {
        let made = made.filter { abs(now.timeIntervalSince1970 - ($0.first ?? 0)) < 86400 } + [[now.timeIntervalSince1970, Double(calls)]]
        try? FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try? JSONEncoder().encode(made).write(to: file)
    }
}

extension WindField.Forecast {
    /// A forecast as the cache keeps it: where, the grid, the hours and what the reply held, then each kind of
    /// value by a name (`u` and `v`, `u1` and `v1` for the first height above the surface, `pressure`) as it sits in
    /// memory, four bytes each, an hour's grid after another.
    private struct Kept: Codable {
        var latitude: Double, longitude: Double, cols: Int, rows: Int, times: [Double], held: [String], grids: [String: Data]
    }

    /// The forecast for the cache, a binary property list (`plutil -p` prints it). Read back in a fraction of a
    /// millisecond: the reply's own JSON, as the cache was until 2026-12-08, took 40 ms of the main thread to decode
    /// for half the continent's grid, as Wind was built.
    var kept: Data {
        func packed(_ hours: [[Float]]) -> Data { hours.reduce(into: Data()) { data, hour in hour.withUnsafeBufferPointer { data.append($0) } } }
        var grids = ["u": packed(u), "v": packed(v)]
        for (k, wind) in aloft.enumerated() { (grids["u\(k + 1)"], grids["v\(k + 1)"]) = (packed(wind.u), packed(wind.v)) }
        if !pressure.isEmpty { grids["pressure"] = packed(pressure) }
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return (try? encoder.encode(Kept(latitude: centre.latitude, longitude: centre.longitude, cols: cols, rows: rows, times: times,
                                         held: held.sorted(), grids: grids))) ?? Data()
    }

    /// A forecast from the cache; nil for anything else, or a file cut short.
    init?(kept data: Data) {
        guard let kept = try? PropertyListDecoder().decode(Kept.self, from: data) else { return nil }
        let count = kept.cols * kept.rows, hours = kept.times.count
        func grids(_ name: String) -> [[Float]]? {
            guard let data = kept.grids[name], count > 0, hours > 0, data.count == hours * count * 4 else { return nil }
            return stride(from: 0, to: data.count, by: count * 4).map { at in
                [Float](unsafeUninitializedCapacity: count) { $1 = data.copyBytes(to: $0, from: at..<at + count * 4) / 4 }
            }
        }
        guard let u = grids("u"), let v = grids("v") else { return nil }
        self.init(centre: CLLocationCoordinate2D(latitude: kept.latitude, longitude: kept.longitude), cols: kept.cols, rows: kept.rows,
                  times: kept.times, u: u, v: v, held: Set(kept.held))
        while let u = grids("u\(aloft.count + 1)"), let v = grids("v\(aloft.count + 1)") { aloft.append((u, v)) }
        pressure = grids("pressure") ?? []
    }
}
