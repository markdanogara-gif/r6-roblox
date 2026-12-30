"""Turns layout_v4.py into a Roblox place file (greybox). Usage: build_place.py out.rbxlx
World: X = x-93, Z = 78-y, Y = height. Ground floor surface is Y 0, top floor 10, basement -10."""
import sys,math,json,random,os
os.makedirs('/tmp/u',exist_ok=True)
sys.path.insert(0,__file__.rsplit('/',1)[0])
from layout_v4 import *
CX,CY=C
import art,aura,inside
from types import SimpleNamespace
from shapely.geometry import MultiPolygon,Point,MultiLineString
from shapely.ops import linemerge,unary_union
from shapely import affinity
random.seed(7)
FY={'B1':-10,'1F':0,'2F':10};FS=['B1','1F','2F']
MAT=dict(Plastic=256,Wood=512,Slate=800,Concrete=816,Metal=1088,WoodPlanks=528,Neon=288,Glass=1568,Ground=1360,Basalt=788,Brick=848,Rock=896,SmoothPlastic=272,Marble=784,Granite=832,Cobblestone=880,Fabric=1312,Plaster=2310,Carpet=2305,DiamondPlate=1056,CorrodedMetal=1040,Sand=1296)
parts=[] # dict(name,folder,pos,size,R(rows),color,mat,shape,extra)
def wpos(x,y,h):return(x-CX,h,CY-y)
I=((1,0,0),(0,1,0),(0,0,1))
def add(folder,name,pos,size,color,mat,R=I,shape='Block',**k):
    parts.append(dict(folder=folder,name=name,pos=pos,size=size,R=R,color=color,mat=mat,shape=shape,k=k))
def cols(X,Y,Z):return tuple(tuple(v[i] for v in(X,Y,Z)) for i in range(3))
def bx(folder,name,x0,y0,x1,y1,z0,z1,color,mat,**k):
    add(folder,name,wpos((x0+x1)/2,(y0+y1)/2,(z0+z1)/2),(x1-x0,z1-z0,y1-y0),color,mat,**k)
def strip(folder,name,a,b,th,z0,z1,color,mat,**k):
    dx,dy=b[0]-a[0],b[1]-a[1];L=math.hypot(dx,dy)
    if L<.05:return
    X=(dx/L,0,-dy/L);Z=(-X[2],0,X[0])
    add(folder,name,wpos((a[0]+b[0])/2,(a[1]+b[1])/2,(z0+z1)/2),(L,z1-z0,th),color,mat,R=cols(X,(0,1,0),Z),**k)
def ramp(folder,name,x0,y0,x1,y1,zlo,zhi,d,color,mat,**k):
    # wedge filling the box, uphill towards d in e,w,n,s
    v={'e':(1,0,0),'w':(-1,0,0),'n':(0,0,-1),'s':(0,0,1)}[d];Y=(0,1,0);X=(v[2],0,-v[0])
    run,wid=(x1-x0,y1-y0) if d in'ew' else(y1-y0,x1-x0)
    add(folder,name,wpos((x0+x1)/2,(y0+y1)/2,(zlo+zhi)/2),(wid,zhi-zlo,run),color,mat,R=cols(X,Y,v),shape='Wedge',**k)
def flat(folder,name,g,z0,z1,color,mat,**k):
    """horizontal slab of any polygon: strips of rectangles plus right-triangle wedges"""
    g=g.buffer(0).simplify(.02)
    ps=[p for p in(g.geoms if hasattr(g,'geoms') else[g]) if p.geom_type=='Polygon' and p.area>.02]
    rects=[]
    def tri(R_,A,B_): # right angle at R_, legs to A and B_
        a=(A[0]-R_[0],A[1]-R_[1]);b=(B_[0]-R_[0],B_[1]-R_[1]);la=math.hypot(*a);lb=math.hypot(*b)
        if la<.04 or lb<.04:return
        Y=(a[0]/la,0,-a[1]/la);Z=(-b[0]/lb,0,b[1]/lb)
        X=(Y[1]*Z[2]-Y[2]*Z[1],Y[2]*Z[0]-Y[0]*Z[2],Y[0]*Z[1]-Y[1]*Z[0])
        add(folder,name,wpos((A[0]+B_[0])/2,(A[1]+B_[1])/2,(z0+z1)/2),(z1-z0,la,lb),color,mat,R=cols(X,Y,Z),shape='Wedge',**k)
    def trap(y0,y1,l0,l1,r0,r1,dep=0):
        L,R_=max(l0,l1),min(r0,r1)
        if R_-L<.05 and dep<6 and (r0-l0>.05 or r1-l1>.05) and y1-y0>.1:
            m=(y0+y1)/2;lm=(l0+l1)/2;rm=(r0+r1)/2;trap(y0,m,l0,lm,r0,rm,dep+1);trap(m,y1,lm,l1,rm,r1,dep+1);return
        if R_-L>.01:rects.append([L,R_,y0,y1])
        else:R_=L=(L+R_)/2
        if abs(l0-l1)>.02:
            if l0<l1:tri((l1,y0),(l1,y1),(l0,y0))
            else:tri((l0,y1),(l0,y0),(l1,y1))
        if abs(r0-r1)>.02:
            if r0>r1:tri((r1,y0),(r1,y1),(r0,y0))
            else:tri((r0,y1),(r0,y0),(r1,y1))
    for p in ps:
        ed=[]
        for r in[p.exterior,*p.interiors]:
            c=list(r.coords);ed+=[(a,b) if a[1]<b[1] else(b,a) for a,b in zip(c,c[1:]) if abs(a[1]-b[1])>1e-6]
        ys=sorted({round(q[1],4) for e in ed for q in e});ys=[y for i,y in enumerate(ys) if i==0 or y-ys[i-1]>.005]
        for y0,y1 in zip(ys,ys[1:]):
            m=(y0+y1)/2;at=lambda e,y:e[0][0]+(e[1][0]-e[0][0])*(y-e[0][1])/(e[1][1]-e[0][1])
            es=sorted([e for e in ed if e[0][1]<m<e[1][1]],key=lambda e:at(e,m))
            for a,b in zip(es[::2],es[1::2]):trap(y0,y1,at(a,y0),at(a,y1),at(b,y0),at(b,y1))
    rects.sort();out=[]
    for r in rects:
        for o in out:
            if abs(o[0]-r[0])<.01 and abs(o[1]-r[1])<.01 and abs(o[3]-r[2])<.01:o[3]=r[3];break
        else:out.append(r)
    for a,b,c,d in out:bx(folder,name,a,c,b,d,z0,z1,color,mat,**k)
