# The two operators, original designs.
# Attacker: slate jacket, ash-grey trousers, slim plate carrier, high-cut helmet with a headset, shooting glasses over a scarf,
# a small pack with bolt cutters. Orange marks. Defender: brown canvas over khaki, heavy vest with a tall collar, shoulder and
# shin guards, covered helmet, goggles and a half mask, a pry bar across the back. Blue marks.
# Run: python3 tools/models/operators.py [names] [-q]     (-c: only a quick look at the shapes, nothing written)
# Each piece is made round its own joint, bone along -Y, facing -Z, so Guns/Operator can pose it. 5.3 studs tall.
# Arms and legs are right-hand ones; the game mirrors them.
from soft import *
# where each joint is standing up; pieces are baked apart so arms and legs don't shade the body
JOINT = {'Pelvis': (0, 2.72, 0), 'Chest': (0, 6.0, 0), 'Head': (0, 9.30, 0), 'UpperArm': (3, 5, 0), 'Forearm': (4.5, 5, 0), 'Thigh': (3, 2, 0), 'Shin': (4.5, 2, 0), 'Boot': (6, 2, 0)}
UP, FORE, THIGH, SHIN = .92, .82, 1.24, 1.08 # bone lengths, the same numbers as in Guns/Operator
B = lambda y, at, s: np.exp(-((y - at) / s) ** 2)

class At: # shapes given relative to a joint
    def __init__(s, g): flood(None); s.g = g; s.M = Matrix.Translation(Vector(JOINT[g])); group(g)
    def move(s, *os):
        for o in os: o.data.transform(s.M)
        return os[0]
    def one(s, o): return s.move(both(o))
    def box(s, m, size, pos, bev=.02, rot=(0, 0, 0), seg=1, taper=None): return s.one(box(m, size, pos, bev, rot, seg, taper))
    def cyl(s, m, r, l, pos, axis='z', n=14, bev=.006): return s.one(cyl(m, r, l, pos, axis, n, bev))
    def lathe(s, m, prof, pos, rot=(0, 0, 0), n=16, bev=0): return s.one(lathe(m, prof, pos, rot, n, bev))
    def sdf(s, m, f, tris, **k): s.move(*shape(m, surface(f), tris, **k))
    def cloth(s, m, f, tris, fine=5000, more=None, dark=None, **k):
        v, t = crumple(f, fine, **k); v, t = refine(v, t); s.move(*shape(m, (v, t), tris, more=more, dark=dark))
    def patch(s, m, f, top, at, out, up, w, h, nu=6, nv=3, r=.25): # a label or strap end lying on f, `top` above it; at = roughly where, out = which way it faces
        N = A(*out) / np.linalg.norm(out); V = A(*up) - N * (A(*up) @ N); V /= np.linalg.norm(V); U = np.cross(V, N); q, tri = [], []
        for i in range(nu + 1):
            for j in range(nv + 1):
                a, b = i / nu * 2 - 1, j / nv * 2 - 1; k = 1 - r * .5 * max(0, abs(a) + abs(b) - 1.5) # corners taken off
                q.append(A(*at) + U * a * w * k + V * b * h * k)
        q = np.array(q)
        for _ in range(30): q = q - N * np.clip(sample(f, f.d, q) - top, -.03, .03)[:, None] * .8
        n = len(q); q = np.concatenate([q, q - N * .03]); W = nv + 1
        for i in range(nu):
            for j in range(nv): a = i * W + j; tri += [(a, a + W, a + W + 1), (a, a + W + 1, a + 1)]
        rim = [i * W for i in range(nu + 1)] + [nu * W + j for j in range(1, W)] + [i * W + nv for i in range(nu - 1, -1, -1)] + [j for j in range(nv - 1, 0, -1)]
        for a, b in zip(rim, rim[1:] + rim[:1]): tri += [(b, a, a + n), (b, a + n, b + n)]
        o = fromdata(q, tri, m); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
        return s.one(o)
    def tube(s, m, pts, r, n=6): # a cable through points
        P = [Vector(p) for p in pts]; Q = []
        for i in range(len(P) - 1):
            a, b, c, d = P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, len(P) - 1)]
            for t in (0, .33, .66): Q.append(.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3))
        Q.append(P[-1]); v, f = [], []
        for i, q in enumerate(Q):
            d = (Q[min(i + 1, len(Q) - 1)] - Q[max(i - 1, 0)]).normalized(); u = d.orthogonal().normalized() if i == 0 else (u - d * u.dot(d)).normalized(); w = d.cross(u)
            for j in range(n): a = 2 * math.pi * j / n; v.append(q + (u * math.cos(a) + w * math.sin(a)) * r)
        for i in range(len(Q) - 1):
            for j in range(n): a, b = i * n + j, i * n + (j + 1) % n; f.append((a, b, b + n, a + n))
        f += [tuple(range(n))[::-1], tuple(range((len(Q) - 1) * n, len(Q) * n))]; return s.one(fromdata(v, f, m))
def shell(f, lo, th, mask, k=.012): # (never thinner than the grid can show: it goes deeper, out of sight)
    top = lo + th; th = max(th, f.cell * 2.3); lo = top - th; return smax(np.abs(f.d - lo - th / 2) - th / 2, mask, k) # something th thick lying lo above f, where mask < 0
def rect(u, v, w, h, r=.03): # a rounded rectangle's distance on two coordinates
    q = np.maximum(np.stack([np.abs(u) - w + r, np.abs(v) - h + r]), -9); return np.linalg.norm(np.maximum(q, 0), axis=0) + np.minimum(q.max(0), 0) - r
def new(f, d): g = Field.__new__(Field); g.lo, g.p, g.cell, g.d = f.lo, f.p, f.cell, d; return g
def xyz(f): return f.p[..., 0], f.p[..., 1], f.p[..., 2]

