"""The six bosses. Each one is a flavor with a body, a face, and clothes of its own.

Everything on the chest and the head is placed where it stands. Arms hang straight
down from their own joint, and the game bends them.
"""

import math

from kit import TAU, Piece, Surface, at, bump, drips, ease, mix, oval, rgb, rot, wrap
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

    def __getitem__(self, name):
        if name not in self.pieces:
            self.pieces[name] = Piece(name)
        return self.pieces[name]

    def head(self, face, skin, line, gap, jaw=1.35, teeth=9, fangs=(), tooth=CREAM, long=2.2):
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
        for row, piece, way in ((0, head, -1), (1, chin, 1)):
            for i in range(teeth):
                a = (i - (teeth - 1) / 2) * jaw * 1.35 / teeth
                size = long * (1.75 if (row, abs(i - (teeth - 1) / 2)) in fangs else 1)
                sharp = 0.22 if (row, abs(i - (teeth - 1) / 2)) in fangs else 0.8
                z = top(a) + 0.5 if way < 0 else under(a) - 0.5
                spot = face.at(a, z, -1.25)
                w = face.row(z)[3] * jaw * 0.6 / teeth
                turn = at(*spot) @ rot(z=math.degrees(a))
                outline = [(-w / 2, 0), (w / 2, 0), (w / 2 * sharp, way * size), (-w / 2 * sharp, way * size)]
                piece.plate(outline if way > 0 else outline[::-1], 1.0, tooth, turn, 0.18)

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


# Mint chip, and the grump: squat, hunched, and all jagged edges.
def grumble():
    boss = Boss("Grumblemint", (23, 1, 34), 17, 18, (0, -6, 42), (0, -7, 46))
    mint, pale, deep = rgb(112, 206, 166), rgb(186, 240, 214), rgb(54, 142, 118)
    skin = swirled(mint, pale, 0.42)
    body = Surface(
        [
            (-6, 0, 0, 46, 36, 2.3), (4, 0, 0, 42, 33, 2.4), (13, 0, 0, 41, 32, 2.6), (24, 0, 1, 46, 33, 2.8),
            (33, 0, 3, 48, 32, 2.7), (40, 0, 4, 38, 27, 2.4), (45, 0, 3, 24, 20, 2.2), (48, 0, 1, 12, 12, 2),
        ],
        [
            bump(0.42, 28, 0.44, 7.5, 3.2, 3.2, 0.42),
            bump(0.2, 14, 0.2, 3.6, 1.6, 3.2, 0.5), bump(0.2, 21, 0.2, 3.0, 1.6, 3.2, 0.5),
            bump(1.05, 19, 0.34, 8, 1.9, 2.4, 0.6, tilt=5),
        ],
        0.35,
    )
    chest = boss["Chest"]
    chest.skin(body, skin, around=88, rows=66)
    # A mantle of dark chocolate, broken along its edge.
    def ragged(a):
        k = (a / TAU + 0.5) * 17
        return 33.5 - 5.2 * abs((k % 1) - 0.5) * 2 * (0.5 + (math.floor(k) * 0.618) % 1) - 2.5 * math.cos(a)
    chest.shell(body, ragged, 45.5, FUDGE, thick=2.0, around=102, rows=12)
    for i in range(9):
        a = math.pi + (i - 4) * 0.33
        z = 41 - abs(i - 4) * 1.5
        foot = body.at(a, z, 0.4)
        out = Vector((math.sin(a), -math.cos(a), 0.9)).normalized()
        chest.spike([foot, foot + out * 6, foot + out * (13 - abs(i - 4)) + Vector((0, 0, 3))], 3.1, mix(FUDGE, deep, 0.12), 0.45, 6)
    waffle(chest, body, 5, 11, -math.pi, math.pi, TAU / 26, 5.2, 1.5, around=96)
    chest.box((11, 3, 9.5), GOLD, at(0, -18.4, 8), 0.9)
    chest.box((7, 3, 5.6), FUDGE, at(0, -19.3, 8), 0.7)
    chest.shell(body, drips(-5, 6, 15, 0.3), 5.2, FUDGE, thick=1.2, around=120, rows=8)

    face = Surface(
        [
            (37, 0, -13, 9, 8, 2.2), (39.5, 0, -14, 15, 13, 2.8), (43.5, 0, -14, 18.5, 16, 3.0), (48, 0, -13, 19, 17, 2.7),
            (52, 0, -12, 18, 17, 2.6), (56, 0, -11, 14, 14, 2.3), (58.5, 0, -10, 7, 8, 2),
        ],
        [
            bump(0.4, 50.4, 0.34, 1.9, -1.6, 2.4, 0.6),
            bump(0.36, 53.0, 0.5, 1.5, 1.6, 3, 0.5, tilt=-2.6),
            bump(0.78, 47.6, 0.32, 2.4, 0.7, 2.4, 0.9, tilt=3),
        ],
    )
    boss.head(face, skin, lambda a: 44.4 - 1.9 * (a / 1.1) ** 2, lambda a: 0.5 + 0.5 * math.cos(a), 1.2, 9, {(1, 3)}, long=1.9)
    boss.nose(face, 51, 46.6, 5.4, 2.4, mint, 0.6)
    boss.eyes(face, 0.4, 50.2, [(-2.0, -1.0), (0.4, -1.3), (2.2, -0.4), (2.4, 0.7), (-0.2, 0.5), (-2.3, -0.4)][::1], rgb(255, 214, 70), (0.9, 1.7), 0, lift=0.4)
    head = boss["Head"]
    for side in (-1, 1):
        # Brows like slabs of broken chocolate, right down over the eyes.
        a = face.at(0.42 * side, 52.6, 1.1)
        head.plate([(-4.6, -1.5), (3.6, -0.4), (5.6, 2.8), (2.4, 2.2), (0.6, 3.2), (-4.2, 1.1)][:: 1] if side > 0 else [(4.6, -1.5), (4.2, 1.1), (-0.6, 3.2), (-2.4, 2.2), (-5.6, 2.8), (-3.6, -0.4)], 2.6, FUDGE, at(*a) @ rot(x=-8, z=22 * side), 0.45)
        for k in range(5):
            # Hair swept back into spikes.
            foot = face.at((0.5 + k * 0.36) * side, 54.5 - k * 1.4, -1.2)
            out = Vector((side * (0.45 + k * 0.12), 0.75, 1.05 - k * 0.24)).normalized()
            head.spike([foot, foot + out * 6 + Vector((0, -1.0, 1)), foot + out * (14.5 - k * 1.3)], 3.2, mix(deep, pale, 0.1 + 0.12 * (k % 2)), 0.6, 6)
    for k in range(3):
        foot = face.at((k - 1) * 0.36, 56.4, -1.4)
        head.spike([foot, foot + Vector(((k - 1) * 1.6, 2, 6)), foot + Vector(((k - 1) * 4, 10, 11 + 2 * (k == 1)))], 3.0, mix(deep, pale, 0.2), 0.6, 6)
    # The beard is icicles of mint, longest in the middle.
    jaw = boss["Jaw"]
    for row, count, long, low in ((0, 9, 13, 40.6), (1, 6, 9, 42.0)):
        for i in range(count):
            t = (i - (count - 1) / 2) / ((count - 1) / 2)
            a = t * (1.12 if row == 0 else 0.86)
            foot = face.at(a, low + abs(t) * 2.4, -0.3)
            size = long * (1 - 0.45 * abs(t))
            out = Vector((math.sin(a) * 0.55, -math.cos(a) * 0.5, -1)).normalized()
            jaw.spike([foot, foot + out * size * 0.5 + Vector((0, -0.8, 0)), foot + out * size + Vector((t * 1.2, 1.4, 0))], 2.5 - 0.5 * row, mix(deep, pale, 0.18 + 0.5 * row + 0.1 * (i % 2)), 0.62, 6)

    for side, name in SIDES:
        upper = arm_surface(17, [(-0.22, 9, 10, 2.2), (-0.05, 17, 17, 2.4), (0.2, 19, 18, 2.5), (0.6, 15.5, 16, 2.5), (1.0, 12.5, 13, 2.4), (1.14, 7, 8, 2.2)], [bump(0, -9, 1.0, 5.5, 1.6, 2.5, 0.5), bump(math.pi, -9, 0.9, 6, 1.4, 2.5, 0.5)], 0.5)
        boss[f"{name}Upper"].skin(upper, skin, around=40, rows=30)
        plate = boss[f"{name}Upper"]
        plate.shell(upper, lambda a: -3.6 - 3.2 * abs(((a / TAU * 9) % 1) - 0.5) * 2, 3.4, FUDGE, thick=1.6, around=72, rows=8)
        for k in range(3):
            a = side * (math.pi / 2) + (k - 1) * 0.7
            foot = upper.at(a, 0.6, 1.0)
            out = Vector((math.sin(a), -math.cos(a), 0.7)).normalized()
            plate.spike([foot, foot + out * 4, foot + out * 8 + Vector((0, 0, 2))], 2.4, mix(FUDGE, deep, 0.12), 0.5, 6)
        fore = arm_surface(18, [(-0.14, 8, 9, 2.2), (0.0, 13, 13, 2.4), (0.3, 18, 17, 2.6), (0.7, 16, 15, 2.8), (1.0, 12.5, 11.5, 2.8), (1.08, 9, 8, 2.4)], [bump(side * 1.2, -5.5, 0.8, 5, 1.2, 2.5, 0.5)], 0.5)
        boss[f"{name}Fore"].skin(fore, skin, around=40, rows=30)
        waffle(boss[f"{name}Fore"], fore, -16.6, -8.6, -math.pi, math.pi, TAU / 14, 4.0, 1.3, around=48)
        for edge in (-17.0, -8.4):
            boss[f"{name}Fore"].shell(fore, edge - 0.9, edge + 0.9, FUDGE, thick=2.2, around=40, rows=3)
        boss.hand(side, name, mint, 1.75, 1.15, FUDGE, 1.0, 0.86)
    return boss


