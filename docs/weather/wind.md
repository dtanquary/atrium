# Weather: wind you can see

Dave, 2026-12-08: "wind you can see build it" (and on 2026-12-02, "using what was learned from the canopy wind"). What Canopy's wind taught is the whole brief: **nothing bends the picture as one sheet; every piece moves on its own, and the wood stays still.**

Three things, all by the wind of the weather shown (its mean, its gusts, the way it blows):

- **Gusts crossing the grass:** bands of lighter grass that travel downwind over the hills and follow the ground, broad and slow far off, with finer ripples in them near by.
- **The oaks stirring:** each of the 175 nearer trees and bushes is cut into sprays of leaves (3373 of them) that swing and tremble each on its own, lean downwind in a gust and pale a little as their leaves turn over. Trunks and limbs are held still.
- **The nearest grass trembling** in tufts (12,631 of them, out to 180 m).

- **Files:** `Sources/Atrium/WeatherWind.swift` is all of it but the hooks: the Settings menu, the wind's numbers, the shader text and the map's reading. The hooks are in `Weather.swift` under `// MARK: - Wind`, with six lines elsewhere in it (listed under Hidden). `Resources/weather-ground-wind.png` is Fort Ord's wind map, baked by `docs/weather/windmap.py`. Tests: `Tests/AtriumTests/WeatherWindTests.swift`.
- **Status:** unfinished. Offered by `WeatherScene.offers(.wind)`: with `unfinished` set, and `weather.without.wind` not.

## The setting

