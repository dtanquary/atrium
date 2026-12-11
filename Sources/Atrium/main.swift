import AppKit
import IOKit.ps
import os
import SpriteKit
import SwiftUI

/// Pauses rendering while its window is fully covered, so a hidden wallpaper costs nothing, or while frozen. Keeps
/// `WallpaperTime` running as it draws, and restarts drawing if SpriteKit lets it stop (`watch`).
final class WallpaperView: SKView, SKViewDelegate {
    private static let log = Logger(subsystem: "com.dtanquary.atrium", category: "wallpaper")
    /// When it last drew a frame.
    var lastDrawn = Date()
    /// Set while the displays sleep, Power Nap's dark wakes included: nothing draws then, and nothing needs to. Starts
    /// set if no display is awake, since launched in a dark wake (relaunched after a build, or an update, while the Mac
    /// slept) it never hears they went to sleep: taking them for awake, the watchdog replaced the view in every dark
    /// wake all night, each new one made with no display and never drawing, until its wait had grown to 11 minutes
    /// by the morning (2026-11-08). macOS counts a display active only while it's awake.
    static var screensAsleep: Bool = {
        var active: UInt32 = 0
        CGGetActiveDisplayList(0, nil, &active)
        return active == 0
    }()
    /// Set by the menu's Pause: every display holds its frame until Resume. Not saved, so a relaunch runs again.
    static var paused = false
    /// How many views in a row `watch` has put in this one's place without a frame drawn since.
    private var replaced = 0
    /// The `Wallpaper.batteryRate` of the wallpaper it shows.
    var batteryRate: Int?
    /// The `Wallpaper.batteryScale` of the wallpaper it shows.
    var batteryScale: CGFloat?
    /// The resolution its scene draws its softest part at (`Trimmable`), which `applyPowerState` sets: a frozen view
    /// keeps its frame until it next draws.
    var drawScale: CGFloat = 1 { didSet { (shown as? Trimmable)?.trim.scale = drawScale } }
    /// The scene it was last given: during a crossfade `scene` is still the one before.
    private weak var shown: SKScene?
    /// The ceiling on battery that `applyPowerState` holds it to: the scene's own while it sets one (`BatteryPaced`),
    /// else its wallpaper's.
    var cap: Int? { (shown as? BatteryPaced)?.batteryRate ?? batteryRate }
    /// The ceiling its scene holds it to on any power, mains too, while it sets one (`BatteryPaced.mainsRate`).
    var ceiling: Int? { (shown as? BatteryPaced)?.mainsRate }
    /// Holds the current frame still, e.g. in Low Power Mode.
    var frozen = false { didSet { updatePaused() } }
    /// Runs even while frozen until then, so a new scene draws its first frame, or finishes crossfading, and an
    /// uncovered window catches up, before it's held still.
    private(set) var awakeUntil = Date.distantPast
    /// When its next frame is due, by SpriteKit's clock (`shouldRenderAtTime`).
    private var due: TimeInterval = 0

    override func viewDidMoveToWindow() {
        guard let window else { return }
        delegate = self
        NotificationCenter.default.addObserver(self, selector: #selector(occlusionChanged),
                                               name: NSWindow.didChangeOcclusionStateNotification, object: window)
        NotificationCenter.default.addObserver(self, selector: #selector(batteryRateChanged),
                                               name: .batteryRateChanged, object: nil)
    }

    override func presentScene(_ scene: SKScene?) {
        show(scene)
        super.presentScene(scene)
        wake(for: 0.5)
    }

    /// Covered, the view isn't drawing, so a transition would wait there, `self.scene` still the old one, until it's
    /// uncovered: the lock screen's still, taken meanwhile, would be of the wallpaper before. So it swaps straight.
    override func presentScene(_ scene: SKScene, transition: SKTransition) {
        guard window?.occlusionState.contains(.visible) == true else { return presentScene(scene) }
        show(scene)
        super.presentScene(scene, transition: transition)
        wake(for: 1.5)
    }

    /// Takes the frame rate and resolution for `scene`, which is shown from now, crossfading or not.
    private func show(_ scene: SKScene?) {
        let was = (cap, ceiling)
        shown = scene
        (scene as? Trimmable)?.trim.scale = drawScale
        if (cap, ceiling) != was { applyPowerState(to: [self]) }
    }

    /// Takes the frame rate the scene it shows now asks for: the incoming one, mid-crossfade.
    @objc private func batteryRateChanged(_ note: Notification) {
        if note.object as AnyObject? === shown { applyPowerState(to: [self]) }
    }

