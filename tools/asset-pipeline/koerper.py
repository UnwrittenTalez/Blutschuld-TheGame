# Kopf, Haare, Haende und Kleidung als verschmolzene Formen (organisch.py).
# Masse wie in figur.py: Meter, x = rechts, y = vorn, z = oben.
import math

import numpy as np
from mathutils import Vector

from gesicht import FACES, face_uv
from netz import Part, blend, g, one, smooth
from organisch import Form, _smax, cone, drape, ellipsoid, emit, profile

H = one("head")

def _ng(v, m, s):
    return np.exp(-((v - m) / s) ** 2)


def _ns(t):
    t = np.clip(t, 0.0, 1.0)
    return t * t * (3 - 2 * t)


def neck_w(p):
    return blend("neck", "head", smooth((p.z - 1.50) / 0.07)) if p.z > 1.48 else blend("chest", "neck", (p.z - 1.44) / 0.04)


# ------------------------------------------------------------------ Kopf
def head_form(female, v):
    f = Form()
    s = -1.0 if female else 1.0
    jaw = v["jaw"] * (0.93 if female else 1.0)
    nose = v["nose"] * (0.86 if female else 1.0)
    brow = v["brow"] * (0.6 if female else 1.0)
    chin = v["chin"] * (0.85 if female else 1.0)
    lips = v["lips"] * (1.12 if female else 1.0)
    f.add(ellipsoid((0, -0.008, 1.694), (0.078, 0.096, 0.088)), H)
    f.add(ellipsoid((0, 0.026, 1.700), (0.067, 0.062, 0.052)), H, 0.02)
    f.add(ellipsoid((0, 0.026, 1.640), (0.067 * (0.5 + 0.5 * jaw), 0.059, 0.064)), H, 0.022)
    for sx in (-1, 1):
        f.add(ellipsoid((sx * 0.032 * jaw, 0.046, 1.615), (0.021, 0.026, 0.024)), H, 0.024)
    for sx in (-1, 1):
        # Kiefer: Winkel unter dem Ohr, Unterkante bis zum Kinn
        angle = (sx * 0.047 * jaw, 0.000, 1.612)
        f.add(cone((sx * 0.056 * jaw, -0.006, 1.655), angle, 0.014, 0.017), H, 0.016)
        f.add(cone(angle, (sx * 0.017 * jaw, 0.064, 1.580), 0.017, 0.013 * chin), H, 0.016)
        f.add(ellipsoid((sx * 0.047, 0.047, 1.648), (0.019, 0.020, 0.013 * v["cheek"])), H, 0.016)
        f.add(cone((sx * 0.050, 0.064, 1.686), (sx * 0.007, 0.084, 1.688), 0.006 * brow, 0.008 * brow), H, 0.012)
    for sx in (-1, 1):
        f.add(ellipsoid((sx * 0.034 * (0.5 + 0.5 * jaw), 0.036, 1.626), (0.022, 0.027, 0.024)), H, 0.030)
    f.add(ellipsoid((0, 0.064, 1.583), (0.020, 0.018 * chin, 0.016)), H, 0.012)
    f.add(ellipsoid((0, 0.060, 1.604), (0.030, 0.024, 0.026)), H, 0.016)
    for sx in (-1, 1):
        f.cut(ellipsoid((sx * 0.031, 0.090, 1.668), (0.0165, 0.017, 0.0100)), 0.006)
    # Nase
    tip = (0, 0.096 + 0.005 * nose, 1.634)
    f.add(cone((0, 0.076, 1.677), tip, 0.0066, 0.0068 * nose), H, 0.010)
    f.add(ellipsoid(tip, (0.0082 * nose, 0.0088, 0.0076)), H, 0.007)
    for sx in (-1, 1):
        f.add(ellipsoid((sx * 0.0080 * nose, 0.089, 1.630), (0.0064 * nose, 0.0078, 0.0058)), H, 0.0075)
        f.cut(ellipsoid((sx * 0.0060, 0.095, 1.6235), (0.0032, 0.0050, 0.0022)), 0.0015)
    # Lippen
    for sx in (-1, 1):
        f.add(cone((sx * 0.021, 0.076, 1.6045), (sx * 0.003, 0.0875, 1.6085), 0.0022, 0.0044 * lips), H, 0.004)
        f.add(cone((sx * 0.018, 0.076, 1.5985), (0, 0.0855, 1.5945), 0.0022, 0.0052 * lips), H, 0.004)
        f.cut(cone((sx * 0.026, 0.0815, 1.6015), (0, 0.0935, 1.6015), 0.0008, 0.0016), 0.0018)
    f.cut(ellipsoid((0, 0.089, 1.5840), (0.016, 0.006, 0.0045)), 0.006)
    # Augenlider: Boegen auf dem Augapfel
    for sx in (-1, 1):
        for dz, r in ((0.0063, 0.0026), (-0.0066, 0.0018)):
            pts = [(sx * (0.031 + dx), y, 1.668 + z) for dx, y, z in
                   ((-0.0140, 0.0745, 0.0), (-0.0060, 0.0790, dz), (0.0050, 0.0788, dz), (0.0140, 0.0730, 0.001))]
            for a, b in zip(pts, pts[1:]):
                f.add(cone(a, b, r, r), H, 0.0035)
    if v["age"] > 0.0:
        for sx in (-1, 1):
            f.cut(cone((sx * 0.014, 0.094, 1.628), (sx * 0.030, 0.082, 1.596), 0.0016, 0.0010), 0.005)
        for z in (1.708, 1.720):
            f.cut(cone((-0.030, 0.092, z), (0.030, 0.092, z), 0.0010 * v["age"], 0.0010 * v["age"]), 0.004)
    # Hals
    r0, r1 = (0.052, 0.043) if female else (0.068, 0.056)
    f.add(cone((0, -0.008, 1.445), (0, -0.006, 1.575), r0, r1), neck_w, 0.018)
    if not female:
        f.add(ellipsoid((0, 0.036, 1.524), (0.008, 0.008, 0.012)), neck_w, 0.012)
    # Ohren
    for sx in (-1, 1):
        f.add(ellipsoid((sx * 0.0750, -0.010, 1.655), (0.0058, 0.0165, 0.0230)), H, 0.006)
        f.add(ellipsoid((sx * 0.0745, -0.005, 1.636), (0.0050, 0.0085, 0.0085)), H, 0.004)
        rim = [(sx * 0.0785, -0.010 + 0.0150 * math.cos(a), 1.657 + 0.0205 * math.sin(a))
               for a in (math.radians(d) for d in range(-20, 221, 30))]
        for p0, p1 in zip(rim, rim[1:]):
            f.add(cone(p0, p1, 0.0030, 0.0030), H, 0.0025)
        f.cut(ellipsoid((sx * 0.0835, -0.007, 1.654), (0.0050, 0.0080, 0.0125)), 0.003)
    return f, s


