"""Tells in words what a picture of the game shows, so a black or broken screen is caught.   look.py picture.png"""
import sys
import warnings
from PIL import Image
warnings.simplefilter("ignore")
im = Image.open(sys.argv[1]).convert("RGB"); w, h = im.size
s = im.resize((24, 48), Image.BOX); px = list(s.getdata())
bright = sum(map(sum, px)) / len(px) / 3
colors = len(set((r // 24, g // 24, b // 24) for r, g, b in im.resize((160, 320)).getdata()))
def share(f, box=(0, 0, 1, 1)):
    c = im.crop((int(box[0] * w), int(box[1] * h), int(box[2] * w), int(box[3] * h))).resize((120, 120)); d = list(c.getdata())
    return 100 * sum(map(f, d)) // len(d)
purple = share(lambda p: p[2] > p[1] + 25 and p[2] > 60 and p[0] > p[1], (0.08, 0.25, 0.92, 0.7))
gold = share(lambda p: p[0] > 150 and p[0] > p[2] + 50 and p[1] > 80)
print(f"{sys.argv[1].split('/')[-1]}: {w}x{h}, brightness {bright:.0f}, {colors} colors, table squares {purple}%, gold {gold}%")
print("\n".join("  " + "".join(" .:-=+*#%@"[min(9, sum(px[y * 24 + x]) // 60)] * 2 for x in range(24)) for y in range(0, 48, 2)))
if bright < 8 or colors < 40: sys.exit("That picture is empty")
