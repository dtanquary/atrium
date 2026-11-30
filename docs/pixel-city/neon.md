# Pixel City: neon signs

Signs on the buildings of [Pixel City](../pixel-city.md): words standing on roofs, billboards, signs down walls and lit shop fronts, unlit by day and each coming on at its own moment through dusk, with their light on the walls, roofs and pavement beside them and in the water. A setting, Neon signs, in two palettes. Dave ticked "a neon night" among the looks to mock up in the review of 2026-11-28 and picked it from the mock-ups the same evening.

- **Files:** `Sources/Atrium/PixelCity.swift`, the section `// MARK: - Neon signs` and its hooks in `redraw` and `drawTower`; `Tests/AtriumTests/PixelCityNeonTests.swift`.
- **Mock-ups:** `mockups-2026-11-28/neon/` (five sheets and the mock-up agent's report). The trial code is on the branch `mock-neon`, never merged.
- **Unhidden on 2026-11-30** (0.141.0), on Dave's "unhide them all and proceed": Neon signs is a row on Settings' page, at Warm for everyone until they pick another. It was built hidden, behind a set of settings that read 0 unless the `unfinished` default was set (`PixelCity.unfinished`, gone now); As before, under Checking it, is how it was proven then that the hidden setting left the city alone.

## Dave's decisions
From `docs/pixel-city.md`, his choice from the mock-ups (2026-11-28, evening):

> **Neon signs:** "yes add them but allow them to be disabled via settings, again go with your own suggestions and recommendations for the settings". Asked which way the switch stands for someone who has never touched it, he picked "On, with a switch to turn off" (the recommendation had been off). Chosen for him: the warm palette is the one a new city wears, since it sits in the windows' own colour family, with magenta and cyan the other pick.

What that settles:
- **One setting, a menu:** Off, Warm, Magenta and cyan. Warm is the standard value, so a city that has never been touched wears warm signs (from 0.141.0, when it was unhidden).
- **How much:** the fuller level (sheet 1, tile C). Not the restrained one, which "barely changes the picture", nor the fullest, whose floodlit crown "competes with the windows".
- **Colours:** warm is amber, red and orange (sheet 2, tile C); the other is magenta and cyan with a little violet (sheet 2, tile B). Not the mixed palette.
- **No motion** but the signs coming on through dusk: a sign that spelled itself out was "a metronome behind someone's work" (sheet 4, tile F).
- **Pixel Spaceport is not touched.**

## How it works
Everything is painted into the city's canvas in the repaint (`redraw`, every 30 s), so the water mirrors it as it mirrors the windows and a frame costs what it did. Nothing is a sprite and nothing blinks.

- **Which cities** (`readNeon`): the Waterfront and the Overlook, the two with buildings near enough to carry a sign. Where each city stands:
  - **Waterfront:** signs on the near row by kind of building (below), billboards and lit bands on the far row, the shops' colour on the pavement.
  - **Overlook:** billboards and words on the roofs, signs down the walls, dashes of colour on the far bands, coloured light in the streets and up the foot of the two near bands' walls; a lit band or a small billboard here and there on the far skyline.
  - **Foothills, the Long Bridge, the Airport:** nothing. Their cities are far-off bands 8 to 16 pixels a building, through a third to four fifths of the haze: a sign there is two or three pixels of colour, which reads as a stray pixel. The mock-up's report thought lit bands possible; left out rather than shipped rough.
  - **Hillside Town:** nothing. A Mediterranean town of tiled houses has no place for it.
- **What a building carries** (`neonSigns`, the Waterfront; `neonBlock`, the Overlook), by eight draws of its own from its seed (`signLook`), all made whatever the hour so nothing reshuffles at a repaint:
  - **Brick walk-ups:** a lit sign in the shop's window and a tube along its fascia (85%), with its colour on the pavement in two flat steps (`neonPavement`); a sign down the wall in marks of no alphabet (65% of those 22 rows or taller); a word on the roof (25%) or a small billboard (30%).
  - **Slabs and glass:** on those under 45% of the sky's height, tall letters on the roof (45%) or a billboard (half of the rest that are 22 wide); on glass an emblem high on the wall (40%) and a tube over the lobby (50%).
  - **Stone:** a word down the wall by the corner (60%). Never on the landmark.
  - **The far row:** a small billboard on a flat roof 17 or wider (45%), or a lit band under the roof line (22%), through the row's haze.
  - **The Overlook's blocks:** a billboard standing on the roof with its light on the roof in front of it (30% of those 24 wide and 9 deep, 20% of the middling), or letters on the parapet (25%); a sign down the wall (30% of those 18 rows tall); on blocks under 14 wide a dash of colour on the roof's edge (15%).
- **The words** (`signWords`) are plain trades in the scene's own lettering, the countdown board's `figures`: HOTEL, RADIO, BOOKS, GRILL, DINER, PHOTO, PIZZA, OPERA, SUSHI, TACOS, MUSIC, BREAD; OPEN, CAFE, CLUB, DELI, POOL, SODA, LOFT, HATS, MAPS; BAR, EAT, TEA, SPA, ART, GYM, PUB. Billboards take FILM, SHOP, BIKE, SOUP or PIE, ICE, TOY, HAM, by turns with their three pictures (a cup, an arrow, chevrons). No brand, no real business, nothing religious or political. A roof takes the longest kind of word that fits it, each in its turn (`wordTurn`), so neighbours differ: drawn at random in the mock-up, PIZZA came up five times.
  - **As built:** the mock-up had a font of its own. The build uses `figures`, with a K added for BOOKS and an N four pixels wide for signs alone (`letter`): the board's N reads as a lower-case one where no figures stand beside it. Words needing J, W, X or Q are left out (the mock-up's JAZZ, LUX and TAXI), and LUX is a brand besides.
  - **As built:** the marks down walls and the emblems are of no alphabet and nobody's. The mock-up's plus-shaped mark was swapped for a diamond, so nothing can be read as a cross.
