# The six Siege weapons, modelled from photos of the real guns they're based on: M4A1 Block II (M4), Remington R4-C, the 2012
# AK-12 prototype, FAMAS F1 (F2), Mossberg 590A1 (M590A1) and a customised Akdal MKA 1919 (TCSG12). No maker's marks or logos.
# Run: python3 tools/models/siege.py [names] [-q]. Outlines are in photo pixels; Px turns them into studs (4.4 studs a metre, large for
# first person like the other guns). Each mesh group that moves (Bolt, Charge, Pump, Mag, Trigger, Shell) is moved by
# GunClient; how far is in Guns/Models. Origin = the firing hand's grip.
import sys
from kit import *
from finish import mat, ART, finish
from guns import mats as basemats, pin, curve, sweep, ext, round4, tmarks, ribs, loop

class Px: # photo pixels -> (z, y)
    def __init__(s, ox, oy, k): s.ox, s.oy, s.k = ox, oy, k
    def z(s, x): return -(x - s.ox) * s.k
    def y(s, y): return (s.oy - y) * s.k
    def __call__(s, *p): return [(s.z(x), s.y(y)) for x, y in p]

def mats():
    M = basemats()
    M.update(
        black=mat('black', '474a4d', .46, .3, .62, 'a4a8aa', bump=.2, bscale=110), # hard-anodised aluminium: fine blasted grain, silver where it's worn
        grey=mat('grey', '5e6266', .42, .6, .6, 'b0b4b6', bump=.1, brush=.5), # parkerised steel
        plast=mat('plast', '444545', .7, 0, .28, '66686a', grain=.09, gscale=130, bump=.6, bscale=125, scratch=.2),
        fde=mat('fde', 'a68f6b', .66, 0, .42, 'd3c19c', grain=.08, gscale=130, bump=.45, bscale=125, scratch=.3),
        fde2=mat('fde2', '846f52', .7, 0, .35, 'b7a27f', grain=.1, gscale=130, bump=.6, bscale=125, scratch=.25),
        worn=mat('worn', '596052', .56, .15, .8, 'a9aca4', camo=['7d7659', '3b4035'], cscale=2.4, grain=.05, bump=.2, scratch=.6),
        olive=mat('olive', '80754f', .55, .15, .65, 'bdb596', bump=.2, scratch=.5),
        taupe=mat('taupe', '5d5a53', .66, .0, .4, '948b7c', grain=.08, bump=.5, bscale=125, scratch=.25),
        magsteel=mat('magsteel', '6a6a65', .42, .55, .65, 'b9b9b2', bump=.12, brush=.3, scratch=.7),
        tape=mat('tape', '94876f', .92, 0, .25, 'b3a78c', grain=.1, bump=.4, weave=34, scratch=0),
        shell=mat('shell', 'a32a22', .5, 0, .25, 'cf6a58', grain=.03, bump=.1),
        glass=mat('glass', '16262b', .12, .3, 0, bump=0, scratch=0, dust=0))
    return M

def oct8(m, z0, z1, y0, w, h, c, bev=.008): # eight-sided tube, z0 is the end nearer the shooter
    sec = [(-w, -h + c), (-w + c, -h), (w - c, -h), (w, -h + c), (w, h - c), (w - c, h), (-w + c, h), (-w, h - c)]
    v = [(x, y0 + y, z0) for x, y in sec] + [(x, y0 + y, z1) for x, y in sec]
    o = fromdata(v, [tuple(range(8)), tuple(range(8, 16))[::-1]] + [((i + 1) % 8, i, 8 + i, 8 + (i + 1) % 8) for i in range(8)], m, False)
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    return bevel(o, bev, 1, 20)
def siderail(m, z0, z1, x, y, w=.10, down=False): # a rail on a side (x) or underneath
    n0 = set(bpy.context.collection.objects); rail(m, z0, z1, 0, w, .095)
    for o in [o for o in bpy.context.collection.objects if o not in n0]:
        if down: o.data.transform(Matrix.Rotation(math.pi, 4, 'Z')); o.data.transform(Matrix.Translation((0, y, 0)))
        else: o.data.transform(Matrix.Rotation(-math.copysign(math.pi / 2, x), 4, 'Z')); o.data.transform(Matrix.Translation((x, y, 0)))
def slots(o, m, zs, x, y, size, rot=(0, 0, 0)):
    for z in zs:
        for s in ((-1, 1) if x else (1,)): cut(o, box(m, size, (s * x, y, z), 0, rot=rot))
def hole(o, m, r, z, y, w=1): cut(o, cyl(m, r, w, (0, y, z), 'x', 14, 0))
def birdcage(m, dark, y, z0, z1, r): # flash hider: prongs round the bore
    L = z0 - z1
    o = lathe(m, [(0, r * .86), (.012, r), (L * .28, r), (L * .31, r * .88), (L * .36, r * .88), (L * .4, r), (L - .01, r), (L, r * .9)], (0, y, z0), n=18, bev=0)
    for i in range(3): cut(o, xf(box(m, (r * 4, r * .42, L * .44), (0, 0, 0), 0), (0, y, z0 - L * .7), (0, 0, 60 * i + 30)))
    lathe(dark, [(0, r * .5), (L * .8, r * .5)], (0, y, z0 - L * .22), n=12)
def holo(m, trim, z, foot): # open square window on a battery box; the glass and reticle are parts in the game. foot = top of the rail
    y = foot
    prism(trim, [(z + .15, y), (z - .15, y), (z - .15, y + .035), (z + .15, y + .035)], .13, bev=.008)
    prism(m, [(z + .16, y + .03), (z - .17, y + .03), (z - .17, y + .085), (z - .13, y + .11), (z + .12, y + .11), (z + .16, y + .09)], .165, bev=.012)
    fr = prism(m, [(z + .10, y + .09), (z - .12, y + .09), (z - .12, y + .30), (z - .105, y + .318), (z + .02, y + .318), (z + .045, y + .30), (z + .06, y + .20), (z + .10, y + .17)], .222, bev=.012)
    cut(fr, box(m, (.172, .185, .8), (0, y + .2025, z), 0))
    for s in (-1, 1):
        for zz, yy, r in ((z + .055, y + .135, .026), (z - .05, y + .125, .022)): lathe(trim, [(0, r), (.01, r), (.012, r * .5)], (s * .108, yy, zz), (0, -90 * s, 0), 12)
    cyl(m, .038, .17, (.02, y + .078, z - .19), 'x', 14, .008); cyl(trim, .03, .02, (.115, y + .078, z - .19), 'x', 12)
    for x in (-.04, .04): cyl(trim, .016, .02, (x, y + .07, z + .165), 'z', 10, .003)
    pin(trim, z + .02, y + .02, .15, .02)
def reddot(m, trim, z, foot): # small tube sight
    y = foot + .155
    prism(trim, [(z + .11, foot), (z - .11, foot), (z - .11, foot + .03), (z - .07, foot + .055), (z + .07, foot + .055), (z + .11, foot + .03)], .12, bev=.008)
    prism(m, [(z + .06, foot + .045), (z - .06, foot + .045), (z - .06, foot + .08), (z + .06, foot + .08)], .07, bev=.006)
    r0, r1 = .112, .092; prof = [(-.15, r0), (-.12, r0), (-.11, r0 - .008), (.11, r0 - .008), (.12, r0), (.16, r0), (.16, r1), (-.15, r1)]
    v, f, n = [], [], 28
    for a in range(n):
        for d, r in prof: v.append((r * math.cos(2 * math.pi * a / n), y + r * math.sin(2 * math.pi * a / n), z - d))
    k = len(prof)
    for a in range(n):
        for i in range(k): b = (a + 1) % n; f.append((a * k + i, b * k + i, b * k + (i + 1) % k, a * k + (i + 1) % k))
    o = fromdata(v, f, m); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    cyl(m, .036, .06, (.115, y, z - .02), 'x', 16, .006); cyl(trim, .03, .02, (.15, y, z - .02), 'x', 14)
    cyl(m, .032, .05, (0, y + .115, z - .02), 'y', 14, .006); pin(trim, z, foot + .03, .14, .02)

