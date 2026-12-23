"""Builds every relic, prop and icon model into assets/relics. All shapes are original.

    python3 tools/relics.py [name or number ...]        needs numpy and scipy

Each relic faces +Z and fits a 0.86 wide square around the origin. Material names are looked up in
scripts/core/mats.gd.
"""
import math, os, sys
from concurrent.futures import ProcessPoolExecutor
import numpy as np
from mesh import M, TAU, circle, inset, spline, star

OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "relics")
S, C, PI = math.sin, math.cos, math.pi
ALL = {}


def relic(name):
    def d(f): ALL[name] = f; return f
    return d


def sparkle(m, R, mat, at=(0, 0, 0), ro=0, thin=.2, core=None):
    """Four long rays and four short ones, thick in the middle."""
    pts = []
    for i in range(16):
        a = PI / 2 + TAU * i / 16 + math.radians(ro); r = R if i % 4 == 0 else (R * .42 if i % 4 == 2 else R * thin); pts.append((r * C(a), r * S(a)))
    V = [(x, y, 0) for x, y in pts] + [(0, 0, R * .3), (0, 0, -R * .3)]; F = []
    for i in range(16): j = (i + 1) % 16; F += [(i, j, 16), (j, i, 17)]
    m.put(M().add(V, F, mat, 1), at)
    if core: m.ball((at[0], at[1], at[2] + R * .12), R * .22, core, 16)
    return m


def wing(m, span, mats, side=1, at=(0, 0, 0), ro=(0, 0, 0), n=6, drop=1.0):
    """Layered feathers fanned from a shoulder."""
    w = M()
    for lay, (ln, mat, z) in enumerate([(1.0, mats[0], 0), (.72, mats[1], .035), (.45, mats[2], .065)]):
        for i in range(n - lay):
            t = i / max(n - lay - 1, 1); a = math.radians(74 - 118 * t * drop); L = span * ln * (1 - .34 * t); p = [(0, 0), (.32, .09), (.75, .095), (.94, .05), (1.0, 0), (.94, -.03), (.75, -.075), (.32, -.06)]
            w.prism([(x * L, y * span * 1.15) for x, y in p], .022, mat, .008, at=(.02 * i, -.05 * i * span, z + .006 * i), r=(0, 0, math.degrees(a)))
    return m.put(w, at, ro, mirror=side < 0)


# ================================================================== 1 to 18: sparks to infinity
@relic("t01")
def _(m): sparkle(m, .43, "glow_cyan", thin=.27, core="glow_white"); sparkle(m, .17, "glow_cyan", (.27, .27, .02), 10, .26); sparkle(m, .13, "glow_cyan", (-.29, -.25, .02), -8, .26)

@relic("t02")
def _(m):
    m.ball((0, 0, 0), .22, "glow_amber", 28)
    for k, (R, ro) in enumerate([(.4, (68, 14, 0)), (.34, (60, -38, 0))]):
        m.torus(R, .016, "gold", 56, 8, ro=ro)
        for i in range(3): a = TAU * i / 3 + k; q = M().ball((R * C(a), R * S(a), 0), .045, "glow_gold", 12); m.put(q, r=ro)

@relic("t03")
def _(m):
    p = star(5, .42, .2); V = [(x, y, 0) for x, y in p] + [(0, 0, .16), (0, 0, -.16)]; F = []
    for i in range(10): j = (i + 1) % 10; F += [(i, j, 10), (j, i, 11)]
    m.add(V, F, "gem_gold", 1); m.ring([(x * 1.12, y * 1.12) for x, y in p], [(x * .98, y * .98) for x, y in p], .07, "gold", .014)

@relic("t04")
def _(m):
    for x, y, t, w, a, z in [(0, .06, .84, .15, 0, 0), (-.17, -.08, .56, .115, 20, .04), (.18, -.1, .5, .11, -23, .05), (-.06, -.19, .36, .09, 9, .15), (.09, -.21, .3, .08, -11, .16)]: m.shard("gem_violet", (x, y, z), (0, 17, a), tall=t, w=w)
    m.rock(.2, "stone2", 4, (0, -.36, .02), (1.5, .55, 1))

@relic("t05")
def _(m): m.brilliant("gem_blue", (0, 0, .02), k=.4); m.torus(.4, .03, "gold", 48, 10); [m.box((.4 * C(a), .4 * S(a), .06), (.07, .07, .1), "gold", .02, (0, 0, math.degrees(a))) for a in [PI / 4 + i * PI / 2 for i in range(4)]]

@relic("t06")
def _(m):
    m.ball((0, .07, 0), .33, "gem_orb", 40); m.lathe([(.1, 0), (.3, .01), (.31, .05), (.22, .09), (.17, .15), (.24, .21), (.27, .25), (.24, .26), (.1, .2)], "gold", 40, at=(0, -.43, 0))
    for i in range(5): a = TAU * i / 5 + .3; m.tube(spline([(.23 * C(a), -.2, .23 * S(a)), (.35 * C(a), -.08, .35 * S(a)), (.34 * C(a), .06, .34 * S(a))], 8), [.026, .022, .008], "gold", 8)

@relic("t07")
def _(m):
    p = [(-.27, -.4), (.24, -.42), (.33, -.2), (.31, .2), (.2, .38), (-.05, .44), (-.26, .34), (-.34, .05)]; m.prism(p, .2, "stone", .05, smooth=20)
    for a, b in [((0, .3), (.15, .1)), ((.15, .1), (0, -.1)), ((0, -.1), (-.15, .1)), ((-.15, .1), (0, .3)), ((0, -.1), (0, -.28)), ((-.13, -.2), (.13, -.2))]: m.tube([(a[0], a[1], .102), (b[0], b[1], .102)], .022, "glow_cyan", 6)
    m.rock(.1, "moss", 3, (-.24, -.36, .07), (1.3, .6, .8)); m.rock(.08, "moss", 5, (.2, .33, .06), (1.4, .5, .9))

@relic("t08")
def _(m):
    n = 17
    for i in range(n): a = math.radians(-60 + 300 * i / (n - 1)); m.ball((.33 * C(a), .12 + .31 * S(a), 0), .042 if i % 4 else .055, "gold" if i % 4 == 0 else "wood", 12)
    m.prism(circle(8, .19, PI / 8), .07, "gold", .02, (0, -.24, .02)); m.brilliant("gem_red", (0, -.24, .06), k=.14); [m.ball((.155 * C(a), -.24 + .155 * S(a), .06), .022, "gold", 8) for a in [TAU * i / 8 for i in range(8)]]

@relic("t09")
def _(m):
    w = M(); w.lathe([(.022, -.5), (.032, -.46), (.03, -.2), (.045, -.18), (.045, -.15), (.03, -.13), (.026, .2), (.04, .22), (.04, .25), (.02, .27)], "darkwood", 18); w.lathe([(.047, -.19), (.05, -.165), (.047, -.14)], "gold", 18); w.lathe([(.042, .21), (.046, .235), (.042, .26)], "gold", 18); sparkle(w, .19, "glow_gold", (0, .39, 0), core="glow_white"); m.put(w, r=(0, 0, -38)); sparkle(m, .08, "glow_gold", (-.12, .28, .05)); sparkle(m, .06, "glow_gold", (.3, -.02, .05))

@relic("t10")
def _(m):
    w = M(); w.tube(spline([(0, -.55, 0), (.02, -.25, 0), (-.02, .05, 0), (0, .22, 0)], 20), [.036, .034, .03, .04], "wood", 10)
    for y in (-.3, -.02, .18): w.lathe([(.045, y), (.05, y + .02), (.045, y + .04)], "gold", 16)
    for s in (-1, 1): w.tube(spline([(0, .2, 0), (.15 * s, .27, 0), (.19 * s, .43, 0), (.08 * s, .58, 0)], 14), [.035, .032, .008], "gold", 10)
    w.prism([(-.02, .6), (.09, .6), (.035, .47), (.1, .47), (-.05, .25), (-.005, .41), (-.075, .41)], .06, "glow_yellow", .012); m.put(w, r=(0, 0, -20))

@relic("t11")
def _(m):
    R, h = .36, .2
    def band(u, v): a = TAU * u; return (R * C(a) * (1 + .1 * v), -.25 + v * h, R * S(a) * (1 + .1 * v))
    o = M(); o.sheet(band, 49, 3, .035, "gold")
    for i in range(7):
        a = TAU * i / 7 + PI / 2; r = R * 1.1; o.put(M().prism([(-.12, 0), (.12, 0), (.1, .06), (.0, .33), (-.1, .06)], .035, "gold", .01), (r * C(a), -.07, r * S(a)), (6, 90 - math.degrees(a), 0)); o.ball((r * 1.05 * C(a), .27, r * 1.05 * S(a)), .042, "gem_red" if i % 2 else "gem_blue", 14)
    for y in (-.25, -.06): o.torus(R * (1.01 if y < -.1 else 1.09), .022, "gold", 48, 8, at=(0, y, 0), ro=(90, 0, 0))
    for i in range(7): a = TAU * (i + .5) / 7 + PI / 2; r = R * 1.07; o.ball((r * C(a), -.155, r * S(a)), .035, "gem_violet", 12)
    o.ball((0, -.1, 0), (.33, .2, .33), "velvet", 20); m.put(o, r=(22, 0, 0))

@relic("t12")
def _(m):
    w = M(); w.lathe([(.01, -.56), (.05, -.52), (.03, -.47), (.028, .05), (.05, .08), (.055, .12), (.03, .15)], "gold", 18); w.lathe([(.033, -.4), (.033, -.05)], "enamel_purple", 18); w.ball((0, .3, 0), .13, "gem_violet", 24)
    for i in range(4): a = TAU * i / 4 + .78; w.tube(spline([(.03 * C(a), .14, .03 * S(a)), (.15 * C(a), .22, .15 * S(a)), (.155 * C(a), .36, .155 * S(a)), (0, .47, 0)], 12), .017, "gold", 8)
    w.ball((0, .48, 0), .035, "gold", 12); w.prism([(-.02, 0), (.02, 0), (.055, .05), (.02, .05), (.02, .11), (-.02, .11), (-.02, .05), (-.055, .05)], .03, "gold", .006, at=(0, .5, 0)); m.put(w, r=(0, 0, -28))

