"""Modeling helpers for the pets. X is across, Z is up, and pets look toward -Y.

A pet is a set of pieces. The body never moves by itself. Every limb is a piece of
its own that turns around its joint, and its top sits inside the body, so it stays
connected however far it swings.
"""

import math

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

V = Vector
WHITE = (255, 252, 246)
INK = (44, 34, 52)
MOUTH = (96, 28, 50)
TONGUE = (240, 112, 130)


def mix(a, b, t):
    return tuple(a[i] + (b[i] - a[i]) * t for i in range(3))


def shade(color, amount):
    return mix(color, (255, 255, 255), amount) if amount > 0 else mix(color, (24, 14, 40), -amount)


class Shape:
    """Points and faces with one color per face."""

    def __init__(self):
        self.points, self.faces, self.colors = [], [], []

    def join(self, other):
        base = len(self.points)
        self.points += other.points
        self.faces += [tuple(i + base for i in face) for face in other.faces]
        self.colors += other.colors
        return self

    def moved(self, matrix):
        out = Shape()
        out.points = [matrix @ p for p in self.points]
        flips = matrix.determinant() < 0
        out.faces = [tuple(reversed(f)) if flips else f for f in self.faces]
        out.colors = list(self.colors)
        return out

    def at(self, x, y, z):
        return self.moved(Matrix.Translation((x, y, z)))

    def turned(self, x=0, y=0, z=0):
        turn = Matrix.Rotation(math.radians(z), 4, "Z") @ Matrix.Rotation(math.radians(y), 4, "Y")
        return self.moved(turn @ Matrix.Rotation(math.radians(x), 4, "X"))

    def scaled(self, x, y=None, z=None):
        return self.moved(Matrix.Diagonal((x, y or x, z or x, 1)))

    def mirrored(self):
        return self.moved(Matrix.Diagonal((-1, 1, 1, 1)))

    def painted(self, pick):
        """Colors faces by their middle point. None keeps a face's color."""
        for index, face in enumerate(self.faces):
            middle = sum((self.points[i] for i in face), V()) / len(face)
            self.colors[index] = pick(middle) or self.colors[index]
        return self


def rings(loops, colors, cap_start=True, cap_end=True, closed=True):
    """Skins a list of loops with the same number of points."""
    shape = Shape()
    count = len(loops[0])
    for loop in loops:
        shape.points += [V(p) for p in loop]
    for row in range(len(loops) - 1):
        color = colors[row] if isinstance(colors, list) else colors
        for i in range(count if closed else count - 1):
            j = (i + 1) % count
            a, b = row * count, (row + 1) * count
            shape.faces.append((a + i, a + j, b + j, b + i))
            shape.colors.append(color)
    if cap_start:
        shape.faces.append(tuple(reversed(range(count))))
        shape.colors.append(colors[0] if isinstance(colors, list) else colors)
    if cap_end:
        base = (len(loops) - 1) * count
        shape.faces.append(tuple(base + i for i in range(count)))
        shape.colors.append(colors[-1] if isinstance(colors, list) else colors)
    return shape


def lathe(profile, color, segments=28, radius=None, is_hoop=False):
    """Turns (radius, height[, color]) points around Z. `radius(angle, height)`
    scales a ring, for pleats and hexagons. A hoop has a hole through it, and its
    profile ends where it starts."""
    loops, colors = [], []
    for point in profile:
        loop = []
        for i in range(segments):
            angle = math.tau * i / segments
            r = max(point[0], 0.0005) * (radius(angle, point[1]) if radius else 1)
            loop.append((math.cos(angle) * r, math.sin(angle) * r, point[1]))
        loops.append(loop)
        colors.append(point[2] if len(point) > 2 else color)
    return rings(loops, colors, not is_hoop, not is_hoop)


def smooth(sections, steps=4):
    """Adds sections between the given ones, for finer color edges."""
    flat = [(*c, w, d, p) for c, w, d, p in sections]
    return [(q[:3], *q[3:]) for q in curve(flat, steps)]


