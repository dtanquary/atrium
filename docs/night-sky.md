# Night Sky

The real sky above the viewer right now, looking toward the equator: about 110,000 stars (2,887 bright ones, and the 113,000 fainter ones less the few in a hundred that share a cell of the grid with a brighter one), the faintest of them sharp points down to magnitude 11, over a photograph of the whole sky (the Milky Way and its dust, the Magellanic Clouds, Andromeda, the Orion Nebula and the rest, each where it really is), constellation lines and names, the brightest stars named, the five naked-eye planets, the Moon in its true phase and tilt, the ISS when it's overhead and sunlit, and an occasional meteor. The sky fills the screen down to the horizon unless Settings puts a landscape under it. It's always a night sky: as dark at noon as at midnight, with no Sun in it and no glow at sunrise or sunset, so by day it shows the stars the daylight hides.

- **Files:**
  - `Sources/Atrium/NightSky.swift`: the scene.
  - `Sources/Atrium/SkyMath.swift`: `enum Sky`, the positional astronomy. Shared with Earth from Orbit, Weather and Flowing Gradient.
  - `Sources/Atrium/Location.swift`: `Location.shared`, the viewer's position. Shared with every live scene.
  - `Sources/Atrium/ISS.swift`: see [earth-from-orbit.md](earth-from-orbit.md).
  - `Sources/Atrium/Resources/stars.txt`, `constellations.txt` and `constellation-names.txt`.
  - `Sources/Atrium/Resources/sky-*.txt`: the real skylines, made by `docs/night-sky/horizon.py`.
  - `Sources/Atrium/Resources/sky-milky-way.heic`: the photograph of the whole sky, made by `docs/night-sky/sky.py`.
  - `Tests/AtriumTests/SkyTests.swift`.
- **Entry:** `nightSky(size:)` builds `final class NightSky: SKScene`. Its entry in Scenes.swift is "Night Sky", icon `moon.stars.fill`, tint `.blue`, `knobs: NightSky.knobs`.
- **Kind:** hybrid. The background and the Moon are SKShaders; stars, planets, the ISS, labels and meteors are sprites; the landscape, when one is switched on, is a Core Graphics texture.