@relic("t13")
def _(m):
    body = spline([(.02, .12, .06), (.17, -.02, .02), (.12, -.24, 0), (-.12, -.3, .0), (-.3, -.17, .02), (-.33, .03, .06), (-.24, .16, .1)], 46); m.tube(body, [.085, .125, .14, .12, .08, .045, .012], "dragon", 16)
    m.prism([(-.06, 0), (.06, .04), (.07, -.05), (0, -.09), (-.05, -.06)], .03, "dragon2", .006, (-.23, .19, .1), (0, 0, 40))
    neck = spline([(.03, .1, .06), (-.03, .21, .12), (.02, .32, .16)], 10); m.tube(neck, [.09, .085, .09], "dragon", 14)
    h = M(); h.ball((0, 0, 0), (.125, .11, .13), "dragon", 20); h.ball((0, -.035, .12), (.085, .062, .12), "dragon", 18); h.ball((0, -.055, .13), (.075, .035, .11), "dragon2", 16)
    for s in (-1, 1): h.tube(spline([(.06 * s, .07, -.03), (.12 * s, .16, -.1), (.1 * s, .25, -.12)], 9), [.03, .022, .004], "bone", 8); h.ball((.078 * s, .035, .085), (.036, .042, .03), "glow_amber", 12); h.ball((.083 * s, .035, .108), (.01, .032, .012), "black", 8); h.ball((.035 * s, -.005, .225), .013, "black", 8); h.prism([(0, 0), (.11, .05), (.07, -.02), (.09, -.07), (0, -.04)], .02, "dragon2", .005, (.1 * s, 0, -.03), (0, 0 if s > 0 else 180, 0))
    m.put(h, (.03, .33, .2), (12, -18, 0))
    for i in range(3, 40, 4): p = body[i]; q = body[min(i + 1, 45)] - body[i - 1]; a = math.degrees(math.atan2(q[1], q[0])); k = .055 * (1 - i / 60); n = np.array([-q[1], q[0], 0]); n /= np.linalg.norm(n); r = np.interp(i / 45, np.linspace(0, 1, 7), [.085, .125, .14, .12, .08, .045, .012]); m.prism([(-k, 0), (k, 0), (-k * .4, k * 1.8)], .025, "dragon2", .005, p - n * r * .92 * -1, (0, 0, a))
    for s, z in ((1, -.08), (-1, -.05)):
        w = M(); tips = [(.42, .26), (.4, .06), (.29, -.07)]; root = (0, 0); p = [root, (.12, .22), tips[0], (.35, .14), tips[1], (.27, .03), tips[2], (.12, -.06)]; w.prism(p, .02, "dragon2", .005)
        for t in tips: w.tube([(0.02, .02, .0), (.12, .2, 0), (t[0], t[1], 0)], [.024, .02, .006], "dragon", 7)
        m.put(w, (.06 * s, .06, z), (0, 0, 8 * s), .82, mirror=s < 0)

@relic("t14")
def _(m):
    m.ball((0, -.02, .03), (.12, .2, .12), "fire2", 20); m.tube(spline([(0, .1, .05), (.02, .2, .07), (-.01, .28, .09)], 8), [.095, .07, .07], "fire2", 14); m.ball((-.01, .31, .1), .085, "fire2", 18); m.prism([(0, .03), (.02, -.03), (-.13, -.05)], .05, "gold", .012, (-.06, .31, .11))
    for s in (-1, 1): m.ball((-.03 + .05 * s, .335, .17), .017, "black", 8)
    for i, a in enumerate((-30, -5, 20)): m.prism([(-.02, 0), (.02, 0), (.028, .1), (0, .17), (-.028, .1)], .02, "glow_yellow", .005, (0, .37, .08), (0, 0, a))
    for s in (-1, 1): wing(m, .44, ("glow_orange", "fire", "glow_yellow"), s, (.06 * s, .06, -.02), (0, 0, 14 * s), 6)
    for i, a in enumerate((-32, -16, 0, 16, 32)): L = .32 - abs(a) * .002; m.tube(spline([(0, -.15, -.02), (S(math.radians(a)) * .2, -.3, -.03), (S(math.radians(a)) * .42, -.15 - L, .0)], 12), [.045, .04, .014], "fire" if i % 2 else "glow_orange", 8, (1, .5)); m.ball((S(math.radians(a)) * .42, -.15 - L, 0), .035, "glow_yellow", 10)

@relic("t15")
def _(m):
    neck = spline([(.1, -.42, 0), (.12, -.2, 0), (.05, .02, .01), (-.04, .16, .02)], 18); m.tube(neck, [.2, .17, .13, .11], "white", 20, (1, .62), up=(1, 0, 0)); m.ball((-.06, .18, .02), (.135, .12, .095), "white", 22); m.tube(spline([(-.08, .16, .03), (-.22, .06, .035), (-.31, -.02, .035)], 10), [.1, .075, .062], "white", 18, (1, .85)); m.ball((-.315, -.025, .035), (.066, .06, .055), "pinkskin", 16)
    m.ball((-.1, .2, .108), (.026, .033, .016), "black", 12); m.ball((-.106, .212, .122), .008, "glow_white", 6); m.ball((-.35, -.01, .075), .011, "black", 6)
    for x, z in ((.02, .05), (.03, -.04)): m.prism([(-.035, 0), (.035, 0), (0, .14)], .035, "white", .01, (x, .27, z), (0, 0, -10))
    hn = M(); hn.lathe([(.036, 0), (.026, .12), (.004, .3)], "gold", 14); hn.tube([(.034 * (1 - t) * C(t * 22), .3 * t, .034 * (1 - t) * S(t * 22)) for t in np.linspace(.02, .95, 40)], .007, "glow_gold", 5); m.put(hn, (-.13, .26, .02), (0, 0, 32))
    cols = ["enamel_pink", "enamel_purple", "enamel_teal", "enamel_pink", "enamel_purple", "enamel_teal", "enamel_pink"]
    for i, c in enumerate(cols): t = i / 6; p = neck[int((1 - t) * 17)]; m.tube(spline([(p[0] + .06 + .04 * t, p[1] + .1, .02), (p[0] + .19 + .05 * t, p[1] + .05, .05), (p[0] + .2 + .06 * t, p[1] - .1, .05), (p[0] + .27 + .05 * t, p[1] - .2, .03)], 14), [.05, .058, .045, .006], c, 9, (1, .7))
    m.tube(spline([(-.04, .29, .04), (-.13, .27, .1), (-.16, .16, .11)], 8), [.03, .035, .006], "enamel_pink", 8)

@relic("t16")
def _(m):
    m.torus(.37, .055, "stone", 40, 10)
    for i in range(8): a = TAU * i / 8; m.box((.37 * C(a), .37 * S(a), .0), (.13, .1, .15), "stone2", .02, (0, 0, math.degrees(a))); m.ball((.37 * C(a), .37 * S(a), .08), .022, "glow_cyan", 8)
    for k in range(3):
        pts = [(r * C(a), r * S(a), -.03 + .06 * (1 - r / .33)) for a, r in [(TAU * k / 3 + t * 5.2, .32 * (1 - t) ** .8 + .01) for t in np.linspace(0, 1, 34)]]; m.tube(pts, [.05, .045, .02], ["glow_blue", "glow_violet", "glow_cyan"][k], 7, (.35, 1))
    m.prism(circle(40, .33), .02, "void", .0, (0, 0, -.05)); m.ball((0, 0, .02), .05, "glow_white", 12)

@relic("t17")
def _(m):
    o = M(); o.ball((0, 0, 0), (.13, .13, .1), "glow_white", 22); rng = np.random.default_rng(3)
    for k in range(2):
        a0 = PI * k; pts = [((.08 + .36 * t) * C(a0 + t * 4.4), (.08 + .36 * t) * S(a0 + t * 4.4), 0) for t in np.linspace(0, 1, 36)]; o.tube(pts, [.075, .06, .035, .006], "glow_violet", 9, (.4, 1)); o.tube([(x * .93, y * .93, .02) for x, y, z in pts], [.03, .025, .004], "glow_pink", 7, (.5, 1))
        for t in rng.uniform(.2, 1, 11): a = a0 + t * 4.4 + rng.uniform(-.25, .25); r = .08 + .36 * t; o.ball((r * C(a), r * S(a), rng.uniform(-.03, .05)), rng.uniform(.01, .022), ["glow_white", "glow_cyan", "glow_gold"][rng.integers(3)], 7)
    o.lathe([(.05, -.03), (.42, -.012), (.43, 0), (.42, .012), (.05, .03)], "void", 44, r=(90, 0, 0)); m.put(o, r=(-38, 12, 0))

@relic("t18")
def _(m):
    a = np.linspace(0, TAU, 72, endpoint=False); p = [(.44 * C(t) / (1 + S(t) ** 2), .62 * S(t) * C(t) / (1 + S(t) ** 2), .07 * S(t)) for t in a]; m.tube(p, .062, "gem_white", 14, closed=True); m.tube([(x, y, z + .058) for x, y, z in p], .016, "gold", 8, closed=True)
    for i in range(0, 72, 9): x, y, z = p[i]; m.ball((x, y, z + .065), .028, "glow_cyan" if i % 18 else "glow_pink", 10)

# ================================================================== 19 to 28: the alchemist's shelf
@relic("t19")
def _(m):
    m.rock(.36, "stone", 11, k=(1.1, .9, .85), n=3)
    for i, (x, y, z, r) in enumerate([(-.15, .1, .27, .07), (.13, -.08, .29, .085), (.2, .17, .19, .05), (-.05, -.2, .24, .05), (-.29, -.06, .16, .045)]): m.rock(r, "gold", 30 + i, (x, y, z), n=1)

@relic("t20")
def _(m):
    st = spline([(.02, -.44, 0), (-.02, -.15, .02), (.02, .12, .0), (0, .36, .02)], 20); m.tube(st, [.022, .018, .01], "leaf2", 8)
    leaf = [(0, 0), (.05, .035), (.13, .062), (.21, .05), (.29, 0), (.21, -.05), (.13, -.062), (.05, -.035)]
    for i, (k, a, s) in enumerate([(4, 28, 1), (6, 30, -1), (9, 36, 1), (11, 38, -1), (14, 46, 1), (16, 50, -1)]):
        L = M(); L.sheet(lambda u, v: (.31 * u, (v - .5) * .15 * S(PI * min(u * 1.02 + .02, 1)) ** .7, .05 * S(u * 2.4) + .05 * abs(v - .5)), 12, 7, .012, "leaf"); L.tube([(.31 * u, 0, .05 * S(u * 2.4) + .008) for u in np.linspace(0, .97, 8)], [.009, .004], "leaf2", 6); p = st[k]; m.put(L, p, (-14, -12 if s > 0 else 192, a if s > 0 else -a), 1.08 - i * .06)
    L = M(); L.sheet(lambda u, v: (.2 * u, (v - .5) * .1 * S(PI * min(u + .02, 1)), .02 * S(u * 3)), 10, 5, .012, "leaf"); m.put(L, st[-1], (0, 0, 88)); [m.ball((x, y, .05), .035, "berry", 12) for x, y in ((.07, .3), (-.07, .26), (.09, .22))]

