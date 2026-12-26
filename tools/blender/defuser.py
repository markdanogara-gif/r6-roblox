# The defuser: a hard carrying case with a keyboard in the bottom, a screen and wiring in the lid and a rubber aerial, the
# canvas pack its carrier has on, and the hand unit a defender clips on to disable it. Original model; what it is and how it's
# laid out follow stills of Siege (references/defuser).
# Run: python3 tools/blender/defuser.py [--fast]   (pip bpy, numpy). Writes the mesh as text to src/shared/Guns/DefuserMeshA and B.lua,
# which Guns/DefuserKit builds in game, and previews to /tmp/defuser.
#
# Metres here, Z up, whoever works at it is at -Y. No size is published: measured against the operator's helmet (0.25 m) in the
# stills the case is about 0.46 x 0.36 x 0.17 m shut. In game a metre is 3.25 studs.
# Every group is made at its own origin, the way DefuserKit poses it: Case (floor, middle), Lid (its hinge, standing straight up),
# Aerial (its pivot, straight up), Pack (middle of the side that lies against the back), Unit (middle of its underside).
import bpy, math, os, sys # (bpy first: it brings mathutils)
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from meshkit import *
W, D, H, LID = .23, .18, .115, .055 # half width, half depth, height of the bottom, height of the lid
SAND, SCUFF, BLACK, PANEL, DARK = (.74, .67, .52), (.86, .82, .72), (.05, .05, .052), (.085, .095, .092), (.13, .135, .14)
KEY, LEGEND, REDKEY = (.16, .17, .17), (.62, .66, .64), (.42, .07, .13)
TAPE, RWIRE, GWIRE, BWIRE, BOARD, BRASS = (.80, .66, .10), (.62, .08, .06), (.12, .42, .16), (.10, .16, .46), (.06, .21, .15), (.68, .59, .42)
CANVAS, CSEAM, STRAP, CWIRE = (.60, .60, .55), (.44, .44, .40), (.22, .23, .21), (.80, .80, .76)
NAMES = ("Case", "Lid", "Aerial", "Pack", "Unit", "Leds")
start(*NAMES)

# rings of a rounded rectangle, one above the other: (half width, half depth, corner radius, z, colour of the band above it)
def loft(rings, g, n=5, at=(0, 0, 0), M=None, shut=(False, False), wear=0):
    at, M = V(at), M or Matrix.Identity(3); vs, fs, cs = [], [], []; k = 4 * (n + 1)
    for hw, hd, r, z, _ in rings:
        for q, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for i in range(n + 1):
                a = (q + i / n) * math.pi / 2
                vs.append(at + M @ V((sx * (hw - r) + r * math.cos(a), sy * (hd - r) + r * math.sin(a), z)))
    for j in range(len(rings) - 1):
        up = 1 if rings[j][3] <= rings[j + 1][3] else 1
        for i in range(k):
            f = (j * k + i, j * k + (i + 1) % k, j * k + k + (i + 1) % k, j * k + k + i)[::up]; fs.append(f)
            p = sum((vs[q] for q in f), V((0, 0, 0))) / 4; c = rings[j][4]
            cs.append(SCUFF if wear and c == SAND and n3(p, 23) + .5 * n3(p, 61) > .62 - wear * .3 else c)
    if shut[0]: fs.append(tuple(reversed(range(k)))); cs.append(rings[0][4])
    if shut[1]: o = len(vs) - k; fs.append(tuple(range(o, o + k))); cs.append(rings[-1][4])
    add(g, vs, fs, cs)
