# Weather: skies from the live report's numbers

Weather went by the report's weather code alone: one rain for "moderate rain", one air for every clear day. These
looks draw the numbers that come with the code. Dave picked them from the mock-ups on 2026-12-08 ("more skies add it I
love the higher fidelity skies"; `docs/weather.md`, Dave's feedback and decisions).

**Hidden as unfinished.** Each look is drawn only while the `unfinished` default is set and `WeatherScene.offers` says
so (`WeatherScene.Unfinished`: `rate`, `haze`, and later `cover` and `showers`). Without it Weather draws pixel for pixel
as it did, lists the same Settings rows and asks the report for the same fifteen numbers (Checking it, below).
`defaults write com.dtanquary.atrium weather.without.rate -bool true` (or `.haze`) leaves one out alone.

| Look | Gate | State |
|---|---|---|
| Rain and snow by how hard they fall | `rate` | built 2026-12-08 |
| Haze by the reported visibility | `haze` | next |
| A mostly cloudy sky (cumulus in front of a broken layer) | `cover` | not built: waits for the photographed skies |
| Sunshine and showers, with a rainbow | `showers` | not built: waits for the photographed skies |

The code is `Sources/Atrium/WeatherLive.swift` (the mappings from the report's numbers to what is drawn, and the two
shaders) and one section of `Weather.swift` (`// MARK: - Live`, the scene's state). The tests are
`Tests/AtriumTests/WeatherLiveTests.swift`.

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
- **A new report eases in** over about a minute: the streaks thicken, the hills fade. Nothing is
  built again and nothing jumps. Only another kind of weather (rain turning to snow, a storm arriving) crossfades to a
  new scene, as before.

### To try it
With `unfinished` set the look is on. Settings → Weather → Drizzle, Rain, Thunderstorm or Snow shows each at a
standard rate (below). Two numbers can be pinned to see the rest without waiting for the weather; they count only
while a look is offered, and nothing in Settings sets them:

```sh
defaults write com.dtanquary.atrium weather.rate -float 25        # mm of rain an hour (or cm of snow): 0.2, 2, 8, 25, 60
defaults write com.dtanquary.atrium weather.temperature -float -12 # °C, for snow's flakes: -12, -6, -2, 0.5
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
- **Sheets:** above 2 mm/h the share of cells varies across the picture by a slow noise that crosses with the
  wind, 0.4 of the way at 8 mm/h and fully at 60. The same noise thickens a film over everything, for the rain too
  far off to see as streaks.
- **The hills fade** by rain's own extinction, 0.25·R^0.63 per km (`rainExtinction`), drawn as the fog the sky and
  ground already draw (`rainVeil` → `u_fog`): 0.19 at 0.2 mm/h, 0.71 at 2, 1.34 at 8, 1.9 at 25. Settings' Drizzle,
  0.3 mm/h, comes out at 0.25, which is what drizzle always had. **A thunderstorm is held to 0.35**: above it the far
  hills took the colour of the storm's bright band and stood lighter than the sky over them.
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

### The report
- Rain and snow by rate keep the report's rain, showers, snowfall, precipitation and gusts (and the temperature in
  snow) through `drawn(_:)`, only in weather that is falling and only while the look is offered: a dry day's report
  that differs in those alone is still no change.
- **Low and middle cloud** (`cloud_cover_low`, `cloud_cover_mid`; `Conditions.lowCloud`, `.midCloud`, nil where a
  report has none) are asked for in the same one request, only while `offers(.cover)`. Nothing reads them yet: they
  are for the mostly cloudy sky. Open-Meteo counts a request by its numbers, a tenth of a call for each beyond ten:
  the fifteen it always asked for are 1.5 calls, the seventeen are 1.7.

## Settings and stored values
No new rows and no new stored settings. `weather.lock` keeps its meaning. `weather.rate` and `weather.temperature`
are the pins above, read only while a look is offered and written by nothing in the app.

## Cost
Per frame at 3024 × 1964, `weatherLiveLooks` on 2026-12-08: medians of three, a debug build, other sessions at work on
the Mac. "Off" is `unfinished` unset, the pictures as they were.

| Look | CPU ms off → on | GPU ms off → on |
|---|---|---|
| Drizzle, 0.2 mm/h | 0.46 → 0.45 | 0.80 → 0.98 |
| Rain, 2 mm/h | 0.44 → 0.49 | 0.81 → 0.97 |
| Rain, 8 mm/h | 0.43 → 0.47 | 0.80 → 0.98 |
| Rain, 25 mm/h | 0.48 → 0.46 | 0.80 → 0.98 |
| Thunderstorm, 16 mm/h | 0.47 → 0.47 | 0.79 → 0.95 |
| Snow, 0.5 cm/h at −8 °C | 0.50 → 0.49 | 1.13 → 1.14 |
| Snow, 4 cm/h at +0.5 °C | 0.53 → 0.50 | 1.12 → 1.13 |

- **Rain costs 0.17 ms more GPU** at every rate (a fifth layer and the sheets' noise). It is a second shader source,
  chosen as the scene is built, so rain while hidden runs the shader it had.
- **Snow costs the same.**
- **Building the scene** took the same with the looks on as off (309 to 348 ms in this debug build either way, the
  first frame 6 to 10 ms).
- Not measured: a release build, and `LIVE_COST` on the desktop (it takes over the desktop).

## Shortcuts
- `ponytail:` the rain's gusts are one swing of the wind for the whole sheet, by the clock. The wind on the land
  (`docs/weather/wind.md`) draws gusts as bands crossing the grass; with both on, the rain and the grass agree in the
  wind's direction, mean and gusts but not in the moment a gust arrives.
- The thunderstorm's veil is held at 0.35 whatever its rate (above).
- Rain and snow restart their pattern once an hour, when the scene's clock wraps, as they always did.
- The figures quoted for rain (Atlas 1953's visibility in rain; Marshall and Palmer's drop sizes; Atlas and Ulbrich's
  fall speed) were not read at their sources: the first is the mock-up builder's reading of a thesis that quotes it,
  the others are the standard forms from memory. They set the direction of the tables, not their numbers.

## Still open
- Dave has not seen any of it on the desktop: it is judged from renders only.
- Parts 1 and 2, the mostly cloudy sky and sunshine and showers, wait for the photographed skies to land.
- Whether Settings should offer how hard it rains (a row beside the Weather menu). Not built: the brief asked for a
  sensible standard for a kind picked by hand.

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
- **The same at any frame rate:** rain at 8 mm/h after 4 s at 15, 30 and 60 fps differs by 0.015 of 255 a pixel on
  average (6 at most); snow at 15 and 60 fps by 0.11 (14 at most, single flakes a fraction of a pixel apart).

## Sources and licences
- **Open-Meteo** (the report; credited in Settings → About already). Its licence page,
  <https://open-meteo.com/en/licence>: "API data are offered under Attribution 4.0 International (CC BY 4.0)". Its
  terms, <https://open-meteo.com/en/terms>: "You may only use the free API services for non-commercial purposes."
  Its pricing page, <https://open-meteo.com/en/pricing>, on what a call is: "a request for 2 weeks of data with 15
  weather variables will be calculated as 1.5 API calls". Its docs, <https://open-meteo.com/en/docs>, on the two new
  numbers: `cloud_cover_low`, "Low level clouds and fog up to 3 km altitude"; `cloud_cover_mid`, "Mid level clouds
  from 3 to 8 km altitude". Read on 2026-12-08.
- No pictures or other data were added.
