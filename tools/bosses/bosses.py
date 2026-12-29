"""The six bosses, after the art in docs/bosses. Each one is a flavor with a body, a
stature, and a way to hold itself.

Everything on the chest and the head is placed where it stands. Arms hang straight
down from their own joint, and the game bends them.
"""

import math

from kit import TAU, Piece, Surface, at, bump, drips, ease, mix, oval, rgb, rot, spline, wrap
from mathutils import Vector

CREAM = rgb(255, 242, 216)
FUDGE = rgb(66, 36, 30)
WAFFLE = rgb(224, 160, 84)
WAFFLE_DARK = rgb(170, 104, 50)
GOLD = rgb(246, 188, 62)
CHERRY = rgb(204, 24, 50)
MAW = rgb(58, 12, 26)
TONGUE = rgb(224, 84, 104)
INK = rgb(30, 18, 28)
CLEAN = rgb(255, 255, 251)  # eyes and teeth, which build.py never shades
SIDES = ((-1, "Right"), (1, "Left"))  # the boss's own right is -X


class Boss:
    def __init__(self, name, shoulder, upper, fore, neck, jaw):
        self.name, self.pieces = name, {}
        self.shoulder, self.upper, self.fore = Vector(shoulder), upper, fore
        self.pivots = {
            "Chest": Vector((0, 0, 0)),
            "Head": Vector(neck),
            "Glow": Vector(neck),
            "Jaw": Vector(jaw),
        }
        self.leg, self.hip = 44, 8

    def stand(self, hip, leg, top, low, foot):
        """Legs that hang straight down from the hips. top, low and foot each get the
        piece, the side, and how long that bone is."""
        self.hip, self.leg = hip, leg
        self.thigh = leg * self.upper / (self.upper + self.fore)
        self.shin = leg - self.thigh
        for side, name in SIDES:
            top(self[f"{name}Thigh"], side, self.thigh)
            low(self[f"{name}Shin"], side, self.shin)
            foot(self[f"{name}Foot"], side)
        self.pivots["SkirtTop"] = Vector((0, 0, 0))
        self.pivots["SkirtLow"] = Vector((0, 0, -self.thigh))

    def __getitem__(self, name):
        if name not in self.pieces:
            self.pieces[name] = Piece(name)
        return self.pieces[name]

    def head(self, face, skin, line, gap, jaw=1.35, teeth=0.8, long=2.2):
        """Cuts a face along its mouth line, so the jaw can open. line and gap give
        the mouth's height and opening for each angle."""
        head, chin = self["Head"], self["Jaw"]
        columns = 48

        def sheet(low, high, start, stop, rows, lift=0.0):
            return [
                [
                    face.at(a, low(a) + (high(a) - low(a)) * r / rows, lift)
                    for a in (start + (stop - start) * c / columns for c in range(columns + 1))
                ]
                for r in range(rows + 1)
            ]

        def top(a):
            return line(a) + gap(a) / 2

        def under(a):
            return line(a) - gap(a) / 2

        def low(_):
            return face.low

        def high(_):
            return face.high

        front = sheet(top, high, -jaw, jaw, 40)
        head.grid(front, skin)
        head.grid([sheet(top, top, -jaw, jaw, 1, -1.8)[0], front[0]], skin)
        back = sheet(low, high, jaw, TAU - jaw, 48)
        head.grid(back, skin)
        ring = front[-1][:-1] + back[-1][:-1]
        head.add(ring + [sum(ring, Vector()) / len(ring)], [(len(ring), i, (i + 1) % len(ring)) for i in range(len(ring))], skin)
        # The dark inside, a little smaller than the face.
        head.grid(sheet(lambda a: line(a) - 5, lambda a: line(a) + 4, -jaw - 0.1, jaw + 0.1, 4, -1.7), MAW)
        front = sheet(low, under, -jaw, jaw, 16)
        chin.grid(front, skin)
        chin.grid([front[-1], sheet(under, under, -jaw, jaw, 1, -1.9)[0]], skin)
        chin.grid(sheet(low, under, -jaw, jaw, 4, -1.9), MAW, flip=True)
        chin.limb(
            [face.at(0, line(0) - 1.8, -9), face.at(0, line(0) - 1.6, -5), face.at(0, line(0) - 2.4, -2.6)],
            lambda t: 2.0 - t * 0.9, TONGUE, 10, 2.4, 1.2,
        )
        # One clean row of teeth, that stays up when the jaw drops.
        wide = jaw * teeth
        def edge(a):
            return top(a) + 0.3 - long * math.sqrt(max(0, 1 - (a / wide) ** 2))
        chin_free = sheet(edge, lambda a: top(a) + 0.4, -wide, wide, 2, -0.7)
        head.grid(chin_free, CLEAN)

    def nose(self, face, top, tip, wide, long, color, hook=0.0, piece="Head"):
        a, b = face.at(0, top, 0.1), face.at(0, tip, -0.4)
        point = Vector((0, min(a.y, b.y) - long, tip + 0.7 - hook))
        left, right = b + Vector((wide / 2, 0.8, 0)), b + Vector((-wide / 2, 0.8, 0))
        ridge = a.lerp(point, 0.5) + Vector((0, -0.25 * long + hook * -0.4, 0.3))
        rl, rr = left.lerp(a, 0.5) + Vector((0, 0.5, 0)), right.lerp(a, 0.5) + Vector((0, 0.5, 0))
        self[piece].add(
            [a, ridge, point, left, right, rl, rr],
            [(0, 1, 5), (1, 2, 3, 5), (0, 6, 1), (1, 6, 4, 2), (2, 4, 3)],
            color,
        )

    def eyes(self, face, a, z, outline, glow, pupil=(0.9, 2.6), tilt=0.0, only=None, lift=0.25, lid=None, rim=INK):
        """Glowing eyes with a dark rim. tilt lowers the inner corners."""
        for side, name in SIDES:
            if only and name != only:
                continue
            shape = [(x * side, y) for x, y in outline][:: side]
            self["Head"].decal(face, a * side, z, [(x * 1.28, y * 1.36) for x, y in shape], rim, lift, 0.1, tilt * side)
            self["Glow"].decal(face, a * side, z, shape, glow, lift + 0.25, 0.25, tilt * side)
            if pupil:
                self["Head"].decal(face, (a - 0.02) * side, z, oval(*pupil, 14), INK, lift + 0.6, 0.15, tilt * side)

    def hand(self, side, name, color, size=1.0, thin=1.0, claw=None, curl=1.0, length=1.0):
        """An open hand, half closed: a square palm and jointed fingers."""
        piece = self[f"{name}Hand"]
        move = at() @ rot(z=0)
        piece.limb(
            [(0, 0, 1.5 * size), (0, 0, -1.5 * size), (0, 0.2 * size, -5.2 * size)],
            lambda t: (2.1 + 1.5 * ease(t * 1.4)) * size * (0.75 + 0.25 * thin), color, 16, 3.4, 1.12 * thin, 5,
        )
        for finger in range(4):
            x = (finger - 1.5) * 1.95 * size * thin
            long = (0.86, 1.0, 0.96, 0.76)[finger if side < 0 else 3 - finger] * size * length
            joints = [Vector((x * 0.92, -0.5 * size, -4.4 * size))]
            for step, (reach, turn) in enumerate(((3.6, 8), (3.0, 40), (2.6, 76))):
                angle = math.radians(turn * curl)
                joints.append(joints[-1] + Vector((x * 0.05, math.sin(angle), -math.cos(angle))) * reach * long)
            thick = 1.02 * size * (0.55 + 0.45 * thin)
            for step in range(3):
                piece.limb([joints[step], joints[step + 1]], lambda t, s=step: thick * (1.06 - s * 0.1 - 0.1 * t), color, 10, 3, 1.0, 2)
            if claw:
                tip = joints[-1]
                along = (joints[-1] - joints[-2]).normalized()
                piece.spike([tip - along * 0.6 * size, tip + along * 1.6 * size, tip + along * 3.2 * size + Vector((0, 0.8, 0))], thick * 0.95, claw, 0.8, 6, steps=3)
        thumb = [Vector((-side * 2.6 * size * thin, 0.2, -1.4 * size)), Vector((-side * 4.9 * size * thin, 0.9 * size, -4.0 * size)), Vector((-side * 4.7 * size * thin, 2.0 * size, -6.8 * size * (0.6 + 0.4 * length)))]
        for step in range(2):
            piece.limb([thumb[step], thumb[step + 1]], (1.3 - step * 0.22) * size * (0.6 + 0.4 * thin), color, 10, 3, 1.0, 2)


def flat(value):
    return lambda _: value


def swirled(light, dark, bands=0.5, seed=0.0):
    """Soft ribbons of a second flavor through a color."""

    def color(v):
        wave = math.sin(v.z * bands + math.sin(v.x * 0.21 + seed) * 1.6 + math.sin(v.y * 0.17) * 1.1)
        return mix(light, dark, ease((wave - 0.35) * 1.4))

    return color


def waffle(piece, surface, low, high, start, stop, step=0.32, tall=4.0, thick=1.0, move=None, around=48):
    """A plate of waffle over a surface, with raised bars."""
    piece.shell(surface, low, high, WAFFLE, start, stop, thick, around, 8, move)
    count = max(2, round((stop - start) / step))
    for way in (-1, 1):
        for i in range(-count, count * 2):
            a0 = start + i * step
            a1 = a0 + way * step * (high - low) / tall
            path = [(a0, low), (a1, high)]
            t0, t1 = 0.0, 1.0
            for edge, sign in ((start + 0.03, 1), (stop - 0.03, -1)):
                d0, d1 = (a0 - edge) * sign, (a1 - edge) * sign
                if d0 < 0 and d1 < 0:
                    t0, t1 = 1, 0
                elif d0 < 0:
                    t0 = max(t0, d0 / (d0 - d1))
                elif d1 < 0:
                    t1 = min(t1, d0 / (d0 - d1))
            if t1 - t0 > 0.08:
                path = [(a0 + (a1 - a0) * t, low + (high - low) * t) for t in (t0, t1)]
                raised = Lifted(surface, thick * 0.9)
                piece.ribbon(raised, path, 0.55, 0.45, WAFFLE_DARK, move, steps=5)


class Lifted:
    """A surface a little further out."""

    def __init__(self, surface, lift):
        self.surface, self.lift = surface, lift
        self.low, self.high = surface.low, surface.high

    def row(self, z):
        return self.surface.row(z)

    def at(self, a, z, lift=0.0):
        return self.surface.at(a, z, lift + self.lift)

    def normal(self, a, z):
        return self.surface.normal(a, z)


def cream(piece, points, radius, color, lobes=7, twist=1.6, depth=0.34, move=None, steps=9, power=1.1):
    """A twist of piped cream that ends in a point."""
    piece.limb(points, lambda t: max(radius * (1 - t**power) * (0.8 + 0.2 * min(t * 5, 1)), 0.03), color, lobes * 6, 2, 1, steps, twist, lobes, depth, move=move)


def arm_surface(length, rows, bumps=(), grain=0.0):
    """Rows of (share down the arm, width, depth, power)."""
    return Surface([(-length * s, 0, 0, w, d, p) for s, w, d, p in rows][::-1], bumps, grain)


WHITE = rgb(255, 252, 246)
SPRINKLES = (rgb(240, 84, 128), rgb(255, 196, 64), rgb(92, 176, 232), rgb(150, 110, 220))


def puff(piece, spot, size, color, squash=0.85, sides=10, move=None):
    """A lump of whipped cream, or a tuft of fur."""
    rows = [(math.sin(k / 6 * math.pi) * size + 0.02, -math.cos(k / 6 * math.pi) * size * squash) for k in range(7)]
    piece.lathe(rows, color, (move or at()) @ at(*spot), sides)