    func wake(for seconds: Double) {
        awakeUntil = Date() + seconds
        updatePaused()
        DispatchQueue.main.asyncAfter(deadline: .now() + seconds + 0.05) { [weak self] in self?.updatePaused() }
    }

    @objc private func occlusionChanged() {
        if window?.occlusionState.contains(.visible) == true { wake(for: 0.5) } else { updatePaused() }
    }

    @objc func updatePaused() {
        let was = isPaused
        isPaused = (frozen && Date() >= awakeUntil) || window?.occlusionState.contains(.visible) != true
        if was, !isPaused { lastDrawn = Date() } // just set going: give it the time `watch` allows before it's judged stopped
    }

    /// Gives way to a fresh view if drawing has stopped while this one should be running. An SKView has been found
    /// holding its last frame for good after the Mac slept, and after a display reconfigured as it woke, its display
    /// link gone though it wasn't paused; pausing and unpausing it, the first fix, drew nothing in 12 minutes of
    /// trying (2026-10-07). A fresh view gets a fresh display link, and the wallpaper built afresh, since a crossfade
    /// stuck in the old view never reached its scene. Called every few seconds. Not while the displays sleep: in a
    /// dark wake the window still counts as visible, and it replaced the view every 5 s through them, 984 times one
    /// afternoon with the lid shut. Should some other state draw nothing, each fresh view that doesn't draw waits
    /// twice as long as the one before it, up to about 11 minutes.
    func watch(building scene: @MainActor (CGSize) -> SKScene = currentScene) {
        if isPaused, !Self.screensAsleep { updatePaused() } // a pause whose end it never heard of (a missed occlusion change) ends here
        let patience = 5 * pow(2, Double(min(replaced, 7)))
        guard !Self.screensAsleep, !isPaused, Date().timeIntervalSince(lastDrawn) > patience, let window else { return }
        Self.log.error("drawing stopped \(Date().timeIntervalSince(self.lastDrawn), format: .fixed(precision: 0)) s ago while running; replacing the view")
        let fresh = WallpaperView()
        fresh.batteryRate = batteryRate
        fresh.batteryScale = batteryScale
        fresh.replaced = replaced + 1
        window.contentView = fresh
        fresh.presentScene(scene(window.frame.size))
        applyPowerState(to: [fresh]) // frozen or not as this one was, at the rate its scene, built afresh, asks for
    }

    /// Draws at `preferredFramesPerSecond`, evenly. SpriteKit asks at every vsync from when it thinks a frame is due,
    /// and on a 120 Hz display it thinks so early: asked for 30 it drew 33 fps, 25 and 33 ms apart, and asked for 10,
    /// 12.5 (2026-10-14). So it's refused until the frame is due by the beat, less half a 120 Hz vsync, so a vsync a
    /// little early or late is never passed over. That holds the rate on a display of any refresh rate, evenly where
    /// the display's rate is a multiple of it.
    nonisolated func view(_ view: SKView, shouldRenderAtTime time: TimeInterval) -> Bool {
        MainActor.assumeIsolated {
            guard time >= due - 1 / 240.0 else { return false }
            let interval = 1 / Double(preferredFramesPerSecond)
            due = (time - due > interval ? time : due) + interval // from now, after a pause; else on the beat
            WallpaperTime.set(time)
            lastDrawn = Date()
            replaced = 0
            return true
        }
    }
}

/// The Settings → Power choice in force: Low Power Mode's, else the battery's or mains power's.
@MainActor func powerKnob() -> Knob {
    // Either call may return NULL, which unwrapped would crash: then it's taken as plugged in.
    let source = IOPSCopyPowerSourcesInfo().flatMap { IOPSGetProvidingPowerSourceType($0.takeRetainedValue())?.takeUnretainedValue() }
    return ProcessInfo.processInfo.isLowPowerModeEnabled ? Power.lowPower
        : source as String? == kIOPMBatteryPowerKey ? Power.battery : Power.plugged
}

/// Runs at the frame rate Settings → Power picks for Low Power Mode, battery or mains power (60 and 30 fps, and
/// frozen in Low Power Mode, unless changed), held to each view's `cap` (its wallpaper's or scene's `batteryRate`)
/// below mains power's and to 30 or 15 fps while the Mac runs hot, or holds still while the menu's Pause is on; and
/// draws at its wallpaper's `batteryScale` below mains power's with Lighter drawing on battery on (`Power.scale`).
@MainActor func applyPowerState(to views: [WallpaperView]) {
    let pick = powerKnob().value, heat = ProcessInfo.processInfo.thermalState
    let lighter = Power.lighter.value > 0.5
    for view in views {
        let fps = Power.fps(pick: pick, plugged: Power.plugged.value, fast: Power.fastDisplay, cap: view.cap, ceiling: view.ceiling, heat: heat)
        if fps > 0 { view.preferredFramesPerSecond = fps }
        view.frozen = fps == 0 || WallpaperView.paused
        view.drawScale = Power.scale(pick: pick, plugged: Power.plugged.value, fast: Power.fastDisplay, batteryScale: view.batteryScale,
                                     lighter: lighter)
    }
}

