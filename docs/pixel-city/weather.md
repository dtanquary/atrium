# Pixel City: real weather

A look of [Pixel City](../pixel-city.md), chosen in its Settings: the city under the weather where the Mac is, or under a kind of weather picked by hand. Rain falls on a wet street that mirrors the lamps, the lit windows and the cars; fog takes the far rows of buildings and puts a halo round each street lamp, or lies as a bank over the Long Bridge's deck and in the Foothills' valley; snow falls, and settles on roofs, ledges, awnings, the parks and the pavements; a cloudy day has more and greyer clouds under the same sky, so its sunsets are still there.

Dave picked it from the mock-ups of 2026-11-28 ("real weather hell yeah add it, go with your own suggestions and recommendations for the settings") and it was built the same evening, on branch `city-weather`, one of four looks built side by side.

- **Source:** the section `// MARK: - Weather` in `Sources/Atrium/PixelCity.swift`, the hooks it is called from (each is one line: search for `weather`, `overcast`, `snowy` and `snow(on:` outside the section), and an extension of `Pixels` beside that type. Tests in `Tests/AtriumTests/PixelCityWeatherTests.swift`.
- **Data:** `LiveWeather` ([weather.md](../weather.md)), the one Open-Meteo request every weather wallpaper shares, which the Airport already made for its wind. No new request and no new service.
- **Pictures of it:** `weather/sheet1` to `sheet5` here, engine renders of the build (see The build so far). The mock-ups it was chosen from are in `mockups-2026-11-28/weather/`.
- **Where it stands:** unhidden on 2026-11-30 (0.141.0), on Dave's "unhide them all and proceed". Weather is a row on Settings' page, at Clear skies for everyone until they pick another, with Refresh Now beside Follow the weather. It was built and tested hidden on 2026-11-28, behind a set of settings that read 0 unless the `unfinished` default was set (`PixelCity.unfinished`, gone now).

## Dave's decisions (2026-11-28)
From `docs/pixel-city.md`, His choice from the mock-ups:

- **Real weather:** "hell yeah add it, go with your own suggestions and recommendations for the settings". So: off by default, Follow the weather and a preview of each kind by hand; rain with a wet road, fog, snow falling and settled; more and greyer clouds for an overcast day, not the flat grey sky.
- **Hidden as unfinished** while it is built, and unhidden on his word, which he gave on 2026-11-30.
- **Pixel Spaceport stays as it is:** it has no weather, whatever is picked.

Chosen for him, as he asked ("your own suggestions"):

- **One menu, Weather,** in a section of its own under City: Clear skies, Follow the weather, Cloudy, Fog, Rain, Snow. The kinds are worded as Weather's own menu words them.
- **A cloudy day keeps the sky.** The mock-up's grey overcast (sheet 1, B) was its dullest tile, and would have taken the sunsets for days at a time. Only rain and snow grey the sky, and even they leave 15% of its colour.
- **Fog is a bank in two cities.** Over the Long Bridge's deck and in the Foothills' valley, with the sky, the tower tops and the mountains clear (mock-up sheet 3, C and E); in the other four it is fog all through.
- **Snow on the ground comes from the weather, never the date.** The seasons look has nothing to do with it.

Still his to decide: whether the menu's standard value stays Clear skies now it is unhidden (it was unhidden at Clear skies), and whether Hillside Town, a Mediterranean town, should take snow at all.

## How it works
- **`Elements`** is the weather as the picture needs it, seven numbers from 0 to 1: `cover` (how much of the sky is in cloud; 0.5 is the eleven clouds the city has always had), `rain` and `snow` falling, `fog`, `settled` (snow lying), `wet` (the street) and `wind` across the screen (−1 to 1, to the right when positive). `elements` is nil under Clear skies, and then nothing in the section paints, adds a node or changes a number.
- **Where it comes from** (`forecast`, at every repaint):
  - **A pick by hand** is one of `Elements.picks`: Cloudy is 92% cover; Fog is fog 1; Rain is rain 0.6 on a wet street under full cover, leaning a little; Snow is snow 0.6, fully settled, under full cover.
  - **Follow the weather** is `Elements(report, kept:, facing:)` from `LiveWeather.shared.latest`. Cloud cover is the report's. Rain is `0.3 + mm an hour / 8`, from `rain` and `showers` (Open-Meteo's amounts for the last 15 minutes, so four times them), or 0.3 for a rain code with no amount yet (51 to 67, 80 to 82, 95 and up). Snow is `0.3 + cm an hour / 3` from `snowfall`, or a snow code (71 to 77, 85, 86). Fog is 0.7 for codes 45 and 48, or by the visibility, none from 4 km and all of it at 400 m, halved while rain or snow falls, which take the far rows by themselves. Settled snow is the report's snow depth, all white from 8 cm. The wind is its speed across the way we look, 40 km/h for the full lean.
  - **Before the first report** the city is as it always was, with whatever was left lying when the app last ran.
