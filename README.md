# Atrium

<img src="docs/images/app-icon.png" alt="Atrium's icon: a skylight onto a glowing nebula" width="128">

Living, animated desktop wallpapers for macOS, 30 of them: a reef tank of real fish and corals, a slow tour through the best real photos of the Solar System and deep space, the real sky above you right now, your live weather and wind, sunlight through leaves from the real Sun, rising heat as a schlieren camera sees it, drifting nebulae, a black hole that bends the Milky Way around it, Saturn's rings in today's sunlight, a pixel-art spaceport where rockets launch and land, a model railway whose trains come and go, and more. It's a menu bar app written in Swift and SpriteKit, with no dependencies.

It's free and open source, for macOS 26 or later on Apple silicon. See it move at **[atrium.show](https://atrium.show)**, [download it](#download), or [build it yourself](#build-from-source) in a few minutes.

## The wallpapers

Pick one to jump to it. Each opens with what it is and two pictures, the first a 12-second loop of it moving, drawn by the app itself (the same loops its cards play on [atrium.show](https://atrium.show)); the rest of its write-up and its other pictures open under **More**. Pictures show the wallpaper alone, with no desktop icons, menu bar or Dock. Every wallpaper has its own page in [Settings](#settings), and the docs in [`docs/`](docs/README.md) cover each in depth: how it works, its settings, cost and ideas for next steps.

<table>
<tr><th colspan="5" align="left"><a href="#nature-and-weather">Nature and weather</a></th></tr>
<tr>
<td align="center"><a href="#fish-tank"><img src="Sources/Atrium/Resources/menu-fish-tank.jpg" width="136" alt=""><br>Fish Tank</a></td>
<td align="center"><a href="#weather"><img src="Sources/Atrium/Resources/menu-weather.jpg" width="136" alt=""><br>Weather</a></td>
<td align="center"><a href="#dappled-light"><img src="Sources/Atrium/Resources/menu-dappled-light.jpg" width="136" alt=""><br>Dappled Light</a></td>
<td align="center"><a href="#rain-on-glass"><img src="Sources/Atrium/Resources/menu-rain-on-glass.jpg" width="136" alt=""><br>Rain on Glass</a></td>
<td align="center"><a href="#wind"><img src="Sources/Atrium/Resources/menu-wind.jpg" width="136" alt=""><br>Wind</a></td>
</tr>
<tr>
<td align="center"><a href="#murmuration"><img src="Sources/Atrium/Resources/menu-murmuration.jpg" width="136" alt=""><br>Murmuration</a></td>
<td align="center"><a href="#aurora"><img src="Sources/Atrium/Resources/menu-aurora.jpg" width="136" alt=""><br>Aurora</a></td>
<td align="center"><a href="#fireflies"><img src="Sources/Atrium/Resources/menu-fireflies.jpg" width="136" alt=""><br>Fireflies</a></td>
<td align="center"><a href="#meander"><img src="Sources/Atrium/Resources/menu-meander.jpg" width="136" alt=""><br>Meander</a></td>
<td align="center"><a href="#ant-colony"><img src="Sources/Atrium/Resources/menu-ant-colony.jpg" width="136" alt=""><br>Ant Colony</a></td>
</tr>
<tr>
<td align="center"><a href="#beehive"><img src="Sources/Atrium/Resources/menu-beehive.jpg" width="136" alt=""><br>Beehive</a></td>
<td align="center"><a href="#jellyfish"><img src="Sources/Atrium/Resources/menu-jellyfish.jpg" width="136" alt=""><br>Jellyfish</a></td>
<td align="center"><a href="#kelp-forest"><img src="Sources/Atrium/Resources/menu-kelp-forest.jpg" width="136" alt=""><br>Kelp Forest</a></td>
<td align="center"><a href="#canopy"><img src="Sources/Atrium/Resources/menu-canopy.jpg" width="136" alt=""><br>Canopy</a></td>
</tr>
<tr><th colspan="5" align="left"><a href="#space">Space</a></th></tr>
<tr>
<td align="center"><a href="#space-tour"><img src="Sources/Atrium/Resources/menu-space-tour.jpg" width="136" alt=""><br>Space Tour</a></td>
<td align="center"><a href="#nebula"><img src="Sources/Atrium/Resources/menu-nebula.jpg" width="136" alt=""><br>Nebula</a></td>
<td align="center"><a href="#galaxy"><img src="Sources/Atrium/Resources/menu-galaxy.jpg" width="136" alt=""><br>Galaxy</a></td>
<td align="center"><a href="#black-hole"><img src="Sources/Atrium/Resources/menu-black-hole.jpg" width="136" alt=""><br>Black Hole</a></td>
<td align="center"><a href="#saturns-rings"><img src="Sources/Atrium/Resources/menu-saturns-rings.jpg" width="136" alt=""><br>Saturn's Rings</a></td>
</tr>
<tr>
<td align="center"><a href="#night-sky"><img src="Sources/Atrium/Resources/menu-night-sky.jpg" width="136" alt=""><br>Night Sky</a></td>
<td align="center"><a href="#earth-from-orbit"><img src="Sources/Atrium/Resources/menu-earth-from-orbit.jpg" width="136" alt=""><br>Earth from Orbit</a></td>
<td align="center"><a href="#pixel-spaceport"><img src="Sources/Atrium/Resources/menu-pixel-spaceport.jpg" width="136" alt=""><br>Pixel Spaceport</a></td>
</tr>
<tr><th colspan="5" align="left"><a href="#color-light-and-pattern">Color, light and pattern</a></th></tr>
<tr>
<td align="center"><a href="#flowing-gradient"><img src="Sources/Atrium/Resources/menu-flowing-gradient.jpg" width="136" alt=""><br>Flowing Gradient</a></td>
<td align="center"><a href="#lava-lamp"><img src="Sources/Atrium/Resources/menu-lava-lamp.jpg" width="136" alt=""><br>Lava Lamp</a></td>
<td align="center"><a href="#schlieren"><img src="Sources/Atrium/Resources/menu-schlieren.jpg" width="136" alt=""><br>Schlieren</a></td>
<td align="center"><a href="#turing-patterns"><img src="Sources/Atrium/Resources/menu-turing-patterns.jpg" width="136" alt=""><br>Turing Patterns</a></td>
<td align="center"><a href="#pixel-city"><img src="Sources/Atrium/Resources/menu-pixel-city.jpg" width="136" alt=""><br>Pixel City</a></td>
</tr>
<tr>
<td align="center"><a href="#pixel-railway"><img src="Sources/Atrium/Resources/menu-pixel-railway.jpg" width="136" alt=""><br>Pixel Railway</a></td>
<td align="center"><a href="#pixel-window-seat"><img src="Sources/Atrium/Resources/menu-pixel-window-seat.jpg" width="136" alt=""><br>Pixel Window Seat</a></td>
<td align="center"><a href="#etching"><img src="Sources/Atrium/Resources/menu-etching.jpg" width="136" alt=""><br>Etching</a></td>
</tr>
</table>

### Nature and weather

#### Fish Tank
A bright reef tank of real fish and corals, cut out of photos: a chromis school, tangs, clownfish in their anemone, and soft corals swaying.

| <img src="docs/images/fish-tank.webp" alt="Fish Tank by day, moving: fish schooling over the reef, with light rippling across the sand" width="1600"> | ![Fish Tank under actinic blue](docs/images/fish-tank-actinic.jpg) |
|---|---|
| By day, in Light Mode | Under actinic blue in Dark Mode, its corals fluorescing |

Settings → Fish Tank holds the lighting at daylight or actinic blue whatever the appearance, or switches to actinic blue on a timer at night (10 pm to 8 am unless changed), and sets how full the schools are and whether marine snow drifts.

#### Weather

Real hills under your live local weather, beneath a physical sky with the real Sun and Moon: sunrise and twilight, real clouds drifting the way the real wind blows, rain, snow lying on the ground and the trees, valley mist and lightning.

| <img src="docs/images/weather.webp" alt="Weather at sunset, moving" width="1600"> | ![Weather, a fair winter morning](docs/images/weather-fair.jpg) |
|---|---|
| Sunset from a physical sky, the far ridges gone to silhouettes | A fair winter morning with Follow my local seasons on: the grass gone to straw, under real clouds |

<details>
<summary>More about Weather, and 4 more pictures</summary>

Under overcast, drizzle, rain, snow and storms the sky is a photographed one, drifting on the wind. The view faces today's sunset, and the sunrise at dawn. In Settings, Weather can hold one kind of weather in place of the live report (clear, partly cloudy, overcast, fog, drizzle, rain, snow or a thunderstorm), and with Follow my local seasons on, the grass greens and goes to straw with the year where you are.

| ![Weather, fog](docs/images/weather-fog.jpg) | ![Weather, snow](docs/images/weather-snow.jpg) |
|---|---|
| Fog, with mist lying in the valley | Snow falling, and lying on the hills and the trees |
| ![Weather, overcast](docs/images/weather-overcast.jpg) | ![Weather, a thunderstorm](docs/images/weather-storm.jpg) |
| Overcast, under a photographed sky | A thunderstorm's dark base, with rain |

</details>

#### Dappled Light

Sunlight through a tree onto a warm white plaster wall, from the real Sun where you are, turning golden near sunset.

| <img src="docs/images/dappled-light.webp" alt="Dappled Light at golden hour, moving" width="1600"> | ![Dappled Light on an afternoon](docs/images/dappled-light.jpg) |
|---|---|
| Golden hour, the leaves swaying | A clear afternoon |

<details>
<summary>More about Dappled Light, and 4 more pictures</summary>

Every gap between the leaves is a pinhole camera, so the dapples are images of the Sun, round or stretched by the angle of the light, and crescents during a real solar eclipse. Near leaves cast sharp shadows, far ones melt into soft shade. The tree is a maple, an oak, a beech, a birch, a Japanese maple, bamboo, a palm or a monstera, a new one each launch or the one you pick, in summer leaf, the season you choose or the real one, and it moves as a tree does: the branches still, the twigs bending from them, each leaf turning on its own. Now and then a leaf falls past, or a bird. The wall turns to face the Sun, so the light falls whenever the Sun is up; give it a compass direction instead and the Sun lights it only from that side, with a streetlight casting the dapples the rest of the time. Set Weather to Live where you are and cloud softens the light and the real wind sets how much it moves. Time of day follows the real day and night, goes by Light and Dark Mode, or holds a time. At night the light is a warm streetlight, or faint moonlight at the real phase. The wall can be white plaster, terracotta limewash, clay plaster, whitewashed brick, or lap siding in sage or dusty blue, whose laps shade a line under each board. Or the light can fall on an oak floor; and on any of them it can come through a window, six panes, arched or blinds, where the patch of light stretches as the Sun drops. In Dark Mode the white plaster turns charcoal.

| ![Dappled Light in Dark Mode, on charcoal plaster](docs/images/dappled-light-dark.jpg) | ![Dappled Light during a partial solar eclipse](docs/images/dappled-light-eclipse.jpg) |
|---|---|
| Dark Mode: the same light on charcoal plaster | A partial solar eclipse: every dapple a crescent |
| ![Dappled Light on sage lap siding](docs/images/dappled-light-siding.jpg) | ![Dappled Light on an oak floor, through a window](docs/images/dappled-light-window.jpg) |
| Sage lap siding | An oak floor by a window, just after noon |

</details>

#### Rain on Glass

Drops creeping and running down a rainy window, each a tiny lens showing the street upside down.

| <img src="docs/images/rain-on-glass.webp" alt="Rain on Glass at night, moving" width="1600"> | ![Rain on Glass by day](docs/images/rain-on-glass-day.jpg) |
|---|---|
| Hamburg at night, in Dark Mode | Riomaggiore by day, in Light Mode |

<details>
<summary>More about Rain on Glass, and 2 more pictures</summary>

Behind the glass: ten real places, blurred as a camera focused on the glass sees them (from a wet Hamburg square to a cabin in the snow), or a city's lights far out of focus, in seven palettes. It opens on Hamburg and fades to another of the ten places every ten minutes, or stays on one you pick. Turn on Follow the weather and the glass does what the weather where you are would do to a real window: rain when it rains, drops drying when it stops, fog on humid mornings, snow melting into beads, and fern frost growing across the pane over hours below freezing. Behind the glass it's night in Dark Mode and an overcast day in Light Mode, or the real hour while it follows the weather.

| ![Rain on Glass following the weather: fern frost](docs/images/rain-on-glass-frost.jpg) | ![Rain on Glass following the weather: fogged glass](docs/images/rain-on-glass-fog.jpg) |
|---|---|
| Following the weather: fern frost on a freezing night, over the Cabin | Fogged glass on a gray morning, over the Countryside |

</details>

#### Wind
The live wind around you as thin streaks streaming across the map, in the spirit of the hint.fm wind map and earth.nullschool: a grid of Open-Meteo's hourly forecast, blended from hour to hour, with streaks that speed up, brighten and curl with the real wind, as brush strokes like hint.fm's or comets like nullschool's, over a faint wash of the speed's color. It shows half the continent, or zooms in to your region or your town, over a map at the opacity you choose: the Earth by day or at night, terrain and the sea floor, or yesterday's satellite view with its real clouds (all from NASA), Natural Earth's shaded relief, or nothing, in six jewel-toned palettes. Light Mode draws the same streaks as ink on paper.

| <img src="docs/images/wind.webp" alt="Wind at the continent zoom over the Earth by day, moving: strong wind over the Rockies and off the Atlantic coast" width="1600"> | ![Wind in Light Mode at the region zoom, over the Earth printed on paper](docs/images/wind-light.jpg) |
|---|---|
| Half the continent, over the Earth by day | A region in Light Mode, ink on a pale gray print of the map |

#### Murmuration
Tens of thousands of starlings wheeling over Brighton's West Pier or a marsh pond, flying like the real thing (a published flight model), mirrored in the water and scattering from a falcon. By default a whole evening plays out, from golden hour to the roost.

| <img src="docs/images/murmuration.webp" alt="Murmuration over the West Pier at blue hour, moving: the flock folding over the pier" width="1600"> | ![Murmuration over the marsh pond](docs/images/murmuration-marsh.jpg) |
|---|---|
| The West Pier at blue hour | The marsh pond in the afterglow |

#### Aurora
Northern lights over the snowy Tetons in real aurora colors, eight palettes of them, under the real stars as they stand over the range right now. Like a real display it rests and surges: every 20 to 30 minutes the curtains brighten, their rays sharpen and quicken, then they settle again. Activity in Settings makes the surges rarer or more frequent.

| <img src="docs/images/aurora.webp" alt="Aurora in purple, moving" width="1600"> | ![Aurora in green](docs/images/aurora-green.jpg) |
|---|---|
| The Purple palette at 2× speed, near a surge's peak | The classic green, at a surge's peak |

#### Fireflies

A meadow at night, twinkling with fireflies. It's a real photo of a field running to a treeline, relit for the dark, with mist drifting low over the far grass.

| <img src="docs/images/fireflies.webp" alt="Fireflies over a misty meadow at night, moving" width="1600"> | ![Fireflies under an afterglow sky](docs/images/fireflies-afterglow.jpg) |
|---|---|
| Night, the standard sky | Afterglow |

<details>
<summary>More about Fireflies, and 2 more pictures</summary>

Each firefly is a light seen through a lens: a small bright point far off by the trees, a wider, softer disc up close. No two glow alike. The low ones light the grass around them, now and then one in the grass answers a glow above her, as female fireflies do, and every few minutes a bat crosses the sky.

Settings changes their color (cream, the lemon green of real fireflies, green, amber, or the pale blue of blue ghosts), the sky (night, an afterglow, blue hour, a full Moon over the trees, or the real evening where you are), and whether they glow each in its own time or in waves that cross the field, along with how many there are, the fog, the wind, and the speed.

| ![Fireflies at blue hour](docs/images/fireflies-blue-hour.jpg) | ![Fireflies under a full Moon](docs/images/fireflies-moonlit.jpg) |
|---|---|
| Blue hour | Moonlit |

</details>

#### Meander

A river wandering across its floodplain. It's a simulation, not a film: each bank moves by the bend of the water against it, so the loops grow and shift down the valley, a neck narrows until the river cuts through it and leaves an oxbow lake, and its old courses stay written on the ground behind it. There's a new river each time it loads.

| <img src="docs/images/meander.webp" alt="Meander as relief in Rainforest, moving" width="1600"> | ![Meander as an old map in the inks of Fisk's 1944 sheets, in Light Mode](docs/images/meander-old-map.jpg) |
|---|---|
| Relief, in Rainforest, at 2× speed | Old map, in the inks of Fisk's 1944 sheets, in Light Mode |

<details>
<summary>More about Meander, and 4 more pictures</summary>

It's drawn two ways: as relief, the ground shaded by its height above the water in one color family, the way lidar maps of real floodplains are, or as an old map with each former course in the ink of its age, after [Harold Fisk's 1944 maps](https://commons.wikimedia.org/wiki/File:Ancient_Courses_Mississippi_River_Meander_Belt,_Plate_22_Sheet_06.jpg) of the Mississippi. Each look has four color families, or Random, which slowly repaints the running river in another every ten minutes, and each follows Light and Dark Mode on the same river.

In Settings you can keep the river within the screen or let it wander past the edges, and set its size, its speed, how long old courses and lakes last, and the picture's brightness, contrast, saturation and hue.

| ![Meander as relief in Rainforest, in Light Mode](docs/images/meander-light.jpg) | ![Meander as relief in Amethyst](docs/images/meander-amethyst.jpg) |
|---|---|
| Relief in Light Mode, as ink on paper | Another river, in Amethyst |
| ![Meander as an old map in Salmon, in Dark Mode](docs/images/meander-salmon.jpg) | ![Meander as relief in Survey Blue, with Full view](docs/images/meander-full-view.jpg) |
| Old map in Salmon, in Dark Mode | Full view, in Survey Blue: the river free to wander past the edges |

</details>

#### Ant Colony

A colony of ants digging its nest in a thin tank seen from the side, with your display as the glass. At six in the morning the tank is whole, with a few ants on top of it. Through the day a shaft goes down, branches and opens into rooms, what's dug out piles up around the entrances, and more ants walk in as the nest grows. By the next morning it's finished, and a new one begins.

| <img src="docs/images/ant-colony.webp" alt="Ant Colony in Gel, moving: dark ants walking the pale tunnels of a nest dug in deep blue gel" width="1600"> | ![Ant Colony in Bright Gel, the same nest with rays of light over the lamps in its base](docs/images/ant-colony-bright-gel.jpg) |
|---|---|
| Gel, the standard look, at five in the afternoon: the nest about 70% dug | Bright Gel: the same nest at the same moment |

<details>
<summary>More about Ant Colony, and 5 more pictures</summary>

Each nest is made from the date, so every day's is different, and nothing is downloaded. The digging is fastest early: nearly half is done by noon and three quarters by six in the evening. The ants walk as real ones do, three legs at a time with their feet planted on the tunnel's walls, in short bouts with stops between. Two that meet stop and touch antennae. At the end of a tunnel being dug, one ant digs while others wait behind it, then carries a grain up to the pile by the entrance. When the wallpaper comes back after a while out of sight, the day's digging plays again from a whole tank in a few seconds.

In Settings, Look picks what they dig in: Gel, the standard, a deep blue gel lit from its base; Bright Gel; Sand; White Sand; Earth; or Garden, which is no tank but the ground cut open, under grass and a sky that follows the hour. Either gel comes in seven colors, and Match Appearance is White Sand in Light Mode and Gel in Dark Mode. In the sands, Earth and Garden the ants are harvesters: seeds are dropped on the surface late in the morning and carried down to the first room dug, and in Earth and Garden there's a queen with her brood. Speed runs from 1×, a nest a day beginning at six in the morning, to 8×, a nest every three hours, one after another; the ants walk no faster. Ant size is Small, Medium (the standard) or Large, and smaller ants get a bigger nest to dig. Colony size sets how many ants there are once the nest is done, from half to four times the standard number.

| ![Ant Colony in Sand, red ants in tunnels through dim, warm sand](docs/images/ant-colony-sand.jpg) | ![Ant Colony in White Sand, red ants in tunnels through pale sand](docs/images/ant-colony-white-sand.jpg) |
|---|---|
| Sand, another day's nest at five in the afternoon | White Sand, at three in the afternoon |
| ![Ant Colony in Earth, red ants in dark tunnels through yellow-brown soil](docs/images/ant-colony-earth.jpg) | ![Ant Colony in Gel with Large ants, early in the day: one shaft down from the surface and its first three branches, with four ants in them](docs/images/ant-colony-large.jpg) |
| Earth, at four in the afternoon | Large ants in Gel at nine in the morning: the first shaft and its first branches |
| ![Ant Colony in Garden: a nest in brown earth cut open, under mounds, grass and a blue sky](docs/images/ant-colony-garden.jpg) | |
| Garden, at two in the afternoon: the first picture's nest, in the ground under the sky | |

</details>

#### Beehive

An observation hive behind glass: wooden frames of comb stacked up the screen, edge to edge, with honeybees at work on them. Through the day the comb in the bottom frame is drawn out cell by cell from its top bar by the real clock, filled with honey from the top and capped over in patches, while the frames above hold the combs of the days before, still closing their last caps. At ten at night the next comb's first cells appear and the whole stack slides up one frame over half an hour.

| <img src="docs/images/beehive.webp" alt="Beehive in Amber, moving: honeybees at work across three frames of comb, the day's comb about two thirds drawn out at the bottom" width="1600"> | ![Beehive in New Comb: pale wax, with bees across it and honey along the new comb's edges](docs/images/beehive-new-comb.jpg) |
|---|---|
| Amber, Dark Mode's standard, at three in the afternoon, the bees at 2× speed | New Comb, Light Mode's standard |

<details>
<summary>More about Beehive, and 2 more pictures</summary>

Each comb is made from its date, so every day's is different. The bees are cut from a public domain photo and keep their real, slow pace: most stand still or work at the cells being built, filled and capped, and a few walk. Around six in the morning the foragers walk off the edges of the screen to fly, and around nine at night they come back, so by night the comb is fuller and quieter, with some bees asleep head first in empty cells. When the air where you are turns cold, from your live weather, the bees draw together into a cluster.

In Settings, Look picks Amber, New Comb, Old Comb or Lit from Behind, with New Comb in Light Mode and Amber in Dark Mode as the standard. Speed runs from a comb a day to 8×, and you can set the bees' size, how many there are and how fast they go, hold a time of day, or turn off following the cold. Its page warns that the picture is a honeycomb of open cells, for anyone who finds that uncomfortable.

| ![Beehive in the cold: the bees packed into one cluster across two frames](docs/images/beehive-cold.jpg) | ![Beehive Lit from Behind: honey glowing orange along the edges of the day's comb](docs/images/beehive-lit-from-behind.jpg) |
|---|---|
| At 8 °C outside, six in the evening: the bees clustered | Lit from Behind |

</details>

#### Jellyfish

Moon jellies and crystal jellies drifting and pulsing in a tank, drawn by shaders rather than cut out of photos, at their real sizes and a little under their real pace. Every bell squeezes quickly, opens again slowly and coasts on, its rim flapping a moment behind, and its tentacles trail from where the rim was a moment ago, so a squeeze or a turn runs down them.

| <img src="docs/images/jellyfish.webp" alt="Jellyfish in the lit tank, moving: moon jellies pulsing in blue water" width="1600"> | ![Jellyfish glowing a steady blue on black](docs/images/jellyfish-glow.jpg) |
|---|---|
| The lit tank, Light Mode's standard | The glow, Dark Mode's standard |

<details>
<summary>More about Jellyfish, and 2 more pictures</summary>

Bells nearer or farther than the focus are a little soft, as through a lens. They move as real groups in aquarium tanks do, measured from footage: each pulse a little longer or shorter than the last, the group turning slowly round the tank with its current, and one that bumps into another stops pulsing for a moment and turns away. Look picks moon jellies in a lit blue tank, the same moon jellies glowing a steady blue in the dark (real moon jellies don't glow: this one is made up), or crystal jellies under blue light with their green rings, or follows Light and Dark Mode or day and night where you are, with the lit tank by day and the glow or the crystal jellies by night.

In Settings you can also set how many there are, from half to one and a half times the standard 84 moon jellies or 48 crystal jellies, and how fast they swim.

| ![Crystal jellies under blue light, with their green rings](docs/images/jellyfish-crystal.jpg) | ![Jellyfish in the lit tank at 1.5 times, a crowd of moon jellies](docs/images/jellyfish-crowd.jpg) |
|---|---|
| Crystal jellies | The lit tank at 1.5×: 126 moon jellies |

</details>

#### Kelp Forest

A forest of giant kelp seen from inside it: rope-thin stalks rising in clumps from the sea floor into blue-green haze, a blade on a gas float every few inches up each one, shafts of sunlight coming down through the canopy, and the whole forest swaying together in the swell, dragged by the water rather than springing back. A loose school of blacksmith, small dark fish, holds station among the kelp facing into the current, and turns, fish by fish, when the surge comes round.

| <img src="docs/images/kelp-forest.webp" alt="Kelp Forest level through the forest in teal water, moving: kelp swaying in the swell under shafts of sunlight" width="1600"> | ![Kelp Forest at dusk, dark stalks in deep blue water](docs/images/kelp-forest-dusk.jpg) |
|---|---|
| Level through the forest, teal, Light Mode's standard | Dusk, Dark Mode's standard |

<details>
<summary>More about Kelp Forest, and 2 more pictures</summary>

It's drawn in code, not cut from photos, with the kelp at its real size and the water in colors sampled from real photos, and every load grows a new forest. View looks level through the forest, up into the canopy toward the light, or moves between the two: level for four minutes, then tipping slowly up over 40 seconds, holding there, and tipping back. Look picks teal water, golden water or dusk, or follows Light and Dark Mode or day and night where you are, with teal or golden by day and dusk by night.

In Settings you can also set how big the swell is and how fast it all moves, and turn the fish off.

| ![Kelp Forest looking up into the canopy toward the light](docs/images/kelp-forest-looking-up.jpg) | ![Kelp Forest halfway through tipping up from level to looking up](docs/images/kelp-forest-tipping-up.jpg) |
|---|---|
| Looking up into the canopy | Moving between the two, halfway up |

</details>

#### Canopy

Lying on the forest floor, looking straight up through the trees at the sky. The trees are a real stand photographed from below, with evergreens at its rim, and leaves cut from real scans grow on its twigs: summer's the year round, or, with Follow my local seasons on, through the real seasons where you are: pale in spring, full in summer, turning and falling in autumn, and gone in winter, when the bare broadleaves are lace among the dark green evergreens and their branches swing in the wind.

| <img src="docs/images/canopy.webp" alt="Canopy in midsummer, moving: sunlit crowns rustling round a channel of blue sky" width="1600"> | ![Canopy in early November: the crowns thinning and yellow, a leaf falling, the evergreens showing green](docs/images/canopy-late-autumn.jpg) |
|---|---|
| Midsummer, mid-afternoon | Early November, following the local seasons: the leaves thinning and falling |

<details>
<summary>More about Canopy, and 2 more pictures</summary>

Each leaf and each spray of them rustles on its own in the real wind where you are, harder as it picks up, its gusts crossing the view the way it really blows, while the trunks and limbs hold still until it blows hard. On a still day they keep to a light breeze, so the canopy is never motionless. The sky is the app's physical sky for the real Sun where you are, kept current through the day, and at night the real stars and the Milky Way show through the gaps.

In Settings, Time of day follows the real day and night, holds a time, or goes by Light and Dark Mode, with the day in Light Mode and either dusk or night in Dark Mode; Wind follows the real wind or holds a light breeze, a breeze, a windy day or a very windy one; Follow my local seasons takes the trees through the real year where you are, and with it off Season holds summer's leaves, or spring's, autumn's or winter's, under the real day's Sun and sky.

| ![Canopy in midwinter: bare branches like lace among dark green evergreens](docs/images/canopy-winter.jpg) | ![Canopy at night: the Milky Way and stars through bare branches](docs/images/canopy-night.jpg) |
|---|---|
| Midwinter, at noon | A November night, following the seasons: the Milky Way through bare branches |

</details>

### Space

#### Space Tour

A slow tour through the best real photos spacecraft and telescopes have taken, of the Sun's family and of deep space.

| <img src="docs/images/space-tour.webp" alt="Space Tour: the Pillars of Creation from Webb, moving" width="1600"> | ![Space Tour: Jupiter from Juno, in enhanced color](docs/images/space-tour-jupiter.jpg) |
|---|---|
| The Pillars of Creation, from Webb | Jupiter, from Juno |

<details>
<summary>More about Space Tour, and 4 more pictures</summary>

From the Solar System, 208 photos of 48 worlds: Cassini's Saturn, Juno's Jupiter, Mars Express's Mars, New Horizons' Pluto, Webb's Uranus, Magellan's Venus, the Nile from the space station, down to Saturn's moon Pan and comet 67P, and from the ground too: rover panoramas on Mars, the Apollo astronauts on the Moon, Huygens on Titan, and the last seconds before landing on comets and asteroids, which Settings can leave out. From beyond it, 149 photos of nebulae, star clusters, dying stars, galaxies, deep fields, and the only two black holes ever imaged, from Webb, Hubble, the Roman Space Telescope, ESO, Euclid, the Rubin Observatory, Chandra and the Event Horizon Telescope. Real photos only: no artist's impressions or simulations. Each fills the screen, drifting and zooming for a minute, then dissolves into another world or object, and one you come back to shows you a different photo. The tour is shuffled, or, with Order set to Outward from the Sun, a journey: from the Sun out past each planet and its moons to Pluto and Arrokoth beyond it, then on through deep space from the nearest nebula to the deep fields. Under each name, a line on the photo and two quick facts, moving on to the next two each time you come back. The Sun is today's real Sun and the Moon is tonight's real Moon, both live.

Settings → Show → Photos of tours everything, half from each; only the Solar System or only deep space, where a grid of pictures can hold the tour on one world or one kind of object; or only the planets, the Sun, the Moon or every moon. Framing can show each photo whole instead of filling the screen, and Soften bright photos, on unless you turn it off, dims the few brightest (sunlit ground on the Moon and Mars, Jupiter's cloud tops) toward the rest.

| ![Space Tour: the Nile, Sinai and the Red Sea from the International Space Station](docs/images/space-tour-nile.jpg) | ![Space Tour: M87*, the first image of a black hole](docs/images/space-tour-m87.jpg) |
|---|---|
| The Nile and the Red Sea, from the space station | M87*, the first image of a black hole |
| ![Space Tour: the delta in Jezero crater, from Perseverance](docs/images/space-tour-mars-jezero.jpg) | ![Space Tour: John Young, the rover and the lander at Descartes, Apollo 16](docs/images/space-tour-moon-apollo16.jpg) |
| Jezero crater on Mars, from Perseverance | Apollo 16 at Descartes |

</details>

##### The Sun, live
Every other time the tour comes to the Sun, and every other view while the tour is kept to the Sun, it shows the real Sun as NASA's Solar Dynamics Observatory saw it about an hour ago (two or three in visible light): today's flares, sunspots and prominences, in eight wavelengths, each in its real SDO color, from the gold coronal loops of 171 Å to visible light. Plasma pulses out along its loops, its corona streams away, and now and then one of today's active regions flares or a prominence erupts off the edge. When NOAA's GOES satellites have seen a real M- or X-class flare within the hour, the Sun flares at its brightest active region as it comes on screen, and the caption names the flare.

| ![Space Tour's live Sun in 193 Å, bronze, with a long dark coronal hole](docs/images/sun-193.jpg) | ![Space Tour's live Sun in 304 Å, red, with a prominence erupting](docs/images/sun-304-eruption.jpg) |
|---|---|
| 193 Å, the million-degree corona, with a long dark coronal hole, on November 7, 2026 | 304 Å, the chromosphere, as a prominence erupts |

##### The Moon, live
Every other time the tour comes to the Moon, and every other view while the tour is kept to the Moon, the Moon fills the screen as it is right now from where you are: its real phase, wobble and tilt, from NASA's LRO maps, with shadows along the terminator, earthshine on the dark side, and copper during a lunar eclipse. Choose black, faint real stars or the real sky behind it.

| ![The Moon, a waxing crescent with earthshine](docs/images/the-moon.jpg) | ![The Moon by day, on the Sky backdrop](docs/images/the-moon-day.jpg) |
|---|---|
| A waxing crescent with earthshine, among the real stars | A first-quarter Moon by day on the Sky backdrop, its dark side the sky's own blue |
| ![The Moon in the total lunar eclipse of December 31, 2028](docs/images/the-moon-eclipse.jpg) | ![The Moon beside NASA's Dial-a-Moon](docs/images/the-moon-vs-dial-a-moon.jpg) |
| The total lunar eclipse of December 31, 2028, as it will look | Checked against NASA's Dial-a-Moon (left of each pair) for phase, libration, tilt and tone |

#### Nebula

A unique deep-space cloud on every load, in real nebula colors, dissolving into a new one every few minutes. Its dark dust lanes hide the stars behind them, and Crisp dust lanes in Settings sharpens their soft edges into silhouettes with a lit rim.

| <img src="docs/images/nebula.webp" alt="Nebula, Hubble palette, moving" width="1600"> | ![Nebula, Reflection palette](docs/images/nebula-reflection.jpg) |
|---|---|
| The Hubble palette | The Reflection palette |

<details>
<summary>2 more pictures of Nebula</summary>

| ![Nebula, Planetary palette](docs/images/nebula-planetary.jpg) | ![Nebula, Oxygen palette](docs/images/nebula-oxygen.jpg) |
|---|---|
| The Planetary palette | The Oxygen palette, with Crisp dust lanes |

</details>

#### Galaxy

A spiral galaxy turning slowly, after one of twelve real ones (the Whirlpool, Andromeda, the Sombrero, an edge-on Needle and more) and fitted to your screen, with braided dust lanes, star clusters, pink star-forming clouds and, now and then, a supernova. Every ten minutes it dissolves into another of the twelve, unless you pick one. Close-up fills the screen with its middle.

| <img src="docs/images/galaxy.webp" alt="Galaxy, Whirlpool, turning" width="1600"> | ![Galaxy, Andromeda](docs/images/galaxy-andromeda.jpg) |
|---|---|
| The Whirlpool (M51) and its companion, in colors sampled from Hubble's portrait | Andromeda, steeply tilted, with M32 and M110 beside it |

<details>
<summary>4 more pictures of Galaxy</summary>

| ![Galaxy, Great Barred](docs/images/galaxy-barred.jpg) | ![Galaxy, Milky Way](docs/images/galaxy-milky-way.jpg) |
|---|---|
| NGC 1300, the Great Barred Spiral, with dust lanes along its bar | The Milky Way, seen nearly face-on |
| ![Galaxy, Sombrero](docs/images/galaxy-sombrero.jpg) | ![Galaxy, Needle](docs/images/galaxy-needle.jpg) |
| The Sombrero (M104), a ring of dust round its huge bulge | The Needle (NGC 4565), edge-on, a dust lane down its thin disc |

</details>

#### Black Hole

A black hole and the disc of glowing gas turning around it, seen nearly edge on in front of the real Milky Way, all of it bent by the hole's gravity. The far side of the disc lifts into an arch over the black shadow and its underside shows as a ring below, the side turning toward you is the brighter one, and the stars behind are bent and doubled around the edge.

| <img src="docs/images/black-hole.webp" alt="Black Hole with an orange disc, turning" width="1600"> | ![Black Hole with a white-gold disc, small in a wide sky](docs/images/black-hole-wide.jpg) |
|---|---|
| The orange disc at its standard size, turning at 2× speed | White-gold, small in a wide sky, the Milky Way bent around it |

<details>
<summary>More about Black Hole, and 4 more pictures</summary>

None of that is painted: every pixel's ray of light is bent around the hole, and the disc glows by its temperature, as hot metal does. The sky is [ESO's panorama](https://www.eso.org/public/images/eso0932a/) of the Milky Way with over 100,000 real stars from the [HYG catalogue](https://codeberg.org/astronexus/hyg), which twinkle.

In Settings, pick the disc's heat (orange, white-gold or blue-white), its size from small in a wide sky to a close-up, its brightness, glow and streaks, how fast it turns, and how bright the stars and the Milky Way are. Drift sets the whole sky turning slowly, as if you were circling the hole. A second view, Over the disc, looks from low over a disc that runs out past you: a deck of glowing cloud drifting below, and the hole rising over it.

| ![Black Hole with a blue-white disc at twice the size](docs/images/black-hole-blue-white.jpg) | ![Black Hole close up, the orange disc wider than the screen](docs/images/black-hole-close.jpg) |
|---|---|
| Blue-white, at 2× | The close-up, at 3× |
| ![Black Hole from low over its disc, a deck of glowing orange cloud under the hole](docs/images/black-hole-over.jpg) | ![Black Hole from low over a blue-white disc](docs/images/black-hole-over-blue.jpg) |
| Over the disc, the second view | The same view over a blue-white disc |

</details>

#### Saturn's Rings

Flying just above Saturn's rings: thousands of fine bands running off to a horizon, the planet's shadow lying across them, and the planet rising beside them, banded with its belts and zones and striped by the rings' own shadows.

| <img src="docs/images/saturns-rings.webp" alt="Saturn's Rings, moving: the lit rings sweeping toward the planet as the camera drifts over them" width="1600"> | ![Saturn's Rings from above: the planet striped by the rings' shadows, with the rings around it](docs/images/saturns-rings-from-above.jpg) |
|---|---|
| Along the Planet's Edge, the lit face, drifting at 4× speed | From Above, the planet banded by the rings' shadows |

<details>
<summary>More about Saturn's Rings, and 2 more pictures</summary>

The bands are the rings' real structure, measured by Cassini as stars passed behind them, every 8 km and every kilometer across the A ring, with Voyager 2's measure of how bright they are, and the Sun's angle on the rings is today's. Titan and the five big moons inside its orbit are where they really are, with little Pan in the Encke gap and Daphnis raising its real waves on the edges of the Keeler gap. The camera flies one slow, smooth loop through six views, from looking in at the planet across the rings to 120 km over Daphnis's gap, a lap over the sunlit face and the next over the unlit one, flying through the ring plane beyond the rings to change sides, under the real stars and Milky Way.

In Settings, View can cycle between the views, gliding from one to the next, or hold one, and Face keeps to the lit or unlit side or follows Light and Dark Mode; you can also set the brightness, how bright the stars are, how fast it all moves, and turn the moons off.

| ![Saturn's Rings 120 km over the Keeler gap: Daphnis in the gap, its waves on the gap's edges](docs/images/saturns-rings-daphnis.jpg) | ![Saturn's Rings from the unlit face: the B ring dark, the A and C rings glowing brown, the planet beyond](docs/images/saturns-rings-unlit.jpg) |
|---|---|
| Daphnis Close: the moon in the Keeler gap, raising waves on its edges | The unlit face, where the thick B ring is the darkest |

</details>

#### Night Sky

The real sky above you, always as a night sky: as dark at noon as at midnight, with no Sun in it, so by day you see the stars the daylight hides. About 110,000 real stars down to magnitude 11, each a sharp point on any screen, the planets, the Moon in its true phase and the ISS, over a photograph of the whole sky turned to where it is right now, so the Milky Way and its dust lanes, the Magellanic Clouds, Andromeda and the Orion Nebula are each in their place, and named, as are the constellations and the brightest stars.

| <img src="docs/images/night-sky.webp" alt="Night Sky on a November evening, moving: the center of the Milky Way setting beside a crescent Moon, with the constellations and brightest stars named" width="1600"> | ![Night Sky over Monument Valley's buttes on the same evening](docs/images/night-sky-dusk.jpg) |
|---|---|
| A November evening, looking south: the center of the Milky Way setting beside a crescent Moon | The same sky over Monument Valley, one of the landscapes in Settings |

<details>
<summary>More about Night Sky, and 2 more pictures</summary>

A meteor crosses every minute or so, and more on the nights of the real showers, streaking out of the shower's radiant, which is ringed and named. Settings can stand it on a landscape: a pine ridge, or the real skyline of Monument Valley, the Tetons, Shiprock, Devils Tower or Mount Fuji, worked out from elevation data and drawn at its true size among the stars.

| ![Night Sky from 15° north in May: the Southern Cross and the Carina Nebula low in the south under a full Moon](docs/images/night-sky-tropics.jpg) | ![Night Sky at three in the morning: Orion and its nebula beside the winter Milky Way](docs/images/night-sky-winter.jpg) |
|---|---|
| It follows where you are: from 15° north in May, the Southern Cross, Omega Centauri and the Carina Nebula under a full Moon | Three in the morning: Orion and its nebula, Sirius, the Pleiades, and the radiants of the Taurid meteors |

</details>

#### Earth from Orbit
The globe above your location with the live day/night line, today's real clouds, lightning in storms near you, city lights and the ISS, against the real stars on the far side of the Earth from you. The ground is NASA's Blue Marble for the month, snow and autumn colors and all, and the lights are its Black Marble. The last light before night falls copper on the clouds, and the air is a thin bright line around the edge.

| <img src="docs/images/earth-from-orbit.webp" alt="Earth from Orbit at night, over India" width="1600"> | ![Earth from Orbit by day, over North America](docs/images/earth-from-orbit-day.jpg) |
|---|---|
| City lights across India in the evening, the day going off to the west | Late afternoon over North America, under that day's real clouds |

#### Pixel Spaceport

A pixel-art launch site that never stops, drawn like [Pixel City](#pixel-city) and lit by the same real Sun, seen from the bank across a lagoon. A rocket rolls out of the hangar lying on its transporter, climbs the ramp to the pad and is stood up, then fuels through a count you can follow on the countdown board on the near bank. It lifts off on a cloud of steam and arcs away, shrinking to a spark at the top of its trail. A little over a minute later its booster comes back into view on its entry burn, coasts down, lights its landing burn, drops its legs and lands beside the pad, and a crane carries it off while the next rocket rolls out.

| <img src="docs/images/pixel-spaceport.webp" alt="Pixel Spaceport at sunset, Starship lifting off on a violet flame and a cloud of steam" width="1600"> | ![Pixel Spaceport at sunset, a Falcon Heavy's two boosters landing](docs/images/pixel-spaceport-double.jpg) |
|---|---|
| Starship lifting off at sunset | A Falcon Heavy's two boosters coming home |

<details>
<summary>More about Pixel Spaceport, and 15 more pictures</summary>

- **Eighteen rockets,** each with its own switch in Settings, or pick a fleet from the menu above the switches (Everything, Flying today, Reusable, where every lift-off has its landing, or The Space Race): Falcon 9 and Falcon Heavy, Starship, New Glenn, Vulcan, Electron, SLS, the Space Shuttle, the Saturn V, Gemini-Titan, Mercury-Atlas and Mercury-Redstone from the 1960s, and from abroad Ariane 5 and Ariane 6, Soyuz, Long March 5, Japan's H3 and India's LVM3. They are drawn to one scale, so a Saturn V stands as tall as the pad's tower and a Redstone not much taller than its floodlights; only the three from the 1960s and Electron are drawn a little larger than true, or they would be a line of pixels. The countdown board names the one on the pad.
- **Five of them come back.** A Falcon 9's or a New Glenn's booster lands beside the pad, and a Falcon Heavy's two land side by side. Starship has a pad of its own: its tower's arms lift it onto the mount, and catch its booster when that flies back. A little later its ship comes home too: it falls on its belly, flips upright on its engines and is caught by the same arms. And two and a half minutes after a Shuttle launch its orbiter glides in to the runway along the shore, rolls out behind a drag chute and is towed away. Rockets whose boosters come back and rockets that fly once take turns, so a booster returns after every other lift-off.
- **Each flies as itself.** Ten roll out standing on a crawler (the Shuttle, SLS, the Saturn V, Starship, Vulcan, both Arianes, Long March 5, H3 and LVM3), where the rest lie on a transporter; the Shuttle and SLS leave the thick white trail of their solid boosters; the Saturn V climbs slowly. Each burns what its engines burn: kerosene white-hot and orange, methane a violet flame with white shock diamonds under Starship, New Glenn and Vulcan, solid boosters a brighter white-yellow, and hydrogen a pale blue you can barely see.
- **They stage in view.** Rockets with strap-on boosters shed them near the top of the climb, a Soyuz's four in its cross. Most of the others drop their first stage there: the flame dies, the stages part, and the next lights, a Saturn V's second stage in hydrogen's pale blue. A Falcon 9's booster turns end over end and lights again to fly back, and Starship's ship lights before it lets go of its booster.
- **A tip of the hat:** when a rocket from abroad is on the pad, its country's flag goes up a second pole beside the Stars and Stripes: the French tricolor for the two Arianes, and Russia's, China's, Japan's and India's for the others.
- **Life on the bank:** the flags ripple in the wind, the crowd cheers each lift-off, and every few minutes by day a line of pelicans glides low across the lagoon.
- **How often:** a lift-off every four minutes or so, or anywhere from every two minutes to every twelve with the Launches slider.
- **The light is the real Sun's,** as in Pixel City, and you can choose which way you look or preview a time of day. A night launch lights the night: its whole cloud glows from above as the rocket climbs, the sky glows behind the towers, and a path of light runs down the lagoon. For half an hour after sunset the trail and the high clouds still catch the Sun, glowing pink above a pad already in shadow.
- **All of it is mirrored in the lagoon,** the flames included.
- **It runs to its own clock,** unless you switch on Follow real launches in its Settings: then, in the ten minutes before a real lift-off of a rocket it draws, the next rocket out of the hangar is that one, the board counts the real time down and says LIVE, and it lifts off at the real T−0 (holds hold it; a scrub sends it back to the hangar). The schedule comes from [Launch Library 2](https://thespacedevs.com/llapi) by The Space Devs, a few KB about once an hour, and three times more just before a launch (see Privacy below); off, it makes no network requests. The rockets are drawn after the real ones, without names or logos on them; Atrium isn't affiliated with SpaceX, NASA or any other space agency or launch company.

![Pixel Spaceport's eighteen rockets on the pad, from Electron to Starship](docs/images/pixel-spaceport-fleet.jpg)

| ![Pixel Spaceport by day, the next rocket rolling out of the hangar as a Falcon Heavy's two boosters land](docs/images/pixel-spaceport-day.jpg) | ![Pixel Spaceport after sunset, the trail lit pink above a pad in shadow](docs/images/pixel-spaceport-twilight.jpg) |
|---|---|
| The next rocket rolls out as the last one's boosters land | After sunset, the trail and the clouds still in sunlight |
| ![Pixel Spaceport at night, a Falcon Heavy floodlit on the pad](docs/images/pixel-spaceport-heavy.jpg) | ![Pixel Spaceport at night, a booster on its landing burn](docs/images/pixel-spaceport-night.jpg) |
| A Falcon Heavy on the pad, nine seconds from lift-off | A booster on its landing burn at night |
| ![Pixel Spaceport at sunset, a Saturn V eight seconds after lift-off](docs/images/pixel-spaceport-saturn.jpg) | ![Pixel Spaceport by day, the Space Shuttle seven seconds after lift-off](docs/images/pixel-spaceport-shuttle.jpg) |
| A Saturn V at sunset | The Space Shuttle by day |
| ![Pixel Spaceport by day, an Ariane 5 on the pad with the French flag beside the Stars and Stripes](docs/images/pixel-spaceport-ariane.jpg) | ![Pixel Spaceport at night, SLS lifting off on its two solid boosters](docs/images/pixel-spaceport-sls.jpg) |
| An Ariane 5 on the pad, the tricolor up beside the Stars and Stripes | SLS lifting off at night, its solid boosters either side of its pale hydrogen flame |
| ![Pixel Spaceport by day, Starship on its own pad beside its tower](docs/images/pixel-spaceport-starship.jpg) | ![Pixel Spaceport at sunset, Starship's booster coming down to the tower's arms on a violet flame](docs/images/pixel-spaceport-catch.jpg) |
| Starship on its own pad | Its booster coming back to the tower's arms |
| ![Pixel Spaceport at sunset, Starship's ship swinging upright on its engines](docs/images/pixel-spaceport-flip.jpg) | ![Pixel Spaceport at sunset, Starship's ship coming down into the tower's arms on its engines](docs/images/pixel-spaceport-ship.jpg) |
| Then its ship comes home: the flip | Coming into the same arms |
| ![Pixel Spaceport by day, the Shuttle's orbiter rolling out along the runway behind its drag chute](docs/images/pixel-spaceport-orbiter.jpg) | ![Pixel Spaceport at sunset, a Soyuz lifting off with Russia's flag beside the Stars and Stripes](docs/images/pixel-spaceport-soyuz.jpg) |
| The Shuttle's orbiter home, rolling out behind its drag chute | A Soyuz at sunset, its flag up beside the Stars and Stripes |

</details>

### Color, light and pattern

#### Flowing Gradient

Soft pools of color in twelve palettes, six of them dark with a single glow, each launch opening on its own arrangement along its own paths, drifting from one palette to the next every few minutes on Random and warming and cooling with the Sun, with silk ribbons if you turn them on.

| <img src="docs/images/flowing-gradient.webp" alt="Flowing Gradient in Dark Mode, moving" width="1600"> | ![Flowing Gradient in Light Mode](docs/images/flowing-gradient-light.jpg) |
|---|---|
| The Midnight palette in Dark Mode, with its silk ribbons | The Sunset palette in the watercolor Light Mode |

<details>
<summary>2 more pictures of Flowing Gradient</summary>

| ![Flowing Gradient's Nocturne palette](docs/images/flowing-gradient-nocturne.jpg) | ![Flowing Gradient's Moonlight palette](docs/images/flowing-gradient-moonlight.jpg) |
|---|---|
| Nocturne, one of the dark palettes: indigo with a single glow | Moonlight, navy under one gray glow |

</details>

#### Lava Lamp
Wax that rises up the middle as round heads on stems that pinch off, sticks to the top a while, then sinks at the sides, lit by the bulb below. Seven jewel-tone palettes, with Light and Dark looks.

| <img src="docs/images/lava-lamp.webp" alt="Lava Lamp in Dark Mode, moving" width="1600"> | ![Lava Lamp in Light Mode, Teal palette](docs/images/lava-lamp-light.jpg) |
|---|---|
| Coral in Dark Mode | Teal, in Light Mode |

#### Schlieren

Rising heat as a color schlieren camera sees it, after the photos of Gary Settles, Andrew Davidhazy and Ted Kinsman. Warm air bends light, and the camera turns each bend into a color, so the two edges of every plume glow in opposite colors as warm air rises off a radiator, sways and curls into turbulence, in slow motion.

| <img src="docs/images/schlieren.webp" alt="Schlieren, warm air off a radiator in the dark field, moving" width="1600"> | ![Schlieren, four candles in the dark field](docs/images/schlieren-candles.jpg) |
|---|---|
| Warm air rising off a radiator, glowing in the dark field | Four candles in the dark field |

<details>
<summary>More about Schlieren, and 2 more pictures</summary>

It uses a real fluid simulation of the room's air. Settings swaps the radiator for four birthday candles, one taper or a mug of coffee, offers a dark-field, rainbow, banded or knife-edge filter and eight palettes, which it fades between every ten minutes unless you pick one, and adds the lab's round mirror as an option.

| ![Schlieren, one candle through a rainbow filter after Davidhazy](docs/images/schlieren-rainbow.jpg) | ![Schlieren, a mug of coffee through the knife edge in Light Mode, after Kinsman](docs/images/schlieren-light.jpg) |
|---|---|
| One candle through the rainbow filter, after Davidhazy | A mug of coffee through the knife edge in Light Mode, after Kinsman |

</details>

#### Turing Patterns
Reaction–diffusion, the chemistry Alan Turing proposed for how animals get their spots and stripes. Patterns grow from scattered glowing seeds, then slowly drift from coral to dividing spots to a honeycomb to fingerprint stripes and round again, in six jewel-tone palettes. Patches keep dissolving and growing back in, so it never stops moving, or it can swirl on a slow current instead. The pattern stands up like glaze, lit from the upper left, and in Light Mode casts a soft shadow on the paper.

| <img src="docs/images/turing-patterns.webp" alt="Turing Patterns, fingerprint stripes in Dark Mode, moving" width="1600"> | ![Turing Patterns, coral in Light Mode](docs/images/turing-patterns-light.jpg) |
|---|---|
| Fingerprint stripes in Dark Mode | Coral, glazed like ceramic, in Light Mode |

#### Pixel City

A pixel-art city that follows your clock, the real Sun and the time of year, with windows lighting up through the evening and changing one at a time through the night, and the real stars, Moon and planets after dark, with a meteor now and then.

| <img src="docs/images/pixel-city.webp" alt="Pixel City's Waterfront at dusk in December, moving: neon signs lit, the clock on the tower, lights in the street trees" width="1600"> | ![Pixel City's Foothills on a clear morning in October](docs/images/pixel-city-foothills.jpg) |
|---|---|
| The Waterfront at dusk in December: the signs and the clock lit, lights strung in the bare street trees | Foothills on a clear October morning, its broadleaves turned |

<details>
<summary>More about Pixel City, and 14 more pictures</summary>

Pick a city: the Waterfront, a downtown mirrored in the water with its walls lit from wherever the Sun is, people on its sidewalk, cars, vans and buses on its road, a ferry crossing in front of it and a clock on its landmark tower that keeps the real time; Foothills, a small downtown under snow-capped mountains that hold the last of the sunlight; the Long Bridge, strung with lights across a bay; Hillside Town, tiled houses stacked above a harbor, its lighthouse sweeping the sea after dark; the Overlook, out over a sea of rooftops; or the Airport, across a bay, where airliners land, taxi to the terminal and take off again into the real wind, mirrored in the water. It can move between them by itself, every ten minutes or as often as you set. You can also choose which way you look, so the Sun sets in view or lights the buildings from behind you, and how busy the roads are.

- **The seasons:** the trees follow the date where you are, by a white oak's real calendar moved for your latitude: blossom and new leaf in spring, full leaf through the summer, color in the fall, bare wood in winter (half a year on south of the equator). North of the equator the Waterfront's street trees carry strings of lights through December, and Foothills' snow line climbs and falls through the year above its fields of wheat and corn. Follow the seasons switches it off, and Preview a day of the year shows any date, with that day's Sun, Moon and stars.
- **The weather:** Settings → Weather starts at Clear skies. Follow the weather brings the real weather where you are: rain, which on the Waterfront wets a street that mirrors its lamps and signs, fog that takes the far towers (a bank under the Long Bridge's towers, and one in Foothills' valley), snow that falls and settles on the roofs and sidewalks, and as many clouds as the real sky has. A cloudy day is more and grayer clouds under the same sky, so the sunsets stay. Or pick Cloudy, Fog, Rain or Snow to see one.
- **Neon signs** stand on the Waterfront's and the Overlook's roofs and walls, unlit by day and coming on one by one at dusk: in warm amber, orange and red, or in magenta and cyan, or switched off. The water mirrors them.
- **Pixel size:** Standard, or Fine, a wider city seen from farther off.
- **The light on the water:** the Sun and the Moon each lay a path of glitter toward you, and the ferry and the Long Bridge's freighter leave a wake.

| ![Pixel City's Overlook at night, warm neon signs over a sea of rooftops](docs/images/pixel-city-neon.jpg) | ![Pixel City's Waterfront on a rainy evening, the wet street mirroring its lamps](docs/images/pixel-city-rain.jpg) |
|---|---|
| The Overlook at night, its signs in the warm palette | Rain on the Waterfront, the wet street mirroring its lamps |
| ![Pixel City's Long Bridge at sunset, a bank of fog under its towers](docs/images/pixel-city-fog.jpg) | ![Pixel City's Foothills under snow on a clear morning](docs/images/pixel-city-snow.jpg) |
| Fog under the Long Bridge at sunset, the towers and cables clear of it | Foothills the morning after snow |
| ![Pixel City's Waterfront in October, its street trees in fall color](docs/images/pixel-city-autumn.jpg) | ![Pixel City's Waterfront in April, its street trees in blossom](docs/images/pixel-city-blossom.jpg) |
| The Waterfront's street trees in October | And in blossom in April |
| ![Pixel City's Hillside Town at the Fine pixel size, at sunset](docs/images/pixel-city-fine.jpg) | ![Pixel City's Long Bridge at night](docs/images/pixel-city-bridge.jpg) |
| Hillside Town at the Fine pixel size, the Sun's path on the sea | The Long Bridge at night, strung with lights |
| ![Pixel City's Hillside Town in the afternoon](docs/images/pixel-city-hillside.jpg) | ![Pixel City's Hillside Town at night, the lighthouse's beams turning](docs/images/pixel-city-hillside-night.jpg) |
| Hillside Town in the afternoon | Hillside Town at night, its lighthouse sweeping the sea |
| ![Pixel City's Overlook at sunset](docs/images/pixel-city-overlook.jpg) | ![Pixel City's Overlook at night, neon signs in magenta and cyan](docs/images/pixel-city-neon-cyan.jpg) |
| The Overlook at sunset, its signs still unlit | The Overlook's signs in magenta and cyan |
| ![Pixel City's Airport at sunset](docs/images/pixel-city-airport.jpg) | ![Pixel City's Airport at night](docs/images/pixel-city-airport-night.jpg) |
| The Airport at sunset, an airliner just down | The Airport at night |

</details>

#### Pixel Railway

A model railway in isometric pixel art, grown from the clock: a new layout fades in every few hours, with one to three trains running on loops of track through the countryside, past a station and its town, over level crossings, through a tunnel, and across diamonds and bridges where loops meet.

| <img src="docs/images/pixel-railway.webp" alt="Pixel Railway, American diesel freight in summer, moving" width="1600"> | ![Pixel Railway at night](docs/images/pixel-railway-night.jpg) |
|---|---|
| American diesel freight in summer | The same layout at night |

<details>
<summary>More about Pixel Railway, and 4 more pictures</summary>

Trains that share a loop keep apart by block signals, and steam engines puff smoke as they run. Every few minutes a train leaves by a branch off the edge of the screen and another arrives, crossing from loop to loop on its way. The trains are drawn after the paint schemes of real railroads, in nine eras: American streamliners, steam, the freight of the 1950s as diesels took over, and today's trains, Britain's age of steam and its InterCity diesels, Germany and the Alps under overhead wire, and Europe's high-speed trains and Japan's Shinkansen, where the road goes over the line on a bridge. The Sun is the real one where you are, so the evening light turns golden before lamps, windows and headlights come on at dusk, and so is the season: the crops in each era's own fields grow, ripen and are harvested through the year, the leaves turn and fall on their own days, and snow lies on the ground, the roofs and the firs when there's snow where you are.

Settings picks how many trains run, how often the layout changes and trains come and go, which eras are in it and whether arrivals come from all of them, and previews any day, any time of day and snow.

| ![Pixel Railway, British steam in autumn](docs/images/pixel-railway-britain.jpg) | ![Pixel Railway, Germany and the Alps in snow](docs/images/pixel-railway-snow.jpg) |
|---|---|
| British steam in autumn | Germany and the Alps in snow, under overhead wire |
| ![Pixel Railway, the same American layout in the warm light of a low Sun](docs/images/pixel-railway-golden.jpg) | ![Pixel Railway, the same American layout in winter without snow: corn stubble, green winter wheat and bare trees on grey-green grass](docs/images/pixel-railway-winter.jpg) |
| The same layout in the golden hour | The same layout in winter, before the snow |

</details>

#### Pixel Window Seat

The view from a window seat, in the same pixel art as [Pixel City](#pixel-city): on a flight that never lands, on a slow train, or on the space station, by **Window on** in its Settings.

| <img src="docs/images/pixel-window-seat.webp" alt="Pixel Window Seat over a coast, a city and farmland in the morning, moving" width="1600"> | ![Pixel Window Seat at sunset, looking west over a coast as the lamps come on](docs/images/pixel-window-seat-sunset.jpg) |
|---|---|
| A coast, a city and its farmland in the morning | Sunset, looking west, the lamps coming on |

<details>
<summary>More about the airliner, and 12 more pictures</summary>

From the airliner, the land below is made up as you go and never repeats: ocean with ships and their wakes, coasts with surf and shallows, cities on their grids of avenues, farmland in sections, forest, rivers and highways, mountains that stand up in front of one another with snow on their crests, desert with red rock, dunes and dark blocks of orchard, and country under snow beside a sea of ice. Cloud comes and goes with the land, from a clear sky through scattered cumulus to a solid floor of cloud, and casts its shadows on the ground; now and then a far-off storm flickers with lightning. The Sun, Moon and stars are the real ones where you are, so you fly through your own dawn, day, sunset and night, when the cities turn to webs of orange and white lamps. The land slides past as it does from a real airliner, the near ground quicker than the far, and at a real flight's pace, or anything from half to ten times it in Settings. You can also hold it over one kind of country, pick how cloudy it is, turn the lightning off, sit over the wing or ahead of it, make the window smaller or take it away and have the view fill the screen, and choose which way it faces, so the Sun sets in it.

| ![Pixel Window Seat over mountains in the early morning, forest in the valleys and snow on the far crests](docs/images/pixel-window-seat-mountains.jpg) | ![Pixel Window Seat at sunset over desert mountains](docs/images/pixel-window-seat-canyon.jpg) |
|---|---|
| Mountains in the early morning | Desert mountains at sunset |
| ![Pixel Window Seat over desert, a river with fields along it and a plateau of red rock](docs/images/pixel-window-seat-desert.jpg) | ![Pixel Window Seat over farmland and forest under snow](docs/images/pixel-window-seat-snow.jpg) |
| Desert, with a river and its strip of fields | Farmland and forest under snow |
| ![Pixel Window Seat at night over a city](docs/images/pixel-window-seat-night.jpg) | ![Pixel Window Seat at night, a far-off storm cloud lit from inside by lightning](docs/images/pixel-window-seat-storm.jpg) |
| A city at night, its avenues in orange and white | A far-off storm, lit by its own lightning |
| ![Pixel Window Seat above a deck of cloud with holes in it](docs/images/pixel-window-seat-clouds.jpg) | ![Pixel Window Seat over farmland under broken cloud](docs/images/pixel-window-seat-countryside.jpg) |
| Above a deck of cloud | Farmland under broken cloud |
| ![Pixel Window Seat over a city on a river at midday](docs/images/pixel-window-seat-city.jpg) | ![Pixel Window Seat at night, a city ending at the dark sea](docs/images/pixel-window-seat-coast-night.jpg) |
| A city at midday | Night, where a city meets the sea |
| ![Pixel Window Seat from the seat ahead of the wing, early in the morning over a coast](docs/images/pixel-window-seat-ahead.jpg) | ![Pixel Window Seat with no window, the sunset filling the screen](docs/images/pixel-window-seat-view.jpg) |
| The seat ahead of the wing, early in the morning | No window: the view alone, at sunset |

</details>

Set **Window on** to A train and the seat is in a carriage on a slow scenic line, rolling at 48 km/h (30 mph) through country made up as it goes: farmland with its trees, farms, barns and silos, rows of poplars, lanes, houses and villages, a lake beside the line, mountains, a city, a city across the water, snow and desert, one giving way to the next, or held on the one you pick.

| <img src="docs/images/pixel-window-seat-train.webp" alt="Pixel Window Seat on a train, moving: mountains sliding past at dusk behind a table and its lit lamp" width="1600"> | ![Pixel Window Seat on a train through farmland by day, a barn and its silo beyond the trees, a car on the lane and the Sun's light on the table round the lamp](docs/images/pixel-window-seat-train-countryside.jpg) |
|---|---|
| On a train: the mountains at dusk, from the table and its lamp | Farmland by day, a car on the lane and the Sun on the table |

<details>
<summary>More about the train, and 8 more pictures</summary>

Everything slides by at its own distance, the trees by the track quickly and the far hills hardly at all, behind a line of poles whose wires rise and dip. Now and then a car creeps past on the lane beside the line, and in a city at night a train on the far line. The Sun, Moon and stars are the real ones, and so is the weather: it follows the report where you are, with haze, fog, overcast, rain that streaks the glass, falling snow and thunderstorms. Choose the carriage: a plain window, a sill and a curtain, or a table with a lamp that comes on as it gets dark, its reflection in the glass at night. While the Sun is on the window's side, the window's light lies across the table or the sill and glows through the curtain. Speed runs from half to ten times, and you can turn off the poles, the rain on the glass or the weather, hold the sky at one kind of cloud, or preview any weather and any time of day.

| ![Pixel Window Seat on a train beside a lake, the Sun's glitter on the water, with a sill and a curtain](docs/images/pixel-window-seat-train-lake.jpg) | ![Pixel Window Seat on a train passing a city at night, a train on the far line with its windows lit, the lamp lit on the table](docs/images/pixel-window-seat-train-city.jpg) |
|---|---|
| A lake beside the line, from the carriage with a sill and a curtain | A city at night, a train passing on the far line |
| ![Pixel Window Seat on a train in falling snow](docs/images/pixel-window-seat-train-snow.jpg) | ![Pixel Window Seat on a train in the desert late in the afternoon, the Sun low over red mesas](docs/images/pixel-window-seat-train-desert.jpg) |
| Snow falling over snow country | The desert, late in the afternoon |
| ![Pixel Window Seat on a train in the rain, drops on the glass and the lamp lit under a dark sky](docs/images/pixel-window-seat-train-rain.jpg) | ![Pixel Window Seat on a train in the mountains by day, through a plain window](docs/images/pixel-window-seat-train-plain.jpg) |
| Rain on the glass, and the lamp lit under a dark sky | The plain window, in the mountains |
| ![Pixel Window Seat on a train beside a lake by day, a city on the far shore behind trees, wharves and moored boats, the Sun's glitter on the water](docs/images/pixel-window-seat-train-city-water.jpg) | ![Pixel Window Seat on a train at dusk, a city across the water with its windows and the quay's lamps lit under pink cloud](docs/images/pixel-window-seat-train-city-water-dusk.jpg) |
| A city across the water, behind its shore of trees, wharves and moored boats | A city across the water at dusk, the quay's lamps coming on |

</details>

Set **Window on** to The space station and the window is on the International Space Station. The real Earth turns below at the station's own pace, an orbit every 93 minutes: three quarters of an hour over daylight, an orbital sunset, then city lights, moonlit cloud and the green line of the airglow, and a sunrise.

| <img src="docs/images/pixel-window-seat-orbit-live.webp" alt="Pixel Window Seat in Earth orbit, moving: Greece and the Aegean sliding past under the Earth's curved edge and real cloud, a gold solar array wing reaching out from the window's corner" width="1600"> | <img src="docs/images/pixel-window-seat-orbit-sunrise.webp" alt="Pixel Window Seat in Earth orbit, moving: city lights sliding past in the dark, then the Sun breaking over the Earth's edge and lighting the solar array gold" width="1600"> |
|---|---|
| Earth orbit south of Italy, looking over Greece under the real clouds of November 15, 2026 | An orbital sunrise, at ten times the real speed |

<details>
<summary>More about the space station, and 10 more pictures</summary>

The ground is NASA's Blue Marble and the lights its Black Marble, repainted in the wallpaper's own colors, and a solar array wing lies where the airliner's wing was, gold on one orbit and its dark cells on the next. Look out of the side, ahead or straight down, at half to ten times the real pace, or from the station's Cupola, its dome of seven windows facing the Earth:

- **Into the Cupola.** You float in the module above the dome and look down into it, the ground sliding by in the round window and the six panes around it.
- **From the Cupola.** Your head is in the dome, looking through a fisheye lens: the whole Earth is a disc behind the panes, with the Sun, the Moon and the stars beyond its edge.

The dome is modeled on NASA's photographs of the real Cupola, with its windows at their real sizes. Outside it hang a Soyuz, a Progress, the tip of a solar array and the round window's shutter; set Seat to Clear of it and they're gone. The two switches below work from the Cupola as they do from the window.

Two switches tie it to the real thing. Both are off until you turn them on:

- **Follow the real ISS.** The window looks down on the ground the station is crossing at this moment, in its real daylight or dark. Its position comes from [wheretheiss.at](https://wheretheiss.at) once a minute, and the wallpaper flies on in between. While it's on, Speed is held at the real pace. With it off, the station flies an orbit of its own with the real one's shape, at whatever speed you set, on a track that shifts about 24° west each time round, so no two passes look down on the same country.
- **Today's real clouds.** In place of made-up weather, the cloud is today's: a satellite map of the whole Earth, redrawn every three hours (the one [Earth from Orbit](#earth-from-orbit) shows), so the fronts and storms lie where they really are.

With both on, the window shows roughly what the crew sees out of theirs right now.

| ![Pixel Window Seat in Earth orbit: the Earth's curved edge over Cuba and Florida under made-up weather, the gold solar array wing in the corner](docs/images/pixel-window-seat-orbit.jpg) | ![Pixel Window Seat in Earth orbit at night: city lights, the dark wing and the green line of the airglow](docs/images/pixel-window-seat-orbit-night.jpg) |
|---|---|
| Over Cuba and Florida, with its own weather | The southeastern United States at night, under the airglow |
| ![Pixel Window Seat in Earth orbit as dawn reaches the ground, the land red and orange under the gold wing](docs/images/pixel-window-seat-orbit-dawn.jpg) | ![Pixel Window Seat in Earth orbit over north India by day, the wing's dark cells up](docs/images/pixel-window-seat-orbit-himalaya.jpg) |
| Dawn reaching north India | The same country by day, the wing's cell side up |
| ![Pixel Window Seat in Earth orbit looking ahead along its track over the Mediterranean](docs/images/pixel-window-seat-orbit-ahead.jpg) | ![Pixel Window Seat in Earth orbit looking straight down on the Nile delta, a corner of the solar array below](docs/images/pixel-window-seat-orbit-down.jpg) |
| Looking ahead, toward Italy | Straight down on the Nile delta and Sinai |
| <img src="docs/images/pixel-window-seat-orbit-cupola.webp" alt="Pixel Window Seat in Earth orbit from inside the Cupola, moving: the dark Earth as a disc behind seven windows, city lights drifting across the panes, then the Sun rising over the Earth's edge in one pane and lighting the dome's copper rims" width="1600"> | ![Pixel Window Seat in Earth orbit from inside the Cupola by day: the Earth as a disc behind the round window and six panes, the Sahara in the middle and the Mediterranean coast toward the edge, a Soyuz and a Progress in the pane behind](docs/images/pixel-window-seat-orbit-cupola-day.jpg) |
| From the Cupola: an orbital sunrise, at ten times the real speed | From the Cupola by day, over North Africa and the Mediterranean |
| ![Pixel Window Seat in Earth orbit from inside the Cupola at night: a city's lights in the round window and more in the panes toward the Earth's edge, stars beyond it](docs/images/pixel-window-seat-orbit-cupola-night.jpg) | ![Pixel Window Seat in Earth orbit looking down into the Cupola from the module above: the Nile delta in the round window, desert and sea in the six panes around it](docs/images/pixel-window-seat-orbit-cupola-into.jpg) |
| From the Cupola at night, over the southeastern United States | Into the Cupola, over the Nile delta |

</details>

#### Etching

Old prints, plates, maps, plans, patent drawings, dinosaur skeletons and pages from Leonardo's notebooks, drawn slowly in one unbroken line, the way a two-dial drawing toy draws: the line can never lift, so it draws a picture's outlines first, then shades it with an engraver's slanted hatching, crossed where the picture is darkest, going back along lines it has already drawn to get from one place to the next, and a line it has gone over comes out darker.

| <img src="docs/images/etching.webp" alt="Etching drawing Hokusai's Great Wave on cream paper, the line hatching the wave, moving" width="1600"> | ![Etching: Leonardo's clock spring and its gear from his Madrid notebook, in sepia on parchment](docs/images/etching-parchment.jpg) |
|---|---|
| The Great Wave about 70% drawn on paper, at 32× speed | Leonardo's clock spring and its equalizing gear, on parchment, in the finer line |

<details>
<summary>More about Etching, and 6 more pictures</summary>

There are a hundred pictures:

- **Prints and plates:** Hokusai's Great Wave and three more of his prints, Dürer's Rhinoceros, a plate of Jamnitzer's polyhedra, three etchings by Rembrandt (a windmill, a shell and Six's Bridge), two of Whistler's Thames wharves, a river landscape by Hirschvogel, five wave designs from Mori Yūzan's *Hamonshū*, three of Hollar's shells, Gessner's sea serpent and elephant, Stubbs's horse skeleton, the flea and the ant from Hooke's *Micrographia*, a garden maze, and three geometric patterns from Bourgoin's plates.
- **Leonardo da Vinci:** six machine drawings from his notebook in Madrid, his aerial screw, a walking bear and a wing for a flying machine.
- **Plans and machines:** Palladio's Villa Rotonda, two plates of the Crystal Palace, Tycho Brahe's observatory, Eiffel's Garabit Viaduct, a lake house, machines from Ramelli, Agricola, al-Jazari, Valturio and Perronet, a telescope, a printing press, a pump house, a harbor crane, a locomotive, a steam plow, a Dutch sawmill, a paddle steamer, two ship plans and the timber frames that hold up a stone bridge while it's built.
- **Flying machines and patents:** two balloons, Cayley's flying machine, the patent drawings of the Wright brothers' flying machine, Lallement's velocipede, Zeppelin's airship, Selden's road engine and Holt's crawler tractor, and seven aircraft and a torpedo boat from around the Second World War, from the B-17 to the PBY Catalina.
- **Dinosaurs:** a T. rex skull and a whole T. rex, Stegosaurus, Triceratops, Brontosaurus and eight more skeletons, sea reptiles among them, drawn between 1824 and 1917.
- **Maps:** Crater Lake, Yosemite Valley, Iceland, Norway's Sognefjord, the old courses of the Mississippi, the Pont Neuf from the Turgot map of Paris, and Hevelius's Moon of 1647.
- **Landscapes:** W. H. Holmes's views of the Colorado Rockies and of the Grand Canyon from Point Sublime.

Each is drawn at the line that suits it: a finer line, half the toy's width, for all but nine bold ones, such as Bourgoin's patterns and Leonardo's aerial screw, which keep the toy's own; seven, the Pont Neuf, the Grand Canyon and the Moon among them, are only ever drawn fine.

It draws on cream paper as it comes, or on parchment, a blueprint, the toy's own screen of fine gray powder, an etcher's copper plate, a slate, drafting film with its grid, or a glowing phosphor tube, each in two tones: a light one and a dark one, or amber and green on the tube.

At the speed it comes with, a picture takes from about five minutes to about three hours (the Pont Neuf), about fifty minutes in the middle, and it keeps time by the clock, so it carries on while the desktop is covered or the Mac is asleep. When the desktop comes back, it draws the picture so far again in three seconds, then carries on. When it's finished it stays for at least 30 seconds, then clears to a faint ghost of itself and the next one begins.

In Settings you can pick one picture (the menu lists them by name) or leave it on Random, which can keep to one kind (animals and fossils, machines and buildings, aircraft and ships, maps, or art and patterns); letter each picture's name and maker in its corner; draw every picture with the toy's line or the finer one; speed it up as far as 60 times, or draw one picture a day, begun at sunrise and finished at sunset; have it draw only while you can see it; choose how long a finished picture stays (10 seconds to an hour), and whether it then fades or is undrawn, shading first; turn off the replay; pick the surface and its tone, or have the tone follow Light and Dark Mode or the day and night where you are; show the line wet where the stylus is; and fit the whole picture inside the screen instead of filling it.

| ![Etching: the end of the Crystal Palace's transept, a white line on blueprint blue](docs/images/etching-blueprint.jpg) | ![Etching: Tycho Brahe's observatory of Stjerneborg, a chalk line on charcoal paper](docs/images/etching-chalk.jpg) |
|---|---|
| The Crystal Palace's great fanlight, on a blueprint in its dark tone | Tycho Brahe's observatory, on paper in its dark tone |
| ![Etching: the skull of a T. rex, from Henry Fairfield Osborn's drawing of 1912, a dark line on cream paper](docs/images/etching-trex.jpg) | ![Etching: a four-engined bomber seen from above, from Boeing's design patent of 1935, a blue line on a blueprint's white](docs/images/etching-bomber.jpg) |
| A T. rex skull, from Henry Fairfield Osborn's drawing of 1912, in the finer line | Boeing's 1935 design patent for the bomber that became the B-17, on a blueprint in its light tone |
| ![Etching: Rembrandt's etching of a windmill and the cottage beside it, a dark line on a copper plate](docs/images/etching-copper.jpg) | ![Etching: a curling wave from Mori Yūzan's book of wave designs, a glowing green trace on a dark tube](docs/images/etching-phosphor.jpg) |
| Rembrandt's *The Windmill*, 1641, on a copper plate | A curling wave from Mori Yūzan's *Hamonshū*, 1903, on phosphor in green |

</details>

## Settings

The first time Atrium opens, a short welcome lets you try the wallpapers on your desktop and shuffle between them all (it's in Settings → About → Show Welcome… any time after). Choose Settings… (⌘,) from the menu bar icon. Every wallpaper has a page, laid out like System Settings, with its palettes, photos, sliders, switches and menus. The wallpaper runs live behind the top of its page, so each change shows as you make it. A switch named Preview (a time of day, a storm, a kind of weather) lasts only while Settings is open. General holds Open at Login, how the menu lists the wallpapers (Pictures or Names), Shuffle and Match the lock screen; Power sets the frame rate when plugged in, on battery and in Low Power Mode, and has Lighter drawing on battery; Software Update and About sit beside them.

| ![Settings for Space Tour: the Solar System, deep space or both, and a grid of worlds to hold the tour on](docs/images/settings-space-tour.jpg) | ![Settings for Rain on Glass: ten real places and seven city-light palettes behind the glass](docs/images/settings-rain-on-glass.jpg) |
|---|---|
| Space Tour: everything, the Solar System, deep space, the planets, the Sun, the Moon or every moon, with a grid of worlds to hold the tour on | Rain on Glass: ten real places behind the glass, or city lights in seven palettes |
| ![Settings for Nebula: its palettes and how often a new nebula forms](docs/images/settings-nebula.jpg) | ![Settings for Flowing Gradient in Light Mode: its twelve palettes and how often the colors change](docs/images/settings-flowing-gradient.jpg) |
| Nebula: seven palettes after real nebulae, or Random | Flowing Gradient, in Light Mode: twelve palettes, or Random |

## How it works

macOS has no public API for third-party live wallpapers. This app gives each display a borderless window at the desktop window level (`CGWindowLevelForKey(.desktopWindow)`). That puts it above the system wallpaper and below your desktop icons, on every Space, and it lets clicks pass straight through to the desktop.

It uses public AppKit and SpriteKit APIs only. It uses no private frameworks, makes no changes to system files, needs no SIP changes and doesn't inject code.

Each wallpaper is a SpriteKit scene. Many are full-screen Metal shaders written as `SKShader`s, and whatever can be drawn in code is: skies, water, wax, streaks of wind, starlings, reaction–diffusion, rising heat, and the pixel-art cities and rockets. Photos come in where they beat anything procedural: the reef's fish and corals, and the landscapes behind Weather, Aurora, Murmuration, Fireflies and Rain on Glass, all cut out of permissively licensed photos and relit; the scanned walls, floors and leaves of Dappled Light; Space Tour's photos from spacecraft and telescopes; and NASA's maps of the Earth and the Moon. Live data comes over the network: the weather, the wind, the clouds, the ISS, the Sun and rocket launches.

It's kind to your battery:
- Up to 60 fps plugged in and 30 fps on battery. Wallpapers whose motion is slow run slower where it doesn't show: at 10 to 20 fps on battery, and a few (Wind, Etching, Weather under calm skies) at 30 or less on any power.
- On battery the softest wallpapers also draw at a lower resolution, where it doesn't show (Settings → Power → Lighter drawing on battery).
- In Low Power Mode it freezes on the current frame.
- Rendering pauses whenever the desktop is fully covered.
- If the Mac runs hot, it drops to 30 fps, or 15.
- Settings → Power sets the rate plugged in, on battery and in Low Power Mode (Freeze, 15, 30 or 60 fps, and 120 on a ProMotion display). For a demo on battery, choose Full Speed on Battery in the menu bar.

Measured in October 2026 on a 14-inch MacBook Pro (M3 Max) on battery and otherwise idle, Atrium added about 2 watts to the whole Mac's draw with the busiest wallpapers on screen, and under 1 watt with the calmest: at most about 3% of the battery an hour. While windows cover the desktop, or in Low Power Mode, it adds almost nothing.

The lock screen, and the tint of the menu bar and windows, come from your normal system wallpaper, which Atrium only covers. To match them, turn on **Settings → General → Match the lock screen**: it sets your system wallpaper to a still of Atrium's, taken again when you switch wallpaper, once an hour and as the displays sleep, and puts yours back when you turn it off or quit. One gap: after an Aerial screen saver, the lock screen shows the Aerial's last frame rather than the wallpaper, so pick another screen saver, or set it to start Never in System Settings → Lock Screen.

## Download

**[Download the DMG from Releases](https://github.com/dtanquary/atrium/releases)** (about 775 MB: the photos come with it), open it, and drag Atrium into Applications. It needs macOS 26 or later, on Apple silicon.

It's signed with a Developer ID and notarized by Apple, so it opens like any other app. Until 1.0 the releases are betas, marked Pre-release.

Open Atrium and a short welcome lets you try the wallpapers. After that it lives in the menu bar, with no Dock icon unless Settings is open. Bugs and ideas are welcome in [Issues](https://github.com/dtanquary/atrium/issues).

## Using it

Atrium's icon in the menu bar is a TV with sparkles (✨📺). Use it to:
- **Pick** a wallpaper from the grid of pictures, each named in its corner: the one under the pointer grows and plays a short loop of it. Hold Option as you click and the menu stays open, so you can try one after another. **Customize**, beside the name of the wallpaper on your desktop, opens that wallpaper's page of Settings, and the star after the name makes it a favorite: favorites come first, on rows of their own in the grid and above a line in the list of names, where **Add to Favorites** does the same. To move through them with the arrow keys, by typing a name, or with VoiceOver, set Settings → General → **Wallpapers in the menu** to Names, a list in words.
- **Pause** the wallpaper on its current frame, and **Resume** it. The icon dims while it's paused, a wallpaper you pick meanwhile is held still too, and quitting Atrium ends the pause. While Settings → Power is already freezing it (in Low Power Mode, unless changed), the menu says so in its place.
- Turn on **Shuffle** to move on to a random wallpaper every so often, and choose **Next Wallpaper** to skip ahead. While it's on, the menu says how often under its name; Settings → General sets that (every 5 minutes to every day, or on every unlock) and which wallpapers take part.
- Choose **Previous Wallpaper**, which names it, to go back to the one you had before, whether you changed it or Shuffle did. Choose it again to flip between the two.
- Open **Settings…** (⌘,): a page for each wallpaper, with palettes, sliders and switches that update live, plus General, Power, Software Update and About. Opening Atrium again while it's running opens Settings too, the way in if the icon is hidden behind the notch. **Open at Login** is in General; macOS may ask you to approve it in System Settings → General → Login Items.
- On battery, turn on **Full Speed on Battery** to run as fast as when plugged in. The menu offers it only then, and not in Low Power Mode, which Settings → Power governs.
- **Quit Atrium**.

### Updating and uninstalling

- **Update:** Atrium looks for a new version once a day. When there is one, it opens **Settings → Software Update** once, behind whatever you're doing (after that the menu bar menu offers it), with what's new and **Install and Relaunch**: Atrium downloads the files that changed (about 10 MB when only the code changed, more when a release adds or changes photos, not the whole app again), checks the result is signed by its developer, puts it in place of the old one and reopens. On an account that can't change the Applications folder, it asks for an administrator's password first. Your settings carry over. Turn off **Check for updates automatically** there to look only when you open that page. A copy built from source updates with `git pull && ./build.sh`.
- **Uninstall:** turn off **Open at Login** and **Match the lock screen** in Settings → General (the second puts your own wallpaper back), quit Atrium, and move it to the Trash. To remove its settings and caches too:

  ```sh
  defaults delete com.dtanquary.atrium
  rm -rf ~/Library/Caches/com.dtanquary.atrium ~/Library/HTTPStorages/com.dtanquary.atrium "$HOME/Library/Application Support/com.dtanquary.atrium"
  ```

### Privacy, permissions and network

Atrium has no account and no analytics. The services below are every connection it makes, each only while a wallpaper that uses it is running (on the desktop, or on its page in Settings), apart from the check for updates.

- **Location** (optional). Night Sky, Earth from Orbit, Weather, Dappled Light, Wind, Pixel City, Pixel Spaceport, Pixel Railway, Pixel Window Seat, the live Moon, Rain on Glass following the weather, Flowing Gradient's time-of-day mood, Fireflies' sky when it follows the evening, Canopy's sky, seasons and wind, Beehive while it follows the cold, Etching's screen and Jellyfish's and Kelp Forest's looks when they follow day and night, and Etching when it draws one picture a day, use your location, and the app asks once. If you decline, it guesses your longitude from your time zone and takes 40° north. It's kept on your Mac, and only leaves it rounded to about a kilometer, as the place Open-Meteo forecasts for (and, for Wind's maps, as the tiles it asks NASA for).
- **Network.** Weather, Dappled Light, Rain on Glass and Pixel Window Seat's train (while following the weather), Pixel City (while its Weather is set to Follow the weather, and at its Airport while following the wind), Pixel Railway (for the snow on the ground, while that's on), Beehive (for the air's temperature, while it follows the cold) and Canopy (for the wind, while it follows the real one) fetch from [Open-Meteo](https://open-meteo.com) every 15 minutes, sharing one request, and only while they are following it: Weather held on a kind of weather, or Dappled Light on anything but Live where you are, asks for nothing (unless you click Refresh Now on its page). Night Sky, and Earth from Orbit with ISS tracking on, fetch the ISS position from [wheretheiss.at](https://wheretheiss.at) at most once a minute, and so does Pixel Window Seat in Earth orbit while Follow the real ISS is on. Earth from Orbit fetches a global cloud map from [Live Cloud Maps](https://clouds.matteason.co.uk) only once its cached copy is over 3 hours old (1.5 MB when it has changed), and not at all with Live clouds off; Pixel Window Seat fetches the same map only while its Today's real clouds is on. For lightning, Earth from Orbit asks Open-Meteo for the next day's thunderstorms on a grid around you every 6 hours, and not with Lightning in storms near you off. Space Tour's live Sun, while it's on screen, fetches SDO images from [Helioviewer](https://helioviewer.org) at most every 15 minutes (2048 pixels, 0.25–0.8 MB) or 30 (4096 pixels, 1–2.3 MB, for the close-up and on large displays), keeping the newest two of each wavelength and size on disk. While the Sun is on screen it also asks NOAA's [Space Weather Prediction Center](https://www.swpc.noaa.gov) for the latest solar flare the GOES satellites have seen, at most every 15 minutes (under 1 KB, kept only in memory), so an M or X flare shows on the Sun as it happens. None of them needs an API key. Weather, Dappled Light, Rain on Glass, Beehive, Canopy, Pixel City, Earth from Orbit, Wind and Pixel Spaceport have **Refresh Now** on their Settings pages, which fetches at once: at most every 5 minutes for the weather, 15 for Wind and Earth from Orbit, and 2 for launches. Pixel Spaceport, while Follow real launches is on, asks [Launch Library 2](https://thespacedevs.com/llapi) by The Space Devs for the next few launches: about once an hour, and three times in the last twelve minutes before one it will fly (a few KB each; the free limit is 15 requests an hour per internet address, shared by every Mac on your network, so left to itself Atrium stays well under it). Nothing about you is in the request.
- **Updates.** Once a day, and whenever you open Settings → Software Update, Atrium asks GitHub's API for its latest releases (a few KB). Only when you choose Install and Relaunch does it download anything more: the files that changed since your version, from that release's disk image on GitHub (about 10 MB when only the code changed), or the whole image (about 775 MB) if that can't be done. Turn off Check for updates automatically there to stop the daily look.
- **Wind** asks Open-Meteo for the hourly wind forecast on a grid around you, for the zoom on screen: 96 points for a town or 384 for a region every 6 hours, a day ahead, and 1,457 for half the continent twice a day, two days ahead. Open-Meteo counts each point as one of its free 10,000 calls a day per internet address, so that is 384, 1,536 or 2,914 a day; Wind keeps count of its own and stops itself at 8,000. The last reply for each zoom stays on disk, so it works offline. With an Earth background it downloads NASA's imagery tiles for the view from [GIBS](https://nasa-gibs.github.io/gibs-api-docs/) once and keeps them: about 1–2 MB for most maps, up to 7 MB at night for half the continent, and a fresh 1–2 MB a day for the satellite view.

## Build from source

You need macOS 26 or later on Apple silicon, and Xcode 26 or later or its command line tools (Swift 6). It's developed and tested on macOS 27.

```sh
git clone https://github.com/dtanquary/atrium.git   # about 1.3 GB: the photos are in the repository
cd atrium
./build.sh                 # release build → build/Atrium.app
open build/Atrium.app
```

`build.sh` runs `swift build -c release`, wraps the binary in a menu-bar-only `.app` (no Dock icon), copies in the data files, and signs it ad hoc for your own Mac. Move the app into `/Applications` if you like.

To rebuild after pulling changes: `./build.sh && pkill -x Atrium; open build/Atrium.app`

The notarized DMG on the Releases page comes from `./release.sh`, which needs a Developer ID (the setup is at its top).

## Development

```sh
swift build                                 # debug build
SNAPSHOT_SCENE="Nebula" ./test.sh Nebula    # one wallpaper: its tests, and its render → $TMPDIR/atrium-snapshots/Nebula.png with its cost per frame
./test.sh shared                            # the checks that cover every wallpaper, the render of all 30 among them
./test.sh all                               # the whole suite, about half an hour
SNAPSHOT_SCENE="Nebula" SNAPSHOT_DIR=/tmp/shots SNAPSHOT_SECONDS=20 ./test.sh --filter everySceneRenders   # one wallpaper's render and nothing else, 20 seconds in
SNAPSHOT_SCENE="Flowing Gradient" SNAPSHOT_DEFAULTS="gradient.palette=Sunset" SNAPSHOT_APPEARANCE=light ./test.sh --filter everySceneRenders   # with settings, in Light Mode
SNAPSHOT_SCENE="Fish Tank" SNAPSHOT_MOVIE=6 ./test.sh --filter everySceneRenders   # then 6 seconds in real time, saved as frames at 15 fps
SETTINGS_SHOT="Nebula" ./test.sh --filter settingsWindow   # opens Settings on that page for a moment and captures it
MENU_SHOT="Nebula" ./test.sh --filter menuShot             # opens the menu's grid, the pointer over that wallpaper, and captures it
```

- **Tests** run through `./test.sh`, not `swift test` itself: runs share the GPU, the screen and one settings store, so it queues them one at a time and stops one that hangs. The render test fails if a scene comes out as one flat color, for example a shader that didn't compile. The astronomy is checked against JPL Horizons, and the weather parser against a real Open-Meteo reply.
- **Adding a wallpaper:** write a function that takes a size and returns an `SKScene`, and add a `Wallpaper` entry for it to `allScenes` in `Sources/Atrium/Scenes.swift` (anywhere: the list sorts itself). Its settings are plain data on that entry. [`Sources/CLAUDE.md`](Sources/CLAUDE.md) has the steps, the budget (about 2 ms of CPU and 2 ms of GPU a frame) and the SpriteKit and shader pitfalls; [`CLAUDE.md`](CLAUDE.md) covers the app around it and which tests a change needs.
- **Layout:**
  - `Sources/Atrium/main.swift`: the app host (windows, the menu, power and appearance handling)
  - `Scenes.swift`: the wallpaper list and shared helpers; `Shaders.swift`: the full-screen shader wallpapers
  - `Settings.swift`: the Settings window and Power; `Welcome.swift`: the welcome
  - `MenuGrid.swift`: the menu's grid of pictures, and favorites
  - `LockScreen.swift`: Match the lock screen
  - `Updater.swift`: the daily check for a new version, Settings → Software Update, and installing
  - one or more files per wallpaper
  - `Sources/AntNest`, `CanopyBake`, `LineRoute`, `MeanderRiver` and `RailLayout`: the number-crunching behind five wallpapers, always built optimized
  - `Sources/Atrium/Resources/`: photos and data files
  - `Tests/AtriumTests/`: tests for each wallpaper, the checks that cover all of them, and the updater's
  - `build.sh`, `release.sh`, `test.sh`: build the app, build a release, run tests
  - `docs/`: a doc for each wallpaper
  - `site/`: the website, [atrium.show](https://atrium.show)

## Credits

- Weather data by [Open-Meteo.com](https://open-meteo.com), licensed under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/).
- ISS positions from the [Where the ISS at?](https://wheretheiss.at) API.
- Rocket launch schedules from [Launch Library 2](https://thespacedevs.com/llapi) by The Space Devs.
- Stars from the Yale Bright Star Catalogue, 5th edition (Hoffleit & Warren, CDS V/50), public domain.
- Constellation lines, and where their names sit, from [d3-celestial](https://github.com/ofrohn/d3-celestial) by Olaf Frohn, BSD 3-Clause. Its notice is kept in `Sources/Atrium/Resources/constellations.txt` and `constellation-names.txt`.
- Earth imagery from NASA's [Blue Marble Next Generation](https://science.nasa.gov/earth/earth-observatory/blue-marble-next-generation/base-topography/) (one map for each month) and [Black Marble](https://science.nasa.gov/earth/earth-observatory/earth-at-night/maps/), public domain: Earth from Orbit's globe, and the ground under Pixel Window Seat's space station.
- Clouds from [Live Cloud Maps](https://github.com/matteason/live-cloud-maps) by Matt Eason, CC0. Contains modified EUMETSAT data.
- The Wind wallpaper's shaded relief is from [Natural Earth](https://www.naturalearthdata.com), public domain, and its maps are NASA's Blue Marble Next Generation (with shaded relief and bathymetry), Black Marble, the Global Web-Enabled Landsat Data (NASA and USGS) and NOAA-20 VIIRS imagery from LANCE, public domain. We acknowledge the use of imagery provided by services from NASA's Global Imagery Browse Services ([GIBS](https://nasa-gibs.github.io/gibs-api-docs/)), part of NASA's Earth Science Data and Information System (ESDIS).
- The Moon's maps are from NASA's [CGI Moon Kit](https://svs.gsfc.nasa.gov/4720) (Ernie Wright, NASA Scientific Visualization Studio), public domain: LROC color and LOLA heights from the Lunar Reconnaissance Orbiter.
- Planet positions from JPL's [Approximate Positions of the Planets](https://ssd.jpl.nasa.gov/planets/approx_pos.html).
- Images of the Sun courtesy of NASA/SDO and the AIA, EVE, and HMI science teams ([terms](https://sdo.gsfc.nasa.gov/data/rules.php)), via the ESA/NASA [Helioviewer Project](https://helioviewer.org).
- Solar flares from NOAA's [GOES X-ray flux](https://www.swpc.noaa.gov/products/goes-x-ray-flux), via the Space Weather Prediction Center, public domain.
- The Weather wallpaper's hills are a public domain photo of Fort Ord National Monument by the Bureau of Land Management, its clouds are cut out of CC0 photos from Poly Haven and Wikimedia Commons, its gray skies are three CC0 skies from Poly Haven ("Farmland Overcast" by Grzegorz Wronkowski, "Mud Road" by Sergey Rudavin and Jarod Guest, "Overcast Soil" by Sergej Majboroda and Jarod Guest), and its Moon is from NASA's CGI Moon Kit. See [`Sources/Atrium/Resources/weather-credits.tsv`](Sources/Atrium/Resources/weather-credits.tsv) and Settings → About.
- The Aurora wallpaper's mountains are a public domain National Park Service photo of the Tetons in winter by A. Falgoust ([source](https://commons.wikimedia.org/wiki/File:Teton_Point_Turnout_in_Winter_(52098766554).jpg)).
- The Murmuration wallpaper's grounds are "Tide bears the last glow - Brighton, UK" by sagesolar, CC BY 4.0 ([source](https://commons.wikimedia.org/wiki/File:Tide_bears_the_last_glow_-_Brighton,_UK.jpg)), with its sky cut away and its sea relit, and a public domain U.S. Fish and Wildlife Service photo of a tundra pond ([source](https://commons.wikimedia.org/wiki/File:Sunset_over_a_tundra_pond_(53708107535).jpg)).
- The Fireflies wallpaper's meadow is "Field at dusk" by Tristan Ferne, CC BY 2.0 ([source](https://www.flickr.com/photos/89056504@N00/7357684410)), with its sky cut away and relit for night. See [`Sources/Atrium/Resources/fireflies-credits.tsv`](Sources/Atrium/Resources/fireflies-credits.tsv).
- The Rain on Glass backdrops are CC0 HDRIs from Poly Haven by Greg Zaal, Rico Cilliers, Alexander Scholten, Andreas Mischok and Oliksiy Yakovlyev, public domain photos from the National Park Service and USFWS, and CC BY photos from Wikimedia Commons by Douglas Paul Perkins, mariemon, epSos.de and Vyacheslav Argenberg. See [`Sources/Atrium/Resources/rain-credits.tsv`](Sources/Atrium/Resources/rain-credits.tsv) and Settings → About.
- The Dappled Light wallpaper's surfaces are CC0 scans from Poly Haven: "White Stucco", "Painted Plaster Wall" and "Patterned Clay Plaster" by Amal Kumar, "Whitewashed Brick" by Charlotte Baglioni and "Oak Wood Planks" by Dimitrios Savva; and from ambientCG, "Wood Siding 009" by Lennart Demes. Its leaves are CC0 scans by Lennart Demes, ambientCG, and the twig near the wall is drawn from them. See [`Sources/Atrium/Resources/dappled-credits.tsv`](Sources/Atrium/Resources/dappled-credits.tsv).
- Night Sky's photograph of the whole sky is ESO/S. Brunier's panorama, CC BY 4.0 ([source](https://www.eso.org/public/images/eso0932a/)), turned to line it up with the star catalogue, with its own stars and Venus and Jupiter, which were in the sky when it was taken, taken out; its fainter stars are the [HYG database](https://codeberg.org/astronexus/hyg) v4.4 by David Nash, CC BY-SA 4.0, from the same file as Black Hole's. Its meteor showers are from the International Meteor Organization's [Meteor Shower Calendar](https://www.imo.net/resources/calendar/) for 2026. Its landscapes' skylines are worked out from elevation data: USGS 3DEP for Monument Valley, the Tetons, Shiprock and Devils Tower, and NASA's SRTM for Mount Fuji, public domain.
- Black Hole's Milky Way is ESO/S. Brunier's panorama, CC BY 4.0 ([source](https://www.eso.org/public/images/eso0932a/)), with its own stars taken out and their light spread into the glow; its stars are the [HYG database](https://codeberg.org/astronexus/hyg) v4.4 by David Nash, CC BY-SA 4.0, and the star file made from it stays under CC BY-SA 4.0. See [`Sources/Atrium/Resources/blackhole-credits.tsv`](Sources/Atrium/Resources/blackhole-credits.tsv). Its light-bending tables use three expressions from Eric Bruneton's [black_hole_shader](https://github.com/ebruneton/black_hole_shader), BSD 3-Clause; its notice is kept in `NOTICE`.
- Beehive's bees are cut from a photo of a worker bee by the USGS Bee Inventory and Monitoring Lab, public domain ([source](https://www.flickr.com/photos/usgsbiml/34886290922/)), and its frames' wood is Poly Haven's "Coated Pine 02" scan, CC0 ([source](https://polyhaven.com/a/coated_pine_02)).
- Canopy's trees are "Schachen Forest" by Adrian Kubasa, Poly Haven, CC0 ([source](https://polyhaven.com/a/schachen_forest)), looked at straight up with its sky keyed out, and its leaves are Dappled Light's scans by Lennart Demes, ambientCG, CC0. At night its stars are the Yale Bright Star Catalogue's and its Milky Way is Night Sky's photograph. See [`Sources/Atrium/Resources/canopy-credits.tsv`](Sources/Atrium/Resources/canopy-credits.tsv).
- Saturn's Rings' bands are the Cassini UVIS stellar occultation profile and Voyager 2's lit-face brightness profile (NASA/JPL, University of Colorado), from NASA's [PDS Ring-Moon Systems Node](https://pds-rings.seti.org), public domain. The planet's belts and zones are placed after Solar System Scope's map of Saturn (INOVE), CC BY 4.0 ([source](https://www.solarsystemscope.com/textures/)), and its moons' places are fitted to NASA JPL's [Horizons](https://ssd.jpl.nasa.gov/horizons/). Its stars and Milky Way are Black Hole's.
- Space Tour's photos of the Solar System are from NASA, JPL, ESA, JAXA, the Space Science Institute, JHUAPL/SwRI, NSO and the people who processed them, public domain, CC BY or CC BY-SA, with three from JAXA under the Japanese Government Standard Terms of Use 2.0 (compatible with CC BY 4.0). Each one's credit, license and source is in [`Sources/Atrium/Resources/solar-photos.tsv`](Sources/Atrium/Resources/solar-photos.tsv) and in Settings → About.
- Space Tour's photos of deep space are from ESA/Hubble, ESA/Webb, ESO, NOIRLab, the Rubin Observatory, ESA's Euclid, NASA's Chandra and Roman Space Telescope and the Event Horizon Telescope Collaboration, CC BY 4.0, CC BY-SA 3.0 IGO or public domain. Each one's credit, license and source is in [`Sources/Atrium/Resources/deep-photos.tsv`](Sources/Atrium/Resources/deep-photos.tsv) and in Settings → About.
- Pixel Spaceport's rockets are drawn in code after the real ones, without names or logos. The times their strap-on boosters fall away come from ESA, ISRO, Spaceflight Now, Spaceflight101, The Planetary Society and Wikipedia, listed under Sources in [`docs/pixel-spaceport.md`](docs/pixel-spaceport.md#sources).
- Pixel Railway's trains are drawn in code after the paint schemes of real railroads, without their logos or lettering. The railroad and train names in its Settings, and the trains' designs, are trademarks or designs of their owners, used only to say which train a picture shows; Atrium isn't affiliated with, sponsored by or endorsed by any of them.
- Pixel Window Seat's Cupola is drawn in code from NASA's photographs of the real one ([S130-E-009694](https://images.nasa.gov/details/s130e009694) and ISS038-E-013587), with the window sizes ESA [published](https://esamultimedia.esa.int/docs/hsf_research/Climate_change_ISS_presentations/Cupola_Deloo.pdf).
- Etching's pictures are traced, each as a single line, from old prints, plates, drawings and patents. From The Metropolitan Museum of Art's Open Access collection, CC0: Hokusai's [*Under the Wave off Kanagawa*](https://www.metmuseum.org/art/collection/search/45434), [*Mishima Pass in Kai Province*](https://www.metmuseum.org/art/collection/search/56346) and [*Kajikazawa in Kai Province*](https://www.metmuseum.org/art/collection/search/56727), Dürer's [*The Rhinoceros*](https://www.metmuseum.org/art/collection/search/356497), a plate of [*Perspectiva Corporum Regularium*](https://www.metmuseum.org/art/collection/search/339008) by Jost Amman after Wenzel Jamnitzer, Palladio's [Villa Rotonda](https://www.metmuseum.org/art/collection/search/698054), Leonardo da Vinci's [*A Bear Walking*](https://www.metmuseum.org/art/collection/search/459184), al-Jazari's [water clock of the peacocks](https://www.metmuseum.org/art/collection/search/451302) and Valturio's [siege engines](https://www.metmuseum.org/art/collection/search/358276). Leonardo's six machine drawings are from his Codex Madrid I: Imágenes procedentes de los fondos de la [Biblioteca Nacional de España](https://bnedigital.bne.es/bd/card?oid=0000040157&site=bdh), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). His aerial screw is from Charles Ravaisson-Mollien's facsimile of 1883 by way of the [Internet Archive](https://archive.org/details/lesmanuscritsdel02lo/page/n340), and his wing from the Codex Atlanticus at the Veneranda Biblioteca Ambrosiana by way of [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Leonardo_da_Vinci_-_Ambrosiana-Codice-Atlantico-Codex-Atlanticus-f-858-recto.jpg), both public domain. The flea and the ant are from Robert Hooke's *Micrographia*, from the Wellcome Collection ([the flea](https://wellcomecollection.org/works/ajveb66y), [the ant](https://wellcomecollection.org/works/te9yj73g)), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); the [telescope](https://wellcomecollection.org/works/vfhk9p3h), [printing press](https://wellcomecollection.org/works/ju53rjna), [pump house](https://wellcomecollection.org/works/pcdsdqwf), [paddle steamer](https://wellcomecollection.org/works/v3wuqpwc) and [bridge centers](https://wellcomecollection.org/works/ncrgxgnj) are Wellcome Collection prints in the public domain. Ramelli's [fountain](https://digital.sciencehistory.org/works/4b29b614k) and Agricola's [glass furnaces](https://digital.sciencehistory.org/works/z4o90mf) are from the Science History Institute, public domain. The [balloons](https://www.loc.gov/pictures/item/2002722692/) and [Cayley's flying machine](https://www.loc.gov/pictures/item/2002736609/) are from the Library of Congress, no known restrictions on publication. The ship draught is F. H. af Chapman's, from [Sjöhistoriska museet](https://digitaltmuseum.se/011024789786/ritning), public domain. Tycho Brahe's [observatory](https://archive.org/details/gri_tychonisbrah00brah/page/n104) is from the Getty Research Institute, and the two Crystal Palace plates from [McGill University Library](https://archive.org/details/McGillLibrary-rbsc_building-erected-hyde-park_folioNA6750L6D71852-21979), both by way of the Internet Archive, public domain. Three patterns are plates of Jules Bourgoin's *Les éléments de l'art arabe*, from the Getty Research Institute by way of the [Internet Archive](https://archive.org/details/gri_33125012261786), public domain. The flying machine, the velocipede, the airship and the road engine are drawings from US patents [821,393](https://patents.google.com/patent/US821393A) (O. and W. Wright), [59,915](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/0059915) (P. Lallement), [621,195](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/0621195) (F. Graf Zeppelin) and [549,160](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/0549160) (G. B. Selden), from the United States Patent and Trademark Office, public domain. The Pont Neuf is part of sheet 11 of Louis Bretez's *Plan de Paris* of 1739, engraved by Claude Lucas, from the Norman B. Leventhal Map & Education Center at the Boston Public Library ([source](https://commons.wikimedia.org/wiki/File:Turgot_map_of_Paris,_sheet_11_-_Norman_B._Leventhal_Map_Center.jpg)), public domain. Hollar's [Venus comb](https://www.rijksmuseum.nl/en/collection/RP-P-1992-16), [nautilus](https://www.rijksmuseum.nl/en/collection/RP-P-OB-11.659) and [giant clams](https://www.rijksmuseum.nl/en/collection/RP-P-1920-2772) and the [garden maze](https://www.rijksmuseum.nl/en/collection/RP-P-1964-1839) after Le Rouge are from the Rijksmuseum, public domain; Stubbs's [horse skeleton](https://www.metmuseum.org/art/collection/search/359031) and Hokusai's [*Fuji at Sea*](https://www.metmuseum.org/art/collection/search/57793) from The Met, CC0; the [sea serpent](https://wellcomecollection.org/works/nxy62fvv) and [elephant](https://wellcomecollection.org/works/wfktrkr3) after Gessner, the [harbor crane](https://wellcomecollection.org/works/b69ymb83) and the [steam plow](https://wellcomecollection.org/works/ybry8fkn) are Wellcome Collection prints in the public domain. Eiffel's [Garabit Viaduct](https://archive.org/details/TA624282EIF) is from the Universidad de Sevilla's copy, and the [locomotive](https://archive.org/details/CHEPFL_LIPR_AXB233_03), Perronet's [machine](https://archive.org/details/chepfl-lipr-axd-20-01) and van Zyl's [sawmill](https://archive.org/details/chepfl-lipr-axd-19) from EPFL Library's, all by way of the Internet Archive, public domain. The lake house is Henry Lord Gay's, from the [Art Institute of Chicago](https://www.artic.edu/artworks/215760), CC0. The schooner *Ernestina* is a drawing of the Historic American Engineering Record, National Park Service (Caleb Reed, Matthew Jacobs, Katherine Whalen and Karolina Walichiewicz, 2009), from the [Library of Congress](https://www.loc.gov/pictures/item/ma1719/), public domain. Holt's tractor and five of the aircraft are from US patent [874,008](https://patents.google.com/patent/US874008A) and design patents [D97,355](https://patents.google.com/patent/USD97355S) (Boeing), [D143,822](https://patents.google.com/patent/USD143822S) and [D92,654](https://patents.google.com/patent/USD92654S) (Lockheed), [D128,027](https://patents.google.com/patent/USD128027S) (Douglas) and [D129,529](https://patents.google.com/patent/USD129529S) (Consolidated), public domain; the Spitfire is NACA's drawing, from [NASA](https://ntrs.nasa.gov/citations/19930092582), and the PBY Catalina is from its [1945 handbook](https://archive.org/details/handbook-of-erection-and-maint.-instructions-navy-pby-5), both public domain. The torpedo boat is Föreningen Sveriges Flotta's model drawing of 1946, from [Sjöhistoriska museet](https://digitaltmuseum.se/011024769716), [CC BY-SA 4.0](https://creativecommons.org/licenses/by-sa/4.0/). The dinosaurs are from O. C. Marsh's [*The Dinosaurs of North America*](https://archive.org/details/dinosaursofnort00mars) (US Geological Survey, 1896), the British Museum (Natural History)'s [guide of 1905](https://archive.org/details/guidetofossilrep8190bmnh) and C. W. Andrews's [catalogue of 1910](https://archive.org/details/descriptivecatal01brit), H. F. Osborn's papers for the American Museum of Natural History ([the T. rex skull](http://hdl.handle.net/2246/49), [the T. rex](https://archive.org/details/bulletin-american-museum-natural-history-22-281-296), [Struthiomimus](https://archive.org/details/bulletin-american-museum-natural-history-35-733-771)) and W. D. Conybeare's [sea dragons](https://archive.org/details/per_geological-society-london-trans_transactions-of-the-geological-society_1824_1) of 1824, public domain. [Crater Lake](https://collections.leventhalmap.org/search/commonwealth:4m90fc93t) (US Geological Survey), [Iceland](https://collections.leventhalmap.org/search/commonwealth:ht250b06s) (Þorvaldur Thoroddsen) and [Yosemite Valley](https://collections.leventhalmap.org/search/commonwealth:4m90fc56p) are from the Leventhal Map & Education Center, no known copyright restrictions; the Sognefjord is from Kartverket, the Norwegian Mapping Authority: [*Kart over Nordre Bergenhus Amt (sø)*](https://kartverket.no/en/about-kartverket/historie/historiske-kart/soketreff/mitt-kart?mapId=93), Martinius Thorsen Kingo and H. N. Bergh, 1874; and the Mississippi's old courses are Harold N. Fisk's for the Mississippi River Commission, 1944, from [LSU's scan](https://biotech.law.lsu.edu/climate/mississippi/fisk/fisk.htm), public domain. Rembrandt's [*The Windmill*](https://www.rijksmuseum.nl/en/collection/RP-P-OB-473), [*The Shell*](https://www.rijksmuseum.nl/en/collection/RP-P-OB-241) and [*Six's Bridge*](https://www.rijksmuseum.nl/en/collection/RP-P-1961-1115) are from the Rijksmuseum, public domain; Whistler's [*Black Lion Wharf*](https://www.artic.edu/artworks/138162) and [*Eagle Wharf*](https://www.artic.edu/artworks/73634) and Hirschvogel's [river landscape](https://www.artic.edu/artworks/79469) from the Art Institute of Chicago, CC0. The wave designs are from Mori Yūzan's *Hamonshū* of 1903 ([volume 1](https://archive.org/details/hamonshuyv1mori), [2](https://archive.org/details/hamonshuy00mori), [3](https://archive.org/details/hamonshuyv3mori)), and the Grand Canyon from W. H. Holmes's panorama in [Dutton's atlas](https://archive.org/details/atlasaccompanym00dutt) (US Geological Survey, 1882), both Smithsonian Libraries' copies by way of the Internet Archive, public domain; Holmes's Colorado mountains are from [Hayden's atlas](https://archive.org/details/geologicalgeogra00hayd) of 1877, Brigham Young University's copy by way of the Internet Archive, public domain. The Moon is from Johannes Hevelius's [*Selenographia*](https://doi.org/10.3931/e-rara-238) of 1647, ETH-Bibliothek Zürich, public domain. See [`Sources/Atrium/Resources/etching-credits.tsv`](Sources/Atrium/Resources/etching-credits.tsv) and Settings → About.
- The shader wallpapers' random numbers come from Dave Hoskins' [Hash without Sine](https://www.shadertoy.com/view/4djSRW), MIT.
- Reef fish, corals and rock in the Fish Tank are cut out of public domain, CC0 and CC BY photos from iNaturalist, Wikimedia Commons and NOAA. Each photographer and license is listed in [`Sources/Atrium/Resources/reef-credits.tsv`](Sources/Atrium/Resources/reef-credits.tsv) and in Settings → About.

## License

The code is [MIT](LICENSE) © 2026 Dave Tanquary. The photos and data aren't: each keeps its own license (public domain, CC0, CC BY, CC BY-SA, BSD 3-Clause, no known restrictions on publication, or the Japanese Government Standard Terms of Use 2.0), listed under Credits and in Settings → About, and most of them in the credits files beside them. Photos are cropped, cut out, relit or recolored from their originals, and adapted copies of CC BY-SA photos stay CC BY-SA. See [NOTICE](NOTICE).