/// Every view showing a wallpaper: the desktop's, and Settings' live copy.
@MainActor func wallpaperViews() -> [WallpaperView] {
    windows.compactMap { $0.contentView as? WallpaperView } + [LivePreview.shown].compactMap { $0 }
}

var windows: [NSWindow] = []
// ponytail: a one-off move of settings saved before the app became Atrium; drop after a while
if UserDefaults.standard.object(forKey: "scene") == nil,
   let old = UserDefaults.standard.persistentDomain(forName: "com.dtanquary.wallpaper") {
    for (key, value) in old { UserDefaults.standard.set(value, forKey: key) }
}
// ponytail: Live Sky went back to being Night Sky on 2026-11-14; drop this move after a while
for key in ["scene", "scene.previous", SettingsView.pageKey, Shuffle.skipKey, Favorites.key] {
    if let old = UserDefaults.standard.string(forKey: key), old.contains("Live Sky") {
        UserDefaults.standard.set(old.replacingOccurrences(of: "Live Sky", with: "Night Sky"), forKey: key)
    }
}
// ponytail: The Sun Today and The Moon became views in Solar System on 2026-09-27, which became Solar System Tour on
// 2026-09-28; drop these moves after a while
if let body = ["The Sun Today": "The Sun", "The Moon": "The Moon"][UserDefaults.standard.string(forKey: "scene") ?? ""] {
    UserDefaults.standard.set("Solar System Tour", forKey: "scene")
    UserDefaults.standard.set(body, forKey: Tour.solarSystem.showKey)
}
// ponytail: Names and Facts switches became one Show menu on 2026-09-28; drop this move after a while
if let names = UserDefaults.standard.object(forKey: "solar.captions") as? Double {
    let facts = UserDefaults.standard.object(forKey: "solar.facts") as? Double ?? 1
    UserDefaults.standard.set(names < 0.5 ? 0.0 : facts < 0.5 ? 2.0 : 3.0, forKey: "solar.captionLines")
    UserDefaults.standard.removeObject(forKey: "solar.captions")
    UserDefaults.standard.removeObject(forKey: "solar.facts")
}
if UserDefaults.standard.string(forKey: "scene") == "Solar System" { UserDefaults.standard.set("Solar System Tour", forKey: "scene") }
Knob.endPreviews() // one left on by an older version, or by a quit with Settings open
if let skip = UserDefaults.standard.string(forKey: Shuffle.skipKey), skip.split(separator: ",").contains("Solar System") {
    UserDefaults.standard.set(skip.split(separator: ",").map { $0 == "Solar System" ? "Solar System Tour" : String($0) }.joined(separator: ","),
                              forKey: Shuffle.skipKey)
}
if let name = UserDefaults.standard.string(forKey: "sun.wavelength") {
    if let i = TheSun.wavelengths.firstIndex(where: { $0.name == name }) { UserDefaults.standard.set(Double(i + 1), forKey: TheSun.wavelengthKnob.key) }
    UserDefaults.standard.removeObject(forKey: "sun.wavelength")
}
// ponytail: Solar System Tour and Deep Space Tour became Space Tour on 2026-11-07; drop this move after a while. Someone
// on one of them stays on its photos with its settings (the shared ones keep Solar System Tour's keys), and someone who
// skipped one in Shuffle gets the other.
do {
    let defaults = UserDefaults.standard, old = ["Solar System Tour", "Deep Space Tour"]
    var skip = defaults.string(forKey: Shuffle.skipKey)?.split(separator: ",").map(String.init) ?? []
    let skipped = old.filter(skip.contains), on = old.firstIndex(of: defaults.string(forKey: "scene") ?? "")
    if let pick = on ?? (skipped.count == 1 ? old.firstIndex { $0 != skipped[0] } : nil) { defaults.set(Double(pick + 1), forKey: Tour.which.key) }
    if on != nil { defaults.set("Space Tour", forKey: "scene") }
    if on == 1 {
        for knob in Tour.knobs where ![Tour.which.key, Tour.surface.key].contains(knob.key) {
            defaults.set(defaults.object(forKey: "deep" + knob.key.dropFirst("solar".count)), forKey: knob.key) // nil clears it
        }
    }
    if !skipped.isEmpty {
        skip.removeAll(where: old.contains)
        if skipped.count == 2 { skip.append("Space Tour") }
        defaults.set(skip.joined(separator: ","), forKey: Shuffle.skipKey)
    }
    if old.contains(defaults.string(forKey: SettingsView.pageKey) ?? "") { defaults.set("Space Tour", forKey: SettingsView.pageKey) }
}
var current = UserDefaults.standard.string(forKey: "scene") ?? defaultScene.name
// A wallpaper that's been cut or hidden as unfinished gives way to the default.
if !scenes.contains(where: { $0.name == current }) {
    current = defaultScene.name
    UserDefaults.standard.removeObject(forKey: "scene")
}