@relic("t21")
def _(m):
    pr = [(0.0, -.36)] + [(.27 * S(a) , -.1 - .27 * C(a)) for a in np.linspace(.15, 1.75, 14)] + [(.2, .1), (.115, .24), (.05, .35), (.004, .45)]; m.lathe(pr, "gem_water", 36); m.torus(.17, .012, "glow_white", 14, 6, at=(-.02, -.12, .22), start=2.5, sweep=1.1); m.ball((-.09, -.22, .215), .02, "glow_white", 8)
    for x, y, r in ((.33, -.28, .06), (-.33, -.3, .045), (.31, .02, .035)): m.ball((x, y, 0), r, "gem_water", 14)

def flame(m, h, w, mat, at=(0, 0, 0), lean=0.0, n=18):
    pr = [(0, 0)] + [(w * S(PI * t) ** .75 * (1 - .55 * t) * 1.35, h * t) for t in np.linspace(.06, .97, 15)] + [(0, h)]; o = M(); o.lathe(pr, mat, n)
    V, T, a, b = o.parts[0]; y = V[:, 1] / h; V = V.copy(); V[:, 0] += lean * y ** 2 + .05 * w * 3 * np.sin(y * 6) * y; o.parts[0] = (V, T, a, b); return m.put(o, at)

@relic("t22")
def _(m):
    flame(m, .82, .26, "glow_orange", (0, -.4, 0), .06); flame(m, .5, .16, "glow_orange", (-.18, -.4, .03), -.1); flame(m, .46, .15, "glow_orange", (.2, -.4, .03), .1); flame(m, .52, .17, "glow_yellow", (0, -.39, .13), .03); flame(m, .3, .1, "glow_white", (0, -.38, .21))
    m.rock(.13, "coal", 2, (-.17, -.41, .06), (1.2, .6, 1)); m.rock(.14, "coal", 5, (.14, -.42, .08), (1.3, .55, 1)); m.rock(.1, "coal", 7, (0, -.42, .19), (1.2, .6, 1))

@relic("t23")
def _(m):
    for i in range(7): t = i / 6; R = .06 + .33 * t ** 1.3; y = -.4 + .76 * t; m.torus(R, .036 + .036 * t, ["enamel_teal", "glow_cyan", "white"][i % 3], 40, 10, at=(.07 * S(i * 1.1), y, 0), ro=(62, 13 * C(i * 1.3), 0))
    for i, (x, y) in enumerate(((.36, -.12), (-.35, -.02), (.25, -.33), (-.24, -.3))): m.put(M().sheet(lambda u, v: (.13 * u, (v - .5) * .06 * S(PI * min(u + .03, 1)), .02 * S(3 * u)), 7, 4, .01, "leaf"), (x, y, .08), (20, 0, 40 * i))

@relic("t24")
def _(m):
    m.lathe([(.05, -.3), (.19, -.25), (.24, -.12), (.21, .02), (.1, .12), (.075, .24), (.095, .26), (.095, .29), (.06, .29)], "glass", 32, at=(-.08, 0, 0)); m.lathe([(.04, -.285), (.175, -.235), (.22, -.12), (.205, -.04), (.0, -.04)], "liq_violet", 32, at=(-.08, 0, 0)); m.lathe([(.08, .28), (.085, .33), (.045, .37), (.03, .43), (.0, .44)], "copper", 24, at=(-.08, 0, 0)); m.tube(spline([(-.08, .37, 0), (.1, .4, 0), (.25, .2, 0), (.31, -.08, 0)], 20), [.045, .04, .026, .02], "copper", 12)
    m.lathe([(.03, -.34), (.09, -.32), (.1, -.24), (.05, -.16), (.04, -.09), (.055, -.08)], "glass", 24, at=(.31, 0, 0)); m.lathe([(.02, -.33), (.08, -.315), (.088, -.25), (0, -.24)], "liq_green", 20, at=(.31, 0, 0))
    for i in range(3): a = TAU * i / 3 + .5; m.tube([(-.08 + .15 * C(a), -.24, .15 * S(a)), (-.08 + .23 * C(a), -.43, .23 * S(a))], .017, "iron", 8)
    m.torus(.17, .017, "iron", 32, 8, at=(-.08, -.25, 0), ro=(90, 0, 0)); flame(m, .13, .05, "glow_orange", (-.08, -.43, 0))

@relic("t25")
def _(m):
    w = M(); w.lathe([(0, -.44), (.09, -.41), (.13, -.33), (.13, .26), (.155, .28), (.155, .31), (.12, .31)], "glass", 30); w.lathe([(0, -.42), (.08, -.39), (.112, -.32), (.112, .06), (0, .06)], "liq_green", 28); w.lathe([(.1, .24), (.115, .3), (.12, .4), (.09, .42), (0, .42)], "cork", 22); [w.ball(p, r, "glow_green", 9) for p, r in (((.03, -.2, .06), .024), ((-.05, -.08, .05), .018), ((.04, .0, .05), .014), ((-.02, -.3, .07), .017))]; w.torus(.133, .018, "leather", 28, 8, at=(0, .12, 0), ro=(90, 0, 0)); w.prism(circle(6, .075), .02, "parch", .004, (0, -.12, .135)); m.put(w, r=(0, 0, -16))

@relic("t26")
def _(m):
    m.lathe([(0, -.045), (.38, -.045), (.41, -.03), (.42, 0), (.41, .03), (.36, .045), (.34, .02), (0, .02)], "gold", 56, r=(90, 0, 0)); m.lathe([(0, .0), (.33, 0), (.33, .01)], "gold", 48, r=(90, 0, 0), at=(0, 0, .02))
    m.prism(star(5, .2, .085), .05, "gold", .02, (0, 0, .045)); [m.ball((.29 * C(a), .29 * S(a), .04), .018, "gold", 8) for a in [TAU * i / 20 for i in range(20)]]; [m.box((.42 * C(a), .42 * S(a), 0), (.02, .022, .06), "gold", .005, (0, 0, math.degrees(a))) for a in [TAU * i / 48 for i in range(48)]]

@relic("t27")
def _(m):
    def out(k): return [(x * k, y * k) for x, y in ([(0, -.46)] + [(.3 * S(t * PI / 2) ** .8, -.46 + .5 * t) for t in np.linspace(.15, 1, 6)] + [(.34, .22), (.3, .34), (.16, .37), (0, .42)])]
    def full(k): p = out(k); return p + [(-x, y) for x, y in p[-2:0:-1]]
    m.prism(full(.86), .07, "enamel_blue", .015, dome=.07); m.ring(full(1), full(.84), .12, "silver", .025); m.box((0, -.02, .07), (.055, .7, .05), "gold", .015); m.box((0, .1, .07), (.56, .055, .05), "gold", .015); m.lathe([(.13, 0), (.12, .03), (.06, .07), (0, .08)], "gold", 24, r=(90, 0, 0), at=(0, .1, .08)); m.ball((0, .1, .16), .05, "gem_red", 14); [m.ball((x, y, .055), .022, "silver", 8) for x, y in ((-.29, .29), (.29, .29), (0, -.415), (.3, .02), (-.3, .02))]

@relic("t28")
def _(m):
    w = M(); b = [(-.055, 0), (-.06, .3), (0, .47), (.06, .3), (.055, 0)]; V = [(x, y, 0) for x, y in b] + [(0, 0, .03), (0, .34, .03), (0, 0, -.03), (0, .34, -.03)]; w.add(V, [(5, 0, 1, 6), (6, 1, 2), (4, 5, 6, 3), (3, 6, 2), (0, 7, 8, 1), (1, 8, 2), (7, 4, 3, 8), (8, 3, 2)], "steel", 1)
    w.tube(spline([(-.2, .04, 0), (-.12, -.015, 0), (0, 0, 0), (.12, -.015, 0), (.2, .04, 0)], 18), [.02, .03, .036, .03, .02], "gold", 10); [w.ball((.205 * s, .05, 0), .034, "gold", 12) for s in (-1, 1)]; w.lathe([(.03, -.24), (.036, -.14), (.03, -.02)], "leather", 16); [w.torus(.034, .008, "gold", 18, 6, at=(0, y, 0), ro=(90, 0, 14)) for y in (-.06, -.1, -.14, -.18, -.22)]; w.ball((0, -.29, 0), .055, "gem_green", 14); w.torus(.05, .012, "gold", 20, 6, at=(0, -.27, 0), ro=(90, 0, 0)); m.put(w, r=(0, 0, -42))

# ================================================================== 29 to 38: the tinkerer's bench
@relic("t29")
def _(m):
    w = M(); w.box((0, 0, 0), (.2, .24, .2), "gold", .03); w.prism(circle(6, .11), .1, "steel", .02, (0, .16, 0), (90, 0, 0)); w.lathe([(0, 0), (.06, .01), (.12, .05), (.145, .09), (.13, .09), (.05, .03)], "white", 28, r=(180, 0, 0), at=(0, -.13, 0)); w.tube([(0, -.15, 0), (0, -.27, 0)], .01, "steel", 6); w.ball((0, -.28, 0), .022, "glow_red", 8)
    for s in (-1, 1): w.tube([(.1 * s, 0, 0), (.17 * s, 0, 0)], .018, "steel", 8); [w.box(((.24 + .115 * i) * s, 0, 0), (.105, .22, .02), "solar", .006) for i in range(3)]; w.ring([(.17 * s, -.13), (.535 * s, -.13), (.535 * s, .13), (.17 * s, .13)][::s], [(.185 * s, -.115), (.52 * s, -.115), (.52 * s, .115), (.185 * s, .115)][::s], .03, "steel", .005)
    w.ball((0, 0, .1), .05, "glow_cyan", 14); m.put(w, r=(16, -14, 27))

@relic("t30")
def _(m):
    o = M(); o.lathe([(.0, -.13), (.14, -.12), (.3, -.05), (.43, .0), (.44, .02), (.42, .04), (.28, .09), (.18, .12), (0, .12)], "silver", 48); o.lathe([(.185, .1), (.17, .19), (.11, .26), (0, .285)], "gem_cyan", 32); o.torus(.2, .02, "gold", 40, 8, at=(0, .11, 0), ro=(90, 0, 0)); [o.ball((.35 * C(a), .062, .35 * S(a)), .03, ["glow_gold", "glow_pink", "glow_green"][i % 3], 10) for i, a in enumerate(TAU * k / 12 for k in range(12))]; o.lathe([(.1, -.13), (.12, -.16), (.0, -.17)], "glow_cyan", 24); m.put(o, r=(24, 0, -8)); m.lathe([(.0, -.46), (.24, -.46), (.1, -.14), (0, -.14)], "beam", 28, at=(-.02, 0, 0))

