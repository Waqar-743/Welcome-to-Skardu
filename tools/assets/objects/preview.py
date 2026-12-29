"""Run after models.py with the same Blender Python."""

import bpy
from mathutils import Vector
from pathlib import Path

bpy.ops.wm.read_factory_settings(use_empty=True)
scene = bpy.context.scene
scene.render.engine = "CYCLES"
scene.cycles.samples = 3
scene.cycles.use_denoising = False
scene.render.resolution_x = 512
scene.render.resolution_y = 320
scene.render.resolution_percentage = 100
scene.render.threads_mode = "FIXED"
scene.render.threads = 2
scene.world = bpy.data.worlds.new("Day")
scene.world.color = (0.63, 0.72, 0.9)


def model(name, pos, folder="game/actors/vehicles"):
    bpy.ops.import_scene.gltf(
        filepath=str(Path(folder, name + ".glb").resolve())
    )
    for ob in bpy.context.selected_objects:
        if not ob.parent:
            ob.location = pos


model("commuter", (-1, 0, 0))
for z in [-0.68, 0.68]:
    model("bike_tire", (-1, z, 0.32))
model("mountain", (1.45, 0, 0))
for s in [-1, 1]:
    for t in [-1, 1]:
        model("jeep_tire", (1.45 + s * 0.814, t * 1.212, 0.39))
for name,x in [("sedan",-4.2),("van",-7.2),("suv",-10.2)]:
    model(name,(x,0,0),"game/props/street")
model("lorry",(5.5,0,0),"game/props/traffic")
for x in [-.995,.995]:
    for y in [-2.56,1.527,2.701]:
        model("heavy_tire",(5.5+x,-y,.524),"game/props/traffic")
bpy.ops.mesh.primitive_plane_add(size=200)
bpy.ops.object.light_add(type="SUN", rotation=(0.5, -0.76, 0))
bpy.context.object.data.energy = 3
bpy.ops.object.camera_add()
scene.camera = cam = bpy.context.object
for i, p in enumerate([(-8, 13, 4), (-9, -9, 2.5), (12, 11, 3), (3, 8, 1.6)]):
    cam.location = p
    cam.rotation_euler = (
        (Vector((5.5 if i == 3 else 0, 2 if i == 3 else 0, 1.8 if i == 3 else 1.)) - cam.location)
        .to_track_quat("-Z", "Y")
        .to_euler()
    )
    scene.render.filepath = str(Path("build", f"cycles{i}.png").resolve())
    bpy.ops.render.render(write_still=True)
