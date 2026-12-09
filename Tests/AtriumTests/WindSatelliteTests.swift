import CoreGraphics
import CoreLocation
import Foundation
import ImageIO
import SpriteKit
import Testing
import UniformTypeIdentifiers
@testable import Atrium

/// A JPEG of a size, painted by `draw` (origin bottom-left), as GIBS would send one.
private func jpeg(_ width: Int, _ height: Int, _ draw: (CGContext) -> Void) throws -> Data {
    let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                         bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue))
    draw(context)
    let data = NSMutableData(), destination = try #require(CGImageDestinationCreateWithData(data, UTType.jpeg.identifier as CFString, 1, nil))
    CGImageDestinationAddImage(destination, try #require(context.makeImage()), [kCGImageDestinationLossyCompressionQuality: 0.95] as CFDictionary)
    #expect(CGImageDestinationFinalize(destination))
    return data as Data
}

/// A plain JPEG of one grey.
private func jpeg(_ width: Int, _ height: Int, grey: CGFloat) throws -> Data {
    try jpeg(width, height) { context in
        context.setFillColor(CGColor(gray: grey, alpha: 1))
        context.fill(CGRect(x: 0, y: 0, width: width, height: height))
    }
}

/// The view of the render test's display at a place: 1512 × 982 points, two pixels to a point unless said.
private func view(_ latitude: Double, _ longitude: Double, km: Double, pixels: Double = 2) -> WindMap {
    WindMap(centre: CLLocationCoordinate2D(latitude: latitude, longitude: longitude), kmAcross: km, size: CGSize(width: 1512, height: 982), pixels: pixels)
}

/// Points `LiveClouds.folder` at a folder of the test's own for as long as `body` runs.
@MainActor private func inOwnFolder(_ body: (URL) throws -> Void) throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: "atrium-live-\(UUID().uuidString)"), before = LiveClouds.folder
    LiveClouds.folder = folder
    defer {
        LiveClouds.folder = before
        try? FileManager.default.removeItem(at: folder)
    }
    try body(folder)
}

/// The live satellite asks NASA's map service for the view on screen and a fiftieth more each side, in the map's own
/// Web Mercator metres, from the satellite nearer its longitude, at the display's pixels or the picture's own if
/// those are fewer. The bounds were worked out apart from the app (docs/wind/satellite.md, Checking it).
@Test func liveCloudsAskForTheView() throws {
    // half the continent at the stand-in place: the view is -12303230, 3382242 to -7734278, 6349643
    let continent = view(40, -90, km: 3500), bounds = continent.mercator
    #expect(abs(bounds.west + 12303230.18) < 0.01 && abs(bounds.south - 3382241.59) < 0.01 && abs(bounds.east + 7734278.16) < 0.01 && abs(bounds.north - 6349642.97) < 0.01)
    guard case .picture(let picture) = LiveClouds(continent) else { Issue.record("no picture for the stand-in place"); return }
    #expect(picture == LiveClouds.Picture(slot: "3500km-3024x1964", satellite: "GOES-East", west: -12394610, south: 3290862, east: -7642899, north: 6441023, width: 3145, height: 2085))
    #expect(picture.address.absoluteString == "https://gibs.earthdata.nasa.gov/wms/epsg3857/best/wms.cgi?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap"
        + "&LAYERS=GOES-East_ABI_GeoColor&CRS=EPSG:3857&BBOX=-12394610,3290862,-7642899,6441023&WIDTH=3145&HEIGHT=2085&FORMAT=image/jpeg")
    // its pixels are square on the map, and the picture serves the view it was asked for
    #expect(abs(Double(picture.east - picture.west) / Double(picture.width) - Double(picture.north - picture.south) / Double(picture.height)) < 1)
    #expect(picture.serves(continent))
    // its name says all of it, and reads back
    #expect(picture.name == "3500km-3024x1964,GOES-East,-12394610,3290862,-7642899,6441023,3145x2085.jpg")
    #expect(LiveClouds.Picture(name: picture.name) == picture)
    #expect(LiveClouds.Picture(name: ".DS_Store") == nil && LiveClouds.Picture(name: "3500km,GOES-East,1,2,3.jpg") == nil)

    // at a pixel a point the picture is half the size; over a region it stops at the satellite's own pixels (GIBS's
    // level 7, 1223 m of Web Mercator), where the display has three and a half times as many
    #expect(LiveClouds(view(40, -90, km: 3500, pixels: 1)) == .picture(LiveClouds.Picture(
        slot: "3500km-1512x982", satellite: "GOES-East", west: -12394610, south: 3290862, east: -7642899, north: 6441023, width: 1572, height: 1042)))
    #expect(LiveClouds(view(40, -90, km: 800)) == .picture(LiveClouds.Picture(
        slot: "800km-3024x1964", satellite: "GOES-East", west: -10561807, south: 4505924, east: -9475701, north: 5225961, width: 889, height: 589)))

    // the satellite by longitude: GOES-East hangs over 75.2° W, GOES-West over 137.2° W, and they change over at 106.2° W
    let satellite = { (latitude: Double, longitude: Double, km: Double) -> String? in
        if case .picture(let picture) = LiveClouds(view(latitude, longitude, km: km)) { picture.satellite } else { nil }
    }
    #expect(satellite(47.6, -122.3, 3500) == "GOES-West") // the Pacific Northwest, its far corner 65° round from the satellite
    #expect(satellite(21, -157, 800) == "GOES-West" && satellite(21, -157, 3500) == "GOES-West") // Hawaii
    #expect(satellite(39, -98, 3500) == "GOES-East" && satellite(18, -66, 3500) == "GOES-East") // the Great Plains, the Caribbean
    #expect(satellite(39.7, -106, 800) == "GOES-East" && satellite(39.7, -106.4, 800) == "GOES-West")
    #expect(satellite(-50, -68, 3500) == "GOES-East") // Patagonia
    // a display stood on end shows the same span along its longer side
    let portrait = WindMap(centre: CLLocationCoordinate2D(latitude: 40, longitude: -90), kmAcross: 3500 * 982 / 1512, size: CGSize(width: 982, height: 1512), pixels: 2)
    guard case .picture(let tall) = LiveClouds(portrait) else { Issue.record("no picture for a display stood on end"); return }
    #expect(tall.slot == "3500km-1964x3024" && tall.height > tall.width && tall.serves(portrait))
}

