# Builds the Recruit figure shown on the selection menu and writes it to src/shared/Guns/RecruitMesh.lua
# (same text format as arms.py). Original design: plain fatigues, plate vest, helmet, goggles, balaclava.
# Run: python3 tools/meshes/recruit.py    1 unit = about 1 foot; feet at y = 0, faces -Z.
import os, sys, numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arms
from arms import Field, A, enc, ALPHABET, B

arms.CELL = 0.045
X, Y, Z = (1, 0, 0), (0, 1, 0), (0, 0, 1)
def field(lo=(-1.7, -.1, -1.0), hi=(1.7, 6.4, 1.0)): return Field(lo, hi)
def ell(f, c, r): # ellipsoid
    r = A(*r); q = (f.p - A(*c)) / r; k = np.linalg.norm(q, axis=-1)
    return (k - 1) * r.min()
def cut(f, d): f.d = np.maximum(f.d, -d)
def both(fn):
    for s in (-1, 1): fn(s)

def folds(f, amp): # creases in the cloth
    x, y, z = f.p[..., 0], f.p[..., 1], f.p[..., 2]
    f.d += amp * np.sin(y * 13 + 3 * np.sin(x * 4 + z * 5)) * np.sin(x * 5 + z * 7 + y * 2)

SH, EL, WR = lambda s: (s * .92, 4.72, .02), lambda s: (s * 1.24, 3.62, .12), lambda s: (s * 1.12, 2.72, -.32)
def cloth():
    f = field()
    f.join(f.box((0, 4.05, 0), X, Y, Z, (.72, .95, .40), .36), 0)
    f.join(f.capsule((-.62, 4.78, 0), (.62, 4.78, 0), .30, .30), .25)
    f.join(f.box((0, 3.0, 0), X, Y, Z, (.62, .42, .40), .34), .2)
    both(lambda s: f.join(np.minimum(f.capsule(SH(s), EL(s), .33, .25), f.capsule(EL(s), WR(s), .26, .19)), .14))
    both(lambda s: f.join(np.minimum(f.capsule((s * .34, 2.85, 0), (s * .44, 1.55, -.06), .40, .30), f.capsule((s * .44, 1.55, -.06), (s * .46, .55, .08), .30, .25)), .08))
    folds(f, .022)
    return arms.mesh(f, 2200)
def vest():
    f = field()
    f.join(f.box((0, 4.18, -.02), X, Y, Z, (.80, .74, .56), .16), 0)
    cut(f, f.capsule((0, 5.25, -.6), (0, 5.25, .6), .42, .42)) # neck line
    both(lambda s: cut(f, f.capsule((s * 1.06, 4.75, -.9), (s * 1.06, 4.75, .9), .40, .40))) # arm holes
    both(lambda s: f.join(f.box((s * .47, 4.82, 0), X, Y, Z, (.17, .16, .52), .08), .05)) # straps
    for x in (-.46, 0, .46): f.join(f.box((x, 3.72, -.62), X, Y, Z, (.19, .30, .15), .05), .02) # magazine pouches
    f.join(f.box((.34, 4.42, -.60), X, Y, Z, (.24, .15, .08), .04), .02)
    f.join(f.box((-.52, 4.5, -.60), X, Y, Z, (.11, .24, .11), .04), .02) # radio
    f.join(f.capsule((-.58, 4.7, -.62), (-.60, 5.02, -.60), .025, .02), .01)
    f.join(f.box((0, 3.02, 0), X, Y, Z, (.72, .10, .50), .08), 0) # belt
    f.join(f.box((0, 3.02, -.50), X, Y, Z, (.13, .11, .05), .03), .01)
    both(lambda s: f.join(f.box((s * .80, 2.82, .02), X, Y, Z, (.13, .27, .22), .07), .02))
    f.join(f.box((.86, 2.05, 0), X, Y, Z, (.10, .36, .20), .06), 0) # holster
    both(lambda s: f.join(f.box((s * .45, 1.52, -.33), X, Y, Z, (.20, .26, .08), .07), 0)) # knee pads
    return arms.mesh(f, 2000)
def boots():
    f = field((-1, -.05, -.8), (1, 1.1, .6))
    both(lambda s: f.join(np.minimum(f.capsule((s * .46, .9, .08), (s * .47, .25, .08), .29, .27), f.capsule((s * .47, .2, .08), (s * .52, .16, -.42), .25, .19)), .08))
    f.d = np.maximum(f.d, -f.p[..., 1])
    return arms.mesh(f, 500)
def head(): # balaclava
    f = field((-.7, 4.7, -.8), (.7, 6.4, .8))
    f.join(ell(f, (0, 5.62, -.02), (.37, .47, .43)), 0)
    f.join(f.capsule((0, 5.35, -.18), (0, 5.28, -.24), .22, .17), .12) # jaw
    f.join(f.capsule((0, 5.5, -.42), (0, 5.42, -.46), .07, .08), .08) # nose under the cloth
    f.join(f.capsule((0, 4.8, .05), (0, 5.3, .05), .27, .25), .1)
    return arms.mesh(f, 700)
