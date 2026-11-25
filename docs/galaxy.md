# Galaxy

A spiral galaxy turning slowly in deep space. Every load rolls a new one after a real galaxy (Whirlpool, Pinwheel, Andromeda, the Milky Way, NGC 1300 or Triangulum), with its own tilt, orientation, direction of spin and star field. Its arms are made of blue star clouds on a bright, smooth disc, with translucent reddish-brown dust lanes, feathers and filaments, and chains of pink H II regions along their inner edges, around a cream bulge. The colours were sampled from ESA/Hubble and ESO photos. The disc's own stars sparkle as it turns. Left running, it dissolves into a freshly rolled galaxy every 10 minutes. Built as Nebula's companion, to the same bar.

- **Files:** `Sources/Atrium/Galaxy.swift` holds the knobs, the `kinds` table, the cycling, the shader source and its noise (`GalaxyNoise`). `hash42` and `brightStar` come from `shaderCommon` in Shaders.swift. `brightStar` moved there from Nebula so both scenes share it.
- **Entry:** `galaxy(size:)` returns `final class Galaxy: SKScene`. Its registry entry in Scenes.swift sits after Nebula and has:
  - icon `hurricane`, tint `.indigo`
  - `knobs: Galaxy.knobs`
  - palettes `PaletteChoice(key: "galaxy.kind", ...)`, whose swatches are bulge, knots and young stars. The standard is "", meaning Random.
