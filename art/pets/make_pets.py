"""Builds every pet, renders previews, and writes the meshes for Studio.

    blender --background --python art/pets/make_pets.py -- <output folder> [names]
"""

import json
import math
import os
import random
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from petkit import *  # noqa: E402,F403

PETS = {}
CREAM = (255, 238, 206)
GRAPHITE = (72, 68, 84)
STEEL = (188, 194, 210)
GOLD = (255, 196, 62)
CHERRY = (222, 44, 62)
WAFFLE = (228, 164, 90)
CHOCOLATE = (104, 62, 44)
# The sides of the snail's shell that carry a stripe, the same left and right.
COIL_STRIPES = (0, 1, 6, 7, 8, 9, 14, 15)


def pet(name, **look):
    def add(build):
        PETS[name] = (build, look)
        return build

    return add


def cherry(size=0.3):
    shape = ball(size, size, size * 0.92, CHERRY, 16, 10)
    shape.join(tube([(0, 0, size * 0.6, 0.035), (0.06, 0, size * 1.5, 0.03), (0.24, 0.02, size * 2.4, 0.045)], (86, 120, 52), 6, 3))
    return shape


def swirl(base, height, turns, color, light, lean=0.0):
    """Soft-serve: one rope of cream that winds up to a curled tip."""
    points = []
    steps = int(turns * 12)
    for i in range(steps + 1):
        t = i / steps
        angle = math.tau * turns * t + math.pi / 2
        r = base * (1 - t) ** 0.85
        points.append((math.cos(angle) * r, math.sin(angle) * r, height * t, base * (0.5 * (1 - t) ** 0.7 + 0.07)))
    points.append((points[-1][0] + 0.1 + lean, points[-1][1], height * 1.12, 0.02))
    shape = tube(points, color, 12, 1, stripe=light)
    shape.join(lathe([(base * 1.02, -0.05), (base * 0.95, height * 0.3), (base * 0.5, height * 0.68), (0, height * 0.95)], color, 18))
    return shape


@pet("Sprinkles", bounce=0.5)
def sprinkles(p):
    pleat = lambda a, z: 1 + 0.035 * math.copysign(abs(math.sin(a * 14)) ** 0.6, math.sin(a * 14))
    cup = lathe([(0.7, 0.62), (0.78, 0.6), (1.02, 1.72), (1.06, 1.76), (0.98, 1.78)], (255, 190, 206), 112, pleat)
    p.body(lathe([(0.7, 0.6), (0.79, 0.64), (1.03, 1.74)], (255, 190, 206), 24))
    p.piece("Body").join(cup.painted(lambda q: (244, 132, 164) if math.sin(math.atan2(q.y, q.x) * 14) < 0 else None))
    frost = lathe([(0.9, 1.7), (1.2, 1.74), (1.3, 1.92), (1.2, 2.12)], CREAM, 40, lambda a, z: 1 + 0.05 * math.sin(a * 9))
    p.piece("Body").join(frost)
    p.piece("Body").join(swirl(0.9, 1.1, 2.6, CREAM, (255, 214, 222)).at(0, 0, 2.1))
    p.piece("Body").join(cherry(0.27).at(0.05, 0, 3.42))
    rng = random.Random(4)
    for i in range(26):
        a, h = i / 26 * math.tau, rng.uniform(1.86, 2.1)
        color = [(255, 120, 150), (120, 200, 240), (255, 206, 90), (150, 220, 150), (190, 150, 240)][i % 5]
        rod = tube([(-0.075, 0, 0, 0.032), (0.075, 0, 0, 0.032)], color, 6, 1).turned(y=rng.uniform(0, 180))
        p.piece("Body").join(rod.moved(Matrix.Rotation(a, 4, "Z") @ Matrix.Translation((0, -1.29, h))))
    p.eyes(1.36, 0.36, 0.56, (84, 150, 220), (250, 170, 190), height=1.2, droop=0.14, lashes=2, brow=(196, 84, 116))
    p.mouth(1.0, 0.44, "open", curve_=0.16, drop=0.5)
    p.cheeks(1.08, 0.6, 0.12, (255, 120, 146), 0.05)
    p.arm((0.82, 0, 1.3), (1.28, -0.05, 1.02), (1.42, -0.32, 1.36), 0.12, CHOCOLATE, CREAM, cuff=(244, 132, 164))
    p.leg((0.36, 0, 0.72), (0.4, -0.04, 0.45), (0.42, 0, 0.26), 0.13, CHOCOLATE, (222, 70, 100))


@pet("Boingo", bounce=1.5)
def boingo(p):
    G, L, D = (98, 190, 82), (222, 240, 160), (58, 140, 62)
    body = loft(smooth([((0, 0.55, 0.35), 0.5, 0.45, 2.2), ((0, 0.42, 0.62), 0.86, 0.8, 2.3), ((0, 0.2, 1.1), 0.98, 0.92, 2.3),
                 ((0, -0.05, 1.55), 0.96, 0.9, 2.3), ((0, -0.2, 1.86), 1.1, 0.96, 2.4), ((0, -0.24, 2.18), 1.12, 0.92, 2.4),
                 ((0, -0.18, 2.46), 0.86, 0.72, 2.3), ((0, -0.1, 2.6), 0.4, 0.4, 2)], 3), G, 30)
    p.body(body)
    dome = lambda t: 0.72 * math.sqrt(max(0, 1 - t * t))
    p.piece("Body").join(p.sheet(0, 1.2, 0.74, dome, lambda t: -dome(t), L, 0.04, 22, 8, -0.995, 0.995))
    for x, y, z, r in ((0.55, 0.62, 2.2, 0.17), (-0.4, 0.68, 1.9, 0.22), (0.2, 0.86, 1.4, 0.2), (-0.62, 0.7, 1.2, 0.15), (0.05, 0.5, 2.42, 0.13)):
        p.piece("Body").join(ball(r, r * 0.6, r, D, 12, 6).at(x, y, z))
    for side in (-1, 1):
        p.piece("Body").join(ball(0.44, 0.42, 0.44, G, 18, 10).at(side * 0.58, -0.36, 2.62))
        p.piece("Body").join(ball(0.04, 0.03, 0.03, INK, 8, 5).at(side * 0.13, -1.14, 2.24))
    p.eyes(2.68, 0.58, 0.7, (244, 170, 44), D, height=1.0, droop=0.24, tilt=-0.05, on=(0.58, -0.74), pupil=0.55)
    p.mouth(1.98, 1.5, "smile", curve_=0.12, thick=0.04)

    def web(size, color):
        out = [(0, -0.12)]
        for toe, angle in enumerate((-38, -13, 13, 38)):
            a = math.radians(angle)
            out.append((math.sin(a - 0.12) * size * 0.95, math.cos(a - 0.12) * size * 0.95))
            out.append((math.sin(a) * size * 1.12, math.cos(a) * size * 1.12))
            out.append((math.sin(a + 0.12) * size * 0.95, math.cos(a + 0.12) * size * 0.95))
            if toe < 3:
                b = math.radians(angle + 12.7)
                out.append((math.sin(b) * size * 0.72, math.cos(b) * size * 0.72))
        foot = plate(list(reversed(out)), 0.09, color, 0.02).turned(x=90).at(0, 0, 0.06)
        for angle in (-38, -13, 13, 38):
            a = math.radians(angle)
            foot.join(ball(0.085, 0.1, 0.06, D, 8, 5).at(math.sin(a) * size * 1.08, -math.cos(a) * size * 1.08, 0.08))
        return foot

    hind = tube([(0.6, 0.5, 0.95, 0.42), (1.12, -0.02, 1.12, 0.36), (1.3, -0.28, 0.98, 0.26)], G, 12)
    hind.join(tube([(1.3, -0.26, 0.98, 0.25), (1.2, 0.3, 0.6, 0.2), (1.1, 0.5, 0.26, 0.15)], G, 10))
    hind.join(tube([(1.1, 0.5, 0.24, 0.15), (1.16, 0.1, 0.12, 0.12)], G, 8))
    hind.join(web(0.72, G).turned(z=24).at(1.18, 0.12, 0))
    p.pair("Leg", hind, (0.6, 0.5, 0.95))
    front = tube([(0.72, -0.5, 1.42, 0.26), (0.98, -0.66, 0.9, 0.17), (0.78, -0.86, 0.3, 0.13), (0.78, -0.9, 0.1, 0.13)], G, 10)
    front.join(web(0.42, G).turned(z=12).at(0.78, -0.84, 0))
    p.pair("Arm", front, (0.72, -0.5, 1.42))


