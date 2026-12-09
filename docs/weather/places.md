# Weather: places

More land for Weather to stand under its sky than Fort Ord's hills: a Place menu, each place a photograph with its sky
cut out and the numbers the scene needs to draw it in every kind of weather. Dave picked eight from the mock-ups of
2026-12-03 ("more places, build all 8", 2026-12-08; `docs/weather.md`, Dave's picks). This is the part of
`docs/weather.md` that is about them: read that first for the scene itself.

**Hidden.** Places are offered only while the `unfinished` default is set (`WeatherScene.offers(.places)`). Without it
Settings lists the rows it always did, a stored pick is not gone to, and Fort Ord is drawn from the same shader source
and the same files as before: 27 looks rendered before and after the change (every kind of weather at noon, low Sun,
sunset, dusk, night, moonlight and dawn, the seasons, four screen shapes) came out the same to the pixel, with
`unfinished` unset and set. `weather.without.places` leaves them out alone.

## Settings

| Setting | Key | Stored | |
|---|---|---|---|
| Place | `weather.place` | 0 Fort Ord hills | In Hills, last. A new place takes the next number: never reorder `WeatherPlace.all`. |

The scene goes to a newly picked place with a 4 s crossfade, as it does to another kind of weather.

## How it works

- **A place is data.** `WeatherPlace` (WeatherPlaces.swift) is its name, its two files and its numbers, and
  `WeatherPlace.all` the list the menu is made from. `WeatherGround(place)` loads its files through `sharedTexture`,
  so only the place on show is in memory, and the last one is let go once the crossfade from it ends.
- **Its numbers are written into a copy of the ground shader**, not passed as uniforms: the shader has 27 of the 30
  or so it can take, and a branch on a uniform would be paid for by every place. `WeatherPlace.changes` lists the
  lines of `WeatherScene.groundShader` a place has its own number in, each as it stands in the source and as the place
  has it; Fort Ord's numbers are the source's own, so it has none and is drawn from the source as it stands. A test
  checks that every such line is in the source once, so rewording one there can't quietly leave a place with Fort
  Ord's number.
- **The horizon goes with the land.** Fort Ord's is at 0.45 of the screen's height on every screen. A new place gives
  it as a level on the photograph (`level`, a fraction of its height down from its top edge), and
  `WeatherGround.horizon(on:)` works out where that is on the screen in hand: a wide screen draws the photograph
  larger, and on flat land the Sun has to set on the land's edge on every screen.

## How to check

```sh
./test.sh WeatherPlaces        # the menu is hidden until offered; the shader's lines; every place's files, credit and size
WEATHER_SHEET=/some/looks.txt SNAPSHOT_DIR=/some/dir ./test.sh --filter weatherPlacesSheet
```

The second renders a list of looks, one a line (`<name> <settings> [<width>x<height>]`, the settings as
`SNAPSHOT_DEFAULTS` takes them), as JPEGs to look at, with `sheet.tsv` beside them: each look's name, a hash of its
pixels and what a frame cost. Two builds drew the same picture where the hashes match, which is how "Fort Ord draws as
it did" was checked. `date=2026-12-24T04:00:00Z` among the settings pins the moment shown, so a look is the same
picture on any day, and can have a Moon.