@relic("t31")
def _(m):
    m.lathe([(0, -.07), (.36, -.07), (.41, -.04), (.42, .02), (.4, .06), (.35, .07), (.335, .02), (0, .02)], "brass", 52, r=(90, 0, 0), at=(0, -.03, 0)); m.lathe([(0, .021), (.335, .021), (.335, .03), (0, .03)], "parch", 48, r=(90, 0, 0), at=(0, -.03, 0)); m.torus(.055, .015, "brass", 22, 8, at=(0, .42, 0)); m.lathe([(.03, .36), (.04, .39)], "brass", 12)
    for i in range(16): a = TAU * i / 16; m.box((.29 * C(a), -.03 + .29 * S(a), .035), (.05 if i % 4 else .08, .012, .01), "darkwood", .002, (0, 0, math.degrees(a)))
    m.prism(star(4, .2, .05, 0), .012, "gold", .003, (0, -.03, .036)); n = M(); n.prism([(-.045, 0), (0, .28), (.045, 0)], .025, "enamel_red", .006); n.prism([(-.045, 0), (0, -.28), (.045, 0)], .025, "steel", .006); n.ball((0, 0, .015), .035, "gold", 14); m.put(n, (0, -.03, .06), (0, 0, -32))

@relic("t32")
def _(m):
    t = M(); t.lathe([(.05, -.34), (.065, -.33), (.065, -.24), (.05, -.23), (.055, -.06), (.075, -.05), (.075, -.01), (.07, .0), (.08, .22), (.1, .23), (.105, .33), (.09, .34), (.08, .3), (0, .3)], "brass", 28); t.lathe([(.057, -.2), (.06, -.08)], "leather", 26); t.lathe([(.079, .02), (.086, .2)], "enamel_blue", 28); t.lathe([(.088, .31), (.05, .33), (0, .335)], "gem_cyan", 22); m.put(t, (0, .1, .04), (30, 0, -56))
    for a in (90, 215, 325): r = math.radians(a); m.tube([(0, .02, 0), (.22 * C(r), -.43, .2 * S(r))], [.024, .016], "wood", 8)
    m.ball((0, .03, 0), .055, "brass", 16); sparkle(m, .07, "glow_gold", (.36, .4, .05))

@relic("t33")
def _(m):
    def gear(R, n, d, mat):
        p = []
        for i in range(n): a = TAU * i / n; w = TAU / n; p += [(r * C(a + w * f), r * S(a + w * f)) for r, f in ((R, -.32), (R * 1.2, -.18), (R * 1.2, .18), (R, .32))]
        return p
    g = gear(.3, 10, .1, 0); m.ring(g, [(.19 * C(math.atan2(y, x)), .19 * S(math.atan2(y, x))) for x, y in g], .12, "brass", .015, (-.06, .05, 0)); [m.box((-.06 + .13 * C(a), .05 + .13 * S(a), 0), (.16, .05, .07), "brass", .012, (0, 0, math.degrees(a))) for a in [TAU * i / 5 for i in range(5)]]; m.lathe([(0, -.08), (.075, -.08), (.09, -.05), (.09, .05), (.075, .08), (0, .08)], "gold", 26, r=(90, 0, 0), at=(-.06, .05, 0)); m.ball((-.06, .05, .08), .045, "gem_red", 14)
    g = gear(.135, 8, .1, 0); m.ring(g, [(.06 * C(math.atan2(y, x)), .06 * S(math.atan2(y, x))) for x, y in g], .1, "steel", .012, (.27, -.27, .03)); m.lathe([(0, -.05), (.06, -.05), (.06, .06), (0, .07)], "gold", 18, r=(90, 0, 0), at=(.27, -.27, .03))

@relic("t34")
def _(m):
    m.lathe([(.07, -.02), (.4, -.02), (.42, 0), (.4, .02), (.07, .02), (.07, -.02)], "holo", 60, r=(90, 0, 0)); [m.torus(R, .006, "glow_cyan", 56, 5, at=(0, 0, .022)) for R in (.2, .28, .36)]; m.torus(.42, .022, "gold", 60, 8); m.torus(.075, .025, "gold", 28, 8); [m.box((r * C(a), r * S(a), .026), (.05, .016, .012), "glow_violet", .003, (0, 0, math.degrees(a) + 90)) for r, a in [(.24, .4), (.32, 1.2), (.24, 2.2), (.32, 3.3), (.24, 4.1), (.32, 5.0), (.16, 2.9), (.16, 5.7)]]

@relic("t35")
def _(m):
    w = M(); n = 60
    for s in (0, PI): w.tube([(.17 * C(t * 9 + s), -.46 + .92 * t, .17 * S(t * 9 + s)) for t in np.linspace(0, 1, n)], .034, "enamel_teal" if s else "enamel_pink", 10)
    for i in range(11): t = (i + .5) / 11; a = t * 9; w.tube([(.16 * C(a), -.46 + .92 * t, .16 * S(a)), (-.16 * C(a), -.46 + .92 * t, -.16 * S(a))], .015, "gold", 7); w.ball((0, -.46 + .92 * t, 0), .03, "glow_white" if i % 2 else "glow_gold", 9)
    m.put(w, r=(0, 0, -24))

@relic("t36")
def _(m):
    a = np.linspace(PI, TAU, 22); arc = [(.23 * C(t), -.08 + .23 * S(t), 0) for t in a]; w = M(); w.tube([(-.23, .16, 0)] + arc + [(.23, .16, 0)], .1, "enamel_red", 14, (1, .85), up=(0, 0, 1)); [w.lathe([(.0, 0), (.1, 0), (.105, .02), (.105, .15), (.09, .17), (0, .17)], "silver", 20, at=(.23 * s, .15, 0), k=(1, 1, .98)) for s in (-1, 1)]
    for s in (-1, 1): w.prism([(-.012, .1), (.03, .1), (.008, .055), (.036, .055), (-.02, 0), (0, .042), (-.03, .042)], .025, "glow_yellow", .004, (.13 * s - .115 * 0, .34, 0), (0, 0, 30 * -s), 1.25)
    m.put(w, (0, -.03, 0), (0, 0, 12))

@relic("t37")
def _(m):
    m.lathe([(0, -.42), (.2, -.42), (.22, -.4), (.22, -.3), (.2, -.28)], "brass", 36); m.lathe([(.2, .24), (.22, .26), (.22, .34), (.19, .37), (.08, .37), (.08, .43), (0, .43)], "brass", 36); m.lathe([(.185, -.29), (.185, .25)], "glass", 36); m.lathe([(0, -.28), (.15, -.28), (.15, .24), (0, .24)], "liq_green", 28)
    for i in range(4): a = TAU * i / 4 + .78; m.tube([(.205 * C(a), -.3, .205 * S(a)), (.205 * C(a), .27, .205 * S(a))], .02, "brass", 8)
    m.prism([(-.02, .16), (.09, .16), (.03, .03), (.1, .03), (-.06, -.17), (-.01, -.02), (-.09, -.02)], .03, "glow_white", .006, (0, 0, .2))

@relic("t38")
def _(m):
    d = M(); d.lathe([(0, 0), (.12, .02), (.24, .08), (.34, .18), (.35, .2), (.33, .2), (.22, .1), (.1, .045), (0, .03)], "silver", 44); d.torus(.345, .018, "gold", 48, 8, at=(0, .195, 0), ro=(90, 0, 0)); [d.tube([(.3 * C(a), .16, .3 * S(a)), (0, .36, 0)], .01, "steel", 6) for a in (.5, 2.6, 4.7)]; d.ball((0, .37, 0), .045, "glow_red", 12); m.put(d, (.02, .02, 0), (48, 0, -32)); m.tube([(-.03, .03, -.03), (-.03, -.3, -.03)], .03, "steel", 10); m.lathe([(0, -.42), (.2, -.42), (.2, -.38), (.09, -.33), (.06, -.27), (0, -.27)], "brass", 32, at=(-.03, 0, -.03))
    for i, r in enumerate((.1, .17, .24)): m.torus(r, .015, "glow_cyan", 14, 6, at=(.2, .24, .16), start=.2, sweep=1.15)

# ================================================================== 39 to 48: the wild
@relic("t39")
def _(m):
    L = M(); L.sheet(lambda u, v: (.88 * u - .44, (v - .5) * .5 * S(PI * min(u * .97 + .03, 1)) ** .75, .1 * S(u * 3) - .22 * (v - .5) ** 2), 26, 13, .018, "leaf"); mid = [(.88 * u - .44, 0, .1 * S(u * 3) + .014) for u in np.linspace(0, .98, 14)]; L.tube([(-.56, -.03, -.04)] + mid, [.02, .018, .006], "leaf2", 7)
    for u in np.linspace(.18, .8, 6):
        for s in (-1, 1): h = .25 * S(PI * u) ** .75 * .8; L.tube([(.88 * u - .44, 0, .1 * S(u * 3) + .013), (.88 * (u + .1) - .44, h * s, .1 * S((u + .1) * 3) - .22 * (h / .5) ** 2 + .012)], [.008, .003], "leaf2", 5)
    m.put(L, r=(-12, 0, 48)); m.ball((.08, -.02, .13), .035, "gem_water", 12); m.ball((-.09, -.17, .1), .024, "gem_water", 10)

def crescent(R, r, off, n=40):
    x = (R * R - r * r + off * off) / (2 * off); y = math.sqrt(max(R * R - x * x, 0)); a = math.atan2(y, x); b = math.atan2(y, x - off)
    return [(R * C(t), R * S(t)) for t in np.linspace(a, TAU - a, n)] + [(off + r * C(t), r * S(t)) for t in np.linspace(TAU - b, b, n)][1:-1]

@relic("t40")
def _(m): m.prism(crescent(.4, .32, .17), .13, "moon", .05, r=(0, 0, 18), smooth=60); [m.ball((x, y, .055), r, "moon2", 12) for x, y, r in ((-.3, .06, .045), (-.27, -.16, .035), (-.12, -.31, .03), (-.21, .22, .028))]; sparkle(m, .12, "glow_gold", (.17, .1, .02)); sparkle(m, .07, "glow_gold", (.28, -.14, .02))

