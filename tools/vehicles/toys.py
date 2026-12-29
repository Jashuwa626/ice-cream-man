"""The toys runners hold or wear, on the same kit as the vehicles. Each one's grip is
at the origin, and it points along -Y."""

import math

from mathutils import Matrix, Vector

from carkit import (
    CHERRY, CHROME, INK, STEEL, TAU, WHITE, Piece, Skin, blob, curve, lathe, loft, mix, outward, oval, rect, rgb, rot,
    shifted, shine, star5, tube,
)

RED, TEAL, YELLOW = rgb(232, 66, 62), rgb(44, 180, 176), rgb(255, 194, 56)
PURPLE, CELL, BONE = rgb(120, 88, 200), rgb(120, 255, 232), rgb(255, 246, 228)
WOOD, DARK = rgb(206, 146, 90), rgb(52, 46, 66)
LINE = 0.045


class Toy:
    def __init__(self, name):
        self.name, self.pieces = name, {}
        self.body = self.piece("Body")

    def piece(self, name):
        return self.pieces.setdefault(name, Piece(name))


def barrel(profile, color, x=0.0, z=0.0, sides=20):
    """Spins (radius, how far forward) points around a line along -Y."""
    # A pair of rings at each change of color keeps it crisp.
    low, high = min(y for _, y in profile), max(y for _, y in profile)
    rows = [profile[0]]
    for (r0, y0), (r1, y1) in zip(profile, profile[1:]):
        for stop in getattr(color, "stops", ()):
            at = low + (high - low) * stop
            if y0 < at < y1:
                for y in (at - 0.002, at + 0.002):
                    rows.append((r0 + (r1 - r0) * (y - y0) / (y1 - y0), y))
        rows.append((r1, y1))
    return outward(lathe(rows, color, (x, 0, z), sides, rot(x=90)))


def bands(*stops):
    """Colors by share of the length: (up to, color)."""

    def pick(share, angle):
        color = next(c for stop, c in stops if share <= stop)
        # Lit from above, in two flat steps.
        up = math.sin(angle)
        return mix(color, WHITE, 0.22) if up < -0.55 else mix(color, INK, 0.22) if up > 0.6 else color

    pick.stops = [stop for stop, _ in stops[:-1]]
    return pick


def grip(piece, color, height=1.5, lean=8):
    piece.put(blob((0.62, 0.85, height), (0, 0.04, 0), color, 3.4, detail=7, turn=rot(x=lean)), LINE)
    for k in range(3):
        piece.put(blob((0.68, 0.24, 0.16), (0, -0.4 + 0.02 * k, 0.32 - k * 0.3), mix(color, INK, 0.3), 3, detail=3), 0)


def ray_gun():
    toy = Toy("RayGun")
    body = toy.body
    grip(body, PURPLE)
    shell = barrel([(0.12, -1.15), (0.5, -0.95), (0.84, -0.3), (0.92, 0.5), (0.8, 1.35), (0.52, 1.9), (0.46, 2.4)],
                   bands((0.22, PURPLE), (0.3, YELLOW), (0.74, TEAL), (0.8, YELLOW), (1, STEEL)), z=1.2, sides=22)
    body.put(shell, LINE)
    for front, size in ((2.0, 0.68), (2.38, 0.62)):
        body.put(barrel([(0.3, front), (size, front + 0.03), (size, front + 0.2), (0.3, front + 0.23)], YELLOW, z=1.2), LINE)
    body.put(barrel([(0.4, 2.62), (0.62, 2.72), (0.98, 3.15), (1.0, 3.28), (0.8, 3.26), (0.45, 2.9)], RED, z=1.2, sides=22), LINE)
    # Rocket fins swept back.
    for turn in (-68, 0, 68):
        fin = [(0.0, 0.9), (0.55, 1.75), (1.35, 2.1), (1.5, 1.75), (1.05, 0.7)]
        verts = [(way * 0.09, y, z) for way in (-1, 1) for y, z in fin]
        n = len(fin)
        faces = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, i + n, (i + 1) % n + n, (i + 1) % n) for i in range(n)]
        shape = type(shell)()
        shape.add(verts, [mix(RED, WHITE, 0.12) if z > 1.8 else RED for _, _, z in verts], faces)
        spin = Matrix.Translation((0, 0, 1.2)) @ rot(y=turn) @ Matrix.Translation((0, 0, -0.3))
        shape.verts = [spin @ v for v in shape.verts]
        body.put(outward(shape), LINE, flat=True)
    skin = Skin(shell)
    for view, side in (("right", 1), ("left", -1)):
        skin.decal(body, view, shifted(oval(0.62, 0.62, 16), -0.55 * side, 1.25), BONE, 0.02, rim=0.05)
        skin.decal(body, view, shifted(oval(0.3, 0.3, 12), -0.55 * side, 1.25), RED, 0.06)
    # The fizzing cell sits in a cage on top.
    for y in (-1.15, 0.2):
        body.put(blob((0.95, 0.22, 0.95), (0, y, 2.2), CHROME, 4, detail=5), LINE)
    for x in (-0.36, 0.36):
        body.put(tube([(x, -1.15, 2.6), (x, 0.2, 2.6)], 0.07, CHROME, 6), 0.025)
    ring = [(0, -0.85 + math.cos(a) * 0.36, 0.5 + math.sin(a) * 0.32) for a in [i / 14 * TAU for i in range(14)]]
    body.put(tube(ring, 0.07, YELLOW, 6, closed=True), 0.03)
    glow = toy.piece("Glow")
    glow.put(blob((0.72, 1.25, 0.72), (0, -0.48, 2.2), CELL, 2.6, detail=6), 0)
    toy.piece("Tip").put(blob((0.8, 0.8, 0.8), (0, -3.2, 1.2), CELL, detail=7), 0)
    return toy


