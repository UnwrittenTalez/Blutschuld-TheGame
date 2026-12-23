# Organische Formen fuer figur.py: Abstandsfelder mit weichen Uebergaengen -> geschlossenes Netz
# (Surface Nets) mit Gelenkgewichten und Verschattung in den Vertexfarben.
import math

import bpy
import numpy as np
from mathutils import Vector


def _smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (b - a) / k, 0.0, 1.0)
    return b + (a - b) * h - k * h * (1.0 - h)


def _smax(a, b, k):
    return -_smin(-a, -b, k)


# ------------------------------------------------------------------ Grundkoerper: (N,3) -> Abstand
def cone(a, b, r1, r2):
    """Runder Kegelstumpf von a (Radius r1) nach b (Radius r2)."""
    a, b = np.array(a, float), np.array(b, float)
    ab = b - a
    ll = max(ab @ ab, 1e-12)

    def f(p):
        t = np.clip((p - a) @ ab / ll, 0.0, 1.0)
        return np.linalg.norm(p - a - t[:, None] * ab, axis=1) - (r1 + (r2 - r1) * t)
    r = max(r1, r2)
    return f, np.minimum(a, b) - r, np.maximum(a, b) + r


def ellipsoid(c, r):
    c, r = np.array(c, float), np.array(r, float)

    def f(p):
        q = p - c
        k0 = np.linalg.norm(q / r, axis=1)
        k1 = np.linalg.norm(q / (r * r), axis=1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)
    return f, c - r, c + r


def profile(table, rim=0.012):
    """Koerper aus Querschnitten (z, mitte y, rx, ry, exponent), nach z sortiert; Enden gerundet."""
    t = np.array(table, float)

    def f(p):
        z = np.clip(p[:, 2], t[0, 0], t[-1, 0])
        cy, rx, ry, e = (np.interp(z, t[:, 0], t[:, j]) for j in range(1, 5))
        x, y = np.abs(p[:, 0]) / rx, np.abs(p[:, 1] - cy) / ry
        side = ((x ** e + y ** e) ** (1.0 / e) - 1.0) * np.minimum(rx, ry)
        cap = np.maximum(t[0, 0] - p[:, 2], p[:, 2] - t[-1, 0])
        return _smax(side, cap, rim)
    rx, ry = t[:, 2].max(), t[:, 3].max()
    return f, np.array((-rx, t[:, 1].min() - ry, t[0, 0])), np.array((rx, t[:, 1].max() + ry, t[-1, 0]))


