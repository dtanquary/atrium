# Bakes a Weather ground's wind map (docs/weather/wind.md) from its photo and its aux map:
#   python3 docs/weather/windmap.py <aux.png> <photo.png> <out.png> [preview.jpg [TREES,TUFTS[0],TUFTS[1][,TIMES]]]
# The photo as a PNG with its alpha (sips -s format png weather-ground.heic --out ground.png). Needs numpy, scipy
# and Pillow; a few seconds for Fort Ord.
# Out: as wide as the aux map and twice as high, two maps one over the other.
#   top half, read smoothed: R, G the ground's log distance in 16 bits (the aux map's 8, its terraces smoothed out,
#     and where a near tree stands, the ground's about it), B how free a point is to move (1 on a near tree's leaves
#     or a tuft of the nearest grass, fading out round it; 0 on its trunk and limbs)
#   bottom half, read at a texel's middle: R which tree (its foot's distance, one byte, a big tree's made its own),
#     G which piece of it (a spray, or a tuft: a random byte), B how far it stands above the tree's foot (texels; 0 on grass)
import sys
import numpy as np
from PIL import Image
from scipy import ndimage as ndi

# What moves, by the aux map's distance (0-255): trees and bushes whose middle is nearer than TREES (1.3 km at Fort
# Ord), and the grass nearer than TUFTS[0] in tufts, all of it from TUFTS[1] (180 m and 110 m).
TREES, TUFTS = 120, (46, 24)

aux_path, photo_path, out = sys.argv[1:4]
TIMES = 1  # how many times its own the aux map's distances are: a flat place's (bake.py --flat), Illinois's 47
if len(sys.argv) > 5:  # a place whose distances aren't Fort Ord's: "TREES,TUFTS[0],TUFTS[1]" and its TIMES if it has one
    TREES, near, whole, *times = (float(v) for v in sys.argv[5].split(","))
    TUFTS, TIMES = (near, whole), (times or [1])[0]
rng = np.random.default_rng(7)
aux = np.asarray(Image.open(aux_path).convert("RGB")).astype(np.float32)
d8, tree = aux[..., 0], aux[..., 1] / 255
H, W = d8.shape
full = Image.open(photo_path).convert("RGBA")
photo = np.asarray(full.resize((W, H), Image.LANCZOS)).astype(np.float32) / 255
lum = photo[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32)