# Blue raspberry, and the showman of a captain: tall, long coat, big hat.
def brainfreeze():
    boss = Boss("Captain Brainfreeze", (17.5, 1, 49), 21, 20, (0, -1, 57), (0, -2.5, 63.5))
    ice, frost, navy = rgb(112, 204, 246), rgb(206, 242, 255), rgb(28, 44, 104)
    lining, sash = rgb(226, 58, 92), rgb(214, 40, 70)
    skin = swirled(ice, frost, 0.5, 2)
    body = Surface(
        [
            (-6, 0, 0, 34, 27, 2.2), (6, 0, 0, 25, 20, 2.3), (15, 0, 0, 21, 16.5, 2.4), (24, 0, 0, 23, 17, 2.5),
            (36, 0, 0, 32, 20, 2.6), (46, 0, 0.5, 34, 20, 2.6), (52, 0, 0.5, 26, 16, 2.4), (56, 0, 0, 11, 11, 2), (62, 0, -0.5, 9, 9, 2),
        ],
        [bump(0.42, 43, 0.5, 6, 0.7, 3.4, 0.6)],
    )
    chest = boss["Chest"]
    chest.skin(body, lambda v: skin(v) if v.z > 49 else mix(CREAM, rgb(236, 214, 190), 0.5 + 0.5 * math.sin(v.x * 1.5)), around=80, rows=66)
    # The coat hangs open, flares at the hem, and stands up behind the head.
    coat = Surface(
        [
            (-7, 0, 3, 56, 46, 2.1), (4, 0, 1.5, 40, 33, 2.2), (14, 0, 0.4, 26, 21, 2.4), (24, 0, 0.2, 27, 21, 2.5),
            (36, 0, 0.2, 35.5, 23.5, 2.6), (46, 0, 0.6, 37.5, 23.5, 2.7), (51, 0, 0.6, 31, 20, 2.5), (54, 0, 0.4, 21, 16, 2.3),
        ],
        [lambda a, z: 2.6 * ease((13 - z) / 18) * math.sin(a * 9)],
    )
    def opening(z):
        return 0.36 + 0.42 * ease(abs(z - 18) / 26)
    class Coat(Surface):
        def at(self, a, z, lift=0.0):
            # Pull the front edges apart where the coat opens wide.
            side = 1 if a >= 0 else -1
            t = (abs(a) - 0.36) / (math.pi - 0.36)
            return Surface.at(self, side * (opening(z) + (math.pi - opening(z)) * t), z, lift)
    coat = Coat(coat.rows, coat.bumps)
    chest.shell(coat, -7, 54, navy, 0.36, TAU - 0.36 - 1e-4, 1.5, 120, 60)
    for side in (-1, 1):
        chest.ribbon(coat, [(side * 0.4, -6.6), (side * 0.4, 8), (side * 0.4, 20), (side * 0.4, 34), (side * 0.4, 50)], 1.7, 1.9, GOLD, steps=8)
        # Lapels folded back to show the lining.
        chest.shell(coat, lambda a: 26 + (abs(wrap(a)) - 0.42) * 12, lambda a: 52 - (abs(wrap(a)) - 0.42) * 9, lining, *(sorted((side * 0.45, side * 1.0))), 2.7, 14, 16)
        for k in range(5):
            foot = coat.at(side * 0.62, 4 + k * 6.2 if k < 3 else 4 + k * 6.2, 1.4)
            turn = coat.normal(side * 0.62, 4 + k * 6.2)
            chest.lathe([(0.2, -0.2), (1.5, 0), (1.5, 0.7), (0.9, 1.1)], GOLD, at(*foot) @ turn.to_track_quat("Z", "Y").to_matrix().to_4x4(), 12)
    chest.shell(Surface([(52, 0, 1.5, 25, 19, 2.3), (57, 0, 2.2, 27, 20, 2.3), (63, 0, 3.4, 33, 23, 2.2)]), lambda a: 52, lambda a: 63.5 - 6.5 * math.cos(a) ** 2 * (1 if math.cos(a) > 0 else 0.1), navy, 0.75, TAU - 0.75, 1.3, 72, 14)
    chest.shell(Surface([(52, 0, 1.5, 22.6, 16.6, 2.3), (57, 0, 2.2, 24.6, 17.6, 2.3), (63, 0, 3.4, 30.6, 20.6, 2.2)]), 52, lambda a: 63 - 6.5 * math.cos(a) ** 2 * (1 if math.cos(a) > 0 else 0.1), lining, 0.8, TAU - 0.8, 0.4, 72, 10)
    chest.shell(body, 13, 20, sash, thick=1.3, around=72, rows=6)
    chest.shell(body, 14.6, 18.2, FUDGE, thick=2.0, around=72, rows=4)
    chest.box((8, 2.4, 6.4), GOLD, at(0, -10.6, 16.4), 0.7)
    chest.box((4.6, 2.4, 3.4), FUDGE, at(0, -11.2, 16.4), 0.5)
    for k in range(6):
        # Laces down an open shirt.
        for way in (-1, 1):
            chest.ribbon(body, [(-0.2 * way, 26 + k * 3.6), (0.2 * way, 29 + k * 3.6)], 0.7, 0.55, FUDGE)

    face = Surface(
        [
            (57, 0, -4.6, 5, 5, 2.2), (59.5, 0, -4.2, 9, 9, 2.4), (63, 0, -3, 12.4, 13, 2.6), (67, 0, -2.4, 14, 14.6, 2.6),
            (71, 0, -2, 14.2, 15, 2.5), (75, 0, -1.6, 12.6, 13.6, 2.3), (78, 0, -1.4, 7, 8, 2),
        ],
        [bump(0.42, 69.6, 0.36, 1.9, -1.3, 2.4, 0.6), bump(0.4, 71.9, 0.46, 1.0, 0.9, 3, 0.5, tilt=-1.4), bump(0.72, 66.6, 0.26, 2.4, 0.9, 2.4, 0.6, tilt=3)],
    )
    # A grin that climbs one cheek.
    boss.head(face, skin, lambda a: 62.7 + 1.0 * (a / 1.1) ** 2 + 0.7 * math.sin(a), lambda a: 0.35 + 0.9 * max(0, math.cos(a * 1.35)), 1.15, 9, {(0, 3)}, long=1.5)
    boss.nose(face, 70, 65.2, 3.2, 3.4, ice, 1.0)
    almond = [(-2.0, -0.7), (0, -1.1), (1.8, -0.4), (2.6, 0.9), (0.6, 1.0), (-1.4, 0.4)]
    boss.eyes(face, 0.42, 69.6, almond, rgb(170, 255, 255), (0.8, 1.7), 0, "Left", 0.35)
    head = boss["Head"]
    head.decal(face, -0.42, 69.6, oval(5.6, 5.2, 18, 2.6), FUDGE, 1.0, 0.5)
    head.ribbon(face, [(-0.75, 70.6), (-1.6, 72.6), (-2.7, 73.4), (-math.pi - 0.4, 73.2)], 0.9, 0.5, FUDGE)
    head.ribbon(face, [(-0.15, 71), (0.5, 73.6), (1.2, 74.2)], 0.9, 0.5, FUDGE)
    for side in (-1, 1):
        a = face.at(0.44 * side, 72.2, 0.5)
        lift = 0.9 if side > 0 else 0
        head.spike([a + Vector((-2.8 * side, -0.3, -0.5)), a + Vector((0.6 * side, -0.6, 0.9 + lift)), a + Vector((4.4 * side, 1.0, 1.6 + lift))], 1.05, navy, 0.7, 6)
        # A mustache piped to two points.
        root = face.at(0.1 * side, 64.7, 0.6)
        cream(head, [root, root + Vector((3.4 * side, -0.8, -0.9)), root + Vector((6.8 * side, 0.6, 0.6)), root + Vector((8.6 * side, 1.2, 3.8))], 1.5, frost, 5, 1.2, 0.3)
        for k in range(4):
            # Long hair in ropes of slush.
            a = (1.35 + k * 0.42) * side
            foot = face.at(a, 72, -0.2)
            out = Vector((math.sin(a), -math.cos(a), 0))
            cream(head, [foot, foot + out * 3.2 + Vector((0, 0, -6)), foot + out * 2.6 + Vector((0, 0, -13)), foot + out * 5 + Vector((0, 0, -19 + k))], 1.9, mix(navy, ice, 0.35 + 0.2 * (k % 2)), 5, 2.6, 0.3)
    jaw = boss["Jaw"]
    for x, long in ((0, 13), (-2.3, 9.5), (2.3, 9.5)):
        foot = face.at(x * 0.16, 59.6, -0.4)
        cream(jaw, [foot, foot + Vector((x * 0.3, -1.6, -long * 0.4)), foot + Vector((x * 0.8, -0.8, -long * 0.75)), foot + Vector((x * 0.7, -1.4, -long))], 1.9, mix(navy, ice, 0.55), 5, 2.4, 0.3)
        jaw.lathe([(1.4, -0.7), (1.6, 0), (1.4, 0.7)], GOLD, at(*(foot + Vector((x * 0.7, -1.2, -long * 0.6)))), 12)
    # The hat: a crown, and a brim folded up into three corners.
    crown = Surface([(73.4, 0, -1.4, 17, 18, 2.2), (77, 0, -1.2, 16.4, 17, 2.3), (82, 0, -0.8, 15, 15, 2.5), (84, 0, -0.6, 11, 11, 2.4)])
    head.skin(crown, navy, around=48, rows=16)
    head.shell(crown, 74.4, 77.4, sash, thick=0.7, around=48, rows=3)
    points, under = [], []
    for r in range(9):
        t = r / 8
        row, back = [], []
        for c in range(72):
            a = c / 72 * TAU
            corner = max(math.cos((a - TAU / 6) * 3 + math.pi / 2 + math.pi / 2) , 0)
            corner = (0.5 + 0.5 * math.cos(3 * a)) ** 1.6
            reach = 8.4 + t * (7.6 + 7.4 * corner)
            rise = 73.6 + (t**1.7) * (8.6 * (1 - corner) + 1.8)
            spot = Vector((math.sin(a) * reach, -1.4 - math.cos(a) * reach, rise))
            row.append(spot)
            back.append(spot + Vector((0, 0, 1.0)))
        points.append(row)
        under.append(back)
    head.grid(points, navy, True)
    head.grid(under, mix(navy, ice, 0.12), True, flip=True)
    rim = [points[-1][c].lerp(under[-1][c], 0.5) for c in range(72)]
    head.limb(rim + rim[:3], 0.95, GOLD, 8, 2, 1, 1)
    # A scoop crossed with two wafer sticks for a badge.
    badge = Vector((0, -11.2, 82.4))
    for turn in (-42, 42):
        head.box((1.3, 1.0, 9), WAFFLE, at(*badge) @ rot(x=14) @ rot(y=turn), 0.3)
    head.lathe([(0.3, -1.6), (2.4, -1.4), (3.2, 0), (2.5, 2.2), (0.3, 3.2)], CREAM, at(0, -12.0, 82.6), 16)
    for x in (-1.1, 1.1):
        head.box((1.1, 0.8, 1.3), INK, at(x, -14.9, 83.2), 0.25)
    # A plume of blue ice pops.
    for k in range(6):
        foot = Vector((7.4, 0.5 + k * 0.8, 77 + k * 0.6))
        head.spike([foot, foot + Vector((5.5 + k * 0.6, 3 + k, 8 - k * 0.2)), foot + Vector((9 + k * 2.2, 8 + k * 2.4, 13 - k * 2.6))], 1.9, mix(lining, CREAM, 0.12 * k), 0.4, 6)

    for side, name in SIDES:
        upper = arm_surface(21, [(-0.14, 8, 9, 2.2), (-0.03, 13, 14, 2.4), (0.15, 14, 14.5, 2.5), (0.6, 11.5, 12, 2.4), (1.0, 11, 11.5, 2.3), (1.08, 7, 8, 2.2)])
        piece = boss[f"{name}Upper"]
        piece.skin(upper, navy, around=36, rows=24)
        # Gold epaulettes with a fringe.
        piece.shell(upper, -1.6, 2.4, GOLD, thick=1.6, around=36, rows=6)
        for k in range(16):
            foot = upper.at(k / 16 * TAU, -1.0, 1.2)
            piece.limb([foot, foot + Vector((0, 0, -4.2))], lambda t: 0.85 - 0.3 * t, mix(GOLD, WAFFLE_DARK, 0.25 * (k % 2)), 6, 2, 1, 2)
        fore = arm_surface(20, [(-0.08, 7, 8, 2.2), (0.02, 11, 11.5, 2.3), (0.5, 10.6, 11, 2.4), (0.78, 11.5, 12, 2.4), (1.0, 12, 12.5, 2.4)])
        piece = boss[f"{name}Fore"]
        piece.skin(fore, navy, around=36, rows=22)
        cuff = Surface([(-20.4, 0, 0, 18, 18.5, 2.3), (-15, 0, 0, 15.4, 16, 2.3), (-11, 0, 0, 13, 13.6, 2.3)])
        piece.shell(cuff, -20.4, -11, lining, thick=1.0, around=40, rows=8)
        piece.shell(cuff, -20.8, -19, GOLD, thick=1.6, around=40, rows=2)
        piece.shell(cuff, -11.6, -10.2, GOLD, thick=1.4, around=40, rows=2)
        for k in range(3):
            foot = cuff.at(side * 1.57 + (k - 1) * 0.4, -15, 1.0)
            piece.lathe([(1.1, -0.4), (1.2, 0.4), (0.6, 0.9)], GOLD, at(*foot) @ rot(y=90), 10)
        for k in range(10):
            # Lace of cream under the cuff.
            a = k / 10 * TAU
            piece.spike([cuff.at(a, -19.6, -2.2), cuff.at(a, -20.4, -1.8) + Vector((0, 0, -1.2)), cuff.at(a, -20.4, -1.4) + Vector((0, 0, -3.4))], 2.4, CREAM, 0.7, 6)
    boss.hand(-1, "Right", ice, 1.2, 0.95, None, 0.75, 1.1)
    # The other hand is a hook of ice.
    hook = boss["LeftHand"]
    hook.lathe([(3.6, 1.6), (4.2, 0), (4.2, -1.8), (2.4, -3.4), (1.7, -5.4)][::-1], GOLD, None, 16)
    ring = [Vector((0, 0, -4)), Vector((0, 0, -9)), Vector((0.4, 2.4, -14)), Vector((0.8, 7.4, -15.8)), Vector((0.8, 11.6, -13)), Vector((0.6, 12.6, -8))]
    hook.limb(ring, lambda t: 1.75 * (1 - max(0, (t - 0.45) / 0.55) ** 1.5) + 0.04, frost, 8, 2, 1, 6)
    return boss


