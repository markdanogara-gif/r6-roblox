# The bomb: a drum and three gas bottles in a yellow lifting cage (Mark's reference: references/bomb-chassis-dec24-ref.png).
# Run: python3 tools/blender/bomb.py   (pip bpy, numpy). Writes bomb.blend and previews to /mnt/project-files/models/ and
# the mesh as text to src/shared/Guns/BombMeshA, B and C.lua, which BombClient builds in game, so nothing has to be imported.
#
# Metres here, Z up, front = -Y, origin on the floor in the middle. Nobody publishes the game bomb's size, so everything is
# scaled from a real open-head 55 gallon drum: 24.5 in (0.62 m) across, 34.75 in (0.88 m) tall. That makes the cage
# 0.92 x 0.92 x 1.37 m and the mast's tip 2.4 m. Bottles are 9 in (0.23 m) across, a normal cylinder size.
# In game a metre here is 3 studs (K in MatchProps, SCALE in BombClient), so the top bar is just under standing eye level.
# MatchProps.lua has the same numbers for the solid parts players and bullets hit.
import bpy, math, os, sys, random
import numpy as np
from mathutils import Vector, Matrix, noise
from mathutils.bvhtree import BVHTree
random.seed(7)
HERE = os.path.dirname(os.path.abspath(__file__)); OUT = "/mnt/project-files/models/"
V = Vector
R, DH, DZ = .311, .88, .10      # drum radius, height, bottom above the floor
S, CH, T = .46, 1.37, .07       # cage half width, height, tube size
BR, BZ, BH = .125, DZ + DH - .005, .80  # bottles
BOTTLES = {"red": (-.135, -.06), "green": (.125, -.085), "grey": (.0, .155)}
MAST = (.0, .015)

YEL, YWORN, RUST, STEEL = (.74, .47, .14), (.62, .55, .43), (.24, .13, .07), (.42, .41, .39)
OLIVE, BLACK, DARK = (.20, .205, .155), (.055, .053, .05), (.10, .10, .105)
RED, GREEN, GREY = (.35, .145, .105), (.215, .245, .14), (.27, .265, .26)
BRASS, STRAP, HOSE, GHOSE, WIRE = (.68, .59, .42), (.52, .17, .08), (.07, .16, .07), (.24, .22, .20), (.45, .05, .05)

groups = {k: {"v": [], "f": [], "c": [], "d": []} for k in ("Paint", "Metal", "Glow", "Lamp")}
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

# ===== cage =====
s = S - T / 2
for x in (-s, s):
    for y in (-s, s): bar((x, y, .012), (x, y, CH - T), T)
for z, w in ((CH - T / 2, T), (T / 2, T), (.53, .06)): # top, floor and middle rings
    e = S if z > 1 else s - T / 2
    for q in (-s, s):
        bar((-e, q, z), (e, q, z), w); bar((q, -(s - T / 2), z), (q, s - T / 2, z), w)
for q in (-s, s): # thin rail through the netting
    bar((-s + .03, q, .34), (s - .03, q, .34), .032); bar((q, -s + .03, .34), (q, s - .03, .34), .032)
