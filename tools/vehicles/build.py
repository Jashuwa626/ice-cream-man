"""Builds the vehicles and the toys in Blender: a picture, and the meshes for Studio.

blender -b --python tools/vehicles/build.py -- <output folder> vehicles|toys [names]
"""

import base64
import math
import os
import struct
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from carkit import wheel  # noqa: E402
from toys import TOYS  # noqa: E402
from vehicles import VEHICLES  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1 :]
folder, kind, only = args[0], args[1], args[2:]
os.makedirs(folder, exist_ok=True)
REST = 2.1  # studs from the underside of the chassis to the ground
SPACE = 17 if kind == "vehicles" else 8.5
# Only seen in the game when a vehicle dozes.
ASLEEP = ("EyeShut", "MouthAsleep")


def to_linear(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def material(name, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    tree = mat.node_tree
    shader = next(n for n in tree.nodes if n.type == "BSDF_PRINCIPLED")
    color = tree.nodes.new("ShaderNodeVertexColor")
    color.layer_name = "Color"
    shader.inputs["Roughness"].default_value = 0.45
    # Culled by hand, since a path tracer draws both sides.
    clear = tree.nodes.new("ShaderNodeBsdfTransparent")
    back = tree.nodes.new("ShaderNodeNewGeometry")
    pick = tree.nodes.new("ShaderNodeMixShader")
    out = next(n for n in tree.nodes if n.type == "OUTPUT_MATERIAL")
    tree.links.new(color.outputs["Color"], shader.inputs["Base Color"])
    tree.links.new(color.outputs["Color"], shader.inputs["Emission Color"])
    shader.inputs["Emission Strength"].default_value = strength
    tree.links.new(back.outputs["Backfacing"], pick.inputs[0])
    tree.links.new(shader.outputs[0], pick.inputs[1])
    tree.links.new(clear.outputs[0], pick.inputs[2])
    tree.links.new(pick.outputs[0], out.inputs["Surface"])
    return mat


def draw(name, piece, place, mat):
    for is_ink in (False, True):
        tris = [t for i, t in enumerate(piece.tris) if (i in piece.ink) == is_ink]
        if not tris:
            continue
        mesh = bpy.data.meshes.new(name)
        mesh.from_pydata([place @ v for v in piece.verts], [], tris)
        layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(piece.colors):
            layer.data[i].color = (*to_linear(c), 1)
        turn = place.to_3x3()
        mesh.normals_split_custom_set_from_vertices([turn @ n for n in piece.normals])
        thing = bpy.data.objects.new(mesh.name, mesh)
        thing.data.materials.append(mat)
        # Ink would shade the vehicle it surrounds.
        thing.visible_shadow = thing.visible_diffuse = not is_ink
        bpy.context.collection.objects.link(thing)


def export(vehicle, piece):
    """Writes a mesh around its middle, and returns that middle in Roblox's axes."""
    low = Vector([min(v[i] for v in piece.verts) for i in range(3)])
    high = Vector([max(v[i] for v in piece.verts) for i in range(3)])
    middle = (low + high) / 2
    data = bytearray(struct.pack("<II", len(piece.verts), len(piece.tris)))
    # Y is up and -Z is the front there, so X runs the other way.
    for v, n, c in zip(piece.verts, piece.normals, piece.colors):
        p = v - middle
        data += struct.pack("<fff", -p.x, p.z, p.y)
        data += struct.pack("<bbb", *(round(max(-1, min(1, a)) * 127) for a in (-n.x, n.z, n.y)))
        data += struct.pack("<BBB", *(round(max(0, min(1, a)) * 255) for a in c))
    for tri in piece.tris:
        data += struct.pack("<HHH", *tri)
    with open(os.path.join(folder, f"{vehicle}_{piece.name}.txt"), "w") as file:
        file.write(base64.b64encode(bytes(data)).decode())
    return (-middle.x, middle.z, middle.y)


for thing in list(bpy.data.objects):
    bpy.data.objects.remove(thing)
paint, glow = material("Paint", 0.12), material("Glow", 1.0)
made = [make() for make in (VEHICLES if kind == "vehicles" else TOYS) if not only or make.__name__ in only]
columns = min(4, len(made))
lines = []
for index, car in enumerate(made):
    spot = Vector((index % columns * SPACE, 0, -(index // columns) * SPACE))
    pose = Matrix.Translation(spot) @ Matrix.Rotation(math.radians(-36 if kind == "vehicles" else -62), 4, "Z")
    pieces = [p for p in car.pieces.values() if p.tris]
    if hasattr(car, "trim") and car.name != "SundaeTank":
        pieces.append(wheel(car.name, car.trim, car.spokes))
    total = 0
    for piece in pieces:
        total += len(piece.tris)
        lines.append(",".join(["VehicleModels" if kind == "vehicles" else "ToyModels", car.name, piece.name] + [f"{a:.4f}" for a in export(car.name, piece)]))
        if piece.name == "Wheel":
            for side in (-1, 1):
                for x, y in car.axles:
                    turn = Matrix.Identity(4) if side > 0 else Matrix.Rotation(math.pi, 4, "Z")
                    draw(car.name + "Wheel", piece, pose @ Matrix.Translation((side * x, y, car.axle_height(REST))) @ turn, paint)
        elif not piece.name.startswith(ASLEEP):
            draw(car.name + piece.name, piece, pose, glow if piece.name in ("Glow", "Tip") else paint)
    print("MADE", car.name, total, {p.name: len(p.tris) for p in pieces})
with open(os.path.join(folder, "_index.txt"), "w") as file:
    file.write("\n".join(lines))

if "--no-picture" in sys.argv:
    sys.exit()

scene = bpy.context.scene
rows = (len(made) + columns - 1) // columns
width, height = columns * SPACE, rows * SPACE
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
scene.collection.objects.link(camera)
scene.camera = camera
camera.data.type = "ORTHO"
camera.data.ortho_scale = max(width, height)
aim = Vector(((columns - 1) * SPACE / 2, 0, (2.6 if kind == "vehicles" else 2.6) - (rows - 1) * SPACE / 2))
camera.location = aim + Vector((0, -90, 26))
camera.rotation_euler = (aim - camera.location).to_track_quat("-Z", "Y").to_euler()
camera.data.clip_end = 400
for turn, power in (((0.7, 0.2, -0.5), 3.2), ((1.1, 0, 0.9), 0.9)):
    sun = bpy.data.objects.new("Sun", bpy.data.lights.new("Sun", "SUN"))
    sun.data.energy, sun.data.angle, sun.rotation_euler = power, 0.4, turn
    scene.collection.objects.link(sun)
world = bpy.data.worlds.new("World")
world.use_nodes = True
background = next(n for n in world.node_tree.nodes if n.type == "BACKGROUND")
background.inputs[0].default_value = (0.62, 0.72, 0.9, 1)
background.inputs[1].default_value = 0.75
scene.world = world
scene.render.engine = "CYCLES"
scene.cycles.samples = 16
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x = 1600
scene.render.resolution_y = round(1600 * height / width)
scene.render.filepath = os.path.join(folder, "_sheet.png")
bpy.ops.render.render(write_still=True)
