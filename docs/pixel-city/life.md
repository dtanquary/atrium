# Pixel City: small life

Small additions to [Pixel City](../pixel-city.md), taken from its Ideas when Dave picked the looks of 2026-11-28, a section each below.

- **Files:** `Sources/Atrium/PixelCity.swift`, the section that begins `// MARK: - Windows one at a time` and the hooks each section here names; `Tests/AtriumTests/PixelCityLifeTests.swift`.
- **Hidden until Dave says:** a setting is in `PixelCity.unfinished`, and what has no setting is behind `Self.offersLife` on a line marked `// unhide:`. `offersLife` is the `unfinished` switch unless `city.life` is stored 0, which only the tests do (it is in `PixelCity.unfinishedOff`), so that any look's test can compare the city with what it was, at night too; it is no row in Settings and goes when these are unhidden. None of it draws unless the `unfinished` default is set (`defaults write com.dtanquary.atrium unfinished -bool true`, then relaunch).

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
- **Painted, mostly:** a window that stays out of step past the next repaint is painted so into the city's canvas, so the water mirrors it. One that changes within forty seconds gets a sprite instead, a window's size in its other colour (through the same bytes as the painting, so the colour is exact), which shows or goes when the scene's clock reaches its moment (`update`). The next repaint paints it in and takes the sprite away. A sprite whose window something nearer has since been painted over is dropped (`showWindows`: the painting under it is compared with what it was).
- **In fog** (the weather's, [weather.md](weather.md)) the sprite goes into the fog with its window. Fog fades everything painted toward the sky behind it (`veil`), so every window's paint has changed by the end of the repaint: `showWindows` reads off each pixel how far it has gone toward that sky, by the channel that tells most, and gives the sprite's pixel the same. Paint that is anything else than that (a nearer building, snow, a sign's light) still means no sprite. Before this, with the first merge, fog dropped every sprite and windows changed only at a repaint.
- **Only in the dark** (`night` above 0.15), when windows are lit. By day nothing is noted and nothing changes.
- **Every city with windows:** the towers and walk-ups (`drawTower`), the Overlook's blocks (`drawBlock`) and Hillside Town's houses (`drawHouse`), so the far-off cities of Foothills, the Long Bridge and the Airport too. Not the windowless towers in the haze, the Foothills' valley houses, the Airport's terminal, nor anything at Pixel Spaceport.
- **Frame rates:** a window changing is one sprite shown or hidden, at whatever the frame rate. It needs no rate of its own: the ceilings (`batteryRate`, `mainsRate`) are as they were, and `pixelRates` passes unchanged.
- **A previewed hour still runs:** the turns go by the previewed moment plus the scene's own clock.

**Settings:** none. Behind `Self.offersLife` in `planWindows`.

**Cost** (debug build with `-O`, 2x, 1512 × 982, the median of 21 repaints at 21:00, two runs): 0.2 to 0.25 ms of the repaint in the Waterfront (3.26–3.31 ms without, 3.52–3.53 with) and the Overlook (3.23–3.50 and 3.51–3.63). The first build cost 0.4 and 0.7: it noted every window of every building and set a list aside for each turn; now a building's windows are noted, a run at a time, only while one of them is out of step. A frame: up to about ten sprites of a few pixels, hidden or not, and one comparison in `update`; nothing that shows in the frame's cost (0.41–0.50 ms of CPU with and without).

**Checking it:** `pixelCityWindowsTakeTurns` (the turns: one to every five seconds, never two within a second, two to ten minutes long, the same for any two askers) and `pixelCityWindowsChangeOneAtATime` (at five hours of the evening in the Waterfront, Hillside Town and the Overlook: some windows out of step, each due change at a moment of its own, each shown or hidden once as 45 seconds run; none by day, none without the switch, none at Pixel Spaceport). Looked at on 2026-11-28 as frames 2.5 s apart for 40 s at 22:00 on the Waterfront: one window changed at 18 s, two at 19 and 21 s in different buildings, two at 32 and 33 s, each where the scene said it would. To see it: `SNAPSHOT_DEFAULTS="unfinished=1,city.previewTime=1,city.previewHour=22" SNAPSHOT_SECONDS=1 SNAPSHOT_MOVIE=40`, and compare frames.