for q in (-.12, .12): bar((-s, q, .055), (s, q, .055), .07, .05, col=tuple(c * .72 for c in YEL))
bar((0, -s, .055), (0, s, .055), .07, .05, col=tuple(c * .72 for c in YEL))
for i in range(4): # everything that repeats on the four sides
    M = Matrix.Rotation(i * math.pi / 2, 3, 'Z'); P = lambda x, y, z: M @ V((x, y, z)); out = M @ V((0, -1, 0))
    def grab(a, b, off=.038, w=.03): # a bar standing off the frame on two feet
        a, b = P(*a), P(*b); d = (b - a).normalized() * .018
        bar(a + out * off, b + out * off, w, w * .8, .004, up=out, step=.12)
        for q in (a + d, b - d): bar(q - out * .002, q + out * (off - .008), w * .9, w * .9, .003, wear=.2)
    yf = -S
    grab((-s, yf, 1.05), (-s, yf, 1.33)); grab((s, yf, 1.05), (s, yf, 1.33))
    grab((-s, yf, .16), (-s, yf, .47)); grab((s, yf, .16), (s, yf, .47))
    grab((-.27, yf + .005, .53), (.27, yf + .005, .53), .055, .035)
    # chain link, two layers of slanted wire
    lo, hi, hw, cell = .07, .50, s - T / 2, .07
    k = -hw - (hi - lo)
    while k < hw:
        for sgn in (1, -1):
            x0, z0, x1, z1 = k, lo, k + hi - lo, hi
            if x0 < -hw: z0 += -hw - x0; x0 = -hw
            if x1 > hw: z1 -= x1 - hw; x1 = hw
            if x1 - x0 > .01: tube([P(sgn * x0, -s + sgn * .0025, z0), P(sgn * x1, -s + sgn * .0025, z1)], .0024, (.30, .24, .17), 3, dirt=.3)
        k += cell
    # corner shoes with bolts
    for sg in (-1, 1):
        box(P(sg * (S - .075), -S - .003, .052), (.16, .012, .105), DARK, M, ch=.004)
        for dx in (.03, .115): bolt(P(sg * (S - dx), -S - .009, .055), out)

# ===== drum =====
c = V((0, 0, DZ)); top = DH; H = lambda k, i: (.72, .44, .10) if (i + 0) % 6 < 3 else BLACK
prof = [(.02, 0, OLIVE), (.12, .006, OLIVE), (.20, .028, OLIVE), (.26, .07, OLIVE), (.295, .125, OLIVE), (R - .004, .19, OLIVE)]
prof += [(R - .004, .19 + .54 * i / 9, OLIVE) for i in range(1, 9)]
prof += [(R - .004, .735, OLIVE)]
lathe(c, prof, 32)
# hazard band: slanted stripes
seg, vs, fs, cs = 48, [], [], []
for z, sh, r in ((.735, 0, R + .002), (.745, 0, R + .008), (.835, .20, R + .008), (.845, .20, R + .002)):
    for i in range(seg): a = 2 * math.pi * i / seg + sh; vs.append(c + V((r * math.cos(a), r * math.sin(a), z)))
for k in range(3):
    for i in range(seg):
        j = (i + 1) % seg; fs.append((k * seg + i, k * seg + j, k * seg + seg + j, k * seg + seg + i))
        cs.append((.70, .41, .10) if i % 6 < 3 else BLACK)
add("Paint", vs, fs, cs)
lathe(c, [(R + .002, .845, DARK), (R + .012, .85, DARK), (R + .012, .872, DARK), (R - .01, .88, OLIVE), (R - .03, .872, DARK), (R - .055, .872, OLIVE), (R - .07, .866, DARK), (.02, .866, DARK)], 32)
for sg in (-1, 1): # carrying handles, left and right
    y = R - .008
    box((sg * y, 0, .66), (.012, .20, .06), DARK)
    tube([(sg * y, -.075, .665), (sg * (y + .035), -.078, .668), (sg * (y + .062), -.055, .69), (sg * (y + .062), .055, .69), (sg * (y + .035), .078, .668), (sg * y, .075, .665)], .0095, STEEL, 7, n=15)

# a sign: a triangle or a plate that follows the curve of what it is stuck to
def patch(cx, cy, r, ang, z, pts, col, lift): # pts in metres on the unrolled surface
    n = 4
    vs, fs = [], []
    for i in range(1, len(pts) - 1):
        a, b, d = V((*pts[0], 0)), V((*pts[i], 0)), V((*pts[i + 1], 0)); idx = {}
        for u in range(n + 1):
            for v in range(n + 1 - u):
                p = a + (b - a) * u / n + (d - a) * v / n; t = ang + p.x / r
                idx[u, v] = len(vs); vs.append(V((cx + (r + lift) * math.cos(t), cy + (r + lift) * math.sin(t), z + p.y)))
        for u in range(n):
            for v in range(n - u):
                fs.append((idx[u, v], idx[u + 1, v], idx[u, v + 1]))
                if u + v < n - 1: fs.append((idx[u + 1, v], idx[u + 1, v + 1], idx[u, v + 1]))
    add("Paint", vs, fs, col, .5)
