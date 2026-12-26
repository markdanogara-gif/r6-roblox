"""Models Umbra's hero props in Blender (run with a Python that has bpy). Writes props.json: per prop, per finish,
vertices and triangles in Roblox axes (Y up), in studs, plus props.blend for editing by hand."""
import sys,os;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bpy;bpy.ops.wm.read_factory_settings(use_empty=True)
from kit import *
# ---------------------------------------------------------------- telescope. Origin = pivot, tube along +Z, fork arms down -Y side handled below
p=Prop('Telescope')
p.lathe('brass',[(-9.6,0),(-9.6,1.5),(-9.2,1.75),(-8.6,1.75),(-8.4,2.5),(-7.9,3.0),(-7.4,3.15),(-7,3.0),(-3.2,3.05),(-3,3.3),(-2.2,3.3),(-2,3.1),(2,3.1),(2.2,3.3),(3,3.3),(3.2,3.12),(9.6,3.25),(9.8,3.5),(10.4,3.5),(10.6,3.3),(16.2,3.45),(16.6,3.8),(17.2,4.0),(21.2,4.25),(21.5,4.4),(21.7,4.3),(21.7,3.95),(19.6,3.75),(19.4,3.6)],n=48)
for z in(-7.4,-2.6,2.6,10.1,16.9):
    r=3.42 if z<16 else 4.02;p.torus('iron',r,.16,T((0,0,z)),48,8)
    for i in range(16):t=2*math.pi*i/16;p.ball('iron',.13,T(((r+.12)*math.cos(t),(r+.12)*math.sin(t),z+.45)))
p.lathe('iron',[(-13.6,0),(-13.6,.75),(-13.4,.95),(-12.9,.95),(-12.7,.7),(-11.4,.7),(-11.2,1.1),(-10.6,1.1),(-10.4,.9),(-9.5,.9)],n=28)
p.lathe('lens',[(19.5,3.62),(20.1,2.9),(20.45,1.9),(20.65,.9),(20.7,0)],n=40)
for sx in(-1,1): # finder scopes
    M=T((sx*2.7,2.9,-1.5));p.lathe('brass',[(-6,0),(-6,.3),(-5.6,.42),(-5,.42),(-4.8,.55),(4.6,.6),(4.8,.8),(6.6,.85),(6.7,.7),(6.2,.6),(6.2,0)],M,20)
    for z in(-4,3):p.box('iron',(.35,1.5,.5),T((sx*2.35,2.4,z-1.5))@RZ(sx*-42),.05);p.torus('iron',.66,.12,M@T((0,0,z)),20,6)
for i in range(3): # focus rods
    t=math.radians(90+120*i+60);p.rod('brass',(3.75*math.cos(t),3.75*math.sin(t),-7.4),(3.95*math.cos(t),3.95*math.sin(t),16.9),.11)
for sy in(-1,1): # handwheels at the tail
    M=T((0,sy*3.6,-8.2))@RX(90);p.torus('iron',1.15,.11,M,28,8);p.ball('brass',.28,M,2)
    for i in range(5):t=2*math.pi*i/5;p.rod('iron',(0,sy*3.6,-8.2),(1.15*math.cos(t),sy*3.6,-8.2+1.15*math.sin(t)),.07,6)
    p.rod('iron',(0,sy*2.6,-8.2),(0,sy*3.7,-8.2),.16)
