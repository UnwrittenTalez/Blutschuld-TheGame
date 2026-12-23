# Erzeugt stilisierte Figuren (um 1843) mit Skelett, Gewichten, UVs und Farbkennungen als glTF.
# Aufruf: blender -b --factory-startup -P tools/asset-pipeline/figur.py -- <zielordner>
# Blender-Achsen: x = rechts, y = vorn, z = oben (glTF/Godot: vorn = -Z).
# UV = Meter auf der Flaeche, UV2.x = Farbkennung (SLOTS), Vertexfarbe = Schattierung (Lippen, Brauen ...).
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from netz import WHITE, Part, blend, bones as make_bones, catmull, export, g, one, smooth  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]


def torso_w(p):
    z = p.z
    if z < 1.02:
        return one("hips")
    if z < 1.14:
        return blend("hips", "spine", (z - 1.02) / 0.12)
    if z < 1.22:
        return one("spine")
    if z < 1.32:
        return blend("spine", "chest", (z - 1.22) / 0.10)
    return one("chest")


def skirt_w(p):
    """Schoss und Rock haengen an vier eigenen Knochen."""
    if p.z >= 0.98:
        return torso_w(p)
    k = smooth((0.98 - p.z) / 0.22)
    r = smooth((p.x + 0.09) / 0.18)
    f = smooth((p.y + 0.07) / 0.14)
    return {"hips": 1.0 - k, "skirt.FR": k * r * f, "skirt.FL": k * (1 - r) * f,
            "skirt.BR": k * r * (1 - f), "skirt.BL": k * (1 - r) * (1 - f)}


# ------------------------------------------------------------------ Kopf
HEAD = [  # z, mitte y, rx, ry, exponent
    (1.440, -0.010, 0.060, 0.060, 2.0), (1.500, -0.008, 0.051, 0.053, 2.0), (1.540, -0.004, 0.049, 0.054, 2.0),
    (1.556, 0.010, 0.049, 0.064, 2.1), (1.570, 0.010, 0.058, 0.074, 2.3), (1.592, 0.008, 0.068, 0.081, 2.4),
    (1.622, 0.006, 0.074, 0.086, 2.3), (1.655, 0.004, 0.078, 0.090, 2.2), (1.690, 0.000, 0.081, 0.093, 2.2),
    (1.720, -0.004, 0.080, 0.094, 2.2), (1.748, -0.008, 0.071, 0.085, 2.1), (1.768, -0.010, 0.050, 0.062, 2.0),
    (1.778, -0.010, 0.026, 0.032, 2.0), (1.782, -0.010, 0.004, 0.005, 2.0)]


# Gesichtstypen: Kiefer, Nase, Brauen, Kinn, Lippen, Wangen, Alter
FACES = [
    {"jaw": 1.00, "nose": 1.00, "brow": 1.0, "chin": 1.0, "lips": 1.00, "cheek": 1.0, "age": 0.0},
    {"jaw": 1.13, "nose": 1.18, "brow": 1.5, "chin": 1.4, "lips": 0.85, "cheek": 0.6, "age": 0.2},
    {"jaw": 0.89, "nose": 0.84, "brow": 0.7, "chin": 0.7, "lips": 1.20, "cheek": 1.5, "age": 0.0},
    {"jaw": 1.02, "nose": 1.25, "brow": 1.1, "chin": 1.1, "lips": 0.70, "cheek": 1.7, "age": 1.0}]