## How it works
- **Projection.** A stereographic projection centred on the horizon point the view faces: south, or north when latitude < 0 (`facingSouth`). Great circles through the centre stay straight, so the horizon is a straight line. `scale` gives about a 120° horizontal field of view; `horizonY` sits on the screen's bottom edge, so the sky fills the screen and nothing in it is below the horizon, or 12% up (`landHorizon`) while a landscape shows. `project()` returns nil for points behind the viewer (`1 + forward <= 0.2`). `place()` hides a node that's below the horizon (z < −0.01) or more than 30 pt off-screen.
- **Frames.** Equatorial directions are J2000 unit vectors. `Sky.horizonMatrix(jd:latitude:longitude:)` turns them into (east, north, up). `refresh()` recomputes every position every 5 s, and on any settings change.
- **Background shader** (`addSkyBackground`): each pixel is un-projected back onto the sphere, as (right, up, forward).
  - A night gradient, a little lighter toward the horizon.
  - **The photograph of the whole sky** (`u_photo`, since 2026-11-14): ESO/S. Brunier's panorama, a plate carrée in galactic coordinates with the galactic centre in the middle, at ESO's full size, 6000 × 3000 (17 pixels a degree, where a 1512-point display at 2x shows 23 to 30). It gives what is spread out: the Milky Way's glow and dust lanes, the Magellanic Clouds, Andromeda, the nebulae. Each pixel's direction goes screen → horizon → equatorial → the photo's frame through `u_toPhoto`, built in `refresh()`, and is looked up by its longitude and latitude there. It replaced a drawn Milky Way (a disc, a bulge, three octaves of 3D noise and one dust lane).
    - **Lining it up** (`NightSky.toPhoto`): the photo sits 3.8° off true galactic coordinates, enough to put Sirius two and a half degrees from its own picture. The turn that fixes it was fitted to the catalogue: the 700 brightest stars were looked for in the photo, 516 found, and the best rotation leaves them 0.14° out at the median and 0.34° at worst (a point and a half, and four, on a 1512-point display), evenly over the sky. So the nebulae sit among the right stars, and the photo's halo round a bright star reads as that star's glow. Black Hole met the same misfit in this panorama (`docs/black-hole.md`); the same turn would line its glow up with its stars.
    - **Its own stars are taken out** (`docs/night-sky/sky.py`). Stretched over a screen they are soft dots of much the same brightness, tens of thousands of them, a point and a half from where the catalogue puts the same stars. A first version kept them at 30% under the sprites, and on a Retina screen the whole sky looked out of focus. A 5-pixel median (a third of a degree) takes them out; the glow of a crowded star field is its median, so nothing has to be put back. Over 9 pixels the last star goes but the dust lanes' fine edges go with it, and at 4096 pixels wide the lanes are visibly softer than at 6000, each compared side by side at 100%.
    - **Venus and Jupiter are painted out.** They stood in Aquarius and Sagittarius on the nights it was shot (2008–09) and would be two bright stars that aren't there. They were found as the only bright spots in the photo with no catalogue star and no deep-sky object under them; the rest of that list was Omega Centauri, Andromeda, the Magellanic Clouds, and the Beehive, M41, NGC 2516 and Coma clusters. Each is covered with the sky beside it at the same galactic latitude.
    - **In the shader:** the photo less 0.05 (its own sky glow) goes through a film's shoulder, `1 − exp(−1.5·x)`, so the galactic centre doesn't burn out and the faint winter arm still shows, and fades to 45% in the lowest 17° above the horizon, as the real sky does through more air (`air`, which dims the fainter stars too).
  - **The fainter stars** (`u_stars`, since 2026-11-14): the HYG catalogue's 113,000 from magnitude 5.3 to 11, drawn by the shader as points, so they are as sharp as the screen at any size. They come from Black Hole's file (`blackhole-stars.lzfse`, in that scene's frame; `NightSky.toStars` turns to it). The two are tied by a test, `starFileIsInNightSkysFrame`: if the file is ever baked for another view of Black Hole's, the 20 brightest stars are no longer where the turn puts them and it fails, and `docs/black-hole/sky.py` says so where the turn is set. Its own copy of the stars would cut the tie for 0.6 MB more. `starGrid()` lays them in a 2048 × 1024 grid the shader can find a star in: a row every 0.18° of latitude, each holding as many cells as keep them about 0.18° wide (bands of 32 rows share a count, from 2,048 round the middle to 200 by the poles), one star to a cell. A pixel looks in the two cells nearest it in each of the two rows nearest it, and adds each star it finds as a small bell 0.3 to 0.5 points in radius, brighter and larger for a brighter star, tinted by its B−V. The projection keeps shapes, so the stars are round everywhere. Sprites still draw the 2,887 brighter ones, which glow and twinkle.
    - Why not one plate carrée grid as Black Hole has: its cells narrow toward its poles, and a star can only shine as far as half a cell, so stars within 30° of either pole (an eighth of the sky) came out half size.
    - The shader has to count a row's cells exactly as `cells(row:)` does. It works from the band, a whole number, and none of the sixteen counts lies within a tenth of a whole number, so a GPU's cosine can't round the other way; `faintStarsKeepTheirCells` checks that.
  - **The Moon's glow**, while it's up: e^(−angle ÷ 0.036) of pale blue round it, by how much of it is lit (`u_moon`, in the same right/up/forward frame). It was a sprite until 2026-11-14.
  - ±½/255 dither against banding.
- **Stars:** the brighter ones are sprites. `stars.txt` holds 2,887 stars to magnitude 5.5, as `RA Dec V B−V` in degrees, J2000.
  - Size is `max(2.2, 11 − 1.55·V)` points, colour comes from B−V (`starColour`), and alpha from V.
  - Stars brighter than V 2 twinkle with fade actions.
- **Constellations:** one `SKShapeNode` path, rebuilt each refresh from `constellations.txt` polylines. A segment breaks where it dips below the horizon. SpriteKit strokes a shape node's whole path again every frame, path unchanged or not, so the path holds only the unbroken runs with a segment on screen, each run whole (cutting off just its off-screen segments moved pixels along the rest), and nothing while the lines are switched off.
- **Constellation names** (`constellationNames`, since 2026-12-11): all 88, Serpens twice for its two parts, each where d3-celestial puts it (`constellation-names.txt`), in small spaced capitals in the lines' blue, so they read apart from the names of things. They show while the lines and the Labels switch are both on.
  - A name gives way (it hides, at each refresh) to the Moon, a planet, a radiant, a compass letter or any other name within 10 points of it, and at the screen's edge, where it would be cut short. So Taurus goes unnamed while the Taurids' radiants are named beside it.
  - Lepus is moved from d3-celestial's place, where it ran on from Canis Major's name on one line.
- **Star names** (`named`, since 2026-12-11): the 21 first-magnitude stars, Sirius to Regulus, by the IAU's names, as the sights are named and under the same switch. A test checks each sits within 0.1° of a catalogue star brighter than V 1.8.
- **Planets:** `Sky.planet(_:_:)` gives Mercury to Saturn. Each is a glow sprite with a fixed size and colour and an "ISS"-style label as its child.
- **Sun:** never drawn (since 2026-12-11; before that a 48 pt disc among the stars, in a warm glow). `Sky.sun` still lights the Moon, and `Sky.sunLongitude` times the meteor showers.
- **Moon:** a 46 pt disc (exaggerated; the real Moon is about 5 pt at this scale) drawn by a shader.
  - The shader treats the disc as a sphere lit from `u_light`, wearing NASA's map of the near side (`weather-moon.png`, Weather's, from LRO; since 2026-11-14, in place of 11 hand-placed blobs for the seas).
  - Its shading is `moonShade` (Shaders.swift, shared with Weather): McEwen's lunar-Lambert, as in The Moon, so the light fades toward the terminator instead of stopping at an edge. It's shown as its square root (light to display), over an opaque disc with a little blue earthshine on the dark side, faint enough that the seas only just show in it.
  - The disc is rotated so its north points to the celestial pole on screen (`screenAngle` toward `poleH`).
  - The light direction is measured from the Moon's north using `skyAngle`, which works in the local frame of someone facing the Moon with their head upright. That keeps it correct however the disc is turned.
  - The phase angle comes from `Sky.moonPhase(jd).lit` (`acos(2·lit − 1)`).
  - Its glow is the sky shader's, 0.5 · lit strong.