- **What the report can't say is kept** (`Elements.kept`, `weatherReported`): how wet the street still is after rain, and snow that has settled where the report's snow depth reads nothing. Three numbers in UserDefaults, rewritten once a report (every 10 to 15 minutes while following) and never growing: `city.weatherAt` (when the last report was counted), `city.weatherWet` and `city.weatherSnow` (0 to 1). The street is wet while it rains and dries in an hour and a half. Snow settles 6 cm deep to cover everything, melts by the degree above freezing (gone in two and a half hours at 5 °C), and otherwise goes in two days. Each report is counted once however many copies of the scene are running: the first to see it moves `city.weatherAt` on.
- **Nothing pops.** A pick by hand shows at once, as any setting does, and so does a new scene's first weather. A new report eases in: `elements` moves toward the new weather over a minute and a half, with a repaint every two seconds while it does (`weatherMoves`, `Elements.eased`), and clouds come and go in a six-second fade.
- **The sky** (`overcast`, `cloudOver`). Under rain or snow the sky's colours are the clear sky's own brightness with 85% of the colour gone (`deck`), darker the harder it falls, and by night lit from below by the city. Fog all through is one pale tone with no sky in it. The colours are changed where they are first worked out, so everything that takes the sky's colour follows: the far rows' haze, the glass towers, the water. The stars, the planets, the Moon and the Sun fade out behind it; in fog the Sun's halo stays, a pale Sun in the murk.
- **The light** (`dimTheLight`). Under a deck or in fog the walls take the sky's light alone, flat and a little dimmer, and the Sun's and Moon's own by what gets through (`sunDim`: 15% under the Rain pick's deck and full cover, 73% on the Cloudy pick's day).
- **Clouds** (`cloudLight`, `moreClouds`). Each cloud has the cover it comes out at. The eleven are spread through the first half, so a clear day really is cloudless and half cover is the sky as it was; past that, up to twelve more come out, in the same three rows at the same paces, from draws of their own. They turn greyer from half cover on, and under a deck they are darker than it. They keep the Sun's colours after sunset unless a deck is over them.
- **Rain and snow falling** (`rainShader`, `snowShader`, `dressWeather`): a sprite over everything with a shader that draws in whole art pixels. Rain is two rows of streaks a pixel wide, 3 and 5 pixels long, falling 80 and 120 pixels a second, leant by the wind. Snow is three rows of single flakes at 6, 10 and 15 pixels a second, each swaying a pixel either way, carried across by the wind. By night both show in the street lamps' light, a cone under each. Each sprite is there only while its kind is falling.
  - **As built:** slower than the mock-up's 110 and 170, which was three to five times what rain does at the street's scale and jumped 11 pixels a frame at 15 fps.