@pet("Zoomer", bounce=0.25)
def zoomer(p):
    B, S, S2 = (246, 214, 150), (232, 118, 52), (255, 196, 84)
    foot = loft([((0, 0.2, 0), 0.62, 1.7, 2.3), ((0, 0.2, 0.16), 0.66, 1.72, 2.3), ((0, 0.2, 0.42), 0.5, 1.5, 2.1), ((0, 0.2, 0.6), 0.2, 1.0, 2)], B, 24)
    foot.painted(lambda q: shade(B, -0.16) if q.z < 0.14 else None)
    p.piece("Body").join(foot)
    p.body(tube([(0, -0.5, 0.35, 0.42), (0, -1.12, 0.62, 0.48), (0, -1.36, 1.2, 0.52), (0, -1.4, 1.62, 0.5)], B, 22))
    p.body(tube([(0, 0.9, 0.3, 0.42), (0, 1.6, 0.22, 0.24), (0, 2.15, 0.14, 0.05)], B, 14), False)
    # The shell is a real coil, wound from the lip to the center on both sides.
    center = V((0, 0.42, 1.56))
    points = []
    for i in range(49):
        t = i / 48
        a = -1.9 - t * math.tau * 2.1
        r = 0.86 * (1 - t) ** 0.9
        points.append((0, center.y + math.cos(a) * r, center.z + math.sin(a) * r, 0.5 * (1 - t) ** 0.7 + 0.07))
    coil = tube(points, S, 16, 1)
    for index in range(48 * 16):
        if index % 16 in COIL_STRIPES:
            coil.colors[index] = S2
    p.piece("Body").join(coil.scaled(1.15, 1, 1))
    for side in (-1, 1):
        p.piece("Body").join(tube([(side * 0.2, -1.42, 1.9, 0.14), (side * 0.36, -1.5, 2.3, 0.1), (side * 0.42, -1.5, 2.56, 0.12)], B, 10))
        p.piece("Body").join(ball(0.3, 0.28, 0.3, B, 14, 8).at(side * 0.42, -1.5, 2.72))
    p.eyes(2.74, 0.42, 0.54, (196, 84, 44), (236, 188, 108), height=1.0, droop=0.36, tilt=0.22, on=(0.42, -1.72), pupil=0.5)
    p.mouth(1.34, 0.62, "smile", curve_=0.16, skew=0.12, thick=0.034)
    # A rocket strapped on with two bands.
    rocket = lathe([(0.0, -1.1), (0.16, -0.98), (0.3, -0.7), (0.34, -0.42)], (238, 240, 246), 18)
    rocket.join(lathe([(0.34, -0.42), (0.36, 0.0), (0.33, 0.62), (0.27, 0.78)], CHERRY, 18))
    rocket.join(lathe([(0.2, 0.74), (0.28, 0.96), (0.22, 0.97)], GRAPHITE, 16))
    for turn in (0, 120, 240):
        fin = plate([(0.3, 0.72), (0.3, 0.2), (0.66, 0.66), (0.66, 0.94)], 0.07, (238, 240, 246), 0.02)
        rocket.join(fin.turned(z=turn - 90))
    p.piece("Body").join(rocket.turned(x=-90).at(0, 0.5, 2.98))
    flame = lathe([(0.0, 0.94), (0.2, 1.02), (0.22, 1.2), (0.12, 1.55), (0, 1.9)], (255, 176, 56), 10, lambda a, z: 1 + 0.12 * math.sin(a * 5))
    p.piece("Glow", is_glowing=True).join(flame.turned(x=-90).at(0, 0.5, 2.98))
    for y in (0.24, 0.8):
        p.piece("Body").join(ring(0.39, 0.05, GRAPHITE, 20, 6, deep=1.8).at(0, y, 2.98))
        p.piece("Body").join(box(0.36, 0.16, 0.42, GRAPHITE, 0.04).at(0, y, 2.62))


@pet("BooBubble", hover=1.1, bounce=0.6)
def boobubble(p):
    B, L, D = (150, 202, 255), (214, 236, 255), (92, 150, 226)
    hem = lambda a, z: 1 + (0.13 * math.sin(a * 7) * max(0, min(1, (1.1 - z) / 0.9)))
    body = lathe([(0.98, 0.18), (1.06, 0.3), (0.98, 0.7), (0.92, 1.2), (0.96, 1.7), (0.98, 2.15), (0.86, 2.6),
                  (0.6, 2.92), (0.28, 3.08), (0.0, 3.12)], B, 56, hem)
    for i, q in enumerate(body.points):
        if q.z < 0.4:
            body.points[i] = q + V((0, 0, 0.17 * math.sin(math.atan2(q.y, q.x) * 7) + 0.1 * q.y))
    p.body(body)
    p.piece("Body").join(tube([(0, 0.05, 3.0, 0.24), (0.16, 0.22, 3.3, 0.15), (0.42, 0.3, 3.42, 0.07), (0.6, 0.26, 3.34, 0.02)], L, 10))
    # Bubbles of soap caught on the sheet.
    for x, z, r in ((0.72, 2.5, 0.12), (-0.78, 0.9, 0.15), (0.62, 0.66, 0.09), (-0.6, 2.62, 0.08)):
        spot, _ = p.spot(x, z)
        p.piece("Body").join(ball(r, r * 0.6, r, WHITE, 12, 7).at(*spot))
    p.eyes(2.12, 0.38, 0.66, (64, 96, 190), (120, 176, 244), height=1.35, droop=0.12, tilt=-0.18, lower=0.05,
           brow=(66, 108, 190), brow_tilt=-0.5, brow_lift=0.12, pupil=0.62)
    p.mouth(1.42, 0.5, "open", curve_=-0.14, drop=0.42, teeth=False)
    p.cheeks(1.66, 0.66, 0.13, (255, 176, 208))
    arm = tube([(0.78, -0.05, 1.72, 0.3), (1.14, -0.2, 1.56, 0.25), (1.34, -0.5, 1.72, 0.2), (1.3, -0.72, 1.98, 0.17)], B, 12)
    for finger in (-1, 0, 1):
        arm.join(tube([(1.3 + finger * 0.09, -0.74, 2.0, 0.085), (1.28 + finger * 0.16, -0.84, 2.24 - abs(finger) * 0.05, 0.06)], L, 8, 2))
    p.pair("Arm", arm, (0.78, -0.05, 1.72))