def patch_on_ball(center, radius, lon, lat, wide, tall, color, seed=0.0, lift=0.02):
    """A shape with a wavy edge, bent over a ball. Longitude 0 looks toward -Y."""
    shape, sides, rows = Shape(), 26, 4
    for row in range(rows + 1):
        for i in range(sides):
            a = math.tau * i / sides
            edge = 1 + 0.17 * math.sin(a * 3 + seed) + 0.1 * math.sin(a * 5 + seed * 2.3) + 0.06 * math.sin(a * 8 + seed)
            share = row / rows * edge
            x = math.radians(lon) + math.cos(a) * math.radians(wide) * share / max(0.35, math.cos(math.radians(lat)))
            z = math.radians(lat) + math.sin(a) * math.radians(tall) * share
            grow = radius + (lift if row < rows else -lift)
            shape.points.append(V(center) + V((math.sin(x) * math.cos(z), -math.cos(x) * math.cos(z), math.sin(z))) * grow)
    for row in range(rows):
        for i in range(sides):
            j = (i + 1) % sides
            a, b = row * sides, (row + 1) * sides
            shape.faces.append((a + i, b + i, b + j, a + j))
            shape.colors.append(color)
    return shape


def loft(sections, color, segments=20):
    """Stacks superellipses: (center, half width, half depth, power). A power of 2 is
    round and 4 nearly square. Sections face up."""
    loops = []
    for center, wide, deep, power in sections:
        loop = []
        for i in range(segments):
            angle = math.tau * i / segments
            c, s = math.cos(angle), math.sin(angle)
            x = math.copysign(abs(c) ** (2 / power), c) * max(wide, 0.0005)
            y = math.copysign(abs(s) ** (2 / power), s) * max(deep, 0.0005)
            loop.append((center[0] + x, center[1] + y, center[2]))
        loops.append(loop)
    return rings(loops, color)


def ball(rx, ry, rz, color, segments=16, rows=10):
    loops = []
    for row in range(rows + 1):
        up = math.pi * (row / rows - 0.5)
        r = max(math.cos(up), 0.002)
        loops.append(
            [
                (
                    math.cos(math.tau * i / segments) * r * rx,
                    math.sin(math.tau * i / segments) * r * ry,
                    math.sin(up) * rz,
                )
                for i in range(segments)
            ]
        )
    return rings(loops, color)


def curve(points, steps=4):
    """A smooth line through points (Catmull-Rom). Points may carry a radius."""
    points = [tuple(p) for p in points]
    padded = [points[0]] + points + [points[-1]]
    out = []
    for i in range(1, len(padded) - 2):
        p0, p1, p2, p3 = padded[i - 1 : i + 3]
        for step in range(steps):
            t = step / steps
            out.append(
                tuple(
                    0.5
                    * (
                        2 * b
                        + (c - a) * t
                        + (2 * a - 5 * b + 4 * c - d) * t * t
                        + (3 * b - a - 3 * c + d) * t**3
                    )
                    for a, b, c, d in zip(p0, p1, p2, p3)
                )
            )
    return out + [points[-1]]