# ===== the AR-15 family: receiver, trigger, magazine. A = pixels of the R4 photo =====
A = Px(650, 409, .00185)
def ar(M, up_, lo_, dark, magm, serial='4173', front=1585):
    BR, D, R, W = M['bare'], dark, M['rubber'], M['white']
    up = prism(up_, A((572, 180), (1005, 174), (1005, 292), (985, 292), (975, 280), (790, 276), (610, 264), (572, 247)), .165, bev=.026, seg=3)
    cut(up, box(up_, (.1, A.y(194) - A.y(246), .355), (.10, A.y(220), A.z(884)), 0))
    prism(up_, A((600, 206), (985, 200), (985, 246), (600, 246)), .02, -.083, .009) # the bulge the bolt runs in, left side
    prism(up_, A((602, 212), (765, 212), (775, 225), (765, 243), (602, 243)), .03, .088, .012) # forward assist housing
    lathe(D, [(0, .026), (.03, .026), (.035, .02), (.06, .02)], (.098, A.y(231), A.z(560)), n=14); cyl(D, .031, .025, (.098, A.y(231), A.z(556)), 'z', 14, .006)
    prism(up_, A((735, 190), (786, 190), (786, 226), (752, 230), (730, 214)), .045, .098, .012) # case deflector
    # the port's cover, hanging open
    dc = box(D, (.012, .072, .345), (.106, A.y(268), A.z(884)), .005, rot=(0, 0, 14)); box(D, (.014, .045, .11), (.112, A.y(268), A.z(842)), .004, rot=(0, 0, 14)); box(D, (.014, .045, .11), (.112, A.y(268), A.z(930)), .004, rot=(0, 0, 14))
    cyl(D, .009, .37, (.09, A.y(250), A.z(884)), 'z', 8, 0)
    # lower
    prism(lo_, A((524, 262), (524, 298), (545, 317), (577, 324), (600, 357), (826, 357), (826, 300), (985, 300), (1002, 296), (1002, 276), (985, 281), (790, 276), (612, 268), (598, 262)), .142, bev=.014)
    prism(lo_, A((680, 350), (697, 362), (700, 415), (714, 429), (682, 431)), .10, bev=.008)
    well = prism(lo_, A((830, 298), (986, 298), (986, 392), (822, 422), (820, 370)), .162, bev=.014)
    for s in (-1, 1): sweep(lo_, A((818, 420), (988, 392)), .02, .026, .004).data.transform(Matrix.Translation((s * .083, 0, 0)))
    sweep(lo_, A((818, 420), (988, 392)), .17, .02, .006)
    for s in (-1, 1):
        for y in (330, 345, 360): box(lo_, (.006, .006, .12), (s * .082, A.y(y), A.z(930)), .002, seg=1)
    prism(lo_, A((788, 292), (830, 292), (830, 352), (800, 352), (788, 340)), .02, .078, .008) # fence round the magazine release
    box(D, (.02, .045, .032), (.088, A.y(320), A.z(808)), .006)
    box(D, (.018, .085, .03), (-.08, A.y(300), A.z(800)), .006); prism(D, A((785, 262), (825, 262), (820, 295), (792, 295)), .02, -.084, .007) # bolt catch, left side
    for s in (-1, 1): bolt(BR, (s * .072, A.y(288), A.z(608)), .018); bolt(BR, (s * .084, A.y(285), A.z(990)), .018); bolt(D, (s * .072, A.y(310), A.z(777)), .012); bolt(D, (s * .072, A.y(330), A.z(725)), .012)
    cyl(D, .023, .17, (0, A.y(317), A.z(655)), 'x', 14); box(D, (.016, .02, .075), (-.09, A.y(317), A.z(640)), .005)
    for s in (-1, 1): # safe / fire marks
        pass
    sweep(lo_, curve(A((700, 420), (716, 430), (760, 429), (812, 425), (826, 418)), 4), .05, .016)
    # buffer tube, castle nut
    lathe(D, [(0, .062), (.02, .062), (.022, .05), (.05, .05)], (0, A.y(240), A.z(526)), (0, 180, 0), 20)
    nut = lathe(D, [(0, .066), (.045, .066)], (0, A.y(240), A.z(522) + .045), n=20)
    for i in range(4): cut(nut, xf(box(D, (.3, .022, .03), (0, 0, 0), 0), (0, A.y(240), A.z(522) + .04), (0, 0, 45 * i)))
    # end plate behind the receiver with its sling loop
    prism(D, [(A.z(524), A.y(196)), (A.z(511), A.y(200)), (A.z(511), A.y(285)), (A.z(524), A.y(300))], .115, bev=.006); loop(D, (-.072, A.y(262), A.z(514)), .038, .009, 'x', 1.35)
    ART.line('LR', A((612, 268), (790, 277), (985, 282), (1003, 278)), .007, -.9, None, .06) # seam between the halves
    ART.line('LR', A((1000, 180), (1000, 290)), .007, -.7, None, .06)
    ART.poly('LR', A((845, 305), (972, 305), (972, 382), (838, 404)), -.45, None, .075) # forging recess on the magazine well
    ART.line('L', A((590, 252), (985, 252)), .006, -.4, None, .06); ART.line('LR', A((600, 345), (690, 345), (712, 330), (822, 330)), .006, -.35, None, .06)
    ART.text('L', '5.56x45', A.z(905), A.y(352), .024, -.7, 'a9aca8', .07); ART.text('L', 'SN 0%s' % serial, A.z(905), A.y(372), .018, -.6, '8b8e8b', .07); ART.text('R', serial + '-R', A.z(905), A.y(350), .02, -.6, None, .07)
    ART.text('L', 'SAFE', A.z(622), A.y(302), .014, -.5, 'd8d8d4', .06); ART.text('L', 'SEMI', A.z(655), A.y(285), .013, -.5, 'd8d8d4', .06); ART.text('L', 'AUTO', A.z(692), A.y(302), .014, -.5, 'c2402e', .06)
    for x, y in ((608, 288), (990, 285)): ART.screw('LR', A.z(x), A.y(y), .017, 'slot', 60, .06)
    for x, y in ((777, 310), (725, 330)): ART.ring('LR', A.z(x), A.y(y), .018, .006, -.7, .06)
    ribs(D, 4, (-.0915, A.y(268), A.z(792)), (0, -.010, 0), (.006, .005, .05), .001); tmarks(A.z(front), A.z(572), .08, A.y(177) + .06)
    prism(lo_, A((735, 268), (760, 268), (752, 300), (742, 300)), .012, -.074, .004)
    group('Charge')
    ribs(D, 5, (-.082, A.y(170) + .001, A.z(556) - .006), (0, 0, -.009), (.03, .006, .004), .001); ribs(D, 5, (.082, A.y(170) + .001, A.z(556) - .006), (0, 0, -.009), (.03, .006, .004), .001)
    ch = box(D, (.055, .03, .22), (0, A.y(181), A.z(610)), .006); prism(D, A((550, 170), (578, 170), (578, 190), (556, 190)), .20, bev=.01)
    box(D, (.03, .025, .055), (-.095, A.y(180), A.z(572)), .006)
    group('Bolt')
    lathe(BR, [(0, .042), (.335, .042)], (.03, A.y(220), A.z(884) + .17), n=16)
    box(BR, (.03, .05, .12), (.062, A.y(220), A.z(910)), .008)
    for i in range(5): box(D, (.034, .044, .008), (.062, A.y(220), A.z(845) + i * .018), .002, seg=1)
    group('Trigger'); sweep(D, curve(A((742, 352), (726, 378), (728, 398), (740, 418)), 4), .034, .02)
    group('Mag')
    f = curve(A((980, 380), (980, 470), (995, 570), (1034, 674)), 5); b = curve(A((826, 380), (828, 480), (845, 590), (884, 716)), 5)
    prism(magm, f + b[::-1], .118, bev=.012)
    for s in (-1, 1): # pressed ribs
        for t in (.2, .45, .62, .85): sweep(magm, [(a[0] + (c[0] - a[0]) * t, a[1] + (c[1] - a[1]) * t) for a, c in list(zip(b, f))[1:-1]], .012, .02, .003).data.transform(Matrix.Translation((s * .06, 0, 0)))
    group('Body')

