# Windows

The plan for a Windows version of Atrium that shows the same wallpapers from the same scene files, and where it stands. Dave asked on 2026-12-14 what it would take, and on 2026-12-15 for a plan by this route: keep the scenes in Swift, and write a SpriteKit-shaped layer for Windows so the same scene files compile on both. He has a Windows desktop to test on and can run Claude Code on it.

## Where it stands
Nothing is built: every step below is not started. Decisions 1 to 3 at the end are wanted before step 1.

## What has to be replaced
Counted on 2026-12-15: 30 wallpapers, 51,500 lines of Swift in 82 files, 463 tests.

| What the scenes lean on | How much | On Windows |
|---|---|---|
| SpriteKit | 51 files | a layer of our own under SpriteKit's names (step 3) |
| Shaders in SpriteKit's GLSL dialect | about 50, in 30 files | run as written, through ANGLE (decision 1) |
| CoreGraphics, CoreText, ImageIO: textures drawn or decoded on the CPU | 30 files | Direct2D, DirectWrite and WIC behind the same names (step 4) |
| `simd`'s functions and matrices, six of Accelerate's functions | 25 files | plain Swift copies (step 4) |
| Foundation: settings, network, files, tasks | everywhere | Swift's own Foundation for Windows, as it is |
| The app round the scenes: `main`, `Settings`, `MenuGrid`, `Welcome`, `Updater`, `LockScreen` | 3,200 lines | written again for Windows (steps 5 and 7) |
| Resources: 465 HEIC cut-outs (694 MB), the menu's 30 loops (HEVC), 2 LZFSE files | | converted as the Windows build is packed (step 4) |
| The tests' own pictures: `SKRenderer` and Metal by hand | 19 files | one shared helper (step 2) |

The scenes use a narrow part of SpriteKit, which is what makes this route work:
- **Nodes:** `SKSpriteNode` (202 uses), `SKNode`, `SKEffectNode` (4, `TrimNode` among them), `SKLabelNode` (in three wallpapers), `SKShapeNode` (3), one `SKEmitterNode` (Fish Tank's snow), and warps in Fish Tank alone.
- **Textures:** from bytes, from images and as part of another; `SKMutableTexture` (16); linear or nearest; mipmaps.
- **Shaders:** `SKShader` with float, vector and texture uniforms, and attributes per sprite.
- **Blending:** alpha, add and screen. **Transitions:** the crossfade only.
- **Actions:** sequence, repeat, wait, run, fade, group, custom, and Fish Tank's warps.
- **A scene's hooks:** `update`, `didMove`, `sceneDidLoad`, `didFinishUpdate`; and `SKRenderer` for a picture off screen (`TheMoon.swift`, `BlackHole.swift`, the tests).
- **Not used at all:** physics, tile maps, lights, crop nodes, cameras, sound.

## The approach
1. **The Mac app stays on SpriteKit.** It works, and its pictures are what Windows is held to. Nothing here changes what a Mac user gets.
2. **Every scene imports one module, `Stage`,** in place of SpriteKit, simd, CoreGraphics, ImageIO and Accelerate. On the Mac `Stage` hands those same frameworks on (`@_exported import`, an unofficial attribute in wide use). On Windows it hands on our own: the layer, and the drawing and maths of step 4. A scene file changes in its import lines and nowhere else.
3. **The layer draws with OpenGL ES through ANGLE**, Google's library that turns OpenGL ES into Direct3D 11 on Windows, and the one Chrome, Edge and Firefox draw WebGL with. Two things follow. The shaders run as they are written: SpriteKit's dialect is a subset of GLSL ES plus Metal's spelling of the slopes (`dfdx`), which a generated header covers along with each shader's uniforms. And OpenGL ES is a plain C interface, which Swift calls directly.
4. **The layer builds on the Mac as well,** behind a flag, drawing off screen through ANGLE's Metal side. So a scene drawn by the layer is compared with the same scene drawn by SpriteKit on one machine and one GPU, in the tests that exist, without the PC; and a Mac-side check says at once when a wallpaper starts using something of SpriteKit's the layer lacks. This is the biggest saving in the plan, and the reason for ANGLE over Direct3D written by hand. ANGLE's Mac build is for development only and never ships in the Mac app.
5. **One target, the app round the scenes in a folder per platform** (`Sources/Atrium/Mac`, `Sources/Atrium/Windows`), chosen by `Package.swift`. No split into libraries, so nothing has to be made public and the tests keep `@testable import Atrium`.
6. **It lands on main as it goes,** compiled only on Windows or under the flag. Main moves by about 125 commits a week: a branch that lived for months would never catch up.

### What "like for like" means
- The same scene files, settings and motion, with every wallpaper offered.
- A shader-only wallpaper matches the Mac's picture to within a small bound, set in step 3 once the first ones are measured.
- A wallpaper that draws its textures on the CPU matches by eye on a side-by-side sheet: Direct2D and CoreGraphics don't soften an edge alike, so not to the byte.
- A cost budget for Windows, set in step 1 on the PC's graphics, as the Mac's is 2 ms of CPU and 2 ms of GPU a frame.

## The two machines
- **One repository,** the PC working from a clone of main.
- **Sessions on the Mac** do everything that builds there: the seams, the layer, its comparisons with SpriteKit, the tests.
- **A Claude Code session on the PC** builds there, runs the app on its desktop, takes screenshots and measures cost, and writes what it finds into this doc. It follows the Mac's rule for tests: one run at a time, through a script (`test.sh`'s twin for Windows, written in step 0).
- **Optional: Windows' OpenSSH server turned on,** so a Mac session can build, draw off screen and fetch pictures from the PC itself. Whether the GPU draws from a session like that is tried in step 0; anything that has to be seen on the desktop needs the session on the PC either way.
- **Pictures from the PC never go into main's history.** They come back as small JPEG sheets over SSH, or on a branch of their own that is never merged and is deleted afterwards.
- **No live fetches,** as on the Mac: Weather and Wind are judged from set modes, pins and saved replies.

