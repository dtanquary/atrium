# Weather's place: Thunder Basin

A flat-topped butte on the shortgrass prairie in or near Thunder Basin National Grassland, Wyoming, on 29 July 2019:
a cap of rock, a grass slope running down to open ground, a broken row of lower buttes to its left, and a flat far
horizon either side. Built by the recipe in [places.md](places.md), "Adding a place", on 2026-12-09. Place 3 in
`WeatherPlace.all` on its branch (after Fort Ord, Illinois and the Sonoran Desert); a place's number is its place in
that list, so it may move at a merge.

`weather-ground-thunder-basin.heic` 4096 × 1290 (1,103,818 bytes) and its map `weather-ground-thunder-basin-aux.png`
2048 × 645 (262,234 bytes): 1.37 MB together, 26 MB as textures (Fort Ord's 30). No wind map (below).

```sh
python3 -P docs/weather/bake.py "<originals>/thunder-basin/Thunder_Basin_National_Grassland_(48412495662).jpg" thunder-basin \
  --depth <tools>/depth --out Sources/Atrium/Resources --work <work> \
  --crop 600,1470,5300,2950 --top 0.5 --horizon-row 1931 --flat 80 --standing 0.75 --downhill --trees 0 \
  --patch "3010,2745,3080,3020,90 / 1365,2450,1410,2540,60"
```

Run twice, it gave the same map byte for byte and the same photograph pixel for pixel. It prints: on the 14-inch
MacBook the skyline from 0.344 to 0.434 of the height and the horizon at 0.344, 3% of the photograph off the sides;
the skyline's lowest source row in each sixteenth 1932 1932 1931 1929 1929 1928 1930 1800 1690 1680 1672 1920 1916
1909 1906 1906 (level across the left half, so no `--roll`; the four high ones are the butte, and the right is a
nearer rise of ground); log distance over the land at 5/25/50/75/95%: 0.20 0.23 0.31 0.44 0.70 (Fort Ord's 0.06 0.19
0.33 0.63 0.88); open ground's median 0.310 (Fort Ord's 0.448); green 1% of the open ground.

Baked once more after main's bake stopped cutting holes along a photograph's foot and sides, and that is the
photograph shipped: the same map byte for byte, the photograph differing at 13 pixels of the cut's edge at its two
sides, by a few levels. It prints 37 holes in the land, the largest 4 px, all along the butte's top edge: sky between
grass stems, which is right.

`top: 0.5, level: 0.311, brightness: 1.45, mist: (0.78, 0.10), year: .none`

## What each choice was, and why

- **The picture.** The source's description puts it "in and near" the grassland, along the highway between Rapid
  City and Wright, so the entry and the credit say "in or near". It is a telephoto (280 mm): the butte is a few
  kilometres off and fills a third of the frame, which is what makes it a subject and not a bump on a horizon.
- **The crop** is the original's columns 600 to 5300 and rows 1470 to 2950. Right of 5300 are two power poles, a
  road and a sign on the horizon; the left 600 px are more of the same flat. That leaves the butte a little right of
  the middle with the broken buttes to its left. Over row 1470 is only sky. The foot is cut at 2950, above most of a
  fence pole that stood in the foreground.
- **Two patches** (`--patch`): what was left of that fence pole, with a bird on it (x 3033 to 3051, from row 2762
  down), and a small pale post further off (x 1381 to 1394, rows 2463 to 2531), each cloned over from the grass 90
  and 60 px beside it. The first box runs past the crop's foot, or its feathered edge leaves the pole's last rows.
  Two fence wires cross the nearest ground, a pixel thick and the grass's own tone: left in, and at 1:1 they are
  only just found.
- **`top` 0.5** for the horizon at a third of the height (0.344 on the MacBook) with the butte's top at 0.434: land
  under a big sky, the butte standing into it.
- **Flat, from 80 m (`--flat 80 --horizon-row 1931`).** The left half's skyline is the true far horizon, level to
  four rows at 1931. H 80, Illinois's, puts the open ground's middle at log distance 0.31, near Fort Ord's 0.33, so
  haze, fog and rain take the plain as they take Fort Ord. It is not the photographer's height, and the real
  distances are several times the map's.
