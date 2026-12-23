# Erzeugt Waffen und getragene Dinge als glTF (ohne Skelett).
# Aufruf: blender -b --factory-startup -P tools/asset-pipeline/geraete.py -- <zielordner>
# Ursprung = Griffpunkt der Hand. Waffen: Klinge entlang +y. Getragenes: haengt (-z) oder steht (+z).
import math
import os
import sys

import bpy

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from netz import Part, export, one  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
W = one("body")


def tube(p, pts, slot, seg=10):
    """pts: (x, y, z, halbmesser_u, halbmesser_v)."""
    p.loft([((x, y, z), a, b, W) for x, y, z, a, b in pts], slot, seg)


def ball(p, c, r, slot):
    p.blob(c, r, r, r, slot, W, 12, 8)


def blade(p, pts, slot="steel"):
    """Flache Klinge entlang y: (y, z, halbe_dicke, halbe_breite)."""
    p.loft([((0, y, z), t, w, W, 1.4) for y, z, t, w in pts], slot, 8)


def stockdegen(p):
    tube(p, [(0, -0.09, 0, 0.015, 0.015), (0, 0.13, 0, 0.013, 0.013)], "pants")
    ball(p, (0, -0.10, 0), 0.024, "steel")
    tube(p, [(0, 0.128, 0, 0.017, 0.017), (0, 0.150, 0, 0.017, 0.017)], "steel")
    blade(p, [(0.15, 0, 0.0035, 0.008), (0.60, 0, 0.003, 0.0065), (0.97, 0, 0.001, 0.001)])


def saebel(p):
    tube(p, [(0, -0.07, 0, 0.015, 0.019), (0, 0.0, 0, 0.017, 0.022), (0, 0.07, 0, 0.015, 0.019)], "leather", 12)
    ball(p, (0, -0.08, 0), 0.020, "brass")
    tube(p, [(0, 0.075, -0.035, 0.006, 0.010), (0, 0.080, 0.0, 0.008, 0.014), (0, 0.085, 0.035, 0.005, 0.008)], "brass")
    tube(p, [(0, 0.080, -0.035, 0.005, 0.005), (0, 0.050, -0.066, 0.005, 0.005), (0, -0.015, -0.072, 0.005, 0.005),
             (0, -0.070, -0.050, 0.005, 0.005), (0, -0.082, -0.010, 0.005, 0.005)], "brass", 8)
    blade(p, [(0.08, 0.0, 0.004, 0.017), (0.30, 0.004, 0.0038, 0.017), (0.52, 0.016, 0.0035, 0.016),
              (0.72, 0.038, 0.003, 0.014), (0.86, 0.062, 0.002, 0.010), (0.93, 0.080, 0.0005, 0.001)])


def dolch(p):
    tube(p, [(0, -0.05, 0, 0.012, 0.016), (0, 0.0, 0, 0.014, 0.018), (0, 0.05, 0, 0.012, 0.015)], "pants", 12)
    ball(p, (0, -0.062, 0), 0.016, "brass")
    tube(p, [(-0.042, 0.058, 0, 0.007, 0.008), (0.0, 0.058, 0, 0.010, 0.010), (0.042, 0.058, 0, 0.007, 0.008)], "brass", 8)
    blade(p, [(0.066, 0, 0.004, 0.015), (0.17, 0, 0.0035, 0.013), (0.25, 0, 0.002, 0.008), (0.30, 0, 0.0005, 0.001)])


def totschlaeger(p):
    tube(p, [(0, -0.01, 0, 0.018, 0.018), (0, 0.10, 0, 0.016, 0.016), (0, 0.27, 0, 0.014, 0.014)], "leather", 12)
    for y in (0.0, 0.05, 0.10):
        tube(p, [(0, y - 0.006, 0, 0.021, 0.021), (0, y + 0.006, 0, 0.021, 0.021)], "leather", 12)
    p.blob((0, 0.31, 0), 0.034, 0.046, 0.034, "leather", W, 14, 10)


