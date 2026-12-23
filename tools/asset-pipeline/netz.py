# Gemeinsame Netzfunktionen fuer die erzeugten Modelle (figur.py, tiere.py).
import math

import bpy
from mathutils import Vector

SLOTS = ["coat", "coat2", "pants", "skin", "hair", "accent", "leather", "eyewhite", "iris", "brass", "steel", "flame", "face_m", "face_f"]
WHITE = (1.0, 1.0, 1.0)


def smooth(t):
    t = min(max(t, 0.0), 1.0)
    return t * t * (3 - 2 * t)


def g(v, m, s):
    return math.exp(-((v - m) / s) ** 2)


def catmull(rows, z):
    """Glatte Zwischenwerte einer nach z sortierten Profiltabelle (erste Spalte = z)."""
    n = len(rows)
    i = 0
    while i < n - 2 and z > rows[i + 1][0]:
        i += 1
    p0, p1, p2, p3 = rows[max(i - 1, 0)], rows[i], rows[i + 1], rows[min(i + 2, n - 1)]
    t = min(max((z - p1[0]) / (p2[0] - p1[0]), 0.0), 1.0)
    out = [z]
    for j in range(1, len(p1)):
        m1 = (p2[j] - p0[j]) / max(p2[0] - p0[0], 1e-6) * (p2[0] - p1[0])
        m2 = (p3[j] - p1[j]) / max(p3[0] - p1[0], 1e-6) * (p2[0] - p1[0])
        t2, t3 = t * t, t * t * t
        out.append((2 * t3 - 3 * t2 + 1) * p1[j] + (t3 - 2 * t2 + t) * m1 + (-2 * t3 + 3 * t2) * p2[j] + (t3 - t2) * m2)
    return out