p.done()
# fork mount in upright axes: origin = pivot, arms along Y after conversion (Blender Z)
p=Prop('Mount')
for sx in(-1,1):
    x=sx*4.75;p.lathe('iron',[(-.75,0),(-.75,1.9),(-.55,2.1),(.55,2.1),(.75,1.9),(.75,0)],T((x,0,0))@RY(90),36);p.torus('brass',1.75,.14,T((x+sx*.75,0,0))@RY(90),32,8)
    b=bmesh.new();prof=[(-2.6,-10.6),(2.6,-10.6),(2.3,-9.6),(1.35,-7.5),(1.5,-1),(-1.5,-1),(-1.35,-7.5),(-2.3,-9.6)]
    A=[[b.verts.new((x+dx,y,z)) for y,z in prof] for dx in(-.5,.5)];b.faces.new(A[0]);b.faces.new(A[1][::-1])
    for i in range(8):j=(i+1)%8;b.faces.new((A[0][i],A[0][j],A[1][j],A[1][i]))
    p.put('iron',b)
    for y in(-1,1):p.rod('brass',(x+sx*.55,y*1.15,-1.6),(x+sx*.55,y*1.05,-7.5),.12,8)
    for z in(-3,-5,-7):p.rod('brass',(x+sx*.55,-1.1,z),(x+sx*.55,1.1,z),.1,8)
    p.gear('brass',3.3,.42,36,T((x+sx*1.25,0,0))@RY(90));p.gear('brass',1.0,.42,12,T((x+sx*1.25,0,-4.22))@RY(90),0);p.lathe('iron',[(-1,0),(-1,.3),(1,.3),(1,0)],T((x+sx*.8,0,-4.22))@RY(90),14)
    p.box('iron',(1.9,6,.7),T((x,0,-10.35)),.12)
    for y in(-2.5,-1.5,1.5,2.5):p.ball('brass',.2,T((x+sx*.7,y,-9.95)))
p.done()
# ---------------------------------------------------------------- boiler: length 8 along X, radius 1.54, floor at 0, back towards +Y (wall)
p=Prop('Boiler');L=8;r=1.5;c=T((0,0,2.1))@RY(90)
p.lathe('rust',[(-L/2,0),(-L/2-.0,.7),(-L/2+.12,1.2),(-L/2+.45,r),(L/2-.45,r),(L/2-.12,1.2),(L/2,.7),(L/2,0)],c,36)
for x in(-3.3,-1.1,1.1,3.3):
    p.torus('brass',r+.02,.09,T((x,0,2.1))@RY(90),36,6)
    for i in range(14):t=2*math.pi*i/14;p.ball('iron',.075,T((x+.28,(r+.03)*math.cos(t),2.1+(r+.03)*math.sin(t))))
for x in(-2.7,2.7):p.box('iron',(.7,2.8,1.1),T((x,0,.55)),.08)
p.lathe('iron',[(0,0),(0,.95),(.18,.95),(.25,.8),(.25,0)],T((-.2,-r-.0,2.0))@RX(90),28);p.lathe('fire',[(.2,0),(.28,.0),(.28,.55),(.2,.6)],T((-.2,-r,2.0))@RX(90),24)
for i in range(4):p.box('iron',(1.2,.07,.09),T((-.2,-r-.31,1.68+.21*i)),.02)
p.rod('brass',(.75,-r-.3,2.35),(.75,-r-.3,1.65),.06)
for x in(1.6,2.5):p.lathe('brass',[(0,.3),(.12,.33),(.16,.27),(.1,.0)],T((x,-r*.87,3.0))@RX(62),20);p.rod('iron',(x,-r*.6,2.9),(x,-r*.95,3.05),.08)
p.lathe('iron',[(0,.42),(.3,.42),(.35,.32),(3.6,.32),(3.6,.5),(3.8,.5),(3.8,.32),(5.6,.32)],T((2,.35,3.4)),20);p.lathe('brass',[(0,.28),(.7,.28),(.75,.4),(.95,.4),(1.15,.2),(1.3,0)],T((-2,0,3.55)),18)
p.torus('fire',.45,.06,T((-2,0,4.95)),20,6);p.rod('iron',(-2,0,4.7),(-2,0,5),.05)
p.done()
# ---------------------------------------------------------------- armillary sphere, stands on a surface at 0, about 3.4 tall
p=Prop('Armillary');z=2.05
p.lathe('brass',[(0,0),(0,.75),(.12,.8),(.22,.55),(.3,.2),(.55,.13),(.7,.24),(.82,.12),(z-1.35,.1),(z-1.3,0)],n=28)
p.torus('brass',1.3,.055,T((0,0,z))@RX(90),48,8);p.torus('brass',1.3,.05,T((0,0,z))@RY(90),48,8);p.torus('iron',1.36,.09,T((0,0,z)),48,8);p.torus('brass',1.14,.05,T((0,0,z))@RX(23),44,6);p.torus('brass',.95,.04,T((0,0,z))@RX(62)@RY(20),40,6)
p.rod('iron',(-.52,0,z-1.24),(.52,0,z+1.24),.04,8);p.ball('fire',.34,T((0,0,z)),3)
for a,R,q in((20,.62,.09),(150,.8,.12),(265,1.0,.1)):t=math.radians(a);p.ball('iron',q,T((R*math.cos(t),R*math.sin(t),z+.1*math.sin(a))),2)
p.done()
# ---------------------------------------------------------------- lighthouse style lens, stands on the plinth at 0, 1.5 deep, faces -Y
p=Prop('Fresnel');z=2.1
p.box('iron',(3.4,1.2,.25),T((0,0,.12)),.05);p.torus('brass',1.85,.13,T((0,0,z))@RX(90),48,8)
for i,(a,b_) in enumerate(((0,.55),(.62,.92),(.99,1.24),(1.31,1.51),(1.58,1.74))):
    d=.5-.05*i;p.lathe('glass',([(0,0)] if a==0 else [(0,a)])+[(d*.75,a+.01),(d,(a+b_)/2),(d*.6,b_),(0,b_)] if a else [(-.1,0),(-.1,b_),(d*.55,b_),(d*.9,b_*.6),(d,0)],T((0,.1,z))@RX(90),44)