- **The wet street** (`wetTheStreet`, the Waterfront). The road mirrors what stands along it, stretched half as tall again, bright things keeping their brightness, with every other row thinned past its first rows; the far pavement only darkens, with a faint image; by night a long streak of light lies under each lamp. Each car in the far lane has its own picture upside down under it as a sprite, added as light by night so its lamps keep their brightness.
- **Fog all through** (`weather(before:)`, `weatherOverTheRows`). On the Waterfront each row of buildings fades into the sky before the next is painted in front, so the two far rows are gone, and the near row thins with height in ten flat bands. In Hillside Town, the Overlook and the Airport, whatever stands farther up the screen is farther off, so the fog takes it by the row, and what is painted last (the harbour, the airfield, our own roof) stands clear. Each Waterfront lamp wears a halo of three flat rings by night.
- **A bank of fog** (`fogBank`, the Long Bridge and Foothills): two layers of low round heaps, thin along the top and solid below, thinning toward us in three flat steps, lit as the clouds are. The Long Bridge's is painted twice, into the bridge's own picture and behind it, so it covers the deck and thins out over the water. The deck's traffic fades out with it.
- **Settled snow.**
  - **Buildings** (`weather(on:)`, `Pixels.settle`): before a building is painted the scene copies what is there, and afterwards finds the building by what changed. Snow lies on the topmost pixel of it in each column, unless that is a wire or a mast, so roofs, the ledges of a stepped tower, tanks and chimneys get it without the building's own code knowing. Hipped roofs of tiles are white all over, and so are the Overlook's roofs, seen from above, round whatever stands on them. It is fainter on the far rows.
  - **Everything else:** the parks' hedges and trees the same way; the Waterfront's pavements white and its road ploughed to slush (`snowOnTheStreet`); awnings and lamp arms; the far shore's hills (`snowy`); the Airport's grass; the Foothills' valley, whitened after it is painted (everything but the highway, the trees and lit windows keeps a tenth of its own colour), and its two rocky ridges white to their feet, with the forested foothills left dark.
- **Frame rates.** Rain moves 3 or 4 pixels a frame at 30 frames a second, a streak's own length: any slower and a streak jumps clear of where it was. So while it rains the battery's ceiling (`batteryRate`) is lifted in the cities that have one, which leaves the battery's own rate, 30 unless Settings → Power says otherwise, and is given back when the rain stops. The ceiling on mains power stays (30 in Foothills, the Long Bridge and Hillside Town). The Airport counts rain as it counts an aircraft at speed. Snow's 15 pixels a second needs nothing: one pixel a frame at 15 fps.

## The build so far
One step, committed with this doc, then small fixes. Pictures are engine renders at 1512 × 982, 6 s in, on 28 November 2026 at the fallback location (40° N, 90° W).

- `weather/sheet1-waterfront-day.jpg`: the Waterfront at 12:30. Clear skies, Cloudy; Fog, Rain; Snow, and the day after (settled snow under a clear sky, pinned).
- `weather/sheet2-waterfront-evening.jpg`: Cloudy at 16:36, Rain at 16:36; Snow at 16:36, Fog at 18:00; Rain at 18:00, and settled snow under the stars at 21:00.
- `weather/sheet3-foothills-bridge.jpg`: Foothills with fog in the valley at 16:24, and the day after snow at 9:00; snow falling at 9:00, the Long Bridge's bank at 16:24; the bank at 9:00, and snow there.
- `weather/sheet4-other-cities.jpg`: the Overlook in fog and the day after snow; Hillside Town in fog and in snow; the Airport in snow and in fog.
- `weather/sheet5-motion.jpg`: a crop of the street, six frames across. Rain by day and by night, 1/30 s apart; snow by day and by night, half a second apart.

Tried and changed on the way: clouds lighter than a rainy sky were outlined ghosts, so under a deck they are darker than it (the mock-up found the same); the Sun's halo showed through rain as a pale disc, and the clouds kept a quarter of their sunset colours under it, tan on purple; the Foothills' forested ridge under snow as well made the mountains grey on grey; the Long Bridge's bank ended in a ruled line at the bridge's footings until it was painted behind the bridge too; the Overlook's far expressway, painted with our own roof, ran crisp across its fog.