- **Coming on** (`signLook`): a sign is lit once `night` passes 0.3 plus 0.45 of a draw of its own, so they come on one or a few at a repaint from about a quarter of an hour after sunset to half an hour after (16:48 to 17:00 on 28 November at the fallback location, sheet 4), and go off the same way through dawn. Unlit, the tubes are grey metal in the front's light and a billboard is a painted board: the setting changes the day's picture too.
- **Their light** (`wash`, `Pixels.light`): within a few pixels of a sign, in two flat steps dithered a little where they meet, added to whatever paint is there in proportion to that paint, and never to a window with its lamp on. On the Waterfront only on the near row's walls (`solid`, gathered in `drawTower`): the far towers behind a sign are a long way from it. On the Overlook on the sign's own roof or wall.
- **The sky** (`readNeon`): the night sky's glow over the city is its own mauve pulled two fifths toward the signs' colour and a twentieth stronger. With the setting off it is the constant it was.
- **The size of the canvas:** every measure comes from the layout (`ground`, `streetBase`, a building's own box), and the Overlook's pools of street light are one to 620 pixels of ground, so a finer canvas has as many to the eye.

## Beside the seasons, the weather and the pixel size
Looked at on 2026-11-28, once main's three other looks were merged in ([seasons.md](seasons.md), [weather.md](weather.md), [pixel-size.md](pixel-size.md)), at Standard and at Fine.

- **Street trees** (seasons): in July leaf at 20:45 and 22:30, in October colour at 18:12 and 21:00, bare with December's lights at 16:51 and 21:00. The trees stand in front of the shop fronts and their signs, as they stand in front of the shops; the shops' light on the pavement runs under the trunks. Nothing needed changing.
- **Fog:** the signs fade with their buildings, on the Waterfront and the Overlook, since the fog's last pass is over everything painted by then, the near row's signs included.
- **Rain:** the wet street mirrors the shop fronts' signs, the signs down the walls and the tubes over the lobbies, as it mirrors the windows: they are in the painting it mirrors.
- **Snow:** a far building's sign is painted before that building's weather (the order in `redraw`'s loop), so snow lies on a far billboard as on its roof. The near row's signs are painted after the loop, so their light falls on the walls either side, and the weather's later pass lays snow along a near billboard's top and leaves the letters' thin tubes clean. The shops' light tints the snowy pavement. It looks right as it is.
- **Fine:** the Waterfront is another draw of the skyline, with other signs in other places, and carries about as many as Standard's. The Overlook has some three times the roofs on the same screen, in nine bands, and a sign to the same share of them was 35 signs for 12: at Fine a third of the share carry one (`few` in `neonBlock`), about 17, with no word twice. The street's pools are counted by the canvas.

## The build so far
All of it was built hidden; step 4 is the unhiding.
1. **The signs, both palettes, both cities, hidden**: ported from the trial code at its fuller level, without its other levels, its mixed palette, its halo and its two kinds of blink.
2. **The repaint trimmed:** see Cost.
3. **Merged with the seasons, the pixel size and the weather:** a far sign goes in before its building's weather; the Overlook's signs are thinned to a third at Fine.
4. **Unhidden** (2026-11-30, 0.141.0), with the other looks of 2026-11-28.

## Settings
- **Neon signs** (`city.neon`, section Details, a menu stored as the index): 0 Off, the city exactly as it was before the setting; 1 Warm, the standard value; 2 Magenta and cyan. Shown whatever the city, as the Airport's rows are: it acts in two cities, and a row can be tied to one pick of the City menu, not two.

## Cost
The debug build with `-O`, 2x, 1512 × 982, other builders' runs beside it, so differences under 0.1 ms are noise.
- **A frame:** unchanged, since nothing is added to the scene's nodes: 0.41–0.53 ms of CPU with the signs on or off in both cities, in the same runs.
- **The repaint,** the median of 21, two runs of each, other builders' runs beside them: at 21:00 the Waterfront 3.4–3.6 ms off and 3.7–3.8 with either palette; the Overlook 3.35–3.5 off and 3.5–3.8 on. At 13:00, when nothing is lit, 3.1–3.2 either way on the Waterfront and 3.0–3.1 on the Overlook. So 0.1 to 0.3 ms at night, where the mock-up's Overlook went from 3.3 to 4.5–5.0. What was trimmed: `wash` walks only the pixels of the walls it may light (the trial walked the light's whole box and asked of every pixel which wall it was on); the street's light up the foot of a wall is for the two near bands only, since a far band's wall is 3 to 24 rows and mostly behind a nearer roof; and the palette is made once a repaint, not once a building.
- **At Fine, with every look on** (signs, clock, single windows, seasons, clear skies; a quiet machine, two runs each): the Waterfront 5.33–5.37 ms with every look off and 5.68–5.69 with them on; the Overlook 5.19–5.21 and 6.00. In rain the Waterfront is 6.37. At Standard in the same run: the Waterfront 3.16 and 3.47, the Overlook 3.05 and 3.57. Of the Overlook's 0.8 ms at Fine about 0.4 is the signs' (it has a thousand roofs, each of which makes its eight draws and mixes its colours whether or not it carries anything: the place to trim next) and the rest the windows' and the seasons'.
- **With the setting off** the repaint runs the code it ran: one read of the setting, and a sky glow from two constants held in a local.

## Checking it
- `./test.sh PixelCity -Xswiftc -O` runs `PixelCityNeonTests.swift` with the rest. `pixelCityNeonPaintsItsSigns`: Off and the two palettes are three cities under three skies by night, and by day a city with unlit signs and one without under the same sky. `pixelCityNeonKeepsToItsCities`: in the other four cities the picture with the signs picked is the one with them off, by day and by night. `pixelCityNeonFitsEveryScreen`: every shape of screen lays out and paints, with signs on it. The night comparisons store `city.life` 0, the tests' seam that holds the single windows still ([life.md](life.md)). In `PixelCityTests.swift`, `pixelCityListsItsSettings` has the row in its place on Settings' page and `pixelSpaceportIgnoresTheCitysSettings` that the Spaceport paints the same with Magenta and cyan stored. Cut at the unhiding: `pixelCityNeonIsHiddenUnfinished` (Settings' ten rows of before, and a stored pick painting nothing without the switch).
- **A picture:** `SNAPSHOT_SCENE="Pixel City" SNAPSHOT_DEFAULTS="city.neon=1,city.place=0,city.previewTime=1,city.previewHour=21" ./test.sh --filter everySceneRenders`. `city.neon` 1 is warm and 2 magenta and cyan; `city.place` 0 is the Waterfront and 4 the Overlook; the hour pins the light, and the date is today's (the Sun sets at 16:35 on 28 November at the fallback location). The signs are the same at every repaint and on every display: they follow the skyline's seed.
- **Settings' page:** `SNAPSHOT_DEFAULTS="city.place=0" SETTINGS_SHOT="Pixel City" ./test.sh --filter settingsWindow` captures it: a Details section under City with Neon signs at Warm, and the signs in the page's live picture.
- **Looked at on 2026-11-28** (1512 × 982 unless said): both cities at 21:00 in both palettes beside Off; the Waterfront at 15:00, 16:36, 16:48 and 17:00 for the unlit signs and the coming on; in the warm palette, both cities at 21:00 on 3440 × 1440 and 1080 × 1920, and the Waterfront at 15:00 on the last; the Overlook at 15:00, unlit, and at 16:48, with about half its signs on. Nothing here moves, so there are no strips of frames.
- **As before** (history: the setting was hidden then): on 2026-11-28 the sky's and the city's paintings, the clouds' pictures and the water's shader were hashed for 79 looks (six cities at eight hours, the Waterfront and the Overlook on four more shapes of screen, Pixel Spaceport at eight hours) on untouched main and on this branch without `unfinished`, with nothing stored and with `city.neon=2` stored: the same in all 79.

## Shortcuts
- **Where the signs go follows the skyline's draw,** which changes with the screen's width. On a narrow canvas (a portrait display, 135 pixels across) the Waterfront has two or three buildings and may carry one emblem and no word. On a very wide one the Overlook has a dozen billboards, and each of the three pictures comes round twice or more.
- **The words are English.**
- **Signs burn until dawn.** Shops close and their window signs stay lit.
- **The Overlook's signs light their own roof and wall,** not their neighbours'.
- **The Overlook at Fine carries a third of the share,** a number tied to its nine bands there: another pixel size would want its own.

## Still open
- Dave unhid it without having said what he makes of the amount, the warm palette as the standard, or the sky's glow following the signs.
- Signs that go off after closing time; lit bands on the far skylines of Foothills, the Long Bridge and the Airport, if they can be made to read.
- A flicker on one letter, rarely (sheet 4, tile E), which the mock-up's report allowed and Dave wasn't asked about.