def fill(g):
    g=unary_union(g);return unary_union([Polygon(p.exterior) for p in(g.geoms if hasattr(g,'geoms') else[g])])
RM={f:rooms(f) for f in FS}
SILL=2.4 # Mark's rule: a crouched player (eye height 2.6) can just see out over it
WALLC={'B1':((96,94,90),'Cobblestone'),'1F':((124,118,108),'Plaster'),'2F':((118,112,104),'Plaster')}
SOFTC=((74,78,62),'WoodPlanks')
# ---------------------------------------------------------------- walls
def walls(f):
    z=FY[f];h=9;col,mat=WALLC[f];done=[];EXT={}
    def lines(rs):
        o=[]
        for n,k,g in rs:
            c=list(g.simplify(.02).exterior.coords)
            if Polygon(c).exterior.is_ccw is False:c=c[::-1]
            q=[p for p,n_ in zip(c,c[1:]) if math.dist(p,n_)>.05];N_=len(q)
            def reach(i): # how far both walls run on past corner i so their faces just meet; more would leave a fin sticking out
                p,m,n_=q[i-1],q[i],q[(i+1)%N_];t=abs((math.atan2(n_[1]-m[1],n_[0]-m[0])-math.atan2(m[1]-p[1],m[0]-p[0])+math.pi)%(2*math.pi)-math.pi)
                return min(.49,.5*math.tan(min(t,1.6)/2)+.005)
            for i in range(N_):l=LineString([q[i],q[(i+1)%N_]]);EXT[l.wkb]=(reach(i),reach((i+1)%N_));o.append(l)
        return o
    order=sorted([r for r in RM[f] if r[1]!='out'],key=lambda r:r[1]!='round')
    todo=[(l,False) for l in lines(order)]+[(LineString([s[:2],s[2:]]),'stub') for s in STUB[f]]+[(l,'rail') for l in lines([r for r in RM[f] if r[1]=='out'])]
    for l,kind in todo:
        (ax,ay),(bx_,by_)=l.coords;L0=l.length;u=((bx_-ax)/L0,(by_-ay)/L0);n=(-u[1],u[0])
        # remove what an earlier parallel wall already covers
        iv=[(0.,L0)]
        def cut(iv,s,e):
            r=[]
            for p,q in iv:
                if e<=p or s>=q:r.append((p,q));continue
                if s>p:r.append((p,s))
                if e<q:r.append((e,q))
            return r
        if kind!='stub':
            for m in done:
                q=[((x-ax)*u[0]+(y-ay)*u[1],(x-ax)*n[0]+(y-ay)*n[1]) for x,y in m.coords]
                if max(abs(q[0][1]),abs(q[1][1]))<.35:iv=cut(iv,min(q[0][0],q[1][0]),max(q[0][0],q[1][0]))
            done.append(l)
        ops=[]
        for typ,lst in(('door',D[f]),('win',W[f]),('soft',SOFT[f])):
            for d in lst:
                if typ=='soft':p,q=d[:2],d[2:]
                else:
                    x,y,a,w=d;p,q=((x,y-w/2),(x,y+w/2)) if a=='v' else((x-w/2,y),(x+w/2,y))
                pp=[((x-ax)*u[0]+(y-ay)*u[1],(x-ax)*n[0]+(y-ay)*n[1]) for x,y in(p,q)]
                if max(abs(pp[0][1]),abs(pp[1][1]))<.4:ops.append((min(pp[0][0],pp[1][0]),max(pp[0][0],pp[1][0]),typ))
        P_=lambda t:(ax+u[0]*t,ay+u[1]*t)
        for p,q in iv:
            if q-p<.12:continue
            E_=EXT.get(l.wkb,(.49,.49));e0=E_[0] if p<.01 else 0;e1=E_[1] if q>L0-.01 else 0
            if kind=='stub':e0=e1=0
            cur=p-e0;end=q+e1
            def solid(s,e,z0,z1,c,m,nm,**k):
                if e-s>.03:strip(f'{f}/Walls',nm,P_(s),P_(e),1,z0,z1,c,m,**k)
            if kind=='rail':
                rl=[(cur,end)]
                for s,e,t in ops:
                    if t=='door':rl=cut(rl,s,e)
                for s,e in rl:solid(s,e,z-1,z+3.2,(58,60,66),'Slate','Parapet')
                continue
            for s,e,t in sorted(ops):
                s,e=max(s,p),min(e,q)
                if e-s<.1:continue
                solid(cur,s,z,z+h,col,mat,'Wall');cur=max(cur,e)
                if t=='door':solid(s,e,z+6.5,z+h,col,mat,'DoorHeader')
                elif t=='soft':solid(s,e,z,z+h,*SOFTC,'SoftWall')
                else:
                    solid(s,e,z,z+SILL,col,mat,'WindowSill');solid(s,e,z+7,z+h,col,mat,'WindowHeader')
                    strip(f'{f}/Glass','Glass',P_(s),P_(e),.2,z+SILL,z+7,(110,112,112),'Glass',Transparency=.62)
            solid(cur,end,z,z+h,col,mat,'StubWall' if kind=='stub' else 'Wall')