**Through the weather's repaints:** while a live report eases in, the weather repaints every two seconds for a minute and a half. `pixelCityWindowsKeepTheirMomentsThroughRepaints` runs 45 repaints two seconds apart at 22:00 on the Waterfront, under clear skies, in pinned rain (`city.weatherPin`) and in pinned fog: after each, there are as many sprites as changes due and none left over; a moment given at one repaint and still to come is the same at the next; and each sprite shows or goes exactly when its moment comes. At least five windows change in the clear and in rain, and three in fog.

**Shortcuts:**
- **A lit window on glass is never put out** (`ponytail:` in the source): a dark window there is the curtain wall behind it, which isn't one colour. Glass towers only gain lit windows.
- **The water mirrors a change at the next repaint,** up to forty seconds late.
- **A sprite's wait counts scene time,** which stops while the view is covered or frozen; the repaint, on the wall clock, puts everything right on the first frame back.
- **Under neon light, or with snow on it,** a window isn't given a sprite (its paint is no longer what its building painted), so it changes at a repaint instead.
- **Two turns can pick one window,** in a building with few of the kind wanted: it then has two sprites, and changes back when the later one goes.

**Still open:** how often is right (one turn every five seconds is a guess that looked calm in frames); whether the small hours should have fewer.

## A clock on the landmark
A dial eleven pixels across on the Waterfront's landmark, showing the hour the city is painted for: the real time, or the previewed hour while a time of day is previewed.

- **Where** (`drawClock`): the highest tier of the tower whose front is at least 13 pixels wide and 15 tall, on a plain stage of the tower's stone the width of that front, its top two rows under the tier's top. On a 16:10 screen at Standard that is the top tier, under the crown and the spire; at Fine the Waterfront is another draw of the skyline with another landmark, whose top tier is too narrow, and the dial sits on the tier under it.
- **Painted with its tower,** in the building loop before the tower's weather (`weather(on:_:since:)`), so the snow lies on the tower's ledges and not on the dial, and the fog takes both. Painted after the loop, as it first was, the weather's later pass took the stage for something new standing in the open and laid snow along its top, a ledge across a flat wall. Windows showed either side of the dial like ears until the stage was given the whole width.
- **The dial:** pale by day in the front's light with a dark rim, lit from within after dark (a warm cream, a little under the brightest windows). Two dark hands from the middle (`hands`): the minute hand four pixels long, the hour hand a little over two. No figures or ticks: at this size they were clutter.
- **Does it read:** as a clock, at once, by day and by night, on 1512 × 982, 3440 × 1440 and 1080 × 1920. The time reads to about five minutes: the minute hand's end has some 24 places round the dial. Near the hours where the hands lie together (1:05, 8:40) they merge into one thick hand.
- **Moving the hands:** the clock is painted with the city, in the repaint that already runs every 30 s, so it costs no repaint of its own and is never more than 30 s behind. A hand moves a pixel about every two and a half minutes, so nothing finer would show. The water mirrors it.
- **Which cities:** the Waterfront only. Its landmark is the one near enough: 16 to 30 pixels wide. The landmarks of Foothills, the Long Bridge, the Overlook and the Airport are far-off towers 8 to 16 pixels wide whose top tier is 4 to 10: a dial that fits is a dot. Hillside Town's bell tower is 7 wide, 5 of it front; the Airport's control tower and the bridge's towers are no place for one.

**Settings:** **Clock on the landmark** (`city.clock`, section Details, a switch): 1 on, the standard value; 0 the landmark as it was. The row shows only while City is Waterfront (`shownWhen: "city.place", shownAt: 0`). Seen in a screenshot of the page with City at Waterfront, and gone with it at Overlook (`SNAPSHOT_DEFAULTS="unfinished=1,city.place=0" SETTINGS_SHOT="Pixel City" ./test.sh --filter settingsWindow`).

**Cost:** nothing that shows. The repaint at 13:00 on the Waterfront, the median of 21, two runs each: 2.96–3.01 ms without it and 2.95–3.10 with it. It paints about 300 pixels.

**In the weather and at Fine** (looked at on 2026-11-28 after the merge): in fog at 21:00 the dial is a dim disc in a dim tower; under snow at 13:00 and 21:00 it is clean with snow on the tiers round it; at Fine at 10:10 and 21:00 it reads as it does at Standard, three quarters the size on the screen.

