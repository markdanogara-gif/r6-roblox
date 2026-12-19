# SMG 11 style machine pistol + Holo A style sight. Coordinates are Roblox studs in the gun's frame
# (origin = firing-hand grip point, -Z forward, +Y up), mapped to Blender as (x, z, y).
import bpy, bmesh, math, sys
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
OUT = "/mnt/project-files/models/"
def B(x, y, z): return Vector((x, z, y))
def mat(name, rgb, metal, rough):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    return m
M = {"poly": mat("Poly", (0.03, 0.032, 0.035), 0.0, 0.7), "metal": mat("Metal", (0.02, 0.021, 0.024), 0.8, 0.35),
     "steel": mat("Steel", (0.07, 0.07, 0.075), 1.0, 0.3), "holo": mat("Holo", (0.04, 0.045, 0.05), 0.3, 0.5)}
groups = {}
def add(o, group, m, smooth=False):
    o.data.materials.append(M[m])
    for p in o.data.polygons: p.use_smooth = smooth
    groups.setdefault(group, []).append(o)
    return o
def box(size, pos, group, m="metal", rx=0, bevel=0.012):
    bpy.ops.mesh.primitive_cube_add(size=1, location=B(*pos))
    o = bpy.context.object; o.scale = (size[0], size[2], size[1])
    o.rotation_euler = (-math.radians(rx), 0, 0)
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
    if bevel > 0:
        md = o.modifiers.new("b", 'BEVEL'); md.width = bevel; md.segments = 2; md.limit_method = 'ANGLE'
        bpy.ops.object.modifier_apply(modifier="b")
    return add(o, group, m)
def cylz(r, length, pos, group, m="steel", verts=24):
    # cylinder along the gun's Z (forward) axis
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=length, location=B(*pos), rotation=(math.radians(90), 0, 0))
    return add(bpy.context.object, group, m, True)
def cylx(r, length, pos, group, m="steel", verts=20):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=length, location=B(*pos), rotation=(0, math.radians(90), 0))
    return add(bpy.context.object, group, m, True)

# ---- receiver: boxy upper with a lower frame, ejection port and side grooves
box((.24, .26, 1.0), (0, .27, -.28), "Frame", "metal", bevel=.02)
box((.22, .08, .84), (0, .1, -.32), "Frame", "poly")
for z in (-.05, -.55):  # side grooves (both sides)
    for x in (-.121, .121): box((.01, .03, .3), (x, .2, z), "Frame", "poly", bevel=0)