# a key: a small block that narrows to its top, no underside
def key(x, y, z, w, d, h, col, g="Case", M=None, leg=None):
    M = M or Matrix.Identity(3); c = V((x, y, z)); t = .72
    vs = [c + M @ V((sx * w / 2 * k, sy * d / 2 * k, q)) for k, q in ((1, 0), (t, h)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    add(g, vs, [(0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7), (4, 5, 6, 7)], col)
    if leg: # what's printed on it
        a = [c + M @ V((-w * .20 + dx * w * leg, d * .02 + dy * d * .26, h + .0004)) for dx, dy in ((0, 0), (.34, 0), (.34, 1), (0, 1))]
        add(g, a, [(0, 1, 2, 3)], LEGEND, 0)
def sheet(g, c, w, h, col, M, dirt=0): # a flat label
    c = V(c); add(g, [c + M @ V((sx * w / 2, sy * h / 2, 0)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))], [(0, 1, 2, 3)], col, dirt)

# ===== the bottom of the case =====
wall = .013
loft([(W - .018, D - .018, .020, 0, SAND), (W - .006, D - .006, .026, .010, SAND), (W - .004, D - .004, .027, .070, SAND), (W, D, .03, .078, SAND), (W, D, .03, .098, SAND),
      (W - .002, D - .002, .03, H - .004, SAND), (W - .005, D - .005, .027, H, SAND), (W - .008, D - .008, .025, H, BLACK), (W - .012, D - .012, .022, H - .003, SAND), (W - wall, D - wall, .02, H - .006, SAND), (W - wall, D - wall, .02, H - .022, PANEL)],
     "Case", 6, shut=(True, True), wear=1)
for x in (-.155, -.052, .052, .155): # ribs down the front and back
    for sg in (-1, 1): box((x, sg * (D - .003), .040), (.018, .010, .058), SAND, g="Case", ch=.003)
for sx in (-1, 1): # and the sides
    for y in (-.09, 0, .09): box((sx * (W - .003), y, .040), (.010, .018, .058), SAND, g="Case", ch=.003)
# the carrying handle, folded down on the front, and two catches, flipped open
tube([(-.062, -D - .002, .088), (-.062, -D - .014, .078), (-.052, -D - .017, .055), (.052, -D - .017, .055), (.062, -D - .014, .078), (.062, -D - .002, .088)], .0065, BLACK, 7, "Case", 14)
for x in (-.118, .118):
    box((x, -D - .004, .088), (.038, .010, .030), DARK, g="Case", ch=.002)
    box((x, -D - .014, .066), (.034, .007, .034), DARK, Matrix.Rotation(math.radians(24), 3, 'X'), "Case", .002)
    tube([(x - .017, -D - .009, .083), (x + .017, -D - .009, .083)], .0035, STEEL, 6, "Case")
for x in (-.105, .105): # hinges, the case's half
    box((x, D + .002, H - .010), (.044, .012, .020), STEEL, g="Case", ch=.0015); tube([(x - .022, D + .003, H + .001), (x + .022, D + .003, H + .001)], .0055, STEEL, 8, "Case")

# the keyboard: a tray, five rows, a space bar; keypad and switches to its right
z0 = H - .022
box((-.036, -.030, z0 + .003), (.350, .176, .010), (.065, .085, .078), g="Case", ch=.0025)
kz, pitch = z0 + .008, .0232
rows = [(0, [1] * 14), (0, [1.5] + [1] * 12 + [.5]), (0, [1.8] + [1] * 11 + [1.2]), (0, [2.3] + [1] * 10 + [1.7]), (0, [1.4, 1.2, 1.3, 6.2, 1.3, 1.2, 1.4])]
for r, (_, ws) in enumerate(rows):
    x = -.036 - 7 * pitch; y = .030 - r * .0265
    for i, w in enumerate(ws):
        w *= pitch; edge = i in (0, len(ws) - 1)
        key(x + w / 2, y, kz, w * .88, .0225, .0065, KEY if not edge else DARK, leg=None if w > 4 * pitch else .5 + .5 * ((i * 7 + r * 3) % 4) / 3)
        x += w
for i in range(14): # function keys, thinner; the last one is red
    key(-.036 - 6.5 * pitch + i * pitch, .0505, kz, pitch * .86, .0125, .005, REDKEY if i == 13 else DARK, leg=.7)
box((.176, -.045, z0 + .004), (.062, .150, .012), DARK, g="Case", ch=.002) # the side panel
for r in range(4):
    for c in range(3): key(.160 + c * .016, -.012 - r * .0165, z0 + .010, .0135, .0135, .005, (.30, .31, .30), leg=.8)
for i, c in enumerate(((.50, .09, .07), (.62, .50, .12), (.14, .40, .18))): lathe((.160 + i * .016, -.098, z0 + .010), [(.0055, 0, STEEL), (.0055, .002, STEEL), (.0042, .003, c), (.0042, .007, c)], 8, "Case")
box((-.036, .100, z0 + .006), (.300, .055, .014), PANEL, g="Case", ch=.002) # battery and radio behind the keys, taped down
for x, w in ((-.135, .062), (-.036, .10)): box((x, .100, z0 + .020), (w, .042, .018), BOARD if w < .08 else (.20, .19, .17), g="Case", ch=.002)
for x in (-.155, .03): box((x, .100, z0 + .021), (.020, .060, .020), TAPE, g="Case", ch=.001)
for q, c in enumerate((RWIRE, BLACK, GWIRE)): tube([(.055, .088 + q * .009, z0 + .016), (.085, .080 + q * .013, z0 + .028), (.120, .095 + q * .007, z0 + .017), (.150, .060 + q * .010, z0 + .020), (.176, .035, z0 + .010)], .0026, c, 5, "Case", 14, .2)
# the aerial's socket
AX, AY, AZ = .186, .110, H - .004
lathe((AX, AY, z0), [(.017, 0, STEEL), (.017, .006, STEEL), (.012, .008, STEEL), (.012, .016, STEEL)], 12, "Case")

# ===== the lid, standing straight up on its hinge: its inside looks at -Y =====
L0 = Matrix(((1, 0, 0), (0, 0, 1), (0, 1, 0))) # (x, along the lid, depth) -> here; depth 0 = the rim (y = 0 is the hinge line), the outside towards +Y
def lid(x, u, d): return V((x, d, u))
M = Matrix(((1, 0, 0), (0, 0, 1), (0, 1, 0)))
rings = [(W - .005, D - .005, .027, 0, SAND), (W, D, .03, .004, SAND), (W, D, .03, .020, SAND), (W - .004, D - .004, .027, .026, SAND), (W - .006, D - .006, .026, LID - .010, SAND), (W - .018, D - .018, .020, LID, SAND)]
loft(rings, "Lid", 6, (0, 0, D), M, (False, True), 1)
loft([(W - .005, D - .005, .027, 0, BLACK), (W - .010, D - .010, .024, 0, SAND), (W - wall, D - wall, .02, .004, SAND), (W - wall, D - wall, .02, .012, PANEL)], "Lid", 6, (0, 0, D), M, (False, True))
for G in (groups["Lid"],): G["f"] = [tuple(reversed(f)) for f in G["f"]] # (that turn mirrors them)
for x in (-.155, -.052, .052, .155): box((x, LID - .001, D), (.018, .010, .24), SAND, g="Lid", ch=.003)
for x in (-.118, .118): box((x, .012, 2 * D + .002), (.038, .018, .010), DARK, g="Lid", ch=.002)
for x in (-.105, .105): box((x, .006, .008), (.040, .010, .022), STEEL, g="Lid", ch=.0015)
yi = .012 # the panel inside, looking at -Y
F = Matrix(((1, 0, 0), (0, 0, -1), (0, 1, 0))) # labels on it: x, up, out towards -Y
box((-.045, yi - .003, .200), (.316, .010, .232), (.075, .078, .08), g="Lid", ch=.003) # the screen's frame; the screen itself is DefuserKit's
box((-.045, yi - .008, .322), (.300, .006, .018), DARK, g="Lid", ch=.0015)
for i in range(30): sheet("Lid", (-.183 + i * .0095, yi - .0113, .322), .006, .010, (.70, .70, .66) if i < 21 else RWIRE, F)
for q in ((-.195, .092), (.105, .092), (-.195, .308), (.105, .308)): lathe((q[0], yi - .008, q[1]), [(.0045, 0, STEEL), (.0045, .0025, STEEL), (.002, .003, STEEL)], 8, "Lid", Matrix.Rotation(math.pi / 2, 3, 'X'))
# to its right a circuit board, a relay block, a warning label
box((.163, yi - .002, .245), (.082, .008, .150), BOARD, g="Lid", ch=.0015)
for x, z, w, h, d, c in ((.148, .295, .034, .030, .012, BLACK), (.184, .297, .022, .034, .010, BWIRE), (.150, .252, .040, .026, .010, (.17, .17, .18)), (.185, .250, .018, .018, .016, BRASS), (.150, .214, .030, .022, .012, BWIRE), (.184, .212, .020, .036, .010, BLACK)):
    box((x, yi - .006 - d / 2, z), (w, d, h), c, g="Lid", ch=.0012)
for i in range(6): box((.133 + i * .006, yi - .0205, .295), (.0025, .003, .020), STEEL, g="Lid", ch=.0005)
sheet("Lid", (.163, yi - .0065, .140), .070, .042, TAPE, F, .4); sheet("Lid", (.163, yi - .007, .140), .064, .036, BLACK, F, 0)
a = [V((.143 + dx, yi - .0075, .128 + dz)) for dx, dz in ((0, 0), (.026, 0), (.013, .023))]; add("Lid", a, [(0, 1, 2)], TAPE, 0)
for i in range(3): sheet("Lid", (.184, yi - .0075, .150 - i * .009), .018, .0035, LEGEND, F)
# loose wires along the bottom of it, held with yellow tape, and up to the board
for q, (c, dz) in enumerate(((RWIRE, 0), (RWIRE, .009), (BLACK, .005), (GWIRE, .013))):
    tube([(-.205, yi - .010, .150 - q * .012), (-.200, yi - .016, .080 + dz), (-.150, yi - .016, .050 + dz), (-.080, yi - .014, .046 + dz), (0, yi - .018, .054 + dz * .6), (.070, yi - .014, .046 + dz), (.120, yi - .018, .056 + dz), (.140 + q * .012, yi - .020, .110), (.140 + q * .012, yi - .014, .168)], .0024, c, 5, "Lid", 30, .2)
for x in (-.112, .062): box((x, yi - .014, .052), (.030, .012, .026), TAPE, Matrix.Rotation(math.radians(4 if x < 0 else -6), 3, 'Y'), "Lid", .001)
for i in range(4): box((-.10 + i * .028, yi - .001, .072), (.012, .006, .010), (.24, .24, .24), g="Lid", ch=.001)

# ===== the aerial =====
lathe((0, 0, 0), [(.009, -.008, STEEL), (.010, -.004, STEEL), (.010, .022, STEEL), (.0085, .025, BLACK), (.0088, .030, BLACK), (.0078, .135, BLACK), (.0072, .232, BLACK), (.0055, .240, BLACK), (.001, .242, BLACK)], 12, "Aerial")
for z in (.040, .048, .056): lathe((0, 0, z), [(.0088, -.002, DARK), (.0100, 0, DARK), (.0088, .002, DARK)], 12, "Aerial")

# ===== lit up: three lamps by the keys, two on the board (own colour, set in game) =====
for i in range(3): box((.160 + i * .016, .022, z0 + .012), (.007, .005, .004), (1, 1, 1), g="Leds", ch=.0008)

# ===== the pack: +Y is away from the back. Canvas, a flap, side pockets, cable on the left, two whip aerials =====
def soft(c, hw, hd, hh, r, col, g="Pack", puff=.012): # a stuffed bag: hw x hd across, hh up
    c = V(c); hs = [(-1, .80), (-.93, .93), (-.6, 1), (0, 1.03), (.55, 1), (.88, .92), (1, .74)]
    vs, fs, cs = [], [], []; n = 5; k = 4 * (n + 1)
    for h, s in hs:
        for q, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
            for i in range(n + 1):
                a = (q + i / n) * math.pi / 2; p = V((sx * (hw * s - r) + r * math.cos(a), sy * (hd * s - r) + r * math.sin(a), h * hh))
                p += V((p.x, p.y, 0)).normalized() * puff * n3(p + c, 11); vs.append(c + p)
    for j in range(len(hs) - 1):
        for i in range(k): fs.append((j * k + i, j * k + (i + 1) % k, j * k + k + (i + 1) % k, j * k + k + i)); cs.append(col)
    o = len(vs) - k; fs += [tuple(reversed(range(k))), tuple(range(o, o + k))]; cs += [col, col]; add(g, vs, fs, cs)
soft((0, .085, .005), .155, .085, .215, .045, CANVAS)
soft((0, .178, -.055), .115, .030, .110, .025, CANVAS, puff=.006)
for sg in (-1, 1): soft((sg * .165, .080, -.075), .028, .055, .105, .022, CSEAM, puff=.006)
soft((0, .098, .172), .150, .098, .050, .040, CSEAM, puff=.006) # the flap
for x in (-.07, .07):
    bar((x, .196, .165), (x, .205, .05), .022, .004, .001, STRAP, V((0, 1, 0)), .3, -2, "Pack"); box((x, .206, .075), (.030, .010, .022), BLACK, g="Pack", ch=.002)
for sg in (-1, 1): # shoulder straps, over to the front of the wearer
    tube([(sg * .085, .02, .195), (sg * .095, -.03, .235), (sg * .100, -.10, .215)], .011, STRAP, 6, "Pack", 6)
for q, c in enumerate((CWIRE, TAPE, CWIRE, (.10, .10, .10), GWIRE)): # cable, coiled and hung off the side
    R = .085 + .006 * (q % 3); pts = []
    for i in range(15): a = 2 * math.pi * i / 14; pts.append((-.198 - .008 * q + .004 * math.sin(a * 2 + q), .085 + R * .80 * math.sin(a), -.02 + R * 1.25 * math.cos(a) - .006 * q))
    tube(pts, .0045, c, 5, "Pack", dirt=.3)
box((-.205, .085, .085), (.060, .024, .016), STRAP, g="Pack", ch=.002)
for x, y, tx in ((.135, .06, .06), (.110, .12, -.02)):
    lathe((x, y, .19), [(.007, 0, BLACK), (.007, .035, BLACK), (.003, .04, BLACK)], 7, "Pack"); tube([(x, y, .22), (x + tx * .3, y + .01, .34), (x + tx, y + .03, .47)], .0021, BLACK, 5, "Pack", 6)

# ===== the hand unit: rubber edged, a screen on top of a few keys, a stub aerial, a lead with a clip =====
loft([(.044, .084, .012, 0, BLACK), (.048, .088, .014, .005, BLACK), (.048, .088, .014, .024, BLACK), (.044, .084, .012, .029, DARK), (.040, .080, .010, .029, DARK)], "Unit", 3, shut=(True, True))
for r in range(3):
    for c in range(4): key(-.024 + c * .016, -.018 - r * .017, .029, .013, .012, .004, (.33, .34, .33), "Unit", leg=.7)
lathe((.032, .084, .015), [(.007, 0, BLACK), (.006, .05, BLACK), (.003, .054, BLACK)], 8, "Unit", Matrix.Rotation(-math.pi / 2, 3, 'X'))
tube([(-.030, .086, .014), (-.034, .115, .016), (-.075, .125, .020), (-.095, .085, .020), (-.100, .035, .018)], .0035, RWIRE, 6, "Unit", 14)
box((-.101, .020, .016), (.012, .034, .012), BRASS, g="Unit", ch=.002)

# apart from one another while the shadows are worked out, so none falls on another piece
APART = {"Case": V((0, 0, 0)), "Leds": V((0, 0, 0)), "Lid": V((0, 0, 2)), "Aerial": V((2, 0, 1)), "Pack": V((4, 0, 1)), "Unit": V((-2, 0, .0))}
for k, o in APART.items(): groups[k]["v"] = [v + o for v in groups[k]["v"]]
final = shade(("Case", "Lid", "Aerial", "Pack", "Unit"), ("Leds",), .25)
final = {k: ([(p - APART[k], c) for p, c in out], tris) for k, (out, tris) in final.items()}
for k, names in (("A", ("Case", "Aerial", "Leds")), ("B", ("Lid", "Pack", "Unit"))): # (a script can't hold more than 200,000 characters)
    write(os.path.join(HERE, '../../src/shared/Guns/DefuserMesh%s.lua' % k), [(n, *final[n]) for n in names], k == "A",
        "Made by tools/blender/defuser.py: the defuser's mesh as text (don't edit by hand). DefuserKit builds it.", lambda p: (p.x, p.z, -p.y))
if "--fast" in sys.argv: sys.exit()


os.makedirs("/tmp/defuser", exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
T, R = Matrix.Translation, Matrix.Rotation
POSE = {"Case": [T((0, 0, 0))], "Leds": [T((0, 0, 0))], "Lid": [T((0, D, H)) @ R(math.radians(-14), 4, 'X')], "Aerial": [T((AX, AY, AZ)) @ R(math.radians(8), 4, 'Y')],
    "Pack": [T((.75, .15, .24)) @ R(math.radians(180), 4, 'Z')], "Unit": [T((-.45, -.05, 0))]}
for name, (out, tris) in final.items():
    me = bpy.data.meshes.new(name); me.from_pydata([p for p, _ in out], [], tris); me.update()
    ca = me.color_attributes.new("Col", 'BYTE_COLOR', 'POINT')
    for i, (_, c) in enumerate(out): ca.data[i].color_srgb = (*c, 1)
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]; at = nt.nodes.new("ShaderNodeVertexColor"); at.layer_name = "Col"
    nt.links.new(at.outputs[0], b.inputs["Base Color"]); b.inputs["Roughness"].default_value = .55; m.use_backface_culling = True; me.materials.append(m)
    for M_ in POSE[name]: ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob); ob.matrix_world = M_