def eyes(part):
    for sx in (-1, 1):
        part.blob((sx * 0.031, 0.0655, 1.668), 0.0128, 0.0122, 0.0105, "eyewhite", H, 18, 12)
        part.blob((sx * 0.0306, 0.0768, 1.6678), 0.0056, 0.0022, 0.0056, "iris", H, 16, 8)
        part.blob((sx * 0.0291, 0.0789, 1.6700), 0.0012, 0.0006, 0.0012, "eyewhite", H, 6, 4)
        # Wimpernrand
        rows = [(sx * (0.031 + dx), y, 1.668 + z) for dx, y, z in
                ((-0.0140, 0.0752, -0.0002), (-0.0060, 0.0806, 0.0027), (0.0050, 0.0804, 0.0027), (0.0138, 0.0742, 0.0006))]
        part.loft([(p, 0.0006, r, H) for p, r in zip(rows, (0.0004, 0.0011, 0.0011, 0.0004))], "hair", 6,
                  col=(0.45, 0.45, 0.45))


# ------------------------------------------------------------------ Haar und Bart
def hairline_np(p, female):
    """> 0: dort waechst Haar (Meter ueber dem Haaransatz)."""
    s = p[:, 1] / np.maximum(np.hypot(p[:, 0], p[:, 1]), 1e-4)
    front = 1.690 + ((1.716 if female else 1.742) - 1.690) * _ns(s / 0.85)
    back = 1.690 - (1.690 - (1.548 if female else 1.578)) * _ns(-s / 0.7)
    line = np.where(s >= 0, front, back)
    if female:
        # Mittelscheitel: das Haar faellt vom Scheitel in zwei Boegen ueber die Ohren
        line = np.where(s >= 0, line - 0.050 * _ns((np.abs(p[:, 0]) - 0.012) / 0.060), line)
        line -= 0.075 * _ng(s, 0.0, 0.36)
    else:
        # Koteletten: gerader Streifen mit stumpfem Ende statt Spitze
        line -= 0.056 * np.exp(-((s - 0.30) / 0.13) ** 4) * _ns((np.abs(p[:, 0]) - 0.052) / 0.012)
    return p[:, 2] - line + (0.0003 if female else 0.0007) * np.sin(p[:, 0] * 190.0 + p[:, 1] * 80.0) * _ns(s / 0.5)


