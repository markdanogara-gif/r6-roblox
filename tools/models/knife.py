# The melee knife: a fixed-blade field knife, original design, held point-down (Guns/Melee, MeleeClient).
# Handle and Blade are separate so the game can give the steel its shine. +Y = pommel, -Y = point, -Z = the cutting edge; the origin
# is the middle of the fist. Fist is the left glove closed tight on it, in the frame of Guns/Arms' "Hold" hand (whose fingers go round
# a thick rifle grip and would leave a gap). Run: python3 tools/models/knife.py [-q]
from kit import *
from hands import guard, arms

def blade(flat, edge):
    # sections from the guard to the point: y, back of the blade, where the grind starts, cutting edge, half thickness
    S = [(-.235, .062, .000, -.062, .017), (-.275, .062, -.006, -.066, .017), (-.33, .062, -.012, -.074, .017), (-.44, .062, -.014, -.080, .0165),
         (-.54, .060, -.012, -.078, .016), (-.61, .052, -.010, -.071, .0145), (-.67, .036, -.010, -.058, .012), (-.72, .012, -.012, -.040, .008), (-.752, -.016, -.018, -.023, .002)]
    def loft(m, cols):
        v = [p for s in S for p in cols(s)]; k = len(cols(S[0])); f = []
        for i in range(len(S) - 1):
            for j in range(k - 1): a = i * k + j; f.append((a, a + 1, a + k + 1, a + k))
        return fromdata(v, f, m, False)
    loft(flat, lambda s: [(s[4], s[0], s[2]), (s[4], s[0], s[1] - .012), (s[4] * .55, s[0], s[1]), (-s[4] * .55, s[0], s[1]), (-s[4], s[0], s[1] - .012), (-s[4], s[0], s[2])])
    loft(edge, lambda s: [(-s[4], s[0], s[2]), (0, s[0], s[3])]); loft(edge, lambda s: [(0, s[0], s[3]), (s[4], s[0], s[2])])
    for o in list(bpy.context.collection.objects)[-3:]:
        bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for q in bm.faces: # an open strip: outwards is away from the middle plane
            c = q.calc_center_median()
            if q.normal.dot(Vector((c.x * 6, 0, c.z - (.0 if m_is_flat(o, flat) else -.01)))) < 0: q.normal_flip()
        bm.to_mesh(o.data); bm.free()
    for i in range(6): # teeth along the back, near the guard
        prism(flat, [(.056, 0), (.056, .018), (.076, .004)], .022, bev=.002, seg=1).data.transform(Matrix.Translation((0, -.385 - i * .021, 0)))
def m_is_flat(o, flat): return o.data.materials[0] == flat

def knife():
    grip = mat('grip', '1b1c1e', .82, 0, .35, '3c3e41', grain=.35, gscale=190, dirt=.6)
    steel = mat('steel', '5b5e62', .42, .8, .7, 'b9bdc2', grain=.1, dirt=.4); dark = mat('dark', '17181a', .5, .6, .8, '8a8e93', grain=.12)
    flat = mat('flat', '4a4d51', .45, .85, .6, 'a7abb0', grain=.12, gscale=120, dirt=.3); edge = mat('edge', 'aeb3b8', .25, .95, .3, 'e2e5e8', grain=.05, dirt=.1)
    group('Handle')
    # slabs with finger swells, either side of a steel tang
    out = [(.066, -.20), (.074, -.13), (.066, -.05), (.072, .04), (.066, .13), (.076, .22), (.068, .262), (-.060, .262), (-.074, .225), (-.056, .165), (-.070, .10), (-.056, .035), (-.070, -.03), (-.056, -.095), (-.072, -.16), (-.066, -.20)]
    for s in (-1, 1): prism(grip, out, .036, s * .026, .012, 2)
    prism(steel, [(z * 1.02, y) for z, y in out[:7]] + [(-.062, .27)] + [(z * 1.02, y) for z, y in out[8:]], .02, 0, .003, 1)
    for i in range(9): # grooves cut across the slabs
        y = -.15 + i * .042
        for s in (-1, 1): box(dark, (.004, .008, .098), (s * .0445, y, 0), .001, seg=1)
    for y in (-.172, .2): # rivets
        for s in (-1, 1): bolt(steel, (s * .045, y, .004), .016, 'x', .008)
    # pommel cap with a lanyard hole
    cap = prism(dark, [(-.062, .245), (-.070, .262), (-.060, .318), (-.036, .342), (.034, .342), (.060, .318), (.068, .262), (.062, .245)], .082, 0, .012, 2)
    cut(cap, cyl(dark, .018, .3, (0, .30, .018), 'x', 14, 0))
    for s in (-1, 1): bolt(steel, (s * .041, .29, -.030), .011, 'x', .008)
    box(dark, (.11, .034, .215), (0, -.217, -.012), .012, taper=(.86, .95)); box(steel, (.07, .012, .15), (0, -.238, -.004), .004, seg=1) # guard
    group('Blade'); blade(flat, edge)
