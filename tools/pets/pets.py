"""The pets. Each function returns one, modeled at the size it has in the game."""

import math

from kit import *

PINK = rgb(255, 150, 192)
CHERRY = rgb(236, 52, 74)
WAFFLE = rgb(240, 182, 104)
CHOCOLATE = rgb(122, 74, 54)
GOLD = rgb(255, 200, 72)
CREAM = rgb(255, 246, 226)
STEEL = rgb(200, 210, 228)


def cherry(piece, x, y, z, size=0.62):
    ball = piece.put(blob((size, size, size * 0.94), (x, y, z), CHERRY, detail=6))
    piece.put(tube(curve([(x, y, z + size * 0.4), (x + 0.06, y, z + size * 0.8), (x + 0.24, y, z + size * 1.15)], 4), 0.045, rgb(98, 150, 70), 6), 0.035)
    piece.put(blob((size * 0.26, 0.06, size * 0.2), (x - size * 0.2, y - size * 0.4, z + size * 0.2), WHITE, detail=3), 0)
    return ball


def dollop(piece, center, radius, height, color, tiers=3, twist=0.0):
    """Soft serve: stacked rings that get smaller."""
    made = []
    for tier in range(tiers):
        share = tier / tiers
        r = radius * (1 - share * 0.72)
        made.append(
            piece.put(
                blob(
                    (r * 2, r * 2, height / tiers * 1.75),
                    (
                        center[0] + math.sin(tier * 2.1 + twist) * 0.05,
                        center[1] + math.cos(tier * 2.1 + twist) * 0.05,
                        center[2] + height * (share + 0.5 / tiers),
                    ),
                    color(share) if callable(color) else color,
                    2.3,
                    2.0,
                    detail=9 if tier == 0 else 7,
                )
            )
        )
    return made


def sprinkles():
    pet = Pet("Sprinkles", bounce=0.5)
    body = pet.body
    cup = body.put(
        lathe(
            [(0.7, 0.18), (0.98, 0.24), (1.08, 0.5), (1.28, 1.35), (1.36, 1.72), (1.2, 1.9)],
            rgb(255, 214, 142),
            sides=36,
            ripple=0.035,
            ripples=12,
        )
    )
    tiers = dollop(body, (0, 0, 1.55), 1.52, 1.75, PINK, 3)
    cherry(body, 0, 0, 3.55, 0.72)
    hues = [rgb(255, 236, 110), rgb(120, 220, 236), WHITE, rgb(170, 140, 255), rgb(140, 226, 130)]
    for i in range(11):
        angle = i * 2.4
        tier = tiers[i % 2]
        middle = sum(tier.verts, Vector()) / len(tier.verts)
        out = Vector((math.sin(angle), -math.cos(angle), 0.35)).normalized()
        hit = max(tier.verts, key=lambda v: (v - middle).normalized().dot(out))
        body.put(blob((0.13, 0.13, 0.36), hit, hues[i % 5], 2.4, detail=3, turn=rot(20, i * 50, i * 70)), 0.025)
    pet.feet(CHERRY, 0.5)
    pet.arms(PINK, 1.3, 1.05)
    face = pet.face(cup)
    face.eyes_open(1.12, 0.5, 0.52, 0.64, rgb(255, 120, 170))
    face.blush(0.76, 0.9)
    face.grin(0.72, 0.36, 0.3)
    return pet


def boingo():
    pet = Pet("Boingo", bounce=1.5)
    body = pet.body
    green, lime = rgb(118, 214, 98), rgb(228, 248, 160)
    points = [
        (math.cos(t / 40 * math.tau * 2.5) * 0.62, math.sin(t / 40 * math.tau * 2.5) * 0.62, 0.12 + t / 40 * 0.72)
        for t in range(41)
    ]
    body.put(tube(points, 0.12, GOLD, 6), 0.04)
    torso = body.put(blob((2.9, 2.4, 2.1), (0, 0, 1.75), green, 2.3, detail=12))
    belly = pet.face(torso)
    belly.patch(body, oval(1.7, 0.8, 24), 0, 1.26, lime, 0.03)
    bumps = [body.put(blob((1.02, 1.0, 1.0), (s * 0.72, -0.28, 2.72), green, detail=8)) for s in (-1, 1)]
    for s in (-1, 1):
        name = "ArmL" if s < 0 else "ArmR"
        arm = pet.piece(name, (s * 1.2, -0.4, 1.4))
        arm.put(blob((0.5, 0.52, 0.86), (s * 1.38, -0.4, 1.15), green, 2.2, detail=6, turn=rot(y=-s * 30)))
        for f in (-1, 0, 1):
            arm.put(blob((0.24, 0.24, 0.24), (s * 1.56 + f * 0.17, -0.5, 0.78 + abs(f) * 0.05), lime, detail=4), 0.035)
    # A sprout, for a frog that thinks it is a plant.
    body.put(tube(curve([(0, 0, 2.7), (0.02, 0, 3.05), (0, 0, 3.3)], 4), 0.06, rgb(82, 160, 74), 6), 0.035)
    for s in (-1, 1):
        body.put(blob((0.62, 0.2, 0.34), (s * 0.3, 0, 3.42), rgb(150, 232, 110), detail=6, turn=rot(y=-s * 24)), 0.04)
    face = pet.face(torso, *bumps)
    face.eyes_open(2.72, 0.7, 0.66, 0.74, rgb(255, 190, 60))
    face.blush(1.95, 1.0, 0.46)
    face.grin(1.85, 0.72, 0.44)
    return pet


