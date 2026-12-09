# Weather: places

More land for Weather to stand under its sky than Fort Ord's hills: a Place menu, each place a photograph with its sky
cut out and the numbers the scene needs to draw it in every kind of weather. Dave picked eight from the mock-ups of
2026-12-03 ("more places, build all 8", 2026-12-08; `docs/weather.md`, Dave's picks). This is the part of
`docs/weather.md` that is about them: read that first for the scene itself.

**Hidden.** Places are offered only while the `unfinished` default is set (`WeatherScene.offers(.places)`). Without it
Settings lists the rows it always did, a stored pick is not gone to, and Fort Ord is drawn from the same shader source
and the same files as before: 27 looks rendered before and after the change (every kind of weather at noon, low Sun,
sunset, dusk, night, moonlight and dawn, the seasons, four screen shapes) came out the same to the pixel, with
`unfinished` unset and set. `weather.without.places` leaves them out alone.

## Settings

| Setting | Key | Stored | |
|---|---|---|---|
| Place | `weather.place` | 0 Fort Ord hills, 1 Illinois fields | In Hills, last. A new place takes the next number: never reorder `WeatherPlace.all`. |

The scene goes to a newly picked place with a 4 s crossfade, as it does to another kind of weather. Someone who has
never opened the menu sees Fort Ord.

What Weather's other settings do on a place:

- **Weather, Cloud speed, Preview a time of day**: as on Fort Ord. Every kind of weather is drawn on every place.
- **Follow my local seasons** is the year where *you* are, on the place's land, not the place's own climate: the
  Denali valley at 40° N would follow 40° N. What the land does with it is the place's `year`: grass (Fort Ord's
  calendar, on the place's own green), a row crop (Illinois), or nothing (desert, rock). Trees a place marks
  `deciduous` go bare from the oaks' leaf fall to their bud break. Off, as it is unless turned on, a place is the
  season it was photographed in.
- **Face the sunrise at dawn** turns the view east from first light until the Sun is 10° up, as on Fort Ord, and
  draws the same land under it: the Sun rises over the skyline it sets over.
- **Wind** (unfinished, `docs/weather/wind.md`): gusts cross a place's open ground by its distances. Trees and
  grass move only where a place has a wind map of its own, as Fort Ord, Illinois and the Flint Hills have.
- **The photographed grey skies** (unfinished, `docs/weather/skies.md`) are the sky's alone, the same over every
  place.
- **The light on the land** is not a setting: the whole of a place is lit by the sky's light for the moment, dims
  with distance against a low Sun to silhouettes, and has the clouds' shadows move over it by its distances. The
  photograph's own light stays in it (the shine on Illinois's leaves at midday), so a place wants a photograph taken
  in flat or high light: long shadows from a low Sun would point one way all day.

## How it works

- **A place is data.** `WeatherPlace` (WeatherPlaces.swift) is its name, its two files and its numbers, and
  `WeatherPlace.all` the list the menu is made from. `WeatherGround(place)` loads its files through `sharedTexture`,
  so only the place on show is in memory, and the last one is let go once the crossfade from it ends.
- **Its numbers are written into a copy of the ground shader**, not passed as uniforms: the shader has 27 of the 30
  or so it can take, and a branch on a uniform would be paid for by every place. `WeatherPlace.changes` lists the
  lines of `WeatherScene.groundShader` a place has its own number in, each as it stands in the source and as the place
  has it; Fort Ord's numbers are the source's own, so it has none and is drawn from the source as it stands. A test
  checks that every such line is in the source once, so rewording one there can't quietly leave a place with Fort
  Ord's number.
- **The horizon goes with the land.** Fort Ord's is at 0.45 of the screen's height on every screen. A new place gives
  it as a level on the photograph (`level`, a fraction of its height down from its top edge), and
  `WeatherGround.horizon(on:)` works out where that is on the screen in hand: a wide screen draws the photograph
  larger, and on flat land the Sun has to set on the land's edge on every screen.