def hammer():
    toy = Toy("Hammer")
    body = toy.body
    body.put(tube([(0, 0, -0.75), (0, 0, 1), (0, 0, 2.5), (0, 0, 4.4)], lambda t: 0.3 + 0.05 * math.sin(t * 9), WOOD, 10), LINE)
    for k in range(5):
        body.put(outward(lathe([(0.28, 0), (0.4, 0.05), (0.4, 0.2), (0.28, 0.25)], PURPLE if k % 2 else mix(PURPLE, WHITE, 0.25), (0, 0, -0.6 + k * 0.25), 14)), 0.03)
    body.put(blob((0.85, 0.85, 0.5), (0, 0, -0.85), YELLOW, 3, detail=5), LINE)
    body.put(outward(lathe([(0.3, 0), (0.62, 0.1), (0.7, 0.5), (0.4, 0.65)], YELLOW, (0, 0, 3.1), 18)), LINE)
    head = barrel([(1.42, -1.5), (1.62, -1.1), (1.7, 0), (1.62, 1.1), (1.42, 1.5)], bands((1, TEAL)), z=5.1, sides=26)
    body.put(head, 0.06)
    for way in (1, -1):
        for profile, color in (
            ([(1.2, 1.4), (1.46, 1.45), (1.46, 1.72), (1.2, 1.78)], BONE),
            ([(1.3, 1.7), (1.72, 1.78), (1.9, 2.1), (1.84, 2.5), (1.5, 2.72), (0.2, 2.8)], RED),
        ):
            rows = [(r, y * way) for r, y in (profile if way > 0 else profile[::-1])]
            body.put(barrel(rows, bands((1, color)), z=5.1, sides=26), 0.06)
        star = Skin(barrel([(1.5, 2.72 * way), (0.2, 2.8 * way)] if way > 0 else [(0.2, -2.8), (1.5, -2.72)], RED, z=5.1))
        star.decal(body, "front" if way > 0 else "back", shifted(star5(0.95, 0.55), 0, 5.1), YELLOW, 0.05, rim=0.07)
    skin = Skin(head)
    for view, side in (("right", 1), ("left", -1)):
        for k in (-1, 1):
            skin.decal(body, view, shifted(oval(0.82, 1.02, 18), k * 0.5, 5.42), WHITE, 0.03, rim=0.07)
            skin.decal(body, view, shifted(oval(0.46, 0.62, 14), k * 0.4, 5.36), INK, 0.07)
            skin.decal(body, view, shifted(oval(0.2, 0.22, 8), k * 0.4 - 0.08, 5.52), WHITE, 0.1)
            skin.line(body, view, [(k * 0.16, 6.02 - 0.1 * k), (k * 0.5, 6.12), (k * 0.88, 5.98 + 0.1 * k)], 0.17, INK, 0.05)
        mouth = [(-0.62, 4.72), (0, 4.6), (0.62, 4.72), (0.42, 4.3), (0, 4.12), (-0.42, 4.3)][::-1]
        skin.decal(body, view, mouth, rgb(150, 34, 58), 0.03, rim=0.07, gap=0.3)
        skin.decal(body, view, rect(0.05, 4.62, 0.44, 0.26, 0.05), WHITE, 0.08)
    return toy


