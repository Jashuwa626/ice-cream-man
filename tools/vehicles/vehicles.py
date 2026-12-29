"""The eight vehicles. Each one is a function that returns a Car."""

import math

from mathutils import Vector

from carkit import (
    CHERRY, CHOCOLATE, CHROME, GOLD, INK, MINT, OUTLINE, SPRINKLES, STEEL, STRAWBERRY, VANILLA, WAFFLE, WAFFLE_LINE,
    WELL, WHITE, Car, Skin, blob, cherry, curve, drips, lathe, loft, mix, outward, oval, rect, rgb, ring_path, rot, scoop,
    shifted, shine, sprinkle, star5, swirl, tube, waffle_cone,
)

SIDES = ((1, "right"), (-1, "left"))
SEAM = mix(INK, WHITE, 0.08)


def two_tone(upper, lower, line, tilt=0.0):
    """Paint that changes at a height, leaning by tilt along the body."""

    def paint(v, share):
        return shine(upper if v.z > line + v.y * tilt else lower, share)

    paint.cut = (line, tilt, upper, lower)
    return paint


def box(size, center, color, power=6, detail=7, turn=None):
    return blob(size, center, color, power, detail=detail, turn=turn)


def seams(car, skin, spots, low, high):
    for side, view in SIDES:
        for y in spots:
            skin.line(car.body, view, [(y * side, low), (y * side, high)], 0.07, SEAM, smooth=False)


def stripe(car, skin, points, color, lift=0.03):
    """An outline of (y, z) points on both sides."""
    for side, view in SIDES:
        skin.decal(car.body, view, [(y * side, z) for y, z in points], color, lift)


def awning(piece, side, x, y, z, width, colors, count=6, drop=0.75, reach=1.5):
    wide = width / count
    for i in range(count):
        turn = rot(y=side * 26)
        at = (side * (x + reach / 2), y - width / 2 + wide * (i + 0.5), z - drop / 2)
        piece.put(box((reach * 1.15, wide * 0.98, 0.22), at, colors[i % 2], 5, 3, turn), 0.05)
        edge = (side * (x + reach * 1.0), at[1], z - drop - 0.1)
        piece.put(blob((0.24, wide * 0.94, 0.55), edge, colors[i % 2], 2.6, detail=3), 0)


def cone_sign(car, skin, y, z, size):
    """A painted ice cream cone."""
    for side, view in SIDES:
        x = y * side
        skin.decal(car.body, view, [(x - size * 0.3, z), (x, z - size * 0.85), (x + size * 0.3, z)], WAFFLE, 0.05, to=WAFFLE_LINE, rim=0.06)
        skin.decal(car.body, view, shifted(oval(size * 0.86, size * 0.72, 20), x, z + size * 0.22), STRAWBERRY, 0.09, rim=0.06)
        skin.decal(car.body, view, shifted(oval(size * 0.24, size * 0.22, 12), x, z + size * 0.66), CHERRY, 0.13, rim=0.05)
        skin.decal(car.body, view, shifted(oval(size * 0.2, size * 0.12, 10), x - size * 0.2, z + size * 0.4), WHITE, 0.15)


def van():
    car = Car("IceCreamVan", 7.4, 5.4, 12.5)
    cream, red, pale = rgb(252, 243, 224), rgb(226, 72, 72), rgb(255, 214, 206)
    hull = loft([(6.55, 3.3, -2.5, 1.2), (6.1, 3.72, -2.9, 1.8), (2, 3.75, -3, 1.9), (-3.8, 3.75, -3, 1.9), (-5.6, 3.68, -2.9, 1.6), (-6.45, 3.35, -2.5, 1.15)],
                two_tone(cream, red, -0.85, 0.02), 6)
    cabin = loft([(6.35, 3.2, 0, 3.3), (5.9, 3.5, 0, 3.75), (0, 3.55, 0, 3.9), (-2.7, 3.45, 0, 3.7), (-3.4, 3.3, 0, 3.1), (-4.7, 3.05, 0, 1.7)],
                 cream, 6, top=0.93)
    for shape in (hull, cabin):
        car.body.put(shape, OUTLINE)
    skin = Skin(hull, cabin)
    # Red roof cap with frosting that runs over its edge.
    car.body.put(loft([(6.2, 3.1, 3.4, 3.95), (5.7, 3.35, 3.4, 4.15), (-2.2, 3.3, 3.4, 4.1), (-3, 3.0, 3.3, 3.8)], red, 6), OUTLINE)
    drips(car.body, ring_path(3.38, 4.35, 3.55, 32, 6, 1.6), VANILLA, 0.95, 0.27, 2)
    skin.window(car.body, "front", rect(0, 2.75, 5.0, 1.15, 0.35))
    skin.line(car.body, "front", [(-2.4, 1.25), (0, 1.1), (2.4, 1.25)], 0.07)
    for side, view in SIDES:
        skin.window(car.body, view, rect(-2.35 * side, 2.45, 1.5, 1.45, 0.35), 1)
        # The serving hatch: warm light, a shelf, and an awning.
        skin.decal(car.body, view, rect(2.2 * side, 1.75, 4.6, 2.1, 0.25), rgb(255, 214, 128), 0.03, to=rgb(250, 158, 92), rim=0.16, rim_color=red)
        for i, color in enumerate((STRAWBERRY, VANILLA, MINT, CHOCOLATE)):
            skin.decal(car.body, view, shifted(oval(0.78, 0.7, 14), (0.75 + i * 0.96) * side, 1.15), color, 0.09, rim=0.05)
        car.body.put(box((0.8, 4.9, 0.22), (side * 3.95, 2.2, 0.62), CHROME, 6, 5), 0.05)
        awning(car.body, side, 3.45, 2.2, 3.15, 5, (red, cream))
    stripe(car, skin, [(-6, -0.75), (6.2, -0.5), (6.2, -0.72), (-6, -0.97)], GOLD)
    cone_sign(car, skin, -2.4, 0.5, 1.15)
    seams(car, skin, (-1.35, -3.5), -2, 1.5)
    skin.window(car.body, "back", rect(0, 2.3, 3.6, 1.4, 0.3), 1)
    skin.line(car.body, "back", [(0, -2), (0, 1.3)], 0.08, smooth=False)
    car.tail_lights(skin, 2.75, -0.1)
    car.arches(skin, 3.75, mix(cream, red, 0.1), -2.6)
    car.bumper(-6.75, 3.7, -2.35)
    car.bumper(6.8, 3.7, -2.35)
    car.mirrors(3.5, -4.0, 1.9, red)
    car.eyes(skin, 2.05, 0.05, 1.9, 1.9, rgb(66, 140, 196), mix(cream, rgb(214, 190, 160), 0.4), 0.14, -0.06, frame=red)
    car.grin(skin, -1.35, 2.7, 1.25)
    car.snore(skin, -1.4, 0.95)
    top = car.piece("Topper")
    at = (0, 2.5, 3.6)
    top.put(lathe([(1.5, 0.3), (1.6, 0.4), (1.6, 0.75), (1.2, 0.9)], STEEL, at, 20), 0.05)
    waffle_cone(top, (0, 2.5, 7.6), 1.95, 3.3)
    scoop(top, (0, 2.5, 8.35), 4.0, STRAWBERRY)
    scoop(top, (0, 2.5, 10.4), 3.0, VANILLA)
    cherry(top, (0, 2.5, 12.1), 1.05)
    car.trim, car.spokes = red, 5
    return car


