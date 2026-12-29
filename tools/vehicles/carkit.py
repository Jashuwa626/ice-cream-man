"""Car bodies, decals, and parts the vehicles are made of, on top of the pets' kit.

Blender axes: X is right, -Y is the front, Z is up. One unit is one stud, and the
middle of the chassis is at the origin.
"""

import math
import os
import sys

from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "pets"))
from kit import INK, WHITE, Piece, Shape, blob, curve, lathe, mix, oval, rgb, rot, tube  # noqa: E402,F401

TAU = math.tau
RUBBER = rgb(52, 48, 58)
WELL = rgb(38, 32, 44)
CHROME = rgb(214, 220, 230)
STEEL = rgb(128, 134, 150)
GLASS = rgb(86, 152, 196)
GLASS_LOW = rgb(172, 224, 240)
TAIL = rgb(236, 58, 66)
CHERRY = rgb(222, 44, 58)
WAFFLE = rgb(238, 176, 94)
WAFFLE_LINE = rgb(200, 128, 58)
VANILLA = rgb(255, 243, 212)
STRAWBERRY = rgb(250, 138, 168)
MINT = rgb(132, 222, 190)
CHOCOLATE = rgb(104, 62, 46)
GOLD = rgb(240, 186, 72)
SPRINKLES = [rgb(255, 214, 84), rgb(110, 206, 240), rgb(255, 120, 150), rgb(150, 226, 130), rgb(188, 142, 240)]
WHEEL = 2.2
OUTLINE = 0.07


def lerp(a, b, t):
    return a + (b - a) * t


def shine(color, share):
    """Shade as anime cels do it: a cool dark underside, a plain middle, and a light top."""
    dark = tuple(c * f for c, f in zip(color, (0.7, 0.66, 0.8)))
    if share < 0.3:
        return mix(dark, color, share / 0.3)
    return mix(color, mix(color, WHITE, 0.3), max(0, share - 0.62) / 0.38)


def split(shape, line, tilt, upper, lower):
    """Cuts a shape along a height, leaning by tilt along Y, so two paints meet in a
    clean edge."""
    def over(v):
        return v.z - line - v.y * tilt

    low, high = min(v.z for v in shape.verts), max(v.z for v in shape.verts)
    verts, colors, faces, known = [], [], [], {}

    def add(v, is_upper):
        key = (*(round(c, 5) for c in v), is_upper)
        if key not in known:
            known[key] = len(verts)
            verts.append(v)
            colors.append(shine(upper if is_upper else lower, (v.z - low) / (high - low)))
        return known[key]

    for face in shape.faces:
        points = [shape.verts[i] for i in face]
        for is_upper in (True, False):
            way = 1 if is_upper else -1
            kept = []
            for i, a in enumerate(points):
                b = points[(i + 1) % len(points)]
                sa, sb = over(a) * way, over(b) * way
                if sa >= 0:
                    kept.append(add(a, is_upper))
                if sa * sb < 0:
                    kept.append(add(a.lerp(b, sa / (sa - sb)), is_upper))
            kept = [k for i, k in enumerate(kept) if k != kept[i - 1]]
            if len(kept) > 2:
                faces.append(tuple(kept))
    shape.verts, shape.colors, shape.faces = verts, colors, faces
    return shape


def spline(rows, spot):
    i = min(int(spot), len(rows) - 2)
    t = spot - i
    p0, p1, p2, p3 = rows[max(i - 1, 0)], rows[i], rows[i + 1], rows[min(i + 2, len(rows) - 1)]
    return [
        0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3)
        for a, b, c, d in zip(p0, p1, p2, p3)
    ]