def hammer(p):
    tube(p, [(0, -0.07, 0, 0.019, 0.022), (0, 0.10, 0, 0.016, 0.019), (0, 0.66, 0, 0.018, 0.022)], "pants", 12)
    p.loft([((0, 0.66, -0.115), 0.040, 0.040, W, 6.0), ((0, 0.66, -0.095), 0.052, 0.052, W, 6.0),
            ((0, 0.66, 0.08), 0.052, 0.052, W, 6.0), ((0, 0.66, 0.115), 0.030, 0.030, W, 4.0)], "leather", 16)
    p.loft([((0, 0.66, -0.122), 0.038, 0.038, W, 6.0), ((0, 0.66, -0.112), 0.043, 0.043, W, 6.0)], "steel", 16)


def pistole(p):
    tube(p, [(0, 0.02, 0.055, 0.015, 0.015), (0, 0.28, 0.055, 0.012, 0.012), (0, 0.29, 0.055, 0.014, 0.014),
             (0, 0.295, 0.055, 0.007, 0.007)], "leather", 14)
    tube(p, [(0, -0.01, 0.038, 0.014, 0.018), (0, 0.10, 0.038, 0.012, 0.015), (0, 0.22, 0.040, 0.008, 0.009)], "pants", 12)
    tube(p, [(0, -0.01, 0.040, 0.017, 0.022), (0, -0.035, 0.012, 0.015, 0.022), (0, -0.060, -0.030, 0.016, 0.024),
             (0, -0.082, -0.078, 0.019, 0.026)], "pants", 12)
    ball(p, (0, -0.088, -0.092), 0.022, "brass")
    tube(p, [(0.017, 0.0, 0.045, 0.004, 0.014), (0.017, 0.07, 0.045, 0.004, 0.014)], "brass", 8)
    tube(p, [(0.017, -0.005, 0.055, 0.004, 0.006), (0.017, -0.025, 0.088, 0.004, 0.005), (0.017, -0.012, 0.102, 0.004, 0.009)], "steel", 8)
    tube(p, [(0, 0.015, 0.030, 0.003, 0.003), (0, 0.040, 0.005, 0.003, 0.003), (0, 0.000, 0.000, 0.003, 0.003),
             (0, -0.028, 0.018, 0.003, 0.003)], "brass", 6)


def lamp_body(p, cz, r, h, glass):
    """Laternengehaeuse um (0, 0, cz): Boden, Scheiben, Streben, Dach."""
    for z0, r0, z1, r1 in ((cz - h / 2 - 0.02, r * 0.7, cz - h / 2, r * 1.15), (cz + h / 2, r * 1.2, cz + h / 2 + 0.05, r * 0.35)):
        p.loft([((0, 0, z0), r0, r0, W, 5.0), ((0, 0, z1), r1, r1, W, 5.0)], "brass", 16)
    p.loft([((0, 0, cz - h / 2), r * 0.88, r * 0.88, W, 5.0), ((0, 0, cz + h / 2), r * 0.88, r * 0.88, W, 5.0)], glass, 16)
    for sx in (-1, 1):
        for sy in (-1, 1):
            tube(p, [(sx * r * 0.74, sy * r * 0.74, cz - h / 2, 0.006, 0.006), (sx * r * 0.74, sy * r * 0.74, cz + h / 2, 0.006, 0.006)], "brass", 6)


def bail(p, r, z_low, z_top=0.0):
    """Buegel vom Rand bis in die Hand."""
    pts = []
    for i in range(9):
        a = math.pi * i / 8
        pts.append((math.cos(a) * r, 0, z_low + math.sin(a) * (z_top - z_low), 0.005, 0.005))
    tube(p, pts, "leather", 6)


def laterne(p):
    lamp_body(p, -0.17, 0.062, 0.13, "flame")
    bail(p, 0.05, -0.055)


def blendlaterne(p):
    """Blendlicht der Lichtwache: Trommel mit Linse nach vorn."""
    tube(p, [(0, -0.07, -0.14, 0.075, 0.075), (0, 0.07, -0.14, 0.075, 0.075)], "leather", 20)
    tube(p, [(0, 0.065, -0.14, 0.082, 0.082), (0, 0.095, -0.14, 0.082, 0.082)], "brass", 20)
    p.blob((0, 0.095, -0.14), 0.062, 0.018, 0.062, "flame", W, 20, 8)
    tube(p, [(0, -0.01, -0.07, 0.022, 0.022), (0, -0.01, -0.03, 0.028, 0.028)], "leather", 12)
    bail(p, 0.05, -0.07)


