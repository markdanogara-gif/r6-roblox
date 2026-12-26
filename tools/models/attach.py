# Weapon attachments: sights, muzzle devices, grips and the laser, original designs, all in one skin called Attach.
# Run: python3 tools/models/attach.py [-d rough bake] [-p pictures]. Each piece is modelled about its own mount point: sights and the laser stand
# on y = 0 (the top of a rail), muzzle devices start at z = 0 where the barrel ends, grips hang from y = 0 (the underside of a
# rail). Where they go on each gun is in Guns/Attachments.
import sys, kit
from siege import *
from finish import mat

def tube(m, prof, y=0, z=0, n=36): # turned ring: closed profile of (distance along -Z, radius)
    v, f, k = [], [], len(prof)
    for a in range(n):
        for d, r in prof: v.append((r * math.cos(2 * math.pi * a / n), y + r * math.sin(2 * math.pi * a / n), z - d))
    for a in range(n):
        for i in range(k): b = (a + 1) % n; f.append((a * k + i, b * k + i, b * k + (i + 1) % k, a * k + (i + 1) % k))
    o = fromdata(v, f, m); bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    return o
def clamp(m, trim, z, l, h=.05): # rail clamp with a throw lever and cross bolts
    prism(m, [(z + l / 2, .0), (z - l / 2, .0), (z - l / 2, h * .7), (z - l / 2 + .03, h), (z + l / 2 - .03, h), (z + l / 2, h * .7)], .138, bev=.008)
    for s in (-1, 1): prism(m, [(z + l * .42, -.028), (z - l * .42, -.028), (z - l * .42, .02), (z + l * .42, .02)], .02, s * .071, .005, 1)
    for q in ((-.28, .28) if l > .2 else (0,)): cyl(trim, .017, .165, (0, .012, z + q * l), 'x', 6, .003)
    box(trim, (.014, .024, l * .55), (.086, .014, z + .01), .005); cyl(trim, .02, .02, (.086, .014, z - l * .24), 'x', 12, .004)

def reddot2(M):
    D, S, R, W = M['black'], M['grey'], M['rubber'], M['white']; y = .172
    clamp(D, S, 0, .27)
    prism(D, [(.085, .04), (-.085, .04), (-.06, .085), (.06, .085)], .075, bev=.01)
    r0, r1 = .113, .098
    tube(D, [(-.17, r0 - .006), (-.165, r0), (-.135, r0), (-.13, r0 - .006), (.115, r0 - .006), (.12, r0 + .003), (.165, r0 + .003), (.17, r0 - .002), (.17, r1), (.165, r1 - .003), (-.165, r1 - .003), (-.17, r1)], y)
    for z in (-.08, .085): tube(S, [(z - .007, r0 - .008), (z - .007, r0 - .002), (z + .007, r0 - .002), (z + .007, r0 - .008)], y)
    for i in range(24): # knurling round the front ring
        a = 2 * math.pi * i / 24; xf(box(R, (.006, .010, .034), (0, 0, 0), .001, seg=1), (math.cos(a) * (r0 + .003), y + math.sin(a) * (r0 + .003), -.1425), (0, 0, math.degrees(a)))
    cyl(D, .044, .04, (.122, y + .012, .01), 'x', 20, .006); cyl(S, .038, .022, (.15, y + .012, .01), 'x', 18, .005) # brightness dial
    for i in range(10): a = 2 * math.pi * i / 10; box(R, (.018, .008, .008), (.15, y + .012 + math.sin(a) * .037, .01 + math.cos(a) * .037), .001, seg=1)
    box(W, (.003, .003, .016), (.162, y + .012, .024), 0)
    cyl(D, .032, .03, (0, y + r0 + .008, .015), 'y', 18, .005); box(R, (.036, .006, .007), (0, y + r0 + .0225, .015), .001, seg=1) # height screw cap
    for x in (-.05, .05): cyl(S, .010, .01, (x, .05, .10), 'z', 8, .002)
