# Erzeugt Tiere (Pferd, Hund, Katze, Ratte mit Skelett; Taube) als glTF.
# Aufruf: blender -b --factory-startup -P tools/asset-pipeline/tiere.py -- <zielordner>
# Farbkennungen: hair = Fell, pants = Maehne/Schweif/dunkel, skin = nackte Haut, leather = Hufe/Nase.
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from netz import Part, blend, bones, export, one  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]


def tube(part, pts, slot, seg=20, col=(1.0, 1.0, 1.0), caps=True):
    """pts: (y, z, breite, hoehe, gewichte) entlang eines Koerperteils in der Mittelebene."""
    fine = []
    for i in range(len(pts) - 1):
        a, b = pts[i], pts[i + 1]
        p0, p3 = pts[max(i - 1, 0)], pts[min(i + 2, len(pts) - 1)]
        for k in range(3):
            t = k / 3
            v = [0.5 * (2 * a[j] + (b[j] - p0[j]) * t + (2 * p0[j] - 5 * a[j] + 4 * b[j] - p3[j]) * t * t
                        + (3 * a[j] - p0[j] - 3 * b[j] + p3[j]) * t ** 3) for j in range(4)]
            fine.append((v[0], v[1], v[2], v[3], {n: a[4].get(n, 0) * (1 - t) + b[4].get(n, 0) * t for n in {**a[4], **b[4]}}))
    fine.append(pts[-1])
    part.loft([((0, y, z), rx, rz, w) for y, z, rx, rz, w in fine], slot, seg, caps, caps, None, col)


def leg(part, x, chain, hoof, hoof_slot):
    """chain: (y, z, radius, gewichte) von oben nach unten."""
    part.loft([((x, y, z), r, r * 1.15, w) for y, z, r, w in chain], "hair", 18, False, False)
    y, rx, h, w = hoof
    part.loft([((x, y - 0.004, 0.0), rx * 1.12, rx * 1.2, w), ((x, y, h * 0.6), rx, rx * 1.08, w),
               ((x, y - 0.004, h), rx * 0.8, rx * 0.85, w)], hoof_slot, 12)


