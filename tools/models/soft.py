# Cloth, padding and moulded shapes for operators.py and hands.py: shapes are sculpted fine (cloth is really crumpled by a small
# simulation), then a light copy is cut from them and the fine one's folds, seams and shadows are baked into its picture.
# Uses the shapes and the file writer of kit.py. Needs scipy as well.
import sys, os
from kit import *
import kit
sys.path.insert(0, os.path.join(HERE, '../meshes'))
import arms
from arms import Field, A, smin
from scipy import sparse
from scipy.ndimage import map_coordinates
from mathutils.bvhtree import BVHTree
import fast_simplification
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
RNG = np.random.default_rng(7)

# ===== signed distance helpers =====
def field(lo, hi, cell=.02): arms.CELL = cell; f = Field(lo, hi); f.cell = cell; return f
def ell(f, c, r):
    r = A(*r); q = (f.p - A(*c)) / r; k0 = np.linalg.norm(q, axis=-1); k1 = np.linalg.norm(q / r, axis=-1)
    return k0 * (k0 - 1) / np.maximum(k1, 1e-6)
def smax(a, b, k): return -smin(-a, -b, k)
def scut(f, d, k=.02): f.d = smax(f.d, -d, k) # eaten out, with a rounded rim of about k
def clip(f, d, k=0): f.d = smax(f.d, d, k) if k else np.maximum(f.d, d) # only what's inside d stays
def groove(f, d, w, depth): f.d = f.d + depth * np.exp(-(d / w) ** 2) # a line pressed in where |d| is small
def seg(f, a, b): # distance to a line
    a, b = A(*a), A(*b); ab = b - a; t = np.clip(((f.p - a) @ ab) / (ab @ ab), 0, 1); return np.linalg.norm(f.p - (a + t[..., None] * ab), axis=-1)
def path(f, pts): return np.minimum.reduce([seg(f, a, b) for a, b in zip(pts, pts[1:])])
def sample(f, g, p): return map_coordinates(g, ((p - f.lo) / f.cell).T, order=1, mode='nearest')
def grad(f, g, p, e=None):
    e = e or f.cell; n = np.stack([sample(f, g, p + e * u) - sample(f, g, p - e * u) for u in np.eye(3)], 1)
    return n / np.maximum(np.linalg.norm(n, axis=1, keepdims=True), 1e-9)
def surface(f, level=0, tris=None):
    d = f.d
    if d.min() >= level: raise ValueError('nothing there: ' + str((f.lo, d.min())))
    v, t, _, _ = arms.measure.marching_cubes(d, level, spacing=(f.cell,) * 3); v = v + f.lo
    if tris and len(t) > tris: v, t = fast_simplification.simplify(v.astype(np.float32), t.astype(np.int32), target_count=int(tris), agg=3)
    v = v.astype(float); vol = np.einsum('ij,ij->i', v[t[:, 0]], np.cross(v[t[:, 1]], v[t[:, 2]])).sum()
    return v, (t if vol > 0 else t[:, ::-1])
def edges(t):
    e = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1); o = np.concatenate([t[:, 2], t[:, 0], t[:, 1]])
    k = np.lexsort((e[:, 1], e[:, 0])); e, o = e[k], o[k]; same = (e[1:] == e[:-1]).all(1)
    first = np.concatenate([[True], ~same]); pair = np.stack([o[:-1][same], o[1:][same]], 1)
    return e[first], pair
def lap(n, e): # averages each point's neighbours
    i = np.concatenate([e[:, 0], e[:, 1]]); j = np.concatenate([e[:, 1], e[:, 0]]); m = sparse.csr_matrix((np.ones(len(i)), (i, j)), (n, n))
    return sparse.diags(1 / np.maximum(np.asarray(m.sum(1)).ravel(), 1)) @ m
def even(f, level, tris): # an evenly spread mesh of the surface
    v, t = surface(f, level, tris); e, _ = edges(t); L = lap(len(v), e)
    for _ in range(12):
        v = v * .4 + (L @ v) * .6; n = grad(f, f.d, v); v = v - n * (sample(f, f.d, v) - level)[:, None]
    return v, t