def reflex(M):
    D, S, R, BR = M['black'], M['grey'], M['rubber'], M['bare']; y = .176
    clamp(D, S, .01, .33)
    prism(D, [(.17, .04), (-.17, .04), (-.17, .078), (-.10, .088), (.12, .088), (.17, .07)], .142, bev=.012, seg=2)
    fr = prism(D, [(-.075, .07), (-.132, .07), (-.142, .262), (-.128, .272), (-.092, .272), (-.082, .262)], .216, bev=.012, seg=2) # window, leaning a little
    cut(fr, box(D, (.186, .158, .4), (0, y, -.1), .0))
    for s in (-1, 1): # fences running back from it
        prism(D, [(-.08, .075), (-.08, .235), (-.045, .20), (.02, .125), (.09, .095), (.15, .075)], .013, s * .0985, .004, 1); bolt(S, (s * .106, .115, -.035), .013); bolt(S, (s * .106, .165, -.066), .009)
    box(D, (.05, .032, .055), (0, .094, .085), .008); cyl(M['glass'], .010, .004, (0, .100, .056), 'z', 10, 0) # emitter
    cyl(S, .034, .012, (.0, .083, .125), 'y', 20, .003); box(R, (.04, .004, .007), (0, .090, .125), .001, seg=1) # battery cap
    for i, z in enumerate((.03, .075)): box(R, (.012, .022, .032), (-.077, .066, z), .004); box(M['white'], (.002, .003, .012), (-.0835, .066, z), 0)
    for x in (-.045, .045): cyl(BR, .009, .008, (x, .088, .035), 'y', 8, .002)
    for i in range(5): box(R, (.12, .004, .006), (0, .089, -.02 + i * .010), .001, seg=1)
def scope(M): # 2.5x prism scope: short and fat, open all the way through so the view shows
    D, S, R, W = M['black'], M['grey'], M['rubber'], M['white']; y = .212
    clamp(D, S, -.10, .34, .055)
    prism(D, [(.04, .045), (-.24, .045), (-.21, .10), (.01, .10)], .085, bev=.012)
    tube(D, [(-.05, .100), (-.035, .108), (.05, .108), (.065, .100), (.13, .103), (.20, .118), (.25, .136), (.36, .139), (.372, .133), (.372, .124), (.36, .122), (-.03, .0855), (-.05, .087)], y, .02)
    tube(R, [(-.085, .1), (-.075, .108), (-.04, .110), (-.035, .104), (-.035, .088), (-.085, .090)], y, .02) # rubber eyecup
    for i in range(4): d = -.018 + i * .016; tube(R, [(d, .104), (d, .1115), (d + .008, .1115), (d + .008, .104)], y, .02)
    for s in (-1, 1): prism(D, [(-.02, y - .07), (-.17, y - .07), (-.18, y + .05), (-.03, y + .06)], .022, s * .1165, .008, 2); [bolt(S, (s * .1285, y + q, z), .01) for q, z in ((-.05, -.04), (-.05, -.15), (.035, -.05), (.03, -.155))]
    cyl(D, .043, .05, (0, y + .1285, -.095), 'y', 20, .006); cyl(S, .036, .018, (0, y + .1605, -.095), 'y', 20, .004); box(R, (.045, .004, .007), (0, y + .17, -.095), .001, seg=1)
    cyl(D, .043, .05, (.1335, y, -.095), 'x', 20, .006); cyl(S, .036, .018, (.1635, y, -.095), 'x', 20, .004); box(R, (.004, .045, .007), (.173, y, -.095), .001, seg=1)
    prism(R, [(-.24, y + .134), (-.33, y + .134), (-.33, y + .144), (-.24, y + .142)], .03, bev=.003); box(W, (.05, .002, .006), (0, y + .1395, -.30), 0)
