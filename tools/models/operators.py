# The two operators, original designs: Attacker (grey-blue camouflage, plate carrier, helmet with night vision up) and
# Defender (olive, chest rig, hood and gas mask). Run: python3 tools/models/operators.py [names] [-q]
# Each piece is made round its own joint, bone along -Y, facing -Z, so OperatorClient can pose it. 5.3 studs tall.
# Arms and legs are right-hand ones; the game mirrors them.
import sys
from kit import *
sys.path.insert(0, os.path.join(HERE, '../meshes'))
import arms
from arms import Field, A
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
# where each joint is standing up; pieces are baked apart so arms and legs don't shade the body
JOINT = {'Pelvis': (0, 2.72, 0), 'Chest': (0, 3.0, 0), 'Head': (0, 4.30, 0), 'UpperArm': (3, 4, 0), 'Forearm': (4.5, 4, 0), 'Thigh': (3, 2, 0), 'Shin': (4.5, 2, 0), 'Boot': (6, 2, 0)}
UP, FORE, THIGH, SHIN = .92, .82, 1.24, 1.08 # bone lengths, the same numbers as in Guns/Operator

class At: # shapes given relative to a joint
    def __init__(s, g): s.o = Vector(JOINT[g]); group(g)
    def put(s, o): o.data.transform(Matrix.Translation(s.o)); return o
    def box(s, m, size, pos, bev=.02, rot=(0, 0, 0), seg=1, taper=None): return s.put(box(m, size, pos, bev, rot, seg, taper))
    def cyl(s, m, r, l, pos, axis='z', n=14, bev=.006): return s.put(cyl(m, r, l, pos, axis, n, bev))
    def lathe(s, m, prof, pos, rot=(0, 0, 0), n=16, bev=0): return s.put(lathe(m, prof, pos, rot, n, bev))
    def sdf(s, m, f, tris): v, t = arms.mesh(f, tris); return s.put(fromdata(v, t, m))
    def both(s, fn): return [fn(1), fn(-1)]
def field(lo, hi, cell=.022): arms.CELL = cell; return Field(lo, hi)
def ell(f, c, r):
    r = A(*r); return (np.linalg.norm((f.p - A(*c)) / r, axis=-1) - 1) * r.min()
def cutf(f, d): f.d = np.maximum(f.d, -d)
def scut(f, d, k): # eaten out with a rounded rim
    h = np.clip(.5 - .5 * (f.d + d) / k, 0, 1); f.d = f.d * (1 - h) - d * h + k * h * (1 - h)
def crease(f, amp, at, spread, freq=17, turn=0): # rings of cloth gathering at a joint
    x, y, z = f.p[..., 0], f.p[..., 1], f.p[..., 2]; a = np.arctan2(z, x) + turn
    k = np.exp(-((y - at) / spread) ** 2)
    f.d += amp * k * np.sin(y * freq + 1.6 * np.sin(2 * a) + .8 * np.sin(3 * a + 1)) * (.65 + .35 * np.sin(a * 1.0 + 2))

def looks(who):
    a = who == 'Attacker'
    return dict(
        cloth=mat('cloth', '56616c' if a else '6b6a4c', .9, 0, .15, grain=.2, gscale=130, dirt=.55, fold=.3, camo=('3d4650', '7b8690', '2b3138') if a else None, cscale=4.2),
        under=mat('under', '3b434b' if a else '4a4a36', .9, 0, .1, grain=.2, gscale=130, fold=.3),
        vest=mat('vest', '3b4046' if a else '39352b', .85, 0, .3, '6d747c' if a else '6c6452', grain=.28, gscale=120, dirt=.6),
        web=mat('web', '4a5058' if a else '4a4436', .85, 0, .35, '7f878f' if a else '857a62', grain=.3, gscale=150, dirt=.5),
        pouch=mat('pouch', '434951' if a else '544a36', .85, 0, .35, '7b838b' if a else '8d7f60', grain=.26, gscale=120, dirt=.55),
        shell=mat('shell', '5a636c' if a else '4d4c38', .6, 0, .6, '9aa3ab' if a else '8e8c70', grain=.15, gscale=90),
        poly=mat('poly', '27292d', .6, 0, .5, '6a6f76', grain=.2), rubber=mat('rubber', '1f2022', .8, 0, .3, '4a4c50', grain=.25),
        knit=mat('knit', '26282c' if a else '2d2c26', .95, 0, 0, grain=.2, gscale=160, ribs=(1, 34)),
        metal=mat('metal', '7b8087', .35, .9, .5), lens=mat('lens', '6e3d17' if a else '4a7378', .12, .3, 0, grain=.02, dirt=.3),
        glass=mat('glass', '1c3a30', .1, .3, 0, grain=.02), boot=mat('boot', '3a3026' if a else '2a2622', .75, 0, .5, '7d6c56', grain=.25, gscale=100, dirt=.6),
        sole=mat('sole', '1c1b1a', .9, 0, .3, '4b4945'), team=mat('team', 'b84a22' if a else '2a62a6', .8, 0, .2, grain=.2, gscale=140),
        tan=mat('tan', '94805c', .8, 0, .4, 'c2ad86', grain=.2), white=mat('white', 'c4c6c4', .7, 0, .2), brass=mat('brass', 'a8432e', .5, 0, .2))