def m4():
    M = mats(); U, F, F2, D, S, R, P = [M[k] for k in ('worn', 'fde', 'fde2', 'black', 'grey', 'rubber', 'plast')]
    ar(M, U, U, D, M['magsteel'])
    B = Px(980, 613.6, .001412) # the M4's own photo
    group('Mag') # cloth tape round the foot and a cord loop to pull it out by
    prism(M['tape'], B((1236, 850), (1425, 795), (1454, 885), (1270, 947)), .148, bev=.012)
    sweep(F, curve(B((1330, 925), (1385, 945), (1392, 1010), (1372, 1050), (1352, 1010), (1356, 935)), 4), .02, .02, .004)
    group('Body')
    g = prism(F, B((845, 490), (872, 540), (1000, 540), (1000, 640), (978, 668), (972, 708), (945, 722), (947, 778), (920, 796), (925, 868), (906, 884), (770, 846), (756, 822), (780, 722), (806, 662), (878, 598), (868, 560)), .135, bev=.028, seg=2)
    for s in (-1, 1):
        for y, x in ((675, 930), (742, 895), (812, 870)): box(F2, (.012, .038, .105), (s * .066, B.y(y), B.z(x)), .012, rot=(6, 0, 0))
        ART.dots('LR', B((855, 640), (965, 655), (900, 860), (775, 830)), .016, .005, .5, .04)
        bolt(D, (s * .06, B.y(868), B.z(888)), .01); bolt(D, (s * .06, B.y(824), B.z(766)), .01)
    # stock on its tube
    lathe(S, [(0, .05), (.33, .05)], (0, A.y(240), B.z(612) - 0.0 + .02), n=20); 
    st = ext(F, round4(.082, B.y(472), B.y(338), .068, .022), B.z(612), B.z(90), .008)
    ext(F2, round4(.086, B.y(474), B.y(336), .07, .024), B.z(612), B.z(592), .005); ribs(F2, 8, (0, B.y(338) + .001, B.z(300)), (0, 0, .034), (.06, .009, .015), .002)
    ART.line('LR', [(B.z(585), B.y(360)), (B.z(120), B.y(360))], .007, -.5, None, .05); ART.line('LR', [(B.z(585), B.y(452)), (B.z(120), B.y(452))], .007, -.5, None, .05)
    ART.line('T', [(B.z(470), 0), (B.z(400), 0)], .02, -.8, None, .3)
    for i in range(5):
        for y in (393, 418): slots(st, F2, [B.z(145 + i * 92)], .084, B.y(y), (.03, .016, .11))
    lo = prism(P, B((92, 465), (505, 465), (498, 520), (330, 530), (95, 628)), .10, bev=.012); cut(lo, box(P, (.3, .02, .11), (0, B.y(482), B.z(155)), 0))
    prism(F2, B((86, 625), (320, 530), (300, 556), (195, 600), (112, 705), (100, 735), (86, 735)), .10, bev=.012)
    prism(F2, B((270, 636), (285, 588), (355, 500), (485, 498), (500, 514), (497, 540), (395, 540)), .075, bev=.01); cyl(D, .022, .05, (0, B.y(552), B.z(427)), 'y', 12)
    prism(R, B((74, 344), (90, 338), (94, 735), (80, 735)), .15, bev=.008)
    sweep(D, curve(B((120, 700), (150, 712), (165, 742), (140, 735), (118, 706)), 3), .02, .014, .002)
    # railed handguard: four rails, holes along the shoulders, ladder covers, a laser box near the front
    z0, z1 = A.z(1012), A.z(1585); y0 = A.y(235); h = .092
    hg = oct8(D, z0, z1, y0, h, h, .026)
    for i in range(9):
        for s in (-1, 1): cut(hg, xf(cyl(D, .016, .06, (0, 0, 0), 'x', 10, 0), (s * .078, y0 + .078, z0 - .09 - i * .11), (0, 0, 45 * s)))
    for s in (-1, 1): siderail(D, z1 + .02, z0 - .02, s * h, y0, .10)
    siderail(D, z1 + .02, z0 - .02, 0, y0 - h, .10, True)
    box(D, (.215, .19, .05), (0, y0, z0 - .03), .012)
    for s in (-1, 1):
        for yy in (-.06, .06): bolt(S, (s * .108, y0 + yy, z0 - .03), .014)
        box(F2, (.05, .118, .42), (s * (h + .032), y0, z0 - .33), .016)
        for i in range(5): box(D, (.006, .10, .012), (s * (h + .058), y0, z0 - .17 - i * .08), .002, seg=1)
    ART.text('L', 'CLASS 1', z1 + .18, y0 + h + .10, .016, -.4, '3a352c', .07)
    lb = box(F, (.15, .11, .20), (0, y0 + h + .10, z1 + .16), .012); box(F2, (.156, .05, .10), (0, y0 + h + .09, z1 + .18), .006) # laser box on top, well below the sight line
    for x in (-.04, .035): cyl(D, .024, .03, (x, y0 + h + .11, z1 + .055), 'z', 12); cyl(M['glass'], .016, .006, (x, y0 + h + .11, z1 + .038), 'z', 10, 0)
    cyl(F2, .024, .02, (.045, y0 + h + .162, z1 + .13), 'y', 12)
    # upright foregrip
    z = z0 - .34; prism(F2, [(z + .10, y0 - h - .02), (z - .10, y0 - h - .02), (z - .09, y0 - h - .07), (z - .05, y0 - h - .10), (z + .05, y0 - h - .10), (z + .09, y0 - h - .07)], .12, bev=.012)
    lathe(F2, [(0, .055), (.04, .058), (.20, .06)] + [q for i in range(5) for q in ((.21 + i * .028, .054), (.222 + i * .028, .062), (.232 + i * .028, .062))] + [(.37, .06), (.385, .05)], (0, y0 - h - .08, z), (-90, 0, 0), 18)
    # barrel
    lathe(S, [(0, .042), (.36, .042), (.37, .036), (.40, .036)], (0, y0, z1 + .02), n=18); birdcage(D, R, y0, z1 - .34, z1 - .55, .046)
    rail(D, z1 + .02, A.z(572), A.y(177), .125, .08)
    holo(F, D, -.36, A.y(177) + .06)

def r4c():
    M = mats(); U, D, S, R, P = [M[k] for k in ('black', 'black', 'grey', 'rubber', 'plast')]
    ar(M, U, U, D, M['grey'], '0925', 1425)
    B = Px(675, 199.5, .0018)
    g = prism(P, B((612, 108), (648, 146), (758, 148), (752, 205), (724, 222), (680, 345), (668, 366), (644, 358), (560, 322), (572, 296), (640, 200), (650, 172)), .14, bev=.026, seg=2)
    for s in (-1, 1):
        o = prism(R, B((655, 205), (712, 212), (668, 338), (585, 312)), .012, s * .068, .006, 1)
    for i in range(12): box(R, (.07, .012, .008), (0, B.y(236 + i * 9), B.z(719 - i * 3.6) - .004), .002, rot=(-20, 0, 0), seg=1)
    ART.dots('LR', B((655, 205), (712, 212), (668, 338), (585, 312)), .015, .0045, .7, .05)
    # skeleton stock
    ext(P, round4(.078, B.y(98), B.y(-14), .062, .03), B.z(412), B.z(34), .008); ribs(R, 7, (0, B.y(-14) + .001, B.z(230)), (0, 0, .036), (.055, .008, .016), .002)
    ART.line('LR', B((400, 92), (285, 92), (140, 190)), .007, -.6, None, .04); ART.dots('LR', B((205, 14), (380, 14), (380, 40), (205, 40)), .016, .005, .5, .05)
    st = prism(P, B((32, -12), (395, -6), (416, 10), (416, 104), (392, 110), (280, 168), (138, 266), (128, 291), (54, 291), (46, 240), (20, 40)), .135, bev=.028, seg=3)
    cut(st, prism(P, B((118, 78), (262, 84), (252, 112), (128, 224), (108, 214)), .5, bev=0))
    cut(st, prism(P, B((180, 212), (262, 150), (268, 160), (190, 220)), .5, bev=0))
    for s in (-1, 1): prism(R, B((72, 46), (165, 46), (178, 58), (72, 58)), .01, s * .066, .003, 1); prism(S, B((205, 48), (350, 48), (350, 54), (205, 54)), .008, s * .067, .002, 1)
    prism(P, B((158, 116), (236, 74), (290, 78), (288, 98), (175, 122)), .06, bev=.01)
    prism(R, B((14, -8), (36, -14), (62, 291), (46, 294), (12, 60)), .14, bev=.012)
    lathe(S, [(0, .05), (.40, .05)], (0, A.y(240), B.z(400)), n=20)
    for i in range(6): cyl(D, .056, .012, (0, A.y(240), B.z(585) + .03 + i * .018), 'z', 18, .003)
    # modular handguard: round-shouldered, slotted, rail sections on the sides and underneath
    z0, z1 = A.z(1012), A.z(1425); y0 = A.y(235); w, h = .098, .094
    hg = oct8(P, z0, z1, y0, w, h, .045)
    for i in range(6): slots(hg, P, [z0 - .10 - i * .115], .085, y0 + .07, (.10, .035, .07), (0, 0, 0))
    for i in range(3): slots(hg, P, [z0 - .27 - i * .16], 0, y0 - h, (.05, .05, .11)); slots(hg, P, [z0 - .30 - i * .16], .085, y0 - .068, (.08, .03, .10))
    box(R, (.13, .13, z0 - z1 - .06), (0, y0, (z0 + z1) / 2), .02)
    for s in (-1, 1):
        for i in range(7): prism(D, [(z0 - .06 - i * .024, y0 - .025), (z0 - .072 - i * .024, y0 - .025), (z0 - .092 - i * .024, y0 + .03), (z0 - .08 - i * .024, y0 + .03)], .008, s * w, .002, 1)
        cyl(R, .02, .006, (s * w, y0, z0 - .27), 'x', 12); ART.line('LR', [(z0 - .03, y0 + .035), (z1 + .03, y0 + .035)], .006, -.5, None, .08);  siderail(D, z1 + .02, z1 + .42, s * w, y0, .085)
        bolt(S, (s * (w + .03), y0, z1 + .22), .014)
    siderail(D, z1 + .02, z1 + .30, 0, y0 - h, .09, True)
    box(D, (.20, .175, .03), (0, y0, z0 - .01), .01); box(D, (.19, .18, .02), (0, y0, z1 + .01), .008)
    lathe(S, [(0, .036), (.10, .036)], (0, y0, z1 + .02), n=18)
    for i in range(3): cyl(D, .044, .012, (0, y0, z1 - .055 - i * .02), 'z', 18, .003)
    birdcage(D, R, y0, z1 - .11, z1 - .31, .045)
    rail(D, z1 + .01, A.z(572), A.y(177), .125, .08)
    top = A.y(177) + .06
    # folded iron sights at both ends of the rail
    for z, s in ((A.z(605), 1), (z1 + .12, -1)):
        prism(D, [(z - .07, top), (z + .07, top), (z + .07, top + .03), (z + .02, top + .045), (z - .07, top + .035)], .09, bev=.007); cyl(S, .016, .13, (0, top + .022, z + .03 * s), 'x', 10)
    holo(P, D, -.36, top)