def zoomer():
    pet = Pet("Zoomer", bounce=0.25)
    body = pet.body
    skin, shell, lemon = rgb(255, 230, 164), rgb(255, 146, 58), rgb(255, 214, 84)
    body.put(blob((1.7, 3.5, 0.8), (0, 0.2, 0.42), skin, 2.6, 2.4, detail=8))
    house = body.put(blob((1.75, 2.5, 2.5), (0, 0.72, 1.75), shell, 2.1, detail=11))
    for s in (-1, 1):
        spiral = []
        for t in range(34):
            a, r = t / 33 * math.tau * 2.1, 0.12 + t / 33 * 0.78
            spiral.append(Vector((0, 0.72 + math.cos(a) * r, 1.75 + math.sin(a) * r)))
        tree = BVHTree.FromPolygons(house.verts, house.faces)
        path = []
        for p in spiral:
            hit = tree.ray_cast(Vector((s * 9, p.y, p.z)), Vector((-s, 0, 0)))[0]
            path.append(hit if hit else p)
        body.put(tube(path, 0.11, lemon, 6), 0.03)
    # The rocket it swears is stock.
    body.put(lathe([(0.2, -0.95), (0.44, -0.7), (0.46, 0.35), (0.3, 0.8), (0.05, 1.05)], CHERRY, (0, 0.95, 3.2), 16, rot(x=90)))
    body.put(lathe([(0.47, -0.12), (0.49, 0), (0.47, 0.12)], WHITE, (0, 0.95, 3.2), 16, rot(x=90)), 0.02)
    glow = pet.piece("Glow")
    glow.put(blob((0.62, 1.15, 0.62), (0, 2.25, 3.2), rgb(255, 150, 50), detail=5, warp=lambda p, v: (p.x * (1 - v.y * 0.55), p.y, p.z * (1 - v.y * 0.55))), 0)
    glow.put(blob((0.4, 0.75, 0.4), (0, 2.2, 3.2), rgb(255, 236, 130), detail=4), 0)
    head = body.put(blob((1.95, 1.6, 1.75), (0, -1.25, 1.3), skin, 2.3, detail=11))
    for s in (-1, 1):
        body.put(tube(curve([(s * 0.42, -1.25, 2.0), (s * 0.52, -1.3, 2.45), (s * 0.7, -1.35, 2.72)], 4), 0.09, skin, 6), 0.045)
        body.put(blob((0.36, 0.36, 0.36), (s * 0.74, -1.36, 2.84), shell, detail=5), 0.045)
    face = pet.face(head)
    face.eyes_open(1.3, 0.48, 0.52, 0.62, rgb(255, 150, 60))
    face.brows(1.82, 0.48, 0.42, 0.2, thick=0.1)
    face.blush(0.94, 0.72, 0.36)
    face.smile(0.94, 0.4, 0.14, 0.05)
    return pet


def boo_bubble():
    pet = Pet("BooBubble", hover=1.4, bounce=0.6)
    body = pet.body
    blue = rgb(140, 200, 255)

    def melt(p, v):
        low = max(0, -v.z)
        angle = math.atan2(v.y, v.x)
        wave = math.cos(angle * 5 + math.pi / 2) * 0.2 * min(1, low * 2.2) * min(1, math.hypot(v.x, v.y) * 2)
        flare = 1 + low * 0.12
        return (p.x * flare, p.y * flare, p.z + wave)

    ghost = body.put(blob((2.7, 2.5, 3.1), (0, 0, 1.75), blue, 2.9, 2.0, detail=18, warp=melt))
    body.put(blob((0.5, 0.5, 0.6), (0.18, 0.1, 3.32), blue, detail=6, turn=rot(y=28)))
    for s, name in ((-1, "ArmL"), (1, "ArmR")):
        arm = pet.piece(name, (s * 1.15, -0.4, 1.6))
        arm.put(blob((0.5, 0.5, 0.78), (s * 1.38, -0.5, 1.62), blue, 2.1, detail=6, turn=rot(y=s * 48)))
    for x, y, z, r in ((-1.75, 0.2, 2.7, 0.36), (1.8, 0.3, 2.95, 0.46), (1.62, -0.3, 0.5, 0.26)):
        body.put(blob((r, r, r), (x, y, z), rgb(206, 236, 255), detail=5), 0.035)
        body.put(blob((r * 0.3, 0.05, r * 0.3), (x - r * 0.16, y - r * 0.46, z + r * 0.16), WHITE, detail=3), 0)
    face = pet.face(ghost)
    face.eyes_open(1.78, 0.54, 0.62, 0.84, rgb(80, 150, 255))
    face.brows(2.42, 0.56, 0.36, -0.14, rgb(70, 112, 190), 0.09)
    face.blush(1.26, 0.92, 0.44, rgb(255, 160, 200))
    face.oh(1.2, 0.22)
    face.shine(-0.72, 2.72, 0.42)
    return pet


