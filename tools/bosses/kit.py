"""The sculpting tools the bosses are made with.

Blender axes: -Y is the front, Z is up, and -X is the boss's own right. One unit is
one stud. Angles on a surface run from 0 at the front toward +X.
"""

import math

from mathutils import Matrix, Vector, noise
from mathutils.bvhtree import BVHTree

TAU = math.tau
CREASE = math.cos(math.radians(36))


def rgb(red, green, blue):
    return (red / 255, green / 255, blue / 255)


def mix(a, b, share):
    share = max(0, min(1, share))
    return tuple(x + (y - x) * share for x, y in zip(a, b))


def ease(share):
    share = max(0, min(1, share))
    return share * share * (3 - 2 * share)


def wrap(angle):
    return (angle + math.pi) % TAU - math.pi


def rot(x=0, y=0, z=0):
    return (
        Matrix.Rotation(math.radians(z), 4, "Z")
        @ Matrix.Rotation(math.radians(y), 4, "Y")
        @ Matrix.Rotation(math.radians(x), 4, "X")
    )


def at(x=0, y=0, z=0):
    return Matrix.Translation((x, y, z))


def spline(rows, share):
    """A smooth way through rows of numbers, at a share from 0 to 1."""
    spot = max(0, min(1, share)) * (len(rows) - 1)
    i = min(int(spot), len(rows) - 2)
    t = spot - i
    p0, p1, p2, p3 = rows[max(i - 1, 0)], rows[i], rows[i + 1], rows[min(i + 2, len(rows) - 1)]
    return [
        0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t**3)
        for a, b, c, d in zip(p0, p1, p2, p3)
    ]


def bump(angle, z, wide, tall, height, power=2.6, edge=0.5, both=True, tilt=0.0):
    """A raised plane with a sloped rim, like a chiseled muscle. A low edge makes the
    plane wide and its rim narrow."""

    def lift(a, h):
        total = 0
        for side in (1, -1) if both and angle else (1,):
            da = wrap(a - angle * side) / wide
            dz = (h - z - tilt * wrap(a - angle * side) * side) / tall
            inside = 1 - abs(da) ** power - abs(dz) ** power
            if inside > 0:
                total += height * ease(inside / (0.3 + edge * 0.8))
        return total

    return lift


class Surface:
    """A body made of cross sections (z, x, y, width, depth, power), lowest first.
    A power of 2 is an oval, and more is boxier."""

    def __init__(self, rows, bumps=(), grain=0.0):
        self.rows, self.bumps, self.grain = rows, list(bumps), grain
        self.low, self.high = rows[0][0], rows[-1][0]

    def row(self, z):
        rows = self.rows
        for i in range(len(rows) - 1):
            if z <= rows[i + 1][0] or i == len(rows) - 2:
                low, high = rows[i][0], rows[i + 1][0]
                share = max(0, min(1, (z - low) / (high - low)))
                return spline(rows, (i + share) / (len(rows) - 1))
        return rows[-1]

    def at(self, a, z, lift=0.0):
        _, x, y, wide, deep, power = self.row(z)
        s, c = math.sin(a), math.cos(a)
        wide, deep = max(wide, 0.02), max(deep, 0.02)
        r = (abs(s / wide * 2) ** power + abs(c / deep * 2) ** power) ** (-1 / power)
        r += sum(b(a, z) for b in self.bumps) + lift
        point = Vector((x + s * r, y - c * r, z))
        if self.grain:
            r = self.grain * noise.noise(Vector((point.x * 0.5, point.y * 0.5, z * 1.3)))
            point += Vector((s, -c, 0)) * r
        return point

    def normal(self, a, z):
        along = self.at(a + 0.03, z) - self.at(a - 0.03, z)
        up = self.at(a, min(z + 0.2, self.high)) - self.at(a, max(z - 0.2, self.low))
        return along.cross(up).normalized()