for a in(45,135,225,315):t=math.radians(a);p.rod('brass',(.55*math.cos(t),.12,z+.55*math.sin(t)),(1.8*math.cos(t),.12,z+1.8*math.sin(t)),.045,8)
for sx in(-1,1):p.box('iron',(.3,.7,2.2),T((sx*1.98,0,1.1)),.05);p.lathe('brass',[(0,0),(0,.3),(.35,.3),(.45,.15),(.45,0)],T((sx*1.95,0,z))@RY(sx*90),16)
p.done()
# ================================================================ bomb site centrepieces: length along X, front -Y, back at +Y, floor at 0
def disc(p,m,x,z,y0,r,th,n=36,edge=.06):edge=min(edge,th*.4);p.lathe(m,[(0,0),(0,r-edge),(edge,r),(th-edge,r),(th,r-edge),(th,0)],T((x,y0,z))@RX(90),n)  # face at y0-th
def ringf(p,m,x,z,y,R,r,n=36):p.torus(m,R,r,T((x,y,z))@RX(90),n,8)
# ---- Director's Office: eclipse clock. 5 x 1.4, 8.3 tall
p=Prop('Clock')
p.box('wood',(4.6,1.3,.7),T((0,0,.35)),.1);p.box('wood',(3.2,1.0,4.2),T((0,.1,2.6)),.08);p.box('wood',(4.0,1.2,.35),T((0,.05,4.75)),.08)
for sx in(-1,1):
    p.lathe('wood',[(0,.3),(.25,.3),(.35,.2),(3.5,.17),(3.6,.28),(3.85,.28)],T((sx*1.75,-.3,.7)),16);p.ball('brass',.24,T((sx*1.75,-.25,5.15)),3);p.lathe('brass',[(0,.12),(.3,.05),(.75,0)],T((sx*1.75,-.25,5.35)),10)