def buggy():
    car = Car("ScoopBuggy", 6.8, 4.8, 10.5)
    blue, sun = rgb(46, 150, 206), rgb(252, 190, 62)
    tub = loft([(5.3, 2.7, -1.9, 0.7), (4.6, 3.25, -2.5, 1.2), (2, 3.4, -2.7, 1.0), (-1.4, 3.4, -2.7, 0.9), (-3.6, 3.2, -2.6, 1.0), (-4.9, 2.8, -2.2, 0.55), (-5.45, 2.3, -1.8, 0.05)],
               two_tone(blue, mix(blue, INK, 0.35), -1.7), 4)
    car.body.put(tub, OUTLINE)
    skin = Skin(tub)
    pit = loft([(1.6, 2.3, 0.6, 1.3), (1.2, 2.6, 0.5, 1.35), (-1.6, 2.6, 0.5, 1.3), (-2.1, 2.3, 0.6, 1.2)], WELL, 6)
    car.body.put(pit, 0)
    for side in (-1, 1):
        car.body.put(box((1.9, 0.6, 2.4), (side * 1.15, 1.35, 1.9), sun, 4, 6, rot(x=-10)), 0.06)
        car.body.put(box((1.9, 1.5, 0.6), (side * 1.15, 0.35, 1.05), sun, 4, 6), 0.06)
        # The roll cage.
        car.body.put(tube(curve([(side * 2.9, -2.3, 0.9), (side * 2.55, -1.5, 2.8), (side * 2.4, -0.6, 3.75), (side * 2.4, 1.6, 3.8), (side * 2.6, 3.1, 1.1)], 5), 0.2, WHITE, 8), 0.055)
    for y, z in ((-0.7, 3.75), (1.6, 3.8)):
        car.body.put(tube([(-2.4, y, z), (0, y, z + 0.12), (2.4, y, z)], 0.2, WHITE, 8), 0.055)
    # A surfboard's worth of roof, striped.
    car.body.put(loft([(2.1, 1.7, 3.9, 4.15), (1.5, 2.3, 3.9, 4.2), (-0.8, 2.3, 3.85, 4.2), (-1.7, 1.6, 3.8, 4.05)], lambda v, s: sun if abs(v.x) < 0.7 else blue, 5), 0.06)
    car.body.put(tube([(-2.6, -2.15, 1.0), (-2.3, -1.6, 2.4), (2.3, -1.6, 2.4), (2.6, -2.15, 1.0)], 0.13, CHROME, 7), 0.045)
    car.body.put(box((4.4, 0.1, 1.25), (0, -1.9, 1.7), rgb(150, 212, 234), 6, 5, rot(x=-20)), 0.03)
    ring = [(1.15 + math.cos(a) * 0.62, -1.15 + math.sin(a) * 0.2, 1.75 + math.sin(a) * 0.6) for a in [i / 16 * math.tau for i in range(16)]]
    car.body.put(tube(ring, 0.09, INK, 6, closed=True), 0)
    stripe(car, skin, [(-4.4, -0.3), (4.4, 0.25), (4.4, -0.3), (-4.4, -0.75)], sun)
    stripe(car, skin, [(-3.6, -0.85), (4.4, -0.42), (4.4, -0.62), (-3.6, -1.02)], WHITE)
    for side, view in SIDES:
        skin.decal(car.body, view, shifted(oval(1.7, 1.7, 26), 0.2 * side, -0.55), WHITE, 0.07, rim=0.1)
        skin.decal(car.body, view, shifted(star5(0.6), 0.2 * side, -0.55), CHERRY, 0.12)
    skin.decal(car.body, "top", [(-0.65, -4.9), (0.65, -4.9), (0.75, -2.4), (-0.75, -2.4)], sun, 0.03)
    car.tail_lights(skin, 2.0, -0.1, 0.8, 0.8)
    car.arches(skin, 3.35, sun, -2.3, 0.5)
    car.bumper(-5.75, 2.9, -1.95, WHITE, 0.3)
    car.bumper(5.6, 2.9, -1.7, WHITE, 0.3)
    car.pipes(1.2, 5.1, -1.6)
    car.eyes(skin, 1.65, -0.1, 1.5, 1.45, rgb(66, 60, 76), blue, 0.0, frame=sun, pupil=0.86)
    car.grin(skin, -1.2, 1.7, 0.85)
    car.snore(skin, -1.3, 0.75)
    top = car.piece("Topper")
    top.put(loft([(4.6, 2.0, 0.9, 1.7), (4.0, 2.5, 0.9, 1.9), (2.7, 2.5, 0.9, 1.9), (2.2, 2.2, 0.9, 1.75)], WAFFLE, 5), 0.06)
    for x, color in ((-1.45, MINT), (1.45, STRAWBERRY)):
        scoop(top, (x, 3.4, 2.15), 2.5, color)
    scoop(top, (0, 3.4, 3.7), 2.5, VANILLA)
    cherry(top, (0, 3.4, 5.15), 0.85)
    car.trim, car.spokes = sun, 6
    return car