def ak12():
    M = mats(); U, S, R, P, BR, W = [M[k] for k in ('black', 'grey', 'rubber', 'plast', 'bare', 'white')]
    A = Px(544, 456, .002763)
    # receiver: a pressed box with a hinged cover that carries the rail
    lo = prism(U, A((442, 352), (862, 350), (882, 366), (882, 386), (856, 407), (700, 414), (455, 417), (438, 400)), .175, bev=.012)
    co = prism(U, A((446, 356), (474, 296), (600, 296), (985, 293), (985, 307), (862, 320), (862, 352)), .155, bev=.022)
    cut(co, box(U, (.08, .088, .39), (.085, A.y(333), A.z(785)), 0)); cut(co, box(U, (.06, .03, .36), (-.08, A.y(330), A.z(790)), 0))
    for s in (-1, 1): # pressed dimple, selector plate and lever, rivets
        o = prism(S, A((722, 386), (766, 386), (772, 394), (766, 402), (722, 402), (716, 394)), .008, s * .088, .003, 1)
        prism(U, A((462, 352), (590, 352), (530, 408), (500, 408)), .012, s * .09, .005, 1); prism(R, A((478, 360), (572, 360), (526, 400), (506, 400)), .006, s * .095, .002, 1)
        prism(S, A((520, 408), (536, 412), (570, 362), (558, 354)), .014, s * .1, .005, 1); bolt(S, (s * .102, A.y(371), A.z(556)), .022)
        for i, (x, y) in enumerate(((538, 354), (550, 346), (563, 346), (576, 354))): box(W if i else M['red'], (.003, .014, .008 if 0 < i < 3 else .02), (s * .0895, A.y(y) - .012, A.z(x)), 0)
        for x, y in ((595, 408), (637, 408), (663, 396), (458, 380), (840, 366), (683, 385)): bolt(BR, (s * .088, A.y(y), A.z(x)), .013)
        cyl(S, .026, .012, (s * .09, A.y(392), A.z(785)), 'x', 14)
    pin(S, A.z(862), A.y(312), .17, .016)
    ART.line('LR', A((448, 355), (862, 353)), .007, -.9, None, .06); ART.line('LR', A((486, 305), (850, 303)), .007, .5, None, .05); ART.line('LR', A((492, 325), (640, 325), (655, 340), (690, 340)), .009, -.5, None, .05)
    ART.text('L', 'AK-12', A.z(610), A.y(315), .032, -.7, 'a9aca8', .05); ART.text('L', '5.45x39', A.z(610), A.y(335), .018, -.6, '8b8e8b', .05); ART.text('L', 'A 380', A.z(690), A.y(372), .02, -.7, 'b9bbb8', .07)
    ART.poly('LR', A((600, 374), (650, 374), (650, 392), (600, 392)), -.3, None, .07); ART.line('LR', A((700, 408), (855, 401)), .006, -.4, None, .07)
    for x, y in ((595, 408), (637, 408), (663, 396), (458, 380), (840, 366), (683, 385)): ART.ring('LR', A.z(x), A.y(y), .017, .006, -.6, .07)
    box(S, (.10, .11, .02), (0, A.y(334), A.z(458)), .008, rot=(-24, 0, 0)); cyl(BR, .024, .03, (0, A.y(326), A.z(452)), 'z', 14, .005); ribs(R, 4, (0, A.y(345) - .012, A.z(444) + .0), (0, -.011, .0), (.06, .005, .012), .001) # catch at the back of the cover
    cyl(S, .030, .16, (-.055, A.y(376), A.z(441)), 'y', 14, .005); cyl(BR, .018, .175, (-.055, A.y(376), A.z(441)), 'y', 12, .003) # stock hinge
    loop(S, (-.095, A.y(385), A.z(452)), .038, .009, 'x', 1.3); tmarks(A.z(1145), A.z(476), .08, A.y(296) + .06)
    # trigger guard, magazine catch
    sweep(U, curve(A((575, 414), (577, 462), (590, 470), (640, 472), (655, 466), (658, 414)), 4), .055, .016)
    prism(U, A((655, 416), (688, 416), (684, 462), (662, 464), (654, 440)), .06, bev=.008)
    # pistol grip with finger grooves
    prism(P, A((456, 418), (578, 418), (578, 466), (556, 482), (546, 506), (552, 520), (533, 536), (538, 556), (528, 572), (532, 592), (520, 597), (452, 582), (444, 562), (474, 512), (497, 456), (478, 430)), .148, bev=.032, seg=2)
    for s in (-1, 1):
        ART.dots('LR', A((505, 450), (548, 452), (545, 490), (520, 585), (456, 572), (482, 512)), .016, .005, .6, .04)
    # stock: tube, sliding body, cheek piece
    prism(U, A((325, 348), (446, 348), (446, 404), (325, 404)), .115, bev=.028, seg=3); pin(S, A.z(420), A.y(380), .118, .022)
    st = prism(P, A((66, 342), (130, 340), (152, 392), (335, 404), (335, 414), (250, 424), (188, 424), (158, 508), (150, 512), (84, 518), (70, 430)), .13, bev=.018, seg=2)
    cut(st, prism(P, A((152, 434), (163, 436), (146, 490), (132, 486)), .5, bev=0))
    prism(P, A((128, 330), (134, 324), (326, 323), (340, 344), (294, 397), (150, 397), (128, 365)), .155, bev=.05, seg=4)
    ART.line('LR', A((150, 380), (296, 380), (325, 350)), .007, -.6, None, .04); ART.dots('LR', A((160, 336), (315, 336), (285, 368), (160, 368)), .016, .005, .5, .04); ribs(R, 6, (0, A.y(324) + .001, A.z(200)), (0, 0, -.045), (.07, .008, .02), .002)
    for s in (-1, 1): ART.screw('LR', A.z(100), A.y(362), .02, 'hex', 0, .04); cyl(R, .026, .012, (s * .064, A.y(415), A.z(300)), 'x', 14, .003)
    prism(R, A((60, 342), (72, 340), (92, 518), (80, 520), (64, 430)), .135, bev=.012)
    for i in range(7): box(R, (.12, .012, .012), (0, A.y(362 + i * 20), A.z(62 + max(0, i - 2) * 3.2)), .003, seg=1)
    # handguard with grooves and rails under and beside it
    hg = prism(P, A((858, 326), (1030, 324), (1190, 332), (1190, 396), (1035, 405), (858, 405)), .19, bev=.024, seg=2)
    for s in (-1, 1):
        for i in range(4): slots(hg, P, [A.z(965)], .096, A.y(352 + i * 11), (.02, .012, .30 - i * .025))
    siderail(U, A.z(1180), A.z(905), 0, A.y(404), .10, True)
    for s in (-1, 1): siderail(U, A.z(1185), A.z(1045), s * .094, A.y(364), .085)
    prism(P, A((985, 298), (1190, 302), (1190, 330), (985, 326)), .125, bev=.014)
    # gas tube and block, barrel, front sight, brake
    y0 = A.y(375); lathe(S, [(0, .028), (.24, .028)], (0, A.y(326), A.z(1185)), n=14)
    prism(U, A((1246, 318), (1274, 318), (1282, 345), (1300, 360), (1300, 388), (1246, 388)), .075, bev=.012)
    lathe(S, [(0, .036), (.58, .036), (.60, .033), (.98, .033)], (0, y0, A.z(1180)), n=18)
    ft = prism(U, A((1392, 392), (1396, 330), (1402, 300), (1430, 300), (1434, 330), (1432, 392)), .07, bev=.01); cut(ft, prism(U, A((1405, 350), (1408, 312), (1422, 312), (1424, 350)), .5, bev=0))
    br = lathe(U, [(0, .040), (.02, .046), (.17, .046), (.19, .040)], (0, y0, A.z(1498)), n=18)
    for i in range(3): cut(br, box(U, (.2, .032, .026), (0, y0 + .01, A.z(1520) - i * .045), 0, rot=(0, 0, 0)))
    lathe(R, [(0, .022), (.004, .022)], (0, y0, A.z(1498) - .188), n=12)
    # rail; rear sight folded at its back end
    rail(U, A.z(1145), A.z(476), A.y(296), .125, .08); top = A.y(296) + .06
    prism(U, [(A.z(478), top), (A.z(560), top), (A.z(560), top + .02), (A.z(490), top + .045), (A.z(478), top + .04)], .085, bev=.007); cyl(S, .018, .13, (0, top + .02, A.z(530)), 'x', 10)
    reddot(P, S, -.42, top)
    group('Bolt') # carrier behind the port, and the handle on the left
    box(BR, (.13, .07, .37), (.008, A.y(333), A.z(785)), .014); box(S, (.134, .02, .25), (.008, A.y(322), A.z(785)), .004)
    cyl(S, .02, .12, (-.10, A.y(329), A.z(846)), 'x', 12, .006); cyl(U, .028, .05, (-.155, A.y(329), A.z(846)), 'x', 14, .008)
    group('Trigger'); sweep(S, curve(A((606, 414), (598, 436), (604, 454), (616, 466)), 4), .034, .02)
    group('Mag')
    f = curve(A((800, 398), (803, 470), (828, 555), (884, 640)), 5); b = curve(A((698, 398), (702, 480), (735, 590), (790, 684)), 5)
    prism(P, f + b[::-1], .13, bev=.016)
    for s in (-1, 1):
        for k in range(5): # short ribs along the front edge
            i = 4 + k * 2; q, e = f[i], b[i]; a = [(q[0] + (e[0] - q[0]) * t, q[1] + (e[1] - q[1]) * t) for t in (.03, .28)]; sweep(P, a, .012, .024, .003).data.transform(Matrix.Translation((s * .066, 0, 0)))
        sweep(P, [(q[0] + (e[0] - q[0]) * .36, q[1] + (e[1] - q[1]) * .36) for q, e in list(zip(f, b))[2:-1]], .010, .014, .003).data.transform(Matrix.Translation((s * .066, 0, 0)))
    sweep(U, A((782, 694), (890, 646)), .145, .035, .008)

