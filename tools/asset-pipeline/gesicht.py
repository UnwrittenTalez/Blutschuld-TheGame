# Gemalte Gesichtskarten: Brauen, Lippen, Lidfalten, Roete, Bartschatten, Falten und der weiche Haaransatz.
# Jeder Bildpunkt wird auf die Oberflaeche des Kopfes (SDF) geschossen und dort im Raum bemalt,
# deshalb sitzt alles genau auf den Formen. R dunkelt, G roetet, B = Anteil Haarfarbe.
import math
import os

import bpy
import numpy as np

# Gesichtstypen: Kiefer, Nase, Brauen, Kinn, Lippen, Wangen, Alter
FACES = [
    {"jaw": 1.00, "nose": 1.00, "brow": 1.0, "chin": 1.0, "lips": 1.00, "cheek": 1.0, "age": 0.0, "width": 1.00, "long": 1.00},
    {"jaw": 1.08, "nose": 1.30, "brow": 1.7, "chin": 1.3, "lips": 0.76, "cheek": 0.7, "age": 0.45, "width": 1.045, "long": 0.95},
    {"jaw": 0.78, "nose": 0.74, "brow": 0.7, "chin": 0.70, "lips": 1.28, "cheek": 1.45, "age": 0.0, "width": 0.92, "long": 1.05},
    {"jaw": 1.02, "nose": 1.36, "brow": 1.2, "chin": 1.0, "lips": 0.70, "cheek": 1.7, "age": 1.0, "width": 0.96, "long": 1.07}]

Z0, ZH, CELL = 1.52, 0.24, 512
# Brauenform je Typ: Hoehe, Bogen, Neigung aussen
BROWS = [(1.6855, 0.0050, 0.0020), (1.6835, 0.0022, 0.0006), (1.6872, 0.0062, 0.0022), (1.6850, 0.0038, 0.0044)]
STUBBLE = [0.20, 0.34, 0.07, 0.28]


def face_uv(variant):
    """UV (Blender, v nach oben): Zylinder um den Kopf, je Gesichtstyp ein Viertel der Breite."""
    def f(p):
        u = 0.5 + np.arctan2(p[:, 0], p[:, 1]) / math.tau
        v = np.clip((p[:, 2] - Z0) / ZH, 0.002, 0.998)
        return np.stack([(variant + u) * 0.25, v], axis=1)
    return f


def _surface(form, theta, z):
    """Aeusserster Punkt der Form je Strahl von aussen zur Achse."""
    d = np.stack([np.sin(theta), np.cos(theta), np.zeros_like(theta)], axis=1)
    base = np.stack([np.zeros_like(z), np.zeros_like(z), z], axis=1)
    r = np.full(len(z), 0.16)
    open_ = np.arange(len(z))
    for _ in range(40):
        inside = form.field(base[open_] + d[open_] * r[open_, None]) < 0.0
        open_ = open_[~inside]
        if not len(open_):
            break
        r[open_] -= 0.004
    lo, hi = r.copy(), r + 0.004
    for _ in range(5):
        mid = (lo + hi) * 0.5
        inside = form.field(base + d * mid[:, None]) < 0.0
        lo, hi = np.where(inside, mid, lo), np.where(inside, hi, mid)
    return base + d * lo[:, None]


def _ng(v, m, s):
    return np.exp(-((v - m) / s) ** 2)


