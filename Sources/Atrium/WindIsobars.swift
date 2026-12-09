import AppKit
import CoreText

/// Isobars for Wind's map, as a weather chart draws them: a line wherever the pressure at sea level is a whole
/// step of 2 hPa, with those at a multiple of 10 (every fifth) heavier, and each high and low marked H or L with its
/// pressure. From the forecast's `pressure_msl` on the wind's own grid, upsampled to a finer one (Catmull–Rom), the
/// lines found on that by marching squares. Drawn into a transparent picture that `WindScene` lays between its map
/// and its streaks, and redraws when the pressure has moved, so they cost nothing a frame.
enum Isobars {
    /// The finer grid's cells across the wind's grid and up it: four to a cell of half the continent's 47 × 31, eight
    /// to one of a region's 24 × 16, about 10 points each on a 1512-point display.
    static let cells = (x: 184, y: 120)
    /// The hPa between lines, and between the heavier ones.
    static let step: Float = 2, heavy: Float = 10
    /// A high or a low is the most or the least of everything this many cells round it.
    static let reach = 14

    /// The pressure in hPa at a moment, at each corner of `cells`, west to east then south to north; nil for a
    /// forecast without it (a town's, or one fetched before the isobars were offered).
    static func fine(_ forecast: WindField.Forecast, at date: Date) -> [Float]? {
        guard !forecast.pressure.isEmpty else { return nil }
        let coarse = forecast.blend(forecast.pressure, at: date), size = (forecast.cols, forecast.rows)
        return (0...cells.y).flatMap { b in (0...cells.x).map { a in
            WindField.catmullRom(coarse, size, Float(a) / Float(cells.x) * Float(forecast.cols - 1), Float(b) / Float(cells.y) * Float(forecast.rows - 1))
        } }
    }

    /// The lines where the pressure is `level`, each as the points it passes through, in cells from the south-west
    /// corner: a ring, ending where it began, where it closes inside the grid, and otherwise from one edge of the
    /// grid to another. One line for each isobar and not thousands of pieces, which Core Graphics took three times
    /// as long to stroke.
    static func lines(_ fine: [Float], at level: Float) -> [[CGPoint]] {
        let across = cells.x + 1
        // where the level falls between a corner and the next one east or north of it: always worked from the same
        // end, so both cells that share the edge get the same point to the last bit
        func cut(_ a: Int, _ b: Int, north: Bool) -> CGPoint {
            let from = fine[b * across + a], to = fine[(north ? b + 1 : b) * across + (north ? a : a + 1)], t = CGFloat((level - from) / (to - from))
            return north ? CGPoint(x: CGFloat(a), y: CGFloat(b) + t) : CGPoint(x: CGFloat(a) + t, y: CGFloat(b))
        }
        var pieces: [(CGPoint, CGPoint)] = []
        for b in 0..<cells.y { for a in 0..<cells.x {
            let at = b * across + a
            let (sw, se, nw, ne) = (fine[at] > level, fine[at + 1] > level, fine[at + across] > level, fine[at + across + 1] > level)
            guard sw != se || se != ne || ne != nw else { continue }
            var cuts: [CGPoint] = [] // on the cell's south, east, north and west edges
            if sw != se { cuts.append(cut(a, b, north: false)) }
            if se != ne { cuts.append(cut(a + 1, b, north: true)) }
            if ne != nw { cuts.append(cut(a, b + 1, north: false)) }
            if nw != sw { cuts.append(cut(a, b, north: true)) }
            if cuts.count == 2 {
                pieces.append((cuts[0], cuts[1]))
            } else { // a saddle, all four edges cut: the cell's middle says which pair of opposite corners is joined
                let middle = (fine[at] + fine[at + 1] + fine[at + across] + fine[at + across + 1]) / 4 > level
                pieces += middle == sw ? [(cuts[0], cuts[1]), (cuts[2], cuts[3])] : [(cuts[3], cuts[0]), (cuts[1], cuts[2])]
            }
        } }
        // A piece crosses one cell, and neighbouring cells' pieces meet at the very same point: join them end to end,
        // each line grown from its first piece one way until nothing more meets it, then the other.
        var meeting: [SIMD2<Double>: [Int]] = [:], used = [Bool](repeating: false, count: pieces.count), lines: [[CGPoint]] = []
        for (k, piece) in pieces.enumerated() { for end in [piece.0, piece.1] { meeting[SIMD2(end.x, end.y), default: []].append(k) } }
        for first in pieces.indices where !used[first] {
            used[first] = true
            var line = [pieces[first].0, pieces[first].1]
            for _ in 0..<2 {
                while let tip = line.last, let next = meeting[SIMD2(tip.x, tip.y)]?.first(where: { !used[$0] }) {
                    used[next] = true
                    line.append(pieces[next].0 == tip ? pieces[next].1 : pieces[next].0)
                }
                line.reverse()
            }
            lines.append(line)
        }
        return lines
    }

