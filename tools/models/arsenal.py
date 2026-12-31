# The guns added on 31 December, rebuilt: Vector, UMP, EVO, L85, AUG, G36C, C416, SR25 and M249. Each outline was read off side
# views of the gun as it looks in Rainbow Six Siege, over a measuring grid, and modelled from scratch here; our own small markings,
# no maker's names or logos. Run: python3 tools/models/arsenal.py [names] [-d]
# P turns picture units into studs: ox, oy = where the firing hand holds it, k = studs a unit, flip = the picture faces left.
# Groups that move (Bolt, Charge, Trigger, Mag): how far is in Guns/Models. Sights, muzzle pieces and foregrips are attachments,
# so the barrels end bare and the rails are clear.
import sys
from kit import *
from finish import mat, ART, finish
from guns import pin, curve, sweep, ext, round4, tmarks, ribs, loop
import siege
from siege import mats as basemats, oct8, siderail, slots, hole, ar, A as ARA
T = Matrix.Translation

class P:
    def __init__(s, ox, oy, k, flip=False): s.ox, s.oy, s.k, s.f = ox, oy, k, 1 if flip else -1
    def z(s, x): return s.f * (x - s.ox) * s.k
    def y(s, y): return (s.oy - y) * s.k
    def __call__(s, *p): return [(s.z(x), s.y(y)) for x, y in p]
    def line(s, side, p, w=.007, d=-.6, x=.05, closed=False): ART.line(side, s(*p), w, d, None, x, closed)

def mats():
    # (made before the others, so these are the ones used: the first guns' grain made big flat sides look like leather in Studio)
    mat('plast', '404447', .7, 0, .28, '66686a', grain=.09, gscale=130, bump=.16, bscale=125, scratch=.2)
    mat('black', '474a4d', .46, .3, .62, 'a4a8aa', bump=.08, bscale=110); mat('dark', '3c3f43', .5, .4, .6, '8d9194', bump=.07)
    M = basemats()
    M.update(
        od=mat('od', '6d7053', .68, 0, .42, 'a5a78a', grain=.08, gscale=130, bump=.14, bscale=125, scratch=.35),
        aug=mat('aug', '5b5f4b', .62, 0, .35, '92967e', grain=.06, gscale=130, bump=.12, bscale=125, scratch=.35),
        earth=mat('earth', '8a7a5c', .66, 0, .45, 'c0ae8a', grain=.08, gscale=130, bump=.14, bscale=125, scratch=.4),
        pouch=mat('pouch', '66683f', .95, 0, .3, '8d8f66', grain=.12, bump=.5, weave=40, scratch=0),
        copper=mat('copper', 'b06a3c', .32, 1, .3, 'e0a070', bump=.05, scratch=.3))
    return M
def both(fn):
    for s in (-1, 1): fn(s)
def screws(D, R, at, x, pts, r=.022, kind='hex'): # a socket screw in a raised washer, both sides
    for px, py in pts:
        for s in (-1, 1):
            cyl(D, r * 1.5, .014, (s * x, at.y(py), at.z(px)), 'x', 18, .004); cyl(D, r, .022, (s * (x + .002), at.y(py), at.z(px)), 'x', 14, .004)
            cyl(R, r * .5, .024, (s * (x + .0022), at.y(py), at.z(px)), 'x', 6, 0)
def pads(m, pts, width, x, bev=.006): # the same raised (or inlaid) shape on both sides
    out = x + width / 2 + .008; w = max(width, .06) # standing at least .012 proud: anything lower wears as if it were all edge
    return [prism(m, pts, w, s * (out - w / 2), bev, 1) for s in (-1, 1)]
def thread(D, y, z, r=.036, L=.075): # the bare end of the barrel, where a muzzle piece screws on
    prof = [(0, r * 1.05)]
    for i in range(6): prof += [(.004 + i * L / 6, r * .9), (.004 + (i + .5) * L / 6, r)]
    lathe(D, prof + [(L, r * .85)], (0, y, z + L), n=18)
def boreend(R, y, z, r=.018): lathe(R, [(0, r), (.004, r)], (0, y, z + .003), n=14)
def ribbed(m, at, f, b, x, ts, w=.012, h=.018): # pressed ribs down a magazine's sides
    for s in (-1, 1):
        for t in ts: sweep(m, [(p[0] + (q[0] - p[0]) * t, p[1] + (q[1] - p[1]) * t) for p, q in list(zip(b, f))[1:-1]], w, h, .003).data.transform(T((s * x, 0, 0)))
def rounds(M, n, pos, step, L=.2, r=.022, ax=(0, 180, 0)): # brass cartridges in a row, noses forward
    for i in range(n):
        p = tuple(pos[k] + step[k] * i for k in range(3))
        lathe(M['brass'], [(0, r), (.01, r), (.013, r * .82), (.02, r), (L * .62, r * .95), (L * .7, r * .62), (L * .76, r * .62)], p, n=12)
        lathe(M['copper'], [(L * .75, r * .6), (L * .88, r * .5), (L * .96, r * .28), (L, r * .06)], p, n=12)

# ===== Vector: the older body with the folding-lever charging handle, the long magazine and the solid triangle stock =====
def vector():
    M = mats(); U, G, D, S, R, BR, PL = [M[k] for k in ('black', 'od', 'dark', 'grey', 'rubber', 'bare', 'plast')]
    A = P(552, 250, .00285, True)
    # upper: a long flat-sided box, its bottom edge stepped where the shell meets it
    up = prism(U, A((35, 94), (44, 86), (600, 86), (634, 96), (634, 138), (596, 140), (560, 135), (400, 135), (393, 146), (35, 142)), .162, bev=.014)
    sides = pads(U, A((36, 100), (590, 100), (590, 128), (36, 128)), .010, .083, .004)
    for o in (up, sides[1]): cut(o, box(U, (.12, A.y(99) - A.y(145), .218), (.09, A.y(122), A.z(235)), 0)) # ejection port, right
    rail(D, A.z(38), A.z(632), A.y(86) - .002, .125, .08); tmarks(A.z(38), A.z(632), .08, A.y(86) + .06)
    box(D, (.17, .05, .012), (0, A.y(118), A.z(35) - .003), .004)
    # lower frame behind the shell: down to the magazine well, trigger guard and the bar that ties the grip in
    prism(U, A((340, 140), (398, 140), (402, 188), (428, 262), (446, 298), (480, 318), (484, 334), (462, 346), (430, 346)), .132, bev=.012)
    prism(U, A((446, 296), (480, 317), (540, 303), (590, 280), (598, 290), (566, 312), (482, 338), (452, 346), (440, 330)), .118, bev=.014)
    sweep(U, curve(A((396, 178), (406, 194), (448, 197), (470, 190), (490, 184)), 4), .07, .014)
    gr = prism(U, A((486, 140), (556, 134), (549, 158), (560, 190), (584, 222), (597, 262), (598, 288), (560, 304), (538, 300), (520, 250), (496, 190)), .148, bev=.034, seg=3)
    pads(R, A((508, 178), (546, 168), (556, 200), (578, 232), (588, 280), (550, 294), (532, 248)), .012, .071, .006)
    ART.dots('LR', A((508, 178), (546, 168), (556, 200), (578, 232), (588, 280), (550, 294), (532, 248)), .015, .0048, .8, .05)
    for i in range(11): box(R, (.076, .010, .012), (0, A.y(166 + i * 11), A.z([550, 553, 557, 564, 571, 578, 584, 588, 591, 594, 596][i]) + .002), .003, seg=1)
    ART.line('LR', A((560, 300), (594, 286)), .008, -.8, None, .04)
    # the shell: a moulded two-piece clamshell, ribbed down its front edge
    sh = prism(G, A((38, 140), (38, 188), (44, 193), (168, 195), (192, 206), (212, 232), (226, 268), (254, 334), (262, 342), (434, 345), (398, 196), (384, 160), (352, 144), (280, 145), (200, 144)), .196, bev=.020, seg=3)
    for i in range(12): xf(box(G, (.150, .020, .018), (0, 0, 0), .006, seg=1), (0, A.y(236 + i * 8.2), A.z(213 + i * 3.45)), (-24, 0, 0))
    pads(G, A((44, 148), (196, 148), (196, 188), (44, 186)), .008, .099, .005)
    slot = A((236, 205), (246, 198), (260, 202), (292, 284), (290, 294), (276, 296), (266, 288))
    ART.poly('LR', slot, -.55, None, .08); ART.line('LR', slot, .012, .5, None, .08, True)
    ART.line('LR', A((372, 162), (396, 204), (430, 330)), .008, -.6, None, .08); ART.line('LR', A((282, 330), (286, 312), (306, 312), (312, 332)), .010, .6, None, .08)
    prism(R, A((210, 220), (224, 217), (234, 246), (222, 250)), .202, bev=.004) # magazine catch
    ART.line('LR', A((384, 256), (396, 254), (414, 304), (408, 314), (400, 312)), .009, -.7, None, .08, True)
    screws(D, R, A, .098, ((65, 166), (145, 166), (181, 180), (296, 226), (326, 309), (356, 328)), .019)
    screws(D, R, A, .062, ((458, 325),), .022); screws(D, R, A, .083, ((146, 117), (268, 120), (380, 116)), .024)
    ART.text('L', '.45', A.z(336), A.y(264), .05, -.5, 'c9c3a4', .08); ART.text('L', 'VEC-0451', A.z(470), A.y(99), .026, -.6, 'a9aca8', .07); ART.text('R', 'V-45', A.z(336), A.y(264), .045, -.5, 'c9c3a4', .08)
    siderail(D, A.z(42), A.z(168), 0, A.y(192), .115, True)
    # ambidextrous safety and the fire selector
    for s in (-1, 1):
        cyl(D, .020, .02, (s * .094, A.y(108), A.z(497)), 'x', 14, .004); xf(box(D, (.012, .018, .07), (0, 0, 0), .004), (s * .102, A.y(112), A.z(510)), (-14, 0, 0))
        cyl(D, .017, .02, (s * .094, A.y(106), A.z(314)), 'x', 14, .004); xf(box(D, (.012, .016, .055), (0, 0, 0), .004), (s * .102, A.y(113), A.z(311)), (62, 0, 0))
    for i, x in enumerate((338, 346, 354)): ART.disc('LR', A.z(x), A.y(126), .005, -.3, 'c2402e', .06)
    ART.disc('LR', A.z(334), A.y(106), .006, -.3, 'd8d8d4', .06)
    # barrel, low in line with the shoulder
    yb = A.y(164); lathe(S, [(0, .05), (.03, .05), (.036, .038), (A.z(38) - A.z(14), .038)], (0, yb, A.z(38)), n=20); thread(S, yb, A.z(14) - .055, .036); boreend(R, yb, A.z(14) - .058)
    # stock: clamp block, tube, the cheek piece that slides on it and the solid triangle
    prism(D, A((626, 92), (640, 88), (646, 98), (648, 160), (632, 164), (626, 140)), .15, bev=.012); lathe(D, [(0, .062), (.02, .062), (.03, .052), (.76, .052)], (0, A.y(116), A.z(648)), (0, 180, 0), 22)
    ck = prism(G, A((640, 100), (652, 92), (884, 91), (893, 99), (882, 124), (866, 146), (640, 144)), .142, bev=.032, seg=3)
    st = prism(G, A((703, 150), (716, 144), (884, 143), (904, 134), (948, 96), (962, 95), (970, 106), (960, 278), (950, 282), (880, 280), (846, 246), (798, 190), (712, 172), (704, 164)), .118, bev=.018, seg=3)
    cut(st, prism(G, A((846, 168), (854, 162), (908, 163), (924, 184), (922, 248), (908, 258), (896, 254), (844, 188)), .5, bev=0))
    prism(R, A((952, 94), (966, 92), (975, 106), (964, 280), (952, 283), (948, 270), (957, 110)), .128, bev=.012)
    for i in range(9): box(R, (.10, .010, .012), (0, A.y(120 + i * 17), A.z(970 - i * 1) + .002), .003, seg=1)
    prism(D, A((806, 154), (834, 152), (836, 164), (808, 165)), .126, bev=.006); screws(D, R, A, .058, ((720, 163), (846, 202), (896, 253), (935, 155)), .015); sweep(S, A((844, 232), (846, 246), (880, 282), (902, 283)), .012, .012, .003)
    ART.line('LR', A((640, 122), (872, 120)), .007, -.5, None, .05); ART.line('LR', A((812, 180), (846, 158), (916, 154), (944, 122)), .007, -.5, None, .04); ART.dots('LR', A((664, 100), (872, 100), (862, 114), (664, 114)), .016, .005, .5, .05)
    group('Bolt'); box(BR, (.05, A.y(102) - A.y(142), .208), (.045, A.y(122), A.z(235)), .008); box(D, (.054, .012, .10), (.046, A.y(113), A.z(225)), .003, seg=1); bolt(D, (.071, A.y(130), A.z(214)), .012)
    group('Charge') # the lever lies along the left side and is pulled back
    box(D, (.03, .055, .11), (-.112, A.y(167), A.z(240)), .008); box(S, (.026, .022, .13), (-.132, A.y(162), A.z(252)), .008); ribs(R, 5, (-.146, A.y(162), A.z(238)), (0, 0, .014), (.006, .024, .006), .001); bolt(D, (-.13, A.y(181), A.z(232)), .014)
    group('Trigger'); sweep(D, curve(A((451, 128), (456, 156), (453, 170), (450, 184)), 4), .036, .022); sweep(D, curve(A((475, 128), (472, 158), (482, 172)), 3), .03, .012)
    group('Mag')
    f, b = A((240, 280), (266, 342), (300, 420), (354, 532)), A((318, 280), (343, 342), (374, 412), (414, 508))
    prism(M['magsteel'], f + b[::-1], .112, bev=.010); ribbed(M['magsteel'], A, f, b, .055, (.25, .78))
    prism(PL, A((290, 420), (340, 389), (364, 384), (404, 468), (396, 480), (336, 502)), .150, bev=.016, seg=2); pads(R, A((310, 424), (346, 402), (372, 450), (332, 470)), .010, .076, .005)
    prism(PL, A((338, 500), (404, 474), (422, 562), (391, 577)), .136, bev=.014, seg=2); ART.dots('LR', A((346, 506), (398, 484), (414, 556), (392, 568)), .016, .005, .7, .04)
    group('Body')

