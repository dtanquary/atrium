# Pixel City, neon signs at night: mock-ups of 2026-11-28

The mock-up agent's report, as it sent it. Every tile is an engine render from branch `mock-neon` (PixelCity.swift only, behind the keys `city.trial.neon`, 1 to 3, `neonPalette` and `neonMotion`). With none set the painting is today's (checked at 19:00: only traffic and walkers differ).

## Sheets
1. sheet1-how-much.png: how much, on the Waterfront at 21:00? A today. B restrained: four rooftop words, three shop fronts. C fuller: billboards, signs down walls, light on walls and pavement, sky glow. D fullest: more of each, roof lines, the crown floodlit. E: C at 2x with reflections. F: C at 23:00. Recommended: C. B barely changes the picture; D's blue crown competes with the windows.
2. sheet2-palette.png: which colours? A today, B magenta and cyan, C warm, D mixed; E and F the Overlook, warm and mixed. Recommended: B; C is the calm second, in the windows' own family. D is the least coherent.
3. sheet3-overlook.png: A today, B restrained, C fuller, D fullest; E and F 2x crops. Recommended: C. Its roofs take neon better than the Waterfront does.
4. sheet4-dusk-and-motion.png: A today at 17:00; B 16:36, unlit; C 16:48, half on; D 17:00, all on; E a letter that flickers; F a sign spelling itself out. Recommended: the dusk and no motion (or E on one sign, rarely): F is a metronome behind someone's work.
5. sheet5-close-up-and-day.png: A and B, 15:00 without and with: signs stand unlit by day, so the option changes the day picture too. C to F, 3x crops: words read at 5 pixels tall, better at 7; billboards read by shape.

## A real build needs
- **Settings:** Neon signs (Off, A few, More) and Sign colours, off by default, shown for every city as the Airport's rows are.
- **Cities:** the Waterfront and the Overlook. Foothills, the Long Bridge and the Airport could take lit bands on their far skylines; Hillside Town nothing.
- **Painted:** everything, in the 30 s repaint, so the water mirrors it for free. Sprites: only a blink.
- **Cost measured:** a frame is unchanged, 0.46 to 0.49 ms CPU and 0.15 to 0.17 GPU, blink sprites included. The repaint: the Waterfront 3.4 to 3.7 ms today and 3.4 to 3.9 with; the Overlook 3.2 to 3.4 today, 4.5 to 5.0 fuller, 5.2 to 5.6 fullest (the street glow, unoptimised).

## Risks
- Saturated colour behind work all evening.
- Placement follows the skyline's draw, which changes with the screen's width: one of eight was picked for 1512 x 982.
- The words are English.
- Mock-up shortcuts: a blink restarts at each repaint, isn't mirrored and leaves its wall light on; signs burn until dawn.

## Tried and changed
- Sign light as dithered ellipses: blue puddles. Now flat bands.
- A halo round letters: blurs them (sheet 5, D).
- Light along every setback: a grid.
- A sun-over-lines billboard: read as a hat.
- Random words: PIZZA five times. Now taken in turn.

## Not done
Other cities, tests. The Overlook's signs light their own roof and wall and the foot of walls, not neighbours' walls.