def hauler():
    car = Car("BigDipper", 8.2, 5.8, 14.5)
    brown, red, cocoa = rgb(132, 84, 60), rgb(214, 56, 58), rgb(84, 50, 40)
    nose = loft([(-2.2, 3.7, -2.9, 1.7), (-4.8, 3.6, -3, 1.65), (-6.6, 3.45, -2.9, 1.35), (-7.5, 3.1, -2.5, 0.95)], two_tone(brown, cocoa, -1.5), 5)
    cab = loft([(1.0, 3.7, -2.9, 4.0), (0.4, 3.95, -2.9, 4.3), (-1.7, 3.9, -2.9, 4.2), (-2.4, 3.7, -2.9, 3.6), (-3.3, 3.5, -2.8, 1.8)], two_tone(brown, cocoa, -1.5), 6, top=0.93)
    bed = loft([(7.5, 3.6, -2.6, -0.6), (7.0, 4.0, -2.9, -0.3), (1.2, 4.0, -2.9, -0.3), (0.8, 3.8, -2.9, -0.5)], cocoa, 7)
    # The load is a glass sundae dish on its side, full to the brim.
    tank = loft([(7.35, 2.6, -0.2, 2.9), (6.8, 3.55, -0.5, 3.5), (4.2, 3.75, -0.6, 3.7), (1.7, 3.6, -0.5, 3.55), (1.1, 2.7, -0.2, 3.0)],
                lambda v, s: shine(VANILLA if v.z > 1.9 else STRAWBERRY if v.z > 0.7 else CHOCOLATE, 0.3 + s * 0.6), 3)
    for shape in (nose, cab, bed, tank):
        car.body.put(shape, OUTLINE)
    skin = Skin(nose, cab, bed, tank)
    for y in (2.1, 4.2, 6.3):
        car.body.put(tube([(math.cos(a) * 3.84, y, 1.5 + math.sin(a) * 2.22) for a in [i / 26 * math.tau for i in range(26)]], 0.17, CHROME, 7, closed=True), 0.045)
    drips(car.body, ring_path(2.9, 2.45, 3.15, 30, 4, 4.2), CHOCOLATE, 1.1, 0.3, 3)
    skin.window(car.body, "front", rect(0, 3.0, 6.0, 1.6, 0.4))
    car.body.put(box((7.0, 1.1, 0.3), (0, -2.7, 4.15), red, 5, 6, rot(x=-10)), 0.06)
    for x in (-2, -1, 0, 1, 2):
        car.body.put(blob((0.55, 0.4, 0.32), (x * 1.2, -1.6, 4.42), rgb(255, 206, 92), 2.4, detail=4), 0.045)
    for side, view in SIDES:
        skin.window(car.body, view, rect(-1.05 * side, 2.8, 2.1, 1.6, 0.35))
        # Stacks behind the cab.
        car.body.put(tube([(side * 3.5, 1.05, -0.4), (side * 3.5, 1.05, 4.9), (side * 3.5, 1.4, 5.7)], 0.36, CHROME, 10), 0.05)
        car.body.put(tube([(side * 3.5, 1.05, 1.2), (side * 3.5, 1.05, 3.4)], 0.46, STEEL, 10), 0.045)
        car.body.put(box((0.7, 3.0, 0.35), (side * 4.1, -0.6, -2.5), CHROME, 5, 5), 0.05)
    car.door(skin, -0.95, 0.4, 2.7, 3.6)
    stripe(car, skin, [(-7.0, 0.0), (0.9, 0.35), (0.9, -0.25), (-7.0, -0.45)], red)
    stripe(car, skin, [(-7.0, -0.6), (0.9, -0.4), (0.9, -0.58), (-7.0, -0.78)], GOLD)
    skin.decal(car.body, "top", [(-0.8, -7.2), (0.8, -7.2), (1.0, -3.4), (-1.0, -3.4)], red, 0.03)
    car.tail_lights(skin, 3.0, -1.4, 1.1, 0.7)
    car.arches(skin, 4.0, red, -2.8, 0.5)
    car.bumper(-7.9, 4.0, -2.4, CHROME, 0.6)
    car.bumper(7.7, 3.9, -2.4, CHROME, 0.4)
    car.mirrors(3.9, -2.5, 2.7, red)
    car.eyes(skin, 2.15, -0.05, 2.0, 1.55, rgb(232, 150, 52), rgb(158, 106, 78), 0.46, -0.1, frame=CHROME)
    car.grit(skin, -1.6, 3.2, 0.8, -0.4, 7)
    car.snore(skin, -1.5, 1.1)
    top = car.piece("Topper")
    at = (0, 3.7, 3.9)
    swirl(top, (at[0], at[1], at[2] - 0.5), 2.5, 3.6, VANILLA, 3)
    cherry(top, (0, 3.7, 7.5), 1.5)
    car.trim, car.spokes = red, 6
    return car