def fillet(pts, n=5): # (x, y, corner radius) -> a rounded outline
    out = []
    for i, (x, y, r) in enumerate(pts):
        p, a, b = Vector((x, y)), Vector(pts[i - 1][:2]), Vector(pts[(i + 1) % len(pts)][:2])
        if not r: out.append((x, y)); continue
        u, v = (a - p).normalized(), (b - p).normalized(); h = u.angle(v) / 2; c = p + (u + v).normalized() * (r / math.sin(h))
        s, e = p + u * (r / math.tan(h)) - c, p + v * (r / math.tan(h)) - c; t = s.angle_signed(e)
        for k in range(n + 1): q = s.copy(); q.rotate(Matrix.Rotation(-t * k / n, 2)); out.append(tuple(c + q))
    return out
def slab(m, pts, z0, z1, bev=.006, seg=2): # an outline seen from behind, z0 the end nearer the shooter
    n = len(pts); v = [(x, y, z) for z in (z0, z1) for x, y in pts]
    o = fromdata(v, [tuple(range(n)), tuple(range(2 * n - 1, n - 1, -1))] + [((i + 1) % n, i, n + i, n + (i + 1) % n) for i in range(n)], m, False)
    bm = bmesh.new(); bm.from_mesh(o.data); bmesh.ops.recalc_face_normals(bm, faces=bm.faces); bm.to_mesh(o.data); bm.free()
    return bevel(o, bev, seg)
def window(w0, w1, h, y, r): return fillet([(-w1 / 2, y - h / 2, r), (w1 / 2, y - h / 2, r), (w0 / 2, y + h / 2, r), (-w0 / 2, y + h / 2, r)]) # w0 across the top, w1 across the bottom
def raised(m, text, w, x, y, z, up): # letters standing out of a face that looks at the shooter
    cu = bpy.data.curves.new('t', 'FONT'); cu.body = text; cu.font = bpy.data.fonts.load(F_BOLD, check_existing=True); cu.extrude = .5; cu.resolution_u = 3; cu.align_x = 'CENTER'
    t = bpy.data.objects.new('t', cu); bpy.context.collection.objects.link(t); bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(t.evaluated_get(bpy.context.evaluated_depsgraph_get())); bpy.data.objects.remove(t)
    k = w / (max(v.co.x for v in me.vertices) - min(v.co.x for v in me.vertices)); me.transform(Matrix.Translation((x, y, z)) @ Matrix.Diagonal((k, k, up * 2, 1)))
    me.materials.clear(); return obj(me, m)