def _flow(p, female):
    """(quer, entlang) in Metern. Mann: nach hinten gekaemmt. Frau: vom Mittelscheitel seitlich, hinab und zurueck."""
    a = np.arctan2(p[:, 0], p[:, 2] - 1.66)
    if female:
        return p[:, 1] + 0.045 * np.abs(a), np.abs(a) * 0.09
    return a * 0.09, p[:, 1] - 0.35 * p[:, 2]


def _strands(p, female):
    """Feine Straehnen (Farbe und kaum Relief)."""
    u = _flow(p, female)[0]
    return np.sin(u * 520 + 2.5 * np.sin(p[:, 1] * 38) + np.sin(u * 140) * 2.0)


def _locks(p, female):
    """Wenige grosse Straehnenbuendel: geben dem Haar Form statt Rillen."""
    u, v = _flow(p, female)
    return np.sin(u * 150 + 1.4 * np.sin(v * 45 + u * 60))


def hair_uv(female):
    return lambda p: np.stack(_flow(p, female), axis=1)


def make_hair(part, head, female, bun):
    f = Form()
    grow = 0.006
    f.add(ellipsoid((0, -0.009, 1.694), (0.078 + grow, 0.096 + grow, 0.088 + grow)), H)
    if female:
        f.add(ellipsoid((0, -0.020, 1.645), (0.079, 0.082, 0.070)), lambda v: neck_w(v), 0.02)
    else:
        # Nacken: flach anliegend, laeuft duenn in den Hals aus
        f.add(ellipsoid((0, -0.014, 1.652), (0.073, 0.076, 0.064)), lambda v: neck_w(v), 0.03)
    if female:
        for sx in (-1, 1):
            f.add(ellipsoid((sx * 0.060, 0.006, 1.676), (0.031, 0.070, 0.062)), H, 0.02)
        if bun:
            f.add(ellipsoid((0, -0.104, 1.650), (0.052, 0.038, 0.046)), H, 0.012)
    else:
        f.add(ellipsoid((0.008, 0.028, 1.756), (0.060, 0.064, 0.034)), H, 0.022)

    def shell(p, d):
        h = hairline_np(p, female)
        inside = _ns(h / 0.022)
        d = d + (0.0062 if female else 0.0075) * (1.0 - inside) - (0.0017 * _locks(p, female) + 0.0004 * _strands(p, female)) * inside
        if female:
            # vorn immer deutlich ueber der Stirn, sonst stoesst die Haut durch und bildet eine eckige Kante
            front = _ns((p[:, 1] - 0.015) / 0.025)
            d = np.where(front * _ns(h / 0.008) > 0.0, np.minimum(d, head.field(p) - 0.0050 * front * _ns(h / 0.008) + 0.02 * (1.0 - _ns(h / 0.004) * front)), d)
            d = d + 0.004 * _ng(p[:, 0], 0.0, 0.0030) * _ns((p[:, 2] - 1.72) / 0.02)
        return np.maximum(d, -h * 0.6)
    f.folds.append(shell)
    emit(part, f, "hair", 0.0022, 7000, lambda p: np.repeat((0.86 + 0.09 * _locks(p, female) + 0.06 * _strands(p, female))[:, None], 3, axis=1),
         0.35, uv=hair_uv(female), wrap=False)