class Face:
    def __init__(self, female, variant=0):
        self.female = female
        self.v = FACES[variant]

    def bumps(self, x, z):
        """Gesichtsrelief: Verschiebung nach vorn (m)."""
        ax = abs(x)
        fem = self.female
        d = self.v["brow"] * (0.0035 if fem else 0.0065) * g(z, 1.689, 0.008) * g(ax, 0.030, 0.028)          # Brauenbogen
        d += -0.0105 * g(ax, 0.031, 0.015) * g(z, 1.668, 0.010)                             # Augenhoehle
        if 1.615 < z < 1.690:                                                               # Nase
            t = smooth((1.684 - z) / 0.050)
            amp = self.v["nose"] * (0.004 + (0.015 if fem else 0.020) * t) * smooth((z - 1.618) / 0.012) * smooth((1.690 - z) / 0.012)
            d += amp * g(x, 0.0, 0.0065 + 0.0045 * t)
        d += 0.0055 * g(ax, 0.0105, 0.0055) * g(z, 1.630, 0.0058)                           # Nasenfluegel
        d += self.v["lips"] * (0.0055 if fem else 0.0045) * g(x, 0, 0.019) * g(z, 1.607, 0.0045)             # Oberlippe
        d += self.v["lips"] * (0.0065 if fem else 0.0055) * g(x, 0, 0.016) * g(z, 1.592, 0.0050)             # Unterlippe
        d += -0.0045 * g(x, 0, 0.022) * g(z, 1.600, 0.0026)                                 # Mundspalt
        d += self.v["chin"] * (0.003 if fem else 0.006) * g(x, 0, 0.022) * g(z, 1.567, 0.010)                # Kinn
        d += 0.0035 * g(ax, 0.052, 0.018) * g(z, 1.645, 0.015)                              # Wangenknochen
        d += -0.002 * self.v["cheek"] * g(ax, 0.045, 0.016) * g(z, 1.608, 0.016)                              # Wange
        return d

    def color(self, x, z, front):
        ax = abs(x)
        c = [1.0, 1.0, 1.0]

        def mix(target, k):
            k = min(max(k, 0.0), 1.0)
            for j in range(3):
                c[j] += (target[j] - c[j]) * k

        h = hairline(Vector((x, self.front_y(x, z), z)), self.female)          # weicher Haaransatz
        mix((0.20, 0.12, 0.09), smooth((h + 0.007) / 0.009))
        if not front:
            return tuple(c)
        if not self.female:
            mix((0.80, 0.80, 0.84), g(z, 1.585, 0.028) * g(x, 0, 0.055) * 0.9)               # Bartschatten
        mix((1.0, 0.82, 0.80), g(ax, 0.048, 0.018) * g(z, 1.640, 0.016) * (0.9 if self.female else 0.4))
        lip = max(g(z, 1.606, 0.0048) * g(x, 0, 0.018), g(z, 1.592, 0.0050) * g(x, 0, 0.016))
        mix((0.72, 0.36, 0.36) if self.female else (0.82, 0.52, 0.50), smooth((lip - 0.25) / 0.4))
        mix((0.35, 0.18, 0.17), g(z, 1.600, 0.0022) * g(x, 0, 0.019))                         # Mundspalt
        arch = 1.6868 + 0.004 * g(ax, 0.036, 0.018) - 0.002 * smooth((ax - 0.040) / 0.015)
        brow = g(z, arch, 0.0030 if self.female else 0.0042) * smooth((ax - 0.010) / 0.006) * smooth((0.054 - ax) / 0.008)
        mix((0.14, 0.09, 0.07), smooth((brow - 0.3) / 0.45))
        lash = g(z, 1.6752 - 0.0035 * ((ax - 0.031) / 0.016) ** 2, 0.0021) * g(ax, 0.031, 0.015)
        mix((0.28, 0.17, 0.14), smooth((lash - 0.2) / 0.5))
        mix((1.0, 0.93, 0.93), g(ax, 0.009, 0.006) * g(z, 1.628, 0.004))
        age = self.v["age"]
        if age > 0.0:
            # Stirnfalten, Nasen-Mund-Furchen, Traenensaecke
            for zz in (1.706, 1.716):
                mix((0.66, 0.50, 0.46), age * g(z, zz, 0.0016) * g(x, 0, 0.040))
            mix((0.62, 0.46, 0.43), age * g(ax, 0.019 + (1.628 - z) * 0.45, 0.0022) * smooth((1.630 - z) / 0.008) * smooth((z - 1.590) / 0.008))
            mix((0.74, 0.62, 0.62), age * g(z, 1.657, 0.0024) * g(ax, 0.031, 0.013))
        return tuple(c)

    def point(self, a, z):
        _, cy, rx, ry, e = catmull(HEAD, z)
        rx *= 1.0 + (self.v["jaw"] - 1.0) * g(z, 1.592, 0.032)
        ca, sa = math.cos(a), math.sin(a)
        x = math.copysign(abs(ca) ** (2 / e), ca) * rx
        y = math.copysign(abs(sa) ** (2 / e), sa) * ry + cy
        front = smooth(sa * 2.0)
        y += self.bumps(x, z) * front
        return Vector((x, y, z))

    def front_y(self, x, z):
        _, cy, rx, ry, e = catmull(HEAD, z)
        rx *= 1.0 + (self.v["jaw"] - 1.0) * g(z, 1.592, 0.032)
        return cy + ry * (1 - min(abs(x) / rx, 1.0) ** e) ** (1 / e) + self.bumps(x, z)


def angles(n):
    """Winkel um den Kopf, vorn (pi/2) dichter."""
    out = []
    for k in range(n):
        u = 2.0 * k / n - 1.0
        out.append(math.pi / 2 + math.pi * (0.45 * u + 0.55 * u ** 3))
    return out


def head_w(p):
    return blend("neck", "head", smooth((p.z - 1.50) / 0.07)) if p.z > 1.48 else blend("chest", "neck", (p.z - 1.44) / 0.04)