def warning(cx, cy, r, ang, z, k=1.0):
    tri = lambda q, o=0: [(-q, -q * .58 + o), (q, -q * .58 + o), (0, q * 1.15 + o)]
    patch(cx, cy, r, ang, z, tri(.058 * k), (.07, .06, .05), .0012); patch(cx, cy, r, ang, z, tri(.046 * k), (.74, .46, .12), .0024)
    patch(cx, cy, r, ang, z, [(-.006 * k, -.002 * k), (.006 * k, -.002 * k), (.009 * k, .028 * k), (-.009 * k, .028 * k)], (.07, .06, .05), .0036) # an exclamation mark
    patch(cx, cy, r, ang, z, [(-.007 * k, -.018 * k), (.007 * k, -.018 * k), (.007 * k, -.008 * k), (-.007 * k, -.008 * k)], (.07, .06, .05), .0036)
fr = -math.pi / 2
patch(0, 0, R - .004, fr, DZ + .53, [(-.075, -.10), (.075, -.10), (.075, .10), (-.075, .10)], (.62, .43, .13), .0015)
warning(0, 0, R - .002, fr, DZ + .535, 1.05)
patch(0, 0, R - .004, fr, DZ + .45, [(-.055, -.006), (.055, -.006), (.055, .004), (-.055, .004)], (.09, .08, .06), .003)
patch(0, 0, R - .004, math.pi / 2 + .3, DZ + .28, [(-.06, -.035), (.06, -.035), (.06, .035), (-.06, .035)], (.33, .10, .07), .0015)

# ===== bottles =====
def bottle(x, y, col, valve):
    d = BH; pr = [(BR - .02, 0, col), (BR, .02, col)] + [(BR, .02 + (d - .24) * i / 7, col) for i in range(1, 8)]
    for i in range(1, 7): a = i / 7 * math.pi / 2; pr.append((.028 + (BR - .028) * math.cos(a), d - .22 + .17 * math.sin(a), col))
    lathe((x, y, BZ), pr + [(.032, d - .045, BRASS)], 20)
    lathe((x, y, BZ), [(.032, d - .05, BRASS), (.032, d - .02, BRASS), (.022, d - .018, BRASS), (.022, d + .035, BRASS)], 12, "Metal")
    lathe((x, y, BZ), [(.034, d + .03, BLACK), (.036, d + .034, BLACK), (.036, d + .125, BLACK), (.033, d + .13, BLACK)], 12)
    lathe((x, y, BZ), [(.022, d + .13, BRASS), (.024, d + .135, BRASS), (.042, d + .155, BRASS), (.042, d + .162, BRASS), (.02, d + .158, BRASS)], 14, "Metal")
    a = V((x, y, BZ + d + .008)); v = V((math.cos(valve), math.sin(valve), 0))
    tube([a, a + v * .062], .012, BRASS, 8, "Metal"); tube([a + v * .058, a + v * .08], .017, BRASS, 6, "Metal"); tube([a, a - v * .045], .010, BRASS, 8, "Metal")
    return a + v * .078, v
def gauge(p, d, r=.024):
    x, y, z = basis(V((0, 0, 0)), V(d)); M = Matrix((x, y, z)).transposed()
    lathe(p, [(r, -.008, BRASS), (r, .008, BRASS), (r * .86, .010, BRASS)], 14, "Metal", M); lathe(V(p) + V(d).normalized() * .0085, [(r * .82, 0, (.80, .78, .70)), (r * .8, .001, (.80, .78, .70))], 14, "Paint", M, dirt=.3)