def loft(rows, color, power=5.0, around=28, steps=3, sharp=False, top=None):
    """A body along Y. Each row is (y, half width, bottom, top). top narrows the upper
    half, so sides lean in: 0.9 is a tenth narrower at the roof."""
    path = []
    for i in range(len(rows) - 1):
        for s in range(steps):
            if sharp:
                path.append([lerp(a, b, s / steps) for a, b in zip(rows[i], rows[i + 1])])
            else:
                path.append(spline(rows, i + s / steps))
    path.append(list(rows[-1]))
    verts, colors, faces = [], [], []
    low, high = min(r[2] for r in path), max(r[3] for r in path)
    for y, half, bottom, roof in path:
        for k in range(around):
            a = (k + 0.5) / around * TAU
            c, s = math.cos(a), math.sin(a)
            x = math.copysign(abs(c) ** (2 / power), c)
            z = math.copysign(abs(s) ** (2 / power), s)
            z = lerp(bottom, roof, (z + 1) / 2)
            if top:
                share = max(0, (z - bottom) / max(roof - bottom, 0.01))
                x *= lerp(1, top, share)
            verts.append(Vector((x * half, y, z)))
            share = (z - low) / max(high - low, 0.01)
            colors.append(color(verts[-1], share) if callable(color) else shine(color, share))
    rows_made = len(path)
    for r in range(rows_made - 1):
        for k in range(around):
            a, b = r * around + k, r * around + (k + 1) % around
            faces.append((a, a + around, b + around, b))
    for row, flip in ((0, False), (rows_made - 1, True)):
        ring = [row * around + k for k in range(around)]
        middle = sum((verts[i] for i in ring), Vector()) / around
        tip = len(verts)
        verts.append(middle)
        share = (middle.z - low) / max(high - low, 0.01)
        colors.append(color(middle, share) if callable(color) else shine(color, share))
        for k in range(around):
            a, b = ring[k], ring[(k + 1) % around]
            faces.append((tip, b, a) if flip else (tip, a, b))
    shape = outward(Shape().add(verts, colors, faces))
    return split(shape, *color.cut) if hasattr(color, "cut") else shape


def outward(shape):
    """Turns every face out, for shapes that are closed."""
    volume = 0
    for f in shape.faces:
        for i in range(1, len(f) - 1):
            a, b, c = shape.verts[f[0]], shape.verts[f[i]], shape.verts[f[i + 1]]
            volume += a.dot(b.cross(c))
    if volume < 0:
        shape.faces = [f[::-1] for f in shape.faces]
    return shape


VIEWS = {
    # Where a decal is seen from, its right, and its up.
    "front": (Vector((0, -1, 0)), Vector((1, 0, 0)), Vector((0, 0, 1))),
    "back": (Vector((0, 1, 0)), Vector((-1, 0, 0)), Vector((0, 0, 1))),
    "right": (Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1))),
    "left": (Vector((-1, 0, 0)), Vector((0, -1, 0)), Vector((0, 0, 1))),
    "top": (Vector((0, 0, 1)), Vector((1, 0, 0)), Vector((0, 1, 0))),
}


def rect(x, y, width, height, corner=0.18):
    """A box with round corners around a middle."""
    w, h = width / 2, height / 2
    r = min(corner, w, h)
    points = []
    for cx, cy, start in ((w - r, h - r, 0), (r - w, h - r, 1), (r - w, r - h, 2), (w - r, r - h, 3)):
        for k in range(4):
            a = (start + k / 3) * math.pi / 2
            points.append((x + cx + math.cos(a) * r, y + cy + math.sin(a) * r))
    return points


def shifted(points, x, y, tilt=0.0):
    c, s = math.cos(tilt), math.sin(tilt)
    return [(x + px * c - py * s, y + px * s + py * c) for px, py in points]


def star5(radius, inner=0.5):
    return [
        (math.cos(math.pi / 2 + i * TAU / 10) * radius * (1 if i % 2 == 0 else inner),
         math.sin(math.pi / 2 + i * TAU / 10) * radius * (1 if i % 2 == 0 else inner))
        for i in range(10)
    ]


def dense(points, gap):
    """More points along long edges, so a decal follows a curved body."""
    result = []
    for i, a in enumerate(points):
        b = points[(i + 1) % len(points)]
        count = max(1, math.ceil(math.hypot(b[0] - a[0], b[1] - a[1]) / gap))
        for k in range(count):
            result.append((lerp(a[0], b[0], k / count), lerp(a[1], b[1], k / count)))
    return result