- **The map** (`<file>-aux.png`, half the photograph's width) is as Fort Ord's: red the log of the distance,
  `log(1 + 3.1 km) / log(32)`, which fog, haze, rain's veil, mist and the clouds' shadows are placed by; green the
  trees, which the seasons and the snow treat apart from open ground; blue water. Dave
  judged the first try at water not to work, so it is drawn as the land is, a still picture of itself: a place with
  water bakes it into blue (`bake.py --water`), and the one thing that reads it is a place with `openWater` (the
  Olympic coast), whose copy of the ground's shader keeps snow off it.
- **A deciduous place's trees have a clock of their own** with no uniform to carry it: `u_grass.a`, how far the open
  ground is from green, is halved and has how bare the trees are added above it in hundredths, and only that place's
  copy of the shader reads the two apart.

A place's numbers (`WeatherPlace`), with how each is found under Adding a place:

| | Fort Ord | |
|---|---|---|
| `top` | 0.56 | Where the photograph's top edge sits, as a fraction of the screen's height: how much sky the place leaves. |
| `level` | none (0.45 of the screen) | The eye-level horizon, as a fraction of the photograph's height down from its top. |
| `brightness` | 1 | What the photograph's values are multiplied by, to make its open ground as bright as Fort Ord's. |
| `mist` | 0.42, 0.09 | The log distance valley mist lies at, and half its band's depth; nil for none. |
| `green` | R/G 0.75, B/G 0.29 | The open ground's own green in linear light, which the seasons regrade it from. |
| `year` | grass | What the open ground does with Follow my local seasons: grass, crop or none. |
| `deciduous` | no | Whether the trees go bare in winter. |
| `snowEven` | 0 | How far lying snow is evened out, from shaded by the photograph (hills keep their form) to one white. |
| `wind` | `weather-ground-wind.png` | Its wind map, for the wind to move its trees and grass by (`docs/weather/wind.md`, unfinished too); nil for none. |

## The places

Each is baked from its original by the command given, which makes the same pixels every time (the map to the byte;
the HEIC differs only in a time `sips` writes into it).

### 0. Fort Ord hills

Weather's own (`docs/weather.md`): `weather-ground.heic` 4096 × 1485 and its map, 2.35 MB. Its numbers are the
defaults above. It was made before `bake.py`, by the steps that script now holds.

### 1. Illinois fields

A soybean field in Martinton Township, Iroquois County, Illinois, on 30 July 2015, to a far tree line with a farm's
sheds in it, under two thirds of sky: the Sun sets on a flat horizon. `weather-ground-illinois.heic` 4096 × 899 and its
map 2048 × 449, 1.04 MB together, 18 MB as textures (Fort Ord's 30).

```sh
python3 -P docs/weather/bake.py <originals>/illinois-fields/Martinton_Township_soybean_field_on_US52.jpg illinois \
  --depth <tools>/depth --out Sources/Atrium/Resources --work <work> \
  --roll 0.32 --crop 0,1760,6016,3080 --top 0.34 --horizon-row 1969 --flat 80 --far 6 --trees-above 1969 \
  --sky-key 0.06 --solid "2926,1960,3050,1971 / 2958,1951,3040,1961" --sharpen 2,0.7
```

`top: 0.34, level: 0.158, brightness: 1.20, mist: (0.75, 0.12), green: (rg: 0.65, bg: 0.21), year: .crop,
deciduous: true, snowEven: 0.93`

- **Level.** The photograph drops 0.32° to the right; turned level, the field's edge is at row 1969 all the way
  across (1966 to 1971 where no trees stand on it).
- **Distances.** A field seen from eye height is all within 200 m: fog had nothing to thicken over and a cloud's
  shadow nothing to cross. Its distances are those of flat ground seen from 80 m up, about 47 times its own, which
  puts the middle of the field where the middle of Fort Ord's land is (log distance 0.34 against 0.33; the mock-up's
  24 times left fog an even veil). The tree line is at 6 km. The model's own distances are not used at all: across
  the width its tiles disagreed, which showed as seams in fog.
- **The cut.** The sky is a clear blue paling to the horizon and the model reads the far tree line as sky, so the cut
  follows the sky's colour down (`--sky-key`); the sheds' pale walls and roof, the sky's colour, are kept by two
  boxes.
- **Trees** are whatever stands above the field's edge: the tree line is too fine for its texture to be found, and
  the soybean leaves have a tree's.
- **Soft at full size, mended as far as it goes.** The original is soft in its nearest ground (the camera's focus
  and a breeze in the leaves), and an unsharp mask (radius 2 px, 0.7) on the shipped photograph brings the leaves'
  edges back over most of the field. What is left: the nearest quarter of the land is still soft at 1:1 on a
  14-inch screen, more so on a 5K or 6K display, which draws the 4096 px photograph larger than it is. Only another
  photograph would mend that.
- **Snow read as frosted leaves, mended.** Snow shaded by the photograph's own light and shade kept every leaf.
  `snowEven` 0.93 takes nearly all of that out and puts drifts in its place, from the cloud noise by where the ground
  lies, fading with distance: it reads as a snowfield. What is left: no stubble or row shows through thin snow, and
  the tree line under snow is Fort Ord's oaks' recipe on a thin band.
- **Its year** (Follow my local seasons, by the oak's year where you are; at 40° N): bare tan until the crop is up
  from about 21 May, green with the rows closed by 25 June, yellowing from about 11 September and cut by 6 October.
  The dates are a Corn Belt soybean's as best remembered, not looked up. The tree line goes bare grey-brown from the
  oaks' leaf fall to their bud break. What is left: the field out of season is the same crop gone tan, leaf shapes
  and all, not stubble or bare soil; and the trees have no autumn colour between green and bare.
- **Mist** lies on the far third of the field under the tree line at dawn (ground fog on a still morning), never
  across the near field.
- **With the other unfinished looks on** (checked on 2026-12-08 against main with the photographed skies, the wind,
  and rain, snow and haze by the report on it): the grey skies sit over it as over Fort Ord, and the wind's gusts
  cross the field in soft bands by the plane's distances, with no grain from the map's dither. Nothing in it moved
  then; its wind map came on 2026-12-09 ([places-illinois.md](places-illinois.md)): the near leaves tremble in tufts,
  by the field's own distances, and the tree line and the sheds are left still. Rain by its rate veils a flat field more evenly than hills: in heavy rain the far half and the
  tree line are gone into one pale wall, with the near field under it.

### 2. Sonoran Desert

Saguaros and creosote scrub in Sonoran Desert National Monument, Arizona, to a range of blue mountains, one saguaro
standing half the sky high. Its bake, its numbers, its licence and what is left are in
[places-sonoran.md](places-sonoran.md) (merged 2026-12-09). It brought `--backdrop` to `bake.py`, which keys a far
range by its own colour so that what stands against it keeps its own distance.

### 3. Thunder Basin

A flat-topped butte on the shortgrass prairie of Thunder Basin National Grassland, Wyoming, with a dead-flat horizon
either side: [places-thunder-basin.md](places-thunder-basin.md) (merged 2026-12-09).

### 4. Vermilion Cliffs

A dry wash between red rock walls in Vermilion Cliffs National Monument, Arizona, to a far wall with the last snow on
its rim: [places-vermilion.md](places-vermilion.md) (merged 2026-12-09). Its photograph is CC BY 2.0, the only place
that is not public domain, credited as the licence asks.

### 5. Flint Hills

Tallgrass prairie in flower in the Flint Hills of Kansas, to low grass hills under three fifths of sky:
[places-flint.md](places-flint.md) (merged 2026-12-09). It has a wind map, so its near grass trembles in a wind.

### 6. Midewin prairie

Goldenrod and big bluestem in flower on Midewin National Tallgrass Prairie, Illinois, in September, to a far line of
woods: [places-midewin.md](places-midewin.md) (merged 2026-12-09). Its flowers needed a limit on what the seasons
regrade as grass (`grassBlue`), or their white heads went blue in autumn.

### 7. Olympic coast

A grey sand beach and its driftwood under a bluff of wind-shaped spruce at Kalaloch, Washington, with the sea and far
headlands at its left: [places-olympic.md](places-olympic.md) (merged 2026-12-09). The first place with a sea, which
is drawn as the land is, a still picture of water that snow does not lie on (`openWater`).

Illinois's wind map came the same day: [places-illinois.md](places-illinois.md).

A place's number is its place in `WeatherPlace.all`, and is stored as `weather.place`: places are only ever added at
the end of that list.

## Adding a place

Everything from the original photograph to a place Dave can pick. The tools are `bake.py` and `depth.swift` beside
this file; nothing they need or make outside `Sources/Atrium/Resources` goes in the repo.

### 0. Before you start

- Read `docs/weather.md` and this file, and `Sources/CLAUDE.md`.
- **The licence, at its own page.** Open the photograph's page (below, The eight sources) and the page it came from
  (the agency's own gallery or Flickr stream), read what each says about rights, and quote both with their addresses
  under your place here. Public domain, CC0, CC BY or CC BY-SA only. If the two disagree, or a site refuses you, stop
  there and say so: Denali's did disagree (below).
- **The original, kept outside the repo**: `<scratch>/<place>/originals/`, fetched with a User-Agent that says what
  it is, its address, size, SHA-1 (Commons gives one to check against) and SHA-256 written under your place here.
  Never a scaled rendition: Commons serves the original at the `upload.wikimedia.org/wikipedia/commons/x/xx/<name>`
  address with no `/thumb/` in it.
- Python 3 with Pillow, NumPy and SciPy (made with 3.13, Pillow 12.2, NumPy 1.26, SciPy 1.14), and Xcode's `swiftc`.

### 1. The depth tool, once

```sh
mkdir -p <tools>/model/DepthAnythingV2SmallF16.mlpackage/Data/com.apple.CoreML/weights
cd <tools>/model/DepthAnythingV2SmallF16.mlpackage
B=https://huggingface.co/apple/coreml-depth-anything-v2-small/resolve/cfef6f6f2a70783dedc0bfae40cecbc2052285d3/DepthAnythingV2SmallF16.mlpackage
for f in Manifest.json Data/com.apple.CoreML/model.mlmodel Data/com.apple.CoreML/weights/weight.bin; do curl -sSL -A "model-fetch/1.0" -o $f $B/$f; done
shasum -a 256 Manifest.json Data/com.apple.CoreML/model.mlmodel Data/com.apple.CoreML/weights/weight.bin
swiftc -O <repo>/docs/weather/depth.swift -o <tools>/depth
```

Apple's Core ML build of Depth Anything V2 Small, float16, 99 MB, Apache 2.0 (the model card at
https://huggingface.co/apple/coreml-depth-anything-v2-small says `license: apache-2.0`), at the revision named so it
is the same model next year. The three hashes:

```
2883ae290c48fe916dc5ececac03a7d847fa277165a49ef5652fa1d2b9cb55f7  Manifest.json
44ac97a3efcfd52113183fb2862ff59cd0368e9ec2e30a90a54980dd11407042  Data/com.apple.CoreML/model.mlmodel
fa60d9b6a155734f59029ebb882fd54e549bfaee3539c1a9cbd2cbbab64a0fed  Data/com.apple.CoreML/weights/weight.bin
```

The tool compiles the model beside itself the first time it runs. It gives *inverse* depth, relative: larger is
nearer, the sky about 0, with no scale. `bake.py` turns that into kilometres.

### 2. Look at the original and choose

Make a small copy and look at it (Read tool), then decide, in the original's pixels (x right, y down):

- **Level it.** A horizon that should be flat (a field's edge, the sea) and isn't: `--roll` in degrees, anticlockwise,
  for one that drops to the right. Every other coordinate is then the turned picture's, so settle this first: bake
  once with `--flat` and read "the skyline's lowest source row in each sixteenth", which agree to a few rows when it
  is level.
- **`--crop x0,y0,x1,y1`**: the full width unless something at a side has to go, from sky above the highest land
  (the cut needs sky along the whole top edge: the bake warns if land reaches it) down to as much ground as the
  place wants. The shipped photograph is 4096 px wide, so its height, and its memory, follow from the crop's shape:
  Fort Ord's and Denali's are 2.75 wide to 1 high, Illinois's 4.6 to 1.
- **`--top`**: where the crop's top edge sits on the screen, 0.56 for hills that rise into the sky as Fort Ord's do,
  lower for flat land under a big sky (Illinois 0.34). The land always reaches the screen's foot: a screen narrower
  than the photograph draws it larger and loses its sides. The bake prints, for four screens, where the skyline and
  horizon fall and how much of the photograph is lost under the foot and off the sides. Read them: on a 21:9 screen
  a third of the photograph is under the foot, so what makes the place has to be in its upper two thirds.
- **`--horizon-row`**: the row of the eye-level horizon, which is where the Sun sets and the sky's glow sits. On flat
  land or sea it is the land's far edge, to the row. Among hills leave it out: it is put just under the lowest
  skyline, so the Sun sets behind land everywhere.

### 3. Bake

```sh
python3 -P docs/weather/bake.py <original> <name> --depth <tools>/depth --out Sources/Atrium/Resources --work <work> [options]
```

It writes `weather-ground-<name>.heic` and `-aux.png`, and `<work>/<name>-check.jpg`: the cut over magenta, the
distances in grey with a contour every 0.2 and the horizon in cyan, the trees tinted green and the water blue. Look
at the check picture after every bake, and at the cut enlarged along the whole skyline before you call it done (the
shipped photograph over magenta and over a dark blue, a few hundred pixels at a time at 3 or 4 times: a fringe of
old sky one pixel wide shows as a pale line round every ridge at dusk). The bake also counts the holes left in the
land (transparent, and not joined to the sky) and says where the largest is: sky seen through a tree's crown is
right, and anything else is filled with `--solid`.

**The sky cut.** Pick by the sky the photograph has:

- *Cloud, or anything not plain*: the default. The model's sky (`--sky`, the inverse depth under which a pixel is
  coarsely sky) is matted by colour within `--band` px of its edge. `--sky-bright 0.72` also asks sky to be bright,
  which holds a pale far ridge the model loses into the sky (Denali's far ranges).
- *A plain sky, clear or evenly overcast, over fine things* (a far tree line, roofs, masts): `--sky-key 0.06`
  follows the sky's own colour down from the top row. It keeps what the model reads as sky. It would keep clouds as
  land, so not for a sky with any.
- Then mend what is left, with boxes drawn tight: `--solid` for land the colour of the sky (a pale wall), `--holes`
  for sky left as land (seen through a tree's crown, in a notch of a ridge), `--patch` to clone out a post or a pole.
  Before cutting something pale on a far crest, look at the original enlarged: on Denali a pale wedge beside a ridge
  was a further ridge.

**The distances.** Two kinds of land:

- *Layers* (hills, a valley, ridges behind ridges): the model's depth, anchored by `--near`, the km to the nearest
  ground at the photograph's foot (Fort Ord 0, Denali 0.05), and `--far`, the km to the far skyline (10 is the map's
  limit and right for a mountain horizon). Check the grey panel: nearer ground darker, each ridge a step lighter
  than the one in front of it, no slope lighter than the ridge behind it.
- *Flat* (a field, a plain, a beach, the sea): `--flat H --horizon-row R`. The model can't tell far from very far on
  flat ground and its tiles disagree across the width, so the distances are a plane's, as the scene's 64° camera
  would see flat ground from H metres up, meeting the horizon row. H is not the photographer's height: seen from
  1.7 m a whole field is within 200 m and weather has nothing to cross. Choose H so the median log distance the bake
  prints is near Fort Ord's 0.33 (Illinois: 80). `--far` is then how far what stands on the horizon is (a tree line
  6, mountains 10). `--standing 0.5` lets things that stand up from flat ground (a butte, a sea stack, a lone tree)
  take the distance of their foot from the model: use it where there are such things, and look for seams in the grey
  panel and in fog if you do.

The bake prints the log distance at 5, 25, 50, 75 and 95% of the land beside Fort Ord's (0.06 0.19 0.33 0.63 0.88).
They need not match, but the median wants to be within about 0.1 of 0.33 and the far end over 0.6, or fog and haze
have nothing to work on. The real test is the fog and partly cloudy looks, below.

**The trees** (green): by default whatever has a leaf's fine texture and is darker than the ground round it;
`--trees 0` for none, `--trees 2` for twice as keen, `--trees-above ROW` where the trees are a line on the horizon
(everything standing above that row, nothing below). Trees are kept out of the seasons' regrade of the open ground,
take snow as dark crowns with white on top, and go bare in winter if the place says `deciduous`. So mark what should
behave so: woods and scrub yes, a crop or tussocks no. A desert's saguaros and creosote are best left unmarked
(`--trees 0`) unless the snow look says otherwise.

**Water** (blue): `--water` with polygons, or `rows:y0,y1` for a band across the width. Set `openWater` on the
place's entry if it is a sea or a river that does not freeze, so that snow does not lie on it; nothing else reads it.

**The photograph itself**: `--sharpen 2,0.7` for a soft original, judged at 1:1 on a render, not on the check
picture; `--quality` (80) and `--width` (4096) if the two files come to more than 2 MB, which the bake says.

### 4. The entry

The bake's last line is the start of it: `file`, `top`, `level`, `brightness` and `green` as measured. Add the place
at the **end** of `WeatherPlace.all` (its number in the menu is its place in the list, and stored), with a doc
comment saying what and where it is and whose photograph. Then the numbers that are judged, each on the looks named:

- **`brightness`** is Fort Ord's open ground's median (0.448 in the shader's `lum`) over this place's. Take the
  measured number unless a look says otherwise: at `noon-1-clear` the land should sit under the sky as Fort Ord's
  does, nothing pale (a road, sand, a river bar) burnt out, and at `night-1-clear` it should not glow. Pale land
  (sand, salt, snow in the photograph) measures under 1 and should come down.
- **`green`** as measured. If the bake says there is too little green to measure, leave it out and give
  `year: .none`.
- **`year`**: `.grass` (the default) for grassland and tundra, `.crop` for a field of a row crop, `.none` for
  desert, rock or evergreen forest. Look at `winter-2-partly` and the `day-` looks: the regrade must not turn rock,
  sand or water straw-coloured (it works on what is green in the photograph), and nothing should go lavender (a
  crop's shiny leaves did: `.crop` regrades harder for that).
- **`deciduous: true`** where the marked trees are broadleaved and should be bare in winter.
- **`mist`**: where mist lies on a still dawn, as a log distance and half the depth of its band. Read the distance
  off the grey panel (the contours are 0.2 apart) at the hollow, valley floor or far flat it should lie in, start
  with a depth of 0.09 to 0.12, and judge on `live-dawn`: a bank lying in the land, not a wall across the near
  ground and not a stripe on the skyline. `mist: nil` where there is nowhere for it to lie (a ridge top, a dune
  field).
- **`snowEven`**: 0 for land with form, which the photograph's own shading keeps under snow. Raise it (Illinois
  0.93) where `noon-7-snow` and `hd-7-snow` read as frost on the photograph's texture (leaves, tussocks, stones) and
  not as a snowfield: the higher it is, the more of that texture gives way to drifts.

A wind map (`wind:`) is a bake of its own, `docs/weather/wind.md`; a place without one still shows the wind as gusts
on its ground.

If a place needs a number the shader has no line for, add a field to `WeatherPlace` whose default is Fort Ord's own
value, and its line to `changes`: the test then checks the line is there once, and Fort Ord is untouched as long as
its entry gives nothing. Never a uniform (there are none to spare), never a branch on one.

### 5. The credit

Two lines in `Resources/weather-credits.tsv`, in the same commit as the files: the photograph (what, where and when
it is, what was done to it; the author as the source gives it; the licence; the page's address) and its map (derived,
Atrium, saying which model if the model's distances are in it). Settings → About shows them with no other change.

### 6. Check

```sh
swift build --build-tests
./test.sh WeatherPlaces
sed 's/PLACE/<its number>/' docs/weather/place-looks.txt > <work>/looks.txt
WEATHER_SHEET=<work>/looks.txt SNAPSHOT_DIR=<work>/renders ./test.sh --filter weatherPlacesSheet
```

The tests check the place's files are there, credited, under 2.4 MB, and that the horizon is where its level says on
three screen shapes. The sheet is 51 JPEGs, at 3024 × 1964 and three other shapes, with `sheet.tsv`: a hash of each
picture, the CPU and GPU ms a frame, and the ms to build the scene and draw its first frame. Paste them six to a
sheet at 800 px each to look at, and **look at every one**, with a 1:1 cut of `noon-1-clear` across the land for
sharpness and the cut's edge. What each group is for:

| Looks | What to look for |
|---|---|
| `noon-1` to `-8`: every kind of weather at midsummer noon | The land under the sky as Fort Ord's is, not darker or paler. Fog (`-4`) takes the far land and leaves the near, with no seam or step; rain and drizzle veil the distance; snow (`-7`) reads as snow lying on this land. |
| `low-1` to `-8`: an hour before sunset, the Sun in view | The far land dark against the glow, in layers where the place has them. No bright fringe along the skyline. |
| `sunset-1`, `-2`, `dusk-1`, `dawn-2` | The Sun meets the land at the horizon (on flat land, on its very edge). The skyline a clean dark edge against the brightest sky there is: the cut's hardest test. |
| `night-1` to `-8`, no Moon | The land darker than the sky, stars down to the skyline and none on the land, nothing glowing. |
| `moon-1`, `-2`, `moon-7-snow`, `crescent-dusk`, `crescent-night` | Moonlit land blue-grey with its form readable; snow under the Moon; the young Moon in the sky. |
| `winter-2`, `winter-7`, `day-105` to `-320`: Follow my local seasons | The place's year: what turns, what stays, no odd colours. |
| `live-dawn`, `live-noon`: nothing picked in the Weather menu, as Dave runs it | The mist at dawn, where the place has it. |
| `wide-`, `hd-`, `tall-`: 21:9, 16:9 and a screen stood on end | The horizon still on the land's edge; what the place is still in the picture with a third of it under the foot or two thirds off the sides. |

Never an empty or broken picture in any of them. For cost, render a few looks on Fort Ord (`weather.place=0`) and on
the place in one list, three times over, as below: a place draws from the same shader with different numbers, so
they should be the same within what a busy Mac varies by.

Then the place's section here (its files and sizes, the bake's command line as run, the entry, what each choice
was and why, what is left), its licence and hashes, and the total in the app, which the test prints.

## The eight sources

Dave's eight picks, as the mock-ups' agent found them, each a file on Wikimedia Commons. What "verified" means here:
on 2026-12-08 each file's page was read through Commons' API (`action=parse` and `prop=imageinfo`), and what it says
about rights is quoted below. That is Commons' statement. For the two built here the original was fetched and its
SHA-1 checked against the one Commons gives, and for Denali the source's own page was read too. For the other six
**nothing was downloaded and the page each came from (Flickr) was not read**: whoever builds one does both first.

| Place | File on Commons (`https://commons.wikimedia.org/wiki/File:` + this) | Author as given | Original | SHA-1 (Commons) |
|---|---|---|---|---|
| Illinois fields | `Martinton_Township_soybean_field_on_US52.jpg` | Nyttend | 6016 × 4000, 7,629,162 bytes | `b50cfc998e7acda2cad67428f592b4dc2d68791b` |
| Denali valley | `The_Denali_Park_Road_weaves_its_way_through_Igloo_Canyon,_seen_from_Cathedral_Mountain,_on_July_26,_2019._(dbee3ebc-5de3-4b76-bc1f-e915d77de004).JPG` | NPS Photo / Emily Mesner | 5194 × 3590, 17,526,807 bytes | `a837fc3d50798ba24702effcccb6254bca1efea5` |
| Sonoran Desert | `Sonoran_Desert_National_Monument_(26606896862).jpg` | Bureau of Land Management Arizona (photo by Bob Wick, BLM) | 5616 × 3744, 6,399,069 bytes | `d02b1d9ea6443533de59b4a77567cf0c3ec37176` |
| Thunder Basin | `Thunder_Basin_National_Grassland_(48412495662).jpg` | U.S. Department of Agriculture (photo by Lance Cheung) | 6000 × 4000, 8,740,022 bytes | `47db861a79e84862b4dce710e72206ac2917d1a6` |
| Olympic coast | `Kalaloch_campground_beach_bluffs_driftwood_logs_coast_r_mckenna_march_2015_(17311577642).jpg` | Olympic National Park | 4912 × 3264, 3,905,353 bytes | `bbfde78e8d9963dca65fe0f59b1150acdbfdbbfe` |
| Vermilion Cliffs | `Vermillion_Cliffs_NM_(9404327277).jpg` | Bureau of Land Management (photo: Bob Wick, BLM California) | 5343 × 3562, 8,440,017 bytes | `76c262066dff0a2a7d6b932c635d03408033759e` |
| Flint Hills | `Grassland_in_Flint_Hills,_Kansas_(53662060097).jpg` | U.S. Fish and Wildlife Service Headquarters (credit: Greg Kramos/USFWS) | 5184 × 3456, 12,483,926 bytes | `58c983ecabf65db749b6b251f7b938740b6bd744` |
| Midewin prairie | `20240906-FS-JS-MNTP-Prairie_Landscape_(54103238171).jpg` | usfs_Eastern_Region (USDA Forest Service photo by Jamille St Hilaire) | 7008 × 4672, 11,359,701 bytes | `44fe1cc5374e49829696c7ecf6d8d2f40218e182` |

What each page says about rights, quoted:

- **Illinois fields** (`{{PD-self}}`, the photographer's own upload): "I, the copyright holder of this work, release
  this work into the public domain. This applies worldwide. In some countries this may not be legally possible; if
  so: I grant anyone the right to use this work for any purpose, without any conditions, unless such conditions are
  required by law." Source "Own work", taken on 30 July 2015. There is no other page to read: Commons is where it was
  published. Original fetched from
  `https://upload.wikimedia.org/wikipedia/commons/4/46/Martinton_Township_soybean_field_on_US52.jpg`, SHA-1 as
  above, SHA-256 `11dc40a4d5951473d184e2269d3c1c4c9829539ac3393dd25aa8fe7513e44890`.
- **Denali valley** (`{{PD-USGov-NPS}}`): "This image or media file contains material based on a work of a National
  Park Service employee, created as part of that person's official duties. As a work of the U.S. federal government,
  such work is in the public domain in the United States. See the NPS website and NPS copyright policy for more
  information." The page is in Commons' category "Images from NPGallery to check": the tag was put there by the
  batch upload's rule, not by a person who read the source. **The source's own page disagrees**,
  https://npgallery.nps.gov/AssetDetail/dbee3ebc-5de3-4b76-bc1f-e915d77de004: "Copyright: NPS Photo/Emily Mesner
  PhotoCredit: NPS Photo / Emily Mesner Constraints Information: Restrictions apply on use and/or reproduction
  (Copyrighted material):Full Granting Rights". The gallery marks its photographs one by one: another of the same
  photographer's from 2019 reads the same (`6ff804de-cbba-4e96-bbe4-738a0070cdc8`), while four of hers from 2017
  read "Public domain:Full Granting Rights" (`35bb4ae4-…`, `e2155df8-…`, `645473b9-…`, `31ad245b-…`). "NPS Photo" by
  a park photographer is ordinarily a federal work; but this page does not say public domain, and it is not for a
  builder to decide which statement holds. See Still open, and Stand-ins for the Denali valley below. The
  original itself came without trouble, at the first request with a plain User-Agent, from
  `https://upload.wikimedia.org/wikipedia/commons/3/30/The_Denali_Park_Road_weaves_its_way_through_Igloo_Canyon%2C_seen_from_Cathedral_Mountain%2C_on_July_26%2C_2019._%28dbee3ebc-5de3-4b76-bc1f-e915d77de004%29.JPG`,
  the size NPGallery lists for its "Original jpg Version" (5194x3590), SHA-1 as above, SHA-256
  `7040f8189c5f2cd0e9d633502bbdbb57c029234d268a4fb1345defc4f8d5233b`.
- **Sonoran Desert** (`{{PD-USGov-BLM}}`): "This image is a work of a Bureau of Land Management employee, taken or
  made as part of that person's official duties. As a work of the U.S. federal government, the image is in the public
  domain in the United States." And: "This image was originally posted to Flickr by BLMArizona at
  https://flickr.com/photos/141771506@N07/26606896862. It was reviewed on 8 January 2022 by FlickreviewR 2 and was
  confirmed to be licensed under the terms of the Public Domain Mark."
- **Thunder Basin** (`{{PD-USGov-USDA}}`): "This image or file is a work of a United States Department of
  Agriculture employee, taken or made as part of that person's official duties. As a work of the U.S. federal
  government, the image is in the public domain." And: "originally posted to Flickr by USDAgov at
  https://flickr.com/photos/41284017@N08/48412495662 … reviewed on 5 August 2019 by FlickreviewR".
- **Olympic coast** (`{{PD-USGov-NPS}}`): the National Park Service wording as for Denali, and: "This image was
  originally posted to Flickr by Olympic NP at https://flickr.com/photos/131856925@N02/17311577642. It was reviewed
  on 22 November 2020 by FlickreviewR 2 and was confirmed to be licensed under the terms of the Public Domain Mark."
  A park's Flickr stream, not NPGallery, so Denali's doubt is not known to apply: read the Flickr page.
- **Vermilion Cliffs** (two tags): "This file is licensed under the Creative Commons Attribution 2.0 Generic
  license. … attribution – You must give appropriate credit, provide a link to the license, and indicate if changes
  were made." with "originally posted to Flickr by mypubliclands at
  https://flickr.com/photos/91981596@N06/9404327277. It was reviewed on 5 August 2015 by FlickreviewR and was
  confirmed to be licensed under the terms of the cc-by-2.0."; and the Bureau of Land Management wording as for the
  Sonoran Desert. Either is allowed here; credit it as CC BY 2.0 asks (the author, the licence and its link, "sky
  cut out"), which satisfies both.
- **Flint Hills** (`{{PD-USGov-FWS}}`): "This image or recording is the work of a U.S. Fish and Wildlife Service
  employee, taken or made as part of that person's official duties. As a work of the U.S. federal government, the
  image is in the public domain. For more information, see the Fish and Wildlife Service copyright policy." And:
  "This image, originally posted to Flickr, was reviewed on 28 October 2024 by the administrator or reviewer
  Abzeronow, who confirmed that it was available on Flickr under the stated license on that date." Source
  https://www.flickr.com/photos/usfwshq/53662060097/.
- **Midewin prairie** (`{{PD-USGov-USDA-FS}}`): "This image is a work of the Forest Service of the United States
  Department of Agriculture. As a work of the U.S. federal government, the image is in the public domain in the
  United States." And: "originally posted to Flickr by usfs_Eastern_Region at
  https://flickr.com/photos/38880169@N03/54103238171. It was reviewed on 4 March 2026 by FlickreviewR 2 and was
  confirmed to be licensed under the terms of the Public Domain Mark."

## Stand-ins for the Denali valley

Found on 2026-12-09, for Dave to choose between while the Denali photograph's rights are open: mountain valleys
with depth in layers, each of whose own pages at NPGallery (`https://npgallery.nps.gov/AssetDetail/` + its id) says
"Constraints Information: Public domain:Full Granting Rights". They were looked for among NPGallery's uploads to
Commons at least 5000 px wide, and each original fetched from Commons with its SHA-1 matching the one Commons gives.
They are **first bakes to look at, not places**: on the local branch `weather-places-candidates`, never to be
merged, and side by side with the held Denali at noon and a low Sun in
`<scratch>/weather-places/denali-candidates.jpg`. Whichever is picked is built by the recipe above.

| Stand-in | NPGallery id | Credit and date as its page gives them | Original | SHA-256 |
|---|---|---|---|---|
| Toklat valley | `2b070729-1dd8-b71c-07b2-1320d705f50f` | "West Branch of the Toklat", NPS Photo / Jacob W. Frank, 19 September 2011, Denali | 9361 × 3659, 16,378,364 bytes | `c16045cb63ab461b23e4c75d2b832382651fd53c12e3bcfaa03688a59c172795` |
| Lamar Valley | `9da42609-9f2d-4886-94fd-a9e5d4d66529` | "Summer in Lamar Valley", NPS/Neal Herbert, 24 June 2018, Yellowstone | 13586 × 5289, 54,653,507 bytes | `155263b1174f7839ad8bdbc747e1118effc3422ef98b543a3aeb95cc5053ba0b` |
| Toklat headwaters | `2af166fe-1dd8-b71c-0768-6d750d4e14f3` | "Headwaters of the Toklat", NPS Photo / Jacob W. Frank, 4 July 2011, Denali | 10924 × 3269, 17,470,928 bytes | `ba18e5dd957c1d531efd402289585e272870adf51e4196c11ea42df590ca47e5` |
| Rockytop Overlook (set aside) | `b49ae659-63cc-4d0d-b4cc-cc09dc84d8c1` | "Rockytop Overlook", Mary O'Neill, 22 August 2017, Shenandoah | 8688 × 5792, 34,300,450 bytes | `6f12eeffbfdc34a814addd6bf6a0dcb628ceb2d2f467394a517095a243206dbf` |

On Commons each is `File:<its title> (<its id>).jpg`. Beside the constraints line, the first three pages' "Copyright:"
is the gallery's standing sentence, "Permission must be secured from the individual copyright owners to reproduce
any copyrighted materials contained within this website. Digital assets without any copyright restrictions are public
domain."; Rockytop's reads "Public Domain".

- **Toklat valley**, the nearest to the held photograph: a braided river between bare ranges, ridge behind ridge to
  snow, in flat light and sharp at 1:1. September tundra, brown and mauve with no green, so `year: .none`.
  `--crop 0,0,9361,3404 --top 0.56 --near 0.05 --far 10 --holes "0.12,388,759,530,841"`; `level: 0.339`,
  `brightness: 2.05` (the measured 2.37 was pale at noon). Left: a far peak veiled in cloud is ragged along its top.
- **Lamar Valley**: a green valley floor with its river, sagebrush at the foot, forested slopes and a far snowy
  range, in high light and sharp (three times the width shipped). The land is the lower third of the screen.
  `--crop 0,349,13586,5289 --top 0.56 --near 0.02 --far 10 --trees 0.5` and ten `--holes` boxes for the cumulus
  sitting on its ridges, below; `level: 0.430`, `brightness: 1.09`, `green: (rg: 0.91, bg: 0.34)`. Left: the river is
  unmarked water, small holes in the far snowy range, and 2.25 MB wants `--quality` lowered.

  ```
  --holes "0.35,0,2091,415,2184 / 0.35,0,2184,282,2207 / 0.35,0,2184,182,2223 / 0.35,1678,2243,2113,2363 /
  0.35,2110,2233,2577,2376 / 0.5,10834,1079,11404,1251 / 0.55,12697,488,13586,867 / 0.5,12697,867,12840,966 /
  0.5,12840,867,13128,959 / 0.5,13128,867,13420,920"
  ```
- **Toklat headwaters**, the grandest view: two braided rivers round a mountain, seen from a ridge.
  `--crop 2540,700,9605,3269 --top 0.56 --near 0.01 --far 10 --solid "3292,1459,3520,1487"
  --holes "0.3,4403,1019,4757,1142 / 0.3,5964,1145,6111,1252"`; `level: 0.322`, `brightness: 2.2` (the measured 2.95
  burnt the gravel bars out). But the photograph is tone-mapped and lit in patches under a storm sky: the patches
  stay under a clear noon, it is painterly at 1:1, and where cloud capped the far range the cut is a flat line.
- **Rockytop Overlook** was baked too and set aside: ridges, not a valley, and its own haze under the scene's leaves
  the far ridges pale.
- Seen with the same marking and not baked: "Teklanika Rest Stop" (`35bb4ae4-…`, blurred boughs across the
  foreground) and "Braided River" (`5d764f48-…`, a 1.8 MB original, too compressed). "Polychrome Glaciers in Summer"
  (`47a59097-…`) carries a photographer's name in its Copyright field beside the same constraints line, so it is
  not plainly public domain.

## Cost

A place is drawn by the same shader as Fort Ord with other numbers in it, so a frame costs the same. Four looks on
each place in one list, three times over (a debug build at 3024 × 1964, other sessions at work on the Mac; the
median, ms a frame as CPU / GPU), 2026-12-08:

| | Fort Ord | Illinois fields |
|---|---|---|
| Clear noon | 0.47 / 0.38 | 0.47 / 0.38 |
| Partly cloudy, low Sun | 0.52 / 0.60 | 0.56 / 0.52 |
| Thunderstorm | 0.50 / 0.83 | 0.47 / 0.85 |
| Snow | 0.50 / 1.17 | 0.48 / 1.21 |

Snow on Illinois reads the cloud noise once more, for its drifts. And Fort Ord before and after the change, over the
27 looks it was compared by: 0.49 / 0.79 on main, 0.49 / 0.73 here. Nothing is added to its frame: its shader source
is the one on main, to the character.

- **In the app**: Fort Ord 2.35 MB, Illinois 1.04 MB: 3.39 MB for the two. A place is to be 2 MB or less (the test
  allows 2.4, Fort Ord's own size).
- **In memory**: only the place on show, as textures: Fort Ord 30 MB (4096 × 1485 and its map), Illinois 18 MB. Two
  for the 4 s of a crossfade between places.
- **To build**: the scene is built in about 0.3 s in a debug build whichever place it stands on (Fort Ord 296 to
  319 ms, Illinois 292 to 336 ms, three builds each), and its first frame drawn in 8 to 12 ms for either. Not
  measured in a release build or in the app.

## How to check

```sh
./test.sh WeatherPlaces        # the menu is hidden until offered and followed when picked; the shader's lines; every place's files, credit and size; the horizon on three screens
WEATHER_SHEET=/some/looks.txt SNAPSHOT_DIR=/some/dir ./test.sh --filter weatherPlacesSheet
```

The second renders a list of looks, one a line (`<name> <settings> [<width>x<height>]`, the settings as
`SNAPSHOT_DEFAULTS` takes them), as JPEGs to look at, with `sheet.tsv` beside them: each look's name, a hash of its
pixels, what a frame cost and how long the scene took to build. Two builds drew the same picture where the hashes
match, which is how "Fort Ord draws as it did" was checked. `date=2026-12-24T04:00:00Z` among the settings pins the
moment shown, so a look is the same picture on any day, and can have a Moon. `place-looks.txt` beside this file is
the list a place is passed by. Everything is rendered at the tests' stand-in place, 40° N 90° W.

## Shortcuts

Marked `ponytail:` in the code, with where each stops being good enough:

- `bake.py` finds distances with one pass of full-height tiles and a guided filter, and trees by texture: good for
  land in a few broad layers. A forest's edge close by wants finer tiles and a hand mask.
- Its `--holes` is a colour key in a box and its `--patch` a clone from beside: anything bigger is retouched by hand
  in the original first.
- A deciduous place's trees are in leaf or bare, with no autumn colour between. The oak's own colours are in
  `Phenology` to take.

## Still open

- **Denali valley is built but not on this branch**, because of what its source's page says (The eight sources).
  It is on the local branch `weather-places-denali`, one commit on top of this one, finished and checked like
  Illinois: Dave decides whether NPGallery's wording stops it, or which of the stand-ins takes its place.
- **Illinois**: soft in the nearest quarter at 1:1; out of season it is the standing crop gone tan, not stubble; no
  autumn colour in the tree line; the crop's dates are not looked up.
- **Water** is marked in the map and drawn as land.
- **Illinois's wind map is a tremble**, not soybeans turning their pale backs over in a wind, and its tree line is left still ([places-illinois.md](places-illinois.md)).
- **The Place menu sits last in the section called Hills**, which is Fort Ord's word. It wants a name of its own
  when places are unhidden.
- **The six places built by this recipe are in** (2026-12-09: The places, 2 to 7), each with what is left in its own
  write-up. Of Dave's eight, Denali's valley alone is not in the menu: his choice between a stand-in and the held
  photograph.
- **Under snow at night the far land is a browner, paler band** than the land in front of it. Fort Ord's far ridges
  do the same, so it is the scene's and not a place's; it shows more where a place's far land is one patch.
