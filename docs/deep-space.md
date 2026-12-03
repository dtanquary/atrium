# Space Tour: deep space

Space Tour's photos from beyond the Solar System (a wallpaper of its own, Deep Space Tour, until 2026-11-07; see [space-tour.md](space-tour.md)): slow pans and zooms across the best real photos of what lies beyond the Solar System. Nebulae, star clusters, dying stars, galaxies, deep fields and the only two black holes ever imaged, from Webb, Hubble, ESO, Euclid, the Rubin Observatory, Chandra and the Event Horizon Telescope. Each view drifts for a minute, then dissolves into another object, with a caption and two facts. Settings → Show keeps the tour to deep space at Deep space, and holds it there on one kind of object.

- **Files:**
  - The engine is Space Tour's: `Sources/Atrium/PhotoTour.swift` (`Tour.deepSpace`; what's been shown under `deep.…`, the settings shared under `solar.…`). See [space-tour.md](space-tour.md) for how the tour, framing, cut, shader, captions and Caption settings work; everything there applies here.
  - `Sources/Atrium/Resources/deep-photos.tsv`: one row per view: file, object, credit, licence, source, caption, kind, focus and group (Nebulae, Star clusters, Dying stars, Galaxies, Deep fields, Black holes). About reads its credits.
  - `Sources/Atrium/Resources/deep-<name>.heic`, and `deep-thumb-<group>.jpg`, a swatch per group for Settings.
  - `Sources/Atrium/Resources/deep-facts.tsv`: facts per object, each read on its release page.
  - `docs/deep-space/photos.py`: every photo's original, crop, focus, caption and credit; cut with `TOUR=deep python3 docs/solar-system/prep.py`.
- **Entry:** Space Tour's; `Tour.deepSpace.showChoice(at: 2)` is the grid of the six groups under Show's menu at Deep space.
- **Kind:** photos in one full-screen SKShader, with no live views.

