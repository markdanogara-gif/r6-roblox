# The melee knife: a fixed-blade field knife, original design, held point-down (Guns/Melee, MeleeClient).
# Handle and Blade are separate so the game can give the steel its shine. +Y = pommel, -Y = point, -Z = the cutting edge; the origin
# is the middle of the fist. Fist is the left glove closed tight on it, in the frame of Guns/Arms' "Hold" hand (whose fingers go round
# a thick rifle grip and would leave a gap). Run: python3 tools/models/knife.py [-q]
from soft import *
from hands import hand, cloths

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
def fist(): # the glove of tools/models/hands.py closed on the handle (its 'Fist' pose), made as a right hand like the others, then turned over
    flood(None); old = set(HI) | set(LO); hand('Fist', cloths())
    for o in (set(HI) | set(LO)) - old: o.data.transform(Matrix.Scale(-1, 4, (1, 0, 0))); o.data.flip_normals()
if __name__ == '__main__':
    fresh(); knife(); fist(); o, groups, im = finish('Knife', 1024, 16, dict(Fist=1.1), angle=45, surface=512, cage=.010)
    module('Knife', corners(o, groups)); picture('Knife_Colour', im['COLOUR'], 88)
    if '-q' not in sys.argv: preview(o, 'Knife', [((1.5, .1, -.5), (0, -.2, 0), 42), ((-1.3, .5, -.7), (0, -.1, .1), 42), ((.8, .9, .9), (0, -.1, 0), 42)], (520, 620), 12)
