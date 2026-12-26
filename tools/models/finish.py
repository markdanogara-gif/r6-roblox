# The guns' finish: materials with layered wear, drawn details (seams, stamped marks, screw slots) that become real relief,
# hidden faces thrown away, more picture where the first-person camera looks, and four baked pictures:
# colour, roughness + metal, and a normal map with the rounded edges, scratches and grain the mesh is too coarse for.
# guns.py and siege.py use this after kit.py; hands.py and operators.py don't.
import bpy, bmesh, math, os, numpy as np
from mathutils import Vector, Matrix
from mathutils.bvhtree import BVHTree
from PIL import Image, ImageDraw, ImageFont, ImageFilter
import kit
from kit import hexrgb, MATS, WORK

# ===== drawings on the sides and top, in studs =====
# rows of one picture: left side, right side, top. (z, y) for the sides, (z, x) for the top.
PPU = 400
ZR = (-3.3, 1.55); YR = (-1.05, 1.15); XR = (-.35, .35)
W = int((ZR[1] - ZR[0]) * PPU); HY = int((YR[1] - YR[0]) * PPU); HX = int((XR[1] - XR[0]) * PPU); H = 2 * HY + HX
FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
class Art:
    def __init__(s): s.clear()
    def clear(s):
        s.paint = Image.new('RGB', (W, H)); s.alpha = Image.new('L', (W, H)); s.relief = Image.new('L', (W, H), 128); s.depth = Image.new('L', (W, H))
        s.used = False
    # d = how high it stands out (+) or is cut in (-), -1 to 1 = 0.02 studs; x = only on surfaces at least this far out (height for the top)
    def _px(s, row, z, y):
        u = (z - ZR[0]) * PPU
        if row == 'T': return u, 2 * HY + (y - XR[0]) * PPU
        return u, (0 if row == 'L' else HY) + (YR[1] - y) * PPU
    def _rows(s, side): return {'L': 'L', 'R': 'R', 'LR': 'LR', 'T': 'T'}[side]
    def _do(s, side, fn, d, paint, x):
        s.used = True
        for row in s._rows(side):
            m = Image.new('L', (W, H)); fn(ImageDraw.Draw(m), m, row); bb = m.getbbox()
            if not bb: continue
            if d: s.relief.paste(int(128 + 127 * max(-1, min(1, d))), (0, 0), m)
            if paint: s.paint.paste(tuple(int(paint[i:i + 2], 16) for i in (0, 2, 4)), (0, 0), m); s.alpha.paste(255, (0, 0), m)
            dm = m.filter(ImageFilter.MaxFilter(9)).point(lambda v: 255 if v > 8 else 0); s.depth.paste(int(max(0, min(1, x / (1 if row == 'T' else .5))) * 255), (0, 0), dm)
    def line(s, side, pts, w=.008, d=-.6, paint=None, x=0, closed=False):
        def fn(dr, m, row):
            p = [s._px(row, *q) for q in pts]; p = p + [p[0]] if closed else p; k = max(1, round(w * PPU))
            dr.line(p, 255, k, 'curve')
        s._do(side, fn, d, paint, x)
    def poly(s, side, pts, d=-.6, paint=None, x=0): s._do(side, lambda dr, m, row: dr.polygon([s._px(row, *q) for q in pts], 255), d, paint, x)
    def disc(s, side, z, y, r, d=-.6, paint=None, x=0):
        def fn(dr, m, row): a, b = s._px(row, z, y); k = r * PPU; dr.ellipse((a - k, b - k, a + k, b + k), 255)
        s._do(side, fn, d, paint, x)
    def ring(s, side, z, y, r, w=.006, d=-.6, x=0): s.line(side, [(z + r * math.cos(a * .2618), y + r * math.sin(a * .2618)) for a in range(25)], w, d, None, x)
    def screw(s, side, z, y, r=.02, kind='slot', ang=20, x=0): # a seated screw: ring round it, slot or hex in it
        s.ring(side, z, y, r * 1.12, .006, -.7, x)
        if kind == 'slot': c, q = math.cos(math.radians(ang)) * r * .8, math.sin(math.radians(ang)) * r * .8; s.line(side, [(z - c, y - q), (z + c, y + q)], .008, -.9, None, x)
        else: s.poly(side, [(z + r * .55 * math.cos(math.radians(60 * i + ang)), y + r * .55 * math.sin(math.radians(60 * i + ang))) for i in range(6)], -1, None, x)
    def text(s, side, t, z, y, h=.03, d=-.5, paint=None, x=0, ang=0): # centred, reads the right way round from that side
        h = max(h, .025); d *= .55 # smaller than this the picture can't hold it
        f = ImageFont.truetype(FONT, max(6, int(h * PPU * 1.35)))
        def fn(dr, m, row):
            b = f.getbbox(t); i = Image.new('L', (b[2] - b[0] + 4, b[3] - b[1] + 4)); ImageDraw.Draw(i).text((2 - b[0], 2 - b[1]), t, 255, f)
            if row == 'R': i = i.transpose(Image.FLIP_LEFT_RIGHT)
            if row == 'T': i = i.transpose(Image.ROTATE_270).transpose(Image.FLIP_LEFT_RIGHT)
            if ang: i = i.rotate(ang if row != 'R' else -ang, expand=True)
            a, c = s._px(row, z, y); m.paste(i, (int(a - i.width / 2), int(c - i.height / 2)))
        s._do(side, fn, d, paint, x)
    def dots(s, side, pts, pitch=.022, r=.006, d=.5, x=0): # stippling or checkering inside an outline
        def fn(dr, m, row):
            p = [s._px(row, *q) for q in pts]; area = Image.new('L', (W, H)); ImageDraw.Draw(area).polygon(p, 255); k, n = pitch * PPU, r * PPU
            x0, x1 = min(q[0] for q in p), max(q[0] for q in p); y0, y1 = min(q[1] for q in p), max(q[1] for q in p); j = 0; yy = y0
            while yy < y1:
                xx = x0 + (k / 2 if j % 2 else 0)
                while xx < x1: dr.ellipse((xx - n, yy - n, xx + n, yy + n), 255); xx += k
                yy += k * .87; j += 1
            m.paste(0, (0, 0), area.point(lambda v: 255 - v))
        s._do(side, fn, d, None, x)
    def save(s):
        g = s.relief.filter(ImageFilter.GaussianBlur(1.1)); Image.merge('RGB', (s.alpha, g, s.depth)).save(f'{WORK}/art-m.png'); s.paint.save(f'{WORK}/art-p.png')
