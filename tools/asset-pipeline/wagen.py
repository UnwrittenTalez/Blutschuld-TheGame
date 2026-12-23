# Erzeugt Droschke, Fuhrwerk und Speichenrad als glTF. Pferd: tiere.py, Kutscher: figur.py.
# Aufruf: blender -b --factory-startup -P tools/asset-pipeline/wagen.py -- <zielordner>
# Ursprung = Wagenmitte am Boden, +y = vorn (Pferd bei y = 2.25). Ohne Skelett.
# Farbkennungen: coat = Lack, pants = Holz, leather = Leder/Eisen, brass, iris = Glas, coat2 = Sackleinen.
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from netz import Part, bones, export, one  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
W = one("body")


def rounded(p, x, y, rings, slot, e=6.0, seg=40):
    """Abgerundeter Kasten: rings = (z, halbbreite, halblaenge, y-versatz)."""
    p.loft([((x, y + dy, z), rx, ry, W, e) for z, rx, ry, dy in rings], slot, seg)


def box(p, c, sx, sy, sz, slot):
    b = min(sx, sy, sz) * 0.18
    x, y, z = c
    hx, hy, hz = sx / 2, sy / 2, sz / 2
    rounded(p, x, y, [(z - hz, hx - b, hy - b, 0), (z - hz + b, hx, hy, 0), (z + hz - b, hx, hy, 0),
                      (z + hz, hx - b, hy - b, 0)], slot, 12.0, 24)


def rod(p, pts, r, slot, seg=8):
    p.loft([(pt, r, r, W) for pt in pts], slot, seg)


def lantern(p, x, y, z):
    lantern_light(p, x, y, z)
    rounded(p, x, y, [(z - 0.11, 0.035, 0.035, 0), (z - 0.09, 0.065, 0.065, 0)], "brass", 4.0, 12)
    rounded(p, x, y, [(z + 0.08, 0.075, 0.075, 0), (z + 0.11, 0.05, 0.05, 0), (z + 0.15, 0.015, 0.015, 0)], "brass", 4.0, 12)
    for sx in (-1, 1):
        for sy in (-1, 1):
            rod(p, [(x + sx * 0.055, y + sy * 0.055, z - 0.09), (x + sx * 0.055, y + sy * 0.055, z + 0.08)], 0.008, "brass", 6)


def lantern_light(p, x, y, z):
    rounded(p, x, y, [(z - 0.085, 0.042, 0.042, 0), (z + 0.075, 0.042, 0.042, 0)], "flame", 4.0, 12)


def harness(p):
    """Deichseln, Kummet, Straenge und Zuegel zum Pferd."""
    for sx in (-1, 1):
        rod(p, [(sx * 0.40, 0.85, 0.80), (sx * 0.40, 1.60, 0.98), (sx * 0.36, 2.40, 1.12), (sx * 0.30, 2.85, 1.18)], 0.028, "pants")
        rod(p, [(sx * 0.02, 0.98, 2.02), (sx * 0.14, 1.90, 1.75), (sx * 0.13, 2.75, 1.82), (sx * 0.07, 3.45, 1.72)],
            0.008, "leather", 6)
        rod(p, [(sx * 0.34, 2.78, 1.16), (sx * 0.30, 2.30, 1.28), (sx * 0.34, 1.20, 1.00)], 0.014, "leather", 6)
    ring = []
    for i in range(17):
        a = 2 * math.pi * i / 16
        ring.append((math.cos(a) * 0.25, 2.74 + math.sin(a) * 0.07, 1.36 + math.sin(a) * 0.34))
    rod(p, ring, 0.040, "leather", 8)
    rounded(p, 0, 2.30, [(1.43, 0.12, 0.10, 0), (1.52, 0.13, 0.13, 0), (1.56, 0.05, 0.08, 0)], "leather", 3.0, 16)


def undercarriage(p):
    for y, z in ((-0.95, 0.60), (0.62, 0.43)):
        rod(p, [(-0.80, y, z), (0.80, y, z)], 0.035, "leather")
        for sx in (-1, 1):  # Blattfedern
            rod(p, [(sx * 0.52, y - 0.28, z + 0.22), (sx * 0.52, y - 0.14, z + 0.10), (sx * 0.52, y, z + 0.05),
                    (sx * 0.52, y + 0.14, z + 0.10), (sx * 0.52, y + 0.28, z + 0.22)], 0.018, "leather", 6)
    for sx in (-1, 1):
        rod(p, [(sx * 0.45, -1.10, 0.80), (sx * 0.45, 0.85, 0.80)], 0.035, "leather")


def seat(p):
    """Kutschbock: Sitzflaeche bei z = 1.73, Trittbrett davor."""
    box(p, (0, 0.82, 1.69), 0.95, 0.40, 0.08, "leather")
    box(p, (0, 0.62, 1.86), 0.95, 0.06, 0.30, "pants")
    box(p, (0, 1.28, 1.24), 0.85, 0.36, 0.05, "pants")
    box(p, (0, 1.47, 1.34), 0.85, 0.05, 0.20, "leather")
    for sx in (-1, 1):
        rod(p, [(sx * 0.40, 0.75, 1.66), (sx * 0.40, 0.80, 1.20), (sx * 0.40, 0.85, 0.80)], 0.025, "leather")
        rod(p, [(sx * 0.40, 1.28, 1.22), (sx * 0.40, 0.86, 1.00)], 0.022, "leather")