def tube(points, color, segments=10, steps=3, flat=1.0, round_ends=True, stripe=None):
    """A limb along (x, y, z, radius) points. A stripe color
    takes every other pair of sides, and runs the whole length."""
    line = curve(points, steps) if steps > 1 else [tuple(p) for p in points]
    spots = [V(p[:3]) for p in line]
    sizes = [max(p[3], 0.004) for p in line]
    if round_ends:
        for end, step in ((0, 1), (-1, -1)):
            out = (spots[end] - spots[end + step]).normalized()
            size, spot = sizes[end], spots[end]
            extra = [(spot + out * size * 0.6, size * 0.8), (spot + out * size, size * 0.3)]
            if end == 0:
                spots = [e[0] for e in reversed(extra)] + spots
                sizes = [e[1] for e in reversed(extra)] + sizes
            else:
                spots += [e[0] for e in extra]
                sizes += [e[1] for e in extra]
    loops = []
    tangent = (spots[1] - spots[0]).normalized()
    side = tangent.cross(V((0, 1, 0)))
    if side.length < 0.1:
        side = tangent.cross(V((1, 0, 0)))
    side.normalize()
    for i, spot in enumerate(spots):
        ahead = spots[min(i + 1, len(spots) - 1)] - spots[max(i - 1, 0)]
        tangent = ahead.normalized() if ahead.length > 1e-6 else tangent
        side = (side - tangent * side.dot(tangent)).normalized()
        up = tangent.cross(side)
        loops.append(
            [
                spot
                + side * math.cos(math.tau * k / segments) * sizes[i]
                + up * math.sin(math.tau * k / segments) * sizes[i] * flat
                for k in range(segments)
            ]
        )
    shape = rings(loops, color)
    if stripe:
        for index in range(len(loops) * segments - segments):
            if index % segments % 4 < 2:
                shape.colors[index] = stripe
    return shape


def ring(radius, thickness, color, segments=24, sides=8, start=0, end=360, deep=1.0):
    """Part of a hoop standing in the XZ plane."""
    whole = abs(end - start) >= 360
    count = segments if whole else segments + 1
    loops = []
    for i in range(count):
        angle = math.radians(start + (end - start) * i / segments)
        out = V((math.cos(angle), 0, math.sin(angle)))
        loops.append(
            [
                out * (radius + math.cos(math.tau * k / sides) * thickness)
                + V((0, math.sin(math.tau * k / sides) * thickness * deep, 0))
                for k in range(sides)
            ]
        )
    if whole:
        loops.append(loops[0])
    return rings(loops, color, not whole, not whole)


def from_bmesh(bm, color):
    shape = Shape()
    bm.verts.ensure_lookup_table()
    shape.points = [v.co.copy() for v in bm.verts]
    shape.faces = [tuple(v.index for v in f.verts) for f in bm.faces]
    shape.colors = [color] * len(shape.faces)
    bm.free()
    return shape


def box(x, y, z, color, bevel=0.08, steps=2):
    """A box with rounded edges, centered."""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    bmesh.ops.scale(bm, vec=(x, y, z), verts=bm.verts)
    if bevel:
        bmesh.ops.bevel(
            bm, geom=bm.edges[:], offset=bevel, segments=steps, profile=0.5, affect="EDGES"
        )
    bm.verts.index_update()
    return from_bmesh(bm, color)


def plate(outline, depth, color, bevel=0.04, side=None):
    """A flat shape in the XZ plane, cut out of an outline that runs counterclockwise
    seen from the front."""
    bm = bmesh.new()
    front = [bm.verts.new((x, -depth / 2, z)) for x, z in outline]
    back = [bm.verts.new((x, depth / 2, z)) for x, z in outline]
    bm.faces.new(front)
    bm.faces.new(list(reversed(back)))
    count = len(outline)
    for i in range(count):
        j = (i + 1) % count
        bm.faces.new((front[j], front[i], back[i], back[j]))
    if bevel:
        rims = [e for e in bm.edges if abs(e.verts[0].co.y - e.verts[1].co.y) < 1e-6]
        bmesh.ops.bevel(bm, geom=rims, offset=bevel, segments=1, affect="EDGES")
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    bm.verts.index_update()
    shape = from_bmesh(bm, color)
    if side:
        limit = depth / 2 - 1e-4
        shape.painted(lambda p: None if abs(p.y) > limit else side)
    return shape


def star(points, outer, inner):
    return [
        (
            math.cos(math.pi / 2 + math.pi * i / points) * (outer if i % 2 == 0 else inner),
            math.sin(math.pi / 2 + math.pi * i / points) * (outer if i % 2 == 0 else inner),
        )
        for i in range(points * 2)
    ]


def facing(normal, up=V((0, 0, 1))):
    """A turn that points -Y along a normal and keeps Z as upright as it can."""
    back = -V(normal).normalized()
    side = back.cross(up)
    if side.length < 1e-4:
        side = V((1, 0, 0))
    side.normalize()
    high = side.cross(back)
    return Matrix((side, back, high)).transposed().to_4x4()