- **Names in the photo** (`sights`, since 2026-11-14): fourteen things worth pointing out get a faint name beside them, under the Labels switch: the Orion, Rosette, Lagoon, Carina and North America nebulae, the Pleiades, the Beehive and Double clusters, Omega Centauri, the Andromeda Galaxy, the Magellanic Clouds, the Coalsack and the center of the Milky Way. From 40°N on a November night that's four at a time. A name sits to the right of what it names, or to the left where the screen's edge is near (`place`), which planets and radiants get too.
- **ISS:** in `update(_:)`, using `ISS.shared.position()` → `Sky.lookDirection` → `place()`. It's shown only while sunlit (the real naked-eye condition), with a label as a child.
- **Meteors:** a painted 140×2 pt streak, fading over 0.7 s, every 15–75 s on a night with no shower (`awaitMeteor`).
  - **The real showers** (since 2026-11-14): `NightSky.showers` lists eleven, from the International Meteor Organization's Working List (its 2026 calendar, table 5): Quadrantids, Lyrids, Eta and Delta Aquariids, Perseids, Orionids, Southern and Northern Taurids, Leonids, Geminids and Ursids, each with the Sun's ecliptic longitude at its peak, its days of activity either side, its radiant and its peak rate. `hourly` gives a shower's rate now: its peak rate at the peak, falling in a straight line of the logarithm to one an hour at each end of its activity.
  - **How many:** a dark sky away from any shower really gives about 8 an hour, shown here as 80. Each shower adds its rate times the sine of its radiant's height, so none while the radiant is down. The wait between meteors is 45 s ÷ ((8 + showers) ÷ 8)^0.7: on Leonid night about 25 s, at the Geminids' peak with Gemini high about 5 s (in life the Geminids would be one every 2 s at this scale, which is a screen of streaks).
  - **Which way:** each meteor belongs to a shower as often as that shower's share of the real rate, and then runs straight away from the radiant along a great circle, 11° to 23° of sky when a quarter of the way round from it and shorter nearer (one beside its radiant is coming almost at you). The rest fall any way down, as all did before.
  - **Radiants:** a 3 pt ring with the shower's name, at the radiant, while the shower gives two an hour or more and the radiant is in view; under the Labels switch.
