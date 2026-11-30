# Pixel City: the seasons

With **Follow the seasons** on, whatever grows in [Pixel City](../pixel-city.md) is painted by the day of the year where you are: the trees leaf out, turn and go bare, the grass greens and goes to straw, the fields are sown and cut, and the snow line on Foothills' mountains climbs through the summer and comes down through the winter. The Waterfront gets a row of street trees for it, and in December the bare ones carry strings of lights after dark.

Dave asked for it on 2026-11-28, from the review's mock-ups (`mockups-2026-11-28/seasons/`, sheets 1, 1b, 2, 3 and 3b): "yes add seasons, again go with your own suggestions and recommendations for the settings".

- **Files:** its own section of `Sources/Atrium/PixelCity.swift` (`// MARK: - Seasons`, after `drawParks`) and a line or two where each painter takes the season; `RailSeason.field` in `Sources/RailLayout/Season.swift`, which hands over two of Pixel Railway's crop years; `Tests/AtriumTests/PixelCitySeasonsTests.swift`.
- **Unhidden on 2026-11-30** (0.141.0), on Dave's "unhide them all and proceed": Follow the seasons is on for everyone, and its three rows are on Settings' page. It was built hidden, behind a set of settings that read 0 unless the `unfinished` default was set (`PixelCity.unfinished`, gone now), and at 0 every city was painted exactly as before: As before, below, is how that was proven then.

## Dave's decisions
From `docs/pixel-city.md`, his choice from the mock-ups (2026-11-28, evening):

> **Seasons:** "yes add seasons, again go with your own suggestions and recommendations for the settings". So: on by default, by `Phenology`'s dates, with a Preview a day of the year row, street trees along the Waterfront's far pavement and lights in the bare ones in December. He was told the trees are bare from 20 November to 17 April at 40° N.

And of all four looks: each a setting, hidden as unfinished while they are built and unhidden on his word (given on 2026-11-30: "unhide them all and proceed"); Pixel Spaceport stays as it is.

The recommendation he said yes to (Mock-ups, round 1, in the same doc): on by default, by the dates Pixel Railway already follows, with its Preview a day of the year row; street trees along the Waterfront's far pavement, since its parks alone are too small for a season to register; Foothills takes it best, the Airport a little, the Overlook and the Long Bridge have nothing to show, and Hillside Town's scrub would follow a Midwestern year, "its own dates, or left out".

## How it works
- **The calendar** (`PixelCity.Season`, made afresh at every repaint): a white oak's dates moved for the latitude (`Phenology.whiteOak.moved`, the latitude to the nearest degree) and its grass (`Phenology.greenness`), as Pixel Railway takes its seasons. At 40° N buds break on 17 April and leaves are full on 16 May; colour starts on 11 October, peaks on 3 November, and the tree is bare on 20 November. South of the equator `Phenology.day` runs half a year on, so the southern spring falls in October. `Phenology` holds latitudes to 28°–50°, so the tropics get the year of 28°.
  - **As built:** the day is taken with the time of day as a fraction, not in whole days as Pixel Railway takes it (a new day there builds a new layout; here every repaint paints anyway), so nothing waits for midnight to change.
- **A tree** (`Season.crown`): each runs up to six days early or late and turns its own colour, wine, orange or yellow, in Pixel Railway's proportions. Its leaves open lime over 18 days from bud break and deepen to summer's green; from the colour's start they turn to the tree's hue, brown a little, and fall between four days before the peak and the bare date. One tree in three blossoms, pink or pale pink, from a fortnight before its buds break until a week after.
- **Drawn** (`drawTree`): the parks' round tree in three tones, lit from the Sun's side. Leaves come and go two pixels by two, in clumps, over a fan of five or seven bare limbs from a fork half way down the crown, no two trees' quite alike.
  - **As built:** blossom opens and falls in clumps too, over five days and six. The mock-up switched a whole crown to blossom at once, since a half-blossomed crown of single pixels read as a checkerboard; in clumps it reads as a tree coming into flower, and no tree changes at a repaint.