def fluff(piece, spots, size, color, seed=0, sprinkles=SPRINKLES):
    """A collar of cream along a line of spots, with sprinkles on it."""
    for k, spot in enumerate(spots):
        grown = size * (0.86 + 0.28 * ((k * 0.618 + seed) % 1))
        puff(piece, spot, grown, color if k % 3 else mix(color, rgb(244, 214, 206), 0.3))
        if sprinkles:
            out = Vector((spot[0], spot[1], 4)).normalized()
            for j in range(2):
                way = (out + Vector((math.sin(k * 5 + j * 3), -0.6 * j, math.cos(k * 3 + j)) ) * 0.5).normalized()
                turn = at(*(Vector(spot) + way * grown * 0.93)) @ way.to_track_quat("Z", "Y").to_matrix().to_4x4()
                piece.box((0.55, 1.9, 0.6), sprinkles[(k + j * 2) % len(sprinkles)], turn @ rot(z=k * 67 + j * 40), 0.15)


def cloth(piece, surface, low, high, color, inner, start=-math.pi, stop=math.pi, thick=0.9, around=96, rows=20):
    """A shell that can be seen from the inside too."""
    piece.shell(surface, low, high, color, start, stop, thick, around, rows)
    lows = low if callable(low) else flat(low)
    highs = high if callable(high) else flat(high)
    points = []
    for r in range(rows + 1):
        points.append(
            [
                surface.at(a, lows(a) + (highs(a) - lows(a)) * r / rows, -0.2)
                for a in (start + (stop - start) * c / around for c in range(around + 1))
            ]
        )
    piece.grid(points, inner, flip=True)


def braid(piece, points, radius, colors, turns=4.0, steps=9):
    """Strands of hair wound around each other, thinner toward the end."""
    count = (len(points) - 1) * steps
    path = [Vector(spline(points, i / count)) for i in range(count + 1)]
    for k, color in enumerate(colors):
        strand = []
        for i, spot in enumerate(path):
            t = i / count
            along = (path[min(i + 1, count)] - path[max(i - 1, 0)]).normalized()
            side = along.cross(Vector((0, 1, 0.01))).normalized()
            up = side.cross(along)
            a = (t * turns + k / len(colors)) * TAU
            size = radius(t)
            strand.append(spot + (side * math.cos(a) * 1.15 + up * math.sin(a) * 0.8) * size * 0.55)
        piece.limb(strand, lambda t: radius(t) * 0.66, color, 10, 2, 1, 1)


def ring(piece, spot, size, thick, color, turn=None, sides=24):
    """A hoop: an earring, a bangle, or a hair ring."""
    move = at(*spot) @ (turn or at())
    points = [Vector((math.sin(k / sides * TAU) * size, -math.cos(k / sides * TAU) * size, 0)) for k in range(sides + 3)]
    piece.limb(points, thick, color, 8, 2, 1, 1, move=move)


def gem(piece, spot, size, color, turn=None):
    piece.lathe([(0.05, -size), (size * 0.85, -size * 0.25), (size * 0.85, size * 0.25), (0.05, size)], color, at(*spot) @ (turn or at()), 6)


def star(size, points=5, inner=0.42):
    out = []
    for k in range(points * 2):
        a = k / points * math.pi
        r = size * (1 if k % 2 == 0 else inner)
        out.append((-math.sin(a) * r, math.cos(a) * r))
    return out


def hairline(brow, ear, wide=0.8, soft=0.4):
    """How low a cap of hair comes: high over the face, down past the ears."""
    return lambda a: ear + (brow - ear) * (1 - ease((abs(wrap(a)) - wide) / soft))


def anime_eyes(boss, face, a, z, wide, tall, iris, lash, brow, lashes=True, tilt=0.0, lid=0.0, glare=0.0, thick=0.7, skin=None):
    """Big painted eyes: white, iris, pupil and a glint, under a heavy lash line. lid
    closes them from the top, and glare lowers the inner ends of the brows."""
    head = boss["Head"]
    for side in (-1, 1):
        def shape(points):
            return [(x * side, y) for x, y in points][::side]

        def cut(x, y):
            # The top of the eye is flat where the lid rests on it.
            return min(y, tall * (0.5 - lid))

        white = [(x, cut(x, y)) for x, y in oval(wide, tall, 20, 2.5)]
        head.decal(face, a * side, z, shape(white), CLEAN, 0.25, 0.1, tilt * side)
        looks = [(x - 0.1 * wide, cut(x, y)) for x, y in oval(wide * 0.62, tall * 0.96, 18, 2.2)]
        head.decal(face, a * side, z, shape(looks), mix(iris, INK, 0.45), 0.42, 0.06, tilt * side)
        low = [(x - 0.1 * wide, min(y - tall * 0.1, cut(x, y))) for x, y in oval(wide * 0.5, tall * 0.66, 18, 2.2)]
        head.decal(face, a * side, z, shape(low), iris, 0.6, 0.06, tilt * side)
        pupil = [(x - 0.1 * wide, cut(x, y + tall * 0.03)) for x, y in oval(wide * 0.26, tall * 0.5, 14)]
        head.decal(face, a * side, z, shape(pupil), INK, 0.78, 0.05, tilt * side)
        glint = [(x - 0.02 * wide, y + tall * (0.2 - lid * 0.7)) for x, y in oval(wide * 0.2, tall * 0.2, 10)]
        boss["Glow"].decal(face, a * side, z, shape(glint), CLEAN, 0.95, 0.05, tilt * side)
        # The lash line is thick, and flicks up at the outer corner.
        rise = tall * (0.5 - lid)
        flick = 1.4 if lashes else 0.3
        line = [(-wide * 0.54, rise - tall * 0.34), (-wide * 0.3, rise - 0.05), (wide * 0.1, rise + 0.15), (wide * 0.46, rise - tall * 0.16), (wide * 0.56 + flick, rise - tall * 0.16 + flick * 0.5)]
        def place(points):
            spin = math.radians(tilt * side)
            out = []
            for u, v in points:
                u *= side
                x, y = u * math.cos(spin) - v * math.sin(spin), u * math.sin(spin) + v * math.cos(spin)
                spot = face.at(a * side, z)
                radius = math.hypot(spot.x - face.row(z)[1], spot.y - face.row(z)[2])
                out.append(face.at(a * side + x / radius, z + y, 0.5))
            return out
        head.limb(place(line), lambda t: thick * (0.55 + 0.7 * math.sin(min(t * 1.15, 1) * math.pi) ** 0.7) * (1 if t < 0.95 else 0.3), lash, 8, 2, 1, 5)
        head.limb(place([(-wide * 0.3, -tall * 0.5), (wide * 0.1, -tall * 0.53), (wide * 0.44, -tall * 0.36)]), 0.2, lash, 6, 2, 1, 4)
        if lid > 0.08 and skin:
            head.limb(place([(-wide * 0.42, rise + 0.7), (0, rise + 1.2), (wide * 0.46, rise + 0.7)]), 0.55, mix(skin, INK, 0.16), 8, 2, 1, 4)
        height = tall * 0.5 + 1.5 - lid * tall * 0.4
        head.limb(place([(-wide * 0.5, height - glare), (0, height + 0.9), (wide * 0.62, height + 0.1 + glare * 0.4)]), lambda t: (0.62 if lashes else 1.0) * (1.05 - 0.75 * t), brow, 8, 2, 1, 5)


def lips(boss, face, z, wide, color, smile=0.5, tilt=0.0):
    for piece, lift, thick in ((boss["Head"], 0.34, 0.5), (boss["Jaw"], -0.42, 0.6)):
        path = [(a, z + smile * (a / wide) ** 2 + tilt * a / wide + lift * (1 - (a / wide) ** 2)) for a in (k / 6 * wide for k in range(-6, 7))]
        piece.limb([face.at(a, h, 0.0) for a, h in path], lambda t, w=thick: w * max(math.sin(t * math.pi), 0.12) ** 0.6, color, 8, 2, 1, 2)


def soft_nose(boss, face, z, skin, size=1.0):
    spot = face.at(0, z, -0.5)
    boss["Head"].spike([spot + Vector((0, 0.5, 2.6 * size)), spot + Vector((0, -0.5 * size, 0.9)), spot + Vector((0, -1.5 * size, -0.4)), spot + Vector((0, 0.2, -0.9 * size))], 1.05 * size, skin, 1.0, 8)


def ears(boss, face, z, skin, hoop=None, a=1.55, size=1.0):
    for side in (-1, 1):
        spot = face.at(a * side, z, -0.2)
        puff(boss["Head"], spot, 2.0 * size, skin, 1.35, 10)
        if hoop:
            ring(boss["Head"], spot + Vector((side * 0.9, 0, -4.2 * size)), 2.4 * size, 0.42, hoop, rot(x=90, z=70 * side))


def crown(piece, band, low, high, spikes, tall, gems, color=GOLD):
    """A band of gold with points all around, the tallest in front."""
    piece.shell(band, low, high, color, thick=1.0, around=48, rows=3)
    piece.shell(band, low - 0.4, low + 0.6, mix(color, WAFFLE_DARK, 0.35), thick=1.5, around=48, rows=2)
    middle = (low + high) / 2
    for k in range(spikes):
        a = k / spikes * TAU
        size = tall * (0.66 + 0.34 * max(math.cos(a), 0))
        out = Vector((math.sin(a), -math.cos(a), 0))
        foot = band.at(a, high - 0.4, 0.4)
        piece.spike([foot, foot + out * size * 0.16 + Vector((0, 0, size * 0.5)), foot + out * size * 0.2 + Vector((0, 0, size))], band.row(high)[3] * 1.5 / spikes, color, 0.45, 6, front=tuple(out), fat=0.1)
        puff(piece, foot + out * size * 0.2 + Vector((0, 0, size)), 0.9, color, 1, 8)
        gem(piece, band.at(a, middle, 1.4), 1.3 if k else 1.9, gems[k % len(gems)])


def shoe(piece, wide, long, color, sole, heel=0.0, cuff=None, tall=2.0):
    """A foot from its ankle down. The ground is six under it."""
    form = Surface(
        [
            (-5.4, 0, -long * 0.26, wide, long, 2.6), (-3.8, 0, -long * 0.25, wide * 0.98, long * 0.96, 2.5),
            (-1.6, 0, -long * 0.12, wide * 0.88, long * 0.7, 2.4), (tall, 0, 0, wide * 0.8, wide * 0.95, 2.2),
        ]
    )
    piece.skin(form, color, around=28, rows=12)
    piece.shell(form, -6 if not heel else -5.6, -4.6, sole, thick=0.5, around=28, rows=2)
    if heel:
        piece.box((wide * 0.5, wide * 0.5, heel), sole, at(0, long * 0.16, -6 + heel / 2), 0.2)
    if cuff:
        piece.shell(form, tall - 1.8, tall, cuff, thick=0.9, around=28, rows=2)


def lady(chest_width=21, waist=15.5):
    """A torso from the hips to the base of the neck, at 46."""
    return Surface(
        [
            (-7, 0, 0.5, 24, 20, 2.1), (0, 0, 0.4, 25, 20, 2.1), (7, 0, 0.2, 20, 16, 2.1), (14, 0, 0, waist, 12, 2.1),
            (21, 0, -0.2, chest_width - 2, 14, 2.2), (28, 0, -0.9, chest_width, 16.6, 2.3), (34, 0, -0.2, chest_width + 0.6, 13.6, 2.3),
            (38.5, 0, 0.3, chest_width - 1.5, 10.6, 2.2), (42, 0, 0.3, 10, 8.2, 2), (47, 0, -0.2, 7.2, 7.4, 2), (50, 0, -0.4, 7, 7, 2),
        ]
    )