## Steps
Each ends in something to look at.

### Step 0: set up the PC (1–2 days)
Swift for Windows (whatever is current: 6.3.2 was the latest a search found, and its page may have been stale), Visual Studio's build tools and the Windows SDK, git, Claude Code, a clone. Record here the PC's Windows build, graphics, displays and scaling.

**Done when** `swift build` on the PC compiles `LineRoute`, the one target that imports nothing but Foundation, and its tests run.

### Step 1: proof on the PC (3–5 days)
Throwaway code that answers the four questions everything else rests on:
1. **A window behind the icons,** on every display, that survives Explorer restarting (below, Behind the icons).
2. **ANGLE drawing in that window** from Swift: one of the real shaders, its source unchanged, at 60 fps, with its cost measured.
3. **Swift's main actor and Windows' message loop running together.** Every scene is `@MainActor`; Windows wants its own loop on that thread.
4. **ANGLE's Mac build drawing the same shader off screen on the Mac,** for approach 4.

**Done when** Dave sees a real Atrium shader moving behind his desktop icons, and this doc says yes or no to ANGLE with the numbers.

### Step 2: seams on main (3–5 days, on the Mac)
Changes that leave the Mac app exactly as it is, each checked by the tests that exist. They touch every scene file once, so they want a quiet moment and one session:
- `Stage`, and every scene's imports changed to it.
- The app's own files moved into `Sources/Atrium/Mac`.
- The scenes' uses of AppKit funnelled into a few names the layer can supply: `NSColor`, `NSImage`, `NSFont`, `NSScreen`, `systemIsDark`.
- One helper for a picture off screen, in place of `SKRenderer` with Metal by hand: `TheMoon.swift`, `BlackHole.swift`, and 19 test files.

**Done when** `./test.sh all` passes on the Mac and no scene file names SpriteKit, Metal or AppKit itself.

