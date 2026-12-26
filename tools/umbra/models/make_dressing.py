"""Umbra's furniture, table clutter and litter, modelled in Blender. Writes dressing.json. Furniture: length X, front -Y, floor 0."""
import sys,os;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bpy;bpy.ops.wm.read_factory_settings(use_empty=True)
from kit import *
random.seed(5);U=random.uniform;S=Matrix.Scale
def at(x,y,z=0,rz=0,rx=0,ry=0):return T((x,y,z))@RZ(rz)@RX(rx)@RY(ry)
BK=('bookred','bookgreen','bookblue','booktan')
def book(p,M,w=.62,h=.85,t=.16,m=None):
    m=m or random.choice(BK);p.box(m,(w,h,.03),M@T((0,0,.015)),0);p.box(m,(w,h,.03),M@T((0,0,t-.015)),0);p.box(m,(.03,h,t),M@T((-w/2+.015,0,t/2)),0);p.box('paper',(w-.07,h-.08,t-.06),M@T((.01,0,t/2)),0)
def panel(p,m,w,h,M,d=.05,fr=.16):
    """raised frame round a sunk panel, facing -Y"""
    for sx in(-1,1):p.box(m,(fr,d,h),M@T((sx*(w-fr)/2,0,0)),.012)
    for sz in(-1,1):p.box(m,(w-2*fr,d,fr),M@T((0,0,sz*(h-fr)/2)),.012)
    p.box(m,(w-2*fr-.12,d*.6,h-2*fr-.12),M@T((0,.01,0)),.02)
def knob(p,x,y,z,r=.07):p.ball('brass',r,T((x,y,z)),2)
def pull(p,x,y,z,w=.4):p.rod('brass',(x-w/2,y-.07,z),(x+w/2,y-.07,z),.03,6);[p.rod('brass',(x+s*w/2,y,z),(x+s*w/2,y-.07,z),.03,6) for s in(-1,1)]
def shardpoly(r):n=random.choice((3,4,4,5));a=sorted(U(0,6.28) for _ in range(n));a=[2*math.pi*i/n+U(-.4,.4) for i in range(n)];return[(r*U(.4,1.2)*math.cos(t),r*U(.4,1.2)*math.sin(t)) for t in a]
# ================================================================ furniture
def desk(name,turned):
    p=Prop(name);L,D=6,3;p.box('walnut',(L,D,.16),T((0,0,2.97)),.05);p.box('walnut',(L-.16,D-.16,.1),T((0,0,2.84)),.02);p.box('leather',(L-1.4,D-1.1,.012),T((0,0,3.052)),0)
    for sx in(-1,1):
        x=sx*(L/2-.95);p.box('walnut',(1.6,D-.4,2.6),T((x,0,1.5)),.04);p.box('walnut',(1.7,D-.3,.22),T((x,0,.11)),.04)
        for i in range(3):
            z=.62+.82*i;out=.5 if turned and i==2 and sx>0 else 0;panel(p,'walnut',1.44,.72,T((x,-D/2+.18-out,z)),.06,.08);pull(p,x,-D/2+.14-out,z)
            if out:p.box('walnut',(1.3,.5,.5),T((x,-D/2+.18-out/2,z)),.01)
        for s in(-1,1):p.box('brass',(.14,.14,.05),T((sx*(L/2-.06),s*(D/2-.06),3.03)),.01)
    p.box('walnut',(L-3.4,.1,2.4),T((0,D/2-.4,1.65)),.02);panel(p,'walnut',2.5,2.1,T((0,D/2-.18,1.65))@RZ(180),.05,.2);panel(p,'walnut',1.44,.5,T((0,-D/2+.18,2.55)),.05,.08);p.done()
desk('DeskA',0);desk('DeskB',0)
p=Prop('Table') # heavy refectory table: panelled plinth keeps it honest cover
for i in range(5):p.box('oak',(6+U(-.05,.05),.585,.2),T((U(-.03,.03),-1.2+.6*i,2.95)),.025)
for sx in(-1,1):p.box('oak',(.22,3,.12),T((sx*2.7,0,2.79)),.02)
p.box('oak',(5.0,2.1,2.5),T((0,0,1.5)),.03);p.box('oak',(5.3,2.4,.26),T((0,0,.13)),.05)
for sx in(-1.55,0,1.55):[panel(p,'oak',1.45,2.2,T((sx,s*1.07,1.5))@RZ(0 if s<0 else 180),.07,.18) for s in(-1,1)]
for sx in(-1,1):panel(p,'oak',1.9,2.2,T((sx*2.52,0,1.5))@RZ(sx*90),.07,.2)
p.done()
def crate(name,broken):
    p=Prop(name);L,H=3.2,3.1
    p.box('dark',(L-.28,L-.28,H-.3),T((0,0,H/2)),0)
    for i in range(5):
        z=.36+.6*i
        for a in range(4):
            if broken and (a,i) in((0,3),(0,2),(3,4)):continue
            p.box('plank',(L-.1+U(-.03,.03),.12,.54),RZ(90*a)@T((0,-L/2+.1,z))@RY(U(-.8,.8)),.02)
    for a in range(4):
        for sx in(-1,1):p.box('plank',(.36,.12,H),RZ(90*a)@T((sx*(L/2-.2),-L/2-.0,H/2)),.02)
        if not(broken and a==0):p.box('plank',(L*1.2,.1,.32),RZ(90*a)@T((0,-L/2-.0,H/2))@RY(40),.02)
        for sx in(-1,1):
            for z in(.25,H-.25):p.box('rust',(.42,.03,.42),RZ(90*a)@T((sx*(L/2-.18),-L/2-.075,z)),.01);[p.ball('iron',.035,RZ(90*a)@T((sx*(L/2-.18)+dx,-L/2-.095,z+dz))) for dx,dz in((-.12,.12),(.12,-.12))]
    for i in range(5):
        if broken and i==1:continue
        p.box('plank',(L+.02,.56,.12),T((0,-1.24+.62*i,H-.03))@RZ(U(-1,1)*(5 if broken and i==2 else .4)),.02)
    if broken:
        for i in range(26):p.rod('straw',(U(-1.2,1.2),-L/2+U(-.5,.3),1.2+U(0,1.1)),(U(-1.2,1.2),-L/2+U(-.6,.1),1.0+U(0,1.1)),.018,4)
    p.done()
crate('CrateA',0);crate('CrateB',1)
p=Prop('Cabinet');L,D,H=6,1.4,4.2
p.box('walnut',(L-.1,D-.16,H-.5),T((0,.06,H/2)),.03);p.box('walnut',(L,D,.3),T((0,0,.15)),.05);p.box('walnut',(L+.15,D+.06,.18),T((0,-.03,H-.1)),.06);p.box('walnut',(L,D,.1),T((0,0,H-.25)),.03)
for i in range(3):
    x=-2+2*i
    if i==1:
        M=T((x,-D/2+.12,0));panel(p,'walnut',1.86,2.5,M@T((0,0,1.75)),.09,.22);knob(p,*(M@Vector((.75,-.08,1.8))))
        for z in():[p.lathe('ceramic' if k%2 else 'bottle',[(0,0),(0,.13),(.35,.14),(.45,.06),(.6,.05),(.6,0)],T((x-.5+.4*k,-D/2+.1,z)),10) for k in range(3)]
    else:panel(p,'walnut',1.86,2.5,T((x,-D/2+.1,1.75)),.09,.22);knob(p,x-.75*(i-1),-D/2+.02,1.8)
    panel(p,'walnut',1.86,.6,T((x,-D/2+.1,3.4)),.08,.1);pull(p,x,-D/2+.05,3.4,.5)