def molle(p, M, y0, n, w, z, x=0, gap=.10): # rows of webbing, stitched down every so often
    for i in range(n):
        p.box(M['web'], (w, .042, .018), (x, y0 + i * gap, z), .006, seg=1)
        k = int(w / .17)
        for j in range(k + 1): p.box(M['vest'], (.014, .05, .022), (x - w / 2 + .02 + j * (w - .04) / max(k, 1), y0 + i * gap, z), .003, seg=1)
def pouch(p, M, size, pos, flap=True, m='pouch'):
    w, h, d = size; x, y, z = pos; s = 1 if z > 0 else -1
    p.box(M[m], size, pos, .032, seg=2)
    if flap:
        p.box(M[m], (w * 1.05, h * .36, d * 1.12), (x, y + h * .36, z + s * .008), .026, seg=2)
        p.box(M['web'], (w * .26, h * .52, .022), (x, y + h * .12, z + s * (d / 2 + .014)), .007, seg=1)
        p.box(M['poly'], (w * .32, .035, .03), (x, y - h * .08, z + s * (d / 2 + .018)), .008, seg=1)

def limbs(M, who):
    a = who == 'Attacker'
    p = At('UpperArm'); f = field((-.4, -1.2, -.4), (.42, .4, .4))
    f.join(f.capsule((0, -.02, 0), (0, -.30, 0), .225, .205), 0); f.join(f.capsule((0, -.25, 0), (0, -UP, 0), .205, .165), .1)
    crease(f, .024, -UP + .05, .24); crease(f, .018, -.18, .22, 14, 1); p.sdf(M['cloth'], f, 760)
    p.box(M['pouch'], (.05, .30, .25), (.198, -.34, 0), .02, rot=(0, 0, 3)); p.box(M['team'], (.03, .13, .19), (.226, -.33, 0), .008, rot=(0, 0, 3)) # the side's colour on the sleeve
    p.box(M['white'], (.012, .03, .11), (.243, -.33, 0), .002, rot=(0, 0, 3), seg=1)
    p = At('Forearm'); f = field((-.35, -1.05, -.35), (.35, .32, .35))
    f.join(f.capsule((0, 0, 0), (0, -.28, 0), .178, .172), 0); f.join(f.capsule((0, -.25, 0), (0, -FORE + .02, 0), .172, .118), .08)
    crease(f, .022, .0, .2); crease(f, .013, -.55, .3, 21, 2); f.d = np.maximum(f.d, -(f.p[..., 1] + FORE + .02)); p.sdf(M['cloth'], f, 640)
    p.lathe(M['under'], [(0, .118), (.01, .13), (.07, .13), (.08, .118)], (0, -FORE + .05, 0), (-90, 0, 0), 16)
    f = field((-.3, -.3, -.1), (.3, .25, .36), .02); f.join(ell(f, (0, -.01, .10), (.15, .19, .14)), 0); f.d = np.maximum(f.d, -(f.p[..., 2] - .08)); p.sdf(M['shell'], f, 260) # elbow pad
    for y in (-.10, .09): p.lathe(M['web'], [(0, .186), (.045, .186)], (0, y + .02, 0), (-90, 0, 0), 14)
    p = At('Thigh'); f = field((-.45, -1.55, -.45), (.45, .3, .45))
    f.join(f.capsule((0, 0, 0), (0, -.5, 0), .285, .265), 0); f.join(f.capsule((0, -.45, 0), (0, -THIGH, 0), .262, .205), .1)
    crease(f, .028, -THIGH + .06, .28, 15); crease(f, .022, -.12, .25, 13, 2); p.sdf(M['cloth'], f, 900)
    p.box(M['cloth'], (.085, .42, .34), (.255, -.56, .02), .035, rot=(0, 0, -4)); p.box(M['cloth'], (.10, .11, .36), (.262, -.385, .02), .03, rot=(0, 0, -4)); bolt_ = p.cyl(M['poly'], .018, .02, (.318, -.40, .02), 'x', 10)
    for y in (-.20, -.92): p.lathe(M['web'], [(0, .283 if y > -.5 else .247), (.055, .283 if y > -.5 else .245)], (0, y, 0), (-90, 0, 0), 16)
    p = At('Shin'); f = field((-.4, -1.2, -.4), (.4, .35, .42))
    f.join(f.capsule((0, 0, 0), (0, -.22, .01), .212, .215), 0); f.join(f.capsule((0, -.25, .03), (0, -.86, .02), .212, .168), .08)
    crease(f, .026, .0, .2, 15); crease(f, .03, -.78, .16, 19, 1); f.d = np.maximum(f.d, -(f.p[..., 1] + .93)); p.sdf(M['cloth'], f, 760)
    f = field((-.35, -.42, -.42), (.35, .35, .05), .02); f.join(f.box((0, -.02, -.15), X, Y, Z, (.175, .235, .12), .10), 0); f.join(f.box((0, -.02, -.25), X, Y, Z, (.12, .15, .05), .045), .03); p.sdf(M['shell'], f, 420) # knee pad
    for i in (-1, 0, 1): p.box(M['rubber'], (.17, .022, .02), (0, -.02 + i * .075, -.302), .006, seg=1)
    for y in (-.17, .13): p.lathe(M['web'], [(0, .226), (.05, .226)], (0, y + .02, .0), (-90, 0, 0), 16)
    p = At('Boot'); f = field((-.32, -.4, -.72), (.32, .42, .4), .02)
    f.join(f.capsule((0, .24, .03), (0, -.08, .04), .185, .165), 0); f.join(f.capsule((0, -.14, .06), (0, -.17, -.36), .165, .135), .1); f.join(ell(f, (0, -.17, -.40), (.165, .12, .19)), .05)
    f.d = np.maximum(f.d, -(f.p[..., 1] + .24)); p.sdf(M['boot'], f, 620)
    f = field((-.32, -.42, -.75), (.32, -.1, .4), .02); f.join(f.capsule((0, -.24, .08), (0, -.24, -.40), .185, .185), 0); f.d = np.maximum(f.d, np.abs(f.p[..., 1] + .245) - .055); p.sdf(M['sole'], f, 260)
    for i in range(6): p.box(M['web'], (.17 - i * .006, .016, .03), (0, .20 - i * .052, -.150 - max(0, i - 3) * .062), .004, rot=(-20 - i * 9, 0, 0), seg=1)
    p.lathe(M['boot'], [(0, .196), (.02, .206), (.06, .206), (.08, .196)], (0, .26, .03), (-90, 0, 0), 16)
    p.box(M['boot'], (.10, .13, .04), (0, .27, -.165), .015, rot=(-8, 0, 0))

