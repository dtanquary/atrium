# Pixel City, seasons and pixel size: mock-ups of 2026-11-28

The mock-up agent's report, as it sent it (it arrived after the review's page had gone to Dave). Every tile is an engine render from branch `mock-seasons` (PixelCity.swift only, three commits, behind the keys `city.trial.day`, `.trees`, `.pixel` and `.fit`). With no key set its renders match main's in all six cities except what moves at random (traffic, walkers, pigeons, a boat, aircraft).

## Seasons (noon; the day sets the season only, the light stays 28 November's)
- sheet1-waterfront-year.png: does the Waterfront's year show? A that morning, B spring, C summer, D autumn, E winter, F autumn with street trees; a zoomed crop under each. No: its only park was six trees at the right edge, so the year changes very little of the picture. F.
- sheet1b-waterfront-street-trees.png: A that morning, B to E street trees through the year, F 16 December at dusk with lights in them. With 16 trees along the far pavement the year reads across the whole street, and December lights in the bare ones carry winter nights. Build these.
- sheet2-foothills-year.png: A that morning, B spring, C summer, D autumn, E winter, F that day's date with seasons on. The strongest: snow line, grass, crops, stands on the forested ridge, and broadleaves among the pines. The last two are new: its trees were all conifers.
- sheet3-other-cities.png and sheet3b-other-cities-spring-winter.png: that morning beside autumn, then spring and winter. The Airport shows a little (grass, tree line). Hillside Town barely: its scrub is mostly hidden, so one cypress in three was made a broadleaf. The Overlook doesn't (roof gardens are 6 by 3 pixels): leave it out. The Long Bridge has nothing that grows.

**A build needs:** the season read at each repaint from `Phenology` (whole days, latitude to the degree, as `PixelRailway.season`); `drawParks`, `drawMountains`, `drawPlain`, `drawHill`, `drawHouse` and `drawAirfield` taking it; the crop years, now private to `RailSeason.crop` (two were copied); Settings rows Preview a day of the year and Day, as Pixel Railway's. Cost: nothing a frame; the repaint stayed 2.6 to 3.2 ms.

## Pixel sizes (16:00)
- sheet4-pixel-sizes.png and sheet4b-pixel-sizes-street.png: one part of the screen at real size: A 4 points (as it is), B 5, C 3, D 2.
- sheet5-cities-fine.png and sheet5b-cities-fine.png: each city as it is beside Fine (3), fixes in. sheet5c-fine-breaks.png: before and after the fixes.
- sheet6-cities-chunky.png, sheet6b-cities-chunky.png and sheet6c-chunky-breaks.png: the same for Chunky (5).

**What breaks, and what the fixed tiles change**
- Waterfront, 3 and 5: nothing breaks. Widths (12 to 30) and the 26-row street are fixed, so Fine has more towers and a smaller street.
- Foothills, 3: holds; `drawPlain`'s 34 fields and 70 houses thin out, so they were scaled by area. At 5: its pines (`bank` up to 17 plus `height` 13 to 24) reach the highway at `ground - 17`; the height was capped at `ground - 21 - bank`.
- Long Bridge, 3 and 5: holds; towers and deck (`ground + 14`) are thinner or thicker.
- Hillside Town, 3: `layOutHillside`'s 13 terraces of 10 rows stop under a bald hilltop, since the hill is `0.5 × h`. At 5: the church sinks among the houses. The fix for both: terraces by the hill's height (17 and 10).
- Overlook, 3: `layOutOverlook`'s five bands (at 0.5, 0.44, 0.34, 0.2 and 0.055 of `h`, buildings 5 to 56 wide) leave bare street between them; a band was added between each pair, nine in all, and `redraw`'s 420 lamps scaled. At 5: holds.
- Airport, 3: not fixed. `layOutAirport`'s airfield is 25 rows (`ground = waterRows + 25`) and aircraft are 42 pixels, so it becomes a thin strip; it needs a deeper field. At 5: stands at 36, 52 and 68% are 48 pixels apart and a wide-body is 60; they were held 54 apart.
- Every city, both sizes: cloud sizes in `layOut`, the Sun's disc and 90 by 40 glow in `redraw`, `drawMoon`'s radius of 8 and `hill` are in pixels; scaled.

**Cost a frame** (CPU; GPU was 0.13 to 0.60 ms at every size, noise from other sessions): 0.38 to 0.57 ms at 5 points, 0.37 to 0.51 at 4, 0.39 to 0.49 at 3, 0.38 to 0.54 at 2. The 30 s repaint: 2.0 to 2.5 ms, 2.9 to 3.5, 4.7 to 6.0, 10.3 to 12.3.

**Offer Chunky, Standard and Fine, not 2 points:** there the towers turn to needles and the repaint is 11 ms. Set the sizes as rows of screen (about 196, 246 and 328), not points: a 16-inch MacBook Pro's standard is already 5.

## Risks
- Trees are bare for five months, 20 November to 17 April at 40° N.
- Hillside's scrub follows Illinois grass, the reverse of a Mediterranean year.
- A size change needs a new scene, as a change of city does.
- Not checked: speeds and counts (cars, aircraft, walkers, lamps) are per art pixel and weren't scaled; nothing was watched moving, or at night, at other sizes; only the 982-point screen.

## Tried and dropped
Leaves falling pixel by pixel (dither); half-blossomed crowns (checkerboard); white blossom shaded grey (boulders); small round trees over the pines (lollipops).
