"""Bake grounded HD-2D cadet sprites from Emberbound's original animated GLBs.

Run with Blender 4.3 or later from the repository root:
    blender -b -t 4 --python-exit-code 1 --python codea/tools/bake_cadets.py -- \
        public/assets/models codea/Emberbound.codea/OfficialCadets
"""

import argparse
import math
import sys
from pathlib import Path

import bpy
from bpy_extras.object_utils import world_to_camera_view
from mathutils import Vector


def point_at(obj, point):
    obj.rotation_euler = (Vector(point) - obj.location).to_track_quat("-Z", "Y").to_euler()


def add_light(scene, name, position, power, color, size):
    data = bpy.data.lights.new(name, "AREA")
    data.energy = power
    data.color = color
    data.shape = "DISK"
    data.size = size
    light = bpy.data.objects.new(name, data)
    scene.collection.objects.link(light)
    light.location = position
    point_at(light, (0, 0, 1))


def render(model_path, output_path):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(model_path))
    scene = bpy.context.scene
    rig = next(obj for obj in scene.objects if obj.type == "ARMATURE")
    idle = next(action for action in bpy.data.actions if action.name in ("Idle", f"Idle_{rig.name}"))
    rig.animation_data_clear()
    rig.animation_data_create().action = idle
    scene.frame_set(round(idle.frame_range[0]))
    for obj in scene.objects:
        if obj.type == "MESH" and obj.parent != rig:
            obj.hide_render = True

    camera_data = bpy.data.cameras.new("Cadet sprite")
    camera_data.type = "ORTHO"
    camera_data.ortho_scale = 2.2
    camera = bpy.data.objects.new("Cadet sprite", camera_data)
    scene.collection.objects.link(camera)
    scene.camera = camera
    scene.render.resolution_x = 384
    scene.render.resolution_y = 384
    scene.render.resolution_percentage = 100
    elevation = math.radians(30)
    azimuth = math.radians(-55)
    distance = 6
    camera_target = Vector((0, 0, 0.37 * camera_data.ortho_scale / math.cos(elevation)))
    camera.location = camera_target + distance * Vector((
        math.cos(elevation) * math.cos(azimuth),
        math.cos(elevation) * math.sin(azimuth),
        math.sin(elevation),
    ))
    point_at(camera, camera_target)
    bpy.context.view_layer.update()
    origin = world_to_camera_view(scene, camera, Vector((0, 0, 0)))
    assert abs(origin.x - 0.5) < 0.001 and abs(origin.y - 0.13) < 0.001

    add_light(scene, "Warm key", (2.6, -3.0, 4.5), 455, (1.0, 0.89, 0.77), 3.0)
    add_light(scene, "Soft fill", (-3.0, -2.0, 2.0), 170, (0.78, 0.86, 1.0), 3.0)
    add_light(scene, "Cool rim", (0.8, 2.8, 3.7), 370, (0.78, 0.88, 1.0), 2.3)
    scene.world = bpy.data.worlds.new("Soft ambient")
    scene.world.use_nodes = True
    scene.world.node_tree.nodes.get("Background").inputs["Strength"].default_value = 0.32
    scene.render.engine = "CYCLES"
    scene.cycles.samples = 96
    scene.cycles.use_denoising = False
    scene.render.film_transparent = True
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.filepath = str(output_path)
    bpy.ops.render.render(write_still=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("model_directory", type=Path)
    parser.add_argument("output_directory", type=Path)
    args = parser.parse_args(sys.argv[sys.argv.index("--") + 1:])
    output = args.output_directory.resolve()
    output.mkdir(parents=True, exist_ok=True)
    for body, filename in (("male", "CadetMale.png"), ("female", "CadetFemale.png")):
        candidates = sorted(args.model_directory.resolve().glob(f"cadet-{body}-*.glb"))
        if len(candidates) != 1:
            parser.error(f"expected one cadet-{body}-*.glb, found {len(candidates)}")
        render(candidates[0], output / filename)


if __name__ == "__main__":
    main()
