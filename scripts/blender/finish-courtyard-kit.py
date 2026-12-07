"""Inspect and prepare the provider-generated modules without replacing their geometry."""
import json
from dataclasses import dataclass
from pathlib import Path
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Vector


@dataclass
class Component:
    vertex_indices: list[int]
    face_indices: list[int]
    coordinates: np.ndarray

    def report(self):
        return {
            "vertices": len(self.vertex_indices),
            "faces": len(self.face_indices),
            "min": self.coordinates.min(axis=0).round(5).tolist(),
            "max": self.coordinates.max(axis=0).round(5).tolist(),
            "dimensions": np.ptp(self.coordinates, axis=0).round(5).tolist(),
        }


def read_geometry(filepath):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=str(filepath))
    mesh = bmesh.new()
    meshes = [obj for obj in bpy.context.scene.objects if obj.type == "MESH"]
    if not meshes:
        raise RuntimeError("The GLB contains no mesh.")
    for obj in meshes:
        verts = [mesh.verts.new(obj.matrix_world @ vert.co) for vert in obj.data.vertices]
        for poly in obj.data.polygons:
            seq = tuple(verts[index] for index in poly.vertices)
            if len(set(seq)) < 3:
                continue
            try:
                mesh.faces.new(seq)
            except ValueError:
                # Some providers duplicate geometry where the same surface meets a seam.
                continue
    extent = max(vert.co.length for vert in mesh.verts)
    bmesh.ops.remove_doubles(mesh, verts=list(mesh.verts), dist=extent * 2e-6)
    bmesh.ops.delete(mesh, geom=[vert for vert in mesh.verts if not vert.link_faces], context="VERTS")
    bmesh.ops.recalc_face_normals(mesh, faces=list(mesh.faces))
    mesh.verts.index_update()
    mesh.faces.index_update()
    mesh.verts.ensure_lookup_table()
    mesh.faces.ensure_lookup_table()
    vertices = np.asarray([tuple(vert.co) for vert in mesh.verts])
    faces = [tuple(vert.index for vert in face.verts) for face in mesh.faces]
    components = connected_components(mesh, vertices)
    mesh.free()
    return vertices, faces, components


def connected_components(mesh, vertices):
    groups = []
    seen = set()
    for start in mesh.verts:
        if start in seen:
            continue
        adjacent_faces = set()
        visited = [start]
        seen.add(start)
        index = 0
        while index < len(visited):
            vertex = visited[index]
            index += 1
            adjacent_faces.update(face.index for face in vertex.link_faces)
            for edge in vertex.link_edges:
                neighbor = edge.other_vert(vertex)
                if neighbor not in seen:
                    seen.add(neighbor)
                    visited.append(neighbor)
        ids = sorted(vert.index for vert in visited)
        groups.append(Component(ids, sorted(adjacent_faces), vertices[ids]))
    return sorted(groups, key=lambda component: -len(component.face_indices))


def seamless_noise(size, grid, rng):
    # A periodic smoothed lattice gives repeatable variation without a visible tile edge.
    lattice = rng.random((grid, grid))
    coordinates = np.arange(size) * grid / size
    whole = np.floor(coordinates).astype(int)
    weight = coordinates - whole
    weight = weight * weight * (3 - 2 * weight)
    interp_x = lattice[:, whole] * (1 - weight) + lattice[:, (whole + 1) % grid] * weight
    return interp_x[whole, :] * (1 - weight[:, None]) + interp_x[(whole + 1) % grid, :] * weight[:, None]


def masonry_texture(path, paving=False):
    size = 512
    rng = np.random.default_rng(357 if paving else 415)
    axis = np.arange(size, dtype=float) / size
    x, y = np.meshgrid(axis, axis)
    wide = seamless_noise(size, 7, rng) - 0.5
    medium = seamless_noise(size, 44, rng) - 0.5
    fine = seamless_noise(size, 117, rng) - 0.5
    if paving:
        # A toroidal nearest-cell texture supplies unique rounded pavers at repeat edges.
        grid = 6
        nearest = np.full((size, size), 10.0)
        second = np.full((size, size), 10.0)
        variation = np.zeros((size, size))
        for row in range(grid):
            for column in range(grid):
                cx = (column + 0.5 + rng.uniform(-0.27, 0.27)) / grid
                cy = (row + 0.5 + rng.uniform(-0.23, 0.23)) / grid
                xf = np.minimum(np.abs(x - cx), 1 - np.abs(x - cx))
                yf = np.minimum(np.abs(y - cy), 1 - np.abs(y - cy))
                distance = ((xf * 0.85) ** 2 + (yf * 1.15) ** 2)**0.5
                replace = distance < nearest
                second = np.where(replace, nearest, np.minimum(second, distance))
                nearest = np.minimum(nearest, distance)
                variation = np.where(replace, rng.uniform(-0.065, 0.065), variation)
        seam = np.clip((second - nearest + medium * 0.009 - 0.006) / 0.014, 0, 1)
    else:
        row_density, column_density = 8, 4
        xx = (x + wide * 0.012 + medium * 0.004) * column_density
        yy = (y + wide * 0.010 + medium * 0.004) * row_density
        rows = np.floor(yy).astype(int)
        xx = xx + (rows % 2) * 0.5
        columns = np.floor(xx).astype(int)
        bx, by = xx % 1, yy % 1
        dx, dy = np.minimum(bx, 1 - bx), np.minimum(by, 1 - by)
        distance = np.minimum(dx, dy * 0.52)
        seam = np.clip((distance - 0.017) / 0.060, 0, 1)
        variation = rng.uniform(-0.065, 0.065, (row_density, column_density))[rows % row_density, columns % column_density]
    tint = (0.49, 0.475, 0.46) if paving else (0.445, 0.45, 0.451)
    grain = wide * 0.115 + medium * 0.095 + fine * 0.081
    brick = variation + grain
    edging = np.minimum(seam, 1 - seam) * 0.047
    color = np.stack([0.24 + (channel + brick - 0.24) * seam + edging for channel in tint], axis=-1)
    np.clip(color, 0, 1, out=color)
    pixels = np.empty((size, size, 4), dtype=np.float32)
    pixels[..., :3] = color
    pixels[..., 3] = 1
    image = bpy.data.images.new(path.stem, size, size, alpha=False)
    image.pixels.foreach_set(pixels.ravel())
    image.filepath_raw = str(path)
    image.file_format = "PNG"
    image.save()
    return image