def clip(points, height, tilt):
    """What is left of an outline over a leaning line."""
    def side(p):
        return p[1] - height - p[0] * math.tan(tilt)

    result = []
    for i, a in enumerate(points):
        b = points[(i + 1) % len(points)]
        sa, sb = side(a), side(b)
        if sa >= 0:
            result.append(a)
        if sa * sb < 0:
            t = sa / (sa - sb)
            result.append((lerp(a[0], b[0], t), lerp(a[1], b[1], t)))
    return result


class Skin:
    """Wraps flat drawings onto shapes, from any side."""

    def __init__(self, *shapes):
        verts, tris = [], []
        for shape in shapes:
            base = len(verts)
            verts += shape.verts
            tris += [tuple(i + base for i in f) for f in shape.faces]
        self.tree = BVHTree.FromPolygons(verts, tris)

    def at(self, view, x, y, lift):
        eye, right, up = VIEWS[view]
        start = right * x + up * y + eye * 40
        hit, normal, _, _ = self.tree.ray_cast(start, -eye)
        if hit is None:
            hit, normal, _, _ = self.tree.find_nearest(right * x + up * y + eye * 4)
        if normal.dot(eye) < 0:
            normal = -normal
        return hit + (normal * 0.6 + eye * 0.4) * lift

    def decal(self, piece, view, outline, color, lift=0.03, to=None, dome=0.0, gap=1.1, rim=0.0, rim_color=INK):
        """Fills an outline. to is its color at the bottom, and rim draws a border."""
        middle = (sum(p[0] for p in outline) / len(outline), sum(p[1] for p in outline) / len(outline))
        if rim:
            grown = []
            for i, p in enumerate(outline):
                a, b = outline[i - 1], outline[(i + 1) % len(outline)]
                nx, ny = b[1] - a[1], a[0] - b[0]
                size = math.hypot(nx, ny) or 1
                grown.append((p[0] + nx / size * rim, p[1] + ny / size * rim))
            self.decal(piece, view, grown, rim_color, lift, gap=gap)
            lift += 0.03
        edge = dense(outline, gap)
        reach = max(math.hypot(p[0] - middle[0], p[1] - middle[1]) for p in edge)
        rings = max(2, math.ceil(reach / gap))
        high, low = max(p[1] for p in edge), min(p[1] for p in edge)
        verts, colors, faces = [], [], []
        n = len(edge)
        for ring in range(rings):
            scale = 1 - ring / rings
            for px, py in edge:
                x, y = lerp(middle[0], px, scale), lerp(middle[1], py, scale)
                verts.append(self.at(view, x, y, lift + dome * (1 - scale * scale)))
                share = (high - y) / max(high - low, 0.01)
                colors.append(mix(color, to, share) if to else color)
        verts.append(self.at(view, *middle, lift + dome))
        colors.append(mix(color, to, (high - middle[1]) / max(high - low, 0.01)) if to else color)
        for ring in range(rings - 1):
            for i in range(n):
                a, b = ring * n + i, ring * n + (i + 1) % n
                faces.append((a, b, b + n, a + n))
        for i in range(n):
            faces.append(((rings - 1) * n + i, (rings - 1) * n + (i + 1) % n, len(verts) - 1))
        eye = VIEWS[view][0]
        first = faces[0]
        normal = (verts[first[1]] - verts[first[0]]).cross(verts[first[2]] - verts[first[0]])
        if normal.dot(eye) < 0:
            faces = [f[::-1] for f in faces]
        piece.put(Shape().add(verts, colors, faces), outline=0)

    def line(self, piece, view, points, width=0.08, color=INK, lift=0.02, smooth=True, closed=False):
        """A pen stroke through points, thinner at its ends."""
        if smooth and not closed:
            points = [(p.x, p.y) for p in curve([(p[0], p[1], 0) for p in points], 4)]
        else:
            points = dense(points, 0.8) if closed else points
        path = [self.at(view, x, y, lift) for x, y in points]
        size = width / 2 if closed else (lambda t: width / 2 * (0.5 + 0.5 * math.sin(t * math.pi) ** 0.5))
        shape = tube(path, size, color, 4, closed=closed)
        shape.colors = [color] * len(shape.verts)
        piece.put(shape, outline=0)

    def window(self, piece, view, outline, glare=2):
        """Dark glass that lightens downward, with slanted glints as in a cartoon."""
        self.decal(piece, view, outline, GLASS, 0.05, to=GLASS_LOW, rim=0.13, gap=0.6)
        xs, ys = [p[0] for p in outline], [p[1] for p in outline]
        width, height = max(xs) - min(xs), max(ys) - min(ys)
        middle = ((max(xs) + min(xs)) / 2, (max(ys) + min(ys)) / 2)
        for k in range(glare):
            wide = min(width * 0.12, 0.5) * (1 if k == 0 else 0.45)
            x = middle[0] - width * 0.16 + k * min(width * 0.17, 0.75)
            tall = height * 0.32
            lean = tall * 0.45
            self.decal(piece, view, [
                (x - wide / 2 - lean, middle[1] - tall), (x + wide / 2 - lean, middle[1] - tall),
                (x + wide / 2 + lean, middle[1] + tall), (x - wide / 2 + lean, middle[1] + tall),
            ], mix(GLASS_LOW, WHITE, 0.75), 0.11, gap=0.6)


