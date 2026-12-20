# Breach charge mesh (original model in the style of Mark's reference: a flat olive pad that folds in
# half and has two side wings, raised pipe channels, steel grommets and an igniter box at the bottom).
# Run: python3 tools/blender/breach_charge.py   (pip bpy). Writes .blend/.fbx/previews to /mnt/project-files/models/.
#
# Units = studs after Studio's 0.01 import scale fix. Roblox frame of the charge:
#   X = width, Y = up, +Z = out of the wall (front), back face on the wall at z = 0.
# Blender frame here: X = width, Z = up, -Y = front (FBX export maps Blender (x, y, z) -> Roblox (x, z, -y)).
#
# Object names matter to the game (ReplicatedStorage.Guns.BreachCharge):
#   panels Bot, Top, LB, LT, RB, RT (centre bottom/top, left/right wing bottom/top); any object named
#   "<Panel>_<anything>" moves with that panel. "Origin" is a tiny marker at the frame origin.
# The fold math below (pose) mirrors BreachCharge.lua so the stage previews match the game.
import bpy, bmesh, math
from mathutils import Vector, Matrix

OUT = "/mnt/project-files/models/"
bpy.ops.wm.read_factory_settings(use_empty=True)

W, WW, HH, WH, T = 0.9, 0.38, 1.2, 1.08, 0.07   # centre width, wing width, half height, wing half height, thickness
PIPE = 0.032

def mat(name, rgb, metal=0.0, rough=0.6):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Base Color"].default_value = (*rgb, 1); b.inputs["Metallic"].default_value = metal
    b.inputs["Roughness"].default_value = rough
    m.diffuse_color = (*rgb, 1)
    return m
M = {
    "pad": mat("Pad", (0.085, 0.11, 0.075), 0.15, 0.55),
    "pipe": mat("Pipe", (0.16, 0.19, 0.13), 0.2, 0.45),
    "steel": mat("Steel", (0.55, 0.55, 0.53), 1.0, 0.3),
    "dark": mat("Dark", (0.025, 0.027, 0.025), 0.4, 0.5),
}

def link(o, m, smooth):
    o.data.materials.append(m)
    for p in o.data.polygons: p.use_smooth = smooth
    return o

def slab(name, x0, x1, z0, z1, round_corners=()):
    """Flat panel, back at y=0, front at y=-T. round_corners: corner points (x, z) to round off."""
    r = 0.12
    corners = [((x0, z0), (x0 + r, z0 + r), math.pi), ((x1, z0), (x1 - r, z0 + r), 1.5 * math.pi),
               ((x1, z1), (x1 - r, z1 - r), 0.0), ((x0, z1), (x0 + r, z1 - r), 0.5 * math.pi)]
    out = []
    for pt, c, a0 in corners:
        if pt in round_corners:
            out += [(c[0] + r * math.cos(a0 + i / 6 * math.pi / 2), c[1] + r * math.sin(a0 + i / 6 * math.pi / 2)) for i in range(7)]
        else:
            out.append(pt)
    bm = bmesh.new()
    front = [bm.verts.new((x, -T, z)) for x, z in out]
    back = [bm.verts.new((x, 0, z)) for x, z in out]
    bm.faces.new(front); bm.faces.new(back[::-1])
    n = len(out)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], back[i], back[j], front[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o
    bev = o.modifiers.new("bev", 'BEVEL'); bev.width = 0.012; bev.segments = 2; bev.limit_method = 'ANGLE'
    bpy.ops.object.modifier_apply(modifier="bev")
    return link(o, M["pad"], False)

def tube(name, pts, m="pipe", r=PIPE):
    """Raised pipe channel along a polyline of (x, z) points on the front face."""
    cu = bpy.data.curves.new(name, 'CURVE'); cu.dimensions = '3D'
    sp = cu.splines.new('POLY'); sp.points.add(len(pts) - 1)
    for i, (x, z) in enumerate(pts): sp.points[i].co = (x, -T - r * 0.55, z, 1)
    cu.bevel_depth = r; cu.bevel_resolution = 3; cu.use_fill_caps = True
    o = bpy.data.objects.new(name, cu); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    bpy.ops.object.convert(target='MESH'); o.select_set(False)
    return link(o, M[m], True)

def arc(cx, cz, r, a0, a1, n=10):
    return [(cx + r * math.cos(a0 + (a1 - a0) * i / n), cz + r * math.sin(a0 + (a1 - a0) * i / n)) for i in range(n + 1)]

def join(name, objs):
    objs = [o for o in objs if o]
    if not objs: return None
    bpy.ops.object.select_all(action='DESELECT')
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1: bpy.ops.object.join()
    o = bpy.context.object; o.name = name; o.data.name = name
    return o

def cyl(name, r, h, loc, m, verts=24, rot=(math.pi / 2, 0, 0)):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=r, depth=h, location=loc, rotation=rot)
    o = bpy.context.object; o.name = name; return link(o, M[m], True)