p.done()
def shelf(name,mess):
    p=Prop(name);L,D,H=8,1.3,7.65
    p.box('walnut',(L,.08,H),T((0,D/2-.05,H/2)),0)
    for x in(-L/2+.1,0,L/2-.1):p.box('walnut',(.2,D-.05,H),T((x,0,H/2)),.03)
    p.box('walnut',(L+.2,D+.16,.28),T((0,-.04,H-.1)),.07);p.box('walnut',(L+.1,D+.06,.35),T((0,-.02,.17)),.05)
    for i in range(6):
        z=.4+i*1.36
        for h in(-1,1):
            tilt=-7 if mess and (i,h)==(3,1) else 0;M=T((h*L/4,0,z))@RY(tilt);p.box('walnut',(L/2-.2,D-.12,.1),M,.02)
            if i==5:continue
            x=-L/4+.2;lean=0
            while x<L/4-.35:
                w=U(.1,.24);hh=U(.72,1.1);r=random.random()
                if r<(.16 if mess else .07):x+=U(.3,.9);lean=U(8,22);continue
                if r<.2 and x<L/4-1.3 :
                    zz=.05
                    for k in range(random.randint(2,4)):t=U(.12,.2);book(p,M@at(x+.5,-.05,zz,90+U(-9,9)),.6,.86,t);zz+=t
                    x+=1.05;continue
                a=lean if lean else 0;lean=0;p.box(random.choice(BK),(w,U(.7,.85),hh),M@T((x+w/2+(hh*.5*math.sin(math.radians(a))),-.02+U(-.08,.05),.05+hh/2*math.cos(math.radians(a))))@RY(a),.015);p.box('brass' if random.random()<.25 else 'paper',(w+.004,.02,.05),M@T((x+w/2+(hh*.5*math.sin(math.radians(a))),-.44,.05+hh*.72)),0) if a==0 and random.random()<.4 else None
                x+=w+(.012 if not a else .25)
    p.done()
shelf('ShelfA',0);shelf('ShelfB',0)
p=Prop('Locker');L,D,H=6,1.3,7
p.box('greenmetal',(L-.06,D-.16,H-.2),T((0,.06,H/2)),.03);p.box('iron',(L,D-.1,.2),T((0,0,.1)),.02);p.box('greenmetal',(L,D,.08),T((0,0,H-.04)),.02)
for i in range(4):
    x=-2.25+1.5*i;op=0;M=T((x-.7,-D/2+.13,0))@RZ(-op)@T((.7,0,0))
    if op>9:p.box('dark',(1.3,.02,6.4),T((x,-D/2+.135,3.5)),0);p.page('linen',.9,2.4,T((x+.1,-D/2+.1,4.2))@RX(90),.12)
    p.box('greenmetal',(1.4,.07,6.5),M@T((0,0,3.5)),.025);p.box('steel',(.12,.09,.5),M@T((.5,-.06,3.6)),.02);p.box('paper',(.5,.02,.2),M@T((0,-.045,5.4)),0)
    for z in(6.1,6.25,6.4,.7,.85,1.0):p.box('dark',(.8,.03,.05),M@T((0,-.03,z)),0);p.box('greenmetal',(.8,.06,.03),M@T((0,-.06,z+.04))@RX(25),0)
p.done()
p=Prop('Counter');L,D,H=8,1.9,3.1
p.box('steel',(L-.06,D-.3,H-.5),T((0,.05,H/2)),.02);p.box('iron',(L-.2,D-.5,.3),T((0,.05,.15)),0);p.box('marble',(L+.08,D,.2),T((0,0,H-.1)),.04);p.box('marble',(L,.12,.5),T((0,D/2-.08,H+.2)),.03)
for i in range(4):
    x=-3+2*i
    if i==2:
        p.box('ceramic',(1.6,1.2,.06),T((x,-.05,H+.03)),.02);p.box('dark',(1.35,.95,.02),T((x,-.05,H+.07)),0);p.tube('brass',[(x,.6,H),(x,.6,H+.8),(x,.5,H+.98),(x,.25,H+1.0),(x,.1,H+.9),(x,.1,H+.75)],.055,8);[p.lathe('brass',[(0,.05),(.2,.05),(.22,.13),(.3,.13),(.32,0)],T((x+s*.4,.6,H)),10) for s in(-1,1)]
    o=0;panel(p,'steel',1.86,.62,T((x,-D/2+.2-o,2.45)),.06,.07);pull(p,x,-D/2+.16-o,2.45,.7);panel(p,'steel',1.86,1.7,T((x,-D/2+.2,1.2)),.06,.12);pull(p,x+.6,-D/2+.16,1.9,.3)
    if o:p.box('steel',(1.7,o,.5),T((x,-D/2+.2-o/2,2.42)),.0)
p.done()
p=Prop('Workbench');L,D,H=7,1.9,3
for i in range(3):p.box('oak',(L+U(-.06,.06),.62,.26),T((0,-.63+.63*i,H-.13)),.03)
for sx in(-1,1):
    for y in(-.7,.7):p.box('oak',(.36,.36,H-.26),T((sx*3.1,y,(H-.26)/2)),.03)
p.box('oak',(L-1,.12,2.3),T((0,.75,1.5)),.02);p.box('oak',(L-.7,1.5,.14),T((0,0,.75)),.02);p.box('oak',(L-.6,.12,.35),T((0,-.75,2.5)),.02)
p.box('iron',(.9,.5,.3),T((2.5,-.65,H+.15)),.05);p.box('iron',(.9,.18,.42),T((2.5,-.98,H+.3)),.04);p.box('iron',(.9,.18,.42),T((2.5,-.62,H+.3)),.04);p.rod('steel',(2.5,-1.25,H+.18),(2.5,-.4,H+.18),.06);p.rod('steel',(2.15,-1.22,H+.18),(2.85,-1.22,H+.18),.035)
p.box('redmetal',(1.5,.8,.62),T((-2.3,.2,1.13)),.04);p.box('redmetal',(1.52,.82,.08),T((-2.3,.2,1.48)),.02)
for i in range(4):p.lathe('rust' if i%2 else 'steel',[(0,.2),(.5,.2),(.5,.16),(.1,.16)],T((-.4+.5*i,.1,.82)),14)
for i in range(0):p.torus('straw',.07,.02,at(U(-2.8,1.8),U(-.8,.7),H+.02,U(0,360)),8,3)
p.tube('steel',[(-1.5,.3,H+.05),(-.5,.3,H+.05)],.05,6);p.box('oak',(.45,.12,.3),T((-1.7,.3,H+.12)),.04);p.page('steel',1.2,.35,at(-.9,-.3,H+.02,12),.02,2);p.box('oak',(.4,.1,.4),at(-1.7,-.46,H+.1,12),.03);p.done()
p=Prop('Bench');L,D=6,1.5
p.box('walnut',(L,D,.16),T((0,0,1.42)),.05);p.box('walnut',(L-.3,D-.2,.3),T((0,0,1.2)),.03);p.box('walnut',(L-.1,.1,1.05),T((0,D/2-.1,.55)),.0);p.box('walnut',(L-.1,.12,1.05),T((0,-D/2+.18,.55)),.02)
for sx in(-1,1):p.box('walnut',(.35,D-.1,1.3),T((sx*(L/2-.25),0,.65)),.05)
for i in range(3):b=T((-1.95+1.95*i+U(-.05,.05),-.05,1.62))@RZ(0);p.box('cloth',(1.86,1.3,.28),b,.11);p.ball('brass',.05,b@T((0,0,.14)),1)
p.done()
p=Prop('BenchBack');p.box('walnut',(6,.16,.25),T((0,0,3.5)),.06);p.box('walnut',(5.9,.1,2),T((0,.03,2.4)),0)
for i in range(4):panel(p,'walnut',1.44,1.8,T((-2.2+1.466*i,-.05,2.45)),.07,.15)
p.done()
p=Prop('Bed');L,D=6.5,3.2 # head at -X
for x,h in((-L/2+.1,3.6),(L/2-.1,2.4)):
    for y in(-1,1):p.rod('iron',(x,y*(D/2-.12),0),(x,y*(D/2-.12),h),.09,10);p.ball('brass',.14,T((x,y*(D/2-.12),h+.08)),2)
    p.rod('iron',(x,-D/2+.12,h-.12),(x,D/2-.12,h-.12),.07,8);p.rod('iron',(x,-D/2+.12,1.2),(x,D/2-.12,1.2),.07,8)
    for i in range(6):y=-D/2+.55+i*.42;p.rod('iron',(x,y,1.2),(x,y,h-.12),.04,6)