def cruiser():
    car = Car("PoliceCar", 7.4, 4.6, 13)
    navy, pale = rgb(44, 58, 98), rgb(246, 244, 238)
    hull = loft([(6.7, 3.2, -1.9, 0.5), (6.1, 3.62, -2.5, 0.95), (3.4, 3.75, -2.6, 1.05), (-2.6, 3.75, -2.6, 0.95), (-5.3, 3.6, -2.5, 0.65), (-6.75, 3.2, -2.1, 0.2)],
                lambda v, s: shine(pale if -2.35 < v.y < 3.0 and v.z > -1.6 else navy, s), 5.5, steps=5)
    cabin = loft([(4.7, 2.7, 0.4, 0.95), (3.4, 2.95, 0.4, 2.45), (2.2, 3.05, 0.4, 2.85), (-0.6, 3.05, 0.4, 2.85), (-1.4, 2.95, 0.4, 2.45), (-2.9, 2.7, 0.4, 0.95)],
                 lambda v, s: shine(pale if v.z > 2.45 else navy, s), 6, top=0.88)
    for shape in (hull, cabin):
        car.body.put(shape, OUTLINE)
    skin = Skin(hull, cabin)
    skin.window(car.body, "front", rect(0, 1.75, 4.9, 1.1, 0.3))
    skin.window(car.body, "back", rect(0, 1.75, 4.6, 1.0, 0.3), 1)
    for side, view in SIDES:
        skin.window(car.body, view, [(y * side, z) for y, z in ((-1.9, 1.15), (0.3, 1.15), (0.3, 2.3), (-1.05, 2.3))], 1)
        skin.window(car.body, view, [(y * side, z) for y, z in ((0.65, 1.15), (3.3, 1.15), (2.7, 2.3), (0.65, 2.3))], 1)
        # A gold star on the door, with a little cone for a badge number.
        skin.decal(car.body, view, shifted(star5(0.95, 0.52), -0.85 * side, -0.55), GOLD, 0.05, rim=0.09)
        skin.decal(car.body, view, shifted(oval(0.62, 0.62, 16), -0.85 * side, -0.55), pale, 0.1, rim=0.04)
        skin.decal(car.body, view, [(x + -0.85 * side, z - 0.55) for x, z in ((-0.13, 0.02), (0, -0.25), (0.13, 0.02))], WAFFLE, 0.16)
        skin.decal(car.body, view, shifted(oval(0.3, 0.26, 10), -0.85 * side, -0.46), STRAWBERRY, 0.17)
    car.door(skin, -0.85, -0.45, 2.4, 2.4)
    car.door(skin, 1.65, -0.45, 2.2, 2.4)
    stripe(car, skin, [(-6.2, -0.05), (-2.5, 0.12), (-2.5, -0.16), (-6.2, -0.33)], GOLD)
    stripe(car, skin, [(3.2, 0.2), (6.2, 0.2), (6.2, -0.08), (3.2, -0.08)], GOLD)
    skin.decal(car.body, "top", [(-1.1, -6.2), (1.1, -6.2), (1.4, -3.2), (-1.4, -3.2)], mix(navy, INK, 0.25), 0.03)
    for x in (-2.0, 2.0):
        skin.line(car.body, "top", [(x * 0.8, -6.1), (x, -3.1)], 0.07)
    car.tail_lights(skin, 2.45, -0.3, 1.4, 0.65)
    car.arches(skin, 3.72, mix(navy, INK, 0.2), -2.2, 0.36)
    car.bumper(-7.0, 3.6, -1.95, STEEL, 0.36)
    car.bumper(6.95, 3.6, -1.75, STEEL, 0.36)
    for side in (-1, 1):
        car.body.put(tube(curve([(side * 1.35, -7.15, -2.3), (side * 1.35, -7.45, -1.4), (side * 1.25, -7.3, -0.75)], 4), 0.19, INK, 8), 0)
    car.body.put(tube([(-1.3, -7.42, -1.35), (1.3, -7.42, -1.35)], 0.16, INK, 8), 0)
    car.pipes(2.2, 6.7, -1.95, 0.26)
    car.mirrors(3.3, -2.0, 1.3, navy)
    car.eyes(skin, 2.15, -0.35, 1.75, 1.2, rgb(84, 160, 220), mix(navy, WHITE, 0.12), 0.34, 0.24, frame=CHROME)
    car.grit(skin, -1.35, 2.2, 0.55, -0.12, 6, 0.1)
    car.snore(skin, -1.4, 0.8)
    top = car.piece("Topper")
    top.put(box((5.3, 1.3, 0.35), (0, 0.78, 3.0), INK, 6, 6), 0.03)
    top.put(box((0.9, 1.1, 0.7), (0, 0.78, 3.4), CHROME, 5, 5), 0.05)
    waffle_cone(top, (0, 0.78, 4.7), 0.6, 1.05)
    scoop(top, (0, 0.78, 4.95), 1.3, MINT)
    for side, tag, color in ((1, "L", rgb(238, 58, 66)), (-1, "R", rgb(62, 132, 240))):
        car.piece("Lamp" + tag).put(box((1.75, 1.15, 0.75), (side * 1.55, 0.78, 3.5), color, 4.5, 6), 0.05)
    car.trim, car.spokes = pale, 5
    return car