# The wood: trunks and limbs, found in the photo at its own size as thin lines within 50 degrees of upright, lighter or
# darker than what is about them by 0.95 of the spread there (leaves are speckle, and average out along a line). It
# takes a crown's shaded edge here and there too, which then stays as still as the wood: no harm.
fine = np.asarray(full).astype(np.float32)[..., :3] @ np.array([0.3, 0.59, 0.11], np.float32)
dev = fine - ndi.gaussian_filter(fine, 5)
spread = np.sqrt(ndi.gaussian_filter(dev * dev, 8)) + 2
length = int(4 * full.width / W) * 2 + 1  # 8 texels of the map
line = np.zeros_like(fine)
for degrees in range(-50, 51, 10):
    k = np.zeros((length, 2 * length + 1), np.float32)
    for i in range(length):
        x = (i - length // 2) * np.tan(np.radians(degrees)) + length
        k[i, int(x)] += 1 - x % 1
        k[i, int(x) + 1] += x % 1
    line = np.maximum(line, np.abs(ndi.convolve(dev, k / k.sum())))
wood = np.asarray(Image.fromarray(((line / spread > 0.95) * 255).astype(np.uint8)).resize((W, H), Image.BOX)) > 50

# The distance, smooth: the smoothest surface that still rounds to the 8-bit map, so real edges (a hill against the
# ridge behind) stay and the terraces between two levels become slopes. On the 8 bits a gust's ripples would step
# along the terraces, 4-7 m of ground each near by.
ds = d8.copy()
for _ in range(30):
    ds = np.clip(ndi.gaussian_filter(ds, 3.0), d8 - 0.5, d8 + 0.5)
if TIMES != 1:  # the wind goes by the ground's own distances, TREES and TUFTS with it: a gust is as long on a field as on a hill
    ds, d8 = (np.log1p((32 ** (d / 255) - 1) / TIMES) / np.log(32) * 255 for d in (ds, d8))


def pieces(mask, size, contrast):
    """Cuts `mask` into pieces about `size` texels across whose edges follow the photo's own light and dark (SLIC:
    k-means on place and brightness, each centre looking only as far as its neighbours; `contrast` weighs the
    brightness, and the centres start off their grid, or even grass is cut into squares). A label for each texel."""
    ys, xs = np.nonzero(mask)
    y0, x0 = ys.min(), xs.min()
    m, l = mask[y0:ys.max() + 1, x0:xs.max() + 1], lum[y0:ys.max() + 1, x0:xs.max() + 1]
    h, w = m.shape
    gy, gx = np.mgrid[size / 2:h:size, size / 2:w:size]
    gy, gx = (np.clip(g + rng.uniform(-0.4, 0.4, g.shape) * size, 0, top - 1) for g, top in ((gy, h), (gx, w)))
    seeds = m[gy.astype(int).ravel(), gx.astype(int).ravel()]
    cy, cx = gy.ravel()[seeds], gx.ravel()[seeds]
    if len(cy) == 0:
        cy, cx = np.array([ys.mean() - y0]), np.array([xs.mean() - x0])
    cl = l[cy.astype(int), cx.astype(int)]
    label = np.zeros((h, w), np.int32)
    reach = int(np.ceil(size))
    yy, xx = np.mgrid[0:h, 0:w]
    for _ in range(6):
        best = np.full((h, w), np.inf, np.float32)
        for k in range(len(cy)):
            a, b = max(int(cy[k]) - reach, 0), min(int(cy[k]) + reach + 1, h)
            c, d = max(int(cx[k]) - reach, 0), min(int(cx[k]) + reach + 1, w)
            far = ((yy[a:b, c:d] - cy[k]) ** 2 + (xx[a:b, c:d] - cx[k]) ** 2) / size ** 2 + ((l[a:b, c:d] - cl[k]) * contrast) ** 2
            better = m[a:b, c:d] & (far < best[a:b, c:d])
            best[a:b, c:d][better] = far[better]
            label[a:b, c:d][better] = k
        lost = m & ~np.isfinite(best)  # out of every centre's reach: with the nearest piece
        if lost.any():
            _, (iy, ix) = ndi.distance_transform_edt(~(m & np.isfinite(best)), return_indices=True)
            label[lost] = label[iy[lost], ix[lost]]
        n = np.maximum(np.bincount(label[m], minlength=len(cy)), 1)
        cy, cx = np.bincount(label[m], yy[m], len(cy)) / n, np.bincount(label[m], xx[m], len(cx)) / n
        cl = np.bincount(label[m], l[m], len(cl)) / n
    return label[ys - y0, xs - x0], len(cy)


free = np.zeros((H, W), np.float32)
who = np.zeros((H, W), np.uint8)    # which tree
piece = np.zeros((H, W), np.uint8)  # which spray or tuft
above = np.zeros((H, W), np.float32)
hold = np.ones((H, W), np.float32)   # 0 at a tree's foot, 1 from 9 texels above it

# Near trees and bushes: the tree mask's blobs.
# ponytail: trees that overlap are one blob and lean as one body, each column about the foot under it; telling them
# apart needs their trunks found, when two oaks leaning in step is seen.
lab, n = ndi.label(ndi.binary_closing(tree > 0.3, structure=np.ones((5, 5))))
used = set()
count = sprays = 0
for i, s in enumerate(ndi.find_objects(lab)):
    m = lab[s] == i + 1
    ys, xs = np.nonzero(m)
    ys, xs = ys + s[0].start, xs + s[1].start
    if len(ys) < 60 or np.median(d8[ys, xs]) > TREES:
        continue
    # Its foot under each texel: the lowest of the blob in its column that isn't nearer than it by over 3 levels of
    # distance, so scrub running up a slope isn't one tall tree, nor is the bush behind an oak a part of the oak.
    # Smoothed over the blob, so trees side by side in it each lean about their own foot and none is torn.
    foot = np.zeros(len(ys), np.float32)
    for c in np.unique(xs):
        col = xs == c
        y, d = ys[col], d8[ys[col], c]
        foot[col] = np.where(d[None, :] >= d[:, None] - 3, y[None, :], 0).max(1)
    spread = np.zeros(m.shape, np.float32)
    spread[m] = foot
    foot = (ndi.gaussian_filter(spread, 3) / np.maximum(ndi.gaussian_filter(m.astype(np.float32), 3), 1e-3))[m]
    low = ys >= ys.max() - 2
    byte = int(np.clip(np.median(d8[ys[low], xs[low]]), 1, 255))
    if len(ys) >= 500:  # a big one keeps a byte of its own, so no two sway in step
        while byte in used:
            byte = byte + 1 if byte < 255 else 1
        used.add(byte)
    who[ys, xs] = byte
    above[ys, xs] = np.maximum(foot - ys, 0)
    hold[ys, xs] = np.clip((above[ys, xs] - 3) / 6, 0, 1)
    whole = np.zeros((H, W), bool)
    whole[ys, xs] = True
    a, k = pieces(whole, float(np.clip((ys.max() - ys.min()) / 5.5, 3.5, 11)), 6)
    piece[ys, xs] = rng.integers(1, 256, k)[a]
    free[ys, xs] = 1
    count, sprays = count + 1, sprays + k
print("trees and bushes:", count, "in", sprays, "sprays")

# The ground's own distance where a near tree stands before it, and for 14 texels round it, where the aux map's
# distances bend towards the tree's (a gust's ripples arched under every oak, and its band outlined every bush): filled
# in from the ground about the tree, the nearest first, then relaxed towards the smoothest fill.
hole = ndi.binary_dilation(free > 0, iterations=14)
_, (iy, ix) = ndi.distance_transform_edt(hole, return_indices=True)
ground = ds[iy, ix]
for _ in range(200):
    ground = np.where(hole, ndi.gaussian_filter(ground, 2.0), ds)
ds = ground
d16 = np.clip(np.round(ds / 255 * 65535), 0, 65535).astype(np.uint32)

# A ring of ground round each crown moves with it, fading out, so its outline can move over the grass.
far, (iy, ix) = ndi.distance_transform_edt(free == 0, return_indices=True)
if not count:  # no near tree to ring: the transform has nothing to measure from then, and made a tree of the map's corner
    far[:] = np.inf
ring = (far > 0) & (far <= 6)
who[ring], piece[ring], above[ring] = who[iy[ring], ix[ring]], piece[iy[ring], ix[ring]], above[iy[ring], ix[ring]]
hold[ring] = hold[iy[ring], ix[ring]]
free = np.clip(1.25 * ndi.gaussian_filter(np.where(far <= 2.5, 1.0, 0.0), 1.6), 0, 1) * (far <= 6) * ndi.gaussian_filter(hold, 1.0)
free *= 1 - np.clip(2.5 * ndi.gaussian_filter(wood.astype(np.float32), 0.8), 0, 1)

# The nearest grass in tufts: pieces a few texels across over the foreground, where a blade is a pixel or more.
near = np.clip((TUFTS[0] - ds) / (TUFTS[0] - TUFTS[1]), 0, 1) * (photo[..., 3] > 0.5)
grass = (near > 0) & (free == 0) & (who == 0)
a, k = pieces(grass, 4.5, 25)
piece[grass] = rng.integers(1, 256, k)[a]
free = np.maximum(free, np.where(grass, near * 0.999, 0))
print("tufts:", k)

top = np.stack([d16 >> 8, d16 & 255, np.round(free * 255)], 2).astype(np.uint8)
bottom = np.stack([who, piece, np.clip(np.round(above), 0, 255)], 2).astype(np.uint8)
Image.fromarray(np.concatenate([top, bottom], 0)).save(out, optimize=True)
print(out, (W, 2 * H))
if len(sys.argv) > 4:  # to look at: the pieces coloured, over the photo
    colour = np.stack([(piece * 37 % 256), (piece * 91 % 256), (who * 53 % 256)], 2).astype(np.float32) / 255
    show = photo[..., :3] * 0.5 + colour * 0.5 * (piece > 0)[..., None] + 0.25 * free[..., None]
    Image.fromarray((np.clip(show, 0, 1) * 255).astype(np.uint8)).save(sys.argv[4], quality=90)