## How it differs from the Solar System's photos
- **Show** (`deep.show`, under Show's menu at Deep space) holds the tour on a group, not an object: most objects have one to three photos, so a kind of object is the more useful hold. The tour still moves object to object within it.
- **Framing** (`solar.framing`, shared): every photo fills the screen by default (Dave, 2026-09-28), unless it's too small to without going soft; Show the whole photo brings back the objects on black.
- **Whole objects** (`whole()` in photos.py): galaxies, nebulae and clusters on dark sky are shown whole, like a world, but they're already on black as released, so they aren't black-levelled or boxed; a 5% edge fade melts the frame into the screen's black. The black holes are levelled and boxed, since the Event Horizon Telescope's frames sit on a warm near-black.
- **Close-ups** fill the screen and pan, as in Solar System Tour. Long panoramas (Andromeda, the Milky Way's centre) are split into overlapping segments.
- **Quality:** HEIC at 60 (80 in the Solar System's older photos); deep-sky photos are busy, and at 1:1 the difference doesn't show.

## Photos
- **Research,** 2026-09-28: three agents (nebulae and star clusters; dying stars and the black holes; galaxies and deep fields) searched ESA/Hubble, ESA/Webb, ESO, NOIRLab, ESA (Euclid), Chandra and the EHT's member institutes, downloaded the largest official files under 400 MB (or the official 10K and 25K downsizes of the gigapixel mosaics), and checked each at 1:1.
- **Real photos only** (Dave): no artist's impressions, simulations or catalogue maps (Gaia's star maps are out). Composites of real exposures from several telescopes and wavelengths are in, with the caption naming the light: infrared, X-ray, radio, narrowband colour.
- **Black holes** (Dave: "use only the highest res you can find of the real thing, I only want those 2 real images"; then, shown other official versions, "include other versions"): M87* (the first image, 2019; a year later, 2024; in polarised light for 2017, 2018 and 2021, from the 2025 release) and Sagittarius A* (2022, and polarised, 2024), all from the Event Horizon Telescope, credited "EHT Collaboration", CC BY 4.0. eventhorizontelescope.org refuses scripted downloads, so they come from ESO, CfA and Perimeter, which republish the same releases. The polarised M87* panels were cut from CfA's unlabelled triptych at its separators.
- **Licences:** CC BY 4.0 (ESA/Hubble, ESA/Webb, ESO, NOIRLab, EHT), public domain (NASA, STScI, Chandra: "no claim to copyright"), CC BY-SA 3.0 IGO (Euclid). Out: the ESA Standard Licence (Webb's big Orion mosaic), anything NC, and Chandra's versions of Tycho and Kepler that add DSS or Pan-STARRS stars (unclear licences), so those two are X-ray only.
- **Size** (Dave, 2026-09-28, shown ~240 MB at 5120 px): capped at 4096 px on the long side, and long strips at 2600 px tall. That left every tall photo and every object shown whole short of the screen's pixels (Webb's Pillars of Creation were 2365 px across, enlarged 1.3 times on a 14-inch MacBook Pro), so since 2026-12-02 a photo also keeps enough to cover a 16-inch MacBook Pro's screen a pixel to a pixel halfway through its zoom ([space-tour.md](space-tour.md), Cutting, Size): the Pillars are 3864 × 6692, and an object shown whole is 4293 px across.
- **Quality** (2026-12-02, Dave's pick of "about +250 MB" for the app): HEIC at 80, from 60. At 60 the dark haze of Rho Ophiuchi and its like broke into blocks, which 80 all but clears at a little under twice the bytes. The dense star fields (Andromeda, the Magellanic Clouds, the Milky Way, Omega Centauri, 47 Tucanae, Perseus, Virgo, Triangulum, the Antennae, NGC 3603, Pandora's Cluster) stay at 50, where no difference shows. With the sizes above, deep space's 95 photos went from 155 to 256 MB.
- **Not halved** (2026-12-02): Webb's Helix, Crab and Pandora's Cluster carried `shrink=0.5`, as for an upscaled original, and shipped at 2048 px. Their originals are 11,124, 10,509 and 17,644 px across and sharp at 1:1; beside the full cut, the halved one enlarged was plainly softer. They are 4096 px now.
- **Andromeda's three views** stop at 87% of the mosaic's width (96.5% until 2026-12-03): the last was half empty sky, with the notched edge of the mosaic in it.
- **M87\*, a year later:** the kept original is the EHT's own PNG (from the Internet Archive; the EHT's site refuses scripts), which has a 60 px transparent border and a scale bar along the bottom, both cropped by its row. The first cut was made from Perimeter's JPEG of the same picture, cleaned by hand; that file is kept beside it.

## Performance
The same as the Solar System's photos: about 0.5 ms CPU and 0.3 ms GPU a frame.

**On battery it runs at 20 fps at most** (`batteryRate` in Scenes.swift; 2026-10-13). A view pans up to 0.6 of the screen's width at 1.25× zoom over its 66 s (`PhotoTour.swift`), at most about 34 device pixels (2x on a 14-inch MacBook Pro, 3024 × 1964) a second: 1.7 px a frame at 20 fps, which sharp star fields need (15 fps would step 2.3). With Each view for at its shortest, 20 s, a pan reaches about 87 px a second, 4.4 px a frame. The dissolve between views takes 6 s.

## Dave's feedback and decisions
- 2026-09-28: "what are your thoughts on a similar 'Galactic Tour' where we find the highest quality images from anywhere in the universe, famous nebula, black holes, etc … would it make sense to combine into a single wallpaper or have two?" Two wallpapers on one engine; the name Deep Space Tour, since "galactic" means our own galaxy. Show holds by type. Colour handled as in Solar System Tour. The same Caption settings ("i think same or similar settings would be needing on the galactic tour too"), under `deep.…`.

- 2026-11-07: merged with Solar System Tour into Space Tour, with Show's menu to keep it to deep space (see [space-tour.md](space-tour.md), Merged).

## Ideas / next steps
- Gaps the research found: no image of the Monkey Head, HH 211, Eta Carinae's Homunculus, the Eskimo, the Ant or the Red Rectangle over about 2400 px; no CC-licensed image of the whole Heart and Soul; Webb's full Orion mosaic is ESA Standard Licence; Hubble's Tarantula mosaics and Webb's IC 348 are over 400 MB (fetchable if the app size allows).

## Checking it
- `SNAPSHOT_SCENE="Space Tour" SNAPSHOT_DEFAULTS="deep.photo=deep-pillars-webb.heic,solar.at=0.5" swift test --filter everySceneRenders`
- `SETTINGS_SHOT="Space Tour" SNAPSHOT_DEFAULTS=solar.tour=2 swift test --filter settingsWindow`: the Show groups.
