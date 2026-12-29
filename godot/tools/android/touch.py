"""Plays by touch on a pretend phone: reads the table from the save and merges the first three that match.   touch.py adb 1080x2400 app [prepare]"""
import json
import subprocess
import sys
import time
adb, size, app = sys.argv[1:4]
w, h = map(int, size.split("x"))


def sh(*a):
    return subprocess.run([adb, "shell", *a], capture_output=True, text=True).stdout


def state():
    return json.loads(sh("cat", f"/data/data/{app}/files/save.json"))


d = state(); b = d["board"]
if len(sys.argv) > 4:                    # lay out a table whose first merge makes a tier 5 nobody has seen
    d["board"] = [-1, 1, -1, 2, -1, 3] + [-1] * 6 + [-1, -1, 4, 4, 4, -1] + [-1] * 6 + [1, -1, 2, -1, 3, -1] + [-1] * 6
    d["found"] = [1, 2, 3, 4]; d["highest"] = 4; d["tutorial"] = 99
    subprocess.run([adb, "shell", f"cat > /data/data/{app}/files/save.json"], input=json.dumps(d), text=True, check=True)
    sys.exit(0)
print("table:", b)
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
p = path(groups[0]); print("touching", p, "tier", b[p[0]])
# Taps and not a drag: without a graphics chip the pretend phone draws so slowly that a drag's steps run together.
ROWS = (-0.310, -0.196, -0.074, 0.051, 0.179, 0.310)
for mid in (0.479, 0.465, 0.495, 0.45, 0.51):
    pts = [(int(w / 2 + (i % 6 - 2.5) * w * (0.1287 + 0.0021 * (i // 6))), int(h * mid + ROWS[i // 6] * w)) for i in p]
    for x, y in pts + pts[-1:]:
        sh(f"input tap {x} {y}"); time.sleep(4)
    time.sleep(6); n = state()
    if n["merges"] > d["merges"]:
        print(f"merged by touch at {pts}: energy {d['energy']} to {n['energy']}, coins {d['coins']} to {n['coins']}, best tier {n['highest']}")
        sys.exit(0)
    sh(f"input tap {w // 2} {int(h * 0.74)}"); time.sleep(4)
