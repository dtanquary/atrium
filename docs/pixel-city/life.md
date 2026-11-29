# Pixel City: small life

Small additions to [Pixel City](../pixel-city.md), taken from its Ideas when Dave picked the looks of 2026-11-28, a section each below.

- **Files:** `Sources/Atrium/PixelCity.swift`, the section that begins `// MARK: - Windows one at a time` and the hooks each section here names; `Tests/AtriumTests/PixelCityLifeTests.swift`.
- **Hidden until Dave says:** a setting is in `PixelCity.unfinished`, and what has no setting is behind `Self.offersUnfinished` on a line marked `// unhide:`. None of it draws unless the `unfinished` default is set (`defaults write com.dtanquary.atrium unfinished -bool true`, then relaunch).

## Dave's decisions
From `docs/pixel-city.md`, his choice from the mock-ups (2026-11-28, evening):

> **And more, as seen fit:** "go ahead too and optionally implement some of your extra items that you see fit, like windows that change one at a time, a landmark clock showing real time etc". Taken from Ideas: windows switching one at a time, a clock on the landmark showing the real time, and a wake behind the ferry and the freighter.

None of them was mocked up. Each is built, rendered and looked at here, and is his to judge on his desktop.

## Windows one at a time
Hooks in `redraw`, `update`, `drawTower`, `drawHouse` and `drawBlock`.

**How windows changed before:** every window belongs to a run of one to six neighbours (`storey`), lit or dark together. A home's run comes on between 16:30 and 21:00 and goes off between 21:00 and 03:00, by draws of its own; an office's is lit while its draw is under `officeShare`, which falls from a half at dusk to 8% by midnight. Nothing changed but at a repaint, every 30 s, when every run whose moment had passed changed together; and after 03:00 nothing changed until 05:30. The city at night was a still picture between repaints, and for hours on end in the small hours.

**Now** single windows change too, each at a moment of its own:
- **When** (`windowTurns`): a function of the clock alone, so every display's copy agrees and a picture can be retaken. Each five seconds has one turn, at a moment of its own in them and never within a second of the next. A turn puts one window out of step with its run (a lit one goes dark, or a dark one comes on) and puts it back two to ten minutes later. So about 70 windows are out of step at a time, and one changes somewhere about every five seconds, a little more often counting those that change back, less where the window is behind a nearer building.
- **Which** (`planWindows`, `switchWindows`): a turn's number picks a building, by the size of its wall (a far building's counts a third), and a window in it. Every other turn wants a lit window and the rest a dark one, so about as many stay lit as the hour means; where the building has none of the kind wanted, the turn takes one of the other.
- **Painted, mostly:** a window that stays out of step past the next repaint is painted so into the city's canvas, so the water mirrors it. One that changes within forty seconds gets a sprite instead, a window's size in its other colour (through the same bytes as the painting, so the colour is exact), which shows or goes when the scene's clock reaches its moment (`update`). The next repaint paints it in and takes the sprite away. A sprite whose window something nearer has since been painted over is dropped (`showWindows`: the painting at two of its corners is compared with what it was).
- **Only in the dark** (`night` above 0.15), when windows are lit. By day nothing is noted and nothing changes.
- **Every city with windows:** the towers and walk-ups (`drawTower`), the Overlook's blocks (`drawBlock`) and Hillside Town's houses (`drawHouse`), so the far-off cities of Foothills, the Long Bridge and the Airport too. Not the windowless towers in the haze, the Foothills' valley houses, the Airport's terminal, nor anything at Pixel Spaceport.
- **Frame rates:** a window changing is one sprite shown or hidden, at whatever the frame rate. It needs no rate of its own: the ceilings (`batteryRate`, `mainsRate`) are as they were, and `pixelRates` passes unchanged.
- **A previewed hour still runs:** the turns go by the previewed moment plus the scene's own clock.

**Settings:** none. Behind `Self.offersUnfinished` in `planWindows`.

**Cost** (debug build with `-O`, 2x, 1512 × 982, the median of 21 repaints at 21:00, two runs): 0.2 to 0.25 ms of the repaint in the Waterfront (3.26–3.31 ms without, 3.52–3.53 with) and the Overlook (3.23–3.50 and 3.51–3.63). The first build cost 0.4 and 0.7: it noted every window of every building and set a list aside for each turn; now a building's windows are noted, a run at a time, only while one of them is out of step. A frame: up to about ten sprites of a few pixels, hidden or not, and one comparison in `update`; nothing that shows in the frame's cost (0.41–0.50 ms of CPU with and without).

**Checking it:** `pixelCityWindowsTakeTurns` (the turns: one to every five seconds, never two within a second, two to ten minutes long, the same for any two askers) and `pixelCityWindowsChangeOneAtATime` (at five hours of the evening in the Waterfront, Hillside Town and the Overlook: some windows out of step, each due change at a moment of its own, each shown or hidden once as 45 seconds run; none by day, none without the switch, none at Pixel Spaceport). Looked at on 2026-11-28 as frames 2.5 s apart for 40 s at 22:00 on the Waterfront: one window changed at 18 s, two at 19 and 21 s in different buildings, two at 32 and 33 s, each where the scene said it would. To see it: `SNAPSHOT_DEFAULTS="unfinished=1,city.previewTime=1,city.previewHour=22" SNAPSHOT_SECONDS=1 SNAPSHOT_MOVIE=40`, and compare frames.

**Shortcuts:**
- **A lit window on glass is never put out** (`ponytail:` in the source): a dark window there is the curtain wall behind it, which isn't one colour. Glass towers only gain lit windows.
- **The water mirrors a change at the next repaint,** up to forty seconds late.
- **A sprite's wait counts scene time,** which stops while the view is covered or frozen; the repaint, on the wall clock, puts everything right on the first frame back.
- **Under neon light** a window isn't given a sprite (its corners no longer match the painting), so it changes at a repaint instead.

**Still open:** how often is right (one turn every five seconds is a guess that looked calm in frames); whether the small hours should have fewer.



## The build so far
1. Windows one at a time.