for f in FS:walls(f)
# ---------------------------------------------------------------- slabs
foot={f:unary_union([g.buffer(.03) for n,k,g in RM[f]]) for f in FS}
indoor2=fill([g.buffer(.5,join_style=2) for n,k,g in RM['2F'] if k!='out'])
f1=fill([g.buffer(.5,join_style=2) for n,k,g in RM['1F']]);f2=fill([g.buffer(.5,join_style=2) for n,k,g in RM['2F']])
SV={'West Stairs':(57.5,70,81.5,107.5),'East Stairs':(129.5,140.5,87.5,113.5),'Tower':(161,173.5,133,152.5)}
LAND={'West Stairs':6,'East Stairs':6,'Tower':7};MID={'West Stairs':5.5,'East Stairs':5.5,'Tower':4.5}
void=unary_union([box(a-.0,c+LAND[n],b,d) for n,(a,b,c,d) in SV.items()])
hsq={fl:[(x,y) for a,b,x,y in HATCH if a==fl] for fl in FS}
def hatchgeo(f):return unary_union([box(x-2,y-2,x+2,y+2) for x,y in hsq[f]]) if hsq[f] else Polygon()
RAV=box(183.5,80.5,202,93.5);TR=box(-17,57,9,66)
# the Cistern's water: an eight-sided tank and an overflow channel sunk in the floor, under iron gratings you walk across
TANK=Polygon([(80,32),(89,32),(91,34),(91,38),(89,40),(80,40),(78,38),(78,34)]);WATER=TANK.union(box(90.5,34.8,104.5,37.2))
flat('B1/Floor','Floor',fill([g.buffer(.5,join_style=2) for n,k,g in RM['B1']]).difference(WATER),-11,-10,(52,54,58),'Slate')
flat('B1/Floor','Floor',RAV,-11,-10,(52,54,58),'Rock')
def slab(f,g,z,col,mat):
    soft=unary_union([q for n,k,q in RM[f] if n in FLOORSOFT[f]]).intersection(g)
    # themed rooms get their own floor finish on top of the slab, so the ceiling below stays plain
    fin={}
    for n,k,q in RM[f]:
        th=art.FLOORS.get(n) or art.TH[art.THEME.get(n,'stone')][1]
        if th and k!='out':fin.setdefault(th,[]).append(q)
    done=Polygon()
    for th,qs in fin.items():
        q=unary_union(qs).intersection(g).difference(soft).buffer(0);flat(f'{f}/Floor','DeckFloor' if th in art.FLOORS.values() else 'Floor',q,z-.2,z,*th);flat(f'{f}/Floor','FloorBase',q,z-1,z-.2,col,mat);done=done.union(q)
    flat(f'{f}/Floor','Floor',g.difference(soft).difference(done),z-1,z,col,mat)
    flat(f'{f}/Floor','SoftFloor',soft,z-1,z,(92,72,54),'WoodPlanks')
    for x,y in hsq[f]:bx(f'{f}/Floor','Hatch',x-2,y-2,x+2,y+2,z-.7,z+.06,(62,56,48),'Metal')
slab('1F',f1.difference(void).difference(hatchgeo('1F')),0,(52,52,60),'Marble')
u2=unary_union([f1,f2]).difference(void).difference(hatchgeo('2F')).difference(WELL)
slab('2F',u2,10,(50,49,58),'Marble')
deckr=ngon(23.1,12,C)
f1o=f1 # ground floor outline, for the facade
flat('Roof','Roof',indoor2.difference(deckr),19,20,(44,46,52),'Slate')
# ---------------------------------------------------------------- outside ground
GR=box(-105,-140,202,255)
flat('Outside','Ground',GR.difference(f1).difference(TR),-1,0,(78,75,78),'Ground')
flat('Outside','Beach',box(202,-140,338,255),-11,-10,(70,66,60),'Sand')
for y0,y1 in((-140,80.5),(93.5,255)):bx('Outside','Cliff',201,y0,202,y1,-11,-1,(40,42,46),'Rock')
for y in(80,94):bx('Outside','Cliff',183.5,y-.5,202,y+.5,-11,-1,(40,42,46),'Rock')
ramp('Outside','BeachPath',202,18,240,33,-10,0,'w',(60,58,56),'Rock')
ramp('Outside','CoalRamp',-17,57,16.5,66,-10,0,'w',(56,56,60),'Slate')
bx('Outside','CoalFloor',-17,57,17,66,-11,-10,(56,56,60),'Slate')
for y in(56.75,66.25):bx('Outside','CoalWall',-17,y-.25,16.5,y+.25,-10,-1,(50,52,58),'Slate');bx('Outside','CoalKerb',-13,y-.25,8.2,y+.25,-1,2.6,(50,52,58),'Slate')
for n,a in(('N',(-105,255,338,256)),('S',(-105,-141,338,-140)),('W',(-106,-141,-105,256)),('E',(338,-141,339,256))):bx('Outside','Boundary',*a,-12,60,(0,0,0),'SmoothPlastic',Transparency=1)
# ---------------------------------------------------------------- stairs
def dog(n,floors):
    a,b,c,d=SV[n];m=(a+b)/2;s=c+LAND[n];t=d-MID[n];cs=(62,63,72)
    for f in floors:
        z=FY[f]
        ramp('Stairs','StairRamp',a,s,m-.15,t,z,z+5,'n',cs,'Marble')
        bx('Stairs','StairLanding',a,t,b,d,z+4,z+5,cs,'Marble')
        ramp('Stairs','StairRamp',m+.15,s,b,t,z+5,z+10,'s',cs,'Marble')
        # solid base under the upper flight keeps it from being a thin slope
        bx('Stairs','StairBase',m+.15,s+4,b,t,z+4,z+5,cs,'Marble')
        bx('Stairs','StairWall',m-.15,s,m+.15,t,z,z+9 if f!=floors[-1] else z+13.2,(70,72,78),'Slate')
        if f==floors[-1]:bx('Stairs','StairRail',a,s-.2,m-.15,s+.1,z+10,z+13.2,(70,72,78),'Slate')
dog('West Stairs',['B1','1F']);dog('East Stairs',['B1','1F']);dog('Tower',['B1','1F'])
# curved stair round the telescope pier: starts east, climbs over the north side, lands west
N=20;RI,RO=5.4,11.9
for i in range(N):
    t0=math.radians(168)*i/N;t1=math.radians(168)*(i+1.15)/N;tm=(t0+t1)/2;R0,R1=RI,RO
    X=(math.cos(tm),0,-math.sin(tm));Z=(-X[2],0,X[0]);w=2*R1*math.tan((t1-t0)/2);hh=.5*(i+1)
    add('Stairs','CurvedStep',wpos(CX+(R0+R1)/2*math.cos(tm),CY+(R0+R1)/2*math.sin(tm),hh-.4),(R1-R0,.8,w),(58,42,33),'SmoothPlastic',R=cols(X,(0,1,0),Z))
a0,a1=math.radians(166),math.radians(196)
flat('Stairs','CurvedLanding',Polygon([(CX+r*math.cos(t),CY+r*math.sin(t)) for r,t in((5.3,a0),(12.3,a0),(12.4,(a0+a1)/2),(12.3,a1),(5.3,a1))]).buffer(0),9.2,10,(58,42,33),'SmoothPlastic')
def ringrail(r,z,s,e,n,fold='Stairs'):
    pts=[(CX+r*math.cos(math.radians(s+(e-s)*i/n)),CY+r*math.sin(math.radians(s+(e-s)*i/n))) for i in range(n+1)]
    for p,q in zip(pts,pts[1:]):strip(fold,'Rail',p,q,.3,z+2.6,z+3.1,(52,36,29),'SmoothPlastic');strip(fold,'Rail',p,q,.12,z,z+2.6,(30,30,34),'Metal',Transparency=.35)
