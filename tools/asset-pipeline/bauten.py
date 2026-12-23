# Erzeugt Marktstand und Leinekahn als glTF.
# Aufruf: blender -b --factory-startup -P tools/asset-pipeline/bauten.py -- <zielordner>
# Ursprung = Mitte am Boden. x rechts, y vorn, z oben.
import math
import os
import sys

import bpy
from mathutils import Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from netz import Part, export, one  # noqa: E402

OUT = sys.argv[sys.argv.index("--") + 1]
W = one("body")


def shade(k):
    return (k, k, k)


def quad(p, pts, slot, k=1.0):
    """Ebene Flaeche mit eigenen Ecken (harte Kante)."""
    ids = [p.vert(q, W, shade(k)) for q in pts]
    a, b = Vector(pts[0]), Vector(pts[1])
    c = Vector(pts[-1])
    u, v = (b - a).length, (c - a).length
    p.face(ids, slot, [(0, 0), (u, 0), (u, v), (0, v)][: len(ids)])


def beam(p, a, b, w, h, slot, k=1.0):
    """Kantholz von a nach b mit gefasten Kanten."""
    a, b = Vector(a), Vector(b)
    axis = (b - a).normalized()
    side = axis.cross(Vector((0, 0, 1)) if abs(axis.z) < 0.9 else Vector((0, 1, 0))).normalized()
    up = side.cross(axis).normalized()
    f = min(w, h) * 0.14
    prof = [(-w / 2 + f, -h / 2), (w / 2 - f, -h / 2), (w / 2, -h / 2 + f), (w / 2, h / 2 - f),
            (w / 2 - f, h / 2), (-w / 2 + f, h / 2), (-w / 2, h / 2 - f), (-w / 2, -h / 2 + f)]
    ends = [[c + side * x + up * y for x, y in prof] for c in (a, b)]
    for i in range(8):
        j = (i + 1) % 8
        quad(p, [ends[0][i], ends[0][j], ends[1][j], ends[1][i]], slot, k)
    quad(p, ends[0][::-1], slot, k * 0.8)
    quad(p, ends[1], slot, k * 0.8)


def sheet(p, rows, slot_of, k_of=lambda i, j: 1.0):
    """Tuch aus Punktzeilen; beide Seiten."""
    for i in range(len(rows) - 1):
        for j in range(len(rows[0]) - 1):
            pts = [rows[i][j], rows[i][j + 1], rows[i + 1][j + 1], rows[i + 1][j]]
            quad(p, pts, slot_of(i, j), k_of(i, j))
            quad(p, pts[::-1], slot_of(i, j), k_of(i, j) * 0.7)


