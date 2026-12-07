import argparse
import math
import sys
from collections import defaultdict
from pathlib import Path

import bpy
from mathutils import Matrix, Vector, geometry
from mathutils.bvhtree import BVHTree


ROLES = (
    'pelvis', 'spine', 'neck', 'head',
    'upperArmL', 'forearmL', 'handL', 'upperArmR', 'forearmR', 'handR',
    'thighL', 'shinL', 'footL', 'thighR', 'shinR', 'footR',
)
ATLAS_CONTENT = 1008
ATLAS_WIDTH = 2048
ATLAS_HEIGHT = 1024
GARMENTS = {
    'Jacket': 0.66,
    'Trousers': 0.77,
    'Gloves': 0.69,
    'Boots': 0.57,
}


def arguments():
    parser = argparse.ArgumentParser()
    parser.add_argument('source')
    parser.add_argument('atlas')
    parser.add_argument('output')
    parser.add_argument('--body')
    parser.add_argument('--turn', type=float, default=0.0)
    return parser.parse_args(sys.argv[sys.argv.index('--') + 1:])


def import_model(path):
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=str(path))
    return [obj for obj in bpy.data.objects if obj not in before]


def mesh_bounds(vertices):
    return tuple(Vector(axis(values) for values in zip(*vertices)) for axis in (min, max))


def world_geometry(objects):
    coordinates = []
    triangles = []
    weights = []
    for obj in objects:
        mesh = obj.data
        mesh.calc_loop_triangles()
        base = len(coordinates)
        coordinates.extend(obj.matrix_world @ vertex.co for vertex in mesh.vertices)
        groups = {group.index: group.name for group in obj.vertex_groups}
        for vertex in mesh.vertices:
            influences = defaultdict(float)
            for assignment in vertex.groups:
                role = groups.get(assignment.group)
                if role in ROLES:
                    influence_role = 'neck' if role == 'head' else role
                    influences[influence_role] += assignment.weight
            weights.append(influences)
        triangles.extend(tuple(base + i for i in tri.vertices) for tri in mesh.loop_triangles)
    return coordinates, triangles, weights


def merge_source_meshes(objects, turn):
    meshes = [obj for obj in objects if obj.type == 'MESH' and obj.data.polygons]
    if not meshes:
        raise ValueError('Meshy output contains no renderable mesh')
    for obj in meshes:
        matrix = obj.matrix_world.copy()
        obj.parent = None
        obj.matrix_world = Matrix.Rotation(math.radians(turn), 4, 'Z') @ matrix
    bpy.ops.object.select_all(action='DESELECT')
    for obj in meshes:
        obj.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    merged = bpy.context.object
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    merged.data.calc_loop_triangles()
    original_triangles = len(merged.data.loop_triangles)
    if original_triangles > 14_000:
        decimate = merged.modifiers.new('Training uniform mobile mesh budget', 'DECIMATE')
        decimate.ratio = 13_950 / original_triangles
        decimate.use_collapse_triangulate = True
        bpy.ops.object.modifier_apply(modifier=decimate.name)
    merged.data.calc_loop_triangles()
    print('SOURCE TRIANGLES:', original_triangles, 'AFTER OPTIMIZATION:', len(merged.data.loop_triangles))
    return merged


def material(name, atlas):
    output = bpy.data.materials.new(name)
    output.use_nodes = True
    output.diffuse_color = (0.045, 0.04, 0.035, 1.0)
    nodes = output.node_tree.nodes
    base = nodes.get('Principled BSDF')
    base.inputs['Roughness'].default_value = GARMENTS[name]
    base.inputs['Metallic'].default_value = 0.0
    source = nodes.new('ShaderNodeTexImage')
    source.image = atlas
    source.interpolation = 'Linear'
    source.extension = 'EXTEND'
    output.node_tree.links.new(source.outputs['Color'], base.inputs['Base Color'])
    return output


def source_projection(point, low, dims, back):
    x = max(0.0, min(1.0, (point.x - low.x) / dims.x))
    z = max(0.0, min(1.0, (point.z - low.z) / dims.z))
    gutter = 8.5
    tile = 1024 if back else 0
    return ((tile + gutter + x * (ATLAS_CONTENT - 1)) / ATLAS_WIDTH,
            (gutter + z * (ATLAS_CONTENT - 1)) / ATLAS_HEIGHT)