ART = Art()

# ===== materials =====
# rough / metal; wear = how much bare edge shows; edge = what is under the finish; grain = colour speckle; bump = depth of the
# surface's own texture (cast, moulded or blasted) at bscale; scratch, dust, smudge = how much of each; brush = lines from machining along the gun
def mat(name, color, rough=.5, metal=0, wear=.5, edge=None, camo=None, cscale=2.2, grain=.06, gscale=60, bump=.15, bscale=90, scratch=.4, dust=.18, smudge=.16, brush=0, dirt=.6, glow=0, radius=.011, weave=0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; N, L = nt.nodes, nt.links; N.clear()
    def node(t, **k):
        n = N.new(t)
        for a, v in k.items(): setattr(n, a, v)
        return n
    def op(o, a, b=None, clamp=False, c=None):
        n = node('ShaderNodeMath', operation=o, use_clamp=clamp)
        for i, v in enumerate((a, b, c)):
            if v is None: continue
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            else: L.new(v, n.inputs[i])
        return n.outputs[0]
    def ramp(v, lo, hi): return op('MULTIPLY', op('SUBTRACT', v, lo), 1 / (hi - lo), True)
    def mix(f, a, b, blend='MIX'):
        n = node('ShaderNodeMix', data_type='RGBA', blend_type=blend)
        for i, v in ((0, f), (6, a), (7, b)):
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            elif isinstance(v, (list, tuple)): n.inputs[i].default_value = (*v[:3], 1)
            else: L.new(v, n.inputs[i])
        return n.outputs[2]
    def vec(scale=(1, 1, 1), rot=(0, 0, 0), off=0):
        n = node('ShaderNodeMapping'); L.new(co, n.inputs[0]); n.inputs['Scale'].default_value = scale; n.inputs['Rotation'].default_value = [math.radians(a) for a in rot]; n.inputs['Location'].default_value = (off, off * 1.7, -off); return n.outputs[0]
    def noise(scale, detail=3, r=.55, off=0, v=None):
        n = node('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = detail; n.inputs['Roughness'].default_value = r
        L.new(v if v is not None else vec(off=off), n.inputs['Vector']); return n.outputs[0]
    def grey(v):
        n = node('ShaderNodeCombineColor')
        for i in range(3): L.new(v, n.inputs[i])
        return n.outputs[0]
    geo = node('ShaderNodeNewGeometry'); co = geo.outputs['Position']; tn = geo.outputs['True Normal']
    # --- the drawings
    p = node('ShaderNodeSeparateXYZ'); L.new(co, p.inputs[0]); nn = node('ShaderNodeSeparateXYZ'); L.new(tn, nn.inputs[0])
    x, y, z = p.outputs; nx, ny = nn.outputs[0], nn.outputs[1]
    right, top = op('GREATER_THAN', nx, 0), op('GREATER_THAN', ny, .75)
    onside = op('GREATER_THAN', op('ABSOLUTE', nx), .75); use = op('MAXIMUM', onside, top)
    ys = op('ADD', op('MULTIPLY', op('SUBTRACT', YR[1], y), PPU), op('MULTIPLY', right, HY)); yt = op('ADD', op('MULTIPLY', op('SUBTRACT', x, XR[0]), PPU), 2 * HY)
    row = op('ADD', op('MULTIPLY', ys, op('SUBTRACT', 1, top)), op('MULTIPLY', yt, top))
    uv = node('ShaderNodeCombineXYZ'); L.new(op('MULTIPLY', op('SUBTRACT', z, ZR[0]), PPU / W), uv.inputs[0]); L.new(op('SUBTRACT', 1, op('DIVIDE', row, H)), uv.inputs[1])
    def art(f):
        if not os.path.exists(f'{WORK}/{f}'): Image.new('RGB', (W, H)).save(f'{WORK}/{f}') # nothing drawn
        t = node('ShaderNodeTexImage', extension='CLIP', interpolation='Linear'); t.image = bpy.data.images.get(f) or bpy.data.images.load(f'{WORK}/{f}'); L.new(uv.outputs[0], t.inputs[0])
        if f == 'art-m.png': t.image.colorspace_settings.name = 'Non-Color'
        return t
    am = node('ShaderNodeSeparateColor'); L.new(art('art-m.png').outputs[0], am.inputs[0]); ink = art('art-p.png').outputs[0]
    out_ = op('ADD', op('MULTIPLY', op('MULTIPLY', op('ABSOLUTE', x), 2), op('SUBTRACT', 1, top)), op('MULTIPLY', y, top))
    use = op('MULTIPLY', use, op('GREATER_THAN', op('ADD', out_, .012), am.outputs[2]))
    use = op('MULTIPLY', use, op('MAXIMUM', op('SUBTRACT', 1, top), op('LESS_THAN', y, op('ADD', am.outputs[2], .03)))) # what's drawn on top is for that height only
    painted = op('MULTIPLY', am.outputs[0], use)
    cutin = op('MULTIPLY', op('SUBTRACT', am.outputs[1], .502), op('MULTIPLY', use, 2)) # -1..1
    # --- colour
    base = hexrgb(color); col = base
    for i, c in enumerate(camo or []):
        f = op('MULTIPLY', op('SUBTRACT', noise(cscale * (1 + .25 * i), 4, .6, 7.3 * (i + 1)), .53 + .02 * i), 40, True); col = mix(f, col, hexrgb(c))
    tone = op('ADD', .84, op('MULTIPLY', noise(4, 4, .6), .32)); fine = op('ADD', 1 - grain, op('MULTIPLY', noise(gscale, 2, .7), 2 * grain))
    k = op('MULTIPLY', tone, fine)
    if weave: w = node('ShaderNodeSeparateXYZ'); L.new(vec((1, 1, 1)), w.inputs[0]); weft = op('SINE', op('MULTIPLY', op('ADD', w.outputs[1], op('MULTIPLY', w.outputs[2], .22)), weave * 6.283)); k = op('MULTIPLY', k, op('ADD', .92, op('MULTIPLY', weft, .1)))
    c = mix(1.0, col, grey(k), 'MULTIPLY')
    def ao(d, inside=False):
        a = node('ShaderNodeAmbientOcclusion', samples=6, inside=inside); a.inputs['Distance'].default_value = d; return a.outputs['AO']
    wide, near = ao(.30), ao(.045)
    ridge = ramp(op('SUBTRACT', 1, ao(.011, True)), .16, .6) # 1 along sharp outside edges
    ridge = op('MULTIPLY', ridge, ramp(near, .45, .85)) # and never where two parts meet
    blot = noise(17, 5, .72, 3.1)
    bare = op('MULTIPLY', op('MULTIPLY', ridge, ramp(blot, .56 - .14 * wear, .66 - .1 * wear)), min(1, wear * 1.35))
    # scratches: long thin streaks in three directions, only in patches
    sc = raw = None
    if scratch:
        patch = ramp(noise(3.1, 3, .6, 9.7), .47, .66)
        for i, (r, s) in enumerate((((25, 0, 0), 60), ((-38, 12, 0), 75), ((80, 0, 20), 66))):
            v = ramp(noise(1, 1, .3, 0, vec((s, s, 1.6), r, 4.1 * i + 2)), .735, .775); sc = v if sc is None else op('MAXIMUM', sc, v)
        raw = op('MULTIPLY', op('MULTIPLY', sc, patch), scratch); sc = op('MULTIPLY', raw, ramp(near, .6, .95))
        bare = op('MAXIMUM', bare, op('MULTIPLY', sc, .75))
    ec = hexrgb(edge) if edge else [min(1, q * 2.4 + .04) for q in base]
    c = mix(op('MULTIPLY', ridge, .13 if not glow else 0), c, ec) # the finish is thin on every edge
    c = mix(bare, c, ec)
    c = mix(op('MULTIPLY', op('MAXIMUM', op('MULTIPLY', cutin, -1), 0, True), .55), c, (.004, .004, .004)) # dirt sits in what's cut in
    c = mix(op('MULTIPLY', op('MULTIPLY', painted, ramp(noise(45, 3, .7, 5.5), .28, .4)), .92), c, ink)
    c = mix(op('MULTIPLY', op('MULTIPLY', op('SUBTRACT', 1, wide), ramp(noise(9, 4, .7, 6.2), .35, .7)), dust), c, hexrgb('6f6d69')) # dust in the sheltered corners
    shade = op('MULTIPLY', op('ADD', 1 - dirt, op('MULTIPLY', op('POWER', near, 1.2), dirt)), op('ADD', 1 - dirt * .75, op('MULTIPLY', wide, dirt * .75)))
    c = mix(1.0, c, grey(shade), 'MULTIPLY')
    if glow: c = mix(1.0, base, base)
    em = node('ShaderNodeEmission', name='COLOUR'); L.new(c, em.inputs[0])
    # --- roughness (red), metal (green)
    rn = op('ADD', rough - smudge / 2, op('MULTIPLY', noise(7, 6, .75, 1.7), smudge)); rn = op('ADD', rn, op('MULTIPLY', op('SUBTRACT', noise(50, 2, .6, 8.8), .5), .10))
    rn = op('SUBTRACT', rn, op('MULTIPLY', op('MAXIMUM', bare, op('MULTIPLY', ridge, .35)), .22 if metal else .12)); rn = op('ADD', rn, op('MULTIPLY', op('SUBTRACT', 1, near), .2), True)
    cc = node('ShaderNodeCombineColor'); L.new(rn, cc.inputs[0]); L.new(op('ADD', metal, op('MULTIPLY', bare, (1 - metal) if metal else 0), True), cc.inputs[1])
    e2 = node('ShaderNodeEmission', name='SURFACE'); L.new(cc.outputs[0], e2.inputs[0])
    # --- relief
    bev = node('ShaderNodeBevel', samples=8); bev.inputs['Radius'].default_value = radius
    h = op('MULTIPLY', op('SUBTRACT', noise(bscale, 2, .5, 2.2), .5), bump * .0028)
    if brush: h = op('ADD', h, op('MULTIPLY', op('SUBTRACT', noise(1, 2, .5, 0, vec((190, 190, 5))), .5), brush * .004))
    if weave: h = op('ADD', h, op('MULTIPLY', weft, .002))
    h = op('ADD', h, op('MULTIPLY', cutin, .0065))
    if raw is not None: h = op('SUBTRACT', h, op('MULTIPLY', raw, .0012)) # (no occlusion in here: relief is worked out three times a sample)
    b = node('ShaderNodeBump'); b.inputs['Strength'].default_value = 1; b.inputs['Distance'].default_value = 1; L.new(h, b.inputs['Height']); L.new(bev.outputs[0], b.inputs['Normal'])
    df = node('ShaderNodeBsdfDiffuse', name='NORMAL'); L.new(b.outputs[0], df.inputs['Normal'])
    out = node('ShaderNodeOutputMaterial', name='OUT'); L.new(em.outputs[0], out.inputs[0])
    node('ShaderNodeTexImage', name='BAKE')
    MATS[name] = m
    return m

# ===== throw away what can never be seen, and give the rest its share of the picture =====
# Sights, muzzle devices and foregrips come off in the game (Guns/AttachCuts sorts out the closed shapes that lie wholly inside these
# boxes), so what they cover has to stay. Keep this the same as the list there.
CUTS = {
    'Ridgeback': {'Optic': [((-0.3, 0.495, -0.6), (0.3, 0.9, 0.0))], 'Irons': [((-0.3, 0.49, -1.96), (0.3, 0.6, -1.78))], 'Barrel': [((-0.3, 0.1, -3.0), (0.3, 0.5, -2.38))], 'Grip': [((-0.3, 0.05, -1.95), (0.3, 0.18, -1.73))]},
    'Hornet': {'Optic': [((-0.3, 0.455, -0.46), (0.3, 0.9, 0.0))], 'Grip': [((-0.3, -0.4, -0.9), (0.3, 0.06, -0.76))]},
    'M4': {'Optic': [((-0.3, 0.485, -0.7), (0.3, 0.9, -0.05))], 'Barrel': [((-0.3, 0.2, -2.4), (0.3, 0.5, -2.06))], 'Under': [((-0.3, 0.43, -1.75), (0.3, 0.7, -1.4))], 'Grip': [((-0.12, -0.5, -1.2), (0.12, 0.2, -0.85))]},
    'R4C': {'Optic': [((-0.3, 0.485, -0.7), (0.3, 0.9, -0.05))], 'Barrel': [((-0.3, 0.2, -2.4), (0.3, 0.5, -1.53))], 'Irons': [((-0.3, 0.485, -1.5), (0.3, 0.6, -1.2)), ((-0.3, 0.485, -0.03), (0.3, 0.6, 0.2))]},
    'AK12': {'Optic': [((-0.3, 0.485, -0.8), (0.3, 0.95, -0.2))], 'Irons': [((-0.3, 0.49, -0.1), (0.3, 0.6, 0.25))], 'Barrel': [((-0.3, 0.1, -3.0), (0.3, 0.4, -2.62))]},
    'F2': {'Optic': [((-0.3, 0.72, -0.8), (0.3, 1.2, -0.3))], 'Barrel': [((-0.3, 0.1, -3.0), (0.3, 0.4, -1.56))]},
    'M590A1': {'Irons': [((-0.3, 0.375, -0.45), (0.3, 0.6, -0.2))]},
    'TCSG12': {'Irons': [((-0.3, 0.53, -1.0), (0.3, 0.95, 0.2)), ((-0.3, 0.445, -1.86), (0.3, 0.95, -1.6))]},
}
def _dirs(n=72):
    k = np.arange(n) + .5; a = np.pi * (1 + 5 ** .5) * k; t = np.arccos(1 - 2 * k / n)
    return [Vector((float(np.cos(q) * np.sin(p)), float(np.sin(q) * np.sin(p)), float(np.cos(p)))) for q, p in zip(a, t)]
def cull(o, groups, name=None):
    me = o.data; V = [v.co.copy() for v in me.vertices]; F = [tuple(p.vertices) for p in me.polygons]
    g = np.empty(len(F), np.int32); me.attributes['grp'].data.foreach_get('value', g); D = _dirs(); dead = []; rng = np.random.default_rng(1)
    slot = np.zeros(len(F), int); up = list(range(len(V)))
    def top(a):
        while up[a] != a: up[a] = up[up[a]]; a = up[a]
        return a
    for f in F:
        for q in f[1:]: up[top(q)] = top(f[0])
    P = np.array(V); sh = np.array([top(q) for q in range(len(V))]); first = np.array([sh[f[0]] for f in F]); k = 0
    for part, boxes in CUTS.get(name, {}).items():
        k += 1
        for s in np.unique(sh):
            q = P[sh == s]
            if any((q.min(0) >= lo).all() and (q.max(0) <= hi).all() for lo, hi in boxes): slot[first == s] = k
    for i, k in [(i, k) for i in range(len(groups)) for k in range(slot.max() + 1)]:
        idx = np.flatnonzero((g == i) & (slot == k))
        if not len(idx): continue
        tree = BVHTree.FromPolygons(V, [F[j] for j in idx])
        for j in idx:
            p = me.polygons[j]; n = p.normal
            if p.area < 1e-9: dead.append(int(j)); continue
            pts = [V[q] for q in p.vertices]; c = p.center; seen = False
            S = [c] + [c.lerp(q, .85) for q in pts] + [c.lerp(q, .45) for q in pts]
            for s in S:
                s = s + n * .0015
                for d in D:
                    if d.dot(n) > .06 and tree.ray_cast(s, d, 9)[0] is None: seen = True; break
                if seen: break
            if not seen: dead.append(int(j))
    bm = bmesh.new(); bm.from_mesh(me); bm.faces.ensure_lookup_table(); n0 = sum(len(f.verts) - 2 for f in bm.faces)
    bmesh.ops.delete(bm, geom=[bm.faces[j] for j in dead], context='FACES'); n1 = sum(len(f.verts) - 2 for f in bm.faces); bm.to_mesh(me); bm.free(); me.update()
    print(f'  hidden faces gone: {n0} -> {n1} triangles')
def unwrap(o, eyes, margin=.0016, ang=62):
    """eyes = where the first-person camera is, in the gun's own space. Faces it sees close up get up to three times the pixels."""
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.context.scene.tool_settings.use_uv_select_sync = False
    bpy.ops.uv.smart_project(angle_limit=math.radians(ang), island_margin=0, area_weight=.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode='OBJECT')
    me = o.data; V = [v.co.copy() for v in me.vertices]; F = [tuple(p.vertices) for p in me.polygons]; tree = BVHTree.FromPolygons(V, F)
    nl = len(me.loops); uv = np.empty(nl * 2); lay = me.uv_layers.active.data; lay.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
    par = list(range(len(F)))
    def find(a):
        while par[a] != a: par[a] = par[par[a]]; a = par[a]
        return a
    seen = {}
    for p in me.polygons:
        ls = list(p.loop_indices)
        for a, b in zip(ls, ls[1:] + ls[:1]):
            va, vb = me.loops[a].vertex_index, me.loops[b].vertex_index; ka, kb = (va, *np.round(uv[a], 6)), (vb, *np.round(uv[b], 6)); key = (ka, kb) if ka < kb else (kb, ka)
            if key in seen: par[find(p.index)] = find(seen[key])
            else: seen[key] = p.index
    want = np.zeros(len(F)); area = np.array([p.area for p in me.polygons])
    for p in me.polygons:
        s = p.center + p.normal * .003; w = .42
        for e, k in eyes:
            d = Vector(e) - s; L = d.length; f = d.normalized().dot(p.normal)
            if f > .05 and tree.ray_cast(s, d.normalized(), L)[0] is None: w = max(w, k * min(1.35, 1.25 / max(L, .5)) * (.55 + .45 * f))
        want[p.index] = w
    isl = {}
    for i in range(len(F)): isl.setdefault(find(i), []).append(i)
    for fs in isl.values():
        a = area[fs]; k = float(np.sqrt((want[fs] ** 2 * a).sum() / max(a.sum(), 1e-12))); k = max(k, .6 * want[fs].max())
        ls = [l for f in fs for l in me.polygons[f].loop_indices]; c = uv[ls].mean(0); uv[ls] = c + (uv[ls] - c) * k
    uv = (uv - uv.min(0)) / (uv.max(0) - uv.min(0)).max(); lay.foreach_set('uv', uv.ravel())
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.select_all(action='SELECT')
    bpy.ops.uv.pack_islands(rotate=True, scale=True, margin_method='FRACTION', margin=margin, shape_method='CONCAVE'); bpy.ops.object.mode_set(mode='OBJECT')
    lay = me.uv_layers.active.data; lay.foreach_get('uv', uv2 := np.empty(nl * 2)); uv2 = uv2.reshape(-1, 2); ua = np.zeros(len(F))
    for p in me.polygons: q = uv2[list(p.loop_indices)]; ua[p.index] = abs(np.dot(q[:, 0], np.roll(q[:, 1], -1)) - np.dot(np.roll(q[:, 0], -1), q[:, 1])) / 2
    dens = np.sqrt(ua / np.maximum(area, 1e-12)) * 1024; hot = want > .9
    print(f'  {len(isl)} islands, picture {ua.sum():.0%} used, pixels a stud: {np.average(dens[hot], weights=area[hot]) if hot.any() else 0:.0f} near the eye, {np.average(dens[~hot], weights=area[~hot]):.0f} elsewhere')
def bake(o, name, size=1024, samples=12):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = samples; s.cycles.use_denoising = False
    s.render.bake.margin = 8; s.view_settings.view_transform = 'Standard'; res = {}
    for what in ('COLOUR', 'SURFACE', 'NORMAL'):
        sz = size // 2 if what == 'SURFACE' else size; img = bpy.data.images.new(name + what, sz, sz, float_buffer=False)
        if what != 'COLOUR': img.colorspace_settings.name = 'Non-Color'
        s.cycles.samples = samples if what == 'COLOUR' else max(4, samples * 2 // 3)
        for m in o.data.materials:
            nt = m.node_tree; nt.links.new(nt.nodes[what].outputs[0], nt.nodes['OUT'].inputs[0]); nt.nodes['BAKE'].image = img; nt.nodes.active = nt.nodes['BAKE']; nt.nodes['BAKE'].select = True
        if what == 'NORMAL': bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT')
        else: bpy.ops.object.bake(type='EMIT')
        px = np.empty(sz * sz * 4, np.float32); img.pixels.foreach_get(px); a = (np.clip(px.reshape(sz, sz, 4)[::-1, :, :3], 0, 1) * 255 + .5).astype(np.uint8)
        if what == 'NORMAL': a[(a.sum(2) < 60)] = (128, 128, 255)
        res[what] = Image.fromarray(a); res[what].save(f'{WORK}/{name}-{what}.png')
    return res
def finish(name, build, eyes, draft=False):
    """one gun from start to files. build() makes the shapes and the drawings."""
    import time; t = time.time()
    kit.reset(); ART.clear(); kit.group('Body')
    Image.new('RGB', (W, H)).save(f'{WORK}/art-m.png'); Image.new('RGB', (W, H)).save(f'{WORK}/art-p.png')
    build(); ART.save()
    for f in ('art-m.png', 'art-p.png'):
        if f in bpy.data.images: bpy.data.images[f].reload()
    o, groups = kit.join(); cull(o, groups, name); kit.smooth(o); unwrap(o, eyes); t1 = time.time()
    im = bake(o, name, 512 if draft else 1024, 4 if draft else 12); parts = kit.corners(o, groups); kit.module(name, parts)
    kit.picture(name + '_Colour', im['COLOUR'], 86); kit.picture(name + '_Surface', im['SURFACE'], 78); kit.picture(name + '_Normal', im['NORMAL'], 84)
    print(f'{name}: shapes {t1 - t:.0f} s, bake {time.time() - t1:.0f} s'); return o