def crumple(f, tris=5000, long=1.12, wide=1.03, axis=Y, out=.075, tight=None, pin=None, steps=260, stiff=.35, sag=.0, seed=1, gap=.012, rub=.5):
    """The surface of f as cloth with too much material: `long` = how much along axis, `wide` = around it (numbers or functions of the
    points). It can't go inside f, nor further out than `out` (number or function). pin(points) -> True stays put."""
    v, t = even(f, gap, tris); n = len(v); e, op = edges(t); rng = np.random.default_rng(seed)
    F = lambda q, p: q(p) if callable(q) else np.full(len(p), float(q))
    a = A(*axis) / np.linalg.norm(axis); x = v + 0
    C = np.concatenate([e, op]); m = (v[C[:, 0]] + v[C[:, 1]]) / 2; d = v[C[:, 1]] - v[C[:, 0]]; par = d @ a; per2 = np.maximum((d * d).sum(1) - par ** 2, 0)
    L = np.sqrt((par * F(long, m)) ** 2 + per2 * F(wide, m) ** 2); K = np.concatenate([np.ones(len(e)), np.full(len(op), stiff)])
    cnt = np.bincount(C.ravel(), np.repeat(K, 2), n); W = 1.6 / np.maximum(cnt, 1e-6)
    hold = pin(v) if pin else np.zeros(n, bool); far = F(out, v)
    r = rng.normal(size=(n, 3)); LL = lap(n, e)
    for _ in range(3): r = LL @ r
    x += grad(f, f.d, v) * np.abs(r[:, :1]) / np.abs(r).max() * .03
    inc = sparse.csr_matrix((np.concatenate([np.ones(len(C)), -np.ones(len(C))]), (np.concatenate([C[:, 0], C[:, 1]]), np.tile(np.arange(len(C)), 2))), (n, len(C)))
    vel = np.zeros_like(x)
    for s in range(steps):
        old = x.copy(); x = x + vel * .9; x[:, 1] -= sag
        for _ in range(5):
            q = x[C[:, 1]] - x[C[:, 0]]; l = np.linalg.norm(q, axis=1)
            x = x + (inc @ (q * ((l - L) / np.maximum(l, 1e-6) * K * .5)[:, None])) * W[:, None]
        d0 = sample(f, f.d, x); nn = grad(f, f.d, x)
        near = (d0 < gap * 1.5)[:, None]; mv = x - old; x = x - near * rub * (mv - nn * (mv * nn).sum(1, keepdims=True)) # it rubs where it touches
        x = x + nn * (np.maximum(gap * .5 - d0, 0) - np.maximum(d0 - far, 0) * .85)[:, None]
        x[hold] = v[hold]; vel = np.clip(x - old, -.01, .01)
    for _ in range(1): x = x * .6 + (LL @ x) * .4
    return x, t

def refine(v, t, n=1): # rounder
    me = bpy.data.meshes.new('r'); me.from_pydata(v.tolist(), [], t.tolist()); o = bpy.data.objects.new('r', me); bpy.context.collection.objects.link(o)
    s = o.modifiers.new('s', 'SUBSURF'); s.levels = s.render_levels = n; s.subdivision_type = 'CATMULL_CLARK'
    dg = bpy.context.evaluated_depsgraph_get(); m2 = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); m2.calc_loop_triangles()
    V = np.empty(len(m2.vertices) * 3); m2.vertices.foreach_get('co', V); T = np.empty(len(m2.loop_triangles) * 3, int); m2.loop_triangles.foreach_get('vertices', T)
    bpy.data.objects.remove(o); return V.reshape(-1, 3), T.reshape(-1, 3)
def fewer(v, t, tris): return fast_simplification.simplify(v.astype(np.float32), t.astype(np.int32), target_count=int(tris), agg=5) if len(t) > tris else (v, t)

