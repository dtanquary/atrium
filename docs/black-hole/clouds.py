"""The deck's clouds for Black Hole's view over the disc: Sources/Atrium/Resources/blackhole-clouds.lzfse.

    python3 clouds.py [preview.png]        (needs numpy and scipy, and Pillow for the preview)

Four planes of 1,024 x 1,024 bytes, each row by row from the bottom, then LZFSE:

  how high   the cloud's top at each place, 0 to 1
  lit        how much of the hole's light reaches that top past the cloud between, 0 to 1
  open       how far it stands above what is round it: 0.5 on the level, less in a crease, more on a crown
  smoothed   how high again, with the small heads blurred away: what the shader reads where a pixel takes in
             several of them, which read one by one came out as speckle

The square repeats both ways. The shader lays it on the disc turned, 25 across and 11 up to one turn of the disc
(`clouds` in BlackHole.swift), so the way to the hole, which lights the deck, is toward -(11, 25) on it everywhere:
that is why the light can be worked out here, once, and not in the shader. It reads the square a second time three
times as fine for the small billows, and the light and the creases of those come from the same planes.

Nothing here is measured from the sky. The heights are heaps of round heads, as cumulus is: one head to a cell
(the nearest of a scatter of points), 10 cells across, then 20, 40 and 80, each half as tall. The big ones are
swept round a scatter of eddies and pushed about by smooth noise, twice over, so they are torn and folded; the
small ones are left round, since a small billow that is smeared reads as rock.
"""
import os
import subprocess
import sys
import tempfile

import numpy as np
from scipy import ndimage

N = 1024
RESOURCES = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../Sources/Atrium/Resources')
ys, xs = np.mgrid[0:N, 0:N].astype(np.float32) / N


def smooth(cells, seed, x, y):
    """Smooth noise that repeats, about -1 to 1: Perlin's, with `cells` cells across."""
    angle = np.random.default_rng(seed).uniform(0, 2 * np.pi, (cells, cells)).astype(np.float32)
    gx, gy = np.cos(angle), np.sin(angle)
    x, y = x * cells, y * cells
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    fx, fy = x - i, y - j

    def corner(di, dj):
        ii, jj = (i + di) % cells, (j + dj) % cells
        return gx[jj, ii] * (fx - di) + gy[jj, ii] * (fy - dj)
    sx, sy = fx * fx * fx * (fx * (fx * 6 - 15) + 10), fy * fy * fy * (fy * (fy * 6 - 15) + 10)
    return ((corner(0, 0) * (1 - sx) + corner(1, 0) * sx) * (1 - sy) + (corner(0, 1) * (1 - sx) + corner(1, 1) * sx) * sy) * 1.41


def heads(cells, seed, x, y):
    """Round heads, one to a cell: half a ball over each of a scatter of points, meeting in rounded creases."""
    r = np.random.default_rng(seed)
    px, py = r.uniform(0.05, 0.95, (cells, cells)).astype(np.float32), r.uniform(0.05, 0.95, (cells, cells)).astype(np.float32)
    x, y = x * cells, y * cells
    i, j = np.floor(x).astype(int), np.floor(y).astype(int)
    near = np.zeros(x.shape, np.float32)      # a smooth least of the squared distances to the points round about
    for dj in (-1, 0, 1):
        for di in (-1, 0, 1):
            ii, jj = (i + di) % cells, (j + dj) % cells
            dx, dy = (i + di + px[jj, ii]) - x, (j + dj + py[jj, ii]) - y
            near += np.exp(-14 * (dx * dx + dy * dy))
    return np.sqrt(np.clip(1 + np.log(near) / 14 / 0.64, 0, 1))


def step(low, high, value):
    t = np.clip((value - low) / (high - low), 0, 1)
    return t * t * (3 - 2 * t)


# Where each place is read from: swept round 14 eddies, then pushed about by smooth noise, and again from there.
x0, y0 = xs.copy(), ys.copy()
r = np.random.default_rng(900)
for _ in range(14):
    cx, cy, wide, turn = r.uniform(0, 1), r.uniform(0, 1), r.uniform(0.5, 1.4) / 10, r.choice([-1, 1]) * r.uniform(0.5, 1) * 1.2
    dx, dy = (x0 - cx + 0.5) % 1 - 0.5, (y0 - cy + 0.5) % 1 - 0.5
    a = turn * np.exp(-(dx * dx + dy * dy) / (wide * wide))
    x0, y0 = cx + np.cos(a) * dx - np.sin(a) * dy, cy + np.sin(a) * dx + np.cos(a) * dy
