"""Fit a T-pose provider mesh to Emberbound's humanoid skeleton."""
import argparse
import json
import math
import os
import sys

import bmesh
import bpy
import numpy as np
from mathutils import Quaternion, Vector

parser = argparse.ArgumentParser()
parser.add_argument("input")
parser.add_argument("output")
parser.add_argument("--atlas")
parser.add_argument("--profile")
parser.add_argument("--yaw", default=0, type=float, help="Correction in Blender degrees, -Y is the front")
parser.add_argument("--height", default=1.8, type=float)
parser.add_argument("--inspect", action="store_true")
parser.add_argument("--try-heat", action="store_true")
options = parser.parse_args(sys.argv[sys.argv.index("--")+1:])
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=options.input)
meshes = [obj for obj in bpy.context.scene.objects if obj.type == 'MESH']
if not meshes:
    raise ValueError("Provider GLB contains no mesh")
for obj in meshes:
    obj.matrix_world = obj.matrix_world.copy()
    world = obj.matrix_world.copy()
    obj.parent = None
    obj.matrix_world = world
    obj.select_set(True)
for obj in bpy.context.scene.objects:
    if obj.type != 'MESH':
        obj.select_set(False)
bpy.context.view_layer.objects.active = meshes[0]
bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
if len(meshes) > 1:
    bpy.ops.object.join()
mesh = bpy.context.view_layer.objects.active
mesh.name = 'Cadet'
rotation = Quaternion((0,0,1), math.radians(options.yaw))
for vertex in mesh.data.vertices:
    vertex.co = rotation @ vertex.co

# Normalize the actual provider geometry, keeping its shape.
mesh.data.validate(clean_customdata=False)
vertices = np.array([vertex.co[:] for vertex in mesh.data.vertices])
min_x, min_y, min_z = vertices.min(axis=0)
max_x, max_y, max_z = vertices.max(axis=0)
if options.inspect:
    mesh.data.calc_loop_triangles()
    triangles = np.array([tri.vertices[:] for tri in mesh.data.loop_triangles])
    np.savez(options.output, vertices=vertices, triangles=triangles)
    print("Original bounds", vertices.min(axis=0), vertices.max(axis=0))
    sys.exit()
extent = max_z-min_z
if extent <= 0 or (max_x-min_x)/extent < 0.51 or (max_x-min_x)/extent > 1.35:
    raise ValueError("Mesh is not an upright front-oriented T-pose. Inspect geometry and set the yaw correction.")
torso = vertices[(vertices[:,2] > min_z+extent*.58) & (vertices[:,2] < min_z+extent*.72)]
center_x = (min_x+max_x)/2
center_y = np.median(torso[:,1]) if len(torso) else (min_y+max_y)/2
for vertex in mesh.data.vertices:
    vertex.co = (vertex.co-Vector((center_x,center_y,min_z)))*(options.height/extent)

# Weld coincident imported vertices before fitting. This keeps real silhouette
# contours and leaves separate garments, eyelids and boots as separate surfaces.
bm = bmesh.new()
bm.from_mesh(mesh.data)
bmesh.ops.remove_doubles(bm, verts=list(bm.verts), dist=.000045)
bm.to_mesh(mesh.data)
bm.free()
mesh.data.update()
mesh.data.calc_loop_triangles()
ratio = 23300/len(mesh.data.loop_triangles)
if ratio < 1:
    modifier = mesh.modifiers.new('Mobile triangle budget', 'DECIMATE')
    modifier.ratio = ratio
    bpy.ops.object.modifier_apply(modifier=modifier.name)
mesh.data.validate(clean_customdata=False)
vertices = np.array([vertex.co[:] for vertex in mesh.data.vertices])
h = options.height
side_range = {sign: max(sign*vertices[:,0]) for sign in (-1,1)}
z_arm = {}
for sign in [-1,1]:
    far = vertices[(sign*vertices[:,0] > .52*side_range[sign]) & (vertices[:,2] > .55*h)]
    if len(far) < 10:
        raise ValueError(f"No separated arm on side {sign}")
    z_arm[sign] = float(np.median(far[:,2]))
    if not h*.69 < z_arm[sign] < h*.9:
        raise ValueError("Arm outline is inconsistent with a T-pose")