def hairline(p, female):
    """> 0: dort waechst Haar (Meter ueber dem Haaransatz)."""
    s = p.y / max(math.hypot(p.x, p.y), 1e-4)
    if s >= 0:
        line = 1.688 + (1.738 - 1.688) * smooth(s / 0.85)
    else:
        line = 1.688 - (1.688 - (1.535 if female else 1.572)) * smooth(-s / 0.7)
    if female:
        line -= 0.062 * g(s, 0.0, 0.35)
    else:
        line -= 0.066 * g(s, 0.27, 0.10) * smooth((abs(p.x) - 0.056) / 0.012)   # Koteletten
    return p.z - line + 0.004 * math.sin(p.x * 75.0 + 1.3) * smooth(s / 0.5)


def beard(part, face, full):
    """Schnurrbart, beim Vollbart auch Kinn und Wangen: Schale ueber der Haut."""
    H = one("head")
    A = [math.pi / 2 + math.radians(d) for d in range(-72, 73, 6)]
    zs = [1.548 + i * 0.005 for i in range(17)] if full else [1.6085 + i * 0.0025 for i in range(5)]
    rows, keep_t = [], {}
    for z in zs:
        row = []
        for a in A:
            p = face.point(a, z)
            x = abs(p.x)
            if full:
                mouth = g(x, 0, 0.020) * g(z, 1.599, 0.010)
                edge = 1.6165 - 2.0 * x * x if x < 0.040 else 1.6135 + (x - 0.040) * 1.3
                t = min((edge - z) / 0.008, 1.0) - mouth * 1.6
            else:
                t = min((0.026 - x) / 0.008, (z - 1.6085) / 0.003, (1.6185 - z - x * x * 6.0) / 0.003, 1.0)
            cy = catmull(HEAD, z)[1]
            n = Vector((p.x, p.y - cy, 0.0)).normalized()
            thick = (0.010 if full else 0.0055) * t if t > 0 else -0.003
            shade = 0.80 + 0.20 * (0.5 + 0.5 * math.sin(a * 41 + z * 900))
            vi = part.vert(p + n * thick, head_w(p) if z < 1.57 else H, (shade, shade, shade))
            keep_t[vi] = t
            row.append(vi)
        rows.append(row)
    part.grid(rows, "hair", closed=False, keep=lambda q: max(keep_t[i] for i in q) > 0.0)


def make_head(part, female, bun=True, variant=0):
    face = Face(female, variant)
    zs = [1.440 + i * 0.016 for i in range(7)]
    z = 1.552
    while z < 1.699:
        zs.append(z)
        z += 0.0040
    zs += [1.700, 1.709, 1.718, 1.727, 1.737, 1.747, 1.757, 1.765, 1.772, 1.777, 1.782]
    A = angles(72)
    rows = []
    for z in zs:
        row = []
        for a in A:
            p = face.point(a, z)
            row.append(part.vert(p, head_w, face.color(p.x, z, math.sin(a) > 0.35)))
        rows.append(row)
    part.grid(rows, "skin")
    part.face(rows[-1], "skin")

    # Haar: Schale ueber demselben Kopf; unter dem Ansatz taucht sie in die Haut ein
    hz = [1.522 + i * 0.011 for i in range(8)] + [1.610 + i * 0.006 for i in range(15)] + [1.700, 1.712, 1.724, 1.736, 1.746, 1.756, 1.765, 1.773, 1.779, 1.783]
    hrows, depth = [], {}
    HA = A
    for z in hz:
        row = []
        for a in HA:
            zz = min(z, 1.782)
            p = face.point(a, zz)
            cy = catmull(HEAD, zz)[1]
            h = hairline(p, female)
            t = max(min(h / 0.016, 1.0), -1.0)
            thick = 0.008 * t if t > 0 else 0.004 * t
            if t > 0:
                top = g(p.z, 1.765, 0.035) * smooth((p.y + 0.02) / 0.08)
                thick += t * ((0.004 if female else 0.011) * top + 0.0016 * math.sin(a * 21 + p.z * 70) + (0.005 if female else 0.0))
            n = Vector((p.x, p.y - cy, max(p.z - 1.69, 0.0) * 1.4)).normalized()
            shade = 0.82 + 0.18 * (0.5 + 0.5 * math.sin(a * 33 + p.z * 40))
            vi = part.vert(p + n * thick + Vector((0, 0, max(z - 1.782, 0.0) + (0.006 if z > 1.77 else 0.0))),
                           one("head") if p.z > 1.57 else head_w(p), (shade, shade, shade))
            depth[vi] = t
            row.append(vi)
        hrows.append(row)
    part.grid(hrows, "hair", keep=lambda q: max(depth[i] for i in q) > -0.4)
    part.face(hrows[-1], "hair")

    H = one("head")
    for sx in (-1, 1):
        y = face.front_y(0.031, 1.668)
        part.blob((sx * 0.031, y - 0.0060, 1.668), 0.0132, 0.0082, 0.0064, "eyewhite", H, 12, 6)
        part.blob((sx * 0.0305, y + 0.0013, 1.668), 0.0049, 0.0018, 0.0049, "iris", H, 10, 5)
        ey = -0.008  # Ohr
        part.loft([((sx * 0.078, ey, 1.626), 0.004, 0.008, H), ((sx * 0.084, ey - 0.004, 1.645), 0.006, 0.016, H),
                   ((sx * 0.087, ey - 0.008, 1.668), 0.006, 0.019, H), ((sx * 0.082, ey - 0.008, 1.684), 0.004, 0.012, H)],
                  "skin", 10)
    if not female and variant in (1, 3):
        beard(part, face, variant == 3)
    if female and bun:  # Knoten im Nacken (offenes Haar braucht keinen)
        part.blob((0, -0.098, 1.650), 0.052, 0.040, 0.046, "hair", H, 20, 12)