F_BOLD = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
def holosight(M): # from Mark's picture: a thick round-shouldered hood over a wide window, and a flat back plate with four screws under it. Black.
    H = mat('holo', '1b1c1e', .5, .25, .3, '6d7072', grain=.05, bump=.25, bscale=120, scratch=.25, dust=.1)
    P = mat('holoplate', '232426', .62, .05, .25, '6a6c6e', grain=.06, bump=.5, bscale=125, scratch=.2, dust=.12)
    K, S = mat('holodark', '0b0b0c', .8, 0, .1, '2a2a2b', bump=.2, scratch=0, dust=.06), mat('holoscrew', '3a3c3e', .4, .6, .5, '9a9c9e', bump=.1)
    y = .262; clamp(H, S, 0, .30, .045)
    hood = slab(H, fillet([(-.150, .035, .012), (.134, .035, .012), (.133, .20, .05), (.131, .374, .054), (-.131, .374, .054), (-.133, .205, .03), (-.150, .178, .03)]), .075, -.115, .008, 3)
    cut(hood, slab(H, window(.222, .214, .150, y, .028), .5, -.5, 0))
    lip = slab(H, fillet([(-.143, .035, .01), (.127, .035, .01), (.127, .20, .05), (.125, .366, .050), (-.125, .366, .050), (-.127, .207, .03), (-.143, .181, .03)]), .086, .06, .005) # the rounded rim's inner step
    cut(lip, slab(H, window(.228, .220, .156, y, .030), .5, -.5, 0))
    for w, h, r, z0, z1 in ((.226, .154, .028, .068, -.10), (.220, .147, .026, .040, -.06)): # dark bezels, stepping in to the glass
        b = slab(K, window(w, w - .006, h, y, r), z0, z1, .003, 1); cut(b, slab(K, window(w - .012, w - .022, h - .012, y, r * .8), .5, -.5, 0))
    slab(H, fillet([(-.140, .035, .012), (.126, .035, .012), (.126, .160, .016), (-.140, .160, .016)]), .185, -.10, .008) # the works behind the window
    slab(K, fillet([(-.128, .045, .008), (.116, .045, .008), (.116, .166, .010), (-.128, .166, .010)]), .190, .15, .003, 1) # the dark gap round the plate
    slab(P, fillet([(-.108, .050, .010), (.104, .050, .010), (.104, .158, .012), (.080, .163, .02), (-.066, .163, .02), (-.084, .156, .02), (-.108, .156, .008)]), .200, .16, .004) # back plate
    for x, yy, a in ((-.083, .136, 12), (.082, .138, 40), (-.083, .069, -20), (.082, .069, 5)):
        cyl(K, .0165, .004, (x, yy, .2005), 'z', 20, 0); h = cyl(S, .0135, .008, (x, yy, .202), 'z', 20, .002)
        for q in (0, 90): cut(h, xf(box(S, (.017, .0042, .008), (0, 0, 0), 0), (x, yy, .207), (0, 0, a + q)))
    raised(P, 'Holographic', .158, 0, .091, .200, .0032)
    slab(K, fillet([(-.140, .150, .004), (-.098, .150, .004), (-.098, .178, .006), (-.140, .178, .006)]), .180, .08, .004, 1); box(H, (.012, .022, .05), (-.119, .166, .158), .003, seg=1) # catch, top left
    for z in (.155, .108): box(K, (.012, .036, .036), (-.144, .098, z), .006) # brightness buttons
    for z, yy in ((.02, .08), (-.085, .08)):
        for s in (-1, 1): cyl(S, .014, .010, (s * .137 - (.010 if s < 0 else 0), yy, z), 'x', 14, .003)
    cyl(H, .030, .235, (0, .066, -.130), 'x', 20, .008); cyl(S, .024, .014, (.122, .066, -.130), 'x', 16, .003) # battery tube across the front
def ironrear(M):
    D, S = M['black'], M['grey']; y = .165
    prism(D, [(.07, 0), (-.07, 0), (-.07, .03), (-.03, .045), (.05, .045), (.07, .03)], .13, bev=.007); cyl(S, .013, .15, (0, .015, .03), 'x', 8, .003); cyl(S, .024, .016, (.074, .03, -.03), 'x', 14, .003)
    prism(D, [(.022, .035), (-.022, .035), (-.014, y - .036), (.014, y - .036)], .058, bev=.006)
    tube(D, [(-.012, .040), (-.010, .049), (.010, .049), (.012, .040), (.012, .034), (-.012, .034)], y, 0, 28)
    for s in (-1, 1): prism(D, [(.036, .035), (-.036, .035), (-.026, y + .035), (-.012, y + .052), (.012, y + .052), (.022, y + .03)], .012, s * .062, .004, 1)
def ironfront(M):
    D, S = M['black'], M['grey']; y = .165
    prism(D, [(.07, 0), (-.07, 0), (-.07, .03), (-.05, .045), (.03, .045), (.07, .03)], .13, bev=.007); cyl(S, .013, .15, (0, .015, -.03), 'x', 8, .003)
    prism(D, [(.024, .035), (-.024, .035), (-.014, .115), (.014, .115)], .05, bev=.005); cyl(S, .012, .03, (0, .118, 0), 'y', 10, .002)
    prism(S, [(.007, .11), (-.007, .11), (-.005, y), (.005, y)], .016, bev=.001, seg=1); lathe(M['white'], [(0, .0055), (.002, .0055)], (0, y - .010, .0075), (0, 180, 0), 10)
    for s in (-1, 1): prism(D, [(.04, .035), (-.04, .035), (-.034, .13), (-.016, y + .045), (.006, y + .045), (.024, .13)], .012, s * .052, .004, 1)

