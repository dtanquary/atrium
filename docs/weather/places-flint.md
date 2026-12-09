# Weather's places: Flint Hills

One of Weather's places (`docs/weather/places.md` has how places work and the recipe this one followed). Hidden with
the rest of the Place menu behind the unfinished switch; its number in the menu is its place in `WeatherPlace.all`
(5: after Fort Ord, Illinois, the Sonoran Desert, Thunder Basin and the Vermilion Cliffs).

Tallgrass prairie in the Flint Hills of Kansas at 7:40 on 1 July 2014: grass and forbs in flower at the camera's
feet, shrubs along a draw, and low grass hills to a ridge about 3 km off, under more than three fifths of the screen
of sky.
`weather-ground-flint.heic` 4096 × 1059 (780,020 bytes) and its map `weather-ground-flint-aux.png` 2048 × 529
(291,162 bytes): 1.07 MB together, 17 MB as textures (Fort Ord's 30).

```sh
python3 -P docs/weather/bake.py "<originals>/flint/Grassland_in_Flint_Hills,_Kansas_(53662060097).jpg" flint \
  --depth <tools>/depth --out Sources/Atrium/Resources --work <work> \
  --crop 0,860,5184,2200 --top 0.40 --near 0.004 --far 3 --balance 0.9,1,1.18 --trees 0 \
  --solid "2182,998,2208,1002"
```

`top: 0.40, level: 0.151, brightness: 1.12, mist: (0.52, 0.07), green: (rg: 0.81, bg: 0.20), year: .grass,
snowEven: 0.3, snowBare: 0.25`

What the bake printed: on a 14-inch screen the land reaches 0.400 of the height, its skyline from 0.347 to 0.371,
with nothing of the photograph under the screen's foot or off its sides; on 16:9 13% of it is under the foot, on 21:9
35%, and on end 64% is off the sides. Log distance over the land at 5/25/50/75/95%: 0.03 0.09 0.25 0.55 0.64 (Fort
Ord's 0.06 0.19 0.33 0.63 0.88). Open ground's median brightness 0.401 (Fort Ord's 0.448); green 85% of the open
ground.

## Each choice

- **The low Sun's cast is taken out** (`--balance 0.9,1,1.18`, new with this place). The photograph was taken at
  7:40 with the Sun low and warm on the grass: red about equalled green all over it, so the seasons' test for grass
  (greener than red) passed 54% of the land and the mock-up's grass did not turn in winter; and its warm light was
  in every look, noon included (the mock-up's two first faults). Red down a tenth and blue up 18% brings the grass
  to the green the scene expects (85% of the open ground by the bake's measure) and leaves the scene to light it by
  its own sky. The numbers were chosen by the share of land that passes: 71% at 0.96/1.06, 78% at 0.94/1.10, 84% at
  0.92/1.14, 88% at 0.90/1.18, the strongest tried. What still fails is flowers, dry stems and deep shade.
- **The crop** is the full width, rows 860 to 2200. The mock-up took the photograph down to row 2557 at `top` 0.50
  and its verdict was a close-up of forbs. The rows left out below 2200 are the nearest and most blurred of them (the
  stems look to have been moving in a breeze). The crop's shape (3.87 to 1) is the land's share of a 14-inch
  screen at `top` 0.40, so all of it shows there.
- **`top` 0.40.** Prairie is mostly sky. The skyline sits at about 0.36 of the height, a little higher than
  Illinois's field, since these are hills with a middle distance to show.
- **Level** is the default, just under the lowest skyline.
- **Distances.** `--near 0.004`, `--far 3`: the far ridge at about 3 km (95% of the land is nearer than log
  distance 0.64, over the recipe's 0.6). The draw with the shrubs comes out at 0.50 to 0.57 and the grass at the
  foot under 0.1.
- **The cut** is the default: a pale hazy sky over green. One `--solid` box closes a square notch 2 px deep that
  the cut left in the far ridge near the middle (the one the mock-up noted). It was built with `--fill 400` too,
  for pale stems the bake then cut out along the photograph's foot and sides; main's bake has mended that since,
  and baked again with it after the merge (2026-12-09) the photograph decodes to the same pixels, every one, with
  `--fill` and without, and its map is the same byte for byte: so it is gone from the command. Against the files
  this place was built with, 119 px of the cut are a little more solid and nothing else changed.
- **No tree mask** (`--trees 0`). The mask finds trees by a leaf's texture, darker than the ground about it: here
  it marked the tall grass at the camera's feet, which has both, and missed the shrubs' smooth dark crowns. Marked
  by shade inside hand-drawn boxes instead, the shrubs took the shaded grass behind them with them, and under snow
  the whole of it drew as one dark strip with straight edges. Unmarked, the shrubs are dark ground: they stay dark
  under snow by `snowBare`, which is what bare shrubs do, and keep their green through the winter, which they
  should not.
- **Brightness and green** are the bake's own measures.
- **Mist** lies in the draw at dawn and in fog, behind the near grass and against the foot of the far hills
  (`(0.52, 0.07)`). Nearer (tried at 0.45, close to Fort Ord's 0.42) it lay on the middle ground in front of the
  shrubs.
- **Its year** is the grass's (`.grass`): straw through the winter, green from spring. With the cast out the whole
  prairie turns together. The flowers keep their purple in January.
- **Snow leaves the dark between the stems bare** (`snowBare` 0.25, with `snowEven` 0.3). Deep snow whitened every
  blade by its own light and shade, which read as a black-and-white photograph of the grass. Evened right out
  (tried at 0.85) it was a blank white field with the prairie gone. With the line at 0.25 the far hills and the
  open slopes are white, the shrubs stand dark out of the snow, and the near grass is white stems with dark gaps
  between them: near black in winter, green if it snows on green grass. `snowEven` 0.3 takes a little of the
  blades' own shading off the white.

## Its wind map

`weather-ground-flint-wind.png`, 2048 × 1058, 1,514,472 bytes (the place is 2.59 MB with it), baked as
`docs/weather/wind.md` says with the script's own distances, and named on the entry (`wind:`). SHA-256
`afaca804d57963415711ce0e6cbee9e11f9516814a37f3c771cccf37a7fca920`.

```sh
sips -s format png Sources/Atrium/Resources/weather-ground-flint.heic --out <work>/ground.png
python3 -P docs/weather/windmap.py Sources/Atrium/Resources/weather-ground-flint-aux.png <work>/ground.png \
  Sources/Atrium/Resources/weather-ground-flint-wind.png <work>/preview.jpg
```

It printed no trees and 19,652 tufts: the grass of the nearest two fifths of the land, to a ragged edge about
180 m out. Looked at on clear noon without the wind and at 15, 30 and 50 km/h, at 30 km/h under overcast, snow, a
low Sun, in winter and on end, in a 3 s film at 30 km/h (frames 0.6 s apart at 1:1, and one row of pixels from every
frame stacked down the page), and beside the same frames without the map:

- **The near grass trembles.** At 30 km/h its tufts move by under a pixel, each on its own: the stacked rows waver
  by a pixel at most, and the foot of the frame changes by 0.64 grey levels from frame to frame at 15 fps where the
  middle ground changes by 0.09. Nothing is torn at 1:1 and nothing rings. It is a tremble, not the sway that grass
  this close would have in such a wind.
- **The bands are stronger and finer with it:** the gusts cross the middle ground as pale streaks, and at 15 km/h
  (a locked kind's own wind) they lie on the far hills as faint soft patches. Without the map they are a soft veil
  at 0.57 of the strength and nothing moves.
- **Weakest, the far hills in a strong wind:** their faces look at the camera, so the waves laid on them show from
  above, as `docs/weather/wind.md` records of Fort Ord's steep slope at 50 km/h. Here it is plain at 30 km/h: pale
  patches with streaks running up the face, and on a screen on end, where the hills are drawn larger, a row of pale
  bars. The map does not make them (the bands lie the same way without it), but it shows them at full strength
  where a ground without one has 0.57 of it. Not seen moving: the film was looked at near by and in the middle
  ground only.
- **Next weakest:** on the nearest grass, the bottom fifth of the screen, the gusts' ripples draw as thin pale
  ribbons lying across the upright stems, since the scene lays them on the ground and the stems stand up from it.
  At 50 km/h a long blade shows small steps where it crosses several tufts, seen at twice life size.
- If any of these reads wrong on a display, taking `wind:` off the entry puts back the soft veil.
- None of it shows under snow, as at Fort Ord.

## What this place added to shared code

- `docs/weather/bake.py --balance r,g,b`: the photograph's values multiplied by these before anything else is done
  with them. It changes nothing unless given.
- `docs/weather/windmap.py`, a fault mended: on a place with no near tree at all (this one) the step that rings
  each tree had nothing to measure from, and marked 28 texels at the map's top left corner as a tree's edge. They
  are in the sky here, so nothing showed; the bake no longer makes them, and Fort Ord's map still comes out pixel
  for pixel.

## Licence

**Public domain**, a work of the U.S. Fish and Wildlife Service, credited as its pages ask ("Credit: Greg
Kramos/USFWS"). Both pages were read on 2026-12-08 and agree.

- Commons, <https://commons.wikimedia.org/wiki/File:Grassland_in_Flint_Hills,_Kansas_(53662060097).jpg>: "This
  image or recording is the work of a U.S. Fish and Wildlife Service employee, taken or made as part of that
  person's official duties. As a work of the U.S. federal government, the image is in the public domain. For more
  information, see the Fish and Wildlife Service copyright policy." And: "This image, originally posted to Flickr,
  was reviewed on 28 October 2024 by the administrator or reviewer Abzeronow, who confirmed that it was available
  on Flickr under the stated license on that date." Its description: "A rolling hills grassland ecosystem with
  native forbs and grasses. Credit: Greg Kramos/USFWS"; author "U.S. Fish and Wildlife Service Headquarters"; date
  2014-07-01 07:40.
- Flickr, <https://www.flickr.com/photos/usfwshq/53662060097/>: its licence reads "Public domain", linked to
  <https://creativecommons.org/publicdomain/mark/1.0/deed.en>; the page's own data gives
  `"license":"https://creativecommons.org/publicdomain/mark/1.0/"`, and its description is the same, "Credit: Greg
  Kramos/USFWS".

The original: <https://upload.wikimedia.org/wikipedia/commons/b/b3/Grassland_in_Flint_Hills%2C_Kansas_%2853662060097%29.jpg>,
5184 × 3456, 12,483,926 bytes, sRGB, Canon EOS 550D at 18 mm.
SHA-1 `58c983ecabf65db749b6b251f7b938740b6bd744` (as Commons gives it),
SHA-256 `258e596cfa6e2714e1fb6b54a351fa4b6325c121d971a581a0ac9437156d709e`. It is not kept in the repo.
The shipped files: `.heic` SHA-256 `6c1e6c80008028fdb4cf4dba70e1c1f697341000c7bf30baca8cd9fa94758cba`, map
`83d3817c7c2f598690532fc31c57eab792d0df652928a5ca78ba019cff7f1a1a`.

## Cost

Beside Fort Ord in one run, each look three times over, ms a frame at 3024 × 1964 (CPU / GPU), 2026-12-09, a debug
build with other sessions at work beside it:

| look | Fort Ord | Flint Hills |
| --- | --- | --- |
| clear noon | 0.43 / 0.54 | 0.47 / 0.43 |
| partly cloudy, low Sun | 0.53 / 0.76 | 0.52 / 0.61 |
| storm | 0.54 / 1.10 | 0.45 / 1.04 |
| snow | 0.48 / 1.28 | 0.46 / 1.23 |

A little under Fort Ord's on the GPU: the land covers two fifths of the screen where Fort Ord's covers over half.
The scene builds in 0.32 s, as Fort Ord's does.

## Its looks

All 51 of `place-looks.txt` were rendered and looked at (2026-12-09, with the other unfinished looks on, as the list
has them), and `noon-1-clear`, `sunset-1-clear`, `winter-2-partly`, `winter-7-snow` and the skyline of `low-7-snow`
and `low-5-drizzle` at 1:1.

- **Best:** the storm at noon (dark cloud over lit green prairie); dawn with mist lying in the draw under the far
  hills; partly cloudy noon; midwinter, clear (straw prairie under blue) and under snow (white hills, dark shrubs,
  the near grass standing white out of it); and on end, where the shrubs, the milkweed and the flowers stack up the
  frame.
- **Weakest:** clear noon with no cloud is a plain picture, two bands and a blue field. The nights are a dark
  band under the stars with little to see in it, as a moonless prairie is. Snow on the summer's green grass (a
  locked Snow outside winter, or snow with Follow my local seasons off) shows green in the gaps of the near grass.

## What is left

- **Soft at the foot, on the right.** The nearest grass in the right half is blurred in the photograph (stems
  moving in a breeze, and the lens's focus further out): at 1:1 on a 14-inch screen the bottom fifth of the screen
  there is soft, and more so on a 5K or 6K display. The left half is sharp. Only another photograph would mend it.
- **The photograph's own light** is still that of a low Sun from the left: long shadows lie in the draws and on the
  hills' east sides at noon too. The colour is mended; the shadows are not.
- **The shrubs are not trees to the scene:** green all winter, never bare, flat dark shapes under snow at 1:1, and
  still in a wind (the wind map found no trees, there being no tree mask).
- **The far hills are a little soft** at 1:1 (the morning's haze), which reads as distance.
- **Not seen on a display,** and moving only in the wind's 3 s film. Checked in stills from the tests otherwise.
- **Thin snow** (under 5 cm, which only a live report gives) was not rendered.
