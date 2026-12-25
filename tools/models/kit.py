# Shared by guns.py, hands.py and operators.py: hard-surface shapes in Blender, painted materials, baking them into
# one picture per model, and writing mesh + picture as text modules that src/shared/Guns/Skin.lua builds in the game.
# Needs: pip install bpy numpy pillow scikit-image fast-simplification
# Axes are the game's: +X right, +Y up, -Z forward; sizes in studs.
import bpy, bmesh, math, os, sys, base64, io, numpy as np
from mathutils import Vector, Matrix, Euler
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, '../../src/shared/Guns/Skins')
WORK = os.environ.get('MODEL_WORK', '/tmp/models')
os.makedirs(WORK, exist_ok=True); os.makedirs(OUT, exist_ok=True)

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    MATS.clear()
MATS = {}

# ===== materials: painted colour (with grime in the corners and worn edges) + how rough and how metallic =====
def hexrgb(h):
    c = [int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    return [x / 12.92 if x <= .04045 else ((x + .055) / 1.055) ** 2.4 for x in c]
def mat(name, color, rough=.5, metal=0, wear=.5, edge=None, camo=None, cscale=2.2, grain=.12, gscale=60, ribs=None, dirt=.45, glow=0, fold=0):
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True
    nt = m.node_tree; N, L = nt.nodes, nt.links; N.clear()
    def node(t, **k):
        n = N.new(t)
        for a, v in k.items(): setattr(n, a, v)
        return n
    def math_(op, a, b=None, clamp=False):
        n = node('ShaderNodeMath', operation=op, use_clamp=clamp)
        for i, v in enumerate((a, b)):
            if v is None: continue
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            else: L.new(v, n.inputs[i])
        return n.outputs[0]
    def mix(f, a, b, blend='MIX'):
        n = node('ShaderNodeMix', data_type='RGBA', blend_type=blend)
        for i, v in ((0, f), (6, a), (7, b)):
            if isinstance(v, (int, float)): n.inputs[i].default_value = v
            elif isinstance(v, (list, tuple)): n.inputs[i].default_value = (*v[:3], 1)
            else: L.new(v, n.inputs[i])
        return n.outputs[2]
    def noise(scale, detail=3, rough_=.55, off=0):
        n = node('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = scale; n.inputs['Detail'].default_value = detail; n.inputs['Roughness'].default_value = rough_
        if off:
            a = node('ShaderNodeVectorMath', operation='ADD'); L.new(co, a.inputs[0]); a.inputs[1].default_value = (off, off * 2, -off); L.new(a.outputs[0], n.inputs['Vector'])
        else: L.new(co, n.inputs['Vector'])
        return n.outputs[0]
    co = node('ShaderNodeNewGeometry').outputs['Position']
    base = hexrgb(color); col = None
    if camo:
        col = base
        for i, c in enumerate(camo):
            f = math_('MULTIPLY', math_('SUBTRACT', noise(cscale * (1 + .25 * i), 4, .6, 7.3 * (i + 1)), .53 + .02 * i), 40, True)
            col = mix(f, col, hexrgb(c))
    big = noise(5, 3)
    tone = math_('ADD', .72, math_('MULTIPLY', big, .56))
    fine = math_('ADD', 1 - grain, math_('MULTIPLY', noise(gscale, 2, .7), 2 * grain))
    k = math_('MULTIPLY', tone, fine)
    if fold: # creases in cloth: light ridges, dark valleys
        v = node('ShaderNodeVectorMath', operation='MULTIPLY'); L.new(co, v.inputs[0]); v.inputs[1].default_value = (1.1, 2.3, 1.1)
        n = node('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = 3.4; n.inputs['Detail'].default_value = 3; n.inputs['Distortion'].default_value = 1.6; L.new(v.outputs[0], n.inputs['Vector'])
        r = math_('ABSOLUTE', math_('SUBTRACT', n.outputs[0], .5))
        k = math_('MULTIPLY', k, math_('ADD', 1 - fold, math_('MULTIPLY', math_('MULTIPLY', r, 9, True), fold * 1.35)))
    if ribs: # (axis, per stud): fine knitted or webbed lines
        sx = node('ShaderNodeSeparateXYZ'); L.new(co, sx.inputs[0])
        w = math_('SINE', math_('MULTIPLY', sx.outputs[ribs[0]], ribs[1] * 6.2832))
        k = math_('MULTIPLY', k, math_('ADD', .9, math_('MULTIPLY', w, .14)))
    grey = node('ShaderNodeCombineColor')
    for i in range(3): L.new(k, grey.inputs[i])
    c = mix(1.0, col if col is not None else base, grey.outputs[0], 'MULTIPLY')
    ao = node('ShaderNodeAmbientOcclusion', samples=8); ao.inputs['Distance'].default_value = .16
    aon = ao.outputs['AO']
    # worn edges: where a rounded-off normal differs from the real one, broken up by noise, never in a corner
    bev = node('ShaderNodeBevel', samples=6); bev.inputs['Radius'].default_value = .014
    geo = node('ShaderNodeNewGeometry')
    dot = node('ShaderNodeVectorMath', operation='DOT_PRODUCT'); L.new(bev.outputs[0], dot.inputs[0]); L.new(geo.outputs['Normal'], dot.inputs[1])
    e = math_('MULTIPLY', math_('SUBTRACT', 1, dot.outputs['Value']), 9, True)
    e = math_('MULTIPLY', e, math_('MULTIPLY', math_('SUBTRACT', noise(26, 4, .7, 3.1), .38), 5, True))
    e = math_('MULTIPLY', e, math_('MULTIPLY', math_('SUBTRACT', aon, .55), 4, True))
    e = math_('MULTIPLY', e, wear)
    ec = hexrgb(edge) if edge else [min(1, x * 2.6 + .05) for x in base]
    c = mix(e, c, ec)
    shade = math_('ADD', 1 - dirt, math_('MULTIPLY', math_('POWER', aon, 1.3), dirt))
    sg = node('ShaderNodeCombineColor')
    for i in range(3): L.new(shade, sg.inputs[i])
    c = mix(1.0, c, sg.outputs[0], 'MULTIPLY')
    if glow: c = mix(1.0, base, base)
    em = node('ShaderNodeEmission', name='COLOUR'); L.new(c, em.inputs[0])
    # rough in red, metal in green
    rn = math_('ADD', rough - .1, math_('MULTIPLY', noise(14, 4, .7, 1.7), .2), True)
    rn = math_('SUBTRACT', rn, math_('MULTIPLY', e, .12), True)
    cc = node('ShaderNodeCombineColor'); L.new(rn, cc.inputs[0])
    L.new(math_('ADD', metal, math_('MULTIPLY', e, .6 if metal else 0), True), cc.inputs[1])
    e2 = node('ShaderNodeEmission', name='SURFACE'); L.new(cc.outputs[0], e2.inputs[0])
    out = node('ShaderNodeOutputMaterial', name='OUT'); L.new(em.outputs[0], out.inputs[0])
    node('ShaderNodeTexImage', name='BAKE')
    MATS[name] = m
    return m

# ===== shapes. group = which finished mesh it belongs to =====
GROUP = ['Body']
def group(g): GROUP[0] = g
def obj(me, m, name='o'):
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    me.materials.append(m); o['g'] = GROUP[0]
    return o
def fromdata(v, f, m, smooth=True):
    me = bpy.data.meshes.new('m'); me.from_pydata([tuple(map(float, p)) for p in v], [], [tuple(map(int, t)) for t in f]); me.validate(); me.update()
    o = obj(me, m)
    if smooth:
        for p in me.polygons: p.use_smooth = True
    return o
def bevel(o, w, seg=2, ang=30):
    if w:
        b = o.modifiers.new('b', 'BEVEL'); b.width = w; b.segments = seg; b.limit_method = 'ANGLE'; b.angle_limit = math.radians(ang)
        b.harden_normals = False
    return o
def xf(o, pos=(0, 0, 0), rot=(0, 0, 0)):
    M = Matrix.Translation(pos) @ Euler([math.radians(a) for a in rot], 'XYZ').to_matrix().to_4x4()
    o.data.transform(M); return o
def box(m, size, pos, bev=.01, rot=(0, 0, 0), seg=2, taper=None):
    x, y, z = [s / 2 for s in size]
    v = [(sx * x, sy * y, sz * z) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1)]
    if taper: # (sx, sz) at the top
        v = [(p[0] * (taper[0] if p[1] > 0 else 1), p[1], p[2] * (taper[1] if p[1] > 0 else 1)) for p in v]
    f = [(0, 1, 3, 2), (4, 6, 7, 5), (0, 4, 5, 1), (2, 3, 7, 6), (0, 2, 6, 4), (1, 5, 7, 3)]
    o = xf(fromdata(v, f, m, False), pos, rot)
    return bevel(o, min(bev, .45 * min(size)), seg)
def prism(m, pts, width, x=0, bev=.012, seg=2, narrow=None): # outline as (z, y), pushed out sideways
    n = len(pts); a = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
    if a < 0: pts = pts[::-1]
    v = [(x - width / 2, y, z) for z, y in pts] + [(x + width / 2, y, z) for z, y in pts]
    f = [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [((i + 1) % n, i, n + i, n + (i + 1) % n) for i in range(n)]
    o = fromdata(v, f, m, False)
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    return bevel(o, bev, seg)
def lathe(m, prof, pos=(0, 0, 0), rot=(0, 0, 0), n=20, bev=0): # profile (distance along -Z, radius)
    v, f = [], []
    for z, r in prof:
        for j in range(n): a = 2 * math.pi * j / n; v.append((r * math.cos(a), r * math.sin(a), -z))
    k = len(prof)
    for i in range(k - 1):
        for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; f.append((a, b, b + n, a + n))
    f.append(tuple(range(n))[::-1]); f.append(tuple(range((k - 1) * n, k * n)))
    o = fromdata(v, f, m)
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    return bevel(xf(o, pos, rot), bev, 1)
def cyl(m, r, length, pos, axis='z', n=18, bev=.006):
    rot = {'z': (0, 0, 0), 'x': (0, 90, 0), 'y': (90, 0, 0)}[axis]
    return lathe(m, [(-length / 2, r), (length / 2, r)], pos, rot, n, min(bev, r * .4))
def bolt(m, pos, r=.022, axis='x', t=.012): return cyl(m, r, t, pos, axis, 10, .004)
def cut(o, c): # c is eaten out of o (before the bevel)
    for md in list(c.modifiers): c.modifiers.remove(md)
    b = o.modifiers.new('cut', 'BOOLEAN'); b.object = c; b.operation = 'DIFFERENCE'; b.solver = 'EXACT'
    i = [x.type for x in o.modifiers]
    if 'BEVEL' in i:
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_move_to_index(modifier=b.name, index=i.index('BEVEL'))
    c['cutter'] = 1
    return o
def mirrorx(o): # a copy on the other side
    c = o.copy(); c.data = o.data.copy(); bpy.context.collection.objects.link(c)
    c.data.transform(Matrix.Scale(-1, 4, (1, 0, 0))); c.data.flip_normals()
    return c
def rail(m, z0, z1, y, w=.13, step=.075): # z0 < z1; y = the foot
    box(m, (w * .72, .035, z1 - z0), (0, y + .0175, (z0 + z1) / 2), .004, seg=1)
    n = int((z1 - z0) / step)
    for i in range(n):
        z = z0 + (z1 - z0) * (i + .5) / n
        prism(m, [(-.5, 0), (.5, 0), (.5, 1), (-.5, 1)], 1, bev=0)
        o = bpy.context.collection.objects[-1]
        o.data.clear_geometry()
        a, b, t, h = w / 2, w * .36, step * .29, .03
        sec = [(-b, 0), (b, 0), (a, .012), (a, .02), (b * .95, h), (-b * .95, h), (-a, .02), (-a, .012)]
        v = [(x, y + .03 + yy, z - t) for x, yy in sec] + [(x, y + .03 + yy, z + t) for x, yy in sec]
        f = [tuple(range(8))[::-1], tuple(range(8, 16))] + [(i2, (i2 + 1) % 8, 8 + (i2 + 1) % 8, 8 + i2) for i2 in range(8)]
        o.data.from_pydata(v, [], f)

# ===== finish: join, unwrap, bake, export =====
def join():
    dg = bpy.context.evaluated_depsgraph_get(); parts = []
    for o in list(bpy.context.collection.objects):
        if o.type != 'MESH' or o.get('cutter'): continue
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world)
        parts.append((me, o['g'], o.data.materials[0]))
    for o in list(bpy.context.collection.objects): bpy.data.objects.remove(o)
    groups = sorted({g for _, g, _ in parts}); mats = []
    bm = bmesh.new(); lay = bm.faces.layers.int.new('grp')
    for me, g, m in parts:
        if m not in mats: mats.append(m)
        n0 = len(bm.faces); bm.from_mesh(me); bm.faces.ensure_lookup_table()
        for f in bm.faces[n0:]: f[lay] = groups.index(g); f.material_index = mats.index(m)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    me = bpy.data.meshes.new('all'); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    o = bpy.data.objects.new('all', me); bpy.context.collection.objects.link(o)
    bpy.context.view_layer.objects.active = o; o.select_set(True)
    return o, groups
def smooth(o, ang=42):
    for p in o.data.polygons: p.use_smooth = True
    o.data.set_sharp_from_angle(angle=math.radians(ang))
    w = o.modifiers.new('w', 'WEIGHTED_NORMAL'); w.keep_sharp = True; w.weight = 60
    bpy.ops.object.modifier_apply(modifier='w')
def unwrap(o, margin=.0025, ang=60):
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT')
    bpy.ops.uv.smart_project(angle_limit=math.radians(ang), island_margin=margin, area_weight=.0, correct_aspect=True, scale_to_bounds=False)
    bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale()
    bpy.ops.uv.pack_islands(rotate=True, margin=margin, shape_method='AABB')
    bpy.ops.object.mode_set(mode='OBJECT')
def bake(o, name, size=1024, samples=24, surface=True):
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = samples; s.cycles.use_denoising = False
    s.render.bake.margin = 6; s.view_settings.view_transform = 'Standard'
    res = {}
    for what in (('COLOUR', 'SURFACE') if surface else ('COLOUR',)):
        sz = size if what == 'COLOUR' else size // 2
        img = bpy.data.images.new(name + what, sz, sz, float_buffer=False)
        if what == 'SURFACE': img.colorspace_settings.name = 'Non-Color'
        for m in o.data.materials:
            nt = m.node_tree; nt.links.new(nt.nodes[what].outputs[0], nt.nodes['OUT'].inputs[0])
            nt.nodes['BAKE'].image = img; nt.nodes.active = nt.nodes['BAKE']; nt.nodes['BAKE'].select = True
        bpy.ops.object.bake(type='EMIT')
        px = np.empty(sz * sz * 4, np.float32); img.pixels.foreach_get(px)
        a = (np.clip(px.reshape(sz, sz, 4)[::-1, :, :3], 0, 1) * 255 + .5).astype(np.uint8)
        res[what] = Image.fromarray(a); res[what].save(f'{WORK}/{name}-{what}.png')
    return res

ALPHABET = ''.join(chr(c) for c in range(35, 127) if chr(c) not in '\\]"')
B = len(ALPHABET); TOP = B * B - 1
PAIR = np.array([a + b for a in ALPHABET for b in ALPHABET])
def enc(a): return ''.join(PAIR[np.clip(np.round(a), 0, TOP).astype(int).ravel()])
def corners(o, groups, origin=None):
    """per group: positions, uvs, normals (one row per distinct corner) and triangles"""
    me = o.data; me.calc_loop_triangles()
    nl = len(me.loops); lt = len(me.loop_triangles)
    vi = np.empty(nl, int); me.loops.foreach_get('vertex_index', vi)
    co = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', co); co = co.reshape(-1, 3)
    uv = np.empty(nl * 2); me.uv_layers.active.data.foreach_get('uv', uv); uv = uv.reshape(-1, 2)
    no = np.empty(nl * 3); me.corner_normals.foreach_get('vector', no); no = no.reshape(-1, 3)
    tl = np.empty(lt * 3, int); me.loop_triangles.foreach_get('loops', tl); tl = tl.reshape(-1, 3)
    pi = np.empty(lt, int); me.loop_triangles.foreach_get('polygon_index', pi)
    g = np.empty(len(me.polygons), np.int32); me.attributes['grp'].data.foreach_get('value', g)
    res = {}
    for i, name in enumerate(groups):
        t = tl[g[pi] == i]; ls = t.ravel()
        key = np.round(np.concatenate([co[vi[ls]] * 4000, uv[ls] * 4096, no[ls] * 60], 1)).astype(np.int64)
        _, first, inv = np.unique(key, axis=0, return_index=True, return_inverse=True)
        src = ls[first]; tri = inv.reshape(-1, 3)
        P = co[vi[src]]; bad = np.linalg.norm(no, axis=1) < .5; no[bad] = (0, 1, 0) # slivers have no direction
        ok = (tri[:, 0] != tri[:, 1]) & (tri[:, 1] != tri[:, 2]) & (tri[:, 0] != tri[:, 2])
        res[name] = (P, uv[src], no[src], tri[ok])
    return res
def module(name, parts, extra={}):
    """writes <name>.lua: {Part = {size, c, verts, uvs, normals, tris}}"""
    out = []
    tot = 0; cutup = {}
    for g, (P, uv, no, tri) in parts.items(): # an index is two characters, so a big mesh becomes Body, Body2...
        n, k = 0, 1
        while n < len(tri):
            m = len(tri) - n
            while len(np.unique(tri[n:n + m])) > TOP: m = int(m * .9)
            use, inv = np.unique(tri[n:n + m], return_inverse=True)
            cutup[g + (str(k) if k > 1 else '')] = (P[use], uv[use], no[use], inv.reshape(-1, 3)); n += m; k += 1
    for g, (P, uv, no, tri) in cutup.items():
        lo, hi = P.min(0), P.max(0); size = np.maximum(hi - lo, 1e-4); c = (lo + hi) / 2
        vec = lambda p: 'V(%s)' % ', '.join('%.4f' % x for x in p)
        n = no / np.maximum(np.linalg.norm(no, axis=1, keepdims=True), 1e-9); s = np.abs(n).sum(1, keepdims=True); q = n / s # octahedral
        o2 = np.where(q[:, 2:] < 0, (1 - np.abs(q[:, [1, 0]])) * np.where(q[:, :2] >= 0, 1, -1), q[:, :2])
        out.append('\t%s = {%ssize = %s, c = %s,\n\t\tverts = "%s",\n\t\tuvs = "%s",\n\t\tnormals = "%s",\n\t\ttris = "%s"},' % (g, extra.get(g, ''), vec(size), vec(c),
            enc((P - lo) / size * TOP), enc(np.stack([uv[:, 0], 1 - uv[:, 1]], 1) * TOP), enc((o2 + 1) / 2 * TOP), ''.join(PAIR[tri.ravel()])))
        tot += len(tri); print(f'  {name}.{g}: {len(P)} corners, {len(tri)} triangles, size {size.round(2)}')
    files = [[]]
    for t in out: # no script over about 190,000 characters
        if files[-1] and sum(map(len, files[-1])) + len(t) > LIM: files.append([])
        files[-1].append(t)
    clear(name + '_Mesh')
    for i, f in enumerate(files): open(f'{OUT}/{name}_Mesh{i + 1}.lua', 'w').write('-- Made by tools/models (don\'t edit by hand). Read by Guns/Skin.\nlocal V = Vector3.new\nreturn {\n' + '\n'.join(f) + '\n}\n')
    print(name, tot, 'triangles', sum(map(len, out)), 'chars in', len(files))
LIM = 190000
def clear(start):
    for old in os.listdir(OUT):
        if old.startswith(start) and old[len(start):-4].isdigit(): os.remove(f'{OUT}/{old}')
def picture(name, img, q=86):
    b = io.BytesIO(); img.save(b, 'JPEG', quality=q, subsampling=2, optimize=False)
    t = base64.b64encode(b.getvalue()).decode(); n = -(-len(t) // LIM); clear(name + '_')
    for i in range(n): open(f'{OUT}/{name}_{i + 1}.lua', 'w').write('-- Made by tools/models: part %d of %d of a picture (don\'t edit by hand).\nreturn "%s"\n' % (i + 1, n, t[i * LIM:(i + 1) * LIM]))
    print(name, img.size, len(t), 'chars in', n)

# ===== a look at the finished thing, lit about like the game =====
def preview(o, name, cams, res=(1100, 620), samples=24, maps=None, extra=None):
    m = bpy.data.materials.new('pv'); m.use_nodes = True; nt = m.node_tree; bs = nt.nodes['Principled BSDF']
    def tex(f, nc=False):
        t = nt.nodes.new('ShaderNodeTexImage'); t.image = bpy.data.images.load(f, check_existing=False)
        if nc: t.image.colorspace_settings.name = 'Non-Color'
        return t
    nt.links.new(tex(f'{WORK}/{maps or name}-COLOUR.png').outputs[0], bs.inputs['Base Color'])
    sf = f'{WORK}/{maps or name}-SURFACE.png'
    if os.path.exists(sf):
        sp = nt.nodes.new('ShaderNodeSeparateColor'); nt.links.new(tex(sf, True).outputs[0], sp.inputs[0])
        nt.links.new(sp.outputs[0], bs.inputs['Roughness']); nt.links.new(sp.outputs[1], bs.inputs['Metallic'])
    else: bs.inputs['Roughness'].default_value = .7
    o.data.materials.clear(); o.data.materials.append(m)
    for p in o.data.polygons: p.material_index = 0
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.samples = samples; s.cycles.use_denoising = True; s.view_settings.view_transform = 'Standard'
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.30, .33, .38, 1); w.node_tree.nodes['Background'].inputs[1].default_value = .9
    for pos, e, sz, c in (((-4, 6, -3), 420, 2, (1, .93, .82)), ((5, 3, 4), 260, 3, (.7, .82, 1)), ((3, 1, -6), 130, 2, (1, 1, 1))):
        l = bpy.data.lights.new('l', 'AREA'); l.energy = e; l.size = sz; l.color = c; lo = bpy.data.objects.new('l', l); bpy.context.collection.objects.link(lo)
        lo.location = pos; lo.rotation_euler = (-Vector(pos)).to_track_quat('-Z', 'Y').to_euler()
    s.render.resolution_x, s.render.resolution_y = res
    for i, (eye, at, fov) in enumerate(cams):
        cd = bpy.data.cameras.new('c'); cd.angle = math.radians(fov); c = bpy.data.objects.new('c', cd); bpy.context.collection.objects.link(c)
        z = (Vector(eye) - Vector(at)).normalized(); x = Vector((0, 1, 0)).cross(z).normalized(); y = z.cross(x)
        c.matrix_world = Matrix.Translation(eye) @ Matrix((x, y, z)).transposed().to_4x4()
        s.camera = c; s.render.filepath = f'{WORK}/{name}-view{i}.png'; bpy.ops.render.render(write_still=True)
