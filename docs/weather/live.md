# Weather: skies from the live report's numbers

Weather went by the report's weather code alone: one rain for "moderate rain", one air for every clear day. These
looks draw the numbers that come with the code. Dave picked them from the mock-ups on 2026-12-08 ("more skies add it I
love the higher fidelity skies"; `docs/weather.md`, Dave's feedback and decisions).

**Hidden as unfinished.** Each look is drawn only while the `unfinished` default is set and `WeatherScene.offers` says
so (`WeatherScene.Unfinished`: `rate`, `haze`, `cover`, `showers`). Without it Weather draws pixel for pixel as it
did, lists the same Settings rows and asks the report for the same fifteen numbers (Checking it, below).
`defaults write com.dtanquary.atrium weather.without.rate -bool true` (or `.haze`, `.cover`, `.showers`) leaves one
out alone.

| Look | Gate | State |
|---|---|---|
| Rain and snow by how hard they fall | `rate` | built 2026-12-08 |
| Haze by the reported visibility | `haze` | built 2026-12-08 |
| A mostly cloudy sky (cumulus in front of a broken layer) | `cover`, on the photographed skies (`skies`) | built 2026-12-08 |
| Sunshine and showers, with a rainbow | `showers`, on `rate` and `skies` | built 2026-12-09 |

**What it asks of Open-Meteo.** Only the mostly cloudy sky (`cover`) asks the report for anything new: low and
middle cloud, two numbers more in the same one request, so seventeen in place of fifteen, which Open-Meteo counts as
1.7 calls in place of 1.5 (The report, below). Rain, snow, haze, showers and the veil of high cloud draw from numbers
the report always had. With `cover` left out (`weather.without.cover`), or `unfinished` unset, it is fifteen again.
None of the looks needs a report to be seen or tested: every one has a pick or a pin (To try it), and the render
tests never fetch.

The code is `Sources/Atrium/WeatherLive.swift` (the mappings from the report's numbers to what is drawn, and the
shaders for rain, snow and the rainbow), one section of `Weather.swift` (`// MARK: - Live`, the scene's state), and a `haze` argument to
`SkyLight.bake` in `WeatherSky.swift`. The tests are `Tests/AtriumTests/WeatherLiveTests.swift`.

## What you see

- **Rain** is drawn by its rate in mm an hour, not by its code's light, moderate or heavy. Drizzle (0.2 mm/h) is a few
  fine short dashes that drift on the wind, and the hills stay plain. Rain (2 mm/h) is more of them and longer, and
  the far ridges go soft. Heavy rain (8 mm/h) has long streaks among the fine ones and the far ridges are gone. A
  downpour (25 mm/h and up) is long bright streaks, more of them where a sheet is crossing, and only the near slopes
  are left. The streaks lean by the wind and swing further over in its gusts.
- **Snow** is drawn by its rate in cm an hour and by the air's temperature. In hard cold (−12 °C) the flakes are fine
  powder, many and slow; near freezing they are big wet flakes, fewer and falling faster. Flurries (0.1 cm/h) are a
  few flakes with the far ridge plain behind them; heavy snow (4 cm/h and up) is thick with flakes and takes the far
  ridge and softens the middle one, but never whites the picture out.
- **Haze** follows the visibility on clear, partly cloudy and overcast days. Where 40 km or more is reported the air is
  the clear air Weather always had. An ordinary 22 km softens the far ridges a little and pales the sky toward the
  horizon. At 10 km the ridges are pale shapes, the sky is milky, the cumulus fade into it with distance, and a low
  Sun stands in a wide gold glow with the valley lit under it. Below 10 km the haze turns from the sky's colour to
  mist, and at 1 km the ground is drawn exactly as fog draws it. By night the stars and the Moon dim with it.
- **A mostly cloudy sky.** The report's code is only a threshold on its cloud cover: "partly cloudy" from 50% and
  "overcast" from 80%, so 50 to 79% was the same blue sky with the same dozen cumulus, and at 80% it jumped to a solid
  grey ceiling. Now, from half the sky to 95%, a layer of broken cloud stands behind the cumulus: nothing of it at
  50%, a wisp at 51, a first thin white patch by 55, bands of it with grey cores at 70, most of the sky with blue
  showing between at 90. It is the photographed stratocumulus (`docs/weather/skies.md`), open where the photograph is
  bright, and it drifts with the wind as that sky does. The hills stay sunlit under a little of it and go more
  evenly lit as it closes. A low Sun lights it gold, sunset rose and then dusky, and by night it is a shade against
  the stars, which show in its gaps. From 95% the sky is the solid deck it was.
- **A veil of high cloud.** An "overcast" that is high cloud alone (8% of overcast hours over 92 days, by the
  review's count) is no longer a low grey ceiling. High cloud over four fifths of the sky and up closes from the
  cirrus' streaks into one thin sheet: at all the sky a milky white veil with fine fibres along the wind and the
  blue faintly behind it, over whatever cumulus and broken layer the lower cloud gives. With the Sun in the view it
  is a glow round the Sun with the fibres running out of it; at sunset the whole sheet goes gold, then rose, then a
  dusky violet, and before sunrise it is salmon pink.
- **Sunshine and showers.** A report of showers (codes 80 to 82) was steady rain under a solid grey deck. Now it is
  broken cloud with grey bases and the cumulus in front, a tower or two among them far off, and the Sun on the hills
  between. The rain comes in bursts and lulls, one about every five minutes and no two running as hard: a lull of
  thin rain in sunshine, then over a minute and a half the streaks thicken, the far ridges fade and the light on the
  hills goes flat, and as slowly it clears. **A rainbow** stands where the geometry puts one: 42° round the point
  opposite the Sun, red on the outside, the sky a little brighter inside it, over the sky and the far hills and
  fading out on the near ground. It needs the Sun up and under 42° and behind the viewer, and the view faces the
  sunset, so it is a morning thing: from when the view has turned from the sunrise (the Sun 10° up) until the Sun is
  too high or the bow has left the picture. At the stand-in place it was there in June from 05:50 to 07:30 by
  standard time and gone by 08:00, and at the equinoxes the whole arch crossed the picture at 07:45; in December
  its nearest foot is off the right edge all morning, so there is none (When a rainbow stands, below). It is faint
  through a lull and a burst and brightest as the burst eases off, never bright. A hard shower adds the second bow
  outside it at 0.4 of the first, which at this brightness is too faint to pick out: it could not be seen in the
  renders of a 12 mm/h shower (Still open). Snow showers (85, 86) are snow as before.
- **A new report eases in** over about a minute: the streaks thicken, the hills fade, the haze deepens, the layer
  spreads or opens. Nothing is built again and nothing jumps. Only another kind of weather (rain turning to snow, a storm arriving) crossfades to a
  new scene, as before.

### To try it
With `unfinished` set the looks are on. Settings → Weather → Drizzle, Rain, Thunderstorm or Snow shows each at a
standard rate (below), and two new picks at the end of that menu show the rest: Mostly cloudy, the broken layer at
75%, and Showers, moderate showers (4 mm an hour) under 70%. Preview a time of day gives their sunsets and nights.
It cannot give the rainbow in December: the preview changes the hour, not the season, and a December morning has
no bow in this view. Until February it is in the renders only.

Each look from a set mode, with no report (the pick is Settings → Weather → Weather, stored in `weather.lock`):

| Look | Pick | Pins for the rest of it |
|---|---|---|
| Rain by its rate | Drizzle (5), Rain (6), Thunderstorm (8) | `weather.rate` |
| Snow by its rate | Snow (7) | `weather.rate`, `weather.temperature` |
| Haze | Clear (1), Partly cloudy (2), Mostly cloudy (9) | `weather.visibility`: a pick's own 30 km is nearly clear air |
| The mostly cloudy sky | Mostly cloudy (9): 75% | `weather.cover` for 50 to 94% |
| The veil of high cloud | Mostly cloudy (9) | `weather.high` 100, over the layer; with `weather.cover` 30, the veil alone |
| Sunshine and showers | Showers (10) | `weather.shower` to hold one moment; `weather.rate` |
| The rainbow | Showers (10), a morning from February to October | `weather.shower` 0.75 |

Six numbers can be pinned; they count only while a look is offered, and nothing in Settings sets them:

```sh
defaults write com.dtanquary.atrium weather.rate -float 25        # mm of rain an hour (or cm of snow): 0.2, 2, 8, 25, 60
defaults write com.dtanquary.atrium weather.temperature -float -12 # °C, for snow's flakes: -12, -6, -2, 0.5
defaults write com.dtanquary.atrium weather.visibility -float 8   # km, on a clear or cloudy day: 40, 22, 10, 5, 2
defaults write com.dtanquary.atrium weather.cover -float 60       # % of sky, at Mostly cloudy: 50, 52, 55, 60, 70, 80, 90, 94
defaults write com.dtanquary.atrium weather.high -float 100       # % of sky under high cloud, at Mostly cloudy: 85, 90, 100
                                                                   # for the veil over the layer; with weather.cover 30, the veil alone
defaults write com.dtanquary.atrium weather.shower -float 0.46    # how far through a shower's five minutes, held there:
                                                                   # 0 the lull, 0.46 the burst, 0.75 the rainbow at its brightest
defaults delete com.dtanquary.atrium weather.rate                  # and the others, to go back to the report
```

## How it works

### Rain (`WeatherLive.rain`, `rainShader`)
- **Five layers of streaks**, each a size of drop at a distance: layer 0 is fine, short and slow (cells 5 pt across,
  falling 200 pt/s), layer 4 long, wide and fast (cells 36 pt across and 400 tall, 1700 pt/s). A layer's grid and its
  speed never change. The rate only sets what share of each layer's cells hold a streak, and a streak's length, width
  and brightness, by a table at 0.2, 2, 8, 25 and 60 mm/h read by the rate's logarithm (`WeatherLive.rains`). So as a
  rate eases to another no streak moves: more of them appear. (The mock-up scaled the grid itself by the rate, which
  could not ease: every streak would have moved each frame.) The table is a look, set against the mock-up's tiles; the
  physics behind its direction is that harder rain is bigger drops falling faster.
- **Sheets:** above 2 mm/h the share of cells varies across the picture by a slow noise that leans as the rain does
  and crosses with the wind, 0.4 of the way at 8 mm/h and fully at 60: from 0.7 of the table's share in a lull to 1.9
  in a sheet (a lull is still rain: at 0.4 it was thinner at 60 mm/h than light rain is). The same noise thickens a
  film over everything, for the rain too far off to see as streaks, a tenth of the picture at most: at a fifth, a
  sheet at 60 mm/h stood in the sky as a blue wedge with an edge.
- **The hills fade** by rain's own extinction, 0.25·R^0.63 per km (`rainExtinction`), drawn as the fog the sky and
  ground already draw (`rainVeil` → `u_fog`): 0.19 at 0.2 mm/h, 0.71 at 2, 1.34 at 8, 1.9 at 25. Settings' Drizzle,
  0.3 mm/h, comes out at 0.25, which is what drizzle always had. **A thunderstorm keeps the veil it had** (0.25),
  whatever its rate: a thicker one covers the bright band under its base, which is the storm's picture, and carried
  that band's colour higher up the sky. Its streaks and sheets go by the rate like any rain's.
- **A thick veil is the deck's own grey** (`WeatherLive.veiled`). The sky and the ground draw a veil in the colour of
  the horizon in each column, and under a deck a twelfth of that is still the clear sky beyond it: right for the thin
  veil rain had, but at 8 mm/h the veil is most of the picture, and with the Sun low it stood pale and pink in a
  pillar over the Sun, far lighter than the cloud it fell from. So rain and snow by rate build the sky and the ground
  from a second source in which the veil, from 0.35 to 0.5 of `u_fog` (where the ground's fog bank comes in), turns to
  1.7 times the deck's grey, the same right across: about what it came to at noon, so noon looks as it did, and rain
  at dusk is dark and even. One line differs in each shader, and a test checks both were found.
- **Lean and gusts:** the lean is the wind across the view over 8.5 m/s, at most 1.2 (50° from upright), and the fine
  layers, which fall slower, lean up to 1.8 times as far. The wind swings between its mean and the reported gusts
  (`WeatherLive.gust`, a gust every twelve seconds or so, some missed), a whole number of swings to the hour so the
  clock's wrap is no jump.
- **The rate** is the report's rain and showers for its last 15 minutes times four (or its total precipitation, if
  that is more). Where the report has none, because the kind was picked in Settings or the code speaks for the hour
  before, a standard by the code: drizzle 0.15, 0.3 or 0.6 mm/h for light, moderate or dense; rain 1.2, 4 or 12; a
  thunderstorm 6, or 15 with hail (`Conditions.rate`).

### Snow (`WeatherLive.snow`, `snowVeil`, `snowShader`)
- The shader is the one snow always had, five depths of flakes, with three things given to it: a flake's size, the
  share of cells that hold a flake, and how far the snow has fallen and drifted (added up on the CPU, so a change of
  speed or wind moves nothing at once).
- **Size by temperature:** 0.55 of the old flake at −12 °C and colder, 0.7 at −6, 0.9 at −2.5, 1.3 at +0.5 and warmer,
  after the sizes Rain on Glass uses (`GlassWeather.flakeSize`, Stewart et al. 2015: 2 mm crystals in hard cold, 8 mm
  wet clumps at freezing), drawn over a narrower range than the true one, since a true 2 mm flake at this scale is
  less than a pixel. No flake is drawn smaller than 0.65 pt. Fall speed goes with size: 0.72 of the old at −12 °C,
  1.3 times it at +0.5.
- **Amount by rate:** 0.45 + 0.5·log10(rate / 0.1 cm/h), between 0.3 and 1.4, times 1.45 − 0.45·size: the same snow
  as smaller flakes is more of them.
- **The veil** is a table: 0.12 at 0.1 cm/h, 0.22 at 0.5, 0.32 at 1.5, 0.45 at 4, 0.55 at 8 and beyond (the codes gave
  0.22, 0.28 and 0.35). It is a look and not a measurement: observers grade snow by visibilities of a kilometre and
  less, and the mock-up drew that, which hid the hills in the same white at every rate (Dave: "not as the mock-up
  showed it").
- **Snow that reports no temperature** (Settings' Snow, whose report says 15 °C) is drawn at −2 °C. The standard rates
  are 0.3, 1.2 and 3 cm/h for light, moderate and heavy.
- **Against the snow it replaces** (rendered at one snow depth, 2026-12-08): flurries leave the far ridge clear where
  the code's light snow hazed it and fell as thickly as moderate; moderate snow at −3 °C is close to what it was;
  heavy wet snow has plainly bigger flakes and a nearer horizon; powder at −12 °C is plainly finer. I judged it better
  at every rate I rendered, so snow goes by its rate, not by the flake's size alone.

### Haze (`WeatherLive.air`, `hazed`, `through`)
- **The mapping.** The reported visibility is drawn doubled (Dave's pick: reports run low, 22 km on an ordinary day,
  which drawn straight was hazier than Weather had ever looked). The air's extinction is Koschmieder's 3.912 over
  that distance, per km. 40 km reported is 0.049, the 0.05 Weather always drew, so 40 km and beyond is clear air.
- **On the ground** it is the ground shader's own haze (`u_haze`, which was fixed at 0.05), so it works by each
  ground's own distances and costs nothing: 0.089 at 22 km, 0.196 at 10 km, never more than 0.2.
- **In the sky** it is drawn into the sky's bake, once a minute on the CPU (`SkyLight.bake(haze:)`), not in the
  shader: each pixel goes toward its column's light at the horizon low down and its own light brightened higher up,
  with up to half the colour taken out (a tenth at the horizon, so a low Sun's haze stays gold), by how much hazy air
  the line of sight crosses (a 1.2 km deep layer). Where that would be brighter than the bake can hold, it is dimmed
  whole, not clipped colour by colour, which turned the glow white.
- **The Sun's disc, the Moon and the stars** dim by the same air (`through`), and the **cumulus** fade into the haze
  sooner with distance (their `a_far`).
- **Meeting fog.** Fog at a kilometre is drawn far thinner than a kilometre's visibility is, so haze cannot go on
  thickening down to it. From 10 km reported the ground's haze hands over to mist (`u_fog`, by fog's own curve,
  1.6 − 0.4·log10(metres)): at 1 km the haze is back at 0.05 and the mist is 0.4, which is exactly how fog is drawn at
  1 km. A test checks that what is left of a hill 3 km and 10 km off never grows as the visibility falls. What still
  changes when the code turns to fog is fog's own sky (its low deck) and its banks in the valley, by the 4 s crossfade
  every change of kind has.
- **Only in dry weather.** In rain, snow and fog the reported visibility is their own doing, and they draw it
  themselves; haze stays at clear air there.
- **Why the mock-up's haze cost 0.15 ms under cloud:** it paled the sky in the sky's shader, two more reads of the sky
  and the arithmetic for every pixel of sky. Baked, it costs the frame nothing (Cost, below).

### A mostly cloudy sky (`Conditions.brokenSky`, `brokenLook`; `WeatherLive.layerCover`, `layerClouds`, `softEdged`)
Built on the photographed sky's broken layer (`PhotoSky.Look.cover`; `docs/weather/skies.md`, For the mostly cloudy
sky), so it needs the photographed skies offered too: without them (`weather.without.skies`) the sky is today's.

- **Which skies.** Codes 2 and 3 whose **lower cloud** is under 95% of the sky. Lower cloud is the report's low and
  middle cloud together, `1 − (1 − low)(1 − mid)`, and never more than its whole cover; a report without them (a pick
  in Settings, the cover pin) counts all its cloud. How much layer there is runs from 0 at 50% to 1 at 95%
  (`brokenSky.layer`). A code 3 under 95% is drawn as partly cloudy weather is (cumulus, cirrus, stars) with the layer
  behind; from 95% it is the overcast kind, untouched. The cumulus are as many as the lower cloud asks, by the count
  partly cloudy always used. Low and middle cloud are the two numbers this look adds to the report's request (17
  in place of 15, 1.7 calls in place of 1.5); a pick or the cover pin needs neither.
- **Nothing at 50%.** The photographed sky opens its layer where the photograph is brighter than a level it takes
  from the cover it is asked for. The cover asked is not the share wanted: with a soft edge cloud shows from well
  above that level, so the covers were measured. Sixteen covers from −4 to 0.95 were rendered at noon in December and
  in June, and the share of the sky's pixels (the top 42% of the picture) that the layer changed was counted, by 10
  of 255 and by 40, the two averaged: 0 at −1.2, 0.02 at −0.9, 0.09 at −0.6, 0.23 at −0.4, 0.42 at −0.2, 0.57 at 0,
  0.65 at 0.2, 0.73 at 0.5, 0.80 at 0.95 (the cumulus in front hide the rest). `layerCover` is the table of covers at
  which that share is 0.8 of the layer wanted, and at no layer it asks for −1.9, where the level is under anything
  the photograph holds: nothing is drawn. The table belongs to this edge and these lines of `PhotoSky`'s: change
  either and it wants measuring again.
- **A soft edge.** The photographed sky's broken layer came with an edge 0.12 of the photograph's structure wide, and
  every patch was one flat grey with a bright line round it. `softEdged` rewrites that one expression in the sky's
  shader source to 0.55 wide (from nothing 0.35 above the level to all of it 0.2 below), so a patch is thin and
  white at its margins and grey only in its core. It is done to the source text, as `veiled` is, so
  `WeatherSkies.swift` is untouched; a test fails if the expression it looks for is no longer there. The two lines
  of `addSky` that dressed the sky in a photographed one and in the veil are now `dressSky`, so that the same
  dressing can be done again when a layer comes or goes.
- **Thin, then thicker** (`layerClouds`): the layer's thickness runs 0.5 to 0.9 and how much of a deck it is lit as
  0.15 to 0.4, so a little of it is white heaps and most of it is nearer the grey of the deck it becomes. The
  shader's own cover is only ever above 0 (0.01 at no layer), which is what has it draw a layer at all.
- **No uniform added.** The broken sky's shader has the 30 it came with, and the land's is not touched.
- **The light.** The scene keeps how much layer is drawn just now (`layer`) and eases it to the report's with the
  20 s time constant the photographed sky eases its own cover by; while it moves the light is set again each frame
  (0.07 ms more of CPU a frame for about three minutes after such a report). Under the layer the ground's light is
  more even by 0.55 of it (`shade`), on top of the 0.2 of the cover that partly cloudy always had. A low Sun's light
  on the layer is washed of its colour by 0.4 to 0.9 (times the 0.75 a deck's is): left as a thin deck's it was the
  rust-brown at sunrise and maroon at sunset that the overcast sky was cured of.
- **It comes and goes in place** (`relayer`, `dressSky`, `settle`). Up to half the sky of lower cloud the sky wears
  the shader it always did and costs what it did. A report that first has a layer gives the sky's own sprite the
  photographed sky's shader, with the layer at nothing, and it eases in from there; a report with none again eases
  it out, and when the last of it has gone the sprite gets its shader back. Nothing is built again either way, so
  the cumulus stay where they are: more of them form, or the oldest dissolve, as with any change of cover. Only
  crossing 95% builds the scene again with a 4 s crossfade, as another kind of weather does: the solid deck is the
  overcast kind, with no cumulus and no stars.

### High cloud as a veil (`WeatherLive.veil`, `veilLight`; `veilLight(under:)`)
Under a mostly cloudy sky only (codes 2 and 3 with `cover` and the skies offered), so a partly cloudy sky's cirrus
with the look hidden or left out is the cirrus it was, and a code 2, whose high cloud is under 80% by definition,
is not changed by it at all.

- **No shader of its own.** It is the sky's own cirrus, asked for more cover than its streaks ever had and lit less.
  The cirrus draws wherever its noise is over `1 − u_high`, and a report's high cloud was only ever 0.7 of its share
  there, so at most 0.7: bold streaks with blue between. `veil` runs it on from 0.56 at 80% high cloud to 1 at 100%,
  where the streaks have closed into one sheet with the noise as its fibres. Lit as the streaks are, that sheet was
  a blank white sky with blue slashes in it (rendered, and it is what a code 3 of high cloud first looked like
  here): the streaks are lit as wisps, each far brighter than the sky round it. So `veilLight` turns the cirrus'
  light (`u_highCol`) down by how much of it is drawn, to 0.3 by 0.78 (90% high cloud) and from there on.
- **Round the Sun.** The cirrus is also about 30 times as bright beside the Sun as away from it, and a sheet of that
  with the Sun in the view burnt out a third of the sky. While the Sun is up and within about 55° of the way the view
  faces, the veil is lit a tenth as brightly again (`glare`): a glow round the Sun, the fibres across the blue. After
  sunset that is off again, and the sheet is lit from below as the cirrus always was.
- **It eases** with the cirrus (the 20 s every report's numbers ease by), and the light follows the cirrus as it is
  drawn, set again for each thousandth of it: in a movie of a report going from 60% high cloud to 100% (75 s at
  15 fps) the sky's mean brightness never steps by more than 0.52 of 255 from one frame to the next.
- Two numbers and no uniform: the sky's shader, and the broken sky's 30, are as they were.

### Sunshine and showers (`Conditions.showery`; `WeatherLive.burst`, `gush`, `bowShows`, `bowShader`; `addBow`, `showBow`)
Rain by a showers code, while `showers` is offered together with rain by its rate and the photographed skies; with
either of those left out a shower is the rain it was. It is still the rain kind of weather, so the streaks, the
sheets, the lean and the gusts are rain's by its rate (above). What showers change:

- **The sky** is the mostly cloudy sky's broken layer (`brokenSky`), with the lower cloud held between 60 and 80% of
  the sky whatever the hour's report gives, since a model's hour of showers is often "100% cloud" and showers fall
  from broken cloud. The layer is thicker than a dry one (thickness 0.5 to 1.5 against 0.5 to 0.9), so its cores are
  the grey of rain cloud. The cumulus are as many as partly cloudy has for that cover, and where a dry sky has one
  tower at most, now and then, a showery one has up to three. The shader is the broken sky's with both rewrites, the
  soft edge and the veil's grey, and still 30 uniforms. The stars show in the gaps by night.
- **Bursts and lulls** (`burst`): the rain's rate is the report's times 0.2 in a lull and up to 2.5 at a burst's
  hardest, by the scene's clock: five minutes from lull to lull, the burst coming on from 36 s to 126 s, hardest to
  150 s, easing to 255 s. The six bursts of a half hour are 1, 0.55, 0.8, 0.45, 0.95 and 0.65 of the hardest, so the
  hour's mean is 0.9 of the report's rate. Twelve to the hour, so the clock's wrap is no jump. The rate still eases
  on the rain's own 20 s, so the fastest it changes is under half a percent of its range in a quarter second.
- **The veil** is 0.3 of steady rain's at the rate falling just now: a shower falls from one cloud with sunlit hills
  beyond it, where steady rain fills the whole view.
- **The light**: 0.15 of even light for the cloud (steady rain has 1), plus the layer's 0.55 as on a dry day, plus
  0.3 of the burst, the cloud that rains being over the Sun. The burst's share is taken in fiftieths, by the clock
  alone, so the light is the same at any frame rate; each step is set as it comes, about one a second while a burst
  comes on.
- **The rainbow** (`bowShader`) is one more sprite, added to the picture between the land and the rain, in showers
  only, and hidden whenever there is no bow to see, so it costs nothing then. For each pixel it takes the angle from
  the point opposite the Sun by the sky's own lens: the primary's colours from 40.3° (violet) to 42.5° (red), 0.2 of
  white inside it falling off over 13°, nothing between the bows (Alexander's band is the picture as it is), and
  the secondary from 50.3° to 53.7° with its colours reversed, at 0.4 of the primary and only in a shower of 1.6 mm
  an hour and up, whole from 6. It is drawn where there is rain to make it: not on ground nearer than the rain (the
  land's own depth map, as the land's haze reads it), and stronger and weaker in patches that drift with the
  cumulus. `showBow` sets how bright it is, each frame: the Sun's colour, times 0.085 at most, times how far the Sun
  is above the horizon and under 42° (sin 42° is 0.669; it fades from 0.6), how far the point opposite it is ahead of
  the view, how much is falling (whole from 1.5 mm an hour), and `bowShows`: 0.3 through the lull and the burst's
  onset, rising to 1 between 135 s and 210 s as the burst eases off, and back by 300 s. Every one of those moves over
  a minute or more.
- **Another sky than steady rain's:** a report that turns rain to showers or back builds the scene again with the
  4 s crossfade, as another kind of weather does. Within showers, another rate or cover eases in.
- **When a rainbow stands.** Reckoned from the Sun's path at 40° N, as how much of the arc above the horizon falls
  inside the view (64° wide, facing that day's sunset) while the Sun is between 10° and 42° up in the east: none in
  December; a sliver at the right edge for twenty minutes in January and November; from February to October two to
  three hours of the morning, from when the view turns (06:55 at the equinoxes, 05:35 in June, standard time), the
  whole arch in view at some point from April to August. The renders above agree where they were made; the rest is
  the reckoning, and near the end of each window the bow is low on the hills and hard to see.

### The report
- Rain and snow by rate keep the report's rain, showers, snowfall, precipitation and gusts (and the temperature in
  snow) through `drawn(_:)`, only in weather that is falling and only while the look is offered: a dry day's report
  that differs in those alone is still no change.
- **Low and middle cloud** (`cloud_cover_low`, `cloud_cover_mid`; `Conditions.lowCloud`, `.midCloud`, nil where a
  report has none) are asked for in the same one request, only while `offers(.cover)`, for the mostly cloudy sky's
  lower cloud. Open-Meteo counts a request by its numbers, a tenth of a call for each beyond ten:
  the fifteen it always asked for are 1.5 calls, the seventeen are 1.7.

## Settings and stored values
No new rows. `weather.lock` keeps its meanings, 0 to 8, and while the mostly cloudy sky or the showers are offered its
menu has two more picks after them: **9, Mostly cloudy** (code 2 at 75% cover) and **10, Showers** (code 81 under 70%,
at the standard 4 mm an hour of a moderate code). Both are listed while either look is offered; a pick whose own look
is left out draws what that report always did. A 9 or 10 stored and then read with the looks hidden is held to the
menu's last pick, Thunderstorm, as any knob's value is held to its range. `weather.rate`, `weather.temperature`,
`weather.visibility`, `weather.cover`, `weather.high` and `weather.shower` are the pins above, read only while a look is offered and
written by nothing in the app.

## Cost
Per frame at 3024 × 1964, `weatherLiveLooks` on 2026-12-08: medians of three, a debug build, other sessions at work on
the Mac. "Off" is `unfinished` unset, the pictures as they were.

| Look | CPU ms off → on | GPU ms off → on |
|---|---|---|
| Clear, 22 km | 0.45 → 0.43 | 0.45 → 0.39 |
| Clear, 8 km | 0.45 → 0.45 | 0.38 → 0.38 |
| Clear, 8 km, low Sun | 0.41 → 0.46 | 0.37 → 0.40 |
| Partly cloudy, 12 km | 0.56 → 0.53 | 0.62 → 0.59 |
| Overcast, 5 km | 0.41 → 0.40 | 0.47 → 0.48 |
| Clear night, 12 km | 0.40 → 0.45 | 0.54 → 0.55 |
| Drizzle, 0.2 mm/h | 0.55 → 0.54 | 0.81 → 0.96 |
| Rain, 2 mm/h | 0.52 → 0.64 | 0.81 → 0.96 |
| Rain, 8 mm/h | 0.63 → 0.58 | 0.80 → 0.95 |
| Rain, 25 mm/h | 0.54 → 0.57 | 0.81 → 0.95 |
| Thunderstorm, 16 mm/h | 0.63 → 0.60 | 0.80 → 0.95 |
| Snow, 0.5 cm/h at −8 °C | 0.65 → 0.57 | 1.13 → 1.11 |
| Snow, 4 cm/h at +0.5 °C | 0.60 → 0.53 | 1.14 → 1.12 |

- **Haze costs the frame nothing**, clear or cloudy: no shader changed and no uniform was added (the sky's shader
  has 29 and room for one more, `docs/weather.md`). The differences above are the run's noise.
- **Rain costs 0.15 ms more GPU** at every rate (a fifth layer and the sheets' noise). It is a second shader source,
  chosen as the scene is built, so rain while hidden runs the shader it had. The rain and snow rows were measured
  again after the last change (the veil's grey, the sheets' lean), the dry rows before it; the CPU column moves by
  0.1 ms from run to run with other sessions at work.
- **The mostly cloudy sky, the veil and the showers**, medians of three on 2026-12-09 with the skies, the wind, the
  places and the other looks all on, the Mac busy (a load of 7 to 10), a debug build:

  | Look | CPU ms | GPU ms |
  |---|---|---|
  | Code 2 at 70%: today's partly cloudy | 0.54 | 0.61 |
  | the same, mostly cloudy (55% and 70% alike) | 0.56 | 0.89 |
  | Code 3 at 90%: today's overcast | 0.44 | 0.51 |
  | the same with the photographed deck alone | 0.45 | 0.60 |
  | the same, mostly cloudy | 0.57 | 0.86 |
  | the same, by night (stars in the gaps) | 0.60 | 0.99 |
  | Code 3, all of it high cloud: the veil | 0.56 | 0.72 |
  | the veil over a broken layer | 0.62 | 0.90 |
  | Code 81 at 4 mm/h: today's rain | 0.43 | 0.85 |
  | the same, rain by its rate without the showers | 0.45 | 1.14 |
  | the same, showers in a lull | 0.61 | 1.49 |
  | the same, showers in a burst | 0.64 | 1.47 |
  | the same, with the rainbow | 0.60 | 1.72 |
  | the same, with the rainbow and without the wind or the haze | 0.60 | 1.55 |

  The broken sky is the photographed sky's own broken shader, 0.3 ms more than the sky it replaces; the cumulus under
  a code 3 or in showers are 0.1 to 0.2 ms of CPU; the rainbow's sprite is 0.2 ms of GPU while there is a bow and
  nothing while there is none. The veil is the sky's own shader with its cirrus over all of the sky, 0.1 ms more than
  under its streaks (0.63 at 75% high cloud). A sky of up to half the cloud wears the shader it always did and costs
  what it did. While a layer or a veil eases to a new report the light is set again as it goes, 0.07 ms more of CPU
  a frame for about three minutes. Building the scene took 329 to 356 ms with these looks, as it does without (301
  to 340 ms in the same run), the first frame 8 to 14 ms.
- **Snow costs the same**, and so does the sky's and the ground's second source: one `mix` more in the sky's veil,
  one fewer in the ground's.
- **Building the scene** took the same with the looks on as off (309 to 348 ms in this debug build either way, the
  first frame 6 to 10 ms). The first sky is baked on the main thread as it always was; with haze it marches 128 more
  rays, one for each column's horizon, beside the 12,288 it had.
- Not measured: a release build, and `LIVE_COST` on the desktop (it takes over the desktop).

## Shortcuts
- `ponytail:` the rain's gusts are one swing of the wind for the whole sheet, by the clock. The wind on the land
  (`docs/weather/wind.md`) draws gusts as bands crossing the grass; with both on, the rain and the grass agree in the
  wind's direction, mean and gusts but not in the moment a gust arrives.
- The thunderstorm's veil is the one it had whatever its rate (above): a storm at 30 mm/h hides its hills no more
  than one at 6.
- The veil's grey is the deck's times 1.7, a figure fitted to noon. Through a thick veil a faint spot of the sunset
  still shows in the notch of the hills where the Sun goes down.
- The sky's haze changes at a bake: a report with another visibility bakes the sky again at once and fades to it
  over the minute every bake takes, while the ground eases on its own 20 s.
- Rain and snow restart their pattern once an hour, when the scene's clock wraps, as they always did.
- `ponytail:` the veil of high cloud is the cirrus' streaks closed up and turned down, not a sheet of cirrostratus:
  no halo round the Sun, the Sun's disc as sharp through it as in a clear sky, and from 82 to 88% high cloud it is
  still bright streaks with blue slashes between, on the way from one to the other. A shader of its own, when
  someone minds; the sky's has no uniform to spare for it.
- `ponytail:` a shower's bursts are the whole view's at once, by the clock: every five minutes, the same six
  strengths each half hour. A shower does not arrive from one side or cross the hills as a curtain, and the cloud
  that "rains" is no particular cloud in the sky. The clock is each scene's own, counted from when it was made, so
  two displays, or the desktop and Settings' live copy, can be at different moments of a shower (not tried on two
  displays). Good until someone watches for half an hour; then a field of
  showers that travels with the wind, which the rainbow's patches would follow.
- The rainbow's angles and Alexander's band are the textbook figures (Descartes' 42° and 51°), from memory and the
  mock-up, not read at a source; its colours are three overlapping bands, not a spectrum, and there are no
  supernumerary bows. It is not dimmed where a cloud's shadow would cut it.
- Showers' cloud is held to 60 to 80% of the sky and the layer's covers were measured for a dry layer's thickness,
  not the thicker one showers wear: its share of the sky was looked at, not measured.
- A code 3 that crosses 95% of lower cloud builds the scene again (the solid deck has no cumulus): at 94% a tenth of
  the sky is still blue and the light still partly the Sun's, so that crossfade is a real change of look, smaller
  than the one at 80% it replaces.
- The figures quoted for rain (Atlas 1953's visibility in rain; Marshall and Palmer's drop sizes; Atlas and Ulbrich's
  fall speed) were not read at their sources: the first is the mock-up builder's reading of a thesis that quotes it,
  the others are the standard forms from memory. They set the direction of the tables, not their numbers.

## Still open
- Dave has not seen any of it on the desktop: it is judged from renders only.
- The mostly cloudy sky after sunset is dusky rose to maroon under a layer over most of the sky, and at sunrise a
  dusty brown-rose with the cumulus orange in front. That is the wash at 0.4 to 0.9; more of it is greyer, and
  Dave's eye should set it.
- The veil of high cloud at sunset is one flat colour over the whole sky for about ten minutes at a time (gold,
  then rose): real, and strong. And at a low Sun under 90% cloud the broken layer is dark cores with bright rims,
  thin white outlines round its smallest gaps beside the Sun. Both are for Dave's eye.
- The rainbow is faint on purpose (0.085 of the Sun's colour at its brightest). Real ones are often vivid; one number
  (`showBow`) makes it so, and brings the second bow, drawn but not visible now, into sight with it.
- Showers in December have no rainbow at 40° N with the view facing the sunset: the geometry, not a choice. A view
  that turned to face the bow would be another wallpaper.
- By night the broken layer is only a shade darker than the sky between, lit by the towns' glow at 0.15 to 0.4 of a
  deck's.
- In rain of 8 mm/h and up the veil covers the photographed sky: an even grey, as heavy rain is, but the photograph
  is then seen only in drizzle, light rain, snow and storms.
- Whether Settings should offer how hard it rains (a row beside the Weather menu). Not built: the brief asked for a
  sensible standard for a kind picked by hand.
- Haze by the visibility is drawn under a mostly cloudy sky as under any dry one (the cumulus and the far layer fade
  into it); showers, being rain, leave it out. Looked at in one render at 10 km only.
- A dry code with a visibility under a kilometre (rare: under a kilometre is fog by definition) is drawn as mist under
  whatever sky the code gives.

## Checking it
```sh
./test.sh WeatherLive     # the mappings, hidden while unfinished is unset, a report eases in with nothing rebuilt,
                          # the layer comes from nothing and goes in place, showers burst and lull, where a rainbow stands
./test.sh WeatherT        # Weather's own tests
# Pictures: a file of looks, one a line (the test's comment has the format), each rendered at a pinned moment at
# 40° N 90° W, with looks.tsv giving each picture's SHA-256 and its cost.
WEATHER_LIVE_LOOKS=<looks.txt> SNAPSHOT_DIR=<dir> ./test.sh --filter weatherLiveLooks
```
- **Hidden means unchanged:** thirty looks (each Settings kind at noon, a low Sun, night and dawn, and reports by code
  with rates and visibilities) rendered with `unfinished` unset before the first change and after the last have the
  same SHA-256, all thirty. Two runs of one build are identical, so the comparison means something. For the mostly
  cloudy sky and the showers, thirty-six more were rendered on main at `002c18a` first (codes 2 and 3 from 30 to 100%
  cover with and without low and middle cloud, showers codes 80 to 82 at noon, on summer and winter mornings, a low
  Sun, dawn and night, snow showers, and Settings' picks): all sixty-six have main's pixels after the last change.
- **The rest of the looks are untouched:** 132 looks rendered with `unfinished` set before these two were built
  (rain, snow, haze, storms, fog and the Settings picks, alone and with the skies and the wind) have the same pixels
  after. With `weather.without.cover` a code 2 at 70% and a code 3 at 85% are the skies' pictures, and at exactly
  50% cover the mostly cloudy sky is the picture it is without the look.
- **The layer's first appearance** was looked at at 50, 51, 52, 53, 55, 58 and 60%, and through a movie of a report
  going from 52 to 90%: nothing at 50, a wisp at 51, and it spreads over two minutes with the cumulus where they
  were. At 15 and at 60 fps the settled sky differs by 0.007 of 255 a pixel (5 at most), and 5, 10 and 20 s into the
  ease by 0.008 at most.
- **The veil** was rendered at 80, 85, 90, 95 and 100% high cloud at noon; at 100% through a December afternoon
  and sunset (twelve times from 12:00 to 17:10), at dawn (07:00, 07:40, 08:30), by night, in June at 13:00, 15:00,
  16:00, 17:00, 18:30, 19:15 and 20:00 and in March at 09:00 and 16:00; over a broken layer at noon, 13:00, 14:30,
  16:10 and 16:35; and on the Illinois fields. At 15 and at 60 fps it is the same picture (1 of 255 at most).
  With the look hidden, and with it left out, a code 2 with 100% high cloud has the cirrus it had (a test).
- **A shower** was looked at through one whole burst as a movie (200 s from a June dawn's lull, the rainbow coming up
  as it eases off): no frame differs from the one 0.2 s before it by more than twice the median, which is the rain
  moving. At 15 and at 60 fps, 100 s in, the pictures differ by 0.57 of 255 a pixel on average (24 at most): single
  streaks, which are in other cells once the rate has eased along two different sets of steps; the clouds, the
  light and the veil are the same (no difference of brightness between the two, 0.001).
- **Where a rainbow stands** was rendered at the stand-in place in June from 05:50 to 08:00 (there from 05:50, gone
  by 08:00), at the equinoxes at 07:45 and 08:45 (the whole arch, then its left half), in December at 08:45, 09:30
  and noon (none), at a low evening Sun and by night (none), and in light and hard showers (fainter in the
  light one; in the hard one, at 12 mm/h in June and September, the second bow could not be made out by eye).
- **Each look alone:** with `unfinished` set and both looks left out (`weather.without.rate`, `.haze`) six of those
  looks have today's pixels again; with rain and snow by rate left out, rain, snow and a storm do (haze stays out of
  them); with haze left out, clear, partly cloudy and overcast days do; and fog has today's pixels with both on.
- **The same at any frame rate:** rain at 8 mm/h after 4 s at 15, 30 and 60 fps differs by 0.015 of 255 a pixel on
  average (7 at most), at 15 and 60 by 0.027; snow at 15 and 60 fps by 0.11 (14 at most, single flakes a fraction of
  a pixel apart).

## With the photographed skies, the wind and the places
`docs/weather/skies.md` and `docs/weather/wind.md`, merged from main on 2026-12-08, and `docs/weather/places.md`,
merged on 2026-12-09 (main at `ca5d4fe`) for the mostly cloudy sky and the showers:
- **Hidden:** the sixty-six looks have main's pixels after that merge too.
- **Nothing moved:** 102 looks with `unfinished` set, and the thirteen of the cost table above, have the pixels they
  had before the merge (the Place menu at its first pick is Fort Ord's ground from the same source).
- **Together and alone** (each looked at): the mostly cloudy sky at 70% at noon, a low Sun, dawn and night, at 90%,
  and showers in a lull, a burst, with the rainbow in June and September, at a low Sun and by night, with everything
  offered and again without the wind and the places. The skies cannot be left out of these: both looks are built on
  them, and without them (or with every look left out) a code 2 at 70% and a showers code have the pixels they have
  with `unfinished` unset. Showers without their own look are the rain by its rate that a rain code of the same
  rate is, to the pixel.
- **On the Illinois fields** the mostly cloudy sky, the showers, the rainbow (its foot fading into the far field)
  and the veil all draw; the sky is two thirds of that picture, so the layer at 90% reads heavier there.
- **On the Sonoran Desert and Thunder Basin**, merged later that night (main at `9a007ec`): the mostly cloudy sky at
  70% at noon and 90% at a low Sun, showers in a burst, with the rainbow and by night, and the veil were each
  rendered once on both and draw; the sixty-six hidden looks have main's pixels after that merge as well.

The first part, rain, snow and haze, with the skies and the wind:
- **The sky** on a grey day is then a photograph, drawn by a shader of its own that shares the veil's line with the
  sky it replaces, so `WeatherLive.veiled` is applied to whichever shader the sky wears, after it is chosen
  (`addSky`). **The land** takes the veil's grey first and the wind's shader is written into that. The test that
  counts the two veiled shaders runs with both on.
- **One wind:** a wind held in Settings → Wind goes into the weather shown before the pins do (`wanted`), so the rain
  leans by it and swings to its gusts (1.6 times it). The moment a gust arrives is still the rain's own (Shortcuts).
- **Together** (`unfinished` set, 51 looks, each looked at): drizzle shows the photographed stratus whole over plain
  hills. At 2 mm/h its structure shows in the top of the sky only. At 8 mm/h and up the veil covers it and the sky is
  an even grey: three quarters veiled at the top of the picture, about what 1.4 km of that rain on the way up to a
  cloud base comes to. Snow keeps the photograph in sight up to 4 cm/h. A storm has its photographed dark base, the
  veil it always had, and streaks by its rate. Mist (a dry code under 10 km) lies under the photographed
  stratocumulus. At a low Sun, dawn, a summer evening and night, rain at 2, 8 and 25 mm/h is dark and even, with no
  pillar. The wind's bands cross the grass under haze and under rain as they do without them.
- **Mine alone** (`weather.without.skies` and `weather.without.wind`): 51 looks have the pixels this branch had
  before either was merged.
- **Hidden:** the thirty looks have today's pixels with both merged.
- **Cost together**, medians of three on 2026-12-08 with the Mac busy (a load of 12 to 14, so every figure runs
  about a tenth high): GPU ms a frame, today's → mine alone → all together.

| Look | GPU ms | CPU ms together |
|---|---|---|
| Drizzle, 0.2 mm/h | 0.98 → 1.03 → 1.15 | 0.45 |
| Rain, 2 mm/h | 0.87 → 1.20 → 1.18 | 0.60 |
| Rain, 8 mm/h | 1.00 → 1.03 → 1.14 | 0.50 |
| Rain, 25 mm/h | 0.86 → 1.14 → 1.28 | 0.50 |
| Thunderstorm, 16 mm/h | 0.87 → 0.98 → 1.12 | 0.47 |
| Snow, 0.5 cm/h at −8 °C | 1.35 → 1.25 → 1.35 | 0.52 |
| Snow, 4 cm/h at +0.5 °C | 1.24 → 1.19 → 1.27 | 0.56 |
| Clear, 8 km | 0.39 → 0.39 → 0.54 | 0.44 |
| Partly cloudy, 12 km | 0.60 → 0.62 → 0.74 | 0.50 |
| Overcast, 5 km | 0.49 → 0.51 → 0.60 | 0.45 |
| Clear night, 12 km | 0.58 → 0.59 → 0.76 | 0.47 |

  Building the scene took the same in all three (305 to 354 ms in a debug build, the first frame 6 to 13 ms).

## Sources and licences
- **Open-Meteo** (the report; credited in Settings → About already). Its licence page,
  <https://open-meteo.com/en/licence>: "API data are offered under Attribution 4.0 International (CC BY 4.0)". Its
  terms, <https://open-meteo.com/en/terms>: "You may only use the free API services for non-commercial purposes."
  Its pricing page, <https://open-meteo.com/en/pricing>, on what a call is: "a request for 2 weeks of data with 15
  weather variables will be calculated as 1.5 API calls". Its docs, <https://open-meteo.com/en/docs>, on the two new
  numbers: `cloud_cover_low`, "Low level clouds and fog up to 3 km altitude"; `cloud_cover_mid`, "Mid level clouds
  from 3 to 8 km altitude"; and on `visibility`: "Viewing distance in meters. Influenced by low clouds, humidity and
  aerosols." Read on 2026-12-08.
- No pictures or other data were added.