def bore(M, z, r=.026): lathe(M['rubber'], [(0, r), (.004, r)], (0, 0, z), n=16)
def tip(M): # nothing fitted: a thread protector
    lathe(M['black'], [(0, .040), (.008, .046), (.10, .046), (.112, .040)], n=24)
    for i in range(16): a = 2 * math.pi * i / 16; xf(box(M['rubber'], (.004, .006, .06), (0, 0, 0), .001, seg=1), (math.cos(a) * .046, math.sin(a) * .046, -.055), (0, 0, math.degrees(a)))
    bore(M, -.1125)
def flash(M):
    D = M['black']; lathe(D, [(0, .044), (.006, .048), (.055, .048), (.06, .042), (.075, .042), (.082, .051), (.29, .051), (.30, .046)], n=28)
    o = bpy.context.collection.objects[-1]
    for i in range(5): cut(o, xf(box(D, (.3, .021, .165), (0, 0, 0), 0), (0, 0, -.20), (0, 0, 36 * i + 18)))
    lathe(M['rubber'], [(0, .024), (.17, .024)], (0, 0, -.105), n=14)
    for s in (-1, 1): box(M['grey'], (.004, .03, .035), (s * .048, 0, -.03), .001, seg=1)
def comp(M):
    D = M['black']; o = lathe(D, [(0, .046), (.006, .050), (.045, .050), (.05, .045), (.062, .045), (.07, .060), (.29, .060), (.302, .053)], n=28)
    for i in range(3): cut(o, xf(box(D, (.075, .09, .026), (0, 0, 0), 0), (0, .058, -.115 - i * .062), (-18, 0, 0)))
    for s in (-1, 1):
        for i in range(3): cut(o, xf(box(D, (.08, .026, .026), (0, 0, 0), 0), (s * .062, .012, -.115 - i * .062), (0, s * 18, 0)))
        box(M['grey'], (.008, .05, .20), (s * .059, -.032, -.18), .002, seg=1)
    lathe(M['rubber'], [(0, .026), (.22, .026)], (0, 0, -.08), n=14); bore(M, -.3015)
def brake(M):
    D = M['grey']; lathe(M['black'], [(0, .046), (.006, .051), (.05, .051), (.056, .046), (.07, .046)], n=28)
    o = prism(D, [(-.06, -.052), (-.06, .052), (-.085, .066), (-.31, .066), (-.33, .052), (-.33, -.052), (-.31, -.062), (-.085, -.062)], .155, bev=.016, seg=2)
    for i in range(3): cut(o, box(D, (.3, .084, .042), (0, 0, -.125 - i * .067), 0)) # wide side ports with baffles between
    for i in range(2): cut(o, box(D, (.03, .1, .03), (0, .06, -.158 - i * .067), 0))
    tube(D, [(.07, .036), (.07, .042), (.32, .042), (.32, .036)], 0, 0, 20)
    lathe(M['rubber'], [(0, .030), (.25, .030)], (0, 0, -.075), n=16); bore(M, -.3315, .03)
def suppressor(M):
    D, S, R = M['black'], M['grey'], M['rubber']
    lathe(S, [(0, .047), (.008, .054), (.075, .054), (.083, .060)], n=30)
    for i in range(18): a = 2 * math.pi * i / 18; xf(box(R, (.005, .008, .05), (0, 0, 0), .001, seg=1), (math.cos(a) * .054, math.sin(a) * .054, -.04), (0, 0, math.degrees(a)))
    lathe(D, [(0, .064), (.012, .076), (.62, .076), (.632, .070), (.638, .070), (.650, .076), (.70, .076), (.718, .064)], (0, 0, -.078), n=36)
    for z in (-.20, -.215): tube(S, [(-z, .074), (-z, .0775), (-z + .006, .0775), (-z + .006, .074)], 0, 0, 36)
    for i in range(6): a = math.pi / 3 * i; xf(cyl(R, .010, .006, (0, 0, 0), 'z', 10, 0), (math.cos(a) * .046, math.sin(a) * .046, -.7955)) # spanner holes
    for i, w in enumerate((.10, .07)): box(M['white'], (.002, .006, w), (-.0765, .010 - i * .016, -.42), 0)
    lathe(R, [(0, .024), (.003, .024)], (0, 0, -.7955), n=16)