# ===== materials =====
def paint(name, color, rough=.8, metal=0, shades=None, sscale=4, wear=.3, edge=None, weave=.12, wscale=150, dirt=.55, tone=.35, dust=None, ribs=None, sky=.22):
    """shades = [(colour, how much of it)] blotches; dust = (colour, y where it's thickest, y where it ends, amount)"""
    if name in MATS: return MATS[name]
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; N, L = nt.nodes, nt.links; N.clear()
    def node(t, **k):
        n = N.new(t)
        for a, v in k.items(): setattr(n, a, v)
        return n
    def put(s, v):
        if isinstance(v, (int, float)): s.default_value = v
        elif isinstance(v, (list, tuple)): s.default_value = (*v[:3], 1) if len(s.default_value) == 4 else v
        else: L.new(v, s)
    def ma(op, a, b=None, c=False):
        n = node('ShaderNodeMath', operation=op, use_clamp=c); put(n.inputs[0], a)
        if b is not None: put(n.inputs[1], b)
        return n.outputs[0]
    def ramp(v, a, b): return ma('MULTIPLY', ma('SUBTRACT', v, a), 1 / (b - a), True)
    def mix(f, a, b, blend='MIX'):
        n = node('ShaderNodeMix', data_type='RGBA', blend_type=blend); put(n.inputs[0], f); put(n.inputs[6], a); put(n.inputs[7], b); return n.outputs[2]
    geo = node('ShaderNodeNewGeometry'); co = geo.outputs['Position']
    def noise(s, detail=3, r=.55, off=0, dist=0):
        n = node('ShaderNodeTexNoise'); n.inputs['Scale'].default_value = s; n.inputs['Detail'].default_value = detail; n.inputs['Roughness'].default_value = r; n.inputs['Distortion'].default_value = dist
        a = node('ShaderNodeVectorMath', operation='ADD'); L.new(co, a.inputs[0]); a.inputs[1].default_value = (off, off * 2, -off); L.new(a.outputs[0], n.inputs['Vector']); return n.outputs[0]
    def grey(v):
        g = node('ShaderNodeCombineColor')
        for i in range(3): L.new(v, g.inputs[i])
        return g.outputs[0]
    base = hexrgb(color); c = None
    for i, (h, much) in enumerate(shades or []):
        f = ramp(noise(sscale * (1 + .3 * i), 3, .55, 7.3 * (i + 1), .4), .5 + .16 * (.5 - much), .5 + .16 * (.5 - much) + .025); c = mix(f, c or base, hexrgb(h))
    c = c or base
    k = ma('ADD', 1 - tone * .5, ma('MULTIPLY', ma('SUBTRACT', noise(4.5, 4, .6), .15), tone * 1.4))
    k = ma('MULTIPLY', k, ma('ADD', 1 - weave, ma('MULTIPLY', noise(wscale, 2, .8, 2.2), 2 * weave)))
    if ribs: # (axis, how many a stud, strength)
        sx = node('ShaderNodeSeparateXYZ'); L.new(co, sx.inputs[0]); k = ma('MULTIPLY', k, ma('ADD', 1, ma('MULTIPLY', ma('SINE', ma('MULTIPLY', sx.outputs[ribs[0]], ribs[1] * 6.2832)), ribs[2])))
    c = mix(1.0, c, grey(k), 'MULTIPLY')
    def ao(d):
        a = node('ShaderNodeAmbientOcclusion', samples=8); a.inputs['Distance'].default_value = d; return a.outputs['AO']
    wide, near = ao(.22), ao(.045)
    bev = node('ShaderNodeBevel', samples=6); bev.inputs['Radius'].default_value = .016
    dot = node('ShaderNodeVectorMath', operation='DOT_PRODUCT'); L.new(bev.outputs[0], dot.inputs[0]); L.new(geo.outputs['Normal'], dot.inputs[1])
    e = ma('MULTIPLY', ma('SUBTRACT', 1, dot.outputs['Value']), 10, True); e = ma('MULTIPLY', e, ramp(noise(24, 4, .7, 3.1), .36, .56)); e = ma('MULTIPLY', e, ramp(near, .6, .85)); e = ma('MULTIPLY', e, wear)
    c = mix(e, c, hexrgb(edge) if edge else [min(1, x * 2.2 + .04) for x in base])
    if dust:
        sy = node('ShaderNodeSeparateXYZ'); L.new(co, sy.inputs[0]); f = ma('MULTIPLY', ma('MULTIPLY', ramp(sy.outputs[1], dust[2], dust[1]), ramp(noise(7, 5, .65, 5.5), .3, .62)), dust[3]); c = mix(f, c, hexrgb(dust[0]))
    sh = ma('MULTIPLY', ma('ADD', 1 - dirt, ma('MULTIPLY', ma('POWER', wide, 1.2), dirt)), ma('ADD', .66, ma('MULTIPLY', near, .52)))
    sn = node('ShaderNodeSeparateXYZ'); L.new(geo.outputs['Normal'], sn.inputs[0]); sh = ma('MULTIPLY', sh, ma('ADD', 1, ma('MULTIPLY', sn.outputs[1], sky))) # a little light from above
    dk = node('ShaderNodeAttribute', attribute_name='dark'); sh = ma('MULTIPLY', sh, ma('SUBTRACT', 1, dk.outputs['Fac']))
    c = mix(1.0, c, grey(sh), 'MULTIPLY')
    em = node('ShaderNodeEmission', name='COLOUR'); L.new(c, em.inputs[0])
    rn = ma('ADD', rough - .12, ma('MULTIPLY', noise(13, 4, .7, 1.7), .24), True); rn = ma('SUBTRACT', rn, ma('MULTIPLY', e, .15), True); rn = ma('ADD', rn, ma('MULTIPLY', ma('SUBTRACT', 1, near), .2), True)
    cc = node('ShaderNodeCombineColor'); L.new(rn, cc.inputs[0]); cc.inputs[1].default_value = metal
    e2 = node('ShaderNodeEmission', name='SURFACE'); L.new(cc.outputs[0], e2.inputs[0])
    out = node('ShaderNodeOutputMaterial', name='OUT'); L.new(em.outputs[0], out.inputs[0]); node('ShaderNodeTexImage', name='BAKE'); MATS[name] = m
    return m