/// Where there can be no live picture the pick says which background stands in: Earth by day for a town, where a
/// pixel of the satellite's is 15 points wide, and yesterday's satellite wherever neither GOES sees the whole view.
@Test func liveCloudsFallBackOutOfSight() {
    #expect(LiveClouds(view(40, -90, km: 100)) == .tooClose) // a town, in the Americas or not
    #expect(LiveClouds(view(51.5, 0, km: 100)) == .tooClose)
    for (latitude, longitude) in [(55.0, -12.0), (41, 13), (37, 138), (51.5, 0), (-26, 28), (-34, 151)] { // the British Isles, the Mediterranean, Japan, London, Johannesburg, Sydney
        #expect(LiveClouds(view(latitude, longitude, km: 3500)) == .outOfSight && LiveClouds(view(latitude, longitude, km: 800)) == .outOfSight)
    }
    // the far north is seen too nearly edge on: half a continent about Edmonton reaches 73° round from GOES-West,
    // and about Anchorage 77°; a region about either is inside 70°
    #expect(LiveClouds(view(53.5, -113.5, km: 3500)) == .outOfSight && LiveClouds(view(61.2, -150, km: 3500)) == .outOfSight)
    if case .picture = LiveClouds(view(53.5, -113.5, km: 800)), case .picture = LiveClouds(view(61.2, -150, km: 800)) {} else { Issue.record("a northern region should be seen") }
    // the map service stops at the date line: the Aleutians' half continent lies across it
    #expect(LiveClouds(view(52, -175, km: 3500)) == .outOfSight)
}

/// A picture is drawn for a view only if it covers all of it and is fine enough: the same view after the map's
/// centre has moved a little (each forecast puts it some metres off), never another place or a coarser zoom.
@Test func liveCloudsServeOnlyTheirOwnView() throws {
    guard case .picture(let picture) = LiveClouds(view(40, -90, km: 3500)), case .picture(let region) = LiveClouds(view(40, -90, km: 800)) else {
        Issue.record("no picture for the stand-in place"); return
    }
    #expect(picture.serves(view(40.0005, -90.0005, km: 3500))) // 70 m off
    #expect(picture.serves(view(40.3, -90.5, km: 3500))) // 40 km: inside the margin, 2% of 3,500 km a side
    #expect(!picture.serves(view(41, -92, km: 3500))) // 200 km: past it
    #expect(region.serves(view(40, -90, km: 800)) && !region.serves(view(40, -90, km: 3500)))
    // half the continent's picture covers the region. At a pixel a point it has under half the detail the region
    // would ask for, and doesn't serve; on a Retina display it is within a quarter of the satellite's own pixels,
    // and does until the region's own picture is due
    guard case .picture(let coarse) = LiveClouds(view(40, -90, km: 3500, pixels: 1)) else { return }
    #expect(!coarse.serves(view(40, -90, km: 800, pixels: 1)) && picture.serves(view(40, -90, km: 800)))
    #expect(picture.serves(WindMap(centre: CLLocationCoordinate2D(latitude: 40, longitude: -90), kmAcross: 3500, size: CGSize(width: 700, height: 300), pixels: 2))) // Settings' copy: the same span, less tall
}

