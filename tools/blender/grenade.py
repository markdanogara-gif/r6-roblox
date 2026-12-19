import bpy, bmesh, math
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
R = 0.24
def mat(name, rgb, metal=0.6, rough=0.45):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Metallic"].default_value = metal; b.inputs["Roughness"].default_value = rough
    m.diffuse_color = (*rgb, 1)
    return m
OLIVE = mat("Olive", (0.16, 0.17, 0.08), 0.35, 0.55)
FUSE = mat("FuseMetal", (0.2, 0.19, 0.11), 0.6, 0.4)
STEEL = mat("Steel", (0.55, 0.55, 0.52), 1.0, 0.3)
def finish(o, m, smooth=True):
    o.data.materials.append(m)
    if smooth:
        for p in o.data.polygons: p.use_smooth = True
    return o
# body: slightly squashed sphere with a shallow seam groove
bpy.ops.mesh.primitive_uv_sphere_add(segments=48, ring_count=32, radius=R)
body = bpy.context.object; body.name = "Body"; body.scale = (1, 1, 0.96)
bpy.ops.object.transform_apply(scale=True)
for v in body.data.vertices:
    if abs(v.co.z + 0.02) < 0.012: v.co.x *= 0.985; v.co.y *= 0.985
finish(body, OLIVE)
def cyl(name, r, h, z, m, verts=32):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=(0, 0, z))
    o = bpy.context.object; o.name = name; return finish(o, m)
cyl("Neck", 0.078, 0.06, R * 0.96 + 0.01, OLIVE)
cyl("FuseBody", 0.088, 0.12, R + 0.09, FUSE)
cyl("FuseCap", 0.066, 0.045, R + 0.17, FUSE)
# threads ring on fuse
cyl("FuseRing", 0.094, 0.02, R + 0.045, FUSE)
# striker housing (box on the spoon side)
bpy.ops.mesh.primitive_cube_add(size=1, location=(0, 0.07, R + 0.12)); s = bpy.context.object
s.name = "Striker"; s.scale = (0.07, 0.06, 0.1); bpy.ops.object.transform_apply(scale=True); finish(s, FUSE, False)
# spoon: a strip swept along a profile over the top and down the side, hugging the body
prof = [(-0.04, R + 0.2), (0.06, R + 0.205), (0.11, R + 0.19), (0.14, R + 0.14), (0.155, R + 0.08)]
rr = R + 0.035
for a in range(55, -1, -8):
    t = math.radians(a); prof.append((math.cos(t) * rr, math.sin(t) * rr))
prof.append((math.cos(math.radians(-6)) * (rr + 0.02), math.sin(math.radians(-6)) * (rr + 0.02)))
bm = bmesh.new(); W, T = 0.085, 0.018
rows = []
for i, (y, z) in enumerate(prof):
    a = Vector(prof[max(0, i - 1)]); b = Vector(prof[min(len(prof) - 1, i + 1)])
    d = (b - a).normalized(); n = Vector((d.y, -d.x))  # outward-ish normal in (y,z)
    if n.dot(Vector((y, z))) < 0: n = -n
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
spoon = bpy.data.objects.new("Spoon", me); bpy.context.collection.objects.link(spoon); finish(spoon, FUSE)
# pull ring + pin on the other side
bpy.ops.mesh.primitive_torus_add(major_radius=0.1, minor_radius=0.012, major_segments=40, minor_segments=10,
    location=(0.17, -0.02, R + 0.06), rotation=(0, math.radians(90), math.radians(20)))
ring = bpy.context.object; ring.name = "Ring"; finish(ring, STEEL)
bpy.ops.mesh.primitive_cylinder_add(vertices=12, radius=0.011, depth=0.16, location=(0.08, 0, R + 0.1), rotation=(0, math.radians(90), 0))
pin = bpy.context.object; pin.name = "RingPin"; finish(pin, STEEL)
bpy.ops.wm.save_as_mainfile(filepath="/mnt/project-files/models/grenade.blend")
bpy.ops.export_scene.fbx(filepath="/mnt/project-files/models/grenade.fbx", axis_forward='-Z', axis_up='Y',
    apply_unit_scale=True, use_mesh_modifiers=True, mesh_smooth_type='FACE')
# preview render
scn = bpy.context.scene
scn.render.engine = 'CYCLES'; scn.cycles.samples = 48; scn.cycles.device = 'CPU'
scn.render.resolution_x = scn.render.resolution_y = 700
w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.9, 0.9, 0.92, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.6
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
cam.location = (-0.9, 1.25, 0.5); cam.data.lens = 60
d = Vector((0, 0, 0.12)) - cam.location; cam.rotation_euler = d.to_track_quat('-Z', 'Y').to_euler()
L = bpy.data.objects.new("Key", bpy.data.lights.new("Key", 'AREA')); L.data.energy = 60; L.data.size = 1
L.location = (-1, 1.2, 1.5); L.rotation_euler = (Vector((0,0,0)) - L.location).to_track_quat('-Z','Y').to_euler(); scn.collection.objects.link(L)
scn.render.filepath = "/mnt/project-files/models/grenade-preview.png"
bpy.ops.render.render(write_still=True)
print("done")
