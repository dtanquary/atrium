import ServiceManagement
import SpriteKit
import SwiftUI
import Synchronization

/// One live setting of a wallpaper, stored in UserDefaults under `key`: a slider, or a switch when `format` is
/// `.toggle` (stored as 0 or 1). Scenes read `value` and listen for `UserDefaults.didChangeNotification` to follow
/// changes while the control moves; shader scenes usually feed each knob into a uniform of the same name.
struct Knob {
    /// `choice` is a menu of named steps, stored as the index of the pick; `times` is a multiplier like "1.5×";
    /// `date` is a day of the year, 0 for 1 January, shown like "Oct 28".
    enum Format: Equatable { case number, clock, minutes, seconds, points, toggle, times, date, choice([String]) }

    let key: String, label: String, range: ClosedRange<Double>, standard: Double
    /// The Settings section it's grouped under.
    var section = "Settings"
    var format = Format.number
    /// The order a menu lists its picks in, where that isn't the order they are stored by.
    var order: [Int]?
    /// Only shown while this toggle knob is on; or, where it names a menu, while that menu's pick is `shownAt`.
    var shownWhen: String?
    var shownAt: Double?
    /// Hidden while this toggle knob is on; or, where it names a menu, while that menu's pick is among `hiddenAt`.
    var hiddenWhen: String?
    var hiddenAt: Picks?
    /// The picks of a menu that hide a row: one, written as its number, or several (Space Tour's Sun, at every pick of
    /// Photos of without it).
    struct Picks: Equatable, ExpressibleByIntegerLiteral, ExpressibleByArrayLiteral {
        let values: [Double]
        init(_ values: [Double]) { self.values = values }
        init(integerLiteral value: Int) { values = [Double(value)] }
        init(arrayLiteral values: Double...) { self.values = values }
    }
    /// A slider held at its standard value, greyed out, while this toggle knob is on (and showing, if it's gated itself).
    var lockedWhen: String?

    /// Kept to its range: a menu's pick indexes an array, so a value stored by an older version with a longer menu,
    /// or by `defaults write`, would crash the scene at every launch.
    var value: Double {
        guard let stored = KnobValues.read(key), !stored.isNaN else { return standard }
        return min(max(stored, range.lowerBound), range.upperBound)
    }

    /// A preview is for looking at while Settings is open: any switch or menu labelled "Preview …" (a time of day, a
    /// storm, the weather). So the word is for nothing a user would leave on.
    var isPreview: Bool { label.hasPrefix("Preview") }

    /// Puts every wallpaper's previews back to off, as Settings closes and at launch: one left on stayed on the
    /// desktop with nothing to say so (Night Sky at 1 pm for days, twice).
    @MainActor static func endPreviews() {
        for knob in allScenes.flatMap(\.knobs) where knob.isPreview && knob.value != knob.standard {
            UserDefaults.standard.removeObject(forKey: knob.key)
        }
    }

    /// Whether a knob that others depend on counts as on, holding `value`: a switch that is on, or a menu at `pick`.
    static func on(_ value: Double, at pick: Double?) -> Bool { pick.map { value == $0 } ?? (value > 0.5) }
    static func on(_ value: Double, at picks: Picks?) -> Bool { picks.map { $0.values.contains(value) } ?? (value > 0.5) }

    /// Whether Settings lists it, given what the knobs named by `shownWhen` and `hiddenWhen` hold.
    func shows(gate: Double, hide: Double) -> Bool {
        (shownWhen == nil || Self.on(gate, at: shownAt)) && (hiddenWhen == nil || !Self.on(hide, at: hiddenAt))
    }
}

/// What each knob's key held when last read, so scenes can read their knobs every frame for the price of a lookup:
/// a cold UserDefaults read cost about 3% of a frame on the desktop, and a dozen scenes made one or more each frame.
/// Emptied on every change to the defaults, by an observer added at the first read of any knob, so before any scene
/// adds its own: a scene's handler always reads the new value.
// ponytail: a `defaults write` from Terminal isn't seen until something in Atrium writes a setting; none needs to be
private enum KnobValues {
    private static let cache = Mutex((values: [String: Double?](), generation: 0))
    private static let observing: Bool = {
        _ = NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: nil) { _ in
            cache.withLock { $0 = ([:], $0.generation + 1) }
        }
        return true
    }()

    static func read(_ key: String) -> Double? {
        _ = observing
        let (hit, generation) = cache.withLock { ($0.values[key], $0.generation) }
        if let hit { return hit }
        let value = UserDefaults.standard.object(forKey: key) as? Double
        cache.withLock { if $0.generation == generation { $0.values[key] = value } } // unless it changed meanwhile
        return value
    }
}

extension UserDefaults {
    /// Sets `value` for `key` only if it differs from what's stored. Every write empties `KnobValues` and runs every
    /// observer of `didChangeNotification` (the power state, Shuffle, the lock screen, each live scene's knobs), so
    /// anything written over and over by a scene or a fetch goes through this.
    func setIfChanged(_ value: Any?, forKey key: String) {
        if object(forKey: key) as? NSObject != value as? NSObject { set(value, forKey: key) }
    }
}

/// Named colour palettes a wallpaper can be pinned to, stored by name under `key`; empty rolls one at random.
/// Each option carries a few swatch colours for its dark and light looks. `standard` is the pick before the user
/// makes one. Options with an entry in `photos` show that resource image for each look instead of their colours.
struct PaletteChoice {
    let key: String
    let options: [(name: String, dark: [SIMD3<Float>], light: [SIMD3<Float>])]
    var standard = ""
    var photos: [String: (dark: String, light: String)] = [:]
    /// The Settings section it heads.
    var title = "Colors"
    /// For one of a wallpaper's `looks`: the menu it goes with and that menu's pick, as a knob's `shownWhen` and `shownAt`.
    var shownWhen: String?
    var shownAt: Double?
}

/// The Settings window, laid out like System Settings: General, Power, Software Update and About, then the wallpapers, down the side,
/// each with its own page. It reopens on the page last picked, or the wallpaper on the desktop.
struct SettingsView: View {
    /// The page last picked, by its sidebar tag; empty for the wallpaper on the desktop.
    static let pageKey = "settings.page"
    @AppStorage("scene") private var current = defaultScene.name
    @AppStorage(pageKey) private var page = ""
    @AppStorage(WelcomeView.key) private var welcome = false
    @State private var query = ""

    private var selection: Binding<String?> {
        Binding(get: { page.isEmpty ? current : page }, set: { page = $0 ?? "" })
    }

