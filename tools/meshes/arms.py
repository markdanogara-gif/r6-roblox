# Builds the first-person arm meshes (gloved hands in five poses + one sleeve) and writes them as text into
# src/shared/Guns/ArmMeshes.lua, which Guns/Arms turns into meshes in the game, so nothing has to be imported.
# Run: python3 tools/meshes/arms.py   (needs numpy, scikit-image, fast-simplification)
# Every pose is a RIGHT hand (the left one is its mirror image). Studs. -Z forward, +Y up, thumb side = -X.
import os, sys, numpy as np
from skimage import measure
import fast_simplification

CELL = 0.0125
A = lambda *p: np.array(p, float)

class Field:
    def __init__(s, lo, hi):
        s.lo = A(*lo); n = np.ceil((A(*hi) - s.lo) / CELL).astype(int) + 1
        g = np.meshgrid(*[s.lo[i] + np.arange(n[i]) * CELL for i in range(3)], indexing='ij')
        s.p = np.stack(g, -1); s.d = np.full(n, 9.0)
    def capsule(s, a, b, ra, rb):
        a, b = A(*a), A(*b); ab = b - a
        t = np.clip(((s.p - a) @ ab) / max(ab @ ab, 1e-9), 0, 1)
        return np.linalg.norm(s.p - (a + t[..., None] * ab), axis=-1) - (ra + (rb - ra) * t)
    def box(s, c, x, y, z, half, r): # rounded box with its own axes
        q = np.stack([(s.p - A(*c)) @ (A(*v) / np.linalg.norm(v)) for v in (x, y, z)], -1)
        q = np.abs(q) - (A(*half) - r)
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - r
    def join(s, d, k): # smooth union
        if k <= 0: s.d = np.minimum(s.d, d); return
        h = np.clip(0.5 + 0.5 * (s.d - d) / k, 0, 1)
        s.d = s.d * (1 - h) + d * h - k * h * (1 - h)

def smin(a, b, k):
    h = np.clip(0.5 + 0.5 * (a - b) / k, 0, 1)
    return a * (1 - h) + b * h - k * h * (1 - h)

def chain(f, pts, r0, r1): # a finger: joints slightly thicker than the bones between them
    n = len(pts) - 1; d = None
    for i in range(n):
        a, b = pts[i], pts[i + 1]; ra = r0 + (r1 - r0) * i / n; rb = r0 + (r1 - r0) * (i + 1) / n
        m = (A(*a) + A(*b)) / 2; rm = (ra + rb) / 2 * 0.93
        for c in (f.capsule(a, m, ra, rm), f.capsule(m, b, rm, rb)):
            d = c if d is None else smin(d, c, 0.012)
    return d

def mesh(f, tris):
    v, t, _, _ = measure.marching_cubes(f.d, 0, spacing=(CELL,) * 3)
    v = v + f.lo
    v, t = fast_simplification.simplify(v.astype(np.float32), t.astype(np.int32), target_count=tris, agg=3)
    # outward winding (counter-clockwise seen from outside)
    vol = np.einsum('ij,ij->i', v[t[:, 0]], np.cross(v[t[:, 1]], v[t[:, 2]])).sum()
    return v, t if vol > 0 else t[:, ::-1]

def cuff(f, wrist, back): # the glove's wrist and flared cuff; back = direction of the forearm
    w, b = A(*wrist), A(*back); b = b / np.linalg.norm(b)
    f.join(f.capsule(w - b * 0.05, w + b * 0.04, 0.083, 0.083), 0.05)
    f.join(f.capsule(w + b * 0.03, w + b * 0.10, 0.098, 0.106), 0.012)

