# The wall reinforcement: rolled steel slats, red beams and clips, the ratchet jack across the middle and the anchors that
# go through the wall and open on the far side. An original design. Run: python3 tools/models/plate.py [-d] [-q]
# Every piece is made round its own middle, +Z out of the wall towards whoever put it up. Slats, beams, bars, tubes and
# rods are stretched along X in the game (Guns/Plate), so nothing on them may look wrong when it's pulled longer.
import sys
from kit import *
M = lambda: dict(
    steel=mat('steel', '5a605f', .5, .8, 1.0, 'aab0ae', grain=.24, gscale=30, dirt=.8),
    dark=mat('dark', '303437', .55, .7, .9, '8a9091', grain=.18, gscale=60, dirt=.6),
    red=mat('red', '8a2320', .55, .1, 1.0, '9c958c', grain=.16, gscale=40, dirt=.6),
    zinc=mat('zinc', '8d8a78', .35, .9, .7, 'c9c5b0', grain=.15, dirt=.55),
    brass=mat('brass', '97743a', .4, .9, .6, 'd3b677', grain=.12, dirt=.5),
    chrome=mat('chrome', '9ea3a6', .22, .95, .4, 'd8dcde', grain=.08, gscale=90, dirt=.35),
    rust=mat('rust', '5d2a20', .7, .35, .9, '9a7a68', grain=.26, gscale=34, dirt=.55),
    grip=mat('grip', '1d1e1f', .8, 0, .4, '55575a', grain=.2))
WHERE = {} # group -> where it was put for the bake, taken off again on the way out
class At:
    def __init__(s, g, o): s.o = Vector(o); group(g); WHERE[g] = np.array(o, float)
    def __call__(s, o): o.data.transform(Matrix.Translation(s.o)); return o
def ngon(r, n=6, turn=0): return [(r * math.cos(2 * math.pi * i / n + turn), r * math.sin(2 * math.pi * i / n + turn)) for i in range(n)]
def flat(m, pts, z0, z1, bev=.008, seg=1): # outline in x, y pushed along z
    o = prism(m, [(-x, y) for x, y in pts], z1 - z0, 0, bev, seg) # made as (z, y) along x, then turned to face +z
    o.data.transform(Matrix.Rotation(math.radians(-90), 4, 'Y')); o.data.transform(Matrix.Translation((0, 0, (z0 + z1) / 2))); return o
def hexbolt(p, m, x, y, z, r=.05, t=.04, washer=None):
    if washer: p(cyl(washer, r * 1.5, .014, (x, y, z + .007), 'z', 14, .003))
    p(flat(m, [(x + a, y + b) for a, b in ngon(r, 6, .3 + x * 7)], z, z + t, .007))