    var body: some View {
        NavigationSplitView {
            List(selection: selection) {
                if query.isEmpty {
                    Section {
                        row("General", icon: "gearshape.fill", tint: .gray).tag(GeneralPage.tag)
                        row("Power", icon: "bolt.fill", tint: .green).tag(PowerPage.tag)
                        #if !APP_STORE
                        row("Software Update", icon: "arrow.down", tint: .blue)
                            .badge(Updater.shared.release == nil ? 0 : 1)
                            .tag(UpdatePage.tag) // last: a tag under the badge isn't selectable
                        #endif
                        row("About", icon: "info", tint: .gray).tag(AboutPage.tag)
                    }
                }
                Section("Wallpapers") {
                    ForEach(scenes.filter { query.isEmpty || $0.name.localizedCaseInsensitiveContains(query) }, id: \.name) { wallpaper in
                        HStack {
                            row(wallpaper.name, icon: wallpaper.icon, tint: wallpaper.tint)
                            Spacer()
                            if wallpaper.name == current {
                                Image(systemName: "checkmark").font(.caption.bold()).foregroundStyle(.secondary)
                                    .accessibilityLabel("On Desktop")
                            }
                        }
                        .tag(wallpaper.name)
                    }
                }
            }
            .navigationSplitViewColumnWidth(min: 220, ideal: 240, max: 300)
            .frame(minWidth: 220) // hosted in AppKit, the split view goes by this rather than the column width
            .searchable(text: $query, placement: .sidebar, prompt: "Search")
            .toolbar(removing: .sidebarToggle)
        } detail: {
            switch selection.wrappedValue {
            case AboutPage.tag: AboutPage()
            case GeneralPage.tag: GeneralPage()
            case PowerPage.tag: PowerPage()
            #if !APP_STORE
            case UpdatePage.tag: UpdatePage()
            #endif
            case let name:
                if let wallpaper = scenes.first(where: { $0.name == name }) ?? scenes.first(where: { $0.name == current }) {
                    WallpaperPage(wallpaper: wallpaper).id(wallpaper.name)
                }
            }
        }
        .sheet(isPresented: $welcome) { WelcomeView() }
    }

    private func row(_ name: String, icon: String, tint: Color) -> some View {
        HStack {
            IconTile(icon: icon, tint: tint, size: 22)
            Text(name)
        }
    }
}

/// An SF Symbol on a rounded, tinted square, like the icons in iOS Settings.
struct IconTile: View {
    let icon: String
    let tint: Color
    let size: CGFloat

    var body: some View {
        Image(systemName: icon)
            .font(.system(size: size * 0.52, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: size, height: size)
            .background(tint.gradient, in: .rect(cornerRadius: size * 0.26))
            .accessibilityHidden(true) // decoration: the name beside it says what it is
    }
}

/// While on, moves the desktop on to a random wallpaper every so often, or each time the Mac is unlocked, skipping any
/// left out in Settings → General. Any change of wallpaper, by hand or by Shuffle, starts the clock over.
@MainActor enum Shuffle {
    static let on = Knob(key: "shuffle.on", label: "Shuffle wallpapers", range: 0...1, standard: 0, format: .toggle)
    static let every = Knob(key: "shuffle.every", label: "Change wallpaper", range: 0...6, standard: 2,
                            format: .choice(["Every 5 minutes", "Every 15 minutes", "Every 30 minutes", "Every hour",
                                             "Every 3 hours", "Every day", "On every unlock"]), shownWhen: on.key)
    /// Each timed choice in minutes. The choice after them, On every unlock, has no timer.
    private static let minutes: [Double] = [5, 15, 30, 60, 180, 1440]
    /// How often it moves on, in the words of that menu ("Every 30 minutes"), for the status menu's row and the welcome.
    static var cadence: String {
        guard case .choice(let names) = every.format else { return "" }
        return names[min(max(Int(every.value), 0), names.count - 1)]
    }
    /// Whether Shuffle moves on as the Mac unlocks rather than on a timer.
    static var onUnlock: Bool { on.value > 0.5 && Int(every.value) >= minutes.count }
    /// Wallpapers left out, by name and comma separated, so new wallpapers join in.
    static let skipKey = "shuffle.skip"
    static var skipped: [String] { (UserDefaults.standard.string(forKey: skipKey) ?? "").split(separator: ",").map(String.init) }

    /// A wallpaper to move on to: any but the one showing and those left out.
    /// ponytail: plain random, so one can come round again before all have shown; deal from a shuffled deck if that grates
    static func next() -> String? {
        let showing = UserDefaults.standard.string(forKey: "scene")
        return scenes.map(\.name).filter { $0 != showing && !skipped.contains($0) }.randomElement()
    }

    private static var pending: DispatchWorkItem?
    /// The wallpaper, switch and interval the pending change was set for.
    private static var scheduled: [String] = []

    /// Starts the clock over if the wallpaper, the switch or the interval has changed; call it on any defaults change.
    /// It counts wall-clock time, so a Mac that slept through the interval moves on as it wakes.
    static func reschedule() {
        let state = [UserDefaults.standard.string(forKey: "scene") ?? "", "\(on.value)", "\(every.value)"]
        guard state != scheduled else { return }
        scheduled = state
        pending?.cancel()
        guard on.value > 0.5, !onUnlock else { return }
        let work = DispatchWorkItem {
            MainActor.assumeIsolated {
                scheduled = [] // go round again even when there's nothing to move on to
                if let name = next() { show(name) }
                reschedule()
            }
        }
        pending = work
        let interval = minutes[max(Int(every.value), 0)] * 60
        DispatchQueue.main.asyncAfter(wallDeadline: .now() + interval, execute: work)
    }
}

/// Turns Open at Login on or off. macOS may want it approved first, so this opens Login Items when it does.
@MainActor func setOpenAtLogin(_ on: Bool) {
    let service = SMAppService.mainApp
    do {
        if on { try service.register() } else { try service.unregister() }
    } catch {
        let alert = NSAlert(error: error)
        if let window = NSApp.keyWindow { alert.beginSheetModal(for: window) } else { alert.runModal() }
    }
    if service.status == .requiresApproval { SMAppService.openSystemSettingsLoginItems() }
    NotificationCenter.default.post(name: openAtLoginChanged, object: nil)
}

/// Posted when Open at Login is turned on or off, from Settings or the welcome, so each shows it.
let openAtLoginChanged = Notification.Name("com.dtanquary.atrium.openAtLoginChanged")

/// Open at Login, how the menu lists the wallpapers, and Shuffle with the wallpapers it picks from.
struct GeneralPage: View {
    static let tag = "General" // sidebar selection; can't clash with a wallpaper name
    @State private var openAtLogin = SMAppService.mainApp.status == .enabled
    @AppStorage(Shuffle.on.key) private var shuffling = Shuffle.on.standard
    @AppStorage(Shuffle.skipKey) private var skip = ""

