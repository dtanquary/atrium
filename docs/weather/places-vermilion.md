# Weather's places: Vermilion Cliffs

One of Weather's places (`docs/weather/places.md` has how places work and the recipe this one followed). Hidden with
the rest of the Place menu behind the unfinished switch; its number in the menu is its place in `WeatherPlace.all`
(2 when it was built, after Fort Ord and Illinois).

Vermilion Cliffs National Monument, Arizona, on 27 February 2010: a dry wash between red rock walls, to a far wall
about 4 km off with the last snow on its rim, under a little under half the screen of sky. Bare rock and desert scrub:
nothing in it follows the seasons and nothing in it moves. `weather-ground-vermilion.heic` 4096 × 1808 (1,318,981
bytes) and its map `weather-ground-vermilion-aux.png` 2048 × 904 (469,463 bytes): 1.79 MB together, 30 MB as
textures (Fort Ord's 30).

```sh
python3 -P docs/weather/bake.py "<originals>/vermilion/Vermillion_Cliffs_NM_(9404327277).jpg" vermilion \
  --depth <tools>/depth --out Sources/Atrium/Resources --work <work> \
  --crop 0,250,5343,2609 --top 0.68 --near 0.003 --far 4 --trees 0 --band 10 --fill 400 \
  --holes "0.2,2196,1044,2221,1061 / 0.2,2228,1047,2242,1053 / 0.12,4603,846,4613,853 / 0.12,4573,862,4581,869 / 0.12,77,376,86,384" \
  --solid "2800,1076,2814,1082"
```

`top: 0.68, level: 0.412, brightness: 1.46, mist: nil, year: .none, snowBare: 0.32`

What the bake printed: on a 14-inch screen the land reaches 0.680 of the height, its skyline from 0.413 (the notch
in the far wall) to 0.646 (the left wall), with nothing of the photograph under the screen's foot or off its sides;
on 16:9 13% of it is under the foot, on 21:9 35%, and on end 63% is off the sides. Log distance over the land at
5/25/50/75/95%: 0.05 0.20 0.31 0.38 0.65 (Fort Ord's 0.06 0.19 0.33 0.63 0.88). Open ground's median brightness 0.306
(Fort Ord's 0.448). No trees, no water, no green to measure.

## Each choice

- **The crop** is the full width, from 117 px of sky above the left wall's top (row 367) down to row 2609. The
  mock-up kept the photograph to row 2560 at `top` 0.70 and lost its bottom quarter under the screen. This crop's
  shape (2.265 to 1) is the land's share of a 14-inch screen at `top` 0.68, so the whole of it shows there: the
  photograph's foot, with its pale stones and dry grass, is the screen's foot. What the crop leaves out is the
  photograph's nearest 950 rows, a slab of rock at the camera's feet.
- **`top` 0.68.** The left wall then stands to 0.65 of the height and the far wall's notch is at 0.41: a canyon
  seen from inside it, with the sky above the notch for the Sun, the Moon and the weather. Lower, the walls lose
  their height; higher, the sky is a strip.
- **Level** is the default, just under the lowest skyline: in hills there is no flat horizon to find.
- **Distances.** `--near 0.003` (the crop's foot is a few metres from a 17 mm lens at eye height) and `--far 4`:
  the far wall is 3 to 4.4 km off, estimated from its height in the frame. At 3 km the far wall's log distance was 0.60; at 4 it is 0.65, over the recipe's 0.6, so fog and haze take
  the far wall first.
- **The cut.** The sky is cloud over blue and the far rim carries snow the colour of the cloud behind it. The
  default 14 px band cut the snow patches out as sky; 6 px left pale slivers of the old sky in the rim's notches
  (the model's coarse edge is up to 8 px out); 10 px with `--fill 400` (below) holds both. Five boxes of `--holes`
  take out wisps of blue sky that the matte read as land where cloud meets blue, and one `--solid` box closes a
  notch at a knob on the right wall. After it the cut has no hole anywhere, and its skyline was looked at along its
  whole length over a dark sky.
- **No trees** (`--trees 0`): the only plants are knee-high scrub and dry grass, which the mask would mark as
  crowns and snow would then cap.
- **Brightness** 1.46 is the bake's own measure (Fort Ord's open-ground median over this place's). At clear noon
  the palest boulders are bright but hold their detail, and at night nothing glows.
- **No mist.** Tried at the far wall's foot (`(0.52, 0.07)`): at dawn it lay as a bright ribbon along the two near
  walls' edges, where their distance happens to pass through the band, and read as smoke. The distances here step
  from wall to wall, so there is no flat floor for mist to lie on, and a dry desert wash is the last place for it.
  Fog and haze still thicken with distance as everywhere.
- **Snow leaves the dark rock bare** (`snowBare` 0.32, new with this place). Deep snow whitens all open ground
  whatever its brightness, which is right for grass hills and made this canyon a white plaster model of itself. On
  rock the dark places are the steep faces and overhangs, where snow does not lie: with the line held at 0.32 (about
  the darkest quarter of the land, as the shader measures it) the walls keep their red faces, their ledges
  and talus go white, and the wash is a snowfield with dark scrub and stones showing through. Thin snow is as
  everywhere: the number only says where deep snow stops.
- **No year** (`.none`): no grass to turn. The dry tufts stay as photographed in every season.
- **No wind map.** Nothing here is near and leafy enough to move: the scrub is a few pixels high and the dry grass
  at the foot is sparse. The wind's gusts, which only cross grass-coloured ground, have nothing to cross either.

## What this place added to shared code

- `docs/weather/bake.py --fill N`: every patch of cut sky up to N px that the land encloses, not joined to the sky at
  the top edge, is made land again (the larger holes first, then the dimples their soft rims leave). It changes
  nothing unless given.
- It also mends a fault in the bake that any place baked without `--flat` has: the cut's "surely land" is found by
  eroding the land mask, which eats in from the picture's foot and sides too, so the land within half a band of
  those edges is matted by colour and every pale stone there is cut out as sky. This photograph had about 170 such
  holes of 1 to 20 px along its foot, which on a 14-inch screen is the screen's bottom edge. `--fill` closes them
  since they are not joined to the sky. Fort Ord's and Illinois's files have none (a flat place's foot is all land
  by rule). The root fix would be `border_value=1` on that erosion; left alone here because it would change what
  the other places bake to.
- `WeatherPlace.snowBare` (default 0, Fort Ord's) and its line in `changes`: the deep-snow term of the ground
  shader's `thr` is scaled so that it ends at this brightness. Its test is `WeatherPlacesVermilionTests.swift`.

## Licence

**CC BY 2.0**, credited as it asks: the author, the licence and its link, and that the photograph was cropped and
its sky cut out (`weather-credits.tsv`; Settings links the licence's name to its deed and the subject to the Commons
page). Both pages were read on 2026-12-08 and agree.

- Commons, <https://commons.wikimedia.org/wiki/File:Vermillion_Cliffs_NM_(9404327277).jpg>: "This file is licensed
  under the Creative Commons Attribution 2.0 Generic license. ... attribution – You must give appropriate credit,
  provide a link to the license, and indicate if changes were made. You may do so in any reasonable manner, but not
  in any way that suggests the licensor endorses you or your use." And: "This image was originally posted to Flickr
  by mypubliclands at https://flickr.com/photos/91981596@N06/9404327277. It was reviewed on 5 August 2015 by
  FlickreviewR and was confirmed to be licensed under the terms of the cc-by-2.0." The page also carries the Bureau
  of Land Management's public-domain tag: "This image is a work of a Bureau of Land Management* employee, taken or
  made as part of that person's official duties. As a work of the U.S. federal government, the image is in the
  public domain in the United States." Its description ends "Photo: Bob Wick, BLM California"; author "Bureau of
  Land Management"; date 2010-02-27 12:55.
- Flickr, <https://www.flickr.com/photos/mypubliclands/9404327277/>: "Some rights reserved", linked to
  <https://creativecommons.org/licenses/by/2.0/deed.en>; the page's own data gives
  `"license":"https://creativecommons.org/licenses/by/2.0/"`, and its description "Photo: Bob Wick, BLM California".

Either licence allows this use; it is credited by the stricter, CC BY 2.0.

The original: <https://upload.wikimedia.org/wikipedia/commons/c/c3/Vermillion_Cliffs_NM_%289404327277%29.jpg>,
5343 × 3562, 8,440,017 bytes, Adobe RGB (1998), Canon EOS 5D Mark II at 17 mm.
SHA-1 `76c262066dff0a2a7d6b932c635d03408033759e` (as Commons gives it),
SHA-256 `248e21636e0d37fc9730b5cb15428ffd60f44d1010ed7187e3c236963f04e2e2`. It is not kept in the repo.
The shipped files: `.heic` SHA-256 `20f4251958bf09b049fcf54237e2d4a2b8422f56616f7d841d42249c2c2e06bf`, map
`d1189de21f2fa33de23122b52fcbcc45ab010360ad744a09f57f6fb3bdee4a01`.

## Cost

Beside Fort Ord in one run, each look three times over, ms a frame at 3024 × 1964 (CPU / GPU), 2026-12-09, a debug
build with other sessions at work beside it:

| look | Fort Ord | Vermilion Cliffs |
| --- | --- | --- |
| clear noon | 0.43 / 0.55 | 0.46 / 0.53 |
| partly cloudy, low Sun | 0.54 / 0.76 | 0.52 / 0.76 |
| storm | 0.49 / 1.09 | 0.52 / 1.14 |
| snow | 0.45 / 1.47 | 0.45 / 1.34 |

The same within the run's noise: the photograph is Fort Ord's size as a texture and the shader has one number
changed. The scene builds in 0.32 s, as Fort Ord's does.

## Its looks

All 51 of `place-looks.txt` were rendered and looked at (2026-12-09, with the other unfinished looks on, as the list
has them), and `noon-1-clear`, `sunset-1-clear` and `noon-7-snow` at 1:1.

- **Best:** clear and partly cloudy noon (red walls under a deep blue sky, sharp at 1:1 to the far wall's bedding);
  snow by day (red faces, white ledges, the far wall gone pale into the snowfall); sunset and dusk (the walls as
  dark red silhouettes round the glow in the notch); and on end, where the far wall and the big boulder fill the
  frame.
- **Weakest:** a low Sun in front (`low-1-clear`, `live-dawn`): the whole canyon is backlit to one grey-brown mass
  and the red is gone, which is true to a canyon looking into the Sun but is its dullest hour. Snow at night is
  dim, as at every place. Under a low overcast the sky's bright slot at the horizon shows as a short white sliver
  in the far wall's notch.

## What is left

- **The photograph's own light.** It was taken under thin cloud: shadows are soft, and the left wall's upper cliff
  is in shade in every look, clear noon included. Only another photograph would change that.
- **Snow by brightness, not by slope.** A dark stone lying flat stays bare and a pale vertical face goes white: the
  far wall, which is pale, is white all the way down under deep snow. A slope from the distance map would say which
  is which.
- **Not seen moving or on a display.** Checked in stills from the tests only: cloud shadows crossing the walls, rain
  and snow against them, and the 5K and 6K sizes (which draw the 4096 px photograph larger than it is) were not
  looked at.
- **Thin snow** (under 5 cm, which only a live report gives) was not rendered here.
- A one-pixel dark fringe along the left wall's top edge and down one cliff edge near source (1473, 915 to 945) is in
  the cut; it is dark against every sky and was not seen in a render at 1:1.