- **Landscape:** off unless Settings turns it on. `Landscape` (end of NightSky.swift) lists the silhouettes, and `paintGround` paints the one picked into the `ground` node, the first time it's shown and again when the pick changes.
  - **Pine ridge** is drawn: a hill ridge with stands of conifers, rolled afresh each time.
  - **The rest are real skylines**: Monument Valley, the Teton Range, Shiprock, Devils Tower and Mount Fuji. Each is a `sky-<case>.txt` of about 120 to 540 points, degrees right of the view's centre and degrees above the horizon, as seen from the spot its header names. The points go through the same stereographic projection as the stars, so the skyline stands as wide and as tall as it would among them, on any display. Only Shiprock and Fuji are really seen looking south; the others face east, west and north-west.
  - Faint compass letters (SE, S, SW, or NW, N, NE) sit on the ground, or just above the bottom edge without one.

## Time, live data and appearance
- **Time:** `skyDate` is `Date()`, or the moment `sky.date` names (ISO 8601 to the second, `2026-11-14T23:27:00Z`): a key for pictures, not in Settings.
- **Daylight:** there is none, and no Sun. Nothing in the picture follows the Sun's height: the stars turn with the hour and that is all. Until 2026-12-11 the Sun was drawn among the stars by day, with a warm band low toward it at sunrise and sunset.
- **Location:** `Location.shared`, from CoreLocation. It asks for When In Use permission on the first `start()`, from `didMove`. The last fix is saved in UserDefaults (`latitude`, `longitude`). Before the first fix, it falls back to 40°N and a longitude guessed from the standard time-zone offset (DST removed). It's read on every refresh.
- **Network:** only the ISS. Polling starts in `didMove`, once a minute. See [earth-from-orbit.md](earth-from-orbit.md).
- **Appearance:** one look. It ignores Light/Dark Mode, because the sky is dark.

## Astronomy (SkyMath.swift)
- **Planets:** JPL "Approximate Positions of the Planets", table 1 Keplerian elements (1800–2050), with Kepler's equation solved by Newton's method in 5 iterations. Earth's elements give the Sun.
- **Moon:** the main terms of ELP-2000/82 (Meeus, "Astronomical Algorithms", ch. 47: 60 longitude and distance terms, 30 latitude), about 10″, stepped from the equinox of date back to J2000 by −1.397°·T. It replaced the Astronomical Almanac's low-precision series (about 0.3°) on 2026-09-26, for Dappled Light's eclipses, which that series put 10–30 minutes off. `moon(_:latitude:longitude:)` adds the parallax from where the viewer stands (up to 1°) and gives the distance. `moonPhase` gives lit = (1 − m·s)/2, and waxing = the Moon is east of the Sun along the ecliptic.
- **Other helpers:**
  - `siderealTime` is GMST in degrees.
  - `lookDirection` gives the direction from a ground observer to a point at altitude. It uses a spherical Earth, R = 6371 km.
  - `galactic` is the J2000 → galactic rotation matrix.
- **Accuracy:** SkyTests match JPL Horizons within 1° at 2026-01-01 for the Sun, Moon and planets, and the Moon's lit fraction within 0.02 on two dates.

## Data and licences
- `stars.txt`: Yale Bright Star Catalogue, 5th ed. (CDS V/50), public domain. Credit is in the file header.
- `constellations.txt` and `constellation-names.txt`: d3-celestial (Olaf Frohn), BSD 3-Clause, the names and their places from its `data/constellations.json`. The full licence notice is kept in each header and must stay there.
- The stars' names are the IAU's, with places from memory checked against the catalogue by a test.
- `sky-milky-way.heic`: ESO/S. Brunier, "The Milky Way panorama" (eso0932a), CC BY 4.0, credited in About with what was changed (its stars and two planets removed). `docs/night-sky/sky.py` makes it from ESO's full-size original, a 6000 × 3000 TIFF; 1 MB.
- The fainter stars: the HYG database v4.4 by David Nash, CC BY-SA 4.0, through Black Hole's `blackhole-stars.lzfse` (credited in `blackhole-credits.tsv`, the README and About).
- The showers' dates, radiants and rates: the International Meteor Organization's 2026 Meteor Shower Calendar, table 5 (facts, credited in the README and beside the list in NightSky.swift).
- `sky-*.txt`: horizon angles worked out from elevation data by `docs/night-sky/horizon.py`. The US sites use the USGS 3D Elevation Program (public domain; USGS asks for credit, which About gives), down to 1 m lidar over the buttes and the tower. Fuji uses NASA's SRTMGL1 v3 (30 m, CC0), fetched from ESA's STEP mirror. Each file's header names the viewpoint and the source.

