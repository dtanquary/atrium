# Pixel City: pixel size

A setting of [Pixel City](../pixel-city.md): how big its art pixels are. **Standard** is the city as it has always been, about 240 rows of art pixels to the screen's height. **Fine** is three quarters of that pixel, a third more rows on the same screen: a wider city seen from farther off, under the same sky.

Dave ticked "finer pixels" among the four looks to mock up in the review of 2026-11-28. The mock-ups (5, 4, 3 and 2 points a pixel, and every city at 3 and at 5) went to him the same day, and that evening he chose: "pixel size: add your suggestions", and, asked whether Chunky should be offered too, "Standard and Fine only". It was built the same night on branch `city-pixels`, hidden as unfinished.

- **Source:** `Sources/Atrium/PixelCity.swift`, the section `// MARK: - Pixel size` (the rule, `fit`, and the helpers the layout calls) and the places the canvas's size reaches, each a line or two (listed under How it works).
- **Tests:** `Tests/AtriumTests/PixelCityPixelsTests.swift`.
- **Pictures of it:** the mock-ups, `mockups-2026-11-28/seasons/sheet4-pixel-sizes.png` to `sheet6c-chunky-breaks.png`, with their report beside them. Nothing published yet.
- **Where it stands (2026-11-28):** built and tested, hidden: `city.pixels` is in `PixelCity.unfinished`, so it reads 0 and Settings doesn't list it unless the `unfinished` default is set. Dave has not seen it on his desktop.

## Dave's decisions (2026-11-28)
From `docs/pixel-city.md`, His choice from the mock-ups:

- **Pixel size:** "add your suggestions". Asked whether Chunky should be offered too, he picked "Standard and Fine only".
- **Pixel Spaceport stays as it is:** none of this was asked for it, so its picture must not move.

The suggestion he took (Mock-ups, round 1): offer Standard and Fine, a wider, more distant city; not 2 points, where it stops reading as pixel art and the repaint was 11 ms; the sizes set as rows of screen and not as points, since a 16-inch MacBook Pro's standard is already 5 points. Chunky (5 points where Standard is 4) is not built, and nothing of what it broke (Foothills' pines over the highway, the Airport's stands too close for a wide-body) was touched.