def plunger_blaster():
    toy = Toy("PlungerBlaster")
    body = toy.body
    body.put(blob((1.7, 0.5, 1.5), (0, 0, 0), DARK, 4, detail=6), LINE)
    tank = outward(lathe([(0.3, -1.6), (0.85, -1.45), (1.12, -1.0), (1.12, 1.15), (0.85, 1.65), (0.35, 1.85)], shine_bands(RED), (0, 1.25, 0.1), 24))
    body.put(tank, 0.055)
    for z in (-0.85, 0.95):
        body.put(outward(lathe([(1.0, 0), (1.22, 0.04), (1.22, 0.3), (1.0, 0.34)], YELLOW, (0, 1.25, z), 24)), LINE)
    body.put(outward(lathe([(0.3, 0), (0.42, 0.05), (0.42, 0.35), (0.2, 0.42)], CHROME, (0, 1.25, 1.9), 14)), LINE)
    wheel = [(math.cos(a) * 0.42, 1.25 + math.sin(a) * 0.42, 2.5) for a in [i / 14 * TAU for i in range(14)]]
    body.put(tube(wheel, 0.08, RED, 6, closed=True), 0.03)
    # The pressure gauge, with its needle deep in the red.
    body.put(outward(lathe([(0.2, 0), (0.62, 0), (0.66, 0.2), (0.52, 0.24), (0.5, 0.16)], CHROME, (0, 2.3, 0.1), 20, rot(x=-90))), LINE)
    dial = Skin(blob((1.1, 0.1, 1.1), (0, 2.45, 0.1), WHITE, detail=5))
    dial.decal(body, "back", shifted(oval(1.02, 1.02, 20), 0, 0.1), BONE, 0.02)
    dial.decal(body, "back", [(0, 0.1), (0.46, 0.1), (0.4, 0.34), (0.24, 0.5)], RED, 0.05)
    dial.line(body, "back", [(-0.08, 0.02), (0.36, 0.36)], 0.1, INK, 0.08, smooth=False)
    # A hose from the tank to the gun.
    body.put(tube(curve([(-0.3, 1.25, 2.2), (-0.7, 1.6, 2.75), (-1.3, 1.7, 2.6), (-1.45, 1.3, 2.05)], 5), 0.17, DARK, 8), 0.035)
    x, z = -1.45, 2.0
    gun = barrel([(0.2, -1.45), (0.62, -1.35), (0.72, -0.9), (0.72, 1.3), (0.62, 1.6)], bands((0.18, PURPLE), (1, TEAL)), x, z)
    body.put(gun, 0.055)
    for front in (-1.05, 1.5):
        body.put(barrel([(0.5, front), (0.86, front + 0.05), (0.92, front + 0.38), (0.6, front + 0.44)], YELLOW, x, z), LINE)
    skin = Skin(gun)
    for view, side in (("right", 1), ("left", -1)):
        stripe = [(-1.1, 1.72), (-0.7, 1.72), (-0.4, 2.28), (-0.8, 2.28)]
        for k in range(3):
            skin.decal(body, view, [((y + k * 0.62) * side, h) for y, h in stripe], BONE, 0.025)
    for side in (-1, 1):
        ball = blob((0.6, 0.5, 0.66), (x + side * 0.34, -1.15, z + 0.86), WHITE, detail=6)
        body.put(ball, LINE)
        eye = Skin(ball)
        eye.decal(body, "front", shifted(oval(0.27, 0.36, 12), x + side * 0.28, z + 0.84), INK, 0.02, gap=0.2)
        eye.decal(body, "front", shifted(oval(0.1, 0.12, 8), x + side * 0.28 - 0.04, z + 0.94), WHITE, 0.04)
    body.put(tube([(-0.5, 0.1, 0.5), (-0.95, 0.3, 1.3), (-1.4, 0.2, 1.7)], 0.2, PURPLE, 8), 0.035)
    plunger = toy.piece("Plunger")
    plunger.put(barrel([(0.23, 1.6), (0.23, 3.1)], bands((1, WOOD)), x, z, 10), LINE)
    plunger.put(barrel([(0.3, 2.95), (0.5, 3.05), (0.62, 3.4), (1.05, 3.8), (1.14, 4.08), (0.95, 4.1), (0.4, 3.6)], bands((0.8, RED), (1, mix(RED, WHITE, 0.2))), x, z, 22), LINE)
    return toy