class Pet:
    def __init__(self, name, hover=0.0, bounce=0.5):
        self.name, self.hover, self.bounce = name, hover, bounce
        self.pieces = {}
        self.skin = Shape()
        self.mouth_lift = 0.0

    def piece(self, name, pivot=(0, 0, 0), **look):
        if name not in self.pieces:
            self.pieces[name] = {"shape": Shape(), "pivot": V(pivot), **look}
        return self.pieces[name]["shape"]

    def body(self, shape, is_face=True):
        """Adds to the body. Faces lie on whatever was added as one."""
        self.piece("Body").join(shape)
        if is_face:
            self.skin.join(shape)
        return self

    def spot(self, x, z, lift=0.0):
        """The point and normal of the front of the body at a place."""
        if not hasattr(self, "_tree") or self._size != len(self.skin.faces):
            self._tree = BVHTree.FromPolygons(self.skin.points, self.skin.faces)
            self._size = len(self.skin.faces)
        hit, normal, _, _ = self._tree.ray_cast(V((x, -30, z)), V((0, 1, 0)))
        if hit is None:
            return None, V((0, -1, 0))
        if normal.y > 0:
            normal = -normal
        return hit + normal * lift, normal

    def pair(self, name, shape, pivot, **look):
        """Adds a limb on the +X side and its mirror image."""
        self.piece(name + "L", pivot, **look).join(shape)
        mirrored = (-pivot[0], pivot[1], pivot[2])
        self.piece(name + "R", mirrored, **look).join(shape.mirrored())

    # Limbs. All of them are given for the +X side.

    def arm(self, shoulder, elbow, wrist, size, color, hand, cuff=None, fist=False, name="Arm"):
        a, b, c = V(shoulder), V(elbow), V(wrist)
        shape = tube(
            [(*a, size * 1.25), (*a.lerp(b, 0.5), size * 1.05), (*b, size), (*c, size * 0.86)],
            color,
        )
        out = (c - b).normalized()
        if cuff:
            band = lathe(
                [(size * 1.0, -0.07), (size * 1.3, -0.06), (size * 1.3, 0.06), (size * 1.0, 0.07)],
                cuff,
                12,
            )
            shape.join(band.moved(Matrix.Translation(c) @ V((0, 0, 1)).rotation_difference(out).to_matrix().to_4x4()))
        shape.join(make_hand(size * 1.5, hand, fist).moved(Matrix.Translation(c) @ hand_frame(out)))
        self.pair(name, shape, shoulder)

    def leg(self, hip, knee, ankle, size, color, foot, shoe="shoe", sole=WHITE, name="Leg"):
        a, b, c = V(hip), V(knee), V(ankle)
        shape = tube([(*a, size * 1.3), (*b, size), (*c, size * 0.86)], color)
        shape.join(FEET[shoe](size * 1.55, foot, sole).at(c.x, c.y, 0))
        self.pair(name, shape, hip)

    # Faces.

    def eyes(
        self,
        z,
        spread,
        size,
        iris,
        lid,
        height=1.1,
        droop=0.24,
        tilt=0.0,
        gaze=(0, 0),
        brow=None,
        brow_tilt=0.0,
        brow_lift=0.1,
        lashes=0,
        pupil=0.5,
        lower=0.0,
        wink=False,
        on=None,
    ):
        """Eyes set into the body, with real lids. `droop` is how much of the eye the
        upper lid covers, and `tilt` above 0 lowers it toward the nose."""
        open_, shut = self.piece("Body"), self.piece("Lids", is_blink=True)
        for side in (-1, 1):
            if on:
                spot, normal = V((side * on[0], on[1], z)), V((side * 0.12, -1, 0.05)).normalized()
            else:
                spot, normal = self.spot(side * spread, z)
            normal = (normal + V((0, -1.4, 0))).normalized()
            frame = Matrix.Translation(spot) @ facing(normal)
            rx, rz, ry = size / 2, size / 2 * height, size * 0.2

            def cover(u, v, grow):
                rest = max(0.0, 1 - u * u - v * v)
                return V((u * rx * grow, -ry * math.sqrt(rest) * grow - size * 0.03, v * rz * grow))

            def patch(cx, cz, r, grow, color, tall=1.0):
                shape = Shape()
                rows = 3
                shape.points.append(cover(cx, cz, grow))
                for row in range(1, rows + 1):
                    for i in range(18):
                        angle = math.tau * i / 18
                        u = cx + math.cos(angle) * r * row / rows
                        v = cz + math.sin(angle) * r * tall * row / rows
                        far = math.hypot(u, v)
                        if far > 0.97:
                            u, v = u / far * 0.97, v / far * 0.97
                        shape.points.append(cover(u, v, grow))
                for i in range(18):
                    shape.faces.append((0, 1 + i, 1 + (i + 1) % 18))
                for row in range(rows - 1):
                    a, b = 1 + row * 18, 1 + (row + 1) * 18
                    for i in range(18):
                        j = (i + 1) % 18
                        shape.faces.append((a + i, b + i, b + j, a + j))
                shape.colors = [color] * len(shape.faces)
                return shape

            def lid_shell(line, grow, color, upper=True):
                """The part of a shell over the eye above a line, with a thick edge."""
                shape, cols, rows = Shape(), 14, 5
                for i in range(cols + 1):
                    u = -0.999 + 1.998 * i / cols
                    edge = math.sqrt(max(0, 1 - u * u))
                    low = max(-edge, min(edge, line(u)))
                    for j in range(rows + 1):
                        v = low + (edge - low) * j / rows if upper else low - (low + edge) * j / rows
                        shape.points.append(cover(u, v, grow))
                    inner = cover(u, low, 0.96)
                    shape.points.append(inner)
                step = rows + 2
                for i in range(cols):
                    a, b = i * step, (i + 1) * step
                    for j in range(rows):
                        face = (a + j, b + j, b + j + 1, a + j + 1)
                        shape.faces.append(face if upper else tuple(reversed(face)))
                        shape.colors.append(color)
                    face = (a + rows + 1, b + rows + 1, b, a)
                    shape.faces.append(face if upper else tuple(reversed(face)))
                    shape.colors.append(shade(color, -0.35))
                return shape

            face = Shape()
            if wink and side == 1:
                points = [cover(u, 0.28 - 0.5 * u * u, 1.0) for u in (-0.8, -0.4, 0, 0.4, 0.8)]
                face.join(tube([(*p, size * 0.055) for p in points], INK, 6, 2))
                open_.join(face.moved(frame))
                continue
            face.join(ball(rx, ry, rz, WHITE, 18, 10).at(0, -size * 0.03, 0))
            cx, cz = gaze[0] - side * 0.08, gaze[1] - droop * 0.3 + lower * 0.3
            face.join(patch(cx, cz, 0.62, 1.012, shade(iris, -0.45), 1 / height))
            face.join(patch(cx, cz, 0.54, 1.024, iris, 1 / height))
            face.join(patch(cx, cz - 0.16, 0.34, 1.03, shade(iris, 0.35), 0.8 / height))
            face.join(patch(cx, cz, pupil * 0.62, 1.036, INK, 1 / height))
            face.join(patch(cx - 0.2, cz + 0.2, 0.15, 1.05, WHITE, 1 / height))
            face.join(patch(cx + 0.2, cz - 0.2, 0.07, 1.05, WHITE, 1 / height))
            line = lambda u: 1 - 2 * droop + side * u * tilt
            face.join(lid_shell(line, 1.1, lid))
            if lower > 0:
                face.join(lid_shell(lambda u: -1 + 2 * lower + 0.1 * (1 - u * u), 1.1, lid, False))
            for lash in range(lashes):
                u = side * (0.62 + lash * 0.17)
                edge = line(u)
                start = cover(u, min(edge, math.sqrt(1 - u * u) * 0.98), 1.08)
                tip = start + V((side * 0.16, -0.05, 0.16 - lash * 0.05)) * size
                face.join(tube([(*start, size * 0.035), (*tip, size * 0.008)], INK, 5, 1))
            if brow:
                points = []
                for k in range(5):
                    t = k / 2 - 1
                    u = t * 0.92
                    z_ = 1.16 + brow_lift + side * u * brow_tilt + 0.2 * (1 - t * t)
                    points.append((u * rx, -ry * 0.75 - size * 0.06, z_ * rz, size * (0.085 - 0.035 * abs(t))))
                face.join(tube(points, brow, 6, 2, 0.7))
            open_.join(face.moved(frame))
            closed = lid_shell(lambda u: -1.0, 1.13, lid)
            crease = [cover(u, -0.35 + 0.32 * u * u, 1.15) for u in (-0.85, -0.45, 0, 0.45, 0.85)]
            closed.join(tube([(*p, size * 0.035) for p in crease], INK, 5, 2))
            shut.join(closed.moved(frame))

    def sheet(self, x, z, half, top, bottom, color, lift, cols=12, rows=4, x0=-1.0, x1=1.0):
        """A thin shape laid over the front of the body, between two edges."""
        shape = Shape()
        for i in range(cols + 1):
            t = x0 + (x1 - x0) * i / cols
            for j in range(rows + 1):
                h = top(t) + (bottom(t) - top(t)) * j / rows
                spot, _ = self.spot(x + t * half, z + h, 0)
                spot = spot or V((x + t * half, 0, z + h))
                shape.points.append(spot + V((0, -lift - self.mouth_lift, 0)))
        for i in range(cols):
            for j in range(rows):
                a, b = i * (rows + 1) + j, (i + 1) * (rows + 1) + j
                shape.faces.append((a, a + 1, b + 1, b))
                shape.colors.append(color)
        return shape

    def mouth(self, z, width, kind="smile", curve_=0.22, skew=0.0, drop=0.42, x=0.0, teeth=True,
              tongue=True, thick=0.035, fangs=False, lift=0.0):
        """A mouth drawn on the body: `smile` and `smirk` are lines, `open` and `grit`
        have an inside."""
        half = width / 2
        self.mouth_lift = lift
        top = lambda t: (curve_ * t * t + skew * t) * width
        low = lambda t: top(t) - drop * width * max(0, 1 - abs(t) ** 2.4) ** 0.6
        target = self.piece("Body")

        def line(edge, t0=-1.0, t1=1.0, size=thick):
            points = []
            for k in range(9):
                t = t0 + (t1 - t0) * k / 8
                spot, normal = self.spot(x + t * half, z + edge(t), 0)
                if spot:
                    points.append((*(spot + normal * (size * 0.25 + lift)), size))
            target.join(tube(points, INK, 6, 1))

        if kind in ("open", "grit"):
            target.join(self.sheet(x, z, half, top, low, WHITE if kind == "grit" else MOUTH, 0.012))
            line(low)
            if kind == "grit":
                for t in (-0.6, -0.3, 0, 0.3, 0.6):
                    points = []
                    for share in (0.05, 0.95):
                        h = top(t) + (low(t) - top(t)) * share
                        spot, _ = self.spot(x + t * half, z + h, 0.02 + lift)
                        points.append((*spot, thick * 0.45))
                    target.join(tube(points, shade(WHITE, -0.45), 5, 1))
            elif teeth:
                bite = lambda t: max(top(t) - drop * width * 0.32, low(t))
                target.join(self.sheet(x, z, half, top, bite, WHITE, 0.022, 12, 2, -0.86, 0.86))
            if kind == "open" and tongue:
                hump = lambda t: low(t) + drop * width * 0.42 * max(0, 1 - (t / 0.62) ** 2)
                target.join(self.sheet(x, z, half, hump, low, TONGUE, 0.018, 10, 3, -0.6, 0.6))
        line(top)
        for t in (-1, 1):
            spot, normal = self.spot(x + t * half, z + top(t), 0)
            if spot:
                target.join(ball(thick * 1.7, thick * 1.2, thick * 1.7, INK, 8, 6).at(*(spot + normal * lift)))
        if fangs:
            for t in (-0.55, 0.55):
                spot, _ = self.spot(x + t * half, z + top(t), 0.02)
                target.join(lathe([(0.055, 0), (0.0, -0.17)], WHITE, 6).at(*spot))

    def cheeks(self, z, spread, size, color, lift=0.012):
        for side in (-1, 1):
            shape = Shape()
            shape.points.append(self.spot(side * spread, z, lift)[0])
            for i in range(14):
                angle = math.tau * i / 14
                spot, _ = self.spot(side * spread + math.cos(angle) * size, z + math.sin(angle) * size * 0.6, lift)
                shape.points.append(spot or shape.points[0])
            shape.faces = [(0, 1 + i, 1 + (i + 1) % 14) for i in range(14)]
            shape.colors = [color] * 14
            self.piece("Body").join(shape)