def droschke(p):
    cy = -0.40
    rounded(p, 0, cy, [(0.80, 0.42, 0.50, 0), (0.88, 0.56, 0.70, 0), (1.05, 0.66, 0.86, 0), (1.30, 0.68, 0.93, 0),
                       (1.38, 0.68, 0.93, 0)], "coat")
    rounded(p, 0, cy, [(1.36, 0.695, 0.945, 0), (1.42, 0.695, 0.945, 0)], "brass")
    rounded(p, 0, cy, [(1.40, 0.66, 0.91, 0), (2.02, 0.66, 0.90, 0), (2.12, 0.65, 0.89, 0)], "coat")
    rounded(p, 0, cy, [(2.10, 0.74, 0.99, 0), (2.14, 0.75, 1.00, 0), (2.20, 0.66, 0.92, 0), (2.25, 0.36, 0.60, 0)],
            "leather")
    for sx in (-1, 1):
        for y in (cy - 0.62, cy, cy + 0.62):  # Fenster mit Rahmen
            box(p, (sx * 0.655, y, 1.72), 0.03, 0.46, 0.46, "leather")
            box(p, (sx * 0.668, y, 1.72), 0.02, 0.38, 0.38, "flame" if y == cy + 0.62 else "iris")
        for y in (cy - 0.27, cy + 0.27):  # Tuerfugen
            box(p, (sx * 0.682, y, 1.12), 0.012, 0.022, 0.56, "leather")
        box(p, (sx * 0.70, cy + 0.17, 1.28), 0.03, 0.10, 0.025, "brass")
        box(p, (sx * 0.74, cy, 0.62), 0.16, 0.36, 0.03, "leather")  # Tritt
        rod(p, [(sx * 0.68, cy, 0.62), (sx * 0.55, cy, 0.90)], 0.015, "leather", 6)
        lantern(p, sx * 0.76, cy + 0.93, 1.72)
    for y in (cy - 0.915, cy + 0.915):
        box(p, (0, y, 1.74), 0.60, 0.02, 0.34, "iris")


def fuhrwerk(p):
    lantern(p, 0.62, 0.86, 1.62)
    rod(p, [(0.55, 0.84, 0.95), (0.62, 0.86, 1.50)], 0.012, "leather", 6)
    box(p, (0, -0.30, 0.90), 1.30, 2.30, 0.07, "pants")
    for sx in (-1, 1):
        for z in (1.04, 1.24):
            box(p, (sx * 0.66, -0.30, z), 0.05, 2.30, 0.15, "pants")
        for y in (-1.40, -0.30, 0.80):
            box(p, (sx * 0.695, y, 1.12), 0.05, 0.08, 0.50, "leather")
    for y in (-1.44, 0.84):
        box(p, (0, y, 1.14), 1.30, 0.05, 0.36, "pants")
    for x, y in ((-0.30, -1.05), (0.28, -0.60)):  # Faesser
        prof = [(0.94, 0.22), (1.05, 0.26), (1.27, 0.29), (1.49, 0.26), (1.60, 0.22)]
        p.loft([((x, y, z), r, r, W) for z, r in prof], "pants", 18)
        for z in (1.03, 1.14, 1.40, 1.51):
            r = 0.262 if z in (1.03, 1.51) else 0.282
            p.loft([((x, y, z - 0.018), r, r, W), ((x, y, z + 0.018), r, r, W)], "leather", 18, False, False)
    for x, y, h in ((-0.30, 0.00, 0.42), (0.32, 0.22, 0.36), (0.02, 0.38, 0.30)):  # Saecke
        rounded(p, x, y, [(0.94, 0.17, 0.15, 0), (1.02, 0.24, 0.21, 0), (0.94 + h * 0.7, 0.20, 0.17, 0),
                          (0.94 + h, 0.07, 0.06, 0), (0.98 + h, 0.09, 0.08, 0)], "coat2", 2.4, 18)


def wheel():
    """Rad in der y-z-Ebene, Halbmesser 0.5, Achse entlang x."""
    p = Part("rad")
    n, m = 40, 8

    def torus(radius, rx, rr, slot):
        rows = []
        for i in range(n + 1):
            a = 2 * math.pi * i / n
            d = Vector((0, math.cos(a), math.sin(a)))
            rows.append([p.vert(d * (radius + rr * math.cos(2 * math.pi * k / m)) + Vector((rx * math.sin(2 * math.pi * k / m), 0, 0)), W)
                         for k in range(m)])
        p.grid(rows, slot)

    torus(0.485, 0.030, 0.016, "leather")
    torus(0.448, 0.028, 0.026, "coat")
    for i in range(12):
        a = 2 * math.pi * i / 12
        d = Vector((0, math.cos(a), math.sin(a)))
        p.loft([(tuple(d * 0.06), 0.022, 0.022, W), (tuple(d * 0.25), 0.017, 0.017, W), (tuple(d * 0.44), 0.019, 0.019, W)],
               "coat", 6, False, False)
    for x0, x1, r, slot in ((-0.07, 0.07, 0.078, "coat"), (0.07, 0.11, 0.038, "brass")):
        p.loft([((x0, 0, 0), r, r, W), ((x1, 0, 0), r, r, W)], slot, 14)
        if slot == "coat":
            continue
    return p


for name, build in (("droschke", droschke), ("fuhrwerk", fuhrwerk), ("rad", None)):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new("figur")
    arm = bones({"body": ((0, 0, 0), (0, 0, 0.5), None)})
    if build:
        part = Part(name)
        undercarriage(part)
        seat(part)
        harness(part)
        build(part)
    else:
        part = wheel()
    ob = part.build(arm, mat)
    ob.parent = None
    ob.modifiers.clear()
    ob.vertex_groups.clear()
    bpy.data.objects.remove(arm)
    export(os.path.join(OUT, name + ".glb"))
    print("WAGEN", name, sum(len(f.vertices) - 2 for f in ob.data.polygons))