def landmark(qx, z, fallback_y=0, dx=.05, dz=.06):
    points = vertices[(np.abs(vertices[:,0]-qx) < dx) & (np.abs(vertices[:,2]-z) < dz)]
    if len(points) < 7:
        return fallback_y
    a,b = np.percentile(points[:,1], [16, 84])
    return float((a+b)/2)

def leg_at(z, sign, fallback):
    points = vertices[(np.abs(vertices[:,2]-z) < h*.045) & (sign*vertices[:,0] > .019)]
    if len(points) < 10:
        return sign*fallback, landmark(sign*fallback,z)
    ax,bx = np.percentile(points[:,0],[13,87])
    ay,by = np.percentile(points[:,1],[14,86])
    return float((ax+bx)/2),float((ay+by)/2)

def torso_at(z):
    return (0,landmark(0,z,dx=.18,dz=.065),z)

bone_specs = {}
def define(name, head, tail, parent=None):
    bone_specs[name]=(Vector(head),Vector(tail),parent)

pelvis_z=.518*h
spine_z=.592*h
neck_z=.842*h
head_z=.891*h
define('pelvis',torso_at(pelvis_z),torso_at(spine_z))
define('spine',torso_at(spine_z),torso_at(neck_z),'pelvis')
define('neck',torso_at(neck_z),torso_at(head_z),'spine')
define('head',torso_at(head_z),torso_at(.985*h),'neck')
for sign, side in [(1,'L'),(-1,'R')]:
    reach=side_range[sign]
    arm_z=z_arm[sign]
    sx,ex,wx,hx=(sign*reach*t for t in (.264,.545,.806,.975))
    shoulder=(sx,landmark(sx,arm_z),arm_z)
    elbow=(ex,landmark(ex,arm_z),arm_z-.004)
    wrist=(wx,landmark(wx,arm_z),arm_z-.008)
    hand=(hx,landmark(hx,arm_z),arm_z-.008)
    define('upperArm'+side,shoulder,elbow,'spine')
    define('forearm'+side,elbow,wrist,'upperArm'+side)
    define('hand'+side,wrist,hand,'forearm'+side)
    ankle_z=h*.072
    knee_z=h*.288
    hip_x,hip_y=leg_at(pelvis_z,sign,h*.092)
    knee_x,knee_y=leg_at(knee_z,sign,h*.092)
    ankle_x,ankle_y=leg_at(ankle_z,sign,h*.093)
    hip=(hip_x,hip_y,pelvis_z)
    knee=(knee_x,knee_y,knee_z)
    ankle=(ankle_x,ankle_y,ankle_z)
    foot_points=vertices[(np.abs(vertices[:,0]-ankle_x)<.095)&(vertices[:,2]<ankle_z)]
    toe_y=float(np.percentile(foot_points[:,1],12)) if len(foot_points)>6 else ankle_y-.13
    foot=(ankle_x,min(toe_y,ankle_y-.08),h*.031)
    define('thigh'+side,hip,knee,'pelvis')
    define('shin'+side,knee,ankle,'thigh'+side)
    define('foot'+side,ankle,foot,'shin'+side)

data=bpy.data.armatures.new('Emberbound humanoid skeleton')
rig=bpy.data.objects.new('CadetRig',data)
bpy.context.collection.objects.link(rig)
bpy.context.view_layer.objects.active=rig
mesh.select_set(False)
rig.select_set(True)
bpy.ops.object.mode_set(mode='EDIT')
for name,(head,tail,parent) in bone_specs.items():
    bone=data.edit_bones.new(name)
    bone.head=head
    bone.tail=tail
    if parent:
        bone.parent=data.edit_bones[parent]
        bone.use_connect=(bone.parent.tail-bone.head).length<1e-5
bpy.ops.object.mode_set(mode='OBJECT')
mesh.select_set(True)
if options.try_heat:
    bpy.ops.object.parent_set(type='ARMATURE_AUTO')
