#!/bin/sh
# Renders the works on atrium.show with the app's own renderer (the snapshot test), so the site shows exactly what
# the app draws. Each work gets a seamless 30 fps loop and a poster, for desktop (2560 wide) and for phones (a 3:4
# portrait slab around the work's focal point, from the design handoff). AV1 for Chrome, Firefox and newer Safari;
# HEVC for Safari on M1 and M2, plus a small landscape copy for the laptop on portrait phones. Output goes to
# site/public/media, which is gitignored: this script is the source.
#   site/media.sh               # all of them
#   site/media.sh nebula meander # just these
#   site/media.sh cards         # just the cards for every wallpaper, cut from the README's screenshots (or card-aurora …)
#   site/media.sh previews      # just the 1280-wide loops the cards open (or preview-aurora … for some)
# Needs ffmpeg with libsvtav1 and libx265 (Homebrew's has both).
set -e
cd "$(dirname "$0")/.."
OUT=${OUT:-site/public/media} # OUT=/some/dir to try a roll without replacing the current one
TMP=${TMPDIR:-/tmp}/atrium-site-media
LOOP=12 FADE=2 # seconds: the loop, and the crossfade from its tail into its head that hides the seam

# slug|scene|focal x % for the phone crop|seconds in before recording|extra environment|extra environment for a second
# master that the phone and laptop loops are cut from instead, when the desktop look doesn't fit a phone
WORKS='black-hole|Black Hole|30|2.5|SNAPSHOT_DEFAULTS=blackhole.view=1,blackhole.size=0.65,blackhole.speed=2.5|SNAPSHOT_DEFAULTS=blackhole.view=1,blackhole.size=3,blackhole.speed=2.5
schlieren|Schlieren|50|10|SNAPSHOT_DEFAULTS=schlieren.palette=Candlelight,schlieren.filter=0,schlieren.source=3
nebula|Nebula|54|4|SNAPSHOT_DEFAULTS=nebula.seed=8,nebula.palette=Hubble
kelp-forest|Kelp Forest|58|5|SNAPSHOT_DEFAULTS=kelp.seed=5,kelp.look=6
murmuration|Murmuration|44|20|SNAPSHOT_DEFAULTS=murmuration.light=5,murmuration.ground=0 MURMURATION_SEED=3
fish-tank|Fish Tank|42|4|SNAPSHOT_APPEARANCE=light'