def mag_curve(A, m, front, back, w, ts=(.2, .5, .8)):
    f, b = curve(A(*front), 5), curve(A(*back), 5); o = prism(m, f + b[::-1], w, bev=.012); ribbed(m, A, f, b, w / 2 + .002, ts); return f, b

# ===== UMP: slab-sided polymer receiver, folding skeleton stock, long straight .45 magazine =====
def ump():
    M = mats(); U, D, S, R, BR, PL = [M[k] for k in ('plast', 'black', 'grey', 'rubber', 'bare', 'dark')]
    A = P(425, 215, .00336)
    # upper half with the rear sight hump and the front sight's ramp
    up = prism(U, A((352, 98), (356, 88), (374, 72), (396, 50), (412, 42), (438, 42), (441, 70), (712, 70), (716, 72), (846, 72), (858, 52), (872, 50), (890, 52), (893, 94), (893, 100), (726, 102), (352, 102)), .176, bev=.020, seg=3)
    cut(up, box(U, (.052, .075, .70), (0, A.y(40), A.z(430)), 0)) # the channel the sights are looked along
    rail(D, A.z(710), A.z(445), A.y(70) - .004, .125, .08); tmarks(A.z(710), A.z(445), .08, A.y(70) + .06)
    # lower half: receiver, magazine housing, narrowing into the fore-end
    lo = prism(U, A((334, 100), (892, 100), (893, 148), (872, 164), (712, 166), (698, 170), (672, 162), (668, 206), (612, 214), (574, 219), (574, 190), (440, 190), (418, 166), (398, 153), (334, 154)), .206, bev=.024, seg=3)
    cut(lo, box(U, (.10, A.y(103) - A.y(140), .235), (.09, A.y(121), A.z(612)), 0))
    for s in (-1, 1): cut(lo, box(U, (.10, A.y(108) - A.y(139), .545), (s * .105, A.y(123), A.z(810)), 0)) # recess for the side rail
    pads(U, A((604, 152), (668, 156), (664, 200), (612, 208)), .008, .105, .006); pads(U, A((452, 106), (566, 106), (566, 142), (452, 142)), .006, .105, .004)
    ART.line('LR', A((334, 148), (596, 148), (610, 214)), .008, -.7, None, .08); ART.line('LR', A((400, 154), (440, 182), (570, 184)), .007, -.5, None, .08)
    for x in (585, 630): ART.line('R', A((x, 106), (x + 25, 106)), .006, -.4, None, .09)
    screws(D, R, A, .102, ((388, 147), (708, 138)), .016); screws(S, R, A, .098, ((676, 157),), .015)
    prism(D, A((570, 108), (576, 106), (576, 138), (586, 144), (640, 144), (650, 136), (652, 96), (657, 96), (657, 142), (642, 150), (580, 150), (570, 142)), .014, .106, .004, 1) # brass deflector frame round the port
    # side rails let into the fore-end, one underneath, sling ring
    for s in (-1, 1):
        siderail(D, A.z(886), A.z(730), s * .060, A.y(123), .092)
        for x in (737, 880): cyl(S, .020, .02, (s * .100, A.y(123), A.z(x)), 'x', 14, .004); cyl(R, .009, .022, (s * .101, A.y(123), A.z(x)), 'x', 6, 0)
    siderail(D, A.z(866), A.z(728), 0, A.y(158), .115, True)
    prism(D, A((866, 146), (892, 146), (888, 176), (880, 188), (868, 186)), .05, bev=.008); loop(S, (0, A.y(178), A.z(877)), .034, .008, 'x', 1.2)
    # grip, trigger guard, magazine catch
    prism(U, A((432, 176), (436, 186), (428, 206), (380, 284), (388, 292), (434, 318), (440, 312), (440, 302), (474, 222), (486, 190), (470, 174)), .152, bev=.034, seg=3)
    ART.dots('LR', A((438, 198), (476, 202), (432, 302), (392, 282)), .014, .0045, .8, .05); ART.line('LR', A((386, 288), (434, 314)), .008, -.7, None, .04)
    for i in range(9): box(R, (.07, .010, .010), (0, A.y(212 + i * 9), A.z(428 - i * 5.6)), .003, rot=(30, 0, 0), seg=1)
    sweep(U, curve(A((474, 220), (488, 232), (512, 236), (556, 236), (568, 228), (576, 212)), 4), .062, .016)
    prism(D, A((602, 214), (608, 214), (608, 236), (603, 236)), .06, bev=.005)
    # fire selector with its painted marks, both sides
    for s in (-1, 1):
        cyl(D, .034, .02, (s * .102, A.y(162), A.z(468)), 'x', 18, .005); xf(box(D, (.018, .024, .085), (0, 0, 0), .006), (s * .114, A.y(168), A.z(474)), (-68, 0, 0)); cyl(S, .012, .03, (s * .106, A.y(162), A.z(468)), 'x', 10, .002)
    for (x, y), c in zip(((446, 156), (440, 170), (450, 181)), ('d8d8d4', 'c2402e', 'c2402e')): ART.poly('LR', A((x - 5, y - 2), (x + 5, y - 2), (x + 5, y + 2), (x - 5, y + 2)), -.3, c, .07)
    ART.text('L', 'UMP45', A.z(512), A.y(124), .036, -.6, '8b8e8b', .09); ART.text('L', '.45   45-U0817', A.z(512), A.y(136), .025, -.5, None, .09); ART.text('R', '.45', A.z(500), A.y(124), .036, -.6, '8b8e8b', .09)
    # barrel
    yb = A.y(125); lathe(S, [(0, .050), (.02, .050), (.03, .038), (.10, .038)], (0, yb, A.z(890)), n=20); thread(S, yb, A.z(922) - .055, .036); boreend(R, yb, A.z(922) - .058)
    # hinge and the folding stock: a frame with one strut, rubber at the butt
    prism(D, A((354, 70), (368, 68), (370, 152), (352, 154)), .14, bev=.010); cyl(S, .024, A.y(70) - A.y(154), (-.080, A.y(112), A.z(361)), 'y', 14, .005); cyl(R, .012, .03, (-.080, A.y(66), A.z(361)), 'y', 10, .002)
    st = prism(U, A((60, 105), (290, 102), (326, 96), (352, 86), (352, 152), (322, 154), (100, 236), (60, 238)), .112, bev=.022, seg=3)
    cut(st, prism(U, A((78, 122), (204, 122), (208, 130), (196, 188), (108, 216), (92, 208), (72, 214), (70, 128)), .5, bev=0))
    cut(st, prism(U, A((222, 124), (262, 122), (272, 140), (262, 160), (236, 168), (222, 158)), .5, bev=0)); hole(st, U, .022, A.z(283), A.y(136))
    prism(R, A((33, 108), (42, 104), (62, 104), (64, 238), (42, 239), (34, 232)), .122, bev=.018, seg=2)
    for i in range(10): box(R, (.10, .010, .012), (0, A.y(114 + i * 13), A.z(35)), .003, seg=1)
    ART.line('LR', A((70, 112), (320, 108)), .007, -.5, None, .03); ART.line('LR', A((112, 224), (318, 148)), .007, -.5, None, .03); bolt(S, (.058, A.y(218), A.z(80)), .016); bolt(S, (-.058, A.y(218), A.z(80)), .016)
    group('Bolt'); box(BR, (.05, A.y(106) - A.y(138), .228), (.066, A.y(121), A.z(612)), .008); box(D, (.054, .010, .12), (.067, A.y(113), A.z(606)), .002, seg=1); prism(D, A((604, 112), (612, 108), (612, 134), (604, 130)), .056, .067, .003)
    group('Charge') # knob on the left, high on the fore-end
    cyl(S, .018, .10, (-.115, A.y(86), A.z(690)), 'x', 14, .003); lathe(D, [(0, .02), (.01, .030), (.075, .034), (.085, .026)], (-.112, A.y(86), A.z(690)), (0, 90, 0), 16)
    group('Trigger'); sweep(D, curve(A((498, 188), (502, 206), (506, 220), (516, 230)), 4), .036, .022)
    group('Mag')
    f, b = A((672, 190), (686, 260), (712, 420)), A((606, 190), (624, 262), (662, 436))
    prism(M['magsteel'], f + b[::-1], .122, bev=.012); ribbed(M['magsteel'], A, f, b, .062, (.2, .82)); prism(PL, A((660, 436), (712, 420), (722, 428), (722, 438), (668, 450)), .146, bev=.008)
    for i in range(5): ART.disc('LR', A.z(655 + i * 8.4), A.y(270 + i * 34), .012, -.9, None, .04)
    ART.line('LR', A((668, 226), (700, 416)), .006, -.4, None, .04)
    group('Body')

