# Weather's place: Sonoran Desert

Saguaros and creosote scrub in Sonoran Desert National Monument, Arizona, on a cloudy morning, 17 January 2010, to a
range of blue mountains: one saguaro stands half the sky high, a dozen more across the middle ground. Built by the
recipe in [places.md](places.md), "Adding a place", on 2026-12-09. Place 2 in `WeatherPlace.all` on its branch (after
Fort Ord and Illinois); a place's number is its place in that list, so it may move at a merge.

`weather-ground-sonoran.heic` 4096 × 1896 (827,774 bytes) and its map `weather-ground-sonoran-aux.png` 2048 × 948
(474,091 bytes): 1.30 MB together, 39 MB as textures (Fort Ord's 30). No wind map (below).

```sh
python3 -P docs/weather/bake.py "<originals>/sonoran/Sonoran_Desert_National_Monument_(26606896862).jpg" sonoran \
  --depth <tools>/depth --out Sources/Atrium/Resources --work <work> \
  --crop 0,300,5616,2900 --top 0.78 --trees 0 --sky-bright 0.6 \
  --holes "0.2,3780,400,4060,700 / 0.2,3780,700,4060,1000 / 0.2,3780,1000,4060,1330" \
  --backdrop 0.16,0.65
```

Run twice, it gave the same map byte for byte and the same photograph pixel for pixel. It prints: the backdrop 13.4%
of the land; on the 14-inch MacBook the skyline from 0.363 to 0.744 of the height and the horizon at 0.347, 9% of the
photograph off the sides; log distance over the land at 5/25/50/75/95%: 0.02 0.11 0.25 0.43 1.00 (Fort Ord's 0.06 0.19
0.33 0.63 0.88); open ground's median 0.265 (Fort Ord's 0.448).

Baked a second time on 2026-12-09, after main's bake stopped cutting holes along a photograph's foot and sides, and
that is the photograph shipped: the map is the same byte for byte, and the photograph differs at about a hundred
pixels, a dozen specks of sky that the first bake had cut into pale gravel in its last seven rows, now solid. It
prints 5 holes left in the land, the largest 41 px at 395,1678 of the source: sky between twigs on the skyline,
which is right.

`top: 0.78, level: 0.555, brightness: 1.69, mist: nil, year: .none`

## What each choice was, and why

- **The crop** is the original's rows 300 to 2900, all its width. Over row 300 is only sky. Under row 2900 is the
  nearest ground, gravel and a prickly pear out of the lens's focus, which would have been the softest fifth of the
  screen.
- **`top` 0.78.** The tall saguaro stands from the middle ground to near the photograph's top, so the land's sprite
  reaches 0.78 of the screen's height for the horizon to sit at a third (0.347 on the MacBook). Most of that sprite
  is cut-out sky, which the shader still runs over: see the cost.
- **The cut.** The model reads the far mountains as sky and cut them away with it. The photograph's sky is nowhere
  darker than 0.67 and the mountains nowhere brighter than 0.55, so `--sky-bright 0.6` holds them. A sliver of the
  old pale sky was left down the tall saguaro's right side, where the model's edge runs wide of it: three `--holes`
  boxes down its length key it out by the sky's colour there.
