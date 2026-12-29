#!/usr/bin/env python3
"""The structure of cloth, thread by thread: python3 tools/weave-fabrics.py     (numpy, pillow; ten seconds)
Writes godot/assets/textures/people_fabrics.webp, eight tiles that repeat: jersey, chunky knit, twill (denim), plain weave,
herringbone, fleece, ripstop nylon, leather. Red and green: the normal; blue: how deep it is (128 the middle)."""
from pathlib import Path
import numpy as np
from PIL import Image
from multiprocessing import Pool
N = 512
rng = np.random.default_rng(7)
def laid(yarns, twist=0.):
    """Height of yarns lying on each other. A yarn: points (x, y, z, thickness) in parts of a tile."""
    h = np.full((N, N), -1.)
    for p in yarns:
        d = np.diff(p[:, :2], axis=0); l = np.r_[0, np.cumsum(np.hypot(*d.T))]; m = int(l[-1] * N * 1.5) + 2; t = np.linspace(0, l[-1], m); q = np.stack([np.interp(t, l, p[:, i]) for i in range(4)], 1)
        a = np.gradient(q[:, :2], axis=0); a /= np.maximum(np.hypot(*a.T), 1e-9)[:, None]
        for (x, y, z, r), (ax, ay), s in zip(q, a, t):
            k = int(r * N) + 2; ix, iy = int(np.floor(x * N)), int(np.floor(y * N)); X, Y = np.meshgrid(np.arange(ix - k, ix + k + 1), np.arange(iy - k, iy + k + 1)); dx, dy = (X + .5) / N - x, (Y + .5) / N - y
            side = -ay * dx + ax * dy; along = ax * dx + ay * dy; e = r * r - dx * dx - dy * dy; ok = e > 0
            v = z + np.sqrt(np.maximum(e, 0)) + twist * r * np.sin((s + along) / r * 1.6 + side / r * 2.2); X, Y = X[ok] % N, Y[ok] % N; h[Y, X] = np.maximum(h[Y, X], v[ok])
    return np.where(h < -.9, h[h > -.9].min(), h)
def woven(n, over, r=.62, lift=.30):
    """n x n threads; over(i, j): does the upright thread i lie on top of the level thread j."""
    L = []; w = 1 / n; t = (np.arange(n * 6 + 1) / 6)
    for i in range(n):
        for up in (True, False):
            s = np.array([(1. if over(i, j % n) else -1.) if up else (-1. if over(j % n, i) else 1.) for j in range(-1, n + 1)]); z = np.interp(t, np.arange(-1, n + 1) + .5, s)
            z = np.sin(z * np.pi / 2) * lift * w; c = np.full(len(t), (i + .5) * w); r_ = np.full(len(t), r * w * (1 + .10 * rng.uniform(-1, 1)))
            L.append(np.stack([c, t * w, z, r_] if up else [t * w, c, z, r_], 1))
    return laid(L, .10)
def knit(nx, ny, r):
    """Rows of loops, seen from the smooth side: every one is a V that comes out of the V below."""
    L = []; t = np.linspace(0, 1, 14)
    for j in range(ny):
        for i in range(nx):
            for s in (-1, 1): L.append(np.stack([(i + .5 + s * (.10 + .30 * t ** .8)) / nx, 1 - (j - .15 + 1.35 * t) / ny, (.34 * np.sin(np.pi * t ** .8) - .10 * t) / nx, r / nx * (.62 + .38 * np.sin(np.pi * t))], 1))
    return laid(L, .13)
def soft(k, p=1.):                                              # clouds that repeat, k waves across
    f = np.fft.fftfreq(N) * N; r = np.hypot(*np.meshgrid(f, f)); q = np.fft.ifft2(np.fft.fft2(rng.normal(size=(N, N))) * np.exp(-((r - k) / (k * .5 * p)) ** 2)).real; return q / q.std()
def grain(n):                                                   # cells of skin: distance to the second point less that to the first
    P = rng.uniform(0, N, (n, 2)); y, x = np.mgrid[:N, :N]; a, b = np.full((N, N), 9e9), np.full((N, N), 9e9)
    for px, py in P:
        d = np.hypot((x - px + N / 2) % N - N / 2, (y - py + N / 2) % N - N / 2); b = np.minimum(b, np.maximum(a, d)); a = np.minimum(a, d)
    return b - a
def make(k):
    global rng; rng = np.random.default_rng(70 + k); g = .5
    if k == 0: h = knit(16, 18, .27); g = .55
    if k == 1: h = knit(6, 7, .28); g = .9
    if k == 2: h = woven(24, lambda i, j: (i + j) % 3 > 0); g = .75
    if k == 3: h = woven(20, lambda i, j: (i + j) % 2 == 0); g = .5
    if k == 4: h = woven(32, lambda i, j: ((i if i % 16 < 8 else -i - 1) + j) % 4 < 2); g = .75
    if k == 5: h = .010 * np.abs(soft(26)) ** .7 + .006 * soft(60) + .012 * soft(9); g = .5
    if k == 6:
        y, x = np.mgrid[:N, :N] / N * 8; bar = lambda v: np.exp(-((v % 1 - .5) / .07) ** 2); h = .006 * np.maximum(bar(x), bar(y)) + .0010 * np.sin(x * 2 * np.pi * 12) * np.sin(y * 2 * np.pi * 12) ; g = .6
    if k == 7: h = .012 * np.minimum(grain(900) / 6, 1) ** .6 + .0008 * soft(70); g = .6
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * N / 2 * g; dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * N / 2 * g; l = np.sqrt(1 + dx * dx + dy * dy)
    lo, hi = np.percentile(h, [3, 97]); return np.stack([.5 - .5 * dx / l, .5 + .5 * dy / l, .5 + ((.22 if k == 6 else 1.) * (np.clip((h - lo) / (hi - lo), 0, 1) - .5))], -1)
if __name__ == "__main__":
    with Pool(2) as p: L = p.map(make, range(8), 1)
    L = [np.concatenate([a[..., :2], np.clip(a[..., 2:] - a[..., 2:].mean() + .5, 0, 1)], -1) for a in L]
    a = np.concatenate([np.concatenate(L[:4], 1), np.concatenate(L[4:], 1)], 0)
    Image.fromarray((a * 255 + .5).astype(np.uint8)).save(Path(__file__).resolve().parent.parent / "godot/assets/textures/people_fabrics.webp", quality=92, method=6)
