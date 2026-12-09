# Weather: photographed grey skies

One of the looks built from Dave's picks of 2026-12-08 (`docs/weather.md`). Shown to everyone since 0.150.0 (2026-12-09, on Dave's word of the day before): it was hidden behind `WeatherScene.offers(.skies)` until then. Code: `Sources/Atrium/WeatherSkies.swift` (`PhotoSky`) and the two `// MARK: - Skies` sections of `Weather.swift`. Tests: `Tests/AtriumTests/WeatherSkiesTests.swift`.

## What it is

An overcast, rainy, snowy or stormy sky in Weather was a layer of computed noise. With this on it is a photograph of a real grey sky, one of three:

| Weather | Photograph | Drawn |
|---|---|---|
| Overcast | Stratocumulus: lumpy, with brighter gaps (Farmland Overcast) | 1.2 times as strong as photographed |
| Drizzle | Nimbostratus: a soft sheet (Mud Road) | 0.7: all but featureless, as stratus is |
| Rain | The same nimbostratus | 1.6 |
| Snow | The same nimbostratus | 1.1 |
| Thunderstorm | A heavy, lumpy base (Overcast Soil) | 3: a heavy overcast made dark, which Dave accepted |

Fog keeps the noise: it is inside the cloud, with nothing to see. Clear and partly cloudy days are untouched.

Only the photograph's light and dark are kept. Weather's own light colours it, so the same picture is right at noon, under a sunset, at night and in a flash of lightning. It drifts with the wind, faster up the screen than at the horizon. Each build starts at a part of the photograph of its own, and the view that turns to face the sunrise sees the other side of the same sky.

The dark shreds (scud) the mock-up drew under rain and storm are out, as Dave said: nothing of them is built, and there is no switch for them.

What Dave will see: overcast is the clear change (real cloud in place of streaks), storm next, rain a little, drizzle and snow hardly, which is right for them.

## Settings and stored values

None of its own: no row in Settings, nothing new stored, nothing fetched.

- Until 0.150.0 the grey kinds wore the photographs only with `unfinished` set, and `weather.without.skies` left the look out alone; neither is read for this any more.
- `weather.cloudSpeed` (existing, 1 to 15 times, standard 6): moves this sky as it moved the noise.
- `weather.seed` (existing, tests and snapshots only): pins the part of the photograph a build starts at, as it pins the cumulus.

## How it works

**The pictures** (`docs/weather/skies-bake.py`). Each is the low band of one 8k sky panorama: the whole horizon round by 0 to 45° up, 4096 × 512 with the first column again after the last (4097 wide), so the join is filtered like any two columns and there is no seam. What is stored is the sky's *structure*: its luminance over its own smooth trend (a blur of 5° up and 20° round, in logs), about 1, as a grey JPEG at 127.5 to the unit, horizon in the bottom row. The trend takes out the photographer's Sun side, the brightening toward the horizon and the exposure, which Weather puts back for the hour. The brightest gaps are eased in under 1.7. Under the panorama's land (4° in Farmland Overcast, 5.5° where its trees stand; 1.5° in the two sky-only ones) the eight degrees over it are drawn down to the horizon, stretched to fill, so the picture is cloud to its foot whatever horizon the ground gives it. The top five degrees fade to plain, since the shader holds anything above 45° to the top row.

**The lookup.** The picture is mapped by direction and fixed to the world: across by bearing, up by elevation. So its perspective is the photograph's own, and nothing is assumed about the skyline: the sky is drawn to the horizon and the ground covers what it covers (checked over a flat ground, `flat=1` below).

**The light** is the sky shader's own. `WeatherScene.skyShader` is now joined from five parts (`skySource`: `start`, `density`, `light`, `lumps`, `end`), the same lines in the same order, so the noise sky's source is byte for byte what it was. `PhotoSky.shader` joins `start + its own density + light + its own lumps + end`: the photograph only replaces where the layer is (`density`: `d`, `du`, `ds`) and how its underside varies (`lumps`: `base` and `flashTex`). Every other line is shared: the layer's light and the CIE overcast gradient, the sunset under the deck, the far fade into the horizon's grey, the pale-sliver fix of 0.145.1 (the lowest two degrees), lightning, fog, the night's blue and the tone curve. A fix to one sky reaches both. By night the structure is turned over (`1/structure`): a deck lit from below by towns is brightest where it is thick. The storm is drawn strongest, so its thickest hundredth is 3.5 times the deck's own grey by night (overcast's 2.3, rain's 1.4): a pale bank in a dark sky, about 55 of 255 against 25.

