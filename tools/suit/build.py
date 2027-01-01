"""Sculpts the sumo suit in Blender: pictures of it, and the meshes for Studio.

blender -b --python tools/suit/build.py -- <output folder>

Every shape is given the way Roblox sees it: X is the wearer's right, Y is up, -Z is the
front, one unit is one stud, and the middle of the upper torso is at y 0.2. The game colors
the body like its wearer, so its colors are saved as shares of SKIN.
"""

import base64
import json
import math
import os
import random
import struct
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

folder = sys.argv[sys.argv.index("--") + 1]
os.makedirs(folder, exist_ok=True)

SKIN = (242, 196, 158)
FOLD = (206, 138, 106)
BLUSH = (236, 160, 130)
BLACK = (40, 37, 48)
SHEEN = (84, 78, 100)
INK = (16, 14, 20)
CORD = (236, 232, 222)
SKIN_TRIANGLES = 3400
VOXEL = 0.055
RAYS = 24
SHADE_REACH = 1.1

# Where the limbs of the plain figure are that the suit is measured on. The arms are held
# far out, so they never melt into the belly. SuitBuilder lowers them.
LEAN = math.radians(66)


def arm(side, x, y):
    c, s = math.cos(side * LEAN), math.sin(side * LEAN)
    x *= side
    return Vector((side * 1.5 + c * x - s * y, 0.65 + s * x + c * y, 0))


# Roblox animates any bone named like a limb, so none is.
BONES = {"Hips": (Vector((0, -0.8, 0)), 0), "Chest": (Vector((0, 0.2, 0)), 0)}
BONES["Belly"] = (Vector((0, -0.45, -1.0)), 0)
BONES["Flap"] = (Vector((0, -1.25, -1.85)), 0)
for SIDE, NAME in ((-1, "Left"), (1, "Right")):
    BONES[NAME + "Arm"] = (arm(SIDE, 0.4, -0.35), SIDE * LEAN)
    BONES[NAME + "Forearm"] = (arm(SIDE, 0.4, -1.3), SIDE * LEAN)
    BONES[NAME + "Thigh"] = (Vector((SIDE * 0.5, -1.6, 0)), 0)
    BONES[NAME + "Shin"] = (Vector((SIDE * 0.5, -2.4, 0)), 0)
NAMES = list(BONES)


def to_blender(p):
    return Vector((-p[0], p[2], p[1]))


def to_roblox(p):
    return Vector((-p[0], p[2], p[1]))


def rgb(color):
    return tuple(c / 255 for c in color)


def mix(a, b, share):
    share = max(0, min(1, share))
    return tuple(x + (y - x) * share for x, y in zip(a, b))


def ease(share):
    share = max(0, min(1, share))
    return share * share * (3 - 2 * share)


