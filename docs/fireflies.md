# Fireflies

A broad meadow by night: a real photo of a field running to a leafy treeline, relit under a moonless sky full of stars. Fog pools at the foot of the trees and lies in banks on the far field, drifting in slow wisps. Hundreds of fireflies fly slow paths over the field, each glowing every few seconds as a light seen through a lens: small and bright in a soft halo by the treeline, where it's focused, and a wider, fainter disc the nearer it flies. Females answer from the grass, and now and then a bat crosses the sky. Settings can change the fireflies' colour, the sky (an afterglow, blue hour, a moonlit night, or the real evening where you are) and whether they glow each in its own time or in waves.

- **Files:**
  - `Sources/Atrium/Fireflies.swift`
  - `Resources/fireflies-meadow.heic` and `Resources/fireflies-meadow-aux.png`, credited in `Resources/fireflies-credits.tsv`
  - `Resources/moon-colour.heic`, The Moon's own map, for the Moonlit sky's Moon
  - The helpers shared by the nature scenes are below `// MARK: - Shared by the nature scenes`: `frameTime`, `rgb`, `radialGlow` and `softDot`. Many scenes use `frameTime` and `rgb`, and the Fish Tank the other two, so keep their signatures.
- **Entry:** `@MainActor func fireflies(size:)`, which returns `final class Fireflies: SKScene, BatteryPaced`. Registry entry: icon `sparkle`, tint `.yellow`, `knobs: Fireflies.knobs`, `palettes: Fireflies.palette`, `batteryRate: 20`.
- **Kind:** SpriteKit. A sky shader, the photo drawn behind every firefly with a relighting and fog shader, a pool of light sprites sharing one shader (the fireflies and the females' answers), and two plain sprites, the Moon and the bat.

## Reference
Dave picked three images for the mood (2026-09-25):
1. A gouache painting of cream fireflies over grass under a navy sky.
2. A photo of fireflies at a green forest edge, with big bokeh discs up close.
3. Mauney's Nat Geo long exposure of a meadow full of firefly streaks under an afterglow sky.

A research agent measured all three and read up on real fireflies. Its notes are in the session scratchpad, `notes/science.md`. The headlines:
- **Real fireflies:** *Photinus pyralis* flashes about 0.5 s every 5.5 s at 25 °C, a lemon yellow of about 563 nm, flying about half a metre up.
- **Photos:** real photos put fireflies thickest just below the treeline, 0.1–0.3 of the height beneath it.
- **Long exposures:** the meadow between the fireflies is near-black green.

## How it works
1. **The photo.** "Field at dusk" by Tristan Ferne (CC BY 2.0), a young wheat field running to a continuous leafy treeline, shot at real dusk.
   - A research agent cut and baked it (its scripts were in a session's scratchpad, `meadow/`). The sky is cut out, and the daylight and colour cast are taken out, leaving roughly albedo at half scale: 4096×1461 with alpha.
   - The aux map holds log distance in red (Depth Anything V2 through Core ML; 0 nearest, 1 at 32 times as far) and open field in green.
   - The crop fills a 1512×982 screen exactly, with the photo's top edge at 0.549 of the height.
2. **The view is fitted to the photo.**
   - The lens (16 mm on a GF1) gives a focal length of 1.424 screen heights.
   - A ground plane fitted over the open field (`v = 0.3585 − 0.3387/D`, R² 0.987) gives the horizon, and with the eye 1.5 m up, 6.3 m per unit of the depth map's distance.
   - `project(x, y, d)` puts a point `d` metres away and `y` metres up at `horizon + focal·(y − eye)/d`. The bottom edge is about 6 m away, and the treeline's foot about 50 m.
   - **On a wider screen** the photo is scaled up to fill the width (`stretch` scales the view with it), and its top edge is raised by half the height it gains, to 0.2 of the screen at most (`top`). Scaled from its top edge alone, as it was until 2026-11-24, all the gain fell off the bottom: a 21:9 display lost the photo's bottom 36%, the near field, and showed grass in its bottom 19% under 55% of sky. Now it shows grass in the bottom 34% under 40% of sky. Every height in the scene comes through `onScreen`, which takes `top`.
3. **Sky** (`skySource`), from the lowest point it shows between the trees (`MeadowPhoto.sky`, 0.46 of the photo's height; the photo is opaque below 0.463) to the top. It draws whichever sky is in force, a `Look`: a handful of colours and weights the shaders take as uniforms (`u_sky`, `u_haze`, `u_light`, `u_mist`), so a pick in Settings shows at once and two skies can be blended.
   - One colour overhead easing to another at the treeline, a glow along the horizon (stronger to the right) under a paler band, and fog lightening it low down.
   - **Stars.** Fifteen or twenty at blue hour (`starField`, one to a 20 pt cell, 3.5% kept, at 0.3), thinning toward the trees and a little with the fog. Until 2026-11-24 they were drawn at 0.02: none stood out from the sky by more than 6 of 255 at the standard fog (14 pixels passed 8 at Fog 0), for a hash at every pixel of the sky. A sky dark enough to show them (Night, or the evening on its way there) adds faint dense ones, a second `starField`: only then, since each costs a hash a pixel, so the sky has two shaders and `dressSky` gives the sprite the one it needs.
   - **The skies** (`Look`, picked by `fireflies.sky`; Night unless one is picked):
     - **Blue hour,** as it always was until 2026-11-24: deep blue overhead, paler toward the treeline, the last faint warmth along it.
     - **Afterglow,** twenty minutes earlier: a warm band behind the trees under a paler, greener one, a lighter field, the first few stars high up.
     - **Night,** the standard, moonless: a near-black field and a sky full of stars, so the glows carry the picture.
     - **Moonlit:** the full Moon low over the trees at 0.7 of the width, the air glowing round it (`u_moon`), the mist and the field lit by it. The Moon is a plain sprite 26 pt across (about twice what the lens would draw, as a low Moon looks), its picture drawn once on the CPU, 128 px across, from The Moon's map (`moonDisc`: NASA's CGI Moon Kit, looked up as a globe seen from far off, warmed and dimmed toward its edge) and kept in `sharedTexture`.
     - **Follow the evening:** the sky for the real Sun's height where you are (`evening`, every ten seconds): Afterglow while the Sun is up and until it is 2° down, easing to Blue hour by 5° down, Blue hour to 8°, easing to Night by 14°. So all day it waits at Afterglow. The fireflies follow too, as real ones come out at sunset, are thickest half an hour on and thin into the night: 0.7 of the Fireflies setting's count under Afterglow, all of it at Blue hour, 0.8 at Night, never none. The Sun's height comes from the place Atrium already knows, or guesses from the time zone (`Location.shared.coordinate`), so this never asks for your location.
4. **Ground** (`groundSource`), drawn once, behind every firefly: flies fly over the photo's own ground (`lift`), so no grass is ever in front of one (see Gotchas, Depth slices). In it:
   - The albedo is lit by the sky's skylight (`u_light`; a dim blue at blue hour, `(0.03, 0.036, 0.042)`), with a 15% Purkinje shift toward blue-grey.
   - **Fog** is clear close by and thickens with the square of the log distance: `1 − exp(−fog·((0.1 + 2.2·far²)·wisps·low + bank))`.
     - `low` thins it up the trees (down 85% by 70% of their height), so mist pools at their foot while the crowns stay a dark silhouette.
     - `wisps` is warped noise drifting slowly across on `u_now`.
     - `bank` is mist lying on the far field: 0.7 at most, pooling toward the foot of the trees by height on screen (from 0.3 of the trees' height below their foot, about 25 m out, to full at it), its edge ragged with the wisps, in broad banks that come and go with the wisps' own slow swell (`0.55 + 0.9·swell`, the noise that warps them, so it costs nothing more). Until 2026-11-24 fog went by distance alone, and the depth map's distance jumps where the field meets the trees: the wheat stayed crisp to its far edge and stopped at a line, with smooth fog behind it like a backdrop. Held to the open field by the aux map's green, the bank drew a hard-edged patch where the field runs behind the bushes on the right, so it goes by height alone. `clearness(d)` dims the fireflies by the same bank, without its wisps.
     - The fog's colour is the sky's (`u_mist`; `(0.04, 0.05, 0.07)` at blue hour), in linear light.
   - **Wind:** the photo is sampled a little to the side, only on the open field (the aux map's green; never the trees), by `wind·(1 − far)²`: most up close, nothing in the distance.
     - Broad gusts (`noise`, drifting across at 0.06 photo widths a second, about 1.3 m/s at 20 m) set how far the grass leans.
     - Each patch also rustles at its own phase (`sin(1.6 t + noise)`).
     - At `fireflies.wind` 0.5, it leans about ±0.75 pt typically and 2.5 pt at most. The leaning stalks brighten by up to 6% where a gust passes.
   - **Light from the fireflies:** up to eight glowing flies within 14 m light the grass round them (`u_lamps0`, `u_lamps1`, two 4×4 matrices, a fly to a column), in the field's colour (`u_tint`).
     - Each lights a pool half a metre round and a third as tall on screen (blades stand up), centred on the fly if it's in the grass and on the grass tops (0.3 m) under it if it's above them. It's the fly's colour times the photo's albedo, 0.15 at its middle at the height of a full glow (about a skylight and a half on the grass at blue hour; +15 to +25 of 255 on the near field), easing out to nothing at its edge (`(1 − r²)³`), and it falls with the fly's height (`1/(1 + 4y²)`) and with how bright that fly gets.
     - A fly takes a light only as its glow starts (under a tenth of the way up) and keeps it to the end, so none pops in or out (`grassLightNeverPops` checks it at 15 fps). Only flies under 0.7 m whose pool lands on screen take one; the ones nearer than about 6 m fly below the bottom edge. At standard density most of the low near glows get one; at 2× some don't.
     - Only the grass nearer than 28 m runs it (`far < 0.43`), well past where a pool reaches.
5. **Fireflies** (`Fly`, `spawn`, `rest`, `dress`, `flySource`).
   - There's a pool of 800 sprites. `fireflies.density` × 400 of them are active. One glowing as the setting falls finishes its glow (until 2026-11-24 it was cut off).
   - **Where they are:**
     - Most are spread evenly over the meadow's area, 3–50 m out, so there are many more far off than near, crowding toward the treeline as in photos of real fields. A third are spread evenly by distance instead, to fill the middle of the field.
     - The field is patchy, as a real one is thick by a hedge or a damp hollow and thin beside it: busy and quiet patches about ten metres across (`patches`, a product of two sines placed afresh for each scene). A place is tried up to four times and kept with a chance of 0.3 in the quietest spot to 1 in the busiest.
     - They fly 0.15–1.75 m up, weighted low. Of those past 28 m, one in four flies higher, to 3.75 m by the treeline (`1.5 + 0.045·d`), up against the trees and never over the sky: that slope keeps them under its lowest point with the lift below.
     - Up from the photo's own ground, not the plane's: far off to the right the field rises above the plane (by up to 24 pt on screen at 30 m), and there each is lifted by the difference (`lift`). It's read once from the aux map, drawn down to 64 columns at build: up each column from the bottom to the first row as far as the fly. Trees count as farther than any fly, so none is lifted over them; where the ground is lower than the plane (the left), nothing changes. A near fly rises a little too (up to 32 pt at 8 m in the middle, 47 pt at 9 m by the right edge), where the map puts the near field a little higher than the plane. One nearer than the photo's bottom edge (about 6 m) isn't lifted at all: there's no ground of the photo's own on screen under it, and without that guard every fly at 3–5 m was raised onto the bottom row, by up to 348 pt, bringing the biggest lights into the lower screen.
     - They drift at 0.02–0.05 m/s, turning up to 0.8 rad between glows, and hover as they glow, 1.2 cm each way at each one's own pace. Once one drifts out of view or past the treeline, it's put somewhere new.
   - **Glowing:**
     - Each has a period of 6–10 s, with ±15% jitter each time, a glow of its own length, 2.2–3.8 s, and its own brightness, most at full and some down to half (`1 − 0.5u²`). Until 2026-11-24 every glow was 3 s at full brightness.
     - A glow eases in over the first 35%, then out from 55%. That's a slow pulse, much slower than a real *Photinus* flash (about 0.5 s), by Dave's choice.
     - It rises 0.03 m over the glow. Between glows it's hidden.
     - **Each starts somewhere in its own cycle,** some part-way through a glow, so the field is as full on the first frame as it ever is (`firefliesAreOutFromTheFirstFrame`). Until 2026-11-24 every first glow began 0 to 10 s after the scene was built: each time the wallpaper came up (a pick from the menu, Shuffle, a relaunch, its Settings page opening) the field had no fireflies for a second, then filled over three.
     - `fireflies.speed` scales the scene's own clock, so drift, glows and gaps all speed up or slow down together.
   - **In waves** (`fireflies.rhythm`, `ring`): every nine seconds a ring of glows sets out from a spot of its own somewhere in the field and spreads at 2.5 m/s, after the fireflies that flash together (*Photinus carolinus*). Two fireflies in three wait for the next ring to reach them (to within 0.4 s); one in three keeps its own clock. A ring is a quarter of a minute crossing, so two are always on their way, and with the third on their own clocks the field swells and thins and is never empty: at the standard count, between 77 and 192 glow at once (115 to 186 each on its own), and at the lowest count never fewer than 11 (`firefliesInWavesNeverLeaveTheFieldEmpty`). The review's first try, every firefly on the ring and one ring at a time at 4 m/s, left the field all but dark for two seconds in nine.
   - **Females answer from the grass** (`answer`): in *Photinus* the female sits on a stem and flashes once, about two seconds after a male who flashed over her. For two in five of the glows under 0.8 m and within 30 m, a smaller, dimmer light (0.6 of full, 1.4 s) comes on on the grass tops within half a metre of him, as his starts to fade (0.62 of the way through his glow). They share a pool of 40 sprites, never all in use (`aFemaleAnswersFromTheGrass`).
   - **The light** (`dress`, `flySource`): every firefly is a point of light seen through a lens focused far down the field (`focus`, 35 m), screened onto the picture (`.screen`), so it is light and not paint: two that overlap are brighter.
     - **In focus** it is a round orb, paler toward its middle, in a soft halo of its own colour out to 3.4 radii. Its radius is `focal·0.045/d` with a log-normal spread of σ about 0.3, from 1 to 9 pt: 9 pt at 7 m, about 1.5 pt by the treeline.
     - **Out of focus** it spreads into a disc: the lens adds `focal·0.05·|1/d − 1/35|` to its radius (in quadrature), 18 pt at most (`widest`): 10 pt at 6 m and 5 pt at 10 m on a 14-inch MacBook Pro, and under a point from 30 m back. `k`, the share of its radius that is spread, takes it from the orb to an even disc with a crisper edge, a touch brighter at its rim (22% at most), as a lens draws a point of light it isn't focused on; its halo draws in. It dims with its area, but not all the way (a disc of four times the area keeps 55% of its brightness, where a lens would leave 25%), so the near ones stay lights and not ghosts. So the far field is small sharp lights, the middle softens, and the near ones are bokeh discs up to 40 pt across.
     - Deep in the mist the halo blooms, as light does in fog: by how much of the fly's light the fog takes (`1 − a_fly.w`), from none at 8% to all of it at 45%, its reach grows to 6.8 radii and its weight nearly doubles (`dress` grows the sprite to match). At Fog 0 nothing blooms.
     - `a_fly` carries the radius in focus, the sprite's half-width, the lens's spread, and how much light gets through the fog (`clearness(d)`, the same curve as the ground's). The node's alpha fades it through `v_color_mix.a`.
     - **Colour** (`fireflies.color`, `u_tint`): Cream, as it always was (#fef09c); Lemon green, what the common eastern firefly, *Photinus pyralis*, really is (about 563 nm); Green, *Photuris*; Amber, the warm end of the family; and Blue ghost, *Phausis reticulata*, whose glow looks blue-white to eyes used to the dark. Random takes one for each scene built. The orbs, their halos and their light on the grass all take it.
     - Until 2026-11-24 an orb was one flat cream with an outline that wobbled by 16% of its radius, one near one in five sat in a grey-teal patch with a ragged edge and a blocky grain (both left from the painted look), and a quarter of the near ones were out of focus by a roll, as faint cream discs. Dave chose the review's orb C (round, paler at the middle, a halo of its own light) and asked for "almost a bokeh kind of look", which the lens gives by distance.
6. **A bat** (`flyBat`, `fireflies.bats`): every three to six minutes (the first 40 to 100 s in), a bat 14 pt across crosses the sky from one side to the other in five to eight seconds, jinking as it goes, its wings beating five times a second (the sprite, painted wings spread, flipped top to bottom and back). It flies between a quarter and four fifths of the way up the sky, behind the trees where it dips, in front of the Moon.

## Time and appearance
Time is accumulated from `frameTime` in `update(_:)`, so it pauses with the view. It is Night unless Settings picks another sky, by Dave's choice on 2026-11-24, so that it looks its best to someone trying it at any hour (until then it was always blue hour, his choice of 2026-09-25). There is no Light Mode look. Only the sky that follows the evening reads the real clock (`fireflies.sun`, the Sun's height in degrees, stands in for it in tests and pictures): through the day it waits at Afterglow. The layout of the fireflies is random on each load, unless `fireflies.seed` (a test-only key, any whole number but 0) pins it, with every glow and turn after.

## Settings
- `fireflies.color` (Color, swatches; standard Cream): Cream, Lemon green, Green, Amber, Blue ghost, or Random, one for each scene built. A pick rebuilds the scene, as every palette does.
- `fireflies.density` (Fireflies, 0.25–2×, standard 1): how many are active. It's live.
- `fireflies.fog` (Fog, 0–1, standard 0.5): live for the ground and sky, and for each firefly from its next glow.
- `fireflies.speed` (Speed, 0.25–2×, standard 1): how fast they drift, glow and fade. It scales the scene's clock and is live.
- `fireflies.wind` (Wind, 0–1, standard 0.5): how much the grass sways. Live. 0 holds it still.
- `fireflies.sky` (Sky; Afterglow, Blue hour, Night, Moonlit, Follow the evening, stored 0 to 4; standard Night): live, at once.
- `fireflies.rhythm` (Rhythm; Each its own, In waves; standard Each its own): live, each firefly from its next glow.
- `fireflies.bats` (A bat now and then, a switch; standard on).

Not added, though the review weighed them: sliders for a glow's length (Speed covers it, and Dave chose slow), the orbs' size, or the light on the grass.

## Tuning constants
- **Photo placement and view:** in `MeadowPhoto`; a wider screen's raise in `Fireflies.top`.
- **Skies:** the four `Look`s, each a sky matrix (the colour overhead with the stars' weight, the colour at the treeline with the dense stars', the horizon's glow with how fast it fades upward, the paler band with how much weaker the glow is at the left), the fog's colour on the sky with the height the stars start at, the skylight with the Moon's weight, and the fog's colour on the ground with how many fireflies are out when the sky follows the evening.
- **Fog:** a curve of `0.1 + 2.2·far²` with 85% thinning up the trees, and a bank of 0.7 on the far field from 0.3 of the trees' height below their foot.
- **Fireflies:** drift 0.02–0.05 m/s; a glow 2.2–3.8 s long at 0.5–1 of full brightness, a 6–10 s period and a 0.03 m rise; a third spread by distance, the rest by area; patches of `0.3 + 0.7·(0.5 + 0.5·sin(0.31x)·sin(0.23d))`; a quarter of those past 28 m up to `1.5 + 0.045·d` m.
- **The lens:** `focus` 35 m, `lens` 0.05, `widest` 18 pt; a 4.5 cm glow; a spread disc keeps `0.4 + 0.6·(r/R)²` of its brightness.
- **Their light on the grass:** 0.15 of the albedo at the middle of a pool 0.5 m round, eight at a time, flies within 14 m and under 0.7 m.
- **Waves:** a ring every 9 s at 2.5 m/s, from a spot within 16 m of the middle and 10–42 m out; two in three join.
- **Answers:** two in five of the glows under 0.8 m within 30 m; 1.4 s at 0.6, a 2.8 cm glow.
- **The bat:** every 180–360 s, 5–8 s across, 14 pt.

## Performance
CPU 0.50 ms and GPU 0.37 ms per frame at blue hour (3024 × 1964, seed 2, an optimised build, the fastest 30 frames of 120, while other sessions' tests ran, 2026-11-24): the same as before that day's changes, measured the same way (0.50 and 0.37). Night is 0.40 ms of GPU (its second layer of stars), Moonlit 0.42, twice the fireflies 0.38 (CPU 0.55), and a 5K display (5120 × 2880) 0.94. It was 0.41 and 0.37 in a release build on 2026-11-15, and 0.54 and 0.52 on 2026-09-26.
- **CPU:** a loop over 800 flies that only touches the ones glowing, about 150, and hands their lights on the grass to two uniforms. A few a frame get new attributes as they finish a glow, and their lift from a 64-column table of the depth map, drawn once at build. With the ground and every firefly taken out, 0.40 ms is still there (the sky alone): the scene's own work is under 0.1 ms.
- **GPU,** part by part, each measured by drawing the scene without it (2026-11-24, before that day's changes; differences under 0.01 ms are within the noise):
  - the ground, once over the photo's rect, 0.25 ms: the wind's two noise fields 0.09, the wisps' two 0.07, the photo's reads and blending 0.06, the dither 0.014, gamma in and out 0.005, the light on the grass 0.003
  - the sky, from 0.46 of the height up, 0.05 ms, of which the stars are 0.03
  - the fireflies 0.03 ms
  - about 0.05 ms that is there whatever is drawn

  Drawing the ground once instead of in five slices (each over the whole photo, four of them only to skip a pixel, and the nearest, 0–5 m, empty: the photo's bottom edge is about 6 m away), and starting the sky at the treeline's lowest point instead of the screen's bottom, took the GPU from 0.52 to 0.38 ms (0.55 to 0.40 at twice the fireflies; debug build, the fastest of six runs each, back to back, under load, 2026-11-15).
- **Memory:** the photo is 4096×1461 RGBA, about 24 MB decoded, shared by every copy of the scene and let go with the last one showing it (`sharedTexture`). The Moon's picture is 128 × 128, made from a 512 px thumbnail of The Moon's map.

**On mains power it holds to 30 fps** (`mainsRate`, through `BatteryPaced`, as Etching does; 2026-11-24): there is little left to win inside a frame, so the saving is in how many are drawn. The fastest thing on screen is the nearest firefly, 3 m off, drifting 0.05 m/s: 47 device pixels a second on a 14-inch MacBook Pro (3024 × 1964), 0.8 px a frame at 60 fps and 1.6 at 30, under the 2 px the project counts as showing (`Sources/CLAUDE.md`), and those are discs 40 pt across. A typical one 10 m off moves under half a pixel a frame at 30. So on a 60 Hz display it draws half the frames it did, and a quarter with 120 picked. Over Speed 1.25× the nearest pass 2 px and it lets go (`ceiling`), and for the seconds a bat crosses, the one quick thing in the picture, it asks for every frame. On a 5K display the very nearest reach 2.6 px a frame at 30, the step the MacBook has always shown on battery. **Not measured:** the energy it saves, which needs the live-cost test (it takes over the desktop).

**On battery it runs at 20 fps at most** (`batteryRate` in Scenes.swift; 2026-10-13). The nearest flies step 2.5 px a frame at 20 fps, and they are large soft discs, which hide a step. The glows last 2.2 s or more and the stars twinkle at 0.64 Hz at most. At Speed 2× the nearest step 5 px.

**Left alone:** the four noise fields are 45% of the frame. The wind's only matter on the open field up close, and the wisps' only where the fog is thick, so a test for each pixel could skip them elsewhere. Not tried: a branch doesn't always save what is inside it (Etching's glow, `Sources/CLAUDE.md`), and the most it could give back is about 0.1 ms. Worth a try only if a large display makes the cost matter.

## Gotchas and shortcuts
- **Fading:** orbs fade with node alpha, which a SpriteKit custom shader gets as `v_color_mix.a`.
- **Metal naming:** `half` is a reserved word in Metal, so don't name a shader variable that.
- **Depth slices:** the ground was drawn in five slices by distance, each at z `100 − its middle distance`, so fireflies would pass behind nearer grass. A slice can only hide a whole band at once, so all it ever did was cut orbs along its edge, a ruler-straight line: a low fly in the far half of its own slice was cut along that slice's far edge. Each slice was moved to its far edge first, then (with `lift`, below) found to hide nothing, and drawn as one layer behind every fly.
- **Flat ground plane:** the plane underestimates the far end of the field, which rises to the right. Flies there were placed inside the rising ground, behind the 16–28 m slice, and cut in half along its edge; `lift` puts them back on the photo's ground. Rendering seeds 1–6 with every slice behind every fly and comparing, the grass hid 1,150–6,500 pixels of fireflies a frame before, all of it cuts, and none after; at Fog 1 a bloomed glow (below) still met a slice's edge, until the slices went.
- **Wheat, not grass:** the photo's field is young wheat. At blue hour it reads as a meadow.

## Dave's feedback and decisions
- **The first version** was a flat vector forest (violet fog, cut-out pines, about 15 fireflies lit at a time), built in the "build out all of those ideas" batch.
- **2026-09-25:** Dave asked for a high-fidelity pass after his three references. He chose to compare a photoreal look with a painterly one, a meadow and treeline, live flashes, and always blue hour.
- **The painted look came first** (0.15.0), with its colours, sizes and layout measured from the painting.
  - "It looks too cartoony and the fireflies are moving too fast": the flight slowed, and the paint was softened.
  - Rebuilt to the measured painting (torn dry-brush bursts, spatter, stains, clumped grass, canvas speckle): "made them look worse, like paint splatters." The splatter went and the soft glowing orbs came back (0.16.2).
- **2026-09-26:** "I don't want it to look like an art painting, I want it to look like a realistic foggy meadow with a treeline", then "forget the painting look", and "the firefly orbs you have now look very nice, use them in a more broad meadow, more real scene."
  - So the painted sky, grass and canvas went, and so did the planned Photo/Painted comparison. The orbs stayed exactly as they were, now in the relit photo meadow with fog (0.17.0).
  - A photographic firefly model (points in focus, energy-conserving bokeh discs up close, a saturating tone map) was built and rendered, but not shipped, since Dave liked the orbs.
- **2026-09-26, first look at the meadow:** "it looks great except 2 things: most of the fireflies are right up next to the camera, they don't look spread out; they are all still moving and fading in and out too fast." Then: "add the firefly speed to a settings slider."
  - The painting-sized orbs were all about the same size, so they read as near. They now scale with distance, and most are spread over the meadow's area.
  - The flash went from 1.4 s with snappy fades to a 3 s pulse, the period from 4.5–6.5 s to 6–10 s, and the drift slowed by a factor of three.
  - Speed is a knob that scales the scene's clock (0.17.1).
- **2026-09-26:** "Fireflies is near perfect now, we just need to find a way to have a super subtle sway animation for the grass as if there is a very slight wind." The field sways in slow gusts, with a Wind setting (0.18.2).
  - The standard is 0.5: at 0.3 the typical lean was half a point, which read as still.
  - The sway runs on `u_now`, which moves with `SNAPSHOT_SECONDS`, so two renders a few seconds apart show it. It was first measured by pinning the time at two values in a scratch copy: the near field changes, and the trees and far field don't.
- **Photo choice:** a research agent shortlisted ten licensed meadow photos and baked four: Field at dusk, Herbst (Thomas Heins, CC BY 4.0), Indian Hollow and Pewley Downs. Field at dusk won for its real dusk light, continuous treeline and grass texture up close. Herbst, a flatter and broader meadow with mist already at the trees' foot, is the runner-up. Its bake is in the scratchpad, `meadow/ship/`.
  - Also tried: a real fog photo, "Desenka meadow 2016 G3" by George Chernilevsky (public domain), baked with its mist kept in. In the scene, at blue-hour brightness, the mist all but vanished. Its trees are near and tall at 50 mm, which leaves the meadow a thin dark strip, the opposite of broad. Shader fog over the wider field reads better.

- **The review of 2026-11-14** (team verdict "improve", 7/10: close to done; what was left was tying the lights into the meadow), carried out 2026-11-15:
  - **Light on the grass under near flashes,** the doc's own idea: the orbs sat on the picture, the grass under a near one exactly as dark as beside it. Now the low near ones light the blades round them. A pool on the ground under the fly, lit by its true distance through the depth map, was tried first: the map's ripples made thin wavy strips, so it's a soft pool on screen. At the review's +8 to +10 of 255 it couldn't be seen at 100%; at 0.15 (+15 to +25) it reads as light on the blades and still calm.

  - **The out-of-focus firefly is a firefly** (it was a grey-teal stain with a ragged edge and blocky grain, left over from the painted look: "a smudge on the lens"). Now a faint cream disc, brighter at its rim. Only the halo alone changed; every orb, and the halo round an orb, is the same to the byte. The review asked whether the grey one was part of the orbs Dave likes: that's for him to choose, from the two side by side.
  - **No more orbs cut in half** by a straight edge: each slice now sits at its far edge, and flies are lifted over the photo's own ground where it rises above the plane. The review offered either softening the slices' edges or the lift; the lift alone left the cut along a fly's own slice, so it took both. With them the grass hides no firefly at all (see Gotchas).
  - **Lights in the mist bloom:** inside the fog band the far ones were crisp 2–4 px discs while the trees behind them were blurred by the same fog. Now their glow spreads in it. The review asked to check with Dave since it's the orb shader: the orbs themselves, and every glow outside the mist, are as they were (Fog 0 renders the same to the byte).
  - **The sky and the ground draw only what shows,** a saving: the sky starts at the treeline's lowest point, not the screen's bottom, and the ground is one layer, not five slices that each covered the whole photo. The review suggested cropping each slice to its rows; once the slices hid no fly they had nothing left to do. GPU 0.52 → 0.38 ms. The picture is the same: the sky's dither moved by up to 2 of 255, the ground is the same to the byte at the standard settings, and at Fog 1 a straight cut through one bloomed glow went.

- **The review of 2026-11-24** (one session, with mock-ups from a scratch copy of the scene; its page listed nine changes, some smaller things and five ideas). Dave: "implement all of your fixes, ideas, options, etc, C for orbs, almost make a bokeh kind of look". Built the same day:
  - **The meadow starts full:** it had no fireflies for the first second each time it came up, and filled over three (0 lit pixels at 0.2 s, 2,022 at 1 s, about 6,400 from 2 s on).
  - **Wide screens keep the near meadow** (How it works, 2).
  - **The first stars can be seen** (3).
  - **Orb C, almost bokeh:** every light through a lens, in place of the flat orb, the grey patch and the roll for out of focus (5, The light). How wide and how faint the near and middle ones are is for Dave to judge on the desktop: `focus`, `lens`, `widest` and the 0.6 in `flySource` are the numbers to turn (he turned the first two down the same evening, below).
  - **Mist on the far field** (4, Fog). The mock-up's weight was 1.2, which read like Fog 0.7 at the standard setting; it shipped at 0.7. Dave hasn't picked a weight.
  - **No two glow alike,** and a glow finishes when the count falls (5, Glowing).
  - **A patchy field, lights up against the trees, a hover, and females answering** (5).
  - **Color, Sky and Rhythm,** three new settings, and **a bat** with its switch (3, 5, 6). The review had parked following the real evening, since Dave chose always blue hour on 2026-09-25: it was built as one pick of Sky, with Blue hour still the standard. It warned that a bat could distract: it is rare, small, and can be switched off.
  - **30 fps on mains power** (Performance), the review's one saving. Its energy isn't measured, and Dave hasn't yet looked at it at 30.
  - Weighed and left: skipping the noise fields pixel by pixel (Performance), and sliders for the glow's length, the orbs' size and the light on the grass.
- **2026-11-24, having tried it that evening** (0.136.1):
  - "the 'follow the night' setting is the best lets make that default for the sky", and Follow the evening was the standard for an hour. Then: "actually lets default it to 'night' so that if brand new users try it during the day it looks its best". By day the sky that follows the evening waits at Afterglow, the palest of the four. So **Night is the standard**, and the wallpaper's line in Settings says night, not blue hour.
  - "the fireflies 'closer' to the camera seem a bit too large by default": the lens's spread went from 0.075 to 0.05 and is held to 18 pt (`widest`). The nearest are now 40 pt across at most, where they were 66, and one 6 m off is 26 pt, where it was 34.

## Ideas / next steps
- **Bursts,** as *Photinus carolinus* really flashes: 4–8 flashes 0.5 s apart, then 6–9 s dark. In waves has the relay but each firefly still glows once, slowly, by Dave's taste for slow glows.
- **The Moon's real phase and place,** for the Moonlit sky and the one that follows the evening (`SkyMath` has both): now it is always full, always in one spot.
- **A second meadow:** Herbst, the runner-up photo (Dave's feedback, Photo choice).
- **Measure the 30 fps saving** with the live-cost test, when Dave is away from the Mac.

## Checking it
`SNAPSHOT_SCENE="Fireflies" SNAPSHOT_SECONDS=8 SNAPSHOT_DIR=/tmp/ff ./test.sh --filter everySceneRenders`, and `SNAPSHOT_SCENE="Fireflies" ./test.sh Fireflies` for its tests with it. Motion runs through `update(_:)`, so `SNAPSHOT_SECONDS` advances flights and glows. The fog wisps and the grass's sway run on `u_now`, which moves with it too. The rustle's time wraps hourly: each patch keeps its own rhythm, so the jump can't be seen. In `SNAPSHOT_DEFAULTS`: `fireflies.fog=1` shows thick fog, `fireflies.seed=2` the same field every time, for before and after pictures, `fireflies.color=Green` a colour (by its name), `fireflies.sky=2` a sky (0 Afterglow, 1 Blue hour, 2 Night, 3 Moonlit, 4 following the evening, with `fireflies.sun=-11` for the Sun's height in degrees), and `fireflies.rhythm=1` the waves. The first bat is 40 s or more in: the test `aBatCrossesTheSky` sends one at once (`scene.bat.out`).

The pictures (retaken 2026-11-24, after that day's changes, on Dave's word to fix the stale ones): all are seed 2, 10 s in, each `SNAPSHOT_SCENE="Fireflies" SNAPSHOT_SECONDS=10 SNAPSHOT_DEFAULTS="…" ./test.sh -c release -Xswiftc -enable-testing --filter everySceneRenders`.
- `fireflies.jpg`, the hero (the site's card and the Settings picture, `preview-fireflies.jpg`, are cut from it): `fireflies.seed=2`, so Night, the standard sky.
- `fireflies-afterglow.jpg`, `fireflies-blue-hour.jpg` and `fireflies-moonlit.jpg`, for the README's table: the same with `fireflies.sky=0`, `1` and `3`.
- The 12 s loop, the README's `fireflies.webp` (a keyframe every frame, `-kmin 0 -kmax 1`) and the menu's tile and loop are `site/media.sh preview-fireflies card-fireflies`, from 8 s into the same field: the loop's first frame is 2 s on, where the hero is taken.
