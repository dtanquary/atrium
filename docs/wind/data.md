# Wind: the data, and the looks drawn from it

What Wind asks Open-Meteo for, how often and how it keeps count, and the looks that came with Dave's picks of 2026-12-08 from the review of Wind (`docs/wind.md`, Dave's feedback): the finer grid for half the continent, the Height menu, the isobars and four palettes. `docs/wind.md` is the wallpaper's own doc; this one is the part built on the branch `wind-data`.

- **Files:** `Sources/Atrium/Wind.swift` (`WindField`: the grid, the schedule, the requests, the forecast; `WindScene`: the rows and what they draw), `Sources/Atrium/WindData.swift` (`WindCalls`, the count of calls, and `WindField.Forecast`'s cache), `Sources/Atrium/WindIsobars.swift` (`Isobars`: the lines, the marks and their picture). Tests in `Tests/AtriumTests/WindDataTests.swift`.
- **Shown now:** 30 fps on mains power, the 47 × 31 grid, the count of calls.
- **Hidden as unfinished** (`WindScene.Unfinished`, offered only while the `unfinished` default is set): the Height menu (`.height`), the isobars (`.isobars`) and four more palettes (`.palettes`). Without that default Settings lists the rows it listed before, the request asks for the two variables it asked for before, and Wind draws what it drew. `defaults write com.dtanquary.atrium wind.without.height -bool true` (or `wind.without.isobars`, `wind.without.palettes`) leaves one out to see the rest without it.

## Settings

| Key | Row | Values | Standard | Notes |
| --- | --- | --- | --- | --- |
| `wind.height` | Height (Map, under Zoom) | 0 Surface, 1 Cloud level, 2 Jet stream | 0, Surface | Hidden as unfinished. Not listed at My town, which draws the surface whatever is stored |
| `wind.isobars` | Isobars (Map, under Height) | 0 off, 1 on | 0, off | Hidden as unfinished, and **off unless turned on** even when offered. Not listed at My town, which draws none |
| `wind.palette` | Colors | a palette's name, or empty for Random | Midnight | As before, with Ember, Sunset, Aurora and Brass after Silver while they are offered (hidden as unfinished). One of those four stored while it isn't offered is drawn as Random among the six |

Stored as numbers, like every menu. Nothing else is stored for these: no default is written until a row is touched.

## The grid, the fetch and the count

`docs/wind.md` has these in full (Time, live data and appearance; Gotchas). In short:

- **47 × 31 points for half the continent** (`WindField.grid`), 90 km apart, from NOAA's GFS alone; a region keeps 24 × 16 and a town 12 × 8 from Open-Meteo's best model for the place.
- **Twice a day, 48 hours ahead** (`schedule`): 2,914 calls a day, a point being a call. A region and a town are fetched every 6 hours with 24 ahead, 1,536 and 384 calls a day.
- **Four requests a minute apart** (`requests`), the first of them the old 24 × 16 grid, shown at once when there is nothing real to show. A fetch takes 3 minutes 23 s. One that loses a request part of the way keeps what landed and the next goes on from there, and replies asked for either side of the hour are lined up by the hour (`gathered`).
- **The count** (`WindCalls`): no fetch that would take Wind past 8,000 calls in a day or 4,000 in an hour, no request that would take it past 400 in 65 s. The count is its file, `wind-calls.json`, read each time it is asked: one count however many `WindField`s there are, which is what a field for each place needs. A fetch is let begin by the day and the hour as they stand, and each request then asks them again at its own turn, in the step that counts it (`WindField.turn`, 2026-12-09): two fetches begun together could otherwise each pass a limit the other was about to reach. A request with no room is not sent and not counted, and a fetch that stops part-way keeps what landed, as after any failed request.
- **The cache** is a property list of the values as they sit in memory (`Forecast.kept`), `wind-<zoom>-3.plist`.

## Height

The wind at three heights, picked from a menu under Zoom: **Surface**, the 10 m wind Wind has always drawn; **Cloud level**, about 1.5 km up (850 hPa), the wind that carries the low cloud and the weather with it; and **Jet stream**, about 10 km up (250 hPa).

- **The request** (`WindField.variables`): while the menu is offered, a region's and half the continent's ask for `wind_speed_850hPa`, `wind_direction_850hPa`, `wind_speed_250hPa` and `wind_direction_250hPa` beside the surface's two, in the same request. A point is one call for up to ten variables, so it costs no more calls: the reply's `X-RateLimit-Cost` read 2.0 for two points with seven variables and 48 hours (2026-12-08). A town's request never asks: the wind higher up crosses 100 km as one even stream, so the row isn't listed there (`shownWhen` Zoom, whose My town is pick 0) and a town draws the surface.
- **The forecast** (`WindField.Forecast.aloft`): the two heights as east and north components, like the surface's. All or nothing: a model without them answers with no values, which would be drawn as a dead calm, so then there is none and the surface is drawn whatever is picked. `Forecast.at(height:)` is the forecast with a height's wind as its wind, and everything downstream (the texture, the strongest wind, the convergence) is worked out from that as it was from the surface.
- **A forecast from before the menu was offered** has no wind higher up. `poll` takes a forecast as stale when it lacks a variable that `variables` now asks for (`held`, the names its reply came with), so the next poll fetches again, inside the count; until it lands the surface is drawn.
- **Pace:** the wind at cloud level runs about twice the surface's and the jet stream's seven times (28 and 76 m/s against 14 on the night of the mock-ups), so a streak's pace on screen is 0.45 and 0.15 of the surface's (`WindScene.paces`), as the mock-ups ran. What counts as a strong wind, for brightness and colour, is the forecast's strongest at that height, or a fresh breeze scaled the other way (8 m/s at the surface, 18 at cloud level, 53 in the jet stream), so a quiet jet is drawn quiet.
- **The cache** keeps them beside the surface's (`u1`, `v1`, `u2`, `v2` in the property list): 1.7 MB for half the continent's two days where the surface alone is 0.57, 0.23 MB for a region.
- **Over a region the jet stream is often one sheet,** every streak the same way at full brightness: 800 km is narrower than the jet. It is what is overhead, and half the continent is where the jet has a shape.

### Cost

The render test at 2x, 1512 × 982, a debug build (which the GPU's time doesn't depend on), the last 30 frames of 8 s, a region from the forecast of 2026-12-09 04:00 UTC at 40° N 90° W:

| | GPU a frame | CPU a frame |
| --- | --- | --- |
| Surface | 1.05 ms | 0.41 ms |
| Cloud level | 1.11 ms | 0.41 ms |
| Jet stream | 1.50 ms | 0.45 ms |

Half the continent, the same night's forecast (2026-12-09 04:15 UTC), Brush strokes and then Comets, which is how Dave runs it:

| | GPU a frame | Comets |
| --- | --- | --- |
| Surface | 1.08 ms | 1.33 ms |
| Cloud level | 1.14 ms | 1.41 ms |
| Jet stream | 1.33 ms | 1.51 ms |

CPU 0.41 to 0.50 ms throughout. Before the finer grid, half the continent's made-up breeze drew in 1.12 ms (1.43 as Comets): the grid changed what is in a 93 × 61 texture, not the work of a frame.

The shader is the same one with the same reads. A pixel's walk upstream stops early where the air is slow (docs/wind.md, Performance), and under the jet stream no air is slow, so every pixel walks its full 64 steps: the cost of a gale at the surface, which is what the 2 ms budget was measured against. Nothing is added while the menu is at Surface or not offered.

## Isobars

Lines of equal pressure at sea level over the map, as a weather chart draws them: one every 2 hPa, those at a multiple of 10 (every fifth) heavier, and each high and low marked **H** or **L** with its pressure. A switch, off unless turned on; Dave's call 5 ("build it as a switch").

- **The request:** while the switch is offered, a region's and half the continent's ask for `pressure_msl` too, the seventh variable with the heights' four, at no more calls. Whether or not the switch is on, so turning it on draws at once.
- **The forecast** (`Forecast.pressure`): hPa at each hour and point, kept only if every point and hour has a value, since a line can't be drawn round a hole. In the cache as `pressure`: 2.0 MB for half the continent's two days with everything in it.
- **The lines** (`Isobars` in `WindIsobars.swift`): the pressure now, blended between the hours either side like the wind, is upsampled by Catmull–Rom to 184 × 120 cells over the wind's grid (four to a cell of half the continent's grid, eight to a region's, about 10 points each). Marching squares finds where each level crosses each cell; where all four edges are crossed (a saddle) the cell's middle decides which corners join. A crossing is always worked out from the same end of its edge, so the two cells that share it get the very same point, and the pieces are joined end to end into whole lines by those points: a ring where an isobar closes, a line from edge to edge where it doesn't.
- **The marks** (`extremes`): a corner that is the highest or the lowest of everything within 14 cells of it, by 1 hPa at least (half a step), not on the grid's edge. Without the 1 hPa, level ground was marked at every ripple of a tenth of a hPa. Kept 40 points clear of the screen's edges and 60 of its top, where the menu bar is.
- **The picture** (`image`): each weight stroked once, a point wide (a point and a half for the heavy ones), white at 22% and 42% in Dark Mode and ink at 30% and 50% in Light, over an edge of the opposite tone two points wider at the same strength, which can't be seen over a dark map and holds the line over white cloud. The marks are the system font, 22 pt semibold over 11 pt figures, with a soft shadow of the opposite tone. A ring under 16 cells round is left out: a ripple, drawn as a polygon the size of a letter.
- **On the desktop** (`WindScene.drawIsobars`): a sprite at the display's own pixels between the map and the streaks, so streaks pass over the lines. Drawn again when the zoom, the forecast or the minute has changed (a low travels about a third of a point a minute at the continent zoom, so the lines never jump), and not otherwise: nothing a frame but one more sprite. One picture serves every display of the same size (`sharedTexture`). Gone, with its memory, when the switch goes off.
- **Not for a town:** 100 km is narrower than the gap between two lines on most days, a town's request doesn't ask for the pressure, and the row isn't listed there.
- **Over the Rockies the lines crowd and wriggle:** sea-level pressure under high ground is worked out, not measured, and the model's figure swings with the temperature there (1038 hPa over Colorado on the night of 2026-12-08 where the plains had 1023). Every chart of the model shows it.
- **On a quiet day a region has two or three lines,** and often no mark at all: its whole span was 1017 to 1022 hPa that night.

### Cost

- **A frame:** one more full-screen sprite, 0.05 to 0.1 ms of GPU (1.13–1.17 ms with the lines against 1.05–1.08 without, half the continent, Brush strokes; 1.42 against 1.33 for Comets). CPU unchanged.
- **The drawing,** once a minute while the switch is on, on the main thread: 1.3 ms to upsample and 19 ms to draw a stormy made-up chart (17 levels, 4,675 points of line) at 3024 × 1964, an optimised build (`swiftc -O` of `WindIsobars.swift` by itself); 10 ms at 1512 × 982. Inside one frame at Wind's 30 fps. It was 81 ms while each cell's piece was stroked separately, which is why the pieces are joined into lines. In a debug build, as the tests run, about 150 ms.
- **Memory:** the picture is 24 MB on the GPU for a 3024 × 1964 display while the switch is on.
- **At scene build:** the same 20 ms, only when the switch is on.

## Palettes

Four more, after the six cool ones: **Ember** (a fire: dull red through orange to a pale flame), **Sunset** (violet through rose to peach), **Aurora** (violet through teal to green) and **Brass** (dark bronze to pale gold). Dave's call 8 ("new palettes build them"), read as the four the review recommended; the stops are those in `docs/wind.md`.

- `WindScene.morePalettes`, four stops each, calm to strong, each brighter than the last, as the six are. `offered()` is the six, with the four after them while `offers(.palettes)`; Settings' swatches (`paletteOptions`) and the scene (`stops(named:)`) both go by it, so while hidden the four aren't listed, Random never picks one, and one left stored from a time it was offered is drawn as Random among the six.
- Nothing else changed: a palette is four uniforms, so the cost is the same, and a palette tints the map's night side as the six do (Ember's map is a warm brown, Aurora's nearly neutral).
- **In Light Mode** the streaks are the three darker stops, as with the six, and the four read as rust, plum, bottle green and bronze on paper: quieter than by night, where they are the point.

## How to check

```sh
./test.sh WindData            # the grid, the requests, the count, the heights, the isobars of a made-up low, the hidden palettes
SNAPSHOT_SCENE="Wind" SNAPSHOT_DEFAULTS="unfinished=1,wind.palette=Ember" ./test.sh --filter everySceneRenders   # a new palette
SNAPSHOT_SCENE="Wind" SNAPSHOT_DEFAULTS="unfinished=1,wind.isobars=1" ./test.sh --filter everySceneRenders   # the isobars, once a forecast with the pressure is cached
SNAPSHOT_SCENE="Wind" SNAPSHOT_DEFAULTS="unfinished=1,wind.height=2" ./test.sh --filter everySceneRenders   # the jet stream, once a forecast with it is cached
WIND_FETCH=<a folder> WIND_FETCH_LOOKS=1 ./test.sh --filter windFetchesAsTheAppWould   # a real fetch for 40° N 90° W with everything the looks draw from: 1,457 calls, a little over three minutes
WIND_FETCH=<a folder> WIND_FETCH_LOOKS=1 WIND_FETCH_ZOOM=1 ./test.sh --filter windFetchesAsTheAppWould   # a region's: 384 calls
```

In the app, with `defaults write com.dtanquary.atrium unfinished -bool true` and a relaunch: Settings → Wind → Height, and Isobars under it; the four palettes are at the end of Colors. The cached forecast has neither the wind higher up nor the pressure, so the first poll, two seconds after Wind is on the desktop, finds it stale and fetches: a region's lands in a second or two, half the continent's in three and a half minutes, and the surface is drawn until then.

## Checked

- **Nothing changes while hidden,** to the byte. With the noise the streaks are seeded from fixed for the run (it is random at each launch) and `unfinished` unset, 21 pictures at 3024 × 1964 after 8 s were hashed on the commit that brought the finer grid and again on the last one: a town and a region from the made-up breeze over three backgrounds in both modes, half the continent from it, and half the continent and a region from one hour of the kept replies of 2026-12-09, as Brush strokes and Comets. All 21 the same, and the town's and the region's eight the same as before the branch began. With `wind.isobars` 1 and `wind.height` 2 stored and `unfinished` unset, the same again: a stored value does nothing while its row is hidden.
- **`rowsToday`** in the tests holds the ten rows Settings lists without `unfinished`, and `windIsobarsAreOffUnlessTurnedOn` that the switch stays off when offered.
- **The isobars against the reply:** the marks' places and figures were read back from the reply's own `pressure_msl` (H 1038 over Colorado, L 1013 over Quebec, H 1023 off the Carolinas), and over every background, None to Terrain, in Dark and Light Mode, and with the map at full strength and twice its brightness, where the edge is what holds a line over pale ground.
- **Each alone and all together,** after main's live satellite was merged in (2026-12-08): each of the three with the other looks left out (`wind.without.<look>`), where a value stored for a look left out did nothing; and all on at once, at half the continent and a region in both modes, at a town (the surface and no lines, whatever is stored), and as Dave runs it. Comets over Earth by day at half the continent drew in 1.41 ms of GPU as it is today, 1.53 with the isobars, and 1.72 with the jet stream under them, the most of anything here.
- **Not checked:** the lines over a satellite picture, yesterday's or the live one (18 of the 68 tiles weren't cached and a render never fetches, so the lines were seen over the patchwork that stands in); a display of more pixels than 3024 × 1964; the first fetch after the looks are turned on, in the app itself (the tests fetch as the app would, through `fetch`, not through a running Atrium).

