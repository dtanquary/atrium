#!/usr/bin/env python3
"""A place for Atrium's Weather wallpaper from a photograph: docs/weather/places.md, Adding a place, is the recipe this
is a step of, and says how to judge what it makes.

  python3 -P docs/weather/bake.py SOURCE NAME --depth TOOLS/depth --out Sources/Atrium/Resources --work WORK [options]

Writes weather-ground-NAME.heic into --out (the crop 4096 px wide with its sky cut out) and weather-ground-NAME-aux.png
(half as wide: red log distance, log(1 + 3.1 km)/log(32), which the ground shader reads back as (32^r - 1)/3.1 km; green
trees; blue water, which nothing reads yet), and into --work NAME-check.jpg to look at: the cut over magenta, the
distance in grey with a contour every 0.2 and the horizon in cyan, and the trees tinted green over the photograph.
Prints the numbers for the place's entry in WeatherPlace.all, and what to check.

Coordinates on the command line are SOURCE pixels, x right and y down. TOOLS/depth is depth.swift beside this, built,
with its model beside it. Needs Pillow, NumPy and SciPy; -P and not -I, which hides a user's own site-packages.

ponytail: one pass of full-height tiles and a guided filter find the distances, and the trees are whatever has a
leaf's fine texture and is darker than the ground round it. Good for land that is a few broad layers; a place with
fine things standing against the sky at many distances (a forest's edge close by) wants finer tiles and a hand mask.
"""
import argparse, io, os, subprocess, sys, tempfile
import numpy as np
from PIL import Image, ImageCms, ImageDraw, ImageFilter, ImageOps
from scipy import ndimage as ndi

TAN_H = np.tan(np.radians(32))   # the scene's camera is 64 degrees across
# Fort Ord's own files, measured the same way (2026-12-08): what a new place is set against.
FORT_ORD = dict(open_lum=0.448, red=(0.06, 0.19, 0.33, 0.63, 0.88))
SCREENS = (("14-inch MacBook Pro", 1512, 982), ("16:9", 1920, 1080), ("21:9", 2560, 1080), ("on end", 1080, 1920))


