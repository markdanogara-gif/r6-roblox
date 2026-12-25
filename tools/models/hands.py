# First-person hands (gloves with hard knuckles and finger guards) in the five poses of tools/meshes/arms.py, and the two
# sleeves (attacker, defender). Run: python3 tools/models/hands.py [-q]. Poses keep the same size, middle and wrist.
import sys
from kit import *
sys.path.insert(0, os.path.join(HERE, '../meshes'))
import arms
def T(p, press):
    if not press: return Vector(p)
    x, y, z = p; z += .06; return Vector((x, -.985 * z - .1 * y, y - .1 * z - .1))
def guard(m, at, out, along, size): # a small hard plate lying on the hand: size = across, thick, along
    y = Vector(out).normalized(); z = Vector(along); z = (z - y * z.dot(y)).normalized(); x = y.cross(z)
    o = box(m, size, (0, 0, 0), .009, seg=2); o.data.transform(Matrix.Translation(at) @ Matrix((x, y, z)).transposed().to_4x4()); return o
OFF = {'Grip': 0, 'Hold': 2, 'Support': 4, 'Open': 6, 'Press': 8}
def hands():
    glove = mat('glove', '6b5a42', .85, 0, .3, 'a08c6a', grain=.22, gscale=170, dirt=.6, fold=.16); hard = mat('hard', '2a2b2e', .5, 0, .6, '74787e', grain=.15)
    palm = mat('palm', '3c342a', .8, 0, .3, '7a6a52', grain=.25, gscale=150, dirt=.6); strap = mat('strap', '34332f', .85, 0, .3, grain=.3, gscale=150)
    ends = {}
    small, arms.fast_simplification.simplify = arms.fast_simplification.simplify, None
    arms.fast_simplification.simplify = lambda v, t, target_count, agg: small(v, t, target_count=1900, agg=3)
    made = arms.build()
    for pose, x in OFF.items():
        group(pose); (v, t), w = made[pose]; ends[pose] = w; o = fromdata(v, t, glove); me = o.data; me.materials.append(palm)
        # the inside of the hand is darker leather
        inner = {'Grip': (-.82, 0, -.57), 'Hold': (-.82, 0, -.57), 'Support': (0, 1, 0), 'Open': (0, -1, 0), 'Press': (0, -.1, -1)}[pose]
        n0 = len(bpy.context.collection.objects)
        for p in me.polygons:
            if p.normal.dot(Vector(inner)) > .55: p.material_index = 1
        if pose in ('Grip', 'Hold'):
            for i, y in enumerate((.035, -.065, -.142, -.215)):
                k = .008 * max(i - 1, 0)
                guard(hard, (.200 - k, y, .055), (1, 0, .15), (-.15, 0, 1), (.062, .022, .07))
                if i or pose == 'Hold': guard(hard, (.176 - k, y - .003, -.055), (1, 0, -.35), (-.35, 0, -1), (.05, .016, .07))
            guard(hard, (.178, -.10, .19), (.82, 0, .57), (-.57, 0, .82), (.17, .02, .08))
            c, b = Vector((.115, -.16, .36)), Vector((.12, -.25, 1)).normalized()
        elif pose == 'Support':
            for i, z in enumerate((-.125, -.045, .035, .11)):
                guard(hard, (-.105, -.098, z), (-.35, -1, 0), (1, -.35, 0), (.06, .022, .07)); guard(hard, (-.212, -.045, z - .003), (-1, -.5, 0), (.5, -1, 0), (.05, .016, .06))
            guard(hard, (.03, -.112, .03), (0, -1, 0), (0, 0, 1), (.13, .02, .16)); c, b = Vector((.13, -.13, .25)), Vector((.35, -.55, 1)).normalized()
        else:
            pr = pose == 'Press'
            for i, (x0, l, a) in enumerate(((-.095, .245, -.10), (-.032, .275, -.02), (.034, .255, .05), (.096, .20, .14))):
                z = -.35 + (.02 if i in (0, 2) else .05 if i == 3 else 0)
                for y, zz, s in ((.048, z + .015, (.058, .022, .07)), (.044, z - l * .45, (.046, .016, .06))):
                    at = (x0 + a * max(z - zz, 0), y, zz); u = T((at[0], y + .1, zz), pr) - T(at, pr); al = T((at[0], y, zz + .1), pr) - T(at, pr); guard(hard, T(at, pr), u, al, s)
            at = (0, .05, -.21); guard(hard, T(at, pr), T((0, .15, -.21), pr) - T(at, pr), T((0, .05, -.11), pr) - T(at, pr), (.16, .02, .09)); c, b = Vector((0, 0, 0)), Vector((0, 0, 1))
        q = (-b).to_track_quat('-Z', 'Y').to_matrix().to_4x4() # wrist strap
        o2 = lathe(strap, [(.012, .098), (.0, .102), (-.045, .102), (-.057, .098)], n=18); o2.data.transform(Matrix.Translation(c) @ q @ Matrix.Rotation(math.pi, 4, 'Y')); o2.data.flip_normals() if False else None
        for ob in list(bpy.context.collection.objects)[n0 - 1:]: ob.data.transform(Matrix.Translation((x, 0, 0)))
    return ends
