# What each operator wears that the others don't: a whole head (it takes the place of the plain one) and things on the chest.
# All original designs. Writes src/shared/Guns/Skins/Kit<Id>_Mesh1.lua and its picture; Guns/FieldGear puts them on.
# Run: python3 tools/models/kits.py [ids]        Same joints and shapes as operators.py.
from operators import *
JOINT['Glass'] = (9, 9.3, 0) # clear visors: a piece of their own, see-through in the game
y0 = .46
def base(): # skull, face, neck
    f = field((-.32, -.12, -.46), (.32, .92, .36), .0125); x, y, z = xyz(f)
    f.join(ell(f, (0, y0 + .10, .035), (.222, .265, .275)), 0); f.join(ell(f, (0, y0 - .06, -.10), (.178, .255, .185)), .09)
    f.join(f.capsule((-.05, y0 - .235, -.215), (.05, y0 - .235, -.215), .058, .058), .07); f.join(f.capsule((0, -.05, .06), (0, .26, .05), .165, .150), .08)
    for s in (-1, 1): f.join(ell(f, (s * .115, y0 - .045, -.195), (.065, .05, .06)), .05); f.join(f.capsule((s * .15, y0 - .20, -.06), (s * .06, y0 - .25, -.20), .035, .03), .06); scut(f, ell(f, (s * .083, y0 + .035, -.292), (.060, .036, .035)), .035)
    f.join(f.capsule((-.10, y0 + .088, -.235), (.10, y0 + .088, -.235), .030, .030), .045)
    f.join(f.capsule((0, y0 + .05, -.268), (0, y0 - .055, -.318), .020, .032), .035); f.join(ell(f, (0, y0 - .078, -.300), (.052, .028, .035)), .025)
    return f, x, y, z
def knit(p, M): # a balaclava with nothing showing
    f, x, y, z = base(); f.d += .005 * np.sin(y * 50 + 3 * np.sin(x * 9)); p.sdf(M['knit'], f, 420)
def face(p, M, scarf=True): # skin round the eyes, or the whole face
    f, x, y, z = base(); cut = y0 - .118 if scarf else y0 - .36
    skin = lambda P, N: (P[:, 1] > cut + .16 * np.abs(P[:, 0])) & (P[:, 2] < -.02) & (np.abs(P[:, 0]) < .23)
    for s in (-1, 1): f.join(f.box((s * .085, y0 + .088, -.270), X, Y, Z, (.045, .009, .012), .008), .012)
    if scarf: rows = np.clip((cut + .01 + .16 * np.abs(x) - y) * 30, 0, 1); f.d -= .016 * rows; f.d += .009 * np.sin(y * 46 + 3 * np.sin(x * 9 + 1)) * rows
    p.sdf(M['knit'], f, 900, more=[(M['skin'], skin)], dark=lambda P: .55 * B(P[:, 1], y0 + .094, .013) * (np.abs(np.abs(P[:, 0]) - .085) < .055) * (P[:, 2] < -.2) + .25 * B(P[:, 1], y0 + .035, .03) * (np.abs(np.abs(P[:, 0]) - .083) < .05) * (P[:, 2] < -.2) + (0 if scarf else 1) * .3 * B(P[:, 1], y0 - .15, .010) * (np.abs(P[:, 0]) < .06) * (P[:, 2] < -.2))
def glasses(p, M):
    g = field((-.28, .28, -.46), (.28, .74, .06), .0085); gx, gy, gz = xyz(g); g.join(g.box((0, y0 + .03, -.09), X, Y, Z, (.232, .3, .232), .19), 0); L = rect(gx, gy - y0 - .036 + .018 * np.clip(1 - np.abs(gx) / .05, 0, 1), .30, .062, .045); L = np.maximum(L, gz + .10); L = smax(L, -np.sqrt((gx / .055) ** 2 + ((gy - y0 + .035) / .05) ** 2) * .05 + .05, .02)
    p.sdf(M['lens'], new(g, shell(g, .0, .012, L, .004)), 260); p.sdf(M['poly'], new(g, shell(g, -.006, .026, np.maximum(np.abs(gy - y0 - .098) - .011, gz + .02), .005)), 170)
    for s in (-1, 1): p.box(M['poly'], (.012, .022, .22), (s * .232, y0 + .085, .01), .004)
def goggles(p, M, up=0, back=0): # up = pushed onto the forehead
    g = field((-.36, .24 + up, -.56), (.36, .76 + up, .10), .0095); x, y, z = xyz(g); y = y - up; z = z - back
    g.join(smax(np.abs(x) - .225, np.maximum(np.abs(y - y0 - .045) - .3, np.abs(z + .12) - .215), .15), 0); r = smax(rect(x, y - y0 - .045, .19, .088, .065), .055 - np.sqrt(x ** 2 + (y - y0 + .055) ** 2), .03) + np.clip(z + .1, 0, 1) * 9
    h = new(g, smax(np.abs(g.d - .02) - .050, np.abs(r + .012) - .026, .014)); groove(h, np.maximum(np.abs(g.d - .03), -r), .008, .008); p.sdf(M['rubber'], h, 520); p.sdf(M['lens'], new(g, shell(g, .022, .016, r + .01, .006)), 170)
    for s in (-1, 1): p.box(M['team'], (.012, .05, .05), (s * .262, y0 + .045 + up, -.17 + back), .005)
