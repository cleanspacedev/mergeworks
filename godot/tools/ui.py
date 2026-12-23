"""Buttons, panels and pills as stretchable pictures.   python3 tools/ui.py"""
import os
import numpy as np
from PIL import Image
T = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "ui")
def sd(w, h, r, x, y): qx, qy = np.abs(x) - (w - r), np.abs(y) - (h - r); return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0) - r
def hx(s): return np.array([int(s[i:i + 2], 16) for i in (0, 2, 4)]) / 255
def slab(name, top, bot, rim, rad, n=96, line=2.0, gloss=.0, lip=0, alpha=1.0, glow=None, pad=6, rim2=None):
    y, x = np.mgrid[0:n, 0:n] + .5 - n / 2; h = n / 2 - pad; t = np.clip((y + h) / (2 * h), 0, 1)[..., None]; d = sd(h, h, rad, x, y); cov = lambda e: np.clip(.5 - e, 0, 1)[..., None]
    out = np.zeros((n, n, 4)); sh = np.clip(1 - np.maximum(sd(h, h, rad, x, y - 2.5), 0) / (pad - .5), 0, 1) ** 2 * .45; out[..., 3] = sh * alpha
    if glow is not None: g = np.clip(1 - np.maximum(d, 0) / pad, 0, 1) ** 2 * .6; out[..., :3] = hx(glow); out[..., 3] = np.maximum(out[..., 3], g)
    def over(c, a): a = np.broadcast_to(a, (n, n, 1)); b = out[..., 3:]; o = a + b * (1 - a); out[..., :3] = (np.broadcast_to(c, (n, n, 3)) * a + out[..., :3] * b * (1 - a)) / np.maximum(o, 1e-6); out[..., 3:] = o
    if lip: over(hx(bot) * .45, cov(d) * alpha); d2 = sd(h, h - lip / 2, rad, x, y + lip / 2)
    else: d2 = d
    r2 = hx(rim2) if rim2 else hx(rim) * .55; over(hx(rim) + (r2 - hx(rim)) * t, cov(d2) * alpha); body = hx(top) + (hx(bot) - hx(top)) * t; over(body, cov(d2 + line) * alpha)
    if gloss: over(np.ones(3), cov(d2 + line + 1.5) * np.clip(1 - t * 2.3, 0, 1) ** 1.5 * gloss)
    Image.fromarray((np.clip(out, 0, 1) * 255).astype(np.uint8)).save(os.path.join(T, name + ".png"))
slab("panel", "2a1f4a", "171029", "e7b768", 26, line=1.6, alpha=.97, rim2="6d4a86"); slab("card", "3a2d62", "281e47", "6e5aa6", 18, line=1.4, rim2="3b2f66"); slab("card_on", "4b3a86", "33276a", "ffd27a", 18, line=2.2, glow="ffb84d", rim2="c98a3a")
slab("gold", "ffdc83", "f09a2b", "fff0be", 24, 64, line=1.8, gloss=.35, lip=5, rim2="c06a14"); slab("gold_on", "f0b952", "d17f1c", "ffe3a0", 24, 64, line=1.8, lip=2, rim2="9c5410"); slab("violet", "7d5cf0", "4d2fc0", "b9a4ff", 24, 64, line=1.6, gloss=.2, lip=5, rim2="3a1f9c"); slab("violet_on", "5f42cc", "41279f", "9a84ea", 24, 64, line=1.6, lip=2, rim2="2d177c")
slab("dim", "3a3357", "2a2544", "5a5080", 24, 64, line=1.4, lip=4, rim2="2b2547"); slab("pill", "1d1534", "120c22", "7b5cae", 36, line=1.4, alpha=.94, rim2="463566"); slab("slot", "2f2553", "1f173a", "8a70c4", 20, 64, line=1.5, lip=4, rim2="41336f"); slab("slot_on", "5a45a4", "3b2c7c", "ffd27a", 20, 64, line=2.4, lip=4, glow="ffb84d", rim2="d08c36"); slab("bar", "0f0a1d", "1a1230", "3d2f63", 36, line=1.2, rim2="55448a"); slab("fill", "ffd977", "f08a24", "fff0c0", 36, line=1.2, rim2="d8741a"); slab("fill_v", "a98bff", "6a3df0", "d5c6ff", 36, line=1.2, rim2="4b28b8")