vr, dr = bottle(*BOTTLES["red"], RED, math.radians(200)); vg, dg = bottle(*BOTTLES["green"], GREEN, math.radians(-20)); vy, dy = bottle(*BOTTLES["grey"], GREY, math.radians(75))
zt = BZ + BH + .008
gauge((BOTTLES["green"][0] - .055, BOTTLES["green"][1] - .012, zt + .03), (0, -1, .15)); gauge((BOTTLES["grey"][0] + .055, BOTTLES["grey"][1], zt + .03), (.6, .8, .1))
warning(*BOTTLES["red"], BR, math.radians(235), BZ + .50); warning(*BOTTLES["green"], BR, math.radians(285), BZ + .50); warning(*BOTTLES["grey"], BR, math.radians(80), BZ + .50)
# two ratchet straps round all three: the outline of the three circles
def hull(r, n=60):
    P = []
    for i in range(n):
        a = 2 * math.pi * i / n; d = V((math.cos(a), math.sin(a)))
        P.append(max((V(b) + d * r for b in BOTTLES.values()), key=lambda p: p.dot(d)))
    return P
for z in (.115, .455):
    o = hull(BR + .004); vs, fs = [], []; n = len(o)
    for dz, r in ((-.02, -.004), (-.02, 0), (.02, 0), (.02, -.004)):
        for p in hull(BR + .0045 + r): vs.append(V((p.x, p.y, BZ + z + dz)))
    for k in range(3):
        for i in range(n): j = (i + 1) % n; fs.append((k * n + i, k * n + j, k * n + n + j, k * n + n + i))
    add("Paint", vs, fs, STRAP, .8)
    b = V((-.005, -.203, BZ + z)); tilt = Matrix.Rotation(math.radians(-5.5), 3, 'Z') # buckle on the front
    for dx in (-.045, .045): box(b + V((dx, -.004, 0)), (.012, .02, .056), BRASS, tilt, "Metal")
    for dz in (-.022, .022): box(b + V((0, -.004, dz)), (.09, .012, .008), BRASS, tilt, "Metal")
    box(b + V((.01, -.012, 0)), (.035, .02, .03), BRASS, tilt, "Metal")
# mast with couplings and a gauge
mz = lambda z: (MAST[0], MAST[1], z)
lathe(mz(0), [(.017, BZ, BRASS), (.017, 2.38, BRASS), (.013, 2.393, BRASS), (.004, 2.40, BRASS)], 12, "Metal")
for z in (1.72, 1.99, 2.10, 2.22): lathe(mz(z), [(.018, -.012, BRASS), (.022, -.010, BRASS), (.022, .010, BRASS), (.018, .012, BRASS)], 12, "Metal")
tube([mz(2.10), (-.035, .010, 2.10), (-.052, .008, 2.115), (-.055, .008, 2.15)], .007, BRASS, 7, "Metal", 8); gauge((-.055, .008, 2.165), (-.3, -1, 0), .03)
tube([mz(1.99), (.03, .012, 1.99)], .008, BRASS, 7, "Metal")
for b in ("red", "green", "grey"): # manifold from the bottles to the mast
    x, y = BOTTLES[b]; tube([(x, y, zt), mz(zt)], .009, BRASS, 7, "Metal")

# phones taped on, screens lit
def phone(b, ang, z, w=.055, h=.10, screens=((.018, .032),)):
    x, y = BOTTLES[b]; d = V((math.cos(ang), math.sin(ang), 0)); X = V((-d.y, d.x, 0)); M = Matrix((X, -d, V((0, 0, 1)))).transposed()
    p = V((x, y, z)) + d * (BR + .012)
    box(p, (w, .024, h), DARK, M); box(p + V((0, 0, h * .60)) + X * w * .35, (.007, .007, .045), BLACK, M)
    for dz, hh in screens: box(p + d * .0125 + V((0, 0, dz)), (w * .74, .003, hh), (.45, .85, .95), M, "Glow", .0006)
    for r in range(2):
        for q in range(3): box(p + d * .0125 + V((0, 0, -h * .18 - r * .016)) + X * (q - 1) * w * .24, (w * .16, .004, .009), (.42, .43, .44), M, ch=.0008)
    lathe((x, y, z), [(BR + .003, -.05, BLACK), (BR + .003, -.034, BLACK)], 20)