def strap(p, M, k=0): # what holds goggles or a mask on
    b = field((-.34, .30, -.42), (.34, .72, .42), .014); bx, by, bz = xyz(b); b.join(ell(b, (0, y0 + .10, .035), (.232 + k, .285 + k, .285 + k)), 0); p.sdf(M['web'], new(b, shell(b, .0, .022, np.maximum(np.abs(by - y0 - .05 + .05 * bz) - .032, -bz - .20), .005)), 150)
def filt(p, M, s, yaw=48, big=1, y=-.187, at=.160, z=-.312): # a filter on one cheek
    p.lathe(M['poly'], [(-.03, .05), (.03, .05)], (s * (at - .025), y0 + y, z + .022), (-8, -s * yaw, 0), 12); p.lathe(M['shell'], [(0, .082 * big), (.008, .092 * big), (.05, .092 * big), (.058, .080 * big), (.054, .066 * big)], (s * at, y0 + y, z), (-8, -s * yaw, 0), 20, .003); p.lathe(M['team'], [(.022, .0945 * big), (.036, .0945 * big)], (s * at, y0 + y, z), (-8, -s * yaw, 0), 20); p.lathe(M['poly'], [(.052, .062 * big), (.057, .055 * big)], (s * at, y0 + y, z), (-8, -s * yaw, 0), 14)
def halfmask(p, M, sides=(-1, 1), big=1):
    h = field((-.36, .10, -.54), (.36, .60, -.02), .0105); x, y, z = xyz(h); h.join(ell(h, (0, y0 - .165, -.225), (.142, .150, .150)), 0); h.join(h.capsule((0, y0 - .06, -.32), (0, y0 - .15, -.355), .042, .062), .05); h.join(h.capsule((-.09, y0 - .17, -.30), (.09, y0 - .17, -.30), .062, .062), .05); clip(h, z + .13, .02); groove(h, np.abs(z + .20 + .15 * (y - y0)), .009, .012); groove(h, np.maximum(np.abs(np.abs(x) - .06), y - y0 + .10), .007, .007); p.sdf(M['rubber'], h, 560)
    p.lathe(M['poly'], [(0, .060), (.03, .060), (.036, .046), (.05, .046), (.052, .03)], (0, y0 - .175, -.375), (-12, 0, 0), 14, .003)
    for i in range(3): p.box(M['rubber'], (.062, .007, .012), (0, y0 - .155 - i * .020, -.428 + i * .004), .002, (-12, 0, 0))
    for s in sides: filt(p, M, s, big=big)
    for s in (-1, 1): p.tube(M['web'], [(s * .12, y0 - .13, -.30), (s * .205, y0 - .13, -.12), (s * .235, y0 - .10, .05), (s * .20, y0 - .08, .20)], .014, 5)
def gasmask(p, M, sides=(-1, 1), big=1): # the whole face, a round window for each eye
    h = field((-.36, .10, -.54), (.36, .84, .0), .0105); x, y, z = xyz(h); h.join(ell(h, (0, y0 - .02, -.12), (.222, .285, .225)), 0); h.join(ell(h, (0, y0 - .165, -.225), (.142, .150, .150)), .05); h.join(h.capsule((0, y0 - .06, -.32), (0, y0 - .15, -.355), .042, .062), .05); clip(h, z + .10, .02); groove(h, np.maximum(np.abs(x), y0 + .1 - y), .008, .010); groove(h, np.abs(z + .15 + .1 * (y - y0)), .010, .012); p.sdf(M['rubber'], h, 700)
    for s in (-1, 1):
        at = (s * .100, y0 + .052, -.268); rot = (6, -s * 20, 0)
        p.lathe(M['poly'], [(-.03, .100), (.045, .100), (.055, .092), (.055, .074)], at, rot, 24, .003); p.lathe(M['team'], [(.018, .1025), (.027, .1025)], at, rot, 24); p.lathe(M['lens'], [(.050, .076), (.062, .066), (.070, .045), (.073, .02)], at, rot, 24)
        p.tube(M['web'], [(s * .19, y0 + .12, -.14), (s * .255, y0 + .13, .05), (s * .20, y0 + .12, .25)], .015, 5); p.tube(M['web'], [(s * .16, y0 - .10, -.18), (s * .235, y0 - .09, .05), (s * .19, y0 - .07, .22)], .014, 5); p.box(M['metal'], (.012, .036, .04), (s * .222, y0 + .125, -.085), .004)
    p.lathe(M['poly'], [(0, .060), (.03, .060), (.036, .046), (.05, .046), (.052, .03)], (0, y0 - .175, -.375), (-12, 0, 0), 14, .003)
    for s in sides: filt(p, M, s, big=big)