- **The Waterfront:** its parks' trees take the season (the hedge under them is evergreen), and it gains **street trees** (`drawStreetTrees`): two between each pair of lamps along the far pavement, 16 and 32 pixels on from each lamp, their trunks standing on the pavement three rows below the buildings' feet and their crowns four or five pixels in radius, as tall as the lamps. Sixteen stand in view on a 16:10 screen, with part of a seventeenth at the left edge; a wider canvas has more. They exist only while the setting is on. The water mirrors them with the rest of the painting, and walkers pass in front of them.
  - **As built:** after dark they take a little of the street lamps' light, as the walkers do (`0.3 × night` of the lamps' colour). Without it they were black shapes against the shop windows from dusk on, and the season stopped showing at sunset; with it October's colours stay under the lamps.
- **December's lights** (`Season.strung`): a string through each bare street tree after dark, as points of warm white (the windows' and lamps' own colour family), one pixel in five of the crown's upper three quarters with none beside another. They fade in through dusk (from `night` 0.2 to 0.6: from just before sunset to about twenty minutes after) and stay on until dawn. Leaves are painted over them, so only a bare tree shows any.
  - **As built:** each tree is strung at noon on a day of its own between 24 and 30 November and taken down at noon between 2 and 8 January, so all of them are lit for the whole of December and none ever appears or goes out in the dark. The mock-up lit them all from the stroke of midnight on 1 December.
  - **As built:** the mock-up's lights were diagonal strings, three in ten pixels of the crown; the first build here followed the limbs on every other pixel. Both read as a checkerboard laid over the tree. Spaced so that no two touch, even at a corner, they read as points of light.