class Form:
    """Sammelt Grundkoerper (mit Gelenkgewichten) und baut daraus ein Netz."""

    def __init__(self):
        self.ops = []      # (vorzeichen, (f, lo, hi), k, gewichte)
        self.folds = []    # funktion(p, d) -> neues d

    def add(self, shape, w, k=0.015):
        self.ops.append((1, shape, k, w))
        return self

    def cut(self, shape, k=0.006):
        self.ops.append((-1, shape, k, None))
        return self

    def field(self, p):
        d = np.full(len(p), 10.0)
        for sign, (f, lo, hi), k, _ in self.ops:
            pad = k + 0.03
            near = np.all((p > lo - pad) & (p < hi + pad), axis=1)
            if not near.any():
                continue
            v = f(p[near])
            d[near] = _smin(d[near], v, k) if sign > 0 else _smax(d[near], -v, k)
        for fold in self.folds:
            d = fold(p, d)
        return d

    def surface(self, voxel):
        """Surface Nets: ein Punkt je Zelle mit Vorzeichenwechsel, ein Viereck je Kante mit Wechsel."""
        lo = np.min([s[1] for sign, s, _, _ in self.ops if sign > 0], axis=0) - 0.03
        hi = np.max([s[2] for sign, s, _, _ in self.ops if sign > 0], axis=0) + 0.03
        n = np.ceil((hi - lo) / voxel).astype(int) + 1
        axes = [lo[i] + np.arange(n[i]) * voxel for i in range(3)]
        grid = np.stack(np.meshgrid(*axes, indexing="ij"), axis=-1).reshape(-1, 3)
        d = np.concatenate([self.field(grid[i:i + 500000]) for i in range(0, len(grid), 500000)]).reshape(n)
        inside = d < 0.0
        acc = np.zeros(tuple(n - 1) + (3,))
        cnt = np.zeros(tuple(n - 1))
        crossings = []
        for ax in range(3):
            s0 = [slice(None)] * 3
            s1 = [slice(None)] * 3
            s0[ax], s1[ax] = slice(0, -1), slice(1, None)
            change = inside[tuple(s0)] != inside[tuple(s1)]
            idx = np.argwhere(change)
            va, vb = d[tuple(s0)][change], d[tuple(s1)][change]
            pt = lo + idx * voxel
            pt[:, ax] += va / (va - vb) * voxel
            o1, o2 = (ax + 1) % 3, (ax + 2) % 3
            cells = []
            for du, dv in ((0, 0), (1, 0), (1, 1), (0, 1)):
                c = idx.copy()
                c[:, o1] -= du
                c[:, o2] -= dv
                cells.append(c)
            ok = np.all([np.all((c >= 0) & (c < n - 1), axis=1) for c in cells], axis=0)
            cells = [c[ok] for c in cells]
            for c in cells:
                np.add.at(acc, tuple(c.T), pt[ok])
                np.add.at(cnt, tuple(c.T), 1)
            crossings.append((cells, inside[tuple(s0)][change][ok]))
        used = cnt > 0
        number = -np.ones(cnt.shape, int)
        number[used] = np.arange(used.sum())
        verts = acc[used] / cnt[used][:, None]
        faces = []
        for cells, first_inside in crossings:
            q = np.stack([number[tuple(c.T)] for c in cells], axis=1)
            q[~first_inside] = q[~first_inside, ::-1]
            faces.extend(q.tolist())
        return verts, faces

    def normals(self, p, h=0.002):
        g = np.stack([self.field(p + o) - self.field(p - o) for o in np.eye(3) * h], axis=1)
        return g / np.maximum(np.linalg.norm(g, axis=1), 1e-9)[:, None]

    def occlusion(self, p, strength):
        """Ecken und Falten abdunkeln: wie viel Stoff liegt entlang der Normalen im Weg."""
        nrm = self.normals(p)
        occ = np.zeros(len(p))
        for h in (0.008, 0.018, 0.035):
            occ += np.clip((h - self.field(p + nrm * h)) / h, 0.0, 1.0) / 3.0
        return 1.0 - strength * np.clip(occ * 1.6, 0.0, 1.0)

    def weights(self, p, tau=0.018):
        """Gewichte aus der Naehe zu den Grundkoerpern: weiche Gelenke ohne Handarbeit."""
        parts = [(s, w) for sign, s, _, w in self.ops if sign > 0]
        dist = np.stack([s[0](p) for s, _ in parts], axis=1)
        share = np.exp(-(dist - dist.min(axis=1)[:, None]) / tau)
        share /= share.sum(axis=1)[:, None]
        out = []
        for i, pt in enumerate(p):
            v = Vector(pt)
            total = {}
            for j in np.nonzero(share[i] > 0.02)[0]:
                w = parts[j][1]
                w = w(v) if callable(w) else w
                for bone, val in w.items():
                    total[bone] = total.get(bone, 0.0) + val * float(share[i, j])
            out.append(total)
        return out


def _decimate(verts, faces, tris):
    me = bpy.data.meshes.new("tmp")
    me.from_pydata(verts.tolist(), [], faces)
    ob = bpy.data.objects.new("tmp", me)
    bpy.context.collection.objects.link(ob)
    have = len(faces) * 2
    if have > tris:
        smooth_mod = ob.modifiers.new("glatt", "LAPLACIANSMOOTH")
        smooth_mod.lambda_factor = 0.25
        smooth_mod.iterations = 2
        ob.modifiers.new("weniger", "DECIMATE").ratio = tris / have
    deps = bpy.context.evaluated_depsgraph_get()
    res = ob.evaluated_get(deps).to_mesh()
    out_v = np.array([v.co for v in res.vertices], float)
    out_f = [list(f.vertices) for f in res.polygons]
    bpy.data.objects.remove(ob)
    return out_v, out_f