def lady_face():
    return Surface(
        [
            (46.6, 0, -4.6, 3.4, 3.6, 2), (48.4, 0, -4.0, 7.4, 8, 2.1), (51.6, 0, -2.6, 12.8, 13, 2.2), (56, 0, -1.2, 16.6, 16.6, 2.3),
            (61, 0, -0.4, 18, 18.6, 2.3), (66, 0, 0, 17.4, 18.4, 2.2), (70, 0, 0.3, 13.6, 14.8, 2.1), (72.6, 0, 0.5, 7, 8, 2), (73.4, 0, 0.5, 2, 2, 2),
        ],
        [bump(0.8, 52.4, 0.4, 3, 0.35, 2.2, 0.8)],
    )


def lady_arms(boss, skin, bands=(), size=1.0):
    for side, name in SIDES:
        upper = arm_surface(boss.upper, [(-0.12, 5, 5.4, 2), (0.0, 7.4, 7.6, 2.1), (0.25, 7.2, 7.4, 2.1), (0.7, 5.9, 6.2, 2.1), (1.0, 5.6, 5.8, 2.1), (1.08, 3.6, 4, 2)])
        boss[f"{name}Upper"].skin(upper, skin, around=24, rows=20)
        fore = arm_surface(boss.fore, [(-0.07, 3.8, 4, 2), (0.02, 5.6, 5.8, 2.1), (0.3, 5.8, 6, 2.1), (0.75, 4.4, 4.6, 2.1), (1.0, 3.9, 4, 2.1), (1.05, 3.4, 3.4, 2)])
        boss[f"{name}Fore"].skin(fore, skin, around=24, rows=20)
        for part, low, high, color in bands:
            form = upper if part == "Upper" else fore
            boss[f"{name}{part}"].shell(form, low, high, color, thick=0.7, around=28, rows=3)
        boss.hand(side, name, skin, 0.78 * size, 0.74, None, 0.55, 1.3)


# Neapolitan, and the queen of it: three flavors in balance.
def queen():
    boss = Boss("Queen Neapolitia", (11.4, 0.2, 37.4), 17, 16, (0, 0, 47), (0, 1.0, 54))
    skin, cocoa, vanilla, berry = rgb(222, 152, 108), rgb(88, 46, 40), rgb(255, 240, 210), rgb(244, 128, 162)
    deep = rgb(204, 78, 120)
    body = lady()
    chest = boss["Chest"]
    chest.skin(body, lambda v: skin if v.z > 4 else cocoa, around=56, rows=52)
    # A corset of chocolate, dipped in vanilla, with a gold belt.
    chest.shell(body, -2, lambda a: 33.2 + 1.6 * math.cos(a * 2) * max(math.cos(a), 0), cocoa, thick=0.7, around=72, rows=30)
    chest.shell(body, lambda a: 28.6 - 2.6 * abs(math.sin(a * 5)) ** 2, lambda a: 33.6 + 1.6 * math.cos(a * 2) * max(math.cos(a), 0), vanilla, thick=1.2, around=100, rows=6)
    for side in (-1, 1):
        chest.ribbon(body, [(side * 0.5, 6), (side * 0.34, 14), (side * 0.52, 27)], 0.6, 1.1, GOLD)
    for k in range(4):
        for way in (-1, 1):
            chest.ribbon(body, [(-0.2 * way, 9 + k * 4.2), (0.2 * way, 12.6 + k * 4.2)], 0.5, 1.2, GOLD, steps=4)
    chest.shell(body, 3.2, 7.4, GOLD, thick=1.6, around=48, rows=3)
    gem(chest, body.at(0, 5.3, 2.0), 2.6, CHERRY)
    chest.shell(body, 43.4, 45.2, GOLD, thick=0.6, around=28, rows=2)
    gem(chest, body.at(0, 41.4, 1.0), 1.8, berry)
    # Whipped cream off both shoulders.
    for start, stop, count in ((0.72, TAU - 0.72, 17),):
        spots = []
        for k in range(count):
            a = start + (stop - start) * k / (count - 1)
            low = 33.5 + 2.6 * abs(math.sin(a / 2))
            spots.append((math.sin(a) * 15.4, 0.8 - math.cos(a) * 9.6, low))
        fluff(chest, spots, 4.3, vanilla)
    # Three layers of skirt, open over one leg.
    boss.stand(
        6.4, 46,
        lambda piece, side, long: piece.skin(arm_surface(long, [(-0.1, 10, 11, 2.1), (0.05, 12.4, 13.4, 2.1), (0.5, 10.6, 11.2, 2.1), (1.0, 7.8, 8.2, 2.1), (1.08, 5, 5.4, 2)]), skin, around=28, rows=20),
        lambda piece, side, long: boot(piece, long, cocoa, vanilla, skin),
        lambda piece, side: shoe(piece, 6.6, 14, cocoa, GOLD, 2.6),
    )
    top, low = boss["SkirtTop"], boss["SkirtLow"]
    knee = -boss.thigh
    hips = Surface(
        [(knee - 4, 0, 2.4, 43, 37, 2.1), (knee + 6, 0, 1.6, 38, 32, 2.1), (-6, 0, 0.8, 31, 26, 2.1), (4.6, 0, 0.3, 22.6, 18.4, 2.1)],
        [lambda a, z: (0.3 + 1.3 * ease((2 - z) / 26)) * math.sin(a * 9)],
    )

    cloth(top, hips, drips(knee - 1, 4, 14, 0.2), 4.6, berry, deep, 0.42, TAU - 0.5, 1.0, 120, 22)
    cloth(top, Lifted(hips, 1.2), drips(-9, 7, 13, 0.6), 4.8, cocoa, cocoa, 0.72, TAU - 0.86, 1.0, 120, 12)
    ground = -boss.leg - 5.4
    train = Surface(
        [(ground, 0, 7, 62, 56, 2.1), (ground + 9, 0, 4.6, 52, 46, 2.1), (knee - 4, 0, 2.6, 42, 36.4, 2.1), (knee + 5, 0, 1.6, 37, 31.4, 2.1)],
        [lambda a, z: (1.0 + 1.6 * ease((knee - z) / 20)) * math.sin(a * 9)],
    )
    cloth(low, train, ground, knee + 5, vanilla, vanilla, 0.46, TAU - 0.54, 0.9, 132, 20)
    cloth(low, Lifted(train, 1.3), drips(knee - 8, 6, 17, 0.4), knee + 4, berry, deep, 0.5, TAU - 0.58, 0.9, 132, 10)
    waffle(low, train, ground, ground + 7.4, 0.48, TAU - 0.56, TAU / 34, 5.4, 1.5, around=150)
    low.shell(train, ground + 7, ground + 8.4, GOLD, 0.47, TAU - 0.55, 2.0, 132, 2)

    face = lady_face()
    smile = lambda a: 51.8 + 1.2 * (a / 0.4) ** 2 * (1 if abs(a) < 0.5 else 1.2) + 0.5 * a
    boss.head(face, skin, smile, lambda a: 0.3 * max(0, 1 - (a / 0.3) ** 2), 0.42, 0.8, 0.9)
    lips(boss, face, 51.8, 0.32, rgb(196, 60, 84), 0.9, 0.2)
    soft_nose(boss, face, 55.2, skin, 0.8)
    anime_eyes(boss, face, 0.44, 59.6, 5.0, 5.0, rgb(150, 70, 52), INK, cocoa, True, 6, 0.16, 0.3, skin=skin)
    ears(boss, face, 57, skin, GOLD)
    head, hair = boss["Head"], boss["Hair"]
    boss.pivots["Hair"] = Vector((0, 6, 62))
    head.shell(face, hairline(66.5, 50, 0.95, 0.35), 73.4, cocoa, thick=1.9, around=72, rows=22)
    for k, (a, end, drop) in enumerate(((0.2, 0.72, 58), (0.34, 1.05, 54), (0.5, 1.3, 50), (-0.1, -0.62, 60), (-0.26, -1.0, 55), (-0.44, -1.28, 50))):
        color = berry if k in (1, 4) else cocoa
        a0, a1 = face.at(a, 71.6, 0.6), face.at(end, drop, 1.6)
        head.spike([a0, face.at((a + end) / 2, 68.6, 3.2), a1, a1 + Vector((0, -0.4, -3))], 2.7, color, 0.6, 8, fat=0.35)
    band = Surface([(69.5, 0, -0.2, 15.4, 16.4, 2.1), (74, 0, 0.2, 14.6, 15.4, 2.1)])
    crown(head, band, 70.4, 73.6, 9, 8.6, (CHERRY, berry, vanilla))
    # Buns of strawberry, and a braid as thick as her arm down to the floor.
    for side in (-1, 1):
        for k in range(3):
            spot = Vector((side * (9.4 + k * 1.6), 4.4 + k * 1.2, 66 - k * 7.0))
            cream(hair, [spot + Vector((-side * 3, 0, -2)), spot + Vector((side * 1.4, -1, 0)), spot + Vector((side * 3.6, 0, 2.4)), spot + Vector((side * 3.2, 0.6, 4.6))], 6.8 - k * 0.6, berry if k % 2 == 0 else cocoa, 6, 1.1, 0.26, steps=7)
    braid(hair, [(0, 8, 68), (0, 13.6, 60), (2, 15.4, 48), (7, 15.6, 34), (11, 14.6, 18), (12, 14.4, 2), (9, 15.6, -12)], lambda t: 5.8 * (1 - t * 0.55), (cocoa, berry, mix(cocoa, INK, 0.2)), 4.6)
    for t, spot in ((0, (0.6, 14.6, 56)), (1, (11.6, 14.4, 10)), (2, (9, 15.6, -11))):
        ring(hair, spot, 5.6 - t * 1.0, 0.9, GOLD)
    puff(hair, (8.4, 15.9, -15), 3.6, berry, 1.3)
    lady_arms(boss, skin, (("Upper", -14.6, -12.8, GOLD), ("Fore", -15.4, -11, cocoa), ("Fore", -11.4, -10.2, GOLD)))
    for side, name in SIDES:
        # Sleeves of cream that hang off the arm.
        upper = Surface([(-12, 0, 0, 11, 11.4, 2.1), (-6, 0, 0, 12, 12.4, 2.1), (-1, 0, 0, 9.6, 10, 2.1)])
        cloth(boss[f"{name}Upper"], upper, drips(-9.6, 3, 7, 0.3), -1, vanilla, berry, thick=0.7, around=56, rows=8)
    return boss


def boot(piece, long, color, trim, skin):
    """A tall laced boot over a shin."""
    form = arm_surface(long, [(-0.08, 5.4, 6, 2), (0.03, 7.6, 8.4, 2.1), (0.35, 8.2, 8.8, 2.1), (0.8, 5.6, 6, 2.1), (1.0, 5.2, 5.8, 2.1), (1.06, 4.6, 5, 2)])
    piece.skin(form, skin, around=24, rows=18)
    piece.shell(form, -long, lambda a: -long * 0.16 + 1.8 * math.cos(a), color, thick=0.7, around=32, rows=16)
    piece.shell(form, lambda a: -long * 0.16 + 1.8 * math.cos(a) - 0.8, lambda a: -long * 0.16 + 1.8 * math.cos(a) + 0.6, GOLD, thick=1.1, around=32, rows=2)
    for k in range(5):
        z = -long * (0.3 + k * 0.14)
        for way in (-1, 1):
            piece.ribbon(form, [(-0.45 * way, z), (0.45 * way, z + 2.6)], 0.6, 1.1, trim, steps=3)