    var body: some View {
        Form {
            Section {
                Toggle("Open at Login", isOn: Binding(get: { openAtLogin }, set: { setOpenAtLogin($0) }))
                    // Turned on or off from the welcome, or approved in System Settings, while this is open.
                    .onReceive(NotificationCenter.default.publisher(for: openAtLoginChanged)) { _ in
                        openAtLogin = SMAppService.mainApp.status == .enabled
                    }
                    .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                        openAtLogin = SMAppService.mainApp.status == .enabled
                    }
            } footer: {
                if SMAppService.mainApp.status == .requiresApproval {
                    Text("Waiting for your approval in System Settings → General → Login Items.").foregroundStyle(.secondary)
                }
            }
            Section {
                KnobRow(knob: MenuGrid.knob)
            } footer: {
                Text("Hold Option as you click a picture and the menu stays open, so you can try one after another. Names lists them in words, for the arrow keys, typing a name, and VoiceOver.")
                    .foregroundStyle(.secondary)
            }
            Section {
                KnobRow(knob: Shuffle.on)
                KnobRow(knob: Shuffle.every)
            } header: {
                Text("Shuffle")
            } footer: {
                Text("Moves on to another wallpaper at random. Picking one yourself starts the clock over.")
                    .foregroundStyle(.secondary)
            }
            Section {
                KnobRow(knob: LockScreen.knob)
            } footer: {
                Text("Sets your Mac's own wallpaper to a still of Atrium's, so the lock screen and the tint of windows and the menu bar match it. Yours comes back when you turn this off or quit Atrium. A moving Aerial may come back as a still; if so, pick it again in System Settings → Wallpaper. After an Aerial screen saver the lock screen shows the Aerial's last frame instead: pick another screen saver, or set it to start Never in System Settings → Lock Screen.")
                    .foregroundStyle(.secondary)
            }
            if shuffling > 0.5 {
                Section {
                    ForEach(scenes, id: \.name) { wallpaper in
                        Toggle(isOn: Binding(get: { !Shuffle.skipped.contains(wallpaper.name) },
                                             set: { include(wallpaper.name, $0) })) {
                            HStack {
                                IconTile(icon: wallpaper.icon, tint: wallpaper.tint, size: 22)
                                Text(wallpaper.name)
                            }
                        }
                    }
                } header: {
                    HStack {
                        Text("Wallpapers to Shuffle")
                        Spacer()
                        Button("All") { skip = "" }
                        Button("None") { skip = scenes.map(\.name).joined(separator: ",") }
                    }
                    .buttonStyle(.link)
                }
            }
        }
        .formStyle(.grouped)
    }

    private func include(_ name: String, _ on: Bool) {
        skip = (Shuffle.skipped.filter { $0 != name } + (on ? [] : [name])).joined(separator: ",")
    }
}

/// How fast wallpapers run on mains power, on battery and in Low Power Mode. `applyPowerState` reads the choices.
@MainActor enum Power {
    /// Frames per second for each menu choice; 0 freezes the wallpaper on its current frame. 120 is offered only with
    /// a display that goes above 60 Hz.
    nonisolated static let rates = [0, 15, 30, 60, 120]
    /// Whether a display that goes above 60 Hz (ProMotion) is attached, so the menus offer 120 fps.
    // ponytail: as of launch; a fast display plugged in later is offered 120 only after a relaunch, and one unplugged
    // leaves 120 picked until then. Follow screen changes if people move between displays like that.
    static let fastDisplay = NSScreen.screens.contains { $0.maximumFramesPerSecond > 60 }
    private static let top = fastDisplay ? 4.0 : 3.0
    private static let names = Array(["Freeze", "15 fps", "30 fps", "60 fps", "120 fps"].prefix(Int(top) + 1))
    static let plugged = Knob(key: "power.plugged", label: "Plugged in", range: 0...top, standard: 3, format: .choice(names))
    static let battery = Knob(key: "power.battery", label: "On battery", range: 0...top, standard: 2, format: .choice(names))
    static let lowPower = Knob(key: "power.lowPower", label: "Low Power Mode", range: 0...top, standard: 0, format: .choice(names))
    static let knobs = [plugged, battery, lowPower]
    /// Lighter drawing on battery: a wallpaper with a `batteryScale` draws at it whenever its battery cap would apply.
    static let lighter = Knob(key: "power.lighter", label: "Lighter drawing on battery", range: 0...1, standard: 1, format: .toggle)
    /// The drawing switches, beside the frame-rate menus in `knobs`.
    static let drawing = [lighter]

    /// The frame rate for a knob's current choice.
    static func rate(_ knob: Knob) -> Int { rates[min(max(Int(knob.value), 0), rates.count - 1)] }

    /// The frames per second to run at for the pick `pick` in force (0 freezes), with a display above 60 Hz (`fast`)
    /// or without, where a pick of 120 fps runs at 60. A wallpaper's `cap` (`Wallpaper.batteryRate`) holds it lower
    /// while that's below mains power's pick `plugged`, and `heat` to 30 fps at `.serious` and 15 at `.critical`.
    /// A scene's `ceiling` (`BatteryPaced.mainsRate`) holds it lower on any power, mains too: a rate above it can't
    /// be seen in what the scene is doing (Etching's line, which grows about a pixel a frame at 60). None of the
    /// three raises a rate or unfreezes.
    nonisolated static func fps(pick: Double, plugged: Double, fast: Bool, cap: Int?, ceiling: Int? = nil, heat: ProcessInfo.ThermalState) -> Int {
        var fps = rate(pick, fast: fast)
        if let cap, fps < rate(plugged, fast: fast) { fps = min(fps, cap) }
        if let ceiling { fps = min(fps, ceiling) }
        switch heat {
        case .critical: return min(fps, 15)
        case .serious: return min(fps, 30)
        default: return fps
        }
    }

    /// The fraction of the screen's resolution to draw a wallpaper's softest part at, given its `batteryScale`: that
    /// scale under the same condition as `fps` holds a cap, the pick `pick` in force below mains power's `plugged`
    /// (on battery or in Low Power Mode, not with Full Speed on Battery), while `lighter` is on. Otherwise 1, full
    /// resolution.
    nonisolated static func scale(pick: Double, plugged: Double, fast: Bool, batteryScale: CGFloat?, lighter: Bool) -> CGFloat {
        guard let batteryScale, lighter, rate(pick, fast: fast) < rate(plugged, fast: fast) else { return 1 }
        return batteryScale
    }