def make_beard(part, head, full):
    f = Form()
    f.add(ellipsoid((0, 0.050, 1.592), (0.070, 0.062, 0.048)), H)

    def region(p, _):
        x, z = np.abs(p[:, 0]), p[:, 2]
        base = head.field(p)
        if full:
            mouth = _ng(x, 0, 0.022) * _ng(z, 1.599, 0.010)
            edge = np.where(x < 0.040, 1.6150 - 1.5 * x * x, 1.6126 + (x - 0.040) * 1.4)
            t = _ns((edge - z) / 0.034) * (1.0 - mouth)
            d = base - (0.0105 * t - 0.0012) - 0.0010 * np.sin(p[:, 0] * 500 + z * 90) * t
            d = np.maximum(d, (z - edge) * 0.7)
            d = _smax(d, (1.558 + 2.0 * x * x - z) * 0.8, 0.008)
            d = np.maximum(d, (x - 0.058) * 0.8)
            return np.maximum(d, 0.020 - p[:, 1])
        arch = 1.6140 - 14.0 * x * x
        t = _ns((0.0290 - x) / 0.010)
        d = base - (0.0080 * t - 0.001) - 0.0006 * np.sin(p[:, 0] * 700) * t
        return np.maximum(d, np.abs(z - arch) - 0.0070 * t)
    f.folds.append(region)
    emit(part, f, "hair", 0.0022, 2000 if full else 800, None, 0.3)


def make_head(part, female, bun=True, variant=0):
    v = FACES[variant]
    form, _ = head_form(female, v)
    emit(part, form, "face_f" if female else "face_m", 0.0022, 9000, None, 0.40, uv=face_uv(variant))
    eyes(part)
    make_hair(part, form, female, bun)
    if not female and variant in (1, 3):
        make_beard(part, form, variant == 3)
    for p in part.verts:
        p.x *= 1.0 + (v["width"] - 1.0) * smooth((p.z - 1.555) / 0.04)
        if p.z < 1.668:
            p.z = 1.668 + (p.z - 1.668) * (1.0 + (v["long"] - 1.0) * smooth((p.z - 1.50) / 0.07))


# ------------------------------------------------------------------ Haende und Stiefel
def make_hands(part, sh, female):
    k = 0.88 if female else 1.0
    for s, sx in (("L", -1), ("R", 1)):
        fa, hand, fin, th = "forearm." + s, "hand." + s, "fingers." + s, "thumb." + s

        def at(dx, y, z):
            return (sx * (sh + dx), y, z)
        f = Form()
        f.add(cone(at(0.077, 0.008, 0.900), at(0.081, 0.010, 0.862), 0.024 * k, 0.022 * k), blend(fa, hand, 0.5))
        for dy, ln, base_z in ((0.027, 0.064, 0.806), (0.009, 0.074, 0.803), (-0.009, 0.069, 0.805), (-0.026, 0.053, 0.810)):
            y = 0.013 + dy * k
            f.add(cone(at(0.081, 0.010 + dy * 0.5 * k, 0.862), at(0.089, y, base_z), 0.0135 * k, 0.0115 * k), one(hand), 0.009)
            mid = at(0.0895, y + 0.002, base_z - ln * k * 0.52)
            end = at(0.0835, y + 0.003, base_z - ln * k)
            f.add(cone(at(0.089, y, base_z), mid, 0.0092 * k, 0.0082 * k), blend(hand, fin, 0.7), 0.0028)
            f.add(cone(mid, end, 0.0082 * k, 0.0064 * k), one(fin), 0.0022)
        f.add(cone(at(0.079, 0.020, 0.862), at(0.074, 0.052, 0.832), 0.016 * k, 0.012 * k), one(hand), 0.008)
        f.add(cone(at(0.074, 0.052, 0.832), at(0.071, 0.064, 0.796), 0.0112 * k, 0.0080 * k), one(th), 0.004)
        emit(part, f, "skin", 0.0026, 1500, None, 0.35, tau=0.008)