def hand_frame(out):
    """Fingers run along `out`, with the thumb toward the front."""
    z = V(out).normalized()
    y = V((0, 1, 0)) - z * z.y
    if y.length < 0.2:
        y = V((0, 0, 1)) - z * z.z
    y.normalize()
    return Matrix((y.cross(z), y, z)).transposed().to_4x4()


def make_hand(size, color, fist=False):
    """A mitten hand with three fingers and a thumb, reaching along Z."""
    palm = loft(
        [
            ((0, 0, -size * 0.1), size * 0.34, size * 0.4, 2.2),
            ((0, 0, size * 0.25), size * 0.42, size * 0.58, 2.6),
            ((0, 0, size * 0.75), size * 0.4, size * 0.62, 2.8),
            ((0, 0, size * 0.98), size * 0.26, size * 0.5, 2.6),
        ],
        color,
        12,
    )
    for finger in (-1, 0, 1):
        y = finger * size * 0.38
        if fist:
            points = [(0, y, size * 0.8, size * 0.21), (-size * 0.36, y, size * 1.0, size * 0.22),
                      (-size * 0.58, y, size * 0.66, size * 0.2), (-size * 0.42, y, size * 0.42, size * 0.17)]
        else:
            reach = size * (1.62 if finger == 0 else 1.48)
            points = [(0, y, size * 0.75, size * 0.2), (0, y * 1.25, size * 1.2, size * 0.2),
                      (-size * 0.08, y * 1.4, reach, size * 0.16)]
        palm.join(tube(points, color, 6, 2))
    thumb = [(0, -size * 0.4, size * 0.2, size * 0.2), (-size * 0.12, -size * 0.8, size * 0.5, size * 0.2),
             (-size * 0.2, -size * 0.92, size * 0.85, size * 0.15)]
    return palm.join(tube(thumb, color, 6, 2))


