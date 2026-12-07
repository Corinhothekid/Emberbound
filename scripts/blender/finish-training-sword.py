import bpy
import math
import random
import sys
from mathutils import Vector
import numpy as np

source, destination = sys.argv[sys.argv.index("--") + 1:]
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=source)
meshes = [obj for obj in bpy.context.scene.objects if obj.type == 'MESH' and obj.data.polygons]
if not meshes:
    raise RuntimeError("The downloaded GLB contains no drawable mesh")
bpy.ops.object.select_all(action='DESELECT')
for obj in meshes:
    matrix = obj.matrix_world.copy()
    obj.parent = None
    obj.data.transform(matrix)
    obj.matrix_world.identity()
    obj.select_set(True)
bpy.context.view_layer.objects.active = meshes[0]
if len(meshes) > 1:
    bpy.ops.object.join()
sword = bpy.context.object
sword.name = "TrainingSword"
coordinates = np.array([list(vertex.co) for vertex in sword.data.vertices])
center = coordinates.mean(axis=0)
_, _, axes = np.linalg.svd(coordinates - center, full_matrices=False)
aligned = (coordinates - center) @ axes.T
lo, hi = np.min(aligned[:, 0]), np.max(aligned[:, 0])
t = (aligned[:, 0] - lo) / (hi - lo)
width_start = np.ptp(aligned[(t > 0.15) & (t < 0.33), 1])
width_end = np.ptp(aligned[(t > 0.67) & (t < 0.85), 1])
direction = -1 if width_start < width_end else 1
if direction < 0:
    t = 1.0 - t
scale = 0.92 / (hi - lo)
for vertex, (longitudinal, transverse, depth), position in zip(sword.data.vertices, aligned, t):
    vertex.co = Vector((transverse * scale, depth * scale, position * 0.92))
if np.linalg.det(axes) * direction < 0:
    sword.data.flip_normals()
sword.data.update()

def finish(name, color, roughness, metallic, seed):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    shader = nodes.get("Principled BSDF")
    shader.inputs["Roughness"].default_value = roughness
    shader.inputs["Metallic"].default_value = metallic
    size = 128
    generator = random.Random(seed)
    pixels = []
    for y in range(size):
        for x in range(size):
            grain = generator.uniform(-0.035, 0.035)
            grain += math.sin(y * 0.23 + math.sin(x * 0.18)) * 0.015
            pixels.extend([max(0.0, min(1.0, channel + grain)) for channel in color])
            pixels.append(1.0)
    image = bpy.data.images.new(name, width=size, height=size, alpha=False)
    image.pixels.foreach_set(pixels)
    image.pack()
    image_node = nodes.new("ShaderNodeTexImage")
    image_node.image = image
    material.node_tree.links.new(image_node.outputs["Color"], shader.inputs["Base Color"])
    return material

sword.data.materials.clear()
sword.data.materials.append(finish("Worn practice steel", (0.39, 0.43, 0.46), 0.43, 0.74, 21))
sword.data.materials.append(finish("Dark riding leather", (0.08, 0.046, 0.028), 0.78, 0.0, 43))
for polygon in sword.data.polygons:
    position = sum(sword.data.vertices[i].co.z for i in polygon.vertices) / (len(polygon.vertices) * 0.92)
    polygon.material_index = int(0.055 < position < 0.17)
    polygon.use_smooth = True
sword.data.calc_loop_triangles()
if len(sword.data.loop_triangles) > 3300:
    modifier = sword.modifiers.new("Mobile mesh", "DECIMATE")
    modifier.ratio = 3300 / len(sword.data.loop_triangles)
    bpy.ops.object.modifier_apply(modifier=modifier.name)
if not sword.data.uv_layers:
    bpy.ops.object.mode_set(mode='EDIT')
    bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(island_margin=0.025)
    bpy.ops.object.mode_set(mode='OBJECT')
bpy.ops.export_scene.gltf(filepath=destination, export_format="GLB", use_selection=True, export_image_format="AUTO")