**Checking it:** `pixelCityClockTellsTheTime` (the hands at three o'clock and at half past nine, and every pixel of them inside the dial at every hour) and `pixelCityClockIsOnTheLandmark` (painted on the Waterfront on five shapes of screen, nothing in the other cities, nothing without the `unfinished` switch). Looked at on 2026-11-28 at 2:30, 7:45, 10:10, 13:10, 18:20, 20:40 and 23:55, cropped and enlarged. To see it: `SNAPSHOT_DEFAULTS="unfinished=1,city.previewTime=1,city.previewHour=10.17"`.

**Shortcuts:** the hands show the time of the last repaint, up to 30 s old; it follows the Mac's clock and time zone, as the windows do.

**Still open:** a clock for another city would need a landmark built for one (the research's Old Town, a clock tower); a 13-pixel dial where the tier allows.

## A wake behind the ferry and the freighter
A few pixels of paler water along the waterline behind the Waterfront's ferry and the Long Bridge's freighter, which thin out and fade as the ship draws away.

- **In the water's shader** (`waterShader(things:fit:wake:)`), since the ship is the first thing it mirrors and it already knows where its stern is (`u_place0`). On the ship's waterline and the row under it, from three pixels inside the stern (the hull's last rows are cut back) to two thirds of the ship's length astern on the waterline and a third on the row under: dashes two pixels long that are solid at the stern and fewer astern, in three flat steps of paleness. The dashes belong to the water, not the ship: which are there goes by the column, so as the ship moves on the foam it leaves stays where it is and breaks up. They slide with the ripples as the mirror image does.
- **Its colour** (`u_foam`, set at each repaint): white in the light it lies in, as the Overlook's steam is: bright by day, a dim blue-grey by night. And never less than a fifth paler than the water under it: at dusk the water mirrors a sky brighter than anything the ground's light falls on, and a wake in the ground's light alone didn't show.
- **Written into the source only where there is a ship,** and only with the switch: without it the shader's source is the one it was, to the byte (a test compares them), and has no extra uniform.
- **Frame rates:** it moves with the ship, a pixel at a time, at 4.5 and 2.2 pixels a second. Nothing new.
- **Does it look right:** yes, as built, looked at enlarged in frames half a second apart: behind the ferry at 13:00 and 16:36 and behind the freighter at 13:00 and 16:36, a clear pale streak by day and a faint one at dusk. Two tries came before. The first faded smoothly, a gradient in a picture of flat tones: it now fades in three steps. The second was in the ground's light alone and vanished at dusk. By night it was looked at before that last change (the ferry and the freighter at 21:00: a faint paler line of dashes), not since, and the change can only have made it a little paler there.

**Settings:** none. Behind `Self.offersLife` in `addWater`.

**Cost:** a few lines of arithmetic for each pixel of water. In a quiet run the Waterfront's GPU time was 0.170–0.180 ms a frame without and 0.181–0.183 with (two runs each, with the signs and windows on too); under the other builders' load the difference is lost in the noise (the Long Bridge 0.35–0.38 without, 0.26–0.41 with).

**At Fine** the ferry's and the freighter's wakes were looked at by day (13:00, frames half a second apart): as at Standard. Its lengths are shares of the ship's own length and a few art pixels, so nothing in it is scaled.

**Checking it:** `pixelCityShipsLeaveAWake` (the shader has the wake with the switch on the Waterfront and the Long Bridge, is what it was without it, and is untouched in Hillside Town, at the Airport and at Pixel Spaceport). To see it: the ferry is out 95 s into a render (`SNAPSHOT_DEFAULTS="unfinished=1,city.previewTime=1,city.previewHour=13" SNAPSHOT_SECONDS=95`), the freighter 135 s (`city.place=2`).

**Shortcuts:** no bow wave; the wake is the same length whatever the ship's speed; Hillside Town's moored boats and the Spaceport have none.

**Still open:** whether it should be stronger by day; it is easy to miss against the city's mirror image.

## The build so far
1. Windows one at a time.
2. The clock on the landmark.
3. The wake.
4. Merged with the seasons, the pixel size and the weather (2026-11-28): the clock painted with its tower, sprites that go into the fog, `city.life` for the tests, and the test of repaints through the weather.