class Car:
    """A vehicle in the pieces the game moves on their own."""

    def __init__(self, name, width, height, length):
        self.name, self.w, self.h, self.l = name, width, height, length
        self.pieces = {}
        self.body = self.piece("Body")
        self.axles = [(width / 2 - 0.3, y * (length / 2 - 2.6)) for y in (-1, 1)]

    def piece(self, name):
        if name not in self.pieces:
            self.pieces[name] = Piece(name)
        return self.pieces[name]

    def axle_height(self, rest):
        return -self.h / 2 - rest + WHEEL

    # Shared details -------------------------------------------------------

    def arches(self, skin, half, color, z, flare=0.42, radius=2.62):
        """Dark wheel wells under a flare."""
        for side, view in ((1, "right"), (-1, "left")):
            for _, y in self.axles:
                along = y * side
                points = [(along + math.cos(a) * radius, z + math.sin(a) * radius)
                          for a in [i / 14 * math.pi for i in range(15)]]
                bottom = -self.h / 2 + 0.05
                skin.decal(self.body, view, [(along + radius, min(bottom, z)), *points, (along - radius, min(bottom, z))], WELL, 0.03)
                arc = []
                for i in range(13):
                    a = math.radians(-8 + 196 * i / 12)
                    arc.append((side * (half + 0.1), y + math.cos(a) * (radius + 0.08), z + math.sin(a) * (radius + 0.08)))
                self.body.put(tube(arc, lambda t: flare * (0.62 + 0.38 * math.sin(t * math.pi)), color, 7), OUTLINE)

    def bumper(self, y, half, z, color=CHROME, thick=0.42, bend=0.7):
        way = -1 if y < 0 else 1
        points = [(-half, y - way * bend, z), (-half * 0.86, y - way * 0.12, z), (0, y + way * 0.12, z),
                  (half * 0.86, y - way * 0.12, z), (half, y - way * bend, z)]
        self.body.put(tube(curve(points, 3), thick, color, 8), OUTLINE)

    def tail_lights(self, skin, x, z, width=0.9, height=1.2):
        for side in (-1, 1):
            skin.decal(self.body, "back", rect(side * x, z, width, height, 0.3), TAIL, 0.03, to=mix(TAIL, WHITE, 0.35), dome=0.1, rim=0.1)
            skin.decal(self.body, "back", rect(side * x - 0.12, z + height * 0.22, width * 0.4, height * 0.2, 0.1), WHITE, 0.17)

    def door(self, skin, y, z, width, height, handle=CHROME):
        for side, view in ((1, "right"), (-1, "left")):
            skin.line(self.body, view, rect(y * side, z, width, height, 0.4), 0.075, closed=True)
            spot = skin.at(view, y * side + side * width * 0.32, z + height * 0.16, 0.08)
            self.body.put(blob((0.24, 0.75, 0.24), spot, handle, 3, detail=4), 0.045)

    def mirrors(self, x, y, z, color):
        for side in (-1, 1):
            self.body.put(tube([(side * (x - 0.4), y + 0.1, z - 0.2), (side * (x + 0.35), y, z)], 0.1, STEEL, 6), 0.04)
            self.body.put(blob((0.42, 0.42, 0.95), (side * (x + 0.45), y, z + 0.1), color, 3.2, detail=5), 0.055)

    def pipes(self, x, y, z, radius=0.32):
        for side in (-1, 1):
            self.body.put(lathe([(radius, 0), (radius * 1.12, 0.6), (radius * 1.12, 0.72), (radius * 0.75, 0.72), (radius * 0.7, 0.35)],
                                lambda s, a: mix(STEEL, WHITE, 0.5 + 0.4 * math.sin(a * 2)), (side * x, y, z), 12, rot(x=-90)), 0.05)

    # Faces ----------------------------------------------------------------

    def lens(self, x, y, z, width, height, front, back, color):
        """A headlight glass: a disc along Y whose face bulges forward."""
        rows = [(y + back, width / 2, z - height / 2, z + height / 2)]
        for scale, reach in ((1.0, 0.35), (0.9, 0.72), (0.62, 0.95), (0.25, 1.0)):
            rows.append((y - front * reach, width / 2 * scale, z - height / 2 * scale, z + height / 2 * scale))
        shape = loft(rows, color, 2.6, 20, 1, sharp=True)
        for v in shape.verts:
            v.x += x
        return shape

    def eyes(self, skin, x, z, width, height, iris, lid, droop=0.2, tilt=0.0, frame=INK, lashes=False, look=0.0, pupil=0.62):
        """Headlights that look back. droop is the share under the lid, and tilt leans
        it: over 0 is cross, under 0 is sad."""
        for side, tag in ((-1, "R"), (1, "L")):
            # Roblox mirrors X, and calls the side of +X one.
            opened, shut = self.piece("EyeOpen" + tag), self.piece("EyeShut" + tag)
            cx = side * x
            y = min(skin.at("front", cx + dx * width * 0.42, z + dz * height * 0.42, 0).y for dx in (-1, 0, 1) for dz in (-1, 0, 1))
            self.body.put(self.lens(cx, y, z, width * 1.26, height * 1.26, 0.16, 1.5, lambda v, s: shine(frame, 0.2 + 0.6 * s)), OUTLINE)
            glass = self.lens(cx, y, z, width, height, 0.42, 0.3, lambda v, s: mix(WHITE, rgb(206, 216, 238), s * s))
            opened.put(glass, 0.05)
            eye = Skin(glass)
            gx = cx - side * width * (0.08 + look)
            gz = z - height * 0.05
            size = min(width, height) * pupil
            eye.decal(opened, "front", shifted(oval(size * 1.16, size * 1.26, 18), gx, gz), INK, 0.03)
            eye.decal(opened, "front", shifted(oval(size, size * 1.1, 18), gx, gz), mix(iris, INK, 0.5), 0.05, to=mix(iris, WHITE, 0.35))
            eye.decal(opened, "front", shifted(oval(size * 0.46, size * 0.54, 14), gx, gz), INK, 0.07)
            eye.decal(opened, "front", shifted(oval(size * 0.44, size * 0.38, 12), gx - size * 0.22, gz + size * 0.3), WHITE, 0.09)
            eye.decal(opened, "front", shifted(oval(size * 0.2, size * 0.18, 8), gx + size * 0.26, gz - size * 0.28), WHITE, 0.09)
            if droop:
                edge = clip(oval(width * 1.03, height * 1.03, 30, 2.6), height * (0.5 - droop), side * tilt)
                if len(edge) > 3:
                    eye.decal(opened, "front", shifted(edge, cx, z), lid, 0.07, to=mix(lid, INK, 0.15), gap=0.3)
                    reach = width * 0.47
                    line = height * (0.5 - droop)
                    eye.line(opened, "front", [(cx + reach * t, z + line + reach * t * side * math.tan(tilt)) for t in (-1, 0, 1)], 0.13, lift=0.08, smooth=True)
            closed = self.lens(cx, y, z, width * 1.01, height * 1.01, 0.44, 0.3, lambda v, s: shine(lid, 0.2 + 0.5 * s))
            shut.put(closed, 0.05)
            Skin(closed).line(shut, "front", [(cx - width * 0.4, z - height * 0.04), (cx, z - height * 0.24), (cx + width * 0.4, z - height * 0.04)], 0.17, lift=0.05)
            if lashes:
                for piece, up in ((opened, 1), (shut, -1)):
                    for k in range(3):
                        a = math.radians(30 + k * 24) * up
                        root = Vector((cx + side * math.cos(a) * width * 0.5, y - 0.2, z + math.sin(a) * height * 0.5))
                        tip = Vector((cx + side * math.cos(a * 0.8) * width * 0.95, y - 0.55, z + math.sin(a * 0.8) * height * 0.95))
                        piece.put(tube(curve([root, (root + tip) / 2 + Vector((side * 0.08, 0, -0.06 * up)), tip], 3), lambda t: 0.12 * (1 - t) + 0.025, INK, 6), 0)

    def snore(self, skin, z, size):
        piece = self.piece("MouthAsleep")
        skin.decal(piece, "front", shifted(oval(size * 1.2, size * 1.24, 18), 0, z), INK, 0.06)
        skin.decal(piece, "front", shifted(oval(size, size * 1.04, 18), 0, z), rgb(140, 34, 54), 0.1)
        skin.decal(piece, "front", shifted(oval(size * 0.6, size * 0.4, 12), 0, z - size * 0.26), rgb(255, 128, 140), 0.14)

    def grin(self, skin, z, width, height, cock=0.0):
        """A wide open laugh. cock lifts one corner for a smirk."""
        piece = self.piece("MouthAwake")

        def outline(shrink, low, high):
            top, bottom = [], []
            for i in range(17):
                t = i / 16 * 2 - 1
                x = t * width / 2 * shrink
                crown = height * (0.36 + 0.16 * t * t) + cock * t
                foot = crown - height * 1.05 * (1 - t * t) ** 0.62
                top.append((x, z + lerp(foot, crown, high)))
                bottom.append((x, z + lerp(foot, crown, low)))
            return bottom[1:-1] + top[::-1]

        skin.decal(piece, "front", outline(1, 0, 1), rgb(122, 26, 50), 0.05, to=rgb(168, 40, 66), rim=0.13, gap=0.4)
        skin.decal(piece, "front", shifted(oval(width * 0.44, height * 0.42, 16), 0, z - height * 0.42), rgb(255, 124, 140), 0.1, gap=0.4)
        skin.decal(piece, "front", outline(0.95, 0.66, 0.97), WHITE, 0.12, gap=0.4)

    def grit(self, skin, z, width, height, bend=0.0, teeth=6, cock=0.0):
        """Clenched teeth. bend over 0 smiles and under 0 scowls."""
        piece = self.piece("MouthAwake")

        def level(t):
            return z + bend * (t * t - 0.4) + cock * t

        top, bottom = [], []
        for i in range(17):
            t = i / 16 * 2 - 1
            pinch = (1 - abs(t) ** 4) ** 0.5
            top.append((t * width / 2, level(t) + height / 2 * pinch))
            bottom.append((t * width / 2, level(t) - height / 2 * pinch))
        skin.decal(piece, "front", bottom[1:-1] + top[::-1], WHITE, 0.05, to=rgb(214, 220, 236), rim=0.12, gap=0.4)
        for i in range(1, teeth):
            t = i / teeth * 2 - 1
            pinch = (1 - abs(t) ** 4) ** 0.5
            skin.line(piece, "front", [(t * width / 2, level(t) - height * 0.47 * pinch), (t * width / 2, level(t) + height * 0.47 * pinch)], 0.07, lift=0.1, smooth=False)
        skin.line(piece, "front", [(t * width * 0.48, level(t)) for t in (-1, -0.6, -0.2, 0.2, 0.6, 1)], 0.07, lift=0.1, smooth=False)

    def lips(self, skin, z, width, color):
        piece = self.piece("MouthAwake")
        top = [(-0.5, 0), (-0.3, 0.17), (-0.12, 0.26), (0, 0.17), (0.12, 0.26), (0.3, 0.17), (0.5, 0), (0.2, -0.02), (0, -0.04), (-0.2, -0.02)]
        low = [(-0.46, -0.03), (-0.2, -0.06), (0, -0.09), (0.2, -0.06), (0.46, -0.03), (0.28, -0.25), (0, -0.33), (-0.28, -0.25)]
        for shape in (top, low):
            points = [(x * width, z + y * width) for x, y in shape][::-1]
            skin.decal(piece, "front", points, mix(color, WHITE, 0.12), 0.08, to=mix(color, INK, 0.12), dome=0.12, rim=0.06, gap=0.3)
        skin.decal(piece, "front", shifted(oval(width * 0.22, width * 0.07, 10), -width * 0.12, z - width * 0.16), WHITE, 0.25)