# ===== Scorpion EVO: long vented fore-end, everything moulded in one colour, see-through strip in the magazine =====
def evo():
    M = mats(); E, D, S, R, BR, PL = [M[k] for k in ('earth', 'black', 'grey', 'rubber', 'bare', 'plast')]
    A = P(628, 196, .0034, True)
    up = prism(E, A((150, 132), (142, 122), (156, 88), (170, 74), (232, 56), (660, 54), (672, 60), (672, 124), (400, 128), (150, 134)), .178, bev=.024, seg=3)
    rail(E, A.z(262), A.z(672), A.y(55) - .004, .125, .08); tmarks(A.z(262), A.z(672), .08, A.y(55) + .06)
    cut(up, box(E, (.10, A.y(68) - A.y(104), .25), (.085, A.y(86), A.z(520)), 0)) # ejection port, right
    # fore-end: raised flanks, two rows of vents, rail pads, long slots behind
    fl = pads(E, A((146, 124), (158, 92), (172, 78), (306, 76), (322, 84), (322, 112), (306, 126), (150, 128)), .014, .094, .006)
    fl2 = pads(E, A((320, 80), (420, 78), (426, 86), (414, 102), (322, 102)), .010, .090, .006)
    for o in fl + [up]:
        for x in (186, 208, 230, 252, 272):
            cut(o, box(E, (.5, .024, .042), (0, A.y(83), A.z(x)), 0)); cut(o, box(E, (.5, .016, .042), (0, A.y(120), A.z(x)), 0))
    for o in fl2 + [up]:
        for x in (346, 390): cut(o, box(E, (.5, .026, .115), (0, A.y(84), A.z(x)), 0))
    for s in (-1, 1):
        for y in (93, 107):
            prism(E, A((170, y - 3), (290, y - 3), (290, y + 3), (170, y + 3)), .03, s * .098, .004, 1)
            for x in range(6): box(E, (.022, .030, .042), (s * .108, A.y(y), A.z(180 + x * 20)), .005, seg=1)
    siderail(E, A.z(146), A.z(414), 0, A.y(130), .125, True); prism(E, A((146, 122), (416, 124), (418, 132), (146, 134)), .15, bev=.010)
    box(R, (.11, .11, .02), (0, A.y(104), A.z(160)), .004)
    # receiver
    lo = prism(E, A((408, 118), (426, 128), (446, 136), (462, 152), (466, 168), (528, 173), (532, 146), (600, 146), (618, 128), (664, 126), (664, 78), (560, 74), (440, 76), (420, 86)), .190, bev=.020, seg=3)
    cut(lo, box(E, (.10, A.y(68) - A.y(104), .25), (.09, A.y(86), A.z(520)), 0))
    pads(E, A((452, 82), (570, 80), (632, 84), (642, 122), (470, 126), (452, 112)), .008, .097, .006); pads(E, A((472, 146), (524, 148), (524, 166), (476, 162)), .008, .096, .005)
    ART.line('LR', A((420, 130), (664, 126)), .008, -.7, None, .08); ART.line('LR', A((634, 80), (646, 122)), .007, -.6, None, .08); ART.line('LR', A((240, 66), (560, 62), (655, 62)), .007, -.5, None, .07)
    ART.text('L', 'S-EVO 3', A.z(526), A.y(91), .040, -.7, None, .08); ART.text('L', '9x19   B0317', A.z(600), A.y(108), .025, -.5, '3a352c', .08); ART.text('R', '9x19', A.z(600), A.y(92), .034, -.6, None, .08)
    screws(D, R, A, .094, ((462, 86), (462, 118), (620, 137)), .013); pin(D, A.z(518), A.y(62), .19, .014); pin(D, A.z(583), A.y(62), .19, .014)
    for s in (-1, 1): # selector with four marks, bolt catch, magazine catch
        cyl(D, .034, .02, (s * .098, A.y(130), A.z(590)), 'x', 18, .005); xf(box(D, (.018, .022, .075), (0, 0, 0), .006), (s * .112, A.y(134), A.z(586)), (55, 0, 0))
    box(D, (.018, A.y(92) - A.y(112), .055), (-.100, A.y(102), A.z(452)), .006); xf(box(D, (.022, .030, .095), (0, 0, 0), .006), (-.102, A.y(134), A.z(528)), (4, 0, 0)); box(D, (.21, .03, .045), (0, A.y(148), A.z(540)), .006)
    for i, x in enumerate((566, 574, 604, 612)): ART.disc('LR', A.z(x), A.y((122, 114, 114, 122)[i]), .007, -.3, 'd8d8d4' if i == 0 else 'c2402e', .07)
    # trigger guard and grip
    sweep(E, curve(A((530, 160), (522, 170), (528, 186), (562, 184), (584, 178), (596, 168)), 4), .072, .018)
    prism(D, A((584, 146), (598, 130), (636, 132), (640, 148), (652, 172), (678, 214), (694, 226), (688, 236), (664, 244), (642, 258), (634, 252), (636, 240), (612, 196)), .142, bev=.032, seg=3)
    pads(R, A((610, 164), (640, 166), (668, 216), (640, 228)), .012, .068, .006); ART.dots('LR', A((610, 164), (640, 166), (668, 216), (640, 228)), .015, .0048, .8, .05)
    for i in range(3): ART.line('LR', A((620 + i * 5, 190 + i * 7), (654 + i * 5, 184 + i * 7)), .009, -.9, None, .05)
    # barrel: a long slim one with a thick root
    yb = A.y(103); lathe(S, [(0, .060), (.03, .060), (.04, .046), (.12, .046), (.13, .038), (A.z(140) - A.z(40), .038)], (0, yb, A.z(148)), n=20); thread(S, yb, A.z(40) - .055, .036); boreend(R, yb, A.z(40) - .058)
    # folding stock with an adjustable butt
    prism(D, A((664, 74), (684, 74), (690, 80), (690, 122), (684, 127), (664, 127)), .17, bev=.012); cyl(S, .020, A.y(74) - A.y(127), (.088, A.y(100), A.z(682)), 'y', 12, .004)
    st = prism(D, A((688, 82), (712, 90), (872, 93), (886, 96), (886, 136), (850, 136), (790, 126), (712, 126), (688, 124)), .126, bev=.024, seg=3)
    pads(PL, A((712, 98), (850, 100), (850, 118), (790, 116), (712, 118)), .008, .064, .005)
    bt = prism(PL, A((862, 94), (934, 94), (944, 94), (972, 96), (970, 130), (962, 226), (944, 226), (928, 214), (914, 180), (900, 152), (862, 138)), .136, bev=.022, seg=3)
    for i in range(3): pads(R, A((874, 101 + i * 9), (930, 101 + i * 9), (930, 105 + i * 9), (874, 105 + i * 9)), .010, .067, .003)
    for i in range(6): xf(box(D, (.10, .012, .022), (0, 0, 0), .004, seg=1), (0, A.y(160 + i * 9), A.z(909 + i * 4)), (-24, 0, 0))
    prism(R, A((958, 94), (972, 93), (978, 100), (966, 228), (954, 228)), .144, bev=.012); screws(D, R, A, .066, ((924, 140),), .016); ART.line('LR', A((940, 98), (948, 130), (944, 220)), .007, -.6, None, .05)
    group('Bolt'); box(BR, (.05, A.y(71) - A.y(101), .24), (.064, A.y(86), A.z(520)), .008); box(D, (.054, .010, .12), (.065, A.y(78), A.z(514)), .002, seg=1); bolt(D, (.09, A.y(93), A.z(500)), .012)
    group('Charge'); box(S, (.05, .022, .05), (-.098, A.y(66), A.z(374)), .005); prism(D, A((366, 58), (380, 58), (384, 72), (370, 72)), .055, -.128, .008); ribs(R, 3, (-.157, A.y(65), A.z(371)), (0, 0, .013), (.006, .032, .005), .001)
    group('Trigger'); sweep(D, curve(A((570, 146), (570, 160), (568, 172), (564, 178)), 4), .036, .026)
    for i in range(3): bolt(R, (.019, A.y(156 + i * 7), A.z(570)), .006); bolt(R, (-.019, A.y(156 + i * 7), A.z(570)), .006)
    group('Mag')
    f, b = A((466, 140), (460, 190), (440, 252), (408, 300)), A((514, 140), (510, 190), (492, 250), (448, 328))
    f, b = curve(f, 5), curve(b, 5); prism(PL, f + b[::-1], .108, bev=.012); prism(PL, curve(A((452, 212), (436, 256), (404, 300)), 4) + curve(A((500, 224), (482, 270), (448, 330)), 4)[::-1], .124, bev=.010)
    strip = A((466, 240), (470, 244), (450, 282), (444, 282), (443, 278), (462, 240)); pads(M['shell'] if 0 else M['fde'], strip, .006, .061, .003); ART.line('LR', strip, .007, -.9, None, .04, True)
    for i in range(4): bolt(M['brass'], (.066, A.y(248 + i * 9), A.z(464 - i * 5)), .008); bolt(M['brass'], (-.066, A.y(248 + i * 9), A.z(464 - i * 5)), .008)
    ART.text('LR', '20', A.z(478), A.y(262), .025, -.5, 'b9b4a6', .04); ART.text('LR', '30', A.z(462), A.y(296), .025, -.5, 'b9b4a6', .04)
    group('Body')

