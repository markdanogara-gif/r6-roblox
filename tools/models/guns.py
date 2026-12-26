# The three guns, original designs: Ridgeback (assault rifle), Hornet (SMG 11) and Warden (pistol).
# Run: python3 tools/models/guns.py [names]. Origin = where the firing hand grips. Points used by the game are in Guns/Models.
import sys
from kit import *
from finish import mat, ART, finish

def mats():
    return dict(
        steel=mat('steel', '575b5f', .44, .5, .6, 'b4b8bb', bump=.12, brush=.35, scratch=.7), # phosphated or blued steel
        dark=mat('dark', '3c3f43', .5, .4, .6, '8d9194', bump=.16),
        bare=mat('bare', '8d9196', .28, 1, .3, 'd2d5d8', grain=.03, bump=.05, brush=1, scratch=.7, dust=.1),
        poly=mat('poly', '454647', .68, 0, .3, '6a6d70', grain=.09, gscale=130, bump=.55, bscale=120, scratch=.2),
        tan=mat('tan', '97805c', .66, 0, .4, 'c9b48e', grain=.08, gscale=130, bump=.5, bscale=120, scratch=.25),
        tan2=mat('tan2', '75624a', .7, 0, .35, 'ab9673', grain=.1, gscale=130, bump=.6, bscale=120, scratch=.2),
        rubber=mat('rubber', '232426', .86, 0, .15, '45474a', bump=.8, bscale=140, scratch=0),
        brass=mat('brass', 'b98f43', .28, 1, .3, 'efd28c', bump=.05, scratch=.5),
        white=mat('white', 'c9cac6', .6, 0, .2),
        red=mat('red', 'b23424', .6, 0, .2),
        green=mat('green', '9be04a', .5, 0, 0, glow=1))

def pin(m, z, y, w, r=.02):
    for s in (-1, 1): bolt(m, (s * w / 2, y, z), r)
def curve(pts, n=8): # smooth line through points
    out = []
    for i in range(len(pts) - 1):
        p0, p1, p2, p3 = pts[max(i - 1, 0)], pts[i], pts[i + 1], pts[min(i + 2, len(pts) - 1)]
        for k in range(n):
            t = k / n
            out.append(tuple(.5 * (2 * p1[j] + (p2[j] - p0[j]) * t + (2 * p0[j] - 5 * p1[j] + 4 * p2[j] - p3[j]) * t * t + (3 * p1[j] - p0[j] - 3 * p2[j] + p3[j]) * t ** 3) for j in (0, 1)))
    return out + [pts[-1]]
def sweep(m, line, wide, thick, bev=.008): # a bent strip: line as (z, y), wide sideways
    P = [Vector((0, y, z)) for z, y in line]; v, f = [], []
    for i, p in enumerate(P):
        d = (P[min(i + 1, len(P) - 1)] - P[max(i - 1, 0)]).normalized(); n = Vector((0, -d.z, d.y))
        for sx, sn in ((-1, -1), (1, -1), (1, 1), (-1, 1)): v.append(p + Vector((sx * wide / 2, 0, 0)) + n * sn * thick / 2)
    for i in range(len(P) - 1):
        for j in range(4): a, b = i * 4 + j, i * 4 + (j + 1) % 4; f.append((a, b, b + 4, a + 4))
    f += [(3, 2, 1, 0), tuple(range(len(v) - 4, len(v)))]
    o = fromdata(v, f, m, False)
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    return bevel(o, bev, 1, 50)

def ext(m, sec, z0, z1, bev=.008, seg=2, end=None): # a section (x, y) drawn out along the gun; end = how much smaller the far end is
    n = len(sec); cx = sum(p[0] for p in sec) / n; cy = sum(p[1] for p in sec) / n; k = end or 1
    v = [(x, y, z0) for x, y in sec] + [(cx + (x - cx) * k, cy + (y - cy) * k, z1) for x, y in sec]
    o = fromdata(v, [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)], m, False)
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    return bevel(o, bev, seg, 40)
def round4(w, y0, y1, r, rb=None, n=5): # section with round corners: r at the top, rb at the bottom
    rb = r if rb is None else rb; out = []
    for cx, cy, a0, q in ((w - r, y1 - r, 0, r), (-w + r, y1 - r, 90, r), (-w + rb, y0 + rb, 180, rb), (w - rb, y0 + rb, 270, rb)):
        k = n if q > .012 else 1
        for i in range(k + 1): a = math.radians(a0 + 90 * i / k); out.append((cx + q * math.cos(a), cy + q * math.sin(a)))
    return out