def stange(p):
    """Stange des Laternenanzuenders mit Docht."""
    tube(p, [(0, 0, -0.55, 0.016, 0.016), (0, 0, 1.45, 0.012, 0.012)], "pants", 10)
    tube(p, [(0, 0, 1.45, 0.022, 0.022), (0, 0, 1.53, 0.028, 0.028)], "brass", 12)
    tube(p, [(0, 0, 1.53, 0.010, 0.010), (0, 0.02, 1.58, 0.006, 0.006)], "leather", 8)
    ball(p, (0, 0.022, 1.60), 0.022, "flame")


def schirm(p):
    """Wachstuchschirm, 1,05 m, Rand 78 cm ueber der Hand."""
    n, rows = 64, []
    for t in (0.0, 0.22, 0.45, 0.68, 0.86, 1.0):  # von der Spitze zum Rand
        row = []
        for k in range(n):
            a = 2 * math.pi * k / n
            rib = abs(math.cos(a * 4))                       # acht Speichen
            r = 0.54 * math.sin(t * math.pi / 2) ** 0.9 * (1.0 - 0.07 * t * (1.0 - rib))
            z = 1.02 - 0.25 * t ** 1.8 + 0.018 * t * (1.0 - rib)
            shade = 0.75 + 0.25 * rib
            row.append(p.vert((math.cos(a) * r, math.sin(a) * r, z), W, (shade, shade, shade)))
        rows.append(row)
    p.grid(rows, "coat")
    tube(p, [(0, 0, -0.14, 0.010, 0.010), (0, 0, 1.09, 0.008, 0.008)], "pants", 8)
    tube(p, [(0, 0, -0.14, 0.014, 0.014), (0, 0.015, -0.19, 0.015, 0.015), (0, 0.055, -0.19, 0.015, 0.015),
             (0, 0.070, -0.15, 0.013, 0.013)], "pants", 10)
    for k in range(8):
        a = 2 * math.pi * k / 8
        ball(p, (math.cos(a) * 0.54, math.sin(a) * 0.54, 0.77), 0.010, "brass")
        tube(p, [(0, 0, 0.66, 0.003, 0.003), (math.cos(a) * 0.30, math.sin(a) * 0.30, 0.89, 0.003, 0.003)], "leather", 5)


def weave(p, z0, z1, r0, r1, slot, seg, n, amp):
    rows = []
    for i in range(n + 1):
        t = i / n
        r = r0 + (r1 - r0) * t
        row = []
        for k in range(seg):
            a = 2 * math.pi * k / seg
            d = amp * (1 if (k + i) % 2 == 0 else -1)
            shade = 0.8 if (k + i) % 2 else 1.1
            row.append(p.vert((math.cos(a) * (r + d), math.sin(a) * (r + d) * 0.8, z0 + (z1 - z0) * t), W, (shade, shade, shade)))
        rows.append(row)
    p.grid(rows, slot)
    p.face(rows[0][::-1], slot)


def korb(p):
    weave(p, -0.34, -0.17, 0.12, 0.17, "pants", 36, 8, 0.004)
    for i in range(3):
        ball(p, (-0.06 + i * 0.06, 0.01 * (i % 2), -0.19), 0.045, "accent" if i == 1 else "coat2")
    bail(p, 0.165, -0.17)


def eimer(p):
    weave(p, -0.36, -0.14, 0.11, 0.14, "pants", 28, 1, 0.0)
    for z, r in ((-0.33, 0.116), (-0.18, 0.136)):
        p.loft([((0, 0, z - 0.012), r, r * 0.8, W), ((0, 0, z + 0.012), r, r * 0.8, W)], "leather", 28, False, False)
    p.blob((0, 0, -0.17), 0.128, 0.10, 0.006, "iris", W, 24, 4)
    bail(p, 0.135, -0.14)


ITEMS = [stockdegen, saebel, dolch, totschlaeger, hammer, pistole, laterne, blendlaterne, stange, schirm, korb, eimer]
for build in ITEMS:
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new("figur")
    part = Part(build.__name__)
    build(part)
    data = bpy.data.armatures.new("leer")
    dummy = bpy.data.objects.new("leer", data)
    ob = part.build(dummy, mat)
    ob.parent = None
    ob.modifiers.clear()
    ob.vertex_groups.clear()
    export(os.path.join(OUT, build.__name__ + ".glb"))
    print("GERAET", build.__name__, sum(len(f.vertices) - 2 for f in ob.data.polygons))