# Ice cream ------------------------------------------------------------------


def swirl(piece, center, radius, height, color, turns=3.2, move=None):
    """Soft serve, coiled up to a curl."""
    points = []
    count = int(turns * 11)
    for i in range(count + 1):
        t = i / count
        a = t * turns * TAU
        r = radius * 0.62 * (1 - t) ** 0.8
        points.append((center[0] + math.cos(a) * r, center[1] + math.sin(a) * r, center[2] + height * (0.12 + 0.88 * t)))
    shape = tube(points, lambda t: radius * (0.46 * (1 - t) ** 0.7 + 0.05), color, 8)
    low, high = min(v.z for v in shape.verts), max(v.z for v in shape.verts)
    shape.colors = [shine(color, 0.15 + 0.8 * (v.z - low) / (high - low)) for v in shape.verts]
    if move:
        shape.verts = [move @ v for v in shape.verts]
    piece.put(shape, OUTLINE)
    core = blob((radius * 1.3, radius * 1.3, height * 0.9), (center[0], center[1], center[2] + height * 0.36), color, detail=7)
    if move:
        core.verts = [move @ v for v in core.verts]
    piece.put(core, 0)


def scoop(piece, center, width, color, tall=0.84, move=None):
    """A ball with the ruffled skirt a scooper leaves."""
    x, y, z = center
    ball = blob((width, width, width * tall), (x, y, z + width * 0.1), color, 2.15, detail=9)
    skirt = lathe([(width * 0.3, -width * 0.22), (width * 0.56, -width * 0.2), (width * 0.6, -width * 0.1), (width * 0.5, 0.0), (width * 0.2, width * 0.05)],
                  color, (x, y, z), 27, ripple=0.06, ripples=9)
    for shape in (ball, skirt):
        if move:
            shape.verts = [move @ v for v in shape.verts]
        piece.put(shape, 0.06)