@relic("t41")
def _(m):
    m.ball((0, -.03, .03), (.035, .17, .035), "black", 14); m.ball((0, .15, .035), .05, "black", 14)
    for s in (-1, 1):
        m.tube(spline([(.02 * s, .18, .04), (.07 * s, .3, .05), (.14 * s, .36, .05)], 10), .008, "black", 6); m.ball((.145 * s, .365, .05), .018, "gold", 8); W = M()
        for p, z in (([(0, .02), (.12, .17), (.28, .3), (.4, .3), (.44, .19), (.36, .04), (.2, -.04)], 0), ([(0, -.02), (.2, -.04), (.33, -.1), (.34, -.24), (.24, -.36), (.13, -.3), (.05, -.14)], -.012)):
            q = spline(p + [p[0]], 34)[:-1]; q = [(float(x), float(y)) for x, y in q]; c = np.mean(q, 0); W.prism(q, .022, "black", .006, (0, 0, z)); W.prism([(c[0] + (x - c[0]) * .8, c[1] + (y - c[1]) * .8) for x, y in q], .03, "gem_blue" if z == 0 else "enamel_teal", .005, (0, 0, z)); W.prism([(c[0] + (x - c[0]) * .36, c[1] + (y - c[1]) * .36) for x, y in q], .038, "glow_cyan" if z == 0 else "glow_gold", .004, (0, 0, z))
        m.put(W, (.02 * s, .0, .02), (0, -20 * s, 0), mirror=s < 0)

@relic("t42")
def _(m):
    for i, c in enumerate(["enamel_red", "enamel_orange", "enamel_yellow", "enamel_green", "enamel_blue", "enamel_purple"]): m.torus(.4 - .047 * i, .026, c, 30, 9, at=(0, -.17, 0), start=0, sweep=PI)
    for s in (-1, 1): [m.ball((x * s, y, z), r, "cloud", 18) for x, y, z, r in ((.28, -.21, .03, .12), (.4, -.23, .02, .085), (.17, -.24, .04, .085), (.29, -.27, .08, .09), (.33, -.14, .01, .075))]

@relic("t43")
def _(m):
    o = M()
    for n, R, up, k, mt in ((8, .1, 14, 1.0, "petal2"), (8, .07, 40, .92, "petal"), (6, .035, 63, .8, "petal")):
        for i in range(n):
            P = M(); P.sheet(lambda u, v: ((v - .5) * .24 * S(PI * min(.12 + .88 * u, .985)) ** .8, .05 * (v - .5) ** 2 * 4 * u + .07 * u * u, .34 * u), 11, 7, .014, mt); q = M().put(P, (0, 0, R), (-up, 0, 0), k); o.put(q, r=(0, 360 * (i + (.5 if n == 8 and mt == "petal" else 0)) / n, 0))
    o.lathe([(0, .0), (.07, .02), (.085, .1), (.06, .12), (0, .12)], "gold", 20); [o.ball((.05 * C(a), .13, .05 * S(a)), .014, "glow_gold", 7) for a in [TAU * i / 7 for i in range(7)]]; o.lathe([(0, -.03), (.3, -.035), (.42, -.02), (.43, -.01), (.3, -.015), (0, -.01)], "leaf", 40); m.put(o, (0, -.12, 0), (34, 0, 0))

@relic("t44")
def _(m):
    m.ball((0, -.08, .03), (.115, .2, .11), "brown", 20); m.ball((0, .14, .07), (.085, .1, .09), "white", 18); m.ball((0, .02, .06), (.1, .1, .09), "white", 16); m.tube(spline([(0, .14, .13), (0, .13, .21), (0, .06, .225)], 8), [.04, .034, .005], "enamel_yellow", 10); [m.ball((.045 * s, .17, .135), .016, "glow_gold", 8) for s in (-1, 1)]; [m.ball((.047 * s, .172, .148), .008, "black", 6) for s in (-1, 1)]
    for s in (-1, 1): wing(m, .47, ("darkbrown", "brown", "bronze"), s, (.07 * s, .07, -.02), (0, 0, -30 * s), 6, .62); m.tube([(.05 * s, -.24, .06), (.055 * s, -.33, .09)], .02, "enamel_yellow", 7); [m.tube([(.055 * s, -.33, .09), (.055 * s + d, -.37, .13)], [.014, .005], "enamel_yellow", 6) for d in (-.035, 0, .035)]
    [m.prism([(-.03, 0), (.03, 0), (.035, -.2), (0, -.23), (-.035, -.2)], .02, "white", .005, (0, -.2, -.02), (0, 0, a)) for a in (-22, 0, 22)]

@relic("t45")
def _(m):
    m.ball((0, .02, 0), (.27, .25, .2), "fur", 24); m.ball((0, -.1, .15), (.13, .11, .19), "fur2", 20); m.ball((0, -.07, .33), (.05, .038, .035), "black", 12)
    for s in (-1, 1):
        m.prism([(-.1, 0), (.1, 0), (.03, .25)], .08, "fur", .03, (.17 * s, .17, -.02), (0, 0, -8 * s) if s > 0 else (0, 180, -8)); m.prism([(-.055, 0), (.055, 0), (.018, .16)], .03, "fur2", .01, (.17 * s, .19, .03), (0, 0, -8) if s > 0 else (0, 180, -8))
        m.ball((.105 * s, .06, .175), (.045, .03, .03), "glow_cyan", 12, (0, 0, 18 * s)); m.ball((.105 * s, .06, .202), (.012, .024, .01), "black", 7); m.tube([(.05 * s, .11, .19), (.17 * s, .15, .13)], [.022, .012], "fur3", 8)
        for i, (a, L) in enumerate(((-14, .13), (-38, .17), (-62, .2))): m.prism([(0, .085), (L, 0), (0, -.085)], .13, "fur2" if i % 2 else "fur3", .02, (.16 * s, -.06 - .05 * i, -.02), (0, 0, a) if s > 0 else (0, 180, a))
    m.prism([(-.12, 0), (0, -.24), (.12, 0)], .12, "fur2", .03, (0, -.2, -.01)); m.prism([(-.045, .1), (.045, .1), (0, -.06)], .05, "fur3", .015, (0, .17, .15), (-22, 0, 0)); m.tube(spline([(-.07, -.17, .29), (0, -.15, .325), (.07, -.17, .29)], 9), .009, "black", 6)

@relic("t46")
def _(m):
    m.ball((0, -.06, 0), (.25, .155, .17), "crab", 24); m.ball((0, -.11, .04), (.2, .09, .15), "crab2", 18); [m.ball((x, y, z), r, "crab2", 9) for x, y, z, r in ((-.1, .03, .1, .03), (.08, .05, .09, .025), (.0, .07, .06, .022))]
    for s in (-1, 1):
        m.tube([(.07 * s, .06, .07), (.085 * s, .17, .09)], .016, "crab", 7); m.ball((.087 * s, .2, .09), .045, "white", 12); m.ball((.087 * s, .2, .128), .021, "black", 9)
        for i in range(3): m.tube(spline([(.2 * s, -.08 - .03 * i, .02), ((.36 - .04 * i) * s, -.07 - .07 * i, .05), ((.42 - .07 * i) * s, -.22 - .06 * i, .07)], 10), [.03, .025, .006], "crab", 8)
        m.tube(spline([(.2 * s, .0, .05), (.33 * s, .03, .08), (.35 * s, .15, .09)], 9), [.04, .036, .045], "crab", 9); K = M(); K.prism([(-.06, -.02), (.05, -.03), (.115, .08), (.1, .2), (.05, .23), (.06, .12), (.0, .06)], .1, "crab", .03, smooth=50); K.prism([(-.05, 0), (.0, .07), (-.02, .13), (.0, .21), (-.075, .16), (-.095, .07)], .085, "crab", .025, smooth=50); m.put(K, (.34 * s, .16, .1), (0, 0, 14 if s < 0 else -14), mirror=s > 0)
    m.tube(spline([(-.05, -.09, .19), (0, -.105, .2), (.05, -.09, .19)], 7), .008, "black", 5)

@relic("t47")
def _(m):
    def wave(u, v):
        a = -.6 + 5.0 * u; r = .33 * (1 - .72 * max(0, u - .35) / .65); return (.05 - r * C(a) * .95 - .12 * (1 - u), -.02 + r * S(a), (v - .5) * .5)
    m.sheet(wave, 30, 9, .06, "gem_water"); crest = [wave(u, 0) for u in np.linspace(.62, 1, 5)]; rng = np.random.default_rng(1)
    for i in range(26): u = rng.uniform(.62, 1); v = rng.uniform(0, 1); p = wave(u, v); m.ball((p[0], p[1] + .015, p[2]), rng.uniform(.028, .055), "foam", 9)
    m.lathe([(0, -.4), (.34, -.4), (.43, -.36), (.43, -.31), (.36, -.27), (0, -.27)], "gem_water", 44, k=(1, 1, .66)); [m.ball((x, -.25, .24 - .02 * (i % 2)), .045 + .012 * (i % 3), "foam", 9) for i, x in enumerate(np.linspace(-.38, .38, 9))]; [m.ball((x, y, .1), r, "foam", 8) for x, y, r in ((.27, .33, .03), (.36, .22, .022), (.16, .4, .018))]

@relic("t48")
def _(m):
    def peak(R, h, at, seed, snow=.62):
        rng = np.random.default_rng(seed); n = 9; J = rng.uniform(.82, 1.15, (6, n)); L = []
        ts = [0, .25, .5, snow, .82, 1]
        for q, t in enumerate(ts): L.append([(R * (1 - t) ** .9 * J[q, i] * C(-TAU * i / n) + .001 * C(-TAU * i / n), h * t + (.03 * (-1) ** i if q == 3 else 0), R * (1 - t) ** .9 * J[q, i] * S(-TAU * i / n)) for i in range(n)])
        o = M(); o.loft(L[:4], "stone", (True, False), smooth=1); o.loft([[(x * 1.03, y, z * 1.03) for x, y, z in r] for r in L[3:]], "snow", (False, True), smooth=1); m.put(o, at)
    peak(.33, .72, (-.04, -.36, 0), 2); peak(.22, .46, (.23, -.37, .08), 5); peak(.19, .36, (-.27, -.37, .1), 8, .7); m.lathe([(0, -.44), (.36, -.43), (.43, -.38), (.4, -.35), (0, -.34)], "moss", 28, k=(1, 1, .7))
    for x, z, h in ((.05, .26, .14), (.13, .29, .11), (-.12, .28, .12), (-.33, .22, .1), (.34, .22, .1)): m.lathe([(.05, -.36), (.0, -.36 + h)], "leaf2", 7, 1, at=(x, 0, z))

# ================================================================== 49 to 58: the arcane study
@relic("t49")
def _(m):
    m.sheet(lambda u, v: ((v - .5) * .52, .3 - .6 * u, .03 * S(u * 6.3) + .02), 20, 6, .014, "parch")
    for y, s in ((.32, 1), (-.32, -1)): o = M(); o.lathe([(.0, -.27), (.062, -.27), (.066, -.25), (.066, .25), (.062, .27), (0, .27)], "parch", 22); o.lathe([(.0, -.36), (.03, -.35), (.045, -.31), (.028, -.27), (.028, .27), (.045, .31), (.03, .35), (0, .36)], "darkwood", 16); [o.lathe([(.04, e - .012), (.05, e), (.04, e + .012)], "gold", 16) for e in (-.29, .29)]; m.put(o, (0, y, .04), (0, 0, 90))
    for i, w in enumerate((.36, .3, .38, .24)): m.box((-.03 if i % 2 else 0, .17 - .085 * i, .035 + .03 * S((.3 - .17 + .085 * i) / .6 * 6.3)), (w, .018, .012), "ink", .003)
    m.lathe([(0, 0), (.075, 0), (.08, .015), (.06, .03), (0, .03)], "enamel_red", 18, r=(90, 0, 0), at=(.13, -.19, .03)); m.prism(star(5, .035, .016), .015, "gold", .003, (.13, -.19, .065))