@pet("Toasty", hover=1.6, bounce=0.7)
def toasty(p):
    S, B, W, H = (136, 84, 206), (255, 214, 150), (250, 128, 86), (255, 236, 196)
    D = shade(S, -0.28)
    torso = loft([((0, 0.2, 0.42), 0.46, 0.44, 2.1), ((0, 0.14, 0.7), 0.7, 0.66, 2.2), ((0, 0.08, 1.15), 0.72, 0.68, 2.2),
                  ((0, 0.06, 1.55), 0.56, 0.52, 2.2), ((0, 0.0, 1.9), 0.42, 0.4, 2), ((0, -0.08, 2.2), 0.42, 0.4, 2)], S, 26)
    p.body(torso, False)
    # Belly plates, one over the next.
    for i in range(6):
        z = 0.6 + i * 0.24
        wide = [0.4, 0.5, 0.52, 0.46, 0.36, 0.28][i]
        front = [-0.52, -0.6, -0.61, -0.55, -0.47, -0.41][i]
        p.piece("Body").join(loft([((0, front + 0.16, z - 0.12), wide, 0.24, 2.6), ((0, front + 0.14, z + 0.06), wide * 0.96, 0.22, 2.6),
                                   ((0, front + 0.2, z + 0.13), wide * 0.8, 0.16, 2.6)], B if i % 2 else shade(B, -0.06), 16))
    head = loft([((0, -0.12, 2.0), 0.42, 0.5, 2.2), ((0, -0.18, 2.24), 0.74, 0.76, 2.4), ((0, -0.12, 2.6), 0.84, 0.76, 2.5),
                 ((0, -0.04, 2.98), 0.76, 0.66, 2.4), ((0, 0.04, 3.24), 0.48, 0.42, 2.2), ((0, 0.06, 3.32), 0.2, 0.2, 2)], S, 28)
    p.body(head)
    snout = loft([((0, -0.8, 2.02), 0.4, 0.42, 2.6), ((0, -0.84, 2.14), 0.52, 0.52, 2.6), ((0, -0.82, 2.36), 0.5, 0.5, 2.6),
                  ((0, -0.74, 2.52), 0.36, 0.4, 2.4), ((0, -0.7, 2.56), 0.2, 0.26, 2.2)], shade(S, 0.12), 24)
    snout.painted(lambda q: B if q.z < 2.2 else None)
    p.body(snout)
    for side in (-1, 1):
        p.piece("Body").join(ring(0.065, 0.028, D, 12, 6).at(side * 0.2, -1.29, 2.42))
        p.piece("Body").join(ball(0.05, 0.03, 0.05, INK, 8, 5).at(side * 0.2, -1.29, 2.42))
        horn = tube([(side * 0.42, 0.06, 3.1, 0.19), (side * 0.58, 0.24, 3.46, 0.14), (side * 0.6, 0.18, 3.82, 0.075), (side * 0.5, 0.02, 4.02, 0.015)], H, 12)
        p.piece("Body").join(horn)
        for band in range(3):
            t = 3.24 + band * 0.17
            p.piece("Body").join(lathe([(0.165 - band * 0.024, -0.03), (0.19 - band * 0.024, 0), (0.165 - band * 0.024, 0.03)], shade(H, -0.18), 12)
                                 .turned(x=-22, y=side * 14).at(side * (0.49 + band * 0.045), 0.13 + band * 0.045, t))
        ear = plate([(0, -0.14), (0.62, 0.06), (0.74, 0.34), (0.3, 0.26), (0, 0.16)], 0.07, S, 0.02)
        ear.join(plate([(0.1, -0.03), (0.52, 0.09), (0.6, 0.25), (0.28, 0.18), (0.1, 0.1)], 0.03, W, 0).at(0, -0.05, 0))
        ear = ear.turned(z=18).at(0.72, 0.06, 2.72)
        p.piece("Body").join(ear if side == 1 else ear.mirrored())
    p.eyes(2.72, 0.42, 0.6, (255, 168, 48), shade(S, -0.12), height=1.15, droop=0.2, tilt=0.14, brow=D, brow_tilt=0.3, pupil=0.5)
    p.mouth(2.2, 0.72, "smile", curve_=0.16, skew=0.04, thick=0.034, fangs=True)
    spots = [(0, 0.1, 3.34, 0.32), (0, 0.46, 3.1, 0.32), (0, 0.6, 2.72, 0.28), (0, 0.42, 2.2, 0.24), (0, 0.52, 1.75, 0.28), (0, 0.72, 1.3, 0.28), (0, 0.8, 0.85, 0.24)]
    tilts = [-8, -48, -80, -78, -70, -72, -95]
    for (x, y, z, s), tilt in zip(spots, tilts):
        spike = plate([(-0.5 * s, -0.25 * s), (0.6 * s, -0.25 * s), (0.75 * s, 1.15 * s)], 0.12, W, 0.03).turned(z=90)
        p.piece("Body").join(spike.turned(x=tilt).at(x, y, z))
    tail = tube([(0, 0.4, 0.75, 0.42), (0.08, 1.0, 0.5, 0.28), (0.3, 1.55, 0.42, 0.19), (0.5, 1.95, 0.72, 0.12), (0.5, 2.05, 1.05, 0.08)], S, 14)
    spade = plate([(0, 0), (0.3, 0.12), (0.16, 0.34), (0, 0.66), (-0.16, 0.34), (-0.3, 0.12)], 0.1, W, 0.03)
    p.piece("Body").join(tail).join(spade.at(0.5, 2.05, 1.05))
    p.leg((0.42, 0.1, 0.72), (0.56, -0.2, 0.5), (0.52, 0.0, 0.24), 0.25, S, S, "paw", H)
    p.arm((0.5, -0.1, 1.6), (0.84, -0.2, 1.3), (0.74, -0.62, 1.34), 0.15, S, shade(S, 0.1))
    # Wings: an arm, three finger bones, and skin hung between them.
    root, wrist = V((0.3, 0.46, 1.8)), V((1.36, 0.62, 2.72))
    tips = [V((2.72, 0.66, 2.5)), V((2.4, 0.7, 1.72)), V((1.72, 0.68, 1.26)), V((0.42, 0.52, 1.24))]
    wing = tube([(*root, 0.17), (0.86, 0.6, 2.14, 0.13), (*wrist, 0.11)], S, 10)
    for tip in tips[:3]:
        middle = wrist.lerp(tip, 0.5) + V((0, 0.05, 0.1))
        wing.join(tube([(*wrist, 0.09), (*middle, 0.065), (*tip, 0.03)], S, 8))
    wing.join(tube([(*wrist, 0.09), (*(wrist + V((0.04, -0.06, 0.24))), 0.02)], H, 8))
    edges = [wrist] + []
    def skin(a, b, origin_a, origin_b):
        shape, cols, rows = Shape(), 6, 5
        for i in range(cols + 1):
            t = i / cols
            far = a.lerp(b, t) + (wrist - a.lerp(b, t)).normalized() * 0.3 * math.sin(math.pi * t)
            near = origin_a.lerp(origin_b, t)
            for j in range(rows + 1):
                q = near.lerp(far, j / rows)
                shape.points.append(q + V((0, 0.05 * math.sin(math.pi * t) * j / rows, 0)))
        for i in range(cols):
            for j in range(rows):
                k, m = i * (rows + 1) + j, (i + 1) * (rows + 1) + j
                shape.faces.append((k, m, m + 1, k + 1))
                shape.colors.append(W if j < rows - 1 else shade(W, -0.12))
        back = Shape()
        back.points = [q + V((0, 0.035, 0)) for q in shape.points]
        back.faces = [tuple(reversed(f)) for f in shape.faces]
        back.colors = list(shape.colors)
        return shape.join(back)
    wing.join(skin(tips[0], tips[1], wrist, wrist)).join(skin(tips[1], tips[2], wrist, wrist))
    wing.join(skin(tips[2], tips[3], wrist, root))
    p.pair("Wing", wing, tuple(root))


@pet("Oatie", bounce=0.5)
def oatie(p):
    C, D = (206, 146, 86), (166, 106, 58)
    rough = lambda a: 1 + 0.028 * math.sin(a * 5 + 1) + 0.022 * math.sin(a * 9) + 0.014 * math.sin(a * 17 + 2)
    profile = [(0.0, -0.3), (0.7, -0.31), (1.05, -0.24), (1.2, -0.08), (1.2, 0.1), (1.06, 0.24), (0.6, 0.28), (0, 0.28)]
    disc = lathe(profile, C, 44, lambda a, z: rough(a)).turned(x=90).at(0, 0, 1.8)
    disc.painted(lambda q: D if abs(q.y) < 0.13 else None)
    p.body(disc)
    rng = random.Random(8)
    for x, z in ((-0.78, 2.35), (0.72, 2.42), (0.92, 1.72), (-0.96, 1.62), (0.05, 2.72), (-0.62, 1.02), (0.55, 0.98), (0.02, 0.86)):
        chip = lathe([(0.17, -0.06), (0.15, 0.05), (0.07, 0.1)], CHOCOLATE, 7, lambda a, z_: 1 + 0.12 * math.sin(a * 3 + x))
        p.piece("Body").join(chip.turned(x=90).turned(z=rng.uniform(-10, 10)).at(x, -0.3, z))
    for i in range(16):
        a, r = rng.uniform(0, math.tau), rng.uniform(0.5, 1.05)
        oat = ball(0.09, 0.03, 0.05, (246, 218, 164), 8, 5).turned(y=rng.uniform(0, 180))
        x, z = math.cos(a) * r, math.sin(a) * r + 1.8
        if abs(x) > 0.62 or abs(z - 1.85) > 0.62:
            p.piece("Body").join(oat.at(x, -0.3, z))
    for x, z in ((0.5, 2.3), (-0.4, 1.4), (0.2, 1.1), (-0.6, 2.2)):
        p.piece("Body").join(ball(0.16, 0.07, 0.14, CHOCOLATE, 9, 6).at(x, 0.28, z))
    p.eyes(2.06, 0.36, 0.56, (122, 78, 44), shade(C, 0.1), height=1.15, droop=0.22, brow=CHOCOLATE, brow_tilt=-0.12)
    p.mouth(1.52, 0.72, "open", curve_=0.2, drop=0.4)
    p.cheeks(1.62, 0.66, 0.13, (236, 128, 96))
    p.arm((1.02, 0, 1.6), (1.5, -0.06, 1.26), (1.62, -0.34, 1.66), 0.12, CHOCOLATE, WHITE, cuff=CREAM)
    p.leg((0.42, 0, 0.86), (0.46, -0.05, 0.56), (0.46, 0, 0.28), 0.13, CHOCOLATE, (74, 134, 190))