def make_boots(part, female):
    """Knoechelschuhe mit Absatz; die Hose faellt darueber."""
    k = 0.90 if female else 1.0
    for s, sx in (("L", -1), ("R", 1)):
        shin, ft = "shin." + s, "foot." + s
        x = sx * 0.105
        f = Form()
        f.add(cone((x, -0.016, 0.075), (x, -0.012, 0.140), 0.046 * k, 0.046 * k), blend(ft, shin, 0.4))
        f.add(cone((x, -0.032, 0.048), (x, 0.060, 0.042), 0.048 * k, 0.046 * k), one(ft), 0.022)
        f.add(cone((x, 0.060, 0.042), (x, 0.135, 0.030), 0.046 * k, 0.028 * k), one(ft), 0.02)

        def sole(p, d):
            d = np.maximum(d, 0.004 - p[:, 2])
            d = d + 0.0022 * np.sin(p[:, 2] * 210 + p[:, 1] * 90) * _ng(p[:, 1], 0.045, 0.025)
            return d + 0.0045 * _ng(p[:, 2], 0.022, 0.0035)
        f.folds.append(sole)
        emit(part, f, "leather", 0.004, 700, None, 0.45)


# ------------------------------------------------------------------ Hose und Rock
def make_trousers(part, female, torso_w):
    k = 0.90 if female else 1.0
    f = Form()
    f.add(ellipsoid((0, -0.008, 0.950), (0.166 if female else 0.150, 0.110 if female else 0.102, 0.090)), torso_w)
    for s, sx in (("L", -1), ("R", 1)):
        th, shin = "thigh." + s, "shin." + s
        f.add(cone((sx * 0.078, -0.004, 0.935), (sx * 0.098, 0.004, 0.720), 0.090 * k, 0.074 * k), one(th), 0.03)
        f.add(cone((sx * 0.098, 0.004, 0.720), (sx * 0.101, 0.006, 0.520), 0.074 * k, 0.059 * k), one(th), 0.02)
        f.add(ellipsoid((sx * 0.101, 0.006, 0.505), (0.054 * k, 0.056 * k, 0.055)), blend(shin, th, 0.5), 0.03)
        f.add(cone((sx * 0.101, 0.002, 0.500), (sx * 0.103, -0.008, 0.300), 0.058 * k, 0.059 * k), one(shin), 0.02)
        f.add(cone((sx * 0.103, -0.008, 0.300), (sx * 0.105, -0.012, 0.095), 0.059 * k, 0.056 * k), one(shin), 0.015)

    def creases(p, d):
        x, z = np.abs(p[:, 0]), p[:, 2]
        wave = np.sin(z * 190 + x * 90 + 2.0 * np.sin(p[:, 1] * 60))
        d = d + 0.0030 * wave * (0.45 * _ng(z, 0.50, 0.050) + 1.2 * _ng(z, 0.125, 0.040))
        d = d + 0.0022 * np.sin((z - x * 1.3) * 150) * _ng(z, 0.875, 0.045) * _ns((p[:, 1] + 0.02) / 0.05)
        # Buegelfalte
        d = d - 0.0016 * _ng(x, 0.102, 0.004) * _ns((p[:, 1] - 0.01) / 0.03) * _ns((0.86 - z) / 0.1)
        return np.maximum(d, 0.085 - z)
    f.folds.append(creases)
    emit(part, f, "pants", 0.0055, 3200, None, 0.50)


def _sleeves(f, sh, female, puff=1.0):
    k = 0.86 if female else 1.0
    drop = 0.012 if female else 0.0
    for s, sx in (("L", -1), ("R", 1)):
        ua, fa = "upperarm." + s, "forearm." + s

        def at(dx, y, z):
            return (sx * (sh + dx), y, z)
        # Schulterlinie vom Halsansatz zur Schulterkugel
        f.add(cone((sx * 0.050, -0.012, 1.482 - drop), at(-0.012, -0.008, 1.428 - drop), 0.036 * k, 0.044 * k),
              blend("chest", ua, 0.15), 0.035)
        f.add(cone(at(-0.010, -0.008, 1.405 - drop), at(0.024, -0.006, 1.310), 0.052 * k, 0.047 * k * puff),
              blend("chest", ua, 0.8), 0.024)
        f.add(cone(at(0.024, -0.006, 1.310), at(0.050, -0.005, 1.140), 0.047 * k * puff, 0.040 * k), one(ua), 0.012)
        f.add(cone(at(0.050, -0.005, 1.140), at(0.074, 0.006, 0.925), 0.040 * k, 0.033 * k), one(fa), 0.012)
        f.add(cone(at(0.074, 0.006, 0.925), at(0.078, 0.008, 0.892), 0.038 * k, 0.037 * k), one(fa), 0.004)
        f.cut(cone(at(0.078, 0.008, 0.905), at(0.083, 0.011, 0.840), 0.027 * k, 0.030 * k), 0.003)