def quadruped(cfg):
    """cfg beschreibt ein Tier im Pferdemass; scale verkleinert alles gleichmaessig."""
    k = cfg["scale"]
    short, stoop = cfg.get("legs", 1.0), cfg.get("neck", 1.0)

    def shape(v):
        """Kurze Beine und geduckter Hals fuer kleine Tiere."""
        z = v.z * short if v.z < 0.95 else v.z - 0.95 * (1.0 - short)
        # Hals und Kopf absenken statt stauchen, damit die Kopfform bleibt
        z -= (1.0 - stoop) * 0.62 * min(max((v.y - 0.35) / 0.5, 0.0), 1.0)
        return Vector((v.x, v.y, z)) * k
    table = {"body": ((0, -0.15, 1.20), (0, 0.25, 1.20), None),
             "neck": ((0, 0.48, 1.32), (0, 0.86, 1.88), "body"),
             "head": ((0, 0.86, 1.88), (0, 1.28, 1.66), "neck"),
             "tail": ((0, -0.72, 1.38), (0, -0.92, 0.95), "body")}
    for side, sx in (("L", -1), ("R", 1)):
        table["F%s0" % side] = ((sx * 0.17, 0.45, 1.12), (sx * 0.17, 0.48, 0.60), "body")
        table["F%s1" % side] = ((sx * 0.17, 0.48, 0.60), (sx * 0.17, 0.48, 0.17), "F%s0" % side)
        table["F%s2" % side] = ((sx * 0.17, 0.48, 0.17), (sx * 0.17, 0.52, 0.02), "F%s1" % side)
        table["H%s0" % side] = ((sx * 0.18, -0.52, 1.18), (sx * 0.18, -0.70, 0.64), "body")
        table["H%s1" % side] = ((sx * 0.18, -0.70, 0.64), (sx * 0.18, -0.64, 0.18), "H%s0" % side)
        table["H%s2" % side] = ((sx * 0.18, -0.64, 0.18), (sx * 0.18, -0.60, 0.02), "H%s1" % side)
    arm = bones({n: (shape(Vector(h)), shape(Vector(t)), p) for n, (h, t, p) in table.items()})
    part = Part("tier")
    B, N, H, T = one("body"), one("neck"), one("head"), one("tail")
    f, t = cfg["girth"], cfg["limb"]
    tube(part, [(-0.79, 1.24, 0.05, 0.07, B), (-0.73, 1.23, 0.20 * f, 0.25 * f, B), (-0.55, 1.23, 0.30 * f, 0.34 * f, B),
                (-0.25, 1.19, 0.25 * f, 0.30 * f, B), (0.10, 1.16, 0.27 * f, 0.33 * f, B), (0.40, 1.20, 0.28 * f, 0.37 * f, B),
                (0.60, 1.24, 0.22 * f, 0.31 * f, blend("body", "neck", 0.25)), (0.71, 1.24, 0.07, 0.12, B)], "hair", 28)
    nk = cfg.get("neck_r", 1.0)
    tube(part, [(0.36, 1.26, 0.17 * f, 0.24 * f, B), (0.54, 1.44, 0.14 * f, 0.22 * f, blend("body", "neck", 0.7)),
                (0.72, 1.70, 0.105 * nk, 0.16 * nk, N), (0.86, 1.88, 0.090 * nk, 0.13 * nk, blend("neck", "head", 0.5)),
                (0.94, 1.95, 0.060 * nk, 0.08 * nk, H)], "hair", 20)
    hump = cfg.get("hump", 0.0)
    if hump:
        part.blob((0, -0.45, 1.30), 0.27 * f, 0.40, 0.27 * f + hump, "hair", B, 20, 12)
    hk = cfg["head"]
    hc = Vector((0, 0.90, 1.92))

    muzzle = cfg.get("muzzle", 1.0)

    def hp(y, z):
        if y > 0.95:
            y = 0.95 + (y - 0.95) * muzzle
        return hc.y + (y - hc.y) * hk, hc.z + (z - hc.z) * hk

    pts = [(0.83, 1.93, 0.070, 0.090), (0.93, 1.93, 0.105, 0.135), (1.03, 1.86, 0.090, 0.120),
           (1.16, 1.76, 0.063, 0.082), (1.27, 1.68, 0.060, 0.070), (1.33, 1.645, 0.040, 0.045)]
    if not cfg.get("skull"):
        tube(part, [(*hp(y, z), rx * hk, rz * hk, H) for y, z, rx, rz in pts], "hair", 20)
    y, z = hp(1.325, 1.648)
    if not cfg.get("skull"):
        part.blob((0, y, z), 0.046 * hk, 0.040 * hk, 0.042 * hk, cfg["nose"], H, 14, 8)
    skull = cfg.get("skull", 0.0)
    if skull:
        # runder Schaedel mit Backen (Katze)
        y, z = hp(1.00, 1.90)
        part.blob((0, y, z), skull * 1.12 * hk, skull * 0.95 * hk, skull * hk, "hair", H, 20, 14)
        for sx in (-1, 1):
            part.blob((sx * 0.055 * hk, y + skull * 0.87 * hk, z + 0.022 * hk), 0.030 * hk, 0.016 * hk, 0.022 * hk, "iris", H, 10, 6)
            part.blob((sx * 0.026 * hk, y + skull * 0.86 * hk, z - 0.055 * hk), 0.034 * hk, 0.030 * hk, 0.028 * hk, "hair", H, 10, 6)
            for dz in (-0.045, -0.065):
                part.loft([((sx * 0.04 * hk, y + skull * 0.98 * hk, z + dz * hk), 0.0035, 0.0035, H),
                           ((sx * 0.22 * hk, y + skull * 0.80 * hk, z + (dz - 0.01) * hk), 0.0015, 0.0015, H)], "eyewhite", 5)
        part.blob((0, y + skull * 0.98 * hk, z - 0.030 * hk), 0.018 * hk, 0.014 * hk, 0.013 * hk, "skin", H, 10, 6)
    for sx in (-1, 1):
        y, z = hp(1.01, 1.915)
        if not skull:
            part.blob((sx * 0.092 * hk, y, z), 0.016 * hk, 0.026 * hk, 0.021 * hk, "iris", H, 10, 6)
        y, z = hp(0.88, 2.02)
        if skull:
            y, z = hp(0.99, 1.90)
            z += skull * 0.80 * hk
        e = cfg["ear"]
        if cfg.get("round_ear"):
            part.blob((sx * 0.085 * hk, y, z + 0.05 * e * hk), 0.070 * e * hk, 0.018 * hk, 0.085 * e * hk, "skin", H, 14, 8)
            continue
        if skull:
            # breite, spitze Katzenohren
            part.loft([((sx * 0.090 * hk, y, z - 0.03 * hk), 0.075 * hk, 0.035 * hk, H),
                       ((sx * 0.105 * hk, y - 0.005, z + 0.06 * e * hk), 0.045 * hk, 0.018 * hk, H),
                       ((sx * 0.125 * hk, y - 0.01, z + 0.13 * e * hk), 0.004, 0.003, H)], cfg["ear_slot"], 10)
            continue
        part.loft([((sx * 0.062 * hk, y, z), 0.036 * hk, 0.024 * hk, H),
                   ((sx * 0.078 * hk, y - 0.01, z + 0.09 * e * hk), 0.030 * hk, 0.014 * hk, H),
                   ((sx * 0.092 * hk, y - 0.02, z + 0.17 * e * hk), 0.004, 0.003, H)], cfg["ear_slot"], 10)
    if cfg["mane"]:
        part.loft([((0, 0.42, 1.55), 0.030, 0.050, blend("body", "neck", 0.5)), ((0, 0.57, 1.73), 0.045, 0.085, N),
                   ((0, 0.74, 1.92), 0.040, 0.080, N), ((0, 0.88, 2.04), 0.032, 0.055, blend("neck", "head", 0.6)),
                   ((0, 0.98, 2.02), 0.018, 0.022, H)], "pants", 12)
    # Beine
    for side, sx in (("L", -1), ("R", 1)):
        a, b, c = ("F%s0" % side, "F%s1" % side, "F%s2" % side)
        leg(part, sx * 0.17, [(0.45, 1.30, 0.045 * t, B), (0.45, 1.20, 0.100 * t, B), (0.45, 1.02, 0.100 * t, blend("body", a, 0.7)),
                              (0.47, 0.82, 0.070 * t, one(a)), (0.485, 0.62, 0.062 * t, blend(a, b, 0.5)),
                              (0.48, 0.54, 0.045 * t, one(b)), (0.48, 0.26, 0.040 * t, one(b)),
                              (0.485, 0.17, 0.052 * t, blend(b, c, 0.5)), (0.505, 0.08, 0.042 * t, one(c))],
            (0.515, 0.062 * t, 0.095, one(c)), cfg["hoof"])
        a, b, c = ("H%s0" % side, "H%s1" % side, "H%s2" % side)
        leg(part, sx * 0.18, [(-0.52, 1.36, 0.050 * t, B), (-0.53, 1.25, 0.125 * t, B), (-0.50, 1.06, 0.135 * t, blend("body", a, 0.7)),
                              (-0.56, 0.86, 0.082 * t, one(a)), (-0.69, 0.66, 0.063 * t, blend(a, b, 0.5)),
                              (-0.675, 0.52, 0.045 * t, one(b)), (-0.645, 0.25, 0.042 * t, one(b)),
                              (-0.64, 0.18, 0.052 * t, blend(b, c, 0.5)), (-0.62, 0.08, 0.042 * t, one(c))],
            (-0.60, 0.062 * t, 0.095, one(c)), cfg["hoof"])
    tail_pts = cfg["tail"]
    part.loft([((0, y, z), r, r, w) for y, z, r, w in tail_pts], cfg["tail_slot"], 12)
    for i, v in enumerate(part.verts):
        part.verts[i] = shape(v)
    return arm, part