/// The wallpaper on the desktop.
@MainActor func currentWallpaper() -> Wallpaper { scenes.first { $0.name == current } ?? defaultScene }

@MainActor func currentScene(size: CGSize) -> SKScene { currentWallpaper().make(size) }

/// Shows the desktop's wallpaper, built afresh, in `view`, at that wallpaper's frame rate: crossfading with `fade`.
@MainActor func presentCurrent(in view: WallpaperView, size: CGSize, fade: Bool) {
    view.batteryRate = currentWallpaper().batteryRate
    view.batteryScale = currentWallpaper().batteryScale
    applyPowerState(to: [view])
    let scene = currentScene(size: size)
    if fade { view.presentScene(scene, transition: .crossFade(withDuration: 0.8)) } else { view.presentScene(scene) }
}

/// A borderless window for one display, parked at desktop level: above the system wallpaper,
/// below desktop icons, on every Space, and invisible to clicks.
@MainActor func wallpaperWindow(for screen: NSScreen) -> NSWindow {
    let window = NSWindow(contentRect: screen.frame, styleMask: .borderless, backing: .buffered, defer: false)
    window.level = NSWindow.Level(Int(CGWindowLevelForKey(.desktopWindow)))
    window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
    window.ignoresMouseEvents = true
    window.isReleasedWhenClosed = false

    let view = WallpaperView()
    presentCurrent(in: view, size: screen.frame.size, fade: false)
    window.contentView = view
    window.orderFront(nil)
    return window
}

/// Keeps one wallpaper window per display. Windows whose display hasn't changed are left alone so their scene
/// keeps running; macOS posts screen-change notifications for more than just plugging displays in.
@MainActor func syncWindows() {
    let screens = NSScreen.screens
    let kept = windows.filter { window in screens.contains { $0.frame == window.frame } }
    let added = screens.filter { screen in !kept.contains { $0.frame == screen.frame } }.map(wallpaperWindow)
    let gone = windows.filter { !kept.contains($0) }
    windows = kept + added
    // A new display gets a still, or with Match off its own wallpaper back if it was unplugged as Atrium put that back.
    if !added.isEmpty { DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { LockScreen.update(windows) } }
    guard !gone.isEmpty else { return }
    Task { // let the new windows draw a frame first, so the system wallpaper never flashes through
        try? await Task.sleep(for: .seconds(0.5))
        gone.forEach { $0.close() }
    }
}

/// Puts a wallpaper on the desktop and remembers it, and the one it took over from for the menu's Previous Wallpaper.
@MainActor func show(_ name: String) {
    if name != current { UserDefaults.standard.set(current, forKey: "scene.previous") }
    current = name
    UserDefaults.standard.set(name, forKey: "scene")
    switchScene()
}

/// Crossfades every display to the chosen scene in its existing window.
@MainActor func switchScene() {
    for window in windows {
        if let view = window.contentView as? WallpaperView { presentCurrent(in: view, size: window.frame.size, fade: true) }
    }
    matchLockScreen(after: 1.5)
}

/// With Match the lock screen on, takes a fresh still once the scene has settled; `forBar`, a small one that only
/// dresses the menu bar (`LockScreen.match`).
@MainActor func matchLockScreen(after seconds: Double, forBar: Bool = false) {
    DispatchQueue.main.asyncAfter(deadline: .now() + seconds) {
        if LockScreen.knob.value > 0.5 { LockScreen.match(windows, forBar: forBar) }
    }
}

/// Builds the wallpapers afresh once `WallpaperTime` has run for `hours`, restarting it along with every scene's own
/// clock, so no Float a shader animates by grows large enough to coarsen. Without `fade` it swaps them straight, for
/// when the displays are asleep and nobody's looking.
// ponytail: with a fade, the outgoing scene's u_now jumps to 0 as the crossfade starts; it's lost in the fade, and
// only displays that never sleep see it, every 3 days
@MainActor func refreshIfStale(after hours: Double, fade: Bool) {
    guard WallpaperTime.elapsed > hours * 3600 else { return }
    WallpaperTime.restart()
    if fade { return switchScene() }
    for window in windows {
        if let view = window.contentView as? WallpaperView { presentCurrent(in: view, size: window.frame.size, fade: false) }
    }
    matchLockScreen(after: 1.5)
}

