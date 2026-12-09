# Wind: the Place menu

Wind somewhere else. A Place menu at the top of Wind's Map section, with **My location** first, which is Wind as it was, and then ten parts of the world known for their wind: the North Atlantic's storm track, the Mediterranean's named winds, Japan's winter monsoon, the Roaring Forties off Patagonia and the Cape, the trades over the Caribbean and Hawaii, Greenland's tip jets, the Bay of Bengal's monsoon, the Great Plains. Dave, 2026-12-08: "other places build it" (`docs/wind.md`, his picks).

**Hidden until Dave says.** It is offered only while the `unfinished` default is set (`WindScene.offers(.places)`, the seam in Wind.swift). Without it Settings lists Wind's rows as before, a place left in the settings counts for nothing, nothing more is fetched or written, and the picture is the same to the byte (Checking it, below). With it, the menu is listed and the place a new user sees is still My location. `defaults write com.dtanquary.atrium wind.without.places -bool true` hides this one look while `unfinished` is set.

- **Files:** `Sources/Atrium/WindPlaces.swift` holds the places, the menu's two rows and everything a place costs (`WindPlace`). Wind.swift has the seams it goes through (How it works). The tests are `Tests/AtriumTests/WindPlacesTests.swift`.

## Settings

| Key | Label | Stored | Standard | Notes |
|---|---|---|---|---|
| `wind.place` | Place | 0 My location, 1 North Atlantic, 2 Mediterranean, 3 Japan, 4 Patagonia, 5 Caribbean, 6 Hawaii, 7 Iceland and Greenland, 8 Cape of Good Hope, 9 Bay of Bengal, 10 Great Plains | 0 | stored by its position in `WindPlace.all`, so a new place goes at the end and none is ever moved or cut from the middle |
| `wind.placeZoom` | Zoom | 0 Region, 1 Half the continent | 1 | shown while a place is picked, in place of Wind's own Zoom |
| `wind.zoom` | Zoom | as before: My town, My region, Half the continent | as before | shown while Place is My location; untouched by a visit to a place |

With every look offered the Map section reads Place, Zoom, Height, Isobars, Background (captured with Japan picked, 2026-12-09). Height and Isobars (`docs/wind/data.md`) are listed while Wind's own Zoom is not My town, at a place too: a row is shown by one setting, and theirs is `wind.zoom` (Still open).

The labels are short, as Wind's other menus are: "North Atlantic" for the North Atlantic and the British Isles, "Patagonia" for Patagonia and the Drake Passage, "Hawaii" for Hawaii and the trade winds.

### What Zoom means at a place
A place has its **region** (800 km across) and **half its continent** (3,500 km), and no town. A town is somebody's own: "My town" of the Drake Passage is 100 km of open sea, and of Japan it is a spot nobody chose. So the row under Place changes with the pick: at My location it is Wind's Zoom with its three choices, and at a place it is a Zoom of its own with two (`WindPlace.rows`, one `Knob` shown when Place is 0 and the other hidden then, both labelled Zoom). They are two settings, not one relabelled, so that the zoom you keep at home, a town say, is still there when you come back from Japan (`WindScene.zoomPicked` gives the one in force). A place opens on half the continent, where its wind is.

### The places, and why each centre
Each place has two centres: one for half the continent, set so that the wind it is known for is in the frame, and one for the region, on the land or strait worth a closer look. The frame is given for a 14-inch display (1512 × 982 points); a wider display shows the same span across and less up and down. `windPlacesFrameTheirWind` holds each to its landmarks.

| | Place | Half the continent | In the frame | Region | In the frame |
|---|---|---|---|---|---|
| 1 | North Atlantic | 55° N 12° W | 39° W–15° E, 43–64° N: the storm track from mid-ocean to Norway, the British Isles right of the middle where the lows arrive, Biscay below | 53.5° N 6.2° W | Ireland whole and the Irish Sea, Mizen Head to Malin Head, Liverpool and Belfast. All of the British Isles don't fit 800 km |
| 2 | Mediterranean | 40.5° N 14.5° E | 6° W–35° E, 30–50° N: Gibraltar to Cyprus, with the mistral's Gulf of Lion, the bora's Adriatic, the sirocco's Libyan coast and the meltemi's Aegean, and the Black Sea in the corner. Two degrees north of the sea's own middle, for less of the Sahara, which is pale under a dark map | 38.5° N 14.5° E | Sicily, Calabria and the Tyrrhenian, the Strait of Messina in the middle |
| 3 | Japan | 36.5° N 138° E | 118–158° E, 26–46° N: Korea and the Sea of Japan, which the winter monsoon crosses, and the Pacific storm track to the east | 36.5° N 138° E | Honshu's waist: Tokyo, Niigata, Kanazawa, the Noto peninsula |
| 4 | Patagonia | 52° S 68° W | 94–42° W, 41–61° S: the westerlies meeting the Andes, Cape Horn, the Drake Passage to 61° S, the Falklands | 52.5° S 70° W | the Strait of Magellan: Punta Arenas, Torres del Paine and the ice field, Río Gallegos |
| 5 | Caribbean | 16° N 73° W | 89–57° W, 6–26° N: the trades from Barbados to Yucatán, Cuba and the Bahamas above, the low-level jet off Colombia below | 18.8° N 71.3° W | Hispaniola whole, which splits the trades, and the Windward Passage |
| 6 | Hawaii | 21° N 157° W | 174–140° W, 10–31° N: the trades across open ocean, the islands small in the middle with their wind shadow | 20.6° N 157.5° W | every main island, Kauai to the Big Island, and the channels between, where the trades squeeze |
| 7 | Iceland and Greenland | 64° N 31° W | 67° W–5° E, 52–73° N: Cape Farewell and its tip jets, the Denmark Strait, Iceland, the Faroes, Scotland in the corner. A degree south and east of the first try, for less of the ice sheet, which Mercator stretches | 64.9° N 18.8° W | Iceland whole, with Vatnajökull |
| 8 | Cape of Good Hope | 38° S 20° E | 0–40° E, 27–47° S: southern Africa across the top and the Roaring Forties under it, Durban to the mid-Atlantic | 34.2° S 19.2° E | Cape Town, the Cape and Cape Agulhas, with the sea to the south-west that the south-easter blows out over |
| 9 | Bay of Bengal | 15° N 88° E | 72–104° E, 5–25° N: India's east coast to Myanmar, Sri Lanka, the Andamans, the monsoon and its cyclones | 21.3° N 89.5° E | the head of the bay, where the cyclones land: Kolkata, the Sundarbans, Chittagong |
| 10 | Great Plains | 40° N 99° W | 120–78° W, 29–49° N: the Rockies to the Great Lakes, the downslope winds off the Front Range and the low-level jet up from the Gulf | 39.5° N 101.5° W | the High Plains under the Front Range: Denver, Hays, North Platte |