### Step 3: the layer (3–4 weeks, on the Mac)
Built in the order that brings the most wallpapers soonest, each piece compared with SpriteKit's picture of the same scene:
1. A scene, one sprite, one shader, its uniforms and `u_time`: the full-screen shader wallpapers (`shaderScene`'s, in `Shaders.swift`, Aurora and Rain on Glass).
2. The tree of nodes: position, scale, rotation, anchor, alpha, z order, hiding; textures and their filtering; the three blend modes; colour blending.
3. Textures that change (`SKMutableTexture`), attributes per sprite, textures as uniforms.
4. Actions and the crossfade.
5. Effect nodes, which draw their children into a texture first: `TrimNode`, Wind, Ant Colony, Beehive.
6. The few: labels, shapes, the emitter, warps.

It has to copy SpriteKit where the scenes rely on it, and `Sources/CLAUDE.md`'s gotchas are the list to start from: a texture given as a uniform is smoothed whatever its filtering, colours are premultiplied, `u_time` counts from launch.

Of the scenes' 552 random draws, 391 take a generator that can be seeded and 161 don't, spread over 31 files, so few sprite wallpapers can be compared exactly as they stand. Those are compared by eye, or given a seed for tests alone where exact is wanted.

**Done when** every wallpaper compiles against the layer on the Mac, each has a side-by-side sheet, and the check for something the layer lacks runs with `./test.sh shared`.

### Step 4: drawing, maths and resources (2–3 weeks, on the PC; doesn't wait on step 3)
- **Drawing:** the CoreGraphics the scenes call is small (fills, paths of lines and curves, ellipses, linear and radial gradients, strokes with caps, 2 shadows, 1 clip, 1 transparency layer, images scaled). Direct2D, DirectWrite and WIC are Windows' own for it. They are COM, which Swift calls awkwardly, so they sit behind plain C functions in one C++ file.
- **Maths:** `simd_dot`, `simd_smoothstep`, `simd_mix` and the like, the 3 × 3 and 4 × 4 matrices, and vImage's box blur, minimum and maximum, and the three others, as plain Swift. Swift's own `SIMD3<Float>` and its kin are already there.
- **Images:** Windows can't be counted on to open HEIC (it needs a codec from the Store that isn't always installed). The cut-outs are converted as the Windows build is packed. JPEG XR is the candidate: built into Windows, lossy, with alpha. Measure its size and decode time against JPEG with a separate mask before choosing. Nothing may grow without a bound: record the Windows build's size here.
- **Loops:** the menu's are HEVC, which needs the same codec; `site/media.sh` makes H.264 copies for Windows.
- **LZFSE:** three files (`blackhole-stars.lzfse`, `blackhole-clouds.lzfse`, `orbit-earth.lzfse`, 5.8 MB together), repacked with Windows' own compression or shipped unpacked.
- **Fonts:** Baskerville Italic (Etching) and Helvetica Neue (Night Sky, Earth from Orbit) aren't on Windows. Windows' nearest, or open-licence ones bundled, chosen by looking in step 6.
- **Location:** behind `Location.shared` already. A fixed place first, Windows' location service in step 7.

**Done when** every wallpaper compiles on the PC and draws one frame off screen there.

### Step 5: on the desktop (1–2 weeks, on the PC)
The smallest app that makes it usable, in Swift on Win32:
- A window for each display behind the icons, following displays as they come and go.
- A tray icon whose menu lists the wallpapers by name, with Pause and Quit; the choice saved.
- The frame rate, from one clock on the main thread, since displays can refresh at different rates.
- Holding still when it can't be seen. Windows has no word for "covered", so: a maximised or full-screen window on that display, the displays asleep, the session locked.
- The power rules, through the same `Power.fps`: on battery, Energy Saver in place of Low Power Mode. Windows has no thermal state, so that rule is left out.

**Done when** the shader wallpapers run all day on Dave's PC from the tray, and a night of sleep and waking leaves them running.

### Step 6: every wallpaper matched (3–5 weeks, both machines)
One wallpaper at a time, in the order step 3 brought them: a side-by-side sheet at Dave's own settings, its cost on the PC, its test file passing on Windows, and Dave's word. The pixel wallpapers get a look of their own at 125% and 150% scaling, where a whole pixel of art no longer lands on whole pixels of screen.

**Done when** all 30 are signed off, each wallpaper's doc with a line on Windows.

### Step 7: the whole app (3–4 weeks)
What the Mac app has beyond a list of names. Decision 4 comes first.

| On the Mac | On Windows |
|---|---|
| The menu's grid of pictures, the grown tile playing its loop | a window of our own from the tray icon; Media Foundation for the loops |
| Settings, laid out like System Settings, a live copy behind each page | laid out like Windows 11's Settings; the live copy is the part to prove first |
| Welcome, Shuffle, Previous Wallpaper, favourites, Open at Login | the same; a Run key or a startup task for login |
| Light and Dark looks | the registry's `AppsUseLightTheme`, and the message sent when it changes |
| Shuffle at unlock | session notifications |
| Match the lock screen, and the menu bar's tint | Windows' lock screen has its own picture, but window backgrounds (Mica) and the automatic accent colour come from the system wallpaper, the same seam: `IDesktopWallpaper`, a public API, sets a still for each display |
| Location | Windows' location service |

### Step 8: shipping (1–2 weeks)
- **Signing:** without it SmartScreen warns on every download. A code-signing certificate, or Microsoft's signing service; costs and terms to check then.
- **An installer and updates:** either `Updater`'s design carried over (GitHub releases, only the files a copy lacks), or the Microsoft Store, which signs and updates by itself (decision 5).
- **One version number for both,** from `build.sh`; `release.sh`'s twin; the site's download button; the README.
- **Other PCs:** see the risks.