phone("green", math.radians(-58), BZ + .36, .085, .085, ((.022, .026),)); phone("green", math.radians(-20), BZ + .50); phone("green", math.radians(-62), BZ + .27, .085, .05, ((.006, .026),))
phone("red", math.radians(170), BZ + .42); phone("grey", math.radians(40), BZ + .44, .065, .11); phone("grey", math.radians(100), BZ + .30, .085, .085, ((.022, .026),))
# a small bottle taped to the red one
sb = V((-.225, -.195, BZ + .245)); tl = Matrix.Rotation(math.radians(8), 3, 'Y') @ Matrix.Rotation(math.radians(-6), 3, 'X')
lathe(sb, [(.036, 0, (.50, .49, .46)), (.043, .01, (.50, .49, .46)), (.043, .15, (.50, .49, .46)), (.036, .185, (.50, .49, .46)), (.016, .205, (.50, .49, .46))], 14, tilt=tl)
lathe(sb, [(.0445, .05, (.50, .12, .07)), (.0445, .11, (.50, .12, .07))], 14, tilt=tl); lathe(sb, [(.018, .203, BLACK), (.022, .207, BLACK), (.022, .25, BLACK), (.018, .255, BLACK)], 10, tilt=tl)
lathe(sb, [(.0455, .125, BLACK), (.0455, .145, BLACK)], 14, tilt=tl); box(sb + V((.045, .04, .14)), (.05, .05, .02), BLACK)

# ===== hoses =====
f, g_ = -S - .055, S + .055
tube([vg, vg + dg * .07 + V((0, 0, .015)), (.36, -.22, zt + .01), (.33, -.36, zt - .09), (.10, -.44, 1.56), (-.18, -.50, 1.47), (-.335, -.535, 1.30), (-.345, f - .025, 1.05), (-.345, f - .015, .75), (-.36, f - .02, .45),
      (-.40, f - .05, .15), (-.33, f - .10, .02), (-.10, f - .13, .017), (.25, f - .09, .017), (.50, f - .03, .017), (g_ + .02, -.30, .017), (g_ + .03, .05, .017), (g_ - .01, .22, .06), (.42, .16, .17), (.30, .08, .20), (.27, .06, .21)], .0135, HOSE, 7, n=72, dirt=.5)
for z in (1.13, .78): # tape round the front left post
    bar((-s - .005, -s - .012, z - .022), (-s - .005, -s - .012, z + .022), T + .022, T + .10, .008, (.16, .155, .15), wear=-2)
tube([vr, vr + dr * .06, (-.36, -.10, zt + .01), (-.33, -.25, zt - .06), (-.10, -.27, 1.60), (.16, -.33, 1.38), (.27, -.345, 1.12), (.28, -.345, .80), (.235, -.335, .50), (.14, -.35, .40), (.09, -.31, .385)], .011, GHOSE, 8, n=40, dirt=.5)
tube([vy, vy + dy * .06, (.10, .34, zt - .02), (.22, .38, 1.60), (.30, .35, 1.25), (.33, .27, .95), (.36, .20, .60), (.30, .16, .42), (.25, .12, .40)], .011, GHOSE, 8, n=28, dirt=.5)
lathe((.09, -.292, DZ + .285), [(.022, 0, STEEL), (.022, .02, STEEL), (.016, .028, STEEL)], 10, tilt=Matrix.Rotation(math.radians(90), 3, 'X'))
tube([tuple(sb + V((.03, -.01, .235))), (-.10, -.22, BZ + .50), (.02, -.235, BZ + .46), (.17, -.215, BZ + .42), (.245, -.13, BZ + .30), (.22, -.12, BZ + .10), (.12, -.235, BZ + .02), (-.08, -.25, BZ + .012), (-.22, -.12, BZ + .012)], .0042, WIRE, 5, n=30, dirt=.3)
tube([(.24, .05, BZ + .012), (.18, .18, BZ + .012), (.0, .262, BZ + .02), (-.02, .275, BZ + .25), (.05, .268, BZ + .30)], .0042, WIRE, 5, n=20, dirt=.3)
# red warning lamps on the bottle caps
for b in BOTTLES.values(): lathe((*b, BZ + BH + .158), [(.026, 0, (.9, .08, .05)), (.026, .018, (.9, .08, .05)), (.018, .032, (.9, .08, .05)), (.006, .037, (.9, .08, .05))], 12, "Lamp")

