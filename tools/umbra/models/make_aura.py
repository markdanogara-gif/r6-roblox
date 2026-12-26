"""The pieces that give Umbra its first concept's look: glowing lancet windows, roof spires, bare trees, brass lanterns,
the deck's brass rail and collar. Writes aura.json. Length X, front -Y, floor 0."""
import sys,os;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bpy;bpy.ops.wm.read_factory_settings(use_empty=True)
from kit import *
random.seed(31);U=random.uniform
def arch(w,h,n=7):
    """pointed window outline, sill at 0"""
    s=h-w*.95;o=[(-w/2,0),(w/2,0)]
    for i in range(n+1):t=math.acos(.5)*i/n if n else 0;o.append((-w/2+w*math.cos(t),s+w*math.sin(t)))
    for i in range(n-1,-1,-1):t=math.acos(.5)*i/n;o.append((w/2-w*math.cos(t),s+w*math.sin(t)))
    return o
# lancet windows for blank stretches of the outside walls: 1.7 wide, 4.6 tall, deep dark surround
for name,m in(('LancetAmber','glowamber'),('LancetRed','glowred'),('LancetDark','paneblack')):
    p=Prop(name);up=RX(90);a=arch(1.5,4.4);p.prism(m,a,.06,T((0,-.02,.1))@up)
    o=arch(2.3,5.2);b=bmesh.new();n=len(a);O=[(x,z-.4) for x,z in o]
    V=[[b.verts.new((x,y,z+.1)) for x,z in L] for y in(0,-.42) for L in(O,a)]
    for i in range(n):
        j=(i+1)%n
        for q in((0,2),(2,3),(3,1)):b.faces.new((V[q[0]][i],V[q[0]][j],V[q[1]][j],V[q[1]][i]))
    p.put('blackstone',b);p.box('blackstone',(2.7,.75,.3),T((0,-.36,-.35)),.05)
    p.box('iron',(.09,.1,4.2),T((0,-.12,2.15)),0)
    for z in(1.1,2.2,3.3):p.box('iron',(1.45,.1,.08),T((0,-.12,z)),0)
    p.done()
# pier and spike for the roof line; origin at the foot
p=Prop('RoofSpire');p.box('blackstone',(1.5,1.5,3),T((0,0,1.5)),.08);p.box('blackstone',(1.95,1.95,.35),T((0,0,3.1)),.08);p.box('blackstone',(1.2,1.2,.4),T((0,0,3.45)),.05)
p.lathe('blackstone',[(3.6,0),(3.6,.72),(4.3,.42),(7.2,0)],RZ(45),4);p.done()
# old bare trees
def tree(name,seed,H):
    random.seed(seed);p=Prop(name)
    def limb(q,d,L,r,n):
        pts=[q]
        for i in range(4):
            d=(d+Vector((U(-.22,.22),U(-.22,.22),U(-.05,.2)))).normalized();pts.append(pts[-1]+d*L/4)
        # tapered: two tubes, the second thinner
        p.tube('bark',[tuple(v) for v in pts[:3]],r,7);p.tube('bark',[tuple(v) for v in pts[2:]],r*.72,6)
        if n==0:return
        for k in range(3 if n>1 else 2):
            t=random.choice((2,3,4));a=U(0,6.28);side=Vector((math.cos(a),math.sin(a),U(.15,.7))).normalized();limb(pts[t],(d*.55+side*.8).normalized(),L*U(.5,.72),r*.5,n-1)
    limb(Vector((0,0,-.6)),Vector((U(-.15,.15),U(-.15,.15),1)).normalized(),H,.62,3);p.done()
tree('DeadTreeA',4,11);tree('DeadTreeB',9,13)
# lantern: glowing glass between brass caps, on a bracket behind; centre of the glass at 0
p=Prop('Lantern');p.lathe('glowlamp',[(-.62,0),(-.62,.4),(.62,.4),(.62,0)],n=20)
for z in(-.72,.64):p.lathe('gold',[(z,0),(z,.5),(z+.1,.5),(z+.1,0)],n=20)
p.lathe('gold',[(.74,.34),(1.0,.12),(1.12,0)],n=16);[p.rod('gold',(.45*math.cos(t),.45*math.sin(t),-.68),(.45*math.cos(t),.45*math.sin(t),.68),.035,6) for t in(.8,2.35,3.95,5.5)]
p.box('iron',(.5,.12,1.9),T((0,.72,0)),.03);p.box('iron',(.16,.6,.14),T((0,.45,-.8)),.02);p.box('iron',(.16,.6,.14),T((0,.45,.76)),.02);p.done()
# post lantern for gate piers: square, 1.5 across, foot at 0
p=Prop('PostLantern');p.box('iron',(1.5,1.5,.22),T((0,0,.11)),.04);p.box('glowlamp',(1.02,1.02,1.5),T((0,0,.98)),.03);p.box('iron',(1.55,1.55,.18),T((0,0,1.84)),.04);p.lathe('iron',[(1.93,0),(1.93,.8),(2.6,.12),(2.9,0)],RZ(45),4)
[p.box('iron',(.12,.12,1.6),T((x,y,.95)),0) for x in(-.56,.56) for y in(-.56,.56)];p.done()
# deck: brass rail round the well (plan angles as in build_place, 197 to 525) and a brass collar on the pier; centre at 0, deck floor at 0
p=Prop('DeckRail');A=[math.radians(197+328*i/72) for i in range(73)];rr=12.4
for z,r in((3.0,.17),(1.6,.07),(.45,.07)):p.tube('gold',[(rr*math.cos(t),rr*math.sin(t),z) for t in A],r,8)
for i in range(0,73,4):
    t=A[i];x,y=rr*math.cos(t),rr*math.sin(t);p.lathe('gold' if i%12==0 else 'iron',[(0,0),(0,.2),(.12,.2),(.2,.08),(2.9,.08),(3.0,.0)],T((x,y,0)),10)
    if i%12==0:p.ball('gold',.27,T((x,y,3.1)),2)
p.lathe('gold',[(-.02,12.0),(.1,12.0),(.1,12.75),(-.02,12.75)],n=72);p.done()
p=Prop('Collar');p.lathe('gold',[(.3,5.3),(.3,6.3),(.75,6.5),(1.25,6.5),(1.5,6.3),(1.56,5.2)],n=56)
for i in range(28):t=2*math.pi*i/28;p.ball('iron',.12,T((6.5*math.cos(t),6.5*math.sin(t),1.0)))
p.done()
json.dump(OUT,open(sys.argv[1],'w'))
