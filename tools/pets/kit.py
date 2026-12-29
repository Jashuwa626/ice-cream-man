"""Shapes, faces, and outlines the pets are made of.

Blender axes: X is right, -Y is the front, Z is up. One unit is one stud.
"""

import math

import bpy
from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

INK = (0.16, 0.09, 0.17)
WHITE = (1.0, 0.99, 0.96)
BLUSH = (1.0, 0.52, 0.58)
MOUTH = (0.55, 0.13, 0.2)
TONGUE = (1.0, 0.5, 0.55)
OUTLINE = 0.055
# Phones draw every pet in town at once, so round things stay a little coarse.
DETAIL = 0.78


def rgb(red, green, blue):
    return (red / 255, green / 255, blue / 255)


def mix(a, b, share):
    return tuple(x + (y - x) * share for x, y in zip(a, b))


def rot(x=0, y=0, z=0):
    return (
        Matrix.Rotation(math.radians(z), 4, "Z")
        @ Matrix.Rotation(math.radians(y), 4, "Y")
        @ Matrix.Rotation(math.radians(x), 4, "X")
    )


class Shape:
    """Vertices with a color each. Normals come from the faces around them."""

    def __init__(self):
        self.verts, self.colors, self.faces = [], [], []

    def add(self, verts, colors, faces):
        base = len(self.verts)
        self.verts += [Vector(v) for v in verts]
        self.colors += colors
        self.faces += [tuple(i + base for i in f) for f in faces]
        return self


class Piece:
    """One mesh of a pet. Bodies ink their own outline."""

    def __init__(self, name, pivot=None):
        self.name, self.pivot = name, pivot
        self.verts, self.normals, self.colors, self.tris = [], [], [], []
        self.ink = set()  # which triangles are outline

    def put(self, shape, outline=OUTLINE, flat=False):
        tris = []
        for face in shape.faces:
            for i in range(1, len(face) - 1):
                tris.append((face[0], face[i], face[i + 1]))
        if flat:
            verts, colors, new = [], [], []
            for tri in tris:
                new.append(tuple(range(len(verts), len(verts) + 3)))
                verts += [shape.verts[i] for i in tri]
                colors += [shape.colors[i] for i in tri]
            normals = smooth_normals(verts, new)
        else:
            verts, colors, new = shape.verts, shape.colors, tris
            normals = smooth_normals(verts, tris)
        self._append(verts, normals, colors, new)
        if outline:
            if flat:
                hull_normals = smooth_normals(shape.verts, tris)
            else:
                hull_normals = normals
            hull = [v + n * outline for v, n in zip(shape.verts, hull_normals)]
            # Facing in, so only the rim past the shape itself shows.
            first = len(self.tris)
            self._append(
                hull,
                [n.copy() for n in hull_normals],
                [mix(INK, c, 0.12) for c in shape.colors],
                [(a, c, b) for a, b, c in tris],
            )
            self.ink.update(range(first, len(self.tris)))
        return shape

    def _append(self, verts, normals, colors, tris):
        base = len(self.verts)
        self.verts += [v.copy() for v in verts]
        self.normals += normals
        self.colors += colors
        self.tris += [tuple(i + base for i in t) for t in tris]


def smooth_normals(verts, tris):
    # Vertices in one spot share a normal, or every seam would show.
    keys = [tuple(round(c, 4) for c in v) for v in verts]
    sums = {}
    for a, b, c in tris:
        cross = (verts[b] - verts[a]).cross(verts[c] - verts[a])
        for i in (a, b, c):
            sums[keys[i]] = sums.get(keys[i], Vector()) + cross
    return [
        sums[k].normalized() if k in sums and sums[k].length > 1e-12 else Vector((0, 0, 1))
        for k in keys
    ]


def shade(color, share):
    """Soft light from above: share runs from 0 at the bottom to 1 at the top."""
    dark = tuple(c * f for c, f in zip(color, (0.8, 0.74, 0.84)))
    if share < 0.45:
        return mix(dark, color, share / 0.45)
    return mix(color, mix(color, WHITE, 0.22), (share - 0.45) / 0.55)


def paint(verts, color):
    low = min(v.z for v in verts)
    high = max(v.z for v in verts)
    span = max(high - low, 0.001)
    return [shade(color, (v.z - low) / span) for v in verts]