## Behind the icons
Windows has no public API for this either. The way Wallpaper Engine and Lively do it: send the desktop's `Progman` window message `0x052C`, which has Explorer make a `WorkerW` window between the wallpaper and the icons, then make our window a child there. It is undocumented, which the Mac app's rule (public APIs only) would not allow; on Windows there is no other way, so this is the one exception and it stays in one file.

Windows 11 24H2 moved things: by community write-ups, not Microsoft's, the icons' window now stays inside `Progman`, and the wallpaper's window goes directly under it in `Progman`'s own order. Microsoft held that upgrade back from PCs with wallpaper apps until the apps were fixed. So the code handles both arrangements, finds its place again when Explorer restarts (the `TaskbarCreated` message), and will want fixing again after some future Windows update. Step 1 proves it on the PC's own build.

## Risks, and where each is found out
| Risk | Found out |
|---|---|
| The window behind the icons, on this Windows and the next | step 1; again at every Windows feature update |
| Swift on Windows: the toolchain, Foundation's settings and network, the main actor beside the message loop | steps 0 and 1 |
| ANGLE's Mac build off screen, on which approach 4 rests. If it fails, the layer is checked on the PC alone: slower, not fatal | step 1 |
| A shader that looks different through ANGLE than through SpriteKit's Metal | step 3, one sheet a wallpaper |
| Edges and gradients from Direct2D against CoreGraphics | steps 4 and 6 |
| One test PC: one make of graphics, no battery, its own scaling. Intel laptop graphics and the battery rules go untried | step 8: a beta on other people's PCs before any public release |
| Main moving under the work: a new wallpaper using something the layer lacks | the Mac-side check from step 3 on |
| The Settings window's live copy inside a Windows toolkit | first thing in step 7 |

## Effort
My judgement from the counts above, not measured. One after another the steps come to 15–22 weeks. Steps 4 and 7 don't wait on step 3, so two sessions bring it to about 3–4 months. The first guess on 2026-12-14, about as long again as the Mac app's 12 weeks, was low: it hadn't counted the CoreGraphics drawing in 30 files or the tests that use Metal directly.

After it ships, each new wallpaper costs a little more for good: it has to stay inside what the layer does or extend it, and be looked at on both.

## Left out of the first Windows release
Windows 10 (out of support since October 2025, untried), ARM PCs, HDR, the thermal rule.

## Dave's decisions still open
1. **ANGLE (before step 1).** It is the one thing bundled that isn't ours: two DLLs, BSD licence, in the Windows build only. The other way is Direct3D 11 written directly: nothing bundled, but every shader translated to HLSL and kept in step, more C++, and no way to check the layer on the Mac. My estimate is 3–4 weeks more and a slower loop from then on. Recommended: ANGLE.
2. **The PC (before step 0):** its Windows version and build (`winver`), its graphics, its displays and their scaling, and whether its OpenSSH server may be turned on.
3. **Which Windows (before step 1):** recommended Windows 11 on x64 only.
4. **The Windows app's toolkit (before step 7).** Swift's bindings for WinUI are stale: a Swift forums thread, last active in March 2026, reports they stopped linking after Swift 6.1, with workarounds. So either (a) the app round the scenes in C# with WinUI 3, the look of Windows 11's own Settings, with the Swift scenes as a library beside it: a second language and its runtime; or (b) all Swift on plain Win32, one language, but controls that look dated and have no dark mode. I lean to (a), and steps 1 to 5 will say more.
5. **How it reaches people (before step 8):** a signed installer on GitHub with the updater carried over, or the Microsoft Store.

## Sources
- Swift for Windows: <https://swift.org/install/windows/>
- Windows 11 24H2 and wallpaper apps: <https://www.theregister.com/2025/04/14/windows_11_24h2_hold/>, and two write-ups of the new arrangement: <https://dev.to/abdelhamid_qaiss_16bb6fd9/how-i-put-a-video-wallpaper-behind-the-windows-11-desktop-icons-and-what-changed-in-24h2-56j0>, <https://github.com/aiy157/mpv-wallpaper-lite>
- WinUI from Swift: <https://forums.swift.org/t/the-state-of-winui-and-swift/79963>
- ANGLE in an app: <https://chromium.googlesource.com/angle/angle/+/main/doc/DevSetup.md>
- The image formats Windows opens by itself, and JPEG XR's alpha: <https://learn.microsoft.com/en-gb/windows/win32/wic/native-wic-codecs>, <https://learn.microsoft.com/en-ie/Windows/Win32/wic/jpeg-xr-codec>
- HEIC needing the HEVC codec: <https://learn.microsoft.com/en-ie/Windows/Win32/wic/heif-codec>