p.lathe('wood',[(-.45,0),(-.45,1.75),(-.3,1.9),(.35,1.9),(.45,1.8),(.45,0)],T((0,.05,6.3))@RX(90),44)
disc(p,'face',0,6.3,-.38,1.62,.06,44);ringf(p,'brass',0,6.3,-.45,1.72,.12,44);ringf(p,'brass',0,6.3,-.45,1.12,.04,40)
for i in range(12):t=math.radians(30*i);p.box('iron',(.09 if i%3 else .16,.05,.32),T((1.37*math.sin(t),-.46,6.3+1.37*math.cos(t)))@RY(30*i),0)
disc(p,'fire',0,6.3,-.44,.82,.03,36,.01);disc(p,'iron',.16,6.42,-.46,.76,.05,36,.02)
for a,l,w in((-52,1.0,.12),(18,1.45,.08)):t=math.radians(a);p.box('brass',(w,.05,l),T((l/2*math.sin(t),-.55,6.3+l/2*math.cos(t)))@RY(a),.01)
p.ball('brass',.12,T((0,-.55,6.3)),2)
for sx in(-1,1):p.box('brass',(.08,.08,3.2),T((sx*1.05,-.42,2.65)),.02)
for z in(1.05,4.25):p.box('brass',(2.18,.08,.08),T((0,-.42,z)),.02)
p.box('iron',(2.0,.04,3.1),T((0,-.4,2.65)),0);p.rod('brass',(0,-.55,4.2),(.35,-.55,2.0),.05,8);disc(p,'brass',.37,1.85,-.48,.48,.14,30);disc(p,'fire',.37,1.85,-.61,.2,.03,20,.01)
for x in(-.65,-.35):p.lathe('brass',[(0,.12),(.9,.12)],T((x,-.55,2.4 if x<-.5 else 2.9)),12);p.rod('iron',(x,-.55,3.3),(x,-.55,4.2),.02,6)
p.torus('brass',.75,.09,T((0,.05,8.0))@RX(90),30,8);p.ball('iron',.42,T((0,.05,8.0)),3)
p.done()
# ---- Control Room: dome drive. 7 x 2.4, 6.6 tall
p=Prop('DomeDrive')
b=bmesh.new();pr=[(1.1,0),(1.1,6.2),(.35,6.2),(.2,3.6),(-1.1,2.9),(-1.15,2.55),(-.8,2.4),(-.8,0)]
A=[[b.verts.new((x,y,z)) for y,z in pr] for x in(-3.3,3.3)];b.faces.new(A[0]);b.faces.new(A[1][::-1])
for i in range(8):j=(i+1)%8;b.faces.new((A[0][i],A[0][j],A[1][j],A[1][i]))
p.put('iron',b);p.box('wood',(6.9,2.3,.3),T((0,.05,.15)),.05);p.box('brass',(6.9,.95,.2),T((0,.72,6.25)),.05)
for x in(-3.3,3.3):p.box('brass',(.16,.16,2.7),T((x,.18,4.9))@RX(-3),.03);p.box('brass',(.16,.14,2.3),T((x,-.82,1.35)),.03)
disc(p,'face',0,5.0,.3,1.02,.12,40);ringf(p,'brass',0,5.0,.18,1.1,.12,40)
for i in range(9):t=math.radians(-120+30*i);p.box('iron',(.07,.05,.22),T((.8*math.sin(t),.17,5.0+.8*math.cos(t)))@RY(-120+30*i),0)
p.box('fire',(.09,.05,.85),T((.24,.14,5.3))@RY(38),.01);p.ball('brass',.12,T((0,.12,5.0)),2)
for x in(-2.3,2.3):
    disc(p,'face',x,5.25,.32,.52,.12,28);ringf(p,'brass',x,5.25,.2,.57,.08,28);p.box('fire',(.05,.04,.4),T((x-.08,.17,5.38))@RY(-25 if x<0 else 50),.01)
    for k in(-.45,0,.45):p.lathe('amber' if k else 'fire',[(0,.13),(.1,.12),(.17,0)],T((x+k,.27,4.2))@RX(90),12);p.torus('brass',.15,.04,T((x+k,.24,4.2))@RX(90),14,6)
for i in range(6): # lever bank
    x=-2.75+.62*i;an=(-28,18,-10,30,-22,8)[i];M=T((x,-.4,3.22))@RX(an);p.box('brass',(.14,1.0,.1),T((x,-.42,3.27))@RX(28),.02);p.rod('iron',M@Vector((0,0,0)),M@Vector((0,0,1.0)),.05,8);p.ball('fire' if i==3 else 'brass',.13,M@T((0,0,1.05)),2)