@pet("Smudge", bounce=0.4)
def smudge(p):
    P, B = (246, 136, 172), (70, 128, 206)
    shape = box(1.7, 0.98, 1.5, P, 0.12, 3).at(0, 0, 2.28)
    # One corner is rubbed away from work.
    for i, q in enumerate(shape.points):
        wear = max(0, (q.x + q.z - 3.25))
        shape.points[i] = V((q.x - wear * 0.55, q.y, q.z - wear * 0.6))
    shape.painted(lambda q: shade(P, -0.2) if q.x + q.z > 3.1 else None)
    p.body(shape)
    p.piece("Body").join(box(1.82, 1.1, 1.06, B, 0.05).at(0, 0, 1.2))
    p.piece("Body").join(box(1.85, 1.13, 0.26, WHITE, 0.03).at(0, 0, 1.2))
    p.piece("Body").join(box(1.6, 0.9, 0.2, P, 0.06).at(0, 0, 0.64))
    p.eyes(2.4, 0.36, 0.58, (92, 60, 120), shade(P, -0.12), height=1.0, droop=0.4, tilt=0.16, gaze=(0.2, 0), brow=(150, 52, 92), brow_tilt=0.2)
    p.mouth(1.96, 0.6, "smile", curve_=0.04, skew=0.16, thick=0.036)
    p.arm((0.84, 0, 1.75), (1.4, 0.02, 1.4), (1.06, -0.36, 1.12), 0.12, INK, P, fist=True)
    p.leg((0.42, 0, 0.72), (0.44, -0.04, 0.5), (0.46, 0, 0.27), 0.13, INK, B)


@pet("Stubby", bounce=0.6)
def stubby(p):
    Y, W = (250, 196, 58), (232, 186, 132)
    hexa = lambda a, z: math.cos(math.pi / 6) / math.cos((a % (math.pi / 3)) - math.pi / 6) * 1.06
    barrel = lathe([(0.7, 0.98), (0.72, 1.02), (0.72, 2.52)], Y, 24, hexa)
    barrel.painted(lambda q: shade(Y, -0.12) if int((math.atan2(q.y, q.x) % math.tau) / (math.pi / 3)) % 2 else None)
    p.body(lathe([(0.71, 0.9), (0.72, 2.6)], Y, 24, hexa), True)
    p.piece("Body").join(barrel)
    # The sharpened wood scallops into the paint, as on a real pencil.
    wave = lambda a: 0.13 * abs(math.sin(a * 3))
    cone = lathe([(0.76, 2.46), (0.5, 2.98), (0.24, 3.44)], W, 48, lambda a, z: 1)
    for i, q in enumerate(cone.points):
        if q.z < 2.5:
            cone.points[i] = q + V((0, 0, 0.14 - wave(math.atan2(q.y, q.x))))
    p.piece("Body").join(cone).join(lathe([(0.25, 3.42), (0.12, 3.68), (0.03, 3.84), (0, 3.85)], GRAPHITE, 14))
    p.piece("Body").join(lathe([(0.74, 0.7), (0.78, 0.72), (0.78, 0.78), (0.72, 0.8), (0.72, 0.86), (0.78, 0.88), (0.78, 0.96), (0.72, 0.98)], STEEL, 28))
    p.piece("Body").join(lathe([(0.5, 0.42), (0.66, 0.46), (0.7, 0.56), (0.7, 0.74)], (240, 130, 150), 28))
    p.eyes(2.06, 0.3, 0.54, (68, 150, 110), shade(Y, -0.16), height=1.25, droop=0.1, brow=(150, 98, 30), brow_tilt=-0.1, brow_lift=0.2)
    p.mouth(1.52, 0.56, "open", curve_=0.2, drop=0.5)
    p.arm((0.62, 0, 1.55), (1.1, -0.04, 1.34), (1.36, -0.24, 1.82), 0.11, INK, WHITE)
    p.leg((0.3, 0, 0.6), (0.34, -0.05, 0.44), (0.36, 0, 0.26), 0.12, INK, (214, 74, 72))


@pet("Sudsy", bounce=0.5)
def sudsy(p):
    Y, G = (248, 208, 92), (92, 168, 112)
    p.body(box(2.2, 1.0, 1.35, Y, 0.13, 3).at(0, 0, 1.72))
    p.piece("Body").join(box(2.24, 1.04, 0.36, G, 0.07).at(0, 0, 0.92))
    rng = random.Random(3)
    for x, z, r in ((-0.88, 2.16, 0.12), (0.9, 1.98, 0.14), (0.78, 1.36, 0.1), (-0.86, 1.42, 0.13), (0.1, 2.24, 0.08), (-0.62, 2.28, 0.06), (0.66, 2.24, 0.07), (-0.98, 1.8, 0.07)):
        hole = lathe([(r, 0.02), (r * 0.98, 0.028), (r * 0.8, 0.0)], shade(Y, -0.3), 12, lambda a, q: 1 + 0.1 * math.sin(a * 2 + x))
        p.piece("Body").join(hole.turned(x=90).at(x, -0.49, z))
    for i in range(9):
        x, z, r = rng.uniform(-0.9, 0.9), rng.uniform(1.3, 2.2), rng.uniform(0.06, 0.14)
        p.piece("Body").join(lathe([(r, -0.02), (r * 0.9, 0.012), (0, 0.012)], shade(Y, -0.3), 10).turned(x=-90).at(x, 0.5, z))
    foam = [(-0.72, 0.05, 2.44, 0.34), (-0.26, -0.1, 2.54, 0.4), (0.3, 0.08, 2.52, 0.42), (0.78, -0.02, 2.42, 0.3), (0.0, 0.1, 2.86, 0.32), (0.42, 0.0, 2.9, 0.22), (-0.42, 0.12, 2.86, 0.2)]
    for x, y, z, r in foam:
        p.piece("Body").join(ball(r, r * 0.95, r * 0.86, WHITE, 14, 8).at(x, y, z))
    p.piece("Body").join(tube([(-0.92, -0.42, 2.32, 0.1), (-0.94, -0.52, 2.1, 0.085), (-0.93, -0.53, 1.96, 0.1)], WHITE, 8))
    p.eyes(1.92, 0.36, 0.56, (70, 140, 200), shade(Y, -0.14), height=1.15, droop=0.16, lower=0.14, brow=(176, 120, 32))
    p.mouth(1.46, 0.84, "open", curve_=0.2, drop=0.4)
    p.cheeks(1.56, 0.68, 0.13, (246, 150, 100))
    p.arm((1.02, 0, 1.6), (1.5, -0.04, 1.36), (1.62, -0.3, 1.8), 0.13, shade(Y, -0.08), G)
    p.leg((0.5, 0, 0.86), (0.52, -0.05, 0.56), (0.54, 0, 0.29), 0.14, shade(Y, -0.08), G, "boot")


@pet("Gulp", bounce=0.5)
def gulp(p):
    B, D = (92, 172, 226), (44, 92, 158)
    p.body(lathe([(0.5, 0.56), (0.7, 0.6), (0.76, 0.7), (0.76, 1.16), (0.66, 1.24), (0.66, 1.42), (0.76, 1.5), (0.78, 2.3), (0.7, 2.56), (0.52, 2.72)], B, 32))
    band = lathe([(0.67, 1.24), (0.7, 1.26), (0.7, 1.4), (0.67, 1.42)], D, 40, lambda a, z: 1 + 0.02 * math.sin(a * 20))
    p.piece("Body").join(band)
    p.piece("Body").join(lathe([(0.77, 0.74), (0.79, 0.76), (0.79, 1.08), (0.77, 1.1)], WHITE, 32))
    for i in range(4):
        p.piece("Body").join(box(0.2 if i % 2 else 0.32, 0.03, 0.035, D, 0).moved(Matrix.Rotation(math.radians(48), 4, "Z") @ Matrix.Translation((0, -0.79, 0.82 + i * 0.075))))
    cap = lathe([(0.56, 2.68), (0.6, 2.7), (0.6, 2.98), (0.52, 3.04), (0.26, 3.1)], (246, 116, 74), 40, lambda a, z: 1 + (0.035 * math.sin(a * 20) if 2.69 < z < 3 else 0))
    p.piece("Body").join(cap)
    p.piece("Body").join(lathe([(0.22, 3.06), (0.2, 3.3), (0.27, 3.34), (0.27, 3.46), (0.2, 3.52), (0.08, 3.52)], WHITE, 18))
    p.piece("Body").join(ring(0.3, 0.05, (246, 116, 74), 14, 8, -80, 80).at(0.5, 0, 2.86))
    for x, z in ((0.52, 2.44), (-0.5, 1.66), (0.56, 1.72)):
        spot, _ = p.spot(x, z)
        p.piece("Body").join(lathe([(0.0, 0.12), (0.045, 0.02), (0.05, -0.03), (0.0, -0.07)], (206, 236, 252), 8).at(*spot))
    p.eyes(2.18, 0.32, 0.56, (40, 108, 168), shade(B, -0.18), height=1.15, droop=0.18, lashes=0, brow=D, brow_tilt=0.22, brow_lift=0.12)
    p.mouth(1.72, 0.58, "open", curve_=0.18, drop=0.42)
    p.arm((0.68, 0, 1.62), (1.18, 0, 1.5), (1.2, -0.12, 2.0), 0.14, B, WHITE, cuff=(246, 116, 74), fist=True)
    p.leg((0.32, 0, 0.66), (0.36, -0.05, 0.48), (0.38, 0, 0.28), 0.14, D, (246, 116, 74))