else:
    mesh.parent=rig
    modifier=mesh.modifiers.new('Cadet skin','ARMATURE')
    modifier.object=rig
covered=sum(len(v.groups)>0 for v in mesh.data.vertices)
if covered < len(vertices)*.995:
    mesh.vertex_groups.clear()
    # Fitting in the frontal plane keeps opposing limbs isolated, while
    # adjacent-bone overlap lets neck, shoulder and knee joints deform.
    weighting_vertices=vertices.copy()
    weighting_vertices[:,1] *= .62
    names=list(bone_specs)
    scores=[]
    for name,(head,tail,_) in bone_specs.items():
        a=np.array(head); b=np.array(tail)
        a[1]*=.62; b[1]*=.62
        direction=b-a
        delta=weighting_vertices-a
        t=np.clip(delta.dot(direction)/(direction.dot(direction)),.13,.87)
        distance=np.linalg.norm(delta-t[:,None]*direction,axis=1)
        if name[-1] in 'LR':
            sign=1 if name[-1]=='L' else -1
            distance += np.where(sign*vertices[:,0]<-.018,.35,0.)
        if name in ('pelvis','spine'):
            distance *= .84
        if name=='head':
            distance *= .91
        scores.append(distance)
    scores=np.stack(scores,axis=1)
    candidates=np.argsort(scores,axis=1)[:,:3]
    distances=np.take_along_axis(scores,candidates,axis=1)
    weights=np.exp(-np.square(np.maximum(distances-distances[:,:1],0)/.047))
    weights[weights<.025]=0
    weights/=weights.sum(axis=1)[:,None]
    groups=[mesh.vertex_groups.new(name=name) for name in names]
    for key in range(len(vertices)):
        for j in range(3):
            if weights[key,j]:
                groups[candidates[key,j]].add([key],float(weights[key,j]),'REPLACE')
    print('Skinning: anatomical distance weights',len(vertices))
else:
    print('Skinning: Blender heat weights',covered)

def add_texture():
    with open(options.profile) as file:
        profile=json.load(file)
    width=profile['width']; height=profile['height']
    z_band=h/300
    left=[]; right=[]
    for index in range(301):
        z=index*z_band
        nearby=vertices[np.abs(vertices[:,2]-z)<h*.014,0]
        if len(nearby)<4:
            nearby=vertices[np.argsort(np.abs(vertices[:,2]-z))[:8],0]
        left.append(float(np.min(nearby)))
        right.append(float(np.max(nearby)))
    # Clamp at the texture edge and add a few pixels of padding at the silhouette.
    while len(mesh.data.uv_layers):
        mesh.data.uv_layers.remove(mesh.data.uv_layers[0])
    uv=mesh.data.uv_layers.new(name='Cadet atlas')
    uv.active_render=True
    mesh.data.uv_layers.active=uv
    for polygon in mesh.data.polygons:
        reverse=polygon.normal.y > .015
        for index in polygon.loop_indices:
            x,y,z=mesh.data.vertices[mesh.data.loops[index].vertex_index].co
            q=max(0.,min(1.,z/h))
            row=profile['bottom']-(profile['bottom']-profile['top'])*q
            row_index=int(round(row))
            band=max(0,min(300,round(q*300)))
            mid=profile['mid']
            if x<0:
                ratio=max(0.,min(1.,x/min(left[band],-.005)))
                column=mid+ratio*(profile['left'][row_index]-mid+3)
            else:
                ratio=max(0.,min(1.,x/max(right[band],.005)))
                column=mid+ratio*(profile['right'][row_index]-mid-3)
            if reverse:
                column+=width
            uv.data[index].uv=((column+.5)/(2*width),1-(row+.5)/height)
    mesh.data.materials.clear()
    material=bpy.data.materials.new('Academy charcoal cloth, boots and skin')
    material.use_nodes=True
    nodes=material.node_tree.nodes
    pbr=nodes.get('Principled BSDF')
    pbr.inputs['Roughness'].default_value=.76
    pbr.inputs['Metallic'].default_value=0.
    jpeg=bpy.data.images.load(os.path.abspath(options.atlas))
    jpeg.name='Emberbound cadet base color'
    jpeg.pack()
    tex=nodes.new('ShaderNodeTexImage')
    tex.image=jpeg
    material.node_tree.links.new(tex.outputs['Color'],pbr.inputs['Base Color'])
    mesh.data.materials.append(material)
    for polygon in mesh.data.polygons:
        polygon.material_index=0
        polygon.use_smooth=True