def looks(who):
    a = who == 'Attacker'; mud = ('7d7360', -1, .6, .5)
    c = dict(
        jacket=paint('jacket', '4d5761' if a else '61573f', .9, shades=[('424b55', .45), ('5a646e', .25)] if a else [('564c37', .4)], sscale=3.5),
        trousers=paint('trousers', '7b7f80' if a else '8b7a59', .9, shades=[('6b7072', .5), ('8a8d8c', .2)] if a else [('7d6d4e', .4)], sscale=3.2, dust=('8d8370' if a else '6e5f46', .9, 1.9, .45)),
        vest=paint('vest', '2d3238' if a else '3d3529', .88, edge='565e66' if a else '6a5d47', weave=.16, wscale=110),
        pouch=paint('pouch', '3c434b' if a else '5b4d35', .88, edge='69727b' if a else '8d7b58', weave=.16, wscale=110),
        web=paint('web', '484f57' if a else '6a5b40', .85, edge='78818a' if a else '96845f', weave=.2, wscale=170, tone=.2),
        shell=paint('shell', '3a4047' if a else '6d6146', .62, wear=.6, edge='8a939b' if a else 'a3946f', weave=.06, tone=.3),
        cover=paint('cover', '6b6047', .9, shades=[('594f39', .5), ('7d7155', .25)], sscale=4),
        poly=paint('poly', '222428', .55, wear=.45, edge='5a5f66', weave=.05), rubber=paint('rubber', '1a1b1d', .75, wear=.25, edge='3c3e42', weave=.08),
        knit=paint('knit', '2b2e33' if a else '3a3429', .95, wear=0, weave=.12, ribs=(1, 30, .10)),
        skin=paint('skin', 'a9785a', .55, wear=0, weave=.03, shades=[('9c6a4f', .3)], sscale=7, dirt=.5, tone=.12),
        lens=paint('lens', '4a3520' if a else '1f3442', .12, wear=0, weave=0, tone=.1, dirt=.2, sky=.9),
        metal=paint('metal', '7b8087', .35, .9, edge='b9bec4', wear=.6), steel=paint('steel', '4a4e53', .4, .9, edge='a4a9ae', wear=.8),
        boot=paint('boot', '33302d' if a else '4a3a28', .75, wear=.5, edge='6c655b' if a else '847052', dust=('8a7d68', 1.68, 2.1, .6)), sole=paint('sole', '1b1a19', .9, edge='4b4945', dust=('8a7d68', 1.68, 1.95, .5)),
        team=paint('team', 'c4501b' if a else '2a66ae', .8, wear=.25, weave=.1, tone=.2, dirt=.35), pale=paint('pale', 'b9b9b2', .75, wear=.1, tone=.2), brass=paint('brass', '96331f', .55, wear=.2), cap=paint('cap', 'a88a4a', .4, .8, wear=.3))
    return c

def stripes(p, m, f, th, rows, mask, tris, lo=0, w=.021): # rows of webbing lying on f
    y = f.p[..., 1]; d = np.minimum.reduce([np.abs(y - r) for r in rows]) - w; p.sdf(m, new(f, shell(f, lo, th, np.maximum(d, mask), .004)), tris)
def pouch(p, M, size, pos, kind='flap', m='pouch', yaw=0, tilt=0, tris=230, roll=0): # front towards -Z before the turn
    w, h, d = size; f = field((-w * .75, -h * .72, -d * .95), (w * .75, h * .78, d * .75), max(.0075, min(w, h) / 24)); x, y, z = xyz(f); R = Matrix.Translation(pos) @ Euler([math.radians(a) for a in (tilt, yaw, roll)]).to_matrix().to_4x4()
    bulge = .16 * d * (1 - np.clip((x / (w * .5)) ** 2, 0, 1)) * (1 - np.clip((y / (h * .5)) ** 2, 0, 1))
    f.join(f.box((0, 0, 0), X, Y, Z, (w / 2, h / 2, d / 2), .22 * min(w, h, d) + .008) - bulge, 0)
    x2 = np.abs(x) - w * .5; groove(f, np.maximum(np.abs(z + d * .32), -9), .007, .008) # the seam round the front
    f.d += .006 * np.sin(y * 34 + 3 * np.sin(x * 11)) * np.clip(-z / d + .4, 0, 1)
    more = []
    if kind == 'flap':
        lid = h * .16; g = f.box((0, h * .30, -d * .06), X, Y, Z, (w * .53, h * .24, d * .57), .03) - bulge * .8
        f.join(np.maximum(g, -(y - h * (.06 + .05 * np.clip(np.abs(x) / w * 2, 0, 1)))), .004)
        f.join(smax(np.abs(x) - w * .13, np.maximum(np.abs(y - h * .02) - h * .36, f.d - .012), .004), 0)
        more = [(M['web'], lambda P, N: (np.abs(P[:, 0]) < w * .13) & (np.abs(P[:, 1] - h * .02) < h * .36) & (N[:, 2] < -.2))]
    elif kind == 'zip':
        groove(f, np.maximum(np.abs(y - h * .22), np.abs(x) - w * .42), .008, .014)
    elif kind == 'mag': scut(f, f.box((0, h * .5, 0), X, Y, Z, (w * .42, h * .16, d * .36), .02), .01)
    v, t = surface(f); hi, lo = shape(M[m], (v, t), tris, more=more)
    for o in (hi, lo): o.data.transform(p.M @ R)
    def on(o): o.data.transform(R); return p.one(o)
    if kind == 'flap': on(box(M['poly'], (w * .30, h * .13, .022), (0, -h * .16, -d * .60), .006, seg=1))
    if kind == 'zip': on(box(M['web'], (w * .13, .05, .012), (w * .37, h * .20, -d * .56), .003, (0, 0, 20), 1))
    return on
def mag(p, M, pos, tilt=4, s=1): # the top of a rifle magazine
    p.box(M['steel'], (.125 * s, .24, .075), pos, .014, (tilt, 0, 0), 2); x, y, z = pos
    for i in (-1, 0, 1): p.box(M['poly'], (.128 * s, .012, .079), (x, y - .03 + i * .045, z), .003, (tilt, 0, 0))