def waffle_cone(p, tip, top, radius, color, line, segments=28):
    p.body(lathe([(0.05, tip), (radius, top)], color, segments), False)
    for lean in (1, -1):
        for i in range(8):
            points = []
            for k in range(7):
                t = k / 6
                a = math.tau * i / 8 + lean * t * 1.25
                r = 0.05 + (radius - 0.05) * t + 0.012
                points.append((math.cos(a) * r, math.sin(a) * r, tip + (top - tip) * t, 0.022))
            p.piece("Body").join(tube(points, line, 5, 1))


@pet("Scoopy", bounce=0.6)
def scoopy(p):
    M, L = (142, 216, 184), (206, 242, 222)
    waffle_cone(p, 0.42, 1.72, 0.84, WAFFLE, (186, 116, 58))
    p.piece("Body").join(lathe([(0.82, 1.62), (0.95, 1.64), (0.97, 1.86), (0.86, 1.9)], WAFFLE, 32))
    drip = lambda a, z: 1 + 0.05 * math.sin(a * 6)
    scoop = lathe([(0.8, 1.78), (1.04, 1.8), (1.1, 1.94), (1.0, 2.04), (1.04, 2.3), (0.98, 2.66), (0.76, 3.0), (0.42, 3.2), (0, 3.26)], M, 40, lambda a, z: drip(a, z) if z < 2 else 1)
    p.body(scoop)
    for a, d in ((-2.3, 0.34), (-0.75, 0.26), (0.7, 0.36), (2.2, 0.3)):
        x, y = math.cos(a) * 1.0, math.sin(a) * 1.0
        p.piece("Body").join(tube([(x, y, 1.94, 0.15), (x, y, 1.9 - d * 0.6, 0.11), (x * 0.98, y * 0.98, 1.86 - d, 0.12)], M, 10))
    rng = random.Random(6)
    for i in range(12):
        a, z = rng.uniform(0.3, 2.9) + (math.pi if i % 4 == 0 else 0), rng.uniform(2.1, 3.0)
        r = 1.02 * math.sqrt(max(0, 1 - ((z - 2.25) / 1.04) ** 2))
        p.piece("Body").join(box(0.13, 0.06, 0.1, CHOCOLATE, 0.015).turned(z=math.degrees(a)).at(math.cos(a) * r, math.sin(a) * r, z))
    p.piece("Body").join(lathe([(0.52, 3.08), (0.56, 3.12), (0.34, 3.28), (0, 3.34)], CHOCOLATE, 24, lambda a, z: 1 + (0.16 * math.sin(a * 5) if z < 3.2 else 0)))
    p.piece("Body").join(cherry(0.24).at(0, 0, 3.5))
    p.eyes(2.62, 0.36, 0.6, (90, 60, 40), shade(M, -0.16), height=1.15, droop=0.14, lashes=2, brow=(66, 138, 112))
    p.mouth(2.2, 0.62, "open", curve_=0.2, drop=0.42)
    p.cheeks(2.3, 0.64, 0.13, (255, 160, 170))
    p.arm((0.66, 0, 1.5), (1.18, -0.02, 1.22), (1.38, -0.24, 1.66), 0.11, (186, 116, 58), WHITE)
    p.leg((0.2, 0, 0.8), (0.34, -0.05, 0.5), (0.36, 0, 0.26), 0.11, (186, 116, 58), (232, 98, 120))


@pet("Dumbelle", bounce=0.35, is_rigid=True)
def dumbelle(p):
    P, D = (240, 118, 160), GRAPHITE
    p.body(lathe([(0.56, -0.95), (0.6, -0.5), (0.62, 0.0), (0.6, 0.5), (0.56, 0.95)], (250, 236, 240), 32).turned(y=90).at(0, 0, 1.5))
    for side in (-1, 1):
        big = lathe([(0.5, -0.16), (0.94, -0.16), (1.0, -0.1), (1.0, 0.1), (0.94, 0.16), (0.8, 0.16), (0.76, 0.11), (0.4, 0.11)], P, 6 * 4,
                    lambda a, z: math.cos(math.pi / 6) / math.cos((a % (math.pi / 3)) - math.pi / 6) * 1.1)
        small = lathe([(0.3, -0.12), (0.72, -0.12), (0.76, -0.07), (0.76, 0.07), (0.7, 0.12), (0.3, 0.12)], D, 24,
                      lambda a, z: math.cos(math.pi / 6) / math.cos((a % (math.pi / 3)) - math.pi / 6) * 1.1)
        end = big.at(0, 0, 1.0).join(small.at(0, 0, 1.24)).join(lathe([(0.24, 1.3), (0.24, 1.46), (0.18, 1.5)], STEEL, 16))
        end = end.turned(z=30).turned(y=90)
        p.piece("Body").join((end if side == 1 else end.mirrored()).at(0, 0, 1.5))
    sweat = lathe([(0.6, -0.46), (0.68, -0.44), (0.7, 0), (0.68, 0.44), (0.6, 0.46)], (120, 206, 196), 32).turned(y=90).at(0, 0, 1.5)
    keep = Shape()
    keep.points = sweat.points
    for face, color in zip(sweat.faces, sweat.colors):
        middle = sum((sweat.points[i] for i in face), V()) / len(face)
        if middle.z > 1.84:
            keep.faces.append(face)
            keep.colors.append(color)
    p.piece("Body").join(keep)
    p.eyes(1.62, 0.3, 0.46, (110, 76, 160), shade(P, 0.2), height=1.1, droop=0.14, lashes=3, brow=None)
    p.mouth(1.26, 0.56, "grit", curve_=0.12, drop=0.34)
    p.cheeks(1.3, 0.48, 0.09, (255, 160, 186))
    p.leg((0.36, 0, 1.0), (0.4, -0.05, 0.62), (0.42, 0, 0.3), 0.15, (250, 214, 226), (120, 206, 196))
    p.arm((0.6, 0.0, 1.86), (0.82, -0.3, 2.3), (0.58, -0.4, 2.74), 0.12, (250, 214, 226), P, cuff=(120, 206, 196), fist=True)


@pet("Treads", bounce=0.6)
def treads(p):
    R, C = (70, 68, 82), (206, 210, 222)
    c = V((0, 0, 1.78))
    tire = lathe([(0.72, -0.38), (0.86, -0.44), (1.12, -0.44), (1.2, -0.34), (1.22, 0), (1.2, 0.34), (1.12, 0.44), (0.86, 0.44), (0.72, 0.38), (0.72, -0.38)], R, 40, is_hoop=True)
    p.piece("Body").join(tire.turned(x=90).at(*c))
    for i in range(18):
        for row in (-1, 1):
            block = box(0.24, 0.32, 0.12, shade(R, -0.22), 0.025, 1).turned(z=row * 16).at(0, row * 0.2, 1.25)
            p.piece("Body").join(block.turned(y=i * 20 + row * 5).at(*c))
    p.piece("Body").join(ring(1.0, 0.03, (240, 240, 244), 40, 6).at(0, -0.44, c.z))
    p.body(lathe([(0.74, 0.3), (0.76, 0.34), (0.7, 0.38), (0.64, 0.34), (0.3, 0.42), (0, 0.43)], C, 36).turned(x=90).at(*c))
    for i in range(5):
        a = math.tau * i / 5 + math.pi / 2 + math.pi / 5
        bolt = lathe([(0.055, 0), (0.055, 0.05), (0.03, 0.06)], GRAPHITE, 6).turned(x=90)
        p.piece("Body").join(bolt.at(math.cos(a) * 0.55, -0.36, c.z + math.sin(a) * 0.55))
    p.piece("Body").join(lathe([(0.7, -0.42), (0.6, -0.3), (0.3, -0.36), (0, -0.36)], C, 30).turned(x=90).at(*c))
    p.eyes(1.92, 0.28, 0.46, (222, 128, 48), shade(C, -0.2), height=1.0, droop=0.34, tilt=0.12, brow=R, brow_tilt=0.26)
    p.mouth(1.52, 0.56, "smile", curve_=0.12, skew=0.12, thick=0.036)
    p.arm((1.06, 0, 1.6), (1.6, 0, 1.3), (1.5, -0.4, 1.0), 0.14, R, (236, 96, 72), fist=True)
    p.leg((0.42, 0, 0.92), (0.46, -0.05, 0.6), (0.48, 0, 0.3), 0.15, R, (236, 96, 72))