def smoothstep(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def resize(a, size, how=Image.BILINEAR):
    """A float array (h, w) or (h, w, c) resized to size (w, h)."""
    if a.ndim == 3:
        return np.dstack([resize(a[..., c], size, how) for c in range(a.shape[2])])
    return np.asarray(Image.fromarray(a.astype(np.float32), "F").resize(size, how))


def depths(tool, pictures):
    """Inverse depth (larger nearer, sky 0) of each PIL picture, from Depth Anything V2 Small, at the model's size."""
    with tempfile.TemporaryDirectory() as tmp:
        args = []
        for i, picture in enumerate(pictures):
            picture.convert("RGB").resize((1036, 784), Image.LANCZOS).save(f"{tmp}/{i}.jpg", quality=95)
            args += [f"{tmp}/{i}.jpg", f"{tmp}/{i}.f32"]
        out = subprocess.run([tool] + args, check=True, capture_output=True, text=True).stdout
        sizes = [tuple(int(v) for v in line.split()[-2:]) for line in out.strip().splitlines()]
        return [np.fromfile(f"{tmp}/{i}.f32", dtype="<f4").reshape(h, w) for i, (w, h) in enumerate(sizes)]


def tiled_depth(tool, photo, size, sky):
    """Inverse depth of the whole crop at `size`: full-height tiles of the model's aspect, each fitted (scale and
    shift) to a pass over the whole picture and feathered together. Returns it, and how far each point is sky
    (0…1): where the tiles' own values are under `sky`, since each tile reads its sky as 0 and sees the skyline
    finer than the whole pass does (the fitted map doesn't keep the 0)."""
    W, H = photo.size
    tw = round(H * 518 / 392)
    starts = [0] if tw >= 0.85 * W else [round(x) for x in np.linspace(0, W - tw, int(np.ceil((W - tw) / (tw * 0.5))) + 1)]
    maps = depths(tool, [photo] + ([photo.crop((x, 0, x + tw, H)) for x in starts] if len(starts) > 1 else []))
    whole = resize(maps[0], size, Image.BICUBIC)
    if len(starts) == 1:
        return whole, (whole < sky).astype(np.float32)
    w, h = size
    total, weight, clear = np.zeros((h, w)), np.zeros((h, w)), np.zeros((h, w))
    for x, tile in zip(starts, maps[1:]):
        x0, x1 = round(x * w / W), round((x + tw) * w / W)
        t = resize(tile, (x1 - x0, h), Image.BICUBIC)
        g = whole[:, x0:x1]
        land = g > 0.003
        a, b = np.polyfit(t[land], g[land], 1) if land.sum() > 100 else (1.0, 0.0)
        ramp = np.minimum(np.arange(x1 - x0) + 1, (x1 - x0) - np.arange(x1 - x0)).astype(float)
        if x0 == 0: ramp[: (x1 - x0) // 2] = ramp.max()
        if x1 == w: ramp[(x1 - x0) // 2:] = ramp.max()
        total[:, x0:x1] += (a * t + b) * ramp
        clear[:, x0:x1] += (t < sky) * ramp
        weight[:, x0:x1] += ramp
    return total / np.maximum(weight, 1e-6), clear / np.maximum(weight, 1e-6)


def guided(guide, src, radius, eps):
    """He's guided filter: `src` smoothed but snapped to the edges of `guide` (the ridgelines)."""
    box = lambda a: ndi.uniform_filter(a, 2 * radius + 1, mode="nearest")
    mg, ms = box(guide), box(src)
    a = (box(guide * src) - mg * ms) / (box(guide * guide) - mg * mg + eps)
    return box(a) * guide + box(ms - a * mg)


def local_mean(rgb, mask, sigmas):
    """The mean colour of `mask`'s pixels round each point: the narrowest of `sigmas` that finds enough of them."""
    out, found = np.zeros_like(rgb), np.zeros(mask.shape, bool)
    for sigma in sigmas:
        weight = ndi.gaussian_filter(mask.astype(np.float32), sigma)
        take = (weight > 0.02) & ~found
        for c in range(3):
            out[..., c][take] = (ndi.gaussian_filter(rgb[..., c] * mask, sigma) / np.maximum(weight, 1e-6))[take]
        found |= take
    out[~found] = rgb[mask].mean(axis=0) if mask.any() else 0
    return out


def joined(mask, row):
    """The parts of `mask` joined to its `row` (0 the top, -1 the foot)."""
    labels, _ = ndi.label(mask)
    keep = np.unique(labels[row])
    return np.isin(labels, keep[keep > 0])


def cut_sky(rgb, sky_coarse, band):
    """Alpha (1 land) and the land's colour with the sky's taken out of the edge, from a coarse sky mask: within
    `band` px of its edge each pixel is matted between the sky's colour and the land's there."""
    sky = joined(sky_coarse, 0)
    land = joined(~sky, -1)            # anything detached above the skyline goes
    sky = ~land
    # The land's colour is taken from close under the edge: a sunlit crest is paler than the slope below it, and
    # matted against that slope's colour it came out half sky.
    # The photograph's own edges are not the land's edge (border_value): eroded from them too, pale ground along the
    # foot and the sides was matted against the sky's colour and came out as holes.
    sure_sky, sure_land = ndi.binary_erosion(sky, iterations=band), ndi.binary_erosion(land, iterations=band // 2, border_value=1)
    unknown = ~(sure_sky | sure_land)
    alpha, out = land.astype(np.float32), rgb.copy()
    if not unknown.any():
        return alpha, out
    y0, y1 = 0, rgb.shape[0]   # the whole picture: all the sky cut away takes the land's colour, which costs the file nothing
    C, U = rgb[y0:y1], unknown[y0:y1]
    S = local_mean(C, sure_sky[y0:y1], [band * 1.5, band * 6])
    L = local_mean(C, sure_land[y0:y1], [band * 0.4, band * 1.5, band * 4])
    d = L - S
    apart = (d * d).sum(axis=2)
    matte = np.clip((((C - S) * d).sum(axis=2) / (apart + 1e-5) - 0.08) / 0.84, 0, 1)
    # Where the land is as pale as the sky (a far ridge in haze) the colours can't say: keep the coarse edge, softened.
    soft = ndi.gaussian_filter(land[y0:y1].astype(np.float32), 2)
    sure = smoothstep(0.03, 0.06, np.sqrt(apart))
    # A true edge is a pixel or three of mixture; a wide band the matte calls half land is a third colour (a pale
    # crest between dark woods and pale cloud), so the matte is pushed to one side or the other.
    a = np.where(U, smoothstep(0.3, 0.7, matte) * sure + soft * (1 - sure), land[y0:y1]).astype(np.float32)
    # Specks and faint veils left floating in the sky go: only what is joined to the land, give or take a twig's gap.
    a *= joined(ndi.binary_dilation(a > 0.3, iterations=2), -1)
    clean = (C - (1 - a[..., None]) * S) / np.maximum(a[..., None], 0.05)
    clean = C + (clean - C) * sure[..., None]   # a pale ridge keeps its own colour: there is no sky's to take out
    clean = np.clip(clean, np.minimum(C, L), np.maximum(C, L))   # never past the land's own colour there
    edge = U & (a > 0.02)
    out[y0:y1][edge] = np.clip(clean, 0, 1)[edge]
    out[y0:y1][a <= 0.02] = L[a <= 0.02]
    alpha[y0:y1] = a
    return alpha, out


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("source"); p.add_argument("name")
    p.add_argument("--depth", required=True, help="the depth tool: docs/weather/depth.swift, built, its model beside it")
    p.add_argument("--out", required=True, help="where the place's two files go (Sources/Atrium/Resources)")
    p.add_argument("--work", required=True, help="a folder outside the repo for the picture to check")
    p.add_argument("--crop", help="x0,y0,x1,y1: the part of the source to use (default all of it)")
    p.add_argument("--top", type=float, default=0.56, help="where the crop's top edge sits, as a fraction of the screen's height: the entry's `top`")
    p.add_argument("--horizon-row", type=float, help="the source row of the eye-level horizon, the entry's `level` (default: just under the lowest skyline)")
    p.add_argument("--near", type=float, default=0, help="km to the nearest ground at the photo's foot (Fort Ord's map: 0)")
    p.add_argument("--far", type=float, default=10, help="km to the far skyline (10 and beyond is the map's limit)")
    p.add_argument("--roll", type=float, default=0, help="degrees to turn the source anticlockwise first, to level a horizon that drops to the right; the other coordinates are then the turned picture's")
    p.add_argument("--flat", type=float, help="for flat ground or sea, with --horizon-row: the height in metres the scene's camera would see it from. Its distances are then a plane's meeting the horizon row, all of it under that row is land, and what stands over the row is as far as --far")
    p.add_argument("--standing", type=float, default=0, help="with --flat: what the model reads as nearer than this fraction of the plane's distance stands up from the ground and takes the model's distance (a butte, a sea stack: 0.5; default 0, nothing does)")
    p.add_argument("--downhill", action="store_true", help="with --flat and --standing: down each column of the map, no land is further than the land above it, and from the top of what stands the distance comes down to the ground without a corner. A butte's slope runs down to the plain in front of it; the plane's distances alone put the plain at the horizon behind the butte's foot, which drew a band of haze across the slope")
    p.add_argument("--backdrop", help="'tol[,gain]': for far land seen through a lot of air with near things standing against it (saguaros before blue mountains): land within tol (about 0.16) of the far skyline's own colour, and joined to it, is as far as --far, and what stands against it takes the distance of its own middle, and none further than what it stands on. The model blurs the two together, which drew a halo round each saguaro in haze and fog. With gain, the backdrop's values in the photo are multiplied by it: a far range is pale with the photograph's own haze, which the scene adds again")
    p.add_argument("--sky", type=float, default=0.006, help="inverse depth (0..1 over the picture) under which a pixel is coarsely sky")
    p.add_argument("--sky-bright", type=float, help="also require sky to be at least this bright (0..1): holds pale far ridges the depth loses")
    p.add_argument("--sky-key", type=float, help="for a plain sky, clear or overcast: the coarse sky is instead whatever is within this (about 0.06) of the sky's own colour at that height, followed down from the top row, and joined to the top. Finds a far tree line and pale roofs, which the model reads as sky; clouds in the sky would be kept as land")
    p.add_argument("--band", type=int, default=14, help="px either side of the coarse skyline, at the photo's width, matted by colour")
    p.add_argument("--solid", help="'x0,y0,x1,y1 / …': boxes that are land whatever their colour, drawn tight (a pale wall on the skyline, the colour of the sky behind it)")
    p.add_argument("--holes", help="'tol,x0,y0,x1,y1 / …': sky the cut left as land (seen through trees, in a notch of a ridge, a wisp of cloud on a far crest): within each box, pixels within tol (about 0.08) of the colour of the sky already cut there are cut too")
    p.add_argument("--fill", type=int, help="sky the cut left inside the land is land: every patch of it up to this many px (at the photo's width) that the land encloses, not joined to the sky above (snow on a far rim, the colour of the cloud behind it; a pale stone at the photo's foot or side, where the cut's band meets the edge)")
    p.add_argument("--patch", help="'x0,y0,x1,y1,dx / …': retouch: each box is covered by the picture dx px to its side, feathered (a post, a pole)")
    p.add_argument("--trees", type=float, default=1, help="scales the tree mask's texture threshold (0 no trees, 2 twice as keen)")
    p.add_argument("--trees-above", type=float, help="a source row: the trees are whatever stands above it, and nothing below it (a far tree line is too fine for its texture to be found, and a crop's leaves have a tree's)")
    p.add_argument("--water", help="water as polygons 'x,y x,y x,y / x,y …', or 'rows:y0,y1' for a full-width band")
    p.add_argument("--balance", help="'r,g,b': what the photo's values are multiplied by, to take a colour cast out of the land (the warm light of a low Sun: 0.9,1,1.18). The scene lights the land itself, by the sky it draws")
    p.add_argument("--sharpen", help="'radius,amount': an unsharp mask on the photo as shipped, for a soft one (2,0.7: a radius in its px, and how much)")
    p.add_argument("--width", type=int, default=4096, help="the shipped photo's width in px (its map is half as wide)")
    p.add_argument("--quality", type=int, default=80, help="the HEIC's quality")
    o = p.parse_args()

    Image.MAX_IMAGE_PIXELS = None
    source = ImageOps.exif_transpose(Image.open(o.source))
    icc = source.info.get("icc_profile")
    source = source.convert("RGB")
    srgb = ImageCms.createProfile("sRGB")
    if icc:   # a photo in Adobe RGB or Display P3, read as if it were sRGB, comes out dull
        source = ImageCms.profileToProfile(source, ImageCms.ImageCmsProfile(io.BytesIO(icc)), srgb, outputMode="RGB")
    if o.roll:
        source = source.rotate(o.roll, resample=Image.BICUBIC)
    for patch in (o.patch or "").split("/"):   # ponytail: a clone from beside it; anything bigger is retouched by hand first
        if not patch.strip(): continue
        px0, py0, px1, py1, dx = [int(v) for v in patch.split(",")]
        mask = Image.new("L", (px1 - px0, py1 - py0), 0)
        ImageDraw.Draw(mask).rectangle([8, 8, px1 - px0 - 9, py1 - py0 - 9], fill=255)
        source.paste(source.crop((px0 + dx, py0, px1 + dx, py1)), (px0, py0), mask.filter(ImageFilter.GaussianBlur(4)))
    x0, y0, x1, y1 = [int(v) for v in o.crop.split(",")] if o.crop else (0, 0, *source.size)
    crop = source.crop((x0, y0, x1, y1))
    PW, AW = o.width, o.width // 2
    PH, AH = round(PW * crop.height / crop.width), round(AW * crop.height / crop.width)
    photo = crop.resize((PW, PH), Image.LANCZOS)
    rgb = np.asarray(photo, np.float32) / 255
    if o.balance:
        rgb = np.clip(rgb * np.array([float(v) for v in o.balance.split(",")], np.float32), 0, 1)
    lum = rgb @ np.array([0.3, 0.59, 0.11], np.float32)
    row = lambda y: (y - y0) / (y1 - y0)   # a source row as a fraction down the crop
    def box(spec):   # a box of the source as slices of the photo
        bx0, by0, bx1, by1 = [float(v) for v in spec]
        return (slice(max(int(row(by0) * PH), 0), max(int(row(by1) * PH), 0)),
                slice(max(int((bx0 - x0) * PW / (x1 - x0)), 0), max(int((bx1 - x0) * PW / (x1 - x0)), 0)))

    # Distance, first as the model's inverse depth.
    inverse, clear = tiled_depth(o.depth, photo, (AW, AH), o.sky)

    # The sky cut, at the photo's size.
    coarse = resize(clear, (PW, PH)) > 0.5
    if o.sky_bright is not None:
        coarse &= ndi.gaussian_filter(lum, 2) > o.sky_bright
    if o.sky_key:   # the sky's colour followed down from the top row, as it pales toward the horizon
        smooth, tone, key = ndi.gaussian_filter(rgb, (0.7, 0.7, 0)), np.median(rgb[0], axis=0), np.zeros((PH, PW), bool)
        for y in range(PH):
            key[y] = np.abs(smooth[y] - tone).max(axis=1) < o.sky_key
            if key[y].mean() > 0.02: tone = np.median(rgb[y][key[y]], axis=0)
        coarse = joined(key, 0)
    floor = PH if not (o.flat and o.horizon_row is not None) else int(row(o.horizon_row) * PH) + 2   # flat: no sky under the horizon
    coarse[floor:] = False
    alpha, colour = cut_sky(rgb, coarse, o.band)
    alpha[floor:], colour[floor:] = 1, rgb[floor:]
    for level in (0.5, 0.9) if o.fill else ():   # holes, then the dimples that are left: a hole's soft rim, a faint one
        pockets, _ = ndi.label(alpha < level)
        inside = np.bincount(pockets.ravel()) <= o.fill
        inside[np.unique(pockets[0])] = False   # the sky itself
        inside[0] = False                       # and the land
        mend = ndi.binary_dilation(inside[pockets], iterations=2) if level == 0.5 else inside[pockets]
        alpha[mend], colour[mend] = 1, rgb[mend]
    for spec in (o.solid or "").split("/"):
        if spec.strip(): alpha[box(spec.split(","))], colour[box(spec.split(","))] = 1, rgb[box(spec.split(","))]
    for spec in (o.holes or "").split("/"):   # ponytail: a colour key in a box; crowns that matter are matted against the sky's own colour by hand
        if not spec.strip(): continue
        tol, *where = spec.split(",")
        inside = np.zeros(alpha.shape, bool)
        inside[box(where)] = True
        sky_colour = rgb[inside & (alpha < 0.02)].mean(axis=0)
        hole = (np.abs(ndi.gaussian_filter(rgb, (0.7, 0.7, 0)) - sky_colour).max(axis=2) < float(tol)) & inside
        alpha = alpha * (1 - np.clip(ndi.gaussian_filter(ndi.binary_dilation(hole).astype(np.float32), 0.8) * 1.6, 0, 1))
    if alpha[0].max() > 0.5:
        print("WARNING: the land reaches the crop's top edge; start the crop higher", file=sys.stderr)
    gaps, _ = ndi.label(alpha < 0.5)   # holes: transparent, and not joined to the sky at the top
    holes = [(int((gaps == i).sum()), s) for i, s in enumerate(ndi.find_objects(gaps), 1) if i not in gaps[0]]
    land = resize(alpha, (AW, AH)) > 0.5
    nearest = ndi.distance_transform_edt(~land, return_distances=False, return_indices=True)
    fill = lambda a: a[tuple(nearest)]   # the sky takes the nearest land's value, so edge pixels read the land's

    # The horizon, as a fraction of the photo's height down from its top.
    skyline = np.argmax(alpha > 0.5, axis=0) / PH
    level = row(o.horizon_row) if o.horizon_row is not None else skyline.max() + 0.02
    horizon_px = level * AH

    # Inverse depth to km. The model's inverse depth runs flatter than 1/distance over a landscape, and Fort Ord's own
    # map took it as k/z + shift with z running 1 to 32 from the foot to the far ridge, which the shader reads as
    # (z - 1)/3.1 km: so here inverse depth = k/(km + 1/3.1) + shift, through the two anchors.
    BACK = 1 / 3.1
    inv = guided(resize(lum, (AW, AH)), fill(inverse), 6, 4e-4)
    if o.flat:
        f = AW / 2 / TAN_H
        below = np.maximum(np.arange(AH)[:, None] - horizon_px, 0) * np.ones((1, AW))
        plane = np.minimum(np.where(below > 0.5, o.flat / 1000 * f / np.maximum(below, 0.5), 1e3), o.far)
        km = plane
        if o.standing:
            # The model's inverse depth read as the plane's distance, by the ground's own pixels (the median of each
            # of 64 bins of inverse depth, made to run one way): what stands up from the ground reads the same inverse
            # depth all the way up, so it takes the distance of its foot. (Fitting k/(km + 1/3.1) + shift instead,
            # which near flat ground is all but constant, read every place as 0.) Not for everything: the model can't
            # tell far from very far, and across a wide field its tiles disagree, which shows as seams in fog.
            use = land & (below > 2)
            q = np.quantile(inv[use], np.linspace(0, 1, 65))
            mids, meds = [], []
            for a, b in zip(q[:-1], q[1:]):
                m = use & (inv >= a) & (inv <= b)
                if m.sum() > 20 and b > a:
                    mids.append((a + b) / 2); meds.append(np.median(np.log(plane[m])))
            meds = np.maximum.accumulate(np.array(meds)[::-1])[::-1]   # further as the inverse depth falls
            model = np.exp(np.interp(inv, mids, meds))
            km = np.where(below > 0.5, plane + (model - plane) * smoothstep(1.5 * o.standing, o.standing, model / plane), np.minimum(model, o.far))
            if o.downhill:
                km = np.where(land, np.minimum.accumulate(np.where(land, km, np.inf), axis=0), km)
                # And from the top of what stands in a column, the distance comes down to the ground as a string
                # pulled tight under it would (the lower convex hull of log distance): the model reads a butte as one
                # distance from its top to where the plane's own comes nearer, then falling fast, and that corner
                # showed in fog and against a low Sun as a second hill in front of the butte. Each column's string
                # hangs from its own top, so what it changes is blurred sideways: a cliff's end drew a seam down the slope.
                # ponytail: one string a column, from the highest thing standing in it. Good while nothing that stands
                # is seen in front of something else that stands; a tree before a butte wants a string for each.
                stands, loose = land & (km < o.standing * plane), km.copy()
                for x in np.flatnonzero(stands.any(axis=0)):
                    ys = np.flatnonzero(land[:, x])
                    ys = ys[ys >= np.argmax(stands[:, x])]
                    hull = []
                    for q in zip(ys, np.log(km[ys, x])):
                        while len(hull) > 1 and (hull[-1][1] - hull[-2][1]) * (q[0] - hull[-2][0]) >= (q[1] - hull[-2][1]) * (hull[-1][0] - hull[-2][0]):
                            hull.pop()
                        hull.append(q)
                    km[ys, x] = np.exp(np.interp(ys, *zip(*hull)))
                km = loose * np.exp(ndi.gaussian_filter1d(np.log(km / loose), 12, axis=1))
    else:
        near = np.percentile(inv[land], 99)
        edge = land & ~ndi.binary_erosion(land, iterations=6)
        far = np.percentile(inv[edge], 2)
        k = (near - far) / (1 / (o.near + BACK) - 1 / (o.far + BACK))
        s = far - k / (o.far + BACK)
        km = np.maximum(k / np.maximum(inv - s, k / 40) - BACK, 0)
    if o.backdrop:
        # ponytail: a colour key. Good while the far land is one family of colour (blue with air) that nothing
        # standing in front of it shares; rock of many colours wants a mask drawn by hand.
        tol, gain = [float(v) for v in (o.backdrop.split(",") + ["1"])[:2]]
        under = np.clip((skyline * PH).astype(int) + 8, 0, PH - 1)   # a little under the skyline, column by column
        tone = np.median(colour[under, np.arange(PW)], axis=0)
        labels, _ = ndi.label((np.abs(ndi.gaussian_filter(colour, (1, 1, 0)) - tone).max(axis=2) < tol) & (alpha > 0.5))
        keep = np.unique(labels[under, np.arange(PW)])
        backdrop = np.isin(labels, keep[keep > 0])
        assert backdrop.any(), "--backdrop: no land of the far skyline's colour within that tolerance"
        cover = resize(backdrop.astype(np.float32), (AW, AH), Image.BOX)   # how much of each of the map's pixels it is
        back = cover > 0.5
        # What borders the backdrop takes the nearest distance within 4 px of the map, its own middle's, and is no
        # further than what it stands on (a thin saguaro the model never saw). A pixel part backdrop is that part far.
        rim = ndi.binary_dilation(back, iterations=4) & land
        front = np.where(rim, ndi.minimum_filter(np.where(back, np.inf, km), size=9), km)
        front = np.where(np.isfinite(front), front, o.far)
        for y in range(AH - 2, -1, -1):
            front[y] = np.where(rim[y] & ~back[y + 1], np.minimum(front[y], front[y + 1]), front[y])
        km = np.exp(np.log(front + BACK) * (1 - cover) + np.log(o.far + BACK) * cover) - BACK
        colour = colour * (1 + (gain - 1) * ndi.gaussian_filter(backdrop.astype(np.float32), 1)[..., None])
        print(f"  the backdrop: {cover[land].mean():.1%} of the land, the colour " + " ".join(f"{v:.2f}" for v in tone))
    red = fill(np.clip(np.log1p(3.1 * km) / np.log(32), 0, 1))

    # Trees: a leaf's fine texture, darker than the ground round it.
    high = lum - ndi.gaussian_filter(lum, 1.2)
    energy = np.sqrt(ndi.gaussian_filter(high * high, 3))
    green = np.zeros((AH, AW), np.float32)
    if o.trees > 0:
        ground = (alpha > 0.5).astype(np.float32)   # the ground round it, not the sky above it
        around = ndi.gaussian_filter(lum * ground, 80) / np.maximum(ndi.gaussian_filter(ground, 80), 1e-3)
        tree = smoothstep(0.022, 0.032, energy * o.trees) * smoothstep(0.97, 0.85, ndi.gaussian_filter(lum, 3) / np.maximum(around, 1e-3))
        # ponytail: the cut's own edge has a leaf's texture, so the mask stops 5 px short of the sky; crowns on the
        # skyline that matter want the texture measured on the land alone.
        tree = ndi.gaussian_filter(ndi.grey_closing(tree, size=5), 1.2) * ndi.binary_erosion(alpha > 0.5, iterations=5)
        if o.trees_above is not None:
            tree = ndi.gaussian_filter(alpha, 1.2) * smoothstep(row(o.trees_above) * PH + 3, row(o.trees_above) * PH - 3, np.arange(PH))[:, None]
        green = resize(tree, (AW, AH), Image.BOX)

    # Water.
    blue = np.zeros((AH, AW), np.float32)
    if o.water:
        mask = Image.new("L", (AW, AH), 0)
        spec = o.water
        if spec.startswith("rows:"):
            a, b = [float(v) for v in spec[5:].split(",")]
            spec = f"{x0},{a} {x1},{a} {x1},{b} {x0},{b}"
        for polygon in spec.split("/"):
            points = [tuple(float(v) for v in pt.split(",")) for pt in polygon.split()]
            ImageDraw.Draw(mask).polygon([((x - x0) * AW / (x1 - x0), row(y) * AH) for x, y in points], fill=255)
        blue = ndi.gaussian_filter(np.asarray(mask, np.float32) / 255 * land, 1.5)
        green = green * (1 - blue)

    # What the open ground measures, for the entry: its brightness against Fort Ord's, and its own green.
    solid_land = alpha > 0.99
    open_ground = solid_land & (resize(green, (PW, PH)) < 0.3) & (resize(blue, (PW, PH)) < 0.3)
    c_lum = colour @ np.array([0.3, 0.59, 0.11], np.float32)
    brightness = FORT_ORD["open_lum"] / np.median(c_lum[open_ground])
    lit = colour * brightness   # as the shader sees it
    leafy = open_ground & (lit[..., 1] - lit[..., 0] > -0.01) & (lit[..., 1] - lit[..., 2] > 0.08)   # the shader's own test, near enough
    linear = colour ** 2
    rg, bg = [linear[..., c][leafy].mean() / linear[..., 1][leafy].mean() for c in (0, 2)] if leafy.any() else (0, 0)

    # The files.
    os.makedirs(o.work, exist_ok=True)
    base = os.path.join(o.out, "weather-ground-" + o.name)
    if o.sharpen:
        radius, amount = [float(v) for v in o.sharpen.split(",")]
        colour = np.clip(colour + amount * (colour - ndi.gaussian_filter(colour, (radius, radius, 0))), 0, 1)
    rgba = (np.clip(np.dstack([colour, alpha]), 0, 1) * 255 + 0.5).astype(np.uint8)
    png = os.path.join(o.work, o.name + ".png")
    Image.fromarray(rgba, "RGBA").save(png, icc_profile=ImageCms.ImageCmsProfile(srgb).tobytes())
    subprocess.run(["sips", "-s", "format", "heic", "-s", "formatOptions", str(o.quality), png, "--out", base + ".heic"], check=True, capture_output=True)
    os.remove(png)
    if "hasAlpha: yes" not in subprocess.run(["sips", "-g", "hasAlpha", base + ".heic"], capture_output=True, text=True).stdout:
        sys.exit("the HEIC lost its alpha: sips on this macOS can't write it")
    # The distance is dithered: 8 bits are 22 steps over the near half of a flat field, and without it the edge of a
    # cloud's shadow crossed the field in stairs.
    dither = np.random.default_rng(1).random(red.shape) - 0.5
    aux = np.dstack([np.clip(red * 255 + dither, 0, 255) / 255, np.clip(green, 0, 1), np.clip(blue, 0, 1)])
    Image.fromarray((aux * 255 + 0.5).astype(np.uint8), "RGB").save(base + "-aux.png", optimize=True)

    # The picture to check, each panel a quarter of the photo's width.
    small = lambda a: resize(a, (AW // 2, AH // 2))
    a2, c2 = small(alpha)[..., None], small(colour)
    over = c2 * a2 + np.array([1, 0, 1]) * (1 - a2)
    grey = np.repeat(small(red)[..., None], 3, axis=2)
    grey[np.abs(((small(red) * 5 + 0.5) % 1) - 0.5) < 0.012] = [1, 0.8, 0]
    hy = int(round(horizon_px / 2))
    if 0 <= hy < grey.shape[0]: grey[hy, ::2] = [0, 1, 1]
    g2, b2 = small(green)[..., None], small(blue)[..., None]
    tint = np.where(g2 + b2 > 0.3, c2 * 0.6 + [0, 0.4, 0] * (g2 > 0.3) + [0, 0, 0.5] * (b2 > 0.3), c2)
    sheet = np.vstack([over, grey, np.clip(tint, 0, 1)])
    Image.fromarray((np.clip(sheet, 0, 1) * 255).astype(np.uint8)).save(os.path.join(o.work, o.name + "-check.jpg"), quality=88)

    # What to check, and the entry.
    sizes = [os.path.getsize(base + ".heic"), os.path.getsize(base + "-aux.png")]
    print(f"weather-ground-{o.name}.heic {PW}x{PH}, {sizes[0] / 1e6:.2f} MB ({PW * PH * 4 / 1e6:.0f} MB as a texture); -aux.png {AW}x{AH}, {sizes[1] / 1e6:.2f} MB; "
          f"{sum(sizes) / 1e6:.2f} MB in the app" + ("  <-- over 2 MB: lower --quality or --width" if sum(sizes) > 2.05e6 else ""))
    aspect = PW / PH
    for name, w, h in SCREENS:
        wide = max(w, h * o.top * aspect)
        shown = wide / aspect / h            # the photo's height, in screens
        at = lambda f: o.top - f * shown     # a fraction down the photo, as a height on the screen
        print(f"  {name} ({w}x{h}): land to {o.top:.3f} of the height, skyline {at(skyline.max()):.3f} to {at(skyline.min()):.3f}, horizon {at(level):.3f}; "
              f"{max(-at(1), 0) / shown:.0%} of the photo under the screen's foot, {1 - w / wide:.0%} off its sides")
    if o.flat:
        lows = [np.percentile(skyline[x:x + PW // 16], 97) * (y1 - y0) + y0 for x in range(0, PW - PW // 16 + 1, PW // 16)]
        print("  the skyline's lowest source row in each sixteenth of the width (level where they agree, but for trees): " + " ".join(f"{v:.0f}" for v in lows))
    r = np.percentile(red[land], [5, 25, 50, 75, 95])
    print("  log distance over the land, 5/25/50/75/95%: " + " ".join(f"{v:.2f}" for v in r) + "  (Fort Ord's: " + " ".join(f"{v:.2f}" for v in FORT_ORD["red"]) + ")")
    print(f"  trees {green[land].mean():.1%} of the land, water {blue[land].mean():.1%}; open ground's median {np.median(c_lum[open_ground]):.3f} (Fort Ord's {FORT_ORD['open_lum']}); "
          f"green {leafy.sum() / max(open_ground.sum(), 1):.0%} of the open ground")
    if holes:
        size, s = max(holes, key=lambda h: h[0])
        at = ",".join(f"{v:.0f}" for v in (x0 + s[1].start * (x1 - x0) / PW, y0 + s[0].start * (y1 - y0) / PH,
                                            x0 + s[1].stop * (x1 - x0) / PW, y0 + s[0].stop * (y1 - y0) / PH))
        print(f"  holes in the land (transparent, not joined to the sky): {len(holes)}, the largest {size} px at {at} of the source; "
              "sky through a tree's crown is right, anything else wants --solid")
    print(f"  the entry: file: \"weather-ground-{o.name}\", top: {o.top}, level: {level:.3f}, brightness: {brightness:.2f}"
          + (f", green: (rg: {rg:.2f}, bg: {bg:.2f})" if leafy.sum() > 0.2 * open_ground.sum() else "  (too little green to measure: year: .none)"))


if __name__ == "__main__":
    main()