# Chocolate, vanilla, and strawberry, and the cold genius: thin, sharp, and neat.
def neapolitan():
    boss = Boss("Count Neapolitan", (14.5, 0.5, 56), 24, 23, (0, 0, 63), (0, -1.6, 70))
    cocoa, vanilla, berry = rgb(74, 42, 38), rgb(255, 238, 204), rgb(240, 120, 152)
    pale = rgb(255, 226, 210)
    body = Surface(
        [
            (-6, 0, 0, 24, 19, 2.3), (6, 0, 0, 18, 14, 2.4), (18, 0, 0, 15.4, 12, 2.5), (30, 0, 0, 18, 13, 2.6),
            (44, 0, 0, 25, 15.6, 2.8), (54, 0, 0.3, 28, 15, 2.9), (59, 0, 0.4, 19, 12.4, 2.5), (62, 0, 0.2, 8, 8, 2), (68, 0, -0.4, 7, 7.2, 2),
        ],
        [bump(0.42, 49, 0.4, 7, 0.8, 3, 0.5)],
    )
    chest = boss["Chest"]
    chest.skin(body, lambda v: pale if v.z > 61 else vanilla, around=72, rows=66)
    class Coat(Surface):
        def at(self, a, z, lift=0.0):
            side = 1 if a >= 0 else -1
            gone = 0.14 + 0.9 * ease((22 - z) / 24) + 0.4 * ease((z - 24) / 30)
            t = (abs(a) - 0.3) / (math.pi - 0.3)
            return Surface.at(self, side * (gone + (math.pi - gone) * t), z, lift)
    coat = Coat(
        [
            (-7, 0, 5, 40, 34, 2.1), (4, 0, 2.6, 28, 22, 2.2), (17, 0, 0.3, 17.6, 14, 2.5), (30, 0, 0.1, 20.4, 15.4, 2.6),
            (44, 0, 0.1, 27.8, 18, 2.8), (54, 0, 0.4, 31, 17.6, 3.0), (58.6, 0, 0.5, 23, 15, 2.7), (60.5, 0, 0.5, 15, 12, 2.4),
        ],
        [lambda a, z: 1.6 * ease((14 - z) / 18) * math.sin(a * 7)],
    )
    # Three bands of flavor, with a crisp edge where they meet.
    def bands(v):
        z = v.z + math.sin(math.atan2(v.x, -v.y) * 5) * 1.3
        return cocoa if z > 37 else vanilla if z > 18 else berry
    chest.shell(coat, -7, 60.4, bands, 0.3, TAU - 0.3 - 1e-4, 1.3, 120, 90)
    for side in (-1, 1):
        chest.shell(coat, lambda a: 27 + (abs(wrap(a)) - 0.32) * 10, lambda a: 59.5 - 5 * ease((abs(wrap(a)) - 0.5) / 0.4), berry, *sorted((side * 0.33, side * 0.86)), 2.4, 14, 20)
        chest.ribbon(coat, [(side * 0.34, -6.4), (side * 0.34, 6), (side * 0.34, 18), (side * 0.34, 27)], 1.0, 1.6, cocoa, steps=8)
        # High points on the shoulders.
        foot = coat.at(side * 1.57, 56, -1)
        chest.spike([foot + Vector((-4 * side, 0, 0)), foot + Vector((2.4 * side, 0, 3.2)), foot + Vector((8.4 * side, 0.6, 8.6))], 4.6, cocoa, 1.3, 8, front=(0, -1, 0))
    for k in range(5):
        spot = body.at(0, 23 + k * 5.2, 0)
        chest.lathe([(0.9, -0.3), (1.0, 0.4), (0.4, 0.9)], cocoa, at(*spot) @ rot(x=90), 12)
    chest.shell(Surface([(58, 0, 1, 15, 13, 2.3), (64, 0, 1.8, 18, 15.6, 2.3), (71, 0, 3.4, 25, 20, 2.2)]), 58, lambda a: 71 - 7 * max(math.cos(a), 0), cocoa, 0.6, TAU - 0.6, 1.1, 64, 14)
    chest.shell(Surface([(58, 0, 1, 13, 11, 2.3), (64, 0, 1.8, 16, 13.6, 2.3), (71, 0, 3.4, 23, 18, 2.2)]), 58, lambda a: 70.6 - 7 * max(math.cos(a), 0), berry, 0.64, TAU - 0.64, 0.4, 64, 10)
    # A cravat of strawberry with a cherry pin.
    chest.plate([(0, -9), (3.4, -4), (2.2, 3), (-2.2, 3), (-3.4, -4)], 1.8, berry, at(0, -7.6, 57.4) @ rot(x=-10), 0.5, 0.05)
    chest.plate([(0, -5.6), (2.4, -2), (2.6, 2.6), (-2.6, 2.6), (-2.4, -2)], 1.8, mix(berry, CREAM, 0.35), at(0, -8.6, 58.8) @ rot(x=-14), 0.5, 0.05)
    chest.lathe([(0.2, -1.4), (1.5, -0.9), (1.8, 0), (1.2, 1.2), (0.2, 1.4)], CHERRY, at(0, -9.6, 60.4), 8)

    face = Surface(
        [
            (62.4, 0, -4.2, 2.6, 3, 2.2), (65, 0, -3.4, 6.6, 7.4, 2.3), (69, 0, -1.8, 10, 11.6, 2.4), (73.5, 0, -1, 11.6, 13.4, 2.5),
            (78, 0, -0.6, 12, 14, 2.4), (82, 0, -0.2, 10.4, 12.4, 2.2), (84.6, 0, 0, 5, 6.4, 2),
        ],
        [bump(0.44, 75.6, 0.36, 1.7, -1.0, 2.4, 0.6), bump(0.8, 72, 0.26, 2.2, 0.9, 2.4, 0.6, tilt=4), bump(0.85, 68, 0.3, 2.4, -0.6, 2.2, 0.7)],
    )
    boss.head(face, pale, lambda a: 67.8 + 0.7 * (a / 1.0) ** 2 + 0.55 * a, lambda a: 0.34, 1.05, 9, (), long=1.2)
    boss.nose(face, 76.4, 70.8, 2.3, 2.4, pale, 0.3)
    narrow = [(-1.9, -0.5), (0.2, -0.8), (1.8, 0.0), (2.5, 0.8), (0.4, 0.55), (-1.5, 0.2)]
    boss.eyes(face, 0.46, 75.4, narrow, rgb(255, 150, 190), (0.6, 1.2), 0, None, 0.3)
    head = boss["Head"]
    for side in (-1, 1):
        # Square glasses, sitting low.
        spot = face.at(0.46 * side, 75.2, 1.5)
        turn = at(spot.x + 0.2 * side, spot.y - 0.5, spot.z) @ rot(z=14 * side)
        w, h = 2.9, 1.9
        frame = [(-w, -h), (w * 0.8, -h), (w, h * 0.9), (-w * 0.95, h)]
        frame = [(x * side, z) for x, z in frame][:: side]
        for i in range(4):
            (x0, z0), (x1, z1) = frame[i], frame[(i + 1) % 4]
            head.limb([turn @ Vector((x0, 0, z0)), turn @ Vector((x1, 0, z1))], 0.36, GOLD, 8, 3, 1, 1)
        head.limb([turn @ Vector((w * side, 0, 1.2)), face.at(1.5 * side, 76, 0.6)], 0.34, GOLD, 6, 2, 1, 2)
        a = face.at(0.46 * side, 78.0, 0.3)
        head.spike([a + Vector((-2.4 * side, -0.3, -0.7)), a + Vector((0.8 * side, -0.5, 0.5)), a + Vector((3.8 * side, 1.2, 1.7))], 0.7, cocoa, 0.7, 6)
        for k, color in enumerate((cocoa, vanilla, berry)):
            # Hair combed straight back, one flavor a lock.
            for j in range(2):
                a = side * (0.16 + (k * 2 + j) * 0.29)
                z = 82.4 - (k * 2 + j) * 0.95
                foot = face.at(a, z, -0.8)
                out = Vector((math.sin(a) * 0.75, 0, 0))
                head.spike([foot, foot + out * 3 + Vector((0, 4.5, 4.2 - k * 1.2)), foot + out * 5 + Vector((0, 11, 3.6 - k * 2.2)), foot + out * 8 + Vector((0, 18, 1 - k * 3 - j))], 2.5, color, 0.75, 8, fat=0.4)
    head.limb([face.at(-0.2, 75.6, 1.6), face.at(0, 76, 2.2), face.at(0.2, 75.6, 1.6)], 0.34, GOLD, 6)
    # One strawberry lock that got loose.
    foot = face.at(0.1, 81.6, 0)
    head.spike([foot, foot + Vector((1.4, -2.6, 0.6)), foot + Vector((2.8, -2.6, -3.4)), foot + Vector((2.2, -1.6, -6.4))], 0.95, berry, 0.7, 6)

    for side, name in SIDES:
        upper = arm_surface(24, [(-0.08, 6, 7, 2.2), (0.0, 9.6, 10.6, 2.5), (0.2, 9.6, 10.4, 2.6), (0.6, 7.8, 8.4, 2.4), (1.0, 7.4, 8, 2.3), (1.06, 5, 5.6, 2.2)])
        boss[f"{name}Upper"].skin(upper, cocoa, around=32, rows=22)
        boss[f"{name}Upper"].shell(upper, -8.6, -6.4, vanilla, thick=0.7, around=32, rows=3)
        fore = arm_surface(23, [(-0.05, 5, 5.6, 2.2), (0.03, 7.4, 8, 2.3), (0.4, 7.6, 8, 2.4), (0.8, 6.4, 6.8, 2.4), (1.0, 6.2, 6.4, 2.4)])
        piece = boss[f"{name}Fore"]
        piece.skin(fore, lambda v: cocoa if v.z > -9 else vanilla if v.z > -15 else berry, around=32, rows=46)
        cuff = Surface([(-24, 0, 0, 11.6, 12, 2.4), (-18, 0, 0, 8.6, 9, 2.4)])
        piece.shell(cuff, lambda a: -24 + 1.6 * math.cos(a - side * 1.57), -18, cocoa, thick=1.0, around=36, rows=6)
        piece.lathe([(0.9, -0.4), (1.0, 0.4), (0.4, 0.9)], GOLD, at(*cuff.at(side * 1.57, -20.6, 0.8)) @ rot(y=90 * side), 10)
        boss.hand(side, name, CREAM, 0.98, 0.72, None, 0.5, 1.45)
    return boss