@pet("Globey", bounce=0.45, is_rigid=True)
def globey(p):
    O, L, WOOD = (72, 144, 210), (112, 184, 98), (154, 98, 58)
    c, r = V((0, 0, 2.02)), 1.0
    p.body(ball(r, r, r, O, 48, 32).at(*c))
    # Continents as (longitude, latitude, width, height), kept clear of the face.
    lands = [(-78, 44, 26, 18), (-52, 60, 14, 8), (-66, -16, 13, 24), (-84, 14, 7, 9), (72, 50, 34, 14), (64, 12, 15, 22),
             (72, -22, 9, 13), (112, 24, 26, 15), (140, 52, 26, 13), (128, -26, 13, 9), (-150, 44, 22, 15), (-140, 4, 8, 8)]
    for i, (lon, lat, wide, tall) in enumerate(lands):
        p.piece("Body").join(patch_on_ball(c, r, lon, lat, wide, tall, L if i % 3 else shade(L, 0.14), i * 1.7))
    p.piece("Body").join(patch_on_ball(c, r, 0, 90, 22, 22, WHITE, 1.0, 0.012)).join(patch_on_ball(c, r, 0, -90, 20, 20, WHITE, 2.0, 0.012))
    p.piece("Body").join(ring(1.16, 0.055, GOLD, 30, 8, 58, 272, 1.7).turned(y=-14).at(0, 0.04, c.z))
    for z in (1, -1):
        tip = V((math.sin(math.radians(14)) * -1.06 * z * -1, 0.04, 1.06 * z))
        p.piece("Body").join(lathe([(0.09, -0.12), (0.12, 0), (0.05, 0.12)], GOLD, 12).at(tip.x, 0, c.z + tip.z))
    p.piece("Body").join(lathe([(0.12, 0.62), (0.15, 0.7), (0.1, 0.78), (0.12, 0.98)], GOLD, 14))
    p.piece("Body").join(lathe([(0.66, 0.42), (0.7, 0.46), (0.7, 0.56), (0.52, 0.62), (0.2, 0.68)], WOOD, 32))
    p.eyes(2.18, 0.35, 0.56, (108, 72, 44), shade(O, -0.14), height=1.15, droop=0.16, brow=(40, 88, 150), brow_tilt=-0.1)
    p.mouth(1.74, 0.58, "open", curve_=0.2, drop=0.4)
    p.arm((0.88, 0, 1.76), (1.38, -0.04, 1.42), (1.56, -0.3, 1.82), 0.12, (52, 110, 172), WHITE)
    p.leg((0.32, 0, 0.5), (0.35, -0.03, 0.4), (0.38, 0, 0.26), 0.14, WOOD, (214, 84, 70))


@pet("Kettle", bounce=0.35, is_rigid=True)
def kettle(p):
    C, D = (122, 92, 196), (72, 58, 110)
    p.body(lathe([(0.6, 0.5), (0.74, 0.52), (0.98, 0.86), (1.08, 1.3), (1.0, 1.74), (0.74, 2.06), (0.4, 2.2), (0, 2.22)], C, 40))
    p.piece("Body").join(lathe([(0.7, 0.46), (0.78, 0.5), (0.8, 0.6), (0.76, 0.62)], D, 36))
    for side in (-1, 1):
        p.piece("Body").join(tube([(side * 0.46, 0, 1.95, 0.24), (side * 0.6, 0, 2.3, 0.17), (side * 0.52, 0, 2.7, 0.15), (side * 0.2, 0, 2.86, 0.15), (0, 0, 2.87, 0.15)], C, 12))
    p.piece("Body").join(tube([(-0.26, 0, 2.865, 0.17), (0.26, 0, 2.865, 0.17)], D, 14, 1, round_ends=False))
    band = lathe([(1.05, 1.62), (1.1, 1.63), (1.02, 1.84), (0.95, 1.86)], (240, 80, 90), 40)
    p.piece("Body").join(band)
    knot = plate([(0, 0.06), (0.36, 0.16), (0.4, 0.02), (0.1, -0.05), (0.32, -0.3), (0.2, -0.36), (0, -0.06)], 0.05, (240, 80, 90), 0.01)
    p.piece("Body").join(knot.at(0.96, 0.32, 1.74))
    p.eyes(1.4, 0.34, 0.54, (228, 172, 52), shade(C, -0.16), height=1.0, droop=0.26, tilt=0.26, brow=D, brow_tilt=0.44, brow_lift=0.02)
    p.mouth(0.98, 0.72, "grit", curve_=0.1, drop=0.3)
    # A proper flex.
    arm = tube([(0.92, 0, 1.42, 0.24), (1.28, 0, 1.36, 0.25), (1.56, -0.02, 1.36, 0.16), (1.62, -0.06, 1.7, 0.19), (1.5, -0.1, 2.04, 0.13)], C, 12)
    arm.join(ball(0.2, 0.2, 0.17, shade(C, 0.1), 12, 7).at(1.3, 0, 1.54))
    arm.join(lathe([(0.13, -0.08), (0.18, -0.07), (0.18, 0.07), (0.13, 0.08)], WHITE, 12).turned(y=-18).at(1.51, -0.1, 2.02))
    arm.join(make_hand(0.24, shade(C, 0.1), True).turned(y=-16).at(1.48, -0.1, 2.06))
    p.pair("Arm", arm, (0.92, 0, 1.42))
    p.leg((0.42, 0, 0.62), (0.48, -0.04, 0.46), (0.5, 0, 0.3), 0.17, C, D, "boot", (240, 80, 90))


@pet("Sparky", bounce=0.5, is_rigid=True)
def sparky(p):
    W, T = (244, 244, 250), (240, 192, 70)
    hexa = lambda a, z: math.cos(math.pi / 6) / math.cos((a % (math.pi / 3)) - math.pi / 6) * 1.02
    p.body(lathe([(0.56, 1.36), (0.62, 1.4), (0.62, 2.42), (0.54, 2.52)], W, 32))
    for i in range(4):
        z = 2.5 + i * 0.16
        p.piece("Body").join(lathe([(0.4 - i * 0.02, z), (0.5 - i * 0.04, z + 0.04), (0.5 - i * 0.04, z + 0.09), (0.38 - i * 0.02, z + 0.14)], W, 28))
    p.piece("Body").join(lathe([(0.26, 3.1), (0.26, 3.2), (0.2, 3.24), (0.2, 3.32), (0.27, 3.36), (0.27, 3.48), (0.18, 3.56)], STEEL, 18))
    p.piece("Body").join(lathe([(0.66, 1.0), (0.82, 1.04), (0.82, 1.34), (0.66, 1.4)], STEEL, 24, hexa))
    p.piece("Body").join(lathe([(0.63, 1.38), (0.66, 1.4), (0.66, 1.46), (0.62, 1.48)], (84, 130, 214), 32))
    thread = [(0.5, 0.52)]
    for i in range(5):
        thread += [(0.56, 0.56 + i * 0.09), (0.49, 0.605 + i * 0.09)]
    p.piece("Body").join(lathe(thread + [(0.5, 1.04)], shade(STEEL, -0.12), 28))
    # The electrode reaches over the gap, and a spark never leaves it.
    p.piece("Body").join(tube([(0.12, 0.42, 0.58, 0.07), (0.12, 0.5, 0.36, 0.07), (0.05, 0.3, 0.24, 0.07), (0, 0.06, 0.24, 0.07)], STEEL, 8))
    bolt = [(0.04, 0.34), (-0.2, -0.04), (-0.04, -0.04), (-0.1, -0.36), (0.2, 0.06), (0.03, 0.06), (0.16, 0.34)]
    for x, z, s, lean in ((0.52, 3.7, 0.9, -24), (-0.5, 3.62, 0.75, 26)):
        p.piece("Glow", is_glowing=True).join(plate(bolt, 0.1, (255, 226, 92), 0.02).scaled(s).turned(y=lean).at(x, 0, z))
    p.eyes(2.12, 0.29, 0.52, (76, 128, 220), shade(W, -0.16), height=1.15, droop=0.08, brow=(84, 130, 214), brow_tilt=0.12, brow_lift=0.14)
    p.mouth(1.7, 0.6, "grit", curve_=0.16, drop=0.36)
    p.arm((0.54, 0, 1.72), (1.02, -0.02, 1.52), (1.26, -0.2, 1.94), 0.1, GRAPHITE, T, cuff=(84, 130, 214))
    p.leg((0.28, 0, 0.8), (0.42, -0.06, 0.52), (0.44, 0, 0.27), 0.11, GRAPHITE, T)


