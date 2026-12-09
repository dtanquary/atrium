# Wind: Satellite, live

Tonight's clouds under tonight's wind. A seventh pick in Wind's Background menu shows the newest picture from NOAA's GOES satellites for the view on screen, fetched again every half hour, so the streaks curl round the very low whose cloud is on the map. Dave asked for it on 2026-12-08 ("add the clouds"), after the mock-ups of 2026-12-03.

**Hidden until Dave says.** It is offered only with the `unfinished` switch on (`WindScene.offers(.satellite)`); without it the menu has its six picks, nothing new is fetched or written, and the maps are the same to the pixel. `docs/wind.md` covers the rest of Wind.

- **Files:** `Sources/Atrium/WindSatellite.swift` (which picture a view asks for, fetching and keeping it, drawing it: `LiveClouds`, `WindMap.clouds`), the section "Satellite, live" of `Sources/Atrium/Wind.swift` (the pick, the line under the menu, the fade), and `Tests/AtriumTests/WindSatelliteTests.swift`.
- **To see it:** `defaults write com.dtanquary.atrium unfinished -bool true`, then Settings → Wind → Background → Satellite, live. `defaults write com.dtanquary.atrium wind.without.satellite -bool true` hides this one look again while the switch stays on.

![By night in Dark Mode: infrared cloud over the city lights, half the continent round 40° N 90° W](../images/wind-live-night.jpg)
![By day in Dark Mode: the same view at noon, dimmed so the streaks read over the cloud deck](../images/wind-live-day.jpg)
![By day in Light Mode: ink streaks on the picture as it comes](../images/wind-live-light.jpg)

## What Dave will see
- **Half the continent and the region:** the GeoColor picture under the streaks. By day it is true colour, white cloud over land and sea. By night it is infrared cloud (low cloud pale blue, high cloud grey) over a still of the city lights, and the line between day and night is blended in the picture itself.
- **A town:** Earth by day's Landsat map, as before. A pixel of the satellite's is a kilometre wide, 15 points on a town's map.
- **Outside the Americas** (and a view across the date line): yesterday's satellite, the sixth pick. The GOES satellites don't see there.
- **Before a first picture has come,** and on a hotspot or in Low Data Mode where none is fetched: yesterday's satellite too.
- **A line under the Background menu** says which of these is on the map and why:
  - `Live: GOES-East, about an hour behind · fetched 10:08 PM`
  - `Waiting for the satellite's picture: showing yesterday's satellite.`
  - `Live clouds are not fetched on a hotspot or in Low Data Mode: showing yesterday's satellite.` (or, with an older picture still up, `… · the next not fetched on a hotspot or in Low Data Mode`)
  - `The GOES satellites see only the Americas: showing yesterday's satellite here.`
  - `A town is too close for the satellite, whose pixels are a kilometre wide: showing Earth by day.`
- **A new picture fades in** over eight seconds, the old one fading out over it. The first one fades in over the plain ground. The map never snaps and never empties while one loads.