/// The Settings window, an ordinary window that reopens where it was left. While it's open Atrium turns into a
/// regular app, in the Dock and ⌘-Tab with its own menus; closed, it's back to menu bar only. Its content is built
/// on opening and dropped on closing, so the live preview's scene doesn't linger.
@MainActor final class SettingsWindow: NSObject, NSWindowDelegate {
    static let shared = SettingsWindow()

    private lazy var window: NSWindow = {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 820, height: 640),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                              backing: .buffered, defer: true)
        window.titlebarAppearsTransparent = true // sidebar runs up under the title bar, like System Settings
        window.titleVisibility = .hidden // the page has its own header; the title still names it in the Dock and Mission Control
        window.title = "Atrium"
        window.contentMinSize = NSSize(width: 720, height: 480)
        window.isReleasedWhenClosed = false
        window.delegate = self
        return window
    }()

    /// Opens Settings, on `page` if given (a wallpaper's name, or General, Power or About), else where it was left.
    /// Without `activate` it opens behind the app in front, for news nobody asked for just then.
    func open(page: String? = nil, activate: Bool = true) {
        if let page { UserDefaults.standard.set(page, forKey: SettingsView.pageKey) }
        if !window.isVisible {
            let hosting = NSHostingController(rootView: SettingsView())
            hosting.sizingOptions = [] // grouped Forms scroll, so they have no height of their own to size the window by
            // The window takes its new content's size, which is nothing yet, and would save that as a 1×1 frame.
            hosting.view.frame.size = window.contentRect(forFrameRect: window.frame).size
            window.contentViewController = hosting
            // Not "Settings": 0.67.0 saved a 1×1 frame under that name on reopening Settings, which hid it for good.
            if !window.setFrameUsingName("Settings Window") {
                window.setContentSize(NSSize(width: 820, height: 640))
                window.center()
            }
            window.setFrameAutosaveName("Settings Window")
            NSApp.setActivationPolicy(.regular)
        }
        guard activate else { return window.orderFront(nil) }
        NSApp.activate()
        window.makeKeyAndOrderFront(nil)
        window.orderFrontRegardless() // in front even when macOS holds back activating a menu bar app
    }

    func windowWillClose(_ notification: Notification) {
        Knob.endPreviews()
        window.contentViewController = nil
        NSApp.setActivationPolicy(.accessory)
    }
}