@pet("TickTock", bounce=0.45, is_rigid=True)
def ticktock(p):
    R, F, G = (214, 74, 70), (255, 248, 232), GOLD
    c = V((0, 0, 1.68))
    case = lathe([(0.0, -0.42), (0.8, -0.42), (0.98, -0.34), (1.06, -0.16), (1.06, 0.26), (0.98, 0.36), (0.9, 0.38), (0.86, 0.3), (0.5, 0.28), (0, 0.28)], R, 44)
    p.piece("Body").join(case.turned(x=90).at(*c))
    p.piece("Body").join(ring(0.93, 0.07, G, 44, 8).at(0, -0.36, c.z))
    p.body(lathe([(0.87, 0.27), (0.86, 0.3), (0, 0.32)], F, 40).turned(x=90).at(*c))
    for i in range(12):
        long = i % 3 == 0
        tick = box(0.055 if long else 0.032, 0.03, 0.15 if long else 0.085, INK if long else (150, 120, 120), 0).at(0, -0.325, 0.74)
        p.piece("Body").join(tick.turned(y=i * 30).at(*c))
    p.eyes(1.88, 0.29, 0.46, (74, 134, 96), (246, 206, 190), height=1.2, droop=0.12, brow=(150, 46, 48), brow_lift=0.16)
    # The hands of the clock are its mustache, at ten past ten.
    for side in (-1, 1):
        hand = plate([(0, -0.045), (0.36, 0.05), (0.52, 0.2), (0.32, 0.13), (0, 0.05)], 0.05, INK, 0.012)
        p.piece("Body").join((hand if side == 1 else hand.mirrored()).at(0, -0.37, 1.55))
    p.piece("Body").join(lathe([(0.07, 0), (0.07, 0.05), (0.03, 0.07)], G, 12).turned(x=90).at(0, -0.36, 1.55))
    p.mouth(1.36, 0.42, "open", curve_=0.18, drop=0.5)
    for side in (-1, 1):
        bell = lathe([(0.4, -0.02), (0.43, 0), (0.42, 0.1), (0.32, 0.28), (0.14, 0.38), (0.0, 0.4)], G, 24)
        bell.join(lathe([(0.07, 0.38), (0.08, 0.44), (0.0, 0.5)], R, 10)).join(tube([(0, 0, -0.3, 0.07), (0, 0, 0.1, 0.07)], STEEL, 8, 1))
        p.piece("Body").join(bell.turned(y=side * 34).at(side * 0.66, 0, 2.64))
    p.piece("Body").join(tube([(0, 0, 2.6, 0.06), (0, 0, 3.0, 0.05)], STEEL, 8, 1)).join(box(0.34, 0.14, 0.14, STEEL, 0.04).at(0, 0, 3.04))
    p.piece("Body").join(lathe([(0.12, 0.4), (0.14, 0.5), (0.05, 0.54)], G, 12).turned(x=-90).at(0.3, 0, 1.9))
    p.arm((0.96, 0, 1.56), (1.42, -0.04, 1.24), (1.6, -0.28, 1.62), 0.11, INK, WHITE)
    p.leg((0.46, 0, 0.86), (0.52, -0.05, 0.56), (0.54, 0, 0.27), 0.12, INK, (240, 178, 60))


@pet("Champ", bounce=0.4, is_rigid=True)
def champ(p):
    G, D, WOOD = (250, 188, 58), (206, 138, 36), (92, 58, 52)
    p.body(lathe([(0.16, 1.02), (0.3, 1.1), (0.62, 1.3), (0.86, 1.62), (0.98, 2.1), (1.04, 2.62), (1.12, 2.7), (1.12, 2.8), (1.02, 2.82), (0.94, 2.72), (0.6, 2.66), (0, 2.66)], G, 44))
    p.piece("Body").join(lathe([(0.99, 2.42), (1.05, 2.44), (1.06, 2.52), (1.02, 2.54)], D, 44))
    p.piece("Body").join(lathe([(0.5, 0.7), (0.52, 0.76), (0.24, 0.84), (0.16, 0.92), (0.26, 0.97), (0.26, 1.03), (0.16, 1.08)], D, 28))
    p.piece("Body").join(box(1.24, 1.0, 0.34, WOOD, 0.05).at(0, 0, 0.56))
    p.piece("Body").join(box(0.62, 0.05, 0.2, G, 0.02).at(0, -0.51, 0.56))
    crown = plate(star(5, 0.42, 0.18), 0.16, (255, 216, 96), 0.05)
    p.piece("Body").join(crown.at(0, 0, 3.16)).join(tube([(0, 0, 2.6, 0.08), (0, 0, 2.95, 0.06)], D, 8, 1))
    # The handles are its arms, planted on its sides.
    arm = tube([(0.94, 0, 2.38, 0.14), (1.36, 0, 2.44, 0.12), (1.56, -0.02, 2.06, 0.115), (1.3, -0.08, 1.66, 0.105), (1.04, -0.18, 1.62, 0.1)], G, 12)
    arm.join(make_hand(0.2, WHITE, True).moved(Matrix.Translation((1.1, -0.17, 1.62)) @ hand_frame(V((-1, -0.3, -0.05)))))
    p.pair("Arm", arm, (0.94, 0, 2.38))
    p.eyes(2.14, 0.35, 0.56, (140, 84, 34), D, height=1.05, droop=0.28, tilt=0.12, brow=(150, 92, 24), brow_tilt=0.2)
    p.mouth(1.72, 0.66, "open", curve_=0.18, skew=0.05, drop=0.32, tongue=False)
    p.leg((0.34, 0, 0.56), (0.38, -0.03, 0.42), (0.4, 0, 0.27), 0.14, WOOD, (210, 66, 74))


@pet("Disco", bounce=0.6, is_rigid=True)
def disco(p):
    c, r = V((0, 0, 1.92)), 1.02
    tiles = [(214, 222, 240), (176, 190, 220), (240, 196, 226), (188, 226, 240), (232, 236, 248), (206, 190, 238)]
    p.body(ball(r, r, r, (120, 124, 150), 32, 20).at(*c))
    rng = random.Random(11)
    for row in range(13):
        lat = math.radians(-78 + row * 13)
        count = max(4, int(26 * math.cos(lat)))
        for i in range(count):
            lon = math.tau * i / count
            wide = math.tau * r * math.cos(lat) / count * 0.88
            tile = box(wide, 0.05, 0.205, rng.choice(tiles), 0.012, 1)
            out = Matrix.Rotation(lon, 4, "Z") @ Matrix.Rotation(-lat, 4, "X") @ Matrix.Translation((0, -r, 0))
            tile = tile.moved(Matrix.Translation(c) @ out)
            p.piece("Body").join(tile)
            p.skin.join(tile)
    p.piece("Body").join(lathe([(0.3, 2.86), (0.34, 2.9), (0.3, 3.04), (0.12, 3.08)], GOLD, 20)).join(ring(0.15, 0.04, GOLD, 18, 8).at(0, 0, 3.2))
    for side in (-1, 1):
        spot, _ = p.spot(side * 0.42, 2.16)
        lens = plate(star(5, 0.46, 0.25), 0.09, (240, 82, 150), 0.03).join(plate(star(5, 0.34, 0.185), 0.04, (66, 34, 88), 0).at(0, -0.055, 0))
        lens.join(plate([(-0.02, 0.2), (-0.08, 0.13), (0.02, 0.05), (0.06, 0.12)], 0.02, (255, 214, 240), 0).at(-0.06, -0.08, 0))
        p.piece("Body").join(lens.turned(z=side * 20).at(spot.x, spot.y - 0.06, spot.z))
        p.piece("Body").join(tube([(side * 0.78, spot.y + 0.1, 2.2, 0.035), (side * 1.03, -0.2, 2.2, 0.035)], (240, 82, 150), 6, 1))
    p.piece("Body").join(tube([(-0.12, -1.06, 2.2, 0.04), (0, -1.08, 2.23, 0.04), (0.12, -1.06, 2.2, 0.04)], (240, 82, 150), 6, 1))
    p.mouth(1.6, 0.8, "open", curve_=0.2, skew=0.05, drop=0.34, thick=0.04, lift=0.05)
    # One arm up, one arm down.
    up = tube([(0.88, 0, 2.2, 0.15), (1.3, -0.02, 2.36, 0.12), (1.58, -0.08, 2.86, 0.1)], (240, 82, 150), 10)
    up.join(make_hand(0.2, WHITE).moved(Matrix.Translation((1.58, -0.08, 2.86)) @ hand_frame(V((0.4, -0.1, 1)))))
    down = tube([(0.92, 0, 1.7, 0.15), (1.38, 0, 1.62, 0.12), (1.24, -0.3, 1.3, 0.1)], (240, 82, 150), 10)
    down.join(make_hand(0.2, WHITE, True).moved(Matrix.Translation((1.24, -0.3, 1.3)) @ hand_frame(V((-0.6, -0.5, -0.4)))))
    p.piece("ArmL", (0.88, 0, 2.2)).join(up)
    p.piece("ArmR", (-0.92, 0, 1.7)).join(down.mirrored())
    p.leg((0.36, 0, 1.06), (0.42, -0.05, 0.72), (0.44, 0, 0.42), 0.14, (240, 82, 150), GOLD, "boot", (66, 34, 88))


