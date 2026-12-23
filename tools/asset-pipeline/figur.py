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
import koerper  # noqa: E402
from koerper import FACES, make_head  # noqa: E402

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


def coat_tails(schoss):
    """Schoss des Gehrocks unterhalb der Taille, mit Falten im Ruecken."""
    coat = [  # z, y, rx, ry, exponent
        (0.56, -0.012, 0.236, 0.170, 2.2), (0.70, -0.010, 0.222, 0.158, 2.2), (0.84, -0.008, 0.208, 0.144, 2.3),
        (0.95, -0.004, 0.192, 0.132, 2.4), (0.985, -0.003, 0.1865, 0.127, 2.4)]
    rings = profile_rings(coat, 0.028, skirt_w)
    begin = len(schoss.verts)
    schoss.loft(rings, "coat", 72, False, False, lambda c, rx: open_half(max((0.95 - c[2]) * 0.20, 0.002), rx))
    for i in range(begin, len(schoss.verts)):
        p = schoss.verts[i]
        k = smooth((0.95 - p.z) / 0.25)
        a = math.atan2(p.y, p.x)
        fold = math.sin(a * 11 + 1.3 * math.sin(a * 3))
        back = smooth(-math.sin(a) * 1.5 + 0.4)
        p.x *= 1.0 + 0.05 * k * fold * back
        p.y *= 1.0 + 0.07 * k * fold * back
        shade = 1.0 - 0.22 * k * back * (0.5 - 0.5 * fold)
        schoss.colors[i] = (shade, shade, shade)


def dress_skirt(part):
    """Weiter Rock ab der Taille mit tiefen, unregelmaessigen Falten."""
    dress = [  # z, y, rx, ry, exponent
        (0.075, -0.004, 0.318, 0.276, 2.0), (0.14, -0.004, 0.312, 0.268, 2.0), (0.45, -0.006, 0.262, 0.218, 2.0),
        (0.75, -0.006, 0.214, 0.166, 2.1), (0.94, -0.004, 0.170, 0.128, 2.2), (1.062, 0.000, 0.113, 0.089, 2.3)]
    start = len(part.verts)
    part.loft(profile_rings(dress, 0.030, skirt_w), "coat", 120, False, False)
    for i in range(start, len(part.verts)):
        p = part.verts[i]
        k = smooth((1.02 - p.z) / 0.55)
        a = math.atan2(p.y, p.x)
        fold = math.sin(a * 15 + 1.6 * math.sin(a * 4) + p.z * 1.5)
        fold = math.copysign(abs(fold) ** 0.7, fold)
        gather = math.sin(a * 41) * 0.012 * smooth((p.z - 0.90) / 0.12)
        f = 1.0 + 0.075 * k * fold + gather
        p.x *= f
        p.y *= f
        shade = 1.0 - 0.26 * min(k * 1.6, 1.0) * (0.5 - 0.5 * fold)
        part.colors[i] = (shade, shade, shade)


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
    depth = [(-0.142, 0.020), (-0.128, 0.068), (-0.090, 0.099), (-0.038, 0.109), (0.014, 0.111), (0.048, 0.114),
             (0.068, 0.121)]
    rows = []
    for y, r in depth:
        row = []
        for i in range(37):
            a = math.radians(-38 + 256 * i / 36)
            shade = 0.9 if y > 0.06 else 1.0
            row.append(part.vert((math.cos(a) * r * 0.92, y, 1.668 + math.sin(a) * r * 1.06), H, (shade, shade, shade)))
        rows.append(row)
    part.grid(rows, "coat", closed=False)
    part.loft([((0, -0.142, 1.668), 0.020, 0.020, H), ((0, -0.150, 1.668), 0.004, 0.004, H)], "coat", 16)
    for sx in (-1, 1):  # Kinnbaender
        part.loft([((sx * 0.100, 0.040, 1.590), 0.010, 0.003, H), ((sx * 0.052, 0.052, 1.535), 0.009, 0.003, H),
                   ((sx * 0.004, 0.066, 1.520), 0.008, 0.004, H)], "accent", 8)


# heldin: Johanne in der Dienstjacke der Gasgesellschaft (UE PlayerLook)
for female, name, service in [m for m in ((False, "mann", False), (True, "frau", False), (True, "heldin", True))
                              if len(sys.argv) <= sys.argv.index("--") + 2 or m[1] in sys.argv]:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    arm, sh = skeleton(female)
    mat = bpy.data.materials.new("figur")
    body = Part("figur")
    parts = {}

    def part(label):
        parts[label] = Part(label)
        return parts[label]

    koerper.make_boots(body, female)
    koerper.make_hands(body, sh, female)
    for variant in range(len(FACES)):
        make_head(part("kopf%d" % variant), female, not service, variant)
    armband(part("binde"), sh, female)
    if service:
        first = len(body.verts)
        koerper.make_trousers(body, female, torso_w)
        koerper.make_coat(body, sh, torso_w, 0.76)
        for piece, begin in ((body, first),):
            for v in piece.verts[begin:]:
                v.x *= 0.90
        cap_flat(part("muetze"))
        long_hair(part("langhaar"))
    elif female:
        koerper.make_bodice(body, sh, torso_w)
        dress_skirt(body)
        hat_woman(part("haube"))
        shawl(part("tuch"))
        long_hair(part("langhaar"))
    else:
        koerper.make_trousers(body, female, torso_w)
        koerper.make_coat(body, sh, torso_w)
        coat_tails(part("schoss"))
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