# Caramel protein, and the gym bro: all chest, no doubts.
def whey():
    boss = Boss("Max Whey", (23.5, 0, 48), 19, 18, (0, -1.5, 55), (0, -2.8, 60))
    caramel, light, fudge = rgb(238, 144, 66), rgb(255, 196, 112), rgb(84, 34, 26)
    lava = rgb(255, 112, 40)
    skin = swirled(caramel, light, 0.3, 1)
    body = Surface(
        [
            (-6, 0, 0, 26, 21, 2.3), (4, 0, 0, 22, 17.5, 2.4), (12, 0, 0, 21, 16, 2.5), (22, 0, 0, 26, 17.5, 2.6),
            (33, 0, 0.6, 40, 22, 2.7), (42, 0, 1, 47, 24, 2.7), (48, 0, 1.6, 40, 20, 2.4), (53, 0, 0.8, 24, 16, 2.2), (57, 0, -0.4, 14, 14, 2.1), (62, 0, -1, 12, 12, 2),
        ],
        [
            bump(0.52, 41.2, 0.55, 7, 2.6, 3, 0.55),
            *[bump(0.2, z, 0.19, 2.75, 1.1, 4, 0.4) for z in (12.5, 18.4, 24.3, 30)],
            bump(1.45, 34, 0.45, 10, 1.6, 2.6, 0.7),
            bump(2.4, 40, 0.5, 9, 1.6, 2.6, 0.7),
        ],
    )
    chest = boss["Chest"]
    chest.skin(body, lambda v: skin(v) if v.z > 10 else lava, around=112, rows=90)
    # A stringer vest cut as low as it goes.
    def top(a):
        a = abs(wrap(a))
        neck = 43.4 + 5 * ease((a - 0.3) / 0.3)
        side = 47.5 - 20 * ease((a - 0.62) / 0.5) + 20 * ease((a - 2.0) / 0.5)
        return min(neck, side) if a < 2.6 else 46
    chest.shell(body, 9, top, CREAM, thick=0.8, around=150, rows=44)
    def hem(a):
        return top(a) - 1.1
    chest.shell(body, hem, top, lava, thick=1.25, around=150, rows=2)
    # A big scoop with arms, his own logo.
    chest.lathe([(0.2, -2), (2.6, -1.8), (3.4, 0), (2.8, 2), (0.2, 3)], lava, at(0, -9.4, 27) @ rot(x=6), 14)
    waffle(chest, body, 4, 10.4, -math.pi, math.pi, TAU / 22, 4.6, 1.5, around=88)
    chest.box((12.5, 2.6, 8.6), GOLD, at(0, -10.4, 7.2), 0.9)
    for x in (-3.2, 0, 3.2):
        chest.box((1.7, 2.8, 5.6), fudge, at(x, -11.0, 7.2), 0.4)
    # Two legs of a pair of shorts, creased down the middle.
    shorts = Surface(
        [(-7, 0, 0, 34, 23, 2.8), (0, 0, 0, 30, 21, 2.7), (4.5, 0, 0, 24.5, 19.6, 2.4)],
        [lambda a, z: -1.6 * ease((4 - z) / 7) * (max(0, 1 - abs(wrap(a)) / 0.5) + max(0, 1 - abs(wrap(a - math.pi)) / 0.5))],
    )
    chest.shell(shorts, -7, 4.6, lava, thick=0.8, around=96, rows=10)
    for side in (-1, 1):
        chest.ribbon(shorts, [(side * 1.57, -6.8), (side * 1.57, 4.2)], 2.6, 1.3, CREAM)

    face = Surface(
        [
            (54.6, 0, -4.6, 11, 10, 3), (57, 0, -4.6, 14, 13, 3.4), (61, 0, -4, 15.4, 15, 3.2), (65.5, 0, -3, 15.6, 15.6, 2.8),
            (69, 0, -2.6, 15, 15.4, 2.6), (72.4, 0, -2.2, 12.6, 13.4, 2.3), (74.6, 0, -2, 7, 8, 2),
        ],
        [
            bump(0.42, 67.2, 0.34, 1.7, -1.3, 2.4, 0.6), bump(0.4, 69.2, 0.5, 1.1, 1.2, 3, 0.5, tilt=-1),
            bump(0.8, 64.4, 0.32, 2.2, 0.7, 2.6, 0.8, tilt=4), bump(0.15, 56.4, 0.15, 1.5, 0.45, 2.6, 0.7),
        ],
    )
    # The widest, whitest smile there is.
    boss.head(face, skin, lambda a: 60.2 + 1.5 * (a / 1.0) ** 2 + 0.5 * a, lambda a: 0.3 + 2.0 * max(0, math.cos(a * 1.55)) ** 0.7, 1.12, 7, (), rgb(255, 255, 250), 1.45)
    boss.nose(face, 68, 63.4, 3.6, 2.2, caramel, 0.2)
    boss.eyes(face, 0.42, 67.2, [(-1.9, -0.7), (0.2, -1.0), (1.9, -0.3), (2.3, 0.7), (0.2, 0.9), (-1.6, 0.5)], rgb(255, 236, 120), (0.8, 1.4), 0, None, 0.35)
    head = boss["Head"]
    for side in (-1, 1):
        lift = 1.5 if side > 0 else 0
        a = face.at(0.43 * side, 69.7, 0.7)
        head.spike([a + Vector((-2.8 * side, -0.2, -0.7)), a + Vector((0.4 * side, -0.6, 0.7 + lift)), a + Vector((3.8 * side, 1.2, 0.3 + lift))], 1.25, fudge, 0.7, 6)
        for k in range(3):
            # Short sides, shaved into steps.
            head.shell(face, 63.6 + k * 1.9, 66.2 + k * 1.9, mix(fudge, caramel, 0.35 - 0.15 * k), *sorted((side * 1.28, side * 2.5)), 0.6 + 0.35 * k, 16, 3)
    head.shell(face, 70.2, 72.6, CREAM, thick=1.1, around=56, rows=4)
    head.shell(face, 71.0, 71.8, lava, thick=1.5, around=56, rows=2)
    # Hair of soft serve, piped up and forward, and hot at the tip.
    def heat(v):
        return mix(fudge, lava, ease((v.z - 80) / 9))
    cream(head, [(0, -3.4, 71), (0, -1.6, 77), (0, -6, 82.4), (0, -11, 85), (0, -13, 89.4), (0, -9.4, 93.4)], 8.2, heat, 7, 0.9, 0.3, steps=14, power=1.5)
    cream(head, [(-4.0, -1.4, 71), (-6.4, 2, 76.4), (-6.4, 0, 81.6), (-4, -3, 86)], 5.0, fudge, 6, 0.8, 0.3)
    cream(head, [(4.0, -1.4, 71), (6.4, 2, 76.4), (6.4, 0, 81.6), (4, -3, 86)], 5.0, fudge, 6, -0.8, 0.3)
    cream(head, [(0, 5, 71), (0, 9, 74), (0, 10, 78.6), (0, 7, 82)], 5.4, fudge, 6, 1.4, 0.36)

    for side, name in SIDES:
        upper = arm_surface(19, [(-0.26, 10, 11, 3), (-0.14, 15.4, 15.6, 3.4), (0.06, 16.6, 16.6, 3.6), (0.34, 14.2, 15, 3.4), (0.65, 12.8, 14, 3.2), (0.94, 11.8, 12, 3), (1.1, 8, 8.4, 2.6)], [bump(0.05, -11, 0.72, 5.4, 1.1, 4.5, 0.25, False), bump(math.pi, -10.6, 0.8, 6.6, 1.0, 4.5, 0.25, False), bump(side * 1.57, -1.2, 0.95, 5.6, 1.0, 4.5, 0.25, False, tilt=1.5)])
        piece = boss[f"{name}Upper"]
        piece.skin(upper, skin, around=48, rows=40)
        piece.ribbon(upper, [(-0.5 * side, -15.6), (-0.1 * side, -12.6), (0.25 * side, -9.6), (0.1 * side, -6.4)], lambda t: 0.8 * (1 - t) + 0.15, 0.4, mix(caramel, fudge, 0.45))
        fore = arm_surface(18, [(-0.14, 8.4, 8.6, 2.8), (0.0, 11.6, 11.8, 3.2), (0.22, 13.4, 12.8, 3.6), (0.6, 11.6, 10.6, 3.5), (0.92, 9.4, 8.2, 3.4), (1.06, 8.4, 7.4, 3)], [bump(side * 1.0, -6, 0.6, 6, 0.8, 4.5, 0.25, False), bump(-side * 1.9, -6.6, 0.6, 5.6, 0.6, 4.5, 0.25, False)])
        piece = boss[f"{name}Fore"]
        piece.skin(fore, skin, around=44, rows=34)
        piece.shell(fore, -16.6, -12, CREAM, thick=1.3, around=40, rows=6)
        piece.shell(fore, -14.9, -13.7, lava, thick=1.75, around=40, rows=2)
        boss.hand(side, name, caramel, 1.5, 1.05, None, 1.25, 0.9)
    # A dumbbell of chocolate sandwich cookies.
    bell = boss["RightHand"]
    grip = Vector((0, 3.6, -9.6))
    bell.limb([grip + Vector((-15, 0, 0)), grip + Vector((15, 0, 0))], 1.5, WAFFLE, 10, 2, 1, 2)
    for side in (-1, 1):
        for k, size in ((0, 8.4), (1, 6.8)):
            spin = at(*(grip + Vector((side * (8.4 + k * 5), 0, 0)))) @ rot(y=90)
            for z, r, color in ((-1.6, size, fudge), (0, size * 0.94, CREAM), (1.6, size, fudge)):
                thick = 0.9
                bell.lathe([(r - 0.5, z - thick), (r, z - thick + 0.4), (r, z + thick - 0.4), (r - 0.5, z + thick)], color, spin, 28)
            for j in range(10):
                a = j / 10 * TAU
                for z in (-2.7, 2.7):
                    bell.box((1.1, 1.1, 0.7), mix(fudge, CREAM, 0.12), spin @ at(math.cos(a) * size * 0.68, math.sin(a) * size * 0.68, z), 0.2)
    return boss