def marktstand(p):
    half, deep = 1.40, 0.70
    for x in (-half, half):
        beam(p, (x, deep, 0), (x, deep, 2.22), 0.085, 0.085, "pants")
        beam(p, (x, -deep, 0), (x, -deep, 2.48), 0.085, 0.085, "pants")
        beam(p, (x, -deep - 0.12, 2.51), (x, deep + 0.25, 2.21), 0.06, 0.07, "pants", 0.9)
        beam(p, (x, -deep, 1.85), (x, -deep + 0.34, 2.40), 0.045, 0.045, "pants", 0.85)
        beam(p, (x, deep, 1.70), (x, deep - 0.34, 2.22), 0.045, 0.045, "pants", 0.85)
        beam(p, (x, -deep, 0.30), (x, deep, 0.30), 0.05, 0.06, "pants", 0.8)
    for y, z in ((deep, 2.20), (-deep, 2.46)):
        beam(p, (-half - 0.08, y, z), (half + 0.08, y, z), 0.07, 0.07, "pants")
    # Tresen aus Bohlen
    for n in range(5):
        y = -0.56 + n * 0.28
        beam(p, (-1.47, y, 0.86), (1.47, y, 0.86), 0.265, 0.05, "pants", 0.92 + 0.08 * (n % 2))
    for x in (-half, 0.0, half):
        beam(p, (x, -0.62, 0.80), (x, 0.66, 0.80), 0.07, 0.07, "pants", 0.75)
    # flache Auslagekisten
    for x in (-1.05, -0.35, 0.35, 1.05):
        for y in (-0.20, 0.40):
            beam(p, (x - 0.30, y, 0.915), (x + 0.30, y, 0.915), 0.025, 0.07, "pants", 0.7)
        for s in (-0.30, 0.30):
            beam(p, (x + s, -0.20, 0.915), (x + s, 0.40, 0.915), 0.025, 0.07, "pants", 0.7)
    # Vorhang vor dem Tresen, faellt in Falten
    cols = 56
    rows = []
    for i, z in enumerate((0.83, 0.55, 0.30, 0.10)):
        depth = 0.008 + 0.022 * i
        rows.append([(-1.45 + 2.9 * j / cols, 0.68 + depth * math.sin(j * 1.25) * 0.9, z + (0.012 * math.sin(j * 0.9) if i == 3 else 0.0))
                     for j in range(cols + 1)])
    sheet(p, rows, lambda i, j: "coat", lambda i, j: 0.86 + 0.14 * math.sin(j * 1.25 + 0.6))
    # Markise: Streifen, zwischen den Balken durchhaengend
    cols, lines = 24, 8
    rows = []
    for i in range(lines + 1):
        t = i / lines
        y = -deep - 0.14 + (2 * deep + 0.44) * t
        z = 2.56 - 0.31 * t
        sag = math.sin(math.pi * t) * 0.07
        rows.append([(-1.55 + 3.1 * j / cols, y, z - sag - 0.018 * math.sin(math.pi * (j % 4) / 4)) for j in range(cols + 1)])

    def stripe(i, j):
        return "coat" if (j // 2) % 2 == 0 else "coat2"

    sheet(p, rows, stripe)
    front = rows[-1]
    hem = [(x, y + 0.015, z - 0.11 - 0.07 * abs(math.sin(math.pi * j / 2))) for j, (x, y, z) in enumerate(front)]
    sheet(p, [front, hem], stripe, lambda i, j: 0.9)
    # Laternenhaken
    beam(p, (0.0, deep, 2.20), (0.0, 0.42, 2.16), 0.03, 0.03, "leather")


def kahn(p):
    length = 5.0
    # Stationen: Anteil, halbe Breite oben, halbe Breite Boden, Bordhoehe, Bodenhoehe
    stations = [(0.00, 0.52, 0.38, 0.56, 0.10), (0.06, 0.58, 0.44, 0.52, 0.04), (0.20, 0.66, 0.52, 0.47, 0.0),
                (0.45, 0.70, 0.56, 0.45, 0.0), (0.68, 0.66, 0.50, 0.47, 0.0), (0.82, 0.52, 0.36, 0.52, 0.03),
                (0.92, 0.30, 0.18, 0.60, 0.11), (1.00, 0.03, 0.015, 0.70, 0.24)]
    thick = 0.045

    def section(s, inner):
        t, top, bot, side, low = s
        y = -length / 2 + t * length
        d = thick if inner else 0.0
        top, bot = max(top - d, 0.008), max(bot - d, 0.006)
        low += d * 1.2
        pts = [(-top, y, side)]
        for n in (2, 1):
            f = n / 3.0
            pts.append((-(bot + (top - bot) * f), y, low + (side - low) * f))
        pts += [(-bot, y, low), (-bot * 0.33, y, low), (bot * 0.33, y, low), (bot, y, low)]
        for n in (1, 2):
            f = n / 3.0
            pts.append((bot + (top - bot) * f, y, low + (side - low) * f))
        pts.append((top, y, side))
        return pts

    outer = [section(s, False) for s in stations]
    inner = [section(s, True) for s in stations]
    planks = [1.0, 0.82, 0.94, 0.86, 1.0, 0.86, 0.94, 0.82, 1.0]
    for i in range(len(stations) - 1):
        for j in range(9):
            quad(p, [outer[i][j], outer[i][j + 1], outer[i + 1][j + 1], outer[i + 1][j]][::-1], "pants", planks[j] * 0.85)
            quad(p, [inner[i][j], inner[i][j + 1], inner[i + 1][j + 1], inner[i + 1][j]], "pants", planks[j] * 0.7)
        for j in (0, 9):
            beam(p, outer[i][j], outer[i + 1][j], 0.09, 0.07, "pants", 1.15)
            a, b = Vector(outer[i][j]), Vector(outer[i + 1][j])
            drop = Vector((0, 0, -0.16))
            beam(p, a + drop, b + drop, 0.05, 0.035, "leather")
    # Spiegel am Heck
    for j in range(4):
        quad(p, [outer[0][j], outer[0][j + 1], outer[0][8 - j], outer[0][9 - j]], "pants", 0.8 + 0.06 * j)
    beam(p, outer[-1][0], (0.0, length / 2 + 0.04, 0.24), 0.07, 0.07, "pants", 0.9)
    # Duchten, Spanten, Ruderstange
    for t, w in ((0.24, 0.62), (0.52, 0.66), (0.78, 0.53)):
        y = -length / 2 + t * length
        beam(p, (-w, y, 0.33), (w, y, 0.33), 0.22, 0.04, "pants", 1.05)
    for t, top, bot, side, low in stations[1:6]:
        y = -length / 2 + t * length + 0.02
        beam(p, (-bot + 0.05, y, low + 0.075), (bot - 0.05, y, low + 0.075), 0.07, 0.05, "pants", 0.65)
    beam(p, (0.24, -1.7, 0.40), (0.34, 1.6, 0.50), 0.05, 0.05, "pants", 1.2)
    beam(p, (0.34, 1.6, 0.50), (0.355, 2.05, 0.515), 0.16, 0.025, "pants", 1.1)


for build in (marktstand, kahn):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mat = bpy.data.materials.new("figur")
    part = Part(build.__name__)
    build(part)
    data = bpy.data.armatures.new("leer")
    dummy = bpy.data.objects.new("leer", data)
    ob = part.build(dummy, mat)
    for poly in ob.data.polygons:
        poly.use_smooth = False
    ob.parent = None
    ob.modifiers.clear()
    ob.vertex_groups.clear()
    export(os.path.join(OUT, build.__name__ + ".glb"))
    print("BAU", build.__name__, sum(len(f.vertices) - 2 for f in ob.data.polygons))