x1 = x0 + 0.055 * (smooth(5, 11, x0, y0) + 0.5 * smooth(10, 12, x0, y0))
y1 = y0 + 0.055 * (smooth(5, 13, x0, y0) + 0.5 * smooth(10, 14, x0, y0))
x2 = x1 + 0.03 * (smooth(10, 15, x1, y1) + 0.5 * smooth(20, 16, x1, y1))
y2 = y1 + 0.03 * (smooth(10, 17, x1, y1) + 0.5 * smooth(20, 18, x1, y1))

# The heights. The biggest heads are the most torn; from the third size down they are left where they are.
big, mid, small, least = heads(10, 100, x2, y2), heads(20, 101, x1, y1), heads(40, 102, xs, ys), heads(80, 103, xs, ys)
billows = (mid * 0.5 + small * 0.25 + least * 0.125) / 0.875
towers = step(-0.5, 0.6, smooth(5, 31, x1, y1) + 0.5 * smooth(10, 32, x1, y1))
body = big * (0.4 + 0.6 * towers)
banks = smooth(4, 21, x1, y1) + 0.5 * smooth(8, 22, x1, y1) + 0.25 * smooth(16, 23, x1, y1)     # where cloud stands and where it parts
stands = step(0.15, 0.65, 0.5 + 0.5 * banks + 0.25 * (mid - 0.5))
heap = stands * (0.5 * body + 0.5 * billows * (0.35 + 0.65 * body))
floor = 0.10 * (0.75 + 0.5 * smooth(10, 41, x1, y1) + 0.25 * smooth(20, 42, x1, y1) + 0.35 * small * mid)
high = np.log(np.exp(24 * heap) + np.exp(24 * floor)) / 24          # the higher of the two, smoothly
high = np.clip(high / np.percentile(high, 99.9), 0, 1)

# The hole's light comes low over the deck from the hole. What it has to cross of other cloud on its way to a place
# is added up along that line, the light rising as it goes, and thins it; the hole's rings are wide, so it is added
# up along a fan of nine lines, 16 degrees either side.
lit = np.zeros_like(high)
for degrees in np.linspace(-16, 16, 9):
    t = np.radians(degrees) + np.arctan2(-25.0, -11.0)
    crossed, far, stride = np.zeros_like(high), 1.0, 1.0
    while far < 260:
        there = ndimage.shift(high, (-np.sin(t) * far, -np.cos(t) * far), order=1, mode='grid-wrap')
        crossed += np.clip((there - (high + 0.0016 * far)) / 0.10, 0, 1) * stride
        stride = max(1.0, 0.07 * far)
        far += stride
    lit += np.exp(-crossed / 14) / 9
lit = ndimage.gaussian_filter(lit, 3, mode='wrap')

# How open: how far a place stands above the cloud round it, at two widths.
open_ = np.clip(0.5 + 2.4 * (high - ndimage.gaussian_filter(high, 7, mode='wrap')) + 1.4 * (high - ndimage.gaussian_filter(high, 28, mode='wrap')), 0, 1)

# A byte each. The heights are rounded up or down at random, by how near they are to each, so that a slope is
# rough by less than a step and not a staircase of whole ones.
planes = [np.floor(high * 255 + np.random.default_rng(7).uniform(0, 1, high.shape)), np.round(lit * 255), np.round(open_ * 255),
          np.round(ndimage.gaussian_filter(high, 5, mode='wrap') * 255)]
planes = [np.clip(p, 0, 255).astype(np.uint8) for p in planes]
target = os.path.join(RESOURCES, 'blackhole-clouds.lzfse')
with tempfile.NamedTemporaryFile(suffix='.raw') as raw:
    raw.write(b''.join(p.tobytes() for p in planes))
    raw.flush()
    subprocess.run(['/usr/bin/compression_tool', '-encode', '-a', 'lzfse', '-i', raw.name, '-o', target], check=True)
print('high: mean %.3f; lit: mean %.3f, %.0f%% over half; open: mean %.3f; %d bytes packed -> %s'
      % (high.mean(), lit.mean(), 100 * (lit > 0.5).mean(), open_.mean(), os.path.getsize(target), os.path.normpath(target)))
if len(sys.argv) > 1:
    from PIL import Image
    Image.fromarray(np.hstack(planes)[::-1]).save(sys.argv[1])