def tank():
    car = Car("SundaeTank", 8.2, 5, 12)
    mint, cocoa = rgb(120, 196, 150), rgb(116, 78, 60)
    deep = rgb(82, 152, 116)

    def camo(v, share):
        a = math.sin(v.x * 1.1 + v.y * 0.9) + math.sin(v.y * 1.7 - v.z * 1.6 + 1) + math.sin(v.x * 1.9 + v.z * 1.3)
        return shine(deep if a > 0.95 else rgb(172, 226, 186) if a < -1.35 else mint, share)

    hull = loft([(6.0, 2.3, -1.9, 1.3), (5.5, 2.5, -2.4, 1.8), (0, 2.5, -2.6, 1.9), (-4.4, 2.5, -2.4, 1.6), (-6.2, 2.3, -1.5, 0.75)], camo, 6)
    deck = loft([(6.1, 3.7, 0.0, 1.2), (5.6, 4.3, -0.15, 1.6), (-3.8, 4.3, -0.15, 1.55), (-5.4, 4.2, -0.2, 1.15), (-6.45, 3.8, -0.6, 0.85)], camo, 6)
    brow = loft([(-5.0, 3.6, -1.6, 1.0), (-6.35, 3.5, -1.7, 0.9), (-6.6, 3.1, -1.5, 0.7)], mint, 6)
    for shape in (hull, deck, brow):
        car.body.put(shape, OUTLINE)
    skin = Skin(hull, deck, brow)
    drips(car.body, ring_path(4.22, 5.8, 1.15, 44, 7), cocoa, 1.0, 0.3, 4)
    for side, view in SIDES:
        car.body.put(box((2.5, 10.6, 0.3), (side * 4.85, 0, 0.12), mint, 7, 6), 0.055)
        for i in range(4):
            y = (-3.3 + i * 2.2)
            # Side skirts made of wafers.
            car.body.put(box((0.32, 2.0, 1.25), (side * 6.05, y, -0.15), WAFFLE, 7, 5), 0.055)
            plate = Skin(box((0.32, 2.0, 1.25), (side * 6.05, y, -0.15), WAFFLE, 7, 5))
            for k in (-0.5, 0, 0.5):
                plate.line(car.body, view, [((y + k) * side, -0.65), ((y + k) * side, 0.35)], 0.07, WAFFLE_LINE, smooth=False)
            plate.line(car.body, view, [((y - 0.85) * side, -0.15), ((y + 0.85) * side, -0.15)], 0.07, WAFFLE_LINE, smooth=False)
        car.body.put(tube([(side * 3.2, 5.9, 0.6), (side * 3.2, 6.6, 0.8), (side * 3.2, 6.8, 1.4)], 0.34, STEEL, 9), 0.05)
        for k in range(5):
            wheel_y = -3.4 + k * 1.7
            car.body.put(lathe([(0.2, -0.2), (1.25, -0.2), (1.3, 0.1), (0.7, 0.2), (0.6, 0.05), (0.3, 0.05), (0.28, 0.25), (0.1, 0.27)],
                               lambda s, a: mint if s < 0.6 else CHROME, (side * 5.35, wheel_y, -2.4), 16, rot(y=side * 90)), 0.045)
    car.tail_lights(skin, 3.2, 0.5, 0.9, 0.5)
    car.eyes(skin, 2.15, -0.1, 1.75, 1.35, rgb(214, 74, 66), deep, 0.36, 0.36, frame=cocoa, pupil=0.52)
    car.grit(skin, -1.2, 2.5, 0.65, -0.3, 6)
    car.snore(skin, -1.2, 0.75)
    top = car.piece("Topper")
    turret = loft([(3.6, 1.9, 1.7, 3.5), (3.0, 2.5, 1.6, 4.1), (0.5, 2.7, 1.6, 4.3), (-1.2, 2.4, 1.6, 4.0), (-2.1, 1.7, 1.8, 3.3)], camo, 4, top=0.86)
    top.put(turret, OUTLINE)
    side_skin = Skin(turret)
    for side, view in SIDES:
        side_skin.decal(top, view, shifted(star5(0.72, 0.5), 1.0 * side, 2.8), WHITE, 0.05, rim=0.09, rim_color=cocoa)
    top.put(lathe([(1.0, 0), (1.05, 0.25), (0.95, 0.5), (0.2, 0.62)], cocoa, (0.8, 1.7, 4.15), 20), 0.05)
    top.put(tube([(-1.5, 2.6, 4.0), (-1.55, 2.9, 7.4)], 0.06, INK, 5), 0)
    top.put(blob((1.2, 0.08, 0.75), (-2.1, 2.9, 7.0), CHERRY, 4, detail=5), 0.045)
    # The barrel leans up as the server aims it.
    lean = rot(x=78)

    def along(shape, reach):
        shape.verts = [lean @ v for v in shape.verts]
        for v in shape.verts:
            v.y += -1.5
            v.z += 3.6
        return shape

    top.put(along(lathe([(0.95, -0.4), (1.0, 0.5), (0.72, 0.6), (0.7, 2.4)], STEEL, (0, 0, 0), 20), 0), 0.055)
    cone_color = lambda s, a: WAFFLE_LINE if min((a / math.tau * 12 + s * 5) % 1, (a / math.tau * 12 - s * 5) % 1) < 0.2 else WAFFLE
    rows = 10
    top.put(along(lathe([(0.8 + 0.75 * i / rows, 1.8 + 2.6 * i / rows) for i in range(rows + 1)] + [(1.75, 4.4), (1.75, 4.75), (1.35, 4.75), (1.2, 4.2)], cone_color, (0, 0, 0), 36), 0), OUTLINE)
    load = car.piece("Load")
    tip = lean @ Vector((0, 0, 4.95))
    ball = blob((2.75, 2.75, 2.75), (0, tip.y - 1.5, tip.z + 3.6), STRAWBERRY, 2.1, detail=10)
    load.put(ball, 0.06)
    sprinkle(load, Skin(ball), [(0.6, tip.y - 1.2), (-0.7, tip.y - 1.6), (0.1, tip.y - 2.2), (-0.2, tip.y - 0.9)], 0.36)
    car.trim, car.spokes = cocoa, 6
    return car


