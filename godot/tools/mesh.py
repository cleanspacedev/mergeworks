"""Small mesh kit used by relics.py: original shapes, written straight to .glb (numpy and scipy only)."""
import json, math, struct
import numpy as np
from scipy.spatial import cKDTree

TAU = math.tau


def rot(x=0, y=0, z=0):
    x, y, z = [math.radians(a) for a in (x, y, z)]
    cx, sx, cy, sy, cz, sz = math.cos(x), math.sin(x), math.cos(y), math.sin(y), math.cos(z), math.sin(z)
    X = np.array([[1, 0, 0], [0, cx, -sx], [0, sx, cx]]); Y = np.array([[cy, 0, sy], [0, 1, 0], [-sy, 0, cy]])
    Z = np.array([[cz, -sz, 0], [sz, cz, 0], [0, 0, 1]])
    return Z @ Y @ X


def circle(n, r=1.0, start=0.0, sweep=TAU, close=True):
    k = n if close and sweep == TAU else n - 1
    return [(r * math.cos(start + sweep * i / k), r * math.sin(start + sweep * i / k)) for i in range(n)]


def star(n, R, r, start=math.pi / 2):
    return [((R if i % 2 == 0 else r) * math.cos(start + math.pi * i / n), (R if i % 2 == 0 else r) * math.sin(start + math.pi * i / n)) for i in range(2 * n)]


def spline(pts, n):
    """Catmull-Rom through the points."""
    P = np.array(pts, float); k = len(P)
    P = np.vstack([2 * P[0] - P[1], P, 2 * P[-1] - P[-2]])
    out = []
    for t in np.linspace(0, k - 1, n):
        i = min(int(t), k - 2); f = t - i; a, b, c, d = P[i:i + 4]
        out.append(.5 * ((2 * b) + (c - a) * f + (2 * a - 5 * b + 4 * c - d) * f * f + (3 * b - a - 3 * c + d) * f ** 3))
    return np.array(out)


def _area(p):
    return .5 * sum(p[i][0] * p[(i + 1) % len(p)][1] - p[(i + 1) % len(p)][0] * p[i][1] for i in range(len(p)))