# ------------------------------------------------------------------ Figur
def skeleton(female):
    sh = 0.175 if female else 0.195
    bones = {
        "hips": ((0, 0, 0.95), (0, 0, 1.08), None),
        "spine": ((0, 0, 1.08), (0, 0, 1.26), "hips"),
        "chest": ((0, 0, 1.26), (0, 0, 1.48), "spine"),
        "neck": ((0, 0, 1.48), (0, 0, 1.56), "chest"),
        "head": ((0, 0, 1.56), (0, 0, 1.78), "neck"),
    }
    for tag, x, y in (("FL", -1, 1), ("FR", 1, 1), ("BL", -1, -1), ("BR", 1, -1)):
        bones["skirt." + tag] = ((x * 0.085, y * 0.06, 0.97), (x * 0.11, y * 0.09, 0.55), "hips")
    for s, sx in (("L", -1), ("R", 1)):
        bones["upperarm." + s] = ((sx * sh, -0.005, 1.425), (sx * (sh + 0.05), -0.005, 1.14), "chest")
        bones["forearm." + s] = ((sx * (sh + 0.05), -0.005, 1.14), (sx * (sh + 0.08), 0.01, 0.875), "upperarm." + s)
        bones["hand." + s] = ((sx * (sh + 0.08), 0.01, 0.875), (sx * (sh + 0.088), 0.014, 0.800), "forearm." + s)
        bones["fingers." + s] = ((sx * (sh + 0.089), 0.014, 0.802), (sx * (sh + 0.086), 0.017, 0.735), "hand." + s)
        bones["thumb." + s] = ((sx * (sh + 0.077), 0.035, 0.857), (sx * (sh + 0.071), 0.066, 0.795), "hand." + s)
        bones["thigh." + s] = ((sx * 0.095, 0, 0.93), (sx * 0.10, 0.005, 0.51), "hips")
        bones["shin." + s] = ((sx * 0.10, 0.005, 0.51), (sx * 0.105, -0.01, 0.09), "thigh." + s)
        bones["foot." + s] = ((sx * 0.105, -0.01, 0.09), (sx * 0.105, 0.14, 0.03), "shin." + s)
    arm = make_bones(bones)
    return arm, sh


def legs_and_boots(part, female):
    k = 0.90 if female else 1.0
    for s, sx in (("L", -1), ("R", 1)):
        th, shin, ft = "thigh." + s, "shin." + s, "foot." + s
        part.loft([((sx * 0.105, -0.01, 0.11), 0.052 * k, 0.056 * k, one(shin)),
                   ((sx * 0.104, -0.012, 0.32), 0.062 * k, 0.068 * k, one(shin)),
                   ((sx * 0.102, 0.0, 0.46), 0.055 * k, 0.059 * k, one(shin)),
                   ((sx * 0.100, 0.005, 0.51), 0.058 * k, 0.062 * k, blend(shin, th, 0.5)),
                   ((sx * 0.099, 0.004, 0.57), 0.064 * k, 0.068 * k, one(th)),
                   ((sx * 0.095, 0.0, 0.76), 0.076 * k, 0.082 * k, one(th)),
                   ((sx * 0.086, -0.002, 0.90), 0.080 * k, 0.088 * k, blend(th, "hips", 0.4)),
                   ((sx * 0.072, -0.005, 0.97), 0.072 * k, 0.086 * k, one("hips"))], "pants", 20)
        part.loft([((sx * 0.105, -0.012, 0.055), 0.058 * k, 0.066 * k, one(ft)),
                   ((sx * 0.105, -0.012, 0.11), 0.058 * k, 0.063 * k, blend(ft, shin, 0.5)),
                   ((sx * 0.104, -0.012, 0.24), 0.064 * k, 0.070 * k, one(shin)),
                   ((sx * 0.104, -0.012, 0.27), 0.069 * k, 0.075 * k, one(shin)),
                   ((sx * 0.104, -0.012, 0.275), 0.060 * k, 0.065 * k, one(shin))], "leather", 20, cap_end=False)
        foot = []
        for y, rx, rz in ((-0.082, 0.016, 0.022), (-0.070, 0.042, 0.046), (-0.03, 0.053, 0.054), (0.03, 0.054, 0.046),
                          (0.09, 0.057, 0.036), (0.140, 0.050, 0.029), (0.165, 0.034, 0.021), (0.175, 0.012, 0.012)):
            foot.append(((sx * 0.105, y, rz + 0.004), rx * k, rz, one(ft), 2.5))
        part.loft(foot, "leather", 18)