def grommet(name, x, z):
    bpy.ops.mesh.primitive_torus_add(major_radius=0.045, minor_radius=0.013, major_segments=24, minor_segments=8,
        location=(x, -T - 0.004, z), rotation=(math.pi / 2, 0, 0))
    o = bpy.context.object; o.name = name; return link(o, M["steel"], True)

def box(name, size, loc, m):
    bpy.ops.mesh.primitive_cube_add(size=1, location=loc); o = bpy.context.object
    o.name = name; o.scale = size; bpy.ops.object.transform_apply(scale=True)
    bev = o.modifiers.new("bev", 'BEVEL'); bev.width = 0.01; bev.segments = 2
    bpy.ops.object.modifier_apply(modifier="bev")
    return link(o, M[m], False)

hw = W / 2
# ---- centre panels ----
slab("Bot", -hw, hw, -HH, 0, round_corners=[(-hw, -HH), (hw, -HH)])
slab("Top", -hw, hw, 0, HH, round_corners=[(-hw, HH), (hw, HH)])
# ---- wings (slightly shorter, rounded outer corners) ----
wo = hw + WW
slab("LB", -wo, -hw, -WH, 0, round_corners=[(-wo, -WH)])
slab("LT", -wo, -hw, 0, WH, round_corners=[(-wo, WH)])
slab("RB", hw, wo, -WH, 0, round_corners=[(wo, -WH)])
slab("RT", hw, wo, 0, WH, round_corners=[(wo, WH)])

# ---- pipe channels (each piece stays on one panel; small gaps at the fold lines) ----
g = 0.03  # gap at a fold
px = 0.27  # centre channels' x
# centre: two channels up the middle panel, joined across the top by an arch; at the bottom they turn in to the igniter
tube("Top_Pipe", [(-px, g)] + [(-px, HH - 0.42)] + arc(0, HH - 0.42, px, math.pi, 0, 16) + [(px, HH - 0.42), (px, g)])
tube("Top_Pipe2", [(-px + 0.09, g), (-px + 0.09, HH - 0.48)] + arc(0, HH - 0.48, px - 0.09, math.pi, 0, 14) + [(px - 0.09, HH - 0.48), (px - 0.09, g)])
botL = [(-px, -g), (-px, -HH + 0.42)] + arc(-px + 0.12, -HH + 0.42, 0.12, math.pi, 1.5 * math.pi, 6) + [(-0.13, -HH + 0.3)]
tube("Bot_Pipe", botL + [])
tube("Bot_PipeR", [(-x, z) for x, z in botL])
tube("Bot_Pipe2", [(-px + 0.09, -g), (-px + 0.09, -HH + 0.5)])
tube("Bot_Pipe2R", [(px - 0.09, -g), (px - 0.09, -HH + 0.5)])
# wings: an outer loop that wraps round the wing's outer corner and runs back in toward the centre
for side, pre in ((-1, "L"), (1, "R")):
    xo = side * (wo - 0.09); xi = side * (hw + 0.07)
    for half, sz in (("T", 1), ("B", -1)):
        zend = sz * (WH - 0.24)
        c = (xo - side * 0.12, zend)
        a0 = 0 if side > 0 else math.pi
        a1 = sz * math.pi / 2 if side > 0 else math.pi - sz * math.pi / 2
        pts = [(xo, sz * g), (xo, zend)] + arc(c[0], c[1], 0.12, a0, a1, 6)[1:] + [(xi, zend + sz * 0.12)]
        tube(pre + half + "_Pipe", pts)

# ---- steel grommets at the outer corners of the centre panel ----
grommet("Top_Steel", -hw + 0.13, HH - 0.13)
g2 = grommet("Top_SteelB", hw - 0.13, HH - 0.13)
join("Top_Steel", [bpy.data.objects["Top_Steel"], g2])
grommet("Bot_Steel", -hw + 0.13, -HH + 0.13)
g3 = grommet("Bot_SteelB", hw - 0.13, -HH + 0.13)
join("Bot_Steel", [bpy.data.objects["Bot_Steel"], g3])