def classify_face(face, positions, low, dims):
    center = sum((positions[i] for i in face), Vector((0, 0, 0))) / len(face)
    height = (center.z - low.z) / dims.z
    width = abs((center.x - low.x) / dims.x - 0.5)
    if height < 0.294:
        return 'Boots'
    if height < 0.68:
        return 'Trousers'
    if height > 0.79 and width > 0.379:
        return 'Gloves'
    return 'Jacket'


def depth_center(vertices, min_height, max_height, half_width):
    # Torso sample ignores feet and the fore/aft extent of shoulder fingers.
    region = [v.y for v in vertices if min_height < v.z < max_height and abs(v.x) < half_width]
    return (min(region) + max(region)) / 2 if region else 0


def segment_distance(point, a, b):
    ab = b - a
    progress = (point - a).dot(ab) / max(1e-10, ab.length_squared)
    nearest = a + min(1, max(0, progress)) * ab
    return (point - nearest).length


def nearest_bone_weights(point, armature):
    # Bound corner cases occur if all sampled reference weights are missing.
    candidates = []
    for name in ROLES:
        if name == 'head':
            continue
        bone = armature.data.bones[name]
        distance = segment_distance(point, armature.matrix_world @ bone.head_local,
                                    armature.matrix_world @ bone.tail_local)
        candidates.append((distance, name))
    candidates.sort()
    influences = {name: (distance + 0.015) ** -4 for distance, name in candidates[:4]}
    return influences


def weights_for(point, body, armature):
    coordinates, triangles, weights, tree = body
    nearest, normal, face_index, distance = tree.find_nearest(point)
    if face_index is None:
        return point, nearest_bone_weights(point, armature), 0., False
    triangle = triangles[face_index]
    a, b, c = (coordinates[i] for i in triangle)
    barycentric = geometry.barycentric_transform(nearest, a, b, c, Vector((1, 0, 0)),
                                                  Vector((0, 1, 0)), Vector((0, 0, 1)))
    result = defaultdict(float)
    for i, proportion in zip(triangle, barycentric):
        for name, weight in weights[i].items():
            result[name] += weight * max(0.0, proportion)
    if not result:
        result = nearest_bone_weights(point, armature)

    signed = (point - nearest).dot(normal)
    # Resolve close local penetration while preserving actual generated folds.
    adjust = signed < 0.006 and distance < 0.055
    if adjust:
        point = point + normal * min(0.026, 0.006 - signed)
    return point, result, float(distance), adjust


def fit_garment(coordinates, low, high, body, armature):
    dims = high - low
    center_x = (low.x + high.x) / 2
    if body:
        target_low, target_high = mesh_bounds(body[0])
        target_cx = (target_low.x + target_high.x) / 2
        neck = armature.matrix_world @ armature.data.bones['neck'].head_local
        target_top = min(neck.z + 0.020, target_high.z - 0.13)
        target_width = (target_high.x - target_low.x) * 1.015
        target_floor = target_low.z - 0.002
    else:
        target_low = Vector((0, 0, 0))
        target_cx = 0
        target_top = 1.57
        target_width = dims.x / dims.z * target_top
        target_floor = 0
    width_factor = target_width / dims.x
    height_factor = (target_top - target_floor) / dims.z
    depth_factor = (width_factor + height_factor) * 0.5
    scaled = [Vector(((point.x - center_x) * width_factor + target_cx,
                      point.y * depth_factor,
                      (point.z - low.z) * height_factor + target_floor)) for point in coordinates]
    cy = depth_center(scaled, 1.0, 1.3, 0.15)
    desired_depth = depth_center(body[0], 1.0, 1.3, 0.15) if body else 0
    for point in scaled:
        point.y += desired_depth - cy
    print('FITTING:', 'target height', target_top, 'target width', target_width,
          'target front convention -Y Blender, +Z glTF')
    return scaled