    /// The frame rate for a menu pick, where a pick of 120 fps runs at 60 without a display above 60 Hz (`fast`).
    private nonisolated static func rate(_ pick: Double, fast: Bool) -> Int { rates[min(max(Int(pick), 0), fast ? rates.count - 1 : 3)] }

    /// Full Speed on Battery, in the menu and the welcome: battery set to run as fast as mains power. Only when it's
    /// been set, so turning mains power down doesn't show it on, where turning it off would do nothing.
    static var fullSpeedOnBattery: Bool {
        UserDefaults.standard.object(forKey: battery.key) != nil && battery.value >= plugged.value
    }
}

/// The frame-rate menus, and the drawing switches. Low Power Mode wins over the power source.
struct PowerPage: View {
    static let tag = "Power" // sidebar selection; can't clash with a wallpaper name

    var body: some View {
        Form {
            Section {
                ForEach(Power.knobs, id: \.key) { KnobRow(knob: $0) }
            } header: {
                Text("Frame Rate")
            } footer: {
                Text("120 fps, on displays that offer it, is smoother still than 60 and uses about twice the power. 30 fps uses about half the power of 60, and 15 fps about a quarter. Freeze holds the current frame. Wallpapers always pause while the desktop is covered. On battery, wallpapers whose motion is slow run slower still, where it doesn't show.")
                    .foregroundStyle(.secondary)
            }
            Section {
                ForEach(Power.drawing, id: \.key) { KnobRow(knob: $0) }
            } footer: {
                Text("Draws the softest wallpapers at a lower resolution on battery, where it doesn't show.")
                    .foregroundStyle(.secondary)
            }
            ResetSection { for knob in Power.knobs + Power.drawing { UserDefaults.standard.removeObject(forKey: knob.key) } }
        }
        .formStyle(.grouped)
    }
}

/// Name, version, maker, source, licence and the credits the data sources ask for.
struct AboutPage: View {
    static let tag = "About" // sidebar selection; can't clash with a wallpaper name

    @AppStorage(WelcomeView.key) private var welcome = false
    private let name = Bundle.main.object(forInfoDictionaryKey: "CFBundleName") as? String ?? "Atrium"
    /// "Version 1.0.0 (412) · rc 1": the version, the build number and any prerelease, from build.sh.
    private let version: String = {
        let info = Bundle.main.infoDictionary ?? [:]
        let pre = info["AtriumPrerelease"] as? String ?? ""
        return "Version \(info["CFBundleShortVersionString"] as? String ?? "dev")"
            + (info["CFBundleVersion"].map { " (\($0))" } ?? "") + (pre.isEmpty ? "" : " · \(pre)")
    }()

    /// The photographers, as CC BY asks: "subject: author, license" for each image in a credits file, linked to its
    /// source and its license's deed. Every credits file's columns start: file, subject, author, license, source.
    private func credits(_ file: String) -> [AttributedString] {
        ((try? String(contentsOf: resource(file), encoding: .utf8)) ?? "")
            .split(separator: "\n").filter { !$0.hasPrefix("#") }.map { line in
                let field = line.split(separator: "\t", omittingEmptySubsequences: false).map(String.init)
                guard field.count > 3 else { return AttributedString(line) }
                return Self.attribution("\(field[1]): \(field[2])", source: field.count > 4 ? field[4] : nil, license: field[3])
            }
    }

    /// "what, license", the first part linked to its source and the license to its deed where there are ones.
    static func attribution(_ what: String, source: String?, license: String) -> AttributedString {
        var text = AttributedString(what), terms = AttributedString(license)
        text.link = source.flatMap(URL.init(string:))
        terms.link = deed(license)
        return text + AttributedString(", ") + terms
    }

    /// A Creative Commons license's deed, from "CC BY 4.0", "CC BY-SA 3.0 IGO" or "CC0"; nil for anything else,
    /// including a "CC BY" with no version.
    static func deed(_ license: String) -> URL? {
        if license == "CC0" { return URL(string: "https://creativecommons.org/publicdomain/zero/1.0/") }
        let part = license.split(separator: " ")
        guard part.count >= 3, part[0] == "CC", part[2].first?.isNumber == true else { return nil }
        return URL(string: "https://creativecommons.org/licenses/\(part[1].lowercased())/\(part[2])/" + (part.count > 3 ? "igo/" : ""))
    }