box((.012, .085, .26), (.121, .32, -.38), "Frame", "poly", bevel=0)   # ejection port
box((.05, .05, .07), (0, .425, -.72), "Steel", "steel")              # cocking knob
box((.03, .02, .5), (0, .405, -.5), "Steel", "steel", bevel=0)        # charging slot
# ---- grip with finger grooves, magazine inside it
box((.15, .38, .22), (0, -.1, .03), "Frame", "poly", rx=-6, bevel=.03)
for i in range(4): box((.155, .018, .02), (0, -.02 - i * .07, -.085 + i * .007), "Frame", "poly", rx=-6, bevel=0)
mag = box((.11, .62, .16), (0, -.46, .06), "Mag", "metal", rx=-6, bevel=.01)
box((.135, .05, .2), (0, -.77, .095), "Mag", "metal", rx=-6, bevel=.015)
# ---- trigger guard loop and trigger
box((.05, .03, .3), (0, -.03, -.22), "Frame", "poly", bevel=.008)
box((.05, .15, .03), (0, .04, -.37), "Frame", "poly", bevel=.008)
box((.025, .09, .025), (0, .03, -.17), "Steel", "steel", rx=10, bevel=.005)
# ---- barrel with thread rings
cylz(.045, .3, (0, .3, -.9), "Steel", "metal")
cylz(.055, .14, (0, .3, -1.1), "Steel", "steel")
for i in range(5): cylz(.058, .008, (0, .3, -1.04 - i * .026), "Steel", "steel")
# ---- front hand strap (loop + hanging strap)
box((.2, .045, .05), (0, .12, -.74), "Frame", "poly")
box((.16, .3, .025), (0, -.06, -.8), "Frame", "poly", rx=-8, bevel=.006)
box((.16, .025, .06), (0, -.2, -.78), "Frame", "poly", bevel=.006)
# ---- wire stock (extended)
box((.22, .08, .08), (0, .3, .25), "Steel", "steel")
for x in (-.085, .085): cylz(.016, .72, (x, .3, .6), "Steel", "steel", 12)
bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=.016, depth=.7, location=B(0, .1, .62), rotation=(math.radians(90), 0, 0))
add(bpy.context.object, "Steel", "steel", True)
box((.22, .32, .05), (0, .2, .97), "Steel", "metal", bevel=.015)
# ---- top rail with cross-slots
box((.13, .035, .94), (0, .415, -.28), "Frame", "metal", bevel=.005)
for i in range(12): box((.15, .02, .035), (0, .44, .16 - i * .08), "Frame", "metal", bevel=0)
# ---- Holo A style sight: base, body with buttons + battery, open window with a rounded hood
box((.15, .06, .34), (0, .47, -.27), "Holo", "holo")
box((.21, .09, .4), (0, .545, -.28), "Holo", "holo", bevel=.02)
for z in (-.12, -.17): box((.05, .025, .035), (0, .6, z), "Holo", "steel", bevel=.006)
cylz(.04, .16, (.135, .545, -.32), "Holo", "holo")
for x in (-.1, .1): box((.035, .22, .3), (x, .7, -.34), "Holo", "holo", bevel=.01)
bpy.ops.mesh.primitive_cylinder_add(vertices=24, radius=.12, depth=.3, end_fill_type='NOTHING', location=B(0, .72, -.34), rotation=(math.radians(90), 0, 0))
hood = bpy.context.object
bm = bmesh.new(); bm.from_mesh(hood.data)
bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.y < 0.02], context='VERTS')  # open tube, keep only the top arc
bm.to_mesh(hood.data); bm.free()
sol = hood.modifiers.new("s", 'SOLIDIFY'); sol.thickness = .025; bpy.ops.object.modifier_apply(modifier="s")
add(hood, "Holo", "holo", True)
# origin marker (tiny) so Studio can line the mesh up with the gun's frame
bpy.ops.mesh.primitive_cube_add(size=.02, location=(0, 0, 0)); o = bpy.context.object
groups.setdefault("Origin", []).append(o); o.data.materials.append(M["steel"])

# join each group into one object named after it
for name, objs in groups.items():
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1: bpy.ops.object.join()
    bpy.context.object.name = name; bpy.context.object.data.name = name
bpy.ops.wm.save_as_mainfile(filepath=OUT + "smg11.blend")
bpy.ops.export_scene.fbx(filepath=OUT + "smg11.fbx", axis_forward='-Z', axis_up='Y', apply_unit_scale=True, mesh_smooth_type='FACE')

scn = bpy.context.scene
scn.render.engine = 'CYCLES'; scn.cycles.samples = 48; scn.cycles.device = 'CPU'
scn.render.resolution_x, scn.render.resolution_y = 1000, 650
w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.85, 0.85, 0.88, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
cam.location = B(2.6, .9, -.9) if len(sys.argv) < 2 else B(-2.6, .9, -.9)
cam.data.lens = 30
tgt = B(0, .1, -.1); cam.rotation_euler = (tgt - cam.location).to_track_quat('-Z', 'Y').to_euler()
L = bpy.data.objects.new("Key", bpy.data.lights.new("Key", 'AREA')); L.data.energy = 150; L.data.size = 2
L.location = cam.location + Vector((0, 0, 1.5)); L.rotation_euler = (tgt - L.location).to_track_quat('-Z', 'Y').to_euler(); scn.collection.objects.link(L)
scn.render.filepath = OUT + "smg11-preview.png"
bpy.ops.render.render(write_still=True)
print("done")