def limbs(M, who):
    a = who == 'Attacker'
    # ----- upper arm
    p = At('UpperArm'); f = field((-.36, -1.2, -.36), (.38, .4, .36), .022); x, y, z = xyz(f)
    f.join(f.capsule((0, .0, 0), (0, -.30, 0), .205, .195), 0); f.join(f.capsule((0, -.25, 0), (0, -UP, 0), .19, .152), .1); f.join(ell(f, (.03, -.12, 0), (.20, .30, .21)), .06)
    p.cloth(M['jacket'], f, 1050, 5200, long=lambda q: 1.09 + .16 * B(q[:, 1], -UP + .08, .22) + .05 * B(q[:, 1], -.1, .2), wide=1.05, out=lambda q: .062 - .048 * B(q[:, 1], -.60, .055) * (1 if a else 0) - .03 * B(q[:, 1], -.30, .22),
            pin=lambda q: (q[:, 1] > .13) | (q[:, 1] < -UP - .10), seed=3)
    if a: # a zipped pocket with the side's colour, and a strap that marks friends
        g = new(f, shell(f, .034, .035, rect(z, y + .36, .115, .165, .03) + np.clip(-x, 0, 1) * 9)); groove(g, np.maximum(np.abs(z + .02 * (y + .36) - .055), np.abs(y + .36) - .13), .007, .012); p.sdf(M['pouch'], g, 170)
        p.patch(M['team'], f, .078, (.3, -.33, -.025), X, Y, .062, .072, 5, 3); p.patch(M['pale'], f, .084, (.3, -.33, -.025), X, Y, .036, .011, 3, 1)
        p.sdf(M['web'], new(f, shell(f, .02, .028, np.abs(y + .60) - .028, .005)), 150); p.box(M['poly'], (.03, .06, .07), (.205, -.60, 0), .008)
    else: # layered shoulder guard
        for i, (y0, h, lo) in enumerate(((-.075, .15, .072), (-.215, .12, .058), (-.345, .11, .046))):
            r = rect(np.arctan2(z, x + .05) * .24, y - y0, .30 - .025 * i, h, .07); g = new(f, shell(f, lo, .042, r + np.clip(-x - .06, 0, 1) * 9, .02)); groove(g, r + .035, .008, .010); p.sdf(M['vest' if i else 'pouch'], g, 330 - 60 * i)
        p.patch(M['team'], f, .102, (.33, -.375, 0), X, Y, .085, .034, 5, 2); p.patch(M['pale'], f, .108, (.33, -.375, 0), X, Y, .05, .008, 3, 1)
    # ----- forearm (its back is what hangs under)
    p = At('Forearm'); f = field((-.33, -1.0, -.33), (.33, .32, .35), .021); x, y, z = xyz(f)
    f.join(f.capsule((0, 0, 0), (0, -.24, .01), .160, .164), 0); f.join(f.capsule((0, -.22, .01), (0, -FORE + .04, 0), .164, .108), .08)
    p.cloth(M['jacket'], f, 950, 4400, long=lambda q: 1.09 + .14 * B(q[:, 1], .0, .2) + .10 * B(q[:, 1], -FORE + .12, .16), wide=1.05, out=lambda q: .05 - .038 * B(q[:, 1], -FORE + .06, .07) - (0 if a else .034) * (B(q[:, 1], -.20, .05) + B(q[:, 1], .10, .05)), pin=lambda q: (q[:, 1] > .12) | (q[:, 1] < -FORE + .03), seed=5)
    g = new(f, shell(f, .008, .024, np.abs(y + FORE - .075) - .045, .008)); groove(g, y + FORE - .10, .006, .008); p.sdf(M['pouch'], g, 150) # cuff and its tab
    p.box(M['web'], (.10, .048, .022), (.045, -FORE + .075, -.150), .008, (0, 20, 0))
    r = np.sqrt((x / .125) ** 2 + ((y + .0) / .19) ** 2) - 1; g = new(f, shell(f, .035, .045 if a else .06, r * .125 + np.clip(-z, 0, 1) * 9, .025)); groove(g, r * .125 + .035, .008, .012); p.sdf(M['pouch' if a else 'shell'], g, 260) # elbow
    if not a: p.sdf(M['web'], new(f, shell(f, .018, .030, np.minimum(np.abs(y + .20), np.abs(y - .10)) - .02, .005)), 240)
    # ----- thigh
    p = At('Thigh'); f = field((-.42, -1.55, -.42), (.46, .32, .42), .025); x, y, z = xyz(f)
    f.join(f.capsule((0, .02, .01), (0, -.5, 0), .275, .245), 0); f.join(f.capsule((0, -.45, 0), (0, -THIGH, 0), .240, .182), .1); f.join(ell(f, (.01, -.45, -.05), (.23, .42, .22)), .06)
    p.cloth(M['trousers'], f, 1250, 5600, long=lambda q: 1.08 + .17 * B(q[:, 1], -THIGH + .05, .26) + .08 * B(q[:, 1], -.05, .25), wide=1.05, out=.07, pin=lambda q: (q[:, 1] > .14) | (q[:, 1] < -THIGH - .10), seed=7)
    side = np.arctan2(z, x) * .27; out_ = np.clip(-x, 0, 1) * 9 # cargo pocket with a pleat and a flap
    g = new(f, shell(f, .03, .055, rect(side, y + .68, .165, .20, .04) + out_, .025)); groove(g, np.maximum(np.abs(np.abs(side) - .055), np.abs(y + .72) - .15), .009, .014); p.sdf(M['trousers'], g, 260)
    g = new(f, shell(f, .062, .036, rect(side, y + .515, .178, .060, .02) + out_, .012)); groove(g, rect(side, y + .515, .155, .040, .02), .006, .006); p.sdf(M['trousers'], g, 130)
    # ----- shin and knee
    p = At('Shin'); f = field((-.38, -1.12, -.40), (.38, .36, .40), .023); x, y, z = xyz(f)
    f.join(f.capsule((0, .02, 0), (0, -.20, .015), .192, .180), 0); f.join(f.capsule((0, -.22, .045), (0, -.45, .045), .178, .165), .08); f.join(f.capsule((0, -.45, .035), (0, -.90, .025), .165, .125), .1)
    low = -.56 if not a else -.2
    p.cloth(M['trousers'], f, 1150, 5200, long=lambda q: 1.08 + .12 * B(q[:, 1], .02, .18) + .24 * B(q[:, 1], -.76, .15), wide=lambda q: 1.05 + .08 * B(q[:, 1], -.76, .14), out=lambda q: (.052 - .036 * (B(q[:, 1], .115, .05) + B(q[:, 1], -.155, .05) + (0 if a else 1) * B(q[:, 1], -.50, .05)) + .05 * B(q[:, 1], -.76, .12) + .02 * (q[:, 2] > .05)) * np.where(q[:, 2] < -.05, np.clip((low + .02 - q[:, 1]) / .1, .35, 1), 1), pin=lambda q: (q[:, 1] > .17) | (q[:, 1] < -.93), seed=9)
    fr = np.clip(z + .02, 0, 1) * 9; ang = np.arctan2(x, -z) * .22 # knee pad: soft edge, hard cap with a grip pattern
    r = rect(ang, y + .01, .185, .235, .09); g = new(f, shell(f, .02, .05, r + fr, .022)); groove(g, r + .028, .007, .010); p.sdf(M['pouch'], g, 260)
    r = rect(ang, y + .0, .135, .175, .075); g = new(f, shell(f, .06, .055, r + fr, .03)); groove(g, np.maximum(np.abs(np.mod(y + np.abs(ang) * .5 + .5, .085) - .0425), r + .035), .012, .014); p.sdf(M['shell'], g, 330)
    p.sdf(M['web'], new(f, shell(f, .020, .030, np.maximum(np.minimum(np.abs(y - .115), np.abs(y + .155)) - .024, -(z + .06)), .005)), 230)
    if not a: # shin guard below it
        r = rect(ang, y + .46, .15 + .02 * np.clip(y + .5, -1, 1), .195, .06); g = new(f, shell(f, .03, .045, r + fr, .02)); groove(g, r + .03, .008, .010); groove(g, np.maximum(np.abs(ang), r + .05), .02, -.014); p.sdf(M['shell'], g, 300); p.sdf(M['web'], new(f, shell(f, .02, .030, np.maximum(np.abs(y + .50) - .024, -(z + .06)), .005)), 120)
    # ----- boot; the ground is .30 under the ankle
    p = At('Boot'); f = field((-.24, -.33, -.66), (.24, .42, .30), .014); x, y, z = xyz(f)
    f.join(f.capsule((0, .30, .035), (0, .06, .035), .150, .142), 0); f.join(ell(f, (0, -.12, .085), (.138, .165, .145)), .08); f.join(f.capsule((0, -.04, -.02), (0, -.155, -.30), .135, .105), .10); f.join(ell(f, (.008, -.165, -.40), (.140, .105, .165)), .06)
    clip(f, -(y + .225), .01); clip(f, y - .36, .02)
    up = seg(f, (0, .30, -.12), (0, -.03, -.24)); groove(f, np.maximum(np.abs(np.abs(x) - .062), -(z + .06)) + np.clip(y + z * .9 - .22, 0, 1) * 0, .008, .010 * ((y > -.10) & (z < -.02))); groove(f, np.maximum(np.abs(z + .30 + .25 * np.abs(x)), y + .06), .008, .009); groove(f, np.maximum(np.abs(z - .06 - .3 * np.abs(y + .1)), np.abs(y + .1) - .13), .008, .008)
    f.d += .010 * np.sin(y * 42 + np.sin(np.arctan2(z, x) * 3)) * np.clip((y - .0) * 6, 0, 1) * np.clip(z * 6 + .6, 0, 1)
    p.sdf(M['boot'], f, 720)
    foot = np.minimum(f.capsule((.004, -.24, .075), (.004, -.24, .06), .152, .152), f.box((.006, -.24, -.24), X, Y, Z, (.155, .152, .33), .15)); g = new(f, np.maximum(foot, np.abs(y + .258) - .042)); scut(g, np.maximum(np.abs(z + .02) - .07, y + .275), .01); d = np.maximum(np.abs(np.mod(z, .09) - .045) - .014, y + .275); d = np.maximum(d, .10 - np.abs(x)); g.d = np.maximum(g.d, -d); groove(g, y + .235, .006, .007); p.sdf(M['sole'], g, 420)
    for i in range(6): t = i / 5; yy, zz = .26 - .25 * t, -.118 - .10 * t ** 2.2; p.box(M['web'], (.145 - .012 * i, .014, .022), (0, yy, zz - .018), .004, (-12 - 40 * t, 0, (-1) ** i * 7))
    g = field((-.24, .2, -.22), (.24, .45, .26), .014); g.join(g.capsule((0, .3, .035), (0, .4, .035), .155, .155), 0); g = new(g, shell(g, .0, .03, np.abs(g.p[..., 1] - .325) - .038, .012)); p.sdf(M['boot'], g, 170)
    p.box(M['web'], (.05, .10, .02), (0, .35, .205), .006)