**Wind** (a menu in the Weather section, after Cloud speed), stored as `weather.wind` (under the scene's own prefix), Canopy's menu and Canopy's four winds (`Canopy.held`):

| stored | menu | wind |
|---|---|---|
| 0 (standard) | As the weather has it | the live report's mean and gusts, or a locked kind's own 15 km/h |
| 1 | Light | 2 m/s (7 km/h), gusting to 1.6 times it, as all four do |
| 2 | Breezy | 4.3 m/s (15 km/h) |
| 3 | Windy | 8 m/s (29 km/h) |
| 4 | Very windy | 12 m/s (43 km/h) |

- **One wind for the whole picture.** A wind held here is put into the weather the scene shows (`WeatherWind.held`, through `wanted`), so the clouds drift and the rain leans by it too, and so do the photographed grey skies (`docs/weather/skies.md`), which drift by the same wind. Its direction stays the weather's.
- **Never less than a light breeze** (Dave, 2026-11-18, of Canopy: "just have there always be at least some subtle wind"): the land's wind goes through `Canopy.blowing`, so a calm report still shows 2 m/s gusting to 3.2, and no wind is steadier than gusts of 1.3 times its mean. That floor is the land's only: in a dead calm the clouds stand still, as the report has them, while the leaves stir a little.
- `weather.windSpeed` (km/h, gusting to 1.6 times it) is a pin for pictures and films, which comes before the menu. Only tests and snapshots set it.
- Neither applies to a scene pinned to one state (`init(conditions:)`): that shows the wind it was given.

## How it works

- **The wind** (`WeatherWind`, one to a scene): `blow(_:)` runs each frame while the land wears the wind's shader. It eases the wind shown towards the weather's (`Canopy.Breeze`, two thirds of the way in 5 s), moves the gusts on downwind at 1.75 times the mean wind (as Canopy's cross its view) and runs the pieces' clock on. The way it blows is the weather's `windToward` laid on the view's right and forward, the same as the clouds' drift and the rain's lean.
- **One uniform**, `u_wind`, a matrix, since the ground's shader is nearly out of them (below). Its columns: the way the wind blows on the ground (across, away), how far the gusts have travelled (km) and the pieces' clock (0 to 1); the gusts' sheen, the sprays' reach in a lull and at a gust's top, and how much paler a crown is at the top; a tree's lean in a lull and at the top, and its sprays' flicker in a lull and at the top. A lull is 0.56 of the mean wind and the top is the gust.
- **A second shader source, never a branch** (`WeatherWind.source`): the ground's own source with the wind's lines written in at two places, the top of `main` and just before the land is lit, and every read of the photo and its aux map moved to `wtc`, where the wind has moved that piece from. `dress(_:)` takes the source from the shader the land already wears, so whatever a place has written into it stays. If either place isn't found it returns nil and the land keeps its shader: nothing moves, nothing breaks (a test checks both).
- **Gusts** are the baked cloud noise read in ground coordinates, km along the wind and across it, at three sizes: gusts 150 to 300 m long, waves 20 to 40 m with their crests across the wind, and ripples a few metres long. Each travels at a pace of its own (the waves keep back a quarter of the travel and the ripples a half), so the pattern changes as it goes. Each is read only where a pixel covers little enough ground to show it (`fwidth` of the ground position), so far hills show broad slow bands and near ones the ripples inside them. `wGust` is 0 in a lull to 1 at a gust's top, and mostly lull (its mean is about 0.3).
  - **Where the ground is:** from the wind map's 16-bit distance by the ground shader's own law, `(32^d − 1) / 3.1` km, and across the view by the lens. The aux map's 8 bits step in terraces, which showed as contour lines in the ripples.
  - **How light:** the top of a gust lightens the open grass by `sheen(u) = 0.35·(1 − exp(−(u/6)^1.5))` and greys it a little towards the sky: 0.06 in a light breeze, 0.15 at 15 km/h, 0.28 at 30. Measured on clear noon in 9 px blocks against the same frame without wind: 95th and 99th percentile +2.7% and +3.8% at 7 km/h, +6.9% and +9.5% at 15, +12.4% and +16.8% at 30, +15.3% and +20.2% at 50. That is **the stronger of the two strengths Dave was shown** (tops 11 to 16% lighter at 30 km/h), and matches the mock-up's at that setting.
  - **Only on grass:** by the photo's own colour (greener than red and than blue), not on trees or scrub (the aux map's tree mask), bare soil or snow. On the grass's straw of late summer the colour test still passes, and the bands show there too.
  - **The pale ring is mended.** In the mock-up a band drew a pale ring round a bush as it passed, from two causes. It gave the ring of grass round a tree the gust at the tree's foot: now the sheen always goes by the pixel's own ground. And the aux map's distance bends towards a tree's own round it: the wind map's distance is the ground's, filled in under and round each near tree (`windmap.py`).
- **Trees and bushes** (nearer than 1.3 km), by the wind map:
  - A tree takes the gust at its foot, all of it together, so it starts to move as the band reaches the grass beside it.
  - **As a body** it leans downwind in the gust and sways at a pace of its own, about its foot: `lean(u) = 0.08·min(u²/196, 1.5)` texels for each texel a point stands above the foot (deflection as the wind's speed squared, Jackson et al. 2021, as Canopy's crowns). Nothing to see in a breeze, plain in a gale.
  - **Each spray** wanders about its place as a row of the noise goes by under it, a swing at about 0.7 to 1.3 Hz with a tremble to 5 Hz on it, and leans downwind in the gust. `reach(u) = 0.55·min(rustle(u)/leafReach, 3)` texels (Canopy's U^0.67), more for what is nearer, capped at three times a breeze's so no spray is thrown clear of its neighbours.
  - **Its light** changes as its leaves turn (`flicker`, by Canopy's `tremble`, so none in the lull of a light breeze), with a glitter from leaf to leaf, and the whole crown is up to 6% paler at a gust's top.
  - **The wood stays still.** Trunks and limbs are found in the photo at full size as thin lines within 50° of upright, and the map's "free" is 0 on them; a tree's foot is held too (free rises over 3 to 9 texels above it). A test checks that nothing at a tree's foot is free to move.
- **Tufts:** the grass nearer than 110 m, thinning out to 180 m, in pieces about 4.5 texels across, each moving as a spray does at 0.35 of its reach. None under snow.
- **Nothing jumps when a clock wraps.** The gusts' travel wraps at 48 km, a whole number of every size's repeat, and the pieces' clock runs round in 30 s with every piece's pace a whole number of turns of it. A test checks both.
- **Frame rates.** Everything steps by elapsed time, so it looks the same at 15, 30, 60 and 120 fps. Weather holds 30 fps under calm skies on mains power, so the question is how far the fastest thing moves in a thirtieth of a second. `WeatherWind.fastest` is the nearest sprays at a gust's top (the 95th percentile of their speed by the baked noise, 8.6 times the reach a second) plus the top of a crown 80 texels tall swaying: 9 px a second at 2x in a light breeze, 18 at 15 km/h, 35 at 30 and 52 at 50. **At 30 fps that is 0.3, 0.6, 1.2 and 1.7 px a frame: under the 2 px where 30 looks the same as 60, at every wind.** The gusts' bands are soft and travel up to about 120 px a second near by, which a soft edge takes without stepping. On battery under calm skies the ceiling was 15 fps; `blow` raises it to 20 where the fastest piece passes 30 px a second (a held wind of about 26 km/h, or a report of 32) and to 30 past 40 px a second (34 held, 42 reported), so it stays under 2 px a frame there too. Up to a fresh breeze it is 15 as before. A test checks the 30 fps numbers.

## The wind map

`weather-ground-wind.png`: as wide as the aux map and twice as high (2048 × 1486 for Fort Ord), two maps one over the other. It is read byte for byte (`WeatherWind.bytes`), with no colour matching, since two bytes carry one number.

- **Top half, read smoothed:** red and green are the ground's log distance in 16 bits (the aux map's, its terraces smoothed out, and under and round each near tree the ground's own, filled in from about it); blue is how free a point is to move (1 on a near tree's leaves or a tuft, fading out in a ring of grass round a crown so its outline can move, 0 on wood and on everything else).
- **Bottom half, read at a texel's middle:** red is which tree (its foot's distance as a byte, a big tree's made its own; 0 on grass), green which piece (a spray or a tuft, a random byte), blue how many texels a point stands above its tree's foot.

### How a new place gets its wind map

A ground carries its map as **one optional property, `WeatherGround.wind`**, the file's name in Resources, nil unless given. A place without one needs nothing: see the next section.

1. The place needs what every ground needs already: its photo with the sky cut out (`<name>.heic`) and its aux map (`<name>-aux.png`: red the log distance, 0 nearest to 1 at 32 times as far; green the tree mask).
2. The photo as a PNG with its alpha: `sips -s format png Sources/Atrium/Resources/<name>.heic --out ground.png`
3. Bake (numpy, scipy and Pillow; about 10 s): `python3 docs/weather/windmap.py Sources/Atrium/Resources/<name>-aux.png ground.png Sources/Atrium/Resources/<name>-wind.png preview.jpg`
4. Look at `preview.jpg`: the pieces coloured over the photo. Every near tree should be many small pieces, its trunk and limbs left dark (held), and the foreground grass covered in tufts. The script prints how many trees, sprays and tufts it found.
5. If the place's distances differ from Fort Ord's, set `TREES` and `TUFTS` at the top of the script: the aux map's distance (0 to 255) within which trees move, and within which the grass is cut into tufts. A tree only a few texels across isn't worth cutting up. Or leave the script as Fort Ord's bake needs it and pass them as a fifth argument, after the preview's name: `TREES,TUFTS[0],TUFTS[1]`, and a fourth number for a flat place, how many times its own its aux map's distances are (`bake.py --flat`: Illinois's 47, `0,24,14,47`). The map then holds the ground's own distances and the three numbers are counted in them: the wind goes by the land itself, and by a flat place's aux distances its waves stood as upright bars in the far strip of the field (`docs/weather/places-illinois.md`).
6. Name it on the ground: `wind: "<name>-wind.png"`. A name whose file isn't there counts as none.
7. Add its line to `Resources/weather-credits.tsv` (it is derived from the photo, so it takes the photo's licence).
8. Render it still and in a wind and look, most of all round each near tree as a band passes: `SNAPSHOT_DEFAULTS="unfinished=1,weather.lock=1,weather.previewTime=1,weather.previewHour=12,weather.windSpeed=30"`.

The bake is repeatable: steps 2 and 3 run again for Fort Ord give the committed map pixel for pixel (checked 2026-12-08), so a change to the script shows as a change to the map.

The shader takes the map's size from the texture, so a map of another size needs no code. It does assume the ground shader's distance law, `(32^d − 1) / 3.1` km: a place whose aux map means something else by its red needs `windAway` changed with it.

### A ground without a wind map

It draws the gusts' bands and nothing else: no tree or tuft moves, and no extra texture is read. The bands lie by the aux map's own distances, without their finest ripples (those would step along its 8 bits' terraces), and at 0.57 of the strength, the lighter of the two Dave was shown: by those distances a band still draws a pale ring round a near bush as it passes, which is what he wanted gone before the stronger went out. Never a fault: a test builds the scene on a ground with no map, and on one naming a map that isn't there.

## Hidden

With `unfinished` unset (or `weather.without.wind` set) nothing of this runs: Settings lists the six rows it did, the land wears the ground's own shader, the map isn't read, the report's gusts aren't kept, and the battery's rate is left alone. `Weather.swift` outside the Wind mark changed by adding only:

- `WeatherGround.wind`, and Fort Ord's map named in `.fortOrd`;
- the Wind row appended to `settings(_:)` when offered;
- `windKnob` set in `init`, and `keepGusts()` there and in `weatherChanged()` (a live report's gusts, which `drawn` leaves out, kept only while offered);
- `wanted` now passes the weather through `WeatherWind.held` when offered; its old body is `asked`;
- `dressInWind(land)` at the end of `addGround()`, and `blow` in `update`.

**Proof:** 13 looks (every kind of weather, a sunset, a night, the straw of late summer and the live default) rendered at 3024 × 1964 with `unfinished` unset, before the work (commit 4bb025d1) and after it: the SHA-256 of every frame's pixels is the same. With `unfinished=1, weather.without.wind=1` the hashes are the base's too. The 13 were rendered again after merging main with the photographed skies in it: the same again. And with every other look switched off (`weather.without.skies=1` and the rest) the wind's own pictures are the same to the byte as before the merge. `weatherWindIsHiddenUntilOffered` checks the rows and the shader.

## Cost

Offscreen at 3024 × 1964 (a 14" screen at 2x), a debug build of the tests, the median of the last 60 frames of 4 s, three rounds with the looks interleaved, 2026-12-08. GPU ms a frame:

| weather | without the wind | with it | added |
|---|---|---|---|
| clear, noon | 0.36 to 0.46 | 0.50 at 7, 15, 30 and 50 km/h alike (0.50 to 0.57) | about 0.10 |
| partly cloudy | 0.63 to 0.65 | 0.70 to 0.79 | about 0.07 |
| overcast | 0.46 to 0.52 | 0.59 to 0.60 | about 0.10 |
| rain | 0.79 to 0.80 | 0.93 to 0.94 | 0.14 |
| snow | 1.11 | 1.24 | 0.13 |
| clear, a ground with no map | 0.36 to 0.46 | 0.44 to 0.48 | about 0.05 |

A storm 0.78 → 0.91 and a clear night 0.58 → 0.71, from single runs; fog with it, 0.63.

Under the photographed grey skies (merged 2026-12-08) the wind adds the same, from single runs: overcast 0.48 → 0.58, drizzle and rain 0.76 → 0.89, snow 1.08 → 1.21, a storm 0.73 → 0.86.

- **No dependence on the wind's strength**: the same reads run in a light breeze as in a gale.
- **Against the mock-up:** on the same test it cost 0.44 → 0.65 on a clear noon, +0.21 ms; this is about half. The saving: a piece's work (the map's second read and four reads of the noise) runs only on points that can move, the mock-up's sines and hashes for each piece's pace became reads of the baked noise along a row of its own, and the finer gusts are read only where a pixel can show them. So nothing is switched off in a calm, as Dave asked.
- **CPU:** 0.35 to 0.45 ms a frame with it or without: one matrix a frame.
- **Building the scene:** the map's read is 22 ms (five readings, 21.8 to 27.7), once for as long as any scene shows it (a display's and Settings' share it through `sharedTexture`). The whole build measured 284 to 348 ms with the wind and 322 to 340 without: no difference beyond the noise.
- **Memory:** the map is 12.2 MB decoded (2048 × 1486 × 4), and the process's footprint grew 12.5 MB with the first scene to show it. The same as the mock-up's 12 MB.
- **Not measured:** a release build, the app on the desktop (`LIVE_COST`), energy.

## How to check

```sh
./test.sh WeatherWind      # this look's eight tests
./test.sh WeatherT         # Weather's own
SNAPSHOT_SCENE="Weather" SNAPSHOT_DEFAULTS="unfinished=1,weather.lock=1,weather.previewTime=1,weather.previewHour=12,weather.windSpeed=30" SNAPSHOT_MOVIE=6 ./test.sh --filter everySceneRenders   # a clear noon in a 30 km/h wind, then 6 s of frames
SNAPSHOT_SCENE="Weather" SNAPSHOT_DEFAULTS="unfinished=1,weather.without.wind=1,weather.lock=1,weather.previewTime=1,weather.previewHour=12" ./test.sh --filter everySceneRenders   # the same without it
SNAPSHOT_DEFAULTS="unfinished=1" SETTINGS_SHOT="Weather" SETTINGS_HEIGHT=1500 ./test.sh --filter settingsWindow   # the Wind row
```

In the app: `defaults write com.dtanquary.atrium unfinished -bool true`, relaunch, Settings → Weather → Wind. Very windy shows the most; on a clear noon (Weather: Clear, Preview a time of day) the bands show best.

## What the films showed

8 s at real pace, clear noon, at 7, 30 and 50 km/h, near (the three oaks, 1280 × 720 of the frame) and wide, looked at as frames a second apart and as one row of pixels from every frame stacked down the page (so anything that moves draws a wavy line and anything still a straight one):

- **7 km/h:** nearly still. The bands are a faint drift of light on the near slope; the crowns' lines barely waver; trunks dead straight.
- **30 km/h:** bands of lighter grass plainly cross the slopes from left to right, about 15 to 120 px a second near by and too slow to measure over four frames on the far hills. Each line through the crowns wavers on its own, not in step with its neighbours, by a pixel or two; the trunks' lines are straight; the oaks stay where they stand.
- **50 km/h:** the same, stronger: brighter bands closer together, the crowns' lines waver further and lean. On the steep slope at the left the waves show as stripes running up it: they are the waves seen from above, laid on ground that faces the camera.
- **At 15 fps** the 30 km/h film shows the same picture with larger steps, as it must (the mean change from frame to frame over the oaks is 1.29 grey levels against 1.02 at 30 fps).
- **With the photographed grey skies on as well**, every kind was rendered and looked at: the bands cross the grass under the new overcast, rain and storm skies as they do under the old, the rain leans further in the 30 km/h wind held for the picture, and nothing of the two meets (the skies are the sky's shader, the wind the land's).
- Every kind of weather was rendered with the wind on and compared with the same frame without: snow shows no bands, night and overcast show them at the same strength (about +14% at the 95th percentile at 30 km/h), fog, rain, a storm and sunset show nothing odd.

## Shortcuts

- **Overlapping trees are one blob** (`ponytail:` in `windmap.py`): trees whose crowns touch share a foot and lean as one. A long thicket takes one foot distance for its gust, so it brightens along its length together. Good enough while the near trees stand apart, as Fort Ord's do; a place with a hedge across the foreground would want the blobs split along the distance.
- **A scrub slope's foot is local:** a tree's foot is the lowest texel of its blob in the same column that isn't much nearer, so scrub running up a slope doesn't lean as one tall tree. A real tree on a steep slope with scrub under it could be cut short by the same rule.
- **The wood detector takes a crown's shaded edge here and there**, which then stays as still as wood. No harm seen.
- **The sprays' pace is the baked noise's**, read along a row: a spray's own wander repeats every 5, 6 or 7.5 s and a tree's sway every 7.5 s (whole turns of the 30 s clock). The gust over it never repeats in step with that, so how far it goes each time differs; not seen in 8 s films, and a longer look at the nearest oak in a steady wind might find it.
- **The ground's shader has 29 uniforms with the wind** (24 values and 5 textures), and SpriteKit's limit is about 30 (`Sources/CLAUDE.md`). A test holds it at 29. The next thing the ground needs should go into `u_wind`'s unused fourth column or another matrix, not a new uniform.

## Still open

- **The oaks' shadows stay still under a moving crown.** They are in the photo (shot under an overcast, so they are soft pools, not hard shadows). Moving the grass they lie on would bend the picture, which is the one thing this may not do. Not mended; it doesn't show in the films at any wind, since the sprays move a pixel or two and the pools are soft.
- **Rain doesn't lean with the gusts** crossing the land: left out, as asked. The rain's lean follows the mean wind as before (and a held Wind moves it). `weather-live`'s rain swings to its gusts by its own clock; to tie the two, its swing would read the gust at the viewer's feet from here (`wGust` at distance 0).
- **The far woods don't move** (beyond 1.3 km a tree is a few texels): the gusts' bands are the only wind out there, and they skip the woods.
- **A ground without a map shows the pale ring** at its lighter strength. A map mends it.
- **An idea found on the way:** the cloud shadows' edges have the same rim round near trees, from the same bend in the aux map's distance. With the wind on, the ground's own distance is already read (`wDepth`): the shadows could go by it.
- **Not checked:** on the desktop in the app, on battery, at 120 fps, on a second display, and for longer than 8 s at a time.

## Sources and licences

- **The photo the map is baked from:** Fort Ord National Monument, by Jesse Pluim, Bureau of Land Management, 5 May 2023 (7,379 × 4,541 px), already Weather's ground. Its page, https://commons.wikimedia.org/wiki/File:Fort_Ord_National_Monument_(52977782605).jpg, read 2026-12-08: "This image is a work of a Bureau of Land Management* employee, taken or made as part of that person's official duties. As a work of the U.S. federal government, the image is in the public domain in the United States." It was first posted to Flickr by blmcalifornia (https://flickr.com/photos/50976304@N07/52977782605) and "was reviewed on 9 February 2025 by FlickreviewR 2 and was confirmed to be licensed under the terms of the Public Domain Mark."
- **The wind map** is derived from that photo and its aux map by `windmap.py`: public domain, credited in `Resources/weather-credits.tsv`, whose rows Settings → About lists under Weather. Nothing was downloaded for it, so there are no originals to keep.
- **The motion's laws** are Canopy's (`docs/canopy.md`): leaf flutter from 1.35 m/s and foliage moving as about U^0.67 (Tadrist et al. 2018), a tree's deflection as the wind's speed squared (Jackson et al. 2021).
