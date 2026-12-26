# Shared by the scripts here that model something for the game (bomb.py, defuser.py): shapes made from code, shading worked out
# per corner, and the result written as text that Arms.BuildMesh reads in game. Metres, Z up.
import math, random
import numpy as np
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
V = Vector
YEL, YWORN, RUST, STEEL = (.74, .47, .14), (.62, .55, .43), (.24, .13, .07), (.42, .41, .39)

groups = {} # name -> what's in it; start() names them
def start(*names):
    for k in names: groups[k] = {"v": [], "f": [], "c": [], "d": []}
def add(g, verts, faces, cols, dirt=1.0):
    G = groups[g]; o = len(G["v"])
    G["v"] += [V(v) for v in verts]
    G["f"] += [tuple(i + o for i in f) for f in faces]
    G["c"] += [cols] * len(faces) if isinstance(cols, tuple) and not isinstance(cols[0], tuple) else list(cols)
    G["d"] += [dirt] * len(faces)
def n3(p, s): return noise.noise(p * s)
def basis(a, b, up=None):
    z = (b - a).normalized(); up = up or (V((0, 0, 1)) if abs(z.z) < .9 else V((0, 1, 0)))
    x = up.cross(z).normalized(); return x, z.cross(x), z

# square tube / bar from a to b: chamfered edges that show bare metal and rust where they'd rub
def bar(a, b, w, h=None, ch=.006, col=YEL, up=None, step=.07, wear=.5, g="Paint"):
    a, b = V(a), V(b); h = h or w; x, y, z = basis(a, b, up); L = (b - a).length
    n = max(1, round(L / step)); W, H = w / 2, h / 2
    def ring(d, s): # 8 points
        q = [(-W + ch, -H), (W - ch, -H), (W, -H + ch), (W, H - ch), (W - ch, H), (-W + ch, H), (-W, H - ch), (-W, -H + ch)]
        return [a + z * d + x * (px - math.copysign(s, px)) + y * (py - math.copysign(s, py)) for px, py in q]
    ds = [(0, ch)] + [(ch + (L - 2 * ch) * i / n, 0) for i in range(n + 1)] + [(L, ch)]
    vs, fs, cs = [], [], []
    for d, s in ds: vs += ring(d, s)
    for r in range(len(ds) - 1):
        for i in range(8):
            f = (r * 8 + i, r * 8 + (i + 1) % 8, r * 8 + 8 + (i + 1) % 8, r * 8 + 8 + i); fs.append(f)
            p = sum((vs[k] for k in f), V((0, 0, 0))) / 4
            edge = i % 2 == 1 or r in (0, len(ds) - 2)
            k = n3(p, 13) + .5 * n3(p, 31)
            c = col
            if edge and k > .32 - wear * .5: c = YWORN if k < .42 else RUST
            elif not edge and k > .80 - wear * .22: c = tuple(m * .72 + q * .28 for m, q in zip(col, RUST))
            cs.append(c)
    e = len(vs) - 8
    fs += [tuple(reversed(range(8))), tuple(range(e, e + 8))]; cs += [col, col]
    add(g, vs, fs, cs)
# surface of revolution. prof: [(radius, z, colour of the ring above)]
def lathe(c, prof, seg=20, g="Paint", tilt=None, colf=None, dirt=1.0):
    vs, fs, cs = [], [], []; M = tilt or Matrix.Identity(3); c = V(c)
    for r, z, _ in prof:
        for i in range(seg):
            a = 2 * math.pi * i / seg; vs.append(c + M @ V((r * math.cos(a), r * math.sin(a), z)))
    for k in range(len(prof) - 1):
        for i in range(seg):
            j = (i + 1) % seg; fs.append((k * seg + i, k * seg + j, k * seg + seg + j, k * seg + seg + i))
            cs.append(colf(k, i) if colf and colf(k, i) else prof[k][2])
    if prof[0][0] > 1e-4: fs.append(tuple(reversed(range(seg)))); cs.append(prof[0][2])
    if prof[-1][0] > 1e-4: o = len(vs) - seg; fs.append(tuple(range(o, o + seg))); cs.append(prof[-1][2])
    add(g, vs, fs, cs, dirt)