LEAN = math.tan(math.radians(26)) # the handle leans back towards the wrist (Melee.GRIP)
def fist(): # shaped as a right hand like the others, then turned over
    glove = mat('glove', '6b5a42', .85, 0, .3, 'a08c6a', grain=.22, gscale=170, dirt=.6, fold=.16); hard = mat('hard', '2a2b2e', .5, 0, .6, '74787e', grain=.15)
    palm = mat('palm', '3c342a', .8, 0, .3, '7a6a52', grain=.25, gscale=150, dirt=.6); strap = mat('strap', '34332f', .85, 0, .3, grain=.3, gscale=150)
    group('Fist'); n0 = set(bpy.context.collection.objects)
    f = arms.Field((-.27, -.42, -.36), (.32, .24, .62))
    n, side = arms.A(-.82, 0, -.57), arms.A(.57, 0, -.82)
    f.join(f.box((.118, -.115, .17), side, (0, 1, 0), n, (.12, .15, .055), .05), 0)
    f.join(f.capsule((.07, -.01, .25), (.03, -.02, .24), .066, .06), .05); f.join(f.capsule((.07, -.2, .25), (.10, -.05, .29), .065, .06), .05)
    rows = []
    for i, y in enumerate((.018, -.062, -.140, -.212)):
        z = .08 + (y + .1) * LEAN; r = .043 - .003 * i; k = .008 * max(i - 1, 0); rows.append((y, z, k))
        rows[-1] += (arms.chain(f, [(.163 - k, y, z + .0), (.120 - k, y, z - .108), (-.012, y - .004, z - .122), (-.088, y - .006, z - .045), (-.080, y - .006, z + .05)], r, r * .82),)
    f.join(arms.np.minimum.reduce([r[3] for r in rows]), .02)
    f.join(arms.chain(f, [(.05, -.01, .26), (-.07, .02, .235), (-.128, .012, .13), (-.128, -.028, .02)], .056, .038), .018) # thumb over the fingertips
    arms.cuff(f, (.115, -.16, .36), (.12, -.25, 1))
    small, arms.fast_simplification.simplify = arms.fast_simplification.simplify, lambda v, t, target_count, agg: (v, t)
    v, t = arms.mesh(f, 0); arms.fast_simplification.simplify = small
    v, t = small(v.astype('float32'), t.astype('int32'), target_count=3600, agg=3)
    o = fromdata(v, t, glove); o.data.materials.append(palm)
    for q in o.data.polygons:
        if q.normal.dot(Vector((-.82, 0, -.57))) > .55 and q.center.z > .1: q.material_index = 1
    for y, z, k, _ in rows: # knuckles and the backs of the fingers
        guard(hard, (.198 - k, y, z + .005), (1, 0, .1), (-.1, 0, 1), (.062, .022, .07)); guard(hard, (.150 - k, y, z - .105), (.7, 0, -.7), (-.7, 0, -.7), (.05, .016, .066))
        guard(hard, (.045 - k, y - .002, z - .160), (.08, 0, -1), (-1, 0, -.08), (.048, .014, .062))
    guard(hard, (.180, -.10, .19), (.82, 0, .57), (-.57, 0, .82), (.17, .02, .08)) # back of the hand
    guard(hard, (-.112, .052, .185), (-.75, .65, 0), (-.35, -.05, 1), (.052, .014, .07)) # thumb
    c, b = Vector((.115, -.16, .36)), Vector((.12, -.25, 1)).normalized(); q = (-b).to_track_quat('-Z', 'Y').to_matrix().to_4x4()
    o2 = lathe(strap, [(.012, .098), (.0, .102), (-.045, .102), (-.057, .098)], n=18); o2.data.transform(Matrix.Translation(c) @ q @ Matrix.Rotation(math.pi, 4, 'Y'))
    guard(hard, c + b * .022 + Vector((-.103, 0, .01)), (-1, 0, .12), b, (.06, .016, .038)) # its buckle, on the side you see
    for o in set(bpy.context.collection.objects) - n0: o.data.transform(Matrix.Scale(-1, 4, (1, 0, 0))); o.data.flip_normals()
if __name__ == '__main__':
    reset(); knife(); fist(); o, groups = join(); smooth(o, 35); unwrap(o, .004); im = bake(o, 'Knife', 1024, 16, surface=True)
    module('Knife', corners(o, groups)); picture('Knife_Colour', im['COLOUR'], 88)
    if '-q' not in sys.argv: preview(o, 'Knife', [((1.5, .1, -.5), (0, -.2, 0), 42), ((.8, .9, -.9), (0, -.1, 0), 42)], (520, 620), 12)