def helmet(p, M, cover=False, low=False, rails=True, mount=True):
    m = M['cover' if cover else 'shell']; g = field((-.44, .20, -.52), (.44, 1.04, .52), .0145); x, y, z = xyz(g)
    if low: g.join(ell(g, (0, y0 + .115, .03), (.318, .335, .368)), 0); g.join(ell(g, (0, y0 - .02, .07), (.300, .30, .31)), .05); L = lambda z: y0 + .165 - .285 * np.clip((z + .14) / .16, 0, 1) - .05 * np.clip((z - .1) / .2, 0, 1)
    else: g.join(ell(g, (0, y0 + .115, .03), (.305, .325, .355)), 0); L = lambda z: y0 + .135 + .035 * np.clip(1 - np.abs(z + .05) / .25, 0, 1) - .24 * np.clip((z - .08) / .22, 0, 1) - .015 * np.clip(-z - .2, 0, 1)
    lim = L(z); dome = g.d.copy(); h = new(g, smax(np.maximum(dome, -(dome + .05)), lim - y, .02)); h.join(smax(np.abs(dome - .008) - .018, np.abs(y - lim - .012) - .016, .01), .005)
    if cover: h.d += (.006 * np.sin(18 * x + 9 * y + 3 * np.sin(z * 13)) + .005 * np.sin(31 * z - 14 * y + 2 * np.sin(x * 17))) * np.clip((y - lim) * 8, 0, 1); groove(h, np.maximum(np.abs(x), y0 + .15 - y), .008, .010)
    else: groove(h, np.maximum(np.abs(np.abs(x) - .115 - .04 * z), y0 + .20 - y), .008, .008); groove(h, np.maximum(np.abs(z - .13), np.abs(x) - .115), .007, .007)
    p.sdf(m, h, 1050, more=[(M['poly'], lambda P, N: P[:, 1] < L(P[:, 2]) + .012)])
    if cover: p.sdf(M['web'], new(g, shell(g, .004, .016, np.abs(y - y0 - .235 + .10 * z) - .019, .004)), 230)
    p.patch(M['team'], g, .030, (0, y0 + .20, .42), Z, Y, .060, .028, 4, 2)
    if mount: p.box(M['poly'], (.105, .115, .03), (0, y0 + .275, -.322), .014, (-26, 0, 0), 2); p.box(M['poly'], (.05, .06, .035), (0, y0 + .275, -.340), .010, (-26, 0, 0))
    for s in (-1, 1):
        if rails and not low: p.sdf(M['poly'], new(g, shell(g, .0, .030, np.maximum(rect(z - .02, y - y0 - .205 + .12 * z, .165, .026, .012), .05 - s * x), .006)), 110)
        p.tube(M['web'], [(s * .262, y0 + (.0 if low else .13), -.08), (s * .222, y0 - .08, -.115), (s * .13, y0 - .25, -.17), (0, y0 - .305, -.185)], .013, 5)
    return g
def ears(p, M, big=1, band=False, mic=True): # ear defenders with a microphone
    for s in (-1, 1):
        q = field((min(s * .16, s * .42), y0 - .24, -.20), (max(s * .16, s * .42), y0 + .24, .28), .0115); qx, qy, qz = xyz(q); e = rect(qz - .045, qy - y0 + .01, .092 * big, .118 * big, .085); q.join(smax(e, np.abs(qx - s * .275) - .045, .035), 0); groove(q, np.maximum(np.abs(e + .03), s * -(qx - s * .30)), .007, .010); q.join(smax(e - .008, np.abs(qx - s * .238) - .022, .02), .004); p.sdf(M['shell'], q, 300)
        p.box(M['team'], (.012, .085, .040), (s * .322, y0 - .005, .045), .006)
    if band: p.tube(M['poly'], [(-.29, y0 + .08, .045), (-.275, y0 + .28, .045), (0, y0 + .445, .045), (.275, y0 + .28, .045), (.29, y0 + .08, .045)], .024, 7)
    if mic: p.tube(M['rubber'], [(-.31, y0 - .08, .0), (-.29, y0 - .15, -.13), (-.20, y0 - .19, -.25), (-.10, y0 - .19, -.325)], .009); p.box(M['rubber'], (.055, .035, .035), (-.085, y0 - .19, -.340), .012, (0, 15, 0), 2)
def beanie(p, M, m='cover', roll=True):
    g = field((-.40, .38, -.42), (.40, 1.06, .46), .0135); x, y, z = xyz(g); g.join(ell(g, (0, y0 + .13, .04), (.262, .318, .312)), 0); lim = y0 + .135 - .12 * np.clip((z + .1) / .3, 0, 1); h = new(g, smax(np.maximum(g.d, -(g.d + .05)), lim - y, .02)); an = np.arctan2(x, z); h.d += .006 * np.cos(an * 30) * np.clip((y - lim) * 9, 0, 1) + .010 * np.sin(9 * y + 4 * np.sin(x * 7)) * np.clip((y - lim - .15) * 5, 0, 1); p.sdf(M[m], h, 760)
    if roll: r = new(g, smax(np.abs(g.d - .012) - .026, np.abs(y - lim - .055) - .058, .025)); r.d += .006 * np.cos(an * 30); p.sdf(M[m], r, 420)
    p.patch(M['team'], g, .046, (0, y0 + .20, -.36), (0, .1, -1), Y, .045, .026, 4, 2)