/// On disk each picture replaces the last one for its display and zoom, there are never more than `most` files, and
/// nothing is kept that isn't a picture of the size asked for with something in it.
@MainActor @Test func liveCloudsReplaceTheLast() throws {
    try inOwnFolder { folder in
        let files = { try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted() }
        func picture(_ slot: String, west: Int = 0) -> LiveClouds.Picture {
            LiveClouds.Picture(slot: slot, satellite: "GOES-East", west: west, south: 0, east: west + 40000, north: 30000, width: 40, height: 30)
        }
        let grey = try jpeg(40, 30, grey: 0.5)
        #expect(LiveClouds.stored().isEmpty) // no folder yet
        #expect(LiveClouds.keep(grey, as: picture("3500km-3024x1964")))
        #expect(try files() == ["3500km-3024x1964,GOES-East,0,0,40000,30000,40x30.jpg"])
        // the same view half an hour on, its centre a few metres off: one file still, the new one
        #expect(LiveClouds.keep(grey, as: picture("3500km-3024x1964", west: 70)))
        #expect(try files() == ["3500km-3024x1964,GOES-East,70,0,40070,30000,40x30.jpg"])
        // the same name again is the same file
        #expect(LiveClouds.keep(grey, as: picture("3500km-3024x1964", west: 70)))
        #expect(try files().count == 1)
        // another zoom and another display have files of their own
        #expect(LiveClouds.keep(grey, as: picture("800km-3024x1964")) && LiveClouds.keep(grey, as: picture("3500km-5120x2880")))
        #expect(try files().count == 3)

        // not a picture (the service's page of text for a bad request), the wrong size, and a frame the satellite missed
        let other = picture("800km-5120x2880")
        #expect(!LiveClouds.keep(Data("<?xml version='1.0'?><ServiceExceptionReport/>".utf8), as: other))
        #expect(!LiveClouds.keep(try jpeg(20, 15, grey: 0.5), as: other))
        #expect(!LiveClouds.keep(try jpeg(40, 30, grey: 0), as: other))
        #expect(try files().count == 3)

        // never more than `most`: the ones fetched longest ago go
        for (age, name) in try files().enumerated() { // the three so far are the oldest
            try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -3600 * Double(age + 1))], ofItemAtPath: folder.appending(path: name).path)
        }
        for display in 0..<LiveClouds.most { #expect(LiveClouds.keep(grey, as: picture("3500km-\(1000 + display)x800"))) }
        #expect(try files().count == LiveClouds.most && files().allSatisfy { $0.hasPrefix("3500km-1") })
        #expect(LiveClouds.stored().count == LiveClouds.most)
    }
}

/// No picture is fetched over a network marked expensive (a hotspot) or constrained (Low Data Mode): every fetch goes
/// through one session that is forbidden both, so the system refuses the request before anything is sent. And the
/// session keeps no cache of its own, so the file is the only copy. (That the system does refuse can't be shown from
/// a test: nothing here can mark a network.)
@Test func liveCloudsStayOffCostlyNetworks() {
    let configuration = LiveClouds.session.configuration
    #expect(!configuration.allowsExpensiveNetworkAccess && !configuration.allowsConstrainedNetworkAccess)
    #expect(configuration.urlCache == nil || configuration.urlCache?.diskCapacity == 0)
}