    var body: some View {
        Form {
            Section {
                VStack(spacing: 6) {
                    Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 96, height: 96).accessibilityHidden(true)
                    Text(name).font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text(version).foregroundStyle(.secondary).textSelection(.enabled)
                    Text("Living, animated wallpapers for macOS. Free and open source.").padding(.top, 4)
                    Button("Show Welcome…") { welcome = true }.padding(.top, 6)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 10)
            }
            Section("Made by") {
                LabeledContent("Dave Tanquary") { Link("dtanquary.com", destination: URL(string: "https://dtanquary.com")!) }
                LabeledContent("Website") { Link("atrium.show", destination: URL(string: "https://atrium.show")!) }
                LabeledContent("Source") { Link("github.com/dtanquary/atrium", destination: URL(string: "https://github.com/dtanquary/atrium")!) }
                #if !APP_STORE
                LabeledContent("New versions") { Link("Releases on GitHub", destination: URL(string: "https://github.com/dtanquary/atrium/releases")!) }
                #endif
                LabeledContent("Report a problem") { Link("Issues on GitHub", destination: URL(string: "https://github.com/dtanquary/atrium/issues")!) }
                LabeledContent("License") { Link("MIT, for the code", destination: URL(string: "https://github.com/dtanquary/atrium/blob/main/LICENSE")!) }
            }
            Section("Live Data") {
                credit("Weather and wind", "Open-Meteo.com", "https://open-meteo.com", license: "CC BY 4.0")
                credit("ISS position", "wheretheiss.at", "https://wheretheiss.at")
                credit("Clouds", "Live Cloud Maps by Matt Eason (CC0); contains modified EUMETSAT data", "https://clouds.matteason.co.uk")
                credit("The Sun", "Courtesy of NASA/SDO and the AIA, EVE, and HMI science teams, via the ESA/NASA Helioviewer Project",
                       "https://helioviewer.org")
                credit("Solar flares", "NOAA's GOES X-ray flux, via the Space Weather Prediction Center (public domain)",
                       "https://www.swpc.noaa.gov/products/goes-x-ray-flux")
                credit("Wind's maps", "NASA's Blue Marble, Black Marble, Landsat and VIIRS via GIBS, and Natural Earth's relief (public domain)",
                       "https://nasa-gibs.github.io/gibs-api-docs/")
                if WindScene.offers(.satellite) {
                    credit("Wind's live clouds", "GeoColor imagery from the GOES satellites: NOAA / NESDIS Center for Satellite Applications and Research. We acknowledge the use of imagery provided by services from NASA's Global Imagery Browse Services (GIBS), part of NASA's Earth Science Data and Information System (ESDIS)",
                           "https://nasa-gibs.github.io/gibs-api-docs/")
                }
            }
            Section("Sky, Earth and Moon") {
                credit("Stars", "Yale Bright Star Catalogue, 5th edition (public domain)")
                credit("Constellations", "d3-celestial by Olaf Frohn (BSD 3-Clause)", "https://github.com/ofrohn/d3-celestial")
                credit("The Milky Way in Night Sky and Canopy", "ESO/S. Brunier's panorama of the whole sky (CC BY 4.0), its stars and two planets removed; the fainter stars are the HYG database's (David Nash, CC BY-SA 4.0)",
                       "https://www.eso.org/public/images/eso0932a/")
                credit("Night Sky's skylines", "Elevation from the USGS 3D Elevation Program and NASA's SRTM (public domain)",
                       "https://www.usgs.gov/3d-elevation-program")
                credit("Planet positions", "NASA JPL's Approximate Positions of the Planets", "https://ssd.jpl.nasa.gov/planets/approx_pos.html")
                credit("Earth imagery", "NASA's Blue Marble (public domain)", "https://visibleearth.nasa.gov/collection/1484/blue-marble")
                credit("Earth at night", "NASA's Black Marble (public domain)", "https://earthobservatory.nasa.gov/features/NightLights")
                credit("The Moon", "NASA's CGI Moon Kit: LRO's LROC color and LOLA heights (public domain)", "https://svs.gsfc.nasa.gov/4720")
                credit("Saturn's rings", "Cassini UVIS's occultation profile (NASA/JPL/University of Colorado), from NASA's PDS Ring-Moon Systems Node (public domain)",
                       "https://pds-rings.seti.org/holdings/volumes/COUVIS_8xxx/COUVIS_8001/data/UVIS_HSP_2008_231_BETCEN_I_TAU10KM.TAB")
                credit("Saturn's rings' brightness", "Voyager 2 ISS's lit-face profile (NASA/JPL), from NASA's PDS Ring-Moon Systems Node (public domain)",
                       "https://pds-rings.seti.org/holdings/volumes/VG_28xx/VG_2810/DATA/IS2_P0001_V01_KM010.TAB")
                credit("Saturn's moons", "Their places from NASA JPL's Horizons, their sizes from JPL's Solar System Dynamics", "https://ssd.jpl.nasa.gov/horizons/")
                credit("Saturn's belts and zones", "Where they lie, from Solar System Scope's map of Saturn (INOVE), based on NASA imagery",
                       "https://www.solarsystemscope.com/textures/", license: "CC BY 4.0")
            }
            Section {
                credit("Aurora's mountains", "The Tetons, NPS photo by A. Falgoust (public domain)",
                       "https://commons.wikimedia.org/wiki/File:Teton_Point_Turnout_in_Winter_(52098766554).jpg")
                credit("Murmuration's pier", "\"Tide bears the last glow\" by sagesolar",
                       "https://commons.wikimedia.org/wiki/File:Tide_bears_the_last_glow_-_Brighton,_UK.jpg", license: "CC BY 4.0")
                credit("Murmuration's marsh", "A tundra pond, USFWS photo (public domain)",
                       "https://commons.wikimedia.org/wiki/File:Sunset_over_a_tundra_pond_(53708107535).jpg")
                credit("Fireflies' meadow", "\"Field at dusk\" by Tristan Ferne", "https://www.flickr.com/photos/89056504@N00/7357684410",
                       license: "CC BY 2.0")
                credit("Beehive's bees", "A worker from above, USGS Bee Inventory and Monitoring Lab photo (public domain)",
                       "https://www.flickr.com/photos/usgsbiml/34886290922/")
                credit("Beehive's frames", "Poly Haven's coated_pine_02 (CC0)", "https://polyhaven.com/a/coated_pine_02")
                group("Canopy", "A forest straight up from Poly Haven, and leaves from ambientCG (CC0)", "canopy-credits.tsv")
                group("Dappled Light", "Plaster, brick, siding, oak and leaves from Poly Haven and ambientCG (CC0)", "dappled-credits.tsv")
                group("Weather", "Hills, clouds and Moon from the BLM, NASA, Poly Haven and Wikimedia Commons", "weather-credits.tsv")
                group("Rain on Glass", "Backdrops from Poly Haven, Wikimedia Commons and the NPS", "rain-credits.tsv")
                group("Fish Tank", "Reef photos from iNaturalist, Wikimedia Commons and NOAA", "reef-credits.tsv")
                group("Space Tour: the Solar System", "Photos from NASA, ESA, JAXA and the people who processed them", "solar-photos.tsv")
                group("Space Tour: deep space", "Photos from ESA/Hubble, ESA/Webb, ESO, NOIRLab, Euclid, Chandra and the EHT", "deep-photos.tsv")
                group("Black Hole and Saturn's Rings", "The Milky Way from ESO, and the HYG catalogue's stars", "blackhole-credits.tsv")
                group("Etching", "Prints, plates, drawings and maps from The Met, Wellcome Collection, the Rijksmuseum, the Biblioteca Nacional de España, the Library of Congress, the US Patent Office and more libraries, museums and map collections", "etching-credits.tsv")
            } header: {
                Text("Photos")
            } footer: {
                Text("Photos are cropped, cut out, relit or recolored from their originals, and each keeps its own license: adapted copies of CC BY-SA photos stay CC BY-SA.")
                    .foregroundStyle(.secondary)
            }
            Section("Names") {
                Text("Pixel Railway's trains are drawn after the paint schemes of real railroads, without their logos or lettering. Railroad and train names, and train designs, such as Santa Fe, Union Pacific, BNSF, Amtrak, Deutsche Bahn, SBB, TGV, ICE and Shinkansen, are trademarks or designs of their owners, used only to say which train a picture shows. Atrium isn't affiliated with, sponsored by or endorsed by any of them.")
                    .font(.callout).foregroundStyle(.secondary)
            }
        }
        .formStyle(.grouped)
    }

    /// A credit: what it's for, then who, linked to the source when there is one, and any license, linked to its deed.
    private func credit(_ title: String, _ detail: String, _ link: String? = nil, license: String? = nil) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            if let license {
                Text(Self.attribution(detail, source: link, license: license)).font(.callout)
            } else if let link, let url = URL(string: link) {
                Link(detail, destination: url).font(.callout)
            } else {
                Text(detail).font(.callout).foregroundStyle(.secondary)
            }
        }
    }

    /// A wallpaper's photo credits, one per image, folded away under a summary.
    private func group(_ title: String, _ detail: String, _ file: String) -> some View {
        DisclosureGroup {
            ForEach(credits(file), id: \.self) { Text($0).font(.caption).foregroundStyle(.secondary) }
        } label: {
            credit(title, detail)
        }
    }
}