# Blueberry, and the mope: bent over, hooded, and dripping.
def gloom():
    boss = Boss("Gloomberry", (12.5, -3, 49), 25, 24, (0, -9, 57), (0, -13.5, 61.5))
    berry, night, frost = rgb(92, 102, 196), rgb(40, 40, 98), rgb(196, 204, 244)
    pale = rgb(164, 176, 232)
    skin = swirled(pale, frost, 0.35)
    body = Surface(
        [
            (-6, 0, 3, 24, 20, 2.1), (8, 0, 3, 17, 15, 2.2), (20, 0, 2.6, 15, 13, 2.3), (32, 0, 1.4, 17, 13.6, 2.4),
            (43, 0, -1, 21, 14, 2.4), (50, 0, -4, 20, 13, 2.3), (54, 0, -7, 11, 10, 2), (60, 0, -10, 7, 7.4, 2),
        ],
        [*[bump(0.55, 32 + k * 3.4, 0.4, 0.9, 0.6, 2.2, 0.6, tilt=1.4) for k in range(4)]],
    )
    chest = boss["Chest"]
    chest.skin(body, skin, around=64, rows=60)
    # A robe that sags in long folds and melts at the hem.
    def folds(a, z):
        return (0.5 + 2.6 * ease((34 - z) / 40)) * abs(math.sin(a * 5.5 + math.sin(z * 0.08) * 0.8)) ** 0.7
    robe = Surface(
        [
            (-7, 0, 5, 44, 40, 2.1), (6, 0, 4, 31, 28, 2.1), (20, 0, 3.4, 22, 20, 2.2), (34, 0, 1.8, 21, 18, 2.3),
            (44, 0, -0.8, 27, 19, 2.4), (50, 0, -3.8, 26, 18, 2.3), (54, 0, -6.4, 17, 14.6, 2.1),
        ],
        [folds],
    )
    shade = lambda v: mix(night, berry, ease((v.z - 4) / 46) * 0.75 + 0.1)
    chest.shell(robe, drips(-3, 5, 13, 0.4, 2), 54, shade, 0.34, TAU - 0.34, 1.2, 160, 70)
    for side in (-1, 1):
        chest.ribbon(robe, [(side * 0.36, -5), (side * 0.36, 10), (side * 0.36, 26), (side * 0.36, 40), (side * 0.36, 52)], 1.3, 1.6, frost, steps=8)
    # A belt of rope candy, tied loose.
    rope = Surface([(18, 0, 3.4, 24, 22, 2.2), (22, 0, 3.4, 24, 22, 2.2)])
    loop = [rope.at(k / 24 * TAU, 20 - 1.6 * math.cos(k / 24 * TAU), 0.8) for k in range(25)]
    chest.limb(loop, 1.05, frost, 24, 2, 1, 3, 9, 4, 0.3)
    for x, long in ((-1.2, 13), (1.4, 10)):
        cream(chest, [(x, -9.0, 18.6), (x * 1.6, -10.6, 14), (x * 1.8, -10.2, 18.6 - long)], 1.3, frost, 4, 3, 0.3, power=5)
    # The mantle, with a clasp. One laurel leaf is all that is left of a crown.
    chest.shell(robe, drips(42, 6, 11, 0.7, 2), 54, night, 0.3, TAU - 0.3, 2.4, 132, 14)
    chest.lathe([(0.4, -0.6), (2.6, -0.4), (2.8, 0.4), (1.4, 1.2)], GOLD, at(0, -14.2, 50) @ rot(x=78), 16)

    face = Surface(
        [
            (55.4, 0, -17, 3.6, 4, 2.2), (57.6, 0, -16.6, 7.6, 8, 2.3), (61, 0, -15.4, 10.6, 11.6, 2.4), (65, 0, -14.4, 12, 13.4, 2.4),
            (69.4, 0, -13.6, 12.2, 14, 2.3), (73, 0, -13, 10, 12, 2.2), (75.4, 0, -12.6, 5, 6.4, 2),
        ],
        [bump(0.44, 66.2, 0.4, 2.1, -1.3, 2.4, 0.6), bump(0.7, 61.6, 0.32, 2.4, -0.8, 2.2, 0.7), bump(0.78, 64, 0.24, 1.4, 0.7, 2.4, 0.6)],
    )
    boss.head(face, skin, lambda a: 60 - 1.5 * (a / 1.0) ** 2, lambda a: 0.36, 1.0, 7, (), long=1.0)
    boss.nose(face, 66.6, 62, 2.2, 2.4, pale, 0.8)
    droop = [(-1.9, 0.1), (-1.0, -0.9), (0.8, -1.4), (2.4, -1.2), (2.0, -0.1), (-0.2, 0.55)]
    boss.eyes(face, 0.44, 66.2, droop, rgb(150, 220, 255), (0.9, 1.4), 0, "Right", 0.3)
    head = boss["Head"]
    for side in (-1, 1):
        # Heavy lids, and brows that lift in the middle.
        spot = face.at(0.44 * side, 67.3, 0.9)
        shape = [(-2.7, -0.4), (0.2, -0.5), (2.9, -1.7), (2.8, 0.2), (0, 1.6), (-2.6, 0.9)]
        head.plate([(x * side, z) for x, z in shape][:: side], 1.3, pale, at(*spot) @ rot(x=-6, z=24 * side), 0.35)
        a = face.at(0.44 * side, 69.4, 0.4)
        head.spike([a + Vector((-2.2 * side, -0.2, 1.3)), a + Vector((0.6 * side, -0.4, 0.5)), a + Vector((3.6 * side, 1.4, -1.5))], 0.85, night, 0.7, 6)
        # Tears of syrup that never quite fall.
        head.ribbon(face, [(0.46 * side, 64.6), (0.5 * side, 62.6), (0.5 * side, 60.4)], lambda t: 0.5 + 0.7 * t, 0.45, rgb(110, 196, 255))
    # Hair hangs over one eye, and down both sides.
    for k in range(7):
        a = 0.95 - k * 0.24
        foot = face.at(a - 0.25, 72.6, 0.2)
        end = face.at(a + 0.12, 61.5 + abs(k - 2) * 1.5, 2.2)
        head.spike([foot, foot.lerp(end, 0.4) + Vector((0.4, -2.4, 0.8)), end], 1.9, mix(night, berry, 0.25 + 0.3 * (k % 2)), 0.5, 6, fat=0.3)
    for side in (-1, 1):
        for k in range(5):
            a = side * (1.15 + k * 0.32)
            foot = face.at(a, 71.6, 0)
            out = Vector((math.sin(a), -math.cos(a) * 0.6, 0))
            head.spike([foot, foot + out * 2.4 + Vector((0, 0, -7)), foot + out * 2.0 + Vector((0, 0.6, -17 + k))], 2.1, mix(night, berry, 0.2 + 0.3 * (k % 2)), 0.55, 6, fat=0.3)
    # The hood is a peak that has given up and flopped over.
    class Hood(Surface):
        def at(self, a, z, lift=0.0):
            point = Surface.at(self, a, z, lift)
            back = ease((z - 73) / 12)
            return point + Vector((3.5 * back, 13 * back * back + 1.5, -3 * back))
    hood = Hood(
        [
            (53, 0, -9, 24, 20, 2.2), (60, 0, -11.6, 21.5, 21, 2.2), (68, 0, -11.6, 20, 22, 2.2), (75, 0, -10.4, 16, 19, 2.1),
            (80, 0, -8, 10, 12, 2), (85, 0, -5, 4.6, 5.4, 2), (88, 0, -3, 0.6, 0.6, 2),
        ],
        [lambda a, z: 0.8 * abs(math.sin(a * 4 + 0.4)) * ease((76 - z) / 12)],
    )
    def brim(a):
        a = abs(wrap(a))
        return 53 + 19.5 * (1 - ease((a - 0.45) / 0.75))
    head.shell(hood, brim, 88, shade, thick=1.2, around=120, rows=44)
    head.shell(hood, lambda a: brim(a) - 0.9, lambda a: brim(a) + 0.9, frost, thick=1.9, around=120, rows=3)
    for k in range(6):
        # Laurel on one side, bent and missing leaves.
        a = -1.0 - k * 0.24
        foot = hood.at(a, 71.6 + k * 0.5, 1.6)
        lean = 0.7 if k in (2, 5) else -1
        head.spike([foot, foot + Vector((-1.8, 1.0, 1.4 * -lean)), foot + Vector((-3.0, 3.2, 3.6 * -lean))], 1.4, mix(GOLD, WAFFLE_DARK, 0.15 * (k % 3)), 0.4, 6)

    for side, name in SIDES:
        upper = arm_surface(25, [(-0.1, 6, 7, 2.1), (0.0, 10.6, 11.6, 2.2), (0.25, 10, 11, 2.2), (0.7, 9, 10, 2.2), (1.0, 9.6, 10.6, 2.2), (1.06, 6, 7, 2.1)], [lambda a, z: 0.5 * math.sin(z * 0.9 + a * 2)])
        boss[f"{name}Upper"].skin(upper, lambda v: mix(berry, night, 0.25), around=36, rows=34)
        fore = arm_surface(24, [(-0.04, 5, 5, 2.1), (0.05, 5.6, 5.6, 2.2), (0.5, 5.2, 5.2, 2.2), (1.0, 4.4, 4.4, 2.2), (1.04, 4, 4, 2)])
        piece = boss[f"{name}Fore"]
        piece.skin(fore, skin, around=24, rows=20)
        # Sleeves far too long for him.
        class Sleeve(Surface):
            def at(self, a, z, lift=0.0):
                return Surface.at(self, a, z, lift)
        sleeve = Sleeve(
            [(-24, 0, 4.4, 15, 22, 2.1), (-16, 0, 2.2, 12.6, 17, 2.1), (-7, 0, 0.6, 10.6, 12.4, 2.2), (1.4, 0, 0, 9.6, 10.6, 2.2)],
            [lambda a, z: (0.3 + 1.0 * ease((-6 - z) / 16)) * abs(math.sin(a * 3.5))],
        )
        def hem(a, edge=drips(-19.5, 4, 9, 0.2 * side, 2)):
            return edge(a) - 1.5 * math.cos(a - math.pi)
        piece.shell(sleeve, lambda a: max(hem(a), -24), 1.4, lambda v: mix(night, berry, 0.55 + v.z * 0.018), thick=0.8, around=99, rows=26)
        piece.shell(sleeve, lambda a: max(hem(a), -24), lambda a: max(hem(a), -24) + 1.4, frost, thick=1.3, around=99, rows=2)
        boss.hand(side, name, pale, 1.05, 0.62, night, 0.45, 1.75)
    return boss