# ===== the fine and the light copy =====
HI, LO = [], []
def fresh(): reset(); HI.clear(); LO.clear()
def both(o): HI.append(o); LO.append(o); return o # simple parts are the same in both
def flood(o): # everything made with kit's box/lathe... since last time
    for q in list(bpy.context.collection.objects):
        if q not in HI and q not in LO: both(q)
def shape(m, hi, tris, dark=None, more=None, lo=None):
    """hi = (points, triangles). dark(points) -> 0 to 1; more = [(material, fn(points of the middles, normals) -> where)]"""
    flood(None); v, t = hi; o = fromdata(v, t, m); me = o.data
    if dark is not None:
        a = me.attributes.new('dark', 'FLOAT', 'POINT'); P = np.empty(len(me.vertices) * 3); me.vertices.foreach_get('co', P); a.data.foreach_set('value', np.clip(dark(P.reshape(-1, 3)), 0, 1).astype(np.float32))
    if more:
        P = np.empty(len(me.polygons) * 3); me.polygons.foreach_get('center', P); P = P.reshape(-1, 3); nn = np.empty(len(P) * 3); me.polygons.foreach_get('normal', nn); nn = nn.reshape(-1, 3); idx = np.zeros(len(P), np.int32)
        for i, (mm, fn) in enumerate(more): me.materials.append(mm); idx[fn(P, nn)] = i + 1
        me.polygons.foreach_set('material_index', idx)
    HI.append(o); v2, t2 = lo or fewer(v, t, tris); l = fromdata(v2, t2, m); LO.append(l); return o, l
def merge(objs, name):
    dg = bpy.context.evaluated_depsgraph_get(); mats, bm = [], bmesh.new(); lay = bm.faces.layers.int.new('grp'); bm.verts.layers.float.new('dark')
    objs = [o for o in objs if not o.get('cutter')]; groups = sorted({o['g'] for o in objs})
    for o in objs:
        me = bpy.data.meshes.new_from_object(o.evaluated_get(dg)); me.transform(o.matrix_world); ix = []
        for m in o.data.materials:
            if m not in mats: mats.append(m)
            ix.append(mats.index(m))
        n0 = len(bm.faces); bm.from_mesh(me); bm.faces.ensure_lookup_table()
        for f in bm.faces[n0:]: f[lay] = groups.index(o['g']); f.material_index = ix[min(f.material_index, len(ix) - 1)]
        bpy.data.meshes.remove(me)
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 3]); me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    for m in mats: me.materials.append(m)
    o = bpy.data.objects.new(name, me); return o, groups
def unseen(o, groups, keep=()): # throw away what no eye can reach: under the kit, the backs of pouches
    me = o.data; bm = bmesh.new(); bm.from_mesh(me); lay = bm.faces.layers.int['grp']; bm.faces.ensure_lookup_table(); rng = np.random.default_rng(3); gone = []
    D = rng.normal(size=(26, 3)); D /= np.linalg.norm(D, axis=1, keepdims=True); D = [Vector(d) for d in D]
    for g in range(len(groups)):
        fs = [f for f in bm.faces if f[lay] == g]; ids = {}; vs = []; ts = []
        for f in fs:
            r = []
            for v in f.verts:
                if v.index not in ids: ids[v.index] = len(vs); vs.append(v.co.copy())
                r.append(ids[v.index])
            ts.append(r)
        tree = BVHTree.FromPolygons(vs, ts)
        for f in fs:
            c = f.calc_center_median(); n = f.normal; seen = False
            for at in [c] + [c.lerp(v.co, .85) for v in f.verts]:
                p = at + n * .004
                for d in D:
                    d2 = (d + n * 1.02).normalized()
                    if tree.ray_cast(p, d2, 1.2)[0] is None: seen = True; break
                if seen: break
            if not seen: gone.append(f)
    bmesh.ops.delete(bm, geom=gone, context='FACES'); bm.to_mesh(me); bm.free(); return len(gone)
