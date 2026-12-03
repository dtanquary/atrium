import CoreGraphics
import CoreLocation
import Foundation
import Testing
@testable import Atrium

/// A many-point Open-Meteo reply, shaped like a real one (an array in the order asked, each with its hourly wind),
/// becomes a forecast: directions the wind comes from turn into east and north components, and the grid's centre
/// is found, which is where the map is drawn.
@MainActor @Test func parsesWindGrid() throws {
    let here = CLLocationCoordinate2D(latitude: 42, longitude: -88)
    let points = WindField.points(around: here, zoom: 1)
    #expect(points.count == WindField.grid(1).cols * WindField.grid(1).rows)
    #expect(points[0].latitude < here.latitude && points[0].longitude < here.longitude) // south-west first
    #expect(points[WindField.grid(1).cols - 1].longitude > here.longitude) // then east along the row
    // rows are even on the map, which is Mercator, so they close up in latitude toward the pole; and the grid is 1.2
    // of the map's width across and 0.8 up, about its middle
    let (cols, rows) = WindField.grid(1), lats = stride(from: 0, to: points.count, by: cols).map { points[$0].latitude }
    #expect(lats[1] - lats[0] > lats[rows - 1] - lats[rows - 2])
    let map = WindMap(centre: here, kmAcross: WindField.spans[1], size: CGSize(width: 1000, height: 600))
    let (first, last) = (map.point(points[0].longitude, points[0].latitude), map.point(points[cols * rows - 1].longitude, points[cols * rows - 1].latitude))
    #expect(abs(first.x + 100) < 0.01 && abs(first.y + 100) < 0.01 && abs(last.x - 1100) < 0.01 && abs(last.y - 700) < 0.01)

    // a west wind of 10 m/s this hour, and a south wind of 10 m/s the next
    let reply = "[" + points.map { point in
        #"{"latitude":\#(point.latitude),"longitude":\#(point.longitude),"hourly":{"time":[1000,4600],"wind_speed_10m":[10,10],"wind_direction_10m":[270,180]}}"#
    }.joined(separator: ",") + "]"
    let forecast = try #require(WindField.forecast(from: Data(reply.utf8), zoom: 1))
    #expect(abs(forecast.centre.latitude - 42) < 0.01 && abs(forecast.centre.longitude + 88) < 0.01)
    #expect(abs(forecast.u[0][0] - 10) < 0.01 && abs(forecast.v[0][0]) < 0.01) // blowing toward the east
    #expect(abs(forecast.u[1][0]) < 0.01 && abs(forecast.v[1][0] - 10) < 0.01) // blowing toward the north
    #expect(WindField.forecast(from: Data("[]".utf8), zoom: 1) == nil)
}

/// The Earth background asks GIBS for tiles at about a pixel a point: Blue Marble at level 5 for half the continent and
/// 7 (its finest) for the region; for a town, Landsat at level 10 over Blue Marble, since Blue Marble runs out of detail.
@MainActor @Test func earthTileLevels() {
    let here = CLLocationCoordinate2D(latitude: 42, longitude: -88), size = CGSize(width: 1512, height: 982)
    let levels = { (km: Double) in Set(WindMap(centre: here, kmAcross: km, size: size).earthTiles(Imagery.layers(2)).map(\.level)) }
    #expect(levels(3500) == [5])
    #expect(levels(800) == [7])
    #expect(levels(100) == [7, 10])
    // yesterday's satellite goes over Blue Marble at every zoom, at its finest (8) in a town
    let satellite = { (km: Double) in Set(WindMap(centre: here, kmAcross: km, size: size).earthTiles(Imagery.layers(5)).map(\.level)) }
    #expect(satellite(3500) == [5] && satellite(100) == [7, 8])
    // on a Retina display a layer comes a level finer where it has one, for a pixel of its own to each of the screen's:
    // Blue Marble for half the continent, Landsat for a town; a region is already at Blue Marble's finest. Not the
    // night's lights, whose tiles are 400 KB each
    let sharp = { (km: Double, background: Int) in
        Set(WindMap(centre: here, kmAcross: km, size: size, pixels: 2).earthTiles(Imagery.layers(background)).map(\.level))
    }
    #expect(sharp(3500, 2) == [6] && sharp(800, 2) == [7] && sharp(100, 2) == [7, 11])
    #expect(sharp(3500, 3) == [5] && sharp(3500, 5) == [6, 5])
    let town = WindMap(centre: here, kmAcross: 100, size: size).earthTiles(Imagery.layers(2))
    #expect(town.filter(\.base).count == 2 && town.count == 20) // 42° N falls on a Blue Marble tile edge: 2 of them, 18 of Landsat's
    // the tile over the centre: 288/2^7 = 2.25° tiles from 180° W and 90° N
    #expect(town.contains { $0.remote.path.hasSuffix("BlueMarble_NextGeneration/default/500m/7/21/40.jpeg") })
}