def extended(M):
    D, S = M['black'], M['grey']; lathe(D, [(0, .046), (.006, .053), (.06, .053), (.07, .046)], n=26)
    o = lathe(S, [(0, .043), (.36, .043), (.366, .038)], (0, 0, -.06), n=30)
    for i in range(6): a = math.pi / 3 * i; cut(o, cyl(S, .012, .26, (math.cos(a) * .049, math.sin(a) * .049, -.24), 'z', 12, 0)) # flutes
    lathe(D, [(0, .043), (.006, .050), (.10, .050), (.112, .043)], (0, 0, -.42), n=28)
    for i in range(3): tube(M['rubber'], [(.445 + i * .024, .049), (.445 + i * .024, .0515), (.453 + i * .024, .0515), (.453 + i * .024, .049)], 0, 0, 28)
    bore(M, -.5325)

def under(m, trim, l): # clamp for the underside
    prism(m, [(l / 2, .028), (-l / 2, .028), (-l / 2, -.02), (-l / 2 + .02, -.045), (l / 2 - .02, -.045), (l / 2, -.02)], .142, bev=.008); cyl(trim, .015, .165, (0, .008, l * .3), 'x', 6, .003); cyl(trim, .015, .165, (0, .008, -l * .3), 'x', 6, .003)
def vgrip(M):
    P, R, S = M['plast'], M['rubber'], M['grey']; under(P, S, .24)
    prism(P, [(.085, -.035), (-.085, -.035), (-.062, -.085), (.062, -.085)], .118, bev=.012)
    pr = [(0, .054), (.02, .058)]
    for i in range(8): pr += [(.035 + i * .032, .0545), (.043 + i * .032, .060), (.055 + i * .032, .060), (.063 + i * .032, .0545)]
    lathe(P, pr + [(.31, .059), (.345, .065), (.37, .062), (.38, .05)], (0, -.07, 0), (-90, 0, 0), 28)
    lathe(R, [(0, .05), (.012, .05), (.018, .04)], (0, -.445, 0), (-90, 0, 0), 24); box(S, (.05, .006, .008), (0, -.464, 0), .001, seg=1)
    for s in (-1, 1): bolt(S, (s * .06, -.055, 0), .012)
def agrip(M): # deep at the back, running up to the front
    P, R, S = M['plast'], M['rubber'], M['grey']; under(P, S, .56)
    o = prism(P, [(.25, -.03), (-.27, -.03), (-.29, -.055), (-.22, -.085), (-.05, -.135), (.09, -.235), (.15, -.262), (.205, -.245), (.225, -.19)], .112, bev=.026, seg=3)
    cut(o, prism(P, [(.165, -.075), (.0, -.075), (.075, -.155), (.15, -.20), (.172, -.185)], .5, bev=0))
    for s in (-1, 1): prism(R, [(-.05, -.118), (.085, -.21), (.10, -.19), (-.03, -.10)], .008, s * .056, .003, 1)
    for i in range(7): t = i / 6; xf(box(R, (.085, .010, .014), (0, 0, 0), .003, seg=1), (0, -.128 - .098 * t, -.055 + .135 * t), (35, 0, 0))
def hgrip(M): # low panel with a stop in front of the hand
    P, R, S = M['plast'], M['rubber'], M['grey']
    o = prism(P, [(.27, .024), (-.25, .024), (-.27, .0), (-.265, -.085), (-.245, -.095), (-.215, -.08), (-.19, -.04), (.25, -.032), (.27, -.02)], .128, bev=.012, seg=2)
    for i in range(9): box(R, (.10, .008, .016), (0, -.036, .20 - i * .042), .003, seg=1)
    for z in (.21, -.225): cyl(S, .012, .134, (0, .004, z), 'x', 8, .003)