def make_shoe(size, color, sole):
    """A sneaker with a sole, a toe cap, and laces."""
    s = size
    shape = Shape()
    out = lambda grow, z: [
        (V((0, 0, z)) + V((math.copysign(abs(math.cos(a)) ** 0.8, math.cos(a)) * s * 0.62 * grow,
            -s * 0.42 + math.copysign(abs(math.sin(a)) ** 0.8, math.sin(a)) * s * 1.12 * grow, 0)))
        for a in (math.tau * i / 14 for i in range(14))
    ]
    shape.join(rings([out(0.94, 0), out(1.04, s * 0.06), out(1.04, s * 0.24), out(0.97, s * 0.28)], sole))
    upper = []
    for z, wide, back, front in ((0.24, 0.58, 0.64, 1.42), (0.5, 0.57, 0.66, 1.3), (0.72, 0.5, 0.64, 0.86),
                                 (0.95, 0.42, 0.56, 0.42), (1.18, 0.4, 0.5, 0.32), (1.24, 0.34, 0.44, 0.26)):
        middle, deep = (back - front) / 2, (back + front) / 2
        upper.append((((0, middle * s, z * s)), wide * s, deep * s, 2.4))
    body = loft(upper, color, 16)
    body.painted(lambda p: sole if p.y < -s * 1.02 and p.z < s * 0.62 else None)
    shape.join(body)
    for lace in range(3):
        y, z = -s * (0.44 + lace * 0.19), s * (0.96 - lace * 0.12)
        shape.join(tube([(-s * 0.26, y + s * 0.02, z - s * 0.05, s * 0.05), (0, y - s * 0.03, z + s * 0.02, s * 0.055),
                         (s * 0.26, y + s * 0.02, z - s * 0.05, s * 0.05)], sole, 5, 1))
    return shape