# Sherbet, and the pirate who steals every scene.
def captain():
    boss = Boss("Captain Sherbetti", (17, 0.6, 46), 20, 19, (0, 0, 56), (0, 1.0, 63))
    skin, coat_color, orange, wine = rgb(214, 142, 98), rgb(74, 38, 36), rgb(255, 160, 58), rgb(206, 40, 74)
    lemon, red = rgb(255, 206, 84), rgb(190, 34, 52)
    body = Surface(
        [
            (-7, 0, 0.4, 25, 20, 2.2), (2, 0, 0.2, 23, 18, 2.3), (11, 0, 0, 20.6, 15.6, 2.4), (21, 0, 0, 24, 16.6, 2.4),
            (32, 0, -0.2, 31, 19.6, 2.5), (41, 0, 0.3, 34, 19, 2.5), (47.4, 0, 0.8, 28, 14.6, 2.3), (51, 0, 0.6, 13.4, 11.6, 2.1), (55, 0, 0, 10, 10.4, 2), (59, 0, -0.4, 9.6, 10, 2),
        ],
        [
            bump(0.44, 38.6, 0.46, 5.4, 1.5, 3, 0.6),
            *[bump(0.19, z, 0.18, 2.5, 0.7, 3.6, 0.5) for z in (15, 20.6, 26.2)],
        ],
    )
    chest = boss["Chest"]
    chest.skin(body, lambda v: skin if v.z > 7 else coat_color, around=80, rows=64)
    # Tattoos of a scoop and an anchor.
    for side, z in ((-1, 41), (1, 41)):
        chest.decal(body, side * 0.62, z, star(2.0, 4, 0.5), mix(skin, rgb(60, 40, 70), 0.6), 0.15)
    chest.shell(body, 3.6, 9, coat_color, thick=1.6, around=48, rows=3)
    chest.box((8, 2.4, 6.6), GOLD, at(0, -9.8, 6.2), 0.8)
    chest.box((4.6, 2.6, 3.6), coat_color, at(0, -10.4, 6.2), 0.5)
    # Sherbet melts off a sash.
    chest.shell(body, drips(-3, 6, 11, 0.3), 4.4, orange, thick=1.8, around=110, rows=8)
    for k, long in ((0, 17), (1, 12)):
        foot = body.at(-1.1 - k * 0.25, 5, 1.6)
        chest.spike([foot, foot + Vector((-2.4, -1.4, -long * 0.5)), foot + Vector((-1.4 - k * 2, -0.8, -long))], 3.4, lemon if k else orange, 0.35, 8, fat=0.6)

    class Coat(Surface):
        def at(self, a, z, lift=0.0):
            # Pull the front edges apart where the coat opens wide.
            side = 1 if a >= 0 else -1
            gone = 0.62 + 0.5 * ease((16 - z) / 22) - 0.1 * ease((z - 34) / 14)
            t = (abs(a) - 0.3) / (math.pi - 0.3)
            return Surface.at(self, side * (gone + (math.pi - gone) * t), z, lift)

    coat = Coat([
        (-7, 0, 2, 34, 28, 2.2), (6, 0, 0.8, 27, 22, 2.3), (21, 0, 0.4, 27.6, 20, 2.4), (32, 0, 0.2, 34.4, 22.8, 2.5),
        (41, 0, 0.6, 37.4, 22, 2.6), (47.6, 0, 1, 31.6, 17.6, 2.4), (51, 0, 1, 19, 14.6, 2.2),
    ])
    cloth(chest, coat, -7, 51, coat_color, wine, 0.3, TAU - 0.3 - 1e-4, 1.2, 100, 40)
    for side in (-1, 1):
        chest.ribbon(coat, [(side * 0.33, -6.6), (side * 0.33, 8), (side * 0.33, 24), (side * 0.33, 38), (side * 0.33, 49)], 1.5, 1.7, GOLD, steps=8)
        chest.shell(coat, lambda a: 30 + (abs(wrap(a)) - 0.3) * 13, lambda a: 50 - (abs(wrap(a)) - 0.3) * 5, orange, *sorted((side * 0.34, side * 0.86)), 2.1, 14, 14)
        for k in range(4):
            spot = coat.at(side * 0.56, 4 + k * 7, 1.2)
            chest.lathe([(0.2, -0.3), (1.4, 0), (1.4, 0.6), (0.7, 1.1)], GOLD, at(*spot) @ coat.normal(side * 0.56, 4 + k * 7).to_track_quat("Z", "Y").to_matrix().to_4x4(), 12)
    collar = Surface([(48, 0, 2, 25, 18, 2.2), (53, 0, 3, 27, 20, 2.2), (59, 0, 4.6, 33, 23, 2.2)])
    cloth(chest, collar, 48, lambda a: 58.6 - 6 * max(math.cos(a), 0), coat_color, wine, 0.86, TAU - 0.86, 1.0, 64, 10)
    # Beads and a gold coin.
    for size, z in ((0.7, 47.4), (0.5, 44.6)):
        path = [body.at(k / 10 * 0.75, z - 5.4 * (1 - (k / 10) ** 2), 0.9) for k in range(-10, 11)]
        for spot in path:
            puff(chest, spot, size, GOLD if size > 0.6 else red, 1, 6)
    # Tails of the coat, and a cape of sherbet behind it.
    cape = Surface(
        [(-44, 0, 13, 46, 24, 2.1), (-20, 0, 10, 42, 21, 2.1), (10, 0, 7, 38, 19, 2.2), (34, 0, 4.4, 38, 20, 2.3), (47, 0, 2.6, 34, 17, 2.3)],
        [lambda a, z: (0.3 + 1.8 * ease((30 - z) / 60)) * math.sin(a * 11)],
    )
    boss.pivots["Cape"] = Vector((0, 8, 46))
    bands = lambda v: mix(orange, wine, ease((v.z + 26) / 40)) if v.z < 14 else wine
    cloth(boss["Cape"], cape, drips(-32, 12, 11, 0.5, 2), 47, bands, lemon, 1.75, TAU - 1.75, 1.2, 110, 46)

    boss.stand(
        7.6, 45,
        lambda piece, side, long: piece.skin(arm_surface(long, [(-0.1, 12, 12.6, 2.2), (0.05, 14.4, 15, 2.2), (0.5, 13.4, 13.6, 2.2), (1.0, 12, 12, 2.2), (1.1, 8, 8, 2)]), coat_color, around=28, rows=16),
        lambda piece, side, long: pirate_boot(piece, long, rgb(56, 30, 30), GOLD),
        lambda piece, side: shoe(piece, 9.4, 18, rgb(56, 30, 30), rgb(36, 20, 22), 2.4),
    )

    face = Surface(
        [
            (55.6, 0, -4.8, 5.4, 5, 2.2), (57.6, 0, -4.2, 9.6, 9.6, 2.3), (61, 0, -2.8, 13.6, 13.6, 2.4), (65.4, 0, -1.6, 16, 16.2, 2.4),
            (70, 0, -0.8, 16.8, 17.6, 2.4), (75, 0, -0.4, 16, 17, 2.3), (78.6, 0, 0, 11, 12, 2.1), (80.4, 0, 0, 3, 3, 2),
        ],
        [bump(0.4, 71.8, 0.5, 1.0, 0.5, 3, 0.6, tilt=-1)],
    )
    grin = lambda a: 61.4 + 1.9 * (a / 0.5) ** 2 + 0.6 * a
    boss.head(face, skin, grin, lambda a: 1.5 * max(0, 1 - (a / 0.5) ** 2), 0.56, 0.8, 1.1)
    boss.nose(face, 69, 65, 2.8, 2.0, skin, 0.4)
    anime_eyes(boss, face, 0.42, 69, 4.4, 3.4, rgb(120, 62, 36), INK, rgb(110, 20, 34), False, 4, 0.12, 0.9, 0.62, skin=skin)
    ears(boss, face, 66.4, skin, GOLD)
    head, jaw, hair = boss["Head"], boss["Jaw"], boss["Hair"]
    boss.pivots["Hair"] = Vector((0, 4, 70))
    for side in (-1, 1):
        root = face.at(0.08 * side, 63.9, 0.3)
        head.spike([root, face.at(0.34 * side, 63.4, 0.8), face.at(0.62 * side, 64.6, 0.9)], 0.75, INK, 0.7, 6)
    jaw.shell(face, 56, lambda a: 58.8 - 3 * abs(a), INK, -0.44, 0.44, 0.7, 16, 4)
    foot = face.at(0, 57, 0.2)
    jaw.spike([foot, foot + Vector((0, -1.0, -2)), foot + Vector((0.4, -0.2, -5))], 2.2, INK, 0.8, 8)
    # Dreads, wrapped with gold.
    head.shell(face, hairline(73.6, 58, 1.1, 0.3), 80, red, thick=1.4, around=64, rows=18)
    for k in range(15):
        a = 0.86 + k * (TAU - 1.72) / 14
        foot = face.at(a, 72, 0.6)
        out = Vector((math.sin(a), -math.cos(a), 0))
        long = 21 + 5 * ((k * 0.618) % 1)
        points = [foot, foot + out * 3 + Vector((0, 0, -long * 0.3)), foot + out * 3.4 + Vector((0, 0.6, -long * 0.65)), foot + out * (4.6 + k % 3) + Vector((0, 0, -long))]
        hair.limb(points, lambda t: 1.75 * (1 - 0.55 * t**2), mix(red, INK, 0.16 * (k % 3)), 8, 2, 1, 5, 3, 3, 0.16)
        if k % 2 == 0:
            ring(hair, points[2], 1.7, 0.5, GOLD, sides=10)
    for a, drop in ((-0.5, 66), (0.62, 65), (0.2, 70)):
        head.spike([face.at(a * 0.5, 76, 1), face.at(a * 0.9, 72, 2.6), face.at(a * 1.5, drop, 1.6)], 1.7, red, 0.7, 6)
    tricorne(head, coat_color, GOLD)

    for side, name in SIDES:
        upper = arm_surface(20, [(-0.12, 9, 9.6, 2.2), (-0.02, 13, 14, 2.3), (0.2, 13.6, 14.2, 2.4), (0.65, 11, 11.6, 2.3), (1.0, 10.6, 11, 2.2), (1.08, 7, 7.6, 2.1)])
        boss[f"{name}Upper"].skin(upper, coat_color, around=32, rows=22)
        boss[f"{name}Upper"].shell(upper, -1.8, 2.2, GOLD, thick=1.2, around=32, rows=4)
        fore = arm_surface(19, [(-0.07, 7, 7.4, 2.1), (0.02, 10.2, 10.6, 2.2), (0.5, 9.8, 10.2, 2.2), (0.72, 10.4, 10.8, 2.2), (0.86, 7, 7, 2.1), (1.02, 6.4, 6.4, 2.1)])
        piece = boss[f"{name}Fore"]
        piece.skin(fore, lambda v: coat_color if v.z > -15.6 else skin, around=32, rows=28)
        cuff = Surface([(-16.4, 0, 0, 16.4, 16.8, 2.2), (-9, 0, 0, 12, 12.4, 2.2)])
        cloth(piece, cuff, -16.4, -9, orange, wine, thick=0.9, around=36, rows=5)
        piece.shell(cuff, -16.8, -15.4, GOLD, thick=1.4, around=36, rows=2)
        for k in range(9):
            a = k / 9 * TAU
            puff(piece, (math.sin(a) * 4.6, math.cos(a) * 4.6, -16.8), 2.5, CREAM, 0.8, 8)
        boss.hand(side, name, skin, 1.14, 0.95, None, 0.75, 1.05)
        ring(boss[f"{name}Hand"], (side * 1.6, -1.4, -5.6), 1.5, 0.5, GOLD, sides=10)
    return boss


def pirate_boot(piece, long, color, trim):
    form = arm_surface(long, [(-0.1, 8, 8, 2), (0.0, 11, 11, 2.2), (0.3, 11.4, 11.8, 2.2), (0.8, 8.4, 9, 2.2), (1.0, 8.2, 9, 2.2), (1.08, 7, 7.6, 2)])
    piece.skin(form, color, around=28, rows=18)
    fold = Surface([(-9, 0, 0, 14, 14.4, 2.2), (-1, 0, 0, 16.4, 16.8, 2.2)])
    cloth(piece, fold, lambda a: -8 - 1.6 * math.cos(a), -0.6, trim, rgb(170, 104, 50), thick=0.9, around=36, rows=5)
    piece.shell(form, -long * 0.86, -long * 0.74, trim, thick=0.8, around=28, rows=2)