T = one("tail")
ANIMALS = {
    "pferd": dict(scale=1.0, girth=1.0, limb=1.0, head=1.0, ear=1.0, ear_slot="hair", nose="pants", mane=True,
                  hoof="leather", tail_slot="pants",
                  tail=[(-0.74, 1.40, 0.045, one("body")), (-0.86, 1.30, 0.085, T), (-0.95, 1.00, 0.095, T),
                        (-0.98, 0.70, 0.070, T), (-0.96, 0.45, 0.012, T)]),
    "hund": dict(muzzle=0.8, legs=0.85, neck=0.8, scale=0.36, girth=0.95, limb=1.05, head=1.35, ear=0.75, ear_slot="pants", nose="leather", mane=False,
                 hoof="hair", tail_slot="hair",
                 tail=[(-0.74, 1.36, 0.075, one("body")), (-0.95, 1.45, 0.060, T), (-1.08, 1.70, 0.040, T),
                       (-1.10, 1.95, 0.012, T)]),
    "katze": dict(muzzle=0.4, legs=0.60, neck=0.62, neck_r=1.45, skull=0.175, scale=0.21, girth=1.05, limb=1.15, head=1.60,
                  ear=1.15, ear_slot="hair", nose="skin", mane=False, hoof="hair", tail_slot="hair",
                  tail=[(-0.74, 1.36, 0.070, one("body")), (-1.05, 1.45, 0.065, T), (-1.20, 1.85, 0.060, T),
                        (-1.10, 2.25, 0.055, T), (-0.98, 2.38, 0.020, T)]),
    "ratte": dict(legs=0.28, neck=0.22, neck_r=1.55, hump=0.02, muzzle=0.75, scale=0.11, girth=1.20, limb=0.80, head=1.45,
                  ear=1.5, round_ear=True, ear_slot="skin", nose="skin", mane=False, hoof="skin", tail_slot="skin",
                  tail=[(-0.74, 1.15, 0.085, one("body")), (-1.30, 0.55, 0.055, T), (-1.90, 0.25, 0.040, T),
                        (-2.50, 0.18, 0.012, T)]),
}