def make_boot(size, color, sole):
    s = size
    shape = loft([((0, -s * 0.36, 0), s * 0.62, s * 1.08, 3), ((0, -s * 0.36, s * 0.3), s * 0.64, s * 1.1, 3)], sole, 16)
    shape.join(loft([((0, -s * 0.36, s * 0.28), s * 0.56, s * 1.0, 2.6), ((0, -s * 0.34, s * 0.62), s * 0.55, s * 0.94, 2.4),
                     ((0, 0, s * 0.95), s * 0.46, s * 0.56, 2.2), ((0, 0.02, s * 1.5), s * 0.46, s * 0.48, 2),
                     ((0, 0.02, s * 1.52), s * 0.54, s * 0.56, 2), ((0, 0.02, s * 1.74), s * 0.54, s * 0.56, 2)], color, 16))
    return shape


def make_paw(size, color, claw):
    s = size
    shape = loft([((0, -s * 0.3, 0), s * 0.56, s * 0.8, 2.4), ((0, -s * 0.3, s * 0.3), s * 0.62, s * 0.86, 2.3),
                  ((0, -s * 0.1, s * 0.7), s * 0.46, s * 0.56, 2.2), ((0, 0, s * 0.95), s * 0.3, s * 0.34, 2)], color, 14)
    for toe in (-1, 0, 1):
        x = toe * s * 0.38
        y = -s * (1.0 if toe == 0 else 0.88)
        shape.join(ball(s * 0.24, s * 0.34, s * 0.24, color, 10, 6).at(x, y, s * 0.24))
        shape.join(tube([(x, y - s * 0.24, s * 0.24, s * 0.11), (x * 1.08, y - s * 0.5, s * 0.1, s * 0.02)], claw, 6, 1))
    return shape