# ===== L85: pressed steel bullpup with green furniture and a railed fore-end =====
def l85():
    M = mats(); U, S, D, R, BR, G, Q = [M[k] for k in ('black', 'grey', 'dark', 'rubber', 'bare', 'od', 'plast')]
    A = P(486, 262, .0032)
    # pressed body: upper channel, the seam all along it, lower body that tapers to the butt
    up = prism(U, A((50, 116), (588, 114), (592, 120), (592, 168), (50, 170)), .170, bev=.018, seg=2)
    lo = prism(U, A((48, 168), (592, 166), (592, 196), (470, 206), (358, 222), (358, 254), (270, 262), (270, 230), (50, 252)), .150, bev=.012)
    for s in (-1, 1): prism(U, A((82, 166), (590, 164), (592, 188), (82, 190)), .06, s * .062, .010)
    cut(up, box(U, (.11, A.y(130) - A.y(160), .36), (.075, A.y(145), A.z(280)), 0)) # ejection port on the right, open and long
    for o in (up,):
        for x in (406, 440, 482, 524, 554): cut(o, prism(U, A((x - 13, 136), (x - 9, 130), (x + 9, 130), (x + 13, 136), (x + 9, 142), (x - 9, 142)), .5, bev=0))
    box(R, (.09, .05, .62), (0, A.y(136), A.z(480)), .004)
    ART.line('LR', A((54, 168), (404, 168), (416, 161), (548, 161), (560, 168), (590, 168)), .009, -.8, None, .06); ART.line('LR', A((54, 188), (590, 186)), .008, -.7, None, .05); ART.line('LR', A((85, 122), (85, 162)), .008, -.7, None, .07)
    ART.poly('LR', A((94, 131), (170, 131), (170, 137), (94, 137)), -.7, None, .07); ART.line('LR', A((60, 246), (268, 224), (350, 216), (470, 200)), .007, -.4, None, .05)
    for x, y in ((60, 130), (60, 142), (62, 176), (62, 218), (78, 216), (72, 240), (272, 198), (355, 196), (366, 196), (382, 196), (369, 138), (369, 152), (566, 158), (578, 158)): bolt(S, (.078 if y > 164 else .087, A.y(y), A.z(x)), .013); bolt(S, (-.078 if y > 164 else -.087, A.y(y), A.z(x)), .013)
    screws(S, R, A, .072, ((170, 216), (230, 201)), .017); screws(S, R, A, .088, ((573, 135), (575, 177)), .018); prism(S, A((108, 172), (136, 170), (138, 180), (112, 184)), .02, .092, .006, 1); bolt(BR, (.104, A.y(177), A.z(130)), .018)
    ART.text('L', 'RIFLE 5.56MM L85', A.z(420), A.y(177), .026, -.6, 'a9aca8', .08); ART.text('L', 'A4 1986 R', A.z(230), A.y(214), .025, -.6, None, .06); ART.text('R', 'L85 5.56', A.z(440), A.y(177), .026, -.6, 'a9aca8', .08)
    rail(D, A.z(586), A.z(300), A.y(115) - .003, .125, .08); tmarks(A.z(586), A.z(300), .08, A.y(115) + .06)
    prism(G, A((96, 116), (112, 111), (268, 111), (286, 116), (286, 122), (96, 122)), .13, bev=.018, seg=2) # cheek piece
    # butt plate
    bt = prism(G, A((16, 118), (24, 112), (48, 112), (50, 254), (96, 250), (94, 262), (52, 288), (32, 288), (30, 196)), .146, bev=.024, seg=3)
    for i in range(11): box(R, (.12, .010, .014), (0, A.y(126 + i * 14), A.z(19.5 + i * 1.25)), .003, seg=1)
    prism(D, A((36, 172), (44, 170), (46, 226), (38, 228)), .15, bev=.006); sweep(S, A((44, 176), (50, 182), (50, 220), (44, 226)), .02, .014, .003)
    # magazine housing
    mw = prism(U, A((266, 228), (360, 220), (360, 256), (272, 264)), .176, bev=.010); pads(U, A((284, 242), (342, 238), (342, 250), (284, 254)), .010, .089, .004)
    sweep(U, A((264, 265), (364, 256)), .186, .02, .005); box(D, (.02, .05, .05), (-.094, A.y(232), A.z(300)), .007); ribs(R, 4, (-.105, A.y(228), A.z(300)), (0, -.010, 0), (.006, .004, .04), .001)
    # grip and trigger group forward of it
    gr = prism(G, A((468, 194), (552, 194), (554, 244), (534, 246), (524, 262), (508, 318), (518, 348), (516, 356), (498, 357), (444, 344), (442, 332), (458, 282), (496, 230), (490, 216), (468, 208)), .142, bev=.032, seg=3)
    ART.dots('LR', A((498, 240), (528, 252), (504, 318), (506, 344), (454, 332), (470, 280)), .015, .0048, .7, .05); ART.line('LR', A((474, 204), (548, 202)), .007, -.5, None, .05)
    sweep(S, curve(A((552, 236), (566, 248), (592, 250), (616, 238), (620, 220), (606, 204), (588, 202)), 4), .046, .014)
    # fore-end: rails on all four sides over a vented core
    z0, z1, y0 = A.z(592), A.z(886), A.y(166)
    hg = oct8(D, z0, A.z(764), y0 + .02, .092, .112, .030); fr = oct8(D, A.z(760), z1, y0, .088, .088, .028)
    for i in range(4): hole(hg, D, .022, A.z(608 + i * 21), A.y(148))
    for i in range(6): hole(fr, D, .014, A.z(806 + i * 14), A.y(153))
    for s in (-1, 1): siderail(D, z1 + .01, z0 - .01, s * .086, A.y(178), .105)
    siderail(D, z1 + .01, z0 - .06, 0, A.y(192), .115, True); rail(D, A.z(760), A.z(596), A.y(131), .115, .08)
    for s in (-1, 1): screws(S, R, A, .086, ((778, 151), (690, 148)), .013)
    prism(D, A((758, 134), (764, 108), (792, 106), (800, 122), (800, 150), (758, 150)), .13, bev=.012); lathe(S, [(0, .03), (.05, .03), (.056, .02)], (0, A.y(128), A.z(796)), n=14) # gas block and its plug
    yb = A.y(151); lathe(S, [(0, .05), (.03, .05), (.036, .038), (A.z(886) - A.z(926), .038)], (0, yb, A.z(886)), n=20); thread(S, yb, A.z(926) - .055, .036); boreend(R, yb, A.z(926) - .058)
    group('Bolt'); box(BR, (.06, A.y(133) - A.y(158), .345), (.040, A.y(145), A.z(280)), .008); box(D, (.064, .012, .17), (.041, A.y(152), A.z(300)), .003, seg=1); box(S, (.066, .014, .09), (.041, A.y(138), A.z(248)), .003, seg=1)
    group('Charge') # the tall curved handle standing out on the right
    sweep(S, curve(A((362, 100), (356, 116), (348, 132), (346, 150)), 4), .024, .026).data.transform(T((.118, 0, 0))); cyl(S, .018, .08, (.09, A.y(148), A.z(346)), 'x', 12, .004); prism(S, A((334, 146), (356, 146), (356, 152), (334, 152)), .04, .100, .005, 1)
    group('Trigger'); sweep(D, curve(A((568, 200), (572, 218), (578, 230), (590, 240)), 4), .034, .02)
    group('Mag')
    f, b = mag_curve(A, M['magsteel'], ((358, 236), (358, 290), (368, 350), (386, 394)), ((272, 244), (276, 300), (288, 366), (306, 426)), .118, (.18, .5, .8))
    sweep(S, A((304, 430), (388, 397)), .132, .018, .005); ART.text('LR', '5.56', A.z(330), A.y(300), .03, -.4, None, .04)
    group('Body')