M=T((2.05,-.62,3.3))@RX(28);p.torus('iron',.78,.09,M@T((0,0,.35)),32,8);p.lathe('brass',[(0,.2),(.35,.14),(.45,.2),(.5,0)],M,14)
for i in range(6):t=math.radians(60*i);p.rod('iron',M@Vector((0,0,.35)),M@Vector((.78*math.cos(t),.78*math.sin(t),.35)),.05,6);p.lathe('wood',[(0,.05),(.3,.07),(.33,0)],M@T((.78*math.cos(t),.78*math.sin(t),.38)),8)
p.gear('brass',1.0,.18,20,T((-1.6,-.92,1.35))@RX(90));p.gear('brass',.62,.18,12,T((-.05,-.92,1.55))@RX(90),4);p.gear('iron',.8,.18,16,T((1.35,-.92,1.3))@RX(90),5)
p.done()
# ---- Signal Room: spark coil and horn. 5 x 2.8, 7.8 tall
p=Prop('SignalCoil')
p.box('wood',(4.8,2.7,.5),T((0,0,.25)),.1);p.box('iron',(4.2,2.2,.9),T((0,0,.9)),.12)
p.lathe('iron',[(0,.95),(.25,.95),(.35,.7),(.5,.62)],T((-.6,0,1.35)),30)
for i in range(16):p.torus('copper',.66-.012*i,.1,T((-.6,0,1.95+.2*i)),30,6)
p.lathe('iron',[(1.8,.52),(5.1,.4),(5.2,.6),(5.35,.6),(5.45,.2),(6.0,.16)],T((-.6,0,0)),24)
p.torus('brass',.95,.3,T((-.6,0,6.25)),36,12);p.lathe('brass',[(-.12,0),(-.12,.8),(.12,.8),(.12,0)],T((-.6,0,6.25)),28);p.ball('cyan',.36,T((-.6,0,6.95)),3);p.rod('brass',(-.6,0,6.3),(-.6,0,6.8),.09)
for i in range(3):p.torus('cyan',.98,.045,T((-.6,0,2.5+.9*i)),34,6)
for a in(45,135,225,315):t=math.radians(a);q=(-.6+1.05*math.cos(t),1.05*math.sin(t));p.rod('wood',(*q,1.3),(*q,5.2),.08,8);p.ball('brass',.13,T((*q,5.25)),2)
p.torus('iron',1.05,.07,T((-.6,0,5.15)),32,6)
for x,h in((1.05,1.5),(1.75,2.0)): # jars
    p.lathe('glass',[(0,.3),(h,.3),(h+.12,.2)],T((x,.45,1.35)),18);p.lathe('copper',[(0,.31),(h*.55,.31),(h*.55,.0)],T((x,.45,1.36)),18);p.rod('brass',(x,.45,1.4),(x,.45,1.75+h),.045,8);p.ball('brass',.14,T((x,.45,1.8+h)),2)
p.rod('brass',(1.05,.45,3.3),(-.6,0,5.3),.04,6);M=T((1.4,-.55,2.35))@RX(65)@RY(18);p.lathe('brass',[(-1.0,.1),(-.3,.16),(.2,.3),(.6,.55),(.85,.9),(.9,.92),(.84,.84),(.55,.45),(.1,.18)],M,30);p.rod('iron',(1.4,-.3,1.3),(1.4,-.3,2.3),.09)
for x in(-1.6,-.9,.0):disc(p,'face',x,.92,-1.08,.26,.08,20,.02);ringf(p,'brass',x,.92,-1.16,.28,.045,20)
p.done()
# ---- Mirror Workshop: giant telescope mirror on a tilting cradle. 6.4 x 2.6, 7 tall
p=Prop('GreatMirror');z=3.75;M=T((0,.1,z))@RX(78)
p.lathe('iron',[(-.45,0),(-.45,2.5),(-.3,2.75),(.25,2.75),(.35,2.62),(.2,2.6),(0,2.5),(0,0)],M,48);p.torus('brass',2.68,.14,M@T((0,0,.3)),52,8)
p.lathe('mirror',[(.02,0),(.05,.7),(.12,1.3),(.21,1.9),(.33,2.58),(.25,2.59),(.01,.7),(.01,0)],M,52)
for i in range(18):t=2*math.pi*i/18;p.ball('iron',.1,M@T((2.68*math.cos(t),2.68*math.sin(t),.43)))
for i in range(3):t=math.radians(120*i+30);p.box('brass',(.6,.34,.5),M@RZ(120*i+30)@T((2.55,0,.3)),.05)
for sx in(-1,1):
    for y in(-1.05,1.05):p.rod('wood',(sx*3.05,y,.2),(sx*3.05,y*.12+.1,z),.17,10)
    p.box('wood',(.4,2.6,.35),T((sx*3.05,0,.18)),.06);p.box('wood',(.24,1.3,.24),T((sx*3.05,0,1.7)),.04);p.lathe('brass',[(-.35,0),(-.35,.4),(.3,.4),(.4,.28),(.4,0)],T((sx*3.0,.1,z))@RY(90),20)