## Still open

- **Isobars are the surface's whatever the Height:** under the jet stream a chart would draw the heights of the 250 hPa surface, which the request doesn't ask for. Sea-level lines under upper winds still show where the weather is.
- **Under bright streaks the thin lines go:** the streaks pass over them, as asked. The heavy lines and the marks hold, and Comets, with its gaps, shows more of them than Brush strokes does in a gale.
- **The jet stream over a region** is one sheet at 1.5 ms of GPU, the dearest thing here and still inside the 2 ms.
- **Half the continent's first forecast takes three and a half minutes** whenever the request changes (a new look offered, a new grid), with the coarse one or the old one drawn meanwhile.
- **Open-Meteo's licence asks for a link beside the data;** Atrium's is in Settings → About, since a wallpaper has nowhere to put one. Dave's to decide whether that is enough before a release.
- **The count is Wind's own:** Weather's few calls a day and anything else on this Mac's address aren't in it, which is why it stops at 8,000 and not 10,000. A month of half the continent is 90,000 calls against the 300,000 allowed.

## Shortcuts
- `ponytail:` while the count refuses a fetch, Refresh Now does nothing and says nothing (`docs/wind.md`).
- The made-up breeze shown before any forecast has landed has no wind higher up and no pressure, so Height draws the surface and Isobars nothing until one has.
- `ponytail:` the isobars are drawn on the main thread, 20 ms once a minute (`Isobars.image`): off it if a display of several times the pixels is seen to drop a frame for it.
- No figures along the lines, as a chart has: the heavy lines and the marks' own figures say where one is.