def tricorne(head, color, trim):
    """A hat with its brim folded up into three corners, and a skull on it."""
    crown_form = Surface([(75, 0, 0, 18.4, 19, 2.2), (79, 0, 0.2, 17.6, 18, 2.3), (85, 0, 0.6, 15.6, 15.6, 2.4), (87.4, 0, 0.8, 11, 11, 2.3)])
    head.skin(crown_form, color, around=48, rows=14)
    head.shell(crown_form, 76, 79, rgb(206, 40, 74), thick=0.6, around=48, rows=2)
    points, under = [], []
    for r in range(9):
        t = r / 8
        row, back = [], []
        for c in range(72):
            a = c / 72 * TAU
            corner = (0.5 + 0.5 * math.cos(3 * (a - TAU / 6))) ** 1.5
            reach = 9 + t * (7.4 + 8.6 * corner)
            rise = 75.4 + (t**1.6) * (9.4 * (1 - corner) + 1.4)
            spot = Vector((math.sin(a) * reach * 1.08, -math.cos(a) * reach, rise))
            row.append(spot)
            back.append(spot + Vector((0, 0, 1.1)))
        points.append(row)
        under.append(back)
    head.grid(points, color, True, flip=True)
    head.grid(under, mix(color, WAFFLE, 0.12), True)
    rim = [points[-1][c].lerp(under[-1][c], 0.5) for c in range(72)]
    head.limb(rim + rim[:3], 1.0, trim, 8, 2, 1, 1)
    badge = at(0, -17.0, 80.6) @ rot(x=-24)
    head.lathe([(0.2, -2.2), (1.8, -2.0), (2.1, -0.4), (3.2, 0.6), (2.9, 2.8), (0.2, 3.8)], WHITE, badge, 14)
    for x in (-1.2, 1.2):
        head.box((1.3, 0.9, 1.4), INK, badge @ at(x, -2.7, 0.9), 0.3)
    for turn in (-52, 52):
        head.limb([badge @ rot(y=turn) @ Vector((0, 0.7, -6.4)), badge @ rot(y=turn) @ Vector((0, 0.7, 6.4))], 0.7, WHITE, 8, 2, 1, 2)


# Mint chip, and the grump whose nap you ruined.
def minti():
    boss = Boss("Minti Grumpino", (19.5, 0.4, 34), 16, 15.5, (0, -2.4, 43), (0, -2.0, 50))
    skin, suit, mint, pale = rgb(246, 206, 180), rgb(86, 52, 46), rgb(142, 220, 184), rgb(198, 244, 222)
    stripe, green = rgb(150, 104, 82), rgb(38, 104, 84)
    def pinstripe(v):
        turn = math.atan2(v.x, -v.y) / TAU * 34
        return stripe if abs((turn % 1) - 0.5) > 0.41 else suit
    body = Surface(
        [
            (-7, 0, 0, 40, 33, 2.2), (2, 0, -0.8, 45, 39, 2.3), (12, 0, -1.6, 47, 42, 2.3), (22, 0, -1.0, 44, 37, 2.3),
            (31, 0, 0.4, 39, 29, 2.3), (37, 0, 1, 30, 21, 2.2), (41, 0, 0.4, 19, 16, 2.1), (45, 0, -0.6, 13, 13, 2),
        ]
    )
    chest = boss["Chest"]
    # A white shirt that has to work hard, inside an open jacket.
    chest.skin(body, lambda v: suit if v.z < 1 else WHITE, around=120, rows=56)
    class Coat(Surface):
        def at(self, a, z, lift=0.0):
            side = 1 if a >= 0 else -1
            gone = 0.36 + 0.2 * ease((z - 14) / 20)
            t = (abs(a) - 0.3) / (math.pi - 0.3)
            return Surface.at(self, side * (gone + (math.pi - gone) * t), z, lift)
    coat = Coat([(z, x, y + 0.2, w + 1.4, d + 1.2, p) for z, x, y, w, d, p in body.rows[:7]])
    chest.shell(coat, -7, 40.6, suit, 0.3, TAU - 0.3 - 1e-4, 1.0, 96, 30)
    for k in range(26):
        a = 0.52 + k * (TAU - 1.04) / 25
        chest.ribbon(coat, [(a, -6.8), (a, 8), (a, 22), (a, 36)], 0.6, 1.12, stripe, steps=5)
    for side in (-1, 1):
        chest.shell(coat, lambda a: 14 + (abs(wrap(a)) - 0.3) * 30, 39, suit, *sorted((side * 0.31, side * 0.8)), 1.9, 14, 16)
        chest.ribbon(body, [(side * 0.62, 2), (side * 0.6, 16), (side * 0.52, 34)], 2.4, 0.8, suit)
    for k in range(3):
        spot = body.at(0, 5 + k * 9, 0.2)
        chest.lathe([(0.2, -0.3), (1.2, 0), (1.2, 0.6), (0.5, 1)], GOLD, at(*spot) @ rot(x=90), 12)
    chest.shell(body, -1.6, 3, suit, thick=1.3, around=64, rows=2)
    chest.box((9, 2.4, 6), GOLD, at(0, -20.4, 0.8), 0.8)
    chest.box((5.4, 2.6, 3.2), suit, at(0, -20.9, 0.8), 0.5)
    # A bow tie.
    for side in (-1, 1):
        wing = [(0.4, -1.1), (6.4, -3.4), (7.0, 0), (6.4, 3.4), (0.4, 1.1)]
        chest.plate([(x * side, z) for x, z in wing][::side], 2.4, green, at(0, -11.4, 38.4) @ rot(x=-16), 0.6)
    chest.box((2.8, 3, 3), mix(green, INK, 0.25), at(0, -11.8, 38.4) @ rot(x=-16), 0.6)
    # A mantle of melting mint with chips in it.
    mantle = Surface(
        [(2, 0, 3.4, 58, 44, 2.2), (14, 0, 2.6, 56, 41, 2.2), (26, 0, 1.6, 51, 34, 2.3), (35, 0, 1.6, 42, 26, 2.2), (41, 0, 1.4, 28, 20, 2.1), (44, 0, 1.2, 21, 17, 2)],
    )
    cloth(chest, mantle, drips(19, 14, 17, 0.35, 2), 44, lambda v: mix(mint, pale, ease((v.z - 14) / 26)), green, 0.74, TAU - 0.74, 1.8, 160, 24)
    fluff(chest, [(math.sin(a) * 15.6, 1.4 - math.cos(a) * 12.4, 40.4 + 1.6 * abs(math.sin(a / 2))) for a in (0.7 + k * (TAU - 1.4) / 15 for k in range(16))], 4.6, pale, 0.3, None)
    for k in range(26):
        a, z = 1.0 + (k * 0.57 % 1) * (TAU - 2.0), 22 + (k * 0.755 % 1) * 17
        spot = mantle.at(a, z, 1.7)
        chest.box((2.6, 2.4, 1.3), FUDGE, at(*spot) @ mantle.normal(a, z).to_track_quat("Z", "Y").to_matrix().to_4x4() @ rot(z=k * 50), 0.35)
    boss.stand(
        9.5, 28,
        lambda piece, side, long: piece.skin(arm_surface(long, [(-0.2, 17, 19, 2.2), (0.05, 18.6, 20, 2.3), (0.6, 16.4, 17, 2.3), (1.0, 15, 15, 2.2), (1.14, 10, 10, 2)]), pinstripe, around=136, rows=8),
        lambda piece, side, long: piece.skin(arm_surface(long, [(-0.14, 10, 10, 2), (0.0, 14.6, 14.6, 2.2), (0.5, 14, 14.4, 2.3), (1.0, 13.4, 14.4, 2.3), (1.1, 10, 10, 2)]), pinstripe, around=136, rows=8),
        lambda piece, side: shoe(piece, 12, 20, rgb(64, 36, 32), rgb(40, 22, 22)),
    )

    face = Surface(
        [
            (41.6, 0, -4.4, 9, 9, 2.2), (44, 0, -4.4, 15, 14.6, 2.3), (48, 0, -3.6, 19, 18.6, 2.4), (52.6, 0, -2.8, 20, 20, 2.4),
            (57.6, 0, -2.2, 19, 19.6, 2.3), (62, 0, -1.8, 16.4, 17, 2.2), (65.4, 0, -1.4, 10, 11, 2.1), (67, 0, -1.4, 3, 3, 2),
        ],
        [bump(0.72, 48.6, 0.42, 3.2, 1.2, 2.3, 0.8), bump(0.16, 43.6, 0.24, 1.6, 0.5, 2.3, 0.8)],
    )
    boss.head(face, skin, lambda a: 46.4 - 1.3 * (a / 0.5) ** 2, lambda a: 0.5 * max(0, 1 - (a / 0.42) ** 2), 0.5, 0.8, 1.0)
    head = boss["Head"]
    puff(head, face.at(0, 51.4, 1.0), 2.5, mix(skin, rgb(236, 120, 110), 0.3), 0.86, 12)
    # Tired eyes behind little round glasses.
    anime_eyes(boss, face, 0.4, 54.4, 4.2, 3.2, rgb(74, 150, 120), INK, mint, False, -4, 0.24, 1.4, 0.6, skin=skin)
    for side in (-1, 1):
        spot = face.at(0.4 * side, 54.0, 2.0)
        ring(head, spot, 3.7, 0.5, rgb(60, 40, 40), rot(z=20 * side) @ rot(x=90))
        head.limb([spot + Vector((3.2 * side, 1.4, 0.4)), face.at(1.5 * side, 55, 0.7)], 0.36, rgb(60, 40, 40), 6, 2, 1, 3)
        # Eyebrows as thick as his mustache.
        a0 = face.at(0.12 * side, 57.0, 1.0)
        head.spike([a0, face.at(0.4 * side, 59.0, 2.2), face.at(0.78 * side, 58.4, 1.6), face.at(0.94 * side, 56.6, 1.8)], 1.7, pale, 0.8, 8, fat=0.3)
        root = face.at(0.04 * side, 49.0, 1.2)
        cream(head, [root, face.at(0.26 * side, 47.8, 3.2), face.at(0.56 * side, 45.6, 3.4), face.at(0.8 * side, 43.6, 2.2)], 2.8, pale, 6, 0.8, 0.2, power=1.8)
        ears_at = face.at(1.55 * side, 52.4, 0)
        puff(head, ears_at, 2.6, skin, 1.2, 10)
        for k in range(4):
            a = side * (1.25 + k * 0.42)
            foot = face.at(a, 58.6, 0)
            out = Vector((math.sin(a), -math.cos(a) * 0.7, 0))
            cream(head, [foot, foot + out * 4 + Vector((0, 0, -1.4)), foot + out * 5.4 + Vector((0, 0, -5)), foot + out * 8.4 + Vector((0, 0, -6.4 + k))], 3.2, mix(mint, pale, 0.5 * (k % 2)), 5, 0.8, 0.22)
    head.lathe([(12.6, -0.4), (13, 0.2), (12.6, 0.8)], mint, at(0, -1.6, 59.6), 32)
    head.shell(face, hairline(61, 48, 1.15, 0.3), 66, mint, thick=1.0, around=48, rows=14)
    jaw = boss["Jaw"]
    puff(jaw, face.at(0, 43.0, 0.2), 2.6, mix(skin, rgb(226, 150, 130), 0.2), 0.8, 12)
    # A bowler hat with a band of mint.
    tip = at(0, -1.8, 60.4) @ rot(x=-5)
    head.lathe([(10.6, 0), (11.0, 3), (10.8, 7), (8.6, 10.6), (4.6, 12.4), (0.05, 12.9)], suit, tip, 36)
    head.lathe([(11.0, 0.8), (11.7, 1.2), (11.7, 3.6), (11.0, 4)], green, tip, 36)
    head.lathe([(9, -0.4), (15.6, 0.2), (17.6, 1.7), (17.4, 2.5), (15.2, 1.2), (9, 0.9)], suit, tip, 40)
    foot = tip @ Vector((10.4, 2, 3.4))
    head.spike([foot, foot + Vector((2, 1.4, 5)), foot + Vector((1.4, 4, 9.4))], 1.6, GOLD, 0.35, 6)

    for side, name in SIDES:
        upper = arm_surface(16, [(-0.2, 10, 11, 2.1), (-0.04, 15.4, 16, 2.2), (0.3, 15.4, 15.6, 2.3), (0.7, 13.4, 14, 2.2), (1.0, 12.6, 13, 2.2), (1.1, 8, 8.6, 2.1)])
        boss[f"{name}Upper"].skin(upper, pinstripe, around=136, rows=10)
        fore = arm_surface(15.5, [(-0.1, 8, 8.4, 2.1), (0.02, 12.4, 12.8, 2.2), (0.5, 12, 12.4, 2.2), (0.9, 11, 11.2, 2.2), (0.94, 7, 7, 2.1), (1.04, 6.4, 6.4, 2.1)])
        piece = boss[f"{name}Fore"]
        piece.skin(fore, lambda v: pinstripe(v) if v.z > -13.4 else skin, around=136, rows=16)
        piece.shell(fore, -14.8, -12.8, WHITE, thick=0.8, around=36, rows=2)
        piece.lathe([(0.2, -0.3), (0.9, 0), (0.8, 0.6), (0.2, 0.9)], GOLD, at(*fore.at(side * 1.57, -13.8, 0.8)) @ rot(y=90 * side), 10)
        boss.hand(side, name, skin, 1.24, 1.06, None, 0.9, 0.84)
    return boss