def torso(M, who):
    a = who == 'Attacker'
    p = At('Pelvis'); f = field((-.75, -.55, -.55), (.75, .5, .55))
    f.join(f.box((0, .10, 0), X, Y, Z, (.42, .28, .285), .24), 0); f.join(f.capsule((-.24, -.08, 0), (.24, -.08, 0), .29, .29), .15); crease(f, .018, -.05, .3, 13); p.sdf(M['cloth'], f, 800)
    f = field((-.75, 0, -.55), (.75, .5, .55), .02); f.join(f.box((0, .24, 0), X, Y, Z, (.465, .075, .325), .20), 0); f.d = np.maximum(f.d, np.abs(f.p[..., 1] - .24) - .065); p.sdf(M['web'], f, 420) # belt
    p.box(M['poly'], (.17, .11, .05), (0, .24, -.335), .018); p.box(M['metal'], (.09, .05, .02), (0, .24, -.365), .008)
    pouch(p, M, (.20, .28, .14), (-.36, .14, -.27)); pouch(p, M, (.17, .24, .13), (-.40, .16, .24)); pouch(p, M, (.26, .22, .13), (.06, .17, .35))
    p.box(M['pouch'], (.15, .30, .24), (-.50, .10, .0), .04)
    p.box(M['poly'], (.07, .20, .12), (.485, .18, -.02), .02); p.box(M['poly'], (.115, .40, .19), (.535, -.10, -.02), .03, rot=(4, 0, 2), taper=(1, 1.15)) # holster with a pistol in it
    p.box(M['rubber'], (.075, .20, .13), (.535, .185, .05), .025, rot=(-16, 0, 0)); p.box(M['web'], (.125, .04, .21), (.537, -.02, -.02), .008, seg=1)
    for z in (-.05, .02): p.box(M['rubber'], (.02, .10, .018), (.596, -.12, z), .004, rot=(10, 0, 0), seg=1)

    p = At('Chest'); f = field((-1.0, -.4, -.6), (1.0, 1.6, .6))
    f.join(f.box((0, .55, 0), X, Y, Z, (.50, .66, .29), .26), 0); f.join(f.capsule((-.52, 1.08, .02), (.52, 1.08, .02), .235, .235), .18)
    f.join(f.capsule((0, 1.1, .02), (0, 1.38, .0), .20, .185), .15); crease(f, .02, .02, .25, 15); p.sdf(M['cloth'], f, 900)
    if a: f = field((-.3, 1.1, -.35), (.3, 1.6, .35), .02); f.join(f.capsule((0, 1.24, .02), (0, 1.42, .0), .262, .215), 0); f.d += .012 * np.sin(f.p[..., 1] * 42 + 2 * f.p[..., 0]); p.sdf(M['knit'], f, 260) # neck gaiter
    f = field((-.8, -.2, -.6), (.8, 1.4, .6), .02)
    if a: # plate carrier: front and back plates, straps, wide side band
        for s in (-1, 1):
            f.join(f.box((0, .62, s * .315), X, Y, Z, (.43, .50, .085), .07), 0)
        cutf(f, f.box((0, 1.20, 0), X, Y, Z, (.21, .20, .7), .10))
        for s in (-1, 1): cutf(f, f.capsule((s * .56, 1.12, -.7), (s * .56, 1.12, .7), .24, .24))
        for s in (-1, 1): f.join(np.maximum(f.box((s * .29, 1.10, 0), X, Y, Z, (.095, .24, .385), .035), -f.box((s * .29, .98, 0), X, Y, Z, (.2, .24, .30), .08)), .04)
        f.join(np.maximum(f.box((0, .38, 0), X, Y, Z, (.545, .20, .36), .16), -f.box((0, .38, 0), X, Y, Z, (.46, .4, .27), .12)), .02)
    else: # chest rig: lower, with an H of straps
        f.join(np.maximum(f.box((0, .45, 0), X, Y, Z, (.555, .27, .375), .17), -f.box((0, .45, 0), X, Y, Z, (.46, .4, .27), .12)), 0)
        for s in (-1, 1): f.join(np.maximum(f.box((s * .30, .98, 0), X, Y, Z, (.085, .42, .355), .035), -f.box((s * .30, .86, 0), X, Y, Z, (.2, .42, .295), .08)), .04)
        f.join(f.box((0, .80, .33), X, Y, Z, (.36, .10, .06), .04), .03)
    p.sdf(M['vest'], f, 1900)
    zf = -.405 if a else -.385
    if a:
        molle(p, M, .74, 2, .62, -.402); molle(p, M, .20, 7, .66, .402)
        for i in range(3): # rifle magazines in open pouches
            x = (i - 1) * .235; p.box(M['tan'], (.165, .24, .085), (x, .56, -.475), .016, rot=(4, 0, 0)); p.box(M['pouch'], (.205, .32, .13), (x, .36, -.465), .028)
            for y in (.30, .42): p.box(M['web'], (.212, .03, .138), (x, y, -.466), .005, seg=1)
            p.box(M['poly'], (.05, .10, .02), (x, .50, -.535), .006, seg=1)
        pouch(p, M, (.34, .17, .08), (-.10, .905, -.44), False); p.box(M['team'], (.22, .075, .012), (-.10, .915, -.484), .004, seg=1); p.box(M['white'], (.12, .018, .006), (-.10, .915, -.491), 0)
        p.box(M['poly'], (.13, .27, .10), (.295, .80, -.455), .02); p.lathe(M['rubber'], [(0, .02), (.05, .02), (.06, .012), (.42, .009)], (.335, .92, -.455), (90, 0, 6), 8); p.cyl(M['rubber'], .024, .05, (.265, .95, -.455), 'y', 10); p.box(M['rubber'], (.09, .10, .012), (.295, .78, -.508), .004) # radio
        p.box(M['vest'], (.60, .70, .20), (0, .66, .50), .07, seg=3); p.box(M['pouch'], (.46, .34, .12), (0, .50, .62), .045); p.box(M['pouch'], (.40, .16, .09), (0, .86, .60), .035) # small pack
        for s in (-1, 1): p.box(M['web'], (.045, .60, .025), (s * .21, .66, .655), .006, seg=1); p.box(M['poly'], (.07, .05, .035), (s * .21, .72, .682), .01)
        for s in (-1, 1): p.box(M['poly'], (.12, .07, .035), (s * .29, 1.02, -.392), .012); p.box(M['web'], (.17, .03, .02), (s * .29, 1.13, -.375), .005, rot=(30, 0, 0), seg=1)
    else:
        for i in range(4): pouch(p, M, (.185, .34, .13), ((i - 1.5) * .215, .44, -.44))
        for i in range(6): p.lathe(M['brass'], [(0, .026), (.13, .026)], (-.36 + i * .058, .80, -.355), (-90, 0, 0), 8); p.lathe(M['metal'], [(-.004, .028), (.03, .028)], (-.36 + i * .058, .80, -.355), (-90, 0, 0), 8) # shells
        p.box(M['web'], (.38, .045, .06), (-.215, .74, -.352), .008, seg=1)
        p.box(M['poly'], (.12, .26, .09), (.30, .86, -.40), .02); p.lathe(M['rubber'], [(0, .018), (.05, .018), (.06, .01), (.36, .008)], (.33, .98, -.40), (90, 0, 5), 8)
        p.box(M['team'], (.17, .07, .012), (.30, 1.10, -.367), .004, rot=(12, 0, 0), seg=1)
        p.box(M['vest'], (.50, .42, .14), (0, .46, .43), .05); molle(p, M, .32, 4, .44, .505)
        for s in (-1, 1): p.cyl(M['shell'], .062, .24, (s * .34, .46, .42), 'y', 12, .02); p.cyl(M['poly'], .035, .06, (s * .34, .61, .42), 'y', 10)