## Settings
| Key | Row | Values | Standard | Notes |
|---|---|---|---|---|
| `wind.map` | Background | 0 None, 1 Shaded relief, 2 Earth by day, 3 Earth at night, 4 Terrain and sea floor, 5 Satellite, yesterday, **6 Satellite, live** | 2, Earth by day (unchanged) | 6 is stored after the six there were, so none of them changes meaning. The menu lists it only while the look is offered (`WindScene.backgrounds(live:)`, the knob's `order`). A 6 left stored with the look not offered is drawn as 5, as a stored 6 always was (`WindScene.picked`). |
| `wind.mapOpacity`, `wind.mapBrightness`, `wind.mapSaturation` | Opacity, Brightness, Saturation | as before | 0.35, 1, 0.4 | They apply to the live picture as to any image background: it goes through the map's own shader, untouched. |
| `wind.status` | the line under Background | text | none | Not a setting: the scene writes what is on the map here while the live pick is on it (`WindScene.statusKey`, shown by the `status:` of Wind's entry in Scenes.swift while `wind.map` is 6). |
| `wind.without.satellite` | none | true or absent | absent | The seam's own switch: with `unfinished` on, hides this look alone. |

No new row, and no new setting of its own.

## How it works
- **One picture, no tiles.** `WindMap` is Mercator at its centre's scale, so any view of it is a plain rectangle of Web Mercator (EPSG:3857), and GIBS's map service (WMS) hands back any such rectangle of a layer as one JPEG. `WindMap.mercator` gives the view's edges in metres; `LiveClouds(map)` turns them into the request:
  `https://gibs.earthdata.nasa.gov/wms/epsg3857/best/wms.cgi?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&LAYERS=GOES-East_ABI_GeoColor&CRS=EPSG:3857&BBOX=<west,south,east,north>&WIDTH=<w>&HEIGHT=<h>&FORMAT=image/jpeg`. With no `TIME`, the service sends its newest frame.
- **The view comes from the map as drawn** (`WindScene.place`: the forecast grid's centre, the zoom's span along the screen's longer side), never from `Location`, so the picture lies under the streaks it belongs to.
- **Bounds:** the view's, plus 2% of its width on each side (`LiveClouds.margin`), in whole metres. The grid's centre moves some metres with each new forecast, and a picture drawn where it lies still covers the view after it has.
- **Size:** the display's pixels (with the margin), but never finer than the pictures are kept: 1,222.99 m of Web Mercator a pixel (`LiveClouds.native`, GIBS's level 7 for these layers, `GoogleMapsCompatible_Level7`). Asked for finer, GIBS repeats pixels in blocks; Core Graphics, enlarging the picture as it draws it, smooths them. On a 14-inch MacBook Pro (3024 × 1964) half the continent at 40° N is 3145 × 2085 and the region 889 × 589.
- **Which satellite:** the one whose longitude is nearer the view's centre: GOES-East over 75.2° W, GOES-West over 137.2° W, changing over at 106.2° W (`LiveClouds.satellites`).
- **In sight:** every corner of the bounds must lie within 70° of the point under the satellite, measured round the Earth (`LiveClouds.sight`), and inside ±180° of longitude, where the service stops. The pictures run to about 76°, but past 70° the ground is seen so nearly edge on that it is haze and banding (seen in the trial picture of the stand-in place from GOES-West, 45° to 76° off). Otherwise the view is `.outOfSight`.
- **Too close:** a view under 400 km along its longer side (`LiveClouds.nearest`), which is the town zoom, is `.tooClose`.
- **Stand-ins** are drawn by the code that draws those picks themselves (`WindScene.drawn`: 2 for a town, 5 out of sight or with no live picture yet), and their tiles are fetched as those picks fetch them. With a live picture on the map no tile is fetched.
- **Every half hour, while Wind is on screen.** There is no timer. The scene's five-minute poll (an `SKAction`, which runs only while the scene is in a view that is drawing) calls `fetchEarth()`, and `LiveClouds.fetch` asks for a picture only when the newest one that covers the view is over 30 minutes old (`LiveClouds.every`), one request at a time for a display and zoom however many scenes ask. So a covered desktop, sleeping displays, and a view frozen by Low Power Mode or the menu's Pause fetch nothing, and the render tests never fetch (a scene only fetches in a view).
- **Never on a costly network.** The pictures have their own `URLSession` (`LiveClouds.session`) with `allowsExpensiveNetworkAccess` and `allowsConstrainedNetworkAccess` off, so on a phone's hotspot or in Low Data Mode the system refuses the request before anything is sent. The line under the menu says so. It keeps no cache: the only copy of a picture is its file.
- **Kept:** `~/Library/Caches/com.dtanquary.atrium/wind-live/`, one file for each view, named by all that it is: `3500km-3024x1964,GOES-East,-12394610,3290862,-7642899,6441023,3145x2085.jpg` (the span and the display's pixels, which together are its slot; the satellite; the bounds; the size). `LiveClouds.keep` writes a new picture only if it decodes at the size asked for and is not all black (the service answers a bad request with a page of text, and a frame the satellite missed is black), then deletes the last one for the same slot, and any past the eight newest (`LiveClouds.most`).
- **Which file a view draws:** the newest on disk that covers all of the view and is no coarser than half again what the view would ask for (`Picture.serves`). So Settings' small live copy draws the desktop's picture, a region draws a fresh Retina picture of half the continent until its own is due, and a picture for another place or a coarser zoom is never stretched over a view.
- **Drawn** by `WindMap.clouds` into a bitmap of the view's pixels, the picture laid where its bounds fall, and that is the map's texture: one texture, as with every other background.
- **Dimmed in Dark Mode.** Daytime cloud is white, and at the standard Opacity the slow, dim streaks over it were lost. A picture whose mean brightness (64 × 64 greys of the whole picture, `LiveClouds.glance`) is above 0.26 of white is multiplied down to that as a whole (`LiveClouds.dim`, `gain(mean:)`): 0.57 for the trial's noon, 0.72 for its dusk, 0.85 for its night with a bright cloud deck, 1 for a clear night. Light Mode draws the picture as it comes.
- **The fade** (`WindScene.cloudsLanded`): the map takes the new texture at once and a sprite named `veil`, holding the old one, sits just over it and fades out over eight seconds on a smooth step. The veil has a copy of the map's shader with one more uniform (`u_fade`), since the map's own shader is not to change by a bit; before a first picture the veil is the plain ground. Any redraw of the map (a new zoom, a new forecast centre) removes a veil in flight. A view held on its frame draws the new picture for half a second and is held again, with no fade.

## Network, disk and memory
Measured on 2026-12-08 at the stand-in place (40° N 90° W), for a 14-inch MacBook Pro's display (3024 × 1964):

| | Half the continent | The region |
|---|---|---|
| Picture | 3145 × 2085, 0.89 to 0.94 MB | 889 × 589, 69 to 81 KB |
| Time to fetch | 2.1 to 2.8 s | under 1 s |
| A day, if Wind is never covered and the Mac never sleeps (48 pictures) | at most 45 MB | at most 3.9 MB |

- **Requests:** at most one every 30 minutes for each display and zoom while a picture arrives, and at most one every 5 minutes (the poll) while they fail.
- **What a request reveals:** the view's edges in metres and the picture's size, which is the same view the tile requests of Wind's other backgrounds already name to the same host, and nothing else: no key, no account, no cookie kept (an ephemeral session).
- **Disk:** never more than 8 files, one for each slot (a display's pixel size at a zoom). One display that stays at one zoom has one file: 0.9 MB. A larger display's picture is capped at the pictures' own resolution, about 2 MB for half the continent at 50° N across a 6K display, so the most the folder can hold is 8 × 2 MB = 16 MB. Nothing else is written but the one line of text in the defaults.
- **Memory:** the map's texture is the view's pixels, 3024 × 1964 × 4 bytes = 23.8 MB, the same as with any other image background. For the eight seconds of a fade there are two (47.5 MB). Decoding a picture takes another 26 MB for a moment.

## Cost
Render test, 3024 × 1964, mean of the last 30 frames, Brush strokes unless said. Other sessions were at work on the Mac, so read differences under 0.2 ms as noise.

| | CPU ms | GPU ms |
|---|---|---|
| Before, Earth by day (the standard) | 0.48 | 1.30 |
| After, Earth by day, look hidden | 0.44 | 1.15 |
| After, no background at all | 0.47 | 1.03 |
| Satellite, live: half the continent, night | 0.47 | 1.04 |
| Satellite, live: half the continent, day | 0.47 | 1.06 |
| Satellite, live: Comets | 0.43 to 0.50 | 1.30 |
| Satellite, live: the region | 0.45 | 1.49 |
| During the 8 s of a fade | 0.67 | 1.14 |
| During a fade, Comets | 0.65 | 1.41 |

- **A frame costs what it did:** the live picture is one textured sprite through the map's own shader, as every image background is. The streak shader is untouched, and there is no branch in it for this look.
- **Building the scene:** 0.105 s with a live picture of half the continent against 0.205 s with Earth by day's tiles and 0.030 s with no map, so the picture's part is 75 ms (decode, draw, dim); 60 ms for the region.
- **A new picture landing:** 76 ms on the main thread, once every half hour (below, Shortcuts).

## Checking it
```sh
./test.sh WindSatellite      # its tests
./test.sh WindT              # Wind's own
./test.sh shared             # it touches Scenes.swift and Settings.swift
```
The tests cover: the address for a view (bounds in metres, layer by longitude, size, a display stood on end); the fall-backs for a town and out of the satellites' sight; which pictures serve which views; the file that replaces the last, the refusals and the cap of eight; the session's two flags; the picture drawn in place and dimmed in Dark Mode only; the pick hidden without the switch; and, on a scene, the line under the menu, the veil when a new picture is kept, and none for another display's.

**Renders without fetching.** The render test never fetches, so it draws whatever is in the cache. `CFFIXED_USER_HOME` moves a test run's cache to a folder of your own: put a forecast at `Library/Caches/com.dtanquary.atrium/wind-2-2.json` in it and a picture, under the app's own file name, in `Library/Caches/com.dtanquary.atrium/wind-live/`, then:
```sh
CFFIXED_USER_HOME=/some/folder SNAPSHOT_SCENE="Wind" SNAPSHOT_DEFAULTS="unfinished=1,wind.map=6" ./test.sh --filter everySceneRenders
CFFIXED_USER_HOME=/some/folder SNAPSHOT_SCENE="Wind" SNAPSHOT_DEFAULTS="unfinished=1,wind.map=6,wind.look=0" SNAPSHOT_APPEARANCE=light ./test.sh --filter everySceneRenders
CFFIXED_USER_HOME=/some/folder SNAPSHOT_DEFAULTS="unfinished=1,wind.map=6" SETTINGS_SHOT="Wind" SETTINGS_HEIGHT=1000 ./test.sh --filter settingsWindow
```
The Settings shot puts the scene in a view, which does fetch: give the folder's files the present time first (`touch`), so the forecast and the picture are both fresh and nothing is asked for.

**What was looked at** (2026-12-08, the stand-in place, tonight's real forecast from the shared scratch folder for half the continent, the made-up breeze for the region): night, noon and dusk in Dark Mode; night and noon in Light Mode; Comets as well as Brush strokes; the region by night and day in both modes; Opacity 1; a town; no picture yet; the fade from night to noon at 0, 2, 4, 6 and 9 s, and the first picture fading in from the plain ground; Settings' page with the pick and its line. One fetch through the app's own `LiveClouds.fetch` (2.84 s, kept, the line set, nothing asked for again at once).

**Hidden, to the pixel.** 46 views of the map with the streaks taken out (the three zooms by the six picks and a stored 6, Dark and Light Mode, and the sliders moved) were hashed before any of this was written and again after, with the switch off: all 46 are identical. The streaks themselves can't be compared so (their noise texture is random for each run); their shader's source is unchanged.

## Trials
- **Toning in Dark Mode.** Tried on the noon, dusk and night pictures: as it comes; a curve that keeps the darks and bends the lights over to 0.62 (and to 0.5); a straight line above a knee; a gamma; a plain 0.8; and the whole picture scaled to a mean of 0.22, 0.26 and 0.30. The curves kept the land but flattened the cloud deck to one grey, since they squeeze exactly the range cloud is shaded in. Scaling the whole picture keeps the cloud's own shading, and 0.26 was the brightest at which the dim violet streaks still read over the deck. 0.22 lost the land.
- **Light Mode.** Lifting the picture to a mean of 0.4 and 0.5 added nothing: ink streaks read on it as it comes, by night and by day.
- **GIBS enlarging.** A region asked for at the display's 3024 pixels came back in blocks of repeated pixels; at the pictures' own 889 and enlarged by Core Graphics it is soft and smooth.
- **GOES-West for the stand-in place** (45° to 76° from the point under it): hazy, with banding toward the edge. Hence 70°.
- **How far behind.** GIBS says about 40 minutes. On 2026-12-09 the newest frame was 70 minutes old at 03:20 UTC, 36 at 03:36 and 66 at 04:06, and two fetches 27 minutes apart returned the same bytes (the 03:00 frame both times, checked by asking for it by name). Frames come in bursts and out of order: at 04:05 the 02:20 and 02:50 frames were still missing with later ones in. So the line under the menu says "about an hour behind", and a half-hourly fetch sometimes brings the picture it already has.

## Shortcuts
- `ponytail:` **Decoded and drawn on the main thread,** as the other maps are: 76 ms every half hour, four or five frames at 60 fps. Off the main thread if the streaks are ever seen to catch as a picture lands.
- **Fetched on the half hour whether or not a new frame has come** (above): up to 0.9 MB for a picture already held. GIBS's WMTS `DescribeDomains` answers with a layer's times in about a kilobyte; asking it first would spare the fetch and let the line give the picture's own time.
- **One gain for a whole picture,** so a view the day's edge crosses is dimmed by its mean, the night side with the day side.
- **The line under the menu is one for all displays** (one key): the last scene to draw writes it.
- **The region is soft:** a pixel of the satellite's covers 3.4 of a Retina display's there.
- **A stored 6 with the look not offered** draws as yesterday's satellite, but the Background menu, having no such entry, shows no pick until one is chosen. It can only happen to someone who picked it with the switch on and then turned the switch off.
- **Snow reads as cloud** by day, as in any true-colour picture.

## Still open
- **Outside the Americas.** GIBS has no GeoColor for the other geostationary satellites, only single bands of Himawari (`Himawari_AHI_Band13_Clean_Infrared`, `Himawari_AHI_Band3_Red_Visible_1km`) and nothing of Meteosat. Japan and Australia could have an infrared picture from those; Europe and Africa need another source, with its own terms to read.
- **Not checked:** a real hotspot or Low Data Mode (only the session's two flags are tested); two displays; a display stood on end (the sums only); the fade and the held-view branch on the desktop itself (the renders are `SKRenderer`'s); the half-hourly rhythm over hours; a view GOES-West serves; the region over a real forecast; a view near the edge of sight.
- **For Dave to say:** the name ("Satellite, live", for a picture about an hour old); the 0.26; the eight seconds; whether half an hour is the right rhythm for up to 45 MB a day; whether the line should give the picture's own time once `DescribeDomains` is asked.

## Sources and licences
- **The imagery: NOAA's GOES-East (GOES-19) and GOES-West (GOES-18) GeoColor,** layers `GOES-East_ABI_GeoColor` and `GOES-West_ABI_GeoColor`.
  - NASA's own description of the layer, as Worldview shows it (read on 2026-12-08 at https://raw.githubusercontent.com/nasa-gibs/worldview/main/config/default/common/config/metadata/layers/goes/GOES-East_ABI_GeoColor.md, and `GOES-West_ABI_GeoColor.md` beside it): "GeoColor Imagery provided by NOAA/NESDIS/STAR", and "The GOES-East ABI imagery is available on a rolling 90-day basis at 10 minute intervals. The product resolution is 1 km, the imagery resolution in Worldview/Global Imagery Browse Services (GIBS) is 1 km, the temporal resolution is 10 minutes, and the latency (time from satellite acquisition to availability in GIBS) is approximately 40 minutes."
  - NOAA STAR's terms, read at https://www.star.nesdis.noaa.gov/star/productdisclaimer.php on 2026-12-08: "Users are free to use the images or information hosted on this site as they wish, as long as credit is given to the NOAA / NESDIS Center for Satellite Applications and Research."
- **The service: NASA's Global Imagery Browse Services (GIBS).** Read at https://nasa-gibs.github.io/gibs-api-docs/ on 2026-12-08: "NASA promotes full and open sharing of data. We ask that users who make use of GIBS in their clients or when referencing it in written or oral presentations to add the following acknowledgment: We acknowledge the use of imagery provided by services from NASA's Global Imagery Browse Services (GIBS), part of NASA's Earth Science Data and Information System (ESDIS)." No key and no account. It is the host Wind's other maps already come from.
- **The credit** is in Settings → About beside Wind's maps, shown while the look is offered: "GeoColor imagery from the GOES satellites: NOAA / NESDIS Center for Satellite Applications and Research. We acknowledge the use of imagery provided by services from NASA's Global Imagery Browse Services (GIBS), part of NASA's Earth Science Data and Information System (ESDIS)", linked to GIBS's page.
- **Not read:** NASA's Earthdata pages on data use refused the fetch (HTTP 403) and were not worked round; GIBS's own page above is where its terms are given.
- **Copies of the pages as read** (SHA-256), in the scratch folder `wind-satellite/terms/`: `gibs-docs.html` 652b7eef9e18fe2f82c0078df0f79a87ad43d028ad18621ee9378caacc834522, `geocolor.md` 0fcd5f3235ec3aa3384de7956586085f14017695dbcda861457a1e0b5cc45f51, `geocolor-west.md` d8a788f59db501c43f95e5baa6197caa0918573faa16ce8e2552ae67e1b160ae, `star-disclaimer.html` 1c54d80e94a1465eb04a92a154ac7e783f8b056484f28cc1f8d5b856e6a46c3e.

### The trial pictures
Seventeen pictures were fetched in all, every one of the stand-in place, 40° N 90° W (or the whole hemisphere), on 2026-12-09 UTC. They are in the scratch folder `wind-satellite/originals/` with `LOG.tsv`; nothing of them is in the repo but the three renders above. Each address is `https://gibs.earthdata.nasa.gov/wms/epsg3857/best/wms.cgi?SERVICE=WMS&VERSION=1.3.0&REQUEST=GetMap&LAYERS=<layer>&CRS=EPSG:3857&BBOX=<bounds>&WIDTH=<w>&HEIGHT=<h>&FORMAT=image/jpeg`, with `&TIME=<time>` where one is given.

| File | Layer | Bounds | Size | Time | Bytes | SHA-256 |
|---|---|---|---|---|---|---|
| `continent-night.jpg` | GOES-East | -12303230,3382242,-7734278,6349643 | 3024 × 1964 | newest | 813,454 | 21b01a1f23cbb9a8e49d9ce83011bb022b38585bddeb137fd99a0d6c9c864cae |
| `continent-day.jpg` | GOES-East | the same | 3024 × 1964 | 2026-12-08T18:00:00Z | 850,526 | 514be30ab9ac50259a775ddd944e8781c3e5c9ce4d562be3e29cc53c1d45bc0b |
| `region-night-800.jpg` | GOES-East | -10540920,4526534,-9496588,5205350 | 800 × 520 | newest | 66,160 | 65378d956d8732e0644f463aa935c482660bcbee5cc07044462de5c6986caf3c |
| `region-day-800.jpg` | GOES-East | the same | 800 × 520 | 2026-12-08T18:00:00Z | 55,954 | 3b1e381ae18685e8dcda01d4ef29092296c704dc518456b0340e6f3c3d672775 |
| `region-day-1512.jpg` | GOES-East | -10540920,4526811,-9496588,5205074 | 1512 × 982 | 2026-12-08T18:00:00Z | 157,189 | 868e9f6a806d5f9804e65e7a7636eed1516361161242a9dbe796639b9828f923 |
| `hemi-east-day.jpg` | GOES-East | -20037161,-5152464,-348,14884349 | 1024 × 1024 | 2026-12-08T18:00:00Z | 215,606 | 6fdfb7f18d9ec64f5e0dd29001ec9d36c6232ef2ab6c04102a992a38d03a6f0d |
| `hemi-west-day.jpg` | GOES-West | the same | 1024 × 1024 | 2026-12-08T18:00:00Z | 173,167 | 7265f9dad0514616cdd3e47dca29a60ce97750ad8a9b64e3ffb82f32cd473a35 |
| `continent-day-west.jpg` | GOES-West | -12303230,3382242,-7734278,6349643 | 3024 × 1964 | 2026-12-08T18:00:00Z | 670,485 | 508e75a55008970e900de65bf8b8cbc42824366de9b80dd2aeebc3fd6a736e30 |
| `continent-dusk.jpg` | GOES-East | the same | 1512 × 982 | 2026-12-08T22:40:00Z | 275,974 | 7e73760d8c8334641665a7102a7e8deeec5f69778bd444b8648eb989059d3ea2 |
| `live/continent-night/…` | GOES-East | -12394610,3290862,-7642899,6441023 | 3145 × 2085 | newest (the 03:00 frame) | 887,758 | 58762e637c27c9d7892b5731b860dcd7e8c619e85aa46f10ec8f0dac09316318 |
| `live/continent-day/…` | GOES-East | the same | 3145 × 2085 | 2026-12-08T18:00:00Z | 942,825 | 5fb5e83bb6dcc898aaa153e7ee0012af7dc41ad948712029f8eee29bbfc1f333 |
| `live/continent-dusk/…` | GOES-East | the same | 3145 × 2085 | 2026-12-08T22:40:00Z | 927,032 | c9e53149d74bc41204b42edfe0a7ffa84ca20aaed15856b758cd36771aa7eeca |
| `live/region-night/…` | GOES-East | -10561807,4505924,-9475701,5225961 | 889 × 589 | newest | 80,696 | 17701d7b6853615e5f561c313e9e0f6124edc14daf286d4ea25fecb40bccfd42 |
| `live/region-day/…` | GOES-East | the same | 889 × 589 | 2026-12-08T18:00:00Z | 68,868 | ac147bd89e11035f24107e5cbfefba0692fe7e3768027749c809c30572bfe0d2 |
| `fetched/…` (by the app's own `LiveClouds.fetch`) | GOES-East | -12394610,3290862,-7642899,6441023 | 3145 × 2085 | newest, 27 minutes later | 887,758 | 58762e63… (the same bytes) |
| `probe/same.jpg` | GOES-East | the same | 3145 × 2085 | newest, 30 minutes later | 887,758 | 58762e63… (the same bytes) |
| `probe/t0300.jpg` | GOES-East | the same | 3145 × 2085 | 2026-12-09T03:00:00Z | 887,758 | 58762e63… (the same bytes) |

The files under `live/` carry the app's own names (`3500km-3024x1964,GOES-East,…,3145x2085.jpg`, `800km-3024x1964,GOES-East,…,889x589.jpg`), so a folder of them can stand in for the cache in a render (Checking it, above). The service's capabilities (its list of layers and times, which names no place) were read twice as well.