def toasty():
    pet = Pet("Toasty", hover=2.4, bounce=0.7)
    body = pet.body
    scale, belly, wing, horn = rgb(168, 116, 240), rgb(255, 226, 168), rgb(255, 142, 104), rgb(255, 240, 200)
    torso = body.put(blob((1.75, 1.6, 1.7), (0, 0.15, 0.95), scale, 2.2, detail=9))
    pet.face(torso).patch(body, oval(1.15, 1.2, 22), 0, 0.85, belly, 0.02)
    head = body.put(blob((2.75, 2.2, 2.15), (0, -0.2, 2.62), scale, 2.35, detail=13))
    muzzle = body.put(blob((1.0, 0.62, 0.56), (0, -1.1, 2.12), rgb(206, 168, 255), 2.2, detail=8), 0)
    for s in (-1, 1):
        body.put(lathe([(0.26, 0), (0.24, 0.3), (0.14, 0.62), (0.03, 0.82)], horn, (s * 0.72, 0, 3.5), 10, rot(x=-18, y=s * 22)))
        body.put(blob((0.62, 0.3, 0.46), (s * 1.42, 0.1, 2.75), scale, 2, detail=6, turn=rot(y=-s * 28)))
        body.put(blob((0.08, 0.05, 0.07), (s * 0.13, -1.4, 2.27), INK, detail=3), 0)
        name = "WingL" if s < 0 else "WingR"
        flap = pet.piece(name, (s * 0.6, 0.65, 1.4))
        shape = soften([(0, -0.35), (0.62, -0.62), (0.86, -0.28), (1.3, -0.3), (1.38, 0.12), (1.85, 0.5), (1.1, 0.92), (0.2, 0.45)], 2)
        shape = [((x - 0.9) * s, z) for x, z in shape]
        if s < 0:
            shape = shape[::-1]
        flap.put(pillow(shape, 0.22, wing, (s * 1.45, 0.8, 1.75)))
        flap.put(tube(curve([(s * 0.5, 0.72, 1.45), (s * 1.3, 0.72, 2.45), (s * 2.35, 0.75, 2.25)], 5), 0.1, scale, 6), 0.04)
    for i, (y, z, r) in enumerate(((0.35, 3.62, 0.42), (0.86, 3.05, 0.4), (0.92, 1.5, 0.3))):
        body.put(blob((0.2, r, r * 1.3), (0, y, z), wing, 2, detail=5, turn=rot(x=-30 - i * 25)), 0.045)
    body.put(tube(curve([(0, 0.7, 0.6), (0.1, 1.4, 0.35), (0.35, 2.0, 0.6), (0.3, 2.25, 1.15)], 5), lambda t: 0.4 - t * 0.27, scale, 9))
    glow = pet.piece("Glow")
    glow.put(blob((0.62, 0.62, 0.95), (0.3, 2.27, 1.6), rgb(255, 150, 60), detail=6, warp=lambda p, v: (p.x * (1 - v.z * 0.45), p.y * (1 - v.z * 0.45), p.z)), 0)
    glow.put(blob((0.36, 0.7, 0.5), (0.3, 2.27, 1.5), rgb(255, 236, 130), detail=4), 0)
    pet.feet(scale, 0.52, -0.1, (0.68, 0.85, 0.5), 0.12)
    pet.arms(scale, 0.86, 1.05, -0.45, (0.36, 0.38, 0.6))
    face = pet.face(head)
    face.eyes_open(2.66, 0.7, 0.62, 0.74, rgb(255, 180, 60))
    face.brows(3.2, 0.7, 0.4, 0.1, rgb(96, 56, 160), 0.12)
    face.blush(2.16, 1.02, 0.36)
    pet.face(head, muzzle).grin(2.0, 0.36, 0.22, fang=True)
    face.shine(-0.78, 3.42, 0.34, 20)
    return pet


def oatie():
    pet = Pet("Oatie", bounce=0.6, rigid=True)
    body = pet.body
    cookie, raisin = rgb(226, 164, 98), rgb(112, 60, 92)

    def lumpy(p, v):
        angle = math.atan2(v.z, v.x)
        edge = 1 + 0.028 * math.sin(angle * 5 + 1) + 0.022 * math.sin(angle * 9)
        return (p.x * edge, p.y, p.z * edge)

    disc = body.put(blob((3.1, 1.15, 3.0), (0, 0, 1.78), cookie, 2.0, 2.6, detail=13, warp=lumpy))
    face = pet.face(disc)
    for x, z, w in ((-0.98, 2.62, 0.44), (0.24, 2.86, 0.4), (1.06, 2.42, 0.36), (-1.12, 1.0, 0.34), (0.96, 0.86, 0.42), (-0.2, 0.66, 0.36)):
        spot = face.at(x, z, 0)
        body.put(blob((w, 0.26, w * 0.82), spot, raisin, 2.4, detail=5, turn=rot(y=x * 60)), 0.035)
    for x, z in ((-0.42, 2.52), (0.72, 2.8), (-1.26, 1.9), (1.26, 1.62), (0.42, 0.6), (-0.68, 0.78)):
        body.put(blob((0.34, 0.12, 0.14), face.at(x, z, 0), rgb(250, 214, 150), 2, detail=3, turn=rot(y=x * 90)), 0)
    pet.feet(raisin, 0.55)
    pet.arms(cookie, 1.52, 1.45, 0)
    face.eyes_open(1.86, 0.56, 0.54, 0.64, rgb(210, 130, 70))
    face.brows(2.32, 0.56, 0.36, -0.1, rgb(122, 72, 40), 0.1)
    face.blush(1.46, 0.98, 0.42, rgb(255, 128, 110))
    face.cat(1.5, 0.52)
    return pet


def smudge():
    pet = Pet("Smudge", bounce=0.5)
    body = pet.body
    top = body.put(blob((2.4, 1.6, 2.1), (0, 0, 2.05), PINK, 4.2, detail=12, turn=rot(y=4)))
    body.put(blob((2.52, 1.72, 1.35), (0, 0, 0.92), rgb(104, 164, 240), 5, detail=9))
    body.put(blob((2.58, 1.78, 0.34), (0, 0, 1.0), WHITE, 5, detail=6), 0)
    pet.feet(PINK, 0.58)
    pet.arms(PINK, 1.36, 1.5)
    face = pet.face(top)
    face.eyes_open(2.2, 0.56, 0.54, 0.62, rgb(255, 110, 170), look=0.05)
    face.brows(2.68, 0.56, 0.46, 0.2, rgb(140, 50, 96), 0.12, cocked=0.08)
    face.blush(1.84, 0.92, 0.36, rgb(255, 96, 140))
    face.smile(1.84, 0.4, 0.12, 0.07)
    for x, z, r in ((1.75, 0.2, 0.2), (1.95, 0.55, 0.14), (-1.75, 0.16, 0.17)):
        body.put(blob((r * 1.5, r, r), (x, -0.2, z), rgb(255, 178, 210), 3, detail=3), 0.03)
    return pet