- **Foothills:**
  - **The snow line** (`Season.snowLine`): 0.47 of the sky above the ground in the fixed picture; with the seasons it runs from 0.2 at the start of March, when both far ridges are white nearly to their feet and snow lies in the trees along the top of the forested ridge, to 0.64 at the end of August, when only the highest tops keep any. This is the one settled snow painted by the date: snow on the ground and on roofs is the weather's, from the real snow depth.
  - **The forested ridge** (`Season.forest`): stands of broadleaves among its conifers, in patches of two kinds that turn yellow and orange and stand grey-brown while bare. **As built:** a stand's colour goes smoothly from its leaves' to bare wood as they thin (`Season.dab`); the mock-up switched at half cover, which would have changed every stand on the hillside at one repaint.
  - **The valley:** its grass by `Season.grass`, dormant straw greening from three weeks before bud break and olive through autumn's colour; its fields by kind (`Season.field`): the pale gold strips are winter wheat and the tan ones maize, through Pixel Railway's crop years, and the two greens are pasture and meadow, which go as the grass does. About half of its far-off trees are broadleaves (`drawFarTree`: a dab of the season's colour, or a cross of bare twigs), and three in ten of the pines along the bottom are round broadleaves standing among them.
  - **As built:** the crop years come from `RailSeason` itself (a new `field(maize:)` there) and aren't copied as the mock-up's were. They are moved with the oak's spring in the first half of the year and its autumn in the second; here the one eases into the other from early June to late August, where Pixel Railway switches on 19 July (which at 40° N puts the cut wheat back for a week).
- **The Airport:** its grass by `Season.grass`, and two in three of the mounds of its far tree line are broadleaves, each one colour by the season.
- **Left out, on purpose:**
  - **Hillside Town.** Its scrub and cypresses are Mediterranean and evergreen: they would follow a Midwestern oak's year, green in a wet summer and straw in winter, the reverse of the real thing. The mock-up made one cypress in three a broadleaf; that isn't built.
  - **The Overlook.** Its roof gardens are six pixels by three.
  - **The Long Bridge.** Nothing in it grows.
  - **Pixel Spaceport.** Not asked for: it reads none of these settings.
- **Nothing steps.** Every colour and cover is a smooth function of the day, the turn of the year included (south of about 36° autumn runs past 31 December, and the first days of January count as the end of the autumn before). The quickest thing is blossom, five days from bare to full. The picture is painted again every 30 s by the wall clock, as it always was, so a city left running follows the date.
- **Preview a day of the year** shows any day at the time of day it is now, or at the hour Preview a time of day sets. **As built:** it is that day in full, its Sun, Moon and stars as well as its trees, where Pixel Railway's moves the season only: a July preview has July's high Sun and long evening, and a picture taken with both previews on can be retaken on any date.

## The build so far
- **f46a637** (2026-11-28): all of the above, hidden. One commit: the season, the tree, the street trees and lights, Foothills, the Airport, the three settings and the tests.

## Settings
In `cityKnobs`.
- **Follow the seasons** (`city.seasons`, section Seasons): 1 by default. 0 is the city as it was before the setting: no street trees, every tree a fixed green, the snow line at 0.47.
- **Preview a day of the year** (`city.previewDay`, section Preview): 0 by default. At 1 the scene shows `city.day` in place of today, with or without the seasons (without them only the sky changes).
- **Day** (`city.day`, section Preview, shown while Preview a day of the year is on): a day of this year, 0 for 1 January to 364, 290 (18 October) by default, as Pixel Railway's `railway.day`. In a leap year 364 is 30 December.

Nothing stored before means anything new: all three keys are new.

## Cost
Nothing a frame: all of it is painted in the repaint. Measured 2026-11-28, the debug build with `-O`, 2x, 1512 × 982, with other sessions building and testing beside it (so a frame's figures are noise), each look run twice with the seasons hidden and on:
- **A frame:** CPU 0.38–0.48 ms hidden and 0.40–0.47 on; GPU 0.24–0.55 ms hidden and 0.19–0.64 on, with no pattern to which is higher.
- **The repaint** (the median of 21, a change of the preview hour): the Waterfront 2.92 and 3.03 ms at noon hidden, 2.92 and 3.00 on, and 3.32 and 3.55 at night hidden, 3.35 and 3.61 on; Foothills 3.03 and 3.18 at noon hidden, 3.22 and 3.38 on, and 3.55 and 3.68 at night hidden, 3.73 and 4.05 on (about 0.2 ms: three sines for each pixel of the forested ridge); the Airport 2.83 and 3.03 at noon hidden, 2.79 and 3.15 on, and 3.66 and 3.58 at night hidden, 3.56 and 3.55 on. With blossom and half-open crowns (the Waterfront, 18 April) 3.24 ms; with the lights (16 December, 21:00) 3.64 ms.
- Frame rates and their caps are untouched: nothing here moves.

## Checking it
- **Tests:** `./test.sh PixelCity` runs `PixelCitySeasonsTests.swift` with the rest.
  - `pixelCitySeasonsOffHaveNoDayInThem`: with Follow the seasons off and no day previewed, a day stored under Day changes nothing in any of the six cities' paintings at noon or at 22:00 (with `city.life` 0, the tests' seam that holds the single windows still, so two paintings of one moment at night can be compared). Until the unhiding this was `pixelCitySeasonsStayHidden`, which also checked that Settings listed the ten rows it had and that stored keys painted nothing without the switch. The rows are now checked by `pixelCityListsItsSettings` and Pixel Spaceport by `pixelSpaceportIgnoresTheCitysSettings`, both in `PixelCityTests.swift`.
  - `pixelCityFollowsTheSeasons`: on four days of the year the Waterfront's, Foothills' and the Airport's paintings differ with the seasons on, and the Long Bridge's, Hillside Town's and the Overlook's don't; the previewed day moves the Sun.
  - `pixelCityPlantsItsStreet`: sixteen street trees in view on a 16:10 screen, more on a wider one, each 16 or 32 pixels on from a lamp, in full leaf in July and bare in January; none with the seasons off or in Foothills.
  - `pixelCitySeasonsTurnOverDays`: through a year and over its turn, six hours at a time, at 28°, 34°, 40° and 50° N and 35° S, no tree's colour or cover, nor the grass, the two crops, the forest's stands or the snow line, moves by more than a tenth of its range; and the year is the right way round in both hemispheres. (It caught the grass stepping from olive to green at New Year at 28° N.)
  - `pixelCityStringsLightsInDecember`: every tree strung on 16 December and from 1 to 31 December, none on 19 November or 20 January, none changing between 16:00 and 08:00 on any night of the year; and a December night's painting has at least 80 more pixels of the lights' colour than a January night's.
- **To see a day:** both previews pin the picture, whatever today is. `city.day` is the day of the year less one: 19 is 20 January, 107 is 18 April, 195 is 15 July, 303 is 31 October, 349 is 16 December. `city.place` is 0 for the Waterfront, 1 Foothills, 5 the Airport.
  ```sh
  SNAPSHOT_SCENE="Pixel City" SNAPSHOT_DEFAULTS="city.seasons=1,city.place=0,city.previewDay=1,city.day=303,city.previewTime=1,city.previewHour=12" ./test.sh --filter everySceneRenders
  ```
  At the tests' fallback location (40° N on the time zone's own meridian) dusk, about ten minutes after sunset, is at `city.previewHour` 17.25 on 20 January, 19.85 on 18 April, 20.6 on 15 July and 18.15 on 31 October (the clock is on summer time from March to the start of November); on 16 December the lights were judged at 17.2, the mock-up's 17:12, a little over half an hour after sunset.