def curve(pts, n):
    P = [V(p) for p in pts]; P = [P[0] * 2 - P[1]] + P + [P[-1] * 2 - P[-2]]; out = []
    L = len(P) - 3
    for k in range(n + 1):
        t = k / n * L; i = min(int(t), L - 1); t -= i; a, b, c, d = P[i:i + 4]
        out.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
    return out
def tube(pts, r, col, seg=7, g="Paint", n=None, dirt=.6):
    P = curve(pts, n) if n else [V(p) for p in pts]
    vs, fs = [], []; x = None
    for i, p in enumerate(P):
        z = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized()
        x = (V((1, 0, 0)) if abs(z.x) < .8 else V((0, 1, 0))) if x is None else x
        x = (x - z * x.dot(z)).normalized(); y = z.cross(x)
        for k in range(seg): a = 2 * math.pi * k / seg; vs.append(p + x * r * math.cos(a) + y * r * math.sin(a))
    for i in range(len(P) - 1):
        for k in range(seg): j = (k + 1) % seg; fs.append((i * seg + k, i * seg + j, i * seg + seg + j, i * seg + seg + k))
    o = len(vs) - seg; fs += [tuple(reversed(range(seg))), tuple(range(o, o + seg))]
    add(g, vs, fs, col, dirt)
def box(c, size, col, M=None, g="Paint", ch=.003, dirt=1.0):
    M = M or Matrix.Identity(3); c = V(c); z = M.col[2] * size[2] / 2
    n = len(groups[g]["f"]); bar(c - z, c + z, size[0], size[1], ch, col, M.col[1], 9, -2, g)
    for i in range(n, len(groups[g]["d"])): groups[g]["d"][i] = dirt
def bolt(p, d, r=.011):
    x, y, z = basis(V((0, 0, 0)), V(d)); lathe(p, [(r, 0, STEEL), (r, .006, STEEL), (r * .6, .009, STEEL)], 6, "Paint", Matrix((x, y, z)).transposed())

# ===== shade every corner: base colour x grime x how enclosed it is =====
# grimy = the groups that get dirt and shadow; the rest keep their flat colour. low = how much dirt sits near the floor
def srgb(c): return tuple(min(1, max(0, x)) for x in c)
def shade(grimy=("Paint", "Metal"), flat=("Glow",), low_dirt=.7):
    allv, allf = [], []
    for G in groups.values(): o = len(allv); allv += G["v"]; allf += [tuple(i + o for i in f) for f in G["f"]]
    o = len(allv); allv += [V((-3, -3, 0)), V((3, -3, 0)), V((3, 3, 0)), V((-3, 3, 0))]; allf.append((o, o + 1, o + 2, o + 3))
    bvh = BVHTree.FromPolygons(allv, allf)
    gold = math.pi * (3 - 5 ** .5); DIRS = []
    for i in range(28): z = 1 - (i + .5) / 28; q = math.sqrt(1 - z * z); DIRS.append(V((q * math.cos(gold * i), q * math.sin(gold * i), z)))
    memo = {}
    def ao(p, nrm):
        k = (round(p.x, 3), round(p.y, 3), round(p.z, 3), round(nrm.x, 1), round(nrm.y, 1), round(nrm.z, 1))
        if k in memo: return memo[k]
        x, y, z = basis(V((0, 0, 0)), nrm); hit = 0
        for d in DIRS:
            w = (x * d.x + y * d.y + z * d.z); r = bvh.ray_cast(p + nrm * .004, w, .35)
            if r[0] is not None: hit += 1 - (r[3] / .35) * .8
        memo[k] = 1 - hit / len(DIRS); return memo[k]
    final = {}
    for name, G in groups.items():
        vs, fs = G["v"], G["f"]
        nr = []
        for f in fs:
            a = V((0, 0, 0))
            for i in range(len(f)): a += vs[f[i]].cross(vs[f[(i + 1) % len(f)]])
            nr.append(a.normalized() if a.length > 0 else V((0, 0, 1)))
        around = {}
        for i, f in enumerate(fs):
            for v in f: around.setdefault(v, []).append(i)
        out, idx, tris = [], {}, []
        for i, f in enumerate(fs):
            cs = []
            for v in f:
                m = sum((nr[j] for j in around[v] if nr[j].dot(nr[i]) > .80), V((0, 0, 0))).normalized() # corners sharper than ~37 degrees stay hard
                p = vs[v]; c = G["c"][i]
                if name in grimy:
                    d = G["d"][i]; k = .5 + .5 * n3(p, 6) + .25 * n3(p, 19)
                    a = .30 + .70 * ao(p, m) ** 1.1
                    low = max(0, 1 - p.z / .45) * .35 * d
                    t = min(.6, max(0, k - .52) * .95 * d + low * low_dirt)
                    c = tuple((x * (1 - t) + y * t) * a * (1.02 + .10 * n3(p, 40)) for x, y in zip(c, (.15, .105, .07)))
                c = tuple(round(x * 20) / 20 for x in srgb(c)) if name not in flat else srgb(c)
                key = (v, tuple(round(x, 1) for x in m), c)
                if key not in idx: idx[key] = len(out); out.append((p, c))
                cs.append(idx[key])
            for j in range(1, len(cs) - 1):
                a, b, d = (out[cs[q]][0] for q in (0, j, j + 1))
                if (b - a).cross(d - a).length > 1e-9: tris.append((cs[0], cs[j], cs[j + 1]))
        final[name] = (out, tris); print(name, "verts", len(out), "tris", len(tris))
    return final