/// A picture is drawn where it lies in the view, whatever its own bounds, at the display's pixels; in Dark Mode a
/// bright one is dimmed as a whole to a mean of 0.26 and a dim one passes; in Light Mode nothing changes.
@MainActor @Test func liveCloudsAreDrawnInPlaceAndDimmedForDark() throws {
    try inOwnFolder { folder in
        let map = WindMap(centre: CLLocationCoordinate2D(latitude: 40, longitude: -90), kmAcross: 3500, size: CGSize(width: 300, height: 200), pixels: 2)
        let bounds = map.mercator, (wide, tall) = (bounds.east - bounds.west, bounds.north - bounds.south)
        // a picture twice the view each way about the same middle: white on the left, a dark grey on the right, and
        // a black band along its top, which the view never reaches
        let picture = LiveClouds.Picture(slot: "test", satellite: "GOES-East", west: Int(bounds.west - wide / 2), south: Int(bounds.south - tall / 2),
                                         east: Int(bounds.east + wide / 2), north: Int(bounds.north + tall / 2), width: 600, height: 400)
        #expect(LiveClouds.keep(try jpeg(600, 400) { context in
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(CGRect(x: 0, y: 0, width: 300, height: 400))
            context.setFillColor(CGColor(gray: 0.15, alpha: 1))
            context.fill(CGRect(x: 300, y: 0, width: 300, height: 400))
            context.setFillColor(CGColor(gray: 0, alpha: 1))
            context.fill(CGRect(x: 0, y: 350, width: 600, height: 50))
        }, as: picture))
        func greys(_ picture: LiveClouds.Picture = picture, dark: Bool) throws -> (left: UInt8, right: UInt8, top: UInt8, size: CGSize) {
            let image = try #require(map.clouds(picture, in: folder, dark: dark)).cgImage()
            var out = [UInt8](repeating: 0, count: image.width * image.height)
            out.withUnsafeMutableBytes {
                CGContext(data: $0.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: image.width,
                          space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)?
                    .draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            }
            let row = image.height / 2 * image.width
            return (out[row + image.width / 4], out[row + image.width * 3 / 4], out[2 * image.width + image.width / 4], CGSize(width: image.width, height: image.height))
        }
        let light = try greys(dark: false), dark = try greys(dark: true)
        #expect(light.size == CGSize(width: 600, height: 400) && dark.size == light.size) // the view's pixels, not the picture's
        #expect(light.left > 250 && (30...60).contains(light.right) && light.top > 250, "\(light)") // the view's top row is the picture's white, not its band
        // white over 0.4375 of the picture, the grey over as much and the band black: a mean near a half, so all of it is about halved
        let gain = LiveClouds.gain(mean: 0.4375 * (Double(light.left) + Double(light.right)) / 255)
        #expect((0.45...0.55).contains(gain) && abs(Double(dark.left) - 255 * gain) <= 4 && abs(Double(dark.right) - Double(light.right) * gain) <= 3, "\(dark)")
        let dim = LiveClouds.Picture(slot: "dim", satellite: picture.satellite, west: picture.west, south: picture.south, east: picture.east, north: picture.north, width: 600, height: 400)
        #expect(LiveClouds.keep(try jpeg(600, 400, grey: 0.2), as: dim))
        #expect(abs(Int(try greys(dim, dark: true).left) - Int(try greys(dim, dark: false).left)) <= 1) // a clear night passes as it is
        #expect(map.clouds(LiveClouds.Picture(slot: "none", satellite: "GOES-East", west: 0, south: 0, east: 1, north: 1, width: 1, height: 1), in: folder, dark: true) == nil)
    }
    #expect(LiveClouds.gain(mean: 0) == 1 && LiveClouds.gain(mean: 0.26) == 1 && LiveClouds.gain(mean: 0.52) == 0.5) // never brightened
}

/// Hidden until Dave says: without the `unfinished` default the live satellite isn't offered, the Background menu
/// lists its six picks, with no line under it (the look adds no row of its own), and a pick of it left stored from
/// when it was offered is drawn as yesterday's satellite, as a stored 6 always was. With the default it is the menu's
/// seventh pick, stored after the others, and still not the standard.
@MainActor @Test func liveCloudsAreHiddenUntilOffered() {
    let defaults = UserDefaults.standard, before = (defaults.object(forKey: "unfinished"), defaults.object(forKey: WindScene.background.key))
    defer {
        defaults.set(before.0, forKey: "unfinished")
        defaults.set(before.1, forKey: WindScene.background.key)
    }
    guard case .choice(let names) = WindScene.background.format else { Issue.record("Background is a menu"); return }
    #expect(names.count == 7 && names[5] == "Satellite, yesterday" && names[6] == "Satellite, live" && WindScene.background.standard == 2)
    #expect(WindScene.backgrounds(live: false) == [0, 1, 2, 3, 4, 5] && WindScene.backgrounds(live: true) == nil) // nil lists them all
    #expect(WindScene.background.range == 0...6) // or a stored 6 would be read as 5 with it offered

    defaults.removeObject(forKey: "unfinished")
    defaults.set(6.0, forKey: WindScene.background.key)
    #expect(!WindScene.offers(.satellite) && WindScene.picked == 5 && WindScene.status == nil)
    defaults.set(true, forKey: "unfinished")
    #expect(WindScene.offers(.satellite) && WindScene.picked == 6 && WindScene.status?.below == "wind.map")
    defaults.set(true, forKey: "wind.without.satellite")
    #expect(!WindScene.offers(.satellite) && WindScene.picked == 5)
    defaults.removeObject(forKey: "wind.without.satellite")
    defaults.set(3.0, forKey: WindScene.background.key)
    #expect(WindScene.picked == 3)
}