**Strength.** `structure = pow(raw, K) / NORM`, K from the table above. A power of something spread about 1 has a higher mean, so `NORM = 1 + K(K−1)/2 · spread²` takes it back out and a stronger sky is no brighter.

**The motion** (`PhotoSky.drift`). A flat deck moves fast overhead and hardly at all on the horizon. Each point of the view is taken to where it lies on the deck (`rd.xy / rd.z`, in heights of the deck's base), moved against the wind, and looked up where the photograph saw that point. Moved far, the photograph leans over, so there are two copies half a cycle apart: each travels `span` = 0.9 base heights, upwind to downwind, weighing `sin²` of its place in its life, and starts again upwind while it weighs nothing. Each is the photograph as it was taken at the moment it is the only one showing. This is the gentler of the mock-up's motions, which Dave picked: no more of the true shear is kept than lets a copy live `cycle` = 170 s (`kept = min(1, span / (rate · cycle))`), so a fade between the copies comes every 85 s at the fastest; the rest of the wind's travel across the view is a plain turn of the whole sky about the zenith, at the true rate for cloud 4.6° up (`reference` = 0.08). At Weather's locked wind (15 km/h) and the standard Cloud speed (6×), a third of the shear is kept (0.35).
- The rate is the noise deck's: `wind / 3600 · 0.6 · cloudSpeed` km/s over the deck's base height.
- Each copy's place is added up step by step, so a wind that veers never jumps the picture, and the turn uses the wind across the view as it is now, so it is right for the view facing east at dawn too.
- It runs with the wind, like the cumulus and the rain (the fault of 0.145.4 was the noise running against it): `weatherSkiesDriftWithTheWind`.
- Far off the two copies are nearly the same clouds and add as they are; overhead they are different clouds, and their mix is scaled to be as strong as either (`1/√(w² + (1−w)²)`).

**Where it starts.** A `PhotoSky` takes a random bearing and a random place in its cycle when it is made. One is made when a grey kind is first built and kept while the scene is built again for the same weather (the turn at dawn, heavier rain, a resize), so those never jump it. Another kind of weather, or a new scene (the 12-hour refresh, a relaunch), makes another. The turn carries the view on round the photograph all day as well: a whole turn in about two and a half hours at the locked wind.

**Uniforms.** Two: the picture (`u_photo`) and one 3 × 3 matrix (`u_photoMove`: each copy's place and weight, the turn, the mix's strength, and the broken layer's threshold). A solid deck hides the stars and the cirrus, so its source `#define`s their uniforms away (`u_stars`, `u_turn`, `u_high`, `u_highCol`, `u_cirrusDrift`) and doesn't pass them, nor `u_drift`: 25 uniforms against the noise sky's 29, which leaves another look room. The broken layer keeps the stars and cirrus: 30, the most a shader has been seen to take. It compiles and draws (checked), but nothing more fits there without packing two into one.

**Loading.** The texture is made from its file's name, so nothing is read until asked for, and `preload` asks at once on a thread of SpriteKit's while the rest of the scene is built. It is shared (`sharedTexture`) between a display's scene, Settings' copy and a crossfade, and let go with the last.

## For the mostly cloudy sky

For `weather-live`'s broken layer behind its cumulus. A `PhotoSky.Look` has a `cover`: 1 is the solid deck, less is a broken layer covering that share of the sky, with the sky, the stars and the cirrus between.

To give a kind of weather one:

1. In `Conditions.photoSky` (the second `// MARK: - Skies` in `Weather.swift`) return a look with a cover, from the report: `.init(photo: .stratocumulus, strength: 1.2, cover: cloudCover / 100)`.
2. Give that kind a cover above 0 in `Conditions.clouds`: the sky shader draws no layer at all at `u_cloud.x == 0`, which is what clear and partly cloudy have. Its `deck` value (0 heaped, 1 a sheet) sets how the shared lines light it; overcast's 0.75 is what the pictures below used.

That is all: the scene makes the layer, a change of cover in a later report eases in over about a minute (`take` passes it on, nothing is rebuilt), and crossing between broken and solid rebuilds, since they are two shader sources.

How it is drawn: the layer is cloud where the photograph is dark and opens where it is brightest, `d = smoothstep(gap + 0.08, gap − 0.04, raw)`, with `gap` the structure that `cover` of the photograph's sky is darker than (measured by the bake at 50, 60, 70, 80, 90 and 95%, straight lines between). It moves as the solid deck does.

What to know before leaning on it:
- Renders at 50, 70 and 85% under overcast's light look like a broken stratocumulus sheet with blue between, and hold at dusk and by night. The cloud's bodies are flatter than a photograph of broken cloud and the edges carry a bright rim (the shared `thin` term). The two edge widths above are the first thing to tune.
- `du` and `ds` are set to `d` (ponytail: no second and third look-up toward the top and the Sun), so the layer has no lit tops or self-shadow of its own. Under a deck's light that is right; for heaped light (`deck` near 0) it will read flat.
- More cover shows near the horizon than the number says, as in a real sky seen at a slant.
- Under 50% and over 95% the threshold runs on past the measured points on the same line.
- Try it without touching the scene: `cover=0.7` in the looks tool below.

## Cost

Per frame at 3024 × 1964 in the render test (debug build, `SKRenderer`, mean of 30 frames, this Mac), the noise deck then the photograph, both in one run on the final code, over the hours rendered (noon, sunset, night, and dawn where there is one):

| Weather | GPU before | GPU after | CPU before | CPU after |
|---|---|---|---|---|
| Overcast | 0.45 to 0.51 ms | 0.42 to 0.50 | 0.37 to 0.42 | 0.40 to 0.43, once 0.82 |
| Drizzle | 0.80 to 0.81 | 0.76 to 0.78 | 0.41, once 0.69 | 0.39 to 0.49 |
| Rain | 0.80 to 0.81 | 0.76 to 0.77 | 0.40 to 0.43 | 0.38 to 0.48 |
| Snow | 1.11 to 1.15 | 1.08 to 1.14 | 0.42 to 0.46 | 0.40 to 0.50 |
| Thunderstorm | 0.77 to 0.78 | 0.73 to 0.75 | 0.41 to 0.43 | 0.43 to 0.47 |

Two look-ups of one picture replace six of the noise, so the GPU's share is the same or a little less. The CPU's is the same within what a run varies by (0.1 ms; the two odd ones, one on each side, came with other sessions' builds running beside the test). All of it is well inside 2 ms and 2 ms.

- **Memory:** 8.4 MB of texture for the one photograph showing (4097 × 512 as RGBA; measured 8.2 to 8.5 MB). At full size (8192 × 1024, 33.6 MB) the sky couldn't be told from it at 100% on a 2x render, side by side, so it stays half size.
- **In the app:** 427 KB for the three pictures.
- **Building a scene:** making a `PhotoSky` and its shader takes 1.6 ms of the main thread (debug). Its picture is decoded off it, in 7 to 10 ms (17 to 21 for the first of a run, its file read cold). Made the plain way (`SKTexture(image:)`) it was decoded on the spot, 9.5 ms of the main thread, which is why it is made by name. Scene build times were the same before and after (290 to 340 ms in debug).
- **The first frame ever** of each kind compiles its shader, about 150 ms, as the noise sky's does at each new screen shape; after that 6 to 9 ms. The five kinds are five sources (the strength is written into the source).
- With the look off nothing is made, loaded or compiled.

## In motion

Nobody had watched the mock-up move. Clips at real pace, Cloud speed 6×, 15 km/h, 1512 × 982 (in a scratch folder: they go when it does, and the looks tool below makes them again):

- `/private/tmp/claude-501/s/760746316462/scratchpad/weather-skies/movie1/overcast-4min.mp4`: overcast, the locked wind, left to right and a little away
- `/private/tmp/claude-501/s/760746316462/scratchpad/weather-skies/movie2/storm-4min.mp4`: the storm, the same wind
- `/private/tmp/claude-501/s/760746316462/scratchpad/weather-skies/movie2/overcast-wind-away-3min.mp4`: overcast in a wind blowing straight away from the viewer

What the frames show (contact sheets every 20 s, and stills at 3024 × 1964 with one copy alone and with both equal):

- The sky slides steadily to the right at every moment of the cycle, 3.3 px a second at the top of a 1512 px screen, 2.6 in the middle and 2.1 just over the hills, measured by matching frames 5 s apart every 10 s, the same in the storm. No jump and no reversal anywhere in four minutes.
- In the wind blowing away the cloud sinks toward the horizon and closes on the point ahead, as a deck leaving does: the top of the screen moves down 0.7 px a second in the middle, and down and inward at its sides (1 px a second), half that lower down.
- In a still taken at the middle of a fade I couldn't find a doubled edge, in overcast or in the storm, in a wind across the view or one blowing straight away. The far bands are long and lie along the wind, so the two copies of one overlap along its length.
- What the fade does do: the sky stays the same sky. Each low band glides right for forty seconds, then its leading tip softens while the same band comes up about 9% of the screen's width behind it. Over four minutes the picture has crept only 15% of the screen to the right (the turn), though it never stops moving. Watched closely for minutes, someone could see that the clouds never leave. At a glance it reads as cloud drifting.
- The sky's contrast breathes by 15 to 20% over each 85 s, mostly from what part of the photograph each copy shows.

My reading: not a fault at a wallpaper's pace, but it is a treadmill, and Dave should watch the clip before it is unhidden.

## How to check

Everything through `./test.sh`, from the worktree, one run at a time.

```sh
./test.sh WeatherSkies        # the look's tests
./test.sh WeatherT            # the wallpaper's own
```

- `weatherSkiesAreWornByTheGreyKinds`: the five grey kinds wear a photograph and fog and the blue days don't, with `unfinished` set or not.
- `weatherSkiesKeepTheirSkyThroughARebuild`: heavier rain builds the scene again and keeps the sky; another kind wears another; a blue day none.
- `weatherSkiesDriftWithTheWind`, `weatherSkiesMoveTheSameAtAnyFrameRate` (15 and 120 steps a second land in the same place; a copy only starts again while it weighs nothing, in a veering wind), `weatherSkiesBrokenLayerClosesWithCover`, `weatherSkiesPicturesAreThereAndCredited` (prints the main thread's share of making one, and the decode).

**Pictures**, any number in one queued run, each at a pinned moment so the same look matches to the byte on another day (its line ends in a hash of the pixels):

```sh
SKIES_DIR=/some/dir SKIES_LOOKS="overcast:weather.lock=3,hour=12,weather.seed=3,unfinished=1;storm-dusk:weather.lock=8,hour=16.4,seconds=2.5,weather.seed=3,unfinished=1" \
    ./test.sh --filter weatherSkiesLooks
```

A look is `name:key=value,…`. `hour` (12), `seconds` before the picture (4; 2.5 for a storm stays ahead of its first lightning), `png=1`, `w`, `h`, `scale`, `movie=<seconds>` with `fps`, `cover=0.7` (a broken layer), `flat=1` (a flat ground), `code`, `wind`, `from` (weather in a wind of one's own); any other key is a setting, put back after. `hour=7.2` faces the sunrise, 16.4 is sunset, 22 night. `weather.lock`: 3 overcast, 4 fog, 5 drizzle, 6 rain, 7 snow, 8 thunderstorm.

**Hidden means unchanged.** 20 looks were rendered at 3024 × 1964 on main's code and again on this branch with `unfinished` unset, and the hashes of their pixels compared: all the same. They are the eight kinds at noon; partly cloudy, overcast, drizzle, rain, snow and the storm at sunset; overcast, rain, snow and the storm at night; overcast and the storm at dawn, facing the sunrise. Two were rendered twice in each run, to show a render repeats. With `unfinished` set and `weather.without.skies=1` overcast is the same picture too, and fog and the blue days don't change with `unfinished` set.

**Murmuration** shares `WeatherSky.swift`, which this look doesn't touch. Rendered with its flock and its evening pinned (`MURMURATION_SEED=7 MURMURATION_EVENING=0.4 SNAPSHOT_SCENE=Murmuration ./test.sh --filter everySceneRenders`) on main's code and on this branch, all 5,939,136 pixels are the same, and `./test.sh Murmuration` passes. Without the evening pinned two renders of the same code differ, so pin both.

**The bake:** `python3 -I docs/weather/skies-bake.py <folder of the three 8k .hdr> Sources/Atrium/Resources` (numpy, Pillow, ffmpeg). It prints each sky's spread and quantiles, which `PhotoSky.Photo` holds.

## Shortcuts

- The photograph stops at 45° up and its top five degrees fade to plain. A landscape screen's top is 24° up (27° at 4:3) and never sees that; a portrait display's top is 47° up, and its top ninth shows the deck fading to plain.
- The broken layer's `du = ds = d`, its straight-line threshold, and its 30 uniforms (above).
- One picture per kind: two rainy days in a row are the same sky at another bearing.
- By night the pale bank is the photograph's darkest cloud turned over, as strong as the day's bright gaps. If it reads as a break in the cloud, the storm's night wants a gentler strength than its day.
- The motion's far field is carried by the turn alone in the long run, so a wind blowing straight at the viewer moves the sky and never changes it.
- The strength is written into the shader's source, so each kind compiles its own.

## Dave's feedback

- 2026-12-08, of overcast on his desktop (0.149.1), minutes after it was put there: "tested the new overcast, looking great". He didn't say how long he watched it, nor anything of the storm, the rain or the night. Still hidden: unhiding waits on his word.
- 2026-12-08, an hour later: "unhide the skies once the rest of weather is in". So the skies are unhidden (`.skies` taken out of `WeatherScene.Unfinished`, the hidden half of its test with it, a minor version) when the rest of his Weather picks have reached main: the mostly cloudy sky and the showers, and the six places still being built. The other looks stay hidden until he says so of each.
- 2026-12-09: done, as 0.150.0, with the mostly cloudy sky, the showers and six more places on main (Denali's valley waits on his choice of photograph). "Hidden means unchanged" under How to check is the record of how it was hidden, not of how it is now: overcast, drizzle, rain, snow and thunderstorms are a new picture for everyone. He had seen overcast alone on his desktop; what he has not judged is under Still open.

## Still open

- Dave has seen overcast and called it great (above); whether he watched it long enough to meet the treadmill (In motion) isn't known.
- The broken layer has only been drawn under overcast's light, by a test's subclass: no weather asks for it yet. Its look under `weather-live`'s own light is theirs to tune.
- The menu's tile, the site's loop and the README's pictures of Weather show the old grey sky, if any of them shows a grey day.
- Cost is measured in the debug render test only, not live on the desktop (`LIVE_COST`), and not in a release build.

## Sources and licences

All three are CC0, from Poly Haven. Each one's page was read on 2026-12-08, and each shows "CC0 License" beside its authors:

| Picture | Panorama | Authors, as its page gives them | Page |
|---|---|---|---|
| `weather-sky-stratocumulus.jpg` | Farmland Overcast | Grzegorz Wronkowski | https://polyhaven.com/a/farmland_overcast |
| `weather-sky-nimbostratus.jpg` | Mud Road (Pure Sky): "Edited sky-only version of Mud Road." | Sergey Rudavin (original), Jarod Guest (sky edits) | https://polyhaven.com/a/mud_road_puresky |
| `weather-sky-base.jpg` | Overcast Soil (Pure Sky): "Edited sky-only version of Overcast Soil." | Sergej Majboroda (original), Jarod Guest (sky edits) | https://polyhaven.com/a/overcast_soil_puresky |

The licence, from https://polyhaven.com/license:

> Our assets are all licensed as CC0, which is effectively Public Domain even in jurisdictions that do not support the Public Domain.

> You can use our assets for any purpose, including commercial work. You do not need to give credit or attribution when using them (although it is appreciated). You can redistribute them, share them around, include them when sharing your own work, or even in a product you sell.

They are credited all the same, in Settings → About → Weather, which lists `Resources/weather-credits.tsv`.

The originals, the 8k Radiance files, are not in the repo. They were fetched from `https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/8k/<name>` and are kept in `~/Development/atrium-weather-sources/skies/` (outside the repo, moved there from the build's scratch folder on 2026-12-08; fetch them again by these hashes if it is gone), with the pages as read beside them in `pages/`:

| File | Bytes | SHA-256 |
|---|---|---|
| `farmland_overcast_8k.hdr` | 101,430,331 | `261436234ade960973f67b08f95484081e5ee64e6e1bef2774df5b7b62c7d266` |
| `mud_road_puresky_8k.hdr` | 58,697,354 | `fe64758b66ed2f5b85aa2d2341f59f0ad4da3f1cfad238906a2b9bed6f5f1842` |
| `overcast_soil_puresky_8k.hdr` | 59,735,239 | `bacac45822cecfd5f22135d96d85e0f6be07220f54a08b4d7ed730715040edd3` |