def make_material(name, image):
    material = bpy.data.materials.new(name)
    material.use_nodes = True
    nodes = material.node_tree.nodes
    surface = nodes.get("Principled BSDF")
    surface.inputs["Roughness"].default_value = 0.88
    color = nodes.new("ShaderNodeTexImage")
    color.image = image
    color.extension = "REPEAT"
    material.node_tree.links.new(color.outputs["Color"], surface.inputs["Base Color"])
    return material


def yaw_rotation(radians):
    cosine, sine = np.cos(radians), np.sin(radians)
    return np.asarray(((cosine, -sine, 0), (sine, cosine, 0), (0, 0, 1)))


def make_module(vertices, faces, components, entry, materials):
    selected = [components[index] for index in entry["parts"]]
    used_vertices = sorted({idx for group in selected for idx in group.vertex_indices})
    local_index = {idx: local for local, idx in enumerate(used_vertices)}
    trivertices = vertices[used_vertices].copy()
    tris = [tuple(local_index[index] for index in faces[face]) for group in selected for face in group.face_indices]
    if "orientation" in entry:
        trivertices = trivertices @ np.asarray(entry["orientation"]).T
    trivertices = trivertices @ yaw_rotation(np.deg2rad(entry.get("yaw", 0))).T
    width = np.ptp(trivertices[:, 0])
    if width <= 0:
        raise RuntimeError(f"{entry['name']} is degenerate.")
    trivertices *= entry["width"] / width
    lo, hi = trivertices.min(axis=0), trivertices.max(axis=0)
    cx, cy = (lo[:2] + hi[:2]) * 0.5
    # Use the ground pivot centered under the object, consistently across modules.
    trivertices -= (cx, cy, lo[2])
    data = bpy.data.meshes.new(entry["name"])
    data.from_pydata(trivertices.tolist(), [], tris)
    data.update()
    asset = bpy.data.objects.new(entry["name"], data)
    bpy.context.collection.objects.link(asset)
    asset.location = entry.get("showcase", [0, 0, 0])
    data.materials.append(materials[entry["name"] == "Cobblestone"])
    uv = data.uv_layers.new(name="Masonry UV")
    for poly in data.polygons:
        normal = np.abs(tuple(poly.normal))
        axis = int(np.argmax(normal))
        for loop_index in poly.loop_indices:
            position = data.vertices[data.loops[loop_index].vertex_index].co
            # Walls use a shared world-aligned course height. Floors use a top projection.
            u, v = ((position.y, position.z), (position.x, position.z), (position.x, position.y))[axis]
            uv.data[loop_index].uv = (u / 2, v / 2)
    return asset


def make_contact(vertices, faces, components, path):
    # Export analysis geometry without any authored replacement meshes.
    data = {
        "components": [component.report() for component in components],
        "vertices": vertices.round(6).tolist(),
        "faces": faces,
        "faceGroups": [component.face_indices for component in components],
    }
    path.write_text(json.dumps(data, separators=(",", ":")))
    for index, component in enumerate(components[:36]):
        print(index, component.report(), flush=True)


def main():
    command, source, output, *options = sys.argv[sys.argv.index("--") + 1:]
    source, output = Path(source).resolve(), Path(output).resolve()
    vertices, faces, components = read_geometry(source)
    if command == "inspect":
        make_contact(vertices, faces, components, output)
        return
    if command != "prepare":
        raise ValueError(f"Unrecognized action {command}.")
    settings = json.loads(Path(options[0]).read_text())
    bpy.ops.wm.read_factory_settings(use_empty=True)
    walls = make_material("Weathered basalt masonry", masonry_texture(output.parent / "courtyard-masonry.png"))
    floors = make_material("Courtyard setts", masonry_texture(output.parent / "courtyard-paving.png", paving=True))
    for entry in settings["modules"]:
        make_module(vertices, faces, components, entry, (walls, floors))
    bpy.ops.export_scene.gltf(filepath=str(output), export_format="GLB", export_image_format="AUTO")


if __name__ == "__main__":
    main()