def arms_and_hands(part, sh, female):
    k = 0.86 if female else 1.0
    for s, sx in (("L", -1), ("R", 1)):
        ua, fa, hand, fin, th = ("upperarm." + s, "forearm." + s, "hand." + s, "fingers." + s, "thumb." + s)

        def at(dx, y, z):
            # Frauen: Aermelkuppe unter den Kragen
            return (sx * (sh + dx), y, z - (0.034 if female and z > 1.38 else 0.0))

        # Aermel: beginnt im Rumpf, damit oben keine Kante steht
        part.loft([(at(-0.030, -0.008, 1.452), 0.012 * k, 0.020 * k, one("chest")),
                   (at(-0.012, -0.008, 1.436), 0.038 * k, 0.050 * k, blend("chest", ua, 0.3)),
                   (at(0.006, -0.006, 1.402), 0.055 * k, 0.063 * k, blend("chest", ua, 0.75)),
                   (at(0.022, -0.005, 1.340), 0.053 * k, 0.059 * k, one(ua)),
                   (at(0.041, -0.005, 1.200), 0.045 * k, 0.049 * k, one(ua)),
                   (at(0.050, -0.005, 1.140), 0.044 * k, 0.048 * k, blend(ua, fa, 0.5)),
                   (at(0.056, -0.002, 1.080), 0.044 * k, 0.047 * k, one(fa)),
                   (at(0.072, 0.006, 0.940), 0.035 * k, 0.039 * k, one(fa)),
                   (at(0.075, 0.007, 0.920), 0.042 * k, 0.046 * k, one(fa)),
                   (at(0.079, 0.009, 0.880), 0.040 * k, 0.044 * k, one(fa)),
                   (at(0.079, 0.009, 0.884), 0.028 * k, 0.032 * k, one(fa))], "coat", 20, False, False)
        part.loft([(at(0.077, 0.008, 0.900), 0.028 * k, 0.032 * k, one(fa)),
                   (at(0.081, 0.010, 0.868), 0.027 * k, 0.031 * k, one(fa))], "coat2", 16, False, False)
        # Handflaeche, Finger, Daumen
        part.loft([(at(0.079, 0.008, 0.885), 0.021 * k, 0.027 * k, blend(fa, hand, 0.6)),
                   (at(0.085, 0.012, 0.845), 0.018 * k, 0.040 * k, one(hand), 2.6),
                   (at(0.088, 0.014, 0.808), 0.016 * k, 0.043 * k, one(hand), 2.8),
                   (at(0.089, 0.014, 0.795), 0.010 * k, 0.038 * k, blend(hand, fin, 0.5), 2.8)], "skin", 16)
        for dy, ln in ((0.030, 0.062), (0.010, 0.072), (-0.010, 0.068), (-0.029, 0.052)):
            y = 0.014 + dy * k
            part.loft([(at(0.089, y, 0.805), 0.0105 * k, 0.0100 * k, blend(hand, fin, 0.3)),
                       (at(0.089, y + 0.002, 0.805 - ln * k * 0.5), 0.0095 * k, 0.0092 * k, one(fin)),
                       (at(0.085, y + 0.003, 0.805 - ln * k * 0.92), 0.0080 * k, 0.0078 * k, one(fin)),
                       (at(0.084, y + 0.003, 0.803 - ln * k), 0.0040, 0.0040, one(fin))], "skin", 8)
        part.loft([(at(0.077, 0.030, 0.860), 0.015 * k, 0.015 * k, one(hand)),
                   (at(0.073, 0.056, 0.828), 0.012 * k, 0.012 * k, one(th)),
                   (at(0.071, 0.064, 0.800), 0.009 * k, 0.009 * k, one(th)),
                   (at(0.071, 0.065, 0.793), 0.004, 0.004, one(th))], "skin", 8)


def profile_rings(table, step, w):
    """Ringe aus glatter Profiltabelle (z, y, rx, ry, exponent)."""
    z, out = table[0][0], []
    while z < table[-1][0] - 0.004:
        r = catmull(table, z)
        out.append(((0, r[1], r[0]), r[2], r[3], w, r[4]))
        z += step
    r = table[-1]
    out.append(((0, r[1], r[0]), r[2], r[3], w, r[4]))
    return out