def finish(name, size=1024, samples=16, weights={}, angle=50, margin=.002, normal=0, surface=0, cage=.03):
    """-> light object, groups, pictures; HI and LO are used up"""
    flood(None); lo, groups = merge(LO, 'lo'); hi, _ = merge(HI, 'hi')
    for o in list(bpy.context.collection.objects): bpy.data.objects.remove(o)
    for o in (hi, lo): bpy.context.collection.objects.link(o)
    print('  hidden faces dropped:', unseen(lo, groups), 'of', len(lo.data.polygons), 'left')
    bpy.ops.object.select_all(action='DESELECT'); bpy.context.view_layer.objects.active = lo; lo.select_set(True)
    for p in hi.data.polygons: p.use_smooth = True
    hi.data.set_sharp_from_angle(angle=math.radians(38)); smooth(lo, angle)
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.mesh.select_all(action='SELECT'); bpy.ops.uv.smart_project(angle_limit=math.radians(62), island_margin=margin, area_weight=0, scale_to_bounds=False)
    bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.average_islands_scale(); bpy.ops.object.mode_set(mode='OBJECT')
    me = lo.data; uv = np.empty(len(me.loops) * 2); L = me.uv_layers.active.data; L.foreach_get('uv', uv); uv = uv.reshape(-1, 2); g = np.empty(len(me.polygons), np.int32); me.attributes['grp'].data.foreach_get('value', g)
    k = np.array([weights.get(q, 1.) for q in groups])[np.repeat(g, 3)]; L.foreach_set('uv', (uv * k[:, None]).ravel())
    bpy.ops.object.mode_set(mode='EDIT'); bpy.ops.uv.select_all(action='SELECT'); bpy.ops.uv.pack_islands(rotate=True, margin=margin, shape_method='CONCAVE'); bpy.ops.object.mode_set(mode='OBJECT')
    s = bpy.context.scene; s.render.engine = 'CYCLES'; s.cycles.device = 'CPU'; s.cycles.samples = samples; s.view_settings.view_transform = 'Standard'; s.cycles.use_denoising = False; s.render.threads_mode = 'FIXED'; s.render.threads = 3
    b = s.render.bake; b.margin = 6; b.use_selected_to_active = True; b.cage_extrusion = cage; b.max_ray_distance = cage * 2.4
    holder = bpy.data.materials.new('holder'); holder.use_nodes = True; tx = holder.node_tree.nodes.new('ShaderNodeTexImage'); holder.node_tree.nodes.active = tx
    me.materials.clear(); me.materials.append(holder)
    for p in me.polygons: p.material_index = 0
    hi.select_set(True); lo.select_set(True); bpy.context.view_layer.objects.active = lo; res = {}
    for what, sz in (('COLOUR', size), ('SURFACE', surface), ('NORMAL', normal)):
        if not sz: continue
        img = bpy.data.images.new(name + what, sz, sz); tx.image = img
        if what != 'COLOUR': img.colorspace_settings.name = 'Non-Color'
        for m in hi.data.materials:
            nt = m.node_tree; nt.links.new(nt.nodes[what if what != 'NORMAL' else 'COLOUR'].outputs[0], nt.nodes['OUT'].inputs[0])
        if what == 'NORMAL': bpy.ops.object.bake(type='NORMAL', normal_space='TANGENT', use_selected_to_active=True, cage_extrusion=cage, max_ray_distance=cage * 2.4, margin=6)
        else: bpy.ops.object.bake(type='EMIT', use_selected_to_active=True, cage_extrusion=cage, max_ray_distance=cage * 2.4, margin=6)
        px = np.empty(sz * sz * 4, np.float32); img.pixels.foreach_get(px)
        a = (np.clip(px.reshape(sz, sz, 4)[::-1, :, :3], 0, 1) * 255 + .5).astype(np.uint8); res[what] = Image.fromarray(a); res[what].save(f'{WORK}/{name}-{what}.png')
    bpy.data.objects.remove(hi); return lo, groups, res
def used(im): # how much of the picture is filled
    return float((np.asarray(im).max(2) > 0).mean())
