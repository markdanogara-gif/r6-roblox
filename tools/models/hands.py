# First-person gloves in five poses, and the two sleeves (attacker, defender). Every pose is a RIGHT hand; the game mirrors it.
# Woven back with a moulded knuckle guard and finger pads, leather palm and fingertips, seams along the fingers, a wrist strap,
# and a cuff that runs on into the sleeve. Run: python3 tools/models/hands.py [Hands] [Attack] [Defense]
# Where fingers go is fitted to the guns' grips: Grip and Hold wrap an upright grip whose middle is at (0,-.1,.08); Support lies
# under a handguard (underside y = 0, sides at x = -.155 and .115); Open is palm down with the wrist at 0; Press the same, bent back.
from soft import *
OFF = {'Grip': 0, 'Hold': 2, 'Support': 4, 'Open': 6, 'Press': 8}
CELL = .0078
def T(p, press):
    if not press: return tuple(p)
    x, y, z = p; z += .06; return (x, -.985 * z - .1 * y, y - .1 * z - .1)
def pose(name): # -> field, fingers [(points, radius, radius at the tip)], thumb, which way the back of the hand faces at each point, wrist, forearm's way
    if name in ('Grip', 'Hold'):
        f = field((-.30, -.36, -.34), (.34, .22, .66), CELL); n = A(-.82, 0, -.57); side = A(.57, 0, -.82)
        f.join(f.box((.118, -.108, .165), side, (0, 1, 0), n, (.112, .142, .052), .05), 0)
        f.join(f.capsule((.06, .0, .24), (.02, -.02, .232), .055, .050), .05); f.join(f.capsule((.075, -.19, .25), (.10, -.05, .29), .062, .056), .05)
        if name == 'Grip': F = [([(.158, .032, .06), (.152, .053, -.07), (.10, .055, -.18), (.02, .04, -.215)], .041, .031)]
        else: F = [([(.168, .01, .05), (.132, .005, -.08), (-.02, 0, -.115), (-.125, 0, -.03), (-.115, 0, .05)], .042, .032)]
        for i, y in enumerate((-.065, -.142, -.215)):
            r = .041 - .003 * i; k = .008 * i; F.append(([(.170 - k, y, .05), (.137 - k, y - .004, -.085 + k), (-.02, y - .008, -.115 + k), (-.125, y - .008, -.035 + k), (-.115, y - .008, .05)], r, r * .8))
        thumb = ([(.05, -.005, .25), (-.075, .035, .20), (-.135, .055, .07), (-.13, .06, -.05)], .052, .034)
        def back(p): # away from the grip in front, straight out behind
            o = np.stack([p[..., 0] - .0, 0 * p[..., 0], p[..., 2] * .8], -1); w = np.clip((p[..., 2:3] - .04) / .08, 0, 1); q = o * (1 - w) + A(.82, 0, .57) * .2 * w; return q
        return f, F, thumb, back, A(.115, -.16, .36), A(.12, -.25, 1), (.115, -.16, .40)
    if name == 'Fist': # closed tight round the knife's handle, which leans back towards the wrist (knife.py)
        f = field((-.30, -.40, -.34), (.34, .24, .66), CELL); n = A(-.82, 0, -.57); side = A(.57, 0, -.82); LEAN = math.tan(math.radians(26)); F = []
        f.join(f.box((.118, -.110, .17), side, (0, 1, 0), n, (.115, .142, .053), .05), 0); f.join(f.capsule((.07, -.01, .25), (.03, -.02, .24), .062, .056), .05); f.join(f.capsule((.075, -.19, .25), (.10, -.05, .29), .062, .057), .05)
        for i, y in enumerate((.018, -.062, -.140, -.212)):
            z = .08 + (y + .1) * LEAN; r = .042 - .003 * i; k = .008 * max(i - 1, 0); F.append(([(.163 - k, y, z), (.120 - k, y, z - .108), (-.012, y - .004, z - .122), (-.088, y - .006, z - .045), (-.080, y - .006, z + .05)], r, r * .82))
        thumb = ([(.05, -.01, .26), (-.07, .02, .235), (-.128, .012, .13), (-.128, -.028, .02)], .054, .037)
        def back(p): o = np.stack([p[..., 0], 0 * p[..., 0], p[..., 2] * .8 - .04], -1); w = np.clip((p[..., 2:3] - .06) / .08, 0, 1); return o * (1 - w) + A(.82, 0, .57) * .2 * w
        return f, F, thumb, back, A(.115, -.16, .36), A(.12, -.25, 1), (.115, -.16, .40)
    if name == 'Support':
        f = field((-.30, -.40, -.24), (.40, .28, .56), CELL)
        f.join(f.box((.02, -.055, .02), X, Y, Z, (.135, .049, .145), .048), 0); f.join(f.capsule((.11, -.075, .13), (-.02, -.08, .15), .060, .056), .05); F = []
        for i, z in enumerate((-.125, -.045, .035, .11)):
            r = .040 - .002 * i; l = (.17, .19, .175, .13)[i]; F.append(([(-.09, -.055, z), (-.185, -.03, z - .005), (-.205, l * .55, z - .012), (-.175, l + .02, z - .015)], r, r * .8))
        thumb = ([(.10, -.05, .10), (.165, .02, .03), (.165, .11, -.05), (.15, .165, -.11)], .051, .034)
        def back(p): return np.stack([np.minimum(p[..., 0] + .09, 0), np.minimum(p[..., 1] - .02, 0) - .02 * (p[..., 0] > -.12), 0 * p[..., 0]], -1)
        return f, F, thumb, back, A(.13, -.13, .25), A(.35, -.55, 1), (.14, -.15, .28)
    pr = name == 'Press'; t = lambda *p: T(p, pr)
    f = field((-.32, -.2, -.72), (.26, .2, .30), CELL) if not pr else field((-.32, -.2, -.26), (.26, .74, .32), CELL)
    o = A(*t(0, 0, -.06)); yy, zz = A(*t(0, 1, -.06)) - o, A(*t(0, 0, -1.06)) - o
    f.join(f.box(t(0, 0, -.23), X, yy, zz, (.126, .046, .145), .046), 0); f.join(f.capsule(t(-.075, -.02, -.13), t(-.09, -.015, -.22), .055, .048), .05); f.join(f.capsule(t(.08, -.02, -.12), t(.09, -.01, -.24), .050, .043), .05); F = []
    for i, (x, l, a) in enumerate(((-.095, .245, -.10), (-.032, .275, -.02), (.034, .255, .05), (.096, .20, .14))):
        r = .039 - (.004 if i == 3 else 0); z = -.35 + (.02 if i in (0, 2) else .05 if i == 3 else 0); F.append(([t(x + a * l * q, .006 - .035 * q * q, z - l * q) for q in (0, .42, .72, 1)], r, r * .78))
    thumb = ([t(*q) for q in ((-.08, -.015, -.13), (-.165, -.025, -.22), (-.215, -.03, -.31), (-.235, -.035, -.39))], .051, .034)
    if pr: f.join(f.capsule((0, 0, 0), t(0, 0, -.13), .078, .07), .05)
    up = yy / np.linalg.norm(yy)
    def back(p): return np.broadcast_to(up, p.shape)
    return f, F, thumb, back, A(0, 0, 0.), A(0, 0, 1.), (0, 0, .04)