@relic("t50")
def _(m):
    m.ball((0, .1, 0), .27, "gem_eye", 40); m.torus(.285, .02, "gold", 48, 8, at=(0, .1, 0), ro=(90, 0, 20)); m.lathe([(0, -.44), (.24, -.44), (.25, -.41), (.14, -.36), (.06, -.27), (.1, -.19), (.13, -.17), (0, -.17)], "silver", 36)
    for i in range(3): a = TAU * i / 3 + PI / 2; m.tube(spline([(.1 * C(a), -.22, .1 * S(a)), (.27 * C(a), -.16, .27 * S(a)), (.29 * C(a), -.02, .29 * S(a)), (.24 * C(a), .04, .24 * S(a))], 12), [.028, .024, .01], "silver", 8)
    sparkle(m, .1, "glow_white", (-.09, .19, .23))

@relic("t51")
def _(m):
    w = M(); w.tube([(.055 * C(t * 13) * (1 - .3 * t), -.52 + .72 * t, .055 * S(t * 13) * (1 - .3 * t)) for t in np.linspace(0, 1, 60)], .025, "darkwood", 8); w.tube([(-.055 * C(t * 13) * (1 - .3 * t), -.52 + .72 * t, -.055 * S(t * 13) * (1 - .3 * t)) for t in np.linspace(0, 1, 60)], .022, "gold", 8); w.lathe([(.05, .17), (.09, .2), (.07, .24), (.04, .25)], "gold", 20); w.shard("gem_pink", (0, .4, 0), tall=.36, w=.11)
    for i in range(4): a = TAU * i / 4; w.tube(spline([(.05 * C(a), .22, .05 * S(a)), (.14 * C(a), .3, .14 * S(a)), (.1 * C(a), .43, .1 * S(a))], 9), [.02, .016, .004], "gold", 7)
    m.put(w, r=(0, 0, 32)); [m.shard("gem_pink", p, (0, 0, a), tall=.12, w=.035) for p, a in (((.12, .3, .05), 20), ((-.36, .12, .05), -30), ((-.02, .06, .12), 50))]

@relic("t52")
def _(m):
    for R, mt, z in ((.4, "enamel_blue", 0), (.29, "white", .035), (.2, "enamel_teal", .055), (.1, "black", .072)): m.lathe([(0, -.045), (R, -.045), (R + .012, 0), (R * .96, .035), (0, .045)], mt, 48, r=(90, 0, 0), at=(0, 0, z))
    m.torus(.41, .025, "gold", 52, 8); m.torus(.05, .014, "gold", 18, 6, at=(0, .46, 0)); m.ball((-.05, .06, .12), .025, "glow_white", 9)

@relic("t53")
def _(m):
    n = 26; big = [(.38 * C(a), .38 * S(a)) for a in np.linspace(PI / 2, 3 * PI / 2, n)]; low = [(.19 * C(a), -.19 + .19 * S(a)) for a in np.linspace(-PI / 2, PI / 2, n)][1:]; up = [(.19 * C(a), .19 + .19 * S(a)) for a in np.linspace(3 * PI / 2, PI / 2, n)][1:-1]; p = big + low + up
    m.prism(p, .1, "onyx", .018); m.prism([(-x, -y) for x, y in p], .1, "white", .018); [m.lathe([(0, 0), (.06, 0), (.055, .02), (0, .025)], c, 22, r=(90, 0, 0), at=(0, y, .05)) for y, c in ((.19, "glow_white"), (-.19, "glow_violet"))]; m.torus(.405, .035, "gold", 56, 10)
    for i in range(8): a = TAU * i / 8; m.ball((.405 * C(a), .405 * S(a), .032), .026, "gem_green", 9)

@relic("t54")
def _(m):
    m.lathe([(0, -.42), (.3, -.42), (.34, -.37), (.36, -.32), (.34, -.32), (.29, -.38), (.12, -.38), (.12, -.34), (0, -.34)], "brass", 40); m.torus(.075, .02, "brass", 22, 8, at=(.4, -.35, 0)); m.lathe([(0, -.35), (.105, -.35), (.11, -.3), (.105, .08), (.115, .1), (.09, .115), (0, .1)], "wax", 26)
    for a, L in ((.6, .22), (1.6, .14), (2.6, .26), (-.6, .1)): x, z = .108 * C(a), .108 * S(a); m.tube([(x, .1, z), (x * 1.06, .1 - L, z * 1.06)], [.018, .024], "wax", 8); m.ball((x * 1.06, .1 - L, z * 1.06), .026, "wax", 9)
    m.tube([(0, .1, 0), (.005, .17, 0)], .009, "black", 6); flame(m, .3, .085, "glow_orange", (0, .13, 0), .02); flame(m, .19, .05, "glow_yellow", (0, .14, .045)); flame(m, .1, .028, "glow_white", (0, .15, .07))

@relic("t55")
def _(m):
    for x, y in ((0, .21), (.21, 0), (0, -.21), (-.21, 0)): g = M(); g.gem(4, [(0, -.1, 0), (.19, 0, 0), (.12, .07, 0)], "gem_cyan", r=(90, 0, 0)); m.put(g, (x, y, 0))
    m.gem(4, [(0, -.1, 0), (.1, 0, 0), (.06, .08, 0)], "gem_violet", at=(0, 0, .06), r=(90, 0, 0)); q = [(.43, 0), (0, .43), (-.43, 0), (0, -.43)]; m.ring([(x * 1.03, y * 1.03) for x, y in q], [(x * .93, y * .93) for x, y in q], .09, "silver", .015); [m.box((0, 0, 0), (.6, .024, .07), "silver", .006, (0, 0, a)) for a in (45, -45)]; [m.ball((x * 1.0, y * 1.0, .03), .04, "gold", 12) for x, y in q]

@relic("t56")
def _(m):
    m.lathe([(.15, -.44), (.19, -.42), (.17, -.2), (.13, -.1), (.13, -.08)], "steel", 28, k=(1, 1, .75)); [m.lathe([(r, y), (r + .02, y + .02), (r, y + .04)], "gold", 28, k=(1, 1, .75)) for r, y in ((.175, -.43), (.13, -.12))]; m.box((0, .04, 0), (.27, .27, .13), "steel", .045); m.prism(circle(6, .085), .03, "gold", .01, (0, .03, .07)); m.ball((0, .03, .09), .052, "gem_orange", 14)
    for i, (x, h, a) in enumerate(((-.1, .2, 7), (-.034, .24, 2), (.034, .235, -2), (.1, .19, -7))):
        F = M(); [F.box((0, y, 0), (.06, h / 3.1, .075), "steel", .015) for y in np.linspace(h / 6, h * 5 / 6, 3)]; F.ball((0, h, 0), (.03, .03, .035), "steel", 10); m.put(F, (x, .16, 0), (0, 0, a))
    T = M(); [T.box((0, y, 0), (.07, .1, .08), "steel", .018) for y in (.05, .15)]; T.ball((0, .2, 0), .035, "steel", 10); m.put(T, (.13, -.04, .02), (0, 0, -42)); [m.ball((x, .165, .06), .018, "gold", 8) for x in (-.1, -.034, .034, .1)]

@relic("t57")
def _(m):
    w = M(); w.box((0, 0, -.075), (.56, .72, .03), "leather2", .012); w.box((0, 0, .075), (.56, .72, .03), "leather2", .012); w.box((.012, 0, 0), (.51, .66, .12), "parch", .01); w.lathe([(.09, -.36), (.09, .36)], "leather2", 20, at=(-.275, 0, 0), k=(.5, 1, 1)); [w.box((-.29, y, 0), (.06, .035, .19), "gold", .01) for y in (-.22, 0, .22)]
    for x, y, a in ((.21, .29, 0), (.21, -.29, -90), (-.19, .29, 90), (-.19, -.29, 180)): w.prism([(-.08, .07), (.07, .07), (.07, -.08), (.03, -.02), (-.02, .03)], .02, "gold", .005, (x, y, .09), (0, 0, a))
    w.torus(.13, .013, "gold", 32, 7, at=(.02, 0, .092)); w.prism(star(6, .11, .05), .02, "gold", .005, (.02, 0, .095)); w.ball((.02, 0, .11), .042, "gem_violet", 14); w.box((.28, 0, 0), (.03, .08, .2), "gold", .01); m.put(w, r=(6, 24, -7))

@relic("t58")
def _(m):
    for y in (-.4, .4): m.lathe([(0, y - .035), (.24, y - .035), (.26, y), (.24, y + .035), (0, y + .035)], "gold", 36)
    m.lathe([(.18, -.36), (.19, -.28), (.15, -.13), (.03, 0), (.15, .13), (.19, .28), (.18, .36)], "glass", 34); m.lathe([(0, -.355), (.17, -.355), (.172, -.28), (.1, -.2), (0, -.14)], "sand", 28); m.lathe([(.02, .02), (.13, .13), (.155, .2), (0, .21)], "sand", 26); m.tube([(0, .03, 0), (0, -.2, 0)], .01, "sand", 6)
    for i in range(3): a = TAU * i / 3 + PI / 6; m.lathe([(.018, -.37), (.03, -.2), (.018, -.02), (.028, 0), (.018, .02), (.03, .2), (.018, .37)], "darkwood", 12, at=(.215 * C(a), 0, .215 * S(a)))
    m.ball((0, .45, 0), .035, "gem_red", 10)

# ================================================================== 59 to 68: the observatory
def fat_star(m, n, R, r, mat, z=.15, k=1.0, at=(0, 0, 0), ro=0):
    p = spline(star(n, R, r) + [star(n, R, r)[0]], n * 8 + 1)[:-1]; p = [(float(x), float(y)) for x, y in p]; o = M(); m_ = len(p); L = [(1, 0), (.86, z * .62), (.62, z * .9), (.3, z), (0.01, z * 1.02)]
    for s in (1, -1): o.loft([[(x * q, y * q, s * h) for x, y in (p if s > 0 else p[::-1])] for q, h in L], mat, (False, True), smooth=70)
    m.put(o, at, (0, 0, ro), k)

