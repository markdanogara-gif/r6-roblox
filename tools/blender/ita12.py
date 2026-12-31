# The ITA 12, a short pump shotgun without a stock (Kiln's second sidearm): writes src/shared/Guns/Skins/ITA12_Mesh1.lua.
# Our own model, drawn from general proportions. Run: python tools/blender/ita12.py <repo>   (needs bpy)
# Gun space: +x right, +y up, -z forward, 1 unit = 1 stud. Parts that move have their own mesh (Moves in Guns/Models).
import bpy, math, sys, re
from mathutils import Vector
from pathlib import Path
from math import sin, cos, pi
root = Path(sys.argv[-1]); src = root / 'src/shared/Guns'
bpy.ops.wm.read_factory_settings(use_empty=True)
abc = re.search('local ALPHABET = "([^"]+)', (src / 'Skin.lua').read_text()).group(1); B = len(abc)
def enc(i): return abc[i // B] + abc[i % B]
def q(x): return enc(round(max(0, min(1, x)) * (B * B - 1)))
def v(a): return 'V(' + ','.join('%.6f' % x for x in a) + ')'
colors = dict(Body=(46, 48, 51), Black=(27, 28, 30), Steel=(92, 91, 88), Pump=(33, 34, 36), Bolt=(120, 118, 112), Trigger=(60, 60, 60), Cut_Irons_Post=(35, 35, 36), Shell=(166, 44, 34))
groups = {}
def mesh(k, vs, faces):
    m = bpy.data.meshes.new(k); m.from_pydata(vs, [], faces); m.update(); groups.setdefault(k, []).append(m)
def loft(k, rings): # closed rings of the same count, front to back
    n = len(rings[0]); vs = [p for r in rings for p in r]; f = [tuple(range(n))[::-1], tuple(range(n * (len(rings) - 1), n * len(rings)))]
    for j in range(len(rings) - 1):
        f += [(j * n + i, j * n + (i + 1) % n, (j + 1) * n + (i + 1) % n, (j + 1) * n + i) for i in range(n)]
    mesh(k, vs, f)
def oval(w, h, b): return [(-w/2+b, -h/2), (w/2-b, -h/2), (w/2, -h/2+b), (w/2, h/2-b), (w/2-b, h/2), (-w/2+b, h/2), (-w/2, h/2-b), (-w/2, -h/2+b)]
def box(k, z, y, d, h, w, x=0, a=0, b=.009):
    b = min(b, h * .35, w * .35)
    loft(k, [[(x + i, y + j * cos(a) - l * sin(a), z + l * cos(a) + j * sin(a)) for i, j in oval(w, h, b)] for l in (-d/2, d/2)])
def soft(k, z, y, d, h, w, x=0, b=.04, e=.02): # a box with its ends rounded off too
    loft(k, [[(x + i, y + j, z + l) for i, j in oval(w - s, h - s, b)] for l, s in ((-d/2, e * 2), (-d/2 + e, 0), (d/2 - e, 0), (d/2, e * 2))])
def tube(k, z, y, d, r, x=0, side=False, n=18, r2=None):
    rings = []
    for l, rr in ((-d/2, r), (d/2, r2 or r)):
        rings.append([(x + l, y + rr * sin(2*pi*i/n), z - rr * cos(2*pi*i/n)) if side else (x + rr * cos(2*pi*i/n), y + rr * sin(2*pi*i/n), z + l) for i in range(n)])
    loft(k, rings)
# receiver: a rounded block with a lower tray and a sloped back
soft('Body', -.36, .215, .98, .25, .19, b=.05)
box('Body', -.30, .075, .74, .07, .165, b=.02)
box('Body', .135, .20, .07, .17, .15, a=.35, b=.03)
box('Black', -.47, .268, .40, .085, .012, .092)                 # ejection port, right side
box('Bolt', -.47, .268, .36, .065, .014, .096)
tube('Bolt', -.60, .262, .10, .017, .135, True, 10)              # its handle
box('Black', -.52, .038, .36, .02, .10)                          # loading port underneath
for s in (-1, 1):
    for z, y in ((-.09, .13), (-.27, .105), (.03, .24)): tube('Steel', z, y, .012, .017, s * .094, True, 10); tube('Black', z, y, .015, .008, s * .094, True, 6)
tube('Steel', -.03, .155, .022, .02, .096, True, 10)             # safety
# barrel over the magazine tube, joined at the front
tube('Body', -1.42, .275, 1.24, .066)
tube('Steel', -2.035, .275, .03, .062); tube('Black', -2.052, .275, .006, .046)
tube('Body', -1.33, .135, 1.10, .058); tube('Black', -1.90, .135, .07, .064, r2=.06); tube('Steel', -1.945, .135, .02, .03)
box('Black', -1.80, .205, .075, .16, .075, b=.02)
tube('Black', -.89, .275, .09, .08); tube('Black', -.88, .135, .07, .072)
# rail with teeth, a flip-up rear ring and the front post
box('Black', -.40, .352, .72, .03, .11)
for i in range(11): box('Black', -.715 + i * .063, .375, .036, .022, .125)
for s in (-1, 1): box('Cut_Irons_Post', -.09, .43, .05, .10, .016, s * .04)
box('Cut_Irons_Post', -.09, .392, .06, .022, .096); box('Cut_Irons_Post', -.09, .483, .03, .016, .066)
box('Body', -1.93, .355, .09, .05, .03, a=-.2); box('Steel', -1.945, .405, .022, .062, .018)
# pump: ribbed, with a hand stop at the front
soft('Pump', -1.27, .125, .56, .19, .18, b=.055)
for i in range(8): box('Pump', -1.50 + i * .066, .118, .03, .205, .194, b=.06)
box('Pump', -1.535, .015, .07, .12, .11, a=-.25, b=.02)
for s in (-1, 1): box('Steel', -.93, .135, .34, .03, .012, s * .066)
# pistol grip, a rounded heel instead of a stock, the guard and the trigger
rings = []
for f, z, y, d, w in ((0, .035, .075, .26, .15), (.2, .06, -.04, .215, .148), (.45, .098, -.17, .215, .152), (.75, .14, -.33, .225, .156), (1, .165, -.43, .235, .15)):
    rings.append([(w/2 * sx, y, z + d/2 * sz) for sx, sz in ((-1, -.55), (-.55, -1), (.55, -1), (1, -.55), (1, .55), (.55, 1), (-.55, 1), (-1, .55))])
loft('Black', rings)
for i in range(6): box('Body', .073 + i * .016, -.10 - i * .05, .19, .016, .162, a=-.25)
box('Black', -.175, -.075, .25, .024, .06); box('Black', -.295, -.015, .024, .13, .06, a=-.2)
tube('Black', .20, .10, .05, .03, 0, True, 12)                   # sling loop
box('Trigger', -.165, .0, .026, .105, .034, a=.28)
# one shell, moved into the tube by the reload (GunClient)
tube('Shell', 0, 0, .22, .045); tube('Shell', -.13, 0, .06, .046, r2=.047)
out = ['local V=Vector3.new', 'return {']; total = 0
for k, ms in groups.items():
    pts, ns, ts = [], [], []
    for m in ms:
        m.calc_loop_triangles(); seen = {}; total += len(m.loop_triangles)
        for t in m.loop_triangles:
            n = t.normal
            for i in t.vertices:
                key = (i, tuple(round(x, 4) for x in n))
                if key not in seen:
                    seen[key] = len(pts); pts.append(m.vertices[i].co.copy())
                    a, b, c = n / sum(abs(x) for x in n)
                    if c < 0: a, b = math.copysign(1 - abs(b), a), math.copysign(1 - abs(a), b)
                    ns.append(q(a * .5 + .5) + q(b * .5 + .5))
                ts.append(enc(seen[key]))
    lo = Vector(map(min, zip(*pts))); hi = Vector(map(max, zip(*pts))); size = hi - lo
    out.append('%s={tint=Color3.fromRGB%s,size=%s,c=%s,verts="%s",uvs="%s",normals="%s",tris="%s"},' % (k, colors[k], v(size), v((hi + lo) / 2),
        ''.join(q((p[j] - lo[j]) / size[j]) for p in pts for j in range(3)), q(.5) * 2 * len(pts), ''.join(ns), ''.join(ts)))
(src / 'Skins/ITA12_Mesh1.lua').write_text('\n'.join(out + ['}']))
print('ITA12', total, 'triangles')