# ===== AUG A2: one moulded green stock, waffled see-through magazine, folding foregrip taken off for the attachments =====
def aug():
    M = mats(); G, D, S, R, BR, PL, U = [M[k] for k in ('aug', 'dark', 'grey', 'rubber', 'bare', 'plast', 'black')]
    A = P(408, 208, .0034)
    st = prism(G, A((6, 112), (14, 98), (30, 80), (464, 77), (466, 112), (462, 128), (622, 128), (622, 146), (600, 148), (574, 164), (478, 284), (466, 290), (380, 290), (375, 280), (382, 238), (402, 200), (412, 180), (408, 158), (394, 152), (354, 154), (316, 166), (314, 184), (220, 200), (176, 226), (128, 256), (122, 266), (130, 280), (124, 288), (42, 288)), .188, bev=.036, seg=3)
    cut(st, prism(G, A((470, 152), (500, 150), (540, 156), (536, 178), (462, 274), (440, 274), (428, 258), (450, 200), (468, 186)), .5, bev=0)) # the hand-sized guard
    cut(st, box(G, (.12, A.y(86) - A.y(98), .32), (.10, A.y(92), A.z(252)), 0)) # ejection port, right
    pads(G, A((206, 86), (300, 86), (300, 98), (206, 98)), .006, .092, .004)[1].data.transform(T((-.05, 0, 0))) # the blanked port on the left
    for s in (-1, 1): prism(G, A((26, 118), (462, 112), (462, 117), (312, 124), (312, 136), (26, 126)), .030, s * .092, .006, 1)
    ART.line('LR', A((24, 122), (308, 130)), .012, -.8, None, .07); ART.line('LR', A((464, 114), (640, 114)), .007, -.4, None, .07); ART.line('LR', A((42, 116), (56, 280)), .008, -.6, None, .06); ART.line('LR', A((320, 148), (398, 148), (416, 162), (414, 186), (390, 226), (382, 282)), .006, -.3, None, .06)
    prism(R, A((4, 114), (12, 98), (24, 92), (32, 106), (56, 284), (40, 290)), .196, bev=.018, seg=2)
    for i in range(12): box(R, (.15, .010, .014), (0, A.y(122 + i * 13.5), A.z(9.5 + i * 2.7)), .003, seg=1)
    prism(U, A((311, 125), (331, 125), (331, 142), (311, 142)), .196, bev=.006); prism(U, A((443, 132), (456, 132), (456, 145), (443, 145)), .205, bev=.006); bolt(D, (.105, A.y(138), A.z(449)), .012) # takedown button; safety
    screws(D, R, A, .088, ((34, 83), (47, 160), (68, 278), (206, 179), (312, 163)), .013)
    prism(U, A((176, 214), (212, 196), (218, 200), (190, 219), (178, 218)), .10, bev=.006) # magazine catch
    ART.dots('LR', A((416, 200), (450, 196), (420, 280), (388, 280), (392, 240)), .015, .0045, .6, .06); ART.text('L', 'AUG A2', A.z(500), A.y(141), .028, -.6, None, .07); ART.text('L', '5.56x45', A.z(155), A.y(102), .028, -.5, None, .07); ART.text('R', 'AUG 5.56', A.z(500), A.y(141), .028, -.6, None, .07)
    # receiver: cast tube with the scope rail standing on it
    rc = prism(U, A((464, 84), (560, 82), (590, 86), (708, 88), (714, 94), (714, 126), (704, 128), (470, 128), (464, 120)), .124, bev=.022, seg=3)
    prism(U, A((468, 100), (536, 98), (538, 116), (470, 118)), .150, bev=.008)
    for x in (490, 516): bolt(D, (.077, A.y(108), A.z(x)), .012); bolt(D, (-.077, A.y(108), A.z(x)), .012)
    ART.line('LR', A((540, 92), (640, 92)), .008, -.6, None, .04); ART.text('L', 'S-A2 0719', A.z(610), A.y(108), .025, -.6, 'a9aca8', .04)
    for i in range(8): box(U, (.080, .010, .012), (0, A.y(85), A.z(545 + i * 6)), .003, seg=1)
    prism(U, A((416, 50), (580, 50), (606, 54), (640, 70), (660, 86), (640, 88), (606, 76), (600, 66), (490, 66), (488, 84), (466, 84), (466, 66), (416, 66)), .082, bev=.012)
    rail(U, A.z(582), A.z(372), A.y(53), .125, .08); tmarks(A.z(582), A.z(372), .08, A.y(53) + .06); prism(U, A((372, 50), (584, 50), (584, 56), (372, 56)), .095, bev=.006)
    # barrel with its quick-change collar, gas block and the pivot for the grip
    yb = A.y(102); lathe(D, [(0, .062), (.05, .062), (.06, .054), (.09, .054)] + [q for i in range(5) for q in ((.095 + i * .012, .050), (.100 + i * .012, .055))] + [(.16, .046)], (0, yb, A.z(712)), n=22)
    lathe(S, [(0, .046), (A.z(742) - A.z(862), .046), (A.z(742) - A.z(864), .038), (A.z(742) - A.z(904), .038)], (0, yb, A.z(742)), n=20); thread(S, yb, A.z(904) - .055, .036); boreend(R, yb, A.z(904) - .058)
    lathe(S, [(0, .030), (A.z(690) - A.z(722), .030), (A.z(690) - A.z(728), .040), (A.z(690) - A.z(735), .034)], (0, A.y(120), A.z(690)), n=16); prism(D, A((644, 126), (676, 126), (672, 148), (650, 148)), .085, bev=.010); cyl(S, .02, .10, (0, A.y(138), A.z(661)), 'x', 12, .004)
    sweep(U, curve(A((476, 126), (470, 146), (474, 160)), 3), .10, .012)
    group('Bolt'); box(BR, (.05, A.y(87) - A.y(97), .305), (.062, A.y(92), A.z(252)), .005); box(D, (.054, .008, .15), (.063, A.y(92), A.z(262)), .002, seg=1)
    group('Charge') # left side, slides in the receiver's slot
    cyl(S, .016, .07, (-.085, A.y(97), A.z(606)), 'x', 12, .003); prism(U, A((598, 88), (614, 88), (616, 106), (600, 106)), .055, -.135, .012); ribs(R, 4, (-.164, A.y(97), A.z(602)), (0, 0, -.012), (.006, .045, .005), .001)
    group('Trigger'); prism(D, A((470, 150), (490, 150), (492, 168), (486, 184), (478, 188), (472, 176)), .04, bev=.010)
    group('Mag') # smoked plastic with a waffle of ribs over the rounds
    f, b = mag_curve(A, PL, ((312, 158), (316, 210), (328, 262), (342, 310)), ((226, 172), (232, 226), (242, 282), (258, 336)), .112, (.06, .36, .66, .95)); n = len(f)
    for s in (-1, 1):
        for i in range(6): t = (.18 + i * .15) * (n - 1); k = int(t); u = t - k; q = [tuple(l[k][j] + (l[k + 1][j] - l[k][j]) * u for j in (0, 1)) for l in (b, f)]; sweep(PL, q, .012, .018, .003).data.transform(T((s * .057, 0, 0)))
        for i in range(6): t = (.25 + i * .15) * (n - 1); k = int(min(t, n - 2)); u = t - k; p, q = [tuple(l[k][j] + (l[k + 1][j] - l[k][j]) * u for j in (0, 1)) for l in (b, f)]; sweep(M['fde2'], [tuple(p[j] + (q[j] - p[j]) * a for j in (0, 1)) for a in (.12, .9)], .03, .014, .003).data.transform(T((s * .0425, 0, 0)))
    prism(U, A((252, 336), (340, 304), (346, 310), (344, 318), (260, 346)), .134, bev=.010)
    group('Body')