ringrail(12.4,10,197,525,30)
flat('Telescope','Pier',PIER,-10,11.5,(74,74,80),'Slate')
# ---------------------------------------------------------------- telescope and dome
def cyl(folder,name,c,d,L,r,col,mat,**k):
    m=math.sqrt(sum(v*v for v in d));X=tuple(v/m for v in d);up=(0,1,0) if abs(X[1])<.9 else(0,0,1)
    Z=(X[1]*up[2]-X[2]*up[1],X[2]*up[0]-X[0]*up[2],X[0]*up[1]-X[1]*up[0]);m=math.sqrt(sum(v*v for v in Z));Z=tuple(v/m for v in Z)
    Y=(Z[1]*X[2]-Z[2]*X[1],Z[2]*X[0]-Z[0]*X[2],Z[0]*X[1]-Z[1]*X[0])
    add(folder,name,c,(L,2*r,2*r),col,mat,R=cols(X,Y,Z),shape='Cylinder',**k)
# the eclipse hangs over the dome as you come up Cliff Road; the telescope and the slit in the dome both point at it
_el=math.radians(40);sd=math.radians(74);EDIR=(math.cos(sd)*math.cos(_el),math.sin(_el),-math.sin(sd)*math.cos(_el));td=EDIR;tc=(0,22,0)
at=lambda q:tuple(tc[i]+td[i]*q for i in range(3))
cyl('Hero/Telescope1','Tube',at(4),td,28,3.4,(150,108,56),'Metal');cyl('Hero/Telescope1','TubeEnd',at(19),td,4,4.2,(40,40,46),'Metal');cyl('Hero/Telescope1','Eyepiece',at(-12),td,5,1.6,(40,40,46),'Metal')
# the fork stands square to the tube: ta = axle, tw = level direction across it
_h=math.hypot(td[0],td[2]);ta=(td[2]/_h,0,-td[0]/_h);tw=(-ta[2],0,ta[0])
_x=lambda p,q:(p[1]*q[2]-p[2]*q[1],p[2]*q[0]-p[0]*q[2],p[0]*q[1]-p[1]*q[0])
for s in(-4.75,4.75):add('Hero/Mount1','Mount',(ta[0]*s,17.25,ta[2]*s),(1,11.5,3),(40,40,46),'Metal',R=cols(ta,(0,1,0),_x(ta,(0,1,0))))
LOOK={'Lighting':dict(Ambient=(42,42,46),OutdoorAmbient=(140,148,174),Brightness=2.6,ColorShift_Top=(0,0,0),FogColor=(46,53,72),FogStart=0.,FogEnd=2000.,ExposureCompensation=.1,GlobalShadows=True,EnvironmentDiffuseScale=.1,EnvironmentSpecularScale=1.),
 'Bloom':dict(Intensity=.5,Size=30.,Threshold=1.25),'Grade':dict(Contrast=.14,Saturation=-.1,TintColor=(252,249,250))}
CARDS=[]
HERO=[dict(name='Telescope',id='Telescope1',pos=tc,R=cols(ta,td,_x(ta,td)),scale=(1,1,1)),dict(name='Mount',id='Mount1',pos=(0,22.1,0),R=cols(ta,(0,1,0),_x(ta,(0,1,0))),scale=(1,1,1))]
Rr=23.6;T=7;S=28
for j in range(T):
    p0,p1=j/T*math.pi/2,(j+1)/T*math.pi/2;pm=(p0+p1)/2
    for i in range(S):
        t=2*math.pi*(i+.5)/S;lx=Rr*math.cos(pm)*math.cos(t-sd);ly=Rr*math.cos(pm)*math.sin(t-sd)
        if abs(ly)<5.5 and lx>-3.5:continue
        o=(math.cos(pm)*math.cos(t),math.sin(pm),-math.cos(pm)*math.sin(t));X=(-math.sin(t),0,-math.cos(t));Y=(-math.sin(pm)*math.cos(t),math.cos(pm),math.sin(pm)*math.sin(t))
        add('Roof','DomePanel',(o[0]*Rr,20+o[1]*Rr*.8,o[2]*Rr),(2*Rr*math.cos(p0)*math.tan(math.pi/S)+.25,Rr*(p1-p0)+.35,.7),(50,72,70),'Metal',R=cols(X,Y,o))
# ---------------------------------------------------------------- cover
OUTC=[]
for x,y,w,d,h in((40,-20,8,3,4),(80,-28,3,8,4),(44,-46,10,3,4),(22,-6,4,4,5),(104,-8,8,3,4),(-14,20,4,8,4),(-24,60,8,4,4),(-8,92,4,8,4),(24,104,10,3,4),(62,100,4,4,5),(82,96,3,8,4),(124,84,4,6,4),(126,40,4,4,4),(126,20,3,8,4)):x*=K;y*=K;OUTC.append((x-w/2,y-d/2,x+w/2,y+d/2,0));bx(f'Hero/OutRock{len(OUTC)}','OutsideCover',x-w/2,y-d/2,x+w/2,y+d/2,0,h,(58,60,64),'Rock')
for x,y,w,d,h in((150,66,4,8,4),(165,48,8,4,4),(176,72,4,4,4),(150,40,4,4,4)):x*=K;y*=K;OUTC.append((x-w/2,y-d/2,x+w/2,y+d/2,-10));bx(f'Hero/OutRock{len(OUTC)}','OutsideCover',x-w/2,y-d/2,x+w/2,y+d/2,-10,-10+h,(58,60,64),'Rock')
# ---------------------------------------------------------------- lamps
lamps=[]
for f in FS:
    for n,k,g in RM[f]:
        if k=='out':continue
        a,b,c,d=g.bounds;pts=[]
        nx=max(1,round((c-a)/24));ny=max(1,round((d-b)/24))
        for i in range(nx):
            for j in range(ny):
                p=Point(a+(c-a)*(i+.5)/nx,b+(d-b)*(j+.5)/ny)
                if not g.buffer(-1.5).contains(p):
                    q=g.buffer(-1.5);p=q.representative_point() if not q.is_empty else g.representative_point()
                if k in('round',):continue
                if k=='stair' and n!='Coal Chute':p=Point((a+c)/2,b+3.5)
                if all(p.distance(o)>11 for o in pts):pts.append(p)
        if k=='round':pts=[Point(CX+r_*math.cos(t),CY+r_*math.sin(t)) for r_ in((12.5 if f=='B1' else 19),) for t in(math.pi/4,3*math.pi/4,5*math.pi/4,7*math.pi/4)]
        for p in pts:lamps.append((f,p.x,p.y,k,n))