# ---- igniter box at the bottom of the centre panel ----
ig = box("Bot_Dark", (0.3, 0.09, 0.2), (0, -T - 0.045, -HH + 0.22), "dark")
cap = cyl("Bot_DarkCap", 0.055, 0.05, (-0.05, -T - 0.11, -HH + 0.22), "dark")
plug = box("Bot_DarkPlug", (0.07, 0.05, 0.07), (0.08, -T - 0.1, -HH + 0.22), "dark")
join("Bot_Dark", [ig, cap, plug])

# ---- origin marker ----
bpy.ops.mesh.primitive_cube_add(size=0.02, location=(0, 0, 0)); o = bpy.context.object; o.name = "Origin"; link(o, M["steel"], False)

bpy.ops.wm.save_as_mainfile(filepath=OUT + "breach-charge.blend")
bpy.ops.export_scene.fbx(filepath=OUT + "breach-charge.fbx", axis_forward='-Z', axis_up='Y',
    apply_unit_scale=True, mesh_smooth_type='FACE')

# ===== fold pose (same as BreachCharge.lua), for the stage previews =====
def ease(x): x = min(1, max(0, x)); return x * x * (3 - 2 * x)
def rot_about(axis, angle, pivot):
    return Matrix.Translation(pivot) @ Matrix.Rotation(angle, 4, axis) @ Matrix.Translation(-Vector(pivot))
def pose(panel, u):
    """Blender-frame matrix for a panel at unfold progress u (0 folded in the hand, 1 flat on the wall)."""
    tt = math.pi * (1 - ease(u / 0.5))            # top half folds behind the bottom half
    tw = math.pi * (1 - ease((u - 0.5) / 0.5))    # wings fold behind the centre
    m = Matrix.Identity(4)
    if panel[0] in "LR":
        side = -1 if panel[0] == "L" else 1
        # Roblox: CFrame.Angles(0, side*tw, 0) about x = side*W/2 -> Blender: rotation about Z by side*tw
        m = rot_about('Z', side * tw, (side * hw, 0, 0)) @ m
    if panel in ("Top", "LT", "RT"):
        # Roblox: CFrame.Angles(-tt, 0, 0) about z = -T -> Blender: rotation about X by -tt at y = +T
        m = rot_about('X', -tt, (0, T, 0)) @ m
    return m

rest = {o.name: o.matrix_world.copy() for o in bpy.data.objects if o.type == 'MESH'}
def apply(u):
    for o in bpy.data.objects:
        if o.type != 'MESH' or o.name == "Origin": continue
        p = o.name.split("_")[0]
        o.matrix_world = pose(p, u) @ rest[o.name]

scn = bpy.context.scene
scn.render.engine = 'CYCLES'; scn.cycles.samples = 32; scn.cycles.device = 'CPU'
scn.render.resolution_x, scn.render.resolution_y = 520, 700
w = bpy.data.worlds.new("W"); scn.world = w; w.use_nodes = True
w.node_tree.nodes["Background"].inputs[0].default_value = (0.85, 0.85, 0.86, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 0.7
cam = bpy.data.objects.new("Cam", bpy.data.cameras.new("Cam")); scn.collection.objects.link(cam); scn.camera = cam
cam.data.type = 'ORTHO'; cam.data.ortho_scale = 2.9
L = bpy.data.objects.new("Key", bpy.data.lights.new("Key", 'AREA')); L.data.energy = 90; L.data.size = 2
L.location = (-1.2, -2.2, 1.6); L.rotation_euler = (Vector((0, 0, 0)) - L.location).to_track_quat('-Z', 'Y').to_euler(); scn.collection.objects.link(L)
import sys
stages = [float(a) for a in sys.argv[sys.argv.index("--") + 1:]] if "--" in sys.argv else [0, 0.25, 0.5, 0.75, 1]
for i, u in enumerate(stages):
    apply(u)
    cam.location = (0.9, -3.2, 0.6)
    cam.rotation_euler = (Vector((0, 0, 0)) - cam.location).to_track_quat('-Z', 'Y').to_euler()
    scn.render.filepath = f"/tmp/bc/stage{i}.png"
    bpy.ops.render.render(write_still=True)
apply(1)
print("done", sorted(o.name for o in bpy.data.objects if o.type == 'MESH'))