def ears(p):
    idx = list(range(len(p))); T = []
    def cr(a, b, c): return (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    guard = 0
    while len(idx) > 3 and guard < 9000:
        guard += 1; best = None
        for i in range(len(idx)):
            a, b, c = idx[i - 1], idx[i], idx[(i + 1) % len(idx)]
            A = cr(p[a], p[b], p[c])
            if A <= 1e-12: continue
            if any(cr(p[a], p[b], p[q]) >= 0 and cr(p[b], p[c], p[q]) >= 0 and cr(p[c], p[a], p[q]) >= 0 for q in idx if q not in (a, b, c)): continue
            L = math.dist(p[a], p[c]); s = A / (L * L + 1e-9)
            if best is None or s > best[0]: best = (s, i, (a, b, c))
        if best is None: idx.pop(); continue
        T.append(best[2]); idx.pop(best[1])
    if len(idx) == 3: T.append(tuple(idx))
    return T


def inset(p, d):
    n = len(p); out = []
    for i in range(n):
        a, b, c = np.array(p[i - 1], float), np.array(p[i], float), np.array(p[(i + 1) % n], float)
        u, v = b - a, c - b; u /= np.linalg.norm(u) + 1e-12; v /= np.linalg.norm(v) + 1e-12
        nu, nv = np.array([-u[1], u[0]]), np.array([-v[1], v[0]])
        m = nu + nv; m /= max(np.linalg.norm(m), 1e-6)
        out.append(tuple(b + m * d / max(m @ nu, .35)))
    return out


class M:
    def __init__(s): s.parts = []

    def add(s, V, F, mat, smooth=40):
        V = np.asarray(V, float); T = []
        for f in F:
            for i in range(1, len(f) - 1): T.append((f[0], f[i], f[i + 1]))
        if T: s.parts.append((V, np.array(T, int), mat, smooth))
        return s

    def put(s, o, at=(0, 0, 0), r=(0, 0, 0), k=1.0, mirror=False):
        R = rot(*r); K = np.array([k] * 3 if np.isscalar(k) else k, float)
        for V, T, m, sm in o.parts:
            P = V * K
            if mirror: P = P * [-1, 1, 1]
            P = P @ R.T + np.array(at, float)
            s.parts.append((P, T[:, ::-1] if mirror != (np.prod(K) < 0) else T, m, sm))
        return s

    # ---------------------------------------------------------------- shapes
    def loft(s, rings, mat, caps=(True, True), closed=True, smooth=40):
        """Rings of equal length, counter-clockwise when seen from the end they grow towards."""
        n = len(rings[0]); V = [p for r in rings for p in r]; F = []
        for a in range(len(rings) - 1):
            for i in range(n if closed else n - 1):
                j = (i + 1) % n; F.append((a * n + i, a * n + j, (a + 1) * n + j, (a + 1) * n + i))
        if caps[0]: F.append(tuple(range(n))[::-1])
        if caps[1]: F.append(tuple((len(rings) - 1) * n + i for i in range(n)))
        return s.add(V, F, mat, smooth)

    def lathe(s, prof, mat, n=36, smooth=40, at=(0, 0, 0), r=(0, 0, 0), k=1.0):
        o = M(); o.loft([[(max(R, 1e-4) * math.cos(-TAU * i / n), y, max(R, 1e-4) * math.sin(-TAU * i / n)) for i in range(n)] for R, y in prof], mat, smooth=smooth)
        return s.put(o, at, r, k)

    def ball(s, c, r, mat, n=24, ro=(0, 0, 0), smooth=60):
        o = M(); h = n // 2
        o.lathe([(math.sin(math.pi * i / h), -math.cos(math.pi * i / h)) for i in range(h + 1)], mat, n, smooth)
        return s.put(o, c, ro, r)

    def box(s, c, size, mat, bev=.02, ro=(0, 0, 0)):
        x, y, z = [v / 2 for v in size]; b = min(bev, x * .9, y * .9, z * .9)
        def ring(w, h, d):
            c_ = min(b, w * .9, h * .9)
            return [(w - c_, -h, d), (w, -h + c_, d), (w, h - c_, d), (w - c_, h, d), (-w + c_, h, d), (-w, h - c_, d), (-w, -h + c_, d), (-w + c_, -h, d)]
        o = M(); o.loft([ring(x - b, y - b, -z), ring(x, y, -z + b), ring(x, y, z - b), ring(x - b, y - b, z)], mat, smooth=30)
        return s.put(o, c, ro)

    def prism(s, poly, depth, mat, bev=.02, at=(0, 0, 0), r=(0, 0, 0), k=1.0, smooth=35, dome=0.0):
        """Extruded outline facing +Z with a bevel. dome raises the middle of the front."""
        p = list(poly)
        if _area(p) < 0: p = p[::-1]
        n = len(p); h = depth / 2; q = inset(p, bev) if bev else p; V, F = [], []
        layers = [(q, -h), (p, -h + bev), (p, h - bev), (q, h)] if bev else [(p, -h), (p, h)]
        for l, z in layers: V += [(x, y, z) for x, y in l]
        for a in range(len(layers) - 1):
            for i in range(n): j = (i + 1) % n; F.append((a * n + i, a * n + j, (a + 1) * n + j, (a + 1) * n + i))
        T = ears(q); top = (len(layers) - 1) * n
        F += [t[::-1] for t in T]
        if dome:
            c = np.mean(q, 0); V.append((c[0], c[1], h + dome)); F += [(top + i, top + (i + 1) % n, len(V) - 1) for i in range(n)]
        else: F += [tuple(top + i for i in t) for t in T]
        o = M(); o.add(V, F, mat, smooth); return s.put(o, at, r, k)

    def ring(s, outer, inner, depth, mat, bev=.015, at=(0, 0, 0), r=(0, 0, 0), k=1.0, smooth=35):
        """A flat band between two outlines with the same number of points."""
        n = len(outer); h = depth / 2; oi, io = inset(outer, bev), inset(inner, -bev)
        L = [(oi, h), (outer, h - bev), (outer, -h + bev), (oi, -h), (io, -h), (inner, -h + bev), (inner, h - bev), (io, h)]
        V = [(x, y, z) for l, z in L for x, y in l]; F = []; m = len(L)
        for a in range(m):
            b = (a + 1) % m
            for i in range(n): j = (i + 1) % n; F.append((a * n + i, b * n + i, b * n + j, a * n + j))
        o = M(); o.add(V, F, mat, smooth); return s.put(o, at, r, k)

    def tube(s, pts, rad, mat, n=12, flat=(1, 1), up=(0, 0, 1), smooth=50, closed=False, twist=0.0):
        P = np.array(pts, float); k = len(P)
        R = np.array([rad] * k if np.isscalar(rad) else np.interp(np.linspace(0, 1, k), np.linspace(0, 1, len(rad)), rad), float)
        T = (np.roll(P, -1, 0) - np.roll(P, 1, 0)) if closed else np.gradient(P, axis=0)
        T /= np.linalg.norm(T, axis=1)[:, None] + 1e-12; N = np.array(up, float); rings = []
        for i in range(k):
            N = N - T[i] * (N @ T[i])
            if np.linalg.norm(N) < 1e-5: N = np.cross(T[i], [.3, .8, .5])
            N /= np.linalg.norm(N); B = np.cross(T[i], N); w = twist * i / max(k - 1, 1)
            rings.append([P[i] + R[i] * (N * math.cos(TAU * j / n + w) * flat[0] + B * math.sin(TAU * j / n + w) * flat[1]) for j in range(n)])
        if closed: rings.append(rings[0])
        return s.loft(rings, mat, (not closed, not closed), smooth=smooth)

    def torus(s, R, r, mat, n=40, m=12, at=(0, 0, 0), ro=(0, 0, 0), k=1.0, start=0.0, sweep=TAU):
        o = M(); full = abs(sweep - TAU) < 1e-6
        pts = [(R * math.cos(a), R * math.sin(a), 0) for a in np.linspace(start, start + sweep, n + (0 if full else 1), endpoint=not full)]
        o.tube(pts, r, mat, m, closed=full); return s.put(o, at, ro, k)

    def gem(s, n, rings, mat, at=(0, 0, 0), r=(0, 0, 0), k=1.0, spin=0.0):
        """Cut stone: rings of (radius, y, half-step turn) with flat facets."""
        o = M(); L = []
        for R, y, h in rings: L.append([(max(R, 1e-4) * math.cos(-(TAU * (i + .5 * h) / n + spin)), y, max(R, 1e-4) * math.sin(-(TAU * (i + .5 * h) / n + spin))) for i in range(n)])
        for a in range(len(L) - 1):
            ha, hb = rings[a][2], rings[a + 1][2]; V = L[a] + L[a + 1]; F = []
            for i in range(n):
                j = (i + 1) % n
                if ha == hb: F.append((i, j, n + j, n + i))
                elif hb > ha: F += [(i, j, n + i), (n + i, j, n + j)]
                else: F += [(i, n + j, n + i), (i, j, n + j)]
            o.add(V, F, mat, 1)
        o.add(L[0], [tuple(range(n))[::-1]], mat, 1); o.add(L[-1], [tuple(range(n))], mat, 1)
        return s.put(o, at, r, k)

    def brilliant(s, mat, at=(0, 0, 0), r=(0, 0, 0), k=1.0, n=8):
        """Face-up stone (its flat table looks along +Z)."""
        o = M(); o.gem(n, [(0, -.62, 0), (.55, -.22, 0), (1, .0, 1), (1, .06, 1), (.78, .24, 0), (.52, .34, 1)], mat); q = M().put(o, r=(90, 0, 0)); return s.put(q, at, r, k)

    def shard(s, mat, at=(0, 0, 0), r=(0, 0, 0), k=1.0, n=6, tall=1.0, w=.3):
        o = M(); o.gem(n, [(w * .55, -tall * .5, 0), (w, -tall * .3, 0), (w * .92, tall * .22, 0), (w * .1, tall * .5, 0)], mat); return s.put(o, at, r, k)

    def sheet(s, fn, nu, nv, thick, mat, smooth=60):
        """A thin curved panel from fn(u, v)."""
        G = np.array([[fn(u, v) for v in np.linspace(0, 1, nv)] for u in np.linspace(0, 1, nu)], float)
        du, dv = np.gradient(G, axis=0), np.gradient(G, axis=1); N = np.cross(du, dv); N /= np.linalg.norm(N, axis=2)[..., None] + 1e-9
        A, B = (G + N * thick / 2).reshape(-1, 3), (G - N * thick / 2).reshape(-1, 3); o = len(A); F = []
        I = lambda i, j: i * nv + j
        for i in range(nu - 1):
            for j in range(nv - 1):
                a, b, c, d = I(i, j), I(i + 1, j), I(i + 1, j + 1), I(i, j + 1); F += [(a, b, c, d), (o + d, o + c, o + b, o + a)]
        E = [I(i, 0) for i in range(nu)] + [I(nu - 1, j) for j in range(1, nv)] + [I(i, nv - 1) for i in range(nu - 2, -1, -1)] + [I(0, j) for j in range(nv - 2, 0, -1)]
        F += [(E[i], o + E[i], o + E[(i + 1) % len(E)], E[(i + 1) % len(E)]) for i in range(len(E))]
        return s.add(np.vstack([A, B]), F, mat, smooth)

    def rock(s, r, mat, seed=1, at=(0, 0, 0), k=1.0, rough=.22, n=2, smooth=1):
        g = (1 + 5 ** .5) / 2; V = [(-1, g, 0), (1, g, 0), (-1, -g, 0), (1, -g, 0), (0, -1, g), (0, 1, g), (0, -1, -g), (0, 1, -g), (g, 0, -1), (g, 0, 1), (-g, 0, -1), (-g, 0, 1)]
        V = [np.array(v) / np.linalg.norm(v) for v in V]
        F = [(0, 11, 5), (0, 5, 1), (0, 1, 7), (0, 7, 10), (0, 10, 11), (1, 5, 9), (5, 11, 4), (11, 10, 2), (10, 7, 6), (7, 1, 8), (3, 9, 4), (3, 4, 2), (3, 2, 6), (3, 6, 8), (3, 8, 9), (4, 9, 5), (2, 4, 11), (6, 2, 10), (8, 6, 7), (9, 8, 1)]
        for _ in range(n - 1):
            C = {}; G = []
            def mid(a, b):
                q = (min(a, b), max(a, b))
                if q not in C: m = V[a] + V[b]; V.append(m / np.linalg.norm(m)); C[q] = len(V) - 1
                return C[q]
            for a, b, c in F: x, y, z = mid(a, b), mid(b, c), mid(c, a); G += [(a, x, z), (b, y, x), (c, z, y), (x, y, z)]
            F = G
        rng = np.random.default_rng(seed); D = rng.normal(size=(9, 3)); D /= np.linalg.norm(D, axis=1)[:, None]; H = rng.uniform(.72, 1.0, 9)
        P = []
        for v in V:
            m = 1.0
            for d, h in zip(D, H):
                q = v @ d
                if q > .05: m = min(m, h / q)
            P.append(v * m * (1 + rng.uniform(-rough, rough) * .18) * r)
        o = M(); o.add(P, F, mat, smooth); return s.put(o, at, k=k)

    # ---------------------------------------------------------------- output
    def bounds(s):
        A = np.vstack([p[0] for p in s.parts]); return A.min(0), A.max(0)

    def fit(s, size=.86, center=True):
        lo, hi = s.bounds(); k = size / max((hi - lo)[:2]); c = (lo + hi) / 2 if center else np.zeros(3); o = M(); o.put(s, at=-c * k, k=k); return o

    def bake(s):
        """Corner normals split at sharp edges, joined per material, with soft contact shading in the vertex color."""
        by = {}
        for V, T, m, sm in s.parts:
            a, b, c = V[T[:, 0]], V[T[:, 1]], V[T[:, 2]]; N = np.cross(b - a, c - a); L = np.linalg.norm(N, axis=1); ok = L > 1e-10
            T, N, L = T[ok], N[ok] / L[ok][:, None], L[ok]
            if not len(T): continue
            _, key = np.unique(np.round(V, 5), axis=0, return_inverse=True); key = key.ravel(); K = key[T]; cs = math.cos(math.radians(sm)); inc = {}
            for f, tri in enumerate(K):
                for q in tri: inc.setdefault(q, []).append(f)
            P, NN, I, seen = [], [], [], {}
            for f in range(len(T)):
                row = []
                for q in range(3):
                    fs = np.array(inc[K[f, q]]); g = fs[N[fs] @ N[f] >= cs] if sm > 1 else np.array([f]); n = (N[g] * L[g][:, None]).sum(0); n /= np.linalg.norm(n) + 1e-12
                    k = (K[f, q], *np.round(n, 3))
                    if k not in seen: seen[k] = len(P); P.append(V[T[f, q]]); NN.append(n)
                    row.append(seen[k])
                I.append(row)
            by.setdefault(m, []).append((np.array(P), np.array(NN), np.array(I)))
        out = {}
        for m, L in by.items():
            o = 0; P, N, I = [], [], []
            for p, n, i in L: P.append(p); N.append(n); I.append(i + o); o += len(p)
            out[m] = [np.vstack(P), np.vstack(N), np.vstack(I)]
        C, CN, CA = [], [], []
        for p, n, i in out.values():
            a, b, c = p[i[:, 0]], p[i[:, 1]], p[i[:, 2]]; x = np.cross(b - a, c - a); l = np.linalg.norm(x, axis=1) + 1e-12
            C.append((a + b + c) / 3); CN.append(x / l[:, None]); CA.append(l / 2)
        C, CN, CA = np.vstack(C), np.vstack(CN), np.hstack(CA); tree = cKDTree(C)
        for m, v in out.items():
            p, n = v[0], v[1]; d, j = tree.query(p + n * .004, k=min(160, len(C)), distance_upper_bound=.32); good = np.isfinite(d); j = np.where(good, j, 0)
            D = C[j] - p[:, None]; dd = np.linalg.norm(D, axis=2) + 1e-6; D /= dd[..., None]
            w = np.clip((D * n[:, None]).sum(2), 0, 1) * np.clip(-(D * CN[j]).sum(2), 0, 1) * CA[j] / (math.pi * dd ** 2 + CA[j]) * good * (1 - np.clip(dd / .32, 0, 1) ** 2)
            v.append(np.clip(1 - 1.25 * w.sum(1), .28, 1))
        return out

    def save(s, path):
        B = b""; views, acc, prims, mats = [], [], [], []; tris = 0
        def push(a, typ, comp, target, mm=False):
            nonlocal B
            B += b"\0" * (-len(B) % 4); views.append({"buffer": 0, "byteOffset": len(B), "byteLength": a.nbytes, "target": target}); B += a.tobytes()
            d = {"bufferView": len(views) - 1, "componentType": comp, "count": len(a) if typ != "SCALAR" else a.size, "type": typ}
            if mm: d["min"] = a.min(0).tolist(); d["max"] = a.max(0).tolist()
            if comp == 5121: d["normalized"] = True
            acc.append(d); return len(acc) - 1
        for m, (p, n, i, ao) in s.bake().items():
            c = np.repeat((ao[:, None] * 255).astype(np.uint8), 4, 1); c[:, 3] = 255; tris += len(i)
            prims.append({"attributes": {"POSITION": push(p.astype("<f4"), "VEC3", 5126, 34962, True), "NORMAL": push(n.astype("<f4"), "VEC3", 5126, 34962), "COLOR_0": push(c, "VEC4", 5121, 34962)},
                          "indices": push(i.astype("<u4").ravel(), "SCALAR", 5125, 34963), "material": len(mats)}); mats.append({"name": m})
        B += b"\0" * (-len(B) % 4)
        j = json.dumps({"asset": {"version": "2.0", "generator": "MergeWorks"}, "scene": 0, "scenes": [{"nodes": [0]}], "nodes": [{"mesh": 0, "name": "relic"}], "meshes": [{"name": "relic", "primitives": prims}],
                        "materials": mats, "accessors": acc, "bufferViews": views, "buffers": [{"byteLength": len(B)}]}).encode(); j += b" " * (-len(j) % 4)
        with open(path, "wb") as f: f.write(struct.pack("<III", 0x46546C67, 2, 12 + 8 + len(j) + 8 + len(B)) + struct.pack("<II", len(j), 0x4E4F534A) + j + struct.pack("<II", len(B), 0x004E4942) + B)
        return tris