# Lavender honey, and the enchantress the forest listens to.
def lavendra():
    boss = Boss("Lavendra Creme", (11, 0.2, 37.4), 17.5, 16.5, (0, 0, 47), (0, 1.0, 54))
    skin, gown, lilac, violet = rgb(156, 100, 74), rgb(250, 244, 252), rgb(188, 156, 228), rgb(96, 58, 142)
    honey = rgb(250, 190, 74)
    body = lady(20, 14.6)
    chest = boss["Chest"]
    chest.skin(body, lambda v: skin if v.z > 4 else gown, around=56, rows=52)
    # A gown wrapped over the chest, held with gold.
    chest.shell(body, -2, lambda a: 34.4 + 1.2 * math.cos(a * 2) * max(math.cos(a), 0), gown, thick=0.7, around=72, rows=30)
    for side in (-1, 1):
        for k in range(3):
            chest.ribbon(body, [(side * (0.95 - k * 0.12), 33.6 - k * 1.8), (side * 0.2, 27.6 - k * 2.2), (-side * 0.55, 19.6 - k * 1.4)], 1.0, 1.15, mix(gown, lilac, 0.25 + 0.2 * k))
        chest.ribbon(body, [(side * 0.5, 34.4), (side * 0.62, 38), (side * 1.1, 41)], 1.3, 0.8, honey)
    chest.shell(body, 11.4, 16.6, honey, thick=1.3, around=48, rows=3)
    chest.shell(body, 13.2, 14.8, violet, thick=1.7, around=48, rows=2)
    gem(chest, body.at(0, 14, 1.9), 2.5, lilac)
    chest.shell(body, 42.6, 44.8, honey, thick=0.6, around=28, rows=2)
    for k in range(-3, 4):
        gem(chest, body.at(k * 0.2, 40.6 - 0.25 * (9 - k * k), 0.7), 1.0 if k else 1.7, honey if k else lilac)
    boss.stand(
        6.2, 48,
        lambda piece, side, long: piece.skin(arm_surface(long, [(-0.1, 9.6, 10.6, 2.1), (0.05, 11.8, 12.8, 2.1), (0.5, 10, 10.6, 2.1), (1.0, 7.4, 7.8, 2.1), (1.08, 5, 5.4, 2)]), skin, around=28, rows=20),
        lambda piece, side, long: sandal_leg(piece, long, skin, honey),
        lambda piece, side: sandal(piece, 6.0, 13, skin, honey),
    )
    top, low = boss["SkirtTop"], boss["SkirtLow"]
    knee = -boss.thigh
    pleats = lambda deep: [lambda a, z: (0.2 + deep * ease((2 - z) / 26)) * abs(math.sin(a * 8)) ** 0.8]
    hips = Surface([(knee - 4, 0, 1.8, 35, 30, 2.1), (knee + 8, 0, 1.2, 31, 27, 2.1), (-6, 0, 0.7, 27.4, 23, 2.1), (4.6, 0, 0.2, 22.4, 18, 2.1), (11.6, 0, 0, 17.4, 14, 2.1)], pleats(1.3))
    cloth(top, hips, knee - 2, 11.6, gown, lilac, 0.36, TAU - 0.12, 0.8, 128, 26)
    cloth(top, Lifted(hips, 1.0), lambda a: -8 - 15 * ease((math.sin(a / 2 + 0.2)) ** 2), 11.8, lilac, violet, 0.9, TAU - 0.7, 0.8, 128, 16)
    top.ribbon(Lifted(hips, 0.8), [(0.38, 11), (0.38, -4), (0.38, knee)], 1.1, 0.7, honey)
    ground = -boss.leg - 5.4
    train = Surface(
        [(ground, 0, 9, 52, 52, 2.1), (ground + 9, 0, 5.4, 43, 42, 2.1), (knee - 4, 0, 2.2, 34.4, 30, 2.1), (knee + 5, 0, 1.4, 31, 26.6, 2.1)],
        [lambda a, z: (1.2 + 1.4 * ease((knee - z) / 20)) * abs(math.sin(a * 8)) ** 0.8],
    )
    cloth(low, train, ground, knee + 5, lambda v: mix(lilac, gown, ease((v.z - ground) / 18)), lilac, 0.4, TAU - 0.16, 0.8, 144, 22)
    low.shell(train, ground, ground + 1.8, honey, 0.4, TAU - 0.16, 1.3, 144, 2)
    low.ribbon(Lifted(train, 0.4), [(0.42, ground + 1), (0.42, ground + 14), (0.42, knee + 4)], 1.1, 0.8, honey)

    face = lady_face()
    boss.head(face, skin, lambda a: 51.8 + 0.8 * (a / 0.4) ** 2, lambda a: 0.24 * max(0, 1 - (a / 0.28) ** 2), 0.4, 0.8, 0.9)
    lips(boss, face, 51.8, 0.31, rgb(150, 56, 78), 0.6)
    soft_nose(boss, face, 55.2, skin, 0.85)
    anime_eyes(boss, face, 0.44, 59.4, 5.0, 4.8, rgb(150, 96, 206), INK, mix(violet, INK, 0.3), True, 7, 0.22, 0, skin=skin)
    ears(boss, face, 57, skin, honey)
    head, hair = boss["Head"], boss["Hair"]
    boss.pivots["Hair"] = Vector((0, 6, 64))
    dark = mix(violet, INK, 0.25)
    head.shell(face, hairline(66.4, 52, 1.0, 0.35), 73.4, dark, thick=1.7, around=72, rows=22)
    for a, end, drop in ((0.12, 0.8, 60), (0.3, 1.2, 54), (-0.14, -0.7, 61), (-0.34, -1.2, 54)):
        a1 = face.at(end, drop, 1.6)
        head.spike([face.at(a, 71.6, 0.6), face.at((a + end) / 2, 68.8, 3.0), a1, a1 + Vector((0, -0.4, -4))], 2.5, mix(violet, INK, 0.12 if drop > 58 else 0.3), 0.6, 8, fat=0.35)
    # A high bun in a net of gold, and braids that fall from it.
    band = Surface([(69.6, 0, 0, 16.4, 17.6, 2.1), (72, 0, 0.2, 15.4, 16.6, 2.1)])
    head.shell(band, 69.4, 71.2, honey, thick=1.3, around=48, rows=2)
    gem(head, band.at(0, 70.4, 2.2), 2.2, lilac)
    for side in (-1, 1):
        for k in range(4):
            foot = band.at(side * (0.3 + k * 0.32), 71, 1.6)
            head.spike([foot, foot + Vector((side * 1.2, -0.4, 2.0)), foot + Vector((side * 2.8, 0.4, 3.0))], 1.1, honey, 0.4, 6)
    for k in range(3):
        cream(hair, [(0, 4 + k, 70 + k * 4), (3.4 * (1 - k), 6 + k, 74 + k * 3.4), (-3 * (1 - k), 7 + k, 78 + k * 2.4), (0, 9 + k, 81 + k * 1.6)], 7.6 - k, mix(violet, INK, 0.1 * k), 6, 0.8, 0.22, steps=8, power=1.8)
    ring(hair, (0, 6.4, 73.6), 7.0, 0.9, honey, rot(x=-16))
    for k in range(9):
        t = (k - 4) / 4
        x = t * 9.6
        long = 62 - 16 * abs(t) - 5 * (k % 2)
        points = [(x * 0.3, 10, 76), (x * 0.8, 15.4, 68), (x * 1.0, 14.2, 68 - long * 0.4), (x * 1.15, 13, 68 - long * 0.75), (x * 1.3, 14.4, 68 - long)]
        if k % 2:
            braid(hair, points, lambda t: 2.1 * (1 - 0.45 * t), (violet, mix(violet, INK, 0.3), lilac), 7, 7)
            ring(hair, points[3], 2.1, 0.6, honey, sides=10)
            puff(hair, points[4], 1.5, honey, 1.2, 8)
        else:
            hair.spike(points, 3.4, mix(violet, INK, 0.1 + 0.1 * (k % 3)), 0.6, 8, steps=6, fat=0.3)
    lady_arms(boss, skin, (("Upper", -11.6, -8.6, honey), ("Fore", -15.6, -13.6, honey), ("Fore", -13, -12, honey)), 0.96)
    for side, name in SIDES:
        # Sheer sleeves that trail off the arm.
        drape = Surface([(-13, 0, 3.4, 9, 16, 2.1), (-6, 0, 1.4, 10, 12.4, 2.1), (0.4, 0, 0, 9, 9.4, 2.1)])
        cloth(boss[f"{name}Upper"], drape, lambda a: -10.6 + 4 * math.cos(a), 0.2, lilac, violet, thick=0.6, around=44, rows=8)
        boss[f"{name}Upper"].shell(drape, -0.6, 0.8, honey, thick=1.0, around=36, rows=2)
    return boss


def sandal_leg(piece, long, skin, strap):
    form = arm_surface(long, [(-0.08, 5.2, 5.8, 2), (0.03, 7.2, 8, 2.1), (0.32, 7.6, 8.4, 2.1), (0.8, 5, 5.4, 2.1), (1.0, 4.6, 5, 2.1), (1.06, 4, 4.4, 2)])
    piece.skin(form, skin, around=24, rows=18)
    for way in (-1, 1):
        piece.ribbon(form, [(k * way * 1.05, -long * (0.96 - k * 0.09)) for k in range(7)], 0.8, 0.5, strap, steps=5)


def sandal(piece, wide, long, skin, strap, sole=WAFFLE_DARK):
    form = Surface(
        [(-5.2, 0, -long * 0.26, wide, long, 2.4), (-3.4, 0, -long * 0.24, wide * 0.96, long * 0.92, 2.3), (-1.2, 0, -long * 0.08, wide * 0.82, long * 0.62, 2.2), (2, 0, 0, wide * 0.76, wide * 0.86, 2.1)]
    )
    piece.skin(form, skin, around=24, rows=10)
    piece.shell(form, -6, -4.8, sole, thick=0.8, around=28, rows=2)
    piece.ribbon(form, [(-1.3, -4.6), (-0.6, -2.4), (0, -1.9), (0.6, -2.4), (1.3, -4.6)], wide * 0.24, 0.5, strap)
    piece.shell(form, -0.6, 0.9, strap, thick=0.5, around=24, rows=2)


