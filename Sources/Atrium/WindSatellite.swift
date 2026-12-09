import SpriteKit

/// What Wind's "Satellite, live" background shows for a view: tonight's clouds under tonight's wind, where one of
/// NOAA's two GOES satellites sees it. NASA's GIBS serves their GeoColor picture, a frame for every 10 minutes that
/// reaches it 35 to 70 minutes behind the sky: true colour by day, and by night infrared cloud (low cloud pale blue,
/// high cloud grey) over a still of the city lights. Its map service hands back any view of it in Web Mercator,
/// which is the map's own projection (`WindMap`), as one JPEG, so there are no tiles and no strips. NOAA's imagery,
/// free to use with its credit, no key; GIBS asks to be acknowledged (Settings → About). docs/wind/satellite.md has
/// the terms, the sizes and the trials.
enum LiveClouds: Equatable {
    /// A satellite sees the view: the picture to ask for.
    case picture(Picture)
    /// A town: a pixel of the satellite's would be 15 points wide, so it keeps Earth by day's Landsat.
    case tooClose
    /// Neither satellite sees all of it (Europe, Africa, Asia, the far north and south), or it lies across the date
    /// line, where the map service stops: yesterday's satellite stands in.
    case outOfSight

    /// The satellites, by the name GIBS's layers begin with, and the longitude each hangs over.
    static let satellites = [(name: "GOES-East", longitude: -75.2), (name: "GOES-West", longitude: -137.2)]
    /// How far round the Earth from the point under a satellite a view's corners may lie, in degrees. The pictures
    /// run to 76°, but past 70° the ground is seen so nearly edge on that it is haze and smear (the stand-in place
    /// from GOES-West, 45° to 76° off: docs/wind/satellite.md).
    static let sight = 70.0
    /// The shortest span a view may have along its longer side, in km: under it a pixel of the picture is more than
    /// four points wide.
    static let nearest = 400.0
    /// A pixel of the pictures as GIBS keeps them, in Web Mercator metres (its level 7: 0.94 km of ground at 40° N).
    /// None is asked for finer: GIBS would only repeat pixels, which Core Graphics smooths better.
    static let native = 1222.99
    /// How far past its view a picture reaches on each side, as a share of the view's width. The map's centre is
    /// the forecast grid's, which moves some metres with each new forecast, and a picture drawn where it lies still
    /// covers the view after it has.
    static let margin = 0.02
    /// Web Mercator's radius, in metres.
    static let earth = 6378137.0
    /// How long a picture serves before the next is fetched, and the most that are ever kept on disk.
    static let every: TimeInterval = 30 * 60, most = 8

    /// One picture: which satellite's, its edges in Web Mercator metres and its size in pixels.
    struct Picture: Equatable {
        /// The view it was fetched for, by span and by the display's pixels ("3500km-3024x1964"): the next picture
        /// for the same one replaces it.
        let slot: String
        let satellite: String
        let west, south, east, north: Int
        let width, height: Int

        /// Its file's name, which says all of it.
        var name: String { "\(slot),\(satellite),\(west),\(south),\(east),\(north),\(width)x\(height).jpg" }

        /// The address of the latest picture of its bounds: GIBS's map service (WMS), which with no time asked for
        /// sends the newest. The request names the bounds and nothing else, the same view Wind's tiles are asked for.
        var address: URL {
            URL(string: "https://gibs.earthdata.nasa.gov/wms/epsg3857/best/wms.cgi?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap"
                + "&LAYERS=\(satellite)_ABI_GeoColor&CRS=EPSG:3857&BBOX=\(west),\(south),\(east),\(north)&WIDTH=\(width)&HEIGHT=\(height)&FORMAT=image/jpeg")!
        }

        /// Whether it can be drawn for a view: all of the view lies inside it, and it is no coarser than half again
        /// what the view would ask for (so a picture of half the continent never stands for a region).
        func serves(_ map: WindMap) -> Bool {
            let view = map.mercator
            guard Double(west) <= view.west, Double(south) <= view.south, Double(east) >= view.east, Double(north) >= view.north else { return false }
            return Double(east - west) / Double(width) <= 1.5 * max((view.east - view.west) / (Double(map.size.width) * map.pixels), LiveClouds.native)
        }
    }