- **The mountains, and the saguaros standing against them (`--backdrop`, new in `bake.py`).** The model blurs each
  saguaro's distance into the mountains behind it: its near region was some 17 px of the photograph wider than the
  saguaro on one side and short of it on the other, and the thin ones were hardly in the map. In haze, fog and
  against a low Sun that drew a blue halo down the side of every saguaro that crosses the range. A wider snap of the
  model's distances to the photograph's edges (the guided filter's radius at 16 and 32 px for its 6) made the halo
  wider and softer, not smaller. So the option keys the range by its own colour instead: land within 0.16 of the
  colour just under the far skyline (0.33 0.49 0.66 here), and joined to it, is as far as the map goes (`--far`, 10
  km), whatever stands against it takes the nearest distance within 4 px of the map (its own middle's), is never
  further than what it stands on (a thin saguaro the model missed), and a pixel that is part mountain is that part
  far. The halo is gone at 1:1 in every look.
- **The mountains' own values, 0.65 of the photograph's** (the option's second number). The range is pale with the
  photograph's own morning haze, and `brightness` 1.69 over that made it near-white cyan, lighter than a grey sky.
  At 0.65 it is back near the values it was photographed at (1.69 × 0.65 = 1.1), and the scene's own haze does the
  rest. 0.8 and 0.5 were rendered beside it: at the map's limit the haze decides most of the tone, so the three
  differ by a few levels, and only under an overcast sky is it seen (0.5 a little darker than the cloud, 0.65 level
  with it, 0.8 lighter).
- **`brightness` 1.69**, as measured: the photograph was taken under cloud soon after sunrise and its ground is
  dark (the open ground's median 0.265 against Fort Ord's 0.448). At 1.69 the land sits under the noon sky as Fort
  Ord's does, and is darker than the sky at night; 1.40 was rendered beside it and was dim under a clear noon.
- **`year: .none`.** The bake found no green to measure in the open ground (0%): desert scrub and saguaros look the
  same all year, and the seven dates of Follow my local seasons draw the same picture.
- **Trees unmarked (`--trees 0`).** The texture test finds only edges of saguaros and patches of scrub. At
  `--trees 1` they are speckles (4.9% of the land); at `--trees 3` the saguaros are marked, ragged, with a quarter
  of the scrub (24.8%), and snow then drew dark blots with painted edges over the ground and a mottled half-white
  tall saguaro. Unmarked, snow lies on all of it as frost: saguaros pale ribbed columns, the scrub white, which
  reads as snow fallen on this desert.
- **`mist: nil`.** Desert air: no ground fog lies on it at dawn.
- **No wind map.** Baked to look (`windmap.py`, not kept): with no trees marked it finds none, cuts everything near
  into 19,641 tufts of grass, the two nearest saguaros among them, which would then ripple like grass in a gust, and
  is 1.93 MB against the photograph's 1.30. What does move in a desert wind, creosote and ocotillo tips, is the
  bottom fifth of the picture. Without a map the gusts' bands still cross the ground and nothing sways.

## The looks

All 51 of `place-looks.txt` rendered at these numbers and looked at one by one, with 1:1 cuts of the skyline at clear
noon, a low Sun, sunset, dusk and in fog, of the foreground at noon and of snow.

- **Best:** dusk, sunset and the crescent Moon at dusk (the range and every saguaro a clean dark edge against the
  glow, no fringe), dawn and the low Sun (the range pale gold in layers behind dark saguaros), clear and partly
  cloudy noon, the thunderstorm, and fog, which takes the mountains, thins the middle ground and leaves the near
  scrub, with no seam.
- **Weakest:** drizzle (noon and low Sun) and night under snow or drizzle. The mountains go to the haze's tone, which
  the scene takes from the sky just over the horizon (or the cloud deck's grey), and they stand above that into
  darker sky: a pale shape lighter than the sky over it, brownish under snow at night. Fort Ord's far ridges get the
  same tone but are too low for it to show. Mending it is the ground shader's to do (the haze's colour by the
  height the land stands at), not a number of this place's.

## Licence

Public domain, read at both pages on 2026-12-08 before anything was fetched or baked.

- Commons, <https://commons.wikimedia.org/wiki/File:Sonoran_Desert_National_Monument_(26606896862).jpg>
  (`{{PD-USGov-BLM}}`): "This image is a work of a Bureau of Land Management* employee, taken or made as part of
  that person's official duties. As a work of the U.S. federal government, the image is in the public domain in the
  United States." and "This image was originally posted to Flickr by BLMArizona at
  https://flickr.com/photos/141771506@N07/26606896862. It was reviewed on 8 January 2022 by FlickreviewR 2 and was
  confirmed to be licensed under the terms of the Public Domain Mark." Its description ends "Photo by Bob Wick,
  BLM."; date 17 January 2010, 07:33.
- Flickr, <https://www.flickr.com/photos/blmaz/26606896862/> (Bureau of Land Management (BLM) Arizona): the licence
  link reads "Public domain", titled "Public Domain Work", to
  `https://creativecommons.org/publicdomain/mark/1.0/deed.en`, and the page's data gives this photograph
  `"license":"https://creativecommons.org/publicdomain/mark/1.0/"`. "Taken on January 17, 2010", "Uploaded on April
  28, 2016"; its description ends "Photo by Bob Wick, BLM."

The two agree. The original, fetched once from
<https://upload.wikimedia.org/wikipedia/commons/d/df/Sonoran_Desert_National_Monument_%2826606896862%29.jpg>:
5616 × 3744, 6,399,069 bytes, SHA-1 `d02b1d9ea6443533de59b4a77567cf0c3ec37176` (the one in places.md),
SHA-256 `fd9b79cf977c6dfb29d3ed55c90d5a49a869373f83210969afc17e288c2302ca`.

The shipped files' SHA-256: the photograph `4f643ae5c3d0fcc565016c7087fc4e7a075d707cc3efec202e560f02ff95e9ac`,
the map `77e1c15893b37c862356c4732024dc12413b2e177fcca5db94763ed2d82444c5`.

## Cost

Four looks on Fort Ord and on this place in one list, three times over (a debug build at 3024 × 1964, other sessions
at work on the Mac; the median, ms a frame as CPU / GPU), 2026-12-09:

| | Fort Ord | Sonoran Desert |
|---|---|---|
| Clear noon | 0.44 / 0.55 | 0.41 / 0.61 |
| Partly cloudy, low Sun | 0.50 / 0.73 | 0.51 / 0.85 |
| Thunderstorm | 0.43 / 1.08 | 0.45 / 1.20 |
| Snow | 0.44 / 1.31 | 0.48 / 1.38 |

The GPU's 0.06 to 0.12 ms more (5 to 16%) was the same in each of the three: the land's sprite covers 0.78 of the
screen's height against Fort Ord's 0.56, and the ground shader runs over its cut-out sky too. On the larger shapes,
once each: 16:9 at 3840 × 2160 partly cloudy 1.21 and snow 1.96 ms, 21:9 at 5120 × 2160 partly cloudy 1.81 ms (Fort
Ord not measured at those). The scene builds in 283 to 427 ms on it (Fort Ord 296 to 330 ms, apart from two slow
builds among its twelve, the run's first at 2.7 s and one of 4.3 s) and draws its first frame in 7 to 14 ms. Not
measured in a release build or in the app.

## What is left

- The mountains lighter than the sky in drizzle and on a clouded night, as above.
- On a screen stood on end the photograph's middle third fills the width, 1.6 times its size: the mountains are a
  large flat pale shape under a partly cloudy noon, the saguaros' edges against them show the map's 2 px steps as a
  thin blue fringe at 1:1, and at sunset the mountains' flat tone shows the haze colour's 8-bit steps as faint
  upright bands. Not seen on the MacBook's shape or at 16:9.
- On 21:9 the horizon is at 0.17 of the height and 29% of the photograph is under the screen's foot, the tall
  saguaro's base with it: a strip of desert under a great deal of sky.
- Snow frosts the saguaros pale instead of leaving them dark with caps. A mask drawn by hand over the dozen large
  ones would do it; the texture test cannot.
- The nearest creosote, the lowest tenth of the screen, is a little soft at 1:1: the original's focus is on the
  saguaros.
- Nothing sways in the wind.