# The sundae with everything, and the tyrant: calm, polished, and sure of the throne.
def sundae():
    boss = Boss("King Sundae", (18, 0, 53), 21, 20, (0, -0.5, 61), (0, -2.2, 68))
    vanilla, warm, cherry = rgb(255, 240, 212), rgb(250, 216, 176), rgb(196, 22, 52)
    pink, wine = rgb(246, 142, 170), rgb(92, 14, 42)
    body = Surface(
        [
            (-6, 0, 0, 26, 20, 2.2), (6, 0, 0, 21, 16, 2.3), (16, 0, 0, 18.6, 14, 2.4), (28, 0, 0, 22, 15.4, 2.5),
            (42, 0, 0.4, 34, 19, 2.6), (51, 0, 0.8, 36, 18.6, 2.6), (56, 0, 0.8, 26, 15, 2.3), (60, 0, 0, 10, 10, 2), (67, 0, -0.6, 8.4, 8.6, 2),
        ],
        [
            bump(0.5, 47.2, 0.52, 7.2, 1.5, 3, 0.6),
            *[bump(0.19, z, 0.18, 2.8, 0.7, 4, 0.5) for z in (21.6, 27.8, 34)],
            bump(1.1, 34, 0.4, 10, 0.7, 2.6, 0.8),
        ],
    )
    chest = boss["Chest"]
    chest.skin(body, vanilla, around=88, rows=76)
    # Plates of cherry glass over the chest, edged in gold.
    def collar(a):
        # Open over the belly in a tall point, down to the belt at the sides.
        return 18 + 24 * max(0, 1 - abs(wrap(a)) / 0.62) ** 0.7
    chest.shell(body, collar, 57, cherry, thick=1.3, around=112, rows=40)
    chest.shell(body, lambda a: collar(a) - 0.8, lambda a: collar(a) + 0.8, GOLD, thick=1.9, around=112, rows=2)
    chest.lathe([(0.2, -3), (2.2, -1.6), (3.0, 0.4), (1.8, 2.6), (0.2, 3)], pink, at(0, -11.6, 45.6), 6)
    chest.lathe([(2.6, -0.8), (3.8, -0.4), (3.8, 0.4), (2.6, 0.8)], GOLD, at(0, -11.0, 45.6) @ rot(x=90), 16)
    waffle(chest, body, 11, 17, -math.pi, math.pi, TAU / 22, 4.8, 1.3, around=88)
    chest.shell(body, 16.6, 18.4, GOLD, thick=1.9, around=72, rows=2)
    chest.shell(body, 9.8, 11.4, GOLD, thick=1.9, around=72, rows=2)
    # A long tabard, and a skirt of fudge that runs into the moat.
    skirt = Surface([(-7, 0, 0, 42, 34, 2.2), (2, 0, 0, 30, 23, 2.2), (10.6, 0, 0, 22, 17, 2.3)], [lambda a, z: 1.7 * ease((9 - z) / 14) * math.sin(a * 11)])
    chest.shell(skirt, -7, 10.6, FUDGE, thick=0.9, around=132, rows=16)
    chest.shell(skirt, -7, 10.4, cherry, -0.36, 0.36, 2.3, 16, 16)
    for a in (-0.36, 0.36):
        chest.ribbon(skirt, [(a, -6.8), (a, 2), (a, 10.2)], 1.2, 2.6, GOLD)
    # The cape stands off the shoulders and sweeps out behind.
    cape = Surface(
        [
            (-7, 0, 15, 66, 40, 2.1), (6, 0, 12, 54, 32, 2.1), (22, 0, 8, 46, 25, 2.2), (38, 0, 4.4, 42, 21, 2.3),
            (50, 0, 2.6, 40.5, 19.6, 2.4), (57, 0, 2, 30, 16.6, 2.3),
        ],
        [lambda a, z: (0.4 + 2.4 * ease((40 - z) / 44)) * math.sin(a * 13)],
    )
    chest.shell(cape, -7, 57, cherry, 1.5, TAU - 1.5, 1.2, 128, 52)
    inner = Lifted(cape, -1.5)
    chest.shell(inner, -6.6, 56, wine, 1.52, TAU - 1.52, 0.3, 128, 40)
    lined = Lifted(cape, -0.9)
    points = [[inner.at(1.52 + (TAU - 3.04) * c / 128, -6.6 + 62.6 * r / 40, -0.4) for c in range(129)] for r in range(41)]
    chest.grid(points, wine, flip=True)
    chest.shell(cape, -7.4, -3.4, vanilla, 1.48, TAU - 1.48, 2.2, 128, 4)
    for side in (-1, 1):
        chest.ribbon(cape, [(side * 1.52, -5), (side * 1.52, 14), (side * 1.52, 34), (side * 1.52, 54)], 3.4, 2.0, vanilla, steps=10)
    # A ruff of piped cream, in crisp peaks.
    for k in range(13):
        a = math.pi + (k - 6) * 0.37
        foot = Vector((math.sin(a) * 9.6, 1.4 - math.cos(a) * 7.4, 56.4))
        out = Vector((math.sin(a), -math.cos(a), 0))
        rise = 7 + 5.5 * max(0, -math.cos(a))
        cream(chest, [foot, foot + out * 4.4 + Vector((0, 0, rise * 0.4)), foot + out * 6.4 + Vector((0, 0, rise))], 3.7, CREAM, 6, 0.8, 0.34, steps=6)

    face = Surface(
        [
            (60.6, 0, -3.8, 3.4, 4, 2.2), (63, 0, -3.2, 7.8, 8.4, 2.4), (67, 0, -2, 11, 12.4, 2.5), (71.5, 0, -1.2, 12.6, 14, 2.5),
            (76, 0, -0.8, 13, 14.6, 2.4), (80, 0, -0.4, 11.6, 13.2, 2.2), (83, 0, -0.2, 6, 7, 2),
        ],
        [bump(0.44, 73.4, 0.38, 1.8, -1.1, 2.4, 0.6), bump(0.42, 75.4, 0.46, 0.9, 0.7, 3, 0.5, tilt=-2), bump(0.8, 70, 0.26, 2.2, 1.0, 2.4, 0.6, tilt=4), bump(0.86, 66, 0.3, 2.2, -0.5, 2.2, 0.7)],
    )
    boss.head(face, vanilla, lambda a: 66 + 0.9 * (a / 1.0) ** 2 - 0.5 * a, lambda a: 0.36 + 0.3 * max(0, math.cos(a * 1.4)), 1.05, 9, {(0, 2)}, long=1.2)
    boss.nose(face, 74.2, 68.8, 2.4, 2.4, vanilla, 0.4)
    boss.eyes(face, 0.45, 73.2, [(-2.1, -0.8), (0.2, -0.8), (2.0, 0.2), (3.0, 1.3), (0.6, 0.8), (-1.6, 0.0)], rgb(255, 60, 90), (0.6, 1.4), 0, None, 0.3, rim=wine)
    head = boss["Head"]
    for side in (-1, 1):
        # Fudge paint that runs down from each eye.
        head.ribbon(face, [(0.45 * side, 71.6), (0.52 * side, 69), (0.62 * side, 66.6)], lambda t: 1.3 * (1 - t) + 0.12, 0.35, cherry)
        a = face.at(0.45 * side, 75.7, 0.4)
        head.spike([a + Vector((-2.4 * side, -0.3, -1.0)), a + Vector((0.8 * side, -0.5, 0.7)), a + Vector((4.6 * side, 1.4, 2.8))], 0.8, wine, 0.7, 6)
        for k in range(4):
            # Hair of strawberry sauce, combed back past the shoulders.
            a = side * (1.25 + k * 0.45)
            foot = face.at(a, 77.4, -0.4)
            out = Vector((math.sin(a) * 0.9, 0.5, 0))
            head.spike([foot, foot + out * 3 + Vector((0, 1, -6)), foot + out * 5.4 + Vector((0, 2, -13)), foot + out * 9 + Vector((0, 4, -19 + k))], 2.3, mix(cherry, pink, 0.2 + 0.3 * (k % 2)), 0.6, 8, fat=0.35)
    # The crown: a band of waffle, and tall horns that curl in like whipped peaks.
    band = Surface([(76.6, 0, -0.6, 15, 16.8, 2.2), (81.4, 0, -0.2, 15.8, 17.4, 2.2)])
    waffle(head, band, 76.8, 81.2, -math.pi, math.pi, TAU / 20, 3.6, 0.8, around=64)
    head.shell(band, 76.2, 77.2, GOLD, thick=1.5, around=48, rows=2)
    head.shell(band, 80.8, 81.8, GOLD, thick=1.5, around=48, rows=2)
    head.skin(Surface([(80, 0, -0.4, 14, 15.6, 2.2), (83, 0, -0.2, 12, 13, 2.2), (85.4, 0, 0, 6, 7, 2.1)]), cherry, around=40, rows=8)
    for k in range(9):
        a = k / 9 * TAU
        tall = 10.5 + 5 * max(math.cos(a), -0.3) if k else 17
        out = Vector((math.sin(a), -math.cos(a), 0))
        foot = band.at(a, 81.2, 0.2)
        head.spike([foot, foot + out * 2.8 + Vector((0, 0, tall * 0.45)), foot + out * 1.4 + Vector((0, 0, tall * 0.8)), foot - out * 1.0 + Vector((0, 0, tall))], 2.6, mix(GOLD, WAFFLE, 0.2 * (k % 2)), 0.6, 8, front=tuple(out), fat=0.2)
        gem = band.at(a, 79, 1.6)
        head.lathe([(0.2, -1.7), (1.3, -0.4), (1.3, 0.4), (0.2, 1.7)], (CHERRY, pink)[k % 2], at(*gem), 6)

    for side, name in SIDES:
        upper = arm_surface(21, [(-0.1, 7, 8, 2.2), (0.0, 11.6, 12, 2.3), (0.2, 12.4, 12.6, 2.4), (0.6, 9.8, 10.8, 2.3), (1.0, 8.4, 8.8, 2.3), (1.08, 5.4, 6, 2.2)], [bump(0, -10.5, 0.9, 5, 1.0, 2.4, 0.5)])
        piece = boss[f"{name}Upper"]
        piece.skin(upper, vanilla, around=40, rows=30)
        # Pauldrons in three layers, each with a gold lip and a point.
        for k in range(3):
            low = -1.6 - k * 3.3
            edge = lambda a, z=low: z - 2.2 * max(0, math.cos(a - side * 1.57)) ** 3
            piece.shell(upper, edge, 2.0 - k * 3.0, cherry, thick=2.9 - k * 0.8, around=48, rows=6)
            piece.shell(upper, lambda a, e=edge: e(a) - 0.5, lambda a, e=edge: e(a) + 0.5, GOLD, thick=3.4 - k * 0.8, around=48, rows=2)
        fore = arm_surface(20, [(-0.06, 5.6, 6, 2.2), (0.03, 8.4, 8.8, 2.3), (0.3, 10, 10, 2.4), (0.75, 8, 7.8, 2.5), (1.0, 6.8, 6.6, 2.5)])
        piece = boss[f"{name}Fore"]
        piece.skin(fore, vanilla, around=36, rows=26)
        piece.shell(fore, lambda a: -18.6 + 0 * a, lambda a: -8.5 + 6 * max(0, math.cos(a)) ** 2, cherry, thick=1.2, around=48, rows=12)
        piece.shell(fore, lambda a: -9.0 + 6 * max(0, math.cos(a)) ** 2, lambda a: -8.0 + 6 * max(0, math.cos(a)) ** 2, GOLD, thick=1.8, around=48, rows=2)
        piece.shell(fore, -19.2, -17.8, GOLD, thick=1.9, around=36, rows=2)
        boss.hand(side, name, warm, 1.12, 0.82, wine, 0.7 if side > 0 else 1.2, 1.2)
    # The scepter is a scoop, with a cherry held in its bowl.
    staff = boss["RightHand"]
    grip = Vector((0, 3.0, -7.4))
    turn = at(*grip) @ rot(y=90)
    staff.limb([turn @ Vector((0, 0, -26)), turn @ Vector((0, 0, 24))], 0.95, GOLD, 10, 2, 1, 6)
    for z in (-26, -8, 8, 22):
        staff.lathe([(1.0, z - 1.2), (1.9, z - 0.5), (1.9, z + 0.5), (1.0, z + 1.2)], WAFFLE, turn, 12)
    staff.lathe([(1.2, 24), (4.6, 25.6), (6.4, 28.6), (6.8, 32), (6.2, 32.2), (5.4, 29.4), (3.6, 27.2), (0.4, 26.4)], GOLD, turn, 24)
    staff.lathe([(0.4, 27.4), (3.6, 28.4), (5.2, 31.6), (4.6, 34.8), (2.2, 36.6), (0.4, 36.2)], CHERRY, turn, 16)
    staff.spike([turn @ Vector((0, 0, 36)), turn @ Vector((1.4, 0, 39)), turn @ Vector((4, 0, 41))], 0.6, rgb(92, 122, 60), 1, 6)
    return boss


BOSSES = {
    "StorybookForest": grumble,
    "SunnyPier": brainfreeze,
    "SanFrancisco": neapolitan,
    "MountKaboom": whey,
    "StarfallSteps": gloom,
    "SundaeSummit": sundae,
}