def hold(index): # wrapped round an upright grip whose middle is at (0,-.1,.08); index = finger on the trigger
    f = Field((-.27, -.42, -.36), (.32, .24, .62))
    n = A(-.82, 0, -.57) # palm faces forward and in
    side = A(.57, 0, -.82)
    f.join(f.box((.115, -.115, .17), side, (0, 1, 0), n, (.12, .15, .055), .05), 0)
    f.join(f.capsule((.06, .0, .24), (.02, -.02, .235), .06, .055), .05) # web between thumb and hand
    f.join(f.capsule((.07, -.2, .25), (.10, -.05, .29), .065, .06), .05) # heel of the hand
    if index:
        fi = [chain(f, [(.155, .035, .06), (.15, .055, -.07), (.10, .055, -.18), (.02, .04, -.215)], .042, .032)]
    else:
        fi = [chain(f, [(.165, .01, .05), (.13, .005, -.08), (-.02, 0, -.115), (-.125, 0, -.03), (-.115, 0, .05)], .043, .033)]
    for i, y in enumerate((-.065, -.142, -.215)):
        r = .042 - .003 * i; k = .008 * i
        fi.append(chain(f, [(.168 - k, y, .05), (.135 - k, y - .004, -.085 + k), (-.02, y - .008, -.115 + k),
                            (-.125, y - .008, -.035 + k), (-.115, y - .008, .05)], r, r * .8))
    d = np.minimum.reduce(fi); f.join(d, .028)
    f.join(chain(f, [(.05, -.005, .25), (-.075, .035, .20), (-.135, .055, .07), (-.13, .06, -.05)], .055, .036), .03)
    cuff(f, (.115, -.16, .36), (.12, -.25, 1))
    return mesh(f, 1300), (.115, -.16, .40)

def support(): # cradling a square handguard from below; its underside is at y = 0, sides at x = -.155 and .115
    f = Field((-.32, -.34, -.24), (.40, .30, .52))
    f.join(f.box((.02, -.055, .02), (1, 0, 0), (0, 1, 0), (0, 0, 1), (.14, .052, .15), .05), 0)
    f.join(f.capsule((.11, -.075, .13), (-.02, -.08, .15), .062, .058), .05)
    fi = []
    for i, z in enumerate((-.125, -.045, .035, .11)):
        r = .041 - .002 * i; l = (.17, .19, .175, .13)[i]
        fi.append(chain(f, [(-.09, -.055, z), (-.185, -.03, z - .005), (-.205, l * .55, z - .012), (-.175, l + .02, z - .015)], r, r * .8))
    f.join(np.minimum.reduce(fi), .028)
    f.join(chain(f, [(.10, -.05, .10), (.165, .02, .03), (.165, .11, -.05), (.15, .165, -.11)], .054, .036), .03)
    cuff(f, (.13, -.13, .25), (.35, -.55, 1))
    return mesh(f, 1300), (.14, -.15, .28)

def flat(press): # an open hand, palm down with the wrist at 0; press = bent back at the wrist, palm forward
    f = Field((-.36, -.2, -.72), (.26, .22, .22)) if not press else Field((-.36, -.2, -.26), (.26, .74, .28))
    def T(p):
        if not press: return p
        x, y, z = p; z += .06; return (x, -.985 * z - .1 * y, y - .1 * z - .1) # fingers up and leaning in, palm forward
    X, Y, Z = (1, 0, 0), T((0, 1, -.06)), T((0, 0, -1.06))
    o = A(*T((0, 0, -.06)))
    f.join(f.box(T((0, 0, -.23)), X, A(*Y) - o, A(*Z) - o, (.13, .05, .15), .048), 0)
    f.join(f.capsule(T((-.075, -.02, -.13)), T((-.09, -.015, -.22)), .058, .05), .05)
    f.join(f.capsule(T((.08, -.02, -.12)), T((.09, -.01, -.24)), .052, .045), .05)
    fi = []
    for i, (x, l, a) in enumerate(((-.095, .245, -.10), (-.032, .275, -.02), (.034, .255, .05), (.096, .20, .14))):
        r = .040 - (.004 if i == 3 else 0); z = -.35 + (.02 if i in (0, 2) else .05 if i == 3 else 0)
        j = [(x + a * l * t, .006 - .035 * t * t, z - l * t) for t in (0, .42, .72, 1)]
        fi.append(chain(f, [T(p) for p in j], r, r * .78))
    f.join(np.minimum.reduce(fi), .028)
    f.join(chain(f, [T(p) for p in ((-.08, -.015, -.13), (-.165, -.025, -.22), (-.215, -.03, -.31), (-.235, -.035, -.39))], .054, .035), .03)
    if press: f.join(f.capsule((0, 0, 0), T((0, 0, -.13)), .078, .07), .05)
    cuff(f, (0, 0, .0), (0, 0, 1))
    return mesh(f, 1300), (0, 0, .04)