def blob(size, center=(0, 0, 0), color=WHITE, power=2.0, flat_power=None, detail=8, turn=None, warp=None):
    """A ball that turns into a rounded box as its power goes up. flat_power rounds
    it seen from above, power seen from the side."""
    around = flat_power or power
    detail = max(3, round(detail * DETAIL))
    index, verts, faces = {}, [], []

    def corner(axis, sign, i, j):
        a = math.tan((i / detail * 2 - 1) * math.pi / 4)
        b = math.tan((j / detail * 2 - 1) * math.pi / 4)
        p = [0, 0, 0]
        p[axis] = sign
        p[(axis + 1) % 3], p[(axis + 2) % 3] = a, b
        key = tuple(round(c, 5) for c in p)
        if key not in index:
            v = Vector(p).normalized()
            level = (abs(v.x) ** around + abs(v.y) ** around) ** (1 / around)
            v /= (level**power + abs(v.z) ** power) ** (1 / power)
            index[key] = len(verts)
            verts.append(v)
        return index[key]

    for axis in range(3):
        for sign in (-1, 1):
            for i in range(detail):
                for j in range(detail):
                    quad = [
                        corner(axis, sign, i, j),
                        corner(axis, sign, i + 1, j),
                        corner(axis, sign, i + 1, j + 1),
                        corner(axis, sign, i, j + 1),
                    ]
                    faces.append(tuple(quad if sign > 0 else quad[::-1]))
    half = Vector(size) / 2
    placed = []
    for v in verts:
        p = Vector((v.x * half.x, v.y * half.y, v.z * half.z))
        if warp:
            p = Vector(warp(p, v))
        placed.append(p)
    turn = turn or Matrix.Identity(4)
    placed = [turn @ p + Vector(center) for p in placed]
    return Shape().add(placed, paint(placed, color), faces)


def lathe(profile, color, center=(0, 0, 0), sides=24, turn=None, ripple=0, ripples=0):
    """Spins (radius, height) points around Z. color may be a function of the
    height's share."""
    verts, colors, faces = [], [], []
    low = min(z for _, z in profile)
    span = max(z for _, z in profile) - low or 1
    turn = turn or Matrix.Identity(4)
    for radius, z in profile:
        for s in range(sides):
            angle = s / sides * math.tau
            r = radius * (1 + ripple * math.cos(angle * ripples))
            verts.append(turn @ Vector((math.cos(angle) * r, math.sin(angle) * r, z)) + Vector(center))
            share = (z - low) / span
            colors.append(color(share, angle) if callable(color) else shade(color, share))
    rows = len(profile)
    for r in range(rows - 1):
        for s in range(sides):
            a, b = r * sides + s, r * sides + (s + 1) % sides
            faces.append((a, b, b + sides, a + sides))
    for row, order in ((0, -1), (rows - 1, 1)):
        ring = [row * sides + s for s in range(sides)]
        middle = sum((verts[i] for i in ring), Vector()) / sides
        verts.append(middle)
        colors.append(colors[ring[0]])
        for s in range(sides):
            pair = (ring[s], ring[(s + 1) % sides])
            faces.append((len(verts) - 1, *(pair if order > 0 else pair[::-1])))
    return Shape().add(verts, colors, faces)


def curve(points, steps=6):
    """A smooth line through points."""
    points = [Vector(p) for p in points]
    result = []
    for i in range(len(points) - 1):
        p0, p1 = points[max(i - 1, 0)], points[i]
        p2, p3 = points[i + 1], points[min(i + 2, len(points) - 1)]
        for s in range(steps):
            t = s / steps
            result.append(
                0.5
                * (
                    2 * p1
                    + (p2 - p0) * t
                    + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                    + (3 * p1 - p0 - 3 * p2 + p3) * t**3
                )
            )
    result.append(points[-1])
    return result