@relic("t59")
def _(m): fat_star(m, 5, .43, .24, "gold", .14); [m.ball((s * .085, .03, .125), (.026, .04, .02), "black", 10) for s in (-1, 1)]; [m.ball((s * .078, .045, .143), .009, "glow_white", 6) for s in (-1, 1)]; m.tube(spline([(-.07, -.055, .13), (0, -.09, .135), (.07, -.055, .13)], 9), .011, "black", 6); [m.ball((s * .15, -.03, .1), (.035, .025, .02), "enamel_pink", 9) for s in (-1, 1)]

@relic("t60")
def _(m):
    fat_star(m, 5, .29, .15, "glow_gold", .12)
    for i in range(10): a = PI / 2 + TAU * (i + .5) / 10; L = .43 if i % 2 else .37; m.prism([(-.028, .24), (.028, .24), (0, L)], .035, "gold", .008, r=(0, 0, math.degrees(a) - 90))
    m.torus(.235, .015, "gold", 48, 8, at=(0, 0, -.03))

@relic("t61")
def _(m):
    m.lathe([(0, -.4), (.17, -.39), (.25, -.27), (.24, -.1), (.13, .02), (.1, .1), (.14, .14), (.14, .17), (.1, .17)], "glass", 36); m.lathe([(0, -.385), (.15, -.375), (.23, -.27), (.225, -.14), (0, -.1)], "liq_gold", 32); m.lathe([(.12, .03), (.125, .07), (.105, .09)], "leather", 26); rng = np.random.default_rng(6)
    for i in range(16): t = rng.uniform(0, 1); a = rng.uniform(0, TAU); R = .05 + .3 * t; m.put(sparkle(M(), rng.uniform(.03, .075), ["glow_gold", "glow_white", "glow_pink"][i % 3]), (R * C(a), .17 + .27 * t, R * S(a) * .5))
    [m.put(sparkle(M(), .05, "glow_white"), p) for p in ((.06, -.2, .2), (-.1, -.27, .19), (0, -.31, .21))]

@relic("t62")
def _(m):
    fat_star(m, 5, .24, .13, "gold", .1, at=(-.17, -.17, .05), ro=-12)
    for i, (c, o) in enumerate((("enamel_red", -.13), ("enamel_yellow", -.045), ("enamel_teal", .045), ("enamel_purple", .13))): d = np.array([.707, .707, 0]); n = np.array([-.707, .707, 0]); s = np.array([-.13, -.13, 0]); L = .68 - abs(o) * 1.6; m.tube(spline([s + n * o * .8, s + d * L * .5 + n * (o * 1.05 + .03), s + d * L + n * o * .9], 16), [.045, .04, .006], c, 9, (.7, 1))
    sparkle(m, .07, "glow_white", (.12, -.28, .05)); sparkle(m, .06, "glow_white", (-.3, .15, .05))

@relic("t63")
def _(m):
    m.rock(.2, "stone2", 21, (-.17, -.17, .03), n=3); [m.rock(.06, "glow_orange", i, (-.17 + x, -.17 + y, .03 + z), n=1) for i, (x, y, z) in enumerate(((-.08, .05, .15), (.07, -.09, .14), (-.13, -.1, .08), (.03, .11, .13)))]
    d = np.array([.707, .707, 0]); n = np.array([-.707, .707, 0]); s = np.array([-.12, -.12, 0])
    for o, L, r, c, z in ((0, .74, .13, "glow_orange", -.05), (.11, .56, .07, "glow_orange", -.02), (-.11, .54, .07, "glow_orange", -.02), (.04, .6, .06, "glow_yellow", .06), (-.05, .5, .05, "glow_yellow", .06), (0, .42, .04, "glow_white", .1)): m.tube(spline([s + n * o * .6 + [0, 0, z], s + d * L * .5 + n * o + [0, 0, z], s + d * L + n * o * 1.2 + [0, 0, z * .5]], 14), [r, r * .8, .006], c, 9)

@relic("t64")
def _(m):
    m.ball((0, 0, 0), (.25, .25, .13), "gold", 40)
    for i in range(16):
        a = 360 * i / 16
        if i % 2: m.tube(spline([(0, .25, 0), (.035, .32, 0), (-.03, .38, 0), (0, .44, 0)], 10) @ np.array([[C(math.radians(a)), S(math.radians(a)), 0], [-S(math.radians(a)), C(math.radians(a)), 0], [0, 0, 1]]), [.035, .03, .004], "glow_orange", 8)
        else: m.prism([(-.05, .235), (.05, .235), (0, .42)], .05, "gold", .012, r=(0, 0, a))
    m.torus(.255, .02, "gold", 44, 8, at=(0, 0, .02))
    for s in (-1, 1): m.tube(spline([(.05 * s, .045, .125), (.09 * s, .065, .12), (.135 * s, .045, .105)], 7), .012, "bronze", 6); m.ball((.09 * s, .045, .112), (.032, .014, .02), "bronze", 9); m.ball((.13 * s, -.04, .1), (.035, .028, .02), "copper", 9)
    m.prism([(-.02, .04), (.02, .04), (.03, -.045), (-.03, -.045)], .05, "gold", .012, (0, 0, .125)); m.tube(spline([(-.075, -.085, .115), (0, -.12, .12), (.075, -.085, .115)], 9), .013, "bronze", 6)

@relic("t65")
def _(m):
    m.prism(crescent(.42, .345, .19), .14, "silver", .05, r=(0, 0, 0), smooth=60); m.prism([(0, .05), (.09, -.005), (.03, -.04)], .1, "silver", .03, (-.1, .0, .02), smooth=60); m.tube(spline([(-.21, .1, .075), (-.17, .085, .08), (-.13, .1, .075)], 7), .012, "ink", 6); m.tube(spline([(-.14, -.12, .075), (-.1, -.14, .078), (-.07, -.13, .07)], 7), .011, "ink", 6)
    m.tube([(.12, .38, 0), (.14, .2, 0)], .006, "gold", 5); fat_star(m, 5, .1, .05, "gold", .045, at=(.14, .12, .02)); m.tube([(.24, .33, 0), (.29, .02, 0)], .006, "gold", 5); fat_star(m, 5, .07, .035, "gold", .035, at=(.29, -.05, .02)); [m.ball((x, y, .07), .02, "gem_blue", 8) for x, y in ((-.27, .22), (-.32, .0), (-.27, -.22))]

@relic("t66")
def _(m):
    m.ball((0, 0, 0), .25, "planet", 40); o = M(); o.lathe([(.31, -.008), (.31, .008), (.36, .008), (.36, -.008), (.31, -.008)], "gold", 64); o.lathe([(.38, -.006), (.38, .006), (.46, .006), (.46, -.006), (.38, -.006)], "ringice", 64); m.put(o, r=(22, 0, -20)); m.ball((.33, .29, .05), .05, "moon", 14); m.ball((-.35, -.28, .08), .03, "copper", 10)

@relic("t67")
def _(m):
    m.lathe([(.0, -.44), (.18, -.44), (.19, -.41), (.1, -.38), (.06, -.33), (0, -.33)], "darkwood", 30); rng = np.random.default_rng(9)
    m.ball((0, .04, 0), .37, "bubble", 40)
    for i in range(34):
        a, b, r = rng.uniform(0, TAU), rng.uniform(-1, 1), rng.uniform(.03, .22); p = (r * C(a) * 1.05, .04 + r * b * .8 + .05 * S(a * 2), r * S(a) * .8); m.ball(p, rng.uniform(.045, .095) * (1.15 - r * 2), ["nebula1", "nebula2", "nebula3"][i % 3], 11)
    [m.ball((.28 * rng.uniform(-1, 1), .04 + .25 * rng.uniform(-1, 1), .2), .012, "glow_white", 6) for _ in range(9)]; m.torus(.2, .02, "gold", 32, 8, at=(0, -.29, 0), ro=(90, 0, 0))

@relic("t68")
def _(m):
    m.ball((0, -.1, 0), (.27, .27, .12), "glow_gold", 36)
    for i in range(9): a = 90 - 80 + 20 * i; L = .52 if i % 2 == 0 else .44; m.prism([(-.03, .3), (.03, .3), (.012, L), (-.012, L)], .04, "gold", .01, (0, -.1, 0), (0, 0, a - 90))
    [m.ball((x, y, z), r, "cloud", 18) for x, y, z, r in ((-.3, -.22, .1, .12), (-.17, -.18, .13, .13), (0, -.23, .16, .13), (.17, -.19, .13, .13), (.31, -.23, .1, .11), (-.09, -.29, .17, .1), (.1, -.3, .17, .1), (.41, -.27, .06, .07), (-.41, -.27, .06, .07))]; m.torus(.3, .018, "gold", 36, 8, at=(0, -.1, -.02), start=0, sweep=PI)

# ================================================================== things that aren't tiers
@relic("wild")
def _(m):
    m.gem(8, [(0, -.42, 0), (.3, -.05, 0), (.3, .06, 1), (.0, .42, 1)], "prism"); m.torus(.4, .018, "gold", 56, 8, ro=(74, 0, 18)); m.torus(.4, .018, "gold", 56, 8, ro=(74, 0, -18)); [sparkle(m, .07, "glow_white", p) for p in ((.3, .3, .05), (-.31, .24, .05), (.27, -.31, .05))]

@relic("i_energy")
def _(m): p = [(.02, .46), (.26, .46), (.08, .1), (.28, .1), (-.16, -.48), (-.03, -.06), (-.24, -.06)]; m.prism(p, .16, "glow_yellow", .035); m.ring(inset(p, -.035), inset(p, .0), .12, "gold", .014)

@relic("i_gem")
def _(m): m.gem(8, [(0, -.42, 0), (.4, .1, 0), (.4, .14, 0), (.24, .32, 1), (.2, .33, 1)], "gem_blue", r=(16, 11, 0))

@relic("i_coin")
def _(m): ALL["t26"](m)

@relic("i_level")
def _(m): m.prism(circle(6, .42, PI / 6), .12, "enamel_purple", .03); m.ring(circle(6, .45, PI / 6), circle(6, .37, PI / 6), .17, "gold", .025); m.prism(circle(6, .31, PI / 6), .05, "gem_violet", .02, (0, 0, .06))

@relic("i_summon")
def _(m):
    m.torus(.36, .035, "gold", 48, 10, at=(0, -.2, 0), ro=(72, 0, 0)); m.lathe([(0, 0), (.33, 0), (.33, .01)], "void", 40, at=(0, -.21, 0), r=(18, 0, 0)); m.lathe([(.3, 0), (.2, .5), (0, .5)], "beam", 32, at=(0, -.2, 0)); [m.shard("gem_violet", p, (0, 0, a), tall=t, w=.09) for p, a, t in (((0, .12, .05), 0, .36), ((-.2, .02, .05), 14, .26), ((.2, .04, .05), -14, .26))]

