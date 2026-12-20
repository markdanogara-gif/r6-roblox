# Flashbang mesh (from Mark's reference: steel can with 2 rows of round vents, green band,
# hex end caps, fuse + spoon + pull ring on top). Original model. Units = studs after Studio's 0.01 scale fix.
# Object names matter to the game: Body (main part), Spoon* (flies off on throw), Ring* (hidden when the pin is pulled).
import bpy, bmesh, math
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
R, H = 0.13, 0.5
def mat(name, rgb, metal=0.6, rough=0.45):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    m.diffuse_color = (*rgb, 1)
    return m
STEEL = mat("Steel", (0.42, 0.43, 0.42), 0.9, 0.35)
DARK = mat("DarkSteel", (0.12, 0.13, 0.12), 0.8, 0.45)
GREEN = mat("Band", (0.08, 0.28, 0.1), 0.1, 0.6)
RING = mat("Ring", (0.6, 0.6, 0.58), 1.0, 0.25)
def finish(o, m, smooth=True):
    o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = smooth
    return o
def cyl(name, r, h, z, m, verts=40, smooth=True, loc=None, rot=(0, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc or (0, 0, z), rotation=rot)
    o = bpy.context.object; o.name = name; return finish(o, m, smooth)
# body can with vent holes cut through (boolean), then a dark inner tube so holes read as dark
body = cyl("Body", R, H - 0.1, 0, STEEL, 48)
inner = cyl("BodyInner", R - 0.012, H - 0.12, 0, mat("Inner", (0.015, 0.015, 0.015), 0.0, 0.9), 32)
for row, z in ((0, 0.12), (1, -0.12)):
    for i in range(6):
        a = (i + 0.5 * row) / 6 * math.tau
        bpy.ops.mesh.primitive_cylinder_add(vertices=20, radius=0.032, depth=0.08,
            location=(math.cos(a) * R, math.sin(a) * R, z), rotation=(0, math.pi / 2, a))
        cutter = bpy.context.object
        mod = body.modifiers.new("vent", 'BOOLEAN'); mod.operation = 'DIFFERENCE'; mod.object = cutter
        bpy.context.view_layer.objects.active = body; bpy.ops.object.modifier_apply(modifier="vent")
        bpy.data.objects.remove(cutter)
# inner tube stays a separate part (BodyInner, coloured near-black in Studio) so the vents read as holes
bpy.ops.object.select_all(action='DESELECT'); body.select_set(True)
bpy.ops.object.shade_smooth_by_angle(angle=math.radians(35))  # smooth can, crisp vent edges
# green band around the middle
cyl("Band", R + 0.006, 0.07, 0, GREEN, 48)
# hex end caps with a bevelled lip
cyl("CapTop", R + 0.025, 0.06, H / 2 - 0.03, DARK, 6, False)
cyl("CapBottom", R + 0.025, 0.06, -H / 2 + 0.03, DARK, 6, False)
cyl("CapBottomPlug", 0.05, 0.012, -H / 2 - 0.004, STEEL, 24)
# fuse on top
cyl("FuseBody", 0.065, 0.1, H / 2 + 0.05, DARK, 32)
cyl("FuseCap", 0.05, 0.04, H / 2 + 0.12, DARK, 32)
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, -0.045, H / 2 + 0.1)); s = bpy.context.object
s.name = "Striker"; s.scale = (0.06, 0.05, 0.1); bpy.ops.object.transform_apply(scale=True); finish(s, DARK, False)
# spoon: over the fuse then straight down the side of the can (side = +Y, matching the part-built one)
prof = [(-0.07, H / 2 + 0.15), (0.02, H / 2 + 0.155), (0.07, H / 2 + 0.14), (R + 0.03, H / 2 + 0.07),
        (R + 0.035, H / 2 - 0.02), (R + 0.035, 0.1), (R + 0.03, -0.15), (R + 0.045, -0.2)]
bm = bmesh.new(); W, T = 0.07, 0.014
rows = []
for i, (y, z) in enumerate(prof):
    a = Vector(prof[max(0, i - 1)]); b = Vector(prof[min(len(prof) - 1, i + 1)])
    d = (b - a).normalized(); n = Vector((d.y, -d.x))
    if n.dot(Vector((y, z - 0.0))) < 0: n = -n
    row = []
    for off in (0, T):
        for x in (-W / 2, W / 2):
            row.append(bm.verts.new((x, y + n.x * off, z + n.y * off)))
    rows.append(row)
for r0, r1 in zip(rows, rows[1:]):
    for a, b in ((0, 1), (1, 3), (3, 2), (2, 0)):
        bm.faces.new((r0[a], r0[b], r1[b], r1[a]))
for r, flip in ((rows[0], False), (rows[-1], True)):
    f = [r[0], r[1], r[3], r[2]]; bm.faces.new(f[::-1] if flip else f)
bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
me = bpy.data.meshes.new("Spoon"); bm.to_mesh(me); bm.free()
spoon = bpy.data.objects.new("Spoon", me); bpy.context.collection.objects.link(spoon); finish(spoon, STEEL, False)
# pull ring + pin on the -X side
bpy.ops.mesh.primitive_torus_add(major_radius=0.085, minor_radius=0.011, major_segments=40, minor_segments=10,
    location=(-0.15, 0, H / 2 + 0.07), rotation=(0, math.radians(90), math.radians(10)))
finish(bpy.context.object, RING).name = "Ring"
cyl("RingPin", 0.01, 0.14, 0, RING, 12, True, (-0.06, 0, H / 2 + 0.09), (0, math.radians(90), 0))
for o in bpy.data.objects:
    if o.type == 'MESH': o.name = o.name  # keep names
bpy.ops.wm.save_as_mainfile(filepath="/mnt/project-files/models/flashbang.blend")
bpy.ops.export_scene.fbx(filepath="/mnt/project-files/models/flashbang.fbx", axis_forward='-Z', axis_up='Y',
    apply_unit_scale=True, use_mesh_modifiers=True, mesh_smooth_type='FACE')
scn = bpy.context.scene
scn.render.engine = 'CYCLES'; scn.cycles.samples = 48; scn.cycles.device = 'CPU'
scn.render.resolution_x = scn.render.resolution_y = 700
w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.9, 0.9, 0.92, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
cam.location = (-0.85, 1.0, 0.45); cam.data.lens = 55
d = Vector((0, 0, 0.05)) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
L = bpy.data.objects.new("Key", bpy.data.lights.new("Key", 'AREA')); L.data.energy = 60; L.data.size = 1
L.location = (-1, 1.2, 1.5); L.rotation_euler = (Vector((0, 0, 0)) - L.location).to_track_quat('-Z', 'Y').to_euler(); scn.collection.objects.link(L)
scn.render.filepath = "/mnt/project-files/models/flashbang-preview.png"
bpy.ops.render.render(write_still=True)
print("done", [o.name for o in bpy.data.objects if o.type == 'MESH'])
