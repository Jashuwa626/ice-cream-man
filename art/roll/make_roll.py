"""Builds a simple R15 figure in Blender, animates a dodge roll, renders a
contact strip, and writes the motion as a Luau module.

blender --background --factory-startup --python make_roll.py -- <out dir> <luau file>
"""
import math
import sys
import bpy
from mathutils import Matrix, Quaternion, Vector

OUT, LUAU = sys.argv[sys.argv.index("--") + 1:][:2]
FPS, LAST = 30, 20
# Roblox axes: X right, Y up, -Z forward. Blender here: X right, Z up, Y forward.
TO_BLENDER = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0)))

# joint: (parent, joint position, part center, part size), Roblox axes, feet at 0
JOINTS = {
    "Root": (None, (0, 2.0, 0), (0, 2.2, 0), (1.9, 0.5, 1.0)),
    "Waist": ("Root", (0, 2.4, 0), (0, 3.2, 0), (1.9, 1.6, 1.0)),
    "Neck": ("Waist", (0, 4.0, 0), (0, 4.6, 0), (1.2, 1.2, 1.2)),
}
for side, x in (("Left", -1), ("Right", 1)):
    JOINTS[side + "Hip"] = ("Root", (x * 0.5, 2.0, 0), (x * 0.5, 1.5, 0), (0.9, 1.1, 0.95))
    JOINTS[side + "Knee"] = (side + "Hip", (x * 0.5, 1.1, 0), (x * 0.5, 0.65, 0), (0.85, 1.0, 0.9))
    JOINTS[side + "Ankle"] = (side + "Knee", (x * 0.5, 0.25, 0), (x * 0.5, 0.12, -0.1), (0.9, 0.25, 1.2))
    JOINTS[side + "Shoulder"] = ("Waist", (x * 1.0, 3.75, 0), (x * 1.4, 3.3, 0), (0.8, 1.1, 0.8))
    JOINTS[side + "Elbow"] = (side + "Shoulder", (x * 1.4, 2.85, 0), (x * 1.4, 2.4, 0), (0.75, 1.0, 0.75))

# frame: root pitch, then a bend for each joint in degrees, then root drop
KEYS = {
    0: dict(),
    3: dict(Pitch=-34, Waist=-24, Neck=-14, Hip=52, Knee=-78, Ankle=20, Shoulder=118, Elbow=22, Drop=0.75),
    6: dict(Pitch=-104, Waist=-46, Neck=-42, Hip=98, Knee=-118, Ankle=-12, Shoulder=92, Elbow=74, Drop=1.35),
    10: dict(Pitch=-204, Waist=-52, Neck=-46, Hip=112, Knee=-132, Ankle=-16, Shoulder=62, Elbow=98, Drop=1.5),
    14: dict(Pitch=-302, Waist=-40, Neck=-24, Hip=104, Knee=-116, Ankle=8, Shoulder=48, Elbow=62, Drop=1.25),
    17: dict(Pitch=-346, Waist=-18, Neck=4, Hip=58, Knee=-74, Ankle=18, Shoulder=24, Elbow=34, Drop=0.6),
    20: dict(Pitch=-360),
}
# One leg leads, so the figure never looks like a folding chair.
LEAD = {"LeftHip": 10, "RightHip": -8, "LeftKnee": -8, "RightKnee": 8, "LeftShoulder": 8, "RightShoulder": -10}
BALL = Vector((0, 0.75, -0.55))  # middle of the tucked body, from the hips


def blender(vector):
    return TO_BLENDER @ Vector(vector)


def turn_x(degrees):
    return TO_BLENDER @ Matrix.Rotation(math.radians(degrees), 3, "X") @ TO_BLENDER.transposed()


