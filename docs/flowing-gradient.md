# Flowing Gradient

Seven big, soft pools of colour drift and melt into each other with no visible edges. Two silk ribbons of light and a fine film grain can be switched on over them (both off by default). The mood follows the real Sun. In Dark Mode the pools glow like coloured light; in Light Mode they're watercolour washes on pale paper. Dave's second-favourite wallpaper.

- **Files:** `Sources/Atrium/FlowingGradient.swift` holds everything: knobs, palettes, `pastel`, `look`, the colour cycle, and the shader source. The noise helpers come from `shaderCommon` in Shaders.swift.
- **Entry:** `flowingGradient(size:)` returns `final class FlowingGradient: SKScene`. Its registry entry in Scenes.swift has icon `swirl.circle.righthalf.filled`, tint `.indigo`, `knobs: FlowingGradient.knobs`, and palettes `PaletteChoice(key: "gradient.palette", options: FlowingGradient.paletteOptions)`, whose empty `standard` makes Random the default.
- **Kind:** a full-screen SKShader on one sprite, with a subclass so it can hold live uniforms. Only the knobs the shader reads become uniforms (not the preview's or the cycle's), which keeps it at 23 of Metal's 30 or so, `u_pools` included.

## How it works
In the shader (`FlowingGradient.source`):
1. **Warp:** the plane is bent by slow, broad noise (`q = p + 0.5·noise(p·0.9 ± t)`), so the pools smear and flow rather than sliding as circles.
2. **Seven pools:** gaussian weights `pool(q, centre, r)`. Each drifts on its own Lissajous path (`paths`, turned by the load's roll) that roams a little past the screen edges. The centres are laid out in Swift by `layPools` each frame and passed as one mat4, `u_pools`, two centres to a column (until 2026-11-16 the shader worked out all seven, 14 sines and cosines, at every pixel). Radii run 0.85 to 0.42, scaled by `u_poolSize`. Slots 4 and 6 are the warm ones: at golden hour they swell ×(1 + 0.8·golden) and ×(1 + 2·golden).
3. **Dark Mode (`u_lightMode` < 0.5), blending as light:**
   - `light = u_base + Σ c_i·w_i`: the pools add like coloured light, so overlaps glow into new hues with no edge
   - tinted by mood: cooler at night, warmer at golden hour
   - silk added as `silk·(light·2.5 + blue-grey)`, so it's tinted by what's beneath it
   - exposure `col = 1 - exp(-light·exposure)`, a soft curve so overlaps never clip and the gaps stay dark
   - vignette 0.45
4. **Light Mode, blending as watercolour:**
   - `ink = Σ (1 - c_i)·w_i`, then `col = paper·exp(-ink·(0.3/u_brightness)·mood)`: each wash absorbs what its colour lacks, so overlaps deepen
   - silk is a white sheen, `mix(col, 1, silk·0.9)`
   - a lighter 0.12 vignette
   - the paper is white tinted 6% toward the palette's second pool
5. **Silk ribbons (`ribbon`):** worked out only while Show ribbons is on (behind `if (u_ribbonsOn > 0.5)`; until 2026-11-16 they were worked out at every pixel and multiplied by zero). Two slow waves, each made of 5 fine strands. They spread apart and pinch together with `twist`, so bright folds travel along the ribbon, wrapped in a soft glow.
6. **Film grain:** `hash42(...).x` over `floor(pixel / u_grainSize)` (`hash21` until 2026-10-08, which repeated every 50 by 100 grains, a visible tile once Film Grain was turned up; found in the 1.0 review). It's fixed rather than animated (a deliberate choice for a calm, printed feel) and stronger in the lights. It also dithers away 8-bit banding.

**Each load's roll (init):** every load starts somewhere new along new paths, so no two launches open on the same picture or walk the same way (until 2026-11-16 every launch opened on the same arrangement and walked the same path; only the palette was rolled). A `SplitMix` seeded at random rolls the phase's start (0 to 600, which moves the warp too) and each pool's turn across and up (`turns`, 0 to 2π each), which changes the figure its Lissajous path traces. The rates (`paths`) stay fixed, so nothing moves faster or slower than before. `GRADIENT_SEED` (an environment variable, read only by this scene) pins the roll for before-and-after renders. Each display, and the Settings page's live copy, gets its own roll.

**How the palette is picked (init):** `gradient.palette` is read. Empty or missing means Random, the default (so does any name that isn't a palette). `look(palette)` turns it into the eight colours the shader takes, `u_base` then `u_c0`…`u_c6`: the raw colours in Dark Mode, or in Light Mode `pastel(c)` for each pool over paper tinted 6% toward pool 1. `pastel` normalises the colour to its brightest channel, then mixes it 55% toward white. So each palette defines only its dark colours, and the light washes are derived from them.

**Colour cycle:** only when the palette is Random and `gradient.cycleMinutes` > 0. An SKAction repeats every N minutes and `cycle()` eases all eight colour uniforms to a different palette (tracked by name in `paletteName`) in the current look over 60 s, smoothstepped, while the pools keep drifting. It's rescheduled in `applySettings` only when the interval actually changes, since that also runs every minute for the Sun.

## Time, live data and appearance
- **Flow:** the phase is integrated in `update` as `dt × 0.04 × flowSpeed`, capped at 0.5 s per step, and copied to `u_phase`. It isn't `u_time × speed`, so dragging the speed slider never makes the pools jump. This also means `SNAPSHOT_SECONDS` does move it forward in tests.
- **The phase is summed in Double (`time`).** It used to be summed straight into the Float uniform. Once the phase passed 16384 (about 4.7 days on screen at speed 1 with no rebuild), a 60 fps step was under half a Float's precision and rounded away, so the pools froze; they moved unevenly well before that. `ClockTests` runs six days of updates and checks ten 60 fps frames still move it. Since 2026-11-16 the pools are laid out on the CPU from the Double, as Lava Lamp's are, so they never step. The warp and the ribbons still take the phase as a Float, so after about a week on screen without a rebuild the warp would move in steps (`ponytail:` in `update`); `refreshIfStale` rebuilds the scene within 3 days. A palette pick, a Light/Dark switch or a relaunch rebuilds the scene with a new roll.
- **Mood:** `applySettings()` computes the Sun's altitude with `Sky` (SkyMath.swift) at `Location.shared.coordinate`, on every settings change and every 60 s:
  - `golden = exp(-((alt-2)/8)²)`
  - `night = 1 - smoothstep(-18, -4, alt)`
  - `noon = smoothstep(15, 55, alt)`

  All three are scaled in the shader by the `followDay` knob. `Location.shared.start()` runs once, from `didMove` or the first settings change after, and only while Follow the day is above 0 (`locate`, since 2026-12-14: it asked with the slider at nothing too).
- **Appearance:** Light/Dark is read when the scene is built. The app crossfades the scene into its other look when macOS switches (main.swift observes `effectiveAppearance`).
- **Palette picks:** a new pick rebuilds the scene through `switchScene()` if it's on the desktop. That also restarts the colour cycle's clock.

## Settings
| key | label | range | default | drives |
|---|---|---|---|---|
| gradient.brightness | Brightness | 0.2–1.2 | 0.6 | Dark exposure; Light ink strength (inverse) |
| gradient.speed | Flow speed | 0–3 | 2 | phase rate (CPU side) |
| gradient.poolSize | Pool size | 0.5–1.8 | 1 | every pool radius |
| gradient.ribbonsOn | Show ribbons | toggle | off | `u_ribbonsOn` |
| gradient.ribbons | Strength | 0–1 | 0.5 | silk strength (shown when on) |
| gradient.ribbonWidth | Width | 0.3–2.5 | 1 | strand spread and glow width (shown when on) |
| gradient.grain | Amount | 0–1 | 0 | grain strength |
| gradient.grainSize | Size | 1–4 | 1.5 | grain cell size in pixels |
| gradient.followDay | Follow the day | 0–1 | 0.7 | how much golden, night and noon apply |
| gradient.previewTime | Preview a time of day | toggle | off | use today at the preview hour instead of now; ends when Settings closes |
| gradient.previewHour | Time | 0–24 | 19:00 | preview hour (shown when previewing) |
| gradient.cycleMinutes | Change colors every | 0–30 | 5 (0 = off) | colour cycle interval, shown only while Random |

Sections: Colors (swatches plus the cycle interval), Look, Silk Ribbons, Film Grain, Time of Day.

**Palettes** (`FlowingGradient.palettes`: a base plus seven pools; slots 4 and 6 are warm). The default is Random, which drifts through all twelve; any one can be pinned.

| Palette | Colours |
|---|---|
| Midnight | the original: navy, indigo, teal, soft blue (#6eb1ff-ish, >1 for glow), magenta, violet, dusky coral |
| Aurora | deep teal, emerald, teal, mint, violet, blue, magenta |
| Sunset | plum, purple, rose, salmon, magenta-red, indigo, coral red (gold and orange until 2026-11-16) |
| Ocean | navy, blue, teal, aqua, cornflower, seafoam, periwinkle |
| Blush | wine, mauve, rose, pale rose, pink, plum, salmon (champagne and peach until 2026-11-16) |
| Graphite | blue-greys with a warm grey |
| Moonlight | dark: blue-black, navy and steel blue, one cool grey glow, a moonlit blue in slot 6 |
| Nocturne | dark, the midnight one: blue-black, midnight blue and deep indigo, one ultramarine glow, violet in slots 4 and 6 |
| Abyss | dark: black, ink blue and deep teal, one aqua glow, cyan in slot 6 |
| Garnet | dark: oxblood, wine and crimson, one ruby glow, red in slot 6 |
| Velvet | dark: aubergine, plum and indigo, one purple glow, magenta in slot 6 |
| Forest | dark: pine black and viridian, one green glow, leaf green in slot 6 |

The swatches in Settings (`paletteOptions`) use pools 1, 3, 4 and 6, and their pastels.

**Sunset and Blush pulled toward rose (2026-11-16).** Their slot 3 and slot 6, gold and orange in Sunset, champagne and peach in Blush, turned tan and terracotta where they faded over the dark or crossed the purples (dim orange reads as brown): the review measured the left third of a Sunset render at hue 13° and saturation 0.41, against 0.6 to 0.7 elsewhere. Each was turned about 10 to 15° toward red at the same strength and saturation: Sunset's slot 3 (1.10, 0.70, 0.35) → (1.10, 0.48, 0.30) and slot 6 (1.00, 0.40, 0.20) → (1.00, 0.30, 0.24), as the review's mock-up had them; Blush's slot 3 (1.10, 0.80, 0.65) → (1.10, 0.69, 0.65) and slot 6 (1.00, 0.55, 0.35) → (1.00, 0.44, 0.35) by the same move. Over six seeds each in Dark Mode, the share of lit pixels that are tan (hue 10 to 50°, saturation under 0.5) went from up to 5.6% (Sunset) and 6.2% (Blush) to 0, and the median saturation rose by 0.02 to 0.07; the same frames now stay in rose, coral and plum. At golden hour, when slot 6 swells, Sunset's glow is rose-red rather than orange. Light Mode's washes, derived from these, barely change (a little pinker where the old gold lay).

**The dark palettes (2026-12-04, five in 0.148.0, six and a step darker in 0.148.1).** Dave asked for "some more color profiles", "maybe some darker focused ones, think moonlight or dark gradients". The first six keep every pool lit, so a frame's mean luma is 0.18 to 0.30 by day and its 5th percentile 0.09 to 0.17 (three or four seeds each); a dark one is built the other way: the four big pools (slots 0, 1, 2 and 5) sit a little over black in one family of hues (0.06 to 0.26 in their strongest channel, where Midnight's run 0.42 to 0.78), slot 3 alone is bright and slots 4 and 6 are mid accents of the same family. That leaves near black between the pools and one glow to carry the picture. The figures in this paragraph and the list under it are 0.148.0's, which had the glow at 1 to 1.5 in its strongest channel and came out at mean luma 0.08 to 0.22 by day; "A step darker", below, has the values that stand. What the rounds of renders settled:
- **A dark palette in one hue needs contrast in brightness.** The first round only dimmed every pool (big pools up to 0.38, glows about 0.8 to 1.05) and came out as flat navy or grey fog, a dimmer Midnight with none of its range of hue. Roughly halving the big pools and raising the glow is what made them read as a glow in the dark.
- **Moonlight keeps its silver to slot 3.** With pearl and periwinkle in slots 4 and 6 as well, the frame was grey haze; with those two a clear blue, it is one silver glow over navy. The silver leans blue (1.05, 1.22, 1.50) so it stays cool under golden hour's warm tint.
- **Garnet was Ember, and its glow orange** (1.05, 0.34, 0.16): faded over black it was rust and brick, the same dim orange that turned Sunset tan. Its glow and accents now keep blue at or above green (1.30, 0.20, 0.34), which fades to wine instead, and the name follows the colour.
- **Onyx, a neutral dark, was dropped:** it was Graphite with Brightness turned down, and at golden hour it went taupe.
- **Forest's greens are cool** (glow at hue 124°): a yellower moss (hue 110°, and an olive slot 4) went khaki where it faded and at golden hour.
- **Light Mode** takes only a palette's hues (`pastel` normalises each colour), so the dark ones are washes there like any other: Moonlight periwinkle, Abyss sky blue (the closest to an existing one, Ocean), Garnet strawberry, Velvet lilac, Forest mint. Nothing is dark in Light Mode, as Midnight never was.
- **On Random** they take their turn with the rest.
- The ribbons need nothing: they are tinted by the light beneath them, so they come out navy, teal, ruby, orchid and green.

**A step darker, and Nocturne (2026-12-04, 0.148.1).** Dave, with Moonlight on his desktop: "when I said dark I meant dont use any light colors, I see almost white in the moonlight one", "use greys not whites, and darker ones", "add a midnight one that is different than moonlight"; and then, before the change was made, "dont pull it too far back tho from what you have, its really good, just dial it darker a bit". So a step, not a rework (the first plan, glows halved to about 0.5, was dropped on that second message):
- **Moonlight's glow is a grey, not a silver:** slot 3 (1.05, 1.22, 1.50) → (0.62, 0.68, 0.80). The brightest near-grey pixel (saturation under 0.35) by day went from 0.58 of full brightness to 0.43, a slate grey over navy. Its blues came down about a tenth with the rest.
- **The other glows came down about a quarter** in their strongest channel and kept or gained saturation, so none pales toward a pastel at its middle: Abyss (0.08, 1.15, 0.98) → (0.05, 0.85, 0.72), Garnet (1.30, 0.20, 0.34) → (1.05, 0.15, 0.27), Velvet (0.95, 0.50, 1.20) → (0.72, 0.30, 0.95), a purple where it was lilac, and Forest (0.36, 1.00, 0.40) → (0.22, 0.78, 0.28). The big pools came down about a tenth and slot 4 a sixth.
- **Slot 6 is held down for golden hour,** when it swells 2.4 times at the standard Follow the day: Garnet's (1.00, 0.18, 0.26) → (0.45, 0.075, 0.115) and Velvet's (0.75, 0.22, 0.62) → (0.44, 0.11, 0.38), which took the brightest channel at golden hour's peak from 0.78 and 0.68 to 0.55 and 0.51. Without that the sunset glow was the one light colour left.
- **Nocturne is the midnight one,** named so because Midnight is the first palette's name and saved picks go by name. Where Moonlight is navy under a grey glow, Nocturne has no grey at all: midnight blue and deep indigo with an ultramarine glow (0.16, 0.26, 1.00) and violet accents, so golden hour turns it purple. It is the darkest by luma (0.06 to 0.09 by day), blue weighing little there, though its glow is as strong as the others'.
- **Where they stand** (six seeds each, the standard Brightness and Pool size): mean luma 0.06 to 0.18 by day, 0.04 to 0.13 at night and 0.07 to 0.22 at golden hour's peak, with a 5th percentile of 0.02 to 0.08 by day; the 99th percentile of the brightest channel is 0.38 to 0.49 by day and 0.55 at most at golden hour. The big pools are 0.05 to 0.23 in their strongest channel and the glows 0.78 to 1.05.
- In Light Mode Nocturne is a violet-leaning periwinkle beside Moonlight's bluer one: close, as Abyss is to Ocean.
- **On Random** six turns in twelve are dark now.

## Tuning constants
- Drift speeds are each pool's `(a, b)` in `paths`; their phases are rolled at each load into `turns`. The flow rate is `0.04` in `update`.
- Ribbons:
  - first: y0 0.62, amplitude 0.16, frequency 1.6
  - second: y0 0.36, amplitude 0.13, frequency 2.1, at ×0.8 strength
  - strand spacing `0.03·width·twist`, strand thickness `0.006·width + 0.003`
- Dark mode mood multipliers: night (0.85, 0.9, 1.15), golden (1.12, 0.97, 0.88). Exposure is `u_brightness·(1 - 0.35·night)·(1 + 0.25·noon)`.
- Light mode: ink scale `0.3/u_brightness`, pastel mix 0.55. These were tuned down from 0.6 and 0.45, which looked too saturated.
- Colour cycle fade: 60 s, the same as Lava Lamp's.

## Performance
CPU 0.47 ms and GPU 0.55 ms per frame (release, 2x), one of the cheapest scenes. The 7 gaussians and 10 strand exponentials per pixel are the bulk. Lots of headroom.

2026-11-16, skipping the ribbons while they're off and laying the pools out in Swift: GPU 0.49 → 0.33 ms with the ribbons off (the default), and 0.49 either way with them on; CPU unchanged at about 0.4 ms (the 14 sines and cosines a frame don't show). Measured with the render test in debug, back to back, four runs each, while other teams were building; the picture is the same (no pixel more than 2 levels of 255 apart, rounding at the dither's edges, with no pattern). The colour cycle only animates uniforms, so it costs the GPU nothing.

**On battery it runs at 20 fps at most while the ribbons are off, and at the battery's rate with them on** (`batteryRate`, set in `applySettings` as the switch moves; 2026-10-13). The pools' warp moves up to about 80 points, 160 device pixels (2x on a 14-inch MacBook Pro, 3024 × 1964), a second at Flow speed 2 (`time += … * 0.04 * flowSpeed` and the warp in the shader): 8 px a frame at 20 fps, but the pools are edgeless Gaussians at least 412 points wide, so a pixel's brightness changes by about 1.4% a frame or less. The ribbons are 9-point strands moving 50–80 points a second, 5–8 px a frame at 20, which a lower rate would show.

## Gotchas and shortcuts
- **Knobs are read by array index:** `Self.knobs[1]` (speed), `[9]` (previewTime), `[10]` (previewHour). Reordering the `knobs` array silently breaks them. Look the key up instead if you touch this. The cycle knob is its own `static let cycleMinutes`, like Galaxy's.
- Every knob gets a `u_<name>` uniform object, but only those the shader's source names are handed to it (not `speed`, `previewTime`, `previewHour` or `cycleMinutes`): 23 uniforms now, `u_pools` included, near SKShader's limit of about 30 (see CLAUDE.md).
- `ponytail:` the colour cycle is a straight RGB blend, so for part of the minute two very different palettes pass through a flatter middle. Checked Graphite→Sunset and Sunset→Aurora halfway through: dusky mauve and lavender, not muddy. Blend in a perceptual space if one ever looks dull.
- `speed` can't be a property name on an SKScene (it clashes with `SKNode.speed`), hence `flowSpeed`.
- Uniforms are only visible inside `main()`, so `ribbon()` takes width as a parameter.

## Dave's feedback and decisions
- He loved it as a "quiet default" but asked for bigger orbs that blend into each other more, with edges harder to see, plus a couple more complementary colours, keeping the vibe.
  - Painter-style `mix()` layering showed orb edges.
  - A weighted-average blend was tried and rejected: everything went muddy indigo.
  - Additive light at exposure 1.1 was too bright and washed out.
  - Settled on additive light at exposure 0.6, with violet and dusky coral added.
- For "next level", he picked three ideas: silk ribbons, film grain, and follow the day. He wanted them "easily configurable so we can tweak until it looks good", which is where the Settings window came from.
- He asked for a switch to turn the ribbons off (`gradient.ribbonsOn`).
- He asked for palettes plus a Dark/Light Mode look. Light Mode first came out too saturated; he got the softened washes.
- He asked for Random to slowly drift between the palettes after a set time he can change in Settings: `gradient.cycleMinutes`, default 8 minutes, with a 60 s fade.
- 2026-09-26 he made his own settings the defaults: Random, colours change every 5 minutes, flow speed 2, ribbons off, film grain 0 (the grain setting stays).
- 2026-11-16 he asked for the review of 2026-11-14's suggestions to be done for this one too, though it had marked it keep-as-is (the lineup judge's pick to live with all day), keeping it calm: nothing busier, brighter or faster than before. So: a new start and new paths on every load (his direction is "a new look on each load"), the ribbons skipped while they're off and the pools laid out in Swift, and Sunset's and Blush's gold and champagne pulled toward rose (his "colours in one family").
- 2026-11-16, after trying it: Sunset and Blush pulled toward rose, "new sunset color is good, keep it".
- 2026-12-04 he asked for "some more color profiles", "maybe some darker focused ones, think moonlight or dark gradients": Moonlight, Abyss, Garnet, Velvet and Forest (Palettes, above). He runs it pinned to Ocean at the standard Brightness and Pool size, which is where they were judged. That they join Random is my choice, his to undo.
- 2026-12-04, after trying them: "I like the new palettes overall but when I said dark I meant dont use any light colors, I see almost white in the moonlight one, lets tweak these and focus on darker palletes, use greys not whites, and darker ones. also add a midnight one that is different than moonlight"; then "dont pull it too far back tho from what you have, its really good, just dial it darker a bit". Done as 0.148.1 (A step darker, above): Moonlight's glow a grey, every glow down about a quarter, Nocturne added.

## Ideas / next steps
- Breathing: a slow brightness swell over about 60 s.
- Cursor parallax: layers shift slightly with the mouse (clicks still pass through). Optional, since Dave chose ambient-only early on.
- A warm dark palette (amber or gold on black) is missing because dim orange and gold fade to brown in this blend; it would need the glow's falloff kept red, or a shader that fades a pool's hue as well as its strength.
- Once Dave settles on slider values, read them with `defaults read com.dtanquary.atrium` and bake them in as the new defaults.
- **Tried and dropped (2026-11-16): keeping the pools from bunching or leaving together.** The review found that now and then the pools pile into one pale orb mid-screen (the brightest point over 0.45 luma, about 10% of moments in Midnight) or drift off together and leave a third of the screen near black (with each load's own paths, about 0.1 to 0.2% of moments, a few seconds an hour). With the centres in Swift, a numpy port of the shader (its float32 noise and the app's roll reproduced, checked against the app's renders of the same seeds) scored layouts over 21 hours each: reining the flock back towards the middle ends the dark thirds but piles the pools up more (orbs 10% → 15%, brighter); pushing near neighbours apart halves the orbs but spreads the light (5 to 8% less contrast in an ordinary frame, dimmer) and speeds pools up as they pass (the fastest moments 15 to 30% faster, or several times faster for a push that acts only on crowds of three or more); the best balance (rein past 0.25 from the middle, a soft push) took orbs to 6% and dark thirds to none for 5% less contrast and 17% faster peaks, and rendered in the app the orbs it was meant for were barely less pale and the dark thirds still dark. Not plainly better, and calmer is the brief, so it stays as it was. A fixed home for each pool came out flatter and brighter in the review's own try.

## Checking it
```sh
SNAPSHOT_SCENE="Flowing Gradient" SNAPSHOT_SECONDS=20 swift test
SNAPSHOT_DEFAULTS="gradient.palette=Sunset" SNAPSHOT_APPEARANCE=light SNAPSHOT_SCENE="Flowing Gradient" swift test
SNAPSHOT_DEFAULTS="gradient.previewTime=1,gradient.previewHour=18.7" SNAPSHOT_SCENE="Flowing Gradient" swift test   # golden hour
SNAPSHOT_DEFAULTS="gradient.ribbons=1,gradient.grain=1" SNAPSHOT_SCENE="Flowing Gradient" swift test                 # exaggerate to inspect
SNAPSHOT_DEFAULTS="gradient.palette=Random,gradient.cycleMinutes=1" SNAPSHOT_SECONDS=90 SNAPSHOT_SCENE="Flowing Gradient" swift test   # halfway through the first colour fade
```
Every load rolls its own start and paths: prefix `GRADIENT_SEED=7` to render the same arrangement twice, as for a before and after.
The README's pictures and the site's (retaken 2026-11-16, after each load's roll) pin the roll and the hour, with `swift test -c release -Xswiftc -enable-testing` at `SNAPSHOT_SECONDS=4`: `flowing-gradient.jpg` (the card and `preview-flowing-gradient.jpg`) is `GRADIENT_SEED=2 SNAPSHOT_APPEARANCE=dark SNAPSHOT_DEFAULTS="gradient.palette=Midnight,gradient.ribbonsOn=1,gradient.previewTime=1,gradient.previewHour=15"`, as the `PREVIEWS` line for the site's loop, the README's `flowing-gradient.webp` and the menu tile; `flowing-gradient-light.jpg` (cut to `preview-flowing-gradient-light.jpg`) is the same seed and hour with `SNAPSHOT_APPEARANCE=light SNAPSHOT_DEFAULTS="gradient.palette=Sunset,gradient.previewTime=1,gradient.previewHour=15"`, the ribbons off. The ribbons are on in the dark pictures because the README's loop has always shown them, though they're off as standard. Two of the dark palettes joined the README on 2026-12-09, by the same recipe in Dark Mode with the ribbons off: `flowing-gradient-nocturne.jpg` (`GRADIENT_SEED=2`, `gradient.palette=Nocturne,gradient.previewTime=1,gradient.previewHour=15`) and `flowing-gradient-moonlight.jpg` (`gradient.palette=Moonlight`, the rest the same).

`SNAPSHOT_DEFAULTS` can't store an empty string, but any name that isn't a palette counts as Random, hence `gradient.palette=Random`.
The flow uses the integrated `u_phase`, so `SNAPSHOT_SECONDS` works. The test location is the time-zone fallback, so sunset in previews is around 18:45 local time.