def torso(M, who):
    a = who == 'Attacker'
    # ----- hips
    p = At('Pelvis'); f = field((-.66, -.52, -.5), (.66, .52, .5), .026); x, y, z = xyz(f)
    f.join(f.box((0, .14, 0), X, Y, Z, (.385, .26, .255), .22), 0); f.join(f.capsule((-.20, -.05, .01), (.20, -.05, .01), .245, .245), .15); f.join(ell(f, (0, -.02, .10), (.35, .22, .22)), .08)
    p.cloth(M['trousers'], f, 850, 4200, long=1.10, wide=1.05, out=.05, pin=lambda q: q[:, 1] > .2, seed=11)
    g = field((-.66, .05, -.5), (.66, .45, .5), .018); x, y, z = xyz(g); g.join(g.box((0, .24, 0), X, Y, Z, (.41, .3, .28), .22), 0); base = g
    b = new(g, shell(g, .012, .034, np.abs(y - .235) - .062, .010)); groove(b, np.abs(y - .235) - .045, .006, .006); p.sdf(M['web'], b, 330) # belt
    p.box(M['poly'], (.19, .115, .04), (0, .235, -.338), .018, seg=2); p.box(M['metal'], (.10, .07, .02), (0, .235, -.362), .010); p.box(M['poly'], (.04, .11, .03), (-.13, .235, -.345), .008)
    # holster on the right hip, with a pistol in it
    f = field((.36, -.42, -.24), (.70, .40, .24), .011); x, y, z = xyz(f); f.join(f.box((.505, -.08, -.02), X, (.03, 1, -.05), (0, .05, 1), (.052, .215, .095), .035), 0); f.join(f.box((.505, .02, -.045), X, Y, Z, (.060, .10, .115), .035), .02); groove(f, x - .505, .006, .008); groove(f, np.maximum(np.abs(y + .02), .47 - x), .007, .008); p.sdf(M['poly'], f, 300)
    p.box(M['poly'], (.03, .24, .13), (.448, .10, -.02), .012); p.box(M['rubber'], (.058, .20, .105), (.510, .175, .055), .022, (-18, 0, 0), 2); p.box(M['steel'], (.052, .075, .22), (.508, .145, -.045), .012, (-8, 0, 0))
    for i in range(3): p.box(M['poly'], (.062, .012, .10), (.510, .125 + i * .045, .045 + i * .014), .003, (-18, 0, 0))
    p.box(M['web'], (.05, .035, .25), (.555, .06, -.03), .008)
    if a:
        pouch(p, M, (.20, .29, .13), (-.36, .13, -.27), yaw=35); on = pouch(p, M, (.27, .24, .15), (-.10, .16, .38), 'zip', yaw=180); on(box(M['team'], (.05, .10, .014), (.0, -.02, -.090), .004)) # first aid, orange pull
        p.box(M['poly'], (.11, .24, .10), (.33, .14, .31), .025, (0, -35, 0), 2); p.cyl(M['poly'], .032, .20, (.20, .13, .37), 'y', 10, .01) # torch
        pouch(p, M, (.17, .22, .11), (-.505, .13, .02), yaw=92)
    else:
        for s in (-1, 1): pouch(p, M, (.21, .28, .14), (s * .30, .11, -.31), yaw=-s * 28, tris=230) if s < 0 else pouch(p, M, (.17, .22, .11), (.27, .15, -.31), yaw=-24)
        f = field((-.3, -.5, -.5), (.3, .3, -.2), .014); x, y, z = xyz(f); f.join(f.box((0, -.09, -.335 + .0), X, (0, 1, .10), (0, -.10, 1), (.165 , .25, .03), .028) + .10 * np.clip(-.1 - y, 0, 1) * np.abs(x) * 2, 0); r = rect(x, y + .09, .14, .225, .03); groove(f, np.maximum(r, z + .33), .008, .010); groove(f, np.maximum(np.minimum(np.abs(y + .02), np.abs(y + .15)), np.maximum(z + .33, np.abs(x) - .14)), .008, .008); p.sdf(M['vest'], f, 180) # groin flap
        f = field((-.72, -.35, -.2), (-.3, .28, .42), .018); x, y, z = xyz(f); f.join(ell(f, (-.50, .0, .12), (.12, .24, .19)), 0); clip(f, y - .13, .03); f.d += .012 * np.sin(y * 28 + 3 * np.sin(z * 14)); p.sdf(M['pouch'], f, 220) # dump bag
        pouch(p, M, (.30, .24, .14), (.08, .16, .385), 'zip', yaw=180)
    # ----- chest: the jacket
    p = At('Chest'); f = field((-.92, -.36, -.5), (.92, 1.5, .5), .03); x, y, z = xyz(f)
    f.join(f.box((0, .60, 0), X, Y, Z, (.44, .62, .255), .24), 0); f.join(ell(f, (0, .78, -.01), (.50, .48, .29)), .08); f.join(f.capsule((-.50, 1.07, .02), (.50, 1.07, .02), .215, .215), .18); f.join(f.capsule((-.2, 1.2, .04), (.2, 1.2, .04), .13, .13), .15); f.join(f.capsule((0, 1.1, .03), (0, 1.36, .01), .185, .165), .10); body = f
    p.cloth(M['jacket'], f, 1300, 7000, long=lambda q: 1.09 + .08 * B(q[:, 1], .0, .2), wide=1.06, out=.05, pin=lambda q: (q[:, 1] > 1.30) | (q[:, 1] < -.2), seed=13)
    col = field((-.36, .98, -.36), (.36, 1.52, .38), .016); x, y, z = xyz(col)
    if a: # scarf round the neck
        col.join(col.capsule((0, 1.17, .02), (0, 1.40, -.0), .250, .205), 0); clip(col, y - 1.47, .03); clip(col, 1.10 - y, .02); an = np.arctan2(x, -z); col.d -= .016 * np.sin(y * 40 + 1.1 * np.sin(an * 1.0 + .6) + .9 * np.sin(an * 3) - 3 * np.abs(an / 3)) * np.clip((y - 1.12) * 10, 0, 1); p.sdf(M['knit'], col, 480)
    else: # tall padded collar, open in front
        col.join(col.capsule((0, 1.05, .04), (0, 1.52, .03), .255, .262), 0); an = np.arctan2(x, -z); top = 1.44 - .16 * np.clip(1 - np.abs(an) / .9, 0, 1) - .02 * np.cos(an * 2)
        g = new(col, shell(col, .0, .065, np.maximum(np.maximum(y - top, 1.06 - y), (.16 - np.abs(an)) * .25), .03)); groove(g, y - top + .05, .008, .012); groove(g, np.maximum(np.abs(np.mod(an + .3, .6) - .3) * .28, y - top + .05), .008, .010); p.sdf(M['vest'], g, 620)
        g = new(col, shell(col, -.05, .03, np.maximum(y - 1.36, 1.1 - y), .01)); p.sdf(M['knit'], g, 160)
    # ----- the vest. Plates are bowed round the body
    f = field((-.66, -.12, -.56), (.66, 1.42, .56), .021); x, y, z = xyz(f); P0 = f.p; q = f.p.copy(); q[..., 2] = z - np.sign(z) * -.30 * x ** 2; f.p = q; bend = q[..., 2] # (bowed coordinates)
    if a:
        out = rect(x, y - .62, .355, .465, .06) ; out = smax(out, (np.abs(x) - .355) + np.clip((y - .80), 0, 1) * .55, .03) # shooter's cut at the armpits
        plate = lambda s, th=.052: smax(np.abs(bend - s * .345) - th, out, .04)
        f.join(plate(-1), 0); f.join(plate(1), 0); f.p = P0
        strap = np.maximum(np.abs(np.abs(x) - .235) - .082, np.maximum(np.abs(f.box((0, .86, .01), X, Y, Z, (.6, .385, .315), .20)) - .034, 1.0 - y)); f.join(strap, .02)
        g = f.box((0, .36, 0), X, Y, Z, (.462, .9, .325), .20); cb = smax(np.abs(g) - .028, np.abs(y - .37) - .17, .015); f.join(cb, .01)
        groove(f, np.maximum(np.maximum(np.abs(out + .035), np.abs(z) * -1 + .30), -9), .008, .010)
        p.sdf(M['vest'], f, 1500)
        h = field((-.42, .1, -.52), (.42, 1.1, -.30), .0105); hx, hy, hz = xyz(h); h.d = np.abs(hz + .30 * hx ** 2 * -1 + .345) - .052 ; h.d = -(hz + .345 - .0) * 1.0 - .052; h.d = (-(hz - .0) - .345 - .052) + .30 * hx ** 2 # height above the front plate
        stripes(p, M['web'], h, .014, [.73, .82, .91], np.abs(hx) - .30, 260); stripes(p, M['web'], h, .014, [.26, .34], np.abs(hx) - .34, 160)
        for i in range(3): # rifle magazines in open pouches
            xx = (i - 1) * .222; zz = -.468 + .30 * xx ** 2; pouch(p, M, (.200, .30, .115), (xx, .38, zz), 'mag', yaw=(i - 1) * -8, tris=200); mag(p, M, (xx, .57, zz + .004)); p.box(M['web'], (.05, .19, .012), (xx, .50, zz - .066), .004); p.box(M['team'], (.055, .035, .016), (xx, .585, zz - .066), .005)
        on = pouch(p, M, (.32, .155, .06), (-.09, .83, -.435), 'zip', tris=150); on(box(M['team'], (.17, .062, .010), (-.02, -.012, -.040), .003)); on(box(M['pale'], (.10, .013, .005), (-.02, -.012, -.046), 0, seg=1))
        p.box(M['pouch'], (.13, .20, .10), (.255, .80, -.425), .022, (0, -9, 0), 2); p.box(M['poly'], (.10, .17, .075), (.255, .90, -.425), .016, (0, -9, 0), 2); p.cyl(M['rubber'], .020, .05, (.225, 1.0, -.42), 'y', 10); p.tube(M['rubber'], [(.29, .97, -.425), (.30, 1.10, -.425), (.31, 1.26, -.41)], .011) # radio
        p.tube(M['rubber'], [(.24, .98, -.42), (.20, 1.06, -.42), (.26, 1.14, -.37), (.24, 1.25, -.24), (.20, 1.32, -.10)], .012) # its cable, up to the headset
        for s in (-1, 1):
            p.box(M['poly'], (.115, .06, .028), (s * .235, 1.015, -.375), .010, (20, 0, 0)); p.box(M['web'], (.10, .10, .014), (s * .235, 1.12, -.335), .004, (38, 0, 0))
            pouch(p, M, (.17, .24, .09), (s * .525, .36, .02), yaw=-s * 90, tris=170) if s < 0 else p.box(M['web'], (.03, .30, .16), (s * .495, .37, .0), .008)
        # pack, with bolt cutters strapped on
        f = field((-.36, .12, .30), (.36, 1.16, .72), .017); x, y, z = xyz(f); f.join(f.box((0, .62, .47), X, Y, Z, (.27, .43, .115), .09) - .02 * np.cos(x * 5), 0); f.join(f.box((0, .42, .575), X, Y, Z, (.205, .20, .065), .05), .015); groove(f, np.maximum(np.abs(y - .74 - .05 * np.cos(x * 7)), .5 - z), .008, .012); groove(f, z - .47, .008, .010); groove(f, np.maximum(np.abs(y - .53), .55 - z), .007, .010); f.d += .007 * np.sin(y * 24 + 4 * np.sin(x * 7)); p.sdf(M['pouch'], f, 620)
        for s in (-1, 1): p.tube(M['web'], [(s * .16, 1.03, .50), (s * .165, .82, .600), (s * .165, .64, .605)], .014, 4); p.box(M['poly'], (.05, .06, .03), (s * .165, .67, .615), .008)
        p.box(M['team'], (.10, .05, .010), (0, .90, .588), .003); p.box(M['pale'], (.06, .010, .005), (0, .90, .594), 0)
        for s in (-1, 1): p.tube(M['steel'], [(-.015 + s * .015, .40, .665), (-.02 + s * .035, .62, .655), (-.02 + s * .06, .86, .635)], .017); p.tube(M['team'], [(-.02 + s * .06, .84, .637), (-.02 + s * .063, .98, .625), (-.02 + s * .06, 1.12, .61)], .024, 8)
        p.box(M['steel'], (.10, .10, .035), (-.015, .36, .665), .012, (-3, 0, 0)); p.box(M['steel'], (.035, .10, .03), (-.045, .27, .668), .010, (0, 0, -8)); p.box(M['steel'], (.035, .10, .03), (.015, .27, .668), .010, (0, 0, 8)); p.box(M['web'], (.26, .035, .014), (-.02, .46, .682), .004); p.box(M['web'], (.30, .035, .014), (-.02, .80, .658), .004)
    else:
        out = rect(x, y - .60, .42, .51, .08); out = smax(out, (np.abs(x) - .42) + np.clip((y - .84), 0, 1) * .45, .03)
        plate = lambda s: smax(np.abs(bend - s * .345) - .062, out, .05); f.join(plate(-1), 0); f.join(plate(1), 0); f.p = P0
        strap = np.maximum(np.abs(np.abs(x) - .27) - .105, np.maximum(np.abs(f.box((0, .86, .01), X, Y, Z, (.6, .395, .325), .20)) - .042, 1.0 - y)); f.join(strap, .03)
        g = f.box((0, .36, 0), X, Y, Z, (.515, .9, .345), .20); f.join(smax(np.abs(g) - .038, np.abs(y - .40) - .30, .02), .012)
        groove(f, np.maximum(np.abs(out + .04), .30 - np.abs(z)), .009, .012); groove(f, np.maximum(np.abs(y - .80), z + .30), .009, .010); groove(f, np.maximum(np.minimum(np.abs(y - .25), np.minimum(np.abs(y - .40), np.abs(y - .55))), .47 - np.abs(x)), .009, .012)
        p.sdf(M['vest'], f, 1650)
        for s in (-1, 1): pouch(p, M, (.27, .30, .125), (s * .165, .30, -.468), yaw=-s * 6, tris=260); p.box(M['web'], (.11, .10, .016), (s * .27, 1.10, -.355), .004, (36, 0, 0)); p.box(M['poly'], (.13, .055, .03), (s * .27, 1.0, -.395), .010, (18, 0, 0))
        p.box(M['pouch'], (.34, .13, .035), (-.12, .60, -.440), .012, (0, 3, 0), 2)
        for i in range(5): xx = -.245 + i * .064; p.cyl(M['brass'], .024, .12, (xx, .605, -.475 + .3 * xx * xx), 'y', 8, .004); p.cyl(M['cap'], .026, .035, (xx, .555, -.475 + .3 * xx * xx), 'y', 8, .003) # shells
        p.box(M['web'], (.35, .035, .05), (-.12, .605, -.470), .006, (0, 3, 0))
        p.box(M['team'], (.19, .07, .012), (-.15, .78, -.418), .003, (0, 3, 0)); p.box(M['pale'], (.115, .015, .006), (-.15, .78, -.426), 0, (0, 3, 0))
        p.box(M['poly'], (.12, .21, .085), (.24, .78, -.435), .020, (0, -8, 0), 2); p.cyl(M['rubber'], .022, .05, (.205, .90, -.43), 'y', 10); p.tube(M['rubber'], [(.28, .88, -.43), (.30, 1.0, -.43), (.31, 1.16, -.41)], .012); p.box(M['rubber'], (.08, .07, .012), (.235, .75, -.480), .004, (0, -8, 0))
        h = field((-.45, .0, .30), (.45, 1.1, .56), .0115); hx, hy, hz = xyz(h); h.d = (hz - .345 - .062) + .30 * hx ** 2; stripes(p, M['web'], h, .014, [.20, .29, .38, .47], np.abs(hx) - .36, 300)
        pouch(p, M, (.34, .30, .13), (0, .33, .475), 'flap', yaw=180, tris=260)
        # pry bar across the back
        A0, A1 = Vector((-.33, .42, .425)), Vector((.30, 1.13, .418)); D = (A1 - A0).normalized(); S = Vector((D.y, -D.x, 0))
        p.tube(M['steel'], [A0, A0.lerp(A1, .5), A1], .026, 8); p.tube(M['team'], [A0.lerp(A1, .56), A0.lerp(A1, .74)], .030, 8); p.tube(M['steel'], [A1, A1 + D * .05 - S * .01, A1 + D * .07 - S * .07, A1 + D * .03 - S * .13], .024, 8); p.box(M['steel'], (.10, .09, .022), A0 - D * .03, .006, (0, 0, math.degrees(math.atan2(D.y, D.x)) - 90))
        for t in (.22, .86): c = A0.lerp(A1, t); p.box(M['web'], (.13, .045, .075), c, .012, (0, 0, math.degrees(math.atan2(D.y, D.x)) - 90))