def tube(points, radius, color, sides=8, closed=False):
    """A round line. radius may be a function of the share along it."""
    points = [Vector(p) for p in points]
    size = radius if callable(radius) else lambda _: radius
    verts, faces = [], []
    count = len(points)
    up = None
    for i, p in enumerate(points):
        ahead = points[(i + 1) % count] if closed or i < count - 1 else p
        behind = points[i - 1] if closed or i > 0 else p
        along = (ahead - behind).normalized()
        if up is None:
            up = Vector((0, 0, 1)) if abs(along.z) < 0.9 else Vector((0, 1, 0))
        side = along.cross(up).normalized()
        up = side.cross(along).normalized()
        r = size(i / max(count - 1, 1))
        for s in range(sides):
            angle = s / sides * math.tau
            verts.append(p + (side * math.cos(angle) + up * math.sin(angle)) * r)
    for i in range(count if closed else count - 1):
        for s in range(sides):
            a, b = i * sides + s, i * sides + (s + 1) % sides
            c, d = (i + 1) % count * sides + (s + 1) % sides, (i + 1) % count * sides + s
            faces.append((a, d, c, b))
    if not closed:
        for end, way in ((0, -1), (count - 1, 1)):
            along = (points[end] - points[end - way]).normalized()
            tip = len(verts)
            verts.append(points[end] + along * size(end / (count - 1)) * 0.8)
            for s in range(sides):
                a, b = end * sides + s, end * sides + (s + 1) % sides
                faces.append((tip, b, a) if way > 0 else (tip, a, b))
    shape = Shape().add(verts, paint(verts, color), faces)
    # The winding depends on how the line runs, so make sure it faces out.
    first = faces[0]
    normal = (shape.verts[first[1]] - shape.verts[first[0]]).cross(
        shape.verts[first[2]] - shape.verts[first[0]]
    )
    if normal.dot(shape.verts[first[0]] - points[0]) < 0:
        shape.faces = [f[::-1] for f in shape.faces]
    return shape


def pillow(outline, depth, color, center=(0, 0, 0), turn=None):
    """A puffy cutout such as a star or a leaf. outline is (x, z) points around 0,
    counterclockwise seen from the front."""
    rings = ((1.0, 0.0), (0.95, 0.55), (0.82, 0.86), (0.5, 1.0))
    verts, faces = [], []
    n = len(outline)
    for way in (-1, 1):
        base = len(verts)
        for scale, lift in rings:
            for x, z in outline:
                verts.append(Vector((x * scale, way * depth / 2 * lift, z * scale)))
        verts.append(Vector((0, way * depth / 2, 0)))
        new = []
        for r in range(len(rings) - 1):
            for i in range(n):
                a, b = base + r * n + i, base + r * n + (i + 1) % n
                new.append((a, b, b + n, a + n))
        last = base + (len(rings) - 1) * n
        for i in range(n):
            new.append((last + i, last + (i + 1) % n, base + len(rings) * n))
        faces += new if way < 0 else [f[::-1] for f in new]
    turn = turn or Matrix.Identity(4)
    verts = [turn @ v + Vector(center) for v in verts]
    return Shape().add(verts, paint(verts, color), faces)


def star(radius, inner=0.52, tips=5, soft=3):
    points = []
    for i in range(tips * 2):
        r = radius if i % 2 == 0 else radius * inner
        angle = math.pi / 2 + i / (tips * 2) * math.tau
        points.append((math.cos(angle) * r, math.sin(angle) * r))
    return soften(points, soft)


def soften(points, rounds=2):
    for _ in range(rounds):
        cut = []
        for i, a in enumerate(points):
            b = points[(i + 1) % len(points)]
            cut.append((a[0] * 0.8 + b[0] * 0.2, a[1] * 0.8 + b[1] * 0.2))
            cut.append((a[0] * 0.2 + b[0] * 0.8, a[1] * 0.2 + b[1] * 0.8))
        points = cut
        if len(points) > 36:
            break
    return points


def oval(width, height, count=20, power=2.0):
    points = []
    for i in range(count):
        a = i / count * math.tau
        c, s = math.cos(a), math.sin(a)
        points.append(
            (
                math.copysign(abs(c) ** (2 / power), c) * width / 2,
                math.copysign(abs(s) ** (2 / power), s) * height / 2,
            )
        )
    return points