## Sources and licences
- **Open-Meteo** (open-meteo.com), free for non-commercial use without a key. Its licence page, https://open-meteo.com/en/licence, read 2026-12-08: "API data are offered under Attribution 4.0 International (CC BY 4.0)", and "You must include a link next to any location Open-Meteo data are displayed, for example: Weather data by Open-Meteo.com". Atrium credits it in Settings → About ("Weather and wind", Open-Meteo.com with its link, CC BY 4.0), as it has since Wind was built: a wallpaper has no place beside it for a link. The wind at 850 and 250 hPa comes in the same reply under the same licence.
- **The models behind it:** for half the continent NOAA's GFS ("Atmospheric, ensemble and wave forecasts from NOAA NCEP", listed on that page with NOAA's own notice, https://www.weather.gov/disclaimer, read 2026-12-08: "The information on National Weather Service (NWS) Web pages are in the public domain, unless specifically noted otherwise," and may be used for any lawful purpose so long as it isn't claimed as one's own or used to imply NOAA's endorsement).
- **Its terms,** https://open-meteo.com/en/terms, read the same day: "Less than 10'000 API calls per day, 5'000 per hour and 600 per minute", and a table that adds 300,000 a month; "Rate limits are applied by IP addresses and application." Non-commercial means "Private or non-profit websites or apps that do not have subscriptions or advertising."
