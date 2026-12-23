"""The iPhone icon set and launch picture from the two pictures tests/logo.tscn makes.   python3 tools/store.py"""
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