def tmarks(z0, z1, step, top, side='T'): # numbers painted on every other tooth, as on a real rail
    n = int((z1 - z0) / step)
    for i in range(0, n, 2): ART.text('T', 'T%d' % ((n - i) // 2 + 1), z0 + (z1 - z0) * (i + .5) / n, 0, .02, -.25, 'b9bbb8', top - .012)
def ribs(m, n, pos, step, size, bev=.003): # a row of raised ribs: pos of the first, step between them
    for i in range(n): box(m, size, tuple(pos[k] + step[k] * i for k in range(3)), bev, seg=1)
def loop(m, pos, r, t, axis='x', stretch=1): # wire ring (sling loops)
    v, f, n, k = [], [], 16, 6
    for i in range(n):
        a = 2 * math.pi * i / n; c = Vector((0, math.sin(a) * r * stretch, math.cos(a) * r)); u = Vector((0, math.sin(a), math.cos(a)))
        for j in range(k): b = 2 * math.pi * j / k; v.append(c + u * math.cos(b) * t + Vector((math.sin(b) * t, 0, 0)))
    for i in range(n):
        for j in range(k): f.append((i * k + j, i * k + (j + 1) % k, (i + 1) % n * k + (j + 1) % k, (i + 1) % n * k + j))
    o = fromdata(v, f, m); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    return xf(o, pos, {'x': (0, 0, 0), 'z': (0, 90, 0), 'y': (0, 0, 90)}[axis])

def ridgeback():
    M = mats(); S, D, BR, P, T, T2, R = [M[k] for k in ('steel', 'dark', 'bare', 'poly', 'tan', 'tan2', 'rubber')]
    # upper receiver: flat-sided with a raised shoulder, port on the right
    up = prism(S, [(.30, .22), (.30, .40), (.24, .455), (-.95, .455), (-.95, .19), (-.62, .19), (-.52, .215)], .205, bev=.022, seg=2)
    cut(up, box(S, (.1, .115, .37), (.12, .325, -.36), 0))
    box(BR, (.17, .10, .35), (.012, .325, -.36), .02) # the bolt behind the port
    for z in (-.27, -.31): box(D, (.176, .06, .012), (.012, .325, z), .002, seg=1)
    box(D, (.014, .025, .39), (.108, .252, -.36), .005); box(D, (.018, .105, .34), (.112, .20, -.36), .006, rot=(0, 0, 12)) # its cover, hanging open
    prism(S, [(-.14, .265), (-.05, .265), (-.10, .39), (-.14, .39)], .05, .115, .012) # case deflector
    cyl(D, .032, .11, (.125, .335, .02), 'z', 14, .008); cyl(S, .04, .06, (.115, .335, .06), 'z', 14, .008) # forward assist
    for s in (-1, 1):
        prism(D, [(-.90, .40), (-.55, .40), (-.50, .425), (-.90, .425)], .012, s * .104, .003, 1)
        for i in range(3): prism(D, [(-.90 + i * .09, .235), (-.85 + i * .09, .235), (-.80 + i * .09, .37), (-.85 + i * .09, .37)], .01, s * .103, .003, 1)
    box(D, (.15, .035, .10), (0, .425, .33), .01); box(D, (.17, .03, .05), (0, .415, .37), .012) # charging handle
    for i in range(5): box(D, (.026, .036, .008), (.078, .415, .345 + i * .009), .002, seg=1); box(D, (.026, .036, .008), (-.078, .415, .345 + i * .009), .002, seg=1) # grips on the charging handle's wings
    prism(D, [(.385, .425), (.40, .43), (.41, .405), (.385, .40)], .06, -.05, .004)
    ART.line('LR', [(.28, .23), (-.62, .23), (-.70, .20), (-.93, .20)], .007, -.8, None, .09)
    ART.line('L', [(.27, .43), (-.50, .43)], .006, -.5, None, .09); ART.line('L', [(.26, .245), (.26, .41), (-.45, .41), (-.47, .39), (-.47, .27), (-.45, .245)], .01, .5, None, .09, True)
    ART.text('L', 'RIDGEBACK', -.02, .345, .038, -.7, 'a8aaa8', .09); ART.text('L', 'CAL 5.56', -.02, .30, .02, -.6, '8f918f', .09); ART.text('L', 'RB 00417', -.26, .30, .018, -.6, None, .09)
    ART.text('L', 'SAFE', .19, .175, .017, -.5, 'd8d8d4', .08); ART.text('L', 'SEMI', .10, .212, .015, -.5, 'd8d8d4', .08); ART.text('L', 'AUTO', .01, .175, .017, -.5, 'c2402e', .08)
    ART.poly('LR', [(-.03, .115), (-.32, .115), (-.32, .19), (-.03, .19)], -.18, None, .08); ART.line('LR', [(-.52, .15), (-.88, .15)], .006, .5, None, .08)
    # lower receiver, magazine well, trigger
    lo = prism(D, [(.30, .23), (.30, .13), (.20, .08), (-.44, .08), (-.49, -.045), (-.88, -.02), (-.93, .03), (-.93, .20), (.0, .23)], .19, bev=.018, seg=2)
    for s in (-1, 1):
        o = prism(D, [(-.52, -.005), (-.86, .015), (-.88, .05), (-.88, .14), (-.52, .14)], .014, s * .098, .006, 1)
        for i in range(4): box(S, (.008, .012, .30), (s * .106, .03 + i * .03, -.70), .002, seg=1)
    pin(BR, .20, .185, .20, .02); pin(BR, -.80, .175, .205, .02); pin(D, -.12, .15, .195, .014); pin(D, .02, .15, .195, .014)
    cyl(D, .03, .03, (-.10, .165, .10), 'x', 14); box(D, (.02, .022, .10), (-.112, .172, .065), .006, rot=(20, 0, 0)) # selector
    box(D, (.02, .10, .035), (-.102, .19, -.42), .007); box(D, (.024, .045, .06), (-.106, .225, -.42), .008) # bolt catch
    cyl(D, .026, .025, (.105, .145, -.42), 'x', 12) # magazine release
    box(M['white'], (.003, .022, .075), (-.096, .115, .17), 0); box(M['white'], (.003, .01, .11), (-.096, .20, -.22), 0); box(M['red'], (.003, .014, .014), (-.0965, .205, .06), 0)
    sweep(S, curve([(-.43, .085), (-.42, -.03), (-.36, -.055), (-.18, -.055), (-.10, -.02), (-.05, .06)], 4), .055, .022)
    sweep(D, curve([(-.205, .09), (-.225, .04), (-.215, .0), (-.24, -.035)], 4), .035, .026)
    # grip, raked back, with grooves for the fingers
    prism(T, [(-.035, .10), (.20, .10), (.235, .02), (.20, -.02), (.285, -.33), (.27, -.36), (.075, -.375), (.055, -.35), (.045, -.24), (.012, -.215), (.018, -.14), (-.012, -.11), (.0, -.03)], .15, bev=.032, seg=2)
    box(R, (.135, .03, .20), (0, -.365, .17), .01, rot=(-4, 0, 0))
    prism(T, [(.20, .10), (.27, .125), (.30, .115), (.25, .05), (.215, .0)], .10, bev=.02) # beavertail
    ART.dots('LR', [(.03, -.05), (.19, -.05), (.265, -.33), (.09, -.34), (.07, -.24), (.035, -.2)], .017, .005, .55, .05)
    prism(S, [(.30, .40), (.345, .40), (.345, .10), (.32, .07), (.30, .10)], .13, bev=.012); loop(S, (-.095, .20, .33), .045, .010, 'x', 1.3) # end plate and its sling loop
    # handguard: eight-sided, slotted, with a full top rail
    w, h = .125, .125; c = .05; y0 = .285
    sec = [(-w, -h + c), (-w + c, -h), (w - c, -h), (w, -h + c), (w, h - c), (w - c, h), (-w + c, h), (-w, h - c)]
    z0, z1 = -.95, -2.02; v = [(x, y0 + y, z0) for x, y in sec] + [(x, y0 + y, z1) for x, y in sec]
    hg = fromdata(v, [tuple(range(8)), tuple(range(8, 16))[::-1]] + [((i + 1) % 8, i, 8 + i, 8 + (i + 1) % 8) for i in range(8)], T, False)
    bm = bmesh.new(); bm.from_mesh(hg.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(hg.data); bm.free(); bevel(hg, .01, 2, 20)
    slots = []
    def slot(x, y, z, sx, sy, sz): slots.append((x, y, z, sx, sy, sz)); cut(hg, box(T, (sx, sy, sz), (x, y, z), 0))
    for i in range(5):
        z = -1.12 - i * .19
        for s in (-1, 1):
            slot(s * .13, y0, z, .05, .055, .135)
            box(D, (.02, .05, .13), (s * .092, y0, z), .003, seg=1)
        slot(0, y0 - .13, z, .055, .05, .135); box(D, (.05, .02, .13), (0, y0 - .092, z), .003, seg=1)
    lathe(D, [(0, .118), (.03, .118), (.03, .06)], (0, y0, -2.015), n=8, bev=.004)
    box(D, (.255, .05, .05), (0, y0, -.975), .01); pin(BR, -1.02, y0 - .07, .25, .016)
    for z in (-1.98,): pin(BR, z, y0 + .06, .235, .014)
    prism(P, [(-1.75, .165), (-1.93, .165), (-1.90, .10), (-1.79, .10)], .10, bev=.014) # hand stop
    # barrel, gas block, brake
    lathe(S, [(0, .052), (.38, .052), (.39, .062), (.44, .062), (.45, .044), (.60, .044)], (0, .285, -1.9), n=18)
    br = lathe(D, [(0, .056), (.02, .068), (.30, .068), (.32, .058)], (0, .285, -2.40), n=18, bev=.004)
    for i in range(3): cut(br, box(D, (.2, .045, .042), (0, .285, -2.49 - i * .075), 0)); cut(br, box(D, (.045, .2, .036), (0, .37, -2.49 - i * .075), 0))
    lathe(R, [(0, .036), (.005, .036)], (0, .285, -2.7215), n=14)
    # rail and sights
    prism(T, [(-.95, .39), (-.95, .457), (-1.96, .457), (-2.0, .43), (-2.0, .39)], .10, bev=.006, seg=1) # riser between the handguard and the rail
    rail(D, -2.0, .22, .452, .125, .085)
    prism(D, [(-1.80, .50), (-1.94, .50), (-1.94, .54), (-1.85, .54), (-1.80, .52)], .09, bev=.008)
    # red dot sight: open window, the glass and dot stay parts in the game
    prism(D, [(-.18, .505), (-.50, .505), (-.50, .522), (-.47, .536), (-.22, .536), (-.18, .52)], .135, bev=.01)
    fr = box(D, (.165, .20, .085), (0, .615, -.43), .022, seg=2); cut(fr, box(D, (.121, .142, .3), (0, .608, -.43), 0))
    prism(D, [(-.20, .545), (-.40, .52), (-.40, .537), (-.36, .535), (-.22, .533)], .12, bev=.008)
    cyl(S, .024, .03, (.075, .525, -.27), 'x', 14)
    cyl(BR, .018, .15, (0, .525, -.34), 'x', 10); bolt(BR, (-.075, .527, -.34), .026)
    tmarks(-2.0, .22, .085, .512)
    ART.line('LR', [(-.96, .355), (-2.0, .355)], .007, -.6, None, .06); ART.line('LR', [(-.96, .215), (-2.0, .215)], .007, -.6, None, .06)
    # stock on its tube
    lathe(S, [(0, .062), (.05, .075), (.09, .075), (.10, .056), (.62, .056)], (0, .335, .92), n=18)
    st = prism(T, [(.50, .425), (1.10, .43), (1.17, .40), (1.19, .02), (1.13, -.05), (1.06, -.05), (.93, .14), (.66, .235), (.50, .24)], .125, bev=.024, seg=2)
    cut(st, prism(T, [(1.04, .10), (1.09, .10), (1.09, .24), (.90, .24)], .3, bev=0))
    ext(T, round4(.082, .25, .445, .07, .02), .505, 1.16, .008) # round back over the tube
    ribs(T2, 7, (0, .443, .70), (0, 0, .045), (.07, .008, .018), .002); box(P, (.17, .05, .03), (0, .35, .515), .01); loop(S, (0, .02, 1.12), .035, .009, 'z')
    ART.dots('LR', [(.70, .31), (1.03, .31), (1.03, .36), (.70, .36)], .016, .005, .5, .05)
    for s in (-1, 1):
        prism(T2, [(.56, .275), (1.06, .275), (1.04, .30), (.56, .30)], .012, s * .08, .004, 1); prism(T2, [(.56, .37), (1.08, .37), (1.08, .395), (.56, .395)], .012, s * .08, .004, 1)
        bolt(D, (s * .085, .335, .62), .026)
    prism(P, [(.62, .235), (.86, .19), (.84, .155), (.64, .195)], .05, bev=.01) # release lever
    prism(R, [(1.165, .425), (1.215, .41), (1.235, .02), (1.18, -.06), (1.12, -.06), (1.165, .02)], .135, bev=.016)
    for i in range(7): box(D, (.12, .012, .014), (0, .0 + i * .058, 1.226 - abs(i - 3) * .002), .003, seg=1)
    # curved magazine
    group('Mag')
    f = curve([(-.86, .10), (-.865, -.12), (-.90, -.33), (-.965, -.53)], 5); b = curve([(-.55, .10), (-.555, -.10), (-.585, -.29), (-.645, -.47)], 5)
    prism(P, f + b[::-1], .125, bev=.014)
    for i in range(3):
        k = 5 + i * 3; a = [(z + .03 + .25 * j / 4, y + .042 * j / 4) for j in range(5) for z, y in [f[k]]]
        for s in (-1, 1): sweep(P, a, .012, .022, 0).data.transform(Matrix.Translation((s * .066, 0, 0)))
    prism(D, [(-.985, -.525), (-.635, -.455), (-.625, -.50), (-.97, -.575)], .15, bev=.012)

def hornet():
    M = mats(); S, D, BR, P, R = [M[k] for k in ('steel', 'dark', 'bare', 'poly', 'rubber')]
    up = prism(S, [(.235, .15), (.235, .37), (.20, .41), (-.75, .41), (-.79, .37), (-.79, .15)], .225, bev=.03, seg=3)
    cut(up, box(S, (.1, .10, .27), (.12, .315, -.33), 0)); box(BR, (.19, .09, .26), (.012, .315, -.33), .012)
    box(D, (.194, .05, .014), (.012, .315, -.29), .002, seg=1)
    for s in (-1, 1):
        prism(D, [(-.74, .19), (.18, .19), (.18, .215), (-.74, .215)], .012, s * .112, .004, 1)
        for i in range(4): box(D, (.01, .085, .02), (s * .112, .315, -.56 - i * .05), .003, rot=(-15, 0, 0), seg=1)
        for z in (.14, -.05, -.70): bolt(BR, (s * .113, .25, z), .015)
    ART.line('LR', [(.19, .225), (.19, .385), (-.74, .385), (-.74, .225)], .006, -.4, None, .1, True); ART.line('LR', [(.23, .165), (-.86, .165)], .007, -.8, None, .08)
    for i in range(6): ART.disc('LR', .15 - i * .165, .172 + .008, .011, -.6, None, .1) # spot welds along the pressing
    ART.text('L', 'SMG 11', -.06, .34, .034, -.7, 'a8aaa8', .1); ART.text('L', '.380', -.06, .295, .02, -.6, '8f918f', .1); ART.text('L', 'SN 11-0862', -.34, .30, .02, -.6, '7f817f', .1)
    ART.text('L', 'S', .085, .145, .02, -.5, 'd8d8d4', .08); ART.text('L', 'F', .01, .145, .02, -.5, 'c2402e', .08)
    box(D, (.18, .19, .02), (0, .285, .24), .012); prism(S, [(.24, .345), (.262, .34), (.262, .20), (.24, .195)], .12, bev=.008); cyl(BR, .02, .02, (-.055, .35, .25), 'z', 12, .004) # back plate
    box(S, (.03, .06, .05), (-.115, .35, .17), .008); loop(D, (-.135, .30, .17), .04, .010, 'x', 1.3) # sling loop, left rear
    prism(S, [(-.36, .27), (-.45, .27), (-.45, .35), (-.38, .36)], .012, .115, .004, 1) # case deflector
    box(D, (.022, .06, .30), (-.118, .315, -.60), .004); ribs(D, 5, (-.137, .315, -.49), (0, 0, -.056), (.024, .085, .032), .005) # short side rail
    for z in (-.47, -.73): bolt(BR, (-.131, .315, z), .010)
    prism(S, [(.15, .165), (-.42, .165), (-.42, .19), (.15, .19)], .012, -.113, .004, 1); cyl(BR, .024, .016, (-.113, .215, -.38), 'x', 14, .004); ART.screw('L', -.38, .215, .024, 'slot', 35, .1)
    box(R, (.035, .012, .30), (0, .412, -.62), .002, seg=1) # slot the cocking knob runs in
    # frame under it, reaching forward to the strap
    prism(P, [(.24, .165), (.24, .10), (.17, .06), (-.45, .06), (-.52, .035), (-.84, .035), (-.86, .07), (-.86, .165)], .20, bev=.018, seg=2)
    for i in range(6): box(P, (.21, .012, .022), (0, .05, -.55 - i * .045), .004, seg=1)
    box(M['red'], (.003, .014, .014), (-.101, .12, -.01), 0)
    cyl(D, .026, .03, (-.105, .12, .05), 'x', 12); box(D, (.016, .02, .08), (-.112, .125, .02), .005)
    # grip the magazine runs through
    prism(P, [(-.095, .08), (.15, .08), (.165, .03), (.135, .0), (.165, -.33), (-.055, -.345), (-.06, -.24), (-.085, -.21), (-.07, -.14), (-.095, -.10), (-.08, -.03)], .155, bev=.028, seg=2)
    ART.dots('LR', [(-.07, .03), (.135, .03), (.14, -.33), (-.05, -.33)], .016, .005, .5, .05)
    sweep(P, curve([(-.40, .07), (-.40, -.03), (-.35, -.055), (-.16, -.055), (-.07, -.03)], 4), .05, .022)
    sweep(D, curve([(-.165, .08), (-.19, .035), (-.18, .0), (-.20, -.03)], 4), .032, .024)
    # barrel
    lathe(S, [(0, .07), (.05, .07), (.06, .048), (.22, .048)], (0, .30, -.78), n=18)
    th = [(0, .046)]
    for i in range(6): th += [(.008 + i * .024, .060), (.02 + i * .024, .060), (.026 + i * .024, .052)]
    lathe(D, th + [(.155, .056)], (0, .30, -.99), n=18); lathe(R, [(0, .032), (.004, .032)], (0, .30, -1.143), n=14)
    # hand strap in front
    box(D, (.17, .045, .05), (0, .03, -.81), .01); sweep(R, curve([(-.79, .02), (-.82, -.08), (-.83, -.20), (-.80, -.27)], 4), .13, .02)
    box(D, (.15, .03, .05), (0, -.05, -.82), .006); box(R, (.14, .05, .035), (0, -.27, -.80), .01)
    cyl(D, .028, .05, (0, .435, -.69), 'y', 12) # cocking knob, in front of the sight
    rail(D, -.62, .20, .405, .12)
    tmarks(-.62, .20, .075, .465)
    # wire stock
    cyl(S, .036, .11, (.075, .29, .285), 'y', 16, .006); cyl(BR, .020, .125, (.075, .29, .285), 'y', 12, .004); ribs(R, 5, (0, .322, .42), (0, 0, .055), (.05, .012, .03), .004)
    box(D, (.215, .10, .06), (0, .29, .26), .012); pin(BR, .26, .29, .225, .022)
    for s in (-1, 1): cyl(S, .017, .70, (s * .085, .30, .61), 'z', 10, 0)
    lo = cyl(S, .016, .76, (0, .0, .0), 'z', 10, 0); xf(lo, (0, .13, .58), (4, 0, 0)); prism(D, [(.21, .25), (.27, .25), (.33, .17), (.33, .13), (.28, .13), (.21, .19)], .06, bev=.008)
    for z in (.50, .78): box(D, (.20, .03, .035), (0, .30, z), .008)
    prism(D, [(.93, .35), (.97, .365), (1.0, .35), (.985, .03), (.95, .02), (.93, .05)], .20, bev=.016)
    for i in range(6): box(R, (.18, .02, .014), (0, .07 + i * .05, .995 - abs(i - 3) * .001), .004, seg=1)
    # holographic sight: hood and base (window glass and reticle stay parts in the game)
    prism(D, [(-.13, .462), (-.41, .462), (-.41, .505), (-.36, .54), (-.17, .54), (-.13, .51)], .15, bev=.012)
    fr = prism(P, [(-.24, .53), (-.425, .53), (-.425, .69), (-.41, .708), (-.32, .708), (-.27, .67)], .158, bev=.012); cut(fr, box(P, (.116, .148, .6), (0, .617, -.35), 0))
    cyl(D, .03, .10, (.075, .505, -.32), 'z', 12); lathe(BR, [(0, .022), (.012, .022)], (.075, .505, -.37), n=10)
    for x in (-.03, .03): cyl(R, .014, .02, (x, .525, -.135), 'z', 10, .003)
    pin(BR, -.22, .485, .16, .02)
    group('Mag')
    m = prism(D, [(-.02, -.25), (.105, -.25), (.145, -.76), (.02, -.77)], .105, bev=.012)
    for s in (-1, 1):
        for i in range(5): lathe(M['brass'], [(0, .010), (.004, .010)], (s * .0535, -.42 - i * .062, .075 + i * .005), (0, 90 * -s, 0), 8)
        prism(S, [(.0, -.36), (.018, -.36), (.045, -.74), (.027, -.74)], .008, s * .053, .002, 1)
    prism(P, [(-.0, -.755), (.17, -.745), (.175, -.80), (.0, -.81)], .135, bev=.014)

def warden():
    M = mats(); S, D, BR, P, R, T = [M[k] for k in ('steel', 'dark', 'bare', 'poly', 'rubber', 'tan')]
    group('Slide')
    sl = prism(S, [(.135, .225), (.135, .36), (.11, .395), (-.70, .395), (-.735, .37), (-.735, .225)], .155, bev=.018, seg=2)
    cut(sl, box(S, (.12, .10, .20), (.06, .37, -.26), 0)); box(BR, (.10, .09, .195), (.008, .33, -.26), .012)
    for i in range(7):
        for s in (-1, 1): cut(sl, box(S, (.02, .12, .013), (s * .08, .305, .09 - i * .026), 0, rot=(-8, 0, 0)))
    for i in range(5):
        for s in (-1, 1): cut(sl, box(S, (.02, .10, .013), (s * .08, .30, -.56 - i * .026), 0, rot=(-8, 0, 0)))
    lathe(BR, [(0, .042), (.05, .042)], (0, .31, -.715), n=18); lathe(R, [(0, .028), (.004, .028)], (0, .31, -.7635), n=14)
    cyl(D, .026, .02, (0, .255, -.735), 'z', 12); box(D, (.02, .03, .12), (.076, .355, -.12), .004)
    rs = box(D, (.115, .055, .055), (0, .415, .08), .008, taper=(.85, .8)); cut(rs, box(D, (.034, .04, .2), (0, .435, .08), 0))
    prism(D, [(-.66, .39), (-.70, .39), (-.695, .445), (-.675, .445)], .025, bev=.003)
    for s in (-1, 1): lathe(M['green'], [(0, .008), (.003, .008)], (s * .034, .42, .110), (0, 180, 0), 8)
    ART.line('LR', [(-.69, .245), (.125, .245)], .007, -.7, None, .06); ART.line('LR', [(-.70, .365), (.10, .365)], .006, -.4, None, .06)
    ART.text('L', 'WARDEN P9', -.30, .335, .030, -.8, 'a8aaa8', .06); ART.text('L', '9x19', -.30, .29, .02, -.6, '8f918f', .06); ART.text('R', 'P9 02239', .02 - .42, .27, .018, -.6, None, .06)
    prism(D, [(.13, .355), (.145, .35), (.145, .235), (.13, .23)], .11, bev=.006); cyl(BR, .012, .012, (0, .30, .147), 'z', 10, .003); box(R, (.03, .02, .006), (0, .262, .147), .002, seg=1) # back plate
    ribs(R, 9, (0, .3965, -.60), (0, 0, .045), (.05, .004, .012), .001) # anti-glare lines along the top
    prism(BR, [(-.13, .372), (-.24, .372), (-.24, .385), (-.13, .385)], .03, .045, .004, 1) # extractor
    group('Body')
    ART.dots('LR', [(-.03, -.03), (.125, .03), (.195, -.29), (.02, -.33), (-.0, -.18)], .014, .0045, .6, .05); ART.line('LR', [(-.12, .115), (-.33, .115), (-.33, .175), (-.12, .175)], .006, -.5, None, .05, True)
    ART.line('LR', [(-.71, .222), (.16, .222)], .006, -.5, None, .05); ART.text('R', 'CAL 9 MM', -.52, .19, .016, -.5, None, .06)
    prism(P, [(-.72, .15), (-.72, .235), (-.40, .235), (-.40, .15)], .153, bev=.008)
    prism(P, curve([(-.09, .13), (-.075, -.02), (-.05, -.07)], 4) + [(-.02, -.07), (-.02, .13)], .135, bev=.02)
    prism(P, [(.17, .235), (.165, .19), (.12, .165), (-.10, .10), (-.36, .10), (-.42, .125), (-.70, .125), (-.715, .15), (-.715, .235)], .145, bev=.016, seg=2)
    for i in range(3): cut(bpy.context.collection.objects[-1], box(P, (.3, .022, .028), (0, .128, -.50 - i * .07), 0))
    prism(P, [(-.09, .13), (.15, .20), (.175, .16), (.135, .09), (.125, .04), (.205, -.30), (.02, -.345), (.0, -.27), (-.025, -.245), (-.018, -.17), (-.048, -.14), (-.042, -.06), (-.075, -.02)], .15, bev=.03, seg=2)
    for s in (-1, 1):
        bolt(BR, (s * .073, .155, -.02), .014); bolt(BR, (s * .073, .155, -.30), .014)
    for i in range(7): box(R, (.09, .016, .012), (0, .01 - i * .038, .137 + i * .009), .003, seg=1)
    sweep(P, curve([(-.355, .115), (-.36, .02), (-.325, -.015), (-.16, -.02), (-.08, .02)], 4), .05, .022)
    sweep(D, curve([(-.165, .115), (-.185, .07), (-.175, .035), (-.195, .005)], 4), .032, .022)
    box(D, (.016, .024, .14), (-.076, .20, -.13), .005); box(D, (.016, .02, .05), (-.077, .19, .06), .005); cyl(D, .02, .02, (-.074, .055, -.06), 'x', 10); ribs(D, 4, (-.0785, .20, -.10), (0, 0, -.02), (.018, .022, .007), .001); box(BR, (.10, .02, .02), (0, .24, -.72), .004)
    box(M['white'], (.003, .016, .09), (.0735, .20, -.40), 0)
    group('Mag')
    prism(D, [(.045, -.20), (.155, -.17), (.185, -.33), (.06, -.36)], .10, bev=.008)
    prism(P, [(-.005, -.342), (.21, -.292), (.225, -.335), (.01, -.392)], .145, bev=.016)

GUNS = {'Ridgeback': ridgeback, 'Hornet': hornet, 'Warden': warden}
# where the first-person camera is in each gun's own space (hip, aiming, reloading) and how much each view counts
EYES = {'Ridgeback': [((-.72, .74, 1.29), 1), ((0, .6, .99), 1.05), ((-1.2, .5, .6), .75)], 'Hornet': [((-.68, .68, 1.19), 1), ((0, .61, .94), 1.05), ((-1.2, .5, .5), .75)],
        'Warden': [((-.6, .65, 1.33), 1.3), ((0, .43, 1.53), 1.5), ((-1.1, .4, .6), .9)]}
if __name__ == '__main__':
    for name in ([a for a in sys.argv[1:] if a in GUNS] or GUNS): finish(name, GUNS[name], EYES[name], '-d' in sys.argv)