def to_linear(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


class Shape:
    """Triangles with a color and a part name at each corner."""

    def __init__(self):
        self.verts, self.faces, self.colors, self.parts = [], [], [], []

    def add(self, verts, faces, color, part):
        base = len(self.verts)
        self.verts += [Vector(v) for v in verts]
        self.faces += [tuple(i + base for i in f) for f in faces]
        self.colors += [rgb(color(v) if callable(color) else color) for v in verts]
        self.parts += [part] * len(verts)

    def grid(self, rows, color, part, closed=True, caps=True):
        """Rows of points from one end to the other. Blender turns the faces outward."""
        n = len(rows[0])
        verts = [p for row in rows for p in row]
        faces = []
        for r in range(len(rows) - 1):
            for c in range(n if closed else n - 1):
                d = (c + 1) % n
                faces.append((r * n + c, r * n + d, (r + 1) * n + d, (r + 1) * n + c))
        if caps:
            for start in (0, (len(rows) - 1) * n):
                middle = len(verts)
                verts.append(sum((Vector(p) for p in verts[start : start + n]), Vector()) / n)
                faces += [(middle, start + c, start + (c + 1) % n) for c in range(n)]
        self.add(verts, faces, color, part)

    def ball(self, middle, size, color, part, spin=None, around=28, rows=16, warp=None):
        points = []
        for r in range(rows + 1):
            up = math.pi * (r + 0.02) / (rows + 0.04) - math.pi / 2
            row = []
            for c in range(around):
                turn = c / around * math.tau
                way = Vector((math.cos(up) * math.sin(turn), math.sin(up), -math.cos(up) * math.cos(turn)))
                k = warp(way) if warp else 1
                p = Vector(way[i] * size[i] / 2 * k for i in range(3))
                row.append(Vector(middle) + (spin @ p if spin else p))
            points.append(row)
        self.grid(points, color, part)

    def tube(self, path, color, part, around=20, flat=1.0, steps=5, lobes=0, depth=0.0, ahead=(0, 0, -1)):
        """A round limb through (point, radius) stations."""
        spots = []
        for (a, ra), (b, rb) in zip(path, path[1:]):
            for i in range(steps):
                t = i / steps
                spots.append((Vector(a).lerp(Vector(b), t), ra + (rb - ra) * ease(t)))
        spots.append((Vector(path[-1][0]), path[-1][1]))
        rows = []
        ahead = Vector(ahead)
        for i, (p, radius) in enumerate(spots):
            along = (spots[min(i + 1, len(spots) - 1)][0] - spots[max(i - 1, 0)][0]).normalized()
            side = along.cross(ahead).normalized()
            front = side.cross(along).normalized()
            row = []
            for c in range(around):
                turn = c / around * math.tau
                k = radius * (1 - depth * abs(math.sin(turn * lobes / 2)) if lobes else 1)
                row.append(p + side * math.sin(turn) * k + front * math.cos(turn) * k * flat)
            rows.append(row)
        self.grid(rows, color, part)


def make_mesh(shape, name):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([to_blender(v) for v in shape.verts], [], shape.faces)
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for i, color in enumerate(shape.colors):
        layer.data[i].color = (*color, 1)
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(thing)
    bpy.context.view_layer.objects.active = thing
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.mesh.normals_make_consistent(inside=False)
    bpy.ops.object.mode_set(mode="OBJECT")
    return thing


def bake(thing):
    done = thing.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    verts = [to_roblox(v.co) for v in done.vertices]
    done.calc_loop_triangles()
    faces = [tuple(t.vertices) for t in done.loop_triangles]
    layer = done.color_attributes.get("Color")
    colors = [tuple(c.color)[:3] for c in layer.data] if layer else None
    bpy.data.objects.remove(thing)
    return verts, faces, colors


def flesh():
    """Balls and limbs melted into one skin, with creases where they press together."""
    s = Shape()
    s.ball((0, -0.28, -0.2), (3.9, 2.75, 3.5), SKIN, "Body")
    s.ball((0, -0.72, -0.35), (3.5, 1.7, 3.3), SKIN, "Body")
    s.ball((0, 0.1, 0.35), (3.1, 2.3, 2.3), SKIN, "Body")
    # Fills the belt, so nothing shows between them when the body leans.
    s.ball((0, -1.0, -0.1), (3.56, 1.4, 3.5), SKIN, "Body")
    s.ball((0, 0.78, 0.05), (2.7, 0.95, 1.75), SKIN, "Body")
    s.tube([((0, 0.6, 0.05), 0.78), ((0, 1.16, 0.02), 0.56)], SKIN, "Body")
    for side in (-1, 1):
        s.ball((side * 0.78, 0.26, -0.82), (1.95, 1.15, 1.4), SKIN, "Body", Matrix.Rotation(side * 0.38, 3, "Y"))
        s.ball((side * 1.5, 0.42, 0), (1.8, 1.55, 1.6), SKIN, "Body")
        s.ball((side * 1.85, 0.6, 0), (1.5, 1.45, 1.5), SKIN, "Body")
        s.tube(
            [
                (arm(side, 0.3, -0.45), 0.6),
                (arm(side, 0.38, -0.65), 0.68),
                (arm(side, 0.4, -0.9), 0.58),
                (arm(side, 0.4, -1.15), 0.62),
                (arm(side, 0.4, -1.55), 0.5),
                (arm(side, 0.4, -1.82), 0.43),
            ],
            SKIN,
            "Body",
        )
        s.ball((side * 0.68, -1.25, 0.5), (1.6, 1.35, 1.5), SKIN, "Body")
        s.tube(
            [
                ((side * 0.72, -1.15, 0), 0.9),
                ((side * 0.82, -1.6, -0.02), 0.93),
                ((side * 0.76, -2.05, -0.02), 0.68),
                ((side * 0.72, -2.38, 0.04), 0.7),
                ((side * 0.62, -2.75, 0.02), 0.52),
                ((side * 0.58, -2.95, 0), 0.5),
            ],
            SKIN,
            "Body",
        )
    thing = make_mesh(s, "Flesh")
    melt = thing.modifiers.new("Melt", "REMESH")
    melt.mode, melt.voxel_size = "VOXEL", VOXEL
    soft = thing.modifiers.new("Soft", "SMOOTH")
    soft.factor, soft.iterations = 0.6, 7
    cut = thing.modifiers.new("Cut", "DECIMATE")
    done = thing.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
    done.calc_loop_triangles()
    return thing, cut, len(done.loop_triangles)


def belt():
    """The mawashi: cloth wound around three times, a seat, a flap, and a knot."""
    s = Shape()

    def wrap(turn, height):
        fold = abs(math.sin(height * math.pi * 3)) ** 0.5
        bulge = 0.05 * fold + 0.02 * math.sin(turn * 7 + height * 9)
        edge = 0.1 * (1 - ease(min(height, 1 - height) / 0.12))
        low = 0.16 * math.cos(turn)  # lower under the belly than at the back
        wide, deep = 1.86 + bulge - edge, 1.83 + bulge - edge
        return Vector((math.sin(turn) * wide, -1.52 + height * 0.68 - low, -0.1 - math.cos(turn) * deep))

    def cloth(p):
        height = (p[1] + 1.52) / 0.68
        return mix(BLACK, SHEEN, 0.55 * abs(math.sin(height * math.pi * 3)) ** 2)

    rows = [[wrap(c / 36 * math.tau, r / 12) for c in range(36)] for r in range(13)]
    s.grid(rows, cloth, "Belt", caps=False)
    s.ball((0, -1.42, 0), (3.5, 1.75, 3.3), BLACK, "Seat", around=24, rows=10)
    # The flap hangs in pleats, a little wider at the end.
    rows = []
    for face in (1, -1):
        for r in range(9):
            t = (r if face == 1 else 8 - r) / 8
            half = 0.5 + 0.12 * t
            row = []
            for c in range(13):
                u = c / 12 * 2 - 1
                pleat = 0.035 * math.cos(u * math.pi * 3) if face == 1 else 0
                round_off = 0.1 * max(0, abs(u) - 0.8) / 0.2 * t
                z = -1.98 - 0.05 * math.sin(t * math.pi) - (0.09 + pleat if face == 1 else 0)
                row.append(Vector((u * half, -1.28 - 1.02 * t + round_off, z)))
            rows.append(row)
    rows.append(rows[0])
    s.grid(rows, lambda p: mix(BLACK, SHEEN, 0.5 * (0.5 + 0.5 * math.cos(p[0] / 0.56 * math.pi * 3))), "Flap", closed=False, caps=False)
    for side in (-1, 1):
        edge = [[row[0 if side < 0 else -1] for row in rows[:9]], [row[0 if side < 0 else -1] for row in rows[17:8:-1]]]
        s.grid(edge, BLACK, "Flap", closed=False, caps=False)
    for side in (-1, 1):
        s.ball((side * 0.46, -1.05, 1.86), (0.95, 0.62, 0.5), cloth_sheen(side), "Belt", Matrix.Rotation(side * 0.35, 3, "Z"), 14, 8)
        s.tube([((side * 0.14, -1.2, 1.9), 0.2), ((side * 0.3, -1.62, 1.86), 0.24), ((side * 0.36, -1.95, 1.74), 0.2)], BLACK, "Belt", 8, 0.4, 3)
    s.ball((0, -1.08, 1.96), (0.5, 0.6, 0.46), SHEEN, "Belt", around=12, rows=8)
    return s


def cloth_sheen(side):
    return lambda p: mix(BLACK, SHEEN, 0.5 + 0.5 * math.sin((p[0] * side + p[1]) * 16))


def hair():
    """A combed cap, tied on top and folded forward. Its origin is the head's middle."""
    s = Shape()

    def combed(way):
        turn = math.atan2(way[0], -way[2])
        strand = abs(math.sin(turn * 15)) ** 0.6
        return 1 + 0.03 * strand * math.cos(math.asin(max(-1, min(1, way[1]))))

    def strands(middle):
        def color(p):
            turn = math.atan2(p[0] - middle[0], -(p[2] - middle[2]))
            return mix(INK, SHEEN, 0.5 * abs(math.sin(turn * 15)) ** 3 * (0.35 + 0.65 * ease((p[1] - 0.3) / 0.5)))

        return color

    # Cut along a hairline: high over the face, and down to the neck at the back.
    rows, middle, around = [], Vector((0, 0.2, 0.06)), 60
    for r in range(11):
        t = r / 10
        row = []
        for c in range(around):
            turn = c / around * math.tau
            front = 0.5 + 0.5 * math.cos(turn)
            temple = math.exp(-(((abs((turn + math.pi) % math.tau - math.pi) - 0.95) / 0.28) ** 2))
            low = -0.52 + 0.98 * ease(front * 1.5) - 0.16 * temple
            up = low + (math.pi / 2 - 0.02 - low) * t
            way = Vector((math.cos(up) * math.sin(turn), math.sin(up), -math.cos(up) * math.cos(turn)))
            k = combed(way) * (0.94 if r == 0 else 1)
            row.append(middle + Vector((way[0] * 0.715 * k, way[1] * 0.66 * k, way[2] * 0.72 * k)))
        rows.append(row)
    s.grid(rows, strands(middle), "Hair", caps=False)
    # Swept back into a puff behind the ears.
    s.ball((0, 0.32, 0.42), (1.2, 0.9, 0.85), strands((0, 0.3, 0.42)), "Hair", warp=combed, around=30, rows=10)
    s.tube([((0, 0.74, 0.3), 0.24), ((0, 0.98, 0.34), 0.15)], INK, "Hair", 16)
    for ring in range(3):
        s.ball((0, 0.93 + ring * 0.07, 0.33), (0.4, 0.09, 0.4), CORD, "Cord", around=12, rows=4)
    knot = [
        ((0, 1.08, 0.35), 0.15),
        ((0, 1.25, 0.3), 0.2),
        ((0, 1.27, 0.05), 0.23),
        ((0, 1.17, -0.2), 0.27),
        ((0, 1.06, -0.42), 0.3),
        ((0, 1.0, -0.52), 0.26),
    ]
    s.tube(knot, lambda p: mix(INK, SHEEN, 0.55 * abs(math.sin(p[0] * 34)) ** 2), "Hair", 24, 0.55, 3, lobes=12, depth=0.1, ahead=(0, 1, 0.3))
    return s


def segment(p, a, b):
    along = b - a
    t = max(0, min(1, (p - a).dot(along) / along.length_squared))
    return (p - a - along * t).length


def get_weights(p, part):
    """How much each bone carries a corner. At most four, and together 1."""
    if part == "Flap":
        t = ease((-1.28 - p.y) / 0.35)
        return {"Flap": t, "Hips": 1 - t}
    # The belt and the skin under it turn together, so no gap opens between them.
    high = ease((p.y + 1.3) / 1.5)
    if part in ("Belt", "Seat"):
        return {"Hips": 1 - high, "Chest": high}
    gaps = {"Body": segment(p, Vector((0, -1.0, 0)), Vector((0, 0.4, 0))) - 1.75}
    for side, name in ((-1, "Left"), (1, "Right")):
        if p.x * side < 0.05:
            continue
        gaps[name + "Arm"] = segment(p, arm(side, 0.35, -0.15), arm(side, 0.4, -0.8)) - 0.66
        gaps[name + "Forearm"] = segment(p, arm(side, 0.4, -1.05), arm(side, 0.4, -1.9)) - 0.55
        gaps[name + "Thigh"] = segment(p, Vector((side * 0.78, -1.5, 0)), Vector((side * 0.76, -1.9, 0))) - 0.84
        # A leg that lifts must not pull at the waist.
        gaps[name + "Thigh"] += 2 * ease((p.y + 1.75) / 0.5)
        gaps[name + "Shin"] = segment(p, Vector((side * 0.7, -2.3, 0)), Vector((side * 0.6, -3, 0))) - 0.6
    near = min(gaps.values())
    weights = {name: math.exp(-(((gap - near) / 0.2) ** 2)) for name, gap in gaps.items()}
    total = sum(weights.values())
    weights = {name: w / total for name, w in weights.items()}
    body = weights.pop("Body")
    # The soft front: most at the belly's tip, and a little on the chest.
    reach = Vector(((p.x) / 1.9, (p.y + 0.5) / 1.15, (p.z + 1.7) / 1.5)).length
    chest = Vector(((abs(p.x) - 0.8) / 0.9, (p.y - 0.25) / 0.6, (p.z + 1.4) / 0.8)).length
    soft = max(0.9 * ease(1.15 - reach), 0.4 * ease(1.1 - chest)) * ease((p.y + 1.05) / 0.5)
    weights["Belly"] = body * soft
    weights["Chest"] = body * (1 - soft) * high
    weights["Hips"] = body * (1 - soft) * (1 - high)
    best = sorted(weights.items(), key=lambda w: -w[1])[:4]
    total = sum(w for _, w in best)
    return {name: w / total for name, w in best if w / total > 0.01}


random.seed(4)
WAYS = []
while len(WAYS) < RAYS:
    v = Vector([random.uniform(-1, 1) for _ in range(3)])
    if 0.1 < v.length < 1:
        WAYS.append(v.normalized())


def get_normals(verts, faces):
    """Smooth, except over sharp folds, where corners are split."""
    flats, around = [], {}
    keys = [tuple(round(c, 3) for c in v) for v in verts]
    for i, (a, b, c) in enumerate(faces):
        cross = (verts[b] - verts[a]).cross(verts[c] - verts[a])
        flats.append((cross.normalized(), cross.length))
        for k in (a, b, c):
            around.setdefault(keys[k], []).append(i)
    corners = []
    for i, face in enumerate(faces):
        row = []
        for k in face:
            total = Vector()
            for j in around[keys[k]]:
                if flats[j][0].dot(flats[i][0]) > 0.4:
                    total += flats[j][0] * flats[j][1]
            row.append(total.normalized())
        corners.append(row)
    return corners


def paint_skin(p):
    color = SKIN
    button = math.hypot(p.x / 0.15, (p.y + 0.5) / 0.13)
    if p.z < -1.2:
        color = mix(color, FOLD, 0.9 * ease(1.25 - button))
    for side in (-1, 1):
        cheek = Vector((p.x - side * 0.8, p.y - 0.3, p.z + 1.5)).length
        color = mix(color, BLUSH, 0.25 * ease(1 - cheek / 0.8))
    return color


def finish(name, verts, faces, colors, parts, origin):
    tree = BVHTree.FromPolygons(verts, faces)
    corners = get_normals(verts, faces)
    index, rows, tris = {}, [], []
    for face, normals in zip(faces, corners):
        tri = []
        for k, normal in zip(face, normals):
            key = (k, tuple(round(c, 1) for c in normal))
            if key not in index:
                dark = 0.0
                for way in WAYS:
                    way = (way + normal * 1.02).normalized()
                    hit = tree.ray_cast(verts[k] + normal * 0.03, way, SHADE_REACH)
                    if hit[0] is not None:
                        dark += 1 - hit[3] / SHADE_REACH
                color = colors[k]
                low = tuple(a * f for a, f in zip(color, (0.62, 0.42, 0.42)))
                index[key] = len(rows)
                rows.append((verts[k], normal, mix(color, low, min(1, dark / RAYS * 1.5)), parts[k]))
            tri.append(index[key])
        if len(set(tri)) == 3:
            tris.append(tri)
    low = Vector([min(r[0][i] for r in rows) for i in range(3)])
    high = Vector([max(r[0][i] for r in rows) for i in range(3)])
    middle = (low + high) / 2
    data = bytearray(struct.pack("<II", len(rows), len(tris)))
    for p, normal, color, part in rows:
        data += struct.pack("<fff", *(p - middle))
        data += struct.pack("<bbb", *(round(max(-1, min(1, k)) * 127) for k in normal))
        if name == "Body":
            color = tuple(c / s for c, s in zip(color, rgb(SKIN)))
        data += struct.pack("<BBB", *(round(max(0, min(1, k)) * 255) for k in color))
        weights = get_weights(p, part) if name == "Body" else {}
        pairs = [(NAMES.index(bone), round(w * 255)) for bone, w in weights.items()]
        pairs += [(0, 0)] * (4 - len(pairs))
        for bone, weight in pairs:
            data += struct.pack("<BB", bone, weight)
    for tri in tris:
        data += struct.pack("<HHH", *tri)
    with open(os.path.join(folder, name + ".txt"), "w") as file:
        file.write(base64.b64encode(bytes(data)).decode())
    print("PIECE", name, len(rows), len(tris), "middle", tuple(round(c, 3) for c in middle))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([to_blender(r[0] + origin) for r in rows], [], tris)
    layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
    for i, r in enumerate(rows):
        layer.data[i].color = (*to_linear(r[2]), 1)
    mesh.normals_split_custom_set_from_vertices([to_blender(r[1]) for r in rows])
    thing = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(thing)
    return thing, middle


for thing in list(bpy.context.scene.collection.all_objects):
    bpy.data.objects.remove(thing)

cloth = belt()
thing, cut, count = flesh()
cut.ratio = SKIN_TRIANGLES / count
verts, faces, _ = bake(thing)
colors, parts = [rgb(paint_skin(p)) for p in verts], ["Body"] * len(verts)
for i, p in enumerate(verts):
    # The belly button sinks in.
    gap = math.hypot(p.x / 0.17, (p.y + 0.5) / 0.15)
    if p.z < -1.2 and gap < 1:
        verts[i] = p + Vector((0, 0, 0.12 * ease(1 - gap)))
cloth_verts, cloth_faces, cloth_colors = bake(make_mesh(cloth, "Cloth"))
base = len(verts)
verts += cloth_verts
faces += [tuple(i + base for i in f) for f in cloth_faces]
colors += cloth_colors
parts += cloth.parts
made = [finish("Body", verts, faces, colors, parts, Vector())]
wig = hair()
count = sum(len(f) - 2 for f in wig.faces)
verts, faces, colors = bake(make_mesh(wig, "Wig"))
print("HAIR", count)
made.append(finish("Hair", verts, faces, colors, ["Hair"] * len(verts), Vector((0, 1.6, 0))))
with open(os.path.join(folder, "suit.json"), "w") as file:
    json.dump(
        {
            "Bones": [[name, *BONES[name][0], BONES[name][1]] for name in NAMES],
            "Body": list(made[0][1]),
            "Hair": list(made[1][1]),
        },
        file,
    )

# Pictures, with a plain head, hands, and feet.
plain = bpy.data.materials.new("Suit")
plain.use_nodes = True
tree = plain.node_tree
shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
paint = tree.nodes.new("ShaderNodeVertexColor")
paint.layer_name = "Color"
tree.links.new(paint.outputs[0], shader.inputs["Base Color"])
shader.inputs["Roughness"].default_value = 0.5
for thing, _ in made:
    thing.data.materials.append(plain)
extra = Shape()
extra.ball((0, 1.6, 0), (1.2, 1.24, 1.2), SKIN, "X", warp=lambda w: (abs(w[0]) ** 4 + abs(w[1]) ** 4 + abs(w[2]) ** 4) ** -0.25)
for side in (-1, 1):
    extra.ball(arm(side, 0.4, -2.05), (0.75, 0.7, 0.75), SKIN, "X")
    extra.ball((side * 0.6, -3.1, -0.15), (0.95, 0.5, 1.4), SKIN, "X")
    extra.ball((side * 0.24, 1.62, -0.6), (0.14, 0.26, 0.08), INK, "X")
figure = make_mesh(extra, "Figure")
for i, color in enumerate(extra.colors):
    figure.data.color_attributes["Color"].data[i].color = (*to_linear(color), 1)
figure.data.materials.append(plain)
for polygon in figure.data.polygons:
    polygon.use_smooth = True
scene = bpy.context.scene
for turn, power in (((0.75, 0.15, -0.6), 3.2), ((1.2, 0, 2.6), 1.3)):
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.rotation_euler = power, 0.1, turn
    scene.collection.objects.link(sun)
world = bpy.data.worlds.new("World")
world.use_nodes = True
background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs[0].default_value = (0.5, 0.6, 0.78, 1)
background.inputs[1].default_value = 0.6
scene.world = world
scene.render.engine = "CYCLES"
scene.cycles.samples = 16
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "Standard"
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
scene.collection.objects.link(camera)
scene.camera = camera
for shot, back in (("front", (-5, -17, 3)), ("back", (8, 15, 4)), ("side", (-18, -1, 1))):
    back = Vector(back)
    camera.data.lens = 72
    camera.location = Vector((0, 0, -0.9)) + back
    camera.rotation_euler = (-back).to_track_quat("-Z", "Y").to_euler()
    scene.render.resolution_x, scene.render.resolution_y = 620, 720
    scene.render.filepath = os.path.join(folder, shot + ".png")
    bpy.ops.render.render(write_still=True)