def hand(name, M):
    f, F, thumb, back, w, b, wrist = pose(name); b = b / np.linalg.norm(b); group(name)
    U = back(f.p); U = U / np.maximum(np.linalg.norm(U, axis=-1, keepdims=True), 1e-6) # out of the back of the hand
    def finger(pts, r0, r1): # bones a little thinner than the joints
        n = len(pts) - 1; d = None
        for i in range(n):
            p, q = A(*pts[i]), A(*pts[i + 1]); ra, rb = (r0 + (r1 - r0) * k / n for k in (i, i + 1)); m = (p + q) / 2; rm = (ra + rb) / 2 * .925
            for c in (f.capsule(p, m, ra, rm), f.capsule(m, q, rm, rb)): d = c if d is None else smin(d, c, .010)
        return d
    D = [finger(*x) for x in F]; TH = finger(*thumb); palm = f.d.copy()
    f.join(np.minimum.reduce(D), .020); f.join(TH, .026)
    for pts, r0, r1 in F: # knuckles
        k = A(*pts[0]); u = back(k[None])[0]; u = u / np.linalg.norm(u); f.join(f.capsule(k + u * .008, k + u * .012 + (A(*pts[1]) - k) * .1, r0 * .92, r0 * .8), .03)
    G = np.stack(np.gradient(f.d, f.cell), -1); G /= np.maximum(np.linalg.norm(G, axis=-1, keepdims=True), 1e-6); up = (G * U).sum(-1) # 1 on the back, -1 on the inside
    from scipy.ndimage import gaussian_filter
    fair = gaussian_filter(up, 3.5) # (without the wobbles, for where cloth turns into leather)
    nearest = np.argmin(np.stack(D + [TH]), 0); mine = [(nearest == i) & (np.minimum(D[i] if i < 4 else TH, 9) < palm - .004) for i in range(5)]
    seams = np.full(f.d.shape, 9.)
    pads, tips, hard = np.full(f.d.shape, 9.), np.full(f.d.shape, 9.), np.full(f.d.shape, 9.)
    for i, (pts, r0, r1) in enumerate(F + [thumb]):
        P = [A(*q) for q in pts]; on = np.where(mine[i], -9., 9.); n = len(P) - 1
        seams = np.minimum(seams, np.maximum(np.abs(up + .15) * r0, on)) # along both sides
        for j in range(1, n): # the joints fold: creases inside, stretch ribs outside
            d = (P[j + 1] - P[j - 1]); d /= np.linalg.norm(d); s = (f.p - P[j]) @ d; close = np.maximum(np.linalg.norm(f.p - P[j], axis=-1) - r0 * 1.7, on)
            for k in (-1, 0, 1): groove(f, np.maximum(np.abs(s - k * .017), close), .0045, .0055 if k else .0075)
        for j in range(n if i < 4 else 1, 0, -1) if i < 4 else (2,): # pads on the backs of the bones
            if i < 4 and j == n: continue
            p, q = P[j - 1], P[j]; d = q - p; l = np.linalg.norm(d); d = d / l; s = (f.p - (p + q) / 2) @ d; lat = np.sqrt(np.maximum(1 - np.clip(up, -1, 1) ** 2, 0)) * r0
            first = j == 1 and i < 4; sh = .012 if first else 0
            pads = np.minimum(pads, np.maximum(np.maximum(rect(s - sh, lat, l * (.5 - (.12 if first else .10)) - .022, r0 * .62, .012), on), np.where(up > .2, -9., 9.)))
        t = (f.p - (P[-1] * .55 + P[-2] * .45)) @ ((P[-1] - P[-2]) / np.linalg.norm(P[-1] - P[-2])); tips = np.minimum(tips, np.maximum(-t, on))
    kn = [A(*x[0][0]) for x in F]; dirs = [A(*x[0][1]) - A(*x[0][0]) for x in F]; dirs = [d / np.linalg.norm(d) for d in dirs]
    line = path(f, [k + back(k[None])[0] / np.linalg.norm(back(k[None])[0]) * .03 for k in kn]); across = kn[3] - kn[0]; across /= np.linalg.norm(across); al = (f.p - kn[0]) @ across; L = (kn[3] - kn[0]) @ across
    guard = np.maximum(line - .058, np.where(up > .10, -9., 9.)); guard = np.maximum(guard, np.maximum(-al - .034, al - L - .032))
    tp = [A(*q) for q in thumb[0]]; saddle = np.maximum(seg(f, tp[0] + (tp[0] - tp[1]) * .25, tp[0] * .35 + tp[1] * .65) - .066, -.12 + 0 * al) # a patch over the web of the thumb
    for a in range(3): # three rows of stitching down the back
        p = (kn[a] + kn[a + 1]) / 2; q = w - b * .10 + (p - w + b * .10) @ across * across * .45; seams = np.minimum(seams, np.maximum(np.abs(al - ((p - kn[0]) @ across + ((q - p) @ across) * np.clip(((f.p - p) @ (q - p)) / ((q - p) @ (q - p)), 0, 1))), np.maximum(np.where((fair > .1) & (line > .062) & (saddle > .01), -9., 9.), -((f.p - q) @ (p - q)))))
    seams = np.minimum(seams, np.maximum(np.abs(saddle), np.where(fair > -.5, -9., 9.)))
    groove(f, seams, .0040, .0045); base = new(f, f.d.copy())
    groove(f, np.abs(tips), .0040, .0045)
    # wrist: a snug waist, then the cuff going back into the sleeve
    ax = (f.p - w) @ b; rad = np.linalg.norm(f.p - w - ax[..., None] * b, axis=-1)
    f.join(f.capsule(w - b * .07, w + b * .05, .084, .082), .05); cuffd = smax(rad - .087 + .020 * np.clip((ax - .06) / .07, 0, 1), np.abs(ax - .080) - .060, .02); f.join(cuffd, .015)
    f.d += .0035 * np.sin(ax * 105 + 1.5 * np.sin(np.arctan2(f.p[..., 1], f.p[..., 0]) * 3)) * np.clip((ax - .055) * 40, 0, 1) * np.clip(1 - np.maximum(cuffd, 0) * 40, 0, 1)
    f.d += .0030 * np.sin((f.p @ A(37, 61, 29)) + 2.2 * np.sin(f.p @ A(-23, 17, 41))) * np.clip(-ax * 14 + .3, 0, 1) * np.clip((palm - f.d < .02) * 1., 0, 1) # soft creases over the back and palm
    v, t = surface(f); sm = lambda g, P: sample(f, g, P)
    leather = lambda P, N: ((sm(fair, P) < -.30) & (sm(ax, P) < .0)) | (sm(tips, P) < 0) | (sm(saddle, P) < 0)
    shape(M['glove'], (v, t), 2700, more=[(M['palm'], leather), (M['strap'], lambda P, N: sm(ax, P) > .048)], dark=lambda P: .5 * np.exp(-(np.minimum(sm(seams, P), np.minimum(np.abs(sm(tips, P)), np.abs(sm(fair, P) + .30) * .05 + 9 * (sm(ax, P) > 0))) / .0045) ** 2))
    shape(M['pad'], surface(new(base, shell(base, .0, .011, pads, .006))), 560)
    g = new(base, shell(base, .004, .017, guard, .014)); groove(g, np.maximum(guard + .016, -9), .004, .005)
    for a in range(3): c = ((kn[a] + kn[a + 1]) / 2 - kn[0]) @ across; groove(g, al - c, .006, .008)
    shape(M['hard'], surface(g), 420)
    q = field(f.lo, f.lo + .001, CELL); q = new(f, rad - .087); s = new(q, smax(np.abs(q.d - .002) - .013, np.abs(ax - .022) - .026, .005)); angle = np.arctan2((f.p - w) @ np.cross(b, X), (f.p - w)[..., 0]) # strap and its pull tab
    shape(M['strap'], surface(s), 200); s = new(q, smax(np.abs(q.d - .016) - .009, rect(angle * .1 - (.05 if name != 'Support' else -.24), ax - .022, .060, .021, .008), .004)); shape(M['pad'], surface(s), 70)
    flood(None)
    for o in list(HI) + list(LO):
        if o.get('at') is None and o['g'] == name: o.data.transform(Matrix.Translation((OFF.get(name, 0), 0, 0))); o['at'] = 1
    return wrist