## Settings
| key | label | range | default | drives |
|---|---|---|---|---|
| `sky.constellations` | Constellation lines | toggle | on | `constellations.isHidden` |
| `sky.planetLabels` | Labels | toggle | on | the planets' names, the first-magnitude stars', the names of things in the photo, the meteor showers' radiants and, while the lines show, the constellations' names (it was Planet labels until 2026-11-14; the key kept its name) |
| `sky.landscape` | Show a landscape | toggle | off | `ground.isHidden`, and `horizonY` (12% up, or the bottom edge) through `u_horizon` |
| `sky.ground` | Landscape (shown while the switch is on) | menu | Pine ridge | which `Landscape` is painted, stored as its place in the list |

`sky.previewTime` and `sky.previewHour` (Preview a time of day) were cut on 2026-12-11. A value saved under them is ignored.

`applySettings()` observes `UserDefaults.didChangeNotification` and calls `refresh()` every time, including for unrelated defaults writes. Each call places about 2,900 sprites, which is cheap but not free.

## Tuning constants
- **View:** a 120° field of view (`scale`), horizon at 12% (`landHorizon`).
- **Timing:** refresh every 5 s; meteors every 45 ± 30 s away from a shower.
- **Stars:**
  - size `11 − 1.55·V`, minimum 2.2 pt
  - alpha `1.2 − 0.14·V`, clamped between 0.35 and 1
  - bright stars twinkle to 60% over 0.15–0.5 s
- **Sizes:** Moon 46 pt. Its glow falls off as e^(−angle ÷ 2.1°), which is what the 220 pt sprite before it did.

## Performance
- About 0.55 ms CPU and 0.55 ms GPU per frame (debug build, 2x, 1512×982, measured 2026-11-14). The photo alone is one lookup, 0.19 ms; the fainter stars' four lookups and their arithmetic are the rest. With the drawn Milky Way it was 0.71 ms the same day.
- The photo is 72 MB as a texture and the star grid 8 MB, each shared by every copy (`sharedTexture`) and let go with the last.
- The CPU cost is mostly SpriteKit handling about 2,900 star sprites, which batch because they share one texture. `refresh()` only runs every 5 s.
- Re-stroking the constellations was about 45% of the CPU frame (`sample` of the render test) until 2026-10-14, when the path dropped the runs that are wholly off screen: 162 segments of 325 on a night in October, and the render's CPU went from about 0.3 to 0.14 ms a frame, pixel for pixel the same.
- Well within the 2 ms budget.

- **On battery it runs at 15 fps at most, and at the battery's rate while a meteor crosses** (`batteryRate`, dropped as `meteor()` lights one and back once it has gone, 0.7 s later; 2026-10-13). The ISS is the fastest steady thing, up to about 36 device pixels (2x on a 14-inch MacBook Pro, 3024 × 1964) a second: 2.4 px a frame at 15 fps. Stars twinkle at 1.3 Hz at most and positions move every 5 s. A meteor crosses 180–360 points in 0.7 s, up to 1,030 px a second, every 15–75 s.
- **It no longer draws its sky at half resolution on battery** (`batteryScale`, 2026-10-14 to 2026-11-14). That saved 62% of the drawn Milky Way's GPU time and couldn't be told from full resolution. The sky now holds the fainter stars, which would blur.