/// One wallpaper's settings: the wallpaper running live behind the top of the page (its screenshot until it's built),
/// a glass header to put it on the desktop, its palettes, then its knobs by section.
struct WallpaperPage: View {
    let wallpaper: Wallpaper
    @AppStorage("scene") private var current = defaultScene.name
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Bumped to rebuild the live preview with a new palette.
    @State private var builds = 0
    /// Whether the live preview has taken over from the screenshot.
    @State private var live = false

    /// No settings: the wallpaper fills the page, with its header low down.
    private var empty: Bool { wallpaper.knobs.isEmpty && wallpaper.palettes == nil }

    private var sections: [String] {
        wallpaper.knobs.map(\.section).reduce(into: []) { if !$0.contains($1) && $1 != "Colors" { $0.append($1) } }
    }

    /// A section's rows: its knobs, and the wallpaper's status line under the knob it belongs to, then its button.
    @ViewBuilder private func rows(_ section: String) -> some View {
        ForEach(wallpaper.knobs.filter { $0.section == section }, id: \.key) { knob in
            KnobRow(knob: knob)
            if let status = wallpaper.status, status.below == knob.key { StatusRow(key: status.key, gate: knob, at: wallpaper.statusAt) }
            ForEach(wallpaper.looks.filter { $0.shownWhen == knob.key }, id: \.key) {
                LookPalette(choice: $0, menu: knob, timing: wallpaper.knobs.filter { $0.section == "Colors" })
            }
        }
        if let button = wallpaper.button, button.section == section { Button(button.title, action: button.run) }
    }

    var body: some View {
        Form {
            Section {} footer: { // a footer has no card behind it, and unlike a header leaves the next section's title alone
                HStack(spacing: 12) {
                    IconTile(icon: wallpaper.icon, tint: wallpaper.tint, size: 40)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(wallpaper.name).font(.title3.bold()).foregroundStyle(.primary).accessibilityAddTraits(.isHeader)
                        Text(wallpaper.blurb).font(.callout).foregroundStyle(.secondary).lineLimit(2)
                    }
                    Spacer()
                    if wallpaper.name == current {
                        Button {} label: { Label("On Desktop", systemImage: "checkmark") }.buttonStyle(.glass).disabled(true)
                    } else {
                        Button("Show on Desktop") { show(wallpaper.name) }.buttonStyle(.glassProminent)
                    }
                }
                .font(.body)
                .padding(10)
                .glassEffect(.regular, in: .rect(cornerRadius: 16))
                .padding(.top, empty ? 380 : 150)
            }
            if let palettes = wallpaper.palettes {
                Section(palettes.title) {
                    PalettePicker(choice: palettes) { rebuildIfShowing() }
                    RandomOnly(choice: palettes) {
                        ForEach(wallpaper.knobs.filter { $0.section == "Colors" }, id: \.key) { KnobRow(knob: $0) }
                    }
                }
            }
            ForEach(sections, id: \.self) { section in
                SectionGate(rows: wallpaper.knobs.filter { $0.section == section }) {
                    if let retitled = wallpaper.retitled, retitled.section == section {
                        Section { rows(section) } header: { SectionTitle(wallpaper: wallpaper, section: section, menu: retitled.when) }
                    } else if let note = wallpaper.footnote, note.section == section {
                        Section { rows(section) } header: { Text(section) } footer: { Text(note.text) }
                    } else {
                        Section(section) { rows(section) }
                    }
                }
            }
            if let refresh = wallpaper.refresh {
                Section("Live Data") { RefreshRow(refresh: refresh) }
            }
            if !empty {
                ResetSection {
                    for key in wallpaper.knobs.map(\.key) + [wallpaper.palettes?.key].compactMap({ $0 }) + wallpaper.looks.map(\.key) {
                        UserDefaults.standard.removeObject(forKey: key)
                    }
                    rebuildIfShowing()
                }
            }
        }
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .background(alignment: .top) {
            Color.clear.frame(maxHeight: empty ? .infinity : 340)
                .overlay {
                    preview.resizable().scaledToFill()
                    if live { LivePreview(wallpaper: wallpaper).id([builds, scheme == .dark ? 1 : 0]).transition(.opacity) }
                }
                .clipped()
                // In Light Mode a long fade from a dark scene to the white page turns muddy, so it's shorter there.
                .mask(LinearGradient(stops: empty ? [.init(color: .black, location: 1)]
                                        : [.init(color: .black, location: scheme == .dark ? 0.55 : 0.45),
                                           .init(color: .clear, location: scheme == .dark ? 1 : 0.8)],
                                     startPoint: .top, endPoint: .bottom))
                .ignoresSafeArea()
                .accessibilityHidden(true)
        }
        // The screenshot draws first, then the live scene fades in over it once built. With Reduce Motion on, the
        // screenshot stays.
        // ponytail: Fish Tank and Weather take about half a second to build on the main thread, which stalls the
        // page once; build them off the main thread if that grates.
        .task { if !reduceMotion { withAnimation(.easeIn(duration: 0.6)) { live = true } } }
    }

    private var preview: Image {
        Image(nsImage: NSImage(contentsOf: wallpaper.preview(light: scheme == .light)) ?? NSImage())
    }

    /// Palettes are picked when a scene is built, so a new pick rebuilds the preview, and the desktop if it's showing.
    private func rebuildIfShowing() {
        builds += 1
        if wallpaper.name == current { switchScene() }
    }
}

extension Wallpaper {
    /// Its screenshot, `Resources/preview-<name>.jpg`, or `preview-<name>-light.jpg` in Light Mode if it has one.
    func preview(light: Bool) -> URL {
        let file = "preview-" + slug
        let lit = resource(file + "-light.jpg")
        return light && FileManager.default.fileExists(atPath: lit.path) ? lit : resource(file + ".jpg")
    }
}

/// The wallpaper running live, framed like the desktop: built at the main display's size and scaled to fill.
/// `WallpaperView` pauses it whenever the Settings window is covered or closed. It's a second copy of the scene,
/// like one on another display, so shared services (location, clouds, ISS) already cope.
struct LivePreview: NSViewRepresentable {
    let wallpaper: Wallpaper
    /// The copy showing, which follows changes of power as the desktop's views do (`wallpaperViews`).
    @MainActor static weak var shown: WallpaperView?