def sleeve(): # forearm in a sleeve, wrist at z = -.5, elbow at .5; stretched to length in the game
    n, m = 34, 18; v = []; t = []
    for i in range(n):
        k = i / (n - 1); z = k - .5
        r = .098 + .052 * min(1, k / .62) ** .8 - .012 * max(0, (k - .7) / .3) # thickest below the elbow
        r += .012 * (k < .05) # cuff hem
        for j in range(m):
            a = 2 * np.pi * j / m
            fold = .007 * np.sin(k * 46 + 1.7 * np.sin(a * 2 + k * 9)) * (.35 + k) + .004 * np.sin(k * 90 + a * 3)
            q = r + (fold if k >= .05 else 0)
            v.append((q * 1.06 * np.cos(a), q * .95 * np.sin(a) - .012 * np.sin(np.pi * k), z))
    for i in range(n - 1):
        for j in range(m):
            a, b, c, d = i * m + j, i * m + (j + 1) % m, (i + 1) * m + j, (i + 1) * m + (j + 1) % m
            t += [(a, b, c), (b, d, c)]
    for ring, z in ((0, -.5), (n - 1, .5)):
        v.append((0, 0, z)); c = len(v) - 1
        for j in range(m):
            a, b = ring * m + j, ring * m + (j + 1) % m
            t.append((c, b, a) if ring == 0 else (c, a, b))
    return (np.array(v), np.array(t)), None

ALPHABET = ''.join(chr(c) for c in range(35, 127) if chr(c) not in '\\]"')
B = len(ALPHABET)
enc = lambda n: ALPHABET[n // B] + ALPHABET[n % B]

def build():
    return {'Grip': hold(True), 'Hold': hold(False), 'Support': support(), 'Open': flat(False), 'Press': flat(True), 'Sleeve': sleeve()}

if __name__ == '__main__':
    out = ['-- Made by tools/meshes/arms.py: first-person hands and sleeve as text (don\'t edit by hand).', '-- c = middle of the mesh in hand space, w = where the wrist is.', 'local V = Vector3.new', 'return {', '\talphabet = "%s",' % ALPHABET]
    made = build()
    for name, ((v, t), w) in made.items():
        lo, hi = v.min(0), v.max(0); size = hi - lo; c = (hi + lo) / 2
        q = np.round((v - lo) / size * (B * B - 1)).astype(int)
        V = lambda p: 'V(%s)' % ', '.join('%.4f' % x for x in p)
        out.append('\t%s = {size = %s, c = %s, w = %s,\n\t\tverts = "%s",\n\t\ttris = "%s"},' % (name, V(size), V(c), V(w or (0, 0, 0)),
            ''.join(enc(int(x)) for x in q.ravel()), ''.join(enc(int(x)) for x in t.ravel())))
        print(name, len(v), len(t), size.round(2))
    out.append('}')
    here = os.path.dirname(os.path.abspath(__file__))
    open(os.path.join(here, '../../src/shared/Guns/ArmMeshes.lua'), 'w').write('\n'.join(out) + '\n')
    if len(sys.argv) > 1: # preview data
        import json; json.dump({k: {'v': np.asarray(m[0]).round(4).ravel().tolist(), 't': np.asarray(m[1]).ravel().tolist()} for k, (m, w) in made.items()}, open(sys.argv[1], 'w'))