def hood(p, M, m='jacket', deep=.0): # up over everything, open in front
    g = field((-.50, -.16, -.50), (.50, 1.12, .56), .0165); x, y, z = xyz(g); g.join(ell(g, (0, y0 + .10, .055), (.322, .395, .385)), 0); g.join(g.capsule((0, -.0, .10), (0, y0 - .1, .09), .335, .300), .10); mouth = np.sqrt((x / .245) ** 2 + ((y - y0 - .02) / .345) ** 2) - 1; h = new(g, smax(np.abs(g.d) - .026, -np.maximum(mouth * .24, z + .06), .02)); clip(h, z - .47 + 0 * x, .02); clip(h, -(z + .27 + deep), .02); clip(h, -(y + .06), .02)
    h.d += .011 * np.sin(13 * y + 5 * np.sin(x * 5) + 9 * z) * np.clip(z * 4 + .9, 0, 1) + .007 * np.sin(29 * x - 11 * y + 3 * np.sin(z * 9)); p.sdf(M[m], h, 1150)
    for s in (-1, 1): p.tube(M['web'], [(s * .16, y0 - .30, -.20), (s * .17, y0 - .40, -.24), (s * .15, y0 - .47, -.27)], .012, 5); p.cyl(M['metal'], .017, .04, (s * .15, y0 - .47, -.27), 'y', 8)
def cap(p, M, m='cover', turned=False):
    k = -1 if not turned else 1; g = field((-.40, .42, -.70), (.40, 1.0, .70), .0145); x, y, z = xyz(g); g.join(ell(g, (0, y0 + .13, .035), (.255, .300, .305)), 0); lim = y0 + .165 - .05 * np.clip((z + .1) / .3, 0, 1); h = new(g, smax(np.maximum(g.d, -(g.d + .04)), lim - y, .015)); groove(h, np.minimum(np.abs(x), np.abs(np.abs(x) - .55 * np.abs(z) - .02)), .006, .007); p.sdf(M[m], h, 620)
    b = new(g, smax(np.abs(y - y0 - .185 + .75 * x ** 2 + .28 * (np.abs(z) - .26)) - .013, np.maximum(np.sqrt((x / .225) ** 2 + ((z - k * .30) / .235) ** 2) * .225 - .225, .20 - k * z), .012)); p.sdf(M[m], b, 260)
    p.patch(M['team'], g, .030, (0, y0 + .27, k * .30), (0, .3, k), Y, .060, .036, 4, 2); p.cyl(M[m], .020, .016, (0, y0 + .434, .035), 'y', 10)
def boonie(p, M): # a soft hat with a wide brim and loops round it
    g = field((-.56, .42, -.56), (.56, 1.0, .62), .0165); x, y, z = xyz(g); g.join(ell(g, (0, y0 + .14, .035), (.265, .270, .315)), 0); lim = y0 + .16; h = new(g, smax(np.maximum(g.d, -(g.d + .045)), lim - y, .015)); h.d += .008 * np.sin(11 * x + 5 * np.sin(z * 9)) * np.clip((y - y0 - .3) * 6, 0, 1); p.sdf(M['cover'], h, 620)
    r = np.sqrt((x / .47) ** 2 + ((z - .035) / .50) ** 2); b = new(g, smax(np.abs(y - y0 - .17 + .10 * r ** 2 - .035 * np.cos(2 * np.arctan2(x, z)) * r) - .014, np.maximum((r - 1) * .45, (.52 - r) * .45), .012)); groove(b, np.abs(r - .9) * .45, .006, .006); p.sdf(M['cover'], b, 620); p.sdf(M['web'], new(g, shell(g, .004, .016, np.abs(y - y0 - .225) - .022, .004)), 230); p.patch(M['team'], g, .030, (.27, y0 + .225, -.1), X, Y, .045, .022, 4, 2)
def visor(p, M, m='lens', y=(.13, .20), lo=.045, w=.30): # a curved plate in front of the face: middle and half height
    g = field((-.40, .06, -.60), (.40, .98, .06), .0105); gx, gy, gz = xyz(g); g.join(ell(g, (0, y0 + .03, -.02), (.300, .56, .345)), 0); r = np.maximum(rect(gx, gy - y0 - y[0] + .13, w, y[1], .08), gz + .06); h = new(g, shell(g, lo, .016, r, .006)); (At('Glass') if m == 'glass' else p).sdf(M[m], h, 380); p.sdf(M['poly'], new(g, shell(g, lo - .008, .030, np.maximum(np.abs(r + .008) - .013, gz + .05), .006)), 420)
    for s in (-1, 1): p.cyl(M['poly'], .040, .035, (s * .335, y0 + .10, -.055), 'x', 14); p.cyl(M['metal'], .016, .045, (s * .340, y0 + .10, -.055), 'x', 8)
def lamp(p, M, s=1): p.box(M['poly'], (.045, .055, .12), (s * .340, y0 + .240, -.10), .012, (0, 0, -s * 12), 2); p.cyl(M['pale'], .021, .02, (s * .342, y0 + .240, -.165), 'z', 10, .003)