# Every wallpaper in the app, as the loop its card opens, in about the card's look:
# slug|scene|seconds in before recording|extra environment
PREVIEWS='ant-colony|Ant Colony|4|SNAPSHOT_DEFAULTS=antcolony.day=20261015,antcolony.hour=11
aurora|Aurora|8|AURORA_SEED=1 AURORA_TIME=1794884400 AURORA_SURGE=100 SNAPSHOT_DEFAULTS=aurora.palette=Purple,aurora.speed=2
beehive|Beehive|5|SNAPSHOT_APPEARANCE=dark SNAPSHOT_DEFAULTS=beehive.day=20261120,beehive.hour=15,beehive.pace=2
black-hole|Black Hole|2.5|SNAPSHOT_DEFAULTS=blackhole.speed=2
canopy|Canopy|5|SNAPSHOT_DEFAULTS=canopy.seed=3,canopy.date=2026-07-15,canopy.hour=15.5,latitude=42,longitude=-88
dappled-light|Dappled Light|4|SNAPSHOT_DEFAULTS=dappled.previewTime=1,dappled.previewHour=18.2,dappled.date=2026-09-26,dappled.weather=1,dappled.seed=6,dappled.tree=1,dappled.fallAt=6,dappled.birdAt=900 SNAPSHOT_APPEARANCE=light
earth-from-orbit|Earth from Orbit|4|EARTH_AT=1794837600 SNAPSHOT_DEFAULTS=latitude=25,longitude=78,earth.previewStorm=1
etching|Etching|4|SNAPSHOT_DEFAULTS=etching.drawn=0.676,etching.picture=1,etching.speed=32
fireflies|Fireflies|8|SNAPSHOT_DEFAULTS=fireflies.seed=2
fish-tank|Fish Tank|4|SNAPSHOT_APPEARANCE=light SNAPSHOT_DEFAULTS=tank.seed=7
flowing-gradient|Flowing Gradient|4|GRADIENT_SEED=2 SNAPSHOT_APPEARANCE=dark SNAPSHOT_DEFAULTS=gradient.palette=Midnight,gradient.ribbonsOn=1,gradient.previewTime=1,gradient.previewHour=15
galaxy|Galaxy|4|SNAPSHOT_DEFAULTS=galaxy.seed=3,galaxy.kind=Whirlpool
jellyfish|Jellyfish|5|SNAPSHOT_DEFAULTS=jellyfish.seed=22 SNAPSHOT_APPEARANCE=light
kelp-forest|Kelp Forest|5|SNAPSHOT_DEFAULTS=kelp.seed=5 SNAPSHOT_APPEARANCE=light
lava-lamp|Lava Lamp|101|SNAPSHOT_DEFAULTS=lava.palette=Coral LAVA_SEED=11
night-sky|Night Sky|4|SNAPSHOT_DEFAULTS=sky.date=2026-11-14T23:27:00Z
meander|Meander|2.5|SNAPSHOT_DEFAULTS=meander.seed=13,meander.colors=Rainforest,meander.speed=2 SNAPSHOT_APPEARANCE=dark
murmuration|Murmuration|20|SNAPSHOT_DEFAULTS=murmuration.light=5,murmuration.ground=0 MURMURATION_SEED=3
nebula|Nebula|4|SNAPSHOT_DEFAULTS=nebula.seed=1,nebula.palette=Hubble
pixel-city|Pixel City|30|SNAPSHOT_DEFAULTS=city.place=0,city.previewTime=1,city.previewHour=16.9,city.previewDay=1,city.day=349
pixel-railway|Pixel Railway|40|RAILWAY_SEED=4 RAILWAY_ERA=transition SNAPSHOT_DEFAULTS=railway.previewTime=1,railway.previewHour=12,railway.previewDay=1,railway.day=196
pixel-spaceport|Pixel Spaceport|23|SNAPSHOT_DEFAULTS=spaceport.rocket.falcon9=0,spaceport.rocket.heavy=0,spaceport.rocket.newglenn=0,spaceport.rocket.vulcan=0,spaceport.rocket.electron=0,spaceport.rocket.sls=0,spaceport.rocket.shuttle=0,spaceport.rocket.saturn=0,spaceport.rocket.ariane6=0,spaceport.rocket.ariane=0,spaceport.rocket.titan=0,spaceport.rocket.atlas=0,spaceport.rocket.redstone=0,spaceport.rocket.soyuz=0,spaceport.rocket.longmarch=0,spaceport.rocket.h3=0,spaceport.rocket.lvm3=0,spaceport.previewTime=1,spaceport.previewHour=16.35
pixel-window-seat|Pixel Window Seat|5|SEAT_AT=30500 SNAPSHOT_DEFAULTS=seat.previewTime=1,seat.previewHour=9
rain-on-glass|Rain on Glass|4|SNAPSHOT_DEFAULTS=rain.palette=Hamburg,rain.seed=412 SNAPSHOT_APPEARANCE=dark
saturns-rings|Saturn'\''s Rings|5|SNAPSHOT_DEFAULTS=saturn.view=3,saturn.face=1,saturn.speed=4,saturn.moment=28,saturn.date=2026-11-22T02:00:00Z
schlieren|Schlieren|40|SNAPSHOT_DEFAULTS=schlieren.palette=Candlelight,schlieren.filter=0,schlieren.source=3
space-tour|Space Tour|4|SNAPSHOT_DEFAULTS=deep.photo=deep-pillars-webb.heic
turing-patterns|Turing Patterns|40|SNAPSHOT_DEFAULTS=turing.pattern=4,turing.palette=Lagoon,turing.seed=3
weather|Weather|4|SNAPSHOT_DEFAULTS=weather.lock=2,weather.previewTime=1,weather.previewHour=16.45,weather.seed=2
wind|Wind|4|SNAPSHOT_DEFAULTS=wind.zoom=2,wind.map=2'