# ===== shade every corner: base colour x grime x how enclosed it is =====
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
def srgb(c): return tuple(min(1, max(0, x)) for x in c)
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
            if name in ("Paint", "Metal"):
                d = G["d"][i]; k = .5 + .5 * n3(p, 6) + .25 * n3(p, 19)
                a = .30 + .70 * ao(p, m) ** 1.1
                low = max(0, 1 - p.z / .45) * .35 * d
                t = min(.6, max(0, k - .52) * .95 * d + low * .7)
                c = tuple((x * (1 - t) + y * t) * a * (1.02 + .10 * n3(p, 40)) for x, y in zip(c, (.15, .105, .07)))
            c = tuple(round(x * 20) / 20 for x in srgb(c)) if name != "Glow" else srgb(c)
            key = (v, tuple(round(x, 1) for x in m), c)
            if key not in idx: idx[key] = len(out); out.append((p, c))
            cs.append(idx[key])
        for j in range(1, len(cs) - 1):
            a, b, d = (out[cs[q]][0] for q in (0, j, j + 1))
            if (b - a).cross(d - a).length > 1e-9: tris.append((cs[0], cs[j], cs[j + 1]))
    final[name] = (out, tris); print(name, "verts", len(out), "tris", len(tris))

# ===== text for the game: Roblox (x, y, z) = (-x, z, y) here, so the front is -Z =====
AL = ''.join(chr(i) for i in range(35, 127) if chr(i) not in '\\]'); B = len(AL) # the same as ArmMeshes: Arms.BuildMesh reads both
enc = lambda i: AL[i // B] + AL[i % B]
LIFT = .8 # Studio shows these colours darker than Blender does
def write(path, items, first):
    L = ["-- Made by tools/blender/bomb.py: the bomb's mesh as text (don't edit by hand). BombClient builds it.", "local V = Vector3.new", "return {"]
    if first: L.append('\talphabet = "%s",' % AL.replace('"', '\\"'))
    for name, out, tris in items:
        a = np.array([(-p.x, p.z, p.y) for p, _ in out]); lo, hi = a.min(0), a.max(0); size = hi - lo
        q = np.round((a - lo) / size * (B * B - 1)).astype(int); ids = []
        pal, pid = [], {}
        for _, c in out:
            if c not in pid: pid[c] = len(pal); pal.append(c)
            ids.append(pid[c])
        s = lambda t: t.replace('"', '\\"'); vec = lambda p: 'V(%s)' % ', '.join('%.5f' % x for x in p)
        L.append('\t%s = {size = %s, c = %s,\n\t\tpal = "%s",\n\t\tverts = "%s",\n\t\tcols = "%s",\n\t\ttris = "%s"},' % (name, vec(size), vec((lo + hi) / 2),
            ''.join('%02x%02x%02x' % tuple(round(x ** LIFT * 255) for x in c) for c in pal), s(''.join(enc(int(x)) for x in q.ravel())), s(''.join(enc(i) for i in ids)), s(''.join(enc(i) for t in tris for i in t))))
    L.append('}'); t = '\n'.join(L) + '\n'; assert len(t) < 199000, (path, len(t)); open(path, 'w').write(t); print(path, len(t))
def cut(name, n): # big groups go in pieces: a script can't hold more than 200,000 characters
    out, tris = final[name]; k = math.ceil(len(tris) / n); res = []
    for i in range(k):
        t = tris[i * len(tris) // k:(i + 1) * len(tris) // k]; m = {}; o = []
        for tri in t:
            for v in tri:
                if v not in m: m[v] = len(o); o.append(out[v])
        res.append(("%s%d" % (name, i + 1), o, [tuple(m[v] for v in q) for q in t]))
    return res
G = os.path.join(HERE, '../../src/shared/Guns/'); P = cut("Paint", 5000)
items = P + [(k, *final[k]) for k in ("Metal", "Glow", "Lamp")]
files = [[], [], []]
weight = [0] * len(files)
for it in sorted(items, key=lambda t: -len(t[1])):
    k = weight.index(min(weight)); files[k].append(it); weight[k] += len(it[1]) * 8 + len(it[2]) * 6
for k, f in enumerate(files): write(G + 'BombMesh%s.lua' % "ABC"[k], f, k == 0)

# ===== .blend and previews =====
if "--fast" in sys.argv and "--render" not in sys.argv: sys.exit()
bpy.ops.wm.read_factory_settings(use_empty=True); sc = bpy.context.scene
for name, (out, tris) in final.items():
    me = bpy.data.meshes.new(name); me.from_pydata([p for p, _ in out], [], tris); me.update()
    ca = me.color_attributes.new("Col", 'BYTE_COLOR', 'POINT')
    for i, (_, c) in enumerate(out): ca.data[i].color_srgb = (*c, 1)
    for p in me.polygons: p.use_smooth = True
    ob = bpy.data.objects.new(name, me); sc.collection.objects.link(ob)
    m = bpy.data.materials.new(name); m.use_nodes = True; nt = m.node_tree; b = nt.nodes["Principled BSDF"]; at = nt.nodes.new("ShaderNodeVertexColor"); at.layer_name = "Col"
    nt.links.new(at.outputs[0], b.inputs["Base Color"]); b.inputs["Metallic"].default_value = .85 if name == "Metal" else 0; b.inputs["Roughness"].default_value = .38 if name == "Metal" else .6
    if name in ("Glow", "Lamp"): nt.links.new(at.outputs[0], b.inputs["Emission Color"]); b.inputs["Emission Strength"].default_value = 1.5
    me.materials.append(m)
w = bpy.data.worlds.new("W"); sc.world = w; w.use_nodes = True; w.node_tree.nodes["Background"].inputs[0].default_value = (.16, .16, .19, 1); w.node_tree.nodes["Background"].inputs[1].default_value = 1.0
def light(p, e, size):
    l = bpy.data.lights.new("L", 'AREA'); l.energy = e; l.size = size; o = bpy.data.objects.new("L", l); o.location = p; o.rotation_euler = (V((0, 0, 1)) - V(p)).to_track_quat('-Z', 'Y').to_euler(); sc.collection.objects.link(o)
light((-3, -3, 3.5), 220, 1.5); light((3.5, -2, 2.2), 90, 2); light((1, 4, 3), 140, 2); light((-3, 3, 2), 60, 2)
cam = bpy.data.cameras.new("C"); co = bpy.data.objects.new("C", cam); sc.collection.objects.link(co); sc.camera = co; cam.lens = 50
bpy.ops.wm.save_as_mainfile(filepath=OUT + "bomb.blend")
sc.render.engine = 'CYCLES'; sc.cycles.samples = 24; sc.cycles.use_denoising = False; sc.render.resolution_x, sc.render.resolution_y = 560, 960; sc.view_settings.view_transform = 'Standard'
for i, a in enumerate((-62, -115, -245)): # the reference's three views
    a = math.radians(a); co.location = (4.0 * math.cos(a), 4.0 * math.sin(a), 1.95); co.rotation_euler = (V((0, 0, 1.13)) - co.location).to_track_quat('-Z', 'Y').to_euler()
    sc.render.filepath = "/tmp/bomb/v%d.png" % i; bpy.ops.render.render(write_still=True)