- **The buttes stand (`--standing 0.75`).** At the recipe's 0.5 only the rock tops of the left buttes stood, as
  comb-edged blobs with the plane's far distances between them; at 0.75 the broken buttes are one mass and the butte
  is whole (0.95 gave the same map). The butte's top reads log distance 0.56, about 2 km.
- **Their slopes run down to the ground (`--downhill`, new in `bake.py`).** Two things were wrong without it, both
  seen in the renders. First, the plane puts the ground at the horizon row at the map's limit, and the horizon row
  crosses the butte's slope: a band of haze and fog lay across the butte at that height. So down each column no
  land is further than the land above it. Second, that alone left the butte at one distance from its top to where
  the plane's own came nearer, then falling fast: in fog, in rain and against a low Sun the corner showed as a
  dome-edged second hill in front of the butte. So from the top of what stands in a column, log distance comes down
  to the ground as a string pulled tight under it would (the lower convex hull), and what that changes is blurred
  sideways (12 px of the map), because each column's string hangs from its own top and the cliff's right end drew a seam down the
  slope. The far plain either side is not touched: only columns with something standing in them (nearer than 0.75
  of the plane's distance) are. Now the butte fades evenly from foot to top in fog.
- **Trees unmarked (`--trees 0`).** There are none. The texture test marked sage and rough grass on the slopes
  (10.8% of the land), which snow would have drawn as dark crowns.
- **`brightness` 1.45**, as measured. 1.25 was rendered beside it at clear and partly cloudy noon and at night: both
  sit under the noon sky, 1.45 reads as grass in sunlight and 1.25 a little dull, and the night is the same.
- **`mist` (0.78, 0.10).** Fort Ord's own (0.42, 0.09) would lie across the butte's slope and the ground in front of
  it. At 0.78 it lies on the far flat, 3 to 6 km out in the map, behind the buttes, which stand dark out of it at
  dawn. (0.75, 0.12) was rendered beside it, on the map as it was before the string, and climbed the butte's slope.
- **`year: .none`.** The bake measures 1% green in the open ground, too little to regrade. A trial with `.grass`
  drew nearly the same picture on all seven dates. So this prairie does not green in spring, which a real one does.
- **Snow lies as the default has it** (`snowEven` 0). At 0.6 the butte's rock and slope washed into one flat grey;
  at 0 the rock's ledges and the tussocks hold their shape under it.
- **No wind map.** It is a telephoto of ground a long way off: the nearest grass in the map is at 48 to 52 of 255,
  beyond both of `windmap.py`'s grass limits (46 and 24), and there are no trees. Nothing in it is near enough to
  be seen moving, so the 1.5 MB would buy nothing. The gusts' bands still cross the ground.

## The looks

All 51 of `place-looks.txt` rendered at these numbers and looked at one by one, with 1:1 cuts of the skyline and the
foot at clear noon, the far horizon at dusk, the butte in fog and against a low Sun, the dawn's mist, snow by day and
by night, and the tall and 21:9 shapes.

- **Best:** dusk, sunset and the crescent Moon at dusk (the butte and the flat horizon a clean dark edge on the
  glow, no fringe); the low Sun and dawn (the Sun beside the butte, the far flat in pale haze, mist behind the
  broken buttes); the low Sun under overcast and in drizzle, with the bright slot on a dead-flat horizon; fog and
  rain, which take the far plain, thin the butte evenly toward its top and leave the near grass; snow by day, the
  rock's ledges showing through it.
- **Weakest:** snow at night (`night-7`, `moon-7`): the far plain between the horizon and the broken buttes takes
  the haze's tone and is a shade lighter and browner than the sky over it. It is faint, dark on dark. The seven
  dates of Follow my local seasons are one picture. Clear noon is plain: a butte under an empty sky is a quiet
  picture until a cloud or a low Sun arrives.

## Licence

Public domain, read at both pages on 2026-12-08 before anything was fetched or baked.

- Commons, <https://commons.wikimedia.org/wiki/File:Thunder_Basin_National_Grassland_(48412495662).jpg>
  (`{{PD-USGov-USDA}}`): "This image or file is a work of a United States Department of Agriculture employee, taken
  or made as part of that person's official duties. As a work of the U.S. federal government, the image is in the
  public domain." and "This image was originally posted to Flickr by USDAgov at
  https://flickr.com/photos/41284017@N08/48412495662 (archive). It was reviewed on 5 August 2019 by FlickreviewR 2
  and was confirmed to be licensed under the terms of the Public Domain Mark." Its description: "Grass land and
  roadways in and near U.S. Department of Agriculture (USDA) Thunder Basin National Grassland, along Highway 16 and
  450, between Rapid City, South Dakota, an Wright, Wyoming, on July 29, 2019 … USDA Photo by Lance Cheung."
- Flickr, <https://www.flickr.com/photos/usdagov/48412495662/> (U.S. Department of Agriculture, title
  20190729-OSEC-LSC-0049): the licence link reads "Public domain", titled "Public Domain Work", to
  `https://creativecommons.org/publicdomain/mark/1.0/deed.en`. "Taken on July 29, 2019", "Uploaded on July 30,
  2019"; its description ends "USDA Photo by Lance Cheung."