for y in(-1,1):p.box('iron',(L-.2,.1,.22),T((0,y*(D/2-.12),1.1)),.02)
p.box('dark',(L-.4,D-.4,.9),T((0,0,.6)),0);p.box('linen',(L-.35,D-.3,.6),T((0,0,1.45)),.16);p.box('linen',(1.1,1.7,.36),at(-L/2+.95,.1,1.9,0,0,-12),.15)
p.box('cloth',(3.9,D-.1,.5),T((1.2,0,1.6)),.14);p.box('linen',(.5,D-.08,.54),T((-.95,0,1.6)),.14);p.done()
def console(name,lit):
    p=Prop(name);L,D,H=6,1.8,3.15
    b=bmesh.new();pr=[(D/2,0),(D/2,H),(.25,H),(-D/2+.1,2.55),(-D/2+.05,2.4),(-D/2+.3,2.25),(-D/2+.3,0)];A=[[b.verts.new((x,y,z)) for y,z in pr] for x in(-L/2,L/2)];b.faces.new(A[0]);b.faces.new(A[1][::-1])
    for i in range(7):j=(i+1)%7;b.faces.new((A[0][i],A[0][j],A[1][j],A[1][i]))
    p.put('greenmetal',b);p.box('iron',(L+.06,D-.3,.2),T((0,.1,.1)),.02)
    for i in range(3):
        x=-2+2*i;panel(p,'greenmetal',1.8,1.8,T((x,-D/2+.28,1.2)),.05,.1);[p.box('dark',(1.1,.03,.05),T((x,-D/2+.25,.8+.12*k)),0) for k in range(4)]
        M=T((x,-.3,2.82))@RX(27) ;p.lathe('brass',[(0,.36),(.08,.36),(.1,.3),(.05,.28)],M@T((-.5,.05,0)),20);p.lathe('ceramic',[(.05,0),(.05,.29)],M@T((-.5,.05,0)),18);p.box('iron',(.03,.24,.02),M@T((-.5,.13,.07))@RZ(0),0)
        for k in range(6):q=M@T((.05+.24*(k%3),-.2+.32*(k//3),0));(p.lathe('iron',[(0,.08),(.14,.07),(.14,0)],q,10) if (k+i)%3 else p.lathe('amber' if lit and k%2 else 'redmetal',[(0,.07),(.08,.06),(.12,0)],q,10))
    p.box('dark',(1.7,.05,.8),T((0,.32,H+.45)),0);p.box('iron',(1.95,.7,1.05),T((0,.55,H+.5)),.06);p.box('screen' if lit else 'dark',(1.45,.03,.62),T((0,.185,H+.5)),0)
    if 0:[p.prism('glass',shardpoly(.16),.02,at(U(-.6,.6),-.1+U(-.3,.2),2.95,U(0,360),27)) for _ in range(6)]
    p.tube('rubber',[(1.1,.5,H+.3),(1.5,.45,H+.15),(2.2,.5,H+.06),(2.9,.6,H+.05),(3.1,.6,2.2),(3.1,.7,.1)],.05);p.done()
console('ConsoleA',1);console('ConsoleB',1)
p=Prop('Rack');L,D,H=7,1.4,6.9
for x in(-L/2+.12,-L/6,L/6,L/2-.12):p.box('iron',(.2,D-.1,H),T((x,0,H/2)),.03)
p.box('iron',(L,D-.1,.2),T((0,0,H-.1)),.03);p.box('iron',(L,D-.1,.25),T((0,0,.12)),.03);p.box('dark',(L-.3,D-.5,H-.3),T((0,.15,H/2)),0)
for c in range(3):
    x=-L/3+c*L/3;z=.4
    while z<6.2:
        h=random.choice((.5,.8,1.1));k=random.random()
        if k<.15:[p.tube('rubber',[(x+U(-.8,.8),-.3,z+h),(x+U(-.8,.8),-.6,z+.3),(x+U(-.8,.8),-.45,z-.2)],.035,5) for _ in range(5)];z+=h;continue
        p.box('greenmetal' if k<.6 else 'steel',(2.05,.16,h-.05),T((x,-.52,z+h/2)),.02)
        for sx in(-1,1):p.rod('steel',(x+sx*.85,-.6,z+h*.25),(x+sx*.85,-.72,z+h*.5),.03,5)
        for j in range(random.randint(2,4)):
            q=T((x-.6+.38*j,-.6,z+h/2))@RX(90);r=random.random()
            if r<.35:p.lathe('iron',[(0,.13),(.12,.11),(.12,0)],q,12)
            elif r<.65:p.lathe('brass',[(0,.17),(.05,.17),(.05,.13)],q,14);p.lathe('ceramic',[(.03,0),(.03,.14)],q,12)
            else:p.lathe('cyan' if r<.8 else 'amber',[(0,.05),(.05,0)],q,8)
        z+=h
p.done()
def machine(name,k):
    p=Prop(name);L,D,H=5,1.8,3.4
    p.box('iron',(L,D,.4),T((0,0,.2)),.04);p.box('greenmetal',(L-.3,D-.25,H-.5),T((0,0,H/2+.1)),.1);panel(p,'greenmetal',2.0,1.9,T((-1.1,-D/2+.1,1.8)),.08,.12);[p.box('dark',(1.4,.03,.09),T((-1.1,-D/2+.06,1.25+.2*i)),0) for i in range(6)]
    for sx in(-1,1):
        for z in(.7,H-.5):p.ball('steel',.07,T((sx*(L/2-.25),-D/2+.1,z)))
    for x,z in((.7,2.5),(1.6,2.5)):q=T((x,-D/2+.12,z))@RX(90);p.lathe('brass',[(0,.36),(.14,.36),(.16,.3),(.1,.28)],q,22);p.lathe('ceramic',[(.1,0),(.1,.29)],q,20);p.box('redmetal',(.03,.02,.24),T((x,-D/2,z+.08))@RY(U(-60,60)),0)
    p.tube('rust',[(-1.4,.1,H-.2),(-1.4,.1,H+.5),(-1.2,.1,H+.75),(.8,.1,H+.75),(1.1,.1,H+.5),(1.1,.1,H-.2)],.2,10);[p.torus('iron',.24,.07,T((x,.1,H+.1)),14,6) for x in(-1.4,1.1)]
    p.torus('redmetal',.42,.055,T((-.2,-.25,H+.75))@RX(90),22,6);p.rod('iron',(-.2,-.25,H+.75),(-.2,.1,H+.75),.07);[p.rod('redmetal',(-.2-.42*math.cos(a),-.25,H+.75-.42*math.sin(a)),(-.2+.42*math.cos(a),-.25,H+.75+.42*math.sin(a)),.035,5) for a in(0,1.05,2.1)]
    p.tube('rubber',[(2.2,-.6,1.4),(2.45,-.95,1.2),(2.4,-1.05,.5),(2.0,-1.0,.08),(1.2,-1.1,.05),(.6,-1.0,.05)],.07);p.box('rust',(1.1,.05,.9),T((1.15,-D/2+.1,1.2)),.02);p.done()
machine('Machine',0)
p=Prop('Vent');L,D,H=4,4,3
p.box('steel',(L-.2,D-.2,H-.3),T((0,0,H/2+.05)),.08);p.box('iron',(L,D,.3),T((0,0,.15)),.03)
for a in range(4):[p.box('dark',(2.9,.04,.16),RZ(90*a)@T((0,-D/2+.09,.7+.33*i)),0) or p.box('steel',(2.9,.16,.04),RZ(90*a)@T((0,-D/2+.06,.82+.33*i))@RX(30),0) for i in range(6)]
p.lathe('iron',[(0,1.45),(.25,1.5),(.3,1.4),(.05,1.35)],T((0,0,H-.1)),30);p.lathe('dark',[(.02,0),(.02,1.36)],T((0,0,H-.1)),26);[p.torus('iron',.35+.33*i,.03,T((0,0,H+.12)),28,4) for i in range(4)];[p.box('steel',(1.2,.34,.04),T((0,0,H-.02))@RZ(72*i)@T((.68,0,0))@RX(25),0) for i in range(5)];p.done()
def barrel(name,m,dent):
    p=Prop(name);r=.93;p.lathe(m,[(0,0),(0,r-.08),(.05,r),(.98,r-.03),(1.03,r+.04),(1.08,r-.03),(2.0,r-.03),(2.05,r+.04),(2.1,r-.03),(3.05,r),(3.1,r-.03),(3.0,r-.1),(3.0,0)],n=30);p.lathe('steel',[(0,.13),(.08,.13),(.08,0)],T((.5,.2,3.0)),10);p.lathe('steel',[(0,.07),(.06,.07),(.06,0)],T((-.5,-.3,3.0)),8);p.done()
barrel('BarrelA','steel',0);barrel('BarrelB','greenmetal',0)
p=Prop('Mirror') # standing mirror, cracked. 5 long
p.box('walnut',(4,1.0,.5),T((0,0,.25)),.08);[p.box('walnut',(.3,.4,3.4),T((s*2.35 if 0 else s*1.9,.1,1.9)),.05) for s in(-1,1)]
p.lathe('walnut',[(-.12,0),(-.12,2.25),(.1,2.35),(.2,2.2),(.12,2.02)],T((0,.1,3.3))@RX(90),44);p.lathe('mirror',[(.1,0),(.1,2.06),(.04,2.06),(.04,0)],T((0,.1,3.3))@RX(90),44)
for i in range(0):
    a=U(0,6.28);r=0;q=[(.5,-.01,3.9)]
    for k in range(5):r+=U(.25,.42);a+=U(-.3,.3);x,z=.5+r*math.cos(a),3.9+r*math.sin(a);q.append((x,-.01,z)) if x*x+(z-3.3)**2<4 else None
    if len(q)>1:p.tube('dark',q,.012,3)
p.done()
p=Prop('Coats');p.box('walnut',(7,.12,.4),T((0,0,5.6)),.03);p.box('walnut',(7,.5,.1),T((0,-.18,6.0)),.03)
for i in range(6):
    x=-2.9+1.16*i;p.tube('brass',[(x,-.05,5.6),(x,-.3,5.52),(x,-.36,5.68)],.03,5)
    if i in(1,4):continue
    m=('coat','cloth','leather','coat','coat','leather')[i];b=bmesh.new();n=14;R_=[]
    for z,rx,ry in((5.6,.1,.08),(5.4,.34,.13),(5.1,.46,.17),(4.2,.44,.17),(3.2,.52,.2),(2.3,.6,.22)):R_.append([b.verts.new((x+rx*math.cos(2*math.pi*k/n)*(1+.1*math.sin(5*2*math.pi*k/n)*(5.6-z)/3),-.3+ry*math.sin(2*math.pi*k/n)*(1+.25*math.cos(6*2*math.pi*k/n)*(5.6-z)/3),z)) for k in range(n)])
    for u,v in zip(R_,R_[1:]):[b.faces.new((u[k],v[k],v[(k+1)%n],u[(k+1)%n])) for k in range(n)]
    b.faces.new(R_[0]);b.faces.new(R_[-1][::-1]);p.put(m,b)
    for s in(-1,1):p.tube(m,[(x+s*.38,-.3,5.2),(x+s*.55,-.34,4.6),(x+s*.6,-.4,3.6),(x+s*.58,-.42,3.2)],.13,8)
p.done()
# ================================================================ chairs and loose furniture
def chair(name,broken):
    p=Prop(name);[p.lathe('walnut',[(0,.06),(.5,.08),(.6,.11),(.7,.07),(1.55,.1)],T((x,-.6,0)),8) for x in((-.62,.62) if not broken else(-.62,))]
    for x in(-.62,.62):p.tube('walnut',[(x,.66,0),(x,.6,.8),(x,.58,1.6),(x*.98,.68,2.5),(x*.95,.85,3.45)],.075,7)
    p.box('walnut',(1.55,1.5,.14),T((0,0,1.6)),.04);p.box('leather',(1.35,1.25,.14),T((0,-.03,1.72)),.06);p.box('walnut',(1.4,.12,.42),T((0,.82,3.3))@RX(-10),.05)
    for i in range(4):
        if broken and i==1:continue
        p.rod('walnut',(-.42+.28*i,.6,1.65),(-.4+.27*i,.8,3.15),.035,6)
    p.rod('walnut',(-.62,-.6,.65),(-.62,.63,.65),.04,6)
    if not broken:p.rod('walnut',(.62,-.6,.65),(.62,.63,.65),.04,6)
    p.done()
chair('Chair',0);chair('ChairBroken',1)
p=Prop('Stool');p.lathe('oak',[(0,0),(0,.62),(.05,.68),(.13,.68),(.16,.62),(.16,0)],T((0,0,2.0)),22);[p.rod('iron',(.62*math.cos(a),.62*math.sin(a),0),(.4*math.cos(a),.4*math.sin(a),2.0),.05,6) for a in(.8,2.37,3.94,5.5)];p.torus('iron',.55,.035,T((0,0,.7)),20,5);p.done()
p=Prop('Armchair');p.box('leather',(2.5,2.4,.8),T((0,0,.8)),.12);p.box('leather',(1.6,1.9,.4),T((0,-.15,1.35)),.15);p.box('leather',(2.4,.6,2.6),T((0,1.0,2.0))@RX(-8),.2);[p.box('leather',(.5,2.2,1.4),T((s*1.15,-.1,1.3)),.2) for s in(-1,1)];[p.lathe('walnut',[(0,.08),(.4,.13)],T((x,y,0)),8) for x in(-1,1) for y in(-.95,.95)]
for _ in range(0):p.chunk('linen',.17,T((U(-.6,.5),U(-.7,.2),1.6)),1,.6)
p.done()
p=Prop('FileCabinet');p.box('greenmetal',(1.5,1.9,4.2),T((0,.05,2.1)),.03)
for i in range(4):
    o=0;z=.6+1.02*i;panel(p,'greenmetal',1.4,.96,T((0,-.95-o,z)),.07,.08);pull(p,0,-1.0-o,z+.05,.5);p.box('paper',(.4,.02,.16),T((0,-1.0-o,z+.28)),0)
    if o>.5:
        p.box('greenmetal',(1.3,o,.06),T((0,-.95-o/2,z-.38)),0);[p.box('greenmetal',(.05,o,.7),T((s*.62,-.95-o/2,z)),0) for s in(-1,1)];[p.page('card' if k%3 else 'paper',1.1,.8,T((U(-.04,.04),-1.75+.09*k,z+.08+U(0,.12)))@RX(90+U(-14,14)),.05,2) for k in range(9)]
p.done()
p=Prop('Ladder')
for s in(-1,1):p.box('oak',(.18,.3,8),T((s*.75,0,4)),.03)
for i in range(7):p.rod('oak',(-.75,0,.8+1.08*i),(.75,0,.8+1.08*i),.07,7)
p.done()
p=Prop('Rug');p.page('rug',8,5,T((0,0,.01)),0,12,.04);p.page('rugtrim',7.2,4.2,T((0,0,.045)),0,12,.02);p.page('rug',6.7,3.7,T((0,0,.06)),0,12,.015);[p.box('linen',(.3,.03,.012),T((s*4.13,-2.4+.2*i,.045))@RZ(U(-14,14)),0) for s in(-1,1) for i in range(25)];p.done()
# ================================================================ table clutter (origin on the table top)
p=Prop('Mug');p.lathe('ceramic',[(0,0),(0,.13),(.02,.15),(.34,.15),(.34,.125),(.05,.12),(.05,0)],n=16);p.torus('ceramic',.1,.025,T((.18,0,.18))@RX(90),12,5);p.lathe('coffee',[(.22,0),(.22,.125)],n=14);p.done()
p=Prop('BookStack');z=0
for i in range(5):t=U(.12,.24);book(p,at(U(-.05,.05),U(-.05,.05),z,U(-22,22)),U(.6,.8),U(.85,1.1),t);z+=t
p.done()
def openbook(name):
    p=Prop(name)
    p.box('bookred',(1.42,1.02,.03),T((0,0,.015)),0)
    for s in(-1,1):
        b=bmesh.new();c=[[b.verts.new((s*(.02+.66*i/6),y,.03+.13*math.sin(math.pi*min(1,(i/6)**.6))*(1-i/9))) for i in range(7)] for y in(-.47,.47)];lo=[[b.verts.new((s*(.02+.66*i/6),y,.03)) for i in range(7)] for y in(-.47,.47)]
        for i in range(6):b.faces.new((c[0][i],c[0][i+1],c[1][i+1],c[1][i]));b.faces.new((c[0][i],lo[0][i],lo[0][i+1],c[0][i+1]));b.faces.new((c[1][i],c[1][i+1],lo[1][i+1],lo[1][i]))
        b.faces.new((c[0][6],lo[0][6],lo[1][6],c[1][6]));p.put('paper',b)
        for k in range(9):p.box('ink',(U(.3,.44),.022,.006),T((s*.3,.36-.085*k,.155))@RY(s*9),0)
    p.done()
openbook('OpenBook')
def text(p,M,w,h,n):
    for k in range(n):p.box('ink',(w*U(.45,.95),.018,.006),M@T((-w*U(0,.04),h/2-h*(k+.5)/n,.02)),0)
p=Prop('PaperStack')
for i in range(7):M=at(U(-.1,.1),U(-.1,.1),.014*i,U(-16,16));p.box('paper',(.72,.95,.013),M@T((0,0,.007)),0)
text(p,M,.56,.78,12);p.rod('iron',(.3,-.35,.12),(.75,.2,.12),.022,6);p.done()
p=Prop('Bottle');p.lathe('bottle',[(0,0),(0,.16),(.03,.18),(.55,.18),(.7,.08),(.95,.06),(.97,.075),(1.02,.075),(1.02,0)],n=16);p.lathe('paper',[(.15,.183),(.45,.183)],n=16);p.done()
p=Prop('Candle');p.lathe('brass',[(0,0),(0,.32),(.05,.34),(.07,.12),(.14,.1),(.2,.13),(.2,0)],n=18);p.lathe('paper',[(.18,.1),(.52,.1),(.55,.07),(.5,0)],n=12);0 and [p.ball('paper',.035,T((.1*math.cos(a),.1*math.sin(a),U(.25,.45))),1) for a in(0,1.5,3.3,4.6)];p.rod('dark',(0,0,.5),(.01,0,.62),.012,4);p.ball('fire',.035,T((.01,0,.66)),1);p.done()
p=Prop('Typewriter');p.box('iron',(1.3,1.25,.3),T((0,0,.18)),.07);p.box('iron',(1.2,.65,.4),T((0,.25,.5)),.09);p.rod('rubber',(-.75,.42,.78),(.75,.42,.78),.1,12);[p.lathe('iron',[(0,.13),(.1,.13),(.1,0)],T((s*.75,.42,.78))@RY(s*90),12) for s in(-1,1)];p.page('paper',.72,.8,T((0,.5,1.1))@RX(76),.08,4)
for r in range(4):[p.lathe('ceramic',[(0,.045),(.03,.045),(.035,0)],T((-.45+.1*k+.03*r,-.5+.13*r,.34+.04*r)),8) for k in range(10)]
p.done()
p=Prop('DeskLamp');p.lathe('brass',[(0,0),(0,.35),(.07,.33),(.1,.06),(.95,.045),(1.0,.0)],n=18);p.rod('brass',(-.3,0,1.0),(.3,0,1.0),.03,6);b=bmesh.new();n=14;A=[[b.verts.new((x,.22*r*math.cos(math.pi*k/n)*1.1,1.02+.2*r*math.sin(math.pi*k/n))) for k in range(n+1)] for x,r in((-.6,1),(.6,1))];[b.faces.new((A[0][k],A[1][k],A[1][k+1],A[0][k+1])) for k in range(n)];b.faces.new(A[0]);b.faces.new(A[1][::-1]);b.faces.new((A[0][0],A[0][n],A[1][n],A[1][0]));p.put('greenglass',b);p.box('amber',(.9,.2,.02),T((0,0,1.0)),0);p.done()
p=Prop('Radio');p.box('walnut',(1.5,.7,1.0),T((0,0,.5)),.1);p.box('cloth',(.7,.03,.66),T((-.3,-.35,.52)),0);[p.box('brass',(.03,.03,.66),T((-.6+.12*k,-.37,.52)),0) for k in range(6)];p.box('amber',(.42,.02,.2),T((.4,-.36,.72)),0);[p.lathe('iron',[(0,.09),(.08,.08),(.08,0)],T((x,-.35,.32))@RX(90),12) for x in(.27,.53)];p.done()
p=Prop('Plate');p.lathe('ceramic',[(0,0),(0,.25),(.06,.45),(.075,.44),(.03,.24),(.03,0)],n=24);0;p.rod('steel',(.55,-.35,.02),(.58,.3,.02),.02,5);p.box('steel',(.09,.2,.02),T((.58,.36,.02)),0);p.done()
p=Prop('Jars')
for x,y,h,m in((-.3,0,.7,'glass'),(.12,.15,.5,'bottle'),(.35,-.15,.85,'glass')):p.lathe(m,[(0,0),(0,.17),(h,.17),(h+.06,.12)],T((x,y,0)),14);p.lathe('brass',[(0,.14),(.08,.14),(.08,0)],T((x,y,h+.05)),12);p.lathe('coffee' if m=='glass' else 'rust',[(.02,0),(.02,.15),(h*.55,.15),(h*.55,0)],T((x,y,0)),12)
p.done()
p=Prop('Microscope');p.box('iron',(.55,.8,.1),T((0,0,.05)),.03);p.tube('iron',[(0,.3,.05),(0,.36,.5),(0,.25,.95),(0,.0,1.1)],.07,8);p.lathe('brass',[(0,.04),(.15,.05),(.2,.1),(.9,.1),(.95,.08),(1.2,.075),(1.2,0)],T((0,-.12,.42))@RX(-12),14);p.box('iron',(.5,.5,.04),T((0,-.1,.35)),0);[p.lathe('brass',[(0,.1),(.06,.1),(.06,0)],T((s*.08,.27,.7))@RY(s*90),12) for s in(-1,1)];p.done()
p=Prop('Tools');p.rod('oak',(-.6,-.2,.06),(.25,-.05,.06),.05,7);p.box('steel',(.22,.5,.16),at(.33,-.03,.08,10),.03);p.box('steel',(.9,.1,.05),at(0,.3,.03,-18),.01);p.torus('steel',.11,.045,at(.47,.15,.03),10,4);p.torus('steel',.09,.04,at(-.46,.45,.03),10,4)
p.rod('redmetal',(-.5,.62,.05),(-.1,.55,.05),.055,7);p.rod('steel',(-.1,.55,.05),(.45,.46,.05),.02,5);[p.lathe('steel',[(0,.05),(.05,.05),(.05,0)],at(U(-.7,.7),U(-.5,.6)),6) for _ in range(6)];p.done()
p=Prop('ChartRoll');[p.rod('paper',(-.9+U(-.1,.1),y,z),(.9+U(-.1,.1),y+U(-.1,.1),z),.09,10) for y,z in((-.12,.09),(.1,.09),(0,.25))];p.page('paper',1.6,1.1,at(.1,-.75,.01,8),.03,4);[p.torus('ink',.12+.11*i,.006,at(.1,-.75,.03,8),24,3) for i in range(4)];p.rod('ink',(-.5,-.75,.035),(.7,-.7,.035),.006,4);p.done()
p=Prop('Globe');p.lathe('walnut',[(0,0),(0,.4),(.08,.42),(.14,.12),(.35,.06),(.4,0)],n=18);p.torus('brass',.66,.035,T((0,0,1.02))@RX(90),28,6);p.ball('globe',.58,T((0,0,1.02)),3);[p.chunk('globeland',U(.12,.24),T((.5*math.cos(a)*math.cos(e),.5*math.sin(a)*math.cos(e),1.02+.5*math.sin(e))),2,1) for a,e in((.3,.4),(1.5,-.2),(2.6,.5),(3.9,.1),(5.1,-.5),(5.5,.7))];p.done()
p=Prop('Ashtray');p.lathe('glass',[(0,0),(0,.26),(.1,.28),(.1,.22),(.04,.2),(.04,0)],n=16);p.lathe('soot',[(.05,0),(.05,.19)],n=12);[p.rod('paper',(.05*k,-.1,.07),(.05*k+U(-.15,.15),.18,.12),.018,5) for k in(-2,0,2)];p.done()
# ================================================================ litter (origin on the floor)
def papers(name,n,r):
    p=Prop(name)
    for i in range(n):
        a=U(0,6.28);d=r*math.sqrt(U(.02,1));M=at(d*math.cos(a),d*math.sin(a),.012+.004*i,U(0,360));w,h=random.choice(((.72,.95),(.72,.95),(.5,.7)));m='paper' if U(0,1)<.8 else 'card';p.page(m,w,h,M,U(.0,.07) if i%4 else .14,3)
        if i%2:text(p,M,.5,.7,8)
    for i in range(2):a=U(0,6.28);p.chunk('paper',.15,T((r*.8*math.cos(a),r*.8*math.sin(a),.13)),2,.9)
    p.done()
papers('PapersA',9,1.7);papers('PapersB',16,2.4);papers('PapersC',5,1.1)
p=Prop('BooksFallen')
for i in range(8):a=U(0,6.28);d=U(.2,1.5);book(p,at(d*math.cos(a),d*math.sin(a),.012*i,U(0,360),U(-3,3)),U(.6,.8),U(.8,1.05),U(.13,.25))
for i in range(2):M=at(U(-1,1),U(-1,1),.42,U(0,360));p.page('paper',1.2,.85,M@T((0,0,-.2)),.3,4,.09);p.page(random.choice(BK),1.3,.95,M@T((0,0,-.1)),.3,4,.03)
p.page('paper',.6,.85,at(1.6,-.9,.02,30),.05,3);p.done()
def glassmess(name,m,n,r):
    p=Prop(name)
    for i in range(n):a=U(0,6.28);d=r*U(0,1)**.8;p.prism(m,shardpoly(U(.05,.24)*(1.3-d/r)),.025,at(d*math.cos(a),d*math.sin(a),.005,U(0,360),U(-5,5)))
    p.done()
glassmess('GlassShards','glass',34,1.5);glassmess('MirrorShards','mirror',26,1.3)
p=Prop('BottleBroken');p.lathe('bottle',[(0,0),(0,.16),(.03,.18),(.4,.18),(.3,.165),(.05,.15),(.05,0)],at(0,0,.18,20,90),14);p.lathe('bottle',[(.0,.075),(.05,.075),(.3,.06),(.45,.14),(.4,.12),(.1,.04)],at(.8,.3,.12,130,88),12);[p.prism('bottle',shardpoly(U(.05,.13)),.03,at(U(-.6,.9),U(-.6,.7),.005,U(0,360))) for _ in range(12)];p.done()
p=Prop('BottlesEmpty');[p.lathe('bottle',[(0,0),(0,.16),(.03,.18),(.55,.18),(.7,.08),(.95,.06),(.97,.075),(1.02,.075),(1.02,0)],M,14) for M in(at(0,0,.18,40,90),at(.7,.5,0),at(-.5,.6,.18,170,90))];p.done()
def rubble(name,n,r,big):
    p=Prop(name)
    for i in range(n):a=U(0,6.28);d=r*U(0,1)**.7;s=U(.05,big)*(1.25-d/r);p.chunk('plaster' if i%4 else 'brick',s,T((d*math.cos(a),d*math.sin(a),s*.35)),1,.65)
    for i in range(n//4):a=U(0,6.28);d=r*U(0,1);p.prism('plaster',shardpoly(U(.15,.4)),.07,at(d*math.cos(a),d*math.sin(a),.01,U(0,360),U(-8,8)))
    p.done()
rubble('RubbleA',46,1.8,.34);rubble('RubbleB',26,1.1,.2)
p=Prop('PlanksBroken')
for i in range(6):
    L=U(1.2,3.2);M=at(U(-.7,.7),U(-.7,.7),.07+.05*i,U(0,180),0,U(-3,3));p.box('plank',(L,.42,.1),M,.015)
    for s in(-1,1):[p.prism('plank',[(0,-.05),(s*U(.15,.5),0),(0,.05)],.08,M@T((s*L/2,-.16+.1*k,-.04))) for k in range(4)]
[p.prism('plank',[(0,-.03),(U(.2,.5),0),(0,.03)],.03,at(U(-1.6,1.6),U(-1.4,1.4),.01,U(0,360))) for _ in range(16)];p.done()
p=Prop('Bucket');p.lathe('steel',[(0,0),(0,.42),(1.0,.58),(1.03,.61),(1.03,.55),(.04,.38),(.04,0)],n=22);p.tube('iron',[(.58*math.cos(a),.35*math.sin(a)-.2*math.sin(a),1.0+.45*math.sin(a)) for a in[math.pi*i/10 for i in range(11)]],.02,5);p.done()
p=Prop('Toolbox');p.box('redmetal',(1.8,.8,.7),T((0,0,.36)),.04);p.box('dark',(1.66,.66,.02),T((0,0,.72)),0);p.box('redmetal',(1.8,.8,.06),T((0,.62,1.02))@RX(-65),.02);p.rod('steel',(-.4,0,.76),(.6,.1,.8),.05,6);p.box('steel',(.9,.1,.05),at(-.2,.15,.76,24),.01);p.rod('oak',(-.7,-.1,.77),(-.1,-.2,.77),.06,6);p.done()
p=Prop('CardBox')
p.box('card',(1.7,1.4,.04),T((0,0,.02)),0);[p.box('card',(1.7,.04,1.2),T((0,s*.7,.6)),0) for s in(-1,1)];[p.box('card',(.04,1.4,1.2),T((s*.85,0,.6)),0) for s in(-1,1)];p.box('card',(1.7,.7,.03),T((0,-1.0,1.05))@RX(28),0);p.box('card',(1.7,.7,.03),T((0,1.02,1.4))@RX(38),0);p.box('card',(.8,1.4,.03),T((1.18,0,1.0))@RY(32),0);p.box('card',(.8,1.4,.03),T((-1.15,0,1.42))@RY(35),0);[p.page('paper',.75,1.0,at(U(-.35,.35),U(-.1,.1),.75+.05*i,U(-30,30),U(20,70)),.1,3) for i in range(6)];p.done()
p=Prop('Rope');[p.torus('rope',.62-.05*(i%3),.06,at(U(-.04,.04),U(-.04,.04),.06+.085*i,0,U(-3,3)),28,6) for i in range(6)];p.tube('rope',[(.6,0,.1),(1.0,-.25,.06),(1.3,.1,.06),(1.7,.35,.06),(2.2,.1,.06)],.06,6);p.done()
p=Prop('Cables')
for c in range(3):
    q=[];x,y=-2.6,U(-.5,.5);a=U(-.4,.4)
    for i in range(13):q.append((x,y,.05+(.08 if i%4==2 else 0)));a+=U(-.6,.6);a*=.8;x+=.42*math.cos(a);y+=.42*math.sin(a)
    p.tube('rubber',q,.045,5)
p.done()
p=Prop('Boots')
for x,y,r,t in((-.25,0,8,0),(.35,.15,-35,88)):
    M=at(x,y,.18 if t else 0,r,0,t);p.box('leather',(.32,.85,.26),M@T((0,-.15,.19)),.09);p.box('rubber',(.36,.92,.07),M@T((0,-.15,.04)),.02);p.lathe('leather',[(0,.17),(.7,.19),(.72,.15),(.2,.13)],M@T((0,.14,.25)),12)
p.done()
p=Prop('Suitcase');p.box('leather',(2.0,1.4,.45),T((0,0,.23)),.07);p.box('linen',(1.86,1.26,.02),T((0,0,.46)),0);p.box('leather',(2.0,1.4,.2),T((0,.82,1.02))@RX(-72),.06);[p.box('brass',(.14,.06,.12),T((s*.7,-.72,.3)),.01) for s in(-1,1)];p.torus('leather',.22,.04,T((0,-.72,.25)),16,5);[p.page(m,U(.8,1.2),U(.7,1.0),at(U(-.4,.5),U(-.3,.2)-d,.5-d*.42,U(0,360)),.12,5,.05) for m,d in(('linen',0),('cloth',.1),('coat',1.0),('linen',1.1))];p.done()
p=Prop('Rag');p.page('linen',1.6,1.2,T((0,0,.06)),.16,7,.03);p.page('linen',1.0,.9,at(.3,.2,.14,40),.2,6,.03);p.done()
p=Prop('BlanketFloor');p.page('cloth',3.0,2.2,T((0,0,.08)),.22,9,.05);p.page('cloth',1.8,1.6,at(-.5,.3,.2,30),.24,8,.05);p.done()
p=Prop('LampBroken');p.lathe('brass',[(0,0),(0,.42),(.08,.4),(.12,.07),(2.2,.05)],at(0,0,.42,0,90),16);p.lathe('linen',[(0,.7),(.75,.42),(.75,.4),(0,.68)],at(.1,-2.7,.45,12,96),20);p.done()
p=Prop('Cans');[p.lathe(m,[(0,0),(0,.17),(.03,.18),(.42,.18),(.42,.15),(.05,.15),(.05,0)],M,14) for m,M in(('steel',at(0,0,.18,30,90)),('redmetal',at(.6,.2,0)),('steel',at(.3,-.5,.18,110,90)),('rust',at(-.6,.4,0)))];p.done()
p=Prop('Newspaper');p.page('news',1.5,1.1,at(0,0,.02,12),.06,5,.02);p.page('news',.75,1.1,at(1.0,-.5,.03,-30),.1,4,.02);text(p,at(-.35,.05,.035,12),.55,.8,14);text(p,at(.35,.1,.035,12),.55,.5,8);p.box('ink',(1.3,.09,.006),at(-.03,.45,.05,12),0);p.done()
p=Prop('Gears');p.gear('brass',.6,.1,18,T((0,0,.06)),5);p.gear('rust',.38,.1,12,at(.75,.4,.1,0,12),4);p.gear('brass',.22,.08,10,at(-.6,.5,.05),0);p.tube('steel',[(.3+.18*math.cos(t),-.8+.18*math.sin(t),.08+.05*t) for t in[.5*i for i in range(26)]],.02,4);p.done()
p=Prop('Tripod') # small brass telescope, meant to be laid over
for a in(0,2.1,4.2):p.rod('oak',(1.0*math.cos(a),1.0*math.sin(a),0),(.1*math.cos(a),.1*math.sin(a),2.9),.055,7)
p.lathe('brass',[(0,.12),(.25,.15),(.3,.1)],T((0,0,2.8)),12);p.lathe('brass',[(-1.3,0),(-1.3,.1),(-.8,.12),(-.75,.17),(.6,.18),(.65,.23),(1.6,.24),(1.65,.28),(1.8,.28),(1.8,.2)],T((0,0,3.2))@RX(66),16);p.done()
# ================================================================ walls (origin on the wall, front -Y)
def frame(name,w,h,m,broken):
    p=Prop(name)
    for s in(-1,1):p.box('gilt',(.16,.12,h),T((s*(w/2-.08),-.06,0)),.04);p.box('gilt',(w,.12,.16),T((0,-.06,s*(h/2-.08))),.04)
    p.box(m,(w-.3,.03,h-.3),T((0,-.03,0)),0);p.done()
frame('FrameBlank',2.2,2.8,'chart',0)
p=Prop('FuseBox');p.box('greenmetal',(1.3,.4,1.8),T((0,-.2,0)),.04);M=T((-.62,-.42,0))@RZ(-70)@T((.62,0,0));p.box('greenmetal',(1.24,.05,1.7),M,.02);p.box('dark',(1.1,.02,1.55),T((0,-.405,0)),0);[p.box('ceramic' if k%3 else 'redmetal',(.2,.1,.3),T((-.36+.24*(k%4),-.44,.45-.45*(k//4))),.03) for k in range(12)];[p.tube('rubber',[(x,-.15,.9),(x+U(-.1,.1),-.1,1.8),(x+U(-.1,.1),-.08,4.0)],.045,5) for x in(-.3,0,.3)];p.done()
p=Prop('WallShelf');p.box('oak',(3.2,.8,.12),T((0,-.4,0)),.02);[p.tube('iron',[(x,-.03,-.55),(x,-.7,-.08)],.035,5) or p.rod('iron',(x,-.03,-.6),(x,-.03,0),.035,5) for x in(-1.2,1.2)];[p.lathe(('ceramic','bottle','rust','steel')[k%4],[(0,0),(0,.15),(.4,.16),(.5,.1),(.55,.1),(.55,0)],T((-1.2+.42*k,-.4+U(-.1,.1),.06)),12) for k in range(5)];book(p,at(1.1,-.4,.06,75),.6,.85,.2);p.done()
# ================================================================ lights and soft furniture for the clean rooms
def shade(p,z,h,r0,r1,M=Matrix(),n=28):
    """a lit linen shade with a thin brass hoop at each end"""
    p.lathe('shade',[(z,r0),(z+h,r1),(z+h,r1-.03),(z,r0-.03),(z,r0)],M,n);p.torus('brass',r0,.018,M@T((0,0,z)),n,5);p.torus('brass',r1,.018,M@T((0,0,z+h)),n,5);p.ball('bulb',.12,M@T((0,0,z+h*.45)),2)
p=Prop('Sconce') # origin on the wall at the height of the arm
p.box('brass',(.34,.08,1.15),T((0,-.04,0)),.03);p.box('brass',(.22,.06,.95),T((0,-.09,0)),.02);p.tube('brass',[(0,-.1,-.25),(0,-.35,-.32),(0,-.52,-.22),(0,-.55,.05)],.035,8);p.lathe('brass',[(0,.0),(0,.1),(.04,.12),(.08,.05),(.16,.05),(.16,0)],T((0,-.55,.02)),16);shade(p,.12,.62,.36,.26,T((0,-.55,0)));p.done()
p=Prop('TableLamp');p.lathe('brass',[(0,0),(0,.3),(.05,.31),(.08,.12)],n=22);p.lathe('ceramicgreen',[(.08,.1),(.16,.2),(.38,.29),(.6,.24),(.78,.1),(.84,.07)],n=26);p.rod('brass',(0,0,.8),(0,0,1.15),.03,8);shade(p,1.02,.72,.56,.4);p.done()
p=Prop('FloorLamp');p.lathe('iron',[(0,0),(0,.62),(.06,.62),(.1,.1),(.14,.05)],n=26);p.rod('brass',(0,0,.1),(0,0,4.9),.045,10);p.lathe('brass',[(0,.045),(.05,.09),(.1,.045)],T((0,0,2.4)),14);shade(p,4.65,1.0,.82,.6);p.done()
p=Prop('Bulkhead') # oval wall light behind a guard; origin on the wall
p.lathe('iron',[(0,.0),(0,.52),(.12,.52),(.18,.46),(.18,0)],RX(90)@Matrix.Diagonal((1,.62,1,1)),28);p.lathe('shade',[(.17,.43),(.3,.36),(.38,.2),(.4,0)],RX(90)@Matrix.Diagonal((1,.62,1,1)),28);p.torus('iron',.42,.025,RX(90)@Matrix.Diagonal((1,.62,1,1))@T((0,0,.26)),28,5);p.tube('iron',[(-.46,-.14,0),(-.36,-.36,0),(0,-.45,0),(.36,-.36,0),(.46,-.14,0)],.025,6);p.tube('iron',[(0,-.14,-.3),(0,-.36,-.22),(0,-.45,0),(0,-.36,.22),(0,-.14,.3)],.025,6);p.done()
p=Prop('FlushPanel') # sits flat in the ceiling; origin on the ceiling, hanging .09
for s in(-1,1):p.box('ceramic',(4.1,.1,.09),T((0,s*.98,-.045)),.01);p.box('ceramic',(.1,1.9,.09),T((s*2.0,0,-.045)),.01)
p.box('diffuser',(3.9,1.88,.04),T((0,0,-.04)),0);p.done()
p=Prop('Sofa');L,D=6.4,2.7
p.box('sofa',(L-.2,D-.3,.75),T((0,.05,.78)),.1);p.box('sofa',(L-.3,.62,1.9),T((0,D/2-.42,1.95))@RX(-7),.18);[p.box('sofa',(.62,D-.15,1.55),T((s*(L/2-.34),0,1.25)),.18) for s in(-1,1)]
for i in range(3):x=-1.72+1.72*i;p.box('sofa',(1.68,1.75,.46),T((x,-.24,1.36)),.14);p.box('sofa',(1.66,.42,1.15),T((x,.5,2.05))@RX(-12),.16)
for s in(-1,1):p.box('cloth',(1.0,.32,.95),T((s*2.05,.02,1.98))@RZ(s*-8)@RX(-20),.14)
[p.lathe('walnut',[(0,.07),(.42,.12)],T((x,y,0)),10) for x in(-2.8,2.8) for y in(-1.05,1.0)];p.done()
p=Prop('Plant') # tall rubber plant in a round pot
p.lathe('ceramic',[(0,0),(0,.55),(1.15,.72),(1.2,.76),(1.25,.72),(1.12,.66),(1.1,0)],n=30);p.lathe('soil',[(1.1,0),(1.13,.67)],n=24)
random.seed(8)
for k in range(5):
    a=k*1.26;top=U(3.3,4.5);q=[(.12*math.cos(a),.12*math.sin(a),1.1),(.2*math.cos(a),.2*math.sin(a),2.2),(U(.25,.5)*math.cos(a),U(.25,.5)*math.sin(a),top)];p.tube('walnut',q,.035,6)
    for i in range(9):
        f=i/8;z=1.9+(top-1.9)*f;b=a+2.4*i;M=T((.3*math.cos(a)*f+.08*math.cos(a),.3*math.sin(a)*f+.08*math.sin(a),z))@RZ(math.degrees(b))@RY(-U(8,38));g=bmesh.new();n=6;w=.2;l=U(.62,.85);rows=[]
        for j in range(n+1):
            t=j/n;h=w*math.sin(math.pi*min(1,t*.93+.05))**.8;rows.append([g.verts.new((l*t,e*h,.05*abs(e)-.16*t*t)) for e in(-1,0,1)])
        for r0,r1 in zip(rows,rows[1:]):
            for e in(0,1):g.faces.new((r0[e],r1[e],r1[e+1],r0[e+1]))
        gg=bmesh.ops.solidify(g,geom=g.faces[:],thickness=.012);p.put('leaf',g,M)
p.done()
p=Prop('SideTable');p.lathe('walnut',[(1.9,0),(1.9,.85),(1.95,.9),(2.02,.9),(2.05,.86),(2.05,0)],n=32);p.lathe('walnut',[(0,.55),(.06,.56),(.14,.16),(.5,.1),(1.5,.09),(1.9,.2)],n=20);p.done()
json.dump(OUT,open(sys.argv[1],'w'));print(len(OUT),'props',sum(len(d['f']) for o in OUT.values() for d in o.values()),'tris',sum(len(d['v']) for o in OUT.values() for d in o.values()),'verts');bpy.ops.wm.save_as_mainfile(filepath=sys.argv[1].replace('.json','.blend'))