# ===== G36C: short G36 with the rail bridge over the receiver and the folding stock =====
def g36():
    M = mats(); U, D, S, R, BR, PL = [M[k] for k in ('plast', 'black', 'grey', 'rubber', 'bare', 'dark')]
    A = P(415, 218, .0034)
    rc = prism(U, A((336, 102), (352, 90), (480, 88), (496, 92), (496, 100), (700, 100), (706, 112), (700, 160), (640, 166), (636, 214), (606, 220), (492, 236), (490, 206), (440, 204), (400, 208), (372, 206), (362, 190), (336, 188)), .196, bev=.026, seg=3)
    cut(rc, box(U, (.11, A.y(124) - A.y(144), .36), (.09, A.y(134), A.z(555)), 0)) # ejection port, right
    pads(U, A((500, 128), (608, 128), (608, 146), (500, 146)), .008, .100, .006)[1].data.transform(T((-.06, 0, 0)))
    pads(U, A((372, 172), (390, 158), (438, 156), (442, 200), (384, 204)), .010, .100, .006); pads(U, A((508, 172), (616, 172), (628, 186), (608, 214), (508, 226)), .010, .100, .006)
    ART.line('LR', A((346, 112), (700, 112)), .008, -.6, None, .08); ART.line('LR', A((356, 100), (490, 100)), .007, -.5, None, .08); ART.line('LR', A((500, 168), (636, 168)), .008, -.7, None, .08)
    # the bridge: rear sight tower, long rail over a gap, front post block
    br = prism(U, A((357, 92), (358, 62), (384, 42), (414, 40), (420, 62), (736, 62), (752, 64), (760, 72), (774, 72), (796, 88), (802, 90), (802, 128), (760, 128), (748, 112), (744, 80), (732, 74), (694, 74), (660, 88), (640, 86), (616, 74), (572, 74), (552, 86), (496, 88), (490, 94)), .108, bev=.014)
    cut(br, box(U, (.050, .09, .62), (0, A.y(40), A.z(392)), 0)); rail(D, A.z(738), A.z(422), A.y(62) - .003, .125, .08); tmarks(A.z(738), A.z(422), .08, A.y(62) + .06)
    for x, y in ((374, 78), (388, 78), (480, 80), (404, 50), (792, 98)): bolt(S, (.055, A.y(y), A.z(x)), .013); bolt(S, (-.055, A.y(y), A.z(x)), .013)
    # fore-end: rounded shell, side rails, rail under it
    fe = prism(U, A((640, 162), (664, 116), (760, 112), (802, 124), (900, 124), (908, 130), (912, 176), (880, 178), (700, 166), (650, 178)), .190, bev=.034, seg=3)
    cp = prism(U, A((804, 124), (806, 98), (814, 94), (872, 96), (890, 106), (900, 126)), .150, bev=.028, seg=3)
    for x in (828, 868): cut(cp, box(U, (.5, .024, .075), (0, A.y(110), A.z(x)), 0))
    for s in (-1, 1):
        siderail(D, A.z(898), A.z(778), s * .090, A.y(139), .10)
        for x in (784, 892): cyl(S, .022, .02, (s * .118, A.y(139), A.z(x)), 'x', 14, .004); box(R, (.024, .006, .034), (s * .118, A.y(139), A.z(x)), 0)
    siderail(D, A.z(894), A.z(692), 0, A.y(180), .115, True); prism(D, A((690, 164), (896, 170), (896, 186), (690, 186)), .09, bev=.006)
    ART.line('LR', A((670, 124), (656, 158), (700, 160), (770, 164), (905, 166)), .007, -.6, None, .07); screws(D, R, A, .094, ((646, 170), (355, 166)), .016)
    # selector, bolt catch and magazine catch
    for s in (-1, 1):
        cyl(PL, .036, .022, (s * .106, A.y(172), A.z(424)), 'x', 18, .006); xf(box(PL, (.020, .026, .10), (0, 0, 0), .007), (s * .120, A.y(177), A.z(434)), (-34, 0, 0)); box(PL, (.024, .042, .085), (s * .102, A.y(192), A.z(512)), .008)
    for i, x in enumerate((388, 398, 408)): ART.text('LR', 'SEF'[i], A.z(x), A.y(188), .026, -.4, ('d8d8d4', 'c2402e', 'c2402e')[i], .08)
    ART.text('L', 'G36C  5.56x45', A.z(560), A.y(198), .034, -.6, '8b8e8b', .08); ART.text('L', '84-012036', A.z(565), A.y(212), .025, -.5, None, .08); ART.text('R', '5.56x45', A.z(560), A.y(200), .034, -.6, '8b8e8b', .08)
    # grip, guard
    prism(U, A((364, 190), (440, 196), (438, 212), (424, 244), (384, 326), (374, 332), (322, 308), (318, 300), (352, 246), (370, 212)), .150, bev=.034, seg=3)
    ART.dots('LR', A((376, 216), (424, 220), (378, 318), (330, 298), (360, 250)), .015, .0048, .7, .05); ART.line('LR', A((326, 302), (376, 326)), .008, -.7, None, .04)
    for i in range(8): box(R, (.07, .010, .010), (0, A.y(226 + i * 9), A.z(366 - i * 5.4)), .003, rot=(30, 0, 0), seg=1)
    sweep(U, curve(A((424, 236), (436, 246), (470, 248), (490, 244), (498, 226)), 4), .064, .016); prism(PL, A((500, 230), (508, 230), (506, 252), (500, 254)), .07, bev=.006)
    # barrel
    yb = A.y(140); lathe(S, [(0, .05), (.02, .05), (.026, .038), (A.z(908) - A.z(922), .038)], (0, yb, A.z(908)), n=20); thread(S, yb, A.z(922) - .055, .036); boreend(R, yb, A.z(922) - .058)
    # stock: folds to the right on a big hinge; two openings
    prism(D, A((322, 92), (346, 88), (348, 190), (312, 190), (314, 180), (322, 176)), .168, bev=.014); cyl(S, .024, A.y(90) - A.y(190), (.092, A.y(140), A.z(334)), 'y', 14, .005)
    st = prism(U, A((56, 119), (218, 121), (258, 118), (300, 100), (324, 90), (322, 188), (212, 190), (150, 214), (96, 262), (70, 297), (54, 298)), .110, bev=.022, seg=3)
    cut(st, prism(U, A((62, 131), (200, 130), (202, 180), (196, 186), (138, 200), (86, 218), (66, 222)), .5, bev=0)); cut(st, prism(U, A((214, 138), (276, 138), (281, 144), (281, 176), (276, 181), (216, 181), (212, 174), (212, 144)), .5, bev=0))
    prism(R, A((28, 124), (36, 116), (56, 117), (54, 298), (34, 298), (25, 288)), .124, bev=.018, seg=2)
    for i in range(12): box(R, (.10, .010, .012), (0, A.y(130 + i * 14), A.z(29 - i * .2)), .003, seg=1)
    prism(U, A((56, 150), (66, 154), (84, 196), (80, 216), (56, 218)), .07, bev=.010); screws(S, R, A, .034, ((74, 204),), .013); ART.line('LR', A((60, 125), (250, 125), (316, 104)), .007, -.5, None, .03)
    group('Bolt'); box(BR, (.05, A.y(126) - A.y(142), .345), (.066, A.y(134), A.z(555)), .006); box(D, (.054, .010, .16), (.067, A.y(131), A.z(560)), .002, seg=1)
    group('Charge') # lies along the top under the bridge, tips out to the left
    cyl(S, .017, A.z(500) - A.z(700), (0, A.y(97), A.z(600)), 'z', 12, .003); lathe(PL, [(0, .018), (.02, .026), (.10, .030), (.115, .022)], (-.05, A.y(97), A.z(505)), (0, 90, 0), 16); box(PL, (.11, .034, .05), (-.02, A.y(97), A.z(505)), .008)
    group('Trigger'); sweep(D, curve(A((448, 204), (452, 222), (456, 234), (466, 244)), 4), .036, .02)
    group('Mag') # ribbed smoked plastic
    f, b = mag_curve(A, PL, ((608, 206), (610, 262), (622, 316), (638, 360)), ((520, 216), (526, 272), (538, 328), (554, 384)), .116, (.10, .56, .66)); n = len(f)
    for s in (-1, 1):
        for i in range(6): k = 4 + i * 2; p, q = b[min(k, n - 1)], f[min(k, n - 1)]; [sweep(PL, [tuple(p[j] + (q[j] - p[j]) * a for j in (0, 1)) for a in ab], .012, .014, .003).data.transform(T((s * .058, 0, 0))) for ab in ((.14, .5), (.72, .96))]
    prism(U, A((548, 386), (640, 356), (644, 368), (556, 401)), .138, bev=.010); cyl(S, .012, .13, (0, A.y(372), A.z(596)), 'x', 10, .002)
    group('Body')

# ===== 416-C: AR receiver, quad rail, tube-and-wire stock =====
def c416():
    M = mats(); U, D, S, R, BR, PL = [M[k] for k in ('black', 'dark', 'grey', 'rubber', 'bare', 'plast')]
    ar(M, U, U, D, M['magsteel'], '4160', 1370)
    A = P(430, 245, .00304)
    pads(U, ARA((660, 298), (800, 298), (800, 340), (676, 340)), .008, .074, .004); ART.text('L', '416-C', ARA.z(905), ARA.y(312), .036, -.7, 'a9aca8', .07)
    # broad grip with a swell at the back and a finger step
    g = prism(PL, A((372, 196), (428, 198), (428, 262), (420, 290), (426, 296), (412, 330), (404, 352), (406, 362), (398, 367), (322, 366), (320, 356), (330, 316), (352, 272), (372, 244)), .152, bev=.036, seg=3)
    ART.dots('LR', A((376, 240), (416, 236), (414, 292), (398, 350), (334, 350), (346, 296)), .015, .0048, .7, .05); prism(D, A((342, 357), (372, 357), (372, 363), (342, 363)), .156, bev=.004); ART.line('LR', A((324, 353), (400, 354)), .007, -.6, None, .04)
    for i in range(9): box(R, (.07, .010, .010), (0, A.y(268 + i * 9), A.z(357 - i * 3.6)), .003, rot=(20, 0, 0), seg=1)
    # quad rail: four rails, long vents along the shoulders
    z0, z1, y0 = ARA.z(1010), ARA.z(1370), ARA.y(235); h = .092
    hg = oct8(U, z0, z1, y0, h, h, .028)
    for i in range(4): slots(hg, U, [z0 - .12 - i * .165], .085, y0 + .072, (.12, .028, .105))
    for i in range(4): slots(hg, U, [z0 - .12 - i * .165], .085, y0 - .072, (.12, .028, .105))
    for s in (-1, 1): siderail(U, z1 + .01, z0 - .02, s * h, y0, .105)
    siderail(U, z1 + .01, z0 - .02, 0, y0 - h, .115, True); box(U, (.205, .20, .04), (0, y0, z0 - .02), .012); prism(D, [(z0 - .10, y0 - .10), (z0 - .22, y0 - .10), (z0 - .22, y0 - .04), (z0 - .10, y0 - .04)], .02, -.118, .006); cyl(S, .02, .02, (-.13, y0 - .07, z0 - .16), 'x', 12, .004)
    lathe(D, [(0, .075), (.02, .075), (.03, .06), (.05, .06)], (0, y0, z1 + .01), n=20); prism(D, [(z1 + .03, y0 - .09), (z1 - .03, y0 - .09), (z1 - .035, y0 - .20), (z1 + .01, y0 - .22)], .04, bev=.008); loop(S, (0, y0 - .20, z1 - .01), .032, .008, 'x', 1.2)
    lathe(D, [(0, .026), (.03, .026), (.036, .018)], (0, y0 + .055, z1 - .02), n=12)
    rail(D, z1 + .02, .145, ARA.y(177), .125, .08); tmarks(z1 + .02, .145, .08, ARA.y(177) + .06)
    zt = z1 - .12; lathe(S, [(0, .042), (.12, .042)], (0, y0, z1 + .02), n=20); thread(S, y0, zt - .055, .036); boreend(R, y0, zt - .058)
    # stock: receiver cap, bare alloy sleeve, end cap, two wires and the shoulder loop
    lathe(D, [(0, .070), (.03, .074), (.10, .074), (.115, .066)], (0, ARA.y(240), ARA.z(522) - .01), (0, 180, 0), 24); lathe(M['bare'], [(0, .070), (.01, .074), (.20, .074), (.21, .07)], (0, ARA.y(240), ARA.z(522) + .10), (0, 180, 0), 24)
    lathe(D, [(0, .076), (.09, .076), (.11, .066), (.115, .03)], (0, ARA.y(240), ARA.z(522) + .31), (0, 180, 0), 24)
    for i in range(3): bolt(S, (-.076, ARA.y(240) + .03 - i * .03, ARA.z(522) + .13 + i * .06), .009)
    yw = ARA.y(240) - .085; zb = ARA.z(522) + .92
    for s in (-1, 1): cyl(S, .014, .90, (s * .058, yw, ARA.z(522) + .47), 'z', 12, .003)
    prism(D, [(ARA.z(522) + .02, yw - .03), (ARA.z(522) + .16, yw - .03), (ARA.z(522) + .16, yw + .05), (ARA.z(522) + .02, yw + .05)], .15, bev=.010); cyl(S, .02, .04, (0, yw - .045, ARA.z(522) + .09), 'y', 12, .004)
    bt = prism(PL, [(zb - .09, .43), (zb - .05, .47), (zb + .06, .47), (zb + .09, .42), (zb + .095, .14), (zb + .06, -.10), (zb - .03, -.10), (zb - .06, .12), (zb - .10, .24)], .150, bev=.030, seg=3); cut(bt, prism(PL, [(zb - .03, .42), (zb + .03, .43), (zb + .045, .36), (zb + .03, .24), (zb - .02, .22), (zb - .045, .30)], .5, bev=0))
    prism(R, [(zb + .075, .44), (zb + .105, .40), (zb + .11, .12), (zb + .075, -.09), (zb + .05, -.08), (zb + .075, .14)], .156, bev=.010)
    for i in range(9): box(R, (.12, .010, .012), (0, .38 - i * .045, zb + .112 - max(0, i - 6) * .007), .003, seg=1)
    group('Mag'); f = ARA((1034, 674))[0]; ART.text('LR', '5.56', ARA.z(930), ARA.y(530), .07, -.2, '4f93a8', .04)
    group('Body')