# ----- on the chest: lying on the vest's front (z about -.47) or over its shoulders
def tag(p, M, y=.98): # a chevron of the operator's colour on both shoulder straps
    for s in (-1, 1): p.box(M['team'], (.115, .038, .014), (s * .25, y + .10, -.355), .004, (36, 0, 0)); p.box(M['team'], (.115, .020, .014), (s * .25, y + .155, -.312), .003, (42, 0, 0))
def shoulder(p, M, plates=2, m='shell'): # hard plates over the shoulders
    f = field((-.96, .56, -.5), (.96, 1.52, .5), .024); x, y, z = xyz(f); f.join(f.capsule((-.52, 1.07, .02), (.52, 1.07, .02), .255, .255), 0); f.join(ell(f, (0, .78, -.01), (.56, .52, .33)), .06)
    for s in (-1, 1):
        for i in range(plates): r = rect(z, np.abs(x) - .60 - .12 * i, .20 - .03 * i, .085, .05) + np.clip(.02 - s * x, 0, 1) * 9 + np.clip(1.0 - y, 0, 1) * 1; g = new(f, shell(f, .030 - .012 * i, .05, r, .02)); groove(g, r + .03, .008, .010); p.sdf(M[m], g, 210)
def device(p, M, pos=(.0, .82, -.50), w=.30, h=.20, screen=True): # a tablet or meter strapped to the vest
    p.box(M['poly'], (w, h, .045), pos, .014, (-8, 0, 0), 2); px, py, pz = pos
    if screen: p.box(M['lens'], (w * .80, h * .70, .012), (px, py, pz - .022), .004, (-8, 0, 0)); 
    for i in range(3): p.box(M['team'], (w * (.5 - .12 * i), .012, .005), (px - w * .1, py + h * (.18 - .18 * i), pz - .030 + .004 * i), 0, (-8, 0, 0))
    for s in (-1, 1): p.box(M['web'], (.03, h * 1.25, .05), (px + s * w * .43, py, pz + .004), .006, (-8, 0, 0))
def rolls(p, M, n=3, m='team', y=.80, r=.034, l=.20, x0=-.22, gap=.085): # a row of tubes in loops
    for i in range(n): xx = x0 + i * gap; p.cyl(M['poly'], r, l, (xx, y, -.485 + .3 * xx * xx), 'y', 12, .006); p.cyl(M[m], r * 1.04, l * .24, (xx, y + l * .2, -.485 + .3 * xx * xx), 'y', 12, .003); p.cyl(M['metal'], r * .55, .02, (xx, y + l * .54, -.485 + .3 * xx * xx), 'y', 8)
    p.box(M['web'], (gap * n + .04, .035, .052), (x0 + gap * (n - 1) / 2, y - .02, -.480), .006)
def cable(p, M, pts, m='team', r=.014): p.tube(M[m], pts, r, 7)
def coil(p, M, at, r=.095, m='team', n=3): # a few turns of cable hung up
    for i in range(n):
        k = r - .006 * i; p.tube(M[m if i == 1 else 'rubber'], [(at[0] + k * math.cos(a / 8 * 2 * math.pi), at[1] + k * 1.15 * math.sin(a / 8 * 2 * math.pi), at[2] - .02 * i) for a in range(9)], .012, 5)
    p.box(M['web'], (.05, .05, .09), (at[0], at[1] + r * 1.12, at[2] - .015), .008)
def cape(p, M, m='cover', y1=1.42): # a short cloth mantle over the shoulders, torn along the bottom
    f = field((-1.0, .52, -.62), (1.0, 1.6, .62), .025); x, y, z = xyz(f); f.join(f.capsule((-.52, 1.07, .02), (.52, 1.07, .02), .270, .270), 0); f.join(ell(f, (0, .86, -.02), (.60, .50, .46)), .10); f.join(f.capsule((0, 1.1, .05), (0, 1.5, .05), .30, .30), .08); an = np.arctan2(x, -z); hem = .86 + .05 * np.sin(an * 9) + .03 * np.sin(an * 23 + 1) + .09 * np.clip(np.abs(x) - .4, 0, 1); g = new(f, shell(f, .02, .045, np.maximum(hem - y, y - y1), .015)); g.d += .013 * np.sin(an * 14 + 4 * y) + .007 * np.sin(31 * y + 5 * x); p.sdf(M[m], g, 1100)
def scrim(p, M, seed=4): # strips of cloth tied on, like leaves
    r = np.random.default_rng(seed)
    for i in range(34):
        a = r.uniform(-2.6, 2.6); rr = r.uniform(.30, .345); yy = y0 + r.uniform(-.26, .42); k = math.sqrt(max(.1, 1 - ((yy - y0 - .1) / .46) ** 2)); c = (math.sin(a) * rr * k, yy, .06 + math.cos(a) * -(rr + .06) * k)
        if c[2] < -.12 and abs(c[0]) < .24 and yy < y0 + .32: continue
        p.box(M['cover' if i % 3 else 'pouch'], (.05, r.uniform(.12, .20), .012), c, .004, (r.uniform(-25, 25), math.degrees(-a), r.uniform(-35, 35)), 1, None)