bpy.ops.mesh.primitive_plane_add(size=6)
w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.5, .5, .55, 1)
def light(p, e, size):
    l = bpy.data.lights.new("L", 'AREA'); l.energy = e; l.size = size; o = bpy.data.objects.new("L", l); o.location = p; o.rotation_euler = (-V(p)).to_track_quat('-Z', 'Y').to_euler(); sc.collection.objects.link(o)
light((-1.2, -1.4, 1.8), 30, .8); light((1.6, -.4, 1.2), 12, 1)
cam = bpy.data.cameras.new("C"); co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co); sc.camera = co
sc.render.engine = 'CYCLES'; sc.cycles.samples = 16; sc.cycles.use_denoising = False; sc.render.resolution_x, sc.render.resolution_y = 900, 640; sc.view_settings.view_transform = 'Standard'
for i, (p, t, lens) in enumerate((((-.02, -.55, .68), (0, .05, .13), 32), ((-.9, -.9, .55), (0, .02, .13), 50), ((1.4, 1.3, .7), (.35, .1, .15), 40), ((1.6, -1.1, .6), (.75, .15, .24), 50), ((-.5, -.5, .35), (-.45, -.03, 0), 50))):
    co.location = p; cam.lens = lens; co.rotation_euler = (V(t) - V(p)).to_track_quat('-Z', 'Y').to_euler(); sc.render.filepath = "/tmp/defuser/v%d.png" % i; bpy.ops.render.render(write_still=True)