def sleeve(who):
    a = who == 'Attack'
    m = mat('cloth', '56616c' if a else '6b6a4c', .9, 0, .15, grain=.2, gscale=150, dirt=.55, fold=.4, camo=('3d4650', '7b8690', '2b3138') if a else None, cscale=9)
    hem = mat('hem', '3b434b' if a else '4a4a36', .9, 0, .2, grain=.25, gscale=170)
    group('Sleeve'); n, k = 64, 30; v, f = [], []
    for i in range(n):
        q = i / (n - 1); z = q - .5; r = .098 + .052 * min(1, q / .62) ** .8 - .012 * max(0, (q - .7) / .3)
        for j in range(k):
            t = 2 * math.pi * j / k
            w = .7 * (.009 * math.sin(q * 44 + 1.9 * math.sin(t * 2 + q * 9)) * (.3 + q) + .006 * math.sin(q * 71 + t * 3 + 2 * math.sin(t))) if q > .07 else 0
            v.append(((r + w) * 1.06 * math.cos(t), (r + w) * .95 * math.sin(t) - .012 * math.sin(math.pi * q), z))
    for i in range(n - 1):
        for j in range(k): p, q = i * k + j, i * k + (j + 1) % k; f.append((p, q, q + k, p + k))
    f += [tuple(range(k))[::-1], tuple(range((n - 1) * k, n * k))]
    o = fromdata(v, f, m); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    d = o.modifiers.new('d', 'DECIMATE'); d.ratio = .8
    lathe(hem, [(-.02, .100), (-.015, .110), (.028, .110), (.033, .100)], (0, 0, -.46), n=22)
if __name__ == '__main__':
    reset(); ends = hands(); o, groups = join(); smooth(o, 50); unwrap(o, .002); im = bake(o, 'Hands', 1024, 16, surface=False)
    parts = corners(o, groups)
    for g in parts: P = parts[g]; parts[g] = (P[0] - np.array((OFF[g], 0, 0)), *P[1:])
    module('Hands', parts, {g: 'w = V(%.4f, %.4f, %.4f), ' % ends[g] for g in parts}); picture('Hands_Colour', im['COLOUR'], 84)
    if '-q' not in sys.argv: preview(o, 'Hands', [((OFF[p] + e[0], e[1], e[2]), (OFF[p], 0 if p != 'Press' else .25, 0), 40) for p, e in (('Grip', (1.3, .5, .5)), ('Support', (-1.2, -.3, .7)), ('Open', (-.4, 1.4, .5)))], (450, 400), 8)
    for who in ('Attack', 'Defense'):
        reset(); sleeve(who); o, groups = join(); smooth(o, 60); unwrap(o, .003, 80); im = bake(o, 'Sleeve' + who, 512, 24, surface=False); parts = corners(o, groups)
        module('Sleeve' + who, parts); picture('Sleeve' + who + '_Colour', im['COLOUR'], 86)
        if '-q' not in sys.argv: preview(o, 'Sleeve' + who, [((1.0, 1.1, -.6), (0, 0, 0), 40)], (450, 400), 8)