    func makeNSView(context: Context) -> WallpaperView {
        let view = WallpaperView()
        view.batteryRate = wallpaper.batteryRate
        view.batteryScale = wallpaper.batteryScale
        Self.shown = view
        applyPowerState(to: [view])
        let scene = wallpaper.make(NSScreen.main?.frame.size ?? CGSize(width: 1512, height: 982))
        (scene as? HeadStart)?.headStart() // one that starts from nothing opens with something to judge its settings by
        scene.scaleMode = .aspectFill
        view.presentScene(scene)
        return view
    }

    func updateNSView(_ view: WallpaperView, context: Context) {}
}

/// The title of a section that goes by another name while the wallpaper's menu `menu` is at one pick
/// (`Wallpaper.retitled`).
struct SectionTitle: View {
    let wallpaper: Wallpaper, section: String
    @AppStorage private var pick: Double

    init(wallpaper: Wallpaper, section: String, menu: String) {
        (self.wallpaper, self.section) = (wallpaper, section)
        _pick = AppStorage(wrappedValue: 0, menu)
    }

    var body: some View { Text(wallpaper.title(of: section, holding: pick)) }
}

/// A scene's own status line from UserDefaults, shown while the knob `gate` is live and there's something to say:
/// at 0 for a menu (Weather's "Live where you are") or at its pick `at` (Pixel City's Follow the weather), on for a
/// switch (Rain on Glass's "Follow the weather"). Where
/// the knob is listed only by another's leave (the train's switch, in Pixel Window Seat), so is its line.
struct StatusRow: View {
    let knob: Knob
    @AppStorage private var text: String
    @AppStorage private var gate: Double
    @AppStorage private var listed: Double

    let at: Double

    init(key: String, gate: Knob, at: Double = 0) {
        knob = gate
        self.at = at
        _text = AppStorage(wrappedValue: "", key)
        _gate = AppStorage(wrappedValue: gate.standard, gate.key)
        _listed = AppStorage(wrappedValue: scenes.flatMap(\.knobs).first { $0.key == gate.shownWhen }?.standard ?? 1, gate.shownWhen ?? gate.key)
    }

    var body: some View {
        if knob.shownWhen == nil || Knob.on(listed, at: knob.shownAt), knob.format == .toggle ? gate > 0.5 : abs(gate - at) < 0.5, !text.isEmpty {
            Text(text).font(.callout).foregroundStyle(.secondary).textSelection(.enabled)
        }
    }
}

/// A knob's control, hidden while the toggle it depends on is off.
struct KnobRow: View {
    let knob: Knob
    @AppStorage private var value: Double
    @AppStorage private var gate: Double
    @AppStorage private var hide: Double
    @AppStorage private var lock: Double
    @AppStorage private var lockGate: Double
    private let locker: Knob? // the switch that holds this slider at its standard value while it's on

    init(knob: Knob) {
        self.knob = knob
        _value = AppStorage(wrappedValue: knob.standard, knob.key)
        _hide = AppStorage(wrappedValue: 0, knob.hiddenWhen ?? knob.key) // (its own key, unused, as below)
        let all = scenes.flatMap(\.knobs)
        locker = all.first { $0.key == knob.lockedWhen }
        _lock = AppStorage(wrappedValue: locker?.standard ?? 0, locker?.key ?? knob.key)
        _lockGate = AppStorage(wrappedValue: all.first { [key = locker?.shownWhen] in $0.key == key }?.standard ?? 1, locker?.shownWhen ?? knob.key)
        // A gated knob hides while its switch is off, so the gate starts at the switch's own default. (An empty key
        // crashes KVO, so an ungated knob watches its own key, unused.)
        let gateStandard = (scenes.flatMap(\.knobs) + [Shuffle.on]).first { $0.key == knob.shownWhen }?.standard ?? 1
        _gate = AppStorage(wrappedValue: gateStandard, knob.shownWhen ?? knob.key)
    }

    var body: some View {
        if knob.shows(gate: gate, hide: hide) {
            if knob.format == .toggle {
                Toggle(isOn: Binding(get: { value > 0.5 }, set: { value = $0 ? 1 : 0 })) { title }
            } else if case .choice(let names) = knob.format {
                Picker(selection: Binding(get: { Int(value) }, set: { value = Double($0) })) {
                    ForEach(knob.order ?? Array(names.indices), id: \.self) { Text(names[$0]).tag($0) }
                } label: { title }
            } else {
                LabeledContent(knob.label) {
                    HStack {
                        Slider(value: locked ? .constant(knob.standard) : $value, in: knob.range).accessibilityLabel(knob.label).accessibilityValue(formatted)
                        if locked { Image(systemName: "lock.fill").imageScale(.small).foregroundStyle(.tertiary).accessibilityHidden(true) }
                        Text(formatted).monospacedDigit().foregroundStyle(.secondary).frame(width: 52, alignment: .trailing)
                            .accessibilityHidden(true)
                    }
                }
                .disabled(locked)
                .help(locked ? "Held at \(formatted) by \(locker?.label ?? "")" : "")
            }
        }
    }

    /// A switch's or a menu's name, and under a preview's how long it lasts (`Knob.endPreviews`).
    @ViewBuilder private var title: some View {
        Text(knob.label)
        if knob.isPreview { Text("Ends when Settings closes") }
    }

    private static let day = { let f = DateFormatter(); f.setLocalizedDateFormatFromTemplate("MMMd"); f.timeZone = .gmt; return f }()

    /// Whether another switch is holding this slider at its standard value: the switch is on, and showing itself.
    private var locked: Bool { locker != nil && lock > 0.5 && (locker?.shownWhen == nil || Knob.on(lockGate, at: locker?.shownAt)) }

    private var formatted: String {
        let value = locked ? knob.standard : value
        return switch knob.format {
        case .clock: String(format: "%d:%02d", Int(value) % 24, Int(value * 60) % 60)
        case .minutes: value < 0.5 ? "Off" : "\(Int(value.rounded())) min"
        case .seconds: "\(Int(value.rounded())) s"
        case .points: "\(Int(value.rounded())) pt"
        case .times: String(format: value < 10 ? "%.1f×" : "%.0f×", value)
        case .date: Self.day.string(from: Date(timeIntervalSinceReferenceDate: 0).addingTimeInterval(value.rounded(.down) * 86400))
        default: String(format: "%.2f", value)
        }
    }
}

/// Shows its content only while the palette stored under `key` is Random, e.g. how often colours change.
struct RandomOnly<Content: View>: View {
    @AppStorage private var chosen: String
    @ViewBuilder let content: Content

    init(choice: PaletteChoice, @ViewBuilder content: () -> Content) {
        _chosen = AppStorage(wrappedValue: choice.standard, choice.key)
        self.content = content()
    }

    var body: some View {
        if chosen.isEmpty { content }
    }
}