def stubby():
    pet = Pet("Stubby", bounce=0.9, rigid=True)
    body = pet.body
    yellow = rgb(255, 208, 74)

    def stripes(share, angle):
        base = shade(yellow, share)
        return mix(base, rgb(255, 170, 50), 0.45) if math.cos(angle * 3 + 1.57) > 0.72 else base

    body.put(blob((2.1, 2.1, 1.1), (0, 0, 0.6), PINK, 3, 2.0, detail=9))
    body.put(lathe([(1.0, 0.85), (1.12, 0.9), (1.12, 1.18), (1.05, 1.22), (1.12, 1.26), (1.12, 1.42), (1.0, 1.46)], STEEL, sides=28))
    wood = lathe([(0.98, 1.35), (1.12, 1.45), (1.16, 2.1), (1.14, 2.75), (1.04, 2.86)], stripes, sides=36)
    barrel = body.put(wood)
    body.put(lathe([(1.12, 2.72), (1.1, 2.86), (0.62, 3.6), (0.4, 3.88)], rgb(255, 224, 178), sides=28))
    body.put(blob((0.86, 0.86, 1.0), (0, 0, 4.0), rgb(84, 74, 104), 2, detail=7, warp=lambda p, v: (p.x * (1 - v.z * 0.4), p.y * (1 - v.z * 0.4), p.z)))
    pet.feet(PINK, 0.5, -0.2, z=0.18)
    pet.arms(yellow, 1.22, 1.75)
    face = pet.face(barrel)
    face.eyes_open(2.28, 0.46, 0.5, 0.64, rgb(255, 160, 50))
    face.brows(2.74, 0.46, 0.34, -0.08, rgb(150, 92, 34), 0.09)
    face.blush(1.86, 0.78, 0.34)
    face.grin(1.82, 0.4, 0.34)
    return pet


def sudsy():
    pet = Pet("Sudsy", bounce=0.8)
    body = pet.body
    sponge = rgb(255, 222, 104)
    block = body.put(blob((2.7, 1.6, 2.05), (0, 0, 1.35), sponge, 4, detail=13, warp=lambda p, v: (p.x * (1 + 0.03 * math.sin(p.z * 5)), p.y, p.z)))
    face = pet.face(block)
    for x, z, w in ((-1.02, 1.95, 0.3), (1.0, 2.0, 0.24), (-1.08, 0.72, 0.24), (1.06, 0.66, 0.32), (0.42, 0.5, 0.2), (-0.4, 0.56, 0.16), (0.1, 2.1, 0.18)):
        face.patch(body, oval(w, w * 0.84, 14), x, z, rgb(226, 170, 60), 0.012)
        face.patch(body, oval(w * 0.7, w * 0.56, 12), x + 0.01, z + 0.02, rgb(192, 136, 44), 0.022)
    foam = ((-0.9, 0, 2.42, 0.86), (-0.3, -0.18, 2.62, 0.98), (0.42, -0.08, 2.55, 0.9), (0.98, 0.05, 2.36, 0.66), (0.08, 0.1, 3.05, 0.72), (-0.62, 0.35, 2.7, 0.7), (0.66, 0.4, 2.62, 0.7))
    for x, y, z, r in foam:
        body.put(blob((r, r, r * 0.94), (x, y, z), rgb(238, 250, 255), detail=7), 0.05)
    for x, y, z, r in ((-1.7, -0.2, 2.9, 0.34), (1.72, 0, 2.5, 0.28), (1.45, -0.1, 3.2, 0.42)):
        body.put(blob((r, r, r), (x, y, z), rgb(190, 232, 255), detail=5), 0.035)
        body.put(blob((r * 0.32, 0.05, r * 0.32), (x - r * 0.15, y - r * 0.47, z + r * 0.15), WHITE, detail=3), 0)
    pet.feet(rgb(120, 200, 250), 0.62)
    pet.arms(sponge, 1.46, 1.2)
    face.eyes_happy(1.5, 0.56, 0.6)
    face.blush(1.1, 0.96, 0.44, rgb(255, 136, 110))
    face.grin(1.1, 0.5, 0.42)
    return pet


def gulp():
    pet = Pet("Gulp", bounce=0.6)
    body = pet.body
    blue, coral = rgb(126, 206, 250), rgb(255, 132, 108)
    bottle = body.put(lathe([(0.8, 0.2), (1.08, 0.28), (1.2, 0.6), (1.2, 1.9), (1.16, 2.25), (0.86, 2.62), (0.62, 2.76)], blue, sides=30))
    body.put(lathe([(1.17, 0.52), (1.25, 0.58), (1.25, 0.92), (1.17, 0.98)], WHITE, sides=30), 0.03)
    body.put(blob((1.5, 1.5, 0.66), (0, 0, 2.95), coral, 3, 2, detail=8))
    body.put(tube(curve([(0.1, 0, 3.2), (0.12, 0, 3.6), (0.2, -0.05, 3.85), (0.62, -0.1, 4.0)], 5), 0.15, WHITE, 8), 0.05)
    # Drops of effort.
    for x, z, r in ((-1.62, 2.55, 0.26), (1.65, 2.1, 0.32)):
        body.put(blob((r, r, r * 1.35), (x, -0.1, z), rgb(160, 224, 255), detail=5, warp=lambda p, v: (p.x * (1 - v.z * 0.5), p.y * (1 - v.z * 0.5), p.z)), 0.04)
    pet.feet(coral, 0.5)
    pet.arms(blue, 1.32, 1.25)
    face = pet.face(bottle)
    face.eyes_open(1.72, 0.48, 0.52, 0.66, rgb(60, 150, 250), lashes=True)
    face.blush(1.28, 0.82, 0.36)
    face.grin(1.26, 0.36, 0.3)
    face.shine(-0.62, 2.28, 0.34)
    return pet