def head(M, who):
    a = who == 'Attacker'; p = At('Head'); arms.CELL = .018
    y0 = .46 # middle of the head above the neck joint
    f = field((-.5, -.2, -.6), (.5, 1.1, .55), .018)
    f.join(ell(f, (0, y0 + .02, .0), (.245, .335, .30)), 0); f.join(f.capsule((0, y0 - .18, -.09), (0, y0 - .22, -.15), .165, .125), .10); f.join(f.capsule((0, y0 - .03, -.29), (0, y0 - .09, -.315), .04, .05), .06)
    f.join(f.capsule((0, 0, .03), (0, .3, .03), .19, .185), .08); p.sdf(M['knit'], f, 620)
    if a:
        f = field((-.5, .2, -.6), (.5, 1.1, .6), .018) # goggles
        f.join(f.box((0, y0 + .045, -.215), X, Y, Z, (.235, .105, .115), .085), 0); p.sdf(M['rubber'], f, 360)
        f = field((-.4, .2, -.6), (.4, .9, 0), .016); f.join(f.box((0, y0 + .048, -.245), X, Y, Z, (.20, .078, .105), .07), 0); p.sdf(M['lens'], f, 240)
        f = field((-.5, .3, -.6), (.5, 1.2, .6), .018) # helmet, cut high over the ears
        f.join(ell(f, (0, y0 + .10, .025), (.335, .375, .395)), 0)
        y, z = f.p[..., 1], f.p[..., 2]; lim = y0 + .165 - .30 * np.clip((z - .10) / .25, 0, 1); f.d = np.maximum(f.d, lim - y)
        f.join(f.box((0, y0 + .175, -.32), X, (0, 1, -.25), (0, .25, 1), (.20, .022, .05), .02), .04); p.sdf(M['shell'], f, 1000)
        for s in (-1, 1):
            p.box(M['poly'], (.035, .07, .40), (s * .325, y0 + .19, .03), .012); p.box(M['poly'], (.02, .035, .30), (s * .345, y0 + .19, .03), .006, seg=1) # side rails
            p.lathe(M['poly'], [(-.05, .095), (.03, .125), (.075, .118), (.10, .08)], (s * .245, y0 - .01, .045), (0, -90 * s, 0), 16, .006) # ear defenders
            p.box(M['rubber'], (.02, .11, .09), (s * .342, y0 - .01, .045), .008); p.box(M['poly'], (.025, .20, .03), (s * .30, y0 + .10, .05), .006)
            p.box(M['web'], (.018, .34, .035), (s * .222, y0 - .13, -.03), .004, rot=(-14, 0, -s * 13), seg=1)
            for z in (-.12, .16): p.cyl(M['poly'], .016, .02, (s * .30, y0 + .29, z), 'x', 8)
        p.box(M['web'], (.17, .035, .05), (0, y0 - .315, -.13), .01)
        P = [Vector((-.33, y0 - .08, .0)), Vector((-.30, y0 - .15, -.12)), Vector((-.22, y0 - .185, -.23)), Vector((-.12, y0 - .19, -.32))] # microphone on its stalk
        for q, w in zip(P, P[1:]):
            d = q - w; o = lathe(M['rubber'], [(0, .010), (d.length, .010)], n=6); o.data.transform(Matrix.Translation(q) @ (-d).to_track_quat('-Z', 'Y').to_matrix().to_4x4()); p.put(o)
        p.box(M['rubber'], (.05, .035, .035), P[-1], .012)
        p.box(M['poly'], (.13, .16, .035), (0, y0 + .29, -.345), .012, rot=(-24, 0, 0)); p.box(M['poly'], (.07, .10, .09), (0, y0 + .39, -.36), .015) # night vision, flipped up
        p.box(M['poly'], (.25, .05, .07), (0, y0 + .445, -.375), .015)
        for s in (-1, 1):
            p.lathe(M['poly'], [(-.10, .05), (-.08, .062), (.02, .062), (.03, .052), (.09, .052), (.10, .066), (.16, .066)], (s * .085, y0 + .47, -.40), (68, 0, 0), 14, .003); p.lathe(M['glass'], [(0, .05), (.006, .045)], (s * .085, y0 + .47 + .15, -.40 - .062), (68, 0, 0), 12)
        p.box(M['pouch'], (.20, .13, .06), (0, y0 + .20, .41), .02, rot=(18, 0, 0)); p.box(M['team'], (.13, .06, .012), (0, y0 + .335, .372), .004, rot=(42, 0, 0), seg=1)
        for x in (-.10, .10): p.box(M['web'], (.05, .012, .16), (x, y0 + .468, .06), .004, seg=1)
    else:
        f = field((-.5, .0, -.65), (.5, 1.0, .2), .018) # mask
        f.join(ell(f, (0, y0 + .01, -.06), (.262, .30, .285)), 0); f.join(f.capsule((0, y0 - .17, -.25), (0, y0 - .19, -.34), .115, .085), .09); f.d = np.maximum(f.d, f.p[..., 2] - .02); p.sdf(M['rubber'], f, 760)
        for s in (-1, 1):
            p.lathe(M['poly'], [(0, .118), (.035, .112), (.04, .092)], (s * .122, y0 + .055, -.285), (0, -s * 20, 0), 20, .004); p.lathe(M['lens'], [(.03, .094), (.046, .086), (.054, .05)], (s * .122, y0 + .055, -.285), (0, -s * 20, 0), 18)
            p.box(M['web'], (.02, .035, .30), (s * .262, y0 + .10, .0), .005, seg=1)
        p.lathe(M['poly'], [(0, .072), (.05, .072), (.055, .05), (.07, .05)], (0, y0 - .195, -.38), (-12, 0, 0), 16, .004)
        p.lathe(M['shell'], [(-.02, .06), (.03, .06), (.035, .108), (.16, .108), (.17, .095)], (-.15, y0 - .19, -.265), (-14, 52, 0), 20, .005); p.lathe(M['team'], [(0, .110), (.03, .110)], (-.15 - .092, y0 - .175, -.265 - .072), (-14, 52, 0), 20) # filter
        p.lathe(M['poly'], [(-.02, .06), (.045, .06), (.05, .045)], (.15, y0 - .19, -.265), (-14, -52, 0), 16, .004)
        f = field((-.62, -.25, -.55), (.62, 1.15, .62), .02) # hood, with a deep opening
        f.join(ell(f, (0, y0 + .05, .05), (.375, .44, .40)), 0); f.join(f.capsule((-.20, .04, .06), (.20, .04, .06), .27, .27), .22)
        scut(f, ell(f, (0, y0 + .02, -.02), (.30, .36, .31)), .03); scut(f, ell(f, (0, y0 - .01, -.36), (.275, .335, .40)), .07)
        x, y, z = f.p[..., 0], f.p[..., 1], f.p[..., 2]
        f.d += .016 * np.sin(y * 15 + 2.2 * np.sin(np.arctan2(z, x) * 2)) * np.clip((z + .2) * 2.5, 0, 1); p.sdf(M['cloth'], f, 1500)

