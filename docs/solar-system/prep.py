#!/usr/bin/env python3
"""Cuts a photo tour's photos: level the black of space, crop to the subject, cap the size, save HEIC + a thumbnail.

    SOLAR_ORIGINALS=/path/to/originals/solar python3 prep.py [name ...]             # the Solar System (this folder's photos.py)
    TOUR=deep SOLAR_ORIGINALS=/path/to/originals/solar python3 prep.py [name ...]   # deep space (../deep-space/photos.py)
Writes Sources/Atrium/Resources/<prefix>-<name>.heic, <prefix>-thumb-<group>.jpg, and <prefix>-photos.tsv (or into TOUR_OUT,
to look a whole run over before it replaces anything; a run into an empty folder has to cut every photo). The originals
aren't in the repo (about 12 GB): they are kept in ~/Development/atrium-space-tour-sources, each one's address, size and
SHA-256 are in originals.tsv beside this script, and `src` is its path under SOLAR_ORIGINALS.
Needs numpy, Pillow, scipy, and ffmpeg for 16-bit TIFFs.
"""
import io, json, math, os, subprocess, sys, tempfile
import numpy as np
from PIL import Image, ImageCms
from scipy import ndimage

Image.MAX_IMAGE_PIXELS = None
HERE = os.path.dirname(os.path.abspath(__file__))
PREFIX = os.environ.get('TOUR', 'solar')
TABLES = {'solar': HERE, 'deep': os.path.join(HERE, '../deep-space')}[PREFIX]
ORIGINALS = os.environ.get('SOLAR_ORIGINALS', os.path.join(HERE, 'originals'))
RES = os.environ.get('TOUR_OUT', os.path.join(HERE, '../../Sources/Atrium/Resources'))
# The screen a photo is cut to stay sharp on: a 16-inch MacBook Pro's, in pixels.
SCREEN = (3456, 2234)
SRGB = ImageCms.ImageCmsProfile(ImageCms.createProfile('sRGB')).tobytes()
sys.path.insert(0, TABLES)
from photos import PHOTOS, HEADER  # noqa: E402