def scoopy():
    pet = Pet("Scoopy", hover=0.5, bounce=0.7)
    body = pet.body
    mint = rgb(160, 238, 206)

    def waffle(share, angle):
        base = shade(WAFFLE, share)
        a, b = math.sin(angle * 4 + share * 9), math.sin(angle * 4 - share * 9)
        return mix(base, rgb(196, 122, 58), 0.6) if abs(a) < 0.24 or abs(b) < 0.24 else base

    rows = [(0.1, 0.0), (0.26, 0.08)] + [(0.26 + i / 11 * 1.02, 0.08 + i / 11 * 1.5) for i in range(1, 12)] + [(1.2, 1.68)]
    body.put(lathe(rows, waffle, sides=48))
    scoop = body.put(blob((3.0, 2.8, 2.5), (0, 0, 2.62), mint, 2.15, detail=14))
    for i in range(9):
        a = i / 9 * math.tau + 0.2
        drop = 0.5 + (i * 7 % 3) * 0.16
        body.put(blob((0.8, 0.66, drop * 1.5), (math.sin(a) * 1.08, -math.cos(a) * 1.0, 1.72), mint, 2.1, detail=6, turn=rot(z=math.degrees(a))), 0.045)
    cap = blob((2.3, 2.2, 0.95), (0, 0.05, 3.62), CHOCOLATE, 2.2, detail=9, warp=lambda p, v: (p.x, p.y, p.z + (math.sin(math.atan2(v.y, v.x) * 5) * 0.12 if v.z < 0.2 else 0)))
    body.put(cap)
    cherry(body, 0.05, 0, 4.2, 0.72)
    for i in range(6):
        a = i * 1.05 + 0.3
        body.put(blob((0.12, 0.12, 0.32), (math.sin(a) * 0.78, -math.cos(a) * 0.74, 3.92), [GOLD, PINK, WHITE][i % 3], 2.4, detail=3, turn=rot(50, i * 60, i * 40)), 0.022)
    pet.arms(mint, 1.52, 2.05)
    face = pet.face(scoop)
    face.eyes_open(2.62, 0.62, 0.62, 0.74, rgb(60, 200, 150))
    face.blush(2.14, 1.02, 0.44)
    face.grin(2.1, 0.56, 0.44)
    return pet


def dumbelle():
    pet = Pet("Dumbelle", hover=0.3, bounce=0.35, rigid=True)
    body = pet.body
    iron = rgb(126, 128, 164)
    middle = body.put(blob((2.0, 1.75, 1.9), (0, 0, 1.45), PINK, 2.4, detail=12))
    for s in (-1, 1):
        body.put(blob((0.56, 2.3, 2.3), (s * 1.12, 0, 1.45), iron, 3.2, 2.0, detail=9, warp=None))
        body.put(blob((0.5, 1.7, 1.7), (s * 1.52, 0, 1.45), rgb(255, 178, 210), 3, 2.0, detail=8))
        body.put(blob((0.4, 0.62, 0.62), (s * 1.85, 0, 1.45), STEEL, 2.6, detail=5))
    band = lathe([(0.86, -0.17), (0.93, -0.12), (0.93, 0.12), (0.86, 0.17)], WHITE, (0, 0, 2.12), 26)
    body.put(band, 0.035)
    body.put(lathe([(0.925, -0.035), (0.945, 0), (0.925, 0.035)], CHERRY, (0, 0, 2.12), 26), 0)
    # A bow holds the band.
    for s in (-1, 1):
        body.put(blob((0.5, 0.24, 0.42), (0.42 + s * 0.26, -0.72, 2.42), CHERRY, 2.2, detail=5, turn=rot(y=-s * 24)), 0.04)
    body.put(blob((0.24, 0.26, 0.24), (0.42, -0.78, 2.4), rgb(255, 90, 110), detail=4), 0.035)
    face = pet.face(middle)
    face.eyes_open(1.46, 0.4, 0.44, 0.54, rgb(255, 110, 170), lashes=True)
    face.brows(1.86, 0.4, 0.3, 0.12, rgb(140, 50, 96), 0.09)
    face.blush(1.08, 0.62, 0.3, rgb(255, 96, 140))
    face.grin(1.06, 0.36, 0.26)
    return pet


def treads():
    pet = Pet("Treads", bounce=0.7, rigid=True)
    body = pet.body
    rubber = rgb(92, 88, 116)
    tire = lathe([(0.98, -0.5), (1.2, -0.62), (1.5, -0.55), (1.62, -0.3), (1.64, 0), (1.62, 0.3), (1.5, 0.55), (1.2, 0.62), (0.98, 0.5)], lambda share, angle: mix(rubber, WHITE, 0.1 * max(0, math.sin(angle))), (0, 0, 1.72), 40, rot(x=90))
    body.put(tire)
    for i in range(14):
        a = i / 14 * math.tau
        body.put(blob((0.4, 1.02, 0.26), (math.sin(a) * 1.64, 0, 1.72 + math.cos(a) * 1.64), rgb(72, 68, 94), 4, detail=4, turn=rot(y=math.degrees(a))), 0.03)
    hub = body.put(blob((2.3, 1.36, 2.3), (0, 0, 1.72), rgb(250, 246, 240), 2.0, 3.0, detail=12, warp=lambda p, v: p))
    pet.feet(rgb(255, 132, 70), 0.6, -0.1, (0.72, 0.95, 0.46), 0.05)
    pet.arms(rubber, 1.66, 1.35, 0)
    face = pet.face(hub)
    face.eyes_open(1.84, 0.46, 0.5, 0.6, rgb(255, 140, 60))
    face.brows(2.32, 0.46, 0.38, 0.1, INK, 0.11, cocked=0.07)
    face.blush(1.44, 0.78, 0.34)
    face.smile(1.44, 0.44, 0.14, 0.05)
    return pet


