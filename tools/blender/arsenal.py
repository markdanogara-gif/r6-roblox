# Nine guns for the operators added on 31 December: writes src/shared/Guns/Skins/<id>_Mesh1.lua.
# Our own models, drawn from the general proportions of the real weapons. Run: python tools/blender/arsenal.py <repo> [id,id]   (needs bpy)
# Gun space: +x right, +y up, -z forward, 1 unit = 1 stud. Mag and Charge move (Guns/Models), so they have their own mesh.
import bpy, math, sys, re
from mathutils import Vector
from pathlib import Path
from math import sin, cos, pi
root = Path(sys.argv[1]); src = root / 'src/shared/Guns'; only = sys.argv[2].split(',') if len(sys.argv) > 2 else None
bpy.ops.wm.read_factory_settings(use_empty=True)
abc = re.search('local ALPHABET = "([^"]+)', (src / 'Skin.lua').read_text()).group(1); B = len(abc)
def enc(i): return abc[i // B] + abc[i % B]
def q(x): return enc(round(max(0, min(1, x)) * (B * B - 1)))
def v(a): return 'V(' + ','.join('%.6f' % x for x in a) + ')'
groups = {}
def mesh(k, vs, faces):
    m = bpy.data.meshes.new(k); m.from_pydata(vs, [], faces); m.update(); groups.setdefault(k, []).append(m)
def loft(k, rings):
    n = len(rings[0]); vs = [p for r in rings for p in r]; f = [tuple(range(n))[::-1], tuple(range(n * (len(rings) - 1), n * len(rings)))]
    for j in range(len(rings) - 1): f += [(j*n+i, j*n+(i+1) % n, (j+1)*n+(i+1) % n, (j+1)*n+i) for i in range(n)]
    mesh(k, vs, f)
def oval(w, h, b): return [(-w/2+b, -h/2), (w/2-b, -h/2), (w/2, -h/2+b), (w/2, h/2-b), (w/2-b, h/2), (-w/2+b, h/2), (-w/2, h/2-b), (-w/2, -h/2+b)]
def box(k, z, y, d, h, w, x=0, a=0, b=.009):
    b = min(b, h * .35, w * .35)
    loft(k, [[(x + i, y + j * cos(a) - l * sin(a), z + l * cos(a) + j * sin(a)) for i, j in oval(w, h, b)] for l in (-d/2, d/2)])
def body(k, prof, b=.03): # rounded sections along the gun: (z, y middle, height, width)
    loft(k, [[(i, y + j, z) for i, j in oval(w, h, min(b, h * .35, w * .35))] for z, y, h, w in prof])
def tube(k, z, y, d, r, x=0, side=False, n=18, r2=None):
    rings = []
    for l, rr in ((-d/2, r), (d/2, r2 or r)):
        rings.append([(x + l, y + rr * sin(2*pi*i/n), z - rr * cos(2*pi*i/n)) if side else (x + rr * cos(2*pi*i/n), y + rr * sin(2*pi*i/n), z + l) for i in range(n)])
    loft(k, rings)
def pin(z, y, x, r=.017):
    for s in (-1, 1): tube('Steel', z, y, .012, r, s * x, True, 10); tube('Black', z, y, .016, r * .5, s * x, True, 6)
def rail(z0, z1, y=.462, w=.137): # top rail with teeth, front to back; the teeth end at y + .04
    box('Black', (z0 + z1) / 2, y, z1 - z0, .036, w); box('Black', (z0 + z1) / 2, y - .045, z1 - z0 - .03, .07, w * .8)  # and what it stands on
    for i in range(int((z1 - z0) / .072)): box('Black', z1 - .04 - i * .072, y + .028, .041, .023, w + .024)
def grip(z=.05, k='Black', lean=.32):
    rings = []
    for f, d, w in ((0, .25, .15), (.25, .2, .15), (.5, .205, .155), (.8, .215, .16), (1, .225, .15)):
        y = .06 - f * .52; c = z + lean * f * .42 - .04
        rings.append([(w/2 * sx, y, c + d/2 * sz) for sx, sz in ((-1, -.55), (-.55, -1), (.55, -1), (1, -.55), (1, .55), (.55, 1), (-.55, 1), (-1, .55))])
    loft(k, rings)
    for i in range(7): box('Steel' if k == 'Black' else 'Black', z - .015 + i * lean * .06, -.1 - i * .046, .15, .012, .163, a=-.2)
def guard(z=-.18):
    box('Black', z, -.118, .28, .026, .066); box('Black', z - .14, -.05, .03, .15, .065, a=-.19); box('Black', z + .02, -.03, .029, .113, .037, a=.26)
def mag(z, y, long, d=.2, w=.129, curve=.14, lean=.07, ribs=True, n=9):
    for i in range(n):
        f = (i + .5) / n; zz = z - lean * f - curve * f * f
        box('Mag', zz, y - f * long, d, long / n * 1.22, w, a=lean / long + 2 * curve * f / long, b=.016)
    box('Mag', zz - .01, y - long - .01, d + .035, .045, w + .02, a=lean / long + 2 * curve / long)
    if ribs:
        for i in range(3): f = .4 + i * .2; box('Mag', z - lean * f - curve * f * f, y - f * long, d * .72, .02, w + .014, a=lean / long + 2 * curve * f / long)
def drum(z, y, r, w):
    tube('Mag', z, y, w, r, 0, True, 28); tube('Mag', z, y, w + .03, r * .55, 0, True, 20); box('Mag', z, y + r * .9, .22, .2, .14)
def muzzle(end, y=.283, cage=True):
    tube('Black', end + .17, y, .34, .046); tube('Steel', end + .07, y, .14, .062)
    if cage:
        for i in range(6): a = i * pi / 3; box('Black', end + .07, y + .055 * sin(a), .09, .02, .02, .055 * cos(a))
    tube('Black', end + .003, y, .006, .036)
def stock_tube(z1, y=.24, butt=.5, k='Body'): # a buffer tube and a skeleton stock on it
    tube('Black', .52, y, .5, .062); body(k, [(.52, y - .02, .2, .15), (.75, y - .05, .25, .16), (z1 - .1, y - .1, .42, .15), (z1, y - .11, butt, .15)], .04)
    box('Black', z1 + .02, y - .11, .05, butt + .01, .165); box('Black', z1 - .28, y - .16, .16, .08, .155, a=.2)
def quad(z0, z1, y=.25, h=.27, w=.23, slots=6, k='Body'): # handguard with rails either side
    body(k, [(z0, y, h * .94, w * .94), (z0 + .03, y, h, w), (z1, y, h, w)], .05)
    for i in range(slots):
        z = z0 + (i + .5) * (z1 - z0) / slots
        for s in (-1, 1): box('Black', z, y + .02, (z1 - z0) / slots * .62, .085, .02, s * w / 2, b=.02)
    box('Black', (z0 + z1) / 2, y - h / 2 - .008, z1 - z0 - .1, .03, .12)
def port(z, y=.29, d=.36):
    box('Black', z, y, d + .04, .1, .012, .112); box('Steel', z + .02, y, d - .04, .06, .013, .117)
def charge(z, y, x=-.14): box('Charge', z, y, .1, .05, .1, x); box('Charge', z, y, .055, .062, .045, x * 1.35)
def posts(z0, z1, y): # flip-up iron sights standing on the rail (they go when another sight is on)
    for z in (z0, z1):
        box('Cut_Optic_Post', z, y + .02, .068, .05, .062)
        for s in (-1, 1): box('Cut_Optic_Post', z, y + .075, .05, .092, .018, s * .05)
        box('Cut_Optic_Post', z, y + .06, .03, .067, .012)

GUNS = {}
def gun(id, **colors): 
    def deco(f): GUNS[id] = (f, dict(dict(Body=(52, 54, 57), Black=(27, 28, 30), Steel=(92, 91, 88), Mag=(58, 58, 58), Charge=(78, 76, 72), Cut_Optic_Post=(35, 34, 33)), **colors)); return f
    return deco
@gun('L85', Body=(72, 74, 62), Mag=(66, 67, 66))
def _():  # bullpup: everything behind the grip, a long flat receiver
    body('Black', [(-.85, .33, .16, .15), (-.7, .32, .24, .19), (.9, .31, .26, .2), (1.02, .27, .3, .19)], .05)
    body('Body', [(.28, .16, .2, .19), (.45, .1, .3, .2), (.95, .08, .36, .2), (1.08, .05, .5, .19)], .05); box('Black', 1.11, .05, .05, .52, .2)
    body('Body', [(-1.18, .2, .2, .19), (-1.1, .2, .27, .23), (-.55, .18, .3, .24), (-.25, .16, .22, .2), (.32, .13, .2, .18)], .06)
    for i in range(5):
        for s in (-1, 1): box('Black', -1.06 + i * .11, .25, .06, .07, .02, s * .115, a=.3)
    port(.5); charge(-.08, .37, .15); rail(-.72, .2); posts(-.66, .12, .5); grip(.06, 'Body', .22); guard(-.17)
    body('Black', [(.52, 0, .18, .17), (.8, 0, .18, .17)]); mag(.67, -.02, .62, .22, .13, .12, .02)
    tube('Black', -1.45, .283, .7, .043); box('Black', -1.27, .33, .1, .14, .09); muzzle(-1.95); pin(.36, .2, .1); pin(.92, .16, .1); pin(-.36, .2, .1)
@gun('AUG', Body=(92, 98, 78), Mag=(104, 108, 92))
def _():
    body('Body', [(-.42, .15, .2, .17), (-.2, .16, .28, .21), (.45, .14, .36, .22), (.9, .08, .46, .22), (1.05, .05, .52, .2)], .07); box('Black', 1.08, .05, .05, .53, .21, b=.05)
    body('Black', [(-.8, .32, .16, .15), (-.7, .33, .22, .17), (.32, .35, .2, .16)], .04); rail(-.75, .25)
    posts(-.7, .16, .5); port(.55, .24); charge(-.5, .36)
    grip(.03, 'Body', .2); body('Body', [(-.42, -.32, .1, .12), (-.36, -.38, .1, .13), (.05, -.4, .09, .13), (.14, -.38, .08, .12)], .03)  # the guard goes round the whole hand
    box('Body', -.42, -.1, .07, .5, .1, a=-.08, b=.02); box('Black', -.16, -.03, .03, .12, .04, a=.2)
    body('Black', [(.55, -.06, .14, .17), (.83, -.06, .14, .17)]); mag(.69, -.08, .56, .22, .125, .14, .03)
    tube('Black', -1.1, .283, .9, .05); tube('Steel', -.84, .24, .12, .075); box('Black', -.93, .2, .14, .12, .1, b=.03); loft('Body', [[(x * w, y, -.93 + z * d) for x, z in ((-.5, -1), (.5, -1), (1, -.5), (1, .5), (.5, 1), (-.5, 1), (-1, .5), (-1, -.5))] for y, w, d in ((.16, .045, .05), (.1, .052, .065), (-.12, .055, .07), (-.3, .058, .075), (-.36, .045, .06))])
    muzzle(-1.72); pin(.3, .1, .112); pin(.88, .12, .112)
@gun('G36C', Body=(44, 46, 49), Mag=(112, 100, 76))
def _():
    body('Body', [(-.5, .22, .26, .2), (-.42, .22, .32, .22), (.3, .22, .32, .22), (.42, .24, .24, .18)], .05)
    quad(-1.06, -.48, .24, .27, .22, 4); rail(-1.0, .24); posts(-.93, .17, .5)
    for s in (-1, 1): box('Black', -.4, .42, .9, .05, .03, s * .05)
    port(-.24); charge(-.3, .4); grip(.06, 'Body'); guard(); body('Body', [(-.67, .02, .2, .18), (-.4, .02, .2, .18)]); mag(-.54, 0, .72, .2, .125, .15, .05)
    for s in (-1, 1): tube('Black', .74, .3, .66, .026, s * .06); tube('Black', .74, .08, .66, .024, s * .055)
    box('Body', 1.05, .16, .1, .52, .17, a=-.05, b=.03); box('Black', 1.11, .16, .04, .53, .18, a=-.05); box('Body', .48, .2, .12, .3, .17, b=.03)
    muzzle(-1.42); pin(.22, .15, .112); pin(-.36, .12, .112)
@gun('C416', Body=(150, 130, 96), Mag=(48, 48, 49), Black=(32, 33, 34))
def _():
    body('Body', [(-.5, .3, .22, .19), (.28, .3, .22, .19)], .04); body('Body', [(-.42, .13, .16, .17), (-.1, .13, .2, .18), (.26, .15, .18, .17)], .04)
    quad(-1.12, -.5, .29, .27, .22, 5); rail(-1.08, .22); posts(-1.02, .15, .5); port(-.24); charge(.24, .38)
    grip(.08); guard(); body('Body', [(-.67, .05, .24, .17), (-.42, .05, .24, .18)]); mag(-.55, 0, .6, .2, .122, .08, .05); stock_tube(1.0, .26, .44, 'Black')
    muzzle(-1.5); pin(.2, .14, .092); pin(-.38, .18, .092); box('Black', -.02, .2, .1, .03, .02, -.095, a=.4)
@gun('SR25', Body=(58, 60, 63), Mag=(45, 45, 47))
def _():
    body('Body', [(-.55, .3, .24, .2), (.32, .3, .24, .2)], .04); body('Body', [(-.45, .12, .18, .18), (-.1, .12, .2, .19), (.28, .15, .18, .17)], .04)
    quad(-1.75, -.55, .29, .25, .21, 9); rail(-1.7, .26); posts(-1.6, .18, .5); port(-.24, .3, .4); charge(.28, .4)
    grip(.08); guard(); body('Body', [(-.72, .05, .24, .18), (-.4, .05, .24, .19)]); mag(-.57, 0, .5, .27, .135, .03, .03); stock_tube(1.18, .26, .5)
    body('Body', [(.68, .3, .2, .1), (.76, .33, .22, .12), (1.06, .33, .22, .12), (1.12, .3, .2, .1)], .03)  # cheek rest
    tube('Black', -2.05, .283, .6, .05); muzzle(-2.45); pin(.22, .14, .098); pin(-.4, .18, .098)
    for s in (-1, 1): box('Black', -1.42, .135, .56, .04, .04, s * .07); box('Steel', -1.12, .14, .08, .07, .05, s * .06)  # bipod, folded
@gun('M249', Body=(56, 57, 55), Mag=(84, 90, 64), Steel=(98, 97, 93))
def _():
    body('Body', [(-.75, .24, .28, .22), (-.65, .24, .34, .25), (.3, .24, .34, .25), (.4, .24, .26, .2)], .04)
    body('Black', [(-.62, .44, .07, .22), (-.55, .45, .09, .24), (.22, .45, .09, .24), (.3, .43, .05, .2)], .02); rail(-.55, .2, .5)
    posts(-.48, .14, .54); quad(-1.45, -.75, .2, .24, .23, 6, 'Black'); charge(-.42, .2, .165)
    body('Mag', [(-.72, -.2, .38, .24), (-.66, -.21, .44, .3), (-.24, -.21, .44, .3), (-.18, -.2, .38, .24)], .04)  # the belt's box, slung underneath
    for i in range(7): tube('Steel', -.6 + i * .055, .345, .16, .02, -.18, True, 8)  # the belt going in on the left
    box('Mag', -.45, .12, .34, .1, .2, -.06)
    tube('Black', -1.7, .32, 1.1, .055); tube('Steel', -1.5, .2, .3, .036); box('Black', -1.62, .26, .07, .17, .09, b=.02)
    body('Black', [(-1.42, .36, .08, .14), (-.72, .36, .08, .14)], .015)
    box('Black', -.95, .52, .34, .045, .05); box('Black', -.8, .46, .045, .12, .045); box('Black', -1.1, .46, .045, .12, .045)  # carrying handle
    for s in (-1, 1): box('Black', -1.2, .06, .6, .05, .04, s * .07); box('Black', -1.5, .1, .07, .12, .05, s * .06)
    grip(.06); guard(); body('Black', [(.4, .2, .2, .14), (.75, .14, .24, .14), (1.05, .06, .42, .15), (1.15, .06, .5, .15)], .04); box('Steel', 1.17, .06, .04, .5, .16)
    muzzle(-2.4, .32); pin(.2, .15, .128); pin(-.55, .15, .128)
@gun('UMP', Body=(47, 49, 52), Mag=(40, 41, 43))
def _():
    body('Body', [(-.98, .26, .2, .17), (-.9, .24, .3, .22), (-.3, .22, .34, .23), (.25, .22, .34, .22), (.4, .26, .22, .18)], .06)
    for i in range(4):
        for s in (-1, 1): box('Black', -.86 + i * .11, .22, .06, .12, .015, s * .112, b=.02)
    rail(-.88, .2, .43); posts(-.8, .13, .47); port(-.22); charge(-.68, .36); grip(.05, 'Body'); guard()
    body('Body', [(-.64, .02, .16, .17), (-.42, .02, .16, .18)]); mag(-.53, 0, .72, .17, .13, 0, .1, n=7)
    box('Black', -.53, -.2, .04, .4, .135)
    for y in (.3, .1): tube('Black', .72, y, .62, .028, .05); 
    box('Body', 1.03, .15, .09, .48, .16, a=-.05, b=.03); box('Black', 1.08, .15, .04, .49, .17, a=-.05); box('Body', .44, .2, .1, .28, .16, b=.03)
    tube('Black', -1.05, .283, .2, .07); muzzle(-1.36); pin(.2, .13, .112); pin(-.33, .12, .117)
@gun('EVO', Body=(41, 43, 46), Mag=(74, 80, 84))
def _():
    body('Body', [(-1.02, .27, .22, .18), (-.95, .27, .28, .21), (.28, .27, .28, .21), (.36, .27, .2, .17)], .05); body('Body', [(-.4, .1, .14, .17), (.24, .1, .16, .17)], .04)
    for i in range(5):
        for s in (-1, 1): box('Black', -.9 + i * .1, .28, .06, .06, .016, s * .105, a=.5)
    rail(-.96, .22, .43); posts(-.9, .14, .47); port(-.2); charge(-.72, .33); grip(.07, 'Body', .3); guard()
    body('Body', [(-.62, .06, .18, .16), (-.42, .06, .18, .17)]); mag(-.52, .02, .74, .165, .11, .14, .04, ribs=False)
    box('Black', -.86, .115, .3, .03, .12)
    body('Black', [(.36, .2, .2, .1), (.5, .2, .22, .1), (.95, .2, .1, .08)], .02); body('Black', [(.2, .12, .1, .09), (.5, .06, .1, .08), (.98, -.05, .1, .08)], .02); body('Black', [(.94, .09, .42, .13), (1.03, .09, .46, .14)], .03)
    muzzle(-1.3); pin(.2, .14, .09); pin(-.34, .14, .09)
@gun('Vector', Body=(50, 52, 55), Mag=(44, 45, 47))
def _():
    body('Body', [(-.92, .3, .2, .17), (-.85, .28, .3, .21), (.3, .28, .3, .21), (.4, .3, .2, .16)], .05)
    # the deep front half that gives it its shape: the works drop down in front of the magazine
    loft('Body', [[(x * .1, y, z) for x, y, z in ((-1, .16, zf), (1, .16, zf), (1, .16, zb), (-1, .16, zb))] if False else [(-.1, yy, zf), (.1, yy, zf), (.1, yy, zb), (-.1, yy, zb)] for yy, zf, zb in ((.2, -.9, -.2), (0, -.88, -.3), (-.22, -.78, -.42), (-.34, -.72, -.46))])
    for s in (-1, 1): box('Black', -.62, .02, .2, .2, .014, s * .1, a=.3, b=.03); box('Black', -.6, .27, .4, .06, .014, s * .106)
    rail(-.86, .24, .445); posts(-.78, .16, .485); port(-.12, .3, .28); charge(-.5, .38); grip(.08, 'Body', .25); body('Body', [(-.3, .08, .14, .17), (.26, .09, .14, .17)], .03); guard(-.16)
    mag(-.56, -.3, .46, .17, .12, 0, .05, n=5); tube('Black', -1.02, .16, .24, .06); muzzle(-1.36, .16)
    for y in (.3, .1): body('Black', [(.25, y + (.08 if y < .2 else 0), .07, .1), (.95, y - .02, .07, .1)], .02)
    box('Body', 1.0, .13, .1, .46, .16, b=.03); box('Black', 1.06, .13, .04, .47, .17); pin(.24, .22, .108); pin(-.3, .2, .108); pin(-.72, -.18, .102)

def write(id):
    groups.clear(); f, colors = GUNS[id]; f(); out = ['local V=Vector3.new', 'return {']; total = 0
    for k, ms in groups.items():
        pts, ns, ts = [], [], []
        for m in ms:
            import bmesh
            bm = bmesh.new(); bm.from_mesh(m); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(m); bm.free()
            m.calc_loop_triangles(); seen = {}; total += len(m.loop_triangles)
            for t in m.loop_triangles:
                n = t.normal
                for i in t.vertices:
                    key = (i, tuple(round(x, 4) for x in n))
                    if key not in seen:
                        seen[key] = len(pts); pts.append(m.vertices[i].co.copy()); a, b, c = n / max(1e-9, sum(abs(x) for x in n))
                        if c < 0: a, b = math.copysign(1 - abs(b), a), math.copysign(1 - abs(a), b)
                        ns.append(q(a * .5 + .5) + q(b * .5 + .5))
                    ts.append(enc(seen[key]))
        assert len(pts) < B * B, (id, k, len(pts))
        lo = Vector(map(min, zip(*pts))); hi = Vector(map(max, zip(*pts))); size = hi - lo
        out.append('%s={tint=Color3.fromRGB%s,size=%s,c=%s,verts="%s",uvs="%s",normals="%s",tris="%s"},' % (k, colors[k], v(size), v((hi + lo) / 2),
            ''.join(q((p[j] - lo[j]) / size[j]) for p in pts for j in range(3)), q(.5) * 2 * len(pts), ''.join(ns), ''.join(ts)))
    (src / f'Skins/{id}_Mesh1.lua').write_text('\n'.join(out + ['}'])); print(id, total, 'triangles')
    if '--view' in sys.argv: view(id, colors)
def view(id, colors): # a picture of it from the left and from the front quarter
    s = bpy.context.scene
    for o in list(bpy.data.objects): bpy.data.objects.remove(o)
    for k, ms in groups.items():
        mt = bpy.data.materials.new(k); mt.use_nodes = True; p = mt.node_tree.nodes['Principled BSDF']; p.inputs['Base Color'].default_value = tuple((c / 255) ** 2.2 for c in colors[k]) + (1,); p.inputs['Roughness'].default_value = .45; p.inputs['Metallic'].default_value = .35
        for m in ms: m.materials.append(mt); s.collection.objects.link(bpy.data.objects.new(k, m))
    w = bpy.data.worlds.new('w'); s.world = w; w.use_nodes = True; w.node_tree.nodes['Background'].inputs[0].default_value = (.55, .58, .64, 1)
    l = bpy.data.objects.new('s', bpy.data.lights.new('s', 'SUN')); l.data.energy = 3; s.collection.objects.link(l); l.rotation_euler = Vector((.7, -1, -.4)).to_track_quat('-Z', 'Y').to_euler()
    s.render.engine = 'CYCLES'; s.cycles.samples = 6; s.cycles.use_denoising = True; s.view_settings.view_transform = 'Standard'; s.render.resolution_x, s.render.resolution_y = 760, 340
    c = bpy.data.objects.new('c', bpy.data.cameras.new('c')); s.collection.objects.link(c); s.camera = c; c.data.type = 'ORTHO'; c.data.ortho_scale = 4.1
    from mathutils import Matrix
    for n, d in (('a', Vector((-1, .12, -.12))), ('b', Vector((-.8, .35, -.75)))):
        d.normalize(); z = d; x = Vector((0, 1, 0)).cross(z).normalized(); y = z.cross(x); mid = Vector((0, .1, -.55))
        c.matrix_world = Matrix.Translation(mid + d * 8) @ Matrix((x, y, z)).transposed().to_4x4(); s.render.filepath = f'/tmp/ars/{id}_{n}.png'; bpy.ops.render.render(write_still=True)
ids = [i for i in GUNS if not only or i in only]
for i in ids: write(i)
