"""Builds the pets in Blender: a picture of them all, and the meshes for Studio.

blender -b --python tools/pets/build.py -- <output folder> [pet names]
"""

import base64
import os
import struct
import sys

import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from pets import PETS  # noqa: E402

args = sys.argv[sys.argv.index("--") + 1 :]
folder, only = args[0], args[1:]
os.makedirs(folder, exist_ok=True)


def to_linear(c):
    return tuple(x / 12.92 if x <= 0.04045 else ((x + 0.055) / 1.055) ** 2.4 for x in c)


def material(name, strength):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    mat.use_backface_culling = True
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


for thing in list(bpy.data.objects):
    bpy.data.objects.remove(thing)
plain, bright = material("Pet", 0.12), material("Glow", 1.0)

made = [make() for make in PETS]
made = [pet for pet in made if not only or pet.name in only]
columns = min(5, len(made))
lines = []
for index, pet in enumerate(made):
    spot = Vector((index % columns * 5.4, 0, -(index // columns) * 5.6))
    total = 0
    for piece in pet.pieces:
        if not piece.tris:
            continue
        total += len(piece.tris)
        # Studio meshes sit around their middle.
        low = Vector([min(v[i] for v in piece.verts) for i in range(3)])
        high = Vector([max(v[i] for v in piece.verts) for i in range(3)])
        middle = (low + high) / 2
        for is_ink in (False, True):
            tris = [t for i, t in enumerate(piece.tris) if (i in piece.ink) == is_ink]
            if piece.name == "Lids" or not tris:
                continue
            mesh = bpy.data.meshes.new(f"{pet.name}{piece.name}")
            mesh.from_pydata([v + spot for v in piece.verts], [], tris)
            layer = mesh.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
            for i, c in enumerate(piece.colors):
                layer.data[i].color = (*to_linear(c), 1)
            mesh.normals_split_custom_set_from_vertices(piece.normals)
            thing = bpy.data.objects.new(mesh.name, mesh)
            thing.data.materials.append(bright if piece.name == "Glow" else plain)
            # Ink would shade the pet it surrounds.
            thing.visible_shadow = thing.visible_diffuse = not is_ink
            bpy.context.collection.objects.link(thing)
        # Roblox: Y is up and -Z is the front, so X runs the other way.
        data = bytearray(struct.pack("<II", len(piece.verts), len(piece.tris)))
        for v, n, c in zip(piece.verts, piece.normals, piece.colors):
            p = v - middle
            data += struct.pack("<fff", -p.x, p.z, p.y)
            data += struct.pack("<bbb", *(round(max(-1, min(1, a)) * 127) for a in (-n.x, n.z, n.y)))
            data += struct.pack("<BBB", *(round(max(0, min(1, a)) * 255) for a in c))
        for tri in piece.tris:
            data += struct.pack("<HHH", *tri)
        name = f"{pet.name}_{piece.name}"
        with open(os.path.join(folder, name + ".txt"), "w") as file:
            file.write(base64.b64encode(bytes(data)).decode())
        pivot = Vector(piece.pivot) if piece.pivot else middle
        lines.append(
            ",".join(
                [pet.name, piece.name]
                + [f"{a:.4f}" for a in (-middle.x, middle.z, middle.y, -pivot.x, pivot.z, pivot.y)]
                + [str(pet.hover), str(pet.bounce), str(int(pet.rigid))]
            )
        )
    print("PET", pet.name, total, "body", len(pet.body.tris))
with open(os.path.join(folder, "_index.txt"), "w") as file:
    file.write("\n".join(lines))

scene = bpy.context.scene
rows = (len(made) + columns - 1) // columns
width, height = columns * 5.4, rows * 5.6
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
scene.collection.objects.link(camera)
scene.camera = camera
camera.data.type = "ORTHO"
camera.data.ortho_scale = max(width, height)
aim = Vector(((columns - 1) * 5.4 / 2, 0, 2.1 - (rows - 1) * 5.6 / 2))
camera.location = aim + Vector((-14, -40, 9))
camera.rotation_euler = (aim - camera.location).to_track_quat("-Z", "Y").to_euler()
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
scene.cycles.samples = 24
scene.cycles.use_denoising = True
scene.view_settings.view_transform = "Standard"
scene.render.resolution_x = round(1500 * width / max(width, height))
scene.render.resolution_y = round(1500 * height / max(width, height))
scene.render.filepath = os.path.join(folder, "_sheet.png")
bpy.ops.render.render(write_still=True)