def emit(part, form, slot, voxel, tris, shade=None, ao=0.45, keep=None, tau=0.018, uv=None, wrap=True):
    """Netz der Form in ein netz.Part uebernehmen. shade(p) -> (N,3) Farbfaktor, keep(p) -> Maske je Flaeche."""
    verts, faces = form.surface(voxel)
    verts, faces = _decimate(verts, faces, tris)
    if keep is not None:
        centers = np.array([verts[f].mean(axis=0) for f in faces])
        faces = [f for f, k in zip(faces, keep(centers)) if k]
        used = sorted({i for f in faces for i in f})
        renum = {old: new for new, old in enumerate(used)}
        verts = verts[used]
        faces = [[renum[i] for i in f] for f in faces]
    col = np.repeat(form.occlusion(verts, ao)[:, None], 3, axis=1)
    if shade is not None:
        col *= shade(verts)
    weights = form.weights(verts, tau)
    base = len(part.verts)
    for p, w, c in zip(verts, weights, col):
        part.vert(p, w, tuple(float(x) for x in c))
    mapped = None if uv is None else uv(verts)
    for f in faces:
        if mapped is not None:
            corners = mapped[f].copy()
            # Naht am Hinterkopf: Flaechen nicht quer ueber die ganze Karte ziehen
            if wrap and np.ptp(corners[:, 0]) > 0.125:
                low = corners[:, 0] < corners[:, 0].max() - 0.125
                corners[low, 0] += 0.25
            part.face([base + i for i in f], slot, [(float(x), float(y)) for x, y in corners])
            continue
        a, b, c = verts[f[0]], verts[f[1]], verts[f[2]]
        axis = int(np.argmax(np.abs(np.cross(b - a, c - a))))
        u, v = [(1, 2), (0, 2), (0, 1)][axis]
        part.face([base + i for i in f], slot, [(float(verts[i][u]), float(verts[i][v])) for i in f])


def drape(part, form, slot, rows, weights, lift=0.004, col=(1.0, 1.0, 1.0), front=1.0):
    """Flaches Stueck (Revers, Binde, Lippe) auf die Vorderseite der Form legen.
    rows: Zeilen von (x, z) gleicher Laenge; die Punkte werden entlang y auf die Oberflaeche geschoben."""
    pts = np.array([(x, 0.5 * front, z) for row in rows for x, z in row], float)
    lo, hi = np.zeros(len(pts)), np.full(len(pts), 0.6)
    step = 0.004
    t = np.zeros(len(pts))
    done = np.zeros(len(pts), bool)
    while t.max() < 0.6 and not done.all():
        probe = pts.copy()
        probe[:, 1] -= t * front
        hit = (form.field(probe) < 0.0) & ~done
        lo[hit], hi[hit] = t[hit] - step, t[hit]
        done |= hit
        t += step
    for _ in range(8):
        mid = (lo + hi) * 0.5
        probe = pts.copy()
        probe[:, 1] -= mid * front
        inner = form.field(probe) < 0.0
        hi = np.where(inner, mid, hi)
        lo = np.where(inner, lo, mid)
    pts[:, 1] -= lo * front
    lifts = np.broadcast_to(np.asarray(lift, float), (len(pts),))
    pts += form.normals(pts) * lifts[:, None]
    ids, n = [], len(rows[0])
    for r in range(len(rows)):
        ids.append([part.vert(pts[r * n + i], weights, col) for i in range(n)])
    for a, b in zip(ids, ids[1:]):
        for i in range(n - 1):
            q = [a[i], a[i + 1], b[i + 1], b[i]]
            p0, p1, p3 = part.verts[q[0]], part.verts[q[1]], part.verts[q[3]]
            if (p1 - p0).cross(p3 - p0).y * front < 0:
                q.reverse()
            part.face(q, slot)