- **Kind:** a full-screen SKShader in a subclass with live uniforms, fully procedural, with no image files (its one texture is 257 × 257 random values, made at launch: see Noise, under Performance). Only the knobs the shader reads become uniforms (not Rotation or the cycle's minutes), to stay clear of Metal's limit of about 30.

## How it works
Everything is maths per pixel, per frame, in four coordinate frames:
1. **Screen to disc:** `c` is the pixel relative to the galaxy centre, in galaxy radii (`u_radius` screen heights). `e` turns it by the position angle `u_pa`, so the major axis runs along x. `d = (e.x, e.y·u_spin / u_tilt)` undoes the tilt (`u_tilt` is cos i) to land in the disc's own plane. `u_spin = -1` mirrors the disc, which turns it clockwise with its arms still trailing.
2. **Turning:** `g = turn(d, -u_phase)`. The whole pattern stands still in `g`, so turning the galaxy is just advancing `u_phase`. Everything that belongs to the galaxy is sampled in `g` or `q`, so it all turns together, including the resolved stars and knots.
3. **Swirled space:** `q = turn(g, lr / tan(pitch))`, where `lr = ln(r / r0)`. Turning each radius by its log winds straight rays into logarithmic spirals, so in `q` the arms are just rays at `m·atan(q) = 0`. Noise sampled in `q` gets sheared along the arms by about 1/tan(pitch), which gives the streaks, feathers and lanes for free. `r0` is where the arms start: the bar's ends, or 1.6× the bulge. Inside 0.35·r0 the winding stops, so the centre doesn't alias. Dust noise uses `qn`, the same swirl wound no tighter than a 45° pitch, so its texture is stretched no more than about 2:1, as in the photos. The true pitch stretched it 8:1 at M51's 19° and 47:1 at M31's 8°, which read as brushed streaks and closed Andromeda's dust into rings.
4. **Arms:** `ph = m·atan(q) + warp`, where `warp` is fbm in `q` scaled by the kind's raggedness. There are three profiles off the same phase, placed the way material streams through a density wave:
   - `crest = pow(½ + ½cos ph, 4 - 2·ragged)` is the arm
   - `lane`, just upstream (ph + 0.45, wobbled by the dust noise), is where gas piles up into dust on the arm's inner edge
   - `hii`, at ph + 0.2, is where new stars light hydrogen pink, right beside the dust, as in the photos
   - `young`, just downstream (ph − 0.35), is where the young blue stars run

   Each arm gets its own strength, `armAmp` from 0.6 to 1 (hashed from the arm's index), so the pattern is lopsided like real ones. Every other arm is scaled by the kind's `minor` strength, which gives the Milky Way two major arms off the bar's ends and two minor ones between. Ragged kinds multiply `crest` by a noise mask, so their arms break up. Flocculent kinds go further (weighted by `ragged²`, and skipped below 0.1 to save the cost): noise in swirled space is already sheared into spiral streaks, so its peaks make a patchwork of short arm segments, as in M33, and the young stars and H II regions follow the patches.
5. **Light, from a bright disc the arms brighten.** In Hubble images the space between the arms isn't dark: the whole disc is a smooth glow, cream toward the middle and blue-grey outward. The arms are only two to three times brighter than the disc around them. Drawing arms on a dark disc is what made the first version look crisp and CG.
   - disc: `exp(-rt/0.4)`, fading out between 0.85 and 1.4 with no edge, since the photo drops off faster from about three quarters of the way out. `rt` gives the disc a thickness of 0.15, so steep tilts fade to a soft ellipse instead of a sharp one, and it's also what the branch at 1.4 tests: past it the disc, and everything it gates, is zero.
   - arm: `crest·inArms·(0.75 + 0.45·clump)`, coming up from 0.45 of that to all of it over the first 0.3 of a radius past `r0`. `inArms` fades the arms in past `r0`. `clump` is two octaves of noise in unswirled `g`, so the arms read as star clouds rather than brush strokes. (Until 2026-11-25 it was `0.5 + 0.9·clump` at full light from `r0`: beside M51 at full size the mottle read as cotton wool, and the arms left the bulge as two white commas, where the photo's inner arms are drawn by their dust.)
   - texture: photos have fine texture everywhere, about ±25% at 1–10 px, and a smooth disc reads as airbrushed. So `tex = 0.7 + 0.6·(0.45·lumps + 0.35·noise(g·110) + 0.2·noise(g·260))` (octaves turned apart) multiplies the disc and arm light.
   - light: `tint·disc·(level·tex + gain·arm·tex)·√los`, with `level` 0.84 and `gain` 3.5 for most kinds (the arm weight went from 2.1 to 2.5 when texture came in, since it lowers the arm contrast, then to 3.5 with the stronger stretch). `level` is the smooth disc between the arms: it eases from 0.84 at the centre to the kind's own disc level (`u_arms.w`) by r = 0.45, and `gain = 3.5 + (0.84 − disc level)·1.33`, so a darker disc doesn't dim the arms' crests (see Pinwheel under Kinds). `tint` shades from bulge cream to disc white outward, and toward the young-star blue in the arms and the outskirts (`0.6·smoothstep(0.4, 1.1, r)`, which gives the photo's teal-grey at 0.7–0.8 of the radius). `los = min(1/cos i, 4.5)` is the path through the disc, so tilted discs look brighter.
   - bar: `exp(-(x/L)⁴ - (y/0.2L)²)` in `g`, so it's flat-ended and turns with the disc
   - young stars: `young·inArms·clump·disc`
6. **Dust:** `fbmRidge(qn)` gives fbm `dt` and a ridged multifractal from the same five noise samples. There are four parts:
   - `lane`: narrow (exponent 14), on the arm's inner edge, broken where `lumps + dt` is low, and thicker and thinner along its length (`mix(0.45, 1, …noise(qn·40))`). Breaking it outright left chunky dashes, and flakes on Andromeda.
   - `core`: narrow dark cores inside the lane, 3–8 px wide, set by distance across the arm in the disc (`perp`) rather than by phase, widened 2.5× on steep tilts, and broken along the lane by the same `along` noise. The wide band is lighter (×0.7) and the cores ×0.8. Unbroken or at full strength (×1.3) they read as ink cracks or claw marks. This was one of the research suggestions Dave took on trial; revert its own commit if it's not liked.
   - `feather`: 18 spurs leaving the arms at a pitch 35° steeper, about half of them kept, only on the upstream side of each arm
   - `web`: the ridges, thin connected filaments everywhere down to the nucleus, stronger on the arms (threshold 0.25, since the 45° swirl thins them)
   - `barLane`: for barred kinds, curved lanes along the bar's leading edges, as in NGC 1300. Inside the bar, the web is faded out (`barZone`) so only these lanes cross it.

   The total is scaled by `los`, so tilted galaxies (M31) show stronger lanes. Dust sits in a thin midplane layer, so a third of the old disc's light is in front of it (`screen = mix(absorb, 1, 0.3)`) and lanes redden rather than go black. The arms, young stars and resolved stars get the full `absorb = exp(-dust·(0.65, 0.8, 1.0))`, which is rust because blue is lost first. At (0.5, 0.75, 1.0) deep lanes transmitted a blue/red ratio of 0.76, which read orange; the photo's is 0.87. H II regions get `sqrt(absorb)`.
7. **Resolved stars (`discStar`):** one candidate per cell of `g`, on a grid turned by `turn`. The layers:
   - the fine grain, which follows the light: two layers, 2.8 pt and 3.9 pt cells, on grids turned 37° apart so their patterns never line up (as in the background sky). Their density is `crowd` (up to 1 on the arms, `disc·0.6` elsewhere), bunched into clusters along the arms by the star-cloud noise (`0.45 + 1.1·clump`), and kept up to 80% and 90%. Each star is as bright as the disc around it and brighter on the arms (`min(disc·(1.5 + 3·arm), 0.3)`).
   - every star is a 1.5 px pinpoint (`exp(-d²·(4.5 - 2.5·mag))`, with `mag = h^2.5`), like the photo's 1.3 px. It can sit anywhere in 95% of its cell: jitter over a whole cell cancels the grid's own spacing out of the pattern, while ±40% kept about 5% of it, which showed in dense arms.
   - 11 pt cells, on a grid turned 60°, for bright blue giants just past the crests

   `m` maps a step in the disc to screen points, so every star is a round pinpoint at any tilt. Cells are sized `/u_tilt` so they never get squashed below the star's size.
8. **H II regions:** 16 pt cells, kept along `hii` on the arm's inner edge, only where a slow noise (`groups`) allows, and only inside r ≈ 1.2, so they come in chains and complexes. Each is 0.8–3.2 pt, small enough to stay inside its cell; at up to 4.5 pt they overflowed it and showed as clipped half-moons. Small knots can sit almost anywhere in their cell and big ones nearer its middle (`0.95 - 3·size/16`, from 30% to 90%); a fixed ±15% made the chains along the arms evenly spaced. The pink hydrogen glow (`u_knots`) surrounds a blue-white cluster core, dimmer toward the outskirts. Part of the pink (`vivid`, ×0.7) is added after the stretch, the way Hubble images keep H-alpha saturated; the rest (×1.5) goes through it. They're kept up to 90% where `groups` (a noise at `g·9`, from 0.3) allows, ×12. They're round on screen, like the stars.
   - **Kept by the centre.** Whether a knot is kept is worked out at its centre `gc`, so it's the same all across it: the arm's phase there (`qc`, the swirl at `gc`; only the slow warp and the fade with radius come from the pixel), and for the ragged kinds the patchwork there, and `groups`. Until 2026-11-15 it was worked out for each pixel, and a knot near the threshold was cut where the threshold crossed it: half-moons and slivers, flat along the arm (a review of 2026-11-14 counted three in one 400 × 300 px patch). The review's fix, fading by the margin, only softened them into pink lenses, because in Pinwheel, Andromeda and Triangulum most knots are kept by the patchwork, whose noise is sheared along the arms and changes within a knot across them. What's left still fades over a margin of 0.15 (`smoothstep(0, 0.15, keep - h.x)`).
   - Each knot is as bright as it is big (`0.3 + 0.7·h.w`, `h.w` also sets its size), the same all across; its brightness used to come from `h.x / keep`, which changed across it too.
   - Cost: deciding a knot (a log, an atan, and for ragged kinds two noise lookups) runs only for pixels its glow reaches (`l < 2`), which kept the GPU where it was on Pinwheel and Triangulum (it had cost 0.1 ms on every pixel of the band). The band test is `hii·near > 0.0002`, ten times lower than before, since a kept knot's edge can lie where the pixel's own `hii` is far lower than at its centre: at 0.002 and 0.0005 the edge of a bright knot was clipped. That wider band costs Whirlpool about 0.05 ms. Even so it's only wide enough for knots up to 3.2 pt: anything reaching further from its centre (the giants below) is cut by it along the arm.
   - **Ragged clouds** (review of 2026-11-14: "the pink dots are one size and one shape"). Each glow's edge is pushed out and in by two slow waves round its cluster, `l·(1 + 0.12·sin 2θ + 0.1·sin 3θ)` with phases from the knot's hash, so the bigger knots are lumpy rather than discs; the small ones are a few pixels and stay points. The review suggested breaking the glow by `lumps`, but that noise is about 9 pt across, too coarse to shape knots of 0.8–3.2 pt; a value noise in the knot's own frame made crosses and four-point stars (it follows its grid), and stronger waves (0.25 and 0.2) made triangles and shards. The waves are laid out in the disc (`θ` from `local`), so they turn with it. On Pinwheel they cost nothing measurable (1.94 ms with and without, seed 2, under load).
   - **Giant complexes, tried and dropped** (2026-11-15). The same review asked for the few giant H II regions real spirals have (NGC 604 in M33, NGC 5461 in M101). A second layer in 48 pt cells drew them 4–7 pt across, at full brightness, as three overlapping clouds, kept against the same `keep` at `h.x·12`. A check found about one in 15–20 cut clean by a straight edge along the arm, on the brightest pink in the frame (Milky Way seed 2, Triangulum seed 7): its glow reached 2 sizes (8–14 pt) from its centre, plus clouds up to 0.8 sizes off, past the band test's band on tightly wound arms (the Milky Way's is about 12 pt per radian of phase) and on Triangulum's patchwork. Running the giant layer wherever `near > 0` made Triangulum's whole but left the Milky Way's cut, since the arm's `warp` is still taken from the pixel, and in swirled space it changes fast across a tightly wound arm; taking it at the centre too (`fbm3(qc·2.2 + u_seed)`, three more noise lookups for every pixel a knot decides) made both whole in a scratch test, but wasn't tried for cost. The giants' cores also blew out to white, and `h.x·12` didn't keep them only where the arm keeps the most knots: a cell whose `h.x` is tiny is kept wherever `hiiC·near·groups` beats it, which put a lone giant in a dark gap. They cost about 0.05 ms on Pinwheel (1.98–1.99 ms against 1.94 without them, seed 2, under load).
9. **Bulge:** a Sérsic n=2 profile (`20·exp(-3.67√rb)` at 1.7× the kind's bulge size) plus a nucleus, measured in `e` with an axis ratio of `mix(cos i, 1, 0.6)` (bulges are rounder than discs). The disc cuts through its middle. `behind` is the share of bulge light behind the dust: half face-on, more on the near side of a tilted galaxy. That gives the Andromeda-style dust silhouette across the bulge.
9b. **Steep tilts (Andromeda):** tilted past about 60°, the disc is squashed so hard that arm edges and dust lanes turn razor-thin on screen, where real M31 is a soft glow with smeared arms. `steep = smoothstep(0.5, 0.25, cos i)` (so only Andromeda) does four things:
    - lowers the arm, young-star and H II exponents to 0.4×
    - lowers the lane exponent to 0.7× and the filament web to 0.4×
    - fades the arms out by r ≈ 1.25, so they don't make a bright rim at the disc's edge
    - adds a thick-disc haze, `exp(-rh/0.45)·0.12`, where `rh` uses a rounder axis ratio, `mix(cos i, 1, 0.3)`

    Steep galaxies draw within `rh < 1.6` rather than `rt < 1.4`, so the haze fades out instead of being cut off.
10. **Companions:** some kinds have the companion galaxies from their photos, from the `companions` table: M51's NGC 5195 off the end of an arm, and M31's compact M32 just off the disc and the larger, fainter, elongated M110 further out. Each is a smooth cloud of old stars (`exp(-2.5·rc)` plus a small bright middle) placed along and across the major axis, so it keeps its place beside the disc but doesn't turn with it. They sit behind the disc's dust, and they're skipped entirely for kinds without one. Their light joins the disc's before the stretch, which now runs for every pixel, so companions beyond the disc get the same curve.
11. **Composite: a Hubble-style stretch.** Brightness gets `asinh(20·lum)/asinh(240)`, the log-like curve used to process Hubble and ESO images. K = 20 fits M51's radial profile within 5% from 0.1 to 0.7 of its radius; K = 6 was off by 15%. It lifts faint light a lot, so the arm weight went to 3.5 to keep arm contrast, and the bulge is broader (1.7× its size) and brighter (×20) and drawn outside the branch, so its faint outskirts never meet the branch's edge. This stronger stretch is on trial (Dave took all the research); it flattens NGC 1300 and M51 somewhat, so revert its own commit if the contrast is missed. It lifts the faint outer disc so the galaxy fades gradually instead of stopping, and holds the core. It's applied to brightness and not per channel, so colours keep their saturation; the brightest parts pale toward white, as on a real sensor. `col = sky·absorb + stretched light`. The sky behind is described in the next step. `brightStar` foreground stars go on top, untouched by the galaxy's dust, since they're in our own galaxy. Then grain: `(h.x + h.y − 1)·0.02·√stretched` from `hash42` of the pixel, so it's strongest where the galaxy is brightest, like shot noise, and the empty sky stays clean black. The grain is fixed to the screen, like a sensor's, while the galaxy turns beneath it. The sky itself is a Hubble frame's dark grey, (8, 9, 11)/255 (the reference frames sit at 4–27), with faint grain (`0.008`) across it. This is on trial: Dave took all the research, but Nebula keeps a black sky, and grey can look washed out on a desktop, so revert its own commit if it does. Last, a `/128` dither.
12. **Background sky:** `starLayer` is drawn twice:
    - 5 pt cells on a square grid, up to 16% kept: faint stars only
    - 17 pt cells on a grid turned 40°, up to 30% kept: the only layer bright enough for a soft halo

    The two grids never line up, so there's no lattice to spot. Both are thinned and thickened by `crowd` (one noise at 160 pt, from 0.25× to 1.75×), which gives loose clusters and emptier patches. Each star's brightness is `pow(h, 6)`, so most are faint. Its colour runs from blue giants through white to orange dwarfs, and it twinkles ±12% at its own rate. `farGalaxy` adds faint tilted smudges in about 12% of 110 pt cells.

**Each load rolls a random:**
- kind, unless one is pinned
- `u_seed`, a new region of every noise field, and a new star field (the background is offset by `u_seed·97`)
- tilt within the kind's range, a few degrees either side of the real galaxy's
- position angle: tilted galaxies stay within about ±30° of level so they fit the screen; face-on ones can point any way. A 50% flip decides which side is near.
- spin direction
- centre (44–56% across, 46–54% up) and radius (0.36–0.44 screen heights, so the arms reach about 0.5)

## Time, live data and appearance
- **Rotation:** `u_phase` is integrated in `update` at `2π/720 × speed` rad/s, one turn every 12 minutes at speed 1. At a typical radius that's 3–4 pt/s, about Nebula's drift. It's wrapped at 2π, and the step is capped at 0.5 s. `SNAPSHOT_SECONDS` moves it forward.
- **Rigid rotation:** the whole disc turns as one piece (`ponytail:` in `update`). Real discs shear, with inner parts turning faster, but a sheared texture winds up tighter forever. Doing it properly means blending two phases, flow-map style, at twice the cost.
- **Cycling:** only while the kind is Random and `galaxy.cycleMinutes` > 0 (default 10). An SKAction waits, then `handOver()` presents a new `Galaxy` with `SKTransition.crossFade(withDuration: 90)`, both scenes still turning. It's rescheduled in `applySettings` only when the interval actually changes, and the wait pauses while the wallpaper is covered.
- **Re-picking:** choosing Galaxy in the menu, or a kind in Settings, crossfades to a fresh roll immediately.
- No location or network use. There's no Light Mode look; it's inherently dark, like Nebula.

## Settings
| key | label | range | default | drives |
|---|---|---|---|---|
| galaxy.brightness | Brightness | 0.4–1.8 | 1 | exposure |
| galaxy.contrast | Contrast | 0.5–1.5 | 1 | the shared grade, pivot 0.3 |
| galaxy.saturation | Saturation | 0–2 | 1 | 〃 |
| galaxy.hue | Hue shift | −180–180° | 0 | 〃 |
| galaxy.dust | Dust | 0–2 | 1 | multiplies every kind's dust |
| galaxy.rotation | Rotation speed | 0–4 | 1 | turn rate (CPU side); 0 holds it still |
| galaxy.cycleMinutes | New galaxy every | 0–30 min | 10 | shown under Colors, only when Random; 0 is off |

Sections: Look, Motion, and Colors (the kind picker).

Contrast, saturation and hue come from `gradeKnobs("galaxy")`, and `grade()` from `shaderCommon` applies them just before the dither (see `docs/nebula.md`). Galaxy leaves out the shared brightness and passes 1 in its place: its own Brightness is the exposure before the asinh stretch, which is better than a plain multiply because the core keeps its colour instead of clipping.

**Kinds** (`Galaxy.kinds`), each after a real galaxy and its Hubble and ground-based portraits:

| Kind | After | Arms | Pitch | Bar | Bulge | Ragged | Dust | Disc | Tilt | Look |
|---|---|---|---|---|---|---|---|---|---|---|
| Whirlpool | M51 | 2 | 19° | none | 0.05 | 0.2 | 1.3 | 0.5 | 15–25° | grand design, strung with H II; companion NGC 5195 |
| Pinwheel | M101 | 4 | 27° | none | 0.03 | 0.55 | 0.8 | 0.2 | 10–25° | face-on, many open, lopsided arms on a dark disc |
| Andromeda | M31 | 2 | 8° | none | 0.13 | 0.5 | 1.2 | 0.84 | 72–77° | cream bulge, dusty arms, mauve outskirts; companions M32 and M110 |
| Milky Way | ours | 4 (2 minor at 0.45) | 13° | 0.28 | 0.09 | 0.3 | 1.2 | 0.5 | 0–35° | short bar, two major arms off its ends, two minor between |
| Great Barred | NGC 1300 | 2 | 17° | 0.45 | 0.05 | 0.1 | 1.0 | 0.25 | 40–50° | long bar with dust lanes, open arms off its ends |
| Triangulum | M33 | 2 | 30° | none | 0.015 | 0.9 | 0.6 | 0.84 | 50–56° | a flocculent patchwork, rich in H II |

**Disc** is how bright the smooth disc is between the arms outside the inner disc; 0.84 was fitted to M51's radial profile. The review of 2026-11-14 found the random roll it saw, a Pinwheel, a flat grey plate with no focal point: arms only 1.2 times the gaps, and everything out to two thirds of the radius between 100 and 150 of 255. Measured by annulus against ESA/Hubble's M101 (heic0602a, its radius taken as 500 px of the 1280 px frame), the photo's gaps (20th percentile) fall to a fifth of its centre by 0.6 of the radius and a tenth by 0.8, with arms 2–4 times the gaps; the render's held half the centre at 0.6 and arms 1.3–1.6 times the gaps. A disc level of 0.2 (tried 0.5, 0.3 and 0.2, each with the arm gain from 3.5 to 5.5) gives gaps a quarter of the centre at 0.6 and arms 2–3.7 times the gaps, so the arms read as separate arms on a dark disc round the bright core, as in the photo; lowering it only past r = 0.05–0.45 keeps the inner disc's glow (166 of 255 at the centre, where a flat 0.3 dropped it to 148). Triangulum was tried too and kept at 0.84: ESO's M33 (eso1424a) is flocculent, its arms only 1.2–1.8 times its gaps, about what the render already had, and a low disc level turned it into streaks on black. The review of 2026-11-24 looked at the rest beside their photos, each rendered at three levels: Whirlpool and Milky Way went to 0.5 (at 0.35 Whirlpool's inner disc is too dark for M51), and Great Barred to 0.25, since NGC 1300 (opo0501a) is nearly black between its bar and its arms, where ours was grey from bar to rim. Andromeda stays at 0.84. Free at run time: the level rides in `u_arms.w`, since the shader is near Metal's limit on uniforms.

Colours per kind: bulge (cream), old disc (warm grey), young stars (cyan-grey blue) and H II (salmon pink). They were sampled from the photos (M51 heic0506a, M101 heic0602a, NGC 1300 heic0501a, M33 eso1424a, and M31) as the asinh stretch shows them. The stretch keeps hue, so gold bulge colours came out literally orange. Andromeda's outskirts are mauve; Triangulum and NGC 1300 are the bluest. The Milky Way row wasn't sampled; it's in the same family.

## Tuning constants
- Rotation `2π/720` rad/s at speed 1.
- Arms: warp `2 + 5·ragged`; crest exponent `4 - 2·ragged`; lane at ph + 0.45 (exponent 14); H II at ph + 0.2 (exponent 10); young at ph − 0.35 (exponent 8); arm strengths 0.6–1.
- Disc scale length 0.4, fading out between 0.85 and 1.4; its level 0.84, or the kind's own from r = 0.05 to 0.45 (Pinwheel 0.2); arm gain `3.5 + (0.84 − level)·1.33`.
- Dust: lanes ×1.3, feathers ×0.7 (none on flocculent kinds), web `0.25 + 0.9·crest`, bar lanes ×0.9; all ×`los`; reddening (0.5, 0.75, 1.0); 30% of the old disc in front.
- Stars: 2.8 pt and 3.9 pt grain layers kept up to 80% and 90% (×`min(disc·(1.5 + 3·arm), 0.3)`), and 11 pt giants up to 30% (×0.5). H II: 16 pt cells, up to 90% where grouped, inside r ≈ 1.2, ×2.2, edges waved by 0.12 and 0.1.
- Bulge `3·exp(-3.67√rb) + 1.5·exp(-60rb²)`. Stretch `asinh(6·lum)/asinh(12)`, with highlights paling above 0.55.
- Cycle every 10 minutes, dissolve 90 s.

## Performance
CPU about 0.5 ms. GPU on the largest centred roll (`galaxy.seed` 2, radius 0.437, 2x), after the review of 2026-11-14 (measured 2026-11-15 with other builds running, so a little high): Pinwheel 1.94 ms, Whirlpool 1.84, Milky Way 1.85, Andromeda 1.57, Great Barred 1.53 and Triangulum 1.52. Before it they were 2.14, 2.03, 2.02, 1.57, 1.68 and 1.66 on the same rolls (and 2.06–2.12 at worst in the release builds first measured). Typical rolls are smaller.

**Noise from a texture** (2026-11-25, from the review of 2026-11-24). The shader's value noise is `N(p)`, a macro that reads the sprite's own texture (`GalaxyNoise`: random values on a lattice 256 cells square) once, with the smoothing applied to the coordinate first, in place of `shaderCommon`'s `noise`, which hashes a cell's four corners. Inside the disc a pixel makes about 13 lookups, and at 0.06 ms a lookup they were about 0.8 ms of Pinwheel's 1.91: read from the texture, Pinwheel fell to 1.46 ms and Whirlpool from 1.81 to 1.42 (the largest roll, measured as above). What it took:
- SKShader lets only `main` read a texture, so the lookup is a `#define` and the two fbms (`fbm3` for the arm's warp, `fbmRidge` for the dust) are written out inside `main`. `#define` does work in SKShader.
- The texture is the sprite's own (`u_texture`), 264 KB and shared by every Galaxy on show (`sharedTexture`), so it takes no uniform. Its first row and column come again at the end, so a read wraps without a seam, every 256 cells where `hash21` repeated every 50.
- The lattice is the same at every launch, so `galaxy.seed` still pins a roll. Every galaxy's pattern differs from the hashed noise's for the same seed.

Inside the galaxy the cost is:
- `fbm3` for the arm warp (3 noise lookups)
- `fbmRidge` for the dust and its web (5)
- about five single noise lookups (lumps, texture, the ragged mask, the lane variation)
- the star grain and giant-star cell lookups, and a `log`/`atan` per pixel

After the research pass took the worst case to 2.5 ms, these savings brought it back:
- the arm warp dropped its two finest octaves, which only added sub-pixel wiggles (the same first three octaves are kept, so the arms don't move)
- the texture dropped its 3 px octave, which the grain covers
- the H II lookups, the giant stars and the lane variation noise run only near the arms or lanes where they can appear

Thinning the star grain made no measurable difference. Pixels beyond 1.4 galaxy radii skip the disc work entirely (steep kinds use the rounder `rh`, out to 1.6, for their haze). Every term in the branch is zero from `rt` = 1.4: the disc fades out there, the star grain is gated by it, giants by `r` < 1.4, knots by 1.2 and dust by 1.3 (`r` is never less than `rt`), haze is only for steep kinds, and the bar ends at 0.45. Until 2026-11-15 the branch ran out to 1.6 for every kind, a ring of about 13% of the screen on the largest face-on rolls doing the whole galaxy's arithmetic for no light (found by the review of 2026-11-14). Stopping at 1.4 left every kind's picture the same to the byte and saved 0.15–0.2 ms of GPU: Pinwheel 2.14 to 1.94 ms, Whirlpool 2.03 to 1.83, Milky Way 2.01 to 1.83, Triangulum 1.66 to 1.51 (seed 2, debug build, under load; Andromeda, which keeps its `rh` region, is unchanged). During the 90 s dissolve both galaxies render, so it roughly doubles (`ponytail:` in `handOver`).

**On battery it runs at 12 fps at most** (2026-10-13), and 20 with Rotation over 2× (2026-11-25; `Galaxy.batteryRate`, which the scene reports as a `BatteryPaced` one). The disc turns once in 720 s at 1× (`2 * .pi / 720 * turnRate` in `update`), so a point one radius out, about 864 device pixels (2x on a 14-inch MacBook Pro, 3024 × 1964) from the middle, moves 7.5 px a second: 0.6 px a frame at 12 fps and 1.25 at Rotation 2×. At 4× it would move 2.5 at 12 fps, over the 2 the other wallpapers hold to, so there it runs at 20 (1.5). The stars twinkle at 0.41 Hz at most, and a new galaxy crossfades in over 90 s.

**On mains power it runs at 60 fps at most** (`mainsRate`; Dave, 2026-11-25: "go for a 60 fps ceiling"), so a 120 Hz display with 120 fps picked draws half the frames. At 60 the outermost arm moves half a pixel a frame at the most there is (Rotation 4× on a 6K display), so a higher rate has nothing to show. The review of 2026-11-24 proposed 30, which the same arithmetic allows up to Rotation 2×; 60 is Dave's choice.

**On battery it draws at three quarters of the screen's resolution each way** (`batteryScale` in Scenes.swift, under the same condition as its battery rate, with Settings → Power's Lighter drawing on battery, on unless changed; 2026-10-14). That cuts the GPU's work a frame by 36% (1.37 to 0.87 ms, frames drawn back to back at 3024 × 1964), about 19 ms of GPU time a second at 12 fps. Side by side at 100% (`trimShots` in TrimShots.swift) no difference shows; at half resolution the star grain softened.

## Gotchas and shortcuts
- **`u_texture` is taken:** SpriteKit already defines it as the sprite's texture, so a uniform with that name fails to compile ("redefinition of parameter"). The kind's raggedness and dust ride in `u_arms` instead.
- **Stars cut in two:** a star kept by a threshold that changes across it is cut where the threshold crosses it. The sky's stars are thinned by a slow noise (`crowd`), which used to be read at the pixel: with the noise's change of pattern (above) three or four bright stars a frame lost a side, each a straight edge. It's now read at the middle of each star's own cell. The H II knots had the same fault (step 8).
- **Black specks:** `0.5 + 0.5·cos(ph)` can round a hair below 0 where the cosine is −1, between the arms, and `pow` of a negative base with an exponent worked out at run time is not a number, which the screen shows as black. The arm, young-star, H II and lane profiles left 70–220 single black pixels a frame on the disc (most on Andromeda), crawling as it turned (review of 2026-11-14). Their bases are clamped with `max(…, 0.0)`, which took the count to 0 for every kind and changed nothing else. The feathers' `pow(…, 8.0)`, a constant whole exponent, never misbehaved.
- **Stars and knots in a turning, tilted disc:** hashed cells live in `g` so they turn with it, but distances are measured on screen through `m`. Otherwise tilt squashes the stars into dashes.
- **Grids of stars:** one star per cell shows the grid once cells are nearly full and stars can't roam their whole cell, even with a hash that never repeats. Dave asked for the galaxy's own stars to be checked, like the sky. With only the fine star layer drawn, white on black, a Fourier transform of a 512 px patch scored the grid's peak against a baseline of the same stars scattered at random:
  - one layer, ±40% jitter: 1,700–1,900 on Pinwheel (random: 300–350) and 650–930 on Andromeda (random: 500–550)
  - now: about 260 and 210, below the random baseline, so there's no lattice left

  To repeat the test, draw a single layer in the shader and measure it; the scripts are `debug.py` and `fft.py` in the session's scratch folder, not the repo.
- **`hash21` repeats:** for whole-number cells it tiles every 50 cells across and 100 up. At 7 pt star cells that's every 350 pt, about four times across the screen, and Dave spotted the pattern in the empty sky. Every cell lookup here (sky, disc stars, knots, far galaxies) uses `hash42` instead, which also gives four random numbers per call.
- **Value noise is grid-aligned:** the clump noise's second octave is rotated, and its contrast kept soft. Hard thresholds on it came out as blocky, stencil-cut shapes.
- **Arm direction:** the arms trail the rotation. The pattern turns anticlockwise in `d`, and `+ln(r)/tan(pitch)` in the swirl makes arms turn clockwise going outward. Both flip together with `u_spin`. This was checked by rendering one fixed roll at two moments.
- Knob lookups go through the named statics `Galaxy.rotation` and `Galaxy.cycleMinutes`, not array indices (the trap Flowing Gradient's doc warns about).
- `u_now` drives the background twinkle, wrapped hourly in `starLayer`, as in `starField`.

## Dave's feedback and decisions
- He asked for "an ultra high fidelity animated background of a rotating galaxy", using the existing wallpapers and docs as the template. It was built as Nebula's sibling: real objects for colours and shapes, a new roll on every load, a slow dissolve when left running, and calm motion.
- Early renders read as a CG illustration, so these were tuned toward a Hubble photo:
  - arms: brush strokes became star clouds
  - dust: heavy black ribbons became thin, broken lanes on the inner edges
  - the disc: a snowfall of stars became a glowing disc with sparse sparkles
  - knots: evenly spaced beads became clusters
- "A great start, but we need to improve it." First: "The background stars are too uniform, I can see patterns in the stars." The cause was `hash21` tiling. Fixed with `hash42` for every star field (Nebula's and Aurora's too), and the layered, clustered, coloured sky above.
- He asked for research into how 3D tools build galaxies, and for better reference photos, to lift each kind's look. Then: "Apply the rest of the research", which added the Milky Way's minor arms, M33's patchwork, a clear bar zone for NGC 1300, and the companions. A research agent sampled colours from the photos, compared renders with them, and prototyped the fixes merged here: photo-sampled colours; translucent, tilt-aware dust with feathers, a filament web and bar lanes; H II regions on the arms' inner edges; lopsided arms; a thick disc for steep tilts; and a finer star grain.
- "Double check… that stars we spawn inside a galaxy don't have the same patterning issue." They did: a lattice 5–6× stronger than random in Pinwheel's dense arms. Two turned, clustered, fully jittered layers fixed it (see Gotchas).
- "They look too crisp at the edges and just don't quite resemble the pictures we see from Hubble. Very close, just something is off." Compared with ESA/Hubble's M51 (heic0506a), the main gap was the dark disc: the light model became a bright exponential disc the arms brighten. The rest followed from the photo: an asinh stretch in place of `1 - exp(-x)`, narrower reddish-brown lanes, a finer star speckle, smaller knots in chains, and a paler core.

- "Andromeda is the only one that seems a bit off… needs like a bit more glow or edge blurring on the spiral arms." That became the `steep` softening and thick-disc haze. He loves the companions: "that background galaxy in view too, just like in real life."
- His verdict after the research pass (2026-09-25): "amazing work on the galaxies, so good… it's incredible." What got it there: side-by-side comparisons with Hubble and ESO photos, colours sampled from them, and fixing the specific differences rather than guessing.

## Ideas / next steps
- Differential rotation via two blended phases, if rigid turning ever looks wrong up close.
- Edge-on kinds (Sombrero, NGC 891) need a thick disc and a vertical dust lane, not this thin-disc projection.
- A slow drift or zoom within one galaxy, like Nebula's band idea.
- A Tilt knob, if Dave wants to force face-on views.

## Checking it
```sh
SNAPSHOT_SCENE=Galaxy swift test                                            # a random roll
SNAPSHOT_DEFAULTS="galaxy.kind=Andromeda" SNAPSHOT_SCENE=Galaxy swift test
SNAPSHOT_DEFAULTS="galaxy.kind=Whirlpool,galaxy.rotation=4" SNAPSHOT_SECONDS=30 SNAPSHOT_SCENE=Galaxy swift test   # further round
SNAPSHOT_DEFAULTS="galaxy.seed=2,galaxy.kind=Pinwheel" SNAPSHOT_SCENE=Galaxy swift test --filter everySceneRenders   # the same roll every time
```
Each render rolls a new tilt, angle and seed, unless `galaxy.seed` (for the tests; nothing else sets it) pins the roll: a whole number above 0 gives the same kind (unless `galaxy.kind` names one), tilt, angle, centre, size, spin and star field every time. With a kind named, seed 2 rolls the largest centred galaxy (radius 0.437, 50% across, 51% up), the one to measure cost on. To compare two moments of the same galaxy, pin the seed and render at two `SNAPSHOT_SECONDS`. To test cycling fast, temporarily shorten the cycle and the 90 s dissolve, then run the app binary directly and check that it survives several handovers.

**The README's pictures** (retaken on 2026-11-16 for the review's changes, each picked from two or three seeds): `galaxy-whirlpool.jpg`, which the card and Settings' picture are cut from, is `galaxy.seed=1,galaxy.kind=Whirlpool,galaxy.rotation=4` 4 s in, the environment of its `PREVIEWS` line in `site/media.sh`, so the loop opens on the same galaxy; `galaxy-andromeda.jpg` is `galaxy.seed=2,galaxy.kind=Andromeda`, `galaxy-barred.jpg` `galaxy.seed=1,galaxy.kind=Great Barred` and `galaxy-milky-way.jpg` `galaxy.seed=1,galaxy.kind=Milky Way`, each 5 s in. Pinwheel, the kind the review changed most, isn't in the README; `galaxy.seed=1,galaxy.kind=Pinwheel` 5 s in shows its arms apart on the dark disc.