def cherry(piece, center, size=1.0):
    x, y, z = center
    piece.put(blob((size, size, size * 0.94), (x, y, z), CHERRY, detail=7), 0.055)
    piece.put(tube(curve([(x, y, z + size * 0.4), (x + size * 0.12, y, z + size * 0.8), (x + size * 0.5, y, z + size * 1.15)], 5), 0.06 * size ** 0.5, rgb(96, 130, 60), 6), 0.035)
    piece.put(blob((size * 0.3, 0.05, size * 0.2), (x - size * 0.22, y - size * 0.4, z + size * 0.22), WHITE, detail=4, turn=rot(y=30)), 0)


def waffle_cone(piece, center, radius, height, down=True, move=None):
    """A cone with a grid pressed in, its open end at the center."""
    way = -1 if down else 1
    rows = 8

    def paint(share, angle):
        level = share * 7
        a, b = (angle / TAU * 12 + level) % 1, (angle / TAU * 12 - level) % 1
        return WAFFLE_LINE if min(a, b) < 0.2 else mix(WAFFLE, WHITE, 0.12 * (1 if angle > math.pi else 0))

    profile = [(radius * (0.1 + 0.9 * i / rows), -height + height * i / rows) for i in range(rows + 1)]
    shape = lathe(profile, paint, (0, 0, 0), 36)
    turn = Matrix.Translation(Vector(center)) @ (Matrix.Identity(4) if way < 0 else rot(x=180))
    if move:
        turn = move @ turn
    shape.verts = [turn @ v for v in shape.verts]
    piece.put(outward(shape), OUTLINE)
    rim = lathe([(radius * 0.96, -0.5), (radius * 1.14, -0.42), (radius * 1.16, 0.02), (radius * 0.9, 0.06)], WAFFLE, (0, 0, 0), 32)
    rim.verts = [turn @ v for v in rim.verts]
    piece.put(outward(rim), 0.06)


