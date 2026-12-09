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