def globey():
    pet = Pet("Globey", bounce=0.4, rigid=True)
    body = pet.body
    sea, land = rgb(112, 190, 250), rgb(140, 220, 120)
    body.put(blob((2.0, 1.8, 0.5), (0, 0, 0.26), rgb(176, 116, 76), 3, 2.0, detail=8))
    body.put(lathe([(0.3, 0.4), (0.2, 0.62), (0.26, 0.85)], GOLD, sides=14))
    middle = Vector((0, 0, 2.1))
    ball = blob((2.75, 2.75, 2.75), middle, sea, detail=18)
    for i, v in enumerate(ball.verts):
        d = (v - middle).normalized()
        # Keep the coasts away from the face, or the eyes get lost in them.
        clear = max(0, 1 - math.hypot(d.x * 1.0, (d.z + 0.08) * 1.5) * 1.35) if d.y < 0 else 0
        height = noise.noise(d * 2.1 + Vector((7.3, 1.1, 4.2))) - clear * 1.4
        if d.z > 0.9 or d.z < -0.92:
            ball.colors[i] = shade(WHITE, 0.8)
        elif height > 0.04:
            ball.colors[i] = shade(land, (d.z + 1) / 2)
    body.put(ball)
    ring = [(math.cos(a / 24 * math.pi - math.pi / 2) * 1.62, 0, 2.1 + math.sin(a / 24 * math.pi - math.pi / 2) * 1.62) for a in range(25)]
    body.put(tube(ring, 0.1, GOLD, 7), 0.045)
    for z in (0.5, 3.7):
        body.put(blob((0.34, 0.34, 0.3), (0, 0, z), GOLD, detail=5), 0.04)
    face = pet.face(ball)
    face.eyes_open(2.12, 0.56, 0.52, 0.62, rgb(90, 130, 220))
    face.blush(1.7, 0.98, 0.38)
    face.smile(1.68, 0.4, 0.15)
    # Round reading glasses: it has read every page.
    for s in (-1, 1):
        rim = [face.at(s * 0.56 + math.cos(a / 22 * math.tau) * 0.46, 2.12 + math.sin(a / 22 * math.tau) * 0.46, 0.13) for a in range(22)]
        pet.body.put(tube(rim, 0.05, rgb(94, 62, 66), 6, closed=True), 0)
    pet.body.put(tube([face.at(x, 2.2, 0.14) for x in (-0.12, 0, 0.12)], 0.05, rgb(94, 62, 66), 6), 0)
    return pet


def kettle():
    pet = Pet("Kettle", bounce=0.3, rigid=True)
    body = pet.body
    iron, violet = rgb(120, 118, 160), rgb(178, 136, 255)
    handle = [(math.cos(a / 14 * math.pi) * 0.86, 0.1, 2.15 + math.sin(a / 14 * math.pi) * 1.15) for a in range(15)]
    body.put(tube(handle, 0.24, violet, 10))
    ball = body.put(blob((2.95, 2.75, 2.55), (0, 0, 1.36), iron, 2.25, detail=14))
    band = blob((3.02, 2.82, 0.42), (0, 0, 2.02), CHERRY, 4, 2.0, detail=10)
    body.put(band, 0.04)
    for s in (-1, 1):
        body.put(blob((0.24, 0.5, 0.66), (1.28 + s * 0.16, 0.62, 1.74 - s * 0.02), CHERRY, 2.4, detail=5, turn=rot(x=-24, y=-s * 30)), 0.04)
    pet.feet(violet, 0.62, -0.2, z=0.14)
    pet.arms(iron, 1.56, 1.2, -0.2, (0.52, 0.54, 0.8))
    face = pet.face(ball)
    face.eyes_open(1.38, 0.58, 0.58, 0.64, rgb(178, 120, 255))
    face.brows(1.84, 0.56, 0.5, 0.24, INK, 0.13)
    face.blush(0.96, 0.98, 0.38)
    face.smile(0.96, 0.42, 0.14, 0.04)
    face.shine(-0.6, 2.36, 0.4, 16)
    return pet


def sparky():
    pet = Pet("Sparky", hover=1.2, bounce=0.5, rigid=True)
    body = pet.body
    bolt_color = rgb(255, 220, 70)
    body.put(lathe([(0.12, -0.1), (0.4, -0.02), (0.5, 0.12), (0.44, 0.22), (0.5, 0.32), (0.44, 0.42), (0.5, 0.52), (0.44, 0.62), (0.6, 0.72)], STEEL, sides=20))
    body.put(lathe([(1.0, 0.68), (1.16, 0.74), (1.16, 1.08), (1.0, 1.14)], rgb(172, 184, 210), sides=6), 0.05, flat=True)
    shell = body.put(blob((2.4, 2.2, 2.2), (0, 0, 2.08), rgb(255, 252, 246), 2.6, 2.0, detail=13))
    body.put(lathe([(0.8, 2.98), (0.84, 3.06), (0.66, 3.22), (0.7, 3.32), (0.5, 3.46)], rgb(255, 252, 246), sides=22))
    body.put(blob((0.62, 0.62, 0.62), (0, 0, 3.66), STEEL, 3, 2.0, detail=6))
    zig = [(0.1, 0.95), (-0.42, 0.02), (-0.06, 0.06), (-0.2, -0.85), (0.42, 0.22), (0.06, 0.2), (0.34, 0.9)]
    for s, name in ((-1, "ArmL"), (1, "ArmR")):
        arm = pet.piece(name, (s * 1.1, 0, 2.0))
        shape = [(x * s * 0.8, z * 0.8) for x, z in zig]
        arm.put(pillow(shape if s > 0 else shape[::-1], 0.3, bolt_color, (s * 1.55, 0, 2.15), rot(y=s * 28)))
    glow = pet.piece("Glow")
    for x, z, r in ((-1.15, 3.4, 0.3), (1.2, 3.55, 0.36), (0.5, 4.2, 0.24), (-1.5, 1.05, 0.22), (1.45, 0.95, 0.24)):
        glow.put(pillow(star(r, 0.36, 4, 1), 0.14, rgb(255, 236, 120), (x, -0.1, z)), 0)
    face = pet.face(shell)
    face.eyes_open(2.16, 0.52, 0.62, 0.8, rgb(255, 190, 40))
    face.brows(2.76, 0.52, 0.34, -0.12, rgb(90, 96, 130), 0.09)
    face.blush(1.66, 0.88, 0.4)
    face.grin(1.6, 0.52, 0.34)
    return pet