/// A section of a wallpaper's settings, left out while one switch or menu hides every row in it (Space Tour's Sun and
/// Moon while it shows nothing of them): a form keeps the title of a section with no rows showing.
struct SectionGate<Content: View>: View {
    private let gate: String?, at: Knob.Picks?
    @AppStorage private var hide: Double
    @ViewBuilder let content: Content

    init(rows: [Knob], @ViewBuilder content: () -> Content) {
        let first = rows.first
        gate = rows.allSatisfy { $0.hiddenWhen == first?.hiddenWhen && $0.hiddenAt == first?.hiddenAt } ? first?.hiddenWhen : nil
        at = first?.hiddenAt
        _hide = AppStorage(wrappedValue: 0, gate ?? first?.key ?? "scene") // an empty key crashes KVO, so its own, unused
        self.content = content()
    }

    var body: some View {
        if gate == nil || !Knob.on(hide, at: at) { content }
    }
}

/// The swatches of one of a wallpaper's `looks`, under the menu it goes with while that menu is at its pick. The
/// scene follows the pick as it does a knob, so nothing is rebuilt. Under them while they are at Random, the
/// wallpaper's "Colors" rows (`timing`): how often its colours change.
struct LookPalette: View {
    let choice: PaletteChoice
    let timing: [Knob]
    @AppStorage private var pick: Double

    init(choice: PaletteChoice, menu: Knob, timing: [Knob]) {
        (self.choice, self.timing) = (choice, timing)
        _pick = AppStorage(wrappedValue: menu.standard, menu.key)
    }

    var body: some View {
        if Knob.on(pick, at: choice.shownAt) {
            PalettePicker(choice: choice) {}
            RandomOnly(choice: choice) { ForEach(timing, id: \.key) { KnobRow(knob: $0) } }
        }
    }
}

/// Palette swatches in a grid, with Random first.
struct PalettePicker: View {
    let choice: PaletteChoice
    let picked: () -> Void
    @AppStorage private var selected: String
    @Environment(\.colorScheme) private var scheme

    init(choice: PaletteChoice, picked: @escaping () -> Void) {
        self.choice = choice
        self.picked = picked
        _selected = AppStorage(wrappedValue: choice.standard, choice.key)
    }

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 76), spacing: 14)], spacing: 14) {
            let photos = choice.options.compactMap { photo(choice.photos[$0.name]) }
            // Random blends the palettes' colours; where there are photos, it's a mosaic of the first four, since Random
            // goes round only the photos (Rain on Glass's bokeh palettes are picks).
            swatch("Random", colours: photos.isEmpty ? choice.options.compactMap { (scheme == .dark ? $0.dark : $0.light).last } : [],
                   symbol: "shuffle", mosaic: Array(photos.prefix(4)))
            ForEach(choice.options, id: \.name) { option in
                swatch(option.name, colours: scheme == .dark ? option.dark : option.light, photo: photo(choice.photos[option.name]))
            }
        }
        .padding(.vertical, 6)
    }

    private func photo(_ files: (dark: String, light: String)?) -> String? {
        files.map { scheme == .dark ? $0.dark : $0.light }
    }

    private func swatch(_ name: String, colours: [SIMD3<Float>], symbol: String? = nil, photo: String? = nil,
                        mosaic: [String] = []) -> some View {
        let isSelected = (name == "Random" ? "" : name) == selected
        return Button {
            selected = name == "Random" ? "" : name
            picked()
        } label: {
            VStack(spacing: 6) {
                RoundedRectangle(cornerRadius: 12)
                    .fill(LinearGradient(colors: colours.map { Color(red: Double($0.x), green: Double($0.y), blue: Double($0.z)) },
                                         startPoint: .topLeading, endPoint: .bottomTrailing))
                    .frame(height: 46)
                    .overlay {
                        if let photo { tile(photo) } // ponytail: reads the file on each redraw; small
                    }
                    .overlay {
                        if !mosaic.isEmpty {
                            Grid(horizontalSpacing: 1, verticalSpacing: 1) {
                                ForEach(0..<2, id: \.self) { row in
                                    GridRow { ForEach(0..<2, id: \.self) { column in tile(mosaic[(row * 2 + column) % mosaic.count]) } }
                                }
                            }
                            .overlay(Color.black.opacity(0.3)) // so the shuffle symbol reads over the photos
                        }
                    }
                    .clipShape(.rect(cornerRadius: 12))
                    .overlay { if let symbol { Image(systemName: symbol).font(.title3.bold()).foregroundStyle(.white) } }
                    .overlay { RoundedRectangle(cornerRadius: 15).strokeBorder(isSelected ? Color.accentColor : .clear, lineWidth: 2.5).padding(-4) }
                Text(name).font(.caption).foregroundStyle(isSelected ? .primary : .secondary).lineLimit(1)
                    .minimumScaleFactor(0.8) // a long name (Galaxy's Southern Pinwheel) shrinks a little before it's cut short
            }
        }
        .buttonStyle(.plain)
        .accessibilityLabel(name)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    /// A photo filling its cell, cropped to it.
    private func tile(_ file: String) -> some View {
        Image(nsImage: NSImage(contentsOf: resource(file)) ?? NSImage()).resizable().scaledToFill()
            .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity).clipped()
    }
}

/// Refresh Now for a wallpaper's live data, greyed out while its source cools down, with when the data arrived.
struct RefreshRow: View {
    let refresh: Refresh

    var body: some View {
        TimelineView(.periodic(from: .now, by: 10)) { context in
            let wait = refresh.available().timeIntervalSince(context.date)
            LabeledContent {
                Button("Refresh Now", action: refresh.run).disabled(wait > 0)
            } label: {
                Text("Latest data")
                Text(caption(wait, context.date)).foregroundStyle(.secondary)
            }
        }
    }

    private func caption(_ wait: TimeInterval, _ now: Date) -> String {
        let updated = refresh.updated().map { "Updated " + ($0 > now - 60 ? "just now" : $0.formatted(.relative(presentation: .named, unitsStyle: .wide))) }
            ?? "Not fetched yet"
        return wait > 0 ? updated + " · Refresh Now again in \(Int((wait / 60).rounded(.up))) min" : updated
    }
}

/// Puts a page's settings back to their defaults once confirmed, set apart at the bottom right like System Settings.
struct ResetSection: View {
    let reset: () -> Void
    @State private var asking = false

    var body: some View {
        Section {} footer: {
            HStack {
                Spacer()
                Button("Reset to Defaults…") { asking = true }
            }
            .confirmationDialog("Reset these settings to their defaults?", isPresented: $asking) {
                Button("Reset", role: .destructive, action: reset)
            }
        }
    }
}