def _jacket_folds(sh):
    def fold(p, d):
        x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
        arm = _ns((x - sh + 0.012) / 0.022)
        # Ellbogen: Stauchfalten in der Beuge
        d = d + 0.0042 * np.sin(z * 175 + x * 60 + y * 90) * _ng(z, 1.140, 0.048) * arm
        d = d + 0.0022 * np.sin(z * 120 - y * 70) * _ng(z, 0.975, 0.030) * arm
        # Achsel: schraege Zugfalten zur Brust
        d = d + 0.0030 * np.sin((z + x * 0.9) * 170) * _ng(z, 1.330, 0.045) * _ng(x, sh - 0.035, 0.035)
        # Taille
        d = d + 0.0030 * np.sin(z * 150 + 2.2 * np.sin(x * 45 + y * 30)) * _ng(z, 1.085, 0.050) * (1.0 - arm)
        # Rueckennaht
        d = d + 0.0016 * _ng(x, 0.0, 0.003) * _ns((-y - 0.03) / 0.03)
        # Aermel enden gerade unter dem Aufschlag
        return np.maximum(d, 0.892 - z)
    return fold


def jacket_form(sh, female, torso_w, table):
    f = Form()
    f.add(profile(table), torso_w)
    _sleeves(f, sh, female, 1.12 if female else 1.0)
    f.folds.append(_jacket_folds(sh))
    return f


COAT_TOP = [  # z, mitte y, rx, ry, exponent
    (0.955, -0.004, 0.188, 0.128, 2.4), (1.07, 0.002, 0.152, 0.110, 2.4), (1.16, 0.006, 0.158, 0.116, 2.3),
    (1.26, 0.008, 0.180, 0.130, 2.3), (1.34, 0.004, 0.192, 0.132, 2.4), (1.40, -0.004, 0.186, 0.116, 2.5),
    (1.458, -0.008, 0.138, 0.092, 2.3), (1.497, -0.010, 0.076, 0.072, 2.0)]


def make_cuffs(part, sh):
    """Glatter Aermelaufschlag mit schmaler Manschette (verdeckt den ausgefransten Netzrand)."""
    for s, sx in (("L", -1), ("R", 1)):
        fa = one("forearm." + s)
        part.loft([((sx * (sh + 0.0730), 0.0058, 0.932), 0.0385, 0.0385, fa), ((sx * (sh + 0.0760), 0.0070, 0.912), 0.0400, 0.0400, fa),
                   ((sx * (sh + 0.0785), 0.0082, 0.890), 0.0395, 0.0395, fa)], "coat", 28, False, False)
        part.loft([((sx * (sh + 0.0778), 0.0080, 0.896), 0.0300, 0.0300, fa), ((sx * (sh + 0.0802), 0.0092, 0.880), 0.0285, 0.0285, fa)],
                  "coat2", 24, False, False)


FEMALE_WAIST = [(0.955, 1.04), (1.07, 0.86), (1.16, 0.90), (1.26, 0.97)]  # z, Faktor auf die Leibbreite