/// On the map: with the live satellite picked the scene shows the picture on disk for its view and says so under
/// the menu; when a new one is kept the map takes it at once and what was there fades out over it (a veil: the last
/// picture, or the plain ground before a first one), never a snap; and a town shows Earth by day and says why. The
/// picture is a made-up one in a folder of the test's own: nothing is fetched (a scene only fetches in a view).
@MainActor @Test func liveCloudsFadeInOverTheLast() throws {
    let defaults = UserDefaults.standard, keys = ["unfinished", WindScene.background.key, WindScene.zoom.key, WindScene.statusKey]
    let before = keys.map { defaults.object(forKey: $0) }
    defer { for (key, value) in zip(keys, before) { defaults.set(value, forKey: key) } }
    defaults.set(true, forKey: "unfinished")
    defaults.set(6.0, forKey: WindScene.background.key)
    defaults.set(2.0, forKey: WindScene.zoom.key)
    try inOwnFolder { folder in
        // the scene's own view: its forecast's centre, half the continent across the render test's display
        let size = CGSize(width: 1512, height: 982), centre = WindField.shared.forecast(zoom: 2).centre
        let pixels = Double(NSScreen.screens.first { $0.frame.size == size }?.backingScaleFactor ?? 2)
        let map = WindMap(centre: centre, kmAcross: WindField.spans[2], size: size, pixels: pixels)
        guard case .picture(let wanted) = LiveClouds(map) else { return } // a Mac whose forecast is for somewhere GOES doesn't see
        let texture = { (scene: SKScene) in (scene.children.first as? SKSpriteNode)?.texture }

        // nothing on disk yet: yesterday's stands in, and the line says it is waiting
        let waiting = wind(size: size)
        #expect(defaults.string(forKey: WindScene.statusKey) == "Waiting for the satellite's picture: showing yesterday's satellite.")
        #expect(waiting.childNode(withName: "veil") == nil)

        #expect(LiveClouds.keep(try jpeg(wanted.width, wanted.height, grey: 0.3), as: wanted))
        NotificationCenter.default.post(name: LiveClouds.changed, object: nil) // the first picture: over the ground, or yesterday's if its tiles are here
        #expect(texture(waiting) != nil && waiting.childNode(withName: "veil")?.hasActions() == true)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -1800)], ofItemAtPath: folder.appending(path: wanted.name).path)
        let scene = wind(size: size), shown = try #require(texture(scene))
        #expect(defaults.string(forKey: WindScene.statusKey)?.hasPrefix("Live: \(wanted.satellite), about an hour behind · fetched ") == true)
        #expect(scene.childNode(withName: "veil") == nil) // built with its picture: nothing to fade from
        LiveClouds.refused = true
        defer { LiveClouds.refused = false }
        NotificationCenter.default.post(name: LiveClouds.changed, object: nil) // a try a hotspot turned away, or another display's picture: nothing new for this one
        #expect(texture(scene) === shown && scene.childNode(withName: "veil") == nil)
        #expect(defaults.string(forKey: WindScene.statusKey)?.hasSuffix(" · the next not fetched on a hotspot or in Low Data Mode") == true)
        LiveClouds.refused = false

        // half an hour on, the next one
        #expect(LiveClouds.keep(try jpeg(wanted.width, wanted.height, grey: 0.6), as: wanted))
        NotificationCenter.default.post(name: LiveClouds.changed, object: nil)
        let veil = try #require(scene.childNode(withName: "veil") as? SKSpriteNode)
        #expect(veil.texture === shown && texture(scene) != nil && texture(scene) !== shown) // the new one under the old
        #expect(scene.children.firstIndex(of: veil) == 1 && veil.shader != nil && veil.hasActions()) // over the map, under the streaks
        NotificationCenter.default.post(name: LiveClouds.changed, object: nil) // told twice: still the one veil
        #expect(scene.children.filter { $0.name == "veil" }.count == 1 && scene.childNode(withName: "veil") === veil)

        // a town keeps its Landsat map, and says why
        defaults.set(0.0, forKey: WindScene.zoom.key)
        #expect(defaults.string(forKey: WindScene.statusKey)?.contains("Earth by day") == true)
        #expect(scene.childNode(withName: "veil") == nil) // a new zoom's map is drawn straight
    }
}