p.box('wood',(6.1,.3,.3),T((0,.95,.4)),.05);p.box('wood',(6.1,.3,.3),T((0,-.95,.25)),.05)
p.gear('brass',1.0,.2,24,T((3.3,.1,z))@RY(90),5)
p.done()
# ---- Cistern: beam pump engine with a flywheel. 8 x 3.2, 7 tall
p=Prop('PumpEngine')
p.box('iron',(7.8,3.0,.6),T((0,0,.3)),.1);x=-2.1;z=3.1
p.torus('iron',2.3,.2,T((x,-.75,z))@RX(90),52,8);p.torus('brass',2.05,.05,T((x,-.75,z))@RX(90),48,6)
for i in range(6):t=math.radians(60*i+12);p.rod('iron',(x,-.75,z),(x+2.2*math.cos(t),-.75,z+2.2*math.sin(t)),.1,8)
p.lathe('brass',[(-.95,0),(-.95,.3),(-.6,.38),(.35,.38),(.4,.2),(1.5,.2),(1.5,0)],T((x,0,z))@RX(-90),20)
for y in(-.1,1.1):
    for sx in(-1,1):p.rod('iron',(x+sx*1.0,y,.5),(x+sx*.12,y,z),.15,8)
for cx,h in((1.2,3.4),(2.9,2.6)):
    p.lathe('rust',[(0,.9),(.2,.9),(.3,.72),(h-.3,.72),(h-.2,.9),(h,.9),(h+.15,.5),(h+.45,.45),(h+.5,0)],T((cx,.25,.6)),30)
    for zz in(1.3,h*.5+.6,h):p.torus('brass',.75,.07,T((cx,.25,zz)),30,6)
    for i in range(10):t=2*math.pi*i/10;p.ball('iron',.09,T((cx+.8*math.cos(t),.25+.8*math.sin(t),h+.62)))
p.rod('brass',(1.2,.25,3.9),(1.2,.25,5.6),.13,12);p.rod('iron',(-.65,.25,2.2),(-.65,.25,5.2),.18,12)
M=T((-.45,.25,5.6))@RY(6);p.box('iron',(4.6,.35,.55),M,.08);p.box('brass',(4.2,.4,.12),M,.02);p.lathe('brass',[(-.35,0),(-.35,.35),(.35,.35),(.35,0)],M@RX(90),18)
p.box('iron',(.6,1.4,.35),T((-.6,.25,5.15)),.06);p.rod('brass',(-2.55,.25,5.8),(-2.7,-.3,3.7),.1,8);p.ball('brass',.24,T((-2.7,-.3,3.7)),2)
p.rod('iron',(2.9,.25,3.5),(2.9,.25,6.3),.24,14);p.rod('iron',(2.9,.25,6.3),(2.9,1.5,6.3),.24,14);p.ball('iron',.27,T((2.9,.25,6.3)),3)
p.torus('fire',.5,.07,T((2.9,-.75,2.1))@RX(90),24,6);p.rod('brass',(2.9,-.75,2.1),(2.9,-.3,2.1),.08)
for t in(0,60,120):a=math.radians(t);p.rod('fire',(2.9-.5*math.cos(a),-.75,2.1-.5*math.sin(a)),(2.9+.5*math.cos(a),-.75,2.1+.5*math.sin(a)),.04,6)
disc(p,'cyan',1.2,2.4,-.42,.33,.12,24,.02);ringf(p,'brass',1.2,2.4,-.54,.36,.07,24)
p.done()
json.dump(OUT,open(sys.argv[1],'w'));bpy.ops.wm.save_as_mainfile(filepath=sys.argv[1].replace('.json','.blend'))