# Hot fudge, and the giant who trained inside a volcano.
def volcano():
    boss = Boss("Volcano Fudge", (24, 0, 41), 18, 17, (0, -1, 53), (0, 0, 60))
    skin, fudge, cloth_color, red = rgb(222, 152, 106), rgb(86, 40, 30), rgb(255, 238, 208), rgb(200, 34, 44)
    lava, caramel = rgb(255, 120, 44), rgb(232, 158, 88)
    body = Surface(
        [
            (-7, 0, 0, 42, 34, 2.2), (3, 0, -1.2, 47, 40, 2.3), (12, 0, -2, 49, 43, 2.3), (22, 0, -1, 48, 38, 2.4),
            (32, 0, 0, 49, 32, 2.5), (40, 0, 0.8, 48, 28, 2.5), (46, 0, 1, 36, 21, 2.3), (50, 0, 0.4, 21, 17, 2.1), (55, 0, -0.6, 17, 16, 2),
        ],
        [bump(0.46, 36, 0.5, 6.6, 2.4, 2.8, 0.7), bump(0, 14, 0.04, 1.2, -1.2, 2, 0.6)],
    )
    chest = boss["Chest"]
    chest.skin(body, skin, around=88, rows=60)
    # A happi coat of cream with fudge running down it.
    class Coat(Surface):
        def at(self, a, z, lift=0.0):
            side = 1 if a >= 0 else -1
            gone = 0.72 + 0.34 * ease((26 - z) / 26) - 0.2 * ease((z - 36) / 12)
            t = (abs(a) - 0.3) / (math.pi - 0.3)
            return Surface.at(self, side * (gone + (math.pi - gone) * t), z, lift)
    coat = Coat([(z, x, y + 0.6, w + 2.4, d + 2, p) for z, x, y, w, d, p in body.rows[:8]])
    cloth(chest, coat, -6, 49, cloth_color, caramel, 0.3, TAU - 0.3 - 1e-4, 1.2, 150, 60)
    for side in (-1, 1):
        chest.ribbon(coat, [(side * 0.34, -5.6), (side * 0.34, 10), (side * 0.34, 28), (side * 0.34, 46)], 3.0, 1.9, red, steps=8)
    chest.shell(body, lambda a: 45 - 1.5 * math.cos(a), 49, cloth_color, 0.5, TAU - 0.5, 3.4, 48, 3)
    melt = Lifted(coat, 1.2)
    chest.shell(melt, drips(31, 17, 13, 0.25, 2), 48, fudge, 0.9, TAU - 0.9, 1.0, 130, 20)
    fluff(chest, [(math.sin(a) * 22, 1.2 - math.cos(a) * 14, 46 - 1.6 * math.cos(a)) for a in (0.86 + k * (TAU - 1.72) / 13 for k in range(14))], 5.0, cloth_color, 0.1, None)
    # Beads as big as cherries.
    for k in range(-7, 8):
        spot = body.at(k * 0.11, 44.6 - 7.6 * (1 - (k / 7) ** 2), 1.4)
        puff(chest, spot, 1.7 if k else 2.6, red if k else GOLD, 1, 10)
    # A rope like a champion's, with a ring and tassels.
    rope = [body.at(k / 24 * TAU, 2.6 - 1.2 * math.cos(k / 24 * TAU), 2.2) for k in range(25)]
    chest.limb(rope, 2.5, red, 18, 2, 1, 3, 12, 3, 0.26)
    ring(chest, body.at(0, -1.6, 3.4), 4.2, 0.95, GOLD, rot(x=90))
    for side in (-1, 1):
        knot = body.at(0.24 * side, -1.4, 3.2)
        puff(chest, knot, 2.2, red, 0.9)
        chest.lathe([(0.6, -13), (2.3, -12.6), (1.7, -6), (1.3, -4.6), (1.9, -3.6), (0.8, -2.4)], red, at(*(knot + Vector((side * 1.8, -0.8, 0)))), 12)
        chest.lathe([(1.7, -5.4), (1.9, -5), (1.7, -4.4)], GOLD, at(*(knot + Vector((side * 1.8, -0.8, 0)))), 12)
    boss.stand(
        11, 32,
        lambda piece, side, long: piece.skin(arm_surface(long, [(-0.2, 18, 20, 2.2), (0.05, 20.4, 22, 2.3), (0.6, 18.4, 19, 2.3), (1.0, 16.4, 16.4, 2.2), (1.14, 11, 11, 2)]), fudge, around=32, rows=16),
        lambda piece, side, long: wrapped_leg(piece, long, skin, cloth_color),
        lambda piece, side: sandal(piece, 13.4, 21, skin, red, WAFFLE),
    )
    top = boss["SkirtTop"]
    knee = -boss.thigh
    flap = Surface([(knee - 4, 0, -0.6, 54, 45, 2.2), (-5, 0, -0.8, 51, 43, 2.2), (3, 0, -1, 49.4, 42, 2.2)], [lambda a, z: 0.8 * math.sin(a * 12) * ease((2 - z) / 14)])
    cloth(top, flap, knee - 2.4, 3, cloth_color, caramel, 0.5, TAU - 0.5, 1.0, 110, 12)
    top.shell(flap, knee - 2.8, knee + 1, red, 0.5, TAU - 0.5, 1.6, 110, 2)
    cloth(top, Lifted(flap, 0.6), drips(-3, 7, 15, 0.7, 2), 3, fudge, fudge, 0.62, TAU - 0.62, 1.0, 130, 8)
    cloth(top, Lifted(flap, 0.8), drips(-6, 9, 5, 0.3, 2), 3, fudge, fudge, -0.42, 0.42, 1.0, 36, 12)

    face = Surface(
        [
            (51, 0, -4.4, 13, 11, 2.3), (54, 0, -4, 18, 17, 2.4), (58.6, 0, -3, 21, 20, 2.5), (63.4, 0, -2.2, 21, 20.4, 2.4),
            (68, 0, -1.6, 19.6, 19.6, 2.3), (72, 0, -1.2, 16.4, 16.6, 2.2), (75, 0, -1, 9, 10, 2.1), (76.4, 0, -1, 3, 3, 2),
        ],
        [bump(0.7, 59.4, 0.42, 3.0, 1.1, 2.3, 0.8), bump(0.4, 66.6, 0.52, 1.2, 0.8, 3, 0.5, tilt=-1.4)],
    )
    # The happiest mouth on the mountain.
    boss.head(face, skin, lambda a: 57 + 2.0 * (a / 0.6) ** 2, lambda a: 2.4 * max(0, 1 - (a / 0.56) ** 2) ** 0.7, 0.66, 0.8, 1.4)
    boss.nose(face, 63.6, 60.6, 4.4, 1.6, skin, 0)
    anime_eyes(boss, face, 0.4, 64.4, 4.0, 2.7, rgb(120, 60, 34), INK, fudge, False, 5, 0.1, 1.2, 0.66, skin=skin)
    ears(boss, face, 61.4, skin, None, 1.55, 1.3)
    head = boss["Head"]
    head.shell(face, hairline(69.4, 60, 1.1, 0.3), 76, fudge, thick=0.9, around=56, rows=14)
    head.shell(face, 67.6, 70, red, thick=1.6, around=48, rows=2)
    # Whipped hair that stands straight up, tied on top.
    for k in range(12):
        a = k / 12 * TAU
        foot = face.at(a, 71.4, -0.2)
        out = Vector((math.sin(a), -math.cos(a) * 0.9, 0))
        head.spike([foot, foot + out * 4 + Vector((0, 0, 4)), foot + out * (8 + 2 * (k % 2)) + Vector((0, 0, 7.6 + 2 * ((k + 1) % 2)))], 3.7, mix(CREAM, WAFFLE, 0.12 * (k % 3)), 0.6, 8, fat=0.3)
    for k in range(7):
        a = k / 7 * TAU + 0.3
        out = Vector((math.sin(a), -math.cos(a), 0))
        foot = Vector((0, -0.6, 75.4)) + out * 2
        head.spike([foot, foot + out * 3 + Vector((0, 0, 5)), foot + out * 5 + Vector((0, 0, 11 + k % 2 * 2))], 3.2, CREAM, 0.6, 8, fat=0.3)
    ring(head, (0, -0.8, 76.6), 3.4, 0.9, red, sides=14)

    for side, name in SIDES:
        upper = arm_surface(18, [(-0.24, 12, 13, 2.3), (-0.06, 18, 19, 2.4), (0.2, 19.4, 19.6, 2.5), (0.65, 16.6, 17, 2.4), (1.0, 14.6, 15, 2.3), (1.12, 9, 9.6, 2.1)], [bump(0, -10, 0.9, 5, 1.0, 2.6, 0.6, False)])
        piece = boss[f"{name}Upper"]
        piece.skin(upper, skin, around=36, rows=26)
        sleeve = Surface([(-9, 0, 0.6, 24, 25, 2.2), (-2, 0, 0.3, 23, 24, 2.3), (4.4, 0, 0, 15, 16, 2.2)])
        cloth(piece, sleeve, drips(-5.6, 3, 9, 0.2), 4.2, cloth_color, caramel, thick=1.1, around=64, rows=10)
        piece.shell(sleeve, drips(-1.6, 5, 7, 0.6, 2), 4.6, fudge, thick=1.9, around=64, rows=8)
        fore = arm_surface(17, [(-0.12, 9, 9.6, 2.1), (0.02, 14.6, 15, 2.3), (0.3, 16.4, 16, 2.4), (0.75, 13, 12.6, 2.3), (1.0, 10.8, 10.4, 2.3), (1.06, 8, 8, 2.1)])
        piece = boss[f"{name}Fore"]
        piece.skin(fore, skin, around=36, rows=24)
        piece.shell(fore, -15.8, -12.4, INK, thick=1.0, around=36, rows=3)
        piece.shell(fore, -14.8, -13.4, GOLD, thick=1.5, around=36, rows=2)
        boss.hand(side, name, skin, 1.62, 1.12, None, 1.1, 0.86)
    return boss


def wrapped_leg(piece, long, skin, wrap_color):
    form = arm_surface(long, [(-0.14, 11, 11, 2), (0.0, 15.4, 15.4, 2.2), (0.4, 16, 16.6, 2.3), (0.85, 12.4, 13, 2.2), (1.0, 12, 12.6, 2.2), (1.1, 10, 10, 2)])
    piece.skin(form, skin, around=32, rows=16)
    for k in range(4):
        z = -long * (0.94 - k * 0.13)
        piece.shell(form, lambda a, z=z: z - 0.8 * math.sin(a), lambda a, z=z: z + 1.6 - 0.8 * math.sin(a), wrap_color, thick=0.7, around=32, rows=2)