def f2():
    M = mats(); U, S, R, P, BR, D = [M[k] for k in ('black', 'grey', 'rubber', 'plast', 'bare', 'dark')]
    A = Px(743, 326, .00208)
    # butt and body
    bd = prism(P, A((22, 140), (28, 122), (205, 114), (236, 150), (548, 149), (582, 205), (652, 256), (604, 260), (556, 296), (534, 340), (538, 378), (516, 378), (500, 352), (350, 300), (330, 306), (125, 370), (32, 375), (8, 338), (4, 215)), .20, bev=.032, seg=3)
    cut(bd, box(P, (.06, .075, .42), (.095, A.y(184), A.z(428)), 0))
    prism(R, A((-2, 215), (18, 140), (52, 136), (74, 190), (78, 290), (66, 300), (66, 374), (30, 377), (2, 340)), .212, bev=.02, seg=2)
    for i in range(6): box(R, (.17, .014, .014), (0, A.y(235 + i * 20), A.z(-1 + i * .6)), .004, seg=1)
    prism(P, A((58, 118), (205, 112), (236, 150), (90, 152)), .17, bev=.045, seg=3) # cheek rest
    ART.line('LR', A((85, 158), (540, 158)), .007, -.7, None, .06); ART.line('LR', A((90, 300), (330, 296)), .007, -.5, None, .06); ART.dots('LR', A((95, 172), (300, 172), (300, 280), (95, 300)), .018, .005, .5, .06)
    ART.text('R', 'F2 5.56', A.z(330), A.y(285), .022, -.6, None, .06); ribs(R, 6, (0, A.y(116) + .002, A.z(90)), (0, 0, -.036), (.07, .008, .016), .002)
    ART.line('LR', A((560, 215), (640, 256)), .007, -.5, None, .06); cyl(S, .03, .015, (-.10, A.y(222), A.z(300)), 'x', 14, .004); ART.screw('LR', A.z(300), A.y(222), .025, 'slot', 30, .09)
    for s in (-1, 1):
        for x, y in ((130, 134), (196, 142)): bolt(BR, (s * .084, A.y(y), A.z(x)), .012)
        prism(P, A((365, 262), (460, 246), (482, 214), (552, 206), (562, 250), (540, 285), (500, 292), (470, 276), (365, 276)), .016, s * .102, .008, 1); bolt(S, (s * .112, A.y(255), A.z(508)), .03); bolt(R, (s * .118, A.y(255), A.z(508)), .012)
        prism(P, A((125, 368), (205, 300), (278, 300), (290, 310), (150, 360)), .016, s * .1, .006, 1)
        box(R, (.008, .008, .85), (s * .101, A.y(206), A.z(330)), .002, seg=1)
    cyl(R, .032, .06, (0, A.y(345), A.z(237)), 'z', 12) # sling button
    mw = prism(S, A((352, 276), (494, 276), (502, 355), (478, 356), (396, 301), (352, 301)), .19, bev=.01)
    # upper: the long carrying handle over an open channel, lower half wider
    hd = prism(U, A((566, 206), (560, 146), (570, 128), (573, 62), (586, 18), (606, 6), (1272, 10), (1296, 26), (1303, 60), (1303, 132), (1292, 206)), .118, bev=.032, seg=3)
    cut(hd, prism(U, A((642, 142), (648, 80), (672, 56), (700, 52), (1188, 46), (1222, 60), (1238, 106), (1236, 142)), .5, bev=0))
    prism(U, A((560, 206), (566, 158), (600, 150), (900, 152), (1250, 148), (1294, 160), (1292, 206)), .185, bev=.02, seg=2)
    cut(hd, box(U, (.046, .03, 1.30), (0, A.y(8), A.z(960)), 0)); box(R, (.05, .02, 1.28), (0, A.y(22), A.z(960)), .002, seg=1) # sighting channel along the top
    box(S, (.085, .05, .03), (0, A.y(60), A.z(570) + .004), .008); cyl(BR, .016, .02, (0, A.y(60), A.z(570) + .02), 'z', 12, .003); prism(U, [(A.z(571), A.y(150)), (A.z(571), A.y(90)), (A.z(563), A.y(86)), (A.z(555), A.y(150))], .075, bev=.008) # rear end of the handle
    ART.line('LR', A((590, 200), (590, 40), (612, 22), (1262, 26), (1285, 45), (1288, 140)), .007, -.5, None, .04); ART.line('LR', A((566, 200), (1290, 200)), .007, -.8, None, .06)
    ART.line('LR', A((600, 172), (1282, 170)), .006, -.4, None, .07); ART.text('L', 'F2', A.z(1262), A.y(120), .03, -.7, 'a9aca8', .04); ART.text('L', '5.56  F2-06618', A.z(1000), A.y(30), .02, -.7, '9b9e9a', .04)
    for s in (-1, 1):
        bolt(S, (s * .062, A.y(136), A.z(618)), .034); bolt(R, (s * .068, A.y(136), A.z(618)), .014); bolt(S, (s * .062, A.y(72), A.z(1284)), .024)
        # bipod folded along the side
        lathe(S, [(0, .02), (.98, .017), (1.06, .024), (1.16, .024)], (s * .108, A.y(150), A.z(672)), n=10)
        prism(P, A((636, 118), (660, 112), (666, 150), (692, 146), (692, 162), (664, 166), (656, 184), (638, 180)), .035, s * .108, .008, 1)
        cyl(S, .046, .035, (s * .112, A.y(148), A.z(1213)), 'x', 18, .008); cyl(R, .018, .045, (s * .112, A.y(148), A.z(1213)), 'x', 12)
    # handguard with its finger scallops
    lo = prism(P, A((560, 204), (1294, 200), (1288, 238), (1276, 260), (1250, 264), (930, 270), (705, 276), (650, 254), (590, 250)), .17, bev=.022, seg=2)
    for x in (940, 1008, 1080, 1150, 1216):
        for s in (-1, 1): cut(lo, xf(lathe(P, [(-.12, .0), (0, .05), (.02, .05)], n=12), (s * .088, A.y(266), A.z(x)), (-90, 0, 0)))
    for s in (-1, 1): bolt(S, (s * .085, A.y(236), A.z(1050)), .03); bolt(P, (s * .086, A.y(256), A.z(900)), .015)
    # grip
    prism(P, A((690, 268), (768, 268), (770, 318), (786, 334), (766, 356), (744, 368), (760, 394), (736, 420), (724, 434), (744, 438), (722, 470), (718, 492), (706, 493), (640, 472), (633, 420), (650, 352), (692, 312)), .14, bev=.03, seg=2)
    ART.dots('LR', A((705, 330), (752, 330), (742, 400), (712, 482), (648, 466), (642, 420), (660, 355)), .016, .005, .6, .04)
    sweep(U, curve(A((770, 278), (786, 300), (786, 334), (822, 344), (880, 352), (904, 338), (906, 300), (888, 274)), 4), .05, .014)
    sweep(S, A((880, 272), (876, 294), (882, 314)), .03, .018, .004) # safety in front of the trigger
    prism(S, A((1040, 100), (1062, 96), (1066, 104), (1204, 100), (1206, 112), (1080, 114), (1076, 138), (1042, 138)), .05, bev=.006) # grenade sight folded in the channel
    # barrel
    y0 = A.y(188)
    prof = [(0, .034)]
    for i in range(10): prof += [(.02 + i * .038, .034), (.026 + i * .038, .028), (.042 + i * .038, .028), (.048 + i * .038, .034)]
    lathe(S, prof + [(.43, .034)], (0, y0, A.z(1290)), n=18)
    lathe(D, [(0, .046), (.045, .046), (.05, .056), (.075, .056), (.08, .046)], (0, y0, A.z(1376)), n=18); cyl(D, .018, .05, (0, y0 + .055, A.z(1394)), 'y', 10)
    birdcage(D, R, y0, A.z(1496), A.z(1600), .047)
    # red dot on the handle
    prism(D, A((850, 8), (1130, 8), (1130, 2), (850, 2)), .08, bev=.004); rail(D, A.z(1125), A.z(855), A.y(4), .115, .08); reddot(P, S, A.z(985), A.y(4) + .06)
    group('Bolt'); box(BR, (.10, .066, .40), (.045, A.y(184), A.z(428)), .014); box(D, (.104, .012, .22), (.045, A.y(192), A.z(410)), .003); bolt(S, (.096, A.y(190), A.z(350)), .014)
    group('Charge') # hook inside the handle
    prism(D, A((924, 138), (928, 100), (944, 72), (962, 60), (950, 84), (946, 112), (958, 120), (1012, 124), (1012, 138)), .055, bev=.006)
    group('Trigger'); sweep(D, curve(A((832, 268), (828, 296), (834, 318), (846, 332)), 4), .034, .02)
    group('Mag')
    f = curve(A((497, 290), (497, 430), (498, 536)), 5); b = curve(A((370, 270), (373, 420), (384, 562)), 5)
    prism(M['magsteel'], f + b[::-1], .115, bev=.012)
    for s in (-1, 1):
        for t in (.22, .42, .74): sweep(M['magsteel'], [(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t) for p, q in list(zip(b, f))[2:-1]], .012, .018, .003).data.transform(Matrix.Translation((s * .058, 0, 0)))
    sweep(S, A((380, 566), (500, 538)), .13, .02, .005)