def load(path, crop=None, plenty=None):
    """RGB floats 0..1, colour-managed to sRGB when the file carries a profile, the size of the whole frame they were
    taken from, and whether `crop` (fractions) was taken: it is taken before converting, so a 30,000-pixel panorama
    never becomes gigabytes of floats. `plenty` says how much of the cropped photo is plenty (p -> fraction): a JPEG
    with several times that is decoded at a half, quarter or eighth, as a 400-megapixel mosaic is 5 GB of floats
    otherwise, and then the whole frame's size is the reduced one."""
    try:
        im = Image.open(path)
        if im.mode in ('RGB', 'RGBA', 'L', 'P', 'CMYK', 'LA'):
            W, H = im.size
            x0, y0, x1, y1 = crop or (0, 0, 1, 1)
            if plenty and im.format == 'JPEG':
                less = max(1, 2 ** int(math.log2(max(1 / plenty((x1 - x0) * W, (y1 - y0) * H), 1))))
                if less > 1:
                    im.draft('RGB', (W // min(less, 8), H // min(less, 8)))
                    W, H = im.size
            if crop:
                im = im.crop((int(x0 * W), int(y0 * H), int(x1 * W), int(y1 * H)))
            if 'icc_profile' in im.info:
                src = ImageCms.ImageCmsProfile(io.BytesIO(im.info['icc_profile']))
                im = ImageCms.profileToProfile(im.convert('RGB'), src, ImageCms.createProfile('sRGB'), outputMode='RGB')
            return np.asarray(im.convert('RGB'), dtype=np.float32) / 255, (W, H), bool(crop)
    except Exception:
        pass
    probe = json.loads(subprocess.check_output(['ffprobe', '-v', 'error', '-select_streams', 'v:0', '-show_entries',
                                                'stream=width,height', '-of', 'json', path]))['streams'][0]
    raw = subprocess.check_output(['ffmpeg', '-v', 'error', '-i', path, '-frames:v', '1', '-f', 'rawvideo', '-pix_fmt', 'rgb48le', '-'])
    return (np.frombuffer(raw, dtype='<u2').reshape(probe['height'], probe['width'], 3).astype(np.float32) / 65535,
            (probe['width'], probe['height']), False)


def scale(p, w, h):
    """How much of a w × h photo to keep, as a fraction of its size. A whole world at most 3200 px (`cap`), a close-up
    4096, a long strip 2600 on its short side: but never less than covers SCREEN a pixel to a pixel halfway through
    its zoom, where the photo has the pixels. Capped by its long side alone, a tall photo (Webb's Pillars, 2365 px
    wide) or a whole world filling the screen was magnified 1.3 to 1.5 times on a 14-inch MacBook Pro (2026-12-02).
    `shrink` takes an upscaled original back toward its real sharpness, and such a one is worth no more. The 22 close-ups
    cut before 2026-09-28 and never since carry the `cap` they were cut at, so cutting one again doesn't shrink it."""
    f = min(1, p.get('cap', 3200 if p['kind'] == 'disc' else 4096) / max(w, h))  # close-ups at 5120 until 2026-09-28
    if 'cap' not in p and p['kind'] in ('closeup', 'surface') and max(w, h) / min(w, h) > 2:  # a long strip: keep its short side
        f = min(1, 2600 / min(w, h))  # 3400 until 2026-09-28
    if 'shrink' in p:
        return f * p['shrink']
    k = math.sqrt(p.get('zoom', 1.25))  # the Zoom setting's default
    edge = 0.9 if p['kind'] == 'disc' else 1  # filling the screen, a whole world stays 5% in from its edges
    return max(f, min(1, max(k * SCREEN[0] / (w * edge), k * SCREEN[1] / (h * edge))))


# The rule, checked on every run: Webb's Pillars keep 3864 px across, a square world 4293, and a halved original stays halved.
assert round(8423 * scale(dict(kind='closeup'), 8423, 14589)) == 3864 and round(9000 * scale(dict(kind='disc'), 9000, 9000)) == 4293
assert scale(dict(kind='closeup', shrink=0.5), 8192, 6000) == 0.25


def level(a, black=None):
    """Sets space to true black: the black point is the border's median plus 3 sigma of its noise, and a soft toe
    (y²/(y+t)) keeps faint haze and night sides rather than clipping them."""
    if black is None:
        edge = np.concatenate([a[:8].reshape(-1, 3), a[-8:].reshape(-1, 3), a[:, :8].reshape(-1, 3), a[:, -8:].reshape(-1, 3)])
        edge = edge[edge.sum(1) > 0] if (edge.sum(1) > 0).mean() > 0.2 else edge  # skip a padded frame of pure black
        med = np.median(edge, axis=0)
        sigma = 1.4826 * np.median(np.abs(edge - med), axis=0)
        black = med + 3 * sigma
    black = np.asarray(black, dtype=np.float32)
    y = np.clip((a - black) / (1 - black), 0, None)
    return y * y / (y + 0.015)


def bbox(a, thresh=0.04):
    """The world's box: the biggest bright blob, so stars and stray moons don't widen it."""
    lum = a @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    small = max(1, max(a.shape[:2]) // 800)
    mask = ndimage.binary_closing(lum[::small, ::small] > thresh, iterations=3)
    labels, n = ndimage.label(mask)
    if n == 0:
        return 0, 0, a.shape[1], a.shape[0]
    sizes = ndimage.sum(mask, labels, range(1, n + 1))
    ys, xs = np.nonzero(labels == 1 + int(np.argmax(sizes)))
    return xs.min() * small, ys.min() * small, (xs.max() + 1) * small, (ys.max() + 1) * small


def despeckle(a, t):
    """Replaces specks that stand out from their 5-pixel neighbourhood by more than t (JunoCam's grid of dark marks,
    Cassini's cosmic-ray hits) with the neighbourhood's median: darker ones for t > 0, brighter ones for t < 0."""
    lum = a @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32)
    bad = ndimage.binary_dilation((ndimage.median_filter(lum, 5) - lum) * np.sign(t) > abs(t))
    for c in range(3):
        a[..., c][bad] = ndimage.median_filter(a[..., c], 7)[bad]
    print(f"  despeckled {bad.mean() * 100:.2f}% of pixels")
    return a


def fade(a, p):
    """`vignette`: an oval fade for a photo whose whole background is lit (Titan before Saturn): no corners. `feather`:
    a photo cut off at its edges, or with no black around it, fades out there."""
    if p.get('vignette'):  # an oval fade, for a photo whose whole background is lit (Titan before Saturn): no corners
        h, w = a.shape[:2]
        yy, xx = np.mgrid[0:h, 0:w]
        r = np.sqrt(((xx + 0.5) / w * 2 - 1) ** 2 + ((yy + 0.5) / h * 2 - 1) ** 2)
        t = np.clip((r - (1 - p['vignette'])) / p['vignette'], 0, 1)
        a = a * (1 - t * t * (3 - 2 * t))[..., None]
    if p.get('feather'):  # a photo cut off at its edges, or with no black around it (Titan before the rings), fades out there
        h, w = a.shape[:2]
        f = p['feather'] * min(w, h)
        ramp = lambda n: np.clip(np.minimum(np.arange(n) + 0.5, n - np.arange(n) - 0.5) / f, 0, 1) ** 2 * (3 - 2 * np.clip(np.minimum(np.arange(n) + 0.5, n - np.arange(n) - 0.5) / f, 0, 1))
        a = a * (ramp(h)[:, None] * ramp(w)[None, :])[..., None]
    return a


def pad_crop(a, x0, y0, x1, y1):
    """Crops, padding with black past the photo's edges."""
    out = np.zeros((y1 - y0, x1 - x0, 3), dtype=a.dtype)
    sx0, sy0, sx1, sy1 = max(x0, 0), max(y0, 0), min(x1, a.shape[1]), min(y1, a.shape[0])
    out[sy0 - y0:sy1 - y0, sx0 - x0:sx1 - x0] = a[sy0:sy1, sx0:sx1]
    return out


def resize(a, w, h):
    chans = [np.asarray(Image.fromarray(a[..., c].astype(np.float32), 'F').resize((w, h), Image.LANCZOS)) for c in range(3)]
    return np.stack(chans, -1)


def save_heic(a, out, quality):
    rgb = (np.clip(a, 0, 1) * 255 + np.random.uniform(-0.5, 0.5, a.shape)).clip(0, 255).astype(np.uint8)
    with tempfile.NamedTemporaryFile(suffix='.png') as tmp:
        Image.fromarray(rgb).save(tmp.name, icc_profile=SRGB)
        subprocess.check_call(['sips', '-s', 'format', 'heic', '-s', 'formatOptions', str(quality), tmp.name, '--out', out],
                              stdout=subprocess.DEVNULL)


def thumb(a, disc, out):
    """A 152×92 swatch for Settings: a whole world fills its height, a close-up is cut from its middle."""
    h, w = a.shape[:2]
    if disc:
        side = max(w, h) * 0.9
        cw, ch = side * 152 / 92 * 0.62, side * 0.62  # closer in than the whole disc, so small worlds read
    else:
        ch = min(h, w * 92 / 152); cw = ch * 152 / 92
    x0, y0 = int(w / 2 - cw / 2), int(h / 2 - ch / 2)
    part = pad_crop(a, x0, y0, x0 + int(cw), y0 + int(ch))
    Image.fromarray((np.clip(resize(part, 152, 92), 0, 1) * 255).astype(np.uint8)).save(out, quality=85)


def cut(p):
    """Returns the saved name, the pixels, and the focus in the cut photo (given as fractions of the original)."""
    path = os.path.join(ORIGINALS, p['src'])
    # Twice what it will be cut to is plenty to cut it from (eight times for a whole world, which is boxed first; not where
    # the box is the crop itself, a mosaic's clean rectangle: eight times Roman's Milky Way ran a 36 GB Mac out of memory).
    boxed = p['kind'] == 'disc' and p.get('box') not in ((0, 0, 1, 1), p.get('crop'))
    a, (W0, H0), cropped = load(path, p.get('crop'), lambda w, h: scale(p, w, h) * (8 if boxed else 2))
    ox, oy = 0.0, 0.0  # where the cut photo's corner sits in the original, in original pixels
    if 'mend' in p:  # a gap in the data inside the picture (x0, y0, x1, y1 in the loaded pixels), filled from either side:
        x0, y0, x1, y1 = p['mend']  # the strips beside it, mirrored into it and cross-faded, so the patch keeps the ground's grain
        w, t = x1 - x0, np.linspace(0, 1, x1 - x0)[:, None]
        a = np.array(a)
        a[y0:y1, x0:x1] = a[y0:y1, x0 - w:x0][:, ::-1] * (1 - t) + a[y0:y1, x1:x1 + w][:, ::-1] * t
    if 'crop' in p:  # x0, y0, x1, y1 as fractions: labels, borders, neighbours
        x0, y0, x1, y1 = p['crop']
        ox, oy = int(x0 * W0), int(y0 * H0)
        if not cropped:
            a = a[oy:int(y1 * H0), ox:int(x1 * W0)]
    if p.get('flip'):  # NASA publishes DART's last images mirrored top to bottom, as the detector saw them
        a = a[::-1].copy()
    if p.get('despeckle'):
        a = despeckle(np.array(a), p['despeckle'])
    if p.get('gain'):
        a = a * p['gain']
    if 'saturation' in p:  # an over-stretched conversion (Mars Express's globes) back toward the planet's own colour
        lum = (a @ np.array([0.2126, 0.7152, 0.0722], dtype=np.float32))[..., None]
        a = lum + (a - lum) * p['saturation']
    if p['kind'] == 'disc':
        if not p.get('keepblack'):
            a = level(a, p.get('black'))
        a = fade(a, p)
        if 'box' in p:  # a crescent's box needs giving, or it's only the lit part; fractions of the original
            bx0, by0, bx1, by1 = p['box']
            x0, y0, x1, y1 = int(bx0 * W0 - ox), int(by0 * H0 - oy), int(bx1 * W0 - ox), int(by1 * H0 - oy)
        else:
            x0, y0, x1, y1 = bbox(a)
        m = p.get('margin', 0.07) * max(x1 - x0, y1 - y0)
        a = pad_crop(a, int(x0 - m), int(y0 - m), int(x1 + m), int(y1 + m))
        ox, oy = ox + int(x0 - m), oy + int(y0 - m)
    else:
        a = fade(a, p)  # a small photo from the ground, shown whole on black
    h, w = a.shape[:2]
    f = scale(p, w, h)
    if f < 1:
        a = resize(a, round(w * f), round(h * f))
    fx, fy = p.get('at', (None, None))
    focus = (0.5, 0.5) if fx is None else ((fx * W0 - ox) / w, (fy * H0 - oy) / h)
    name = f"{PREFIX}-{p['name']}.heic"
    # Deep space was at 60 until 2026-12-02: its dark haze broke into blocks (Rho Ophiuchi), which 80 all but clears.
    save_heic(a, os.path.join(RES, name), p.get('quality', 80))
    return name, a, focus


# Photos not cut this run keep the focus the table already has for them.
TSV = os.path.join(RES, f'{PREFIX}-photos.tsv')
FOCUS = {r[0]: tuple(float(v) for v in r[7].split(',')[:2]) for r in (l.rstrip('\n').split('\t') for l in open(TSV) if not l.startswith('#'))
         if len(r) > 7 and r[7]} if os.path.exists(TSV) else {}


def pixels(name):
    """A saved photo's width and height, for the table: the tour chooses by how much of a screen a photo can take."""
    out = subprocess.check_output(['sips', '-g', 'pixelWidth', '-g', 'pixelHeight', os.path.join(RES, name)], text=True)
    size = 'x'.join(l.split()[-1] for l in out.splitlines()[1:3])
    assert 'x' in size, f'{name} is not in {RES}: cut it first (sips only warns, and the table would get a row with no size)'
    return size


def segments(p):
    """A long panorama as `split` overlapping pieces along its length, each a view of its own, so none is huge to decode
    and each visit pans a piece of it."""
    n = p.get('split', 1)
    if n == 1:
        return [p]
    x0, y0, x1, y1 = p.get('crop', (0, 0, 1, 1))
    width = (x1 - x0) / n * 1.15  # a little overlap
    step = (x1 - x0 - width) / (n - 1)
    return [dict(p, name=f"{p['name']}-{i + 1}", base=p['name'], crop=(x0 + i * step, y0, x0 + i * step + width, y1)) for i in range(n)]


def main(only):
    rows, thumbs = [], {}
    for p in [q for p in PHOTOS for q in segments(p)]:
        body = p['body']
        group = p.get('group', body)  # what Show holds the tour on: the body itself, or a kind of object
        slug = group.lower().replace(' ', '-')
        if p['kind'] == 'live':
            rows.append([f'live-{slug}', body, p['credit'], p['licence'], p['source'], p['caption'], 'live', ''])
            continue
        name = f"{PREFIX}-{p['name']}.heic"
        if not only or p['name'] in only or p.get('base') in only:
            name, a, focus = cut(p)
            if slug not in thumbs and (p.get('thumb') or not any(q.get('group', q['body']) == group and q.get('thumb') for q in PHOTOS)):
                thumb(a, p['kind'] == 'disc', os.path.join(RES, f'{PREFIX}-thumb-{slug}.jpg'))
            print(f"{name}: {a.shape[1]}x{a.shape[0]}, {os.path.getsize(os.path.join(RES, name)) / 1e6:.2f} MB, focus {focus[0]:.2f},{focus[1]:.2f}", flush=True)
            FOCUS[name] = focus
        thumbs.setdefault(slug, True)
        focus = tuple(FOCUS.get(name, (0.5, 0.5))) + ((p['zoom'],) if 'zoom' in p else ())
        rows.append([name, body, p['credit'], p['licence'], p['source'], p['caption'], p['kind'], ','.join(f'{v:.3g}' for v in focus),
                     group if group != body else '', pixels(name)])
    with open(TSV, 'w') as f:
        f.write(HEADER)
        for r in rows:
            f.write('\t'.join(r) + '\n')


if __name__ == '__main__':
    main(set(sys.argv[1:]))