for i,(f,x,y,k,n) in enumerate(lamps,1):art.ceiling_light(SimpleNamespace(**globals()),f,x,y,k,n,i)
for x,y in((84,5),(102,5),(147,127),(62,131),(186,97)):
    bx('Outside','LampPost',x-.2,y-.2,x+.2,y+.2,0,7,(30,30,34),'Metal');bx('Outside','LampHead',x-.5,y-.5,x+.5,y+.5,7,8,(255,208,152),'Neon',light=((255,198,142),1.1,32))
# eclipse in the south sky, over the dome slit
# the sky itself: a shell of plain glowing panels, cold blue dusk, red low down behind the house and round the eclipse
def skycolour(d):
    el=math.degrees(math.asin(max(-1,min(1,d[1]))));an=math.degrees(math.acos(max(-1,min(1,sum(a*b for a,b in zip(d,EDIR))))));az=abs((math.degrees(math.atan2(d[0],-d[2])-math.atan2(EDIR[0],-EDIR[2]))+180)%360-180)
    t=math.exp(-max(el,0)/17);low=math.exp(-(az/62)**2)*math.exp(-max(el,0)/11);near=math.exp(-(an/19)**1.5)
    return tuple(round(z+(h-z)*t+a*low+c*near) for z,h,a,c in zip((14,21,29),(48,73,87),(74,10,8),(48,6,8)))
SR,SN=1000,64;BAND=[-4+34*q/20 for q in range(20)]+[30+60*q/8 for q in range(9)]
for p0,p1 in zip(BAND,BAND[1:]):
    p0,p1=math.radians(p0),math.radians(p1);pm=(p0+p1)/2
    for i in range(SN):
        t=2*math.pi*(i+.5)/SN;o=(math.cos(t)*math.cos(pm),math.sin(pm),math.sin(t)*math.cos(pm));X=(math.sin(t),0,-math.cos(t));Y=(-math.cos(t)*math.sin(pm),math.cos(pm),-math.sin(t)*math.sin(pm))
        add('Sky','SkyShell',tuple(v*SR for v in o),(2*SR*math.cos(p0)*math.tan(math.pi/SN)+2,SR*(p1-p0)+3,1),skycolour(o),'Neon',R=cols(X,Y,o),CanCollide=False,CastShadow=False)
e=tuple(v*520 for v in EDIR);u=EDIR
for i in range(26): # red haze round it, built from faint discs one behind the other
    cyl('Sky','EclipseHaze',tuple(v+u[k]*(8+3*i) for k,v in enumerate(e)),u,1,97+4*i+.3*i*i,(255,46,28),'Neon',Transparency=.965+.0008*i,CanCollide=False,CastShadow=False)
cyl('Sky','EclipseRing',e,u,2,94,(255,92,60),'Neon',CanCollide=False,CastShadow=False);cyl('Sky','EclipseDisc',tuple(v-u[k]*4 for k,v in enumerate(e)),u,2,88.5,(14,4,8),'SmoothPlastic',CanCollide=False,CastShadow=False)
art.dress(SimpleNamespace(**globals()));aura.dress(SimpleNamespace(**globals()));inside.dress(SimpleNamespace(**globals()),art)
# the back of a pillar or wall stub that no lamp reaches would be black and hide a player: give it a weak fill of its own
_lit=[(p['pos'][0]+CX,CY-p['pos'][2],p['pos'][1]) for p in parts if {'light','glow'}&set(p['k'])];_n=0
for f in FS:
    room=unary_union([g for n,k,g in RM[f] if k!='out']) if 'unary_union' in globals() else __import__('shapely.ops',fromlist=['x']).unary_union([g for n,k,g in RM[f] if k!='out'])
    solid=[LineString([s_[:2],s_[2:]]) for s_ in STUB[f]]
    sides=list(STUB[f])
    for n,k,g in RM[f]:
        if k in('out','stair'):continue
        c_=list(g.exterior.simplify(.4).coords)
        for p_,q_ in zip(c_,c_[1:]):
            m_=max(1,round(math.dist(p_,q_)/9));sides+=[(p_[0]+(q_[0]-p_[0])*i/m_,p_[1]+(q_[1]-p_[1])*i/m_,p_[0]+(q_[0]-p_[0])*(i+1)/m_,p_[1]+(q_[1]-p_[1])*(i+1)/m_) for i in range(m_)]
    for s_ in sides:
        x0,y0,x1,y1=s_[:4];L_=math.hypot(x1-x0,y1-y0);mx,my=(x0+x1)/2,(y0+y1)/2
        if L_<3:continue
        for sg in(1,-1):
            nx,ny=-(y1-y0)/L_*sg,(x1-x0)/L_*sg;face=Point(mx+nx*.8,my+ny*.8)
            if not room.contains(Point(mx+nx*3.5,my+ny*3.5)):continue
            def reach(l):
                d_=math.hypot(l[0]-face.x,l[1]-face.y);return FY[f]<l[2]<FY[f]+9 and .1<d_<11 and((l[0]-face.x)*nx+(l[1]-face.y)*ny)/d_>.5 and room.covers(LineString([face,(l[0],l[1])]))
            if any(reach(l) for l in _lit):continue
            _n+=1;x_,y_=mx+nx*4.5,my+ny*4.5
            if not room.contains(Point(x_,y_)):x_,y_=mx+nx*3,my+ny*3
            bx(f'{f}/Lamps','LampLight',x_-.1,y_-.1,x_+.1,y_+.1,FY[f]+6,FY[f]+6.2,(150,168,214),'SmoothPlastic',Transparency=1,CanCollide=False,CastShadow=False,light=((160,176,208),.42,14));_lit.append((x_,y_,FY[f]+6))
print('extra fills',_n)
json.dump(parts,open('/tmp/u/parts.json','w'))
# ================================================================ XML
from xml.sax.saxutils import escape
rid=[0]
def item(cls,props,kids=''):
    rid[0]+=1;return f'<Item class="{cls}" referent="R{rid[0]}"><Properties>{props}</Properties>{kids}</Item>'
