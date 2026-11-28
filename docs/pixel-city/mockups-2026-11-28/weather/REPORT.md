# Pixel City, real weather: mock-ups of 2026-11-28

Every tile is an engine render from branch `mock-weather` (PixelCity.swift only, behind `city.trial.*` keys); with none set, the Waterfront at noon matched your base render.

## Sheets
1. sheet1-day.png: each weather at noon on the Waterfront. A today, B overcast, C rain with a wet street, D snow falling and settled, E fog, F settled snow under a clear sky. D, E, F are strongest; B is dull.
2. sheet2-night.png: the same at 18:00. A today, B rain, C snow, D fog with lamp halos. B and D are the best: build them first.
3. sheet3-cities.png: other cities. A/B Foothills today, then snow to the valley floor under a cloud deck; C valley fog; D/E Long Bridge today, then a fog bank; F Overlook under snow. Recommended: C, E, F. B is grey on grey.
4. sheet4-motion.png: motion, as rows of crops. A today, B rain, C heavy rain in wind, D snow, E/F rain and snow under a lamp at night. Recommended: B's density, D as drawn.
5. sheet5-clouds.png (extra): clouds by cover, 0 to 100%.

## A real build needs
- **Settings:** Follow the weather (off by default) with Weather's status line and Refresh Now; Preview the weather, a menu of kinds like `weather.lock`.
- **Fields, no new request** (`LiveWeather.poll()`, which only the Airport calls now): `cloudCover` for clouds and deck; `code`, `rain`, `showers` for rain; `snowfall` for flakes; `snowDepth` for settled snow and the Foothills' snow line; `visibility` and codes 45/48 for fog; `wind`, `windFrom` against `facing` for slant and drift.
- **State the report lacks:** how long the street stays wet, and snow settling where `snowDepth` reads 0 (saved, as `GlassWeather` is); and easing between reports, or the picture snaps.
- **Cost** (optimised test build, shared GPU, ±0.2 ms): rain +0.05 ms CPU, +0.14 ms GPU a frame; snow +0.05, +0.25; overcast, fog and settled snow nothing. Repaint 3.1 to 3.4–3.8 ms by day, 3.5 to 4.1–4.3 at night.
- **Easy:** Waterfront, Foothills, Long Bridge, the Overlook's snow. **Hard, and not mocked:** Hillside Town, the Airport, fog in the Overlook.

## Risks
- Overcast takes the sunsets, its best pictures, for days at a time.
- On battery three cities run at 15 fps: rain jumps 11 pixels a frame.
- Falling snow at night reads as stars in a still.
- The bridge's cars are sprites over the painted fog; the mock stops them.

## Tried and changed
- Clouds paler than the deck: outlined ghosts. Now darker scud.
- Peaks cut off flat: mesas. Now everything above the base is deck.
- A 50-row fog bank: a white slab. Now lower, heaped, thin on top.
- An even mirror on pavement and road: a glass floor. Now the road only, in streaks.
- Snow on every pine bough: a barcode. Fog dithered 40%: a crosshatch.

## Not done
Wind steering clouds and steam, lightning, walkers' reflections, and the change from one weather to the next.