    /// What a view gets: a picture from the satellite nearer its longitude if every corner is in that one's sight.
    init(_ map: WindMap) {
        guard map.kmAcross * Double(max(map.size.width, map.size.height) / map.size.width) >= Self.nearest else { self = .tooClose; return }
        let view = map.mercator, pad = Self.margin * (view.east - view.west)
        let (west, south, east, north) = ((view.west - pad).rounded(.down), (view.south - pad).rounded(.down), (view.east + pad).rounded(.up), (view.north + pad).rounded(.up))
        let satellite = Self.satellites.min { abs(remainder(map.centre.longitude - $0.longitude, 360)) < abs(remainder(map.centre.longitude - $1.longitude, 360)) }!
        let seen = [(west, south), (west, north), (east, south), (east, north)].allSatisfy { x, y in
            abs(x) <= .pi * Self.earth
                && cos(WindMap.latitude(northing: y / Self.earth) * .pi / 180) * cos(x / Self.earth - satellite.longitude * .pi / 180) >= cos(Self.sight * .pi / 180)
        }
        guard seen else { self = .outOfSight; return }
        let pixels = (width: (Double(map.size.width) * map.pixels).rounded(), height: (Double(map.size.height) * map.pixels).rounded())
        let width = min((pixels.width * (1 + 2 * Self.margin)).rounded(), ((east - west) / Self.native).rounded(.up))
        self = .picture(Picture(slot: "\(Int((map.kmAcross * Double(max(map.size.width, map.size.height) / map.size.width)).rounded()))km-\(Int(pixels.width))x\(Int(pixels.height))",
                                satellite: satellite.name, west: Int(west), south: Int(south), east: Int(east), north: Int(north),
                                width: Int(width), height: Int((width * (north - south) / (east - west)).rounded())))
    }

    /// The line Settings shows under the Background menu while the live satellite is picked: what is on the map, and
    /// why where it isn't the live picture. `fetched` is when the picture on the map arrived, nil with none.
    @MainActor func status(fetched: Date?) -> String {
        switch self {
        case .tooClose: return "A town is too close for the satellite, whose pixels are a kilometre wide: showing Earth by day."
        case .outOfSight: return "The GOES satellites see only the Americas: showing yesterday's satellite here."
        case .picture(let picture):
            let held = Self.refused ? "not fetched on a hotspot or in Low Data Mode" : nil
            guard let fetched else { return (held.map { "Live clouds are \($0)" } ?? "Waiting for the satellite's picture") + ": showing yesterday's satellite." }
            let when = fetched.formatted(date: Calendar.current.isDateInToday(fetched) ? .omitted : .abbreviated, time: .shortened)
            return "Live: \(picture.satellite), about an hour behind · fetched \(when)" + (held.map { " · the next \($0)" } ?? "")
        }
    }
}

extension LiveClouds.Picture {
    /// The picture a file's name describes; nil for any other file.
    init?(name: String) {
        let parts = name.dropLast(4).split(separator: ","), edges = parts.dropFirst(2).prefix(4).compactMap { Int($0) }
        let size = parts.last?.split(separator: "x").compactMap { Int($0) } ?? []
        guard name.hasSuffix(".jpg"), parts.count == 7, edges.count == 4, size.count == 2, size[0] > 0, edges[2] > edges[0] else { return nil }
        self.init(slot: String(parts[0]), satellite: String(parts[1]), west: edges[0], south: edges[1], east: edges[2], north: edges[3], width: size[0], height: size[1])
    }
}

/// Fetching the pictures and keeping them: one for each display's view (by its pixels and its zoom's span), the next
/// replacing the last, in `~/Library/Caches/com.dtanquary.atrium/wind-live/`, and never more than `most` files.
extension LiveClouds {
    /// Posted when a new picture has been kept, and when a try is first turned away or first gets through again.
    static let changed = Notification.Name("LiveClouds.changed")
    /// Where the pictures are kept. A test points it elsewhere.
    @MainActor static var folder = URL.cachesDirectory.appending(path: "com.dtanquary.atrium/wind-live")
    /// Whether the last try was turned away by the network's own marks (below).
    @MainActor static var refused = false
    @MainActor private static var pending: Set<String> = []