st=lambda n,v:f'<string name="{n}">{escape(v)}</string>'
fl=lambda n,v:f'<float name="{n}">{v:.5g}</float>'
bo=lambda n,v:f'<bool name="{n}">{str(bool(v)).lower()}</bool>'
tk=lambda n,v:f'<token name="{n}">{v}</token>'
c3=lambda n,c:f'<Color3 name="{n}"><R>{c[0]/255:.4f}</R><G>{c[1]/255:.4f}</G><B>{c[2]/255:.4f}</B></Color3>'
def cf(p,R):return '<CoordinateFrame name="CFrame"><X>%.4f</X><Y>%.4f</Y><Z>%.4f</Z>'%tuple(p)+''.join(f'<R{i}{j}>{R[i][j]:.6f}</R{i}{j}>' for i in range(3) for j in range(3))+'</CoordinateFrame>'
def part(p):
    k=p['k'];c=p['color'];cls='WedgePart' if p['shape']=='Wedge' else 'Part';s=p['size']
    pr=st('Name',p['name'])+bo('Anchored',1)+cf(p['pos'],p['R'])+'<Vector3 name="size"><X>%.4f</X><Y>%.4f</Y><Z>%.4f</Z></Vector3>'%tuple(max(.05,v) for v in s)+f'<Color3uint8 name="Color3uint8">{(255<<24)|(c[0]<<16)|(c[1]<<8)|c[2]}</Color3uint8>'+tk('Material',MAT[p['mat']])+tk('TopSurface',0)+tk('BottomSurface',0)+fl('Transparency',k.get('Transparency',0))+bo('CanCollide',k.get('CanCollide',True))+bo('CastShadow',k.get('CastShadow',k.get('Transparency',0)<.3))
    at='SoftPanel' if p['name']=='SoftWall' else 'Glass' if p['name']=='Glass' else None
    if at:
        import struct,base64
        pr+='<BinaryString name="AttributesSerialize">'+base64.b64encode(struct.pack('<II',1,len(at))+at.encode()+b'\x03\x01').decode()+'</BinaryString>'
    if cls=='Part':pr+=tk('shape',{'Cylinder':2,'Ball':0}.get(p['shape'],1))
    if k.get('Reflectance'):pr+=fl('Reflectance',k['Reflectance'])
    kid=''
    if 'light' in k:q=k['light'];kid+=item('PointLight',st('Name','Fill')+c3('Color',q[0])+fl('Brightness',q[1])+fl('Range',q[2])+bo('Shadows',False))
    if 'spot' in k:q=k['spot'];kid+=item('SpotLight',st('Name','Pool')+c3('Color',q[0])+fl('Brightness',q[1])+fl('Range',q[2])+fl('Angle',q[3])+tk('Face',4)+bo('Shadows',False))
    if 'up' in k:q=k['up'];kid+=item('SpotLight',st('Name','Wash')+c3('Color',q[0])+fl('Brightness',q[1])+fl('Range',q[2])+fl('Angle',q[3])+tk('Face',1)+bo('Shadows',False))
    if 'glow' in k:q=k['glow'];kid+=item('PointLight',st('Name','Wall light')+c3('Color',q[0])+fl('Brightness',q[1])+fl('Range',q[2])+bo('Shadows',True))
    if 'wash' in k:q=k['wash'];kid+=item('SpotLight',st('Name','Spill')+c3('Color',q[0])+fl('Brightness',q[1])+fl('Range',q[2])+fl('Angle',q[3])+tk('Face',5)+bo('Shadows',False))
    if 'beam' in k:q=k['beam'];kid+=item('SpotLight',st('Name','Daylight')+c3('Color',q[0])+fl('Brightness',q[1])+fl('Range',q[2])+fl('Angle',q[3])+tk('Face',5)+bo('Shadows',True))
    if 'sign' in k:
        q=k['sign'];ud='<UDim2 name="Size"><XS>.94</XS><XO>0</XO><YS>.8</YS><YO>0</YO></UDim2><UDim2 name="Position"><XS>.03</XS><XO>0</XO><YS>.1</YS><YO>0</YO></UDim2>'
        kid+=item('SurfaceGui',st('Name','Sign')+tk('Face',q[1])+tk('SizingMode',1)+fl('PixelsPerStud',60)+fl('LightInfluence',.35)+fl('MaxDistance',70),
            item('TextLabel',st('Name','Text')+st('Text',q[0])+c3('TextColor3',q[2])+fl('BackgroundTransparency',1)+bo('TextScaled',True)+tk('Font',19)+ud))
    return item(cls,pr,kid)
tree={}
for p in parts:
    d=tree
    for s in p['folder'].split('/'):d=d.setdefault(s,{})
    d.setdefault('_',[]).append(p)
def fold(n,d):return item('Folder',st('Name',n),''.join(fold(a,b) for a,b in d.items() if a!='_')+''.join(part(p) for p in d.get('_',[])))
def module(n,src,kids=''):
    assert len(src)<199000,(n,len(src))
    return item('ModuleScript',st('Name',n)+f'<ProtectedString name="Source"><![CDATA[{src}]]></ProtectedString>',kids)