def create_piece(name, faces, positions, source_positions, low, dims, atlas, armature, vertex_weights):
    remap = dict.fromkeys(index for face, _ in faces for index in face)
    remap = {original: index for index, original in enumerate(remap)}
    data = bpy.data.meshes.new(name)
    data.from_pydata([positions[index] for index in remap], [],
                     [[remap[index] for index in face] for face, _ in faces])
    data.update()
    data.materials.append(material(name, atlas))
    layer = data.uv_layers.new(name='LeatherAtlas')
    for polygon, (face, back) in zip(data.polygons, faces):
        polygon.use_smooth = True
        for loop_index, source_index in zip(polygon.loop_indices, face):
            layer.data[loop_index].uv = source_projection(source_positions[source_index], low, dims, back)
    obj = bpy.data.objects.new(name, data)
    bpy.context.collection.objects.link(obj)
    if armature:
        groups = {role: obj.vertex_groups.new(name=role) for role in ROLES}
        for original, index in remap.items():
            weights = sorted(vertex_weights[original].items(), reverse=True, key=lambda item: item[1])[:4]
            total = sum(weight for _, weight in weights)
            for role, weight in weights:
                if weight > 0:
                    groups[role].add([index], weight / total, 'REPLACE')
        obj.parent = armature
        obj.matrix_parent_inverse = armature.matrix_world.inverted()
        modifier = obj.modifiers.new('Humanoid skin', 'ARMATURE')
        modifier.object = armature
        modifier.use_deform_preserve_volume = True
    return obj


def prepare(args):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    source_objects = import_model(args.source)
    merged = merge_source_meshes(source_objects, args.turn)
    positions = [vertex.co.copy() for vertex in merged.data.vertices]
    low, high = mesh_bounds(positions)
    dims = high - low
    if min(dims) < 1e-5:
        raise ValueError('Uniform source has invalid dimensions')
    atlas = bpy.data.images.load(args.atlas)
    atlas.name = 'Emberbound leather atlas'
    atlas.pack()
    face_groups = defaultdict(list)
    for polygon in merged.data.polygons:
        face = tuple(polygon.vertices)
        group = classify_face(face, positions, low, dims)
        back = polygon.normal.y > 0.15
        face_groups[group].append((face, back))
    print('COMPONENTS:', {name: len(faces) for name, faces in face_groups.items()})
    for name in GARMENTS:
        if len(face_groups[name]) < 20:
            raise ValueError(f'Source is missing {name} geometry')

    body_objects = import_model(args.body) if args.body else []
    armatures = [obj for obj in body_objects if obj.type == 'ARMATURE']
    armature = armatures[0] if len(armatures) == 1 else None
    body = None
    vertex_weights = []
    if args.body:
        if not armature or not all(armature.data.bones.get(role) for role in ROLES):
            raise ValueError('Prepared body does not have the canonical Emberbound skeleton')
        armature.animation_data_clear()
        armature.data.pose_position = 'REST'
        body_coordinates, body_triangles, weights = world_geometry([obj for obj in body_objects if obj.type == 'MESH'])
        if not body_triangles:
            raise ValueError('Prepared body has no renderable triangles')
        body = (body_coordinates, body_triangles, weights,
                BVHTree.FromPolygons(body_coordinates, body_triangles, all_triangles=True))
        armature.name = 'EmberboundHumanoid'

    scaled = fit_garment(positions, low, high, body, armature)
    if body:
        distances, adjusted = [], 0
        for index, point in enumerate(scaled):
            scaled[index], weights, distance, pushed = weights_for(point, body, armature)
            vertex_weights.append(weights)
            distances.append(distance)
            adjusted += pushed
        distances.sort()
        print('FIT DISTANCES:', 'median', distances[len(distances) // 2],
              '95th pct', distances[int(len(distances) * 0.95)], 'max', distances[-1],
              'vertices corrected', adjusted)

    pieces = [create_piece(name, face_groups[name], scaled, positions, low, dims, atlas, armature, vertex_weights)
              for name in GARMENTS]
    bpy.data.objects.remove(merged, do_unlink=True)
    for obj in bpy.context.scene.objects:
        obj.select_set(obj in pieces or obj == armature)
    bpy.context.view_layer.objects.active = pieces[0]
    output = Path(args.output)
    output.parent.mkdir(parents=True, exist_ok=True)
    bpy.ops.export_scene.gltf(filepath=str(output), export_format='GLB', use_selection=True,
                             export_animations=False, export_image_format='AUTO',
                             export_all_influences=False)


if __name__ == '__main__':
    prepare(arguments())