    /// The pictures' own session. It makes no request over a network marked expensive (a phone's hotspot) or
    /// constrained (Low Data Mode): the system refuses it before anything is sent. And it keeps no cache, so the only
    /// copy of a picture is the file.
    static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.allowsExpensiveNetworkAccess = false
        configuration.allowsConstrainedNetworkAccess = false
        configuration.timeoutIntervalForResource = 120
        return URLSession(configuration: configuration)
    }()

    /// The pictures on disk, newest first.
    @MainActor static func stored() -> [(picture: Picture, fetched: Date)] {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: [.contentModificationDateKey])) ?? []
        return files.compactMap { file -> (picture: Picture, fetched: Date)? in
            guard let picture = Picture(name: file.lastPathComponent),
                  let fetched = (try? file.resourceValues(forKeys: [.contentModificationDateKey]))?.contentModificationDate else { return nil }
            return (picture, fetched)
        }.sorted { $0.fetched > $1.fetched }
    }

    /// The newest picture on disk that can be drawn for a view.
    @MainActor static func newest(serving map: WindMap) -> (picture: Picture, fetched: Date)? { stored().first { $0.picture.serves(map) } }

    /// Fetches a view's picture once the one on disk for it is `every` old, however many displays ask, and posts
    /// `changed` when it has been kept. A try that fails leaves the last picture where it is.
    @MainActor static func fetch(_ wanted: Picture, for map: WindMap) {
        guard !pending.contains(wanted.slot), -(newest(serving: map)?.fetched ?? .distantPast).timeIntervalSinceNow > every else { return }
        pending.insert(wanted.slot)
        Task {
            defer { pending.remove(wanted.slot) }
            let was = refused
            var kept = false
            do {
                let (data, response) = try await session.data(from: wanted.address)
                refused = false
                kept = (response as? HTTPURLResponse)?.statusCode == 200 && keep(data, as: wanted)
            } catch {
                refused = [.expensive, .constrained].contains((error as? URLError)?.networkUnavailableReason)
            }
            if kept || refused != was { NotificationCenter.default.post(name: changed, object: nil) }
        }
    }

    /// Keeps what was fetched for a picture, in place of the last one for the same display and zoom, with the oldest
    /// going past `most` files. Only a picture of the size asked for that shows something is kept: the service
    /// answers a bad request with a page of text, and a frame the satellite missed is all black.
    @MainActor @discardableResult static func keep(_ data: Data, as picture: Picture) -> Bool {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              image.width == picture.width, image.height == picture.height else { return false }
        guard glance(image).max() ?? 0 > 16 else { return false }
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        guard (try? data.write(to: folder.appending(path: picture.name), options: .atomic)) != nil else { return false }
        for (place, old) in stored().enumerated() where old.picture != picture && (old.picture.slot == picture.slot || place >= most) {
            try? FileManager.default.removeItem(at: folder.appending(path: old.picture.name))
        }
        return true
    }

    /// The most light a picture carries under the streaks in Dark Mode: the mean of its greys, of 1. Daytime cloud
    /// is white, and at the standard Opacity the slow, dim streaks over it were lost. A brighter picture is dimmed to
    /// this as a whole, which keeps the cloud's own shading (a curve that bent only the lights over left a flat grey
    /// deck: docs/wind/satellite.md), so a clear night passes as it is and an overcast noon at a third.
    static let dim = 0.26

    /// What a picture is multiplied by in Dark Mode, from the mean of its greys.
    static func gain(mean: Double) -> Double { min(1, dim / max(mean, 0.01)) }

    /// A picture's lights at a glance: 64 × 64 greys of it.
    static func glance(_ image: CGImage) -> [UInt8] {
        var greys = [UInt8](repeating: 0, count: 64 * 64)
        greys.withUnsafeMutableBytes {
            CGContext(data: $0.baseAddress, width: 64, height: 64, bitsPerComponent: 8, bytesPerRow: 64, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)?
                .draw(image, in: CGRect(x: 0, y: 0, width: 64, height: 64))
        }
        return greys
    }
}

extension WindMap {
    /// The view's edges in Web Mercator metres. The map is Mercator at its centre's scale, so it is a plain
    /// rectangle of Web Mercator, and a picture asked for by these bounds lies on it exactly.
    var mercator: (west: Double, south: Double, east: Double, north: Double) {
        let half = kmAcross / 2 / Self.radius(at: centre.latitude), up = half * Double(size.height / size.width) // radians of longitude, and of northing
        let (x, y) = (centre.longitude * .pi / 180, Self.northing(centre.latitude))
        return (LiveClouds.earth * (x - half), LiveClouds.earth * (y - up), LiveClouds.earth * (x + half), LiveClouds.earth * (y + up))
    }

    /// A live picture from `folder`, drawn where it lies in the view at the display's pixels, and dimmed for Dark
    /// Mode (`LiveClouds.dim`); nil if it can't be read.
    /// `ponytail:` decoded and drawn on the main thread, as the other maps are, once every half hour: 75 ms for half
    /// a continent on a Retina display against their 175. Off it if the streaks are ever seen to catch as one lands.
    func clouds(_ picture: LiveClouds.Picture, in folder: URL, dark: Bool) -> SKTexture? {
        let (w, h) = (Int(Double(size.width) * pixels), Int(Double(size.height) * pixels)), view = mercator
        guard let source = CGImageSourceCreateWithURL(folder.appending(path: picture.name) as CFURL, nil),
              let image = CGImageSourceCreateImageAtIndex(source, 0, nil),
              let context = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue) else { return nil }
        let across = Double(w) / (view.east - view.west), up = Double(h) / (view.north - view.south)
        context.interpolationQuality = .high
        context.draw(image, in: CGRect(x: (Double(picture.west) - view.west) * across, y: (Double(picture.south) - view.south) * up,
                                       width: Double(picture.east - picture.west) * across, height: Double(picture.north - picture.south) * up))
        if dark { // by the whole picture, so Settings' small copy of it is dimmed as the desktop's is
            let greys = LiveClouds.glance(image)
            context.setFillColor(gray: 0, alpha: 1 - LiveClouds.gain(mean: Double(greys.reduce(0) { $0 + Int($1) }) / Double(greys.count) / 255))
            context.fill(CGRect(x: 0, y: 0, width: w, height: h))
        }
        return context.makeImage().map { SKTexture(cgImage: $0) }
    }
}