def make_coat(part, sh, torso_w, neck=1.0, narrow=1.0, waist=False):
    """Oberteil des Gehrocks (auch Dienstjacke): Leib und Aermel aus einem Stueck, Hemdbrust, Revers, Binde."""
    form = jacket_form(sh, False, torso_w, [(z, y, rx * narrow * (dict(FEMALE_WAIST).get(z, 1.0) if waist else 1.0), ry, e)
                                             for z, y, rx, ry, e in COAT_TOP])
    if waist:
        for sx in (-1, 1):
            form.add(ellipsoid((sx * 0.050, 0.070, 1.300), (0.048, 0.044, 0.050)), one("chest"), 0.045)
    emit(part, form, "coat", 0.0052, 6500, None, 0.55)

    def half(z):
        return min(max((z - 1.150) * 0.225, 0.0015), 0.056) - max(z - 1.425, 0.0) * 0.26

    def chest_w(z):
        return torso_w(Vector((0, 0, z)))
    # ein Stueck, damit die Hemdbrust keine Stufen wirft
    shirt = [[(-half(z) + 2 * half(z) * i / 10, z) for i in range(11)] for z in (1.155 + k * 0.0208 for k in range(17))]
    drape(part, form, "coat2", shirt, chest_w(1.36), 0.0030)
    # Weste unter dem Rock, Knopfleiste und Falte im Hemd
    for sx in (-1, 1):
        vest = [[(sx * (half(z) * smooth((z - 1.270) / 0.175) * (1 - i / 6) + half(z) * i / 6), z) for i in range(7)]
                for z in (1.155 + k * 0.0242 for k in range(13))]
        drape(part, form, "pants", vest, chest_w(1.24), 0.0048, (2.3, 2.1, 1.9))
        fold = [[(sx * 0.0085, z), (sx * 0.0105, z)] for z in (1.300 + k * 0.022 for k in range(7))]
        drape(part, form, "coat2", fold, chest_w(1.38), 0.0038, (0.72, 0.72, 0.72))
    for z in (1.175, 1.215, 1.255):
        part.blob((0, _front(form, 0.0, z) + 0.0062, z), 0.0052, 0.0032, 0.0052, "brass", chest_w(z), 10, 6)
    for z in (1.318, 1.362, 1.406):
        part.blob((0, _front(form, 0.0, z) + 0.0036, z), 0.0036, 0.0022, 0.0036, "eyewhite", chest_w(z), 8, 4)
    make_cuffs(part, sh)
    lapel = [(1.150, 0.004), (1.215, 0.024), (1.285, 0.036), (1.350, 0.040), (1.362, 0.024), (1.374, 0.042),
             (1.425, 0.030), (1.462, 0.018)]
    for sx in (-1, 1):
        for (za, wa), (zb, wb) in zip(lapel, lapel[1:]):
            rows = [[(sx * (half(z) - 0.003 + (w + 0.003) * i / 5), z) for i in range(6)] for z, w in ((za, wa), (zb, wb))]
            drape(part, form, "coat", rows, chest_w((za + zb) * 0.5), 0.0085, (1.30, 1.30, 1.30))
            edge = [[(sx * (half(z) + w - 0.0005), z), (sx * (half(z) + w + 0.0030), z)] for z, w in ((za, wa), (zb, wb))]
            drape(part, form, "coat", edge, chest_w((za + zb) * 0.5), 0.0070, (0.45, 0.45, 0.45))
        # Knoepfe und Taschenklappe
        for z in (1.125, 1.055):
            y = _front(form, sx * 0.040, z)
            part.blob((sx * 0.040, y + 0.002, z), 0.0095, 0.0055, 0.0095, "brass", chest_w(z), 12, 6)
        flap = [[(sx * (0.062 + 0.066 * i / 6), z) for i in range(7)] for z in (1.030, 1.050)]
        drape(part, form, "coat", flap, chest_w(1.04), 0.0045, (1.12, 1.12, 1.12))
    seam = [[(-0.0016, 0.962 + i * 0.011), (0.0016, 0.962 + i * 0.011)] for i in range(18)]
    drape(part, form, "coat", seam, chest_w(1.05), 0.0012, (0.45, 0.45, 0.45))
    # Vatermoerder, Halsbinde, niedriger Rockkragen
    part.loft([((0, -0.008, 1.488), 0.074 * neck, 0.076 * neck, one("chest")), ((0, -0.008, 1.540), 0.068 * neck, 0.070 * neck, one("neck")),
               ((0, -0.009, 1.546), 0.066 * neck, 0.068 * neck, one("neck"))], "coat2", 40, False, False,
              lambda c, rx: 0.16 + (c[2] - 1.488) * 5.0)
    part.loft([((0, -0.008, 1.480), 0.079 * neck, 0.082 * neck, one("chest")), ((0, -0.008, 1.500), 0.074 * neck, 0.077 * neck, one("neck")),
               ((0, -0.008, 1.520), 0.071 * neck, 0.073 * neck, one("neck"))], "accent", 40, False, False)
    collar = []
    for z, y, rx, ry, w, rise in ((1.458, -0.010, 0.093, 0.087, "chest", 0.0), (1.494, -0.013, 0.082, 0.081, "neck", 0.6),
                                  (1.524, -0.016, 0.077, 0.078, "neck", 1.0)):
        row = []
        for i in range(37):
            a = math.pi / 2 + 0.80 + (math.tau - 1.60) * i / 36
            open_ = smooth(min(i, 36 - i) / 9.0)
            row.append(part.vert((math.cos(a) * rx, y + math.sin(a) * ry, z - rise * (1.0 - open_) * 0.040), one(w)))
        collar.append(row)
    part.grid(collar, "coat", closed=False)
    y = _front(form, 0.0, 1.470)
    knot_y = max(y + 0.008, 0.074 * neck)
    part.blob((0, knot_y, 1.496), 0.010, 0.010, 0.012, "accent", one("chest"), 16, 10)
    for sx in (-1, 1):
        part.loft([((sx * 0.006, knot_y, 1.496), 0.0045, 0.006, one("chest")),
                   ((sx * 0.026, knot_y - 0.003, 1.499), 0.0040, 0.012, one("chest")),
                   ((sx * 0.040, knot_y - 0.009, 1.498), 0.0015, 0.008, one("chest"))], "accent", 12)
        part.loft([((sx * 0.004, knot_y + 0.001, 1.490), 0.008, 0.003, one("chest")),
                   ((sx * 0.019, knot_y - 0.001, 1.458), 0.010, 0.002, one("chest"))], "accent", 8)