def laser(M):
    D, F, S, R, G = M['black'], M['plast'], M['grey'], M['rubber'], M['glass']
    for s in (-1, 1): prism(D, [(.075, -.026), (-.075, -.026), (-.075, .02), (.075, .02)], .016, s * .066, .004, 1)
    cyl(S, .013, .16, (0, -.002, .02), 'x', 6, .003)
    prism(F, [(.15, .0), (-.15, .0), (-.155, .015), (-.155, .085), (-.14, .098), (.12, .098), (.15, .08)], .122, bev=.012, seg=2)
    prism(D, [(.10, .095), (-.06, .095), (-.055, .106), (.09, .106)], .075, bev=.004)
    box(R, (.034, .010, .05), (0, .108, .03), .004); cyl(S, .011, .012, (-.03, .104, -.095), 'y', 10, .002); cyl(S, .011, .012, (.03, .104, -.095), 'y', 10, .002)
    lathe(D, [(0, .026), (.022, .026), (.024, .021)], (-.024, .052, -.15), n=18); lathe(G, [(0, .015), (.003, .015)], (-.024, .052, -.1725), n=12)
    lathe(D, [(0, .02), (.012, .02), (.014, .014)], (.034, .034, -.15), n=16); lathe(M['red'], [(0, .010), (.002, .010)], (.034, .034, -.163), n=10)
    cyl(D, .02, .016, (.034, .068, .15), 'z', 14, .003); sweep(R, curve([(.155, .035), (.19, .03), (.20, .0), (.17, -.015), (.12, -.018)], 4), .012, .012, .003)
    box(M['white'], (.002, .02, .05), (-.0615, .05, .03), 0); box(M['red'], (.002, .012, .012), (-.0615, .05, -.04), 0)
def railshort(M): rail(M['black'], -.21, .21, 0, .13, .083)
def raillong(M): rail(M['black'], -.42, .42, 0, .13, .083)

PIECES = {'RedDot': reddot2, 'Reflex': reflex, 'Scope': scope, 'Holo': holosight, 'IronRear': ironrear, 'IronFront': ironfront, 'Tip': tip, 'FlashHider': flash, 'Compensator': comp,
    'MuzzleBrake': brake, 'Suppressor': suppressor, 'Extended': extended, 'VGrip': vgrip, 'AGrip': agrip, 'HGrip': hgrip, 'Laser': laser, 'RailShort': railshort, 'RailLong': raillong}
AT = {name: (i % 6 * .75, -(i // 6) * .85, 0) for i, name in enumerate(PIECES)} # stood apart, so they don't shade each other
def build():
    M = mats()
    for name, fn in PIECES.items():
        old = set(bpy.context.collection.objects); group(name); fn(M)
        for o in bpy.context.collection.objects:
            if o not in old: o.data.transform(Matrix.Translation(AT[name]))
if __name__ == '__main__':
    import finish as F
    corners, bake = kit.corners, F.bake
    kit.corners = lambda o, groups: {g: (P - np.array(AT[g]), uv, no, tri) for g, (P, uv, no, tri) in corners(o, groups).items()} # each about its own mount
    F.bake = lambda o, name, size=768, samples=12: bake(o, name, min(size, 768), samples)
    eyes = [((x - .15, y + .35, 1.05), 1) for x, y, _ in AT.values()] # seen from behind and a little above
    o = F.finish('Attach', build, eyes, '-d' in sys.argv) # -d = a quick rough bake
    if '-p' in sys.argv: preview(o, 'Attach', [((3.2, 1.6, 6.2), (1.85, -.75, -.1), 36), ((.2, 1.4, -6.2), (1.85, -.75, -.1), 36)], (1300, 780), 8)