def sprinkle(piece, skin, spots, size=0.42):
    """Little candy rods on a surface, seen from above."""
    for i, (x, y) in enumerate(spots):
        at = skin.at("top", x, y, 0.05)
        color = SPRINKLES[i % len(SPRINKLES)]
        piece.put(blob((size, size * 0.36, size * 0.36), at, color, 2.4, detail=4, turn=rot(z=i * 67, y=(i % 3 - 1) * 24)), 0.03)


def drips(piece, path, color, longest=1.1, thick=0.3, seed=1):
    """Sauce that runs over an edge: a bead along a closed path, and drops hanging off
    it."""
    piece.put(tube(path, thick, color, 6, closed=True), 0.05)
    step = 0
    for i, p in enumerate(path):
        step += 1
        size = ((i * 7 + seed * 3) % 5) / 4
        if step < 2 + (i * seed) % 2:
            continue
        step = 0
        long = longest * (0.35 + 0.65 * size)
        p = Vector(p)
        piece.put(tube([p, p - Vector((0, 0, long * 0.6)), p - Vector((0, 0, long))], lambda t: thick * (0.75 + 0.35 * t), color, 6), 0.05)


def ring_path(half_x, half_y, z, count=34, power=5.0, y=0.0):
    return [(math.copysign(abs(math.cos(a)) ** (2 / power), math.cos(a)) * half_x,
             y + math.copysign(abs(math.sin(a)) ** (2 / power), math.sin(a)) * half_y, z)
            for a in [i / count * TAU for i in range(count)]]