# Blender props (models/make_props.py), carried as text and rebuilt in the game by meshprops.lua
ALPHA=''.join(chr(i) for i in range(35,127) if chr(i) not in '\\]')
def meshdata(m):
    import numpy as np
    v=np.array(m['v']);lo,hi=v.min(0),v.max(0);hi=np.maximum(hi,lo+.01);N=len(ALPHA);q=np.round((v-lo)/(hi-lo)*(N*N-1)).astype(int);f=np.array(m['f']);assert len(v)<N*N
    e=lambda a:''.join(ALPHA[i//N]+ALPHA[i%N] for i in a.ravel().tolist());t3=lambda a:'Vector3.new(%.4f, %.4f, %.4f)'%tuple(a)
    return f'return {{\n\tsize = {t3(hi-lo)},\n\tcentre = {t3((hi+lo)/2)},\n\tverts = "{e(q)}",\n\ttris = "{e(f)}",\n}}\n'
_m=__file__.rsplit('/',1)[0]+'/models/';PROPS={**json.load(open(_m+'props.json')),**json.load(open(_m+'dressing.json')),**json.load(open(_m+'rocks.json')),**json.load(open(_m+'aura.json'))}
# polished brass everywhere, like the great telescope
for _n in PROPS:PROPS[_n]={('gold' if k=='brass' else k):v for k,v in PROPS[_n].items()}
for _n in('ShelfA','ShelfB'):PROPS['Deck'+_n]={('blackwood' if k=='walnut' else k):v for k,v in PROPS[_n].items()}
TEX={n:t for n,t in json.load(open(_m+'textures.json')).items() if any(c['tex']==n for c in CARDS)};FIN=json.load(open(_m+'finishes.json'))
used={h['name'] for h in HERO};PROPS={n:v for n,v in PROPS.items() if n in used}
num=lambda v,d:('%.*f'%(d,v)).rstrip('0').rstrip('.').replace('-0','0') if abs(v)<10**-d/2 else('%.*f'%(d,v)).rstrip('0').rstrip('.')
frame=lambda h:'CFrame.new('+','.join([num(v,3) for v in h['pos']]+[num(c,4) for r in h['R'] for c in r])+')'
def spots(n):
    o='return {\n'
    for h in HERO:
        if h['name']==n:
            a,b_,c=h['scale'];o+='\t{ frame = '+frame(h)+(f', id = "{h["id"]}"' if h['id'] else '')+(f', scale = Vector3.new({num(a,3)},{num(b_,3)},{num(c,3)})' if (a,b_,c)!=(1,1,1) else '')+' },\n'
    return o+'}\n'
print('props',len(PROPS),'spots',len(HERO),'cards',len(CARDS));json.dump(HERO,open('/tmp/u/hero.json','w'));json.dump(CARDS,open('/tmp/u/cards.json','w'));json.dump(PROPS,open('/tmp/u/props.json','w'))
fin='{\n'+''.join('\t%s = { Color3.fromRGB(%d, %d, %d), Enum.Material.%s, %s, %s },\n'%(n,*v[0],v[1],v[2] if len(v)>2 else 0,v[3] if len(v)>3 else 0) for n,v in FIN.items())+'}'
lv=lambda v:'Color3.fromRGB(%d, %d, %d)'%v if isinstance(v,tuple) else str(v).lower() if isinstance(v,bool) else repr(v)
look='{\n'+''.join('\t%s = { %s },\n'%(n,', '.join(f'{k} = {lv(v)}' for k,v in d.items())) for n,d in LOOK.items())+'}'
def texture(t):
    q=f'return {{\n\tw = {t["w"]}, h = {t["h"]},\n'
    q+='\tpalette = {'+','.join(map(str,t['palette']))+'},\n' if 'palette' in t else '\trgb = {%d, %d, %d},\n'%tuple(t['rgb'])
    if t.get('rough') is not None:q+=f'\trough = {t["rough"]},\n'
    return q+'\tdata = "'+t['data']+'",\n}\n'
def cards(n):return 'return {\n'+''.join('\t{ '+frame(c)+', %s, %s },\n'%(num(c['size'][0],2),num(c['size'][1],2)) for c in CARDS if c['tex']==n)+'}\n'
mp=module('MeshProps',open(__file__.rsplit('/',1)[0]+'/meshprops.lua').read().replace('@ALPHA@',ALPHA).replace('@FINISH@',fin).replace('@LOOK@',look),
  item('Folder',st('Name','Props'),''.join(item('Folder',st('Name',n),module('Spots',spots(n))+''.join(module(m,meshdata(d)) for m,d in ms.items())) for n,ms in PROPS.items()))
 +module('Surfaces',open(__file__.rsplit('/',1)[0]+'/surfaces.lua').read())
 +item('Folder',st('Name','Textures'),''.join(item('Folder',st('Name',n),module('Image',texture(t))+module('Cards',cards(n))) for n,t in TEX.items())))
mapm=item('Model',st('Name','UmbraObservatory'),''.join(fold(a,b) for a,b in tree.items())+mp)
pts=[('Cliff Road',SPAWN['Cliff Road'],0),('Old Jetty',SPAWN['Old Jetty'],-10),('Pine Ridge',SPAWN['Pine Ridge'],0)]
json.dump(pts,open('/tmp/u/pts.json','w'))
# extra spots that face a prop: world position, then what to look at
VIEWS=[]
# every room gets a spot at one end of its longest clear view
from shapely.ops import unary_union as _uu
for f in('1F','2F','B1'):
    block=_uu([Point(p['pos'][0]+CX,CY-p['pos'][2]).buffer(math.hypot(p['size'][0],p['size'][2])/2+.6) for p in parts if p['k'].get('CanCollide',True) and p['folder'].startswith((f+'/Cover',f+'/Furniture','Hero/','Stairs')) and max(p['size'])<9 and FY[f]-1<p['pos'][1]<FY[f]+8]+[LineString([s_[:2],s_[2:]]).buffer(1.1) for s_ in STUB[f]]+[Point(p['pos'][0]+CX,CY-p['pos'][2]).buffer(max(p['size'][0],p['size'][2])/2+.6) for p in parts if p['folder']=='Stairs' and FY[f]<p['pos'][1]<FY[f]+8]+([WELL.buffer(.5)] if f=='B1' else []))
    for n,k,g in RM[f]:
        if k in('out','stair'):continue
        q=g.buffer(-1.7).difference(block);a_,b_,c_,d_=g.bounds;P=[Point(a_+(c_-a_)*i/11,b_+(d_-b_)*j/11) for i in range(12) for j in range(12)];P=[t for t in P if q.contains(t)]
        if not P:P=[g.representative_point()]
        see=g.buffer(-.6);pr=[(u.distance(v),i,j) for i,u in enumerate(P) for j,v in enumerate(P) if i!=j and see.contains(LineString([u,v]))]
        if not pr:continue
        _,i,j=max(pr);u,v=P[i],P[j];VIEWS.append((n,wpos(u.x,u.y,FY[f]+3.2),wpos(v.x,v.y,FY[f]+3)))
for h in HERO:
    room=next((r for r,c in art.CENTRE.items() if c[0]==h['name']),None)
    if room:
        # step back along the prop's front until something is in the way
        n_=[r[2] for r in h['R']];x_,y_,z_=h['pos'];f_={-10:'B1',0:'1F',10:'2F'}[round(y_)];g_=next(g for a,k,g in RM[f_] if a==room);q_=lambda d,s:(x_+n_[0]*d-n_[2]*s+CX,CY-(z_+n_[2]*d+n_[0]*s))
        solid_=unary_union([Point(p['pos'][0]+CX,CY-p['pos'][2]).buffer(max(p['size'][0],p['size'][2])/2) for p in parts if p['folder'].startswith((f_+'/Cover',f_+'/Furniture')) and max(p['size'])<9]+[LineString([s[:2],s[2:]]).buffer(1) for s in STUB[f_]])
        opt=[(d,s) for d in(9,8,10,7,11,6,5) for s in(0,2,-2,3.5,-3.5) if g_.buffer(-1.5).contains(Point(q_(d,s))) and not solid_.buffer(1.3).contains(Point(q_(d,s))) and all(g_.buffer(-.6).contains(LineString([q_(2.5,e),q_(d,s)])) for e in(-2.5,0,2.5)) and all(LineString([w_[:2],w_[2:]]).distance(LineString([q_(2.5,e),q_(d,s)]))>.8 for w_ in STUB[f_] for e in(-2.5,0,2.5))]
        if not opt:print('no clear view spot',room);opt=[(7,0)]
        d,s=opt[0];X_=q_(d,s);VIEWS.append((room+' centrepiece',(X_[0]-CX,y_+3.2,CY-X_[1]),(x_,y_+3.6,z_)))
json.dump(VIEWS,open('/tmp/u/views.json','w'))
lua='local POINTS = {\n'+''.join('\t{%s, Vector3.new(%.2f, %.2f, %.2f)},\n'%(json.dumps(n),*wpos(x,y,z+3.2)) for n,(x,y),z in pts)+''.join('\t{%s, Vector3.new(%.2f, %.2f, %.2f), Vector3.new(%.2f, %.2f, %.2f)},\n'%(json.dumps(n),*p,*t) for n,p,t in VIEWS)+'}\n'+open(__file__.rsplit('/',1)[0]+'/playtest.client.lua').read()
def script(n,src):return item('LocalScript',st('Name',n)+f'<ProtectedString name="Source"><![CDATA[{src}]]></ProtectedString>')
here=__file__.rsplit('/',1)[0]
FN={'B1':'Basement','1F':'Ground floor','2F':'Top floor'}
rl='local ROOMS = {\n'
for f in FS:
    for n,k,g in RM[f]:
        q=' '.join('%.1f,%.1f,'%(x-CX,CY-y) for x,y in g.simplify(.05).exterior.coords[:-1])
        rl+='\t{%s, %s, %d, {%s}},\n'%(json.dumps(n),json.dumps(FN[f]),FY[f],q)
rl+='}\n'
mm=open(here+'/minimap.client.lua').read()
def sw(a,b):
    global mm
    assert mm.count(a)==1,a
    mm=mm.replace(a,b)
sw('MAP_POS, MAP_SIZE = 40, 230','MAP_POS, MAP_SIZE = 40, 290');sw('PX_PER_STUD = 5.5  ','PX_PER_STUD = 3.6  ');sw('-- => about 42 studs across','-- => about 80 studs across');sw('RANGE = 46  ','RANGE = 70  ')
# leave room for Roblox's own buttons above the map
sw('UDim2.fromOffset(MAP_POS, MAP_POS)','UDim2.fromOffset(MAP_POS, MAP_POS + 40)')
sx=wpos(*SPAWN['Cliff Road'],.5)
spawn=item('SpawnLocation',st('Name','CliffRoadSpawn')+bo('Anchored',1)+cf(sx,I)+'<Vector3 name="size"><X>10</X><Y>1</Y><Z>10</Z></Vector3>'+fl('Transparency',1)+bo('CanCollide',False)+'<int name="Duration">0</int>'+bo('Neutral',True))
ws=item('Workspace',st('Name','Workspace')+bo('StreamingEnabled',False),spawn+mapm)
# one table of look settings, used for the place file and for the live sync
DUSK='00:00:00' # Roblox's own dusk sky is olive, so it's left black and covered by the painted shell in Sky
FX={'Bloom':'BloomEffect','Grade':'ColorCorrectionEffect'}
xp=lambda n:''.join(c3(a,v) if isinstance(v,tuple) else bo(a,v) if isinstance(v,bool) else fl(a,v) for a,v in LOOK[n].items())
li=item('Lighting',st('Name','Lighting')+xp('Lighting')+st('TimeOfDay',DUSK)+tk('Technology',3)+tk('LightingStyle',0)+bo('PrioritizeLightingQuality',True),''.join(item(c,st('Name',n)+xp(n)) for n,c in FX.items()))
sp=item('StarterPlayer',st('Name','StarterPlayer')+tk('CameraMode',1)+fl('CharacterWalkSpeed',12)+fl('CharacterJumpHeight',0)+fl('CharacterJumpPower',0)+bo('CharacterUseJumpPower',False)+tk('GameSettingsAvatar',0),
 item('StarterPlayerScripts',st('Name','StarterPlayerScripts'),script('PlaytestControls',lua)+script('Minimap',mm)+script('RoomName',rl+open(here+'/roomname.client.lua').read())))
out=sys.argv[1]
open(out,'w').write('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">'+ws+li+sp+'</roblox>')
print(len(parts),'parts',{f:sum(p['folder'].startswith(f) for p in parts) for f in FS},'lamps',len(lamps),'min size',min(min(p['size']) for p in parts))

# ================================================================ Rojo live-sync folder (second argument)
if len(sys.argv)>2:
    import os
    L=sys.argv[2];os.makedirs(L,exist_ok=True)
    def w(n,s,nl='\n'):open(os.path.join(L,n),'w',newline=nl).write(s)
    rb=lambda x:'<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">'+x+'</roblox>'
    w('UmbraObservatory.rbxmx',rb(mapm));w('CliffRoadSpawn.rbxmx',rb(spawn))
    w('PlaytestControls.client.lua',lua)
    w('Minimap.client.lua',mm);w('RoomName.client.lua',rl+open(here+'/roomname.client.lua').read())
    keep={'$ignoreUnknownInstances':True}
    jp=lambda n:{a:[round(q/255,4) for q in v] if isinstance(v,tuple) else v for a,v in LOOK[n].items()}
    # Technology and time of day stay in the place file: Rojo can't set all of them live. Port differs from Testing map 1 (34872).
    w('default.project.json',json.dumps({'name':'Umbra Observatory LIVE','servePort':34873,'tree':{'$className':'DataModel',
        'Workspace':{**keep,'UmbraObservatory':{'$path':'UmbraObservatory.rbxmx'},'CliffRoadSpawn':{'$path':'CliffRoadSpawn.rbxmx'}},
        'Lighting':{**keep,'$properties':{**jp('Lighting'),'TimeOfDay':DUSK,'LightingStyle':'Realistic'},**{n:{'$className':c,'$properties':jp(n)} for n,c in FX.items()}},
        'StarterPlayer':{**keep,'StarterPlayerScripts':{**keep,**{n:{'$path':n+'.client.lua'} for n in('PlaytestControls','Minimap','RoomName')}}}}},indent=2))
    w('.gitignore','*\n')
    w('start-umbra-live.bat',"""@echo off
cd /d "%~dp0"
if not exist ..\\rojo.exe (
  echo rojo.exe was not found in the r6-roblox folder.
  pause
  exit /b 1
)
echo Live updates for UMBRA OBSERVATORY only. Do not connect Testing map 1 to this.
echo In the Umbra place: Plugins tab, Rojo, set the port to 34873, Connect.
echo Close this window to stop.
..\\rojo.exe serve default.project.json --port 34873
pause
""",'\r\n')