@relic("i_dup")
def _(m): m.brilliant("gem_blue", (-.12, .12, -.08), k=.29); m.brilliant("gem_cyan", (.13, -.12, .06), k=.29); m.box((.3, .31, .02), (.2, .055, .05), "gold", .012); m.box((.3, .31, .02), (.055, .2, .05), "gold", .012)

@relic("i_clear")
def _(m):
    w = M(); w.tube([(0, .0, 0), (0, .56, 0)], .026, "wood", 10); w.lathe([(.06, -.04), (.075, 0), (.05, .06)], "gold", 16); [w.tube(spline([(.05 * x, -.02, .03 * z), (.11 * x, -.14, .05 * z), (.17 * x, -.36, .07 * z)], 7), [.03, .034, .016], "straw", 6) for x, z in ((-1, 0), (-.6, 1), (-.2, 1), (.2, 1), (.6, 1), (1, 0), (0, -1))]; m.put(w, (.05, -.04, 0), (0, 0, -36)); [sparkle(m, r, "glow_white", p) for p, r in (((-.3, .12, .05), .1), ((.1, -.36, .05), .07), ((-.12, .34, .05), .07))]

@relic("i_shuffle")
def _(m):
    for k in (0, 180): o = M(); a = np.linspace(.35, 2.75, 20); o.tube([(.3 * C(t), .3 * S(t), 0) for t in a], .05, "enamel_teal" if k else "gold", 10); o.prism([(-.13, 0), (.13, 0), (0, .19)], .1, "enamel_teal" if k else "gold", .02, (.3 * C(2.75), .3 * S(2.75), 0), (0, 0, math.degrees(2.75) + 0)); m.put(o, r=(0, 0, k))

@relic("i_power")
def _(m): m.brilliant("gem_red", (-.24, 0, 0), k=.21); m.brilliant("gem_red", (.24, 0, 0), k=.21); ALL["i_energy"](q := M()); m.put(q, (0, 0, .1), k=.92)

@relic("i_bomb")
def _(m):
    m.ball((0, -.07, 0), .32, "iron", 36); m.torus(.325, .026, "gold", 44, 8, at=(0, -.07, 0), ro=(90, 0, 0)); m.lathe([(.11, .2), (.115, .29), (.08, .3)], "gold", 22); m.tube(spline([(0, .27, 0), (.04, .37, 0), (.15, .4, 0), (.2, .36, 0)], 12), .02, "cork", 7); sparkle(m, .13, "glow_orange", (.22, .35, .03), core="glow_white")
    for a, b in (((-.1, -.17), (0, .06)), ((0, .06), (.1, -.17)), ((-.06, -.07), (.06, -.07))): m.tube([(a[0], a[1], .305), (b[0], b[1], .305)], .02, "glow_red", 6)

@relic("i_up")
def _(m): m.shard("gem_gold", (0, -.02, 0), tall=.88, w=.2, n=6); [m.prism([(-.2, 0), (0, .17), (.2, 0), (.2, -.09), (0, .08), (-.2, -.09)], .06, "glow_white", .01, (0, y, .2), k=.72) for y in (-.12, .05)]

@relic("i_chest")
def _(m):
    m.box((0, -.15, 0), (.7, .34, .42), "wood", .03); o = M(); o.loft([[(x, .21 * S(a), -.21 * C(a)) for a in np.linspace(0, PI, 14)] for x in (.35, -.35)], "wood", smooth=50); m.put(o, (0, .02, 0)); [m.box((x, -.15, 0), (.075, .36, .45), "gold", .012) for x in (-.24, .24)]
    for x in (-.24, .24): o = M(); o.loft([[(x + d, .225 * S(a), -.225 * C(a)) for a in np.linspace(0, PI, 14)] for d in (.037, -.037)], "gold", smooth=50); m.put(o, (0, .02, 0))
    m.box((0, .02, .0), (.74, .04, .46), "gold", .01); m.prism([(-.07, -.09), (.07, -.09), (.09, .05), (0, .09), (-.09, .05)], .05, "gold", .012, (0, -.02, .23)); m.ball((0, 0, .265), .03, "gem_red", 10)

@relic("i_calendar")
def _(m): m.box((0, -.04, 0), (.68, .66, .08), "parch", .03); m.box((0, .24, .01), (.7, .18, .1), "enamel_red", .03); [m.torus(.055, .018, "gold", 20, 7, at=(x, .34, 0), ro=(0, 90, 0)) for x in (-.18, .18)]; fat_star(m, 5, .18, .09, "gold", .06, at=(0, -.12, .05))

@relic("i_quest")
def _(m): ALL["t49"](m)

@relic("i_book")
def _(m): ALL["t57"](m)

@relic("i_cog")
def _(m): ALL["t33"](m)

@relic("i_trophy")
def _(m):
    m.lathe([(0, -.44), (.2, -.44), (.2, -.36), (.09, -.31), (.05, -.2), (.06, -.13), (.2, -.03), (.27, .15), (.29, .38), (.26, .38), (.22, .15), (0, .0)], "gold", 40); m.lathe([(.21, -.44), (.22, -.4), (.21, -.36)], "darkwood", 36)
    for s in (-1, 1): m.tube(spline([(.27 * s, .3, 0), (.42 * s, .3, 0), (.4 * s, .1, 0), (.2 * s, .0, 0)], 14), .026, "gold", 8)
    fat_star(m, 5, .12, .06, "gem_blue", .05, at=(0, .14, .24))

@relic("i_hint")
def _(m): m.ring(circle(40, .26), circle(40, .2), .07, "gold", .02, (-.09, .1, 0)); m.lathe([(0, -.01), (.2, -.01), (.2, .01), (0, .02)], "glass", 32, r=(90, 0, 0), at=(-.09, .1, 0)); m.tube([(.08, -.08, 0), (.35, -.36, 0)], [.03, .05], "darkwood", 10); sparkle(m, .14, "glow_gold", (-.09, .1, .04))

@relic("i_wheel")
def _(m):
    for i, c in enumerate(["enamel_purple", "enamel_teal", "enamel_red", "enamel_blue", "enamel_green", "enamel_orange"]): m.prism([(0, 0)] + [(.36 * C(a), .36 * S(a)) for a in np.linspace(TAU * i / 6, TAU * (i + 1) / 6, 9)], .07, c, .006)
    m.torus(.39, .045, "gold", 52, 10); m.ball((0, 0, .05), .08, "gold", 18); m.prism([(-.07, .5), (.07, .5), (0, .32)], .09, "glow_red", .015)

@relic("i_heart")
def _(m):
    p = [(.42 * (16 * S(t) ** 3) / 17, .4 * (13 * C(t) - 5 * C(2 * t) - 2 * C(3 * t) - C(4 * t)) / 17 + .03) for t in np.linspace(0, TAU, 44, endpoint=False)]; m.prism(p[::-1], .14, "gem_red", .06, dome=.05, smooth=60)

@relic("i_clock")
def _(m): ALL["t58"](m)

@relic("i_max")
def _(m): ALL["i_energy"](q := M()); m.put(q, (-.1, 0, 0), k=.9); m.box((.27, .22, .02), (.26, .07, .07), "glow_white", .015); m.box((.27, .22, .02), (.07, .26, .07), "glow_white", .015)

@relic("i_auto")
def _(m): m.lathe([(.12, -.42), (.15, -.4), (.13, -.18), (.12, -.14)], "enamel_purple", 26, k=(1, 1, .8)); m.box((0, -.03, 0), (.27, .27, .13), "white", .06); [m.tube([(x, .05, 0), (x * 1.15, .05 + h, 0)], [.036, .034], "white", 12) for x, h in ((-.095, .07), (-.032, .33), (.032, .09), (.095, .06))]; [m.ball((x * 1.15, .05 + h, 0), .036, "white", 12) for x, h in ((-.095, .07), (-.032, .33), (.032, .09), (.095, .06))]; m.tube([(.11, -.08, .02), (.22, .05, .03)], [.05, .036], "white", 12); m.ball((.22, .05, .03), .036, "white", 12); sparkle(m, .15, "glow_gold", (-.04, .42, .05))


# ================================================================== the table itself, in its real size (one cell is 1 wide)
RAW = {"board", "tile"}


def rrect(w, h, r, n=7):
    p = []
    for cx, cy, a in ((w - r, h - r, 0), (-w + r, h - r, 90), (-w + r, -h + r, 180), (w - r, -h + r, 270)): p += [(cx + r * C(math.radians(a + 90 * i / (n - 1))), cy + r * S(math.radians(a + 90 * i / (n - 1)))) for i in range(n)]
    return p


@relic("tile")
def _(m): m.prism(rrect(.468, .468, .1, 5), .16, "slate", .035, r=(-90, 0, 0), at=(0, -.08, 0), smooth=60)

@relic("board")
def _(m):
    o = M(); o.prism(rrect(3.32, 3.32, .36), .34, "slab", .05, smooth=50); o.ring(rrect(3.42, 3.42, .44), rrect(3.1, 3.1, .2), .3, "frame", .05, at=(0, 0, .09), smooth=50)
    o.ring(rrect(3.15, 3.15, .24), rrect(3.07, 3.07, .18), .1, "rim", .02, at=(0, 0, .235), smooth=50); o.ring(rrect(3.45, 3.45, .47), rrect(3.37, 3.37, .41), .12, "rim", .03, at=(0, 0, .2), smooth=50)
    for x in (-1, 1):
        for y in (-1, 1): c = (3.27 * x, 3.27 * y, .27); o.lathe([(.0, -.05), (.21, -.05), (.225, .0), (.19, .05), (.14, .06), (.12, .03), (0, .03)], "rim", 32, r=(90, 0, 0), at=c); o.brilliant("gem_violet" if x * y > 0 else "gem_cyan", (c[0], c[1], c[2] + .03), k=.125)
    for i in range(-2, 3):
        for x, y, a in ((i * 1.08, 3.26, 0), (i * 1.08, -3.26, 0), (3.26, i * 1.08, 90), (-3.26, i * 1.08, 90)): o.prism([(-.1, 0), (0, .045), (.1, 0), (0, -.045)], .04, "rim", .012, (x, y, .245), (0, 0, a))
    m.put(o, r=(-90, 0, 0), at=(0, -.25, 0))


def build(n):
    m = M(); ALL[n](m); return n, (m if n in RAW else m.fit(.86)).save(os.path.join(OUT, n + ".glb"))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); want = [w for w in ALL if not sys.argv[1:] or w in sys.argv[1:]]
    with ProcessPoolExecutor() as ex:
        T = list(ex.map(build, want))
    print(len(T), "models,", sum(t for _, t in T), "triangles, most:", sorted(T, key=lambda x: -x[1])[:6])
