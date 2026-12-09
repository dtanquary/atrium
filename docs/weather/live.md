# Weather: skies from the live report's numbers

Weather went by the report's weather code alone: one rain for "moderate rain", one air for every clear day. These
looks draw the numbers that come with the code. Dave picked them from the mock-ups on 2026-12-08 ("more skies add it I
love the higher fidelity skies"; `docs/weather.md`, Dave's feedback and decisions).

**Hidden as unfinished.** Each look is drawn only while the `unfinished` default is set and `WeatherScene.offers` says
so (`WeatherScene.Unfinished`: `rate`, `haze`, `cover`, and later `showers`). Without it Weather draws pixel for pixel
as it did, lists the same Settings rows and asks the report for the same fifteen numbers (Checking it, below).
`defaults write com.dtanquary.atrium weather.without.rate -bool true` (or `.haze`, `.cover`) leaves one out alone.

| Look | Gate | State |
|---|---|---|
| Rain and snow by how hard they fall | `rate` | built 2026-12-08 |
| Haze by the reported visibility | `haze` | built 2026-12-08 |
| A mostly cloudy sky (cumulus in front of a broken layer) | `cover`, on the photographed skies (`skies`) | built 2026-12-08 |
| Sunshine and showers, with a rainbow | `showers` | not built yet |

The code is `Sources/Atrium/WeatherLive.swift` (the mappings from the report's numbers to what is drawn, and the two
shaders), one section of `Weather.swift` (`// MARK: - Live`, the scene's state), and a `haze` argument to
`SkyLight.bake` in `WeatherSky.swift`. The tests are `Tests/AtriumTests/WeatherLiveTests.swift`.

## What you see

- **Rain** is drawn by its rate in mm an hour, not by its code's light, moderate or heavy. Drizzle (0.2 mm/h) is a few
  fine short dashes that drift on the wind, and the hills stay plain. Rain (2 mm/h) is more of them and longer, and
  the far ridges go soft. Heavy rain (8 mm/h) has long streaks among the fine ones and the far ridges are gone. A
  downpour (25 mm/h and up) is long bright streaks, more of them where a sheet is crossing, and only the near slopes
  are left. The streaks lean by the wind and swing further over in its gusts.
- **Snow** is drawn by its rate in cm an hour and by the air's temperature. In hard cold (−12 °C) the flakes are fine
  powder, many and slow; near freezing they are big wet flakes, fewer and falling faster. Flurries (0.1 cm/h) are a
  few flakes with the far ridge plain behind them; heavy snow (4 cm/h and up) is thick with flakes and takes the far
  ridge and softens the middle one, but never whites the picture out.
- **Haze** follows the visibility on clear, partly cloudy and overcast days. Where 40 km or more is reported the air is
  the clear air Weather always had. An ordinary 22 km softens the far ridges a little and pales the sky toward the
  horizon. At 10 km the ridges are pale shapes, the sky is milky, the cumulus fade into it with distance, and a low
  Sun stands in a wide gold glow with the valley lit under it. Below 10 km the haze turns from the sky's colour to
  mist, and at 1 km the ground is drawn exactly as fog draws it. By night the stars and the Moon dim with it.
- **A mostly cloudy sky.** The report's code is only a threshold on its cloud cover: "partly cloudy" from 50% and
  "overcast" from 80%, so 50 to 79% was the same blue sky with the same dozen cumulus, and at 80% it jumped to a solid
  grey ceiling. Now, from half the sky to 95%, a layer of broken cloud stands behind the cumulus: nothing of it at
  50%, a wisp at 51, a first thin white patch by 55, bands of it with grey cores at 70, most of the sky with blue
  showing between at 90. It is the photographed stratocumulus (`docs/weather/skies.md`), open where the photograph is
  bright, and it drifts with the wind as that sky does. The hills stay sunlit under a little of it and go more
  evenly lit as it closes. A low Sun lights it gold, sunset rose and then dusky, and by night it is a shade against
  the stars, which show in its gaps. From 95% the sky is the solid deck it was. An "overcast" that is high cloud
  alone (8% of overcast hours over 92 days, by the review's count) is no longer a low grey ceiling: it is the cirrus
  with blue behind it, over a few cumulus.
- **A new report eases in** over about a minute: the streaks thicken, the hills fade, the haze deepens, the layer
  spreads or opens. Nothing is built again and nothing jumps. Only another kind of weather (rain turning to snow, a storm arriving) crossfades to a
  new scene, as before.

### To try it
With `unfinished` set the looks are on. Settings → Weather → Drizzle, Rain, Thunderstorm or Snow shows each at a
standard rate (below), and Mostly cloudy, a new pick at the end of that menu, shows the broken layer at 75% (with
Preview a time of day for its sunset and its night). Four numbers can be pinned to see the rest without waiting for
the weather; they count only while a look is offered, and nothing in Settings sets them:

```sh
defaults write com.dtanquary.atrium weather.rate -float 25        # mm of rain an hour (or cm of snow): 0.2, 2, 8, 25, 60
defaults write com.dtanquary.atrium weather.temperature -float -12 # °C, for snow's flakes: -12, -6, -2, 0.5
defaults write com.dtanquary.atrium weather.visibility -float 8   # km, on a clear or cloudy day: 40, 22, 10, 5, 2
defaults write com.dtanquary.atrium weather.cover -float 60       # % of sky, at Mostly cloudy: 50, 52, 55, 60, 70, 80, 90, 94
defaults delete com.dtanquary.atrium weather.rate                  # and the others, to go back to the report
```

## How it works

### Rain (`WeatherLive.rain`, `rainShader`)
- **Five layers of streaks**, each a size of drop at a distance: layer 0 is fine, short and slow (cells 5 pt across,
  falling 200 pt/s), layer 4 long, wide and fast (cells 36 pt across and 400 tall, 1700 pt/s). A layer's grid and its
  speed never change. The rate only sets what share of each layer's cells hold a streak, and a streak's length, width
  and brightness, by a table at 0.2, 2, 8, 25 and 60 mm/h read by the rate's logarithm (`WeatherLive.rains`). So as a
  rate eases to another no streak moves: more of them appear. (The mock-up scaled the grid itself by the rate, which
  could not ease: every streak would have moved each frame.) The table is a look, set against the mock-up's tiles; the
  physics behind its direction is that harder rain is bigger drops falling faster.
- **Sheets:** above 2 mm/h the share of cells varies across the picture by a slow noise that leans as the rain does
  and crosses with the wind, 0.4 of the way at 8 mm/h and fully at 60: from 0.7 of the table's share in a lull to 1.9
  in a sheet (a lull is still rain: at 0.4 it was thinner at 60 mm/h than light rain is). The same noise thickens a
  film over everything, for the rain too far off to see as streaks, a tenth of the picture at most: at a fifth, a
  sheet at 60 mm/h stood in the sky as a blue wedge with an edge.
- **The hills fade** by rain's own extinction, 0.25·R^0.63 per km (`rainExtinction`), drawn as the fog the sky and
  ground already draw (`rainVeil` → `u_fog`): 0.19 at 0.2 mm/h, 0.71 at 2, 1.34 at 8, 1.9 at 25. Settings' Drizzle,
  0.3 mm/h, comes out at 0.25, which is what drizzle always had. **A thunderstorm keeps the veil it had** (0.25),
  whatever its rate: a thicker one covers the bright band under its base, which is the storm's picture, and carried
  that band's colour higher up the sky. Its streaks and sheets go by the rate like any rain's.
- **A thick veil is the deck's own grey** (`WeatherLive.veiled`). The sky and the ground draw a veil in the colour of
  the horizon in each column, and under a deck a twelfth of that is still the clear sky beyond it: right for the thin
  veil rain had, but at 8 mm/h the veil is most of the picture, and with the Sun low it stood pale and pink in a
  pillar over the Sun, far lighter than the cloud it fell from. So rain and snow by rate build the sky and the ground
  from a second source in which the veil, from 0.35 to 0.5 of `u_fog` (where the ground's fog bank comes in), turns to
  1.7 times the deck's grey, the same right across: about what it came to at noon, so noon looks as it did, and rain
  at dusk is dark and even. One line differs in each shader, and a test checks both were found.
- **Lean and gusts:** the lean is the wind across the view over 8.5 m/s, at most 1.2 (50° from upright), and the fine
  layers, which fall slower, lean up to 1.8 times as far. The wind swings between its mean and the reported gusts
  (`WeatherLive.gust`, a gust every twelve seconds or so, some missed), a whole number of swings to the hour so the
  clock's wrap is no jump.
- **The rate** is the report's rain and showers for its last 15 minutes times four (or its total precipitation, if
  that is more). Where the report has none, because the kind was picked in Settings or the code speaks for the hour
  before, a standard by the code: drizzle 0.15, 0.3 or 0.6 mm/h for light, moderate or dense; rain 1.2, 4 or 12; a
  thunderstorm 6, or 15 with hail (`Conditions.rate`).

### Snow (`WeatherLive.snow`, `snowVeil`, `snowShader`)
- The shader is the one snow always had, five depths of flakes, with three things given to it: a flake's size, the
  share of cells that hold a flake, and how far the snow has fallen and drifted (added up on the CPU, so a change of
  speed or wind moves nothing at once).
- **Size by temperature:** 0.55 of the old flake at −12 °C and colder, 0.7 at −6, 0.9 at −2.5, 1.3 at +0.5 and warmer,
  after the sizes Rain on Glass uses (`GlassWeather.flakeSize`, Stewart et al. 2015: 2 mm crystals in hard cold, 8 mm
  wet clumps at freezing), drawn over a narrower range than the true one, since a true 2 mm flake at this scale is
  less than a pixel. No flake is drawn smaller than 0.65 pt. Fall speed goes with size: 0.72 of the old at −12 °C,
  1.3 times it at +0.5.
- **Amount by rate:** 0.45 + 0.5·log10(rate / 0.1 cm/h), between 0.3 and 1.4, times 1.45 − 0.45·size: the same snow
  as smaller flakes is more of them.
- **The veil** is a table: 0.12 at 0.1 cm/h, 0.22 at 0.5, 0.32 at 1.5, 0.45 at 4, 0.55 at 8 and beyond (the codes gave
  0.22, 0.28 and 0.35). It is a look and not a measurement: observers grade snow by visibilities of a kilometre and
  less, and the mock-up drew that, which hid the hills in the same white at every rate (Dave: "not as the mock-up
  showed it").
- **Snow that reports no temperature** (Settings' Snow, whose report says 15 °C) is drawn at −2 °C. The standard rates
  are 0.3, 1.2 and 3 cm/h for light, moderate and heavy.
- **Against the snow it replaces** (rendered at one snow depth, 2026-12-08): flurries leave the far ridge clear where
  the code's light snow hazed it and fell as thickly as moderate; moderate snow at −3 °C is close to what it was;
  heavy wet snow has plainly bigger flakes and a nearer horizon; powder at −12 °C is plainly finer. I judged it better
  at every rate I rendered, so snow goes by its rate, not by the flake's size alone.

### Haze (`WeatherLive.air`, `hazed`, `through`)
- **The mapping.** The reported visibility is drawn doubled (Dave's pick: reports run low, 22 km on an ordinary day,
  which drawn straight was hazier than Weather had ever looked). The air's extinction is Koschmieder's 3.912 over
  that distance, per km. 40 km reported is 0.049, the 0.05 Weather always drew, so 40 km and beyond is clear air.
- **On the ground** it is the ground shader's own haze (`u_haze`, which was fixed at 0.05), so it works by each
  ground's own distances and costs nothing: 0.089 at 22 km, 0.196 at 10 km, never more than 0.2.
- **In the sky** it is drawn into the sky's bake, once a minute on the CPU (`SkyLight.bake(haze:)`), not in the
  shader: each pixel goes toward its column's light at the horizon low down and its own light brightened higher up,
  with up to half the colour taken out (a tenth at the horizon, so a low Sun's haze stays gold), by how much hazy air
  the line of sight crosses (a 1.2 km deep layer). Where that would be brighter than the bake can hold, it is dimmed
  whole, not clipped colour by colour, which turned the glow white.
- **The Sun's disc, the Moon and the stars** dim by the same air (`through`), and the **cumulus** fade into the haze
  sooner with distance (their `a_far`).
- **Meeting fog.** Fog at a kilometre is drawn far thinner than a kilometre's visibility is, so haze cannot go on
  thickening down to it. From 10 km reported the ground's haze hands over to mist (`u_fog`, by fog's own curve,
  1.6 − 0.4·log10(metres)): at 1 km the haze is back at 0.05 and the mist is 0.4, which is exactly how fog is drawn at
  1 km. A test checks that what is left of a hill 3 km and 10 km off never grows as the visibility falls. What still
  changes when the code turns to fog is fog's own sky (its low deck) and its banks in the valley, by the 4 s crossfade
  every change of kind has.
- **Only in dry weather.** In rain, snow and fog the reported visibility is their own doing, and they draw it
  themselves; haze stays at clear air there.
- **Why the mock-up's haze cost 0.15 ms under cloud:** it paled the sky in the sky's shader, two more reads of the sky
  and the arithmetic for every pixel of sky. Baked, it costs the frame nothing (Cost, below).

### A mostly cloudy sky (`Conditions.brokenSky`, `brokenLook`; `WeatherLive.layerCover`, `layerClouds`, `softEdged`)
Built on the photographed sky's broken layer (`PhotoSky.Look.cover`; `docs/weather/skies.md`, For the mostly cloudy
sky), so it needs the photographed skies offered too: without them (`weather.without.skies`) the sky is today's.

- **Which skies.** Codes 2 and 3 whose **lower cloud** is under 95% of the sky. Lower cloud is the report's low and
  middle cloud together, `1 − (1 − low)(1 − mid)`, and never more than its whole cover; a report without them (a pick
  in Settings, the cover pin) counts all its cloud. How much layer there is runs from 0 at 50% to 1 at 95%
  (`brokenSky.layer`). A code 3 under 95% is drawn as partly cloudy weather is (cumulus, cirrus, stars) with the layer
  behind; from 95% it is the overcast kind, untouched. The cumulus are as many as the lower cloud asks, by the count
  partly cloudy always used.
- **Nothing at 50%.** The photographed sky opens its layer where the photograph is brighter than a level it takes
  from the cover it is asked for. The cover asked is not the share wanted: with a soft edge cloud shows from well
  above that level, so the covers were measured. Sixteen covers from −4 to 0.95 were rendered at noon in December and
  in June, and the share of the sky's pixels (the top 42% of the picture) that the layer changed was counted, by 10
  of 255 and by 40, the two averaged: 0 at −1.2, 0.02 at −0.9, 0.09 at −0.6, 0.23 at −0.4, 0.42 at −0.2, 0.57 at 0,
  0.65 at 0.2, 0.73 at 0.5, 0.80 at 0.95 (the cumulus in front hide the rest). `layerCover` is the table of covers at
  which that share is 0.8 of the layer wanted, and at no layer it asks for −1.9, where the level is under anything
  the photograph holds: nothing is drawn. The table belongs to this edge and these lines of `PhotoSky`'s: change
  either and it wants measuring again.
- **A soft edge.** The photographed sky's broken layer came with an edge 0.12 of the photograph's structure wide, and
  every patch was one flat grey with a bright line round it. `softEdged` rewrites that one expression in the sky's
  shader source to 0.55 wide (from nothing 0.35 above the level to all of it 0.2 below), so a patch is thin and
  white at its margins and grey only in its core. It is done to the source text, as `veiled` is, so
  `WeatherSkies.swift` is untouched; a test fails if the expression it looks for is no longer there. The two lines
  of `addSky` that dressed the sky in a photographed one and in the veil are now `dressSky`, so that the same
  dressing can be done again when a layer comes or goes.
- **Thin, then thicker** (`layerClouds`): the layer's thickness runs 0.5 to 0.9 and how much of a deck it is lit as
  0.15 to 0.4, so a little of it is white heaps and most of it is nearer the grey of the deck it becomes. The
  shader's own cover is only ever above 0 (0.01 at no layer), which is what has it draw a layer at all.
- **No uniform added.** The broken sky's shader has the 30 it came with, and the land's is not touched.
- **The light.** The scene keeps how much layer is drawn just now (`layer`) and eases it to the report's with the
  20 s time constant the photographed sky eases its own cover by; while it moves the light is set again each frame
  (0.07 ms more of CPU a frame for about three minutes after such a report). Under the layer the ground's light is
  more even by 0.55 of it (`shade`), on top of the 0.2 of the cover that partly cloudy always had. A low Sun's light
  on the layer is washed of its colour by 0.4 to 0.9 (times the 0.75 a deck's is): left as a thin deck's it was the
  rust-brown at sunrise and maroon at sunset that the overcast sky was cured of.
- **It comes and goes in place** (`relayer`, `dressSky`, `settle`). Up to half the sky of lower cloud the sky wears
  the shader it always did and costs what it did. A report that first has a layer gives the sky's own sprite the
  photographed sky's shader, with the layer at nothing, and it eases in from there; a report with none again eases
  it out, and when the last of it has gone the sprite gets its shader back. Nothing is built again either way, so
  the cumulus stay where they are: more of them form, or the oldest dissolve, as with any change of cover. Only
  crossing 95% builds the scene again with a 4 s crossfade, as another kind of weather does: the solid deck is the
  overcast kind, with no cumulus and no stars.

### The report
- Rain and snow by rate keep the report's rain, showers, snowfall, precipitation and gusts (and the temperature in
  snow) through `drawn(_:)`, only in weather that is falling and only while the look is offered: a dry day's report
  that differs in those alone is still no change.
- **Low and middle cloud** (`cloud_cover_low`, `cloud_cover_mid`; `Conditions.lowCloud`, `.midCloud`, nil where a
  report has none) are asked for in the same one request, only while `offers(.cover)`, for the mostly cloudy sky's
  lower cloud. Open-Meteo counts a request by its numbers, a tenth of a call for each beyond ten:
  the fifteen it always asked for are 1.5 calls, the seventeen are 1.7.

## Settings and stored values
No new rows. `weather.lock` keeps its meanings, 0 to 8, and while the mostly cloudy sky or the showers are offered its
menu has two more picks after them: **9, Mostly cloudy** (code 2 at 75% cover) and **10, Showers** (code 81 under 70%;
until that look is built it is drawn as moderate rain). A 9 or 10 stored and then read with the looks hidden is held
to the menu's last pick, Thunderstorm, as any knob's value is held to its range. `weather.rate`, `weather.temperature`,
`weather.visibility` and `weather.cover` are the pins above, read only while a look is offered and written by nothing
in the app.

## Cost
Per frame at 3024 × 1964, `weatherLiveLooks` on 2026-12-08: medians of three, a debug build, other sessions at work on
the Mac. "Off" is `unfinished` unset, the pictures as they were.

| Look | CPU ms off → on | GPU ms off → on |
|---|---|---|
| Clear, 22 km | 0.45 → 0.43 | 0.45 → 0.39 |
| Clear, 8 km | 0.45 → 0.45 | 0.38 → 0.38 |
| Clear, 8 km, low Sun | 0.41 → 0.46 | 0.37 → 0.40 |
| Partly cloudy, 12 km | 0.56 → 0.53 | 0.62 → 0.59 |
| Overcast, 5 km | 0.41 → 0.40 | 0.47 → 0.48 |
| Clear night, 12 km | 0.40 → 0.45 | 0.54 → 0.55 |
| Drizzle, 0.2 mm/h | 0.55 → 0.54 | 0.81 → 0.96 |
| Rain, 2 mm/h | 0.52 → 0.64 | 0.81 → 0.96 |
| Rain, 8 mm/h | 0.63 → 0.58 | 0.80 → 0.95 |
| Rain, 25 mm/h | 0.54 → 0.57 | 0.81 → 0.95 |
| Thunderstorm, 16 mm/h | 0.63 → 0.60 | 0.80 → 0.95 |
| Snow, 0.5 cm/h at −8 °C | 0.65 → 0.57 | 1.13 → 1.11 |
| Snow, 4 cm/h at +0.5 °C | 0.60 → 0.53 | 1.14 → 1.12 |

- **Haze costs the frame nothing**, clear or cloudy: no shader changed and no uniform was added (the sky's shader
  has 29 and room for one more, `docs/weather.md`). The differences above are the run's noise.
- **Rain costs 0.15 ms more GPU** at every rate (a fifth layer and the sheets' noise). It is a second shader source,
  chosen as the scene is built, so rain while hidden runs the shader it had. The rain and snow rows were measured
  again after the last change (the veil's grey, the sheets' lean), the dry rows before it; the CPU column moves by
  0.1 ms from run to run with other sessions at work.
- **Snow costs the same**, and so does the sky's and the ground's second source: one `mix` more in the sky's veil,
  one fewer in the ground's.
- **Building the scene** took the same with the looks on as off (309 to 348 ms in this debug build either way, the
  first frame 6 to 10 ms). The first sky is baked on the main thread as it always was; with haze it marches 128 more
  rays, one for each column's horizon, beside the 12,288 it had.
- Not measured: a release build, and `LIVE_COST` on the desktop (it takes over the desktop).

## Shortcuts
- `ponytail:` the rain's gusts are one swing of the wind for the whole sheet, by the clock. The wind on the land
  (`docs/weather/wind.md`) draws gusts as bands crossing the grass; with both on, the rain and the grass agree in the
  wind's direction, mean and gusts but not in the moment a gust arrives.
- The thunderstorm's veil is the one it had whatever its rate (above): a storm at 30 mm/h hides its hills no more
  than one at 6.
- The veil's grey is the deck's times 1.7, a figure fitted to noon. Through a thick veil a faint spot of the sunset
  still shows in the notch of the hills where the Sun goes down.
- The sky's haze changes at a bake: a report with another visibility bakes the sky again at once and fades to it
  over the minute every bake takes, while the ground eases on its own 20 s.
- Rain and snow restart their pattern once an hour, when the scene's clock wraps, as they always did.
- The figures quoted for rain (Atlas 1953's visibility in rain; Marshall and Palmer's drop sizes; Atlas and Ulbrich's
  fall speed) were not read at their sources: the first is the mock-up builder's reading of a thesis that quotes it,
  the others are the standard forms from memory. They set the direction of the tables, not their numbers.

## Still open
- Dave has not seen any of it on the desktop: it is judged from renders only.
- Parts 1 and 2, the mostly cloudy sky and sunshine and showers, are not built. The photographed skies they stand
  on reached main on 2026-12-08 and are merged here (below).
- In rain of 8 mm/h and up the veil covers the photographed sky: an even grey, as heavy rain is, but the photograph
  is then seen only in drizzle, light rain, snow and storms.
- Whether Settings should offer how hard it rains (a row beside the Weather menu). Not built: the brief asked for a
  sensible standard for a kind picked by hand.
- Haze under a mostly cloudy or showery sky, when those exist.
- A dry code with a visibility under a kilometre (rare: under a kilometre is fog by definition) is drawn as mist under
  whatever sky the code gives.

## Checking it
```sh
./test.sh WeatherLive     # the mappings, hidden while unfinished is unset, a report eases in with nothing rebuilt
./test.sh WeatherT        # Weather's own tests
# Pictures: a file of looks, one a line (the test's comment has the format), each rendered at a pinned moment at
# 40° N 90° W, with looks.tsv giving each picture's SHA-256 and its cost.
WEATHER_LIVE_LOOKS=<looks.txt> SNAPSHOT_DIR=<dir> ./test.sh --filter weatherLiveLooks
```
- **Hidden means unchanged:** thirty looks (each Settings kind at noon, a low Sun, night and dawn, and reports by code
  with rates and visibilities) rendered with `unfinished` unset before the first change and after the last have the
  same SHA-256, all thirty. Two runs of one build are identical, so the comparison means something.
- **Each look alone:** with `unfinished` set and both looks left out (`weather.without.rate`, `.haze`) six of those
  looks have today's pixels again; with rain and snow by rate left out, rain, snow and a storm do (haze stays out of
  them); with haze left out, clear, partly cloudy and overcast days do; and fog has today's pixels with both on.
- **The same at any frame rate:** rain at 8 mm/h after 4 s at 15, 30 and 60 fps differs by 0.015 of 255 a pixel on
  average (7 at most), at 15 and 60 by 0.027; snow at 15 and 60 fps by 0.11 (14 at most, single flakes a fraction of
  a pixel apart).

## With the photographed skies and the wind
`docs/weather/skies.md` and `docs/weather/wind.md`, merged from main on 2026-12-08.
- **The sky** on a grey day is then a photograph, drawn by a shader of its own that shares the veil's line with the
  sky it replaces, so `WeatherLive.veiled` is applied to whichever shader the sky wears, after it is chosen
  (`addSky`). **The land** takes the veil's grey first and the wind's shader is written into that. The test that
  counts the two veiled shaders runs with both on.
- **One wind:** a wind held in Settings → Wind goes into the weather shown before the pins do (`wanted`), so the rain
  leans by it and swings to its gusts (1.6 times it). The moment a gust arrives is still the rain's own (Shortcuts).
- **Together** (`unfinished` set, 51 looks, each looked at): drizzle shows the photographed stratus whole over plain
  hills. At 2 mm/h its structure shows in the top of the sky only. At 8 mm/h and up the veil covers it and the sky is
  an even grey: three quarters veiled at the top of the picture, about what 1.4 km of that rain on the way up to a
  cloud base comes to. Snow keeps the photograph in sight up to 4 cm/h. A storm has its photographed dark base, the
  veil it always had, and streaks by its rate. Mist (a dry code under 10 km) lies under the photographed
  stratocumulus. At a low Sun, dawn, a summer evening and night, rain at 2, 8 and 25 mm/h is dark and even, with no
  pillar. The wind's bands cross the grass under haze and under rain as they do without them.
- **Mine alone** (`weather.without.skies` and `weather.without.wind`): 51 looks have the pixels this branch had
  before either was merged.
- **Hidden:** the thirty looks have today's pixels with both merged.
- **Cost together**, medians of three on 2026-12-08 with the Mac busy (a load of 12 to 14, so every figure runs
  about a tenth high): GPU ms a frame, today's → mine alone → all together.

| Look | GPU ms | CPU ms together |
|---|---|---|
| Drizzle, 0.2 mm/h | 0.98 → 1.03 → 1.15 | 0.45 |
| Rain, 2 mm/h | 0.87 → 1.20 → 1.18 | 0.60 |
| Rain, 8 mm/h | 1.00 → 1.03 → 1.14 | 0.50 |
| Rain, 25 mm/h | 0.86 → 1.14 → 1.28 | 0.50 |
| Thunderstorm, 16 mm/h | 0.87 → 0.98 → 1.12 | 0.47 |
| Snow, 0.5 cm/h at −8 °C | 1.35 → 1.25 → 1.35 | 0.52 |
| Snow, 4 cm/h at +0.5 °C | 1.24 → 1.19 → 1.27 | 0.56 |
| Clear, 8 km | 0.39 → 0.39 → 0.54 | 0.44 |
| Partly cloudy, 12 km | 0.60 → 0.62 → 0.74 | 0.50 |
| Overcast, 5 km | 0.49 → 0.51 → 0.60 | 0.45 |
| Clear night, 12 km | 0.58 → 0.59 → 0.76 | 0.47 |

  Building the scene took the same in all three (305 to 354 ms in a debug build, the first frame 6 to 13 ms).

## Sources and licences
- **Open-Meteo** (the report; credited in Settings → About already). Its licence page,
  <https://open-meteo.com/en/licence>: "API data are offered under Attribution 4.0 International (CC BY 4.0)". Its
  terms, <https://open-meteo.com/en/terms>: "You may only use the free API services for non-commercial purposes."
  Its pricing page, <https://open-meteo.com/en/pricing>, on what a call is: "a request for 2 weeks of data with 15
  weather variables will be calculated as 1.5 API calls". Its docs, <https://open-meteo.com/en/docs>, on the two new
  numbers: `cloud_cover_low`, "Low level clouds and fog up to 3 km altitude"; `cloud_cover_mid`, "Mid level clouds
  from 3 to 8 km altitude"; and on `visibility`: "Viewing distance in meters. Influenced by low clouds, humidity and
  aerosols." Read on 2026-12-08.
- No pictures or other data were added.