## How it works
- **The rule** (`PixelCity.artPixel(height:fine:scale:)`). Standard is the old line, untouched: `max(2, round(height / 240))` points to an art pixel, a whole number of points. Fine is three quarters of Standard's pixel, to the nearest whole pixel of the display it is on (so every art pixel is the same number of device pixels across, and a sprite never lands between two), the finer of two that are as near, and never under 2 points:

  | Screen (points) | Standard | Fine | Fine's canvas |
  |---|---|---|---|
  | 1512 × 982, 14-inch MacBook Pro | 4 pt, 378 × 246 | 3 pt | 504 × 328 |
  | 1728 × 1117, 16-inch MacBook Pro | 5 pt, 346 × 224 | 3.5 pt (7 device pixels) | 494 × 320 |
  | 2560 × 1440 Retina | 6 pt, 427 × 240 | 4.5 pt | 569 × 320 |
  | 1920 × 1080 Retina | 5 pt, 384 × 216 | 3.5 pt | 549 × 309 |
  | 1920 × 1080, one pixel to the point | 5 pt, 384 × 216 | 4 pt | 480 × 270 |
  | 3440 × 1440, one pixel to the point | 6 pt, 574 × 240 | 4 pt | 860 × 360 |
  | 1080 × 1920 Retina, portrait | 8 pt, 135 × 240 | 6 pt | 180 × 320 |

  So Fine is finer than Standard by a quarter to a half on every display (a third wherever three quarters of Standard's pixel is a whole number of device pixels). The display's scale is found as Ant Colony and Etching find it, by the screen whose size is the scene's (`NSScreen.screens.first { $0.frame.size == size }`), and taken as 2 where none matches (a test's scene, Settings' live copy on a second display).
  - **As built:** the first try set Fine by its own row count, 320 rows to the nearest device pixel, as Standard is 240 to the nearest point. It gave the same picture on the common displays, but on a Retina screen 1061 to 1079 points tall it was only a seventh finer than Standard, and on a 1080-point screen at one pixel to the point two thirds finer. Three quarters of Standard's pixel keeps the step even, which is what was asked for; the row count then runs from 270 to 360.
  - Where Standard is 2 points (a screen under 600 points tall, which no Mac has but a test's small scene does), Fine is 2 points as well, and the scene is Standard's exactly.
- **`fit`** is how many of the scene's art pixels make one of Standard's on the same screen: exactly 1 at Standard and at the Spaceport, 4/3 at Fine on a 14-inch MacBook Pro. Everything that follows is written so that at 1 it is the arithmetic of before, bit for bit: a multiplication or a division by 1, or `fitted(_:)`, which rounds a length times `fit`.
- **The city is in art pixels at any size.** Building widths, the 26-row street, lamps every 46 pixels, cars, walkers, boats, aircraft, the bridge's deck and truss, a house, a pine: none of it is scaled. On a canvas a third bigger each way that makes more towers along a longer street, each thing three quarters the size on the screen: the same city from farther off. Its layout was already by shares of the canvas (`ground`, `waterRows`, `crest`, the Waterfront's `downtown` and its gaps for the Sun, the Long Bridge's towers, Hillside Town's hill), so the Waterfront, Foothills and the Long Bridge needed nothing.
- **The sky is the same sky,** so what is in it keeps its size on the screen and is scaled by `fit`: the Sun's disc (a radius of 6 at Standard, 8 at Fine), its halo's rings and its glow's oval; the Moon (8 and 11), its maria placed by dividing back; how fast a body drops out of sight below the horizon (`place`); the clouds' sizes, the span a row of them wraps round (`cloudSpan`) and their drift, so they cross the screen in the same time; the far shore's hills (`hill`), which keep their shape on the screen. With the discs go the water's two radii that leave them out of the mirror image and the 22 pixels it reads beside them (written into the shader's source, `waterShader(things:fit:)`, which at Standard is the source of before to the byte), the radius `showing` counts the disc over, and the glitter path's width.
- **What is counted grows with the canvas,** to stay as thick: the pool of cars a lane (8, 14 for far traffic, 3 on the apron; 11, 19 and 4 at Fine) and the Waterfront's walkers (10; 13) by `fit`, Foothills' fields and houses (34 and 70) and the Overlook's street lamps (420) by its square.
- **Hillside Town** (`terraces`): its hill is half the canvas tall and its terraces are 10 rows apart, so thirteen stopped 40 rows under a bald hilltop at Fine (sheet 5c, B). At Fine there are as many as reach the top, `h / 20 + 1`: seventeen on a 328-row canvas. Standard keeps thirteen on every display, whatever its canvas, because one terrace more or fewer moves every seeded draw after it.
- **The Overlook** (`closer`): its five bands of roofs stand at shares of the canvas's height and their buildings are sized in art pixels, so at Fine they stood in rows on bare street (sheet 5c, D). At Fine a band goes in between each pair, nine in all, halfway between its neighbours in where it stands and in the size of its buildings. The nearest band keeps its feet behind our own parapet, which is 15 rows at any size (at 5.5% of a 328-row canvas they stood 3 rows above it, on a strip of street). Its pigeons wheel on a ring that was a share of the canvas's width; it is divided by `fit`, so the flock is a city thing like the rest, smaller on the screen, and no faster in art pixels (see The frame-rate ceilings).
- **The Airport: nothing changed, on purpose.** Its aircraft are drawn art, 30 to 60 pixels long at about a metre to the pixel, and at Fine they are three quarters the size on the screen, as the cars, the ferry and every building are: they are farther away in a more distant city, which is right. The airfield stays 25 rows deep and the terminal 13 tall, while what is laid out by shares of the width (the terminal's length, the hangars' width, the stands' spacing, the touchdown points) stretches with the canvas: a longer terminal with its stands 80 pixels apart where they were 60. It reads as a bigger airport across a wider bay, with more runway and more sky for an approach and a climb. A deeper airfield would have meant drawing it again for one setting; scaling the aircraft by a third is not possible for art in whole pixels. If Dave finds it thin, the next thing to try is holding the terminal, hangars and stands to Standard's widths about their own centres (see Still open).
- **Speeds are left in art pixels a second.** A car does 14 to 22, a walker 2 to 3, the ferry 4.5, the freighter 2.2, an aircraft 7 on the taxiway and up to 36 on the runway, the high plane 7, at either size. So at Fine everything of the city crosses the screen a quarter more slowly, in the same number of its own lengths a second: that is what a street looks like from farther off, and it is calm. Scaling them up to cross the screen in the same time would have had a 16-pixel car doing 29 pixels a second, a third faster for its size. The clouds are the exception (above), being sky. The water's ripples, glints and glitter are left too: the rows slide by whole art pixels in the same time, so the ripples are finer on the screen and no slower. A meteor's streak (12 pixels, 80 a second) and the high plane's picture are left as art.
- **The frame-rate ceilings** (`batteryRate`, `mainsRate`) are worked out from art pixels a second: nothing should move more than one art pixel in a frame at the ceiling, and where the picture changes 15 times a second at most, mains holds 30. Every speed is the same in art pixels at Fine, so every ceiling is the same, and in device pixels a frame things move less (an art pixel is 6 device pixels where it was 8). The one speed that was a share of the canvas was the pigeons': 17.4 art pixels a second round a ring 0.19 of 378 columns wide, 23.1 round one of 504, over the Overlook's 20 frames a second. Their ring is divided by `fit`, which puts them back at 17.4. `pixelCityHoldsItsRatesAtFine` checks every city at both sizes.
- **A change of size needs a new scene,** as a change of city does: the canvas's size is fixed when the scene is built (`w`, `h`, `fit` are constants). `settingsChanged` hands over to a new scene through the same 0.8 s crossfade with both running; with no view (a render test) the scene stays the size it was built at. The scene compares what Settings wants with what it was built as (`fineWanted`, `fine`), not its list of rows, so the hand-over doesn't depend on the row being listed.
- **Pixel Spaceport** never reads the setting: `fine` is false and `fit` is 1 for it whatever is stored.

Every line outside the section that this touches, for whoever merges: `K` and `cityKnobs` (a case and a row), `unfinished`; `init` (the pixel); `settingsChanged` (three lines); in `layOut` the clouds' four lines, the car pool's loop and the walkers' loop; the terrace loop in `layOutHillside`; the bands' loop in `layOutOverlook`; `addWater`'s call of `waterShader`, its signature and two lines of its source; in `redraw` the halo's rings, the glow, the Sun's disc, the Overlook's lamps, `showing`'s two radii and the glitter's width; `place`; `drawMoon`'s radius and maria; `hill`; `drawPlain`'s two loops; in `update` the clouds' wrap and the pigeons' ring.

## The build so far
One step, 2026-11-28 (57ec435, and the commit after it for the test of Settings' rows): the setting, the rule, the hand-over, the sky's scaling, Hillside Town's terraces, the Overlook's bands, the counts, and the tests. Looked at on a 1512 × 982 canvas at 2x unless said:

- **Stills:** every city at Fine at 12:48, 16:18 and 22:00, and beside the mock-up's sheets 5, 5b and 5c. The Waterfront at 16:18 has the Sun going down behind the park's trees in its gap with its glitter path under it; Hillside Town's houses reach the church; the Overlook is a sea of roofs with no bare street.
- **Moving,** as strips of frames a quarter or half a second apart, cropped round each thing: the Waterfront's street, walkers, ferry and water by day and at 22:00 (and Standard beside it by day); the clouds over a minute at both sizes, which cross the same share of the screen; Hillside Town's lighthouse sweeping at 22:00 and its boats and water by day; the Overlook's pigeons and steam by day at both sizes and its expressway's lights at 22:00; the Airport's landing, taxiing and a take-off by day (a climb-out with its reflection sinking in the bay, with flights at 3× to bring one on) and a landing at night; Foothills' highway by day and night; the Long Bridge's deck traffic and freighter at 16:18 and 22:00. Nothing broke, skipped or left its reflection behind.
- **Other screens** at Fine, every city at 16:18 and two more looks: 1728 × 1117 (3.5 points, 494 × 320), 3440 × 1440 (4.5 points, 765 × 320, as on a Retina display) and 1080 × 1920 (6 points, 180 × 320). All hold. On the portrait screen the Airport's hall is nearly as wide as its terminal, which it is at Standard too (135 columns).
- **Not looked at:** a meteor at Fine (one falls every four minutes or so in the dark); Looking any way but toward the midday Sun; the automatic move between cities at Fine; a display at one pixel to the point (the rule is tested, the picture wasn't rendered); the real desktop, a second display, or Settings' live copy.

## Settings
One row, in the City section, under Traffic. Hidden while `city.pixels` is in `PixelCity.unfinished`.

- **Pixel size** (`city.pixels`, a menu, stored as the index): 0 **Standard**, the standard value, the city exactly as before the setting on every display; 1 **Fine**. Chunky, if it is ever offered, would be 2, after these. A change hands over to a new scene with a crossfade. Pixel Spaceport has no such row and never reads this one.

## Cost
Debug build with `-O`, 1512 × 982 at 2x, Standard and Fine by turns in one run, two looks of each city at 12:48 and at 22:00 (2026-11-28, three other sessions building and testing beside it):

- **A frame:** CPU 0.38 to 0.49 ms at Standard (one reading of 1.02) and 0.39 to 0.58 at Fine; GPU 0.12 to 0.59 ms at both. No difference that shows through the noise: the sprites are the same in number but for a few more cars, and the water's shader works by device pixel.
- **The repaint,** once every 30 s, the median of 21: it follows the canvas, which has 1.78 times the art pixels.

  | City | Standard | Fine |
  |---|---|---|
  | Waterfront | 2.9 to 3.5 ms | 4.8 to 5.7 ms |
  | Foothills | 3.0 to 3.6 | 5.0 to 6.0 |
  | Long Bridge | 2.8 to 3.3 | 4.6 to 5.5 |
  | Hillside Town | 2.7 to 3.4 | 4.5 to 5.3 |
  | Overlook | 2.7 to 3.4 | 4.9 to 5.7 |
  | Airport | 2.8 to 3.4 | 4.7 to 5.4 |

  At Fine on a 1728 × 1117 canvas it was 4.6 to 6.4 ms, on 3440 × 1440 at 4.5 points 7.0 to 9.9, on 1080 × 1920 2.3 to 3.2 (one reading of 7.1). No city needs help: the worst is one frame in 1800 that takes 10 ms of its 16.7. Not measured: 3440 × 1440 at one pixel to the point, whose Fine canvas is 860 × 360, a quarter more than the largest measured, so about 12 ms by its area.
- **With the setting at 0** nothing is added to a frame or to the repaint but multiplications by 1; the per-frame figures above are Standard's with the setting offered.
- Not measured in a release build or on the desktop (`LIVE_COST` takes the desktop over).

## Checking it
- `./test.sh PixelCity -Xswiftc -O` runs its tests with the rest of Pixel City's. `pixelCityFineIsAThirdMoreRows` is the rule, on eight screens and every height from 400 to 2400 points; `pixelCityOffersFineOnlyUnfinished` that Settings lists the rows of before (`PixelCity.shipped`, the list with `unfinished` unset: `knobs` itself is made once, from how the default stood when something first asked, so a run that renders with the hidden settings on would have it list them for every test after), that a stored Fine or an offered Standard is the canvas and the two paintings of before to the byte on five shapes of screen, and that the Spaceport is Standard whatever is stored; `pixelCityFineIsAWiderCity` that every city builds and paints at Fine on those shapes, with the Sun's gaps open, Hillside Town's houses to the top and the Overlook's roofs more than doubled; `pixelCitySkyKeepsItsSizeAtFine` the Sun's disc and the clouds' sizes and speeds; `pixelCityChangesSizeInANewScene` the hand-over, and that the Spaceport takes no notice; `pixelCityHoldsItsRatesAtFine` the ceilings.
- **A picture at Fine:** `SNAPSHOT_SCENE="Pixel City" SNAPSHOT_DEFAULTS="unfinished=1,city.pixels=1,city.place=3,city.previewTime=1,city.previewHour=16.3" SNAPSHOT_DIR=/some/dir ./test.sh PixelCity -Xswiftc -O` (Hillside Town a little before sunset; `--filter everySceneRenders` in place of `PixelCity` for the picture alone). `unfinished=1` is needed while the setting is hidden; `city.place` is the city (0 the Waterfront to 5 the Airport), `city.previewHour` the hour of today. The day can't be pinned: the Sun's height at an hour moves with the date (at 16.3 on 28 November the Sun stood just over the horizon at the fallback location), so in another month pick the hour by the Sun, as `docs/pixel-city.md`'s Screenshots says. Traffic, walkers and aircraft are different every run; the two paintings and the clouds are not.
- **Standard is as before.** The proof made on 2026-11-28: 28 looks (each city and Pixel Spaceport at 12.8, 16.3, 17.15 and 22, two seconds in) were rendered from untouched main (f3d61e8) and from this branch with `unfinished` unset, and for each a hash was taken of the sky's painting, the city's painting, every cloud's picture, speed and place, the water's shader source and its fixed uniforms (canvas, water, street, glitter, discs, tints) and the number of nodes on the canvas. All 28 lines were the same. The branch was run again with `city.pixels=1` stored and `unfinished` unset (and, for the Spaceport, with `unfinished=1` as well): the same 28 lines. What moves at random (cars, walkers, aircraft, the plane, the ferry) was not compared. The hashes came from a scratch test that isn't in the repo; `pixelCityOffersFineOnlyUnfinished` is the part of it that could be kept.
- **Anything that moves has to be looked at moving, at both sizes,** by day and at night: frames a quarter of a second apart, cropped round the thing. At Fine a point is a third of an art pixel on a 14-inch MacBook Pro, so a crop that was right at Standard is in the wrong place.

## What a piece of drawing code can rely on at Fine
For the looks built beside this one (weather, seasons, neon signs, the clock and the single windows), and whatever comes after:

- **It must** take every place from the scene's own layout: `w`, `h`, `ground`, `streetBase`, `waterRows`, `skyBase`, `crest`, a building's own `x`, `width`, `height` and `base`, or a share of `w` or `h`. The canvas is 504 × 328 where it was 378 × 246, or 494 × 320, or 860 × 360: no column or row number is the same.
- **It must** leave the sizes of the city's own things in art pixels (a sign's letters, a tree's crown, a lamp, a clock's face, a puddle). They come out three quarters the size on the screen, with everything round them. Only what belongs to the sky or to the screen (a disc, a cloud, a halo, perhaps a snowflake's fall or a fog bank's reach) is scaled, by `fit` or `fitted(_:)`, and then also in any shader literal that goes with it.
- **It must** count by the canvas, not to a fixed number: a tree every so many columns of `w`, not sixteen trees; so many lamps or drops to the art pixel of `w * h`, not 420. A fixed count thins out by a quarter along a street and by nearly half over an area.
- **It must** keep speeds in art pixels a second, and check anything quicker than 15 against the ceilings (`pixelCityHoldsItsRatesAtFine` walks every node on the canvas at both sizes). Anything whose speed is a share of the canvas a second is a third faster in art pixels at Fine.
- **It must** keep every node under `canvas`, at whole art pixels. An art pixel is a whole number of device pixels but not always of points (3.5 on a 16-inch MacBook Pro), so nothing may be placed in points.
- **It must not** assume the street is a fixed share of the screen (26 rows are 10.6% of Standard's height and 7.9% of Fine's), that the Waterfront's skyline is Standard's with more at the ends (a wider canvas is another draw of the same seed, with other towers in other places and another landmark), that a seeded loop makes the same draws at both sizes (counts differ, so everything after them does), or that the Sun's and Moon's radii are 6 and 8.
- **It must not** assume the repaint is 3 ms: it loops over every art pixel, and anything it does to each of them costs 1.78 times as much at Fine (the square of `fit`: 2.25 times where Fine is finer by a half). A layer painted by the pixel every frame costs the same again every frame.
- **It can** rely on `fit` being exactly 1 at Standard and at the Spaceport, so `x * fit`, `x / fit` and `fitted(x)` change nothing there; on a scene never changing size while it lives; and on the water mirroring whatever is in the city's painting at any size (its shader works in art pixels from `u_canvas` and `u_water`).

## Shortcuts
No `ponytail:` comment was added. What was left simple, and where it stops being good enough:

- **The display's scale is found by the screen's size.** Two displays of the same size in points and different scales get the first one's; a scene whose size matches no screen gets 2. Wrong only at Fine, and only by art pixels of uneven width on one of the two.
- **Fine's clouds are not Standard's clouds made finer:** their sizes are the same draws scaled, but a bigger cloud is heaped from more humps, which shifts the draws after it, so the sky's arrangement differs between the two sizes.
- **The Overlook has nine bands at any `fit` above 1,** whether Fine is finer by a quarter or by a half. Good while Fine is the only other size.
- **A meteor and the high plane are art of a fixed size,** three quarters the size on the screen at Fine, where the rest of the sky keeps its size.

## Dave's feedback
None yet: he has not seen it running.

## Still open
- **Dave hasn't seen it.** To show it: `defaults write com.dtanquary.atrium unfinished -bool true`, relaunch, and Settings → Pixel City → Pixel size.
- **The Airport at Fine** is a long low terminal with small aircraft far apart. If that reads as thin on his desktop, hold the terminal, the hangars and the stands to Standard's widths.
- **Whether the city's pace at Fine is right** is a judgement made from strips of frames. If the street feels slow on the desktop, the one number to scale is the cars' cruise in `spawnCar`, and then the Waterfront's and the Airport's ceilings want looking at again.
- **The other three looks at Fine.** Weather, seasons and the neon signs were built at the same time on other branches and have not been seen at Fine; nor has this been seen with them on.
- **`pixelCityWalkersFollowTheHour`,** an older test, fails now and then on its own account: at the rush hour it wants six of ten walkers out at the least, and in 200 runs of that part alone the least was four or five in 16. It failed in two of five runs of Pixel City's tests here, and passed in the last two.
- **The hash comparison with main** is not a test in the repo.

## Next ideas
- Chunky, if he ever wants it: stored 2, and Foothills' pines, Hillside Town's terraces and the Airport's stands to fix (sheet 6c).
- A meteor and the high plane drawn at `fit`.
- The pixel size per display, for a big external screen beside a laptop's.