def open_half(width, rx):
    return math.asin(min(max(width / rx, 0.001), 0.95))


def clothes_man(part, schoss):
    part.loft([((0, -0.008, 0.86), 0.075, 0.07, one("hips")), ((0, -0.006, 0.93), 0.150, 0.102, one("hips"), 2.4),
               ((0, 0.0, 1.03), 0.146, 0.098, torso_w, 2.4)], "pants")
    part.loft([((0, 0.0, 1.00), 0.148, 0.100, torso_w, 2.3), ((0, 0.006, 1.10), 0.138, 0.096, torso_w, 2.3),
               ((0, 0.004, 1.30), 0.168, 0.110, torso_w, 2.3), ((0, -0.004, 1.42), 0.170, 0.098, torso_w, 2.4),
               ((0, -0.006, 1.485), 0.075, 0.064, torso_w)], "coat2", 32)
    coat = [  # Gehrock: z, y, rx, ry, exponent
        (0.56, -0.012, 0.248, 0.178, 2.2), (0.70, -0.010, 0.232, 0.164, 2.2), (0.84, -0.008, 0.216, 0.148, 2.3),
        (0.96, -0.004, 0.190, 0.130, 2.4), (1.07, 0.002, 0.158, 0.114, 2.4), (1.16, 0.006, 0.166, 0.120, 2.4),
        (1.26, 0.008, 0.186, 0.132, 2.4), (1.34, 0.004, 0.200, 0.134, 2.5), (1.40, -0.002, 0.210, 0.122, 2.7),
        (1.445, -0.006, 0.192, 0.102, 2.6), (1.475, -0.008, 0.134, 0.090, 2.2), (1.500, -0.010, 0.080, 0.078, 2.0)]

    def gap(c, rx):
        z = c[2]
        if z > 1.14:
            return open_half((z - 1.14) * 0.25, rx)
        return open_half(max((0.93 - z) * 0.17, 0.002), rx)

    # Leib und Schoss getrennt: ohne Schoss ist es eine kurze Jacke
    rings = profile_rings(coat, 0.028, skirt_w)
    cut = next(i for i, ring in enumerate(rings) if ring[0][2] >= 0.95)
    schoss.loft(rings[:cut + 1], "coat", 56, False, False, gap)
    part.loft(rings[cut:], "coat", 56, False, False, gap)
    part.loft([((0, -0.012, 1.466), 0.092, 0.090, one("chest")), ((0, -0.016, 1.528), 0.070, 0.074, one("neck"))],
              "coat", 32, False, False, lambda c, rx: 0.85)
    for sx in (-1, 1):  # Revers und Knoepfe
        pts = [(sx * 0.008, 0.124, 1.15), (sx * 0.044, 0.140, 1.25), (sx * 0.080, 0.132, 1.35), (sx * 0.072, 0.096, 1.455)]
        part.loft([(pts[0], 0.004, 0.003, torso_w), (pts[1], 0.020, 0.005, torso_w), (pts[2], 0.030, 0.006, torso_w),
                   (pts[3], 0.010, 0.005, torso_w)], "coat", 10, col=(1.18, 1.18, 1.18))
        for z, y in ((1.11, 0.114), (1.03, 0.114)):
            part.blob((sx * 0.040, y, z), 0.010, 0.007, 0.010, "brass", torso_w(Vector((0, 0, z))), 8, 5)
    # Halsbinde
    part.loft([((0, -0.006, 1.480), 0.062, 0.064, one("neck")), ((0, -0.005, 1.505), 0.056, 0.059, one("neck")),
               ((0, -0.004, 1.526), 0.054, 0.058, one("neck"))], "accent", 32, False, False)
    part.blob((0, 0.064, 1.478), 0.028, 0.018, 0.019, "accent", one("chest"), 14, 8)
    part.loft([((0, 0.108, 1.36), 0.016, 0.006, one("chest")), ((0, 0.100, 1.41), 0.022, 0.010, one("chest")),
               ((0, 0.078, 1.47), 0.012, 0.010, one("chest"))], "accent", 12)