OPS = ('Attacker', 'Defender')
if __name__ == '__main__':
    for who in ([a for a in sys.argv[1:] if a in OPS] or OPS):
        reset(); M = looks(who); limbs(M, who); torso(M, who); head(M, who); o, groups = join(); smooth(o, 48); unwrap(o, .002)
        im = bake(o, who, 1024, 16, surface=False); parts = corners(o, groups)
        for g in parts: P = parts[g]; parts[g] = (P[0] - np.array(JOINT[g]), *P[1:])
        module(who, parts); picture(who + '_Colour', im['COLOUR'], 84)
        if '-q' in sys.argv: continue
        # stand it up for a look
        me = o.data; bm = bmesh.new(); bm.from_mesh(me); lay = bm.faces.layers.int['grp']
        def grab(g, at, rot, flip):
            fs = [f for f in bm.faces if f[lay] == groups.index(g) and not f.tag]
            vs = {v for f in fs for v in f.verts}; R = Matrix.Translation(at) @ Euler([math.radians(a) for a in rot]).to_matrix().to_4x4() @ (Matrix.Scale(-1, 4, (1, 0, 0)) if flip else Matrix()) @ Matrix.Translation(-Vector(JOINT[g]))
            return fs, vs, R
        todo = []
        for g, at, rot in (('UpperArm', (.63, 4.06, .02), (12, 0, 9)), ('Forearm', (.79, 3.17, -.17), (52, 0, -14)), ('Thigh', (.26, 2.66, 0), (6, 0, 5)), ('Shin', (.37, 1.43, -.13), (-7, 0, 1)), ('Boot', (.38, .32, .0), (0, -10, 0))):
            fs, vs, R = grab(g, at, rot, False); at2 = (-at[0], at[1], at[2]); r2 = (rot[0], -rot[1], -rot[2])
            _, _, R2 = grab(g, at2, r2, True)
            d = bmesh.ops.duplicate(bm, geom=list(vs) + list({e for f in fs for e in f.edges}) + fs)['geom']
            nv = [x for x in d if isinstance(x, bmesh.types.BMVert)]; nf = [x for x in d if isinstance(x, bmesh.types.BMFace)]
            for v in vs: v.co = R @ v.co
            for v in nv: v.co = R2 @ v.co
            bmesh.ops.reverse_faces(bm, faces=nf)
            for f in nf: f.tag = True
        bm.to_mesh(me); bm.free()
        preview(o, who, [((-3.2, 4.6, -8.5), (0, 2.75, 0), 38), ((3.4, 4.4, 8), (0, 2.75, 0), 38), ((-1.0, 4.9, -2.6), (0, 4.45, 0), 38)], (560, 800), 8)