if not options.atlas or not options.profile:
    raise ValueError('A local texture atlas and its silhouette profile are required')
add_texture()

scene=bpy.context.scene
scene.render.fps=30
rig.animation_data_create()
all_bones=list(rig.pose.bones)
world_x=Vector((1,0,0)); world_y=Vector((0,1,0)); world_z=Vector((0,0,1))

def set_rotation(name, *rotations):
    pb=rig.pose.bones[name]
    orientation=pb.bone.matrix_local.to_quaternion()
    total=Quaternion()
    for axis,degrees in rotations:
        total=total@Quaternion(axis,math.radians(degrees))
    pb.rotation_mode='QUATERNION'
    pb.rotation_quaternion=orientation.inverted()@total@orientation

def set_location(name, vec):
    pb=rig.pose.bones[name]
    pb.location=pb.bone.matrix_local.to_quaternion().inverted()@Vector(vec)

def leg_ik(side, rel_y, lift, bob):
    upper_start, upper_end, _=bone_specs['thigh'+side]
    lower_start, lower_end, _=bone_specs['shin'+side]
    rest1=upper_end-upper_start
    rest2=lower_end-lower_start
    l1=math.hypot(rest1.y,rest1.z)
    l2=math.hypot(rest2.y,rest2.z)
    dy=lower_end.y-upper_start.y+rel_y
    dz=lower_end.z-upper_start.z+lift-bob
    distance=max(abs(l1-l2)+.0001,min(l1+l2-.0002,math.hypot(dy,dz)))
    phi=math.atan2(dy,-dz)
    hip_offset=math.acos(max(-1,min(1,(l1*l1+distance*distance-l2*l2)/(2*l1*distance))))
    knee=math.pi-math.acos(max(-1,min(1,(l1*l1+l2*l2-distance*distance)/(2*l1*l2))))
    desired1=phi-hip_offset
    desired2=desired1+knee
    start1=math.atan2(rest1.y,-rest1.z)
    start2=math.atan2(rest2.y,-rest2.z)
    rotate1=math.degrees(desired1-start1)
    rotate2=math.degrees((desired2-start2)-(desired1-start1))
    set_rotation('thigh'+side,(world_x,rotate1))
    set_rotation('shin'+side,(world_x,rotate2))
    set_rotation('foot'+side,(world_x,-(rotate1+rotate2)*.89))

def wave(t):
    return math.sin(2*math.pi*t)
def idle(t):
    breath=wave(t)
    set_rotation('spine',(world_x,1.2*breath),(world_z,1.15*wave(t+.25)))
    set_rotation('neck',(world_x,-.6*breath))
    set_rotation('head',(world_z,1.6*wave(t+.25)))
    for side,sign in [('L',1),('R',-1)]:
        set_rotation('upperArm'+side,(world_x,-2.4),(world_y,sign*(79+1.2*breath)))
        set_rotation('forearm'+side,(world_z,-sign*(10+2*breath)))