scene = bpy.context.scene
bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.fps, scene.frame_start, scene.frame_end = FPS, 0, LAST
data = bpy.data.armatures.new("R15")
rig = bpy.data.objects.new("R15", data)
scene.collection.objects.link(rig)
bpy.context.view_layer.objects.active = rig
bpy.ops.object.mode_set(mode="EDIT")
for name, (parent, joint, center, _) in JOINTS.items():
    bone = data.edit_bones.new(name)
    bone.head, bone.tail = blender(joint), blender(center)
    if parent:
        bone.parent = data.edit_bones[parent]
bpy.ops.object.mode_set(mode="POSE")

for frame, key in KEYS.items():
    for name in JOINTS:
        pose = rig.pose.bones[name]
        pose.rotation_mode = "QUATERNION"
        rest = pose.bone.matrix_local.to_3x3()
        kind = name.replace("Left", "").replace("Right", "")
        if name == "Root":
            # Keyed as an angle further down; a quaternion can't hold a full turn.
            continue
        bend = key.get(kind, 0)
        if bend:
            bend += LEAD.get(name, 0)
        delta = turn_x(bend)
        if name.endswith("Shoulder") and bend:
            tuck = Matrix.Rotation(math.radians(-16 if name[0] == "L" else 16), 3, "Z")
            delta = (TO_BLENDER @ tuck @ TO_BLENDER.transposed()) @ delta
        pose.rotation_quaternion = (rest.inverted() @ delta @ rest).to_quaternion()
        pose.keyframe_insert("rotation_quaternion", frame=frame)
    rig["Pitch"], rig["Drop"] = float(key.get("Pitch", 0)), float(key.get("Drop", 0))
    rig["Tuck"] = min(key.get("Drop", 0) / 1.25, 1.0)
    for prop in ("Pitch", "Drop", "Tuck"):
        rig.keyframe_insert(f'["{prop}"]', frame=frame)

shade = {}
for name, color in (("skin", (0.95, 0.72, 0.5, 1)), ("shirt", (0.2, 0.55, 0.85, 1)), ("pants", (0.25, 0.25, 0.4, 1))):
    shade[name] = bpy.data.materials.new(name)
    shade[name].diffuse_color = color
parts = {}
for name, (_, joint, center, size) in JOINTS.items():
    bpy.ops.object.mode_set(mode="OBJECT") if bpy.context.object and bpy.context.object.mode != "OBJECT" else None
    bpy.ops.mesh.primitive_cube_add(size=1, location=blender(center))
    cube = bpy.context.object
    cube.scale = (size[0], size[2], size[1])
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    bevel = cube.modifiers.new("Bevel", "BEVEL")
    bevel.width, bevel.segments = 0.12, 3
    kind = name.replace("Left", "").replace("Right", "")
    cube.data.materials.append(shade["shirt" if kind in ("Waist", "Shoulder") else "pants" if kind in ("Root", "Hip", "Knee") else "skin"])
    parts[name] = (cube, cube.matrix_world.copy())


def pose_root(frame):
    """Rolls the hips around the middle of the tucked body."""
    scene.frame_set(frame)
    pitch = Matrix.Rotation(math.radians(rig["Pitch"]), 3, "X")
    ball = BALL * rig["Tuck"]
    offset = ball - pitch @ ball - Vector((0, rig["Drop"], 0))
    return pitch, offset




def lowest_point(frame):
    pitch, offset = pose_root(frame)
    bpy.context.view_layer.update()
    hips = blender(JOINTS["Root"][1])
    turn = (TO_BLENDER @ pitch @ TO_BLENDER.transposed()).to_4x4()
    root = Matrix.Translation(hips + blender(offset)) @ turn @ Matrix.Translation(-hips)
    low = 99
    for name, (cube, rest_world) in parts.items():
        pose = rig.pose.bones[name]
        world = root @ pose.matrix @ pose.bone.matrix_local.inverted() @ rest_world
        low = min(low, min((world @ v.co).z for v in cube.data.vertices))
    return low