@pet("Nova", hover=1.0, bounce=0.6)
def nova(p):
    N, V1, C = (52, 56, 124), (128, 96, 214), (112, 214, 240)
    waffle_cone(p, 0.3, 1.5, 0.74, N, (150, 160, 240))
    p.piece("Body").join(lathe([(0.72, 1.4), (0.84, 1.42), (0.86, 1.6), (0.76, 1.64)], (232, 236, 248), 32))
    cream = lathe([(0.7, 1.55), (0.98, 1.58), (1.08, 1.8), (1.06, 2.16), (0.92, 2.5), (0.66, 2.74), (0.3, 2.86)], V1, 40)
    p.body(cream)
    for i in range(5):
        a = math.tau * i / 5 + 0.75
        glaze = [(math.cos(a + k * 0.16) * rr, math.sin(a + k * 0.16) * rr, z, 0.09 - 0.012 * k) for k, (rr, z) in enumerate(((0.66, 2.7), (0.88, 2.48), (1.0, 2.2), (1.03, 1.92)))]
        if abs(a % math.tau - math.pi * 1.5) > 0.75:
            p.piece("Body").join(tube(glaze, C, 8))
    p.piece("Body").join(swirl(0.62, 0.95, 2.4, C, (236, 250, 255), 0.05).at(0, 0, 2.66))
    halo = Shape()
    for a, b, color in ((1.42, 1.56, C), (1.6, 1.86, (232, 220, 255)), (1.9, 1.98, C)):
        halo.join(lathe([(a, -0.02), (b, -0.02), (b, 0.02), (a, 0.02), (a, -0.02)], color, 56))
        halo.faces = [f for f in halo.faces if len(f) < 20]
        halo.colors = halo.colors[: len(halo.faces)]
    p.piece("Glow", is_glowing=True).join(halo.turned(x=16, y=12).at(0, 0, 1.72))
    for side in (-1, 1):
        p.piece("Body").join(tube([(side * 0.42, 0.05, 2.6, 0.06), (side * 0.7, 0.05, 3.0, 0.045), (side * 0.92, 0, 3.24, 0.04)], N, 8))
        p.piece("Glow").join(plate(star(5, 0.2, 0.09), 0.1, (255, 230, 120), 0.02).at(side * 0.96, 0, 3.34))
    rng = random.Random(2)
    for i in range(14):
        a, z = rng.uniform(0.2, 2.94), rng.uniform(1.75, 2.45)
        rr = 1.09 if z < 2.2 else 1.0
        p.piece("Glow").join(plate(star(4, 0.07, 0.025), 0.04, WHITE, 0).moved(Matrix.Rotation(a + math.pi / 2, 4, "Z") @ Matrix.Translation((0, -rr, z))))
    p.eyes(2.2, 0.36, 0.6, (110, 236, 236), shade(V1, -0.18), height=1.15, droop=0.18, tilt=-0.05, lashes=2, brow=N, pupil=0.44)
    p.mouth(1.82, 0.42, "smile", curve_=0.24, thick=0.034)
    p.cheeks(1.92, 0.64, 0.12, (240, 150, 220))
    p.arm((0.6, 0, 1.22), (1.08, -0.04, 1.02), (1.24, -0.3, 1.38), 0.11, (232, 236, 248), C, cuff=N)
    p.leg((0.18, 0, 0.62), (0.26, -0.1, 0.24), (0.3, 0.06, -0.06), 0.1, (232, 236, 248), N, "boot", C)


# Output. Studio looks along -Z with Y up.


def to_studio(q):
    return [round(-q.x, 4), round(q.z, 4), round(q.y, 4)]


def export(p, things):
    out = {"Hover": p.hover, "Bounce": p.bounce, "IsRigid": p.rigid, "Pieces": []}
    for name, thing in things.items():
        data, mesh = p.pieces[name], thing.data
        normals, colors = mesh.corner_normals, mesh.color_attributes["Color"].data
        out["Pieces"].append({
            "Name": name,
            "Pivot": to_studio(data["pivot"]),
            "IsBlink": data.get("is_blink", False),
            "IsGlowing": data.get("is_glowing", False),
            "Points": [c for v in mesh.vertices for c in to_studio(v.co)],
            "Faces": [mesh.loops[l].vertex_index for poly in mesh.polygons for l in poly.loop_indices],
            "Normals": [c for poly in mesh.polygons for l in poly.loop_indices for c in to_studio(normals[l].vector)],
            "Colors": [round(c * 255) for poly in mesh.polygons for l in poly.loop_indices for c in colors[l].color_srgb[:3]],
        })
    return out


def set_stage():
    scene = bpy.context.scene
    for thing in list(bpy.data.objects):
        bpy.data.objects.remove(thing)
    for engine in ("BLENDER_EEVEE", "BLENDER_EEVEE_NEXT"):
        try:
            scene.render.engine = engine
            break
        except TypeError:
            continue
    scene.view_settings.view_transform = "Standard"
    scene.render.resolution_x = scene.render.resolution_y = 560
    world = bpy.data.worlds.new("Sky")
    world.use_nodes = True
    back = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
    back.inputs[0].default_value = (0.62, 0.74, 0.88, 1)
    back.inputs[1].default_value = 0.62
    scene.world = world
    for turn, power in (((48, 0, -32), 2.6), ((62, 0, 130), 0.9)):
        light = bpy.data.lights.new("Sun", "SUN")
        light.energy, light.angle = power, 0.2
        sun = bpy.data.objects.new("Sun", light)
        sun.rotation_euler = [math.radians(a) for a in turn]
        scene.collection.objects.link(sun)
    material = bpy.data.materials.new("Paint")
    material.use_nodes = True
    nodes = material.node_tree.nodes
    paint = nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Color"
    main = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    main.inputs["Roughness"].default_value = 0.55
    material.node_tree.links.new(paint.outputs[0], main.inputs["Base Color"])
    camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
    camera.data.lens = 70
    scene.collection.objects.link(camera)
    scene.camera = camera
    return scene, camera, material


def main():
    given = sys.argv[sys.argv.index("--") + 1 :]
    folder, names = given[0], given[1:] or list(PETS)
    os.makedirs(folder, exist_ok=True)
    scene, camera, material = set_stage()
    for name in names:
        build, look = PETS[name]
        p = Pet(name, look.get("hover", 0.0), look.get("bounce", 0.5))
        p.rigid = look.get("is_rigid", False)
        build(p)
        things = {piece: finish(p, piece) for piece in p.pieces}
        for thing in things.values():
            thing.data.materials.append(material)
        spots = [v.co for t in things.values() for v in t.data.vertices]
        low = V([min(s[i] for s in spots) for i in range(3)])
        high = V([max(s[i] for s in spots) for i in range(3)])
        middle, size = (low + high) / 2, max((high - low).x, (high - low).z)
        for view, turn in (("front", 24), ("back", 205), ("blink", -20)):
            if "Lids" in things:
                things["Lids"].hide_render = view != "blink"
            a = math.radians(turn)
            camera.location = middle + V((-math.sin(a), -math.cos(a), 0.22)) * size * 2.55
            camera.rotation_euler = (middle - camera.location).to_track_quat("-Z", "Y").to_euler()
            scene.render.filepath = os.path.join(folder, f"{name}_{view}.png")
            bpy.ops.render.render(write_still=True)
        with open(os.path.join(folder, name + ".json"), "w") as file:
            json.dump(export(p, things), file, separators=(",", ":"))
        bpy.ops.object.select_all(action="DESELECT")
        for piece, thing in things.items():
            thing.name, thing.hide_render = piece, False
            thing.select_set(True)
        bpy.ops.export_scene.fbx(
            filepath=os.path.join(folder, name + ".fbx"),
            use_selection=True,
            object_types={"MESH"},
            axis_forward="Z",
            axis_up="Y",
            bake_space_transform=True,
            colors_type="SRGB",
            mesh_smooth_type="OFF",
            use_custom_props=False,
        )
        faces = {piece: len(t.data.polygons) for piece, t in things.items()}
        print("PET", name, sum(faces.values()), faces)
        for thing in things.values():
            bpy.data.objects.remove(thing)


main()