# ----- who wears what. team = the operator's own colour; suit = the cloth of his jacket and trousers (Guns/Skin paints it)
OP = {}
def op(id, side, **c): return lambda f: OP.__setitem__(id, (side, c, f))
@op('Titch', 'Attacker', team='3f7fb0', cover='2f3c4d', knit='20262e', lens='6b5420', skin='c08e6c')
def _(h, c, M): face(h, M, False); glasses(h, M); cap(h, M); ears(h, M, band=False); h.tube(M['poly'], [(.31, y0 + .08, .09), (.33, y0 + .30, .13), (.34, y0 + .52, .16)], .010); h.cyl(M['team'], .017, .03, (.34, y0 + .53, .16), 'y', 8); tag(c, M); device(c, M, (0, .80, -.49), .34, .22)
@op('Flare', 'Attacker', team='e2a821', shell='3b3f45', knit='23262b', lens='2a3138', cover='4a4e55')
def _(h, c, M): knit(h, M); goggles(h, M); strap(h, M); helmet(h, M, mount=False); visor(h, M, 'glass', (.05, .27), .10, .30); lamp(h, M); shoulder(c, M); tag(c, M); [c.lathe(M['pale'], [(0, .05), (.03, .05), (.034, .036)], (-.16 + i * .16, .86, -.45), (0, 0, 0), 14, .003) for i in range(3)]
@op('Kiln', 'Attacker', team='cf5a2c', cover='5a3a26', knit='2a2320', lens='b06a22', shell='33302d', jacket='5a3a26')
def _(h, c, M): knit(h, M); gasmask(h, M, ()); hood(h, M, 'cover'); [h.box(M['metal'], (.10, .010, .012), (0, y0 - .245 - i * .022, -.352 + i * .02), .002) for i in range(3)]; tag(c, M); rolls(c, M, 4, y=.82, x0=-.255); cable(c, M, [(.30, .95, -.44), (.40, 1.10, -.36), (.42, 1.22, -.10), (.34, 1.25, .16)], r=.02)
@op('Kestrel', 'Attacker', team='3f97a3', cover='3a4a4d', knit='7a6f5a', lens='c27a2a', skin='d0a07c')
def _(h, c, M): face(h, M, True); glasses(h, M); cap(h, M, turned=True); goggles(h, M, .235, -.055); strap(h, M, .035); ears(h, M); tag(c, M); [c.box(M['team'], (.05, .30, .05), (.36 + i * .07, .74, -.40 + i * .03), .015, (0, -20, 6)) for i in range(2)]; [c.lathe(M['metal'], [(0, .026), (.05, .012), (.06, .002)], (.355 + i * .07, .90, -.40 + i * .03), (90, 0, 0), 10) for i in range(2)]
@op('Crag', 'Attacker', team='7f9350', cover='4b5238', knit='2c2f26', lens='3d4a3a', shell='4a5040')
def _(h, c, M): knit(h, M); gasmask(h, M, (1,), 1.15); beanie(h, M); shoulder(c, M, 3); tag(c, M); c.tube(M['rubber'], [(-.36, .30, .46), (0, .82, .47), (.36, 1.34, .46)], .034, 8); c.box(M['steel'], (.36, .20, .18), (.40, 1.40, .47), .03, (0, 0, -35), 2); c.box(M['team'], (.04, .21, .19), (.31, 1.27, .47), .006, (0, 0, -35))
@op('Ferrous', 'Attacker', team='6b9440', shell='43494a', knit='25282a', lens='1c2a20')
def _(h, c, M): knit(h, M); helmet(h, M); visor(h, M, 'lens', (.155, .085), .055, .29); halfmask(h, M, ()); ears(h, M, .9, mic=False); tag(c, M); coil(c, M, (-.17, .82, -.47)); device(c, M, (.16, .84, -.485), .16, .24); cable(c, M, [(-.17, .95, -.45), (-.26, 1.10, -.38), (-.30, 1.28, -.16), (-.24, 1.36, .05)])
@op('Morrow', 'Attacker', team='5d8fb8', jacket='46525c', knit='343c44', lens='c9a24a', cover='46525c')
def _(h, c, M): knit(h, M); goggles(h, M); halfmask(h, M, ()); hood(h, M, 'cover'); tag(c, M); cape(c, M, 'cover'); rolls(c, M, 3, y=.66, r=.042, l=.22, x0=-.10, gap=.10)
@op('Tern', 'Attacker', team='23a093', cover='2d3a3a', knit='24302f', lens='2a4a48', skin='8a5a3e', shell='3a4644')
def _(h, c, M): face(h, M, True); glasses(h, M); beanie(h, M); ears(h, M, 1.16, band=True); [h.box(M['team'], (.014, .012, .10), (s * .328, y0 + .06 - i * .03, .045), .002) for s in (-1, 1) for i in (0, 4)]; tag(c, M); device(c, M, (-.12, .84, -.49), .20, .20); cable(c, M, [(-.02, .88, -.49), (.12, 1.0, -.45), (.22, 1.18, -.34), (.26, 1.34, -.10)], r=.012)
@op('Quarry', 'Attacker', team='c98a2e', shell='c98a2e', knit='3a3026', lens='3a3428', cover='6a553a')
def _(h, c, M):
    knit(h, M); goggles(h, M); strap(h, M); g = helmet(h, M, rails=False, mount=False); halfmask(h, M, (-1, 1), .92); x, y, z = xyz(g); b = new(g, smax(np.abs(y - y0 - .160 + .16 * (np.abs(z - .03) > 9)) - .014, np.maximum((np.sqrt((x / .36) ** 2 + ((z - .01) / .45) ** 2) - 1) * .4, g.d * -1 - .03), .012)); h.sdf(M['shell'], b, 420); [h.sdf(M['shell'], new(g, shell(g, .0, .022, np.maximum(np.abs(x - k) - .017, y0 + .2 - y), .01)), 110) for k in (-.09, 0, .09)]
    h.cyl(M['poly'], .062, .07, (0, y0 + .285, -.345), 'z', 18, .01); h.cyl(M['pale'], .048, .02, (0, y0 + .285, -.385), 'z', 18, .003); shoulder(c, M, 1, 'pouch'); tag(c, M); [c.box(M['brass'], (.075, .19, .06), (-.24 + i * .10, .82, -.475), .010) for i in range(3)]; c.box(M['web'], (.34, .04, .08), (-.14, .82, -.472), .006)
