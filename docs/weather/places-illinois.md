# Weather's places: Illinois fields, its wind map

The place itself is written up in `docs/weather/places.md` (1. Illinois fields); this is its wind map, added on
2026-12-09, and how the wind looks there. `docs/weather/wind.md` has how the wind works and how a map is baked.

`weather-ground-illinois-wind.png`, 2048 × 898, 831,855 bytes, SHA-256
`88628140ab8fe7a2d384144cf5d5bff1ad419ec111f15f7e3daab88a891ec020`: the place is 1.87 MB in the app with it. Named on the
entry (`wind:`), credited in `weather-credits.tsv` as derived from the photograph (Nyttend, public domain).

```sh
sips -s format png Sources/Atrium/Resources/weather-ground-illinois.heic --out <work>/ground.png
python3 -P docs/weather/windmap.py Sources/Atrium/Resources/weather-ground-illinois-aux.png <work>/ground.png \
  Sources/Atrium/Resources/weather-ground-illinois-wind.png <work>/preview.jpg 0,24,14,47
```

It printed no trees and 35,945 tufts. Baked from main's files of the place (its bake of 2026-12-08, mended along
the photograph's foot and sides) after the merge; the looks below were of the map baked from the files before
that, which differs in where one tuft in a hundred ends and in nothing else.

## The four numbers

- **47: the wind goes by the field's own distances.** The aux map draws the field as if seen from 80 m up, 47
  times as far as it is, so fog and cloud shadows have ground to cross. The wind is not weather of that size: a
  gust is 150 to 300 m long and its waves 20 to 40 m, on a field as on a hill, and a leaf moves by how near it is.
  So the map's own distance (its top half, which only the wind reads) is the aux map's divided by 47: 7.6 m at the
  screen's foot, 18 m half way up the field, 127 m at its far edge. Baked first by the aux map's distances
  (`120,125,85`), the waves stood as a row of pale upright bars in the far strip of the field, under the tree
  line, plain at 30 km/h and plainer on a screen on end: there the aux map's distance runs from 2 km to 6 km in a
  few rows, so the ground looks at the camera as a cliff does. The same bars are there without a map, fainter
  (0.57 of the strength). By its own distances the far strip takes one broad gust at a time and there are no bars.
- **24 and 14: the leaves in tufts out to 124 m,** all of them within 68 m, counted in the field's own distances
  as Fort Ord's 46 and 24 are in its. 24 and not Fort Ord's 46 because what stands on the
  horizon is given 127 m by the same division, and the sheds and the grain bin must not tremble: at 24 nothing on
  the horizon is a tuft.
- **0: no tree moves.** The tree line is about a kilometre off by its trees' height on the screen (taking them
  as 15 m tall), too far to see sprays stir, and the aux map's tree mask holds the farm's sheds with the trees:
  every white texel of them is marked.

## What was seen

On a clear noon in July without the wind, in a calm and at 15, 30 and 50 km/h; at 30 km/h under overcast, in a
storm, in snow, with a low Sun, in October with the seasons on (the crop gone tan), at night and on end; 1:1 crops
of the foot and of the far strip; and a 3 s film at 30 km/h (15 fps), measured and looked at 0.6 s apart.

- **The near leaves tremble.** In the film a pixel of the bottom 300 rows changes by 0.77 grey levels from frame
  to frame (99th percentile 5): each tuft moves by under a pixel on its own. At 1:1 every leaf is whole in every
  frame looked at, nothing torn and nothing ringed.
- **The light crosses the field in broad soft bands:** a 100 px block's light ranges over 4 to 6 grey levels of
  about 100 in the 3 s (most 12.5) and never steps by more than 3 from one frame to the next; the land as a whole
  stays within 2%. Against the same frame without wind the bottom fifth of the screen differs by 6.2 grey levels
  at 30 km/h, where without the map it differed by 3.3.
- **The tree line and the farm do not move:** not one pixel of their rows changed in the film.
- **Under snow** nothing moves and no band shows, as at Fort Ord. In October the tan crop trembles but takes no
  bands: the gust's light is for green leaves only.

## Weakest

- **It is a tremble, not a field of soybeans in a 30 km/h wind,** whose leaves turn over and show their pale
  backs in waves. The bands' paler, greyer light stands for that and reads as it from a distance; at the foot,
  where a leaf is 30 px across, the leaves only shiver.
- **The far third of the field goes pale and a little grey under a gust,** over the haze already there: in a
  still it can read as mist. It comes and goes with the gusts.
- **Two scales in one picture:** cloud shadows and fog cross the field by the aux map's distances, the wind by
  its own. Not seen to clash in the looks above, but a cloud's shadow and a gust were not looked at together
  moving.

## What it added to shared code

- `docs/weather/windmap.py`: a fifth argument, `TREES,TUFTS[0],TUFTS[1][,TIMES]`, for a place whose distances
  are not Fort Ord's, so the script's own numbers stay as Fort Ord's bake needs them. `TIMES` is how many times
  its own a flat place's aux distances are; the map then holds the ground's own, and the three numbers are counted
  in them. Without the argument the bake is as it was: Fort Ord's map still comes out pixel for pixel.
- `docs/weather/wind.md`, step 5 of the recipe: the argument, and the rule for a flat place.

## What is left

- `docs/weather/places.md` still says Illinois has no wind map (in The setting's notes and in What is left).
- Not seen on a display. Moving, only in the film above, at 30 km/h on a clear noon.
- 5K and 6K displays and the other winds' films were not looked at.
- If it reads wrong, taking `wind:` off the entry puts back the gusts' bands alone.
