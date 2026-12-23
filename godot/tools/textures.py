"""Noise, wood, felt and the light the metals reflect. All generated here.   python3 tools/textures.py"""
import os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter, map_coordinates

T = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "tex"); os.makedirs(T, exist_ok=True)
rng = np.random.default_rng(7)


def fbm(n, base, octs, seed, ax=(1, 1), gain=.5):
    r = np.random.default_rng(seed); o = np.zeros((n, n)); a = 1; f = base
    for _ in range(octs):
        gy, gx = max(2, int(f * ax[0])), max(2, int(f * ax[1])); g = r.random((gy, gx)); y, x = np.mgrid[0:n, 0:n] / n
        o += a * map_coordinates(g, [y * gy, x * gx], order=3, mode="grid-wrap"); a *= gain; f *= 2
    o -= o.min(); return o / o.max()


def eq(a): return (np.argsort(np.argsort(a.ravel())) / a.size).reshape(a.shape)
def img(a, n): Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(os.path.join(T, n))
def normal(h, k): dy = np.roll(h, -1, 0) - np.roll(h, 1, 0); dx = np.roll(h, -1, 1) - np.roll(h, 1, 1); N = np.dstack([-dx * k, dy * k, np.ones_like(h)]); return N / np.linalg.norm(N, axis=2)[..., None] * .5 + .5


stars = rng.random((512, 512)); img(np.dstack([eq(fbm(512, 4, 6, 1)), eq(fbm(512, 8, 5, 2)), stars]), "noise.png")

# bench top: planks along x
n = 2048; gr = fbm(n, 6, 6, 11, (6, .35), .62); fine = fbm(n, 60, 4, 12, (4, .12), .6); big = fbm(n, 3, 3, 13); y = np.arange(n)[:, None] / n * 7; k = np.floor(y).astype(int); r = np.random.default_rng(5); off = r.integers(0, n, 8); tone = r.uniform(.72, 1.12, 8)
G = np.vstack([np.roll(gr[i], off[k[i, 0]] ) for i in range(n)]); F = np.vstack([np.roll(fine[i], off[k[i, 0]] * 3) for i in range(n)]); rings = .5 + .5 * np.sin((G * 9 + big * 2) * 6.28); seam = np.minimum(y % 1, 1 - y % 1); gap = np.clip(seam / .018, 0, 1) * np.ones((1, n))
v = .55 * G + .3 * F + .15 * rings; c0, c1, c2 = np.array([.07, .035, .025]), np.array([.36, .19, .1]), np.array([.55, .32, .17]); t = v[..., None]; col = np.where(t < .5, c0 + (c1 - c0) * t * 2, c1 + (c2 - c1) * (t - .5) * 2) * tone[k][..., None] * (.25 + .75 * gap[..., None])
for _ in range(26): x_, y_ = r.integers(0, n, 2); L = r.integers(60, 380); w = r.uniform(.6, 1.6); xs = np.arange(L); col[(y_ + (xs * r.uniform(-.2, .2)).astype(int)) % n, (x_ + xs) % n] *= .62
img(col, "bench.png"); img(normal(v * .5 + gap * .8 + F * .25, 6), "bench_n.png"); img(np.clip(.62 - .3 * v + .2 * (1 - gap) + .1 * (fbm(n, 5, 4, 15) - .5), 0, 1), "bench_r.png")

# slate for the board
n = 1024; a, b = eq(fbm(n, 5, 7, 21)), fbm(n, 24, 5, 22); vein = np.exp(-np.abs(fbm(n, 4, 5, 23) - .5) * 60); col = np.array([.115, .1, .19]) * (.7 + .6 * a[..., None]) + np.array([.05, .04, .1]) * b[..., None] + np.array([.22, .17, .36]) * vein[..., None] * .5
img(col, "slate.png"); img(normal(a * .35 + b * .3 - vein * .1, 5), "slate_n.png")

# soft round sprite, star sprite, ring sprite
n = 256; y, x = (np.mgrid[0:n, 0:n] + .5) / n * 2 - 1; d = np.hypot(x, y)
def spr(a, name): Image.fromarray((np.dstack([np.ones((n, n, 3)), np.clip(a, 0, 1)]) * 255).astype(np.uint8)).save(os.path.join(T, name))
spr(np.clip(1 - d, 0, 1) ** 2.2, "dot.png"); spr((np.exp(-np.abs(x) * 26) * np.exp(-np.abs(y) * 3.6) + np.exp(-np.abs(y) * 26) * np.exp(-np.abs(x) * 3.6) + np.exp(-d * 9)) * np.clip(1.15 - d, 0, 1), "star.png"); spr(np.exp(-((d - .8) / .045) ** 2) + .35 * np.exp(-((d - .72) / .13) ** 2) * (d < .8), "ring.png")

# the room the metals mirror: warm window, candles, violet and blue rims (Radiance .hdr)
h, w = 256, 512; v, u = np.mgrid[0:h, 0:w]; th = (v + .5) / h * np.pi; ph = (u + .5) / w * 2 * np.pi; D = np.dstack([np.sin(th) * np.sin(ph), np.cos(th), -np.sin(th) * np.cos(ph)]); up = D[..., 1]
E = np.array([.05, .035, .1]) * (1 + .8 * up[..., None]) + np.array([.16, .085, .04]) * np.clip(-up, 0, 1)[..., None] * 1.3
def box(d, wx, wy, c, s=1, soft=.03):
    global E
    d = np.array(d, float); d /= np.linalg.norm(d); a = np.cross([0, 1, 0], d) if abs(d[1]) < .95 else np.array([1., 0, 0]); a /= np.linalg.norm(a); b = np.cross(d, a); f = D @ d; X = D @ a / np.maximum(f, 1e-3); Y = D @ b / np.maximum(f, 1e-3)
    m = (f > 0) * np.clip((wx - np.abs(X)) / soft + .5, 0, 1) * np.clip((wy - np.abs(Y)) / soft + .5, 0, 1); E = E + m[..., None] * np.array(c) * s
for i in (-1, 0, 1): box((-.75 + .34 * i, .72, .55 + .1 * i), .13, .4, (1, .86, .62), 7, .05)
box((.1, 1, .12), .55, .3, (.95, .9, 1), 2.6, .2); box((.95, .25, .35), .14, .62, (.45, .55, 1), 3.4, .08); box((-1, .1, -.3), .12, .7, (.75, .35, 1), 3.2, .08); box((.35, .12, 1), .5, .07, (1, .7, .4), 1.6, .1); box((.05, .8, .6), .9, .6, (1, .9, .78), 1.1, .6); box((0, .05, 1), 1.1, .4, (1, .88, .8), .75, .4)
for d in ((.6, -.1, .8), (-.5, -.05, .86), (.85, .0, -.5)): box(d, .05, .09, (1, .6, .22), 9, .04)
E = np.dstack([gaussian_filter(E[..., i], 1.2, mode="wrap") for i in range(3)]).astype(np.float32); m = E.max(2); e = np.frexp(m)[1]; s = np.where(m > 1e-9, np.ldexp(256.0, -e), 0); O = np.zeros((h, w, 4), np.uint8); O[..., :3] = np.clip(E * s[..., None], 0, 255); O[..., 3] = np.where(m > 1e-9, e + 128, 0)
with open(os.path.join(T, "room.hdr"), "wb") as f: f.write(b"#?RADIANCE\nFORMAT=32-bit_rle_rgbe\n\n-Y %d +X %d\n" % (h, w)); f.write(O.tobytes())
print("ok")