## How it works
- **One field a place.** `WindField.shared` is now the field of the place picked (`WindPlace.field`): where you are, or one of the ten, each a `WindField` of its own with its own forecasts and its own last try, kept for the run of the app. So what one place fetched and when it last asked are never another's. The place left lets go of its forecasts in memory (`forget`); they are on disk.
- **Where a place is** is one value handed in: `WindField.centre(zoom)` gives the place's centre for the zoom, or `Location.shared.coordinate` at home, and `poll`, the made-up breeze and the map all take it from there. The map is drawn at the forecast's centre, as at home, so a place needs nothing of its own in `WindMap`.
- **The cache's file name** is one small function: `WindPlace.file(_:place:)` turns home's `wind-<zoom>-3.plist` into `wind-<zoom>-3-p<n>.plist` for place n, beside it in `~/Library/Caches/com.dtanquary.atrium/`. `WindField.file(zoom)` is what `poll`, `updated` and `forecast` read and write.
- **What to ask** is `WindField.wanted(zoom:force:)`, lifted out of `poll` so a test can count calls without a network: the points it would fetch now, or nil while what it has is still good, it asked too lately, or Wind's share of the allowance is spent.
- **One count of calls.** Every place's field counts on the one `WindCalls` beside the forecasts (`wind-calls.json`, `docs/wind/data.md`), which refuses a fetch past 8,000 calls in a day or 4,000 in an hour and holds each request until the minute has had no more than 400. One thing was added to it for the places, in `WindField.turn`: the day and the hour are asked again as each request goes, in the same step that counts it, and not only as its fetch begins. A request is counted as it is sent, so a fetch begun while another's requests were still waiting their turn saw the count without them: a place's look let begin beside a fetch in full at the place before, or beside home's, could together have passed the hour's 4,000, and Refresh Now at one place after another could have begun a fetch in full at each, 1,457 calls apiece, with only the first request of each counted. Now a request whose turn comes with no room left is not sent and not counted, its fetch stops there, and what had landed of a fetch in full is kept for three hours for the next try to go on from, as after any request that fails (`windPlacesTakeTurnsOnOneCount`). It holds at home too, where it can only bite when Zoom is changed with a fetch on its way and the count within a fetch of a limit.
- **A first look is coarser.** A place picked within the last 30 minutes (`WindPlace.settle`) asks on a town's grid, 12 × 8 (`WindPlace.first`): 96 calls in one request, where the zoom's own grid is 384 at the region and 1,457 at half the continent. It is kept on disk as the place's forecast, on its own grid (a place's cache is read back on whichever grid it was asked on; home's only on the zoom's own). Once the place has stayed, the look counts as stale and the place asks in full, exactly as home does: the same grid, the same requests a minute apart at half the continent, and the first of them, the whole view on 24 × 16, takes over from the look as it lands. A place that was already picked when the app launched, or one refreshed by hand (Refresh Now), asks in full at once. Why 12 × 8 and not finer: Open-Meteo lets 600 calls a minute through and Wind keeps to 400, so four looks of 96 fit a minute, where a look of 384 (what half the continent's grid was until 2026-12-08, and still the first request of its fetch) would be one place a minute, with the made-up breeze over every place flipped to sooner than that.
- **Never an empty picture.** A place with no forecast yet shows the made-up breeze, as home does, at the place's centre; south of the equator it is mirrored north to south, so its low turns clockwise as lows do there (`WindPlace.southern`). The map is the place's own from the first frame. The scene asks the field for the forecast every 5 seconds while a place is on show (the forecast alone: the map's tiles and the live satellite keep to their five minutes), and the field tries at most every 90 seconds (`WindPlace.retry`) until something real has landed, where home waits 10 minutes, and never while a request of its own is still waiting its turn in the minute.
- **One model.** A place asks for `models=gfs_global` at both zooms (see Which model).
- **What counts as strong.** The streaks' colour and brightness are scaled against a strong wind (`u_ref`). At home that is the forecast's strongest (`WindField.texels`, which for half the continent's finer grid takes the strongest that four neighbouring points share). At a place it is the speed that all but a hundredth of the forecast's first day stays under, at the height on show (`WindPlace.strong`, counted in steps of a quarter of a metre a second): in the Bay of Bengal on 2026-12-08 the strongest cell was a squall of 27 m/s on the grid's bottom row, off the screen, and the monsoon's 8 m/s across the whole bay was drawn dim under it. Across the ten places that night the strongest cell was 11 to 150% above that speed. The field's own encoding still runs to the very strongest, so no streak's speed or direction changes.
- **Refresh Now** and the line that says when the forecast arrived (`Refresh.wind` in Scenes.swift) follow the place and the zoom in force.

### With the live satellite
Satellite, live (`docs/wind/satellite.md`) takes its view from the map as drawn, so it follows a place with nothing done for it. On a 14-inch display the Caribbean, the Great Plains and Patagonia get GOES-East's picture and Hawaii GOES-West's, at both zooms; the other six are out of the satellites' sight and show yesterday's satellite, and `LiveClouds.status` gives the line under the Background menu that says so. No place is too close for it, having no town. `windPlacesUnderTheLiveSatellite` holds the clear cases; Patagonia is 66° from GOES-East against the 70° it sees to, so a change to that limit could drop it, and the test leaves it out.

Looked at on 2026-12-08 with that night's pictures, fetched for these four views: the cloud lies under the wind it belongs to at all four, at both zooms, in Dark Mode and Light Mode. By night a place with few city lights (Patagonia, the open sea round Hawaii) is cloud and streaks with no coast to say where the land is, which is the live picture's nature at night and not a place's.

### With the heights, the isobars and the palettes
All three (`docs/wind/data.md`) work at a place with nothing done for them: a place's request asks for what home's does (`WindField.variables`), its look included, so a Height or the isobars picked show from the first look on. Looked at on 2026-12-08 over that night's forecasts: Cloud level and Jet stream over the North Atlantic, the jet over Japan (one straight river from Korea to the Pacific) and over Patagonia, isobars over the North Atlantic, Patagonia, Greenland and Iceland's region with their highs and lows marked where the spirals are, Ember over the Caribbean, Aurora over Greenland and Brass in Light Mode at the Cape; and all of them at once over the live satellite at the Great Plains, the Caribbean and Patagonia. Two things seen that are the looks' own and not a place's: Cloud level over the Bay of Bengal is dim, since a wind is counted strong there at 18 m/s and the tropics' wind at 850 hPa is no stronger than at the sea; and isobars drawn from a first look's twelve columns marked one high twice.

### Pale land in Dark Mode
At a place in Dark Mode, over Earth by day or Terrain and sea floor, the picture's pale land is held down before it is laid over the ground. Greenland's ice sheet was a pale slab across a sixth of the picture at half the continent, the Sahara a light band along the Mediterranean's foot, and the Andes' icefields, the Alps' snow and Iceland's glaciers white spots, in a wallpaper that is dark; and the streaks crossing them were lost. Dave has not said so of Wind; of Flowing Gradient's dark palettes he said "when I said dark I meant dont use any light colors" and "use greys not whites, and darker ones" ([flowing-gradient.md](../flowing-gradient.md), 2026-12-04), and the lead asked for this on the strength of that.

- **The bend** (`WindPlace.knee`): the picture's brightness, of 1 for white, is left alone up to 0.25, bends over to 0.45, and above that keeps a fifth of each step brighter, a line through 0.35. White is drawn as 0.48. The colour is scaled with it, so the hue stays.
- **How:** `WindPlace.held` rewrites one expression of the map's shader source, Dark Mode's half of an image's line, and puts the bend's function before it; the scene keeps that second shader (`heldShader`) beside the map's own and wears it while `WindPlace.holds` says so. It is a second source and not a switch on a uniform: a branch on a uniform can move a pixel where it never runs (`Sources/CLAUDE.md`), and where you are is not to change by a bit. The veil the live satellite fades by takes the map's own source, which is right: nothing held is ever under it.
- **Where:** at a place, in Dark Mode, with Earth by day or Terrain and sea floor on the map. Not where you are; not in Light Mode, where pale is the paper; not over Shaded relief or Earth at night, which are no picture of the ground.
- **Not over the satellites.** Their pale is cloud, which is the picture. Satellite, live is already dimmed as a whole, by its mean (`LiveClouds.dim`), and is left to that. Satellite, yesterday was tried with the bend at the Caribbean: darker, the streaks clearer, and the cloud flattened into grey patches with nothing inside them, which is what `docs/wind/satellite.md` found of a curve that bends only the lights. So it is left as it is at home, and is now the palest background a place has (Still open).

What it does, measured on the map with the streaks thinned to a tenth (grey of 255, the green of each, at the standard Opacity):

| | Greenland's ice | Vatnajökull | The Sahara | Anatolia's plateau | Europe's farmland | The pampas |
|---|---|---|---|---|---|---|
| Before | 105 | 102 | 73 | 54 | 32 | 39 |
| Held | 59 | 58 | 52 | 47 | 32 | 39 |

The sea is 18 in both. At the Caribbean, which has no ice or desert, 2.7% of the picture moves by more than 2 of 255 and 0.6% by more than 8: the Bahama banks' shallows and the Guajira's desert, pale ground too. The coasts are untouched, being the edge between a held grey and the sea. Inside the ice and the sand a fifth of the shading is left, which at wallpaper size is little: Greenland's sheet had none to lose (flat white in Blue Marble), the Sahara's ridges and Vatnajökull's surface are faint where they were plain. That is the price of the slab going, and the dark mountains in the sand and the glaciers' outlines are as they were.

Strengths tried on 2026-12-09, each at Greenland and Iceland at half the continent, Iceland's region, the Mediterranean, Patagonia and the Caribbean (`/private/tmp/claude-501/s/760746316462/scratchpad/wind-places/pale-strengths.jpg`):

| | The bend | Greenland's ice | The Sahara | Ordinary land |
|---|---|---|---|---|
| Before | none | 105 | 73 | |
| A shoulder that flattens to a ceiling, three of them | from 0.4 under 0.7, 0.3 under 0.55, 0.25 under 0.45 | 69, 59, 52 | 62, 55, 50 | the last took Spain's plateau from 50 to 45 |
| Gentle | 0.25 to 0.45, then 0.35 of each step | 67 | 57 | as it was |
| **Chosen** | 0.25 to 0.45, then 0.2 | 59 | 52 | as it was |
| Strong | 0.25 to 0.45, then 0.1 | 53 | 49 | as it was |
| Strong, begun lower | 0.2 to 0.4, then 0.15 | 52 | 47 | the pampas 39 to 38, Anatolia 54 to 43, Spain 50 to 43 |

The shoulder was the first curve tried and was dropped: it runs flat at the top, so everything pale lands on one grey. Of the sloped ones the gentle left the ice a third lighter than Europe's land is from the sea, still the first thing seen; the strong buys 6 of 255 over the chosen and halves what shading is left; and beginning lower starts to darken dry land that is not pale. The chosen one is where the ice stops being the picture's subject and ordinary land has not moved.

Cost: none that shows. Greenland at half the continent drew at 1.38 ms of GPU a frame before and 1.39 after, the other places within 0.05 ms either way (debug build, 1512 × 982 points at two pixels a point).

### The date line
The map is mended and the forecast needed nothing. A view that reached past 180° asked NASA for tile columns that don't exist and skipped them, leaving a bare strip; they now come from the map's other edge and keep their own numbers to be drawn by (`WindMap.earthTiles`), as the shaded relief's already did. The forecast's grid was already asked for inside ±180° and its middle found across the jump. `windMapCrossesTheDateLine` checks both, and a render centred at 41° S 178° E shows New Zealand with the Chatham Islands in place east of the line. This is for anyone who lives there: none of the ten places reaches the line. Hawaii comes nearest, its grid's west edge at 177.2° W.

### Which model
Open-Meteo's page on its models (https://open-meteo.com/en/docs, read 2026-12-08) says that `best_match` "automatically combines the most suitable weather models for the requested coordinates", that "Regions are evaluated from top to bottom and the first match determines the model combination", and that "For each weather variable and forecast hour, the highest-resolution model takes precedence", on "a global backbone of DWD ICON, NOAA GFS and ECMWF IFS". Its regions, in its order: "Netherlands & Belgium", "Scandinavia", "United Kingdom & Ireland" (UKMO UK 2 km & Global 10 km), "Central Europe" (ICON EU & ICON D2), "France & Western Europe" (AROME France HD & ARPEGE), "Northern Europe & Iceland" (DMI HARMONIE), "North America" (NOAA RRFS), "Japan" (JMA MSM), "Remaining Europe" (ICON EU) and "Everywhere else" ("Global models only").

So a place's region under `best_match` would be UKMO's 2 km model over Ireland, DMI HARMONIE over Iceland, JMA MSM over Honshu, one or two of Europe's over Sicily, the North American model over the High Plains, and a blend of three global models over the Strait of Magellan, the Cape and the head of the Bay of Bengal. The page doesn't say where "North America" ends, so Hawaii and Hispaniola could be either. Ten places, at least six different sources, each with its own way of reading a coast or a lake. Wind already found what a join between models and a fine model's lone lake cell do to half a continent (`docs/wind.md`, Open-Meteo), and a place's two zooms should show the same weather. So a place asks for GFS alone at the region too: NOAA's global model, "0.11° (~13 km)" at the surface, run "Every 6 hours" (https://open-meteo.com/en/docs/gfs-api), the whole world from one source with no borders. Home's region is as it was, `best_match`.

What that costs: a region's points are 42 km apart on the full grid and half the continent's 90 km, so GFS's 13 km is finer than the grid at both zooms, and what a 2 km model would add over GFS (a sea breeze, a valley's own wind) mostly falls between the points anyway.

**Not checked by a fetch:** what `best_match` looks like across a region abroad. The allowance went on the places themselves. Another builder's probe of five single points (US, UK, Japan, Sydney, Paris, in the shared folder) shows `best_match` answering at each with nothing missing, which says nothing about joins.

### South of the equator, the tropics and high latitudes
- **Patagonia** (61° S at the frame's foot): the grid's rows run south to north as everywhere, and its middle is found by the rows' mean northing, which works either side of the equator. In the forecast of 2026-12-08 the low in the Scotia Sea (991 hPa at 59° S 48° W) has negative vorticity, clockwise, as it should, and the North Atlantic's and Iceland's have positive. The picture is drawn from that by the same code as home's (`parsesWindGrid` holds its directions); it was looked at as stills, not watched moving.
- **The Bay of Bengal** (2° N at the grid's foot): small squalls far stronger than everything round them are what the tropics do, and one set the scale for the whole picture (What counts as strong, above). The winter monsoon's steady north-easterly now reads as wind.
- **Iceland and Greenland** (73° N at the frame's top): Mercator draws the top of the frame 1.5 times the size of the middle, so the ice sheet is large, and the grid's points, even on the map, are closer together on the ground toward the pole. Nothing breaks: the nearest any grid comes to a pole is 74° N, and the test holds every place under 80°. Greenland's ice is the palest thing in any of the ten pictures (Still open).
- **No gaps.** Every one of the twelve forecasts fetched (the ten at half the continent, Hawaii's and Iceland's regions) had a value at every point and hour: GFS covers open ocean and ice alike.

## Cost

### Calls to Open-Meteo
Every point of a grid is a call against 10,000 a day, 5,000 an hour and 600 a minute, of which Wind keeps to 8,000, 4,000 and 400 (`WindCalls`).

| | Region | Half the continent |
|---|---|---|
| A place first shown: its look, 12 × 8 in one request | 96 | 96 |
| Stepping through all ten in one sitting | 960 | 960 |
| A place that has stayed 30 minutes: the zoom's grid in full | 384 | 1,457, in four requests a minute apart |
| A day at home, Wind on screen all day | 1,536 (384 every 6 hours) | 2,914 (1,457 every 12 hours) |
| A day at a place the app was launched on, or any day after the one it was picked on | 1,536 | 2,914 |
| The day a place is picked | 1,632 | 3,010 |
| Coming back to a place while its forecast is good (6 hours, 12 hours) | 0 | 0 |

- **Stepping through every place costs under 4,000:** 960 at either zoom and 1,920 at both, counted by `windPlacesCostLessThanADayAtHome`, which asks each place's field what it would fetch.
- **A day at a place is a day at home, and the day it is picked has its look on top.** A place that has stayed asks for home's grid on home's schedule, call for call (the same test). The look is 96 more on the day of the pick: a thirtieth of the day at half the continent, a sixteenth at a region. So the rule "a day spent on any one place costs no more than a day at home" is met from the second day and missed by the look on the first. The other way was weighed and not taken: a first look that is the first request of the place's own fetch (384 calls on 24 × 16, the rest going on from it once the place has stayed) makes the day exactly home's, and makes stepping through the menu 3,840 calls at one place a minute, with the hour's share gone by the tenth.
- **Coming back fetches nothing** while the place's forecast is good (`windPlacesKeepTheirOwnForecasts`).
- **By the minute:** four looks fit Wind's 400 a minute; a fifth waits its turn, up to a minute, over the made-up breeze. Flipping through all ten as fast as the menu allows has them all real in a little over two minutes. A look picked while another place's fetch in full is on its way (three minutes of every 12 hours it has stayed) can wait behind that fetch's requests.
- **By the hour:** a place asks in full only after half an hour's stay, so left to itself no hour holds more than two fetches in full, and with every place's look beside them that is 3,874, inside Wind's 4,000. Refresh Now can ask for more (a fetch in full at each place it is pressed on, 15 minutes after that place last asked), and there the count is the stop, asked at every request (How it works, One count of calls).
- **Stepping through all ten at both zooms, then settling on one,** against the 8,000 a day the count allows:

  | | Calls | Of 8,000 |
  |---|---|---|
  | The twenty looks, ten places at two zooms | 1,920 | 24% |
  | Settled at half the continent: in full half an hour on, and again 12 hours after | 2,914 | |
  | That day in all | 4,834 | 60% |
  | Settled at a region instead: in full half an hour on, then every 6 hours, four in the day | 1,536 | |
  | That day in all | 3,456 | 43% |
  | The same, after a day of home at half the continent: one of home's fetches is still inside any 24 hours that hold both of the place's | up to 6,291 | 79% |

  The first hour holds the looks and the first fetch in full, 3,377 of its 4,000. If home had fetched half the continent in full inside that same hour (1,457 more), the place's fetch in full is refused when its half hour is up, and the place stays on its look, up to half an hour longer, asking the count every 5 seconds until home's fetch is an hour old. The most a day of quick browsing can ask is a look at every place each time its last has run out (every 12 hours at half the continent, every 6 at a region): 5,760 calls for stepping through all twenty views four times a day, six hours apart. Slow browsing, half an hour or more at each place, is a fetch in full at each, and five of those at half the continent are 7,285: there the count is what stops the day. Past 8,000 nothing is asked, at home neither, until the day's oldest calls are a day old.
- **While the count refuses,** a place with a forecast kept shows that, a look or a full grid: a day's hours at a region and two at half the continent, and past the last of them that hour's wind, held, as home does. A place with nothing kept shows the made-up breeze, centred on it, with no word that it is not the real wind, and Refresh Now does nothing and says nothing (Still open). The place asks the count again every 5 seconds it is on screen, a file under a kilobyte, so its look arrives within seconds of there being room.

### Disk
- **Forecasts:** at most twenty files, one for each place and zoom, `wind-<zoom>-3-p<n>.plist`, in the cache's own format (`WindField.Forecast.kept`): four bytes a value. A look is 38 KB (96 points, 49 hours, east and north), a region in full 77 KB and half the continent in full 571 KB, so ten places settled on at both zooms are 6.5 MB; with the heights and the isobars offered each file holds seven grids for two, 23 MB in all (an 18 × 12 trial forecast with all seven measured 297 KB). Each is deleted once it is two days old (`WindPlace.keep`: its hours have run out by then), whenever any forecast of Wind's lands (`WindPlace.prune`, `windPlacesForecastsAreDeletedAfterTwoDays`, `windPlacePollsThroughToDisk`). If Wind is never shown again they stay until macOS clears the caches, still twenty at most.
- **Map tiles** go in the tile cache Wind already has, which `EarthTiles.prune` holds to 200 MB. Earth by day for all ten places at both zooms on a 14-inch display is 677 tiles, 14 MB.
- **The live satellite's pictures** are the satellite look's own, bounded there (`docs/wind/satellite.md`): a place is one more view.

### Each frame
Nothing is added: a place is the same shader over another map. Measured in a debug build at 1512 × 982 points, two pixels a point, by `windShots`, on 2026-12-08 after the merges:

| | GPU a frame | CPU a frame | Building the scene |
|---|---|---|---|
| Home on main, seventeen looks | 1.29–1.66 ms | 0.51–1.34 ms | 41–806 ms |
| Home on this branch, the same seventeen | 1.28–1.89 ms | 0.41–0.53 ms | 29–440 ms |
| The ten places, half the continent | 1.12–1.59 ms | 0.42–0.51 ms | 164–267 ms |
| Places at the region | 1.54–1.62 ms | 0.43–0.47 ms | 101–141 ms |
| A place with isobars | 1.54–1.60 ms | 0.42–0.49 ms | 260–403 ms |
| A place with the live satellite, isobars, a height and a new palette | 1.24–1.55 ms | 0.43–0.49 ms | 200–258 ms |

The two rows for home drew the same seventeen pictures to the byte; main's run had another session's work beside it, which is the whole of the difference in its CPU and building times, and the one look at 1.89 ms was 1.62 on main. Building a place is building home somewhere else: nearly all of it is drawing the map from its tiles, and the isobars' lines where they are on. Every 5 seconds a place also counts its forecast's speeds for the scale, 6.9 ms in a debug build for a day of half the continent's grid, 36,425 of them (`windPlacesScaleToTheirWindNotOneSquall` prints it). Not measured in a release build, nor with `LIVE_COST`.

## Checking it
```sh
./test.sh WindPlaces                      # the Place menu's tests
SNAPSHOT_SCENE=Wind ./test.sh WindTests   # Wind's own
./test.sh WindT WindPlaces WindSatellite WindData   # Wind's, with the looks beside it
./test.sh shared                          # Scenes.swift is touched (Refresh.wind)
```
- **Pictures of the places**, several looks in one queued run, each saved as `<name>.jpg` with its cost and a hash of its pixels:
  ```sh
  WIND_CACHE=/some/folder WIND_SEED=1 SNAPSHOT_DIR=/some/dir \
  WIND_SHOTS="japan:unfinished=1,wind.place=3;japan-region-light:unfinished=1,wind.place=3,wind.placeZoom=0,appearance=light" \
  ./test.sh --filter windShots
  ```
  - `WIND_CACHE` names a folder to use in place of the app's caches, for forecasts (`wind-2-3-p3.plist`), the count of calls, tiles (`earth/day/6/…`) and, in this test, the live satellite's pictures (`wind-live/…`). The tests never fetch, so a place with nothing in that folder renders as the made-up breeze over a plain ground. An Open-Meteo reply saved beside where a place keeps its forecast, as `wind-2-3-p3.json`, is kept as that forecast before the first picture, on whichever grid its points make (12 × 8, 18 × 12, 24 × 16 or the zoom's own).
  - `WIND_SEED` fixes the streaks' noise, so two renders of the same wind and map are the same to the byte.
- **What a look at every place needs fetched:** `WIND_PLACES_LIST=/some/file.tsv ./test.sh --filter windPlacesList` writes a line for each tile (its address and where the app keeps it), for the live satellite's picture of each view the satellites see, and a trial request for each place's first look with where to save its reply (`WIND_PLACES_GRID=24x16` for another grid). `WIND_PLACE=7` lists one place alone, and `WIND_PLACES_BACKGROUND=4` another background's tiles than Earth by day's (4 the terrain, 5 yesterday's satellite). The trial request is the test's own, with the nine variables the heights and isobars may want; nothing in the app sends it.
- **Hidden means unchanged:** seventeen of home's looks were hashed with `windShots` on main's own Wind.swift and Scenes.swift (with the noise's seed as its one change and this look's file taken out) and on this branch: the same seventeen hashes (2026-12-08, against main at d8e8ccd). Ten are with `unfinished` unset; seven with it set and Place at My location, among them a Height, the isobars, the live satellite and a new palette picked. A place left in the settings while `unfinished` is unset, or with `wind.without.places` set, draws the standard picture to the byte. `windPlacesStayHiddenUntilOffered` holds the rows and the field to it. The pictures are of home and were deleted; only the hashes were kept.
- **Pale land held down** (2026-12-09): before and after at the five views above, Terrain at Greenland and the Comets look, in `/private/tmp/claude-501/s/760746316462/scratchpad/wind-places/pale-before-after.jpg`, all from that night's forecasts with their times set ten days back, so each picture repeats to the byte. Home's seventeen looks hash as they did on main, all seventeen. At a place, to the byte as before: Light Mode over Earth by day and over the terrain, Shaded relief, no map, Satellite, yesterday, Satellite, live, and a place left in the settings with `unfinished` unset. `windPlacesHoldPaleLandDown` holds the rest: the second source is the first with one expression changed, it is worn only at a place in Dark Mode over the two pictures of the ground, and a ramp of greys drawn through both on the GPU comes out untouched by the map's own and bent by the copy, with no grey brightened, no step, and white at 122 of 255.
- **Alone and together:** a place's picture with every other look left out (`wind.without.height`, `.isobars`, `.satellite`, `.palettes`) and with all of them offered and none picked is the same to the byte, at four looks, and so is each of them left out singly. A place's forecast blends by the clock, so its hash only repeats from a forecast whose hours have all passed: the check used copies of that night's replies with their times set ten days back.
- **In the app** (Dave): `defaults write com.dtanquary.atrium unfinished -bool true`, relaunch, Settings → Wind → Place. Each place picked is 96 calls to Open-Meteo, and one stayed on for half an hour its grid in full.
- **A real fetch for a place, not run** (Still open, Not checked): `windPlaceFetchesAsTheAppWould` asks through the app's own request, with a count of its own in a folder of its own, checks what the app keeps of the reply and leaves the reply where `windShots` reads it with `WIND_CACHE`. It spends this Mac's Open-Meteo calls, so it waits for Dave's word that live fetching is on again:
  ```sh
  WIND_PLACE_FETCH=/some/folder ./test.sh --filter windPlaceFetchesAsTheAppWould                     # the North Atlantic's first look: 96 calls, one request
  WIND_PLACE_FETCH=/some/folder WIND_PLACE_FULL=1 ./test.sh --filter windPlaceFetchesAsTheAppWould   # as once it has stayed: 1,457 calls in four requests, a little over 3 minutes
  ```
  `WIND_PLACE=3` is another place by its number in the menu, and `WIND_PLACE_ZOOM=1` its region (384 calls in full).
- **In the app without a call to Open-Meteo** (Dave's word of 2026-12-08, `docs/weather.md`: no trial fetches for now). The night's forecasts are kept as the app keeps them in `/private/tmp/claude-501/s/760746316462/scratchpad/wind-places/cache/`, all ten places at half the continent and Hawaii's and Iceland's regions, good until 2026-12-11 02:00 UTC. Copied beside home's, with Wind's count of the day's calls written as spent, the app draws the places from them and asks for nothing for 24 hours, at home neither (home shows what it has kept, or its made-up breeze if this build has not fetched yet):
  ```sh
  cp /private/tmp/claude-501/s/760746316462/scratchpad/wind-places/cache/wind-*-3-p*.plist ~/Library/Caches/com.dtanquary.atrium/
  printf '[[%s,8000]]' "$(date +%s)" > ~/Library/Caches/com.dtanquary.atrium/wind-calls.json
  ```
  Not done here: the app's caches are not a builder's to write in. The map's tiles still come from NASA as each place is first shown.
- **The trial replies** are in `/private/tmp/claude-501/s/760746316462/scratchpad/shared/`, named `wind-place-<place>-<continent or region>-gfs_global-<grid>-49h-9vars-2026-12-09T0342Z.json` with each one's headers beside it: all ten at half the continent on 18 × 12, the North Atlantic again on 24 × 16, and Hawaii's and Iceland's regions. 2,977 calls of the 3,000 allowed, all spent before half the continent's grid grew and the first look shrank: the pictures of 2026-12-08 are drawn from those, and a first look was seen only as a stand-in, a saved forecast read off at the look's 96 points.

## Shortcuts
- **The first look's grid is one size** for both zooms, 12 × 8. It is soft: over Japan on 2026-12-08 a low south of Honshu showed as a bend in the flow where 18 × 12 drew its spiral. Half an hour on, the full grid replaces it.
- **When a place was picked is kept in memory** (`WindPlace.pickedAt`). A relaunch counts as settled and asks in full, so relaunching at each of ten places in a row would cost ten full fetches. Nobody does that; the day's count is the stop.
- **A fetch begun for a place carries on after the place is left**, its look or its full grid, and is kept for coming back to. Stopping it would mean the field knowing what Settings holds.
- **The places' files are pruned only as a forecast lands.** If that ever leaves them too long, prune at launch too.
- **The retry is a fixed 90 seconds**, with no back-off. While Open-Meteo is down, a place with nothing to show asks once every 90 seconds it is on screen; with the hour's or the day's share spent it asks the count every 5 seconds, a file under a kilobyte.
- **A fetch is let begin by what has been sent, not by what is promised.** `wanted` asks the count for the whole fetch, and requests still waiting their turn aren't in it; `turn` asks again for each request as it goes, so nothing passes the count, and the price is a fetch in full that can stop part of the way and go on at the next try, ten minutes after it began. Counting a fetch whole as it begins would spare that, and needs a second list beside the count: the one list is also what paces the minute, by when each request really went.

## Still open
- **The day a place is picked costs its look more than a day at home** (Cost): 96 calls. Said plainly because the rule this was built to says "no more than". If Dave or the lead wants the letter, the first look becomes the first request of the place's own fetch, at one place a minute.
- **Not checked: a real first look, and the full grid at a place that has stayed.** Neither the 12 × 8 look nor the 47 × 31 grid has been fetched for a place: the night's allowance was spent before `wind-data` changed the grid, and then Dave's word of 2026-12-08 stopped every trial fetch (`docs/weather.md`). What a place draws after its half hour is home's own fetch at another centre, which `wind-data` checked at the stand-in place; the look's request is that same request with 96 points and `gfs_global` named; and both were run end to end with the network stood in for (`windPlacesKeepTheirOwnForecasts`, `windPlacePollsThroughToDisk`). What that leaves unseen is Open-Meteo's answer to the look's own request, a real look's picture, and a full grid's picture at a place. For a day Dave says live fetching is on again, each of these checks one, and neither has been run:
  ```sh
  # a real first look: 96 calls
  WIND_PLACE_FETCH=/some/folder ./test.sh --filter windPlaceFetchesAsTheAppWould
  # the full grid at a place that has stayed: 1,457 calls, a little over 3 minutes
  WIND_PLACE_FETCH=/some/folder WIND_PLACE_FULL=1 ./test.sh --filter windPlaceFetchesAsTheAppWould
  # either one's picture, from the reply it leaves (no call)
  WIND_CACHE=/some/folder WIND_SEED=1 SNAPSHOT_DIR=/some/dir WIND_SHOTS="atlantic:unfinished=1,wind.place=1" ./test.sh --filter windShots
  ```
  In the app the same shows in Wind's count: with `unfinished` set and the North Atlantic picked, `cat ~/Library/Caches/com.dtanquary.atrium/wind-calls.json` gains one entry of 96, and half an hour on four more a minute apart, 384, 358, 358 and 357, as `plutil -p ~/Library/Caches/com.dtanquary.atrium/wind-2-3-p1.plist | grep -E '"(cols|rows)"'` goes from 12 and 8 to 47 and 31.
- **A place picked while the count refuses says nothing.** It shows the made-up breeze with no word that it is waiting, and Refresh Now is silent when refused (`wind-data`'s, the same at home). The mend is a line under Place, as Weather's live report has under its menu; a wallpaper has one `status` line, under one knob at one pick, and Wind's is the live satellite's under Background (`statusAt: 6`), so a second needs Settings.swift to take more than one.
- **Half an hour to the full grid** is on the careful side, after Dave's "slow down open meteo usage" of 2026-12-08: a place somebody means to keep is soft for its first half hour (launching the app on it, or Refresh Now once its 15 minutes are up, asks in full at once). Ten minutes was tried in the code and would do, at up to two more fetches in full an hour for someone browsing slowly.
- **Height and Isobars are hidden at a place while Wind's own Zoom is My town**, and what is stored for them still applies there. A row can be shown by one setting, and theirs is `wind.zoom`; mending it needs a row that two settings can show, in Settings.swift.
- **Cloud level is dim in the tropics** and a first look's isobars can mark a high twice (With the heights, the isobars and the palettes): both are for `docs/wind/data.md`.
- **Pale land is held down at a place and not where you are** (Pale land in Dark Mode). Home was to stay as it was to the byte. The same bend belongs there for the same reason, since it is the map's and not a place's: somebody whose home is Reykjavik, Cairo or Santiago has the slab on their own map, and where there is no pale land it moves nothing. Measured where Dave is on 2026-12-09, with a trial that was not kept and no picture kept either: at half the continent 15% of the map would move by more than 2 of 255 and 3.6% by more than 8, at the region 2.0% and 0.2%, and at the town 36% and 4.9%. A town is drawn from Landsat, which is brighter all over than Blue Marble, so there the bend would dim ordinary ground and wants its own numbers or no bend; a place has no town. It is Dave's to say, after seeing it at the places: for the region and half the continent it is one line (`WindPlace.holds`).
- **Satellite, yesterday is the palest background left at a place,** as it is at home: white cloud at its own brightness, with the streaks over it hard to follow (seen at the Caribbean on 2026-12-09). The bend flattens cloud. The live satellite's remedy, the whole picture dimmed by its mean, would suit it, on the picture as drawn from its tiles; that is `docs/wind/satellite.md`'s to weigh, for home and places together.
- **The made-up breeze at a region** is a bright, even haze that hides the map, as it is at home. A place shows it for the second or two its first look takes, or up to a minute when it has to wait its turn.
- **Wind's line in Settings** still says "The live wind around you", which is not so at a place (Scenes.swift, left alone).
- **`best_match` across a region abroad** was not fetched (Which model).
- **Only Earth by day was seen at every place.** Shaded relief was seen at the Mediterranean, Earth at night at Japan, Terrain and sea floor at the Mediterranean, Patagonia and Greenland, Satellite, live at the four places it reaches, and Satellite, yesterday at the Caribbean alone (the six places the live one can't see fall back to it).
- **The line under Background at a place** (the live satellite's) was read in the code and not seen in Settings: a capture of the page would have fetched a picture into the app's own caches.
- **Regions with real wind** were seen at Hawaii and Iceland only; the other eight were looked at for their framing, over the made-up breeze.
- **Nothing was watched moving.** Every check is a still.
- **No pictures were made for the README or the site,** and none of My location were kept.
- **Colours at home** are scaled to the forecast's strongest still. The Bay of Bengal's squall says home would be better for a place's rule; it is left because home is to draw exactly as before.

## Sources and licences
- **Open-Meteo** (the forecasts): "API data are offered under Attribution 4.0 International (CC BY 4.0)" (https://open-meteo.com/en/licence). Its free service allows "Less than 10'000 API calls per day, 5'000 per hour and 600 per minute" and "You may only use the free API services for non-commercial purposes" (https://open-meteo.com/en/terms). Already credited in Settings → About for Wind; a place asks for nothing new.
- **NOAA GFS** (the model a place asks for): through Open-Meteo, as Wind's half the continent already does (https://open-meteo.com/en/docs/gfs-api).
- **NASA GIBS** (the map's tiles): "NASA promotes full and open sharing of data." (https://nasa-gibs.github.io/gibs-api-docs/). NASA's own data policy page (earthdata.nasa.gov) refused the fetch and was not read. The same layers Wind already draws, for other parts of the world.
- **The centres and the list of places** are this look's own choices, from the review of 2026-12-08 and an atlas's worth of general knowledge: no data set was copied.