# ===== SR-25: the AR pattern grown to 7.62: longer receiver, straight 20-round box, long rail, solid triangle stock =====
def sr25():
    M = mats(); U, D, S, R, BR, PL = [M[k] for k in ('black', 'dark', 'grey', 'rubber', 'bare', 'plast')]
    n0 = set(bpy.context.collection.objects); ar(M, U, U, D, M['magsteel'], '2510', 1000)
    A = P(672, 191, .0040, True); k = 1.10
    for o in set(bpy.context.collection.objects) - n0:
        if o['g'] == 'Mag': bpy.data.objects.remove(o)
        else: o.data.transform(Matrix.Scale(k, 4, (0, 0, 1)))
    ART.clear() # its drawings were for the shorter receiver: drawn again here
    B = lambda *p: [(z * k, y) for z, y in ARA(*p)]
    ART.line('LR', B((612, 268), (790, 277), (985, 282), (1003, 278)), .007, -.9, None, .06); ART.line('LR', B((1000, 180), (1000, 290)), .007, -.7, None, .06); ART.line('L', B((590, 252), (985, 252)), .006, -.4, None, .06)
    ART.poly('LR', B((845, 305), (972, 305), (972, 382), (838, 404)), -.45, None, .075); ART.text('L', 'SR-25', ARA.z(905) * k, ARA.y(326), .044, -.6, 'a9aca8', .07); ART.text('L', '7.62x51', ARA.z(905) * k, ARA.y(352), .034, -.6, 'a9aca8', .07); ART.text('L', 'KS02510', ARA.z(905) * k, ARA.y(374), .025, -.5, None, .07); ART.text('R', '7.62', ARA.z(905) * k, ARA.y(340), .04, -.6, None, .07)
    ART.text('L', 'S', ARA.z(624) * k, ARA.y(294), .026, -.5, 'd8d8d4', .06); ART.text('L', '1', ARA.z(655) * k, ARA.y(287), .026, -.5, 'c2402e', .06)
    # ribbed grip
    prism(PL, A((638, 150), (668, 150), (670, 168), (684, 200), (712, 242), (708, 250), (668, 258), (660, 254), (662, 240), (646, 206), (640, 200), (644, 190), (634, 176)), .146, bev=.034, seg=3)
    ART.dots('LR', A((654, 178), (670, 176), (704, 238), (672, 246), (656, 206)), .015, .0048, .8, .05)
    for i in range(9): box(R, (.07, .010, .010), (0, A.y(178 + i * 7), A.z(672 + i * 4.3)), .003, rot=(-28, 0, 0), seg=1)
    # long rail with keyed vents
    z0, z1, y0 = ARA.z(1012) * k, A.z(158), ARA.y(235); h = .092; L = z0 - z1
    hg = oct8(U, z0, z1, y0, h, h, .030); m = 9
    for i in range(m): slots(hg, U, [z0 - .11 - i * (L - .2) / (m - 1)], .085, y0 + .070, (.12, .034, .085)); slots(hg, U, [z0 - .11 - i * (L - .2) / (m - 1)], .085, y0 - .070, (.12, .034, .085))
    for s in (-1, 1): siderail(U, z1 + .02, z0 - .04, s * h, y0, .10)
    siderail(U, z1 + .02, z0 - .04, 0, y0 - h, .115, True); rail(D, z1 + .02, .155, ARA.y(177), .125, .08); tmarks(z1 + .02, .155, .08, ARA.y(177) + .06); box(U, (.205, .20, .05), (0, y0, z0 - .02), .012)
    for s in (-1, 1): # the bracket halfway along
        prism(S, [(-1.10, y0 + .075), (-1.32, y0 + .075), (-1.32, y0 - .055), (-1.10, y0 - .055)], .034, s * .132, .008); prism(U, [(-1.17, y0 + .035), (-1.27, y0 + .035), (-1.27, y0 - .03), (-1.17, y0 - .03)], .02, s * .156, .008)
        for z in (z0 - .05, z1 + .06): cyl(S, .020, .02, (s * .104, y0, z), 'x', 14, .004)
    lathe(D, [(0, .07), (.03, .07), (.04, .055), (.09, .055)], (0, y0, z1 + .01), n=20)
    zt = A.z(84); lathe(S, [(0, .046), (.18, .046), (.19, .056), (.26, .056), (.27, .044), (z1 + .02 - zt, .044)], (0, y0, z1 + .02), n=22); thread(S, y0, zt - .055, .040); boreend(R, y0, zt - .058, .020)
    # stock
    yt = ARA.y(240); lathe(D, [(0, .062), (.02, .062), (.03, .052), (.80, .052)], (0, yt, ARA.z(526) * k), (0, 180, 0), 22)
    prism(PL, A((716, 82), (896, 82), (904, 90), (902, 112), (880, 122), (760, 122), (716, 110)), .150, bev=.034, seg=3)
    st = prism(PL, A((752, 120), (878, 112), (900, 106), (944, 82), (956, 82), (966, 92), (948, 206), (940, 210), (898, 210), (878, 190), (868, 168), (848, 142), (780, 136), (756, 128)), .120, bev=.018, seg=3)
    pads(U, A((872, 142), (900, 126), (934, 124), (938, 180), (928, 196), (898, 196)), .008, .061, .005); prism(R, A((950, 80), (960, 80), (970, 92), (952, 208), (940, 212), (938, 204), (954, 100)), .130, bev=.012)
    for i in range(8): box(R, (.10, .010, .012), (0, A.y(98 + i * 14), A.z(964.5 - i * 2.1)), .003, seg=1)
    screws(S, R, A, .060, ((852, 96), (853, 120), (870, 152), (910, 190), (946, 114)), .013); prism(D, A((762, 126), (776, 126), (774, 142), (764, 140)), .10, bev=.006); ART.line('LR', A((724, 112), (890, 108)), .007, -.5, None, .05); ART.line('LR', A((874, 158), (918, 194)), .014, -.7, None, .05)
    group('Mag')
    f, b = [(z * k, y) for z, y in ARA((968, 382), (968, 450), (970, 548))], [(z * k, y) for z, y in ARA((842, 380), (842, 460), (842, 566))]
    prism(M['magsteel'], f + b[::-1], .124, bev=.010); ribbed(M['magsteel'], A, f, b, .063, (.2, .4, .6, .8)); sweep(S, [(b[-1][0] + .01, b[-1][1] - .008), (f[-1][0] - .01, f[-1][1] - .008)], .138, .02, .005)
    group('Body')

