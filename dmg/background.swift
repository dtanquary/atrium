// Draws the picture behind the disk image's window from a still of a wallpaper: make.sh runs it, with the still and
// where to save. The icons' places are the ones make.sh gives Finder: keep the two in step. The picture is taller than
// the window shows, so a Finder with its path bar or status bar on has no bare strip.
import AppKit

let size = CGSize(width: 660, height: 420), scale = 2.0
let app = CGPoint(x: 170, y: 226), folder = CGPoint(x: 490, y: 226) // the icons' middles, from the top left
let art = NSImage(contentsOfFile: CommandLine.arguments[1])!, out = CommandLine.arguments[2]

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale),
                           bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
                           colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = size // 144 dpi, so Finder shows it at its size in points and sharp
let context = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = NSGraphicsContext(cgContext: context.cgContext, flipped: true)
let c = context.cgContext
c.translateBy(x: 0, y: size.height); c.scaleBy(x: 1, y: -1)
func white(_ alpha: Double) -> NSColor { NSColor(white: 1, alpha: alpha) }

// The wallpaper, filling the window, deepened to the icon's indigo.
let fill = max(size.width / art.size.width, size.height / art.size.height)
let drawn = CGSize(width: art.size.width * fill, height: art.size.height * fill)
art.draw(in: CGRect(x: (size.width - drawn.width) / 2, y: (size.height - drawn.height) / 2, width: drawn.width, height: drawn.height),
         from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: [.interpolation: NSImageInterpolation.high.rawValue])
NSColor(red: 0.50, green: 0.46, blue: 0.80, alpha: 1).setFill(); CGRect(origin: .zero, size: size).fill(using: .multiply)

// The ribbon: fine lines that leave the app spread out, from behind its icon, and meet at the arrow's tip.
let from = CGPoint(x: app.x + 40, y: app.y + 8), tip = CGPoint(x: folder.x - 96, y: folder.y)
c.saveGState(); c.setBlendMode(.plusLighter)
for i in 0..<25 {
    let t = Double(i) / 24 * 2 - 1 // -1...1 across the ribbon
    let line = NSBezierPath(); line.move(to: CGPoint(x: from.x, y: from.y + t * 32))
    line.curve(to: CGPoint(x: tip.x - 2, y: tip.y), controlPoint1: CGPoint(x: from.x + 90, y: from.y + t * 38 - 44), controlPoint2: CGPoint(x: tip.x - 62, y: tip.y + t * 7))
    c.saveGState(); c.setLineWidth(0.7); c.addPath(line.cgPath); c.replacePathWithStrokedPath(); c.clip()
    let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [NSColor(red: 0.30, green: 0.95, blue: 0.80, alpha: 0.30).cgColor,
        NSColor(red: 0.45, green: 0.92, blue: 0.92, alpha: 0.60 - 0.35 * abs(t)).cgColor, white(0.55 - 0.3 * abs(t)).cgColor] as CFArray, locations: [0, 0.5, 1])!
    c.drawLinearGradient(glow, start: from, end: tip, options: []); c.restoreGState()
}
let head = NSBezierPath(); head.lineWidth = 2.6; head.lineCapStyle = .round; head.lineJoinStyle = .round
head.move(to: CGPoint(x: tip.x - 9, y: tip.y - 10)); head.line(to: CGPoint(x: tip.x + 1, y: tip.y)); head.line(to: CGPoint(x: tip.x - 9, y: tip.y + 10))
c.setShadow(offset: .zero, blur: 10, color: NSColor(red: 0.5, green: 0.95, blue: 1, alpha: 0.9).cgColor)
white(1).setStroke(); head.stroke(); c.restoreGState()

// A glass tile under each icon, and a light pill under its name: Finder writes names over a picture in black, in dark mode too.
for (middle, name) in [(app, "Atrium"), (folder, "Applications")] {
    let tile = NSBezierPath(roundedRect: CGRect(x: middle.x - 84, y: middle.y - 76, width: 168, height: 190), xRadius: 32, yRadius: 32)
    c.saveGState(); c.setShadow(offset: CGSize(width: 0, height: -10), blur: 28, color: NSColor(white: 0, alpha: 0.35).cgColor)
    c.addRect(CGRect(origin: .zero, size: size).insetBy(dx: -50, dy: -50)); c.addPath(tile.cgPath); c.clip(using: .evenOdd); NSColor.black.setFill(); tile.fill(); c.restoreGState()
    c.saveGState(); tile.addClip()
    NSGradient(colors: [white(0.20), white(0.08)])!.draw(in: tile.bounds, angle: 90)
    c.restoreGState()
    tile.lineWidth = 1; white(0.24).setStroke(); tile.stroke()
    let width = NSAttributedString(string: name, attributes: [.font: NSFont.systemFont(ofSize: 13)]).size().width + 24
    NSColor(red: 0.86, green: 0.88, blue: 1, alpha: 0.90).setFill()
    NSBezierPath(roundedRect: CGRect(x: middle.x - width / 2, y: middle.y + 71.5, width: width, height: 24), xRadius: 12, yRadius: 12).fill()
}

func text(_ string: String, _ font: NSFont, _ colour: NSColor, y: Double) {
    let line = NSAttributedString(string: string, attributes: [.font: font, .foregroundColor: colour])
    line.draw(at: CGPoint(x: (size.width - line.size().width) / 2, y: y))
}
text("Drag Atrium into Applications", .systemFont(ofSize: 25, weight: .semibold), white(1), y: 40)
text("Then open it from there. It lives in your menu bar.", .systemFont(ofSize: 13.5), white(0.76), y: 76)

try! rep.representation(using: .jpeg, properties: [.compressionFactor: 0.95])!.write(to: URL(filePath: out))