def fire_engine():
    car = Car("FireTruck", 8, 5.8, 14.5)
    red, cream, dark = rgb(218, 46, 44), rgb(250, 244, 230), rgb(160, 30, 36)
    cab = loft([(-1.2, 3.8, -2.9, 3.7), (-1.8, 4.0, -3, 4.1), (-5.2, 4.0, -3, 4.1), (-6.3, 3.95, -3, 3.6), (-7.1, 3.8, -2.9, 1.7), (-7.45, 3.5, -2.5, 1.2)],
               two_tone(red, dark, -1.9), 6)
    roof = loft([(-1.5, 3.5, 3.7, 4.3), (-2.0, 3.8, 3.7, 4.55), (-5.0, 3.8, 3.7, 4.55), (-6.0, 3.5, 3.6, 4.1)], cream, 6)
    back = loft([(7.4, 3.6, -2.7, 1.9), (6.9, 4.0, -3, 2.4), (-0.6, 4.0, -3, 2.4), (-1.3, 3.8, -2.9, 2.1)], two_tone(red, dark, -1.9), 7)
    for shape in (cab, roof, back):
        car.body.put(shape, OUTLINE)
    skin = Skin(cab, back)
    skin.window(car.body, "front", rect(0, 2.75, 6.3, 1.55, 0.35))
    for side, view in SIDES:
        skin.window(car.body, view, rect(-5.1 * side, 2.55, 1.7, 1.5, 0.3), 1)
        skin.window(car.body, view, rect(-2.75 * side, 2.55, 1.9, 1.5, 0.3), 1)
        # Roller lockers full of gear.
        for k in range(3):
            y = 0.35 + k * 2.35
            low = 0.45 if k == 1 else 0.4
            skin.decal(car.body, view, rect(y * side, 1.0, 2.0, 1.75, 0.12), rgb(206, 212, 224), low * 0 + 0.03, to=rgb(150, 158, 176), rim=0.09)
            for row in range(5):
                skin.line(car.body, view, [((y - 0.9) * side, 0.4 + row * 0.3), ((y + 0.9) * side, 0.4 + row * 0.3)], 0.05, STEEL, 0.07, smooth=False)
        # A ladder over the lockers.
        for z in (2.65, 3.35):
            car.body.put(tube([(side * 3.75, -0.6, z), (side * 3.75, 7.2, z)], 0.12, CHROME, 7), 0.045)
        for k in range(9):
            car.body.put(tube([(side * 3.75, -0.2 + k * 0.9, 2.65), (side * 3.75, -0.2 + k * 0.9, 3.35)], 0.09, CHROME, 6), 0.035)
        car.body.put(lathe([(0.15, 0), (0.55, 0), (0.6, 0.35), (0.45, 0.7), (0.1, 0.8)], rgb(70, 150, 246), (side * 2.4, -3.5, 4.5), 16), 0.05)
    car.body.put(blob((1.5, 0.5, 0.9), (0, -5.75, 4.65), GOLD, 3, detail=6), 0.055)
    stripe(car, skin, [(-7.2, -0.35), (7.2, -0.35), (7.2, -0.95), (-7.2, -0.95)], cream)
    stripe(car, skin, [(-7.2, -0.56), (7.2, -0.56), (7.2, -0.72), (-7.2, -0.72)], GOLD, 0.07)
    for side, view in SIDES:
        skin.decal(car.body, view, shifted(oval(1.5, 1.5, 24), -3.95 * side, 0.55), GOLD, 0.05, rim=0.09)
        flame = [(0, 0.62), (0.3, 0.15), (0.42, -0.2), (0.22, -0.5), (-0.22, -0.5), (-0.42, -0.2), (-0.2, 0.1)]
        skin.decal(car.body, view, [(x - 3.95 * side, z + 0.55) for x, z in flame[::-1]], CHERRY, 0.1)
    seams(car, skin, (-6.1, -1.6), -1.9, 3.3)
    for x in range(-3, 4):
        skin.decal(car.body, "back", [(x * 1.05 - 0.45, -2.4), (x * 1.05 - 0.05, -2.4), (x * 1.05 + 0.45, -1.4), (x * 1.05 + 0.05, -1.4)], rgb(255, 216, 70), 0.03)
    car.tail_lights(skin, 3.1, 0.4, 0.8, 1.5)
    car.arches(skin, 4.0, cream, -2.8, 0.42)
    car.bumper(-7.85, 4.1, -2.35, CHROME, 0.62)
    car.bumper(7.7, 3.9, -2.4, CHROME, 0.4)
    car.mirrors(4.0, -6.0, 2.6, cream)
    car.eyes(skin, 2.2, 0.15, 1.75, 1.95, rgb(58, 156, 226), dark, 0.1, 0.18, frame=CHROME)
    car.grin(skin, -1.3, 2.9, 1.35)
    car.snore(skin, -1.4, 1.0)
    top = car.piece("Topper")
    top.put(lathe([(1.7, 0), (1.75, 0.3), (1.4, 0.6), (0.85, 0.75), (0.75, 2.4), (0.95, 2.5), (0.95, 2.9)], CHROME, (0, 2.2, 2.35), 22), 0.05)
    gun = car.piece("Hose")
    gun.put(blob((1.9, 2.3, 1.8), (0, 2.5, 5.6), red, 3.2, detail=8), 0.06)
    for side in (-1, 1):
        gun.put(lathe([(0.1, 0), (0.6, 0), (0.62, 0.3), (0.3, 0.36)], CHROME, (side * 0.9, 2.5, 5.6), 16, rot(y=side * 90)), 0.045)
        gun.put(tube([(side * 0.55, 3.5, 5.7), (side * 0.75, 4.3, 5.9)], 0.13, INK, 7), 0)
    gun.put(outward(lathe([(0.62, 0.8), (0.6, 1.6), (0.75, 1.65), (0.75, 1.95), (0.55, 2.0), (0.5, 3.7), (0.68, 3.9), (1.05, 4.6), (1.2, 4.95), (1.0, 5.0), (0.55, 4.2)],
                  lambda s, a: red if 0.16 < s < 0.28 else GOLD if s > 0.72 else CHROME, (0, 2.2, 5.6), 20, rot(x=90))), 0.055)
    car.trim, car.spokes = cream, 6
    return car