# ------------------------------------------------------------------ Netze
class Part:
    """Ein Objekt; sammelt gelofte Flaechen mit Gewichten, UVs, Kennungen und Vertexfarben."""

    def __init__(self, name):
        self.name, self.verts, self.weights, self.colors = name, [], [], []
        self.faces, self.fslot, self.fuv = [], [], []

    def vert(self, p, w, col=WHITE):
        self.verts.append(Vector(p))
        self.weights.append(w(Vector(p)) if callable(w) else w)
        self.colors.append(col)
        return len(self.verts) - 1

    def face(self, idx, slot, uv=None):
        self.faces.append(list(idx))
        self.fslot.append(SLOTS.index(slot))
        self.fuv.append(uv if uv else [(self.verts[i].x, self.verts[i].z) for i in idx])

    def grid(self, rows, slot, closed=True, flip=False, keep=None):
        """rows: Zeilen von Vertex-Indizes; UV aus Bogenlaengen."""
        n = len(rows[0])
        cols = n if closed else n - 1
        v = 0.0
        for i in range(len(rows) - 1):
            a, b = rows[i], rows[i + 1]
            nv = v + (self.verts[b[n // 4]] - self.verts[a[n // 4]]).length
            u = 0.0
            for k in range(cols):
                j = (k + 1) % n
                nu = u + (self.verts[a[j]] - self.verts[a[k]]).length
                q = [a[k], a[j], b[j], b[k]]
                uv = [(u, v), (nu, v), (nu, nv), (u, nv)]
                u = nu
                if keep and not keep(q):
                    continue
                if flip:
                    q, uv = q[::-1], uv[::-1]
                self.face(q, slot, uv)
            v = nv

    def loft(self, rings, slot, seg=24, cap_start=True, cap_end=True, gap=None, col=WHITE):
        """rings: (mitte, rx, ry, gewichte[, exponent]). gap(mitte, rx) = halber Oeffnungswinkel vorn (rad)."""
        ids = []
        u = Vector((1, 0, 0))
        for i, ring in enumerate(rings):
            c, rx, ry, w = ring[:4]
            e = ring[4] if len(ring) > 4 else 2.0
            prev_c = Vector(rings[max(i - 1, 0)][0])
            next_c = Vector(rings[min(i + 1, len(rings) - 1)][0])
            axis = (next_c - prev_c).normalized() if (next_c - prev_c).length > 1e-6 else Vector((0, 0, 1))
            if i == 0 and abs(axis.x) > 0.95:
                u = Vector((0, 1, 0))
            u = (u - axis * u.dot(axis)).normalized()
            # v so, dass bei senkrechten Lofts v = vorn (+y) und bei waagerechten v = oben ist
            v = axis.cross(u).normalized()
            if v.y * abs(axis.z) + v.z * abs(axis.y) < 0:
                v = -v
            row = []
            half = gap(c, rx) if gap else 0.0
            for k in range(seg + 1 if gap else seg):
                a = (math.pi / 2 + half + (2 * math.pi - 2 * half) * k / seg) if gap else 2 * math.pi * k / seg
                ca, sa = math.cos(a), math.sin(a)
                x = math.copysign(abs(ca) ** (2 / e), ca) * rx
                y = math.copysign(abs(sa) ** (2 / e), sa) * ry
                row.append(self.vert(Vector(c) + u * x + v * y, w, col))
            ids.append(row)
        # Umlaufsinn einmal pruefen: Flaechen sollen nach aussen zeigen
        mid = len(ids) // 2 if len(ids) > 2 else 0
        a0, a1, b0 = self.verts[ids[mid][0]], self.verts[ids[mid][1]], self.verts[ids[mid + 1][0]]
        down = (a1 - a0).cross(b0 - a0).dot(a0 - Vector(rings[mid][0])) < 0
        self.grid(ids, slot, closed=gap is None, flip=down)
        if cap_start:
            self.face(ids[0] if down else ids[0][::-1], slot)
        if cap_end:
            self.face(ids[-1][::-1] if down else ids[-1], slot)

    def blob(self, c, rx, ry, rz, slot, w, seg=10, rings=6, col=WHITE):
        rows = []
        for i in range(rings + 1):
            t = -math.pi / 2 + math.pi * i / rings
            k = max(math.cos(t), 0.05)
            rows.append(((c[0], c[1], c[2] + math.sin(t) * rz), rx * k, ry * k, w))
        self.loft(rows, slot, seg, col=col)

    def build(self, arm, mat):
        me = bpy.data.meshes.new(self.name)
        me.from_pydata([tuple(v) for v in self.verts], [], self.faces)
        me.materials.append(mat)
        uv1 = me.uv_layers.new(name="UVMap")
        uv2 = me.uv_layers.new(name="Kennung")
        li = 0
        for poly, slot, uvs in zip(me.polygons, self.fslot, self.fuv):
            poly.use_smooth = True
            for uv in uvs:
                uv1.data[li].uv = uv
                uv2.data[li].uv = (slot, 0.0)
                li += 1
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.colors):
            col.data[i].color = (c[0], c[1], c[2], 1.0)
        me.color_attributes.active_color = col
        me.update()
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.collection.objects.link(ob)
        groups = {}
        for i, w in enumerate(self.weights):
            total = sum(w.values())
            for bone, val in w.items():
                if val <= 0:
                    continue
                if bone not in groups:
                    groups[bone] = ob.vertex_groups.new(name=bone)
                groups[bone].add([i], val / total, "REPLACE")
        ob.parent = arm
        ob.modifiers.new("Skelett", "ARMATURE").object = arm
        return ob


def one(b):
    return {b: 1.0}


def blend(a, b, t):
    t = min(max(t, 0.0), 1.0)
    return {a: 1.0 - t, b: t}


def bones(table):
    """Skelett aus {name: (kopf, ende, eltern)}."""
    data = bpy.data.armatures.new("Skelett")
    arm = bpy.data.objects.new("Skelett", data)
    bpy.context.collection.objects.link(arm)
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="EDIT")
    for name, (head, tail, parent) in table.items():
        eb = data.edit_bones.new(name)
        eb.head, eb.tail = Vector(head), Vector(tail)
        if parent:
            eb.parent = data.edit_bones[parent]
    bpy.ops.object.mode_set(mode="OBJECT")
    return arm


def export(path):
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_animations=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=True,
                              export_active_vertex_color_when_no_material=True)