# Blueberry cheesecake, and the prince who thinks the sky is his mirror.
def starberry():
    boss = Boss("Starberry Zeusio", (14.4, 0.4, 45), 20.5, 19.5, (0, 0, 55), (0, 1.0, 62))
    skin, navy, lilac, hair_color = rgb(252, 218, 196), rgb(44, 44, 98), rgb(182, 170, 236), rgb(166, 186, 246)
    crust, night = rgb(238, 178, 92), rgb(28, 26, 66)
    body = Surface(
        [
            (-7, 0, 0.4, 22, 18, 2.1), (2, 0, 0.2, 20, 16, 2.2), (11, 0, 0, 17.4, 13.4, 2.2), (21, 0, 0, 20.6, 14.4, 2.3),
            (32, 0, -0.1, 27, 16.6, 2.4), (40, 0, 0.2, 29, 16, 2.4), (46, 0, 0.6, 23.6, 12.4, 2.2), (50, 0, 0.4, 11, 9.6, 2.1), (54, 0, 0, 8.4, 8.6, 2), (58, 0, -0.4, 8.2, 8.4, 2),
        ],
        [bump(0.42, 38, 0.44, 5, 0.7, 3, 0.6)],
    )
    chest = boss["Chest"]
    chest.skin(body, lambda v: skin if v.z > 4 else navy, around=64, rows=60)
    # A fitted coat of blueberry, open in a V.
    def neck(a):
        return 34 + 17 * ease(abs(wrap(a)) / 0.5)
    chest.shell(body, -3, lambda a: min(neck(a), 50), navy, thick=0.8, around=112, rows=44)
    chest.shell(body, lambda a: min(neck(a), 50) - 1.2, lambda a: min(neck(a), 50), GOLD, thick=1.3, around=112, rows=2)
    for side in (-1, 1):
        chest.ribbon(body, [(side * 0.16, 8), (side * 0.3, 20), (side * 0.56, 33)], 0.8, 1.3, GOLD)
        chest.ribbon(body, [(side * 0.62, 8), (side * 0.8, 20), (side * 1.0, 33)], 0.7, 1.2, lilac)
    chest.shell(body, 6.4, 10.4, GOLD, thick=1.6, around=40, rows=2)
    chest.plate(star(4.4), 1.8, GOLD, at(0, -9.4, 8.4), 0.4)
    gem(chest, (0, -10.8, 8.4), 1.5, rgb(120, 150, 255))
    puff(chest, body.at(0, 41, 0.6), 1.2, GOLD, 1)
    chest.limb([body.at(-0.34, 47, 0.4), body.at(-0.16, 43, 0.6), body.at(0, 41.6, 0.7), body.at(0.16, 43, 0.6), body.at(0.34, 47, 0.4)], 0.3, GOLD, 6, 2, 1, 4)
    collar = Surface([(47, 0, 1.4, 20, 15, 2.1), (52, 0, 2.2, 21, 17, 2.1), (57.6, 0, 3.6, 25, 20, 2.1)])
    cloth(chest, collar, 47, lambda a: 57.4 - 5 * max(math.cos(a), 0), navy, lilac, 0.95, TAU - 0.95, 0.9, 56, 10)
    # Whipped cream over the shoulders, all sprinkles.
    fluff(chest, [(math.sin(a) * 18.4, 1.2 - math.cos(a) * 11.4, 43.4 + 1.6 * abs(math.sin(a / 2))) for a in (0.62 + k * (TAU - 1.24) / 16 for k in range(17))], 5.0, WHITE, 0.2)
    fluff(chest, [(math.sin(a) * 15, 1.6 - math.cos(a) * 9, 47.6) for a in (0.9 + k * (TAU - 1.8) / 11 for k in range(12))], 3.9, WHITE, 0.5)
    # A cape with the night in it.
    cape = Surface(
        [(-50, 0, 16, 56, 30, 2.1), (-28, 0, 12, 48, 25, 2.1), (4, 0, 7.6, 40, 20, 2.2), (30, 0, 4, 35, 18, 2.2), (44, 0, 2.4, 31, 15, 2.2)],
        [lambda a, z: (0.3 + 1.9 * ease((30 - z) / 66)) * math.sin(a * 10)],
    )
    boss.pivots["Cape"] = Vector((0, 7, 44))
    back = boss["Cape"]
    cloth(back, cape, -50, 44, lambda v: mix(lilac, night, ease((v.z + 46) / 40)), lilac, 1.75, TAU - 1.75, 1.1, 110, 46)
    back.shell(cape, -50.4, -47, GOLD, 1.75, TAU - 1.75, 1.7, 110, 2)
    for k in range(26):
        a, z = 1.95 + (k * 0.57 % 1) * (TAU - 3.9), -40 + (k * 0.755 % 1) * 74
        spot = cape.at(a, z, 1.3)
        back.plate(star(1.1 + 1.2 * (k * 0.27 % 1)), 0.6, mix(GOLD, WHITE, 0.4 * (k % 3)), at(*spot) @ (-cape.normal(a, z)).to_track_quat("Y", "Z").to_matrix().to_4x4(), 0.12)
    boss.stand(
        6.8, 50,
        lambda piece, side, long: piece.skin(arm_surface(long, [(-0.1, 10, 11, 2.1), (0.05, 12, 13, 2.1), (0.5, 10.6, 11, 2.1), (1.0, 8.6, 9, 2.1), (1.08, 6, 6, 2)]), navy, around=28, rows=18),
        lambda piece, side, long: starry_leg(piece, long, navy, lilac, crust),
        lambda piece, side: shoe(piece, 7.4, 16, night, GOLD, 1.8, GOLD),
    )
    # Panels of waffle cone hang from the belt, one to a side.
    top = boss["SkirtTop"]
    knee = -boss.thigh
    robe = Surface([(knee - 6, 0, 1.6, 36, 30, 2.1), (-8, 0, 0.8, 27, 23, 2.1), (7.4, 0, 0.2, 21, 17, 2.1)], [lambda a, z: 0.7 * math.sin(a * 9) * ease((4 - z) / 20)])
    low_edge = lambda a: knee + 6 - 9 * abs(math.sin(a)) ** 2
    cloth(top, robe, low_edge, 7.4, navy, lilac, 0.72, TAU - 0.72, 0.9, 120, 22)
    top.shell(robe, lambda a: low_edge(a) - 0.4, lambda a: low_edge(a) + 5, crust, 0.72, TAU - 0.72, 1.6, 120, 4)
    for side in (-1, 1):
        waffle(top, robe, knee + 8, 6.4, *sorted((side * 0.74, side * 1.12)), 0.17, 5.4, 1.5, around=20)
        spot = robe.at(side * 1.5, knee + 6, 2)
        top.plate(star(3.0), 1.2, GOLD, at(*spot) @ rot(z=90 * side), 0.3)

    face = Surface(
        [
            (54.4, 0, -4.8, 3.4, 3.6, 2), (56.2, 0, -4.2, 7.6, 8, 2.1), (59.6, 0, -2.8, 12.8, 13, 2.2), (64, 0, -1.4, 16, 16.2, 2.3),
            (69, 0, -0.6, 17, 17.8, 2.3), (74, 0, -0.2, 16.4, 17.4, 2.2), (77.8, 0, 0.2, 12.4, 13.6, 2.1), (80.2, 0, 0.4, 6, 7, 2), (81, 0, 0.4, 2, 2, 2),
        ]
    )
    boss.head(face, skin, lambda a: 59.6 + 1.0 * (a / 0.4) ** 2 + 0.8 * a, lambda a: 0.34 * max(0, 1 - (a / 0.3) ** 2), 0.42, 0.8, 0.9)
    lips(boss, face, 59.6, 0.28, mix(skin, rgb(206, 120, 116), 0.55), 0.8, 0.25)
    soft_nose(boss, face, 63, skin, 0.85)
    anime_eyes(boss, face, 0.43, 67.2, 4.8, 4.4, rgb(84, 132, 246), rgb(60, 58, 120), mix(hair_color, navy, 0.5), True, 5, 0.16, 0, 0.6, skin=skin)
    ears(boss, face, 64.8, skin)
    head, hair = boss["Head"], boss["Hair"]
    boss.pivots["Hair"] = Vector((0, 5, 70))
    shades = [mix(hair_color, c, k) for c, k in ((WHITE, 0.0), (lilac, 0.6), (WHITE, 0.35), (navy, 0.18))]
    head.shell(face, hairline(74.6, 60, 1.0, 0.35), 81, hair_color, thick=1.7, around=72, rows=22)
    for k, (a, end, drop) in enumerate(((0.12, 0.34, 72.6), (0.3, 0.92, 66), (0.5, 1.3, 58), (-0.04, -0.2, 72.4), (-0.24, -0.86, 66), (-0.46, -1.22, 58), (-0.6, -1.45, 55))):
        a1 = face.at(end, drop, 2.0)
        head.spike([face.at(a, 79.6, 0.6), face.at((a + end) / 2, 76.4, 3.6), a1, a1 + Vector((math.copysign(1.4, end), -0.6, -2.4))], 2.4, shades[k % 4], 0.55, 8, fat=0.35)
    # Long hair blown to one side, even indoors.
    for k in range(13):
        a = 1.15 + k * (TAU - 2.3) / 12
        foot = face.at(a, 75 - 3 * (k % 2), 0.4)
        out = Vector((math.sin(a), -math.cos(a) * 0.8, 0))
        long = 34 + 9 * ((k * 0.618) % 1)
        blow = 5 + 5 * ((k * 0.755) % 1)
        hair.spike(
            [foot, foot + out * 5 + Vector((0, 0.8, -long * 0.22)), foot + out * 5.4 + Vector((blow * 0.3, 2, -long * 0.5)), foot + out * 5 + Vector((blow, 3.4, -long * 0.78)), foot + out * 6 + Vector((blow * 2.2, 3.4, -long * 0.96))],
            3.3, shades[k % 4], 0.6, 8, steps=5, fat=0.3,
        )
    band = Surface([(76.6, 0, 0, 16.6, 17.6, 2.1), (80.6, 0, 0.2, 16, 17, 2.1)])
    crown(head, band, 77, 79.6, 9, 8.4, (rgb(120, 150, 255), lilac))
    head.plate(star(2.9), 1.3, WHITE, at(*band.at(0, 78.6, 2.2)), 0.25)

    for side, name in SIDES:
        upper = arm_surface(20.5, [(-0.12, 7, 7.6, 2.1), (-0.02, 10.4, 11, 2.2), (0.25, 10, 10.6, 2.2), (0.7, 8.4, 9, 2.2), (1.0, 8, 8.4, 2.1), (1.08, 5, 5.6, 2)])
        boss[f"{name}Upper"].skin(upper, navy, around=28, rows=22)
        boss[f"{name}Upper"].shell(upper, -15.4, -13.6, GOLD, thick=0.7, around=28, rows=2)
        fore = arm_surface(19.5, [(-0.07, 5.4, 5.8, 2), (0.02, 7.6, 8, 2.1), (0.4, 7.4, 7.8, 2.1), (0.8, 5.8, 6, 2.1), (1.0, 5, 5.2, 2.1), (1.05, 4.4, 4.4, 2)])
        piece = boss[f"{name}Fore"]
        piece.skin(fore, lambda v: navy if v.z > -14 else skin, around=28, rows=24)
        cuff = Surface([(-15.6, 0, 0.6, 13, 14, 2.1), (-7, 0, 0, 9, 9.4, 2.1)])
        cloth(piece, cuff, lambda a: -14.6 + 1.6 * math.cos(a), -7, crust, lilac, thick=0.8, around=36, rows=6)
        piece.shell(cuff, lambda a: -15 + 1.6 * math.cos(a), lambda a: -13.6 + 1.6 * math.cos(a), GOLD, thick=1.2, around=36, rows=2)
        piece.shell(fore, -18.4, -16.8, GOLD, thick=0.7, around=24, rows=2)
        boss.hand(side, name, skin, 0.92, 0.76, None, 0.55, 1.3)
    return boss


def starry_leg(piece, long, top, low, trim):
    form = arm_surface(long, [(-0.08, 6, 6, 2), (0.0, 8.6, 9, 2.1), (0.3, 9.6, 10.4, 2.1), (0.75, 11, 12.4, 2.1), (1.02, 12.6, 14.4, 2.1)])
    piece.skin(form, lambda v: mix(low, top, ease((v.z + long) / long * 1.1)), around=32, rows=20)
    piece.shell(form, -long * 1.02, -long * 0.95, trim, thick=0.8, around=32, rows=2)
    for side in (-1, 1):
        spot = form.at(side * 1.4, -long * 0.72, 0.6)
        piece.plate(star(1.9), 0.8, trim, at(*spot) @ rot(z=80 * side), 0.2)


BOSSES = {
    "SundaeSummit": queen,
    "SunnyPier": captain,
    "SanFrancisco": minti,
    "StorybookForest": lavendra,
    "MountKaboom": volcano,
    "StarfallSteps": starberry,
}