## Gotchas and shortcuts
- `ponytail:` **precession.** It's ignored since J2000, about 0.35° by 2026. It shifts the whole sky together, so nothing looks wrong relative to itself.
- `ponytail:` **no topocentric parallax for the Moon.** It can sit up to about 1° off its true place against the stars. `Sky.moon(_:latitude:longitude:)` has it now, if Night Sky wants it.
- `ponytail:` **fixed planet sizes.** Real brightness swings (Mars from about magnitude −2.9 to +1.8).
- `ponytail:` **fallback location.** The time-zone guess can be about 15° off in latitude until CoreLocation answers.
- `ponytail:` **names can meet.** A planet passing a named star writes its name over the star's; only the constellations' names give way. And the Southern Cross is a jam, seen low in the south from the tropics: Acrux, Mimosa, Crux and the Coalsack are named within 4° (the Coalsack's name is hung on its eastern half to start clear of Acrux).
- **Twinkle actions.** They set absolute alphas, so anything that fades the bright stars has to go through a parent node, not the star sprites themselves.
- **Moon light and turned discs.** The Moon's light vector must be measured from the Moon's north, not from screen up, or it breaks when the disc is rotated.
- **Render tests** never call `didMove`, so the snapshot has no ISS and no location request.

## Dave's feedback and decisions
- **Name.** He asked for Night Sky based on his real location; it became Live Sky once it followed the day, and Night Sky again on 2026-11-14 (below). The code, file, type, pictures and this doc were renamed each time, and a saved "Live Sky" (the wallpaper on the desktop, Settings' page, Shuffle's skipped list) is moved in main.swift.
- **Daytime behaviour.** At first he chose to stay a night sky but react to the Sun: deep blue by day with only the brightest objects showing. On 2026-11-14 he asked whether Live Sky and Weather should be merged: "I feel like the live sky one is a bit redundant". They overlapped only by day, where Weather's physical sky does the same job far better, and a merge would have cost the star chart its 120° view, its lines and labels, and its sky on a cloudy night. He took the other way out, "move live sky back to night sky": always dark, the Sun drawn among the stars, so Weather is what's out the window and Night Sky is what's behind the daylight and the clouds. The warm band at sunrise and sunset stayed, as the one sign of the hour. The tag `night-sky-always-dark` is the first always-dark version, before any of this.
- **Only a night sky (2026-12-11).** At 1:48 pm, with the Sun and a thin crescent Moon on his desktop in front of the Milky Way's center: "why do i see a sun and a moon and its night its just confusing". Told it was the real afternoon sky with the daylight off, he chose: "we need to adjust this wallpaper to be only a night sky, lets remove the sun entirely and just always show the sky as if it was night time where the user is, no time of day selection remove that". The Sun, its glow and the sunrise and sunset band are gone, and so is the preview. By day the stars are still the ones really overhead at that moment (my reading of "as if it was night time": the live sky, never a Sun in it, rather than tonight's sky shown early), so the Moon and the planets stay true, and a young Moon or Mercury can stand where the Sun would be. Don't bring back the Sun or any sign of the hour.
- **Moon.** "Show the moon phase as it would from my location" meant that the Moon itself should be accurate. A bottom-left phase badge was added, then removed at his request as redundant. Don't bring back a HUD for this.
- **Moon's terminator (2026-10-03).** In Weather he saw the half Moon end in a hard edge by day, where the real one fades into the sky, and asked for this one to be checked too. Both now share `moonShade`.
- **Switches.** He asked for the constellation and planet-label switches.
- **Landscape (2026-10-05).** He asked for a switch to turn the landscape off, and for more silhouettes to choose between. Off means no ground at all, not a flat one: the horizon drops to the bottom edge. Once he had the switch he asked for off to be the default ("i think we should default to no landscape", "it looks nice without a landscape there imo"), so the landscapes are an extra for those who want one.
- **Preview.** Added so he could see the daytime look on demand; now it shows the sky of any hour today. It stays on until turned off, and that caught him out on 2026-11-14: at 6:42 pm he asked "why do I see both the sun and the moon on this?", with the preview still at 1 pm from earlier in the day, when both were up. Nothing on the desktop says a preview is showing. It was on again, still at 1 pm, when he asked on 2026-12-11, and went that day at his word (above). Pictures pin a moment with `sky.date` instead.
- **The Sun's glow had rings (2026-11-14).** His screenshot showed them: the glow was a 16-pixel sprite stretched to 360 points, and its steps of brightness stood out on the dark sky. The Sun's glow and the Moon's are now worked out in the sky shader, where the dither hides the steps.
- **Names for the stars and constellations (2026-12-11).** His question that day began "help me understand what im seeing", and the lines had no names. Offered names for the constellations and the brightest stars, he said "implement your suggestions". All 88 constellations are named rather than the prominent ones only, since every figure drawn should say what it is; seen on six skies (noon and three in the morning at 40° N, dusk on his own landscape, spring, 15° N and 35° S) before it went in.
- **Making it look really cool (2026-11-14).** With the move back to Night Sky he asked to "see if there is anything else we can do to enhance that experience, comets, nebula, whatever you can think of that would make it look really cool". The nebulae came as real ones: the photograph of the whole sky was already in the app for Space Tour (though that copy fades to black at its edges, which would cut a dark seam through Taurus, so this one is made from ESO's original). With it came names for what's in it, the Moon's real face, and meteors from the real showers.
- **Sharpness (2026-11-14).** Seeing the first version he asked "is our milky way image we are using super high res? we need it to be as high quality as possible". It wasn't: 4096 pixels wide, half what his screen shows, with the photo's own soft stars in it. ESO publishes nothing larger than 6000 × 3000, so the answer was to stop drawing stars from a picture: the photo, at its full size and lossless, for the glow and the nebulae, and the catalogue for the stars.
- **A made-up comet, tried and cut (2026-11-14).** Told that a real comet would be on screen a few weeks a year, he chose: "maybe we just fake comets based on a setting option, but if we fixed to be real then lets cut it (i think an option to fake them and just have them be there every so often would be cool)". It was built that way: a Comets (made up) switch, off unless turned on, and with it a comet for ten days in every 37, 45° to 75° from the Sun, with a greenish head, a straight blue gas tail and a curling dust tail streaming away from the real Sun. Seeing it on his desktop the same evening: "the comets do not look good, lets cut them entirely". It's gone, switch and all (commit 54e4333 has it, for the record). Don't bring a comet back without a look he has picked first.
- **Real comets were looked at first (2026-11-14).** Real ones are there for the asking: NASA JPL's Small-Body Database answers `https://ssd-api.jpl.nasa.gov/sbdb_query.api?fields=full_name,e,q,i,om,w,tp,M1,K1&sb-kind=c&sb-cdata={"AND":["q|LT|4","tp|RG|<a year back>|<a year on>"]}` with about fifty comets' orbits and brightness in 5 KB, and Kepler's equation does the rest. But worked through for tonight, the brightest was C/2024 T5 (ATLAS) at magnitude 13, a thousand times fainter than the faintest star drawn here, and over the year only C/2025 R3 (PANSTARRS) came near the naked eye, about magnitude 8 for a few weeks in April. A real comet would be on screen a few weeks a year, which is why he took the made-up one above.

## Landscapes: what was looked at (2026-10-05)
A research agent compared drawn recipes, real skylines and traced photos, each as a strip against night, twilight and day skies.
- **Real skylines won.** They cost a few KB of text, scale to any width and look real. The method is in `docs/night-sky/horizon.py`: walk outward from the viewpoint along each bearing and keep the highest angle the ground reaches.
  - The National Map's `exportImage` keeps pixels square in degrees: ask for a square image of a box that isn't square in degrees and it quietly widens the box in latitude, which gives a plausible but wrong skyline. The script asks for 2000 × 2000·cos(latitude). It also fails above about 2000 pixels a side, so the script fetches nested squares.
  - To add one: a line in the script's `SITES`, run it, add a case to `Landscape` whose name matches the file, and look at it in a snapshot.
- **Skylines computed and turned down:** the Sierra crest from the Alabama Hills, and Monte Rosa to the Matterhorn from above Zermatt or Gornergrat (walls 10° to 12° high that hide the low sky, with no one shape); Torres del Paine (16°, and SRTM puts a false needle in it); Kilimanjaro from Amboseli (a low dome); Table Mountain across Table Bay (needs its angles stretched 1.5× to read); Monument Valley from US-163 (weaker than the visitor centre's view). Yosemite's walls stand 12° and more from any classic viewpoint.
- **Drawn recipes mostly read as clip art:** saguaros, acacias and bare trees from rules look stamped. Observatory domes and a line of radio dishes (after the VLA) were the two that held up. A city skyline is dead without lit windows and argues with a dark sky; still wind turbines look broken.
- **Traced photos are the next step if more are wanted.** A backlit photo needs only a brightness threshold, and a traced plant looks real where a drawn one doesn't. One photo can't span the screen, so the plan is a low drawn ground with four to six cut-outs scattered on it at varied sizes, some mirrored. Candidates, all on Wikimedia Commons:
  - Joshua trees: "Comet NEOWISE over Queen Valley" and "Milky Way, Jupiter, and night sky over Queen Valley", NPS / Emily Hassell, public domain, 8256 × 5504.
  - Saguaros: "Sunset (2)", Saguaro National Park, tagged both CC BY 2.0 and public domain, so credit it as CC BY 2.0.
  - Stonehenge: "Stonehenge sunset" by Bkamprath, public domain (crop out the people at its right).
  - Mauna Kea's domes: "Mauna Kea Sunset" by Joe Parks, CC BY 2.0, about 100 pixels a dome.
  - Already in the app: the Fireflies meadow's treeline (CC BY 2.0, credited) would make a leafy alternative to the pines.
- **Other software:** Stellarium's polygonal landscapes are the same idea, a text list of horizon angles. Its own landscapes state no licence in a GPL repository, so none were taken.

## Ideas / next steps
- Real planet magnitudes, from distance and phase.
- Topocentric Moon parallax.
- Each shower's own activity curve and its radiant's drift (see the `ponytail:` on `hourly`), and their speeds: Leonids at 71 km/s are quick, Taurids at 27 slow and often bright.
- Real comets, when one is bright enough (see the decisions above for the feed and what it would show). The made-up one was cut for how it looked, so a real one needs its picture settled first.
- The Milky Way's finest structure is the photo's 17 pixels a degree. NASA's Deep Star Maps 2020 (public domain, from Gaia, up to 64K) has finer dust lanes but no nebulae: its detail could be laid into this photo's colours.
- Satellite flares and more satellites.
- Stars that dim near the horizon (extinction).
- Twinkling tied to how high a star sits.
- Settings for field of view, direction faced, or the Milky Way on or off.
- More landscapes: see the candidates below.
- The viewer's own horizon, from the same elevation data around where they are.

## Checking it
- `SNAPSHOT_SCENE="Night Sky" swift test` renders the current moment at the fallback location, because the test process has its own defaults domain.
- **Its pictures** were retaken on 2026-12-11, with no Sun or sunset band and with the names. Each is the render test in a release build (`./test.sh -c release -Xswiftc -enable-testing --filter everySceneRenders`) at the test's fallback place, 40° N 90° W, unless it says otherwise:
  - `night-sky.jpg` (the hero: the site's card, `preview-night-sky.jpg` at 1200 wide, and the first frame of the loop, the menu's tile and `night-sky.webp`): `sky.date=2026-11-14T23:27:00Z`, 6 s in. That is 17:27 there, the same sky as the pictures of 2026-11-14 (their preview hour of 17.45): the Milky Way's center setting beside a crescent Moon, Saturn at the left edge. The loop is `site/media.sh`'s `night-sky` line, 4 s in.
  - `night-sky-dusk.jpg`: the same with `sky.landscape=1,sky.ground=1` (Monument Valley), 5 s in.
  - `night-sky-winter.jpg`: `sky.date=2026-11-14T09:00:00Z`, three that morning, 5 s in.
  - `night-sky-tropics.jpg`: `sky.date=2026-05-01T05:00:00Z,latitude=15,longitude=-90`, 5 s in: the Southern Cross low in the south under a full Moon. It took the place of `night-sky-day.jpg`, the Sun at three in the afternoon.
- To render any moment: `SNAPSHOT_DEFAULTS="sky.date=2026-11-14T23:27:00Z" SNAPSHOT_SCENE="Night Sky" ./test.sh --filter everySceneRenders`. To hide things, add `sky.constellations=0,sky.planetLabels=0,sky.landscape=0`.
- A landscape: add `sky.landscape=1,sky.ground=1` (the number is its place in `Landscape`, 0 for the pines).
- `swift test --filter SkyTests`:
  - positions matched against Horizons
  - the Moon's lit fraction and waxing/waning
  - four real total and annular eclipses line up, seen from their paths (`eclipsesLineUp`)
  - Polaris' altitude equals the latitude
  - an ISS directly overhead points straight up
  - every real skyline's file is there and spans the view (`skylinesSpanTheView`)
  - the photo's bright stars are where the catalogue's are (`skyPhotoLinesUpWithTheStars`)
  - Black Hole's star file is in the frame `toStars` turns to (`starFileIsInNightSkysFrame`)
  - the star grid's rows hold the cells the shader expects, and over 105,000 stars keep one (`faintStarsKeepTheirCells`)
  - the Perseids, Geminids and Quadrantids are each the strongest shower on their night, and March has none (`showersPeakOnTheirNights`)
  - each named star is on a first-magnitude star of the catalogue, and 89 constellation names are read (`namedStarsAndConstellationsAreThere`)
- Other skies worth a look after touching the names: `sky.date=2026-05-01T05:00:00Z,latitude=15,longitude=-90` (the Southern Cross, low), `sky.date=2026-12-11T12:00:00Z,latitude=-35,longitude=150` (facing north from the south).
- To see where meteors go, set `awaitMeteor`'s 45 to 0.2 for a moment, render `SNAPSHOT_MOVIE=8` and lay the frames over each other, keeping the lighter pixel: the streaks should point back at the ringed radiants.