def wheel(name, trim, spokes=5):
    """A fat tire with a star of spokes. Its axle runs along X, and +X is outside."""
    piece = Piece("Wheel")
    lie = rot(y=90)
    tire = lathe([(1.35, -1.0), (1.95, -1.08), (2.2, -0.62), (2.2, 0.62), (1.95, 1.08), (1.35, 1.0)],
                 lambda s, a: mix(RUBBER, WHITE, 0.1) if 0.2 < s < 0.8 and int(a / TAU * 24) % 2 else RUBBER, (0, 0, 0), 24, lie)
    piece.put(outward(tire), 0.05)
    for way in (1,):
        turn = Matrix.Identity(4)
        def place(shape, ink=0.04):
            shape.verts = [turn @ v for v in shape.verts]
            piece.put(shape, ink)
        place(outward(lathe([(1.0, 0.86), (1.5, 0.9), (1.56, 1.12), (1.34, 1.16), (1.28, 0.96)], CHROME, (0, 0, 0), 20, lie)))
        place(outward(lathe([(0.05, 0.7), (1.34, 0.72), (1.34, 0.86), (0.05, 0.88)], WELL, (0, 0, 0), 16, lie)), 0)
        for k in range(spokes):
            spin = rot(x=k * 360 / spokes)
            arm = blob((0.3, 0.46, 1.2), (1.02, 0, 0.72), trim, 3.4, detail=4)
            arm.verts = [spin @ v for v in arm.verts]
            place(arm)
        place(blob((0.5, 0.82, 0.82), (1.05, 0, 0), CHROME, 2.4, detail=5))
        place(blob((0.3, 0.42, 0.42), (1.28, 0, 0), trim, 2.2, detail=5), 0.03)
    return piece
