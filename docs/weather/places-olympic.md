# Weather: Olympic coast

One of Weather's places (`docs/weather/places.md` has the recipe and what a place is). The beach at Kalaloch, Olympic
National Park, Washington, on 5 March 2015, looking up the coast: grey sand to the foot of the picture, driftwood logs,
a bluff of ochre earth under wind-shaped spruce rising to the top right, and at the far left a strip of sea with surf,
two sea stacks and hazy headlands beyond. The first place with water in it. `weather-ground-olympic.heic` 4096 × 2138
(983,289 bytes) and its map `weather-ground-olympic-aux.png` 2048 × 1069 (445,237 bytes): 1.43 MB together, 44 MB as
textures (Fort Ord's 30), since the photograph is tall. Built on 2026-12-09, hidden with the Place menu (`unfinished`).

```sh
python3 -P docs/weather/bake.py "<originals>/olympic/Kalaloch_campground_beach_bluffs_driftwood_logs_coast_r_mckenna_march_2015_(17311577642).jpg" olympic \
  --depth <tools>/depth --out Sources/Atrium/Resources --work <work> \
  --crop 0,700,4912,3264 --top 0.755 --horizon-row 1770 --flat 45 --standing 0.5 --trees 0 --sky-bright 0.63 \
  --holes "0.2,3960,740,4912,1000 / 0.2,3100,860,3960,1300 / 0.15,1950,1540,2035,1592 / 0.15,2030,1490,2100,1540" \
  --water "0,1772 240,1774 290,1785 650,1790 900,1798 1000,1806 1150,1812 1250,1816 1150,1821 1000,1825 800,1829 600,1831 0,1831"
```

Run a second time it gave the map to the byte and the photograph's pixels the same. The files are this command's
with `bake.py` as it is since the Sonoran Desert and Thunder Basin were added (its cut no longer wears the land away
from the photograph's own edges): the place was built with the script before that, which left a few specks of sky in
the bluff at the photograph's right edge, the screen's own edge, and notched the sea at the left edge unless a
`--solid` box held it. Baked again, 848 of the photograph's 8.8 million pixels changed how solid they are, 78 of them
by more than an eighth, all at the right edge, and 8 of the map's changed by 3 of 255 at most; the box is not needed
and is gone.

`top: 0.755, level: 0.417, brightness: 1.26, mist: (0.68, 0.1), year: .none, openWater: true`

## What each choice was

- **The crop.** The whole width, from row 700 (the tallest spruce's top is at 768) to the foot. No roll: the
  sea's far edge is level.
- **The horizon** is row 1770, the sea's far edge at the far left. It is `level`, so it stays on the sea on every
  screen: at 0.420 of the height on a 14-inch MacBook Pro with 6% of the photograph under the screen's foot, 0.368 and
  19% on 16:9, 0.239 and 39% on 21:9, 0.440 with 61% off the sides on a screen stood on end. The land reaches 0.755
  of the height at the top right, so the sky is the upper left of the screen: open down to the horizon over the left
  quarter of the width, and above the woods' and the bluff's rising skyline across the rest. A screen on end shows the middle of the
  photograph: the big log and the woods, no sea and none of the wind-shaped spruce.
- **Distances: a flat beach's seen from 45 m up, with the bluff standing on it** (`--flat 45 --standing 0.5`). The
  model's own layers were tried first (`--near 0 --far 10`: log distance 0.01 0.10 0.28 0.50 0.74 at the 5th to 95th
  percentiles) and put the bluff at 0.55 to 0.62, about 2 km by the map's law, where the scene's clear-day haze took
  the colour out of the ochre earth and the spruce, the only colour the picture has. As a plane the beach runs evenly
  to the sea, and what stands on it (the bluff, the logs, the far woods) takes the distance of the beach at its foot:
  the bluff 0.44, the big log 0.45, the far beach 0.60, the sea and the far headlands 0.77 (0.10 0.12 0.20 0.38 0.51
  over the land, against Fort Ord's 0.06 0.19 0.33 0.63 0.88). That is nearer than the recipe asks (a median within
  0.1 of 0.33), on purpose. 30 m and 60 m were tried beside it: at 30 the bluff keeps more colour still but the set Fog
  is thin on it and the far coast shows through; at 60 the haze is back. At 45 fog veils the
  bluff and takes the far coast, and a clear noon keeps the ochre.
- **The cut.** The sky is plain and hazy, bluer low at the left, and the far headlands are nearly its colour. The
  model's own cut threw the headlands and most of the sea away as sky; a key on the sky's colour (`--sky-key 0.06`)
  kept them but left a block of sky as land in the top right corner, and looser keys took the headlands or the whole
  picture. The model's cut held to what is bright (`--sky-bright 0.63`) keeps the far coast whole and cuts the corner.
- **Sky inside the crowns.** The spruce are open, with sky between their boughs, and the cut left it there as pale
  patches that showed against a sunset. Two boxes at tolerance 0.2 open it (the tallest trees, top right), and two
  small ones at 0.15 take sky under a lifted branch where the near woods meet the far ridge. Looked at 1:1 at sunset,
  dusk, at night and in a storm: dark crowns with gaps between the boughs, a thin pale fringe on some tips and a few
  blue-grey specks a pixel or two across left inside them. The right-hand box stops at row 1000 on purpose: under
  it are bleached snags on the bluff, which look pale enough for the key to take (not tried).
- **Holes.** The bake counts 144 holes in the land, the largest 4,363 px at (4085, 861) to (4207, 997) of the
  original: sky through the crowns of the spruce, which is right. Outside the four boxes there are 58, of 12 px at
  most, between the tips of the trees along the tops of the woods. One of 31 px touches the photograph's right edge
  at row 815, between the boughs of the tallest spruce. None is at the foot, on the bluff's face or at the left
  side, so there is no `--solid`.
- **Left in:** a pale shape at the seaward end of the far woods at about (1190, 1735) of the original, a snag or a
  building, and two things that are the campground's on the bluff's top, a white one at about (1960, 1715) and a
  pale grey one at about (1565, 1770). A few pixels each on a screen.
- **No trees** (`--trees 0`). The bake's tree mask goes by fine texture darker than the ground round it, and here it
  marked the driftwood, the big log's shadow and the pebbles on the sand as well as patches of the spruce: in snow
  that drew charcoal blotches on the logs. Unmarked, everything takes snow as open ground. What that costs is under
  What is left.
- **Water** is the polygon above: the sea from its far edge down to the edge of the wet sand, 0.5% of the land. On a
  14-inch screen it is a strip 36 px tall (1.8% of the height) across the left quarter of the width.
- **Brightness 1.26**, the bake's measure: its open ground's median is 0.355 against Fort Ord's 0.448. The sand is a
  mid grey and comes out as one.
- **Mist** lies on the far beach and the sea (log distance 0.68, half a band 0.1 deep), under the far woods, and never
  on the near sand or the bluff. At a live dawn it is a level bright band out on the flat, lit from behind.
- **Its year: none.** Sand, driftwood, bare earth and evergreens; 1% of its open ground measured as green. With Follow
  my local seasons on, every day of the year drew the same picture.

## The sea

The scene does nothing with water: the sea is drawn as the land is, a still photograph of itself, lit, hazed, fogged
and darkened as land at its distance would be. How that reads, from the looks at 1:1:

- **Clear and overcast:** as sea. A pale grey-blue band with lines of surf, the stacks dark in it, the headlands hazy
  beyond. It is the photograph's own and it is right.
- **Rain and fog:** it goes into the veil with the far beach, as it would. In fog a soft level band a little brighter
  than the sand marks where it is.
- **Snow:** snow does not lie on it (below). In the falling snow of the set Snow weather it is a faint grey band with
  its surf lines just showing, between white beach and white sky.
- **Night:** a band a little lighter than the beach (no Moon: sky 25 29 37 of 255, sea 23 27 36, beach 17 19 26, the
  bluff 13 15 19), which is how water looks under a night sky. The same under the Moon.
- **Sunset and dusk: the one place it is plainly not a sea.** Water would mirror the sky; this does not. At sunset
  the sky just above it is orange (234 170 109) and the sea is a muted grey-violet (72 67 83), lit like the sand
  beside it (49 46 58). On a strip this thin it reads as a far tidal flat, not as an error, but nobody would take it
  for the Pacific under that sky.
- **It never moves.** The surf is where the photograph left it. Not seen as wrong at this size; it would be on a
  place where the sea is a third of the picture, and this recipe should not be used for one.

**Snow is kept off it**, by a line of the place's own in its copy of the shader, no uniform: the place says
`openWater`, and `changes` writes `* (1.0 - aux.b)` into the snow's cover, so where the map marks water there is none.
Rendered both ways: as the shader stands the sea goes the same flat white as the beach, surf and all; with the line
it keeps its water and its breakers. `openWater` is false for every other place, whose shaders have the line as the
source has it (a test checks both). The wet sand beside the sea is not water in the map and takes snow.

## The wind

No wind map. Filmed for 3 s with the wind pinned at 30 km/h under a clear sky, next to nothing moved: the most any
pixel changed was 7 of 255, and 1,666 pixels of 5.9 million by 2 or more: 1,471 on the spruce and the green of the
bluff, 195 among the logs and the sand, none on the sea. The gusts that cross a ground without a map lighten what is greener than it is red
and blue, which the scene takes for grass; here that is dark spruce and a little grass on the bluff, and on them it
is too faint to see. A gust was not followed the whole way across: the film is 3 s.

A map would not help as the bake stands. Its tufts are grass, and this ground is sand, pebbles and logs, which should
not sway. What should is the spruce, and they would have to be marked as trees first, which the bake cannot do
cleanly here (above). Wind-shaped trees standing still in a gale is a pity; it is the next thing worth doing for this
place.

## Looked at

All 51 looks of `docs/weather/place-looks.txt`, pasted six to a sheet, twice (again after the last mends to the
crowns), with 1:1 cuts of the sea in eight looks, the skyline at sunset, dusk, at night and in a storm, the near sand,
and the logs and the bluff's foot in clear weather, fog and snow. After the last bake (above) all 51 were rendered
again and each compared with the one looked at: at most 146 pixels of a look differ by more than 12 of 255, all but
13 over the whole set within six pixels of the screen's right edge, where the specks of sky closed (seen 1:1 at
sunset, noon and night). The two sides at noon, dusk and in snow, and the foot on a screen stood on end in the same
three, were looked at 1:1: no holes.

- **Best:** sunset and dusk, the spruce in silhouette against the glow; the live dawn, the Sun coming up behind the
  bluff with a lit band of mist out on the flat; fog and drizzle, which belong on this coast (the bluff going into
  the veil, the far coast gone); clear and partly cloudy noon.
- **Weakest:** an hour before sunset the beach is a wide dark foreground under the glare, as Fort Ord's near land
  is, and there is a lot of it. Snow is one pale sheet from the sand to the trees. In fog a wisp sits on the crest of
  the big log and along the foot of the log pile, where the map's edge between a log and the far beach behind it is
  soft. And the sea at sunset, above.
- **Night:** the land is darker than the sky in every one, the driftwood the palest thing in it.

## Cost

A debug build of the tests, offscreen at 3024 × 1964, CPU / GPU ms a frame, Fort Ord and the Olympic coast in one
list three times over, 2026-12-09:

| look | Fort Ord | Olympic coast |
|---|---|---|
| clear noon | 0.39/0.51 0.38/0.49 0.39/0.49 | 0.47/0.53 0.40/0.66 0.46/0.58 |
| overcast | 0.42/0.55 0.43/0.71 0.41/0.61 | 0.45/0.60 0.53/0.99 0.43/0.59 |
| rain | 0.48/1.03 0.37/1.03 0.54/1.27 | 0.48/1.09 0.46/1.09 0.43/1.09 |
| snow | 0.47/1.19 0.42/1.18 0.39/1.18 | 0.46/1.25 0.47/1.25 0.38/1.25 |
| clear night | 0.47/0.70 0.44/0.70 0.38/0.70 | 0.47/0.77 0.41/0.77 0.37/0.77 |
| an hour before sunset | 0.47/0.49 0.41/0.49 0.44/0.50 | 0.37/0.53 0.39/0.53 0.41/0.53 |

About 0.05 ms more on the GPU than Fort Ord, where more of the screen is land (the single higher numbers on both
sides are other work on the machine: an earlier run of the same list had none and the same gap). The scene is built
in 273 to 451 ms on it (Fort Ord 288 to 411, and once 2.6 s as the first of a run). In the app 1.43 MB; in memory
44 MB while it is the place on show, 14 MB more than Fort Ord. Not measured: a release build, the app on the
desktop, energy.

## Licence and source

Read on 2026-12-08, before anything was baked.

- **Commons**,
  https://commons.wikimedia.org/wiki/File:Kalaloch_campground_beach_bluffs_driftwood_logs_coast_r_mckenna_march_2015_(17311577642).jpg
  (`{{PD-USGov-NPS}}`): "This image or media file contains material based on a work of a National Park Service
  employee, created as part of that person's official duties. As a work of the U.S. federal government, such work is
  in the public domain in the United States. See the NPS website and NPS copyright policy for more information." And:
  "This image was originally posted to Flickr by Olympic NP at https://flickr.com/photos/131856925@N02/17311577642.
  It was reviewed on 22 November 2020 by FlickreviewR 2 and was confirmed to be licensed under the terms of the
  Public Domain Mark." Its author is given as Olympic National Park. Taken on 5 March 2015 at 17:42, at 47.614220,
  −124.377958.
- **The source's own page**, https://www.flickr.com/photos/olympicnps/17311577642, the account "Olympic National
  Park": its licence link reads "Public domain", titled "Public Domain Work", and goes to
  https://creativecommons.org/publicdomain/mark/1.0/deed.en; the page's data gives
  `"license":"https://creativecommons.org/publicdomain/mark/1.0/"`. It has no description and names no photographer
  beyond its title, "kalaloch_campground_beach_bluffs_driftwood_logs_coast_r_mckenna_march_2015", which is why the
  credit says the title credits R. McKenna and no more.
- The two agree: a National Park Service photograph, public domain.
- **The original**, fetched from
  `https://upload.wikimedia.org/wikipedia/commons/9/98/Kalaloch_campground_beach_bluffs_driftwood_logs_coast_r_mckenna_march_2015_%2817311577642%29.jpg`:
  4912 × 3264, 3,905,353 bytes, SHA-1 `bbfde78e8d9963dca65fe0f59b1150acdbfdbbfe` (Commons' own),
  SHA-256 `f3aafdf89d9795b388d2c8f695bfd55a5597c0375348941dde4aa372e27bd4a2`.

## What is left

- **The sea is a still picture of a sea**: no mirror of the sky, no moving surf (The sea). The wet sand beside it,
  which in the photograph shines with the sky it was shot under, is the same.
- **The spruce are not marked as trees**, so in snow they go pale with everything else, shaded by the photograph's
  own light and dark, and not dark crowns with white on their boughs, which is what spruce in snow look like. Only
  the set Snow weather's 12 cm was rendered, which covers everything; a thin cover, and snow lying under a clear sky
  after a fall (which only a live report gives), were not. A clean mask of the spruce wants a key on their colour in
  `bake.py`, or one drawn by hand; the texture mask is not it.
- **The wind moves nothing here** (The wind), and the same mask is what it waits on.
- **How near the bluff is drawn** (45 m) is a judgement between colour on a clear day and depth in fog. If the bluff
  still looks washed on the desktop, 30 is the number to try.
- **Memory:** 44 MB of textures against Fort Ord's 30. A narrower crop would save some and lose either the sea or
  the tall spruce, which are the two ends of the picture.
- **Not checked:** the place in the app itself (nothing was built or run but the tests), a 5K or 6K display, which
  draws the 4096 px photograph larger than it is, and rain, fog and snow in motion.