def shine_bands(color):
    def pick(share, angle):
        side = math.sin(angle + 0.7)
        return mix(color, WHITE, 0.3) if side > 0.9 else mix(color, INK, 0.2) if side < -0.55 else color

    return pick


def launcher():
    toy = Toy("Launcher")
    body = toy.body
    grip(body, PURPLE)
    tubes = barrel([(0.95, -2.5), (0.98, -1.2), (1.0, 1.7), (0.95, 1.9)], bands((0.24, TEAL), (0.34, BONE), (1, TEAL)), z=1.8, sides=24)
    body.put(tubes, 0.055)
    body.put(barrel([(0.8, 1.75), (1.28, 1.85), (1.36, 2.4), (1.15, 2.5), (0.9, 2.3)], YELLOW, z=1.8, sides=24), LINE)
    body.put(barrel([(0.6, -2.7), (1.2, -3.15), (1.45, -3.1), (1.4, -2.75), (0.95, -2.2)], RED, z=1.8, sides=24), LINE)
    rocket = barrel([(0.74, 2.0), (0.76, 2.9), (0.7, 3.3), (0.5, 3.95), (0.2, 4.45), (0.04, 4.6)], bands((0.36, BONE), (1, RED)), z=1.8, sides=22)
    body.put(rocket, LINE)
    skin = Skin(tubes, rocket)
    # The rocket grins at whoever it is about to meet.
    for view, side in (("right", 1), ("left", -1)):
        skin.decal(body, view, shifted(oval(0.42, 0.5, 14), -3.55 * side, 2.14), WHITE, 0.03, rim=0.05, gap=0.2)
        skin.decal(body, view, shifted(oval(0.13, 0.2, 8), -3.6 * side, 2.12), INK, 0.06)
        skin.line(body, view, [(-3.95 * side, 1.62), (-3.4 * side, 1.5), (-2.85 * side, 1.72)], 0.1, INK, 0.03)
        for k in range(3):
            y = -1.05 + k * 0.55
            skin.decal(body, view, [(y * side - 0.1, 1.5), (y * side + 0.14, 1.5), (y * side + 0.34, 2.1), (y * side + 0.1, 2.1)], YELLOW, 0.03, rim=0.045)
    # The sight.
    body.put(blob((0.34, 0.6, 0.8), (0, -0.6, 2.95), STEEL, 4, detail=4), 0.035)
    body.put(barrel([(0.3, 0.05), (0.52, 0.1), (0.46, 0.7), (0.62, 1.15), (0.5, 1.2), (0.3, 0.9)], PURPLE, z=3.6, sides=18), LINE)
    toy.piece("Glow").put(blob((0.86, 0.12, 0.86), (0, -1.05, 3.6), CELL, detail=6), 0)
    body.put(blob((0.56, 0.62, 1.2), (0, -1.5, 0.45), PURPLE, 3.2, detail=6), LINE)
    ring = [(0, -0.75 + math.cos(a) * 0.4, 0.45 + math.sin(a) * 0.34) for a in [i / 14 * TAU for i in range(14)]]
    body.put(tube(ring, 0.07, YELLOW, 6, closed=True), 0.03)
    return toy


def banana():
    toy = Toy("Bananas")
    skin_color, shade = rgb(255, 216, 50), rgb(238, 172, 34)
    path = curve([(0, 0.4, -1.35), (0, 0.02, -0.85), (0, -0.2, -0.1), (0, -0.05, 0.65), (0, 0.25, 1.1), (0, 0.5, 1.4)], 4)

    def width(t):
        return 0.1 + 0.27 * math.sin(min(t * 1.12, 1) * math.pi) ** 0.55

    # Five flat sides, as a real one has.
    shape = tube(path, width, skin_color, 5)
    shape.colors = [skin_color if i % 5 in (0, 1, 2) else shade for i in range(len(shape.verts))]
    toy.body.put(shape, LINE)
    toy.body.put(blob((0.24, 0.24, 0.24), (0, 0.42, -1.4), rgb(110, 78, 40), detail=4), 0.025)
    toy.body.put(tube([(0, 0.48, 1.36), (0, 0.6, 1.62)], 0.12, rgb(150, 150, 60), 6), 0.03)
    wrap = Skin(shape)
    for view, side in (("right", 1), ("left", -1)):
        wrap.decal(toy.body, view, shifted(oval(0.36, 0.3, 12), -0.1 * side, -0.15), rgb(70, 150, 220), 0.02, rim=0.03, rim_color=WHITE, gap=0.2)
    return toy


TOYS = [ray_gun, hammer, plunger_blaster, launcher, banana]