def head(M, who):
    a = who == 'Attacker'; p = At('Head'); y0 = .46 # middle of the head above the neck joint
    f = field((-.32, -.12, -.46), (.32, .92, .36), .0125); x, y, z = xyz(f); yy = y - y0
    f.join(ell(f, (0, y0 + .10, .035), (.222, .265, .275)), 0); f.join(ell(f, (0, y0 - .06, -.10), (.178, .255, .185)), .09) # skull, face
    f.join(f.capsule((-.05, y0 - .235, -.215), (.05, y0 - .235, -.215), .058, .058), .07); f.join(f.capsule((0, -.05, .06), (0, .26, .05), .165, .150), .08) # chin, neck
    for s in (-1, 1): f.join(ell(f, (s * .115, y0 - .045, -.195), (.065, .05, .06)), .05); f.join(f.capsule((s * .15, y0 - .20, -.06), (s * .06, y0 - .25, -.20), .035, .03), .06); scut(f, ell(f, (s * .083, y0 + .035, -.292), (.060, .036, .035)), .035)
    f.join(f.capsule((-.10, y0 + .088, -.235), (.10, y0 + .088, -.235), .030, .030), .045) # brow
    f.join(f.capsule((0, y0 + .05, -.268), (0, y0 - .055, -.318), .020, .032), .035); f.join(ell(f, (0, y0 - .078, -.300), (.052, .028, .035)), .025) # nose
    face = f
    if a:
        skin = lambda P, N: (P[:, 1] - JOINT['Head'][1] * 0 > y0 - .118 + .16 * np.abs(P[:, 0])) & (P[:, 2] < -.02) & (np.abs(P[:, 0]) < .23)
        for s in (-1, 1): f.join(f.box((s * .085, y0 + .088, -.270), X, Y, Z, (.045, .009, .012), .008), .012)
        rows = np.clip((y0 - .108 + .16 * np.abs(x) - y) * 30, 0, 1); f.d -= .016 * rows; f.d += .009 * np.sin(y * 46 + 3 * np.sin(x * 9 + 1)) * rows # scarf over nose and mouth
        p.sdf(M['knit'], f, 900, more=[(M['skin'], skin)], dark=lambda P: .55 * B(P[:, 1], y0 + .094, .013) * (np.abs(np.abs(P[:, 0]) - .085) < .055) * (P[:, 2] < -.2) + .25 * B(P[:, 1], y0 + .035, .03) * (np.abs(np.abs(P[:, 0]) - .083) < .05) * (P[:, 2] < -.2))
        # shooting glasses: one lens wrapped round, a frame over it
        g = field((-.28, .28, -.46), (.28, .74, .06), .0085); gx, gy, gz = xyz(g); g.join(g.box((0, y0 + .03, -.09), X, Y, Z, (.232, .3, .232), .19), 0); L = rect(gx, gy - y0 - .036 + .018 * np.clip(1 - np.abs(gx) / .05, 0, 1), .30, .062, .045); L = np.maximum(L, gz + .10); L = smax(L, -np.sqrt((gx / .055) ** 2 + ((gy - y0 + .035) / .05) ** 2) * .05 + .05, .02)
        p.sdf(M['lens'], new(g, shell(g, .0, .012, L, .004)), 260)
        p.sdf(M['poly'], new(g, shell(g, -.006, .026, np.maximum(np.abs(gy - y0 - .098) - .011, gz + .02), .005)), 170)
        for s in (-1, 1): p.box(M['poly'], (.012, .022, .22), (s * .232, y0 + .085, .01), .004)
        # helmet, cut high over the ears
        g = field((-.42, .38, -.50), (.42, 1.02, .50), .014); x, y, z = xyz(g); g.join(ell(g, (0, y0 + .115, .03), (.305, .325, .355)), 0); lim = y0 + .135 + .035 * np.clip(1 - np.abs(z + .05) / .25, 0, 1) - .24 * np.clip((z - .08) / .22, 0, 1) - .015 * np.clip(-z - .2, 0, 1); dome = g.d.copy()
        h = new(g, smax(np.maximum(dome, -(dome + .045)), lim - y, .02)); h.join(smax(np.abs(dome - .004) - .016, np.abs(y - lim - .012) - .014, .008), .004) # rim
        groove(h, np.maximum(np.abs(np.abs(x) - .115 - .04 * (z)), y0 + .20 - y), .008, .008); groove(h, np.maximum(np.abs(z - .13), np.minimum(np.abs(x) - .115, y0 + .24 - y) * 0 + .115 - np.abs(x)), .007, .007); p.sdf(M['shell'], h, 900)
        for zc, l in ((-.06, .085), (.15, .075)): p.patch(M['web'], g, .010, (0, y0 + .46, zc), Y, Z, .075, l, 4, 4)
        p.sdf(M['pouch'], new(g, shell(g, .0, .05, np.maximum(rect(x, y - y0 - .16, .10, .085, .025), .1 - z), .015)), 110); p.patch(M['team'], g, .060, (0, y0 + .165, .42), Z, Y, .062, .030, 4, 2)
        p.box(M['poly'], (.105, .115, .03), (0, y0 + .275, -.318), .014, (-26, 0, 0), 2); p.box(M['poly'], (.05, .06, .035), (0, y0 + .275, -.335), .010, (-26, 0, 0)) # mount
        for s in (-1, 1):
            p.sdf(M['poly'], new(g, shell(g, .0, .030, np.maximum(rect(z - .02, y - y0 - .205 + .12 * z, .165, .026, .012), .05 - s * x), .006)), 110); p.sdf(M['poly'], new(g, shell(g, .028, .014, np.maximum(rect(z - .02, y - y0 - .205 + .12 * z, .15, .010, .004), .05 - s * x), .003)), 50) # rails
            q = field((min(s * .18, s * .40), y0 - .20, -.16), (max(s * .18, s * .40), y0 + .20, .24), .0115); qx, qy, qz = xyz(q); e = rect(qz - .045, qy - y0 + .01, .092, .118, .085); q.join(smax(e, np.abs(qx - s * .275) - .045, .035), 0); groove(q, np.maximum(np.abs(e + .03), s * -(qx - s * .30)), .007, .010); q.join(smax(e - .008, np.abs(qx - s * .238) - .022, .02), .004); p.sdf(M['shell'], q, 300) # ear defenders
            p.box(M['rubber'], (.012, .085, .055), (s * .322, y0 - .005, .045), .008); p.tube(M['poly'], [(s * .30, y0 + .08, .045), (s * .325, y0 + .14, .045), (s * .315, y0 + .20, .035)], .012)
            p.tube(M['web'], [(s * .262, y0 + .13, -.10), (s * .222, y0 - .06, -.115), (s * .13, y0 - .25, -.17), (0, y0 - .305, -.185)], .013, 5); p.tube(M['web'], [(s * .262, y0 + .06, .16), (s * .235, y0 - .06, .03), (s * .215, y0 - .10, -.09)], .013, 5)
        p.box(M['poly'], (.045, .055, .12), (.335, y0 + .235, -.10), .012, (0, 0, -12), 2); p.cyl(M['lens'], .020, .02, (.337, y0 + .235, -.165), 'z', 10, .003) # lamp on the right rail
        p.tube(M['rubber'], [(-.31, y0 - .08, .0), (-.29, y0 - .15, -.13), (-.20, y0 - .19, -.25), (-.10, y0 - .19, -.315)], .009); p.box(M['rubber'], (.055, .035, .035), (-.085, y0 - .19, -.325), .012, (0, 15, 0), 2) # microphone
        p.tube(M['rubber'], [(-.12, y0 + .20, .385), (-.24, y0 + .02, .30), (-.275, y0 - .08, .12)], .009)
    else:
        f.d += .005 * np.sin(y * 50 + 3 * np.sin(x * 9)); p.sdf(M['knit'], f, 420)
        g = field((-.32, .24, -.50), (.32, .76, .10), .0095); x, y, z = xyz(g) # goggles
        g.join(g.box((0, y0 + .045, -.12), X, Y, Z, (.225, .3, .215), .15), 0); r = smax(rect(x, y - y0 - .045, .19, .088, .065), .055 - np.sqrt(x ** 2 + (y - y0 + .055) ** 2), .03) + np.clip(z + .1, 0, 1) * 9
        h = new(g, smax(np.abs(g.d - .02) - .050, np.abs(r + .012) - .026, .014)); groove(h, np.maximum(np.abs(g.d - .03), -r), .008, .008); p.sdf(M['rubber'], h, 520); p.sdf(M['lens'], new(g, shell(g, .022, .016, r + .01, .006)), 170)
        b = field((-.34, .36, -.40), (.34, .64, .42), .014); bx, by, bz = xyz(b); b.join(ell(b, (0, y0 + .10, .035), (.232, .285, .285)), 0); p.sdf(M['web'], new(b, shell(b, .0, .022, np.maximum(np.abs(by - y0 - .05 + .05 * bz) - .032, -bz - .20), .005)), 150)
        # half mask with two flat filters
        h = field((-.36, .10, -.54), (.36, .60, -.02), .0105); x, y, z = xyz(h); h.join(ell(h, (0, y0 - .165, -.225), (.142, .150, .150)), 0); h.join(f_ := h.capsule((0, y0 - .06, -.32), (0, y0 - .15, -.355), .042, .062), .05); h.join(h.capsule((-.09, y0 - .17, -.30), (.09, y0 - .17, -.30), .062, .062), .05); clip(h, z + .13, .02); groove(h, np.maximum(np.abs(z + .20 + .15 * (y - y0)), -9), .009, .012); groove(h, np.maximum(np.abs(np.abs(x) - .06), y - y0 + .10), .007, .007); p.sdf(M['rubber'], h, 560)
        p.lathe(M['poly'], [(0, .060), (.03, .060), (.036, .046), (.05, .046), (.052, .03)], (0, y0 - .175, -.375), (-12, 0, 0), 14, .003)
        for i in range(3): p.box(M['rubber'], (.062, .007, .012), (0, y0 - .155 - i * .020, -.428 + i * .004), .002, (-12, 0, 0))
        for s in (-1, 1):
            p.lathe(M['poly'], [(-.03, .05), (.03, .05)], (s * .135, y0 - .185, -.290), (-8, -s * 48, 0), 12); p.lathe(M['shell'], [(0, .082), (.008, .092), (.05, .092), (.058, .080), (.054, .066)], (s * .160, y0 - .187, -.312), (-8, -s * 48, 0), 20, .003); p.lathe(M['team'], [(.022, .0945), (.036, .0945)], (s * .160, y0 - .187, -.312), (-8, -s * 48, 0), 20); p.lathe(M['poly'], [(.052, .062), (.057, .055)], (s * .160, y0 - .187, -.312), (-8, -s * 48, 0), 14)
            p.tube(M['web'], [(s * .12, y0 - .13, -.30), (s * .205, y0 - .13, -.12), (s * .235, y0 - .10, .05), (s * .20, y0 - .08, .20)], .014, 5)
        # helmet down over the ears, in a cloth cover held by a band
        g = field((-.44, .20, -.52), (.44, 1.04, .52), .015); x, y, z = xyz(g); g.join(ell(g, (0, y0 + .115, .03), (.318, .335, .368)), 0); g.join(ell(g, (0, y0 - .02, .07), (.300, .30, .31)), .05); lim = y0 + .165 - .285 * np.clip((z + .14) / .16, 0, 1) - .05 * np.clip((z - .1) / .2, 0, 1); dome = g.d.copy()
        h = new(g, smax(np.maximum(dome, -(dome + .05)), lim - y, .02)); h.join(np.maximum(smax(np.abs(dome - .012) - .020, np.abs(y - lim - .012) - .018, .01), -9), .006); h.d += .006 * np.sin(18 * x + 9 * y + 3 * np.sin(z * 13)) * np.clip((y - lim) * 8, 0, 1) + .005 * np.sin(31 * z - 14 * y + 2 * np.sin(x * 17)) * np.clip((y - lim) * 8, 0, 1)
        groove(h, np.maximum(np.abs(x), y0 + .15 - y), .008, .010); p.sdf(M['cover'], h, 1200, more=[(M['poly'], lambda P, N: P[:, 1] < y0 + .165 - .285 * np.clip((P[:, 2] + .14) / .16, 0, 1) - .05 * np.clip((P[:, 2] - .1) / .2, 0, 1) + .012)])
        bd = np.abs(y - y0 - .235 + .10 * z) - .019; p.sdf(M['web'], new(g, shell(g, .004, .016, bd, .004)), 230)
        p.patch(M['team'], g, .030, (0, y0 + .20, .42), Z, Y, .055, .022, 4, 2)
        for s in (-1, 1): p.patch(M['team'], g, .030, (s * .36, y0 + .233, .02), (s, 0, 0), Y, .045, .022, 4, 2); p.tube(M['web'], [(s * .285, y0 - .10, .03), (s * .20, y0 - .24, -.06), (s * .08, y0 - .315, -.15), (0, y0 - .325, -.16)], .014, 5)
        g = field((-.34, -.02, .02), (.34, .42, .42), .016); x, y, z = xyz(g); g.join(g.capsule((0, .0, .06), (0, .36, .08), .27, .285), 0); an = np.abs(np.arctan2(x, z)); k = new(g, shell(g, -.012, .035, np.maximum(np.maximum(y - .38, .10 + .06 * (an / 1.5) ** 2 - y), (an - 1.45) * .27), .015)); groove(k, np.maximum(np.abs(np.mod(y + .02, .085) - .0425), (an - 1.35) * .27), .010, .010); p.sdf(M['pouch'], k, 330) # neck guard

OPS = ('Attacker', 'Defender')
WEIGHT = dict(Head=1.45, Chest=1.0, Pelvis=.85, UpperArm=1.05, Forearm=1.0, Thigh=.9, Shin=.95, Boot=.9) # share of the picture
def build(who): fresh(); M = looks(who); limbs(M, who); torso(M, who); head(M, who); flood(None); return M
if __name__ == '__main__':
    for who in ([a for a in sys.argv[1:] if a in OPS] or OPS):
        build(who); o, groups, im = finish(who, 1024, 16, WEIGHT)
        parts = corners(o, groups)
        for g in parts: P = parts[g]; parts[g] = (P[0] - np.array(JOINT[g]), *P[1:])
        module(who, parts); picture(who + '_Colour', im['COLOUR'], 86); print('picture filled', round(used(im['COLOUR']), 2))