## Where each city stands
- **Waterfront:** all of it.
- **Foothills:** rain, snow (falling, the valley, the ridges, the town's roofs), the valley's bank, clouds. The highway isn't wet, and the pines carry no snow (on every bough it was a barcode in the mock-up).
- **Long Bridge:** the bank, rain, snow falling and on the far shore and the far city, clouds. No snow on the bridge's steel, and its deck isn't wet.
- **Overlook:** fog by the row, snow on every roof, rain falling, clouds. The streets between the roofs stay as they were.
- **Hillside Town:** fog up the hill, snow on the roofs and the headland, rain falling, clouds. The hill's scrub between the houses keeps its colour, the quay isn't wet, and the lighthouse's beams aren't brighter in fog.
- **Airport:** fog over the far shore, snow falling and on the grass and the far hills, rain falling, clouds. The runway and apron aren't wet, nothing settles on the buildings or the aircraft, and the field's lights don't come on by day in poor visibility as real ones do.
- **Pixel Spaceport:** nothing, by design.

## Settings
One knob, `K.weather`, in `cityKnobs`.

- **Weather** (`city.weather`, section Weather, a menu, standard 0):
  - 0 **Clear skies**, the standard value: the city as it was before it had weather.
  - 1 **Follow the weather**: the live report where the Mac is.
  - 2 **Cloudy**, 3 **Fog**, 4 **Rain**, 5 **Snow**: that weather, held, to see it without waiting for it.
- **Refresh Now** is on the page (`refresh: .weather` on Pixel City's entry in Scenes.swift).
- **Saved by the scene, not in Settings:** `city.weatherAt`, `city.weatherWet`, `city.weatherSnow` (see What the report can't say is kept).
- **For checking only:** `city.weatherPin` (see Checking it). Nothing in the app sets it.

## Cost
The debug build with `-O`, 2x, 1512 × 982, 6 s at noon, on 2026-11-28 with other sessions building beside it (read differences under 0.05 ms as noise). Main that evening, before the branch: Waterfront 0.58 ms CPU and 0.26 GPU a frame, repaint 3.10 ms.

| Waterfront at 12:30 | CPU a frame | GPU a frame | repaint |
| --- | --- | --- | --- |
| hidden (`unfinished` unset) | 0.48 ms | 0.17 ms | 2.84 ms |
| Cloudy | 0.49 | 0.19 | 3.15 |
| Fog | 0.47 | 0.16 | 3.39 |
| Rain | 0.53 | 0.31 | 3.18 |
| Snow | 0.52 | 0.42 | 3.47 |

- **Rain adds about 0.05 ms of CPU and 0.14 of GPU a frame, snow 0.04 and 0.25,** in every city (rain 0.26 to 0.36 ms of GPU, snow 0.37 to 0.47), as the mock-up measured. Clouds and fog add nothing a frame.
- **The repaint** goes from 2.7 to 3.0 ms with the weather hidden to at most 3.6 by day (Foothills in snow) and 4.0 at dusk and by night (the Waterfront in snow at 16:36 and at 18:00). While a report eases in there is a repaint every two seconds for a minute and a half, about 2 ms a second.
- **With the setting at 0** a frame makes one more call that returns at once, and a repaint a dozen. Hidden, the six cities measured 0.37 to 0.48 ms CPU and 0.13 to 0.22 GPU, repaint 2.70 to 3.02 ms, against main's 0.37 to 0.58, 0.19 to 0.43 and 2.97 to 3.20 a quarter of an hour earlier, under more load.
- **Frames:** rain takes Foothills, the Long Bridge, Hillside Town and the Overlook from 15 or 20 frames a second on battery to the battery's own 30 for as long as it falls. Not measured on the desktop.

## Checking it
- `./test.sh PixelCity -Xswiftc -O` runs the city's tests with these: `pixelCityClearSkiesHaveNoWeather` (Clear skies, stored or not, has no weather: nothing to ease toward, no rain or snow, the eleven clouds; the Spaceport has none whatever is picked. Until the unhiding this was `pixelCityWeatherIsHiddenUnfinished`, which also checked that a saved pick painted nothing while hidden), `pixelCityWeatherShowsEachPick` (every pick in every city, and fog, rain and snow on a wide screen and a tall one), `pixelCityWeatherGoesWhenSwitchedOff` (back at Clear skies a running scene paints what one that never had weather paints), `pixelCityRainLiftsTheBatteryRate`, and `pixelCityWeatherReadsAReport` (a report into weather, what is kept between reports, and the easing).
- **A picture of a pick:** `SNAPSHOT_SCENE="Pixel City" SNAPSHOT_DEFAULTS="city.previewTime=1,city.previewHour=18,city.place=0,city.weather=4" ./test.sh --filter everySceneRenders` (`city.place` 0 the Waterfront, 1 Foothills, 2 the Long Bridge, 3 Hillside Town, 4 the Overlook, 5 the Airport; `city.weather` as in Settings above).
- **A picture of any other weather:** with `city.weather=1`, `city.weatherPin` holds the elements by name, as words: `city.weatherPin=settled 1 cover 0.3` is the day after snow, `rain 0.3 wet 0.5 cover 0.75` drizzle, `fog 0.4` mist, `snow 1 settled 1 cover 1 wind 0.8` a blizzard. It takes the place of the live report, so no request is needed. The date isn't pinned: the Sun's hours move with the month, as the city's own pictures do.
- **Moving:** rain as frames 1/30 s apart and snow half a second apart, cropped round the street and tiled, by day and by night (sheet 5).
- **Easing and the live report** were checked once on 2026-11-28 with a scratch test and one real request (overcast, 100% cloud): before the report the scene held half cover, the report was counted into the three saved keys once, one step moved the cover from 0.5 to 0.533 and brought a twelfth cloud out, and a new scene opened on full cover with 23 clouds. Not watched on a desktop.
- **The city as before:** see the next section.

## The city as it was
With the weather at Clear skies the picture must not move, nor did it while the weather was hidden. On 2026-11-28, with it hidden, a scratch test (`scratchPaintings`, not committed) built every city at 7:18, 9:00, 12:30, 15:30, 16:30, 17:12, 21:00 and 2:00, and Pixel Spaceport at the same hours, 56 scenes, and wrote down for each the number of sprites on the canvas and, for every picture behind the traffic (the sky, the city, every cloud, the Long Bridge), its place, size and a hash of its pixels. Run on main (f3d61e8) and then on this branch with `unfinished` unset, the two files are byte for byte the same (791 lines). What moves at random (traffic, walkers, the plane, ships, aircraft) wasn't compared; nothing here touches it with the weather off. `pixelCityWeatherGoesWhenSwitchedOff` and `pixelCityClearSkiesHaveNoWeather` keep the half of that a test can still hold.

## Shortcuts
- `ponytail:` **the extra clouds' rows repeat `layOut`'s** sizes and paces, written out again in `moreClouds`. Fold the two together if either changes (the Fine pixel size will want to scale both).
- `ponytail:` **rain's clock wraps every 18 hours,** when each streak jumps once; and past a day and a half without the rebuild a long-running wallpaper gets, `u_now` itself steps coarser than a frame. Rain should count its own clock if that ever shows.
- **Snow finds a building by what changed** where it was painted, so a building painted in exactly the colours behind it gets none, and a red roof light hides the snow on its corner by night.
- **The Foothills' valley is whitened by colour** after it is painted: anything darker than 0.62 of the grass's brightness is taken for a tree and left, and the highway's four rows are skipped by number, as `drawPlain` places them. A brighter tree (an autumn broadleaf from the seasons look) would go white.
- **The wet street and the snow on it use the street's own rows** (4, 17, 21 and 26 of them), as `drawStreet` does.
- **The live mapping's numbers are judgement,** not measurement: 8 mm an hour for the heaviest rain drawn, 3 cm an hour for snow, 6 cm to cover, 90 minutes to dry.

## Still open
- **Snow on autumn leaves** (seen at the merge with the seasons, 2026-11-28): Foothills' valley is whitened by colour, so with snow lying in late October the lit half of each coloured broadleaf along the bottom goes white in a diagonal band. It reads as snow on the crown, but striped. Whitening before the bottom row of trees is drawn, or by a mask of the ground, would mend it.
- **Dave hasn't seen it.** Everything above was judged from stills and strips of frames.
- **The status line** was added at the merge (2026-11-28): `Wallpaper.statusAt` in Scenes.swift names the pick of a menu its line shows at, where that isn't the one stored as 0, and `StatusRow` in Settings.swift takes it. So `weather.status`, which `LiveWeather` already writes ("Live: … · updated 3:10 PM"), shows under Weather while it says Follow the weather. Not captured as a picture of the page yet.
- **The cities' gaps** in Where each city stands.
- **A thunderstorm** is drawn as rain: no lightning (Dave's rule against flashes).
- **Wind steers nothing but the rain and snow:** clouds and the Overlook's steam drift as before.
- **Walkers** don't carry umbrellas, and aren't mirrored in the wet street; the near lane's cars aren't either.
- **Seasons and weather together** haven't been looked at: bare trees under snow, and December's lights in fog.

## Sources
- Open-Meteo's `current` fields and WMO weather codes, as `LiveWeather.swift` reads them (CC BY 4.0, credited in Settings → About with the other weather wallpapers).
- The mock-up report, `mockups-2026-11-28/weather/REPORT.md`, for what was tried and dropped before this build.