mat = None
for name, cfg in ANIMALS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new("figur")
    arm, part = quadruped(cfg)
    ob = part.build(arm, mat)
    export(os.path.join(OUT, name + ".glb"))
    print("TIER", name, sum(len(p.vertices) - 2 for p in ob.data.polygons))

bpy.ops.wm.read_factory_settings(use_empty=True)
mat = bpy.data.materials.new("figur")
arm = bones({"body": ((0, 0, 0.12), (0, 0.06, 0.12), None), "head": ((0, 0.07, 0.17), (0, 0.10, 0.23), "body")})
p = Part("tier")
B, H = one("body"), one("head")
p.loft([((0, -0.13, 0.135), 0.012, 0.006, B), ((0, -0.08, 0.125), 0.038, 0.030, B), ((0, -0.02, 0.120), 0.060, 0.058, B),
        ((0, 0.045, 0.128), 0.056, 0.060, B), ((0, 0.080, 0.150), 0.034, 0.040, B)], "hair", 18)
p.loft([((0, 0.065, 0.150), 0.030, 0.034, B), ((0, 0.085, 0.195), 0.022, 0.024, H)], "pants", 14, False, False)
p.blob((0, 0.092, 0.212), 0.026, 0.032, 0.026, "hair", H, 14, 8)
p.loft([((0, 0.118, 0.212), 0.008, 0.006, H), ((0, 0.142, 0.205), 0.002, 0.002, H)], "leather", 8)
for sx in (-1, 1):
    p.blob((sx * 0.024, 0.102, 0.217), 0.004, 0.005, 0.005, "iris", H, 8, 5)
    p.loft([((sx * 0.055, 0.045, 0.140), 0.008, 0.030, B), ((sx * 0.060, -0.03, 0.135), 0.008, 0.034, B),
            ((sx * 0.035, -0.12, 0.138), 0.004, 0.010, B)], "pants", 10)
    p.loft([((sx * 0.022, 0.00, 0.070), 0.006, 0.006, B), ((sx * 0.024, 0.008, 0.006), 0.004, 0.004, B)], "skin", 8)
    for dy, dx in ((0.028, 0.0), (0.018, 0.016), (0.018, -0.016)):
        p.loft([((sx * 0.024, 0.008, 0.006), 0.0035, 0.0035, B), ((sx * 0.024 + dx, 0.008 + dy, 0.003), 0.002, 0.002, B)],
               "skin", 6)
ob = p.build(arm, mat)
export(os.path.join(OUT, "taube.glb"))
print("TIER taube", sum(len(f.vertices) - 2 for f in ob.data.polygons))