@op('Static', 'Defender', team='5fa9c6', cover='3b4650', knit='22282d', lens='28505e', shell='39444c')
def _(h, c, M): knit(h, M); gasmask(h, M); hood(h, M, 'cover'); tag(c, M); device(c, M, (0, .80, -.50), .30, .24, False); [c.tube(M['poly'], [(-.12 + i * .08, .92, -.50), (-.12 + i * .08, 1.05 + .04 * (i % 2), -.50)], .011) for i in range(4)]
@op('Fume', 'Defender', team='b3bf3a', cover='55583a', knit='2a2b20', lens='6a6a24', shell='4a4c34')
def _(h, c, M): knit(h, M); gasmask(h, M, (-1,), 1.25); helmet(h, M, cover=True, low=True); tag(c, M); rolls(c, M, 3, y=.82, r=.045, l=.20, x0=-.24, gap=.105); cable(c, M, [(.0, .92, -.47), (.12, 1.04, -.46), (.10, 1.22, -.42), (-.05, 1.30, -.38)], 'rubber', .024)
@op('Dynamo', 'Defender', team='e08a1e', cover='2b2d31', knit='1e2023', lens='7a4a16', skin='c99a78', shell='3a3c40')
def _(h, c, M): face(h, M, True); goggles(h, M); strap(h, M); beanie(h, M, 'cover', True); tag(c, M); c.box(M['poly'], (.24, .28, .10), (-.12, .80, -.50), .02, (0, 4, 0), 2); [c.cyl(M['metal'], .020, .05, (-.18 + i * .12, .965, -.50), 'y', 10) for i in range(2)]; c.box(M['team'], (.20, .05, .012), (-.12, .84, -.555), .003, (0, 4, 0)); cable(c, M, [(-.18, .98, -.50), (-.26, 1.10, -.45), (-.38, 1.20, -.30), (-.40, 1.26, -.05)]); cable(c, M, [(-.06, .98, -.50), (.05, 1.08, -.47), (.20, 1.02, -.46), (.26, .88, -.48)], 'rubber')
@op('Relay', 'Defender', team='c8323f', shell='8f979c', knit='30363a', lens='2c3a44', cover='8f979c', skin='d8ab8a')
def _(h, c, M): face(h, M, True); g = helmet(h, M, mount=False); visor(h, M, 'glass', (.05, .26), .10, .29); ears(h, M, .9); shoulder(c, M, 1); tag(c, M); c.box(M['pale'], (.30, .26, .10), (-.10, .80, -.50), .02, (0, 3, 0), 2); [c.box(M['team'], (.20, .034, .012), (-.10, .80 + i * .06, -.555), .003, (0, 3, 0)) for i in (-1, 1)]; c.box(M['poly'], (.05, .03, .02), (-.10, .80, -.555), .004, (0, 3, 0))
@op('Wren', 'Defender', team='c79a3c', cover='6d6446', knit='5a5138', lens='4a3a1e', skin='9a6a4a', shell='3f3b30')
def _(h, c, M): face(h, M, True); glasses(h, M); boonie(h, M); ears(h, M, .95); tag(c, M); [c.lathe(M['brass2'], [(0, .02), (.05, .05), (.08, .095), (.085, .088)], (-.18, .84, -.44), (0, 0, 0), 18, .002) for _ in (0,)]; c.box(M['poly'], (.14, .20, .06), (.06, .82, -.485), .014); cable(c, M, [(-.18, .84, -.45), (-.06, .72, -.50), (.05, .74, -.50)], 'rubber')
@op('Bracken', 'Defender', team='7da356', cover='4c5a35', knit='38402a', lens='40361f', pouch='6a6238', skin='b88462')
def _(h, c, M): face(h, M, True); glasses(h, M); hood(h, M, 'cover'); scrim(h, M); cape(c, M, 'cover'); tag(c, M, .90); [c.cyl(M['brass2'], .040, .06, (-.20 + i * .11, .70, -.50), 'y', 12, .012) for i in range(3)]; c.tube(M['web'], [(-.30, .76, -.47), (-.09, .74, -.51), (.12, .76, -.49)], .012)
@op('Cobalt', 'Defender', team='4a74d6', shell='2f3a52', knit='1d222c', lens='2450b8', cover='2f3a52')
def _(h, c, M): knit(h, M); helmet(h, M, low=True, rails=False, mount=False); visor(h, M, 'lens', (.10, .135), .055, .30); halfmask(h, M, ()); shoulder(c, M, 2); tag(c, M); [c.lathe(M['poly'], [(0, .082), (.035, .082), (.045, .070)], (-.17 + i * .18, .84, -.44), (0, 0, 0), 20, .004) for i in range(2)]; [c.lathe(M['team'], [(.040, .040), (.052, .034)], (-.17 + i * .18, .84, -.44), (0, 0, 0), 16) for i in range(2)]
@op('Holt', 'Defender', team='b0563f', shell='5a5048', cover='5f5344', knit='2b2622', lens='2a2724')
def _(h, c, M):
    knit(h, M); helmet(h, M, cover=True, low=True); g = field((-.36, .02, -.56), (.36, .78, .02), .0105); x, y, z = xyz(g); g.join(ell(g, (0, y0 - .01, -.10), (.245, .345, .265)), 0); r = np.maximum(rect(x, y - y0 + .02, .235 - .25 * np.clip(y0 - .08 - y, 0, 1), .245, .07), z + .08); m = new(g, shell(g, .0, .035, r, .012)); slot = rect(np.abs(x) - .10, y - y0 - .045, .075, .026, .018); scut(m, np.maximum(slot, z + .1), .010); groove(m, np.maximum(np.abs(x), y - y0 + .02), .008, .010); [groove(m, np.maximum(np.abs(y - y0 + .13 + .035 * i), np.abs(np.abs(x) - .08) - .035), .008, .016) for i in range(3)]; h.sdf(M['shell'], m, 760); h.patch(M['team'], g, .045, (.11, y0 + .15, -.32), (.3, .1, -1), Y, .040, .020, 3, 2)
    for s in (-1, 1): h.tube(M['web'], [(s * .215, y0 - .06, -.20), (s * .26, y0 - .06, .02), (s * .20, y0 - .06, .24)], .015, 5)
    shoulder(c, M, 3); tag(c, M); c.box(M['shell'], (.50, .30, .05), (0, .82, -.485), .03, (-4, 0, 0), 2); [c.cyl(M['metal'], .016, .02, (sx * .20, .82 + sy * .10, -.512), 'z', 8) for sx in (-1, 1) for sy in (-1, 1)]; c.box(M['team'], (.20, .04, .01), (0, .86, -.514), .002, (-4, 0, 0))