class Piece:
    """One mesh: triangles with a color at each corner."""

    def __init__(self, name):
        self.name, self.verts, self.colors, self.faces = name, [], [], []

    def add(self, verts, faces, color, move=None):
        base = len(self.verts)
        verts = [Vector(v) for v in verts]
        self.colors += [color(v) if callable(color) else color for v in verts]
        self.verts += [move @ v for v in verts] if move else verts
        self.faces += [tuple(i + base for i in f) for f in faces]
        return self

    def grid(self, points, color, closed=False, flip=False, move=None):
        """points[row][column], seen from outside with rows going up and columns
        going toward +X at the front."""
        rows, columns = len(points), len(points[0])
        faces = []
        for r in range(rows - 1):
            for c in range(columns if closed else columns - 1):
                d = (c + 1) % columns
                face = (r * columns + c, r * columns + d, (r + 1) * columns + d, (r + 1) * columns + c)
                faces.append(face[::-1] if flip else face)
        return self.add([p for row in points for p in row], faces, color, move)

    def skin(self, surface, color, low=None, high=None, around=64, rows=48, move=None, caps=True):
        low = surface.low if low is None else low
        high = surface.high if high is None else high
        points = []
        for r in range(rows + 1):
            z = low + (high - low) * r / rows
            points.append([surface.at(c / around * TAU, z) for c in range(around)])
        self.grid(points, color, True, move=move)
        if caps:
            for ring, order in ((points[0], -1), (points[-1], 1)):
                middle = sum(ring, Vector()) / around
                faces = [(around, c, (c + 1) % around)[::order] for c in range(around)]
                self.add(ring + [middle], faces, color, move)
        return self

    def shell(self, surface, low, high, color, start=-math.pi, stop=math.pi, thick=1.0, around=48, rows=10, move=None, lip=0.45):
        """Cloth or sauce over a surface. low and high may depend on the angle."""
        lows = low if callable(low) else lambda _: low
        highs = high if callable(high) else lambda _: high
        closed = stop - start > TAU - 0.01
        columns = around if closed else around + 1
        points, under = [], []
        for r in range(rows + 1):
            row, back = [], []
            for c in range(columns):
                a = start + (stop - start) * c / around
                z = lows(a) + (highs(a) - lows(a)) * r / rows
                rim = r in (0, rows) or (not closed and c in (0, columns - 1))
                row.append(surface.at(a, z, thick * (lip if rim else 1)))
                back.append(surface.at(a, z, -0.25))
            points.append(row)
            under.append(back)
        self.grid(points, color, closed, move=move)
        self.grid([under[0], points[0]], color, closed, move=move)
        self.grid([points[-1], under[-1]], color, closed, move=move)
        if not closed:
            self.grid([[u[0], p[0]] for u, p in zip(under, points)], color, move=move)
            self.grid([[p[-1], u[-1]] for u, p in zip(under, points)], color, move=move)
        return self

    def ribbon(self, surface, path, wide, thick, color, move=None, closed=False, steps=6):
        """A raised band along (angle, z) points: a strap, a seam, or a trim."""
        spots = []
        count = (len(path) - 1) * steps
        for i in range(count + 1):
            spots.append(spline(path, i / count) if len(path) > 2 else [
                x + (y - x) * i / count for x, y in zip(path[0], path[1])
            ])
        rows = []
        for i, (a, z) in enumerate(spots):
            here = surface.at(a, z)
            ahead = spots[min(i + 1, count)]
            behind = spots[max(i - 1, 0)]
            along = (surface.at(*ahead) - surface.at(*behind)).normalized()
            normal = surface.normal(a, z)
            side = normal.cross(along).normalized()
            w = wide(i / count) if callable(wide) else wide
            rows.append(
                [
                    here - side * w / 2 - normal * 0.3,
                    here - side * w / 2 + normal * thick * 0.6,
                    here - side * w * 0.34 + normal * thick,
                    here + side * w * 0.34 + normal * thick,
                    here + side * w / 2 + normal * thick * 0.6,
                    here + side * w / 2 - normal * 0.3,
                ]
            )
        self.grid([[r[k] for r in rows] for k in range(6)], color, move=move)
        if not closed:
            for row, order in ((rows[0], 1), (rows[-1], -1)):
                self.add(row, [tuple(range(6))[::order]], color, move)
        return self

    def decal(self, surface, a, z, outline, color, lift=0.2, dome=0.0, turn=0.0, move=None):
        """Fills an outline of (across, up) studs on a surface, facing out."""
        rings = (1.0, 0.92, 0.6, 0.25)
        spin, points = math.radians(turn), []
        for k, scale in enumerate(rings):
            ring = []
            for u, v in outline:
                u, v = u * scale, v * scale
                x, y = u * math.cos(spin) - v * math.sin(spin), u * math.sin(spin) + v * math.cos(spin)
                spot = surface.at(a, z)
                radius = max(math.hypot(spot.x - surface.row(z)[1], spot.y - surface.row(z)[2]), 1)
                height = -0.3 if k == 0 else lift + dome * (1 - scale * scale)
                ring.append(surface.at(a + x / radius, z + y, height))
            points.append(ring)
        self.grid(points, color, True, move=move)
        n = len(outline)
        middle = sum(points[-1], Vector()) / n
        self.add(points[-1] + [middle], [(n, i, (i + 1) % n) for i in range(n)], color, move)
        return self

    def limb(self, points, radius, color, sides=10, power=2.0, flat=1.0, steps=5, twist=0.0, lobes=0, depth=0.0, front=(0, -1, 0), move=None):
        """A tube through points. lobes and twist pipe it like cream, and a power
        over 2 squares it off. radius may depend on the share along it."""
        count = (len(points) - 1) * steps
        path = [Vector(spline(points, i / count)) for i in range(count + 1)] if len(points) > 2 else [
            Vector(points[0]).lerp(Vector(points[1]), i / count) for i in range(count + 1)
        ]
        ahead = Vector(front)
        rows = []
        for i, p in enumerate(path):
            along = (path[min(i + 1, count)] - path[max(i - 1, 0)]).normalized()
            side = ahead.cross(along)
            if side.length < 0.01:
                side = Vector((1, 0, 0)).cross(along)
            side.normalize()
            ahead = along.cross(side).normalized()
            t = i / count
            r = radius(t) if callable(radius) else radius
            row = []
            for s in range(sides):
                angle = s / sides * TAU
                k = (abs(math.sin(angle)) ** power + abs(math.cos(angle)) ** power) ** (-1 / power)
                if lobes:
                    k *= 1 - depth * abs(math.sin(angle * lobes / 2 + twist * t * TAU))
                row.append(p + (side * math.sin(angle) * flat + ahead * math.cos(angle)) * r * k)
            rows.append(row)
        # Seen from outside, sides run the way grid wants when the tube goes up.
        outward = (rows[1][0] - rows[0][0]).dot(path[1] - path[0]) if count else 1
        base = len(self.faces)
        self.grid(rows, color, True, move=move)
        a, b, c, _ = self.faces[base]
        first = (self.verts[b] - self.verts[a]).cross(self.verts[c] - self.verts[a])
        middle = move @ path[0] if move else path[0]
        flip = first.dot(self.verts[a] - middle) < 0
        if flip:
            self.faces[base:] = [f[::-1] for f in self.faces[base:]]
        for row, order in ((rows[0], -1), (rows[-1], 1)):
            faces = [(sides, c, (c + 1) % sides)[:: order * (-1 if flip else 1)] for c in range(sides)]
            self.add(row + [sum(row, Vector()) / sides], faces, color, move)
        return self

    def spike(self, points, radius, color, flat=0.55, sides=6, front=(0, -1, 0), move=None, steps=4, fat=0.25):
        """A blade of hair, a horn, or a claw: faceted, and sharp at the end."""

        def size(t):
            grown = 0.62 + 0.38 * ease(t / fat) if t < fat else 1
            return max(radius * grown * (1 - ((t - fat) / (1 - fat)) ** 1.35 if t > fat else grown), 0.03)

        return self.limb(points, size, color, sides, 2, flat, steps, front=front, move=move)

    def plate(self, outline, thick, color, move=None, rim=0.3, bend=0.0):
        """A cut board of (x, z) points, counterclockwise from the front, with
        beveled edges. bend curls its sides back."""
        n = len(outline)
        cx, cz = sum(p[0] for p in outline) / n, sum(p[1] for p in outline) / n

        def inset(amount):
            points = []
            for i in range(n):
                a, b, c = (Vector(outline[(i + k) % n]).to_2d() for k in (-1, 0, 1))
                one, two = (b - a).normalized(), (c - b).normalized()
                left = Vector((-one.y - two.y, one.x + two.x))
                left = left / max(left.length_squared / 2, 0.35)
                points.append(b + left * amount)
            return points

        def place(p, y):
            return Vector((p.x, y + bend * (p.x - cx) ** 2, p.y))

        inner, outer = inset(rim), inset(0)
        rings = [
            [place(p, -thick / 2) for p in inner],
            [place(p, -thick / 2 + rim) for p in outer],
            [place(p, thick / 2 - rim) for p in outer],
            [place(p, thick / 2) for p in inner],
        ]
        # The front ring is the top of the wall, seen from outside.
        self.grid(rings[::-1], color, True, move=move, flip=True)
        from mathutils.geometry import tessellate_polygon

        tris = tessellate_polygon([[Vector((p.x, p.y, 0)) for p in inner]])
        for ring, way in ((rings[0], 1), (rings[3], -1)):
            faces = []
            for t in tris:
                a, b, c = (inner[i] for i in t)
                turn = (b - a).cross(c - a)
                faces.append(tuple(t) if turn * way > 0 else tuple(t)[::-1])
            self.add(ring, faces, color, move)
        # Whichever way the wall came out, turn it to face away from the middle.
        return self

    def box(self, size, color, move=None, rim=0.35):
        x, y, z = (s / 2 for s in size)
        return self.plate([(-x, -z), (x, -z), (x, z), (-x, z)], y * 2, color, move, min(rim, x * 0.8, y * 0.8, z * 0.8))

    def lathe(self, profile, color, move=None, sides=20):
        """Spins (radius, z) points, lowest first."""
        points = [
            [Vector((math.sin(s / sides * TAU) * r, -math.cos(s / sides * TAU) * r, z)) for s in range(sides)]
            for r, z in profile
        ]
        self.grid(points, color, True, move=move)
        for ring, order in ((points[0], -1), (points[-1], 1)):
            faces = [(sides, c, (c + 1) % sides)[::order] for c in range(sides)]
            self.add(ring + [sum(ring, Vector()) / sides], faces, color, move)
        return self

    def join(self, other, move):
        """Takes in another piece, placed by a matrix."""
        base = len(self.verts)
        self.verts += [move @ v for v in other.verts]
        self.colors += other.colors
        self.faces += [tuple(i + base for i in f) for f in other.faces]
        return self

    def lighten(self, most):
        """Takes triangles away where the shape is flat enough not to miss them."""
        import bpy

        count = sum(len(f) - 2 for f in self.faces)
        if count <= most:
            return self
        mesh = bpy.data.meshes.new("Light")
        mesh.from_pydata(self.verts, [], self.faces)
        layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for i, color in enumerate(self.colors):
            layer.data[i].color = (*color, 1)
        thing = bpy.data.objects.new("Light", mesh)
        bpy.context.collection.objects.link(thing)
        weld = thing.modifiers.new("Weld", "WELD")
        weld.merge_threshold = 0.004
        cut = thing.modifiers.new("Cut", "DECIMATE")
        cut.ratio = most / count
        done = thing.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        self.verts = [v.co.copy() for v in done.vertices]
        self.faces = [tuple(p.vertices) for p in done.polygons]
        self.colors = [tuple(c.color)[:3] for c in done.color_attributes["Color"].data]
        bpy.data.objects.remove(thing)
        return self

    def finish(self):
        """Welds seams, and gives each corner a normal that keeps hard edges hard.
        Returns verts, normals, colors, and triangles."""
        tris = []
        for face in self.faces:
            for i in range(1, len(face) - 1):
                tri = (face[0], face[i], face[i + 1])
                a, b, c = (self.verts[k] for k in tri)
                if (b - a).cross(c - a).length > 1e-7:
                    tris.append(tri)
        keys = [tuple(round(c, 3) for c in v) for v in self.verts]
        flats, around = [], {}
        for index, tri in enumerate(tris):
            a, b, c = (self.verts[k] for k in tri)
            cross = (b - a).cross(c - a)
            flats.append((cross.normalized(), cross.length))
            for k in tri:
                around.setdefault(keys[k], []).append(index)
        index, verts, normals, colors, faces = {}, [], [], [], []
        for i, tri in enumerate(tris):
            face = []
            for k in tri:
                total = Vector()
                for j in around[keys[k]]:
                    if flats[j][0].dot(flats[i][0]) > CREASE:
                        total += flats[j][0] * flats[j][1]
                normal = total.normalized()
                color = self.colors[k]
                key = (keys[k], tuple(round(c, 1) for c in normal), tuple(round(c, 2) for c in color))
                if key not in index:
                    index[key] = len(verts)
                    verts.append(self.verts[k])
                    normals.append(normal)
                    colors.append(color)
                face.append(index[key])
            if len(set(face)) == 3:
                faces.append(tuple(face))
        return verts, normals, colors, faces


def oval(wide, tall, count=20, power=2.0):
    points = []
    for i in range(count):
        c, s = math.cos(i / count * TAU), math.sin(i / count * TAU)
        points.append(
            (math.copysign(abs(c) ** (2 / power), c) * wide / 2, math.copysign(abs(s) ** (2 / power), s) * tall / 2)
        )
    return points


def drips(base, length, count, seed=0.0, sharp=3):
    """The edge of melting sauce: a z for each angle."""

    def edge(a):
        turn = (a / TAU + 0.5) * count
        nearest = math.floor(turn)
        size = 0.35 + 0.65 * ((nearest * 0.618 + seed) % 1)
        return base - length * size * math.sin((turn - nearest) * math.pi) ** sharp

    return edge