def build():
    m = M()
    # slats: rolled edges that hook into each other. Baked stacked, so the grooves are as dark as they will be on the wall
    prof = [(-.018, -.06), (0, -.115), (.022, -.14), (.05, -.132), (.066, -.098), (.108, -.078), (.118, -.05), (.118, .045), (.106, .072), (.062, .092), (.05, .128), (.02, .134), (-.004, .10), (-.02, .05)]
    for i in range(4):
        p = At('Slat%d' % (i + 1), (0, 6 + i * .25, i * 1e-4)); p(prism(m['steel'], prof, 3, bev=.006, seg=1))
    # head beam: a folded channel with a lip under it; foot: heavier, on a spring box
    p = At('Beam', (0, 4.5, 0)); p(prism(m['red'], [(-.02, -.30), (.10, -.30), (.13, -.27), (.13, -.21), (.25, -.17), (.275, -.13), (.275, .19), (.24, .24), (.10, .28), (-.02, .28)], 3, bev=.014))
    p(prism(m['dark'], [(.0, -.325), (.085, -.325), (.085, -.29), (.0, -.29)], 2.995, bev=.004, seg=1))
    p = At('Foot', (0, 3.4, 0)); p(prism(m['red'], [(-.02, -.2), (.30, -.2), (.33, -.17), (.33, -.05), (.27, .02), (.17, .05), (.15, .16), (.12, .19), (-.02, .19)], 3, bev=.012))
    p = At('Bar', (0, 2.6, 0)); p(prism(m['red'], [(.0, -.085), (.05, -.085), (.058, -.055), (.115, -.045), (.122, -.03), (.122, .03), (.115, .045), (.058, .055), (.05, .085), (.0, .085)], 3, bev=.006, seg=1))
    # side channel, one stud of it: a rack the slats run in
    p = At('Rail', (3, 6, 0)); p(flat(m['dark'], [(-.13, -.5), (.13, -.5), (.13, .5), (-.13, .5)], -.02, .06, 0)); p(box(m['steel'], (.07, 1, .22), (-.095, 0, .1), .012, seg=1)); p(box(m['steel'], (.07, 1, .22), (.095, 0, .1), .012, seg=1))
    for i in range(8): p(box(m['zinc'], (.13, .055, .07), (0, -.4375 + i * .125, .09), .01, seg=1))
    # clips: H-shaped plates holding two slats together
    p = At('Clip', (3, 4.6, 0)); w, h, a, b = .24, .15, .11, .055
    p(flat(m['red'], [(-w, -h), (-w + a, -h), (-w + a + .03, -b), (w - a - .03, -b), (w - a, -h), (w, -h), (w, h), (w - a, h), (w - a - .03, b), (-w + a + .03, b), (-w + a, h), (-w, h)], 0, .05, .009))
    for s in (-1, 1): p(cyl(m['zinc'], .036, .03, (s * .175, 0, .06), 'z', 10, .008))
    p = At('Bolt', (4, 4.6, 0)); hexbolt(p, m['brass'], 0, 0, 0, .062, .06, m['zinc'])
    # end bracket: a tall shoe with ladder ribs that the jack drives into the edge
    p = At('Shoe', (4, 6, 0)); p(box(m['red'], (.30, 1.9, .07), (0, 0, .035), .016)); 
    for s in (-1, 1): p(box(m['red'], (.055, 1.82, .13), (s * .115, 0, .115), .014))
    for i in range(9):
        if i != 4: p(box(m['red'], (.2, .05, .07), (0, -.8 + i * .2, .10), .01, seg=1))
    for y in (-.7, .7): hexbolt(p, m['brass'], 0, y, .075, .06, .07, m['zinc'])
    p(cyl(m['dark'], .19, .22, (0, 0, .19), 'z', 22, .02)); p(cyl(m['zinc'], .10, .05, (0, 0, .315), 'z', 6, .01))
    # jack: gear case with the ratchet wheel on its face
    p = At('Case', (6.2, 6, 0)); p(flat(m['dark'], [(-.72, -.20), (-.60, -.31), (.60, -.31), (.72, -.20), (.72, .20), (.60, .31), (-.60, .31), (-.72, .20)], .0, .30, .03, 2))
    p(flat(m['red'], [(-.56, -.23), (.56, -.23), (.60, -.18), (.60, .18), (.56, .23), (-.56, .23), (-.60, .18), (-.60, -.18)], .29, .335, .012))
    for s in (-1, 1):
        p(cyl(m['zinc'], .165, .12, (s * .75, 0, .17), 'x', 18, .02))
        for y in (-.15, .15): hexbolt(p, m['zinc'], s * .50, y, .335, .04, .035)
    teeth = [(r * math.cos(2 * math.pi * (i + o) / 18), r * math.sin(2 * math.pi * (i + o) / 18)) for i in range(18) for o, r in ((0, .235), (.55, .235), (.62, .195), (.98, .195))]
    p(flat(m['zinc'], teeth, .335, .385, .004)); p(cyl(m['dark'], .15, .05, (0, 0, .405), 'z', 24, .01))
    p(box(m['brass'], (.20, .07, .06), (-.33, .10, .37), .015, (0, 0, -32), 1)) # the pawl
    p = At('Tube', (6.2, 4.8, 0)); p(cyl(m['red'], .13, 2, (0, 0, 0), 'x', 20, .0))
    p = At('Collar', (4.6, 4.6, 0)); p(cyl(m['zinc'], .16, .16, (0, 0, 0), 'x', 20, .02))
    p = At('Rod', (6.2, 4.2, 0)); p(cyl(m['chrome'], .085, 2, (0, 0, 0), 'x', 16, 0))
    # lever: pivots at x = -.9, the grip at the far end
    p = At('Lever', (6.2, 3.4, 0)); p(cyl(m['zinc'], .135, .10, (-.9, 0, 0), 'z', 22, .016)); p(flat(m['zinc'], [(-.9, -.085), (-.2, -.055), (.5, -.055), (.5, .055), (-.2, .055), (-.9, .085)], -.032, .032, .012, 2)); hexbolt(p, m['brass'], -.9, 0, .045, .07, .045)
    p(cyl(m['grip'], .078, .62, (.72, 0, 0), 'x', 18, .02))
    for i in range(6): p(cyl(m['grip'], .09, .035, (.47 + i * .1, 0, 0), 'x', 18, .008))
    # anchor cap on the near side, the pin through the wall, and the four petals that open on the far side (these face -Z)
    p = At('Cap', (4, 3.2, 0)); p(cyl(m['dark'], .15, .06, (0, 0, .03), 'z', 20, .014)); p(cyl(m['zinc'], .10, .06, (0, 0, .08), 'z', 18, .012)); p(flat(m['dark'], ngon(.05), .10, .135, .006))
    p = At('Pin', (6.2, 2.7, 0)); p(cyl(m['zinc'], .065, 1, (0, 0, 0), 'z', 14, 0))
    p = At('Star', (3, 3.2, 0))
    for i in range(4):
        L = .44 if i % 2 == 0 else .40
        v = [(.05, -.072, -.03), (.05, .072, -.03), (.05, 0, -.10), (L * .62, -.05, -.012), (L * .62, .05, -.012), (L * .62, 0, -.062), (L, -.012, .0), (L, .012, .0), (L, 0, -.018), (.05, -.06, .0), (.05, .06, .0), (L * .62, -.04, .004), (L * .62, .04, .004)]
        f = [(0, 3, 5, 2), (2, 5, 4, 1), (3, 6, 8, 5), (5, 8, 7, 4), (9, 10, 12, 11), (11, 12, 7, 6), (0, 9, 11, 3), (3, 11, 6), (1, 4, 12, 10), (4, 7, 12), (6, 7, 8), (0, 2, 1, 10, 9)]
        o = fromdata(v, f, m['rust'], False); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
        o.data.transform(Matrix.Rotation(math.radians(90 * i + 4), 4, 'Z')); p(bevel(o, .006, 1))
    p(cyl(m['dark'], .092, .09, (0, 0, -.07), 'z', 16, .014)); p(flat(m['zinc'], ngon(.05), -.145, -.11, .006))

if __name__ == '__main__':
    draft = '-d' in sys.argv
    reset(); build(); o, groups = join(); smooth(o, 38); unwrap(o, .003, 66)
    im = bake(o, 'Plate', 512 if draft else 1024, 4 if draft else 24)
    parts = corners(o, groups)
    for g in parts: P, uv, no, tri = parts[g]; parts[g] = (P - WHERE[g], uv, no, tri)
    if not draft: module('Plate', parts); picture('Plate_Colour', im['COLOUR'], 84)
    import json
    json.dump({g: {'v': P.tolist(), 'u': uv.tolist(), 'n': no.tolist(), 't': tri.tolist()} for g, (P, uv, no, tri) in parts.items()}, open(f'{WORK}/Plate.json', 'w'))
    if '-q' not in sys.argv: preview(o, 'Plate', [((3.6, 4.4, 9.5), (3.0, 4.4, 0), 52)], (1300, 900), 12)