def m590():
    M = mats(); U, S, R, P, BR, D = [M[k] for k in ('black', 'grey', 'rubber', 'plast', 'bare', 'dark')]
    A = Px(510, 155, .00285)
    rc = prism(U, A((498, 128), (499, 74), (540, 52), (600, 40), (806, 42), (806, 130), (640, 131), (540, 130)), .20, bev=.03, seg=3)
    cut(rc, box(U, (.12, .09, .32), (.10, A.y(66), A.z(720)), 0)); cut(rc, box(U, (.135, .12, .42), (0, A.y(130), A.z(728)), 0))
    box(R, (.13, .02, .42), (0, A.y(112), A.z(728)), .004) # up into the loading port
    for s in (-1, 1):
        for x, y in ((560, 76), (688, 107), (522, 112)): bolt(D, (s * .1, A.y(y), A.z(x)), .014)
    prism(D, A((520, 60), (548, 47), (552, 53), (524, 66)), .05, bev=.008) # safety on the tang
    ART.line('LR', A((512, 80), (604, 48), (800, 50), (800, 122), (512, 122)), .006, -.4, None, .07, True)
    ART.text('L', 'M590A1', A.z(700), A.y(72), .036, -.8, 'a9aca8', .07); ART.text('L', '12 GA', A.z(700), A.y(90), .022, -.6, '8b8e8b', .07); ART.text('R', 'V 0590173', A.z(600), A.y(100), .02, -.6, None, .07); ART.line('LR', A((530, 125), (806, 125)), .007, -.6, None, .06)
    for x, y in ((560, 76), (688, 107), (522, 112)): ART.ring('LR', A.z(x), A.y(y), .019, .006, -.7, .07)
    ribs(R, 5, (0, A.y(52) + .022, A.z(530)), (0, .006, -.016), (.04, .008, .007), .002); cyl(M['red'], .010, .004, (0, A.y(47) + .003, A.z(562)), 'y', 10, 0)
    # trigger housing and guard
    prism(D, A((535, 126), (645, 126), (640, 134), (540, 134)), .10, bev=.006)
    sweep(D, curve(A((546, 130), (549, 152), (560, 170), (590, 173), (616, 167), (628, 148), (640, 131)), 4), .06, .018)
    # stock with two spare shells in its side
    st = prism(P, A((20, 133), (60, 124), (200, 110), (352, 99), (392, 108), (424, 100), (500, 73), (500, 130), (470, 144), (428, 184), (411, 228), (386, 222), (335, 208), (72, 314), (42, 326)), .165, bev=.06, seg=3)
    for s in (-1, 1):
        cut(st, xf(box(P, (.07, .085, .36), (0, 0, 0), .0), (s * .085, A.y(137), A.z(262)), (14, 0, 0)))
        xf(lathe(M['shell'], [(0, .034), (.21, .034), (.215, .028)], n=14), (s * .052, A.y(141), A.z(228)), (14, 0, 0)); xf(lathe(M['brass'], [(0, .037), (.008, .037), (.012, .035), (.05, .035)], n=14), (s * .052, A.y(144), A.z(213)), (14, 0, 0))
    prism(R, A((12, 133), (46, 126), (66, 316), (38, 328), (24, 300)), .17, bev=.02, seg=2)
    ART.dots('LR', A((395, 118), (480, 95), (485, 125), (440, 165), (410, 205), (385, 200)), .017, .005, .7, .04); ART.line('LR', A((62, 135), (82, 300)), .007, -.6, None, .04)
    loop(S, (0, A.y(300), A.z(120)), .04, .009, 'x'); box(S, (.05, .02, .06), (0, A.y(292), A.z(120)), .005)
    tmarks(A.z(808), A.z(608), .08, A.y(38) + .06); ART.text('L', '12 GA 3 IN', A.z(860), A.y(62), .022, -.6, '8b8e8b')
    # barrel over the tube
    yb, yt = A.y(62), A.y(107)
    lathe(U, [(0, .056), (.10, .05), (2.215, .048), (2.23, .045)], (0, yb, A.z(806)), n=22); lathe(R, [(0, .036), (.004, .036)], (0, yb, A.z(806) - 2.229), n=16)
    lathe(S, [(0, .044), (2.0, .044)], (0, yt, A.z(806)), n=18)
    lathe(U, [(0, .05), (.02, .055), (.13, .055), (.15, .046), (.165, .03), (.20, .03)], (0, yt, A.z(1515)), n=18)
    for x, w in ((1384, .085), (1530, .06)): # clamps joining the two
        box(U, (.10, .10, w), (0, (yb + yt) / 2, A.z(x)), .012); cyl(U, .062, w, (0, yb, A.z(x)), 'z', 18, .006); cyl(U, .058, w, (0, yt, A.z(x)), 'z', 18, .006)
    prism(U, A((1368, 122), (1402, 122), (1398, 136), (1392, 148), (1376, 146), (1366, 134)), .055, bev=.006) # bayonet lug
    for s in (-1, 1): bolt(BR, (s * .06, (yb + yt) / 2, A.z(1384)), .018)
    # sights: a ghost ring on the rail, a winged ramp at the muzzle. Both line up at y = .42
    rail(U, A.z(808), A.z(608), A.y(38), .12, .08)
    z, top = A.z(622), A.y(38) + .06; box(U, (.11, .025, .13), (0, top + .01, z), .006)
    ring = lathe(U, [(-.012, .034), (.012, .034)], (0, .435, z), n=20, bev=.003); cut(ring, cyl(U, .020, .3, (0, .435, z), 'z', 18, 0))
    box(U, (.022, .03, .024), (0, .398, z), .003)
    for s in (-1, 1): prism(U, [(z + .04, top + .015), (z - .04, top + .015), (z - .03, .47), (z + .02, .47)], .014, s * .05, .004, 1)
    prism(U, A((1500, 48), (1506, 40), (1552, 34), (1588, 38), (1590, 48)), .07, bev=.006)
    zf = A.z(1572); prism(U, [(zf + .03, .33), (zf - .02, .33), (zf - .012, .435), (zf + .006, .435)], .016, bev=.002); lathe(M['white'], [(0, .007), (.003, .007)], (0, .428, zf + .012), (0, 180, 0), 8)
    for s in (-1, 1): prism(U, [(zf + .09, .33), (zf - .03, .33), (zf - .03, .455), (zf + .0, .455)], .012, s * .036, .004, 1)
    group('Bolt'); box(BR, (.12, .072, .335), (.022, A.y(66), A.z(720)), .02); box(D, (.124, .012, .16), (.022, A.y(60), A.z(735)), .003)
    group('Pump')
    fo = prism(P, A((966, 96), (990, 86), (1050, 83), (1240, 80), (1262, 84), (1278, 94), (1278, 130), (1258, 137), (985, 138), (966, 126)), .185, bev=.035, seg=3)
    for i in range(10): box(R, (.192, .11, .012), (0, A.y(110), A.z(1022 + i * 12)), .004, seg=1)
    for s in (-1, 1): siderail(U, A.z(1240), A.z(1152), s * .088, A.y(96), .075); box(S, (.012, .03, .56), (s * .06, A.y(97), A.z(885)), .002, seg=1)
    siderail(U, A.z(1250), A.z(988), 0, A.y(136), .10, True)
    group('Trigger'); sweep(S, curve(A((575, 128), (564, 142), (564, 152), (574, 163)), 4), .034, .02)
    group('Shell'); lathe(M['shell'], [(0, .044), (.27, .044), (.285, .036)], (0, 0, .15), n=16); lathe(M['brass'], [(0, .049), (.01, .049), (.014, .046), (.075, .046)], (0, 0, .165), n=16)