    /// The highs and lows: corners that are the most or the least of everything within `reach` cells of them, by
    /// half a line's step at least, or level ground would be marked at every ripple of a tenth of a hPa. Not on the
    /// grid's edge, where the pressure may go on rising or falling out of sight.
    static func extremes(_ fine: [Float]) -> [(a: Int, b: Int, high: Bool)] {
        let across = cells.x + 1
        var found: [(a: Int, b: Int, high: Bool)] = []
        for b in 1..<cells.y { for a in 1..<cells.x {
            let at = b * across + a, here = fine[at]
            for high in [true, false] {
                // its four neighbours first, which nearly every corner fails
                guard [at - 1, at + 1, at - across, at + across].allSatisfy({ high ? here > fine[$0] : here < fine[$0] }) else { continue }
                var least = here, most = here
                for row in max(b - reach, 0)...min(b + reach, cells.y) { for column in max(a - reach, 0)...min(a + reach, cells.x) {
                    (least, most) = (min(least, fine[row * across + column]), max(most, fine[row * across + column]))
                } }
                if here == (high ? most : least), most - least >= step / 2 { found.append((a, b, high)) }
            }
        } }
        return found
    }

    /// The lines and the marks as a transparent picture of `size` points at `pixels` to a point, with the grid lying
    /// over `rect` of it (points from the bottom left, as the scene's are). White in Dark Mode and ink in Light, each
    /// over a faint edge of the other, so a line reads over a dark map and over white cloud alike. Marks keep clear
    /// of the screen's edges, and of the menu bar at the top.
    // ponytail: drawn on the main thread, 20 ms for a stormy chart at 3024 × 1964 in an optimised build, once a
    // minute, inside a frame at Wind's 30 fps. Off it (a detached task, then back) if a display with several times
    // the pixels is seen to drop a frame for it.
    static func image(_ fine: [Float], size: CGSize, pixels: CGFloat, over rect: CGRect, dark: Bool) -> CGImage? {
        guard let low = fine.min(), let high = fine.max(),
              let context = CGContext(data: nil, width: Int(size.width * pixels), height: Int(size.height * pixels), bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.scaleBy(x: pixels, y: pixels)
        context.setLineCap(.round)
        context.setLineJoin(.round)
        let ink = CGColor(gray: dark ? 1 : 0.12, alpha: 1), edge = CGColor(gray: dark ? 0 : 1, alpha: 1)
        let place = { (p: CGPoint) in CGPoint(x: rect.minX + p.x / CGFloat(cells.x) * rect.width, y: rect.minY + p.y / CGFloat(cells.y) * rect.height) }
        let paths = (thin: CGMutablePath(), heavy: CGMutablePath())
        for level in stride(from: (low / step).rounded(.up) * step, through: high, by: step) {
            let path = level.truncatingRemainder(dividingBy: heavy) == 0 ? paths.heavy : paths.thin
            // a ring under 16 cells round is a ripple, and drawn it is a polygon the size of a letter: left out
            for line in lines(fine, at: level) where line.count > 16 || line.first != line.last { path.addLines(between: line.map(place)) }
        }
        // each weight in one stroke, so lines don't darken where they touch
        for (path, width, alpha) in [(paths.thin, 1.0, dark ? 0.22 : 0.30), (paths.heavy, 1.5, dark ? 0.42 : 0.50)] {
            for (colour, width, alpha) in [(edge, width + 2, alpha), (ink, width, alpha)] {
                context.addPath(path)
                context.setStrokeColor(colour.copy(alpha: alpha)!)
                context.setLineWidth(width)
                context.strokePath()
            }
        }

        let clear = CGRect(x: 40, y: 40, width: size.width - 80, height: size.height - 100)
        context.setShadow(offset: .zero, blur: 4, color: edge.copy(alpha: 0.9))
        for mark in extremes(fine) {
            let at = place(CGPoint(x: mark.a, y: mark.b))
            guard clear.contains(at) else { continue }
            for (text, font, alpha, drop) in [(mark.high ? "H" : "L", NSFont.systemFont(ofSize: 22, weight: .semibold), 0.85, 8.0),
                                              (String(Int(fine[mark.b * (cells.x + 1) + mark.a].rounded())), .monospacedDigitSystemFont(ofSize: 11, weight: .medium), 0.6, 23)] {
                // Core Text's own colour key, a CGColor: AppKit's `.foregroundColor` means nothing to it
                let colour = NSAttributedString.Key(kCTForegroundColorAttributeName as String)
                let line = CTLineCreateWithAttributedString(NSAttributedString(string: text, attributes: [.font: font, colour: ink.copy(alpha: alpha)!]))
                context.textPosition = CGPoint(x: at.x - CTLineGetTypographicBounds(line, nil, nil, nil) / 2, y: at.y - drop)
                CTLineDraw(line, context)
            }
        }
        return context.makeImage()
    }
}