def roadster():
    car = Car("LemonBolt", 7.6, 4.2, 13.5)
    lemon, coal, amber = rgb(255, 208, 34), rgb(48, 46, 58), rgb(236, 164, 20)
    hull = loft([(6.8, 3.4, -1.7, 0.75), (6.0, 3.8, -2.2, 1.15), (3.2, 3.9, -2.3, 1.15), (0.6, 3.62, -2.3, 0.85), (-2.4, 3.72, -2.3, 0.55), (-5.4, 3.7, -2.2, 0.05), (-6.9, 3.2, -1.95, -0.65)],
                two_tone(lemon, amber, -1.0, 0.09), 7, 28, 3, sharp=True)
    cabin = loft([(5.0, 2.0, 0.6, 1.2), (2.4, 2.65, 0.4, 2.2), (0.6, 2.8, 0.3, 2.45), (-0.4, 2.75, 0.3, 2.3), (-3.6, 2.5, 0.0, 0.4)],
                 two_tone(lemon, coal, 2.08), 5, 28, 3, sharp=True, top=0.78)
    for shape in (hull, cabin):
        car.body.put(shape, OUTLINE, flat=False)
    skin = Skin(hull, cabin)
    skin.window(car.body, "front", [(-2.05, 0.62), (2.05, 0.62), (1.75, 1.95), (-1.75, 1.95)])
    for side, view in SIDES:
        skin.window(car.body, view, [(y * side, z) for y, z in ((-2.3, 0.95), (1.9, 1.15), (1.7, 2.05), (-0.6, 2.1))])
        # Sharp creases, a side intake, and a lightning bolt.
        skin.decal(car.body, view, [(y * side, z) for y, z in ((1.4, -1.35), (3.0, 0.45), (3.6, 0.45), (2.3, -1.35))], coal, 0.04, rim=0.06)
        bolt = [(-2.6, 0.1), (0.4, 0.42), (0.0, -0.2), (1.25, -0.02), (-1.9, -1.35), (-0.95, -0.55), (-2.3, -0.72)]
        skin.decal(car.body, view, [(y * side, z) for y, z in bolt], WHITE, 0.05, rim=0.08, gap=0.4)
        skin.line(car.body, view, [(-6.0 * side, -0.75), (-3 * side, -0.35), (5.8 * side, 0.6)], 0.09, amber)
        car.body.put(box((0.5, 7.4, 0.35), (side * 3.75, 0.0, -2.15), coal, 6, 5), 0.05)
        skin.decal(car.body, "top", [(x * side, y) for x, y in ((0.55, -6.2), (0.95, -6.2), (1.45, -3.6), (0.8, -3.6))], coal, 0.03)
    # The splitter and the open engine.
    car.body.put(loft([(-6.0, 3.6, -2.2, -1.95), (-7.2, 3.4, -2.2, -1.95), (-7.6, 2.4, -2.18, -1.98)], coal, 7, sharp=True), 0.05)
    for k in range(4):
        car.body.put(box((3.0 - k * 0.25, 0.34, 0.2), (0, 3.3 + k * 0.7, 1.75 - k * 0.2), coal, 5, 4, rot(x=14)), 0.04)
    skin.decal(car.body, "back", rect(0, -0.1, 6.0, 0.8, 0.1), coal, 0.03, rim=0.06)
    for side in (-1, 1):
        bar = [(side * 0.7, 0.1), (side * 2.8, 0.22), (side * 2.8, -0.12), (side * 0.7, -0.05)]
        skin.decal(car.body, "back", bar, rgb(255, 70, 74), 0.09)
        car.body.put(box((0.16, 1.1, 0.7), (side * 0.9, 6.9, -1.7), coal, 6, 4), 0.03)
    car.pipes(0.55, 6.75, -1.05, 0.36)
    car.arches(skin, 3.78, coal, -2.0, 0.3)
    car.mirrors(3.0, -2.0, 1.15, lemon)
    car.eyes(skin, 2.15, -0.62, 1.8, 0.95, rgb(52, 164, 216), amber, 0.28, 0.34, frame=coal, pupil=0.72)
    car.grit(skin, -1.42, 2.7, 0.5, 0.22, 8, 0.14)
    car.snore(skin, -1.45, 0.62)
    top = car.piece("Topper")
    tail = 2.7 + 4.2
    for side in (-1, 1):
        top.put(box((0.26, 1.0, 1.9), (side * 2.4, tail - 0.5, 1.85), coal, 6, 5, rot(x=-14)), 0.05)
        top.put(box((0.24, 2.1, 1.1), (side * 3.85, tail, 2.8), coal, 6, 5), 0.05)
    top.put(loft([(tail + 0.95, 3.8, 2.95, 3.15), (tail, 3.8, 2.65, 2.95), (tail - 0.95, 3.8, 2.5, 2.65)], lemon, 5, sharp=True), 0.06)
    scoop(top, (0, 2.0, 2.35), 2.3, rgb(255, 240, 150))
    cherry(top, (0, 2.0, 3.85), 0.8)
    car.trim, car.spokes = lemon, 5
    return car