The two agree. The original, fetched once from
<https://upload.wikimedia.org/wikipedia/commons/f/f9/Thunder_Basin_National_Grassland_%2848412495662%29.jpg>:
6000 × 4000, 8,740,022 bytes, SHA-1 `47db861a79e84862b4dce710e72206ac2917d1a6` (the one in places.md),
SHA-256 `7feff64122599482950d3194968f4479c968bc06e5752223b072b8a06dcbf764`.

The shipped files' SHA-256: the photograph `f1fc962576a467e62bac51aca12d337ec3d28fd312ccbba0afbc6760e0c108f9`,
the map `844bf51cbf08c5ea8967006234cc6f48f8615a61827a0950f2a63deeee8daed8`.

## Cost

Four looks on Fort Ord and on this place in one list, three times over (a debug build at 3024 × 1964, other sessions
at work on the Mac; the median, ms a frame as CPU / GPU), 2026-12-09:

| | Fort Ord | Thunder Basin |
|---|---|---|
| Clear noon | 0.39 / 0.54 | 0.39 / 0.48 |
| Partly cloudy, low Sun | 0.54 / 0.75 | 0.51 / 0.66 |
| Thunderstorm | 0.45 / 1.11 | 0.46 / 1.06 |
| Snow | 0.41 / 1.29 | 0.45 / 1.25 |

A little under Fort Ord on the GPU in each: the land's sprite covers 0.5 of the screen's height against Fort Ord's
0.56. On the larger shapes, once each: 16:9 at 3840 × 2160 partly cloudy 0.98 and snow 1.78 ms, 21:9 at 5120 × 2160
partly cloudy 1.44 ms, on end at 2160 × 3840 rain 1.55 ms (Fort Ord not measured at those). The scene builds in 227
to 357 ms on it over the 63 looks (Fort Ord 282 to 432 ms over twelve), apart from the run's first two at 2.6 and
4.1 s, and draws its first frame in 6 to 23 ms. Not measured in a release build or in the app.

## What is left

- Night snow's far plain a shade lighter than the sky, as above: the haze's colour is the ground shader's, not a
  number of this place's.
- It does not green in spring. A map of where the grass is (the open ground less the rock) with a regrade that
  works on tan grass would do it; `year: .grass` as it stands does nothing here.
- On a screen stood on end the photograph's middle third fills the width, 1.6 times its size: the butte's left
  shoulder and the plain, whole as a picture but soft at 1:1. On 21:9 the horizon is at 0.27 of the height and a
  third of the photograph, the nearest ground, is under the screen's foot; the butte and both flats are all there.
- Nothing sways (no wind map).
- The map's distances are a plane's with the buttes set on it by a depth model and a string: right enough for haze,
  fog and mist to lie well in every look rendered, not a survey. The butte's top at 2 km and its foot at 0.7 km is
  more depth than a real butte has.
- Two faint fence wires in the nearest ground.