def tcsg():
    M = mats(); O, T, D, S, R, BR, P = [M[k] for k in ('olive', 'taupe', 'black', 'grey', 'rubber', 'bare', 'plast')]
    A = Px(742, 403, .0023)
    up = prism(O, A((648, 188), (690, 162), (720, 158), (1098, 165), (1098, 318), (1062, 318), (1056, 286), (748, 283), (704, 248), (680, 206)), .20, bev=.045, seg=3)
    cut(up, box(O, (.09, .105, .345), (.105, A.y(213), A.z(978)), 0)); cut(up, box(O, (.05, .034, .26), (.10, A.y(225), A.z(850)), 0)); box(R, (.13, .03, .25), (0, A.y(225), A.z(850)), .002)
    lo = prism(T, A((600, 330), (640, 186), (682, 206), (706, 250), (750, 284), (1072, 284), (1050, 398), (905, 416), (900, 430), (866, 430), (866, 361), (735, 361), (690, 312)), .172, bev=.016)
    prism(T, A((902, 300), (1066, 296), (1050, 392), (906, 410)), .205, bev=.014)
    for s in (-1, 1):
        sweep(T, A((898, 414), (1058, 390)), .02, .034, .005).data.transform(Matrix.Translation((s * .104, 0, 0))); sweep(T, A((895, 292), (1068, 290)), .016, .02, .004).data.transform(Matrix.Translation((s * .1, 0, 0)))
        for x, y, r in ((790, 322, .022), (834, 330, .012), (885, 316, .012)): bolt(D, (s * .088, A.y(y), A.z(x)), r)
        for i, w in enumerate((.12, .08)): box(M['white'], (.003, .007, w), (s * .1035, A.y(330 + i * 12), A.z(990)), 0)
    box(D, (.02, .05, .04), (.10, A.y(322), A.z(908)), .007); prism(D, A((868, 300), (900, 300), (912, 345), (880, 360), (872, 335)), .022, -.096, .008) # catches: magazine right, enlarged bolt release left
    cyl(D, .026, .20, (0, A.y(322), A.z(770)), 'x', 12); box(D, (.018, .02, .08), (-.105, A.y(320), A.z(755)), .005)
    sweep(T, curve(A((800, 424), (812, 432), (860, 430), (880, 426)), 4), .055, .018); prism(T, A((790, 356), (806, 362), (806, 430), (790, 436)), .10, bev=.006)
    prism(T, A((656, 330), (690, 308), (735, 360), (808, 360), (806, 425), (778, 440), (738, 596), (724, 606), (616, 566), (628, 520), (700, 398), (700, 370)), .148, bev=.03, seg=2)
    for s in (-1, 1): prism(R, A((722, 420), (776, 434), (724, 578), (660, 558)), .012, s * .072, .008, 1)
    ART.line('LR', A((700, 172), (1090, 176), (1090, 272), (752, 270), (712, 240), (690, 206)), .008, -.5, None, .07, True); ART.line('LR', A((750, 286), (1070, 286)), .007, -.9, None, .06)
    ART.text('L', 'TCSG12', A.z(810), A.y(195), .034, -.8, '3c3826', .07); ART.text('L', '12 GA', A.z(810), A.y(212), .02, -.6, '3c3826', .07); ART.text('L', 'SN 3 1919 07', A.z(985), A.y(352), .018, -.6, 'b7b1a4', .08)
    ART.poly('LR', A((920, 312), (1048, 308), (1036, 378), (924, 392)), -.4, None, .08); ART.text('L', 'SAFE', A.z(740), A.y(312), .015, -.5, 'd8d8d4', .06); ART.text('L', 'FIRE', A.z(800), A.y(312), .015, -.5, 'c2402e', .06)
    for x, y in ((790, 322), (834, 330), (885, 316)): ART.ring('LR', A.z(x), A.y(y), .025, .006, -.6, .07)
    ART.dots('LR', A((722, 420), (776, 434), (724, 578), (660, 558)), .016, .005, .7, .04)
    loop(S, (-.098, A.y(300), A.z(664)), .042, .010, 'x', 1.3); cyl(BR, .02, .19, (-.072, A.y(262), A.z(506)), 'y', 12, .004); cyl(S, .032, .15, (-.072, A.y(262), A.z(506)), 'y', 14, .005) # sling loop, stock hinge
    # stock: folding block, bar, cheek piece, butt
    prism(T, A((552, 150), (606, 152), (640, 186), (652, 326), (508, 326), (500, 242), (546, 240)), .165, bev=.038, seg=3)
    prism(P, A((560, 172), (600, 172), (622, 200), (630, 300), (566, 300)), .176, bev=.008) # inlaid panel
    box(D, (.07, .03, .06), (0, A.y(152) + .004, A.z(580)), .01); ribs(R, 4, (0, A.y(152) + .021, A.z(588)), (0, 0, .013), (.05, .006, .006), .001) # folding catch
    prism(O, A((716, 178), (1090, 180), (1090, 200), (730, 200)), .012, -.099, .005, 1); ribs(O, 7, (-.10, A.y(262), A.z(960)), (0, 0, -.036), (.010, .07, .014), .003) # raised spine and grip lines, left
    cyl(S, .038, .03, (-.055, A.y(72), A.z(800)), 'x', 18, .006); bolt(BR, (-.072, A.y(72), A.z(800)), .016)
    for x in (820, 1040): bolt(D, (-.05, A.y(152), A.z(x)), .016); bolt(D, (.05, A.y(152), A.z(x)), .016)
    for s in (-1, 1):
        for x, y in ((604, 202), (604, 275), (536, 238), (534, 300)): bolt(BR, (s * .083, A.y(y), A.z(x)), .012)
    prism(R, A((440, 240), (505, 240), (505, 318), (440, 318)), .10, bev=.008)
    prism(T, A((226, 172), (240, 150), (540, 157), (548, 212), (530, 238), (292, 234), (242, 214)), .155, bev=.052, seg=4)
    ribs(R, 8, (0, A.y(153) + .002, A.z(300)), (0, .000, -.05), (.07, .008, .022), .002); ART.line('LR', A((255, 205), (535, 210)), .007, -.6, None, .04); ART.dots('LR', A((262, 166), (520, 172), (520, 198), (262, 196)), .017, .005, .5, .04)
    ART.line('LR', A((565, 165), (565, 315), (645, 315)), .008, -.5, None, .06); ART.line('LR', A((150, 250), (430, 250)), .008, -.5, None, .05); ART.line('LR', A((150, 315), (240, 318)), .008, -.5, None, .05); ART.text('L', '1 2 3 4', A.z(390), A.y(300), .022, -.5, 'b7b1a4', .05)
    st = prism(T, A((40, 170), (148, 178), (172, 214), (195, 238), (442, 240), (442, 326), (340, 330), (258, 336), (232, 386), (184, 516), (62, 526)), .125, bev=.018, seg=2)
    cut(st, prism(T, A((146, 364), (206, 364), (162, 494), (144, 494)), .5, bev=0))
    for s in (-1, 1): prism(R, A((292, 258), (326, 252), (326, 290), (292, 292)), .012, s * .064, .005, 1)
    prism(R, A((30, 182), (40, 170), (80, 172), (86, 526), (62, 530), (44, 520)), .14, bev=.02, seg=2)
    # carrying handle with the rear sight
    ha = prism(D, A((700, 158), (728, 108), (724, 52), (742, 40), (770, 38), (1052, 72), (1078, 84), (1092, 112), (1096, 166), (786, 166)), .09, bev=.022, seg=3)
    cut(ha, prism(D, A((820, 132), (826, 104), (866, 84), (1036, 92), (1054, 112), (1050, 136), (1024, 146), (850, 146)), .5, bev=0))
    cut(ha, box(D, (.052, .2, 1.0), (0, A.y(38), A.z(860)), 0)) # channel you look along
    cyl(S, .044, .03, (.06, A.y(72), A.z(800)), 'x', 18, .006); pin(S, A.z(806), A.y(154), .10, .02); pin(S, A.z(1086), A.y(160), .10, .02)
    for i in range(8): xf(box(D, (.034, .092, .010), (0, 0, 0), .002, seg=1), (.06, A.y(72), A.z(800)), (22.5 * i, 0, 0))
    ART.line('LR', A((742, 60), (742, 100), (760, 150)), .007, -.5, None, .03); ART.line('LR', A((800, 48), (1050, 78)), .007, -.5, None, .03);
    ys = .78; zr = A.z(752); box(D, (.05, .05, .018), (0, ys - .052, zr), .002, seg=1)
    ring = lathe(D, [(-.01, .032), (.01, .032)], (0, ys, zr), n=18, bev=.003); cut(ring, cyl(D, .021, .3, (0, ys, zr), 'z', 16, 0))
    # quad-rail handguard with slanted ports
    z0, z1 = A.z(1090), A.z(1450); y0 = A.y(255); w, h = .125, .165
    hg = oct8(D, z0, z1, y0, w, h, .055)
    for i in range(7): slots(hg, D, [z0 - .085 - i * .108], .11, y0 + .10, (.12, .10, .045), (-28, 0, 0)); slots(hg, D, [z0 - .085 - i * .108], .11, y0 - .125, (.12, .06, .07))
    box(O, (.17, .24, z0 - z1 - .05), (0, y0, (z0 + z1) / 2), .03)
    rail(D, z1 + .01, z0 - .01, y0 + h - .012, .12, .08); siderail(D, z1 + .01, z0 - .01, 0, y0 - h + .012, .12, True)
    for s in (-1, 1): siderail(D, z1 + .01, z0 - .01, s * (w - .006), y0 - .015, .10)
    # barrel, gas tube, front sight tower
    yb = A.y(215); lathe(O, [(0, .058), (.14, .058), (.15, .052), (.24, .052)], (0, yb, z1 + .03), n=20); lathe(S, [(0, .058), (.02, .058), (.03, .05)], (0, yb, z1 - .20), n=20); lathe(R, [(0, .042), (.004, .042)], (0, yb, z1 - .2275), n=16)
    lathe(D, [(0, .04), (.06, .04), (.065, .048), (.11, .048), (.12, .03), (.15, .03)], (0, A.y(280), z1 + .02), n=16)
    z = z1 - .10; ft = prism(D, [(z + .12, yb + .05), (z + .02, .70), (z - .01, .72), (z - .06, .72), (z - .075, .70), (z - .075, yb + .03), (z + .10, yb + .03)], .075, bev=.012)
    cut(ft, prism(D, [(z + .055, yb + .09), (z + .0, .66), (z - .045, .66), (z - .045, yb + .09)], .5, bev=0))
    cyl(D, .066, .15, (0, yb, z), 'z', 18, .008); zf = z - .035
    cyl(S, .009, .08, (0, .745, zf), 'y', 8, 0)
    for s in (-1, 1): prism(D, [(zf + .03, .69), (zf - .03, .69), (zf - .025, .80), (zf + .01, .80)], .012, s * .036, .004, 1)
    group('Bolt')
    lathe(BR, [(0, .052), (.335, .052)], (.045, A.y(212), A.z(978) + .165), n=16); box(D, (.03, .03, .20), (.085, A.y(222), A.z(960)), .004)
    kn = [(0, .026), (.03, .026)]
    for i in range(5): kn += [(.034 + i * .02, .036), (.046 + i * .02, .036), (.05 + i * .02, .03)]
    lathe(S, kn + [(.14, .032), (.146, .024)], (.09, A.y(224), A.z(1024)), (0, -90, 0), 16)
    group('Trigger'); sweep(D, curve(A((828, 354), (818, 378), (824, 398), (840, 416)), 4), .036, .022)
    group('Mag')
    prism(T, A((888, 380), (1040, 370), (1048, 450), (1066, 522), (1098, 640), (912, 726), (900, 590), (882, 474)), .165, bev=.016)
    sweep(T, A((866, 474), (1052, 440)), .182, .032, .008); sweep(T, A((888, 582), (1066, 526)), .182, .026, .008); sweep(T, A((912, 732), (1106, 644)), .19, .05, .01)
    for s in (-1, 1):
        for (x0, y0_), (x1, y1_) in (((965, 480), (975, 548)), ((1018, 470), (1030, 530)), ((985, 596), (1005, 680)), ((1012, 588), (1034, 664)), ((1040, 580), (1060, 646))): sweep(P, A((x0, y0_), (x1, y1_)), .010, .012, .002).data.transform(Matrix.Translation((s * .083, 0, 0)))

GUNS = {'M4': m4, 'R4C': r4c, 'AK12': ak12, 'F2': f2, 'M590A1': m590, 'TCSG12': tcsg}
EYES = {n: [((-.76, .74, 1.24), 1), ((0, y, z), 1.05), ((-1.2, .5, .6), .75)] for n, y, z in
        (('M4', .69, .69), ('R4C', .69, .69), ('AK12', .66, .73), ('F2', .89, .6), ('M590A1', .435, .63), ('TCSG12', .78, .88))}
if __name__ == '__main__':
    for name in ([a for a in sys.argv[1:] if a in GUNS] or GUNS): finish(name, GUNS[name], EYES[name], '-d' in sys.argv) # -d = a quick rough bake