/// The day map's sharpening brings out an edge and leaves broad areas, and the image's size, as they were.
@Test func windMapSharpensEdgesNotLevels() throws {
    let (w, h) = (64, 32)
    var grey = [UInt8](repeating: 51, count: w * h) // 0.2 on the left, 0.3 on the right
    for y in 0..<h { for x in w / 2..<w { grey[y * w + x] = 77 } }
    let context = try #require(CGContext(data: &grey, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                         space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
    let image = try #require(context.makeImage())
    let sharp = try #require(WindMap.sharpened(image))
    #expect(sharp.width == w && sharp.height == h)
    var out = [UInt8](repeating: 0, count: w * h)
    let reader = try #require(CGContext(data: &out, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w,
                                        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
    reader.draw(sharp, in: CGRect(x: 0, y: 0, width: w, height: h))
    let row = Array(out[(h / 2) * w..<(h / 2 + 1) * w])
    #expect(row[w / 2 - 1] < 46 && row[w / 2] > 82) // darker and lighter either side of the edge
    #expect(abs(Int(row[1]) - 51) <= 2 && abs(Int(row[w - 2]) - 77) <= 2) // far from it, the levels are kept
}

/// The map is Mercator at its centre's scale: a degree east and a degree north are drawn in their true proportion at
/// any latitude, so a low is round at the top of half a continent, where the plate carrée before drew it a fifth too
/// wide; and the zoom's span fills the width at the centre.
@Test func windMapKeepsShapes() {
    let map = WindMap(centre: CLLocationCoordinate2D(latitude: 42, longitude: -88), kmAcross: 3500, size: CGSize(width: 1512, height: 982))
    for lat in [32.0, 42, 52] {
        let east = map.point(-87, lat).x - map.point(-88, lat).x, north = map.point(-88, lat + 0.5).y - map.point(-88, lat - 0.5).y
        #expect(abs(east / north - cos(lat * .pi / 180)) < 0.002)
    }
    #expect(abs(map.point(-87, 42).x - map.point(-88, 42).x - 1512 / 3500 * 111.32 * cos(42 * .pi / 180)) < 0.05)
    #expect(map.point(-88, 42) == CGPoint(x: 756, y: 491))
    #expect(abs(WindMap.latitude(northing: WindMap.northing(61.5)) - 61.5) < 1e-9)
}

/// A tile is even in latitude and the map isn't, so tiles are drawn as strips: four plain grey tiles that meet at
/// the map's middle come out as one plain grey, with no seam between strips or tiles, at one and two pixels a point.
@Test func windMapHasNoSeams() throws {
    var grey = [UInt8](repeating: 100, count: 64 * 64)
    let context = try #require(CGContext(data: &grey, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 64,
                                         space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
    let tile = try #require(context.makeImage())
    for pixels in [1.0, 2] {
        // 9° tiles (level 5): columns 9 and 10 meet at 90° W, rows 4 and 5 at 45° N
        let map = WindMap(centre: CLLocationCoordinate2D(latitude: 45, longitude: -90), kmAcross: 1000, size: CGSize(width: 400, height: 300), pixels: pixels)
        let image = try #require(map.draw(grey: true, fill: 0, tiles: [(9, 9, 4, tile), (9, 10, 4, tile), (9, 9, 5, tile), (9, 10, 5, tile)]))
        #expect(image.width == Int(400 * pixels) && image.height == Int(300 * pixels))
        var out = [UInt8](repeating: 0, count: image.width * image.height)
        let reader = try #require(CGContext(data: &out, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width,
                                            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue))
        reader.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        #expect(out.min() == 100 && out.max() == 100, "pixels \(pixels): \(out.min() ?? 0) to \(out.max() ?? 0)")
    }
}

/// The field's blue says how hard the wind converges, for the streaks to brighten by as particles would crowd
/// together: the middle value in even air, above it where the wind closes in, below it where it spreads.
@MainActor @Test func windFieldMarksConvergence() {
    let (cols, rows) = (24, 16)
    func blue(_ u: (Float) -> Float) -> [UInt8] { // an east wind that varies across the grid, x from -1 to 1
        let field = (0..<rows).flatMap { _ in (0..<cols).map { u(Float($0) / Float(cols - 1) * 2 - 1) } }
        let forecast = WindField.Forecast(centre: CLLocationCoordinate2D(), cols: cols, rows: rows, times: [0], u: [field],
                                          v: [[Float](repeating: 0, count: cols * rows)])
        let bytes = WindField.texels(forecast, at: Date()).bytes
        return stride(from: 2, to: bytes.count, by: 4).map { bytes[$0] }
    }
    let middle = 30 * WindField.texels.x + WindField.texels.x / 2
    #expect(blue { _ in 5 }.allSatisfy { (127...128).contains($0) }) // 127.5, either side of it
    #expect(blue { -8 * $0 }[middle] > 140) // blowing in from both sides
    #expect(blue { 8 * $0 }[middle] < 115)
}

/// The map's tiles on disk are bounded: over the limit, the ones drawn longest ago go until three quarters of it are left.
@Test func windTileCacheIsBounded() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "atrium-tiles-\(UUID().uuidString)")
    defer { try? FileManager.default.removeItem(at: folder) }
    try FileManager.default.createDirectory(at: folder.appending(path: "day/6"), withIntermediateDirectories: true)
    for (age, name) in ["day/6/new.jpeg", "day/6/older.jpeg", "day/6/oldest.jpeg"].enumerated() {
        let file = folder.appending(path: name)
        try Data(count: 1000).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -3600 * Double(age))], ofItemAtPath: file.path)
    }
    EarthTiles.prune(folder, over: 3500)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.appending(path: "day/6").path).count == 3) // under the limit, all kept
    EarthTiles.prune(folder, over: 2500)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.appending(path: "day/6").path) == ["new.jpeg"]) // down to 1875 bytes or less
}