# Every wallpaper in the app, as 16:10 stills for the cards on the glass pane: slug|screenshot in docs/images.
CARDS='ant-colony|ant-colony
aurora|aurora-purple
beehive|beehive
black-hole|black-hole
canopy|canopy
dappled-light|dappled-light-golden
earth-from-orbit|earth-from-orbit
etching|etching
fireflies|fireflies
fish-tank|fish-tank-day
flowing-gradient|flowing-gradient
galaxy|galaxy-whirlpool
jellyfish|jellyfish
kelp-forest|kelp-forest
lava-lamp|lava-lamp
night-sky|night-sky
meander|meander
murmuration|murmuration-blue-hour
nebula|nebula-hubble
pixel-city|pixel-city-dusk
pixel-railway|pixel-railway
pixel-spaceport|pixel-spaceport
pixel-window-seat|pixel-window-seat
rain-on-glass|rain-on-glass-night
saturns-rings|saturns-rings
schlieren|schlieren
space-tour|space-tour
turing-patterns|turing-patterns
weather|weather-sunset
wind|wind'

mkdir -p "$OUT"
if [ $# -eq 0 ] || echo " $* " | grep -qE " (cards|card-[a-z-]+) "; then
    echo "$CARDS" | while IFS='|' read -r slug shot; do
        [ $# -gt 0 ] && ! echo " $* " | grep -qE " (cards|card-$slug) " && continue
        ffmpeg -nostdin -loglevel error -y -i "docs/images/$shot.jpg" \
            -vf "scale=640:400:force_original_aspect_ratio=increase:flags=lanczos,crop=640:400" -q:v 4 "$OUT/card-$slug.jpg"
    done
fi
# Renders LOOP + FADE seconds of a scene into $1/master.mp4, with the last FADE seconds crossfaded into the first
# FADE, so the loop's end runs straight into its start. Args: dir scene seconds-in extra-environment.
render() {
    rd=$1
    rm -rf "$rd" && mkdir -p "$rd"
    echo "== $2: rendering $((LOOP + FADE)) s"
    # $4 is a list of NAME=value words, read as the shell reads them so one can be quoted (a palette's name with a space in it)
    eval "env SNAPSHOT_SCENE=\"\$2\" SNAPSHOT_DIR=\"\$rd\" SNAPSHOT_SECONDS=\"\$3\" SNAPSHOT_MOVIE=$((LOOP + FADE)) \
        SNAPSHOT_MOVIE_FPS=30 $4 swift test -c release -Xswiftc -enable-testing --filter everySceneRenders" </dev/null >"$rd/test.log" 2>&1 ||
        { tail -20 "$rd/test.log"; exit 1; }
    echo "== $2: looping and encoding"
    ffmpeg -nostdin -loglevel error -y -framerate 30 -start_number 1 -i "$rd/$2-%03d.png" -filter_complex \
        "[0]split[a][b];[a]trim=start=$FADE,setpts=PTS-STARTPTS[main];[b]trim=end=$FADE,setpts=PTS-STARTPTS[head];[main][head]xfade=transition=fade:duration=$FADE:offset=$((LOOP - FADE)),format=yuv420p" \
        -c:v libx264 -crf 10 -preset fast "$rd/master.mp4"
    rm -f "$rd"/*.png # about 2 GB a work; the master is enough to re-encode from
}

# Encodes $1 through the filter $2 as $3.av1.mp4, $3.hevc.mp4 and a poster of its first frame, $3.jpg.
encode() {
    ffmpeg -nostdin -loglevel error -y -i "$1" -vf "$2" -an -pix_fmt yuv420p -g 150 -movflags +faststart \
        -c:v libsvtav1 -preset 5 -crf 36 -svtav1-params tune=0 "$3.av1.mp4"
    ffmpeg -nostdin -loglevel error -y -i "$1" -vf "$2" -an -pix_fmt yuv420p -g 150 -movflags +faststart \
        -c:v libx265 -crf 26 -preset slow -tag:v hvc1 -x265-params log-level=error "$3.hevc.mp4"
    ffmpeg -nostdin -loglevel error -y -i "$1" -vf "$2" -frames:v 1 -q:v 4 "$3.jpg"
}

# The app's menu tile for a wallpaper: its preview loop at the size of the tile under the pointer, and that file's own
# first frame as the tile's picture, so the picture is exactly where the loop starts. The matrix is tagged so the app's
# decoder reads the colours as ffmpeg wrote them. Args: slug.
tile() {
    to=Sources/Atrium/Resources/menu-$1
    ffmpeg -nostdin -loglevel error -y -i "$OUT/preview-$1.hevc.mp4" -vf "scale=400:-2:flags=lanczos" -an -pix_fmt yuv420p \
        -colorspace smpte170m -color_primaries bt709 -color_trc iec61966-2-1 -color_range tv -g 60 -movflags +faststart \
        -c:v libx265 -crf 26 -preset slow -tag:v hvc1 -x265-params log-level=error "$to.mp4"
    ffmpeg -nostdin -loglevel error -y -i "$to.mp4" -frames:v 1 -q:v 2 "$to.jpg"
}

# `site/media.sh tiles` remakes every menu tile from the preview loops already made, and nothing else.
if [ "$1" = tiles ]; then
    echo "$PREVIEWS" | while IFS='|' read -r slug rest; do tile "$slug"; done
    ls -l Sources/Atrium/Resources/menu-* | awk '{s += $5} END {print "   " NR " files, " s / 1e6 " MB"}'
    exit
fi

echo "$WORKS" | while IFS='|' read -r slug scene focal seconds extra phone; do
    [ $# -gt 0 ] && ! echo " $* " | grep -q " $slug " && continue
    dir="$TMP/$slug"
    render "$dir" "$scene" "$seconds" "$extra"
    small=$dir # the master the phone and laptop loops come from
    [ -n "$phone" ] && { render "$dir-phone" "$scene" "$seconds" "$phone"; small=$dir-phone; }
    w=$(ffprobe -v error -select_streams v -show_entries stream=width -of csv=p=0 "$dir/master.mp4")
    h=$(ffprobe -v error -select_streams v -show_entries stream=height -of csv=p=0 "$dir/master.mp4")
    slab=$((h * 3 / 4 / 2 * 2)) x=$((w * focal / 100 - h * 3 / 8))
    [ $x -lt 0 ] && x=0
    [ $x -gt $((w - slab)) ] && x=$((w - slab))
    for size in desktop phone laptop; do
        case $size in
            desktop) vf="scale=2560:-2:flags=lanczos" src=$dir ;;
            phone) vf="crop=$slab:$h:$x:0,scale=1080:1440:flags=lanczos" src=$small ;;
            laptop) vf="scale=960:-2:flags=lanczos" src=$small ;; # the small laptop's screen on portrait phones (laptop.js)
        esac
        encode "$src/master.mp4" "$vf" "$OUT/$slug-$size"
    done
    ls -lh "$OUT/$slug"-* | awk '{print "   " $5 "\t" $9}'
done
echo "$PREVIEWS" | while IFS='|' read -r slug scene seconds extra; do
    [ $# -gt 0 ] && ! echo " $* " | grep -qE " (previews|preview-$slug) " && continue
    render "$TMP/preview-$slug" "$scene" "$seconds" "$extra"
    encode "$TMP/preview-$slug/master.mp4" "scale=1280:-2:flags=lanczos" "$OUT/preview-$slug"
    tile "$slug"
    ls -lh "$OUT/preview-$slug".* | awk '{print "   " $5 "\t" $9}'
done
