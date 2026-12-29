"""Plays by touch on a pretend phone: reads the table from the save and drags along the first merge.   drag.py adb 1080x2400 app"""
import json
import subprocess
import sys
import time
adb, size, app = sys.argv[1:]
w, h = map(int, size.split("x"))


def sh(*a):
    return subprocess.run([adb, "shell", *a], capture_output=True, text=True).stdout


def state():
    return json.loads(sh("cat", f"/data/data/{app}/files/save.json"))


# Where the squares are: the table is drawn in the space between the bars (hud.gd) and leans back a little,
# so the rows are looked for a few pixels at a time until a drag works.
d = state(); b = d["board"]; print("table:", b)
def near(i): return [j for j in range(36) if j != i and abs(i % 6 - j % 6) <= 1 and abs(i // 6 - j // 6) <= 1]
groups = []
for i in range(36):
    if b[i] > 0:
        g = [i]
        for x in g:
            g += [n for n in near(x) if b[n] == b[i] and n not in g]
        if len(g) >= 3: groups.append(g)
def path(g):
    for a in g:
        for m in near(a):
            for z in near(m):
                if m in g and z in g and z != a: return [a, m, z]
p = path(groups[0]); print("dragging over", p, "tier", b[p[0]])
for mid in (0.47, 0.44, 0.50, 0.41, 0.53):
    for k in (0.98, 1.05, 0.9):
        def at(i):
            c, r = i % 6 - 2.5, i // 6 - 2.5
            s = w * 0.135 * (1 + r * 0.022)
            return int(w / 2 + c * s), int(h * mid + r * w * 0.128 * k)
        pts = [at(i) for i in p]
        cmds = [f"input motionevent DOWN {pts[0][0]} {pts[0][1]}"]
        for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
            cmds += [f"input motionevent MOVE {x0 + (x1 - x0) * q // 4} {y0 + (y1 - y0) * q // 4}" for q in range(1, 5)]
        cmds.append(f"input motionevent UP {pts[-1][0]} {pts[-1][1]}")
        sh("; ".join(cmds)); time.sleep(3)
        n = state()
        if n["merges"] > d["merges"]:
            print(f"merged at the first {mid} {k}: energy {d['energy']} to {n['energy']}, coins {d['coins']} to {n['coins']}")
            sys.exit(0)
