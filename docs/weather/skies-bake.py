"""Bakes Weather's photographed grey skies (docs/weather/skies.md): Resources/weather-sky-*.jpg from three CC0 sky
panoramas of Poly Haven's, credited in weather-credits.tsv.

    python3 -I docs/weather/skies-bake.py <folder of the 8k .hdr originals> Sources/Atrium/Resources

Each picture is the low band of one panorama, the whole horizon round by 0 to 45 degrees up, kept as its structure
alone: the cloud's brightness over its own smooth trend, about 1, stored as a grey JPEG at 127.5 to the unit with the
horizon in its bottom row. The trend takes out the photographer's Sun side, the brightening toward the horizon and
the exposure, which Weather's own light puts back for the hour. It prints what `PhotoSky.Photo` (WeatherSkies.swift)
needs of each: the spread of the structure about 1, and the structure a given share of the sky is darker than, which
is where a broken layer opens.

Needs numpy, Pillow and ffmpeg (which reads Radiance .hdr).
"""
import json, subprocess, sys
import numpy as np
from PIL import Image

TOP = 45.0          # degrees of elevation the band covers
SIZE = (4096, 512)  # the picture, before its wrapped column: 11.4 px a degree each way

# name, the panorama, the elevation (degrees) under which it is land, and sectors (from, to, degrees of bearing by
# column) where trees stand higher than that.
SKIES = [
    ('stratocumulus', 'farmland_overcast', 4.0, [(6, 46, 5.5)]),  # a line of trees stands to 4.5 degrees there
    ('nimbostratus', 'mud_road_puresky', 1.5, []),
    ('base', 'overcast_soil_puresky', 1.5, []),
]

def load(path, y0, rows):
    """Rows y0 ..< y0 + rows of a panorama as linear float RGB, through ffmpeg."""
    info = json.loads(subprocess.run(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries', 'stream=width,height',
                                      '-of', 'json', path], capture_output=True, check=True).stdout)['streams'][0]
    w = info['width']
    raw = subprocess.run(['ffmpeg', '-v', 'error', '-i', path, '-vf', 'crop=%d:%d:0:%d' % (w, rows, y0), '-f', 'rawvideo',
                          '-pix_fmt', 'gbrpf32le', '-'], capture_output=True, check=True).stdout
    a = np.frombuffer(raw, np.float32).reshape(3, rows, w)
    return np.stack([a[2], a[0], a[1]], -1)  # the planes are G, B, R

def blur(a, sigma, axis):
    """A gaussian blur of `sigma` pixels along one axis, wrapping round it."""
    f = np.fft.rfftfreq(a.shape[axis])
    shape = [1] * a.ndim
    shape[axis] = -1
    return np.fft.irfft(np.fft.rfft(a, axis=axis) * np.exp(-2 * (np.pi * sigma * f) ** 2).reshape(shape), a.shape[axis], axis=axis)

def structure(path, floor, trees, sigma=(5.0, 20.0)):
    """The sky's luminance over its own trend (a blur of `sigma` degrees up and round), row 0 at the horizon."""
    h = 4096                                           # an 8k panorama: 8192 x 4096
    per = h / 180.0                                    # pixels a degree
    y0 = int(h / 2 - (TOP + 3) * per)
    lum = np.maximum(load(path, y0, h // 2 - y0) @ np.array([0.2126, 0.7152, 0.0722], np.float32), 1e-6)[::-1]
    w = lum.shape[1]
    low = np.full(w, floor)
    for a0, a1, el in trees:
        low[int(a0 / 360 * w): int(a1 / 360 * w)] = el
    low = blur(low, per * 2, 0)
    up = np.arange(lum.shape[0])[:, None]
    cut = np.round(low * per).astype(int)[None, :]
    lum = np.take_along_axis(lum, np.broadcast_to(np.maximum(up, cut), lum.shape), 0)  # the land takes the sky's lowest row
    lum = np.minimum(lum, np.median(lum) * 4)          # the Sun's glare, where it shows through, would swamp the trend
    logl = np.log(lum)
    pad = int(8 * per)                                 # mirrored past both ends, so the trend has no edge
    padded = np.concatenate([logl[::-1][-pad:], logl, logl[::-1][:pad]], 0)
    rim = int(4 * sigma[0] * per)                      # and held beyond that, since the blur wraps
    padded = np.pad(padded, ((rim, rim), (0, 0)), mode='edge')
    trend = blur(blur(padded, sigma[0] * per, 0), sigma[1] * per, 1)[rim + pad: rim + pad + logl.shape[0]]
    s = np.exp(logl - trend)
    s /= s[int(3 * per): int(30 * per)].mean()
    # The brightest gaps, and a strip of clear sky under a deck's far edge, run to 3 and more: eased in under 1.7, so
    # they stay the bright parts without burning out (or, turned over at night, standing as black holes).
    s = np.where(s > 1.2, 1.2 + (s - 1.2) / (1 + (s - 1.2) / 0.5), s)
    # Under the floor there is no sky: the eight degrees over it are drawn down to the horizon, stretched to fill.
    # Carried straight down, the lowest row stood as stripes; smoothed along the horizon and faded out, as soft
    # pillars, which a broken layer opened as arches.
    reach = cut + int(8 * per)
    row = np.where(up < reach, cut + (reach - cut) * up / reach, up)
    under, part = np.floor(row).astype(int), row - np.floor(row)
    s = (np.take_along_axis(s, np.broadcast_to(under, s.shape), 0) * (1 - part)
         + np.take_along_axis(s, np.broadcast_to(np.minimum(under + 1, s.shape[0] - 1), s.shape), 0) * part)[: int(TOP * per)]
    # The top five degrees fade to the plain mean: the shader holds anything higher (a tall display's top) to the top
    # row, which would otherwise stand as streaks toward the zenith.
    rows = s.shape[0]
    fade = np.clip((rows - 1 - np.arange(rows)) / (5 * per), 0, 1)[:, None]
    return (1 + (s - 1) * fade).astype(np.float32), per

if __name__ == '__main__':
    originals, out = sys.argv[1], sys.argv[2]
    size = tuple(int(v) for v in sys.argv[3].split('x')) if len(sys.argv) > 3 else SIZE
    for name, source, floor, trees in SKIES:
        s, per = structure('%s/%s_8k.hdr' % (originals, source), floor, trees)
        image = Image.fromarray(np.clip(s[::-1] * 127.5, 0, 255).astype(np.uint8), 'L')  # the horizon in the bottom row
        if image.size != size: image = image.resize(size, Image.LANCZOS)
        whole = Image.new('L', (size[0] + 1, size[1]))  # the first column again after the last, so the join is smoothed over
        whole.paste(image, (0, 0))
        whole.paste(image.crop((0, 0, 1, size[1])), (size[0], 0))
        whole.save('%s/weather-sky-%s.jpg' % (out, name), quality=88)
        band = s[int(4 * per): int(40 * per)]         # what a view shows
        print('%s (%s): spread %.3f; darker than this for 50%%, 60%% ... 90%%, 95%% of the sky: %s' % (
            name, source, band.std(), ', '.join('%.3f' % q for q in np.percentile(band, [50, 60, 70, 80, 90, 95]))))
