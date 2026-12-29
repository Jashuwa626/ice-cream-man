"""Builds the bosses in Blender: pictures of them, and the meshes for Studio.

blender -b --python tools/bosses/build.py -- <output folder> [map ids]
"""

import base64
import json
import math
import os
import random
import struct
import sys

import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from bosses import BOSSES, SIDES  # noqa: E402
from kit import mix  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1 :]
folder, only = args[0], args[1:]
os.makedirs(folder, exist_ok=True)
MOST_TRIANGLES = 19500
# What a phone can draw, with all the rest of the map around it.
BUDGET = {"Chest": 14000, "Head": 14000, "Jaw": 2500, "Hand": 2200, "Hair": 8500, "Cape": 5000, "SkirtTop": 5500, "SkirtLow": 6500}
LIMB_BUDGET = 2400
SHADE_REACH = 9
RAYS = 20


def to_linear(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def material(name, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    paint = tree.nodes.new("ShaderNodeVertexColor")
    paint.layer_name = "Color"
    tree.links.new(paint.outputs[0], shader.inputs["Base Color"])
    tree.links.new(paint.outputs[0], shader.inputs["Emission Color"])
    shader.inputs["Emission Strength"].default_value = strength
    shader.inputs["Roughness"].default_value = 0.55
    mat.use_backface_culling = True
    return mat


def bend_arm(boss, side):
    """Where the arm's joints go for a picture, and to shade it by."""
    shoulder = Vector((boss.shoulder.x * side, boss.shoulder.y, boss.shoulder.z))
    out = Matrix.Rotation(side * math.radians(-24), 4, "Y") @ Matrix.Rotation(math.radians(-8), 4, "X")
    upper = Matrix.Translation(shoulder) @ out
    elbow = upper @ Matrix.Translation((0, 0, -boss.upper))
    fore = elbow @ Matrix.Rotation(math.radians(-58), 4, "X") @ Matrix.Rotation(side * math.radians(16), 4, "Y")
    hand = fore @ Matrix.Translation((0, 0, -boss.fore))
    return {"Upper": upper, "Fore": fore, "Hand": hand}


random.seed(4)
DIRECTIONS = []
while len(DIRECTIONS) < RAYS:
    v = Vector([random.uniform(-1, 1) for _ in range(3)])
    if 0.1 < v.length < 1:
        DIRECTIONS.append(v.normalized())

plain, bright = material("Boss", 0.1), material("Glow", 1.6)
index, made = [], []
for map_id, make in BOSSES.items():
    if only and map_id not in only:
        continue
    boss = make()
    places = {name: Matrix.Identity(4) for name in ("Chest", "Head", "Glow", "Jaw", "Hair", "Cape", "SkirtTop", "SkirtLow")}
    for side, name in SIDES:
        for part, move in bend_arm(boss, side).items():
            places[name + part] = move
        for part, low in (("Thigh", 0), ("Shin", boss.thigh), ("Foot", boss.leg)):
            places[name + part] = Matrix.Translation((boss.hip * side, 0, -low))
    done = {
        name: piece.lighten(BUDGET.get(name, BUDGET["Hand"] if name.endswith("Hand") else LIMB_BUDGET)).finish()
        for name, piece in boss.pieces.items()
    }
    # Shade every corner by how much of the boss is close around it.
    verts, tris = [], []
    for name, (v, _, _, t) in done.items():
        base = len(verts)
        verts += [places[name] @ p for p in v]
        tris += [tuple(i + base for i in f) for f in t]
    tree = BVHTree.FromPolygons(verts, tris)
    things, total = [], 0
    for name, (v, n, c, t) in done.items():
        move, spin = places[name], places[name].to_3x3()
        shaded = []
        for p, normal, color in zip(v, n, c):
            if name == "Glow" or min(color) > 0.97:
                shaded.append(color)
                continue
            spot, up = move @ p, spin @ normal
            dark = 0.0
            for way in DIRECTIONS:
                way = (way + up * 1.02).normalized()
                hit = tree.ray_cast(spot + up * 0.08, way, SHADE_REACH)
                if hit[0] is not None:
                    dark += 1 - hit[3] / SHADE_REACH
            dark = min(1, dark / RAYS * (0.7 if name in ("Head", "Jaw") else 1.4))
            low = tuple(a * f for a, f in zip(color, (0.4, 0.33, 0.45)))
            shaded.append(mix(color, low, dark))
        total += len(t)
        if len(t) > MOST_TRIANGLES or len(v) > 60000:
            print("TOO BIG", boss.name, name, len(t))
        mesh = bpy.data.meshes.new(f"{map_id}{name}")
        mesh.from_pydata([move @ p for p in v], [], t)
        layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for i, color in enumerate(shaded):
            layer.data[i].color = (*to_linear(color), 1)
        mesh.normals_split_custom_set_from_vertices([spin @ a for a in n])
        thing = bpy.data.objects.new(mesh.name, mesh)
        thing.data.materials.append(bright if name == "Glow" else plain)
        bpy.context.collection.objects.link(thing)
        things.append(thing)
        # Roblox: Y is up and -Z is the front, so X runs the other way. Studio's
        # meshes sit around their middle.
        low = Vector([min(p[i] for p in v) for i in range(3)])
        high = Vector([max(p[i] for p in v) for i in range(3)])
        middle = (low + high) / 2
        data = bytearray(struct.pack("<II", len(v), len(t)))
        for p, a, color in zip(v, n, shaded):
            p = p - middle
            data += struct.pack("<fff", -p.x, p.z, p.y)
            data += struct.pack("<bbb", *(round(max(-1, min(1, k)) * 127) for k in (-a.x, a.z, a.y)))
            data += struct.pack("<BBB", *(round(max(0, min(1, k)) * 255) for k in color))
        for tri in t:
            data += struct.pack("<HHH", *tri)
        with open(os.path.join(folder, f"{map_id}_{name}.txt"), "w") as file:
            file.write(base64.b64encode(bytes(data)).decode())
        pivot = boss.pivots.get(name, Vector())
        offset = middle - pivot
        index.append(",".join([map_id, name] + [f"{a:.4f}" for a in (-offset.x, offset.z, offset.y)]))
        print("PIECE", boss.name, name, len(v), len(t))
    print("BOSS", boss.name, total)
    made.append((map_id, boss, things))
    with open(os.path.join(folder, f"{map_id}.json"), "w") as file:
        json.dump(
            {
                "Shoulder": (abs(boss.shoulder.x), boss.shoulder.z, boss.shoulder.y),
                "Upper": boss.upper,
                "Fore": boss.fore,
                "Neck": (0, boss.pivots["Head"].z, boss.pivots["Head"].y),
                "Jaw": (0, boss.pivots["Jaw"].z, boss.pivots["Jaw"].y),
                "Hip": boss.hip,
                "Leg": boss.leg,
                **{
                    name: (0, boss.pivots[name].z, boss.pivots[name].y)
                    for name in ("Hair", "Cape")
                    if name in boss.pivots
                },
            },
            file,
        )
    with open(os.path.join(folder, f"{map_id}_index.txt"), "w") as file:
        file.write("\n".join(line for line in index if line.startswith(map_id + ",")))

scene = bpy.context.scene
for thing in list(scene.collection.all_objects):
    if thing.type in ("LIGHT", "CAMERA") or thing.name == "Cube":
        bpy.data.objects.remove(thing)
for turn, power, tint in (((0.75, 0.15, -0.6), 3.6, (1, 0.95, 0.88)), ((1.2, 0, 2.6), 1.6, (0.8, 0.86, 1))):
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.rotation_euler, sun.data.color = power, 0.1, turn, tint
    scene.collection.objects.link(sun)
world = bpy.data.worlds.new("World")
world.use_nodes = True
background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs[0].default_value = (0.5, 0.6, 0.78, 1)
background.inputs[1].default_value = 0.6
scene.world = world
scene.render.engine = "CYCLES"
scene.cycles.samples = 20
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "Standard"
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
scene.collection.objects.link(camera)
scene.camera = camera
camera.data.clip_end = 2000
for map_id, boss, things in made:
    for _, _, others in made:
        for thing in others:
            thing.hide_render = others is not things
    neck = boss.pivots["Head"]
    for shot, target, back, lens, size in (
        ("full", Vector((0, 0, 12)), Vector((-60, -230, 20)), 50, (800, 1000)),
        ("face", neck + Vector((0, 0, 13)), Vector((-22, -76, 2)), 50, (700, 700)),
        ("back", Vector((0, 0, 12)), Vector((90, 220, 40)), 50, (480, 600)),
    ):
        camera.data.lens = lens
        camera.location = target + back
        camera.rotation_euler = (-back).to_track_quat("-Z", "Y").to_euler()
        scene.render.resolution_x, scene.render.resolution_y = size
        scene.render.filepath = os.path.join(folder, f"{map_id}_{shot}.png")
        bpy.ops.render.render(write_still=True)