DRESS_TOP = [  # Mieder: z, mitte y, rx, ry, exponent
    (1.050, 0.000, 0.110, 0.086, 2.3), (1.16, 0.004, 0.124, 0.094, 2.3), (1.27, 0.014, 0.144, 0.112, 2.3),
    (1.34, 0.008, 0.154, 0.104, 2.4), (1.40, -0.004, 0.162, 0.092, 2.6), (1.458, -0.008, 0.116, 0.076, 2.3),
    (1.495, -0.008, 0.060, 0.061, 2.0)]


def make_bodice(part, sh, torso_w):
    """Mieder des Kleids: Leib mit Bueste und Keulenaermeln, Kragen, Knopfreihe, Guertel."""
    form = jacket_form(sh, True, torso_w, DRESS_TOP)
    for sx in (-1, 1):
        form.add(ellipsoid((sx * 0.052, 0.072, 1.300), (0.052, 0.046, 0.052)), one("chest"), 0.045)
    emit(part, form, "coat", 0.0050, 5600, None, 0.55)

    def chest_w(z):
        return torso_w(Vector((0, 0, z)))
    for z in (1.12, 1.175, 1.23, 1.285, 1.34, 1.395):
        y = _front(form, 0.0, z)
        part.blob((0, y + 0.001, z), 0.0058, 0.0036, 0.0058, "accent", chest_w(z), 10, 6)
    # weisser Kragen mit zwei Spitzen und Brosche
    # hoch geschlossener Ausschnitt aus Kleiderstoff, darueber ein schmaler weisser Rand
    part.loft([((0, -0.008, 1.466), 0.066, 0.068, one("chest")), ((0, -0.007, 1.505), 0.050, 0.052, one("neck")),
               ((0, -0.007, 1.528), 0.047, 0.050, one("neck"))], "coat", 40, False, False)
    part.loft([((0, -0.007, 1.524), 0.0485, 0.0515, one("neck")), ((0, -0.007, 1.542), 0.0490, 0.0520, one("neck"))],
              "coat2", 40, False, False)
    for sx in (-1, 1):
        rows = [[(sx * (0.004 + (w - 0.004) * i / 5), z) for i in range(6)] for z, w in
                ((1.444, 0.006), (1.458, 0.030), (1.474, 0.046), (1.490, 0.048))]
        drape(part, form, "coat2", rows, chest_w(1.47), 0.0045)
    y = _front(form, 0.0, 1.478)
    part.blob((0, y + 0.006, 1.478), 0.011, 0.007, 0.013, "brass", one("chest"), 14, 8)
    part.loft([((0, 0.000, 1.052), 0.116, 0.092, torso_w, 2.3), ((0, 0.001, 1.092), 0.117, 0.093, torso_w, 2.3)],
              "accent", 48, False, False)


def _front(form, x, z):
    """Vorderste Stelle der Form bei (x, z)."""
    y = 0.30
    probe = np.array([[x, y, z]])
    while y > -0.2 and form.field(probe)[0] > 0.0:
        y -= 0.002
        probe[0, 1] = y
    return y