- **Looked at on 2026-11-28**, each as a full frame and as a crop of the street, the valley or the tree line at two or more times its size:
  - the Waterfront, Foothills and the Airport at noon on 20 January, 18 April, 15 July, 31 October and 28 November;
  - the same three at dusk and at night (22:00 to 23:00) on the first four of those days;
  - the Waterfront on 16 December at noon, at 17:12 and at 21:00, for the lights;
  - the Waterfront's street at noon every three days from 7 April to 10 May and every four from 10 October to 23 November, for the turn itself;
  - all three on a canvas of 472 by 299 art pixels (a 944 × 598 point scene), in January and October, and the Waterfront there on a December evening: the nearest thing to the Fine pixel size that main can draw.
  - Settings' page, taken while the rows were hidden behind the `unfinished` default (now `SNAPSHOT_DEFAULTS="city.previewDay=1" SETTINGS_SHOT="Pixel City" SETTINGS_HEIGHT=1500 ./test.sh --filter settingsWindow`).
- **As before:** on main (f3d61e8) and on this branch, with `unfinished` unset, the sky's and the city's paintings (the two textures a repaint makes, which hold everything that doesn't move) were written out as bytes for the six cities at 7:18, 12:00, 16:30 and 22:00 and for Pixel Spaceport at 12:00, 16:30 and 22:00, on the same day: all 54 files are identical.
- **Not checked:** a southern latitude or one below 36° as a picture (the tests' location is fixed; the calendar is tested at both); the Fine pixel size itself, which another branch adds; the real desktop.

## Shortcuts
Each is a `ponytail:` in the source.
- **The crops are known by their colours.** `Season.field` tells wheat and maize by the two colours `drawPlain` gives those fields in the fixed picture. A field given another colour there goes as grass does.
- **One lamp light for every street tree,** however far it stands from a lamp, as the walkers have it. Lighting each by its distance would put a warm side on the trees nearest a lamp.
- **No lights south of the equator.** Only a bare tree shows its string, and December's trees there are in leaf.
- And `Phenology`'s own, which this inherits: latitude alone sets the dates, which is six to ten weeks off in western Europe, and the grass never browns in a dry summer.

## Still open
- **Unhidden on 2026-11-30.** On by default changes the default city's picture for everyone (bare street trees from 20 November to 17 April at 40° N), so its menu tile, Settings still and the site's pictures want retaking.
- **The weather's snow** has to meet the trees: `streetTrees` lists each street tree as last painted (its trunk's column, its foot's row, its crown's middle row and radius, and how much of the crown is out). Snow on the pavement wants painting before `drawStreetTrees`, or it buries the trunks' feet; snow on the crowns after it.
- **The Fine pixel size:** everything here is placed from the scene's own rows (`streetBase`, `ground`, the pines' bank) and the lamps' spacing, 46 pixels from column 12, which `drawStreetTrees` repeats from `drawStreet`. If lamps are spaced otherwise at Fine, the trees have to follow.
- **`Phenology.greenness` steps at New Year below 36°,** where the grass is still green on 31 December and dormant on 1 January. It is mended here for Pixel City; Pixel Railway and Weather still have it.
- **Hillside Town** with a Mediterranean year of its own (green winters, straw summers, and a few deciduous trees among the cypresses); roof gardens on the Overlook's nearest roofs.
- **Fallen leaves** under the street trees for the weeks after they drop, as Pixel Railway lays them; blossom on the pavement in spring.
- **Lights in leaf** for the southern December, and a switch for the lights if anyone wants the trees without them.