def light(h, k): return '%02x%02x%02x' % tuple(min(255, round(int(h[i:i + 2], 16) * k)) for i in (0, 2, 4))
def dress(id):
    side, c, make = OP[id]; fresh(); M = looks(side)
    for k in ('team', 'cover', 'shell', 'knit', 'jacket', 'pouch', 'skin', 'lens'):
        if k in c or k == 'lens':
            v = c.get(k, '1f2a33'); M[k] = paint(k + '-' + id, v, **{'team': dict(rough=.75, wear=.3, weave=.08, tone=.25, dirt=.3), 'cover': dict(rough=.9, shades=[(light(v, .82), .45), (light(v, 1.16), .25)], sscale=4), 'shell': dict(rough=.62, wear=.6, edge=light(v, 1.7), weave=.05, tone=.3), 'knit': dict(rough=.95, wear=0, weave=.12, ribs=(1, 30, .10)),
                'jacket': dict(rough=.9, shades=[(light(v, .85), .45)]), 'pouch': dict(rough=.88, edge=light(v, 1.5), weave=.16, wscale=110), 'skin': dict(rough=.55, wear=0, weave=.03, shades=[(light(v, .9), .3)], sscale=7, dirt=.5, tone=.12), 'lens': dict(rough=.12, wear=0, weave=0, tone=.1, dirt=.2, sky=.9)}[k])
    M['glass'] = paint('glass', '8fa3ad', .15, wear=0, weave=0, tone=.15, dirt=.15, sky=.6); M['brass2'] = paint('brass2', 'a5823c', .35, .8, wear=.5, edge='d8bd7c')
    h = At('Head'); c2 = At('Chest'); group('Head')
    class On: # goes to the right joint whichever is used
        def __init__(s, a, g): s.a, s.g = a, g
        def __getattr__(s, k): group(s.g); return getattr(s.a, k)
    make(On(h, 'Head'), On(c2, 'Chest'), M); flood(None)
if __name__ == '__main__':
    for id in ([a for a in sys.argv[1:] if a in OP] or OP):
        dress(id); o, groups, im = finish('Kit' + id, 512, 12, dict(Head=1.5, Chest=1.0)); parts = corners(o, groups)
        for g in parts: P = parts[g]; parts[g] = (P[0] - np.array(JOINT[g]), *P[1:])
        module('Kit' + id, parts); picture('Kit' + id + '_Colour', im['COLOUR'], 84)