def _ns(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def _paint(p, female, variant, hairline):
    v = FACES[variant]
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    dark, red, hair = np.zeros(len(p)), np.zeros(len(p)), np.zeros(len(p))
    front = _ns((y - 0.030) / 0.030)
    rng = np.random.default_rng(7 + variant)
    grain = rng.random(len(p))
    # Brauen: Haerchen als schraege Streifen
    bz, arch, fall = BROWS[variant]
    t = np.clip((x - 0.009) / 0.044, 0.0, 1.0)
    zc = bz + arch * np.sin(math.pi * np.clip(t * 0.8 + 0.1, 0, 1)) - fall * t * t
    half = (0.0021 if female else 0.0036) * (0.7 + 0.3 * v["brow"]) * (1.0 - 0.7 * t ** 2)
    strand = 0.88 + 0.12 * np.sin((x * 1.6 - z) * 1500.0 + 3.0 * np.sin(x * 500))
    ends = _ns((x - 0.007) / 0.006) * _ns((0.056 - x) / 0.008)
    hair += 1.15 * _ns(1.7 - np.abs(z - zc) / half) * strand * ends * front
    # Lippen und Mundspalt
    lx = x / 0.0238
    bow = 0.0016 * _ng(x, 0.0062, 0.0045) - 0.0010 * _ng(x, 0.0, 0.0035)
    u = np.clip(1.0 - lx ** 2, 0.0, 1.0)
    hi = 1.6016 + (0.0062 + bow) * v["lips"] * u ** 0.6
    lo = 1.6012 - 0.0086 * v["lips"] * u ** 0.75
    lip = _ns((hi - z) / 0.0014 + 0.5) * _ns((z - lo) / 0.0014 + 0.5) * _ns((1.0 - lx) / 0.12) * front
    red += lip * (1.0 if female else 0.62)
    dark += lip * np.where(z > 1.6013, 0.14, 0.03)
    dark += 0.80 * _ng(z, 1.6013 - 0.0014 * _ng(x, 0.022, 0.006), 0.0009) * _ns((0.0255 - x) / 0.004) * front
    # Augen: Lidfalte, Wimpernschatten, Ringe
    ex = (x - 0.031) / 0.0165
    eye = np.clip(1.0 - ex ** 2, 0.0, 1.0)
    dark += 0.34 * _ng(z, 1.6696 + 0.0068 * eye, 0.0011) * _ns(eye * 3) * front
    dark += (0.20 if female else 0.10) * _ng(z, 1.6712, 0.0030) * _ng(x, 0.031, 0.013) * front
    dark += (0.06 + 0.20 * v["age"]) * _ng(z, 1.6545 - 0.002 * eye, 0.0022) * _ng(x, 0.030, 0.012) * front
    # Schatten unter Nase und Unterlippe, Nasenfluegel
    dark += 0.16 * _ng(z, 1.6225, 0.0028) * _ng(x, 0.0, 0.012) * front
    dark += 0.13 * _ng(z, 1.5875, 0.0030) * _ng(x, 0.0, 0.016) * front
    dark += 0.16 * _ng(x, 0.0165 * v["nose"], 0.0022) * _ng(z, 1.632, 0.0055) * front
    # Roete
    red += (0.34 if female else 0.20) * _ng(x, 0.048, 0.017) * _ng(z, 1.633, 0.016) * front
    red += 0.20 * _ng(x, 0.0, 0.011) * _ng(z, 1.633, 0.008) * front
    red += 0.26 * _ng(x, 0.080, 0.010) * _ng(z, 1.655, 0.026)
    if v["age"] > 0.2:
        a = v["age"]
        for zz in (1.706, 1.718):
            dark += 0.30 * a * _ng(z, zz + 0.0015 * np.sin(x * 160), 0.0010) * _ns((0.040 - x) / 0.012) * front
        dark += 0.22 * a * _ng(x, 0.006, 0.0016) * _ng(z, 1.686, 0.0070) * front
        for k in (-1, 0, 1):
            dark += 0.26 * a * _ng(z, 1.668 + k * 0.0045 + k * (x - 0.052) * 0.5, 0.0009) * _ng(x, 0.054, 0.006) * front
        # Nasolabialfalte
        nx = 0.016 + (1.628 - z) * 0.50
        dark += 0.28 * a * _ng(x, nx, 0.0017) * _ns((1.628 - z) / 0.006) * _ns((z - 1.594) / 0.008) * front
    dark += 0.05 * (grain - 0.5) * front
    if not female:
        mouth = 1.0 - _ng(x, 0.0, 0.024) * _ng(z, 1.601, 0.0085)
        beard = _ns((1.622 - 9.0 * np.clip(x - 0.030, 0, 1) * 0 - z) / 0.012) * _ns((z - 1.545) / 0.02) * _ns((y - 0.0) / 0.03)
        cheek = 1.0 - _ng(x, 0.045, 0.018) * _ns((z - 1.600) / 0.015)
        hair += STUBBLE[variant] * beard * mouth * cheek * (0.6 + 0.8 * grain)
        # Koteletten
        hair += 0.62 * _ns((x - 0.062) / 0.006) * _ns((z - 1.628) / 0.014) * _ns((1.700 - z) / 0.01) * _ng(y, 0.022, 0.016) * (0.7 + 0.6 * grain)
    # weicher Haaransatz unter dem modellierten Haar
    h = hairline(p, female)
    reach = 0.004 if female else 0.012
    ear = _ng(x, 0.078, 0.012) * _ng(y, -0.008, 0.024) * _ng(z, 1.655, 0.030)
    hair += (0.70 if female else 0.82) * _ns((h + reach) / (reach + 0.004)) * (0.94 + 0.12 * grain) * (1.0 - _ns(ear * 2.5))
    if not female and variant == 3:
        # Bartansatz: laeuft ueber die Kante des modellierten Vollbarts hinaus
        edge = np.where(x < 0.040, 1.6150 - 1.5 * x * x, 1.6126 + (x - 0.040) * 1.4)
        lipfree = 1.0 - _ng(x, 0.0, 0.026) * _ng(z, 1.601, 0.0100)
        hair += 0.78 * _ns((edge + 0.008 - z) / 0.016) * _ns((z - 1.565) / 0.02) * _ns((y - 0.0) / 0.03) * lipfree * (0.7 + 0.6 * grain)
    return np.clip(np.stack([dark, red, hair], axis=1), 0.0, 1.0)


def save_atlas(path, forms, female):
    from koerper import hairline_np
    atlas = np.zeros((CELL, CELL * 4, 4), np.float32)
    atlas[:, :, 3] = 1.0
    cols = np.arange(int(CELL * 0.18), int(CELL * 0.82))
    theta = ((cols + 0.5) / CELL - 0.5) * math.tau
    z = Z0 + ZH * (np.arange(CELL) + 0.5) / CELL
    tg, zg = np.meshgrid(theta, z)
    for variant, form in enumerate(forms):
        pts = _surface(form, tg.ravel(), zg.ravel())
        rgb = _paint(pts, female, variant, hairline_np).reshape(CELL, len(cols), 3)
        atlas[:, variant * CELL + cols, :3] = rgb
    os.makedirs(os.path.dirname(path), exist_ok=True)
    img = bpy.data.images.new("gesicht", CELL * 4, CELL, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(atlas.ravel())
    img.filepath_raw = os.path.abspath(path)
    img.file_format = "PNG"
    img.save()
    bpy.data.images.remove(img)
    print("GESICHT", path)