class Face:
    """Draws on the front of the shapes it gets, wrapped onto their surface."""

    def __init__(self, shapes, body, eyes, lids):
        verts, tris = [], []
        for shape in shapes:
            base = len(verts)
            verts += shape.verts
            tris += [tuple(i + base for i in f) for f in shape.faces]
        self.tree = BVHTree.FromPolygons(verts, tris)
        self.body, self.eyes, self.lids = body, eyes, lids

    def at(self, x, z, lift):
        hit, normal, _, _ = self.tree.ray_cast(Vector((x, -20, z)), Vector((0, 1, 0)))
        if hit is None:
            hit, normal, _, _ = self.tree.find_nearest(Vector((x, -2, z)))
        if normal.y > 0:
            normal = -normal
        return hit + (normal * 0.4 + Vector((0, -0.6, 0))) * lift

    def patch(self, piece, outline, x, z, color, lift, dome=0.0, tilt=0, to=None):
        """Fills an outline. dome puffs up its middle, and to is the color at the
        bottom."""
        turn = math.radians(tilt)
        rings = (1.0, 0.8, 0.5)
        verts, colors, faces = [], [], []
        n = len(outline)
        high = max(p[1] for p in outline)
        low = min(p[1] for p in outline)

        def place(px, pz, scale):
            px, pz = px * scale, pz * scale
            share = (high - pz) / max(high - low, 0.001)
            rx = px * math.cos(turn) - pz * math.sin(turn)
            rz = px * math.sin(turn) + pz * math.cos(turn)
            verts.append(self.at(x + rx, z + rz, lift + dome * (1 - scale * scale)))
            colors.append(mix(color, to, max(0, share * 1.6 - 0.6)) if to else color)

        for scale in rings:
            for px, pz in outline:
                place(px, pz, scale)
        place(0, 0, 0)
        for r in range(len(rings) - 1):
            for i in range(n):
                a, b = r * n + i, r * n + (i + 1) % n
                faces.append((a, b, b + n, a + n))
        for i in range(n):
            faces.append(((len(rings) - 1) * n + i, (len(rings) - 1) * n + (i + 1) % n, len(verts) - 1))
        piece.put(Shape().add(verts, colors, faces), outline=0)

    def line(self, piece, points, width, color=INK, lift=0.02):
        """A round stroke through (x, z) points, thinner at its ends."""
        path = curve([(p[0], 0, p[1]) for p in points], 5)
        path = [self.at(p.x, p.z, lift) for p in path]
        shape = tube(path, lambda t: width / 2 * (0.62 + 0.38 * math.sin(t * math.pi)), color, 6)
        shape.colors = [color] * len(shape.verts)
        piece.put(shape, outline=0)

    def eye(self, x, z, width, height, glow, side, look=0.0, wide=False):
        """A big shiny eye: ink, a glow of color below, and two lights."""
        self.patch(self.eyes, oval(width, height, 24, 2.25), x, z, INK, 0.03, 0.05)
        gx = x + look
        self.patch(self.eyes, oval(width * 0.78, height * 0.5, 18), gx, z - height * 0.2, mix(INK, glow, 0.55), 0.055, 0.045, to=glow)
        self.patch(self.eyes, oval(width * 0.36, height * 0.34, 14), gx, z - height * 0.06, INK, 0.075, 0.045)
        self.patch(self.eyes, oval(width * 0.46, height * 0.36, 14), gx - width * 0.15, z + height * 0.23, WHITE, 0.1, 0.04)
        self.patch(self.eyes, oval(width * 0.2, height * 0.16, 10), gx + width * 0.2, z - height * 0.22, WHITE, 0.1, 0.03)

    def eyes_open(self, z, spread, width, height, glow, look=0.0, wink=False, lashes=False):
        for side in (-1, 1):
            if wink and side > 0:
                self.squint(self.eyes, side * spread, z, width, side)
            else:
                self.eye(side * spread, z, width, height, glow, side, look)
            if lashes:
                for k in range(2):
                    ex = side * (spread + width * (0.42 + k * 0.08))
                    ez = z + height * (0.34 - k * 0.2)
                    self.line(self.eyes, [(ex, ez), (ex + side * 0.13, ez + 0.08 - k * 0.03)], 0.06)
            self.sleep(side * spread, z, width)

    def squint(self, piece, x, z, width, side):
        """The > or < of somebody laughing."""
        w, h = width * 0.42, width * 0.36
        self.line(piece, [(x + side * w, z + h), (x - side * w, z)], 0.1, lift=0.03)
        self.line(piece, [(x - side * w, z), (x + side * w, z - h)], 0.1, lift=0.03)

    def eyes_happy(self, z, spread, width):
        for side in (-1, 1):
            self.squint(self.eyes, side * spread, z, width, side)
            self.sleep(side * spread, z, width)

    def sleep(self, x, z, width):
        w = width * 0.5
        self.line(self.lids, [(x - w, z), (x, z - w * 0.55), (x + w, z)], 0.09, lift=0.03)

    def brows(self, z, spread, width, angle=0.0, color=INK, thick=0.11, cocked=0.0):
        """angle is how far the inner end drops, for a cheeky look."""
        for side in (-1, 1):
            rise = cocked if side > 0 else 0
            inner = (side * (spread - width / 2), z - angle / 2 + rise)
            outer = (side * (spread + width / 2), z + angle / 2 + rise)
            middle = (side * spread, z + 0.05 + rise)
            self.line(self.body, [inner, middle, outer], thick, color, 0.05)

    def blush(self, z, spread, width=0.42, color=BLUSH):
        for side in (-1, 1):
            self.patch(self.body, oval(width, width * 0.58, 14), side * spread, z, color, 0.022)

    def smile(self, z, width, depth=None, skew=0.0, x=0.0):
        depth = depth or width * 0.32
        self.line(
            self.body,
            [(x - width / 2, z - skew), (x, z - depth), (x + width / 2, z + skew)],
            0.085,
        )

    def cat(self, z, width):
        w = width / 4
        self.line(self.body, [(-2 * w, z), (-w, z - w * 0.8), (0, z)], 0.08)
        self.line(self.body, [(0, z), (w, z - w * 0.8), (2 * w, z)], 0.08)

    def grin(self, z, width, height, fang=False, x=0.0):
        """An open, laughing mouth."""
        shape = []
        for i in range(9):
            t = i / 8
            shape.append((width / 2 - width * t, height * 0.08 * math.sin(t * math.pi) * -1 + height / 2))
        for i in range(1, 12):
            a = math.pi + i / 12 * math.pi
            shape.append((math.cos(a) * width / 2, math.sin(a) * height * 0.95 + height / 2))
        middle = height * 0.05
        shape = [(px, pz - middle) for px, pz in shape]
        rim = [(px * 1.13, pz * 1.15) for px, pz in shape]
        self.patch(self.body, rim, x, z, INK, 0.024)
        self.patch(self.body, shape, x, z, MOUTH, 0.04)
        self.patch(self.body, oval(width * 0.56, height * 0.4, 14), x, z - height * 0.24, TONGUE, 0.055, 0.02)
        if fang:
            self.patch(self.body, soften([(-0.08, 0.08), (0, -0.1), (0.08, 0.08)][::1], 1), x + width * 0.26, z + height * 0.34, WHITE, 0.07)

    def oh(self, z, width):
        self.patch(self.body, oval(width * 1.3, width * 1.45, 16), 0, z, INK, 0.024)
        self.patch(self.body, oval(width, width * 1.15, 16), 0, z, MOUTH, 0.04)
        self.patch(self.body, oval(width * 0.6, width * 0.45, 12), 0, z - width * 0.26, TONGUE, 0.055)

    def shine(self, x, z, width=0.34, tilt=32, piece=None):
        """The gloss mark of something shiny."""
        piece = piece or self.body
        self.patch(piece, oval(width, width * 0.5, 14), x, z, WHITE, 0.02, 0.01, tilt)
        self.patch(piece, oval(width * 0.28, width * 0.24, 10), x - width * 0.62, z - width * 0.55, WHITE, 0.02)


class Pet:
    def __init__(self, name, hover=0.0, bounce=0.6, rigid=False):
        self.name, self.hover, self.bounce, self.rigid = name, hover, bounce, rigid
        self.pieces = []
        self.body = self.piece("Body")
        self.eyes = self.piece("Eyes")
        self.lids = self.piece("Lids")

    def piece(self, name, pivot=None):
        piece = Piece(name, pivot)
        self.pieces.append(piece)
        return piece

    def face(self, *shapes):
        return Face(shapes, self.body, self.eyes, self.lids)

    def feet(self, color, spread, y=-0.12, size=(0.72, 0.95, 0.5), z=0.22):
        for side, name in ((-1, "LegL"), (1, "LegR")):
            leg = self.piece(name, (side * spread, y + 0.1, z + 0.45))
            leg.put(blob(size, (side * spread, y, z), color, 2.4, detail=6))

    def arms(self, color, x, z, y=-0.25, size=(0.42, 0.44, 0.72), lean=38):
        for side, name in ((-1, "ArmL"), (1, "ArmR")):
            arm = self.piece(name, (side * (x - 0.15), y, z + 0.2))
            arm.put(blob(size, (side * x, y, z), color, 2.2, detail=6, turn=rot(y=-side * lean)))