# The body rests on whatever part is lowest, so it neither sinks nor floats.
lift = [-lowest_point(frame) for frame in range(LAST + 1)]
samples = []
sheet_frames = [0, 2, 4, 6, 8, 10, 12, 14, 16, 18, 20]
ghosts = []
lowest = {}
for frame in range(LAST + 1):
    pitch, offset = pose_root(frame)
    offset.y += lift[frame]
    bpy.context.view_layer.update()
    row = {"Root": (pitch.to_quaternion(), offset)}
    root_turn = Matrix.Translation(blender(JOINTS["Root"][1]) + blender(offset)) @ (
        TO_BLENDER @ pitch @ TO_BLENDER.transposed()).to_4x4() @ Matrix.Translation(-blender(JOINTS["Root"][1]))
    low = 99
    for name, (cube, rest_world) in parts.items():
        pose = rig.pose.bones[name]
        delta = pose.matrix @ pose.bone.matrix_local.inverted()
        world = root_turn @ delta @ rest_world
        low = min(low, min((world @ v.co).z for v in cube.data.vertices))
        if frame in sheet_frames:
            ghost = cube.copy()
            ghost.matrix_world = Matrix.Translation((0, sheet_frames.index(frame) * 4.6, 0)) @ world
            scene.collection.objects.link(ghost)
            ghosts.append(ghost)
        if name != "Root":
            parent = rig.pose.bones[JOINTS[name][0]]
            parent_delta = parent.matrix @ parent.bone.matrix_local.inverted()
            local = (parent_delta.inverted() @ delta).to_3x3()
            row[name] = ((TO_BLENDER.transposed() @ local @ TO_BLENDER).to_quaternion(), None)
    lowest[frame] = round(low, 2)
    samples.append(row)
print("LOWEST", lowest)
for cube, _ in parts.values():
    cube.hide_render = True

lines = ["--!strict", "", "-- Written by art/roll/make_roll.py from the Blender animation. Change the",
         "-- animation there, not here. Rotations are X, Y, Z, W quaternions.", "", "local Module = {}", "",
         f"Module.Seconds = {LAST / FPS:.4f}", "", "-- Studs the hips move, for each frame.", "Module.HipOffsets = {"]
for row in samples:
    o = row["Root"][1]
    lines.append(f"\tVector3.new({o.x:.3f}, {o.y:.3f}, {o.z:.3f}),")
lines += ["}", "", "Module.Turns = {"]
for name in JOINTS:
    lines.append(f"\t{name} = {{")
    for row in samples:
        q = row[name][0]
        lines.append(f"\t\t{{ {q.x:.4f}, {q.y:.4f}, {q.z:.4f}, {q.w:.4f} }},")
    lines.append("\t},")
lines += ["} :: { [string]: { { number } } }", "", "return Module", ""]
open(LUAU, "w", newline="\n").write("\n".join(lines))

ground = bpy.data.objects.new("Ground", bpy.data.meshes.new("Ground"))
ground.data.from_pydata([(-5, -4, 0), (5, -4, 0), (5, 52, 0), (-5, 52, 0)], [], [(0, 1, 2, 3)])
scene.collection.objects.link(ground)
camera = bpy.data.objects.new("Camera", bpy.data.cameras.new("Camera"))
scene.collection.objects.link(camera)
camera.data.type, camera.data.ortho_scale = "ORTHO", 54
camera.location = (60, 23, 12)
camera.rotation_euler = (Vector((0, 23, 2)) - camera.location).to_track_quat("-Z", "Y").to_euler()
scene.camera = camera
scene.render.engine = "BLENDER_WORKBENCH"
scene.display.shading.color_type = "MATERIAL"
scene.display.shading.show_shadows = True
scene.render.resolution_x, scene.render.resolution_y = 1700, 330
scene.render.filepath = OUT + "/roll.png"
bpy.ops.wm.save_as_mainfile(filepath=OUT + "/roll.blend")
bpy.ops.render.render(write_still=True)
