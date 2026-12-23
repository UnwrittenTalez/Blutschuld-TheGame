# Stoff- und Haartextur der Figuren (kachelbar, 512 px): R Wolle meliert, G Koeperbindung, B Leinen, A Haarstraehnen.
# Aufruf: python tools/asset-pipeline/stoff.py assets/textures/figuren/stoff.png
import os
import sys

import numpy as np
from PIL import Image

N = 512
rng = np.random.default_rng(1843)


def noise(sx, sy):
    """Kachelbares Rauschen mit sx mal sy Zellen."""
    g = rng.random((sy, sx))
    y, x = np.arange(N) * sy / N, np.arange(N) * sx / N
    y0, x0 = y.astype(int), x.astype(int)
    ty, tx = (y - y0)[:, None], (x - x0)[None, :]
    ty, tx = ty * ty * (3 - 2 * ty), tx * tx * (3 - 2 * tx)
    a = g[np.ix_(y0, x0)] * (1 - tx) + g[np.ix_(y0, (x0 + 1) % sx)] * tx
    b = g[np.ix_((y0 + 1) % sy, x0)] * (1 - tx) + g[np.ix_((y0 + 1) % sy, (x0 + 1) % sx)] * tx
    return a * (1 - ty) + b * ty


def norm(a, spread):
    """Mittelwert 0.5, Streuung spread."""
    return np.clip(0.5 + (a - a.mean()) / a.std() * spread, 0.0, 1.0)


yy, xx = np.mgrid[0:N, 0:N] / N
wool = noise(12, 12) * 0.5 + noise(48, 48) * 0.45 + noise(192, 192) * 0.6 + noise(160, 24) * 0.2 + noise(24, 160) * 0.2
twill = np.sin((xx + yy) * np.pi * 2 * 48) * 0.55 + noise(192, 192) * 0.9 + noise(16, 16) * 0.5
linen = np.sin(xx * np.pi * 2 * 64) * np.sin(yy * np.pi * 2 * 64) * 0.4 + noise(128, 8) * 0.6 + noise(8, 128) * 0.6
hair = noise(128, 3) * 0.7 + noise(256, 6) * 0.5 + noise(48, 2) * 0.5
out = np.stack([norm(wool, 0.17), norm(twill, 0.16), norm(linen, 0.15), norm(hair, 0.2)], axis=2)
path = sys.argv[1]
os.makedirs(os.path.dirname(path), exist_ok=True)
Image.fromarray((out * 255).astype(np.uint8), "RGBA").save(path)
print("STOFF", path)