def locomotion(t,running):
    phase=2*math.pi*t
    h_shift=(-.038 if running else -.020)+(0.039 if running else .012)*(1-math.cos(2*phase))
    set_location('pelvis',(0,0,h_shift))
    sway=math.sin(phase)
    set_rotation('pelvis',(world_z,(-4 if running else -2.5)*sway))
    set_rotation('spine',(world_x,9 if running else 3),(world_z,(7 if running else 4.5)*sway))
    set_rotation('head',(world_x,-4 if running else -1.5),(world_z,-2.3*sway))
    for side,sign in [('L',1),('R',-1)]:
        step=(t+(0 if sign==1 else .5))%1
        support=.46 if running else .61
        stride=.35 if running else .235
        if step<support:
            progress=step/support
            rel_y=-(.50-progress)*2*stride
            lift=0
        else:
            progress=(step-support)/(1-support)
            rel_y=math.cos(progress*math.pi)*stride
            lift=(.19 if running else .12)*math.sin(progress*math.pi)
        leg_ik(side,rel_y,lift,h_shift)
        arm_swing=(-37 if running else -23)*math.cos(2*math.pi*step)
        set_rotation('upperArm'+side,(world_x,arm_swing),(world_y,sign*(70 if running else 79)))
        elbow=(64 if running else 19)+(13 if running else 5)*math.cos(2*math.pi*step)
        set_rotation('forearm'+side,(world_z,-sign*elbow))

def ease_curve(t, values):
    for (a,start),(b,end) in zip(values,values[1:]):
        if t<=b:
            x=max(0.,min(1.,(t-a)/(b-a))); x=x*x*(3.-2.*x)
            return start+(end-start)*x
    return values[-1][1]

def combat(t):
    upper_reach=ease_curve(t,[(0,-2),(.24,-38),(.42,58),(.56,81),(.78,24),(1,-2)])
    shoulder=ease_curve(t,[(0,79),(.24,26),(.42,15),(.55,59),(.78,72),(1,79)])
    turn=ease_curve(t,[(0,0),(.24,-24),(.43,28),(.58,23),(1,0)])
    recoil=math.sin(math.pi*t)
    set_rotation('spine',(world_x,7*recoil),(world_z,turn))
    set_rotation('head',(world_z,-.38*turn))
    set_location('pelvis',(0,0,-.035*recoil))
    leg_ik('L',-.12*recoil,0,-.035*recoil)
    leg_ik('R',.10*recoil,0,-.035*recoil)
    set_rotation('upperArmL',(world_x,22*recoil),(world_y,79-9*recoil))
    set_rotation('forearmL',(world_z,-10-27*recoil))
    set_rotation('upperArmR',(world_x,upper_reach),(world_y,-shoulder))
    set_rotation('forearmR',(world_z,10+35*recoil))
    set_rotation('handR',(world_x,-22*recoil))

for name,last,update in [
    ('Idle',91,idle),('Walk',33,lambda t:locomotion(t,False)),
    ('Run',23,lambda t:locomotion(t,True)),('Combat',31,combat),
]:
    action=bpy.data.actions.new(name)
    action.use_fake_user=True
    rig.animation_data.action=action
    for frame in range(1,last+1,2):
        for bone in all_bones:
            bone.rotation_mode='QUATERNION'
            bone.rotation_quaternion=Quaternion()
            bone.location=(0,0,0)
        update((frame-1)/(last-1))
        for bone in all_bones:
            bone.keyframe_insert(data_path='rotation_quaternion',frame=frame,group=bone.name)
        rig.pose.bones['pelvis'].keyframe_insert(data_path='location',frame=frame,group='pelvis')
    scene.frame_set(1)
    rig.animation_data.action=None
    track=rig.animation_data.nla_tracks.new()
    track.name=name
    track.strips.new(name,1,action)
    track.mute=True

for bone in all_bones:
    bone.rotation_quaternion=Quaternion()
    bone.location=(0,0,0)
for track in rig.animation_data.nla_tracks:
    track.mute=False
mesh.data.validate()
for obj in scene.objects:
    obj.select_set(obj in [mesh,rig])
bpy.context.view_layer.objects.active=rig
bpy.ops.export_scene.gltf(filepath=options.output,export_format='GLB',
    use_selection=True,export_yup=True,export_image_format='JPEG',
    export_animations=True,export_animation_mode='ACTIONS',
    export_def_bones=True,export_force_sampling=True,export_optimize_animation_size=True,
    export_leaf_bone=False,export_frame_range=False)
print("Report",json.dumps({"triangles":len(mesh.data.loop_triangles),"height":h,"bones":list(bone_specs),"atlas":os.path.basename(options.atlas)}))