def tick_tock():
    pet = Pet("TickTock", bounce=0.8, rigid=True)
    body = pet.body
    red = rgb(246, 96, 92)
    case = body.put(blob((3.1, 1.5, 3.1), (0, 0, 1.85), red, 2.0, 3.0, detail=13, warp=None))
    rim = lathe([(1.16, 0.42), (1.3, 0.62), (1.24, 0.82), (1.1, 0.84)], rgb(255, 140, 130), (0, 0, 1.85), 34, rot(x=90))
    dial = body.put(blob((2.45, 0.5, 2.45), (0, -0.58, 1.85), CREAM, 2.0, 3.2, detail=12), 0.045)
    face = pet.face(dial)
    for i in range(12):
        a = i / 12 * math.tau
        face.patch(body, oval(0.1 if i % 3 else 0.15, 0.1 if i % 3 else 0.15, 10), math.sin(a) * 1.02, 1.85 + math.cos(a) * 1.02, rgb(190, 150, 140), 0.012)
    for s in (-1, 1):
        body.put(tube([(s * 0.7, 0, 3.0), (s * 0.88, 0, 3.35)], 0.12, STEEL, 7), 0.04)
        body.put(blob((1.25, 1.1, 0.95), (s * 0.98, 0, 3.5), GOLD, 2, detail=8, turn=rot(y=s * 32), warp=lambda p, v: (p.x, p.y, p.z if v.z > 0 else p.z * 0.35)))
    body.put(tube([(0, 0, 3.2), (0, 0, 3.75)], 0.08, STEEL, 6), 0.035)
    body.put(blob((0.46, 0.36, 0.36), (0, 0, 3.86), STEEL, 2.6, detail=5), 0.04)
    pet.feet(rgb(190, 60, 66), 0.75, -0.1, z=0.2)
    pet.arms(red, 1.62, 1.5, 0)
    face.eyes_open(1.9, 0.5, 0.52, 0.64, rgb(80, 190, 190))
    face.brows(2.38, 0.5, 0.36, 0.1, INK, 0.1)
    face.blush(1.46, 0.8, 0.36)
    face.grin(1.42, 0.42, 0.32)
    return pet


def champ():
    pet = Pet("Champ", bounce=0.6, rigid=True)
    body = pet.body
    body.put(blob((1.9, 1.7, 0.62), (0, 0, 0.32), rgb(140, 88, 70), 4.4, detail=8))
    pet.face(blob((1.9, 1.7, 0.62), (0, 0, 0.32), WHITE, 4.4, detail=8)).patch(body, oval(0.9, 0.26, 20, 5), 0, 0.34, rgb(255, 232, 150), 0.02)
    body.put(lathe([(0.62, 0.58), (0.5, 0.72), (0.28, 0.92), (0.4, 1.12), (0.7, 1.25)], GOLD, sides=20))
    cup = body.put(lathe([(0.35, 1.08), (0.85, 1.16), (1.2, 1.5), (1.36, 2.1), (1.4, 2.7), (1.42, 3.0)], GOLD, sides=36))
    body.put(lathe([(1.36, 2.9), (1.54, 2.94), (1.58, 3.08), (1.52, 3.22), (1.2, 3.24)], rgb(255, 226, 130), sides=36))
    for s in (-1, 1):
        loop = [(s * (1.22 + math.cos(math.radians(a)) * 0.62), 0, 2.25 + math.sin(math.radians(a)) * 0.62) for a in range(-105, 106, 15)]
        body.put(tube(loop, 0.15, rgb(255, 226, 130), 8))
    body.put(pillow(star(0.82), 0.44, rgb(255, 236, 120), (0, 0, 3.88)))
    glow = pet.piece("Glow")
    for x, z, r in ((-1.4, 3.6, 0.3), (1.5, 3.45, 0.24), (1.95, 1.3, 0.2)):
        glow.put(pillow(star(r, 0.34, 4, 1), 0.12, WHITE, (x, -0.2, z)), 0)
    face = pet.face(cup)
    face.eyes_open(2.3, 0.54, 0.56, 0.68, rgb(255, 150, 40), wink=True)
    face.blush(1.88, 0.92, 0.38, rgb(255, 124, 90))
    face.grin(1.82, 0.5, 0.38)
    face.shine(-0.86, 2.72, 0.3, 40)
    return pet