def clothes_woman(part):
    dress = [  # Kleid: z, y, rx, ry, exponent
        (0.085, -0.004, 0.330, 0.285, 2.0), (0.14, -0.004, 0.322, 0.276, 2.0), (0.45, -0.006, 0.268, 0.222, 2.0),
        (0.75, -0.006, 0.222, 0.172, 2.1), (0.94, -0.004, 0.176, 0.132, 2.2), (1.07, 0.000, 0.118, 0.092, 2.2),
        (1.16, 0.004, 0.130, 0.098, 2.3), (1.27, 0.020, 0.150, 0.122, 2.3), (1.34, 0.012, 0.162, 0.110, 2.5),
        (1.40, -0.002, 0.180, 0.096, 2.7), (1.445, -0.006, 0.160, 0.080, 2.5), (1.475, -0.008, 0.096, 0.072, 2.2),
        (1.500, -0.008, 0.058, 0.060, 2.0)]
    start = len(part.verts)
    part.loft(profile_rings(dress, 0.035, skirt_w), "coat", 64, False, False)
    for i in range(start, len(part.verts)):  # Falten im Rock
        p = part.verts[i]
        k = smooth((0.95 - p.z) / 0.35)
        a = math.atan2(p.y, p.x)
        f = 1.0 + 0.055 * k * math.sin(a * 16)
        p.x *= f
        p.y *= f
        shade = 1.0 - 0.18 * k * (0.5 - 0.5 * math.sin(a * 16))
        part.colors[i] = (shade, shade, shade)
    # Schultertuch-Kragen, Taillenband
    part.loft([((0, -0.004, 1.432), 0.170, 0.096, torso_w, 2.4), ((0, -0.006, 1.466), 0.122, 0.086, torso_w, 2.3),
               ((0, -0.008, 1.486), 0.082, 0.074, torso_w, 2.1), ((0, -0.008, 1.505), 0.061, 0.063, torso_w)],
              "coat2", 40, False, False)
    part.loft([((0, 0.000, 1.055), 0.123, 0.097, torso_w, 2.2), ((0, 0.001, 1.095), 0.124, 0.097, torso_w, 2.2)],
              "accent", 40, False, False)
    part.blob((0, 0.076, 1.470), 0.016, 0.010, 0.020, "accent", one("chest"), 12, 7)


def cap_flat(part):
    """Schirmmuetze."""
    H = one("head")
    part.loft([((0, -0.008, 1.728), 0.096, 0.110, H), ((0, -0.010, 1.765), 0.098, 0.112, H),
               ((0, -0.014, 1.792), 0.112, 0.126, H), ((0, -0.016, 1.806), 0.070, 0.080, H),
               ((0, -0.016, 1.812), 0.012, 0.014, H)], "coat", 32)
    part.loft([((0, 0.082, 1.731), 0.070, 0.050, H), ((0, 0.084, 1.737), 0.066, 0.052, H)], "leather", 24)


def shako(part):
    """Tschako der Wachen: hoher Hut mit Schirm, Band und Messingschild."""
    H = one("head")
    part.loft([((0, -0.008, 1.730), 0.096, 0.110, H), ((0, -0.010, 1.82), 0.100, 0.114, H),
               ((0, -0.012, 1.895), 0.108, 0.122, H), ((0, -0.012, 1.904), 0.092, 0.106, H)], "coat", 32)
    part.loft([((0, -0.008, 1.737), 0.099, 0.113, H), ((0, -0.009, 1.760), 0.099, 0.113, H)], "leather", 32, False, False)
    part.loft([((0, 0.084, 1.728), 0.068, 0.052, H), ((0, 0.087, 1.735), 0.062, 0.054, H)], "leather", 24)
    part.blob((0, 0.107, 1.825), 0.026, 0.008, 0.032, "brass", H, 14, 8)


def armband(part, sh, female):
    ua = one("upperarm.L")
    part.loft([((-(sh + 0.030), -0.005, 1.255), 0.053, 0.058, ua), ((-(sh + 0.042), -0.005, 1.190), 0.051, 0.056, ua)],
              "accent", 20, False, False)


def shawl(part):
    """Schultertuch mit Zipfel im Ruecken."""
    part.loft([((0, -0.004, 1.300), 0.228, 0.140, torso_w, 2.6), ((0, -0.004, 1.385), 0.224, 0.128, torso_w, 2.6),
               ((0, -0.006, 1.450), 0.186, 0.102, torso_w, 2.5), ((0, -0.008, 1.492), 0.092, 0.084, torso_w, 2.1),
               ((0, -0.008, 1.515), 0.066, 0.068, torso_w)], "coat", 48, False, False,
              lambda c, rx: open_half(max((1.47 - c[2]) * 0.55, 0.004), rx))
    part.loft([((0, -0.135, 1.33), 0.120, 0.006, torso_w), ((0, -0.150, 1.20), 0.060, 0.005, torso_w),
               ((0, -0.150, 1.10), 0.006, 0.004, torso_w)], "coat", 20)