from operators import shell, rect, new

def guard(m, at, out, along, size): # a small hard plate lying on the hand: size = across, thick, along
    y = Vector(out).normalized(); z = Vector(along); z = (z - y * z.dot(y)).normalized(); x = y.cross(z)
    o = box(m, size, (0, 0, 0), .009, seg=2); o.data.transform(Matrix.Translation(at) @ Matrix((x, y, z)).transposed().to_4x4()); return o
def cloths(): return dict(glove=paint('glove', '6e6451', .88, weave=.24, wscale=230, tone=.30, wear=.15, dirt=.5), palm=paint('palm', '38312a', .62, wear=.45, edge='7d6a50', weave=.10, wscale=90, tone=.45, dirt=.55),
        pad=paint('pad', '34332f', .7, wear=.5, edge='7a7c80', weave=.08, tone=.2), hard=paint('hard', '232427', .42, wear=.7, edge='7f8388', weave=.05, tone=.2), strap=paint('strap', '35352f', .92, weave=.25, wscale=200, wear=.2, tone=.2))
def gloves(only=None):
    fresh(); M = cloths()
    return {p: hand(p, M) for p in OFF if not only or p in only}
def sleeve(who):
    a = who == 'Attack'; fresh(); group('Sleeve')
    m = paint('cloth', '4d5761' if a else '61573f', .92, shades=[('424b55', .45), ('5a646e', .25)] if a else [('564c37', .4)], sscale=9, weave=.2, wscale=210, dirt=.6); trim = paint('trim', '3c434b' if a else '5b4d35', .9, weave=.2, wscale=200, edge='69727b' if a else '8d7b58'); inside = paint('inside', '15161a', 1, wear=0)
    f = field((-.2, -.2, -.56), (.2, .2, .56), .0125); x, y, z = xyz(f); q = np.clip(z + .5, 0, 1); an = np.arctan2(y, x)
    R = .092 + .036 * np.minimum(1, q / .62) ** .8 - .010 * np.maximum(0, (q - .7) / .3); f.d = np.maximum(np.sqrt((x / 1.06) ** 2 + ((y + .010 * np.sin(np.pi * q)) / .95) ** 2) - R, np.abs(z) - .5)
    v, t = crumple(f, 6500, long=lambda p: 1.10 + .13 * B(p[:, 2], -.36, .10) + .10 * B(p[:, 2], .30, .2), wide=1.05, axis=Z, out=lambda p: .030 - .026 * B(p[:, 2], -.47, .035), pin=lambda p: np.abs(p[:, 2]) > .47, seed=21 if a else 22, stiff=.25, gap=.006)
    v, t = refine(v, t); v[:, 2] = np.clip(v[:, 2], -.485, .4995); shape(m, (v, t), 2300, more=[(inside, lambda P, N: N[:, 2] < -.8)])
    prof = [(.500, .074), (.500, .100), (.494, .106), (.442, .107), (.436, .101)]; o = lathe(trim, prof, n=30); flood(None) # hem
    g = field((-.2, -.2, -.56), (.2, .2, -.3), .009); gx, gy, gz = xyz(g); g.d = np.sqrt(gx ** 2 + gy ** 2) - .104; aa = np.arctan2(gy, gx); s = new(g, smax(np.abs(g.d - .004) - .014, rect((aa - (1.2 if a else 1.9)) * .105, gz + .467, .055, .017, .008), .004)); shape(trim, surface(s), 90)
    if not a: # a stitched reinforcement over the defender's forearm
        pass
    return m
from operators import xyz, B
if __name__ == '__main__':
    do = [q for q in sys.argv[1:] if q in ('Hands', 'Attack', 'Defense')] or ['Hands', 'Attack', 'Defense']
    if 'Hands' in do:
        ends = gloves(); o, groups, im = finish('Hands', 1024, 16, dict(Grip=1.15, Support=1.1, Press=.85, Open=.95), angle=60, normal=512, surface=256, cage=.012); parts = corners(o, groups)
        for g in parts: P = parts[g]; parts[g] = (P[0] - np.array((OFF[g], 0, 0)), *P[1:])
        module('Hands', parts, {g: 'w = V(%.4f, %.4f, %.4f), ' % ends[g] for g in parts}); picture('Hands_Colour', im['COLOUR'], 86); picture('Hands_Normal', im['NORMAL'], 90); picture('Hands_Surface', im['SURFACE'], 85); print('picture filled', round(used(im['COLOUR']), 2))
    for who in ('Attack', 'Defense'):
        if who not in do: continue
        sleeve(who); o, groups, im = finish('Sleeve' + who, 512, 24, {}, angle=70, cage=.012); parts = corners(o, groups); module('Sleeve' + who, parts); picture('Sleeve' + who + '_Colour', im['COLOUR'], 88)
