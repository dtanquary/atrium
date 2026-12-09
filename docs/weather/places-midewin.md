# Weather: Midewin prairie

One of Weather's places (`docs/weather/places.md` has the recipe and what a place is). Restored tallgrass prairie at
Midewin National Tallgrass Prairie, Illinois, on 6 September 2024, looking north from Explosives Road Trailhead:
goldenrod in flower to the foot of the picture, a band of big bluestem behind it, a pale field beyond, and a far line
of woods under more than half a screen of sky. `weather-ground-midewin.heic` 4096 × 1379 (1,672,996 bytes) and its map
`weather-ground-midewin-aux.png` 2048 × 690 (280,594 bytes): 1.95 MB together, 28 MB as textures (Fort Ord's 30).
Built on 2026-12-09, hidden with the Place menu (`unfinished`).

```sh
PALE=""; x=0; while [ $x -lt 7008 ]; do PALE="$PALE / 0.3,$x,2120,$((x+584)),2237"; x=$((x+584)); done
python3 -P docs/weather/bake.py "<originals>/midewin/20240906-FS-JS-MNTP-Prairie_Landscape_(54103238171).jpg" midewin \
  --depth <tools>/depth --out Sources/Atrium/Resources --work <work> \
  --crop 0,1940,7008,4300 --top 0.5 --horizon-row 2238 --flat 110 --far 6 --trees-above 2245 \
  --sky-bright 0.55 --band 6 --patch "1206,2180,1230,2212,62" --quality 62 \
  --holes "2,508,2150,528,2194 / 2,1880,2165,1916,2200 / 2,2152,2186,2178,2203 / 2,4094,2166,4120,2182 / 2,5060,2140,5128,2218 / 2,5128,2140,5200,2216 / 2,5200,2140,5268,2214 / 2,5338,2140,5490,2217 / 2,5560,2140,5625,2210 / 2,5655,2140,5815,2197 / 2,5890,2140,5945,2212 / 2,5985,2140,6030,2190$PALE"
```

Run a second time it gave the map to the byte and the photograph's pixels the same. The place was built with
`bake.py` as it was before its cut stopped wearing the land away from the photograph's own edges, and baked again
with the mended script, whose files these are. The flaw had not bitten here: neither bake has a hole at the foot or
the sides. What the second bake changed is where no one would see it: 35 of the photograph's pixels a little more
solid (by 18 of 255 at most) at its top corners, the encoder's own noise in the two 512 px tiles there, and 9 of the
map's pixels by 2. The bake counts 40 holes in the land, 426 px in all, the largest 128 px at (4827, 2219) to
(4859, 2236) of the original, every one between rows 2062 and 2240: sky between the crowns of the far woods, which
is right (seen at four times size at sunset, dusk, noon and in snow), so there is no `--solid`.

`top: 0.5, level: 0.126, brightness: 1.4, mist: (0.72, 0.12), green: (rg: 0.73, bg: 0.10), deciduous: true,
grassBlue: 0.5` (its year is grass, the standard)

## What each choice was

- **The crop.** The whole width, from row 1940 (the tallest of the far woods is at 2020) to row 4300: the last 372
  rows of the original are left off, more of the same flowers, to keep the files to 2 MB. No roll: the field's far
  edge is level where it can be seen.
- **The horizon** is row 2238: the field's far edge is 2245 at the left and 2271 to 2282 in the middle, and the ground
  rises to the right under a woodlot. It is `level`, so it stays on the field's edge on every screen: at 0.435 of the
  height on a 14-inch MacBook Pro with 4% of the photograph under the screen's foot, 0.424 and 16% on 16:9, 0.399 and
  37% on 21:9, 0.437 with 62% off the sides on a screen stood on end. `top` 0.5 shows nearly the whole photograph on a
  14-inch screen under 56% of sky; 0.475 was tried and cut the white flower heads at the foot on 16:9.
- **Distances.** A plane's, as Illinois fields': the ground seen from 110 m up, the woods at 6 km, so that fog and a
  cloud's shadow have ground to cross (log distance 0.20 0.23 0.31 0.46 0.86 at the 5th to 95th percentiles, against
  Fort Ord's 0.06 0.19 0.33 0.63 0.88). The model's distances are not used. What that costs: the tall bluestem stems
  that stand up against the far field have the far field's distance, so in fog and heavy rain they fade with it and
  not as near things would.
- **The cut.** The sky is all cloud, so there is no blue to key on; the model's cut lost the far woods, and
  `--sky-bright 0.55` (anything that pale above the horizon is sky) kept them.
- **The works on the skyline are taken out.** North of the prairie is industry, and it stood above the trees all
  along: light poles, pylons, wind turbines, a red and white stack, a water tower, a refinery's column and masts, a
  smokestack and its plume, the top beam of an orange gantry crane. `--band 6` takes what is thin and pale, the twelve
  boxes at tolerance 2 turn to sky what stood above the canopy inside them, and the `--patch` covers the foot of a
  pylon standing in front of the far ridge with ridge from 62 px to its right. So the picture is retouched, and the
  credit says so. What sits between the trees is left: the stub of the column, an orange container and a leg of the
  crane, white walls and roofs, each a few pixels on a 14-inch screen.
- **Pale sky inside the crowns.** Sky seen through the far trees' leaves stayed as white specks, which showed against a
  dark sky. The twelve boxes at tolerance 0.3 across the width (rows 2120 to 2237) cut what is as pale as the sky there.
  Looked at 1:1 at sunset, dusk, in a storm and at night: a clean dark edge. Not cut further, since the far blue ridge
  at the left is nearly the sky's own colour and a looser key takes it.
- **Trees** are what stands above row 2245, the far woods; the grass and flowers are open ground. `deciduous`, so with
  Follow my local seasons on the woods are bare from the oaks' leaf fall to their bud break.
- **Brightness 1.4, not the 2.0 the bake measured.** The measure is the open ground's median, and here the median is
  the near ground, dark between its stems (0.13 to 0.29 by band), beside a far field as pale as Fort Ord's grass
  (0.48). At 2.0 the far field would be white. At 1.0 the near ground was plainly darker than Fort Ord's land under
  the same sky; 1.4 puts it beside Fort Ord's and leaves the far field a pale yellow. A copy with only the foreground
  lightened was tried (1.2 on top of it) and looked no better than this for a second file of options, so the
  photograph's own light and shade are as shot.
- **Size.** HEIC quality 62 against the standard 80 (1.98 MB at 72, 1.67 at 62): flowers and stems are the worst case
  for it. Put side by side at 1:1 the two could not be told apart.
- **Snow** is the standard, shaded by the photograph's own light and shade: the stems and flower heads stand rimed
  through it and the far field goes white, which is how snow lies on standing tallgrass. `snowEven` was tried at 0.5
  and 0.93: the more of it, the more the prairie became a blank sheet with nothing standing in it.
- **Mist** lies on the far field under the woods (log distance 0.72, half a band 0.12 deep), never over the near
  flowers.
- **Its year**, with Follow my local seasons on: the grass is regraded as Fort Ord's is, green to dormant straw and
  back, and the far woods go bare. One line of its own, `grassBlue: 0.5`: the white flower heads are a greenish white,
  which the shader's test for grass passes, and regraded from a green with as little blue in it as this one's they
  went blue from mid-September and pink in winter. A point of its ground now counts as grass only while its blue is
  under about half its green (the grass's own is 0.07 at the median, 0.53 at the 95th percentile; the heads' 0.59 to
  0.82), and the heads stay white all year. With the seasons off, the standard, nothing of this runs: clear noon and
  snow gave the same pixels with the line as before it.

## The wind

No wind map, after trying one. With the Wind setting on, gusts cross its green as soft bands, as on any ground without
a map, and nothing in it moves.

A map was baked (`windmap.py` with `TUFTS` at 112 and 84 for its distances: 45,045 tufts over the near prairie, no
trees, 1.67 MB) and filmed at 30 km/h beside Fort Ord. By the map's distances the nearest of this ground is 320 m
off, and a tuft moves a third as far as a spray and less with distance: between frames half a second apart the near
prairie moved about 0.3 px, against about 0.9 px on Fort Ord's near land by the same measure. That is a faint twinkle
in the detail, not wind in tallgrass, for most of the place's size again, so it is left out. What would read: the
bluestem stems that stand against the far field swaying as bodies about their feet, as the map's trees do. That needs
the stems marked for the wind alone (marked as trees in the aux map they would take snow and the seasons as trees)
and is new work in `windmap.py`, not a bake.

## Looked at

All 51 looks of `docs/weather/place-looks.txt`, pasted six to a sheet, with 1:1 cuts of clear noon across
the skyline and the near ground, the skyline at sunset, dusk, in a storm and at night, and Fort Ord beside it at a low
Sun, in snow and in rain. After the second bake all 51 were rendered with the files of each and compared: at most
1,043 pixels of a look differ by more than 12 of 255 (46 at most), all in the grass by the two top corners of the
photograph, and 29 looks have none. The two sides at noon, dusk and in snow, and the foot on a screen stood on end in
the same three, were looked at 1:1: no holes.

- **Best:** clear and partly cloudy noon; snow, by day and under the Moon; the live dawn, with a bank of mist over the
  far field and the flowers clear of it; sunset and dusk, the Sun going down on the field's edge behind a clean line
  of trees.
- **Weakest:** rain and fog take the far half of the picture into one pale wall with a soft level edge where the
  bluestem begins, as on Illinois fields (a flat place has no layers for the veil to step through). An hour before
  sunset the near flowers are dark under the glare, as Fort Ord's near land is. And the year: see What is left.
- **Night:** the land is darker than the sky in every one (no Moon: sky 38 of 255 above the trees, far field 26, near
  ground 14), the white heads pale but not glowing.

## Cost

A debug build of the tests, offscreen at 3024 × 1964, CPU / GPU ms a frame, Fort Ord and Midewin in one list three
times over, 2026-12-09:

| look | Fort Ord | Midewin |
|---|---|---|
| clear noon | 0.43/0.81 0.41/0.52 0.46/0.54 | 0.40/0.46 0.43/0.44 0.48/0.47 |
| overcast | 0.40/0.59 0.41/0.60 0.49/0.60 | 0.42/0.50 0.39/0.53 0.48/0.50 |
| rain | 0.45/1.15 0.39/1.14 0.55/1.10 | 0.45/1.02 0.50/1.06 0.57/1.04 |
| snow | 0.44/1.27 0.44/1.29 0.52/1.29 | 0.41/1.24 0.47/1.23 0.52/1.22 |
| clear night | 0.43/0.76 0.45/0.79 0.50/0.76 | 0.43/0.71 0.50/0.69 0.48/0.70 |
| an hour before sunset | 0.42/0.52 0.46/0.53 0.49/0.52 | 0.43/0.44 0.45/0.47 0.45/0.45 |

The same, a little under on the GPU where less of the screen is land. The scene is built in 224 to 390 ms on it
(Fort Ord 209 to 326, and once 2.7 s as the first of a run). In the app 1.95 MB; in memory 28 MB while it is the
place on show. Not measured: a release build, the app on the desktop, energy.

## Licence and source

Read on 2026-12-08, before anything was baked.

- **Commons**, https://commons.wikimedia.org/wiki/File:20240906-FS-JS-MNTP-Prairie_Landscape_(54103238171).jpg
  (`{{PD-USGov-USDA-FS}}`): "This image is a work of the Forest Service of the United States Department of
  Agriculture. As a work of the U.S. federal government, the image is in the public domain in the United States." And:
  "This image was originally posted to Flickr by usfs_Eastern_Region at
  https://flickr.com/photos/38880169@N03/54103238171. It was reviewed on 4 March 2026 by FlickreviewR 2 and was
  confirmed to be licensed under the terms of the Public Domain Mark." Its description: "Looking north from Explosives
  Road Trailhead onto restored tallgrass prairie on the Midewin National Tallgrass Prairie. USDA Forest Service photo
  by Jamille St Hilaire." Taken on 6 September 2024.
- **The source's own page**, https://www.flickr.com/photos/usfs_eastern_region/54103238171, the account "Forest
  Service, Eastern Region": its licence link reads "Public domain", titled "Public Domain Work", and goes to
  https://creativecommons.org/publicdomain/mark/1.0/deed.en; the page's data gives
  `"license":"https://creativecommons.org/publicdomain/mark/1.0/"`. The description is the one above, word for word.
  It is in the account's album "2024 Employee Photo Contest".
- The two agree: a Forest Service employee's photograph, public domain.
- **The original**, fetched from
  `https://upload.wikimedia.org/wikipedia/commons/2/23/20240906-FS-JS-MNTP-Prairie_Landscape_%2854103238171%29.jpg`:
  7008 × 4672, 11,359,701 bytes, SHA-1 `44fe1cc5374e49829696c7ecf6d8d2f40218e182` (Commons' own),
  SHA-256 `e3457e1539205e773c56937cfa94d3401212e7245399c83497dadc0251bf7231`.

## What is left

- **The flowers are in flower all year.** With Follow my local seasons on, the grass goes to straw and the woods go
  bare, and the goldenrod is still yellow and the white heads white in January: it reads as a prairie in late autumn,
  not in winter, until snow covers it. The regrade only knows green. The next step, if the year matters here: let
  what is not grass on its open ground go to the straw's colour too as the season leaves green, flower heads to seed.
- **Its grass is regraded towards the standard peak green, not its own**, from the first day the season leaves its
  peak (`WeatherPlace.grass`, read in the code, as for Illinois fields). It is what turned the white heads blue. On
  the grass itself nothing was seen of it: its green moved by 2 or 3 of 255 between day 200 and day 262.
- **The wind moves nothing here**: see The wind.
- **Not checked:** the place in the app itself (nothing was built or run but the tests), a 5K or 6K display, which
  draws the 4096 px photograph larger than it is, and rain, fog and snow in motion.
