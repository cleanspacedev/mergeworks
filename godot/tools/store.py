"""The iPhone and Android icon sets, the launch picture and Google Play's icon, from the two pictures tests/logo.tscn makes.   python3 tools/store.py"""
import os
import numpy as np
from PIL import Image
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
T = os.path.join(R, "tools", "store")
icon = Image.open(os.path.join(R, "assets", "ui", "icon.png")).convert("RGB")
icon.save(os.path.join(R, "assets", "ui", "icon.png"))              # the App Store takes no see-through icon
front = Image.open(os.path.join(T, "front.png")).convert("RGBA")
front.save(os.path.join(T, "ios_dark.png"))                         # iOS puts its own dark background behind this one
g = np.asarray(front.convert("L")).astype(float); g = np.clip((g - 20) * 1.25, 0, 255).astype(np.uint8)
Image.merge("LA", (Image.fromarray(g), front.getchannel("A"))).convert("RGBA").save(os.path.join(T, "ios_tinted.png"))
s = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0)); f = front.resize((720, 720), Image.LANCZOS); s.paste(f, (152, 152), f)
s.save(os.path.join(T, "ios_launch.png"))
sizes = [256, 128, 64, 48, 32, 16]
icon.resize((256, 256), Image.LANCZOS).save(os.path.join(T, "windows.ico"), sizes=[(n, n) for n in sizes])
# Android cuts its icon to a circle, a square or a drop, and moves the two layers a little: only the middle two thirds are safe
f = front.resize((280, 280), Image.LANCZOS); a = Image.new("RGBA", (432, 432), (0, 0, 0, 0)); a.paste(f, (76, 74), f)
a.save(os.path.join(T, "android_front.png"))
y, x = np.mgrid[0:432, 0:432] / 215.5 - 1; r = np.hypot(x, y + .06); w = np.arctan2(y + .06, x)
k = np.clip((r - .1) / 1.1, 0, 1)[..., None]; k = k * k * (3 - 2 * k); ray = np.clip((np.sin(w * 14) / 2 + .05) / .35, 0, 1) * np.clip((1.3 - r) / .9, 0, 1)
c = np.array([112, 58, 160]) * (1 - k) + np.array([16, 7, 58]) * k + np.array([54, 32, 48]) * ray[..., None]
Image.fromarray(np.clip(c, 0, 255).astype(np.uint8)).save(os.path.join(T, "android_back.png"))
m = np.asarray(a).astype(float); g = np.clip((np.asarray(a.convert("RGB").convert("L")).astype(float) - 30) * 1.5, 70, 255) * m[..., 3] / 255
mono = np.full((432, 432, 4), 255, np.uint8); mono[..., 3] = g; Image.fromarray(mono).save(os.path.join(T, "android_mono.png"))
icon.resize((192, 192), Image.LANCZOS).save(os.path.join(T, "android_192.png"))