def disco():
    pet = Pet("Disco", hover=1.8, bounce=0.5, rigid=True)
    body = pet.body
    middle = Vector((0, 0, 1.6))
    radius = 1.42
    hues = [rgb(255, 150, 206), rgb(196, 160, 255), rgb(150, 200, 255), rgb(170, 244, 236), rgb(255, 224, 160), rgb(236, 236, 255)]
    core = blob((radius * 2,) * 3, middle, rgb(120, 104, 170), detail=12)
    body.put(core)
    tiles = Shape()
    rows = 9
    for r in range(rows):
        low, high = (r + 0.06) / rows * math.pi, (r + 0.94) / rows * math.pi
        count = max(4, round(math.sin((r + 0.5) / rows * math.pi) * 18))
        for c in range(count):
            left, right = (c + 0.05) / count * math.tau, (c + 0.95) / count * math.tau
            corners = []
            for p, t in ((low, left), (high, left), (high, right), (low, right)):
                corners.append(middle + Vector((math.sin(p) * math.cos(t), math.sin(p) * math.sin(t), math.cos(p))) * (radius + 0.045))
            hue = hues[(r * 5 + c * 7 + r * c) % len(hues)]
            tiles.add(corners, [shade(hue, 1 - r / rows)] * 4, [(0, 1, 2, 3)])
    body.put(tiles, 0, flat=True)
    # Headphones it never takes off.
    arc = [(math.cos(a / 18 * math.pi) * 1.6, 0.05, 1.72 + math.sin(a / 18 * math.pi) * 1.62) for a in range(19)]
    body.put(tube(arc, 0.15, rgb(92, 72, 160), 8))
    for s in (-1, 1):
        body.put(blob((0.52, 1.0, 1.1), (s * 1.55, 0.05, 1.62), rgb(255, 104, 180), 2.6, detail=8))
        body.put(blob((0.24, 0.62, 0.7), (s * 1.8, 0.05, 1.62), rgb(140, 236, 255), 2.4, detail=6), 0.035)
    face = pet.face(core)
    # Star shades. The eyes are underneath, so the lenses carry the blink.
    for s in (-1, 1):
        spot = (s * 0.58, -1.36, 1.78)
        body.put(pillow(star(0.64, 0.6), 0.24, rgb(255, 92, 170), spot, rot(z=s * 22)), 0.045)
        lens = Vector(spot) + Vector((0, -0.075, 0))
        pet.eyes.put(pillow(star(0.45, 0.62), 0.2, rgb(76, 44, 116), lens, rot(z=s * 22)), 0)
        pet.eyes.put(blob((0.2, 0.06, 0.11), lens + Vector((-0.13, -0.11, 0.12)), WHITE, detail=3, turn=rot(y=-30)), 0)
        pet.lids.put(pillow(star(0.45, 0.62), 0.2, rgb(54, 32, 86), lens, rot(z=s * 22)), 0)
        w = 0.2
        x = lens.x + s * 0.02
        pet.lids.put(tube(curve([(x - w, lens.y - 0.13, 1.8), (x, lens.y - 0.15, 1.7), (x + w, lens.y - 0.13, 1.8)], 4), 0.035, WHITE, 6), 0)
    body.put(tube([(-0.16, -1.5, 1.84), (0.16, -1.5, 1.84)], 0.07, rgb(255, 92, 170), 6), 0.035)
    face.blush(1.12, 0.86, 0.36, rgb(255, 110, 160))
    face.grin(1.04, 0.5, 0.36)
    return pet


def nova():
    pet = Pet("Nova", hover=2, bounce=0.6)
    body = pet.body
    cyan, violet, navy = rgb(130, 236, 255), rgb(178, 146, 255), rgb(86, 88, 190)

    def space(share, angle):
        base = shade(navy, share)
        a, b = math.sin(angle * 4 + share * 8), math.sin(angle * 4 - share * 8)
        return mix(base, rgb(150, 150, 255), 0.55) if abs(a) < 0.24 or abs(b) < 0.24 else base

    rows = [(0.1, 0.0), (0.24, 0.08)] + [(0.24 + i / 10 * 0.96, 0.08 + i / 10 * 1.3) for i in range(1, 11)] + [(1.12, 1.46)]
    body.put(lathe(rows, space, sides=48))
    head = body.put(blob((2.95, 2.75, 1.95), (0, 0, 2.15), cyan, 2.35, 2.0, detail=14))
    body.put(blob((2.25, 2.1, 1.05), (0.05, 0.05, 3.1), violet, 2.2, 2.0, detail=9))
    body.put(blob((1.5, 1.4, 0.9), (-0.04, 0.02, 3.7), cyan, 2.2, 2.0, detail=8))
    body.put(tube(curve([(0, 0, 4.0), (0.02, 0, 4.35), (0.2, 0, 4.6), (0.42, -0.02, 4.55)], 5), lambda t: 0.36 - t * 0.27, violet, 9))
    ring = [(math.cos(a / 40 * math.tau) * 1.95, math.sin(a / 40 * math.tau) * 1.85, 2.95 + math.cos(a / 40 * math.tau) * 0.42) for a in range(40)]
    body.put(tube(ring, 0.1, GOLD, 7, closed=True), 0.04)
    glow = pet.piece("Glow")
    for x, y, z, r in ((-1.75, -0.6, 3.5, 0.34), (1.9, -0.5, 2.05, 0.28), (1.0, -0.6, 4.3, 0.24), (-1.5, -0.4, 1.0, 0.22)):
        glow.put(pillow(star(r, 0.5), 0.16, rgb(255, 240, 150), (x, y, z)), 0)
    pet.arms(cyan, 1.52, 1.75)
    face = pet.face(head)
    face.eyes_open(2.2, 0.62, 0.62, 0.74, rgb(190, 90, 255))
    face.blush(1.72, 1.02, 0.42, rgb(255, 140, 210))
    face.grin(1.7, 0.4, 0.32)
    return pet


PETS = [
    sprinkles, boingo, zoomer, boo_bubble, toasty, oatie, smudge, stubby, sudsy, gulp,
    scoopy, dumbelle, treads, globey, kettle, sparky, tick_tock, champ, disco, nova,
]
