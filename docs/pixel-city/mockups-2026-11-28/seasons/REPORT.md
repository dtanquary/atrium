# Pixel City, seasons and pixel size: mock-ups of 2026-11-28

The mock-up agent finished its thirteen sheets but its written report never arrived, so this is the reviewing session's reading of the sheets and their captions. Every tile is an engine render from branch `mock-seasons` (PixelCity.swift only, behind `city.trial.*` keys for the day of the year and the points to an art pixel); with none set the picture is that morning's.

## Seasons
1. sheet1-waterfront-year.png: the Waterfront through the year, each with a close-up of its park. A that morning's fixed green; B spring, 18 April, blossom and buds breaking; C summer, 15 July, the same green; D autumn's peak, 31 October; E winter, 20 January, bare; F autumn again with street trees along the far pavement. sheet1b is more of F.
2. sheet2-foothills-year.png: Foothills through the year: the snow line low in winter and high in summer, the valley's grass and fields by `Phenology`'s grass, leafy trees turning among the pines.
3. sheet3-other-cities.png and sheet3b: where else it shows. Hillside Town: a few trees among the houses turn (its cypresses don't). The Overlook: only the roof gardens change. The Airport: the tree line turns.

What the sheets show: the seasons read well where there are trees to carry them (the Waterfront with street trees, Foothills, the Airport's tree line) and hardly at all in the Overlook. The Waterfront's parks alone are too small for a season to register across a desktop, which tile F answers. It costs nothing a frame: it is colour in the 30 s repaint.

## Pixel size
4. sheet4-pixel-sizes.png: the same part of the screen at 4 points a pixel (as it is), 5 (chunky), 3 (fine) and 2. sheet4b is the street at each.
5. sheet5-cities-fine.png and 5b: all six cities at 3 points beside 4. The Waterfront (more towers, a smaller street), Foothills (finer peaks; its fields and houses were made to go by area) and the Long Bridge (thinner towers and deck) hold with no change.
   sheet5c-fine-breaks.png: what breaks at 3 points. Hillside Town's terraces stop short of a bald hilltop until they are spaced by the hill's height (`layOutHillside`'s 13 terraces 10 rows apart); the Overlook shows rows of blocks on bare street until a band is added between each pair (`layOutOverlook`'s five bands); the Airport's 25 rows of airfield and 42-pixel aircraft come out small, and weren't fixed.
6. sheet6-cities-chunky.png and 6b: all six at 5 points. sheet6c-chunky-breaks.png: Foothills' tallest pines reach over the highway until they are capped below the road (`drawPlain`); Hillside Town's church sinks among the houses until the terraces go by the hill's height.

Not known without the agent's report: the cost a frame at each size, and anything it tried that didn't work.