# ===== M249: belt-fed, cloth pouch under it, carry handle, heavy ribbed fore-end =====
def m249():
    M = mats(); U, D, S, R, BR, PL, PO = [M[k] for k in ('black', 'dark', 'grey', 'rubber', 'bare', 'plast', 'pouch')]
    A = P(330, 190, .0038)
    rc = prism(U, A((228, 100), (232, 92), (520, 92), (524, 100), (524, 148), (408, 150), (404, 160), (240, 160), (228, 146), (222, 126)), .200, bev=.012)
    cut(rc, box(U, (.10, A.y(106) - A.y(124), .24), (.09, A.y(115), A.z(456)), 0))
    pads(U, A((236, 116), (400, 116), (400, 142), (236, 142)), .008, .102, .004); pads(U, A((236, 146), (400, 146), (400, 156), (240, 156)), .010, .101, .004); prism(U, A((206, 74), (214, 72), (234, 78), (236, 158), (222, 150), (212, 112)), .17, bev=.014)
    # feed cover with its pressed bulges and the rail on it, rear hinge
    cv = prism(U, A((236, 94), (236, 80), (250, 70), (470, 66), (486, 74), (492, 92)), .176, bev=.020, seg=3); pads(U, A((254, 82), (330, 78), (340, 70), (400, 70), (408, 84), (396, 90), (254, 90)), .012, .088, .006)
    rail(D, A.z(474), A.z(296), A.y(68) - .004, .125, .08); tmarks(A.z(474), A.z(296), .08, A.y(68) + .06); cyl(S, .026, .19, (0, A.y(78), A.z(488)), 'x', 14, .004); box(D, (.21, .03, .06), (0, A.y(86), A.z(246)), .008)
    # feed tray and what sticks out of its left side
    prism(S, A((400, 92), (492, 92), (492, 100), (400, 100)), .25, bev=.006); prism(D, A((404, 62), (490, 62), (490, 68), (404, 68)), .05, -.075, .006)
    ART.line('LR', A((230, 112), (400, 112)), .008, -.6, None, .08); ART.line('LR', A((236, 144), (520, 144)), .007, -.5, None, .08)
    for x, y in ((226, 97), (242, 151), (320, 151), (346, 143), (372, 143), (398, 152), (494, 98), (506, 126)): bolt(S, (.106, A.y(y), A.z(x)), .018); bolt(S, (-.106, A.y(y), A.z(x)), .018)
    screws(S, R, A, .104, ((226, 97), (394, 152)), .022); ART.text('L', 'M249', A.z(316), A.y(128), .044, -.6, 'a9aca8', .08); ART.text('L', '5.56MM  SN 24906', A.z(316), A.y(138), .026, -.5, '8b8e8b', .08); ART.text('R', 'M249 5.56', A.z(316), A.y(130), .036, -.6, 'a9aca8', .08)
    ART.poly('L', A((250, 126), (258, 126), (254, 119)), -.2, 'd8b43a', .08)
    # grip and guard
    prism(PL, A((302, 160), (346, 162), (342, 186), (320, 262), (312, 268), (262, 254), (258, 248), (290, 200), (304, 176)), .150, bev=.032, seg=3)
    for i in range(11): pads(R, [(z, y) for z, y in A((298 - i * 2.6, 186 + i * 6.4), (334 - i * 1.6, 190 + i * 6.4), (334 - i * 1.6, 193 + i * 6.4), (298 - i * 2.6, 189 + i * 6.4))], .008, .074, .002)
    sweep(S, curve(A((346, 170), (350, 194), (364, 202), (392, 200), (402, 188), (404, 160)), 4), .056, .012); box(S, (.23, .03, .03), (0, A.y(158), A.z(344)), .006)
    # fore-end: vented sheet over the barrel, ribbed hand guard under it
    tp = prism(U, A((524, 92), (540, 76), (712, 72), (742, 84), (752, 92), (752, 104), (524, 104)), .130, bev=.014)
    for i in range(6): hole(tp, U, .018, A.z(570 + i * 26), A.y(80))
    hg = prism(PL, A((512, 92), (700, 92), (716, 98), (716, 116), (690, 122), (670, 128), (658, 142), (654, 172), (640, 176), (514, 172)), .220, bev=.034, seg=3)
    for i in range(4): pads(PL, A((522, 108 + i * 16), (600 if i < 2 else 648, 108 + i * 16), (600 if i < 2 else 648, 114 + i * 16), (522, 114 + i * 16)), .012, .112, .006)
    for s in (-1, 1): siderail(D, A.z(700), A.z(614), s * .098, A.y(108), .085)
    siderail(D, A.z(638), A.z(524), 0, A.y(174), .115, True)
    # gas tube and regulator, bipod lug, rear carry handle
    lathe(S, [(0, .034), (A.z(710) - A.z(766), .034), (A.z(710) - A.z(768), .050), (A.z(710) - A.z(782), .050), (A.z(710) - A.z(784), .038), (A.z(710) - A.z(812), .038), (A.z(710) - A.z(814), .062), (A.z(710) - A.z(828), .062), (A.z(710) - A.z(830), .04)], (0, A.y(124), A.z(710)), n=20)
    for i in range(6): a = i * 60; xf(box(D, (.014, .014, .045), (0, .062, 0), .003, seg=1), (0, A.y(124), A.z(821)), (0, 0, a))
    prism(U, A((708, 92), (740, 90), (744, 134), (736, 150), (722, 148), (712, 128)), .15, bev=.012); loop(S, (.02, A.y(148), A.z(684)), .046, .014, 'x', 1); loop(S, (0, A.y(152), A.z(730)), .026, .008, 'x', 1); screws(S, R, A, .078, ((722, 100), (724, 128)), .02)
    prism(D, A((512, 96), (532, 96), (542, 62), (526, 56)), .06, bev=.008); lathe(PL, [(0, .042), (.012, .050), (.34, .040), (.36, .034)] , (-.02, A.y(50), A.z(512)), (-4, 0, 0), 18); lathe(S, [(0, .05), (.014, .05)], (-.02, A.y(50) - .0, A.z(512) + .012), n=18)
    # barrel and front sight post (its sight is an attachment's)
    yb = A.y(94); lathe(S, [(0, .05), (A.z(740) - A.z(790), .05)] + [(A.z(740) - A.z(792), .056), (A.z(740) - A.z(808), .056), (A.z(740) - A.z(810), .046), (A.z(740) - A.z(904), .046), (A.z(740) - A.z(906), .058), (A.z(740) - A.z(922), .058), (A.z(740) - A.z(924), .044)], (0, yb, A.z(740)), n=22); thread(S, yb, A.z(924) - .055, .040); boreend(R, yb, A.z(924) - .058)
    prism(D, A((780, 104), (776, 88), (786, 74), (798, 72), (808, 88), (806, 104)), .075, bev=.010)
    # stock on a short tube
    lathe(D, [(0, .060), (.10, .060)], (0, A.y(110), A.z(230)), (0, 180, 0), 20); prism(D, A((184, 82), (206, 80), (208, 152), (188, 154), (184, 130)), .150, bev=.012)
    for i in range(3): box(D, (.156, .16, .012), (0, A.y(108), A.z(190 + i * 6)), .004, seg=1)
    st = prism(PL, A((58, 76), (84, 70), (182, 74), (186, 84), (186, 126), (170, 136), (140, 144), (134, 152), (134, 186), (128, 193), (58, 192), (54, 150)), .160, bev=.036, seg=3); prism(R, A((26, 70), (36, 63), (56, 70), (60, 194), (40, 194), (34, 180)), .166, bev=.018, seg=2)
    for i in range(9): box(R, (.12, .010, .012), (0, A.y(80 + i * 12), A.z(29 + i * .9)), .003, seg=1)
    ART.line('LR', A((66, 80), (176, 84)), .008, -.5, None, .05); ART.line('LR', A((104, 142), (92, 178)), .024, -.8, None, .05); screws(S, R, A, .078, ((106, 138),), .017); ART.line('LR', A((68, 78), (72, 188)), .009, -.7, None, .05)
    group('Bolt'); box(BR, (.05, A.y(108) - A.y(122), .22), (.064, A.y(115), A.z(456)), .005); box(D, (.054, .010, .10), (.065, A.y(115), A.z(460)), .002, seg=1)
    group('Charge') # right side, pulled all the way back
    cyl(S, .015, .08, (.13, A.y(128), A.z(430)), 'x', 12, .003); prism(D, A((420, 122), (440, 122), (442, 136), (422, 136)), .06, .165, .010); box(S, (.012, .03, .30), (.104, A.y(128), A.z(456)), .003, seg=1)
    group('Trigger'); sweep(D, curve(A((362, 160), (364, 176), (370, 188), (380, 198)), 4), .034, .02)
    group('Mag') # the pouch, its lid and the belt climbing the left side into the tray
    pb = [(A.z(404), A.y(166)), (A.z(508), A.y(164)), (A.z(514), A.y(180)), (A.z(508), A.y(246)), (A.z(498), A.y(258)), (A.z(414), A.y(258)), (A.z(404), A.y(246)), (A.z(400), A.y(200))]
    prism(PO, pb, .300, bev=.036, seg=3); prism(PO, A((400, 164), (512, 162), (514, 192), (402, 194)), .316, bev=.016, seg=2); prism(D, A((406, 156), (506, 154), (508, 168), (404, 170)), .20, bev=.012)
    for z in (430, 482): prism(PO, A((z - 9, 164), (z + 9, 164), (z + 9, 222), (z - 9, 222)), .326, bev=.006); bolt(D, (-.166, A.y(204), A.z(z)), .016); bolt(D, (.166, A.y(204), A.z(z)), .016)
    ART.text('LR', '200 RDS 5.56', A.z(456), A.y(238), .032, -.2, 'c9c3a4', .12)
    zc = A.z(428)
    for i in range(6): # a round and its two links
        y = A.y(156 - i * 11); x = -.150 + (.03 if i == 5 else 0) - (.012 if 1 <= i <= 3 else 0)
        rounds(M, 1, (x, y, zc), (0, 0, 0), .27, .021)
        for z in (.045, .125): lathe(D, [(0, .026), (.03, .026)], (x, y, zc - z), n=10)
    group('Body')

GUNS = {'Vector': vector, 'UMP': ump, 'EVO': evo, 'L85': l85, 'AUG': aug, 'G36C': g36, 'C416': c416, 'SR25': sr25, 'M249': m249}
TOPS = {n: (.64, .62) for n in GUNS}
EYES = {n: [((-.76, .74, 1.24), 1), ((0, y, z), 1.05), ((-1.2, .5, .6), .75)] for n, (y, z) in TOPS.items()}
def look(name, res=(1500, 760)): # what it looks like: left, right, and three-quarter
    import subprocess
    o = [x for x in bpy.context.collection.objects if x.type == 'MESH'][0]
    lo = [min(v.co[i] for v in o.data.vertices) for i in range(3)]; hi = [max(v.co[i] for v in o.data.vertices) for i in range(3)]; c = [(a + b) / 2 for a, b in zip(lo, hi)]; L = hi[2] - lo[2]
    preview(o, name, [((-L * 1.55, c[1] + .1, c[2]), c, 36), ((L * 1.55, c[1] + .1, c[2]), c, 36), ((-L * .75, c[1] + L * .45, c[2] + L * .95), c, 38)], res, 20)
if __name__ == '__main__':
    for name in ([a for a in sys.argv[1:] if a in GUNS] or GUNS):
        o = finish(name, GUNS[name], EYES[name], '-d' in sys.argv)
        if '-v' in sys.argv: look(name)