# ===== text for the game =====
AL = ''.join(chr(i) for i in range(35, 127) if chr(i) not in '\\]'); B = len(AL) # the same as ArmMeshes: Arms.BuildMesh reads both
enc = lambda i: AL[i // B] + AL[i % B]
LIFT = .8 # Studio shows these colours darker than Blender does
def write(path, items, first, note, axes=lambda p: (-p.x, p.z, p.y)): # axes: from here to Roblox; as it stands the front is -Z
    L = ["-- " + note, "local V = Vector3.new", "return {"]
    if first: L.append('\talphabet = "%s",' % AL.replace('"', '\\"'))
    for name, out, tris in items:
        a = np.array([axes(p) for p, _ in out]); lo, hi = a.min(0), a.max(0); size = hi - lo
        q = np.round((a - lo) / size * (B * B - 1)).astype(int); ids = []
        pal, pid = [], {}
        for _, c in out:
            if c not in pid: pid[c] = len(pal); pal.append(c)
            ids.append(pid[c])
        s = lambda t: t.replace('"', '\\"'); vec = lambda p: 'V(%s)' % ', '.join('%.5f' % x for x in p)
        L.append('\t%s = {size = %s, c = %s,\n\t\tpal = "%s",\n\t\tverts = "%s",\n\t\tcols = "%s",\n\t\ttris = "%s"},' % (name, vec(size), vec((lo + hi) / 2),
            ''.join('%02x%02x%02x' % tuple(round(x ** LIFT * 255) for x in c) for c in pal), s(''.join(enc(int(x)) for x in q.ravel())), s(''.join(enc(i) for i in ids)), s(''.join(enc(i) for t in tris for i in t))))
    L.append('}'); t = '\n'.join(L) + '\n'; assert len(t) < 199000, (path, len(t)); open(path, 'w').write(t); print(path, len(t))
def cut(final, name, n): # big groups go in pieces: a script can't hold more than 200,000 characters
    out, tris = final[name]; k = math.ceil(len(tris) / n); res = []
    for i in range(k):
        t = tris[i * len(tris) // k:(i + 1) * len(tris) // k]; m = {}; o = []
        for tri in t:
            for v in tri:
                if v not in m: m[v] = len(o); o.append(out[v])
        res.append(("%s%d" % (name, i + 1), o, [tuple(m[v] for v in q) for q in t]))
    return res