def cabriolet():
    car = Car("BonbonDiva", 7.2, 4.8, 12)
    pink, cream, rose = rgb(244, 118, 172), rgb(255, 240, 226), rgb(206, 72, 134)
    hull = loft([(6.3, 2.9, -1.8, 0.8), (5.7, 3.5, -2.5, 1.25), (3, 3.65, -2.7, 1.15), (-1.8, 3.65, -2.7, 0.95), (-4.4, 3.5, -2.6, 1.25), (-5.9, 3.25, -2.4, 1.05), (-6.35, 2.8, -1.9, 0.6)],
                two_tone(pink, cream, -1.05, -0.05), 4.2)
    car.body.put(hull, OUTLINE)
    skin = Skin(hull)
    pit = loft([(2.9, 2.4, 0.7, 1.45), (2.4, 2.75, 0.6, 1.5), (-1.0, 2.75, 0.5, 1.4), (-1.6, 2.4, 0.6, 1.3)], rgb(120, 40, 84), 6)
    car.body.put(pit, 0)
    # Tufted seats, shaped like shells.
    for side in (-1, 1):
        x = side * 1.25
        car.body.put(blob((2.1, 0.8, 2.3), (x, 1.9, 2.0), cream, 2.6, detail=8, turn=rot(x=-10)), 0.06)
        for k in (-0.6, 0, 0.6):
            car.body.put(tube([(x + k * 0.5, 1.45, 1.1), (x + k, 1.38, 2.2), (x + k * 1.05, 1.62, 2.9)], 0.05, rose, 5), 0)
        car.body.put(blob((2.1, 1.7, 0.6), (x, 0.8, 1.35), cream, 3, detail=6), 0.06)
        # Tail fins with a jewel at each tip.
        fin = loft([(6.75, 0.16, 0.7, 2.75), (6.0, 0.24, 0.5, 2.6), (3.6, 0.24, 0.4, 1.35)], pink, 4)
        for v in fin.verts:
            v.x += side * 3.05
        car.body.put(fin, OUTLINE)
        car.body.put(blob((0.5, 0.5, 0.95), (side * 3.05, 6.75, 1.75), rgb(255, 74, 96), 2.2, detail=6), 0.05)
    car.body.put(tube(curve([(-2.75, -1.75, 1.15), (-2.5, -1.45, 2.65), (0, -1.6, 2.95), (2.5, -1.45, 2.65), (2.75, -1.75, 1.15)], 5), 0.14, GOLD, 8), 0.05)
    car.body.put(box((4.8, 0.1, 1.5), (0, -1.65, 1.95), rgb(176, 224, 240), 5, 5, rot(x=-12)), 0.02)
    ring = [(1.25 + math.cos(a) * 0.65, -0.65 + math.sin(a) * 0.2, 2.0 + math.sin(a) * 0.62) for a in [i / 16 * math.tau for i in range(16)]]
    car.body.put(tube(ring, 0.09, cream, 6, closed=True), 0.035)
    heart = [(math.sin(t) ** 3 * 0.8, (13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) * 0.05) for t in [i / 24 * math.tau for i in range(24)]]
    for side, view in SIDES:
        skin.decal(car.body, view, shifted(heart, 0.4 * side, -0.05), rose, 0.05, rim=0.09, rim_color=GOLD, gap=0.4)
        skin.decal(car.body, view, shifted(oval(0.26, 0.16, 8), 0.4 * side - 0.36, 0.22), WHITE, 0.12)
        skin.line(car.body, view, [(-5.5 * side, 0.25), (-2 * side, -0.35), (2 * side, -0.5), (5.6 * side, 0.2)], 0.17, GOLD)
    car.door(skin, 0.4, -0.35, 3.0, 2.2, GOLD)
    for k in range(5):
        for side in (-1, 1):
            spot = skin.at("top", side * (0.55 + k * 0.42), -5.6 + k * 0.62, 0.04)
            car.body.put(blob((0.24, 0.24, 0.2), spot, WHITE, detail=2), 0)
    # A swan on the hood.
    car.body.put(tube(curve([(0, -4.6, 1.2), (0, -5.0, 1.8), (0, -5.35, 2.3), (0, -5.7, 2.15)], 5), 0.13, GOLD, 7), 0.045)
    car.body.put(blob((0.5, 1.1, 0.5), (0, -4.3, 1.45), GOLD, 2.2, detail=6), 0.045)
    car.arches(skin, 3.6, rose, -2.3, 0.42)
    car.bumper(-6.65, 3.3, -2.05, GOLD, 0.34)
    car.bumper(6.7, 3.3, -1.95, GOLD, 0.34)
    car.pipes(2.0, 6.3, -1.75, 0.26)
    car.mirrors(2.9, -1.7, 1.5, rose)
    car.eyes(skin, 1.95, 0.05, 1.75, 1.95, rgb(140, 96, 216), rgb(196, 104, 190), 0.2, -0.16, frame=cream, lashes=True, pupil=0.74)
    car.lips(skin, -1.35, 2.1, rgb(222, 40, 92))
    car.snore(skin, -1.35, 0.7)
    top = car.piece("Topper")
    x, y, z = 0, 4.3, 1.44
    scoop(top, (x, y, z + 0.6), 3.4, STRAWBERRY)
    for side in (-1, 1):
        top.put(blob((2.4, 0.95, 1.9), (side * 1.4, y, z + 3.35), cream, 2.5, detail=9, turn=rot(y=-side * 16),
                     warp=lambda p, v, s=side: (p.x, p.y * (0.55 + 0.45 * (v.x * s + 1) / 2), p.z * (0.45 + 0.55 * (v.x * s + 1) / 2))), 0.06)
        top.put(blob((1.2, 0.35, 0.95), (side * 1.75, y - 0.3, z + 3.45), rose, 2.2, detail=6, turn=rot(y=-side * 16)), 0)
        top.put(blob((0.75, 0.35, 1.9), (side * 0.75, y - 0.55, z + 2.35), cream, 3, detail=6, turn=rot(y=-side * 24)), 0.055)
    top.put(blob((0.95, 1.15, 1.05), (0, y, z + 3.2), GOLD, 2.6, detail=7), 0.055)
    car.trim, car.spokes = rose, 8
    return car


VEHICLES = [van, buggy, hauler, cruiser, tank, fire_engine, roadster, cabriolet]