def helmet():
    f = field((-.8, 5.2, -.9), (.8, 6.5, .9))
    f.join(ell(f, (0, 5.80, .02), (.48, .50, .56)), 0)
    y, z = f.p[..., 1], f.p[..., 2]
    f.d = np.maximum(f.d, 5.72 - .24 * np.clip(z * 1.6, -.2, 1.2) - y)
    f.join(f.box((0, 5.78, -.52), X, (0, 1, -.3), (0, .3, 1), (.34, .03, .08), .025), .04) # brim
    both(lambda s: f.join(f.box((s * .45, 5.60, .04), X, Y, Z, (.10, .22, .19), .09), .03)) # ear cups
    f.join(f.box((0, 6.03, -.47), X, Y, Z, (.10, .10, .07), .03), .02) # mount
    both(lambda s: f.join(f.box((s * .46, 5.86, .02), X, Y, Z, (.05, .05, .26), .03), .01)) # side rails
    return arms.mesh(f, 900)
def goggles():
    f = field((-.7, 5.3, -.8), (.7, 6.1, .3))
    f.join(f.box((0, 5.68, -.36), X, Y, Z, (.31, .125, .13), .09), 0)
    return arms.mesh(f, 260)
def gloves():
    f = field((-1.7, 1.9, -1.0), (1.7, 3.1, .5))
    def hand(s):
        x, y, z = WR(s)
        d = f.capsule((x, y + .05, z), (x - s * .01, y - .10, z - .03), .205, .20)
        f.join(d, 0)
        f.join(f.box((x - s * .02, y - .28, z - .05), (0, .1, 1), Y, X, (.17, .2, .085), .08), .06)
        for i, dz in enumerate((-.13, -.045, .04, .12)):
            a = (x - s * .02, y - .42, z - .05 + dz); m = (x - s * .05, y - .60 + .03 * (i == 3), z - .07 + dz); e = (x - s * .13, y - .73 + .06 * (i == 3), z - .06 + dz)
            f.join(np.minimum(f.capsule(a, m, .056, .052), f.capsule(m, e, .052, .043)), .025)
        f.join(np.minimum(f.capsule((x, y - .16, z - .16), (x - s * .04, y - .33, z - .29), .07, .06), f.capsule((x - s * .04, y - .33, z - .29), (x - s * .07, y - .48, z - .30), .06, .046)), .03)
    both(hand)
    return arms.mesh(f, 1100)
def patches(): # the side's colour: arm bands and a chest tab
    f = field((-1.7, 3.4, -.9), (1.7, 5.2, .7))
    both(lambda s: f.join(np.maximum(f.capsule(SH(s), EL(s), .355, .28), np.abs((f.p - (A(*SH(s)) * .55 + A(*EL(s)) * .45)) @ (A(*EL(s)) - A(*SH(s)))) - .10), 0))
    f.join(f.box((.34, 4.44, -.675), X, Y, Z, (.17, .07, .025), .02), 0)
    return arms.mesh(f, 420)

PARTS = {'Cloth': cloth, 'Vest': vest, 'Boots': boots, 'Head': head, 'Helmet': helmet, 'Goggles': goggles, 'Gloves': gloves, 'Patches': patches}
if __name__ == '__main__':
    out = ["-- Made by tools/meshes/recruit.py: the Recruit figure on the selection menu as text (don't edit by hand).", 'local V = Vector3.new', 'return {']
    dump = {}
    for name, fn in PARTS.items():
        v, t = fn(); v = np.asarray(v, float)
        lo, hi = v.min(0), v.max(0); size = hi - lo; c = (hi + lo) / 2
        q = np.round((v - lo) / size * (B * B - 1)).astype(int)
        vec = lambda p: 'V(%s)' % ', '.join('%.4f' % x for x in p)
        out.append('\t%s = {size = %s, c = %s,\n\t\tverts = "%s",\n\t\ttris = "%s"},' % (name, vec(size), vec(c), ''.join(enc(int(x)) for x in q.ravel()), ''.join(enc(int(x)) for x in t.ravel())))
        dump[name] = {'v': v.round(4).ravel().tolist(), 't': np.asarray(t).ravel().tolist()}
        print(name, len(v), len(t))
    out.append('}')
    here = os.path.dirname(os.path.abspath(__file__))
    open(os.path.join(here, '../../src/shared/Guns/RecruitMesh.lua'), 'w').write('\n'.join(out) + '\n')
    if len(sys.argv) > 1:
        import json; json.dump(dump, open(sys.argv[1], 'w'))