/// The menu bar icon: pick, pause or shuffle wallpapers, go back to the last one, open Settings, quit.
@MainActor final class StatusMenu: NSObject, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    /// The wallpapers as pictures: one item, kept from one opening of the menu to the next.
    private lazy var grid = {
        let item = NSMenuItem()
        item.view = MenuGridView(settings: { SettingsWindow.shared.open(page: current) }) { show($0) }
        return item
    }()

    override init() {
        super.init()
        item.button?.image = NSImage(systemSymbolName: "sparkles.tv", accessibilityDescription: "Atrium")
        item.menu = NSMenu()
        item.menu?.delegate = self
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        #if !APP_STORE
        if let update = Updater.shared.release {
            menu.addItem(withTitle: "Update to Atrium \(update.version)…", action: #selector(openUpdate), keyEquivalent: "").target = self
            menu.addItem(.separator())
        }
        #endif
        if MenuGrid.pictures {
            (grid.view as? MenuGridView)?.fit() // a star may have come or gone, by the list of names, since it was last open
            menu.addItem(grid)
        } else {
            // The starred ones first, with a line under them, as they lead the grid.
            let order = Favorites.ordered(), starred = Favorites.names, lead = order.prefix { starred.contains($0.name) }.count
            for (index, scene) in order.enumerated() {
                if index == lead, lead > 0 { menu.addItem(.separator()) }
                let entry = menu.addItem(withTitle: scene.name, action: #selector(pick), keyEquivalent: "")
                entry.target = self
                entry.state = scene.name == current ? .on : .off
            }
        }
        menu.addItem(.separator())
        // The pictures have a star beside the name for this: the names get a row, for the keyboard.
        if !MenuGrid.pictures {
            let title = Favorites.names.contains(current) ? "Remove from Favorites" : "Add to Favorites"
            menu.addItem(withTitle: title, action: #selector(toggleFavorite), keyEquivalent: "").target = self
        }
        // Pause sits with Shuffle: the two that act on whatever is showing.
        // Already held still by Settings → Power, Pause would change nothing: a greyed line says why it's still.
        let power = powerKnob()
        if Power.rate(power) == 0, !WallpaperView.paused {
            menu.addItem(withTitle: "Frozen: \(power.label)", action: nil, keyEquivalent: "")
        } else {
            menu.addItem(withTitle: WallpaperView.paused ? "Resume" : "Pause", action: #selector(togglePause), keyEquivalent: "").target = self
        }
        let shuffle = menu.addItem(withTitle: "Shuffle", action: #selector(toggleShuffle), keyEquivalent: "")
        shuffle.target = self
        shuffle.state = Shuffle.on.value > 0.5 ? .on : .off
        if Shuffle.on.value > 0.5 { shuffle.subtitle = Shuffle.cadence } // how often, under its name
        if let previous {
            let back = menu.addItem(withTitle: "Previous Wallpaper", action: #selector(previousWallpaper), keyEquivalent: "")
            back.target = self
            back.subtitle = previous // which one, where it can be read: it was a tooltip
        }
        if Shuffle.on.value > 0.5 {
            menu.addItem(withTitle: "Next Wallpaper", action: #selector(nextWallpaper), keyEquivalent: "").target = self
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        // Only while the battery's rate is the one in force: on mains power, or in Low Power Mode, it would change nothing.
        if power.key == Power.battery.key {
            let fullSpeed = menu.addItem(withTitle: "Full Speed on Battery", action: #selector(toggleFullSpeed), keyEquivalent: "")
            fullSpeed.target = self
            fullSpeed.state = Power.fullSpeedOnBattery ? .on : .off
        }
        menu.addItem(.separator())
        menu.addItem(withTitle: "Quit Atrium", action: #selector(NSApplication.terminate), keyEquivalent: "q")
    }

    @objc func pick(_ sender: NSMenuItem) {
        show(sender.title)
    }

    @objc func toggleFavorite() {
        Favorites.toggle(current)
    }

    /// Holds every display on its current frame, as Freeze does, until Resume. A wallpaper picked or shuffled to
    /// meanwhile fades in and is held too. The icon dims, since a still wallpaper otherwise looks like one that hung.
    @objc func togglePause() {
        WallpaperView.paused.toggle()
        applyPowerState(to: windows.compactMap { $0.contentView as? WallpaperView })
        item.button?.appearsDisabled = WallpaperView.paused
    }

    @objc func openSettings() {
        SettingsWindow.shared.open()
    }

    #if !APP_STORE
    @objc func openUpdate() {
        SettingsWindow.shared.open(page: UpdatePage.tag)
    }
    #endif

    @objc func openAbout() {
        SettingsWindow.shared.open(page: AboutPage.tag)
    }

    /// For demos: battery runs as fast as mains power, or goes back to its default.
    @objc func toggleFullSpeed(_ sender: NSMenuItem) {
        if sender.state == .on {
            UserDefaults.standard.removeObject(forKey: Power.battery.key)
        } else {
            UserDefaults.standard.set(Power.plugged.value, forKey: Power.battery.key)
        }
    }

    @objc func toggleShuffle(_ sender: NSMenuItem) {
        UserDefaults.standard.set(sender.state == .on ? 0.0 : 1.0, forKey: Shuffle.on.key)
    }

    @objc func nextWallpaper() {
        if let name = Shuffle.next() { show(name) }
    }

    /// The wallpaper the one on the desktop took over from, picked or shuffled to, if it's still one to show.
    private var previous: String? {
        UserDefaults.standard.string(forKey: "scene.previous").flatMap { name in
            name != current && scenes.contains { $0.name == name } ? name : nil
        }
    }

    /// Goes back to it, which makes the one left the previous: chosen again, it flips between the two.
    @objc func previousWallpaper() {
        if let previous { show(previous) }
    }
}

/// Opening Atrium again while it runs (from Finder, Spotlight or the Dock) opens Settings: the way back in if the
/// menu bar icon is hidden behind the notch or by the Menu Bar settings.
final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        SettingsWindow.shared.open()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        LockScreen.restore()
        // macOS drops a wallpaper set just before its app exits, at least the default one (an Aerial's still), which
        // left the deleted still in its place. A fifth of a second was enough when tried; half is to spare.
        Thread.sleep(forTimeInterval: 0.5)
    }
}

/// The menus shown while Settings is open and Atrium is a regular app: the standard shortcuts (⌘W, ⌘Q, ⌘M, ⌘C…).
@MainActor func mainMenu(_ status: StatusMenu) -> NSMenu {
    let bar = NSMenu()
    func add(_ title: String, _ items: [NSMenuItem]) -> NSMenu {
        let menu = NSMenu(title: title)
        items.forEach(menu.addItem)
        bar.addItem(withTitle: title, action: nil, keyEquivalent: "").submenu = menu
        return menu
    }
    func item(_ title: String, _ action: Selector, _ key: String, _ target: AnyObject? = nil,
              _ modifiers: NSEvent.ModifierFlags = .command) -> NSMenuItem {
        let item = NSMenuItem(title: title, action: action, keyEquivalent: key)
        item.target = target
        item.keyEquivalentModifierMask = modifiers
        return item
    }
    _ = add("Atrium", [item("About Atrium", #selector(StatusMenu.openAbout), "", status), .separator(),
                       item("Settings…", #selector(StatusMenu.openSettings), ",", status), .separator(),
                       item("Hide Atrium", #selector(NSApplication.hide), "h"),
                       item("Hide Others", #selector(NSApplication.hideOtherApplications), "h", nil, [.command, .option]),
                       item("Show All", #selector(NSApplication.unhideAllApplications), ""), .separator(),
                       item("Quit Atrium", #selector(NSApplication.terminate), "q")])
    _ = add("File", [item("Close Window", #selector(NSWindow.performClose), "w")])
    _ = add("Edit", [item("Cut", #selector(NSText.cut), "x"), item("Copy", #selector(NSText.copy), "c"),
                     item("Paste", #selector(NSText.paste), "v"), item("Select All", #selector(NSText.selectAll), "a")])
    NSApp.windowsMenu = add("Window", [item("Minimize", #selector(NSWindow.performMiniaturize), "m"),
                                       item("Zoom", #selector(NSWindow.performZoom), ""), .separator(),
                                       item("Bring All to Front", #selector(NSApplication.arrangeInFront), "")])
    return bar
}

let app = NSApplication.shared
app.setActivationPolicy(.accessory) // menu bar only, no Dock icon, until Settings opens
let delegate = AppDelegate()
app.delegate = delegate
let menu = StatusMenu()
app.mainMenu = mainMenu(menu)
// First launch: open Settings with the welcome over it, so there's more to see than a new icon in the menu bar.
if !UserDefaults.standard.bool(forKey: "welcomed") {
    UserDefaults.standard.set(true, forKey: "welcomed")
    if UserDefaults.standard.object(forKey: "scene") == nil {
        UserDefaults.standard.set(true, forKey: WelcomeView.key)
        SettingsWindow.shared.open()
    }
}

syncWindows()
NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification,
                                       object: nil, queue: .main) { _ in
    MainActor.assumeIsolated { syncWindows() }
}

// Follow Low Power Mode, plugging in or unplugging, Settings → Power and the Mac's heat as they change. The heat can
// be posted off the main thread; the main queue takes it there.
for name in [.NSProcessInfoPowerStateDidChange, ProcessInfo.thermalStateDidChangeNotification] {
    NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { _ in
        MainActor.assumeIsolated { applyPowerState(to: wallpaperViews()) }
    }
}
// Of the defaults, only Settings → Power and the scene: asking IOKit for the power source took about 0.1 ms, and
// scenes write status lines and counts as they go.
var powerSettings = ((Power.knobs + Power.drawing).map(\.value), UserDefaults.standard.string(forKey: "scene"))
NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { _ in
    MainActor.assumeIsolated {
        let now = ((Power.knobs + Power.drawing).map(\.value), UserDefaults.standard.string(forKey: "scene"))
        guard now != powerSettings else { return }
        powerSettings = now
        applyPowerState(to: wallpaperViews())
    }
}
if let source = IOPSNotificationCreateRunLoopSource({ _ in
    MainActor.assumeIsolated { applyPowerState(to: wallpaperViews()) }
}, nil)?.takeRetainedValue() {
    CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
}
// Move on to another wallpaper every so often while Shuffle is on, or at each unlock if it's set to. loginwindow posts
// the unlock; the name isn't documented, but has been the same for years.
Shuffle.reschedule()
DistributedNotificationCenter.default().addObserver(forName: .init("com.apple.screenIsUnlocked"), object: nil, queue: .main) { _ in
    MainActor.assumeIsolated {
        if Shuffle.onUnlock, let name = Shuffle.next() { return show(name) }
        // macOS dresses the menu bar again five seconds after an unlock, by the lock screen's still, which can be
        // ten minutes behind the wallpaper: after that, by the wallpaper as it is.
        matchLockScreen(after: 6, forBar: true)
    }
}
NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { _ in
    MainActor.assumeIsolated {
        Shuffle.reschedule()
        LockScreen.settingChanged(windows)
    }
}
// Match the lock screen, or put back the user's wallpaper if a crash left one of ours, once the scenes have drawn;
// then keep up with the wallpaper while the displays are awake (time-of-day scenes drift), unless none has drawn
// since the lock screen's last still (paused, frozen or covered): a small still for the menu bar every ten minutes,
// and the lock screen's own at the sixth of them, an hour on, since macOS keeps every one of those at 17.8 MB
// (`LockScreen`). And take one as the displays sleep, just before a lock.
DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { LockScreen.update(windows) }
// Each repeating timer has a tolerance, so macOS can wake for it along with others, which saves battery.
Timer.scheduledTimer(withTimeInterval: 600, repeats: true) { _ in
    MainActor.assumeIsolated {
        let drawn = windows.contains { ($0.contentView as? WallpaperView).map { $0.lastDrawn > LockScreen.taken } ?? false }
        // 55 minutes: the timer may run a minute late or early of the hour.
        if !WallpaperView.screensAsleep, drawn { matchLockScreen(after: 0, forBar: Date().timeIntervalSince(LockScreen.taken) < 3300) }
    }
}.tolerance = 60
// And when the wallpaper on the desktop has changed picture altogether (Space Tour, each minute), a small one for the
// menu bar, which is dressed by the still: the last photo's would leave it black on light over a black sky, or the
// reverse. Not a still for the lock screen each time: macOS keeps every one, 17.8 MB apiece.
NotificationCenter.default.addObserver(forName: .pictureChanged, object: nil, queue: .main) { note in
    let poster = (note.object as AnyObject?).map(ObjectIdentifier.init) // the scene itself can't cross to the main actor
    MainActor.assumeIsolated {
        // Not for the copy Settings runs behind a wallpaper's page.
        let onDesktop = windows.contains { ($0.contentView as? SKView)?.scene.map(ObjectIdentifier.init) == poster }
        if onDesktop { matchLockScreen(after: 0, forBar: true) }
    }
}
// macOS gave that still to the Space in front only, so each other Space gets it as it comes to the front.
NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.activeSpaceDidChangeNotification, object: nil, queue: .main) { _ in
    MainActor.assumeIsolated { LockScreen.spaceChanged(windows) }
}
// Rebuild a long-running wallpaper so the clocks its shaders animate by stay small: quietly once the displays sleep,
// or with a crossfade for displays that never do.
NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.screensDidSleepNotification, object: nil, queue: .main) { _ in
    MainActor.assumeIsolated {
        WallpaperView.screensAsleep = true
        refreshIfStale(after: 12, fade: false)
        matchLockScreen(after: 0)
    }
}
Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
    MainActor.assumeIsolated { refreshIfStale(after: 72, fade: true) }
}.tolerance = 360
// A wallpaper that has stopped drawing though it should be running is restarted (see `WallpaperView.watch`).
Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { _ in
    MainActor.assumeIsolated { windows.compactMap { $0.contentView as? WallpaperView }.forEach { $0.watch() } }
}.tolerance = 1
// Awake, each view gets the watchdog's few seconds to start drawing again before it's judged stopped.
NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.screensDidWakeNotification, object: nil, queue: .main) { _ in
    MainActor.assumeIsolated {
        WallpaperView.screensAsleep = false
        windows.compactMap { $0.contentView as? WallpaperView }.forEach { $0.lastDrawn = Date() }
    }
}
// Look for a newer release once a day, unless Settings → Software Update says not to. The App Store updates its own.
#if !APP_STORE
Updater.shared.check()
Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { _ in
    MainActor.assumeIsolated { Updater.shared.check() }
}.tolerance = 360
#endif
// Rebuild the scene in the other look when macOS switches between Light and Dark Mode, unless it changes by itself
// (`Wallpaper.followsAppearance`): then only the lock screen's still is taken again, once it has changed. A view
// held still (Low Power Mode, Pause) is set running for the moment a new scene gets, to draw the change, which
// its scene makes at once; after every observer has heard, so that the scene has seen its view held.
// ponytail: rebuilds every other scene, even ones with a single look; it only happens a couple of times a day
let appearance = app.observe(\.effectiveAppearance) { _, _ in
    MainActor.assumeIsolated {
        guard currentWallpaper().followsAppearance else { return switchScene() }
        DispatchQueue.main.async {
            MainActor.assumeIsolated { windows.compactMap { $0.contentView as? WallpaperView }.forEach { $0.wake(for: 0.5) } }
        }
        matchLockScreen(after: 4)
    }
}
app.run()
