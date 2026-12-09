# Wind: the data, and the looks drawn from it

What Wind asks Open-Meteo for, how often and how it keeps count, and the looks that came with Dave's picks of 2026-12-08 from the review of Wind (`docs/wind.md`, Dave's feedback): the finer grid for half the continent, the Height menu, the isobars and four palettes. `docs/wind.md` is the wallpaper's own doc; this one is the part built on the branch `wind-data`.

- **Files:** `Sources/Atrium/Wind.swift` (`WindField`: the grid, the schedule, the requests, the forecast; `WindScene`: the rows and what they draw), `Sources/Atrium/WindData.swift` (`WindCalls`, the count of calls, and `WindField.Forecast`'s cache). Tests in `Tests/AtriumTests/WindDataTests.swift`.
- **Shown now:** 30 fps on mains power, the 47 × 31 grid, the count of calls.
- **Hidden as unfinished** (`WindScene.Unfinished`, offered only while the `unfinished` default is set): the Height menu (`.height`). Without that default Settings lists the rows it listed before, the request asks for the two variables it asked for before, and Wind draws what it drew. `defaults write com.dtanquary.atrium wind.without.height -bool true` leaves one out to see the rest without it.

## Settings

| Key | Row | Values | Standard | Notes |
| --- | --- | --- | --- | --- |
| `wind.height` | Height (Map, under Zoom) | 0 Surface, 1 Cloud level, 2 Jet stream | 0, Surface | Hidden as unfinished. Not listed at My town, which draws the surface whatever is stored |

Stored as numbers, like every menu. Nothing else is stored for these: no default is written until a row is touched.

## The grid, the fetch and the count

`docs/wind.md` has these in full (Time, live data and appearance; Gotchas). In short:

- **47 × 31 points for half the continent** (`WindField.grid`), 90 km apart, from NOAA's GFS alone; a region keeps 24 × 16 and a town 12 × 8 from Open-Meteo's best model for the place.
- **Twice a day, 48 hours ahead** (`schedule`): 2,914 calls a day, a point being a call. A region and a town are fetched every 6 hours with 24 ahead, 1,536 and 384 calls a day.
- **Four requests a minute apart** (`requests`), the first of them the old 24 × 16 grid, shown at once when there is nothing real to show. A fetch takes 3 minutes 23 s. One that loses a request part of the way keeps what landed and the next goes on from there, and replies asked for either side of the hour are lined up by the hour (`gathered`).
- **The count** (`WindCalls`): no fetch that would take Wind past 8,000 calls in a day or 4,000 in an hour, no request that would take it past 400 in 65 s.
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

The shader is the same one with the same reads. A pixel's walk upstream stops early where the air is slow (docs/wind.md, Performance), and under the jet stream no air is slow, so every pixel walks its full 64 steps: the cost of a gale at the surface, which is what the 2 ms budget was measured against. Nothing is added while the menu is at Surface or not offered.

## How to check

```sh
./test.sh WindData            # the grid, the requests, the count, the heights
SNAPSHOT_SCENE="Wind" SNAPSHOT_DEFAULTS="unfinished=1,wind.height=2" ./test.sh --filter everySceneRenders   # the jet stream, once a forecast with it is cached
WIND_FETCH=<a folder> WIND_FETCH_LOOKS=1 ./test.sh --filter windFetchesAsTheAppWould   # a real fetch for 40° N 90° W with everything the looks draw from: 1,457 calls, a little over three minutes
WIND_FETCH=<a folder> WIND_FETCH_LOOKS=1 WIND_FETCH_ZOOM=1 ./test.sh --filter windFetchesAsTheAppWould   # a region's: 384 calls
```

In the app, with `defaults write com.dtanquary.atrium unfinished -bool true` and a relaunch: Settings → Wind → Height.

## Shortcuts
- `ponytail:` while the count refuses a fetch, Refresh Now does nothing and says nothing (`docs/wind.md`).
- The made-up breeze shown before any forecast has landed has no wind higher up, so Height draws the surface until one has.

## Sources and licences
- **Open-Meteo** (open-meteo.com), free for non-commercial use without a key. Its licence page, https://open-meteo.com/en/licence, read 2026-12-08: "API data are offered under Attribution 4.0 International (CC BY 4.0)", and "You must include a link next to any location Open-Meteo data are displayed, for example: Weather data by Open-Meteo.com". Atrium credits it in Settings → About ("Weather and wind", Open-Meteo.com with its link, CC BY 4.0), as it has since Wind was built: a wallpaper has no place beside it for a link. The wind at 850 and 250 hPa comes in the same reply under the same licence.
- **The models behind it:** for half the continent NOAA's GFS ("Atmospheric, ensemble and wave forecasts from NOAA NCEP", listed on that page with NOAA's own notice, https://www.weather.gov/disclaimer, read 2026-12-08: "The information on National Weather Service (NWS) Web pages are in the public domain, unless specifically noted otherwise," and may be used for any lawful purpose so long as it isn't claimed as one's own or used to imply NOAA's endorsement).
- **Its terms,** https://open-meteo.com/en/terms, read the same day: "Less than 10'000 API calls per day, 5'000 per hour and 600 per minute", and a table that adds 300,000 a month; "Rate limits are applied by IP addresses and application." Non-commercial means "Private or non-profit websites or apps that do not have subscriptions or advertising."