def long_hair(part):
    """Offenes Haar bis zwischen die Schultern: gewellte Straehnen mit Schattenfurchen, Spitzen ungleich lang."""
    # z, mitte y, halbe Breite, halbe Tiefe
    prof = [(1.700, -0.070, 0.070, 0.035), (1.660, -0.084, 0.080, 0.034), (1.620, -0.092, 0.084, 0.033),
            (1.580, -0.092, 0.082, 0.031), (1.540, -0.092, 0.086, 0.030), (1.500, -0.100, 0.092, 0.029),
            (1.460, -0.108, 0.096, 0.028), (1.415, -0.120, 0.090, 0.025), (1.370, -0.128, 0.080, 0.022),
            (1.335, -0.128, 0.060, 0.016), (1.300, -0.128, 0.040, 0.010)]
    rows, n = [], 56
    for k, (z, y, rx, ry) in enumerate(prof):
        w = one("head") if z > 1.57 else blend("neck", "head", 0.5) if z > 1.50 else one("chest")
        row = []
        for i in range(n):
            a = math.tau * i / n
            strand = math.sin(a * 13 + 2.2 * math.sin(z * 23.0))
            bulge = 1.0 + 0.11 * strand
            tip = 0.030 * max(math.sin(a * 7 + 1.0), 0.0) if k >= len(prof) - 2 else 0.0
            shade = 0.74 + 0.26 * (0.5 + 0.5 * strand)
            row.append(part.vert((math.cos(a) * rx * bulge, y + math.sin(a) * ry * bulge, z - tip), w, (shade, shade, shade)))
        rows.append(row)
    part.grid(rows, "hair")
    part.face(rows[-1], "hair")
    part.face(list(reversed(rows[0])), "hair")


def hat_man(part):
    H = one("head")
    part.loft([((0, -0.006, 1.738), 0.146, 0.152, H), ((0, -0.006, 1.745), 0.150, 0.156, H),
               ((0, -0.006, 1.752), 0.140, 0.146, H)], "coat", 32)
    part.loft([((0, -0.008, 1.748), 0.094, 0.108, H), ((0, -0.010, 1.84), 0.088, 0.101, H),
               ((0, -0.012, 1.928), 0.098, 0.111, H), ((0, -0.012, 1.936), 0.090, 0.103, H)], "coat", 32)
    part.loft([((0, -0.008, 1.752), 0.0975, 0.1115, H), ((0, -0.009, 1.785), 0.0955, 0.109, H)], "leather", 32, False, False)


def hat_woman(part):
    """Schute: eine Haube vom Nacken bis zur Krempe um das Gesicht."""
    H = one("head")
    depth = [(-0.158, 0.022), (-0.140, 0.075), (-0.095, 0.114), (-0.035, 0.130), (0.030, 0.134), (0.075, 0.140),
             (0.102, 0.152)]
    rows = []
    for y, r in depth:
        row = []
        for i in range(37):
            a = math.radians(-38 + 256 * i / 36)
            shade = 0.9 if y > 0.09 else 1.0
            row.append(part.vert((math.cos(a) * r * 0.92, y, 1.668 + math.sin(a) * r * 1.06), H, (shade, shade, shade)))
        rows.append(row)
    part.grid(rows, "coat", closed=False)
    part.loft([((0, -0.158, 1.668), 0.022, 0.022, H), ((0, -0.166, 1.668), 0.004, 0.004, H)], "coat", 16)
    for sx in (-1, 1):  # Kinnbaender
        part.loft([((sx * 0.100, 0.040, 1.590), 0.010, 0.003, H), ((sx * 0.052, 0.052, 1.535), 0.009, 0.003, H),
                   ((sx * 0.004, 0.066, 1.520), 0.008, 0.004, H)], "accent", 8)


# heldin: Johanne in der Dienstjacke der Gasgesellschaft (UE PlayerLook)
for female, name, service in ((False, "mann", False), (True, "frau", False), (True, "heldin", True)):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arm, sh = skeleton(female)
    mat = bpy.data.materials.new("figur")
    body = Part("figur")
    legs_and_boots(body, female)
    arms_and_hands(body, sh, female)
    parts = {}

    def part(label):
        parts[label] = Part(label)
        return parts[label]

    for variant in range(len(FACES)):
        make_head(part("kopf%d" % variant), female, not service, variant)
    armband(part("binde"), sh, female)
    if service:
        first = len(body.verts)
        clothes_man(body, part("schoss"))
        for piece, begin in ((body, first), (parts["schoss"], 0)):
            for v in piece.verts[begin:]:
                v.x *= 0.90
        cap_flat(part("muetze"))
        long_hair(part("langhaar"))
    elif female:
        clothes_woman(body)
        hat_woman(part("haube"))
        shawl(part("tuch"))
        long_hair(part("langhaar"))
    else:
        clothes_man(body, part("schoss"))
        hat_man(part("hut"))
        cap_flat(part("muetze"))
        shako(part("tschako"))
    tris = 0
    for piece in [body, *parts.values()]:
        ob = piece.build(arm, mat)
        tris += sum(len(p.vertices) - 2 for p in ob.data.polygons)
    path = os.path.join(OUT, name + ".glb")
    export(path)
    print("FIGUR", path, "dreiecke", tris)