FEET = {"shoe": make_shoe, "boot": make_boot, "paw": make_paw}


def finish(pet, piece):
    """Turns a piece into a Blender object with vertex colors and a soft shadow
    toward its underside."""
    data = pet.pieces[piece]
    shape = data["shape"]
    mesh = bpy.data.meshes.new(f"{pet.name}_{piece}")
    mesh.from_pydata([tuple(p) for p in shape.points], [], shape.faces)
    bm = bmesh.new()
    bm.from_mesh(mesh)
    layer = bm.faces.layers.int.new("tint")
    bm.faces.ensure_lookup_table()
    for index, face in enumerate(bm.faces):
        face[layer] = index
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0008)
    bmesh.ops.dissolve_degenerate(bm, dist=0.0005, edges=bm.edges)
    bmesh.ops.triangulate(bm, faces=bm.faces)
    bm.normal_update()
    tints = [f[layer] for f in bm.faces]
    bm.to_mesh(mesh)
    bm.free()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.set_sharp_from_angle(angle=math.radians(42))
    colors = mesh.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
    normals = mesh.corner_normals
    for poly in mesh.polygons:
        tint = shape.colors[tints[poly.index]]
        for loop in poly.loop_indices:
            up = normals[loop].vector.z
            value = shade(tint, 0.07 * up) if up > 0 else shade(tint, 0.2 * up)
            colors.data[loop].color_srgb = (*(max(0, min(1, c / 255)) for c in value), 1)
    thing = bpy.data.objects.new(mesh.name, mesh)
    bpy.context.scene.collection.objects.link(thing)
    return thing
