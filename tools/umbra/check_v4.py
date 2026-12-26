import sys,math,heapq
sys.path.insert(0,__file__.rsplit('/',1)[0])
from layout_v4 import *
import numpy as np
from shapely.geometry import Point
from shapely import contains_xy
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import dijkstra
res=.5;NX,NY=380,330;X0,Y0=-4,0
gx=X0+(np.arange(NX)+.5)*res;gy=Y0+(np.arange(NY)+.5)*res
XX,YY=np.meshgrid(gx,gy)
bad=0
def seg(d):
    x,y,a,w=d;return LineString([(x,y-w/2),(x,y+w/2)] if a=='v' else [(x-w/2,y),(x+w/2,y)])
walk={};sight={};RM={};names={}
for f in ROOMS:
    rs=rooms(f);RM[f]={n:g for n,k,g in rs};K={n:k for n,k,g in rs};names[f]=rs
    for n,k,g in rs:
        if g.geom_type!='Polygon' : print('SPLIT ROOM',f,n,[round(p.area) for p in g.geoms]);bad+=1
    ent={n:set() for n in RM[f]}
    for d in D[f]:
        x,y,a,w=d;s=[]
        for sg in(-.9,.9):
            q=Point(x+sg,y) if a=='v' else Point(x,y+sg)
            s.append(next((n for n,g in RM[f].items() if g.contains(q)),'OUTSIDE'))
        if s[0]==s[1]: print('USELESS DOOR',f,d,s);bad+=1
        for n in s:
            if n in RM[f]:
                if RM[f][n].buffer(.15).intersection(seg(d)).length<w-.05: print('DOOR DOES NOT FIT',f,d,n);bad+=1
                ent[n].add(s[1-s.index(n)])
        for c in COVER[f]:
            if box(*c).distance(seg(d))<4.5: print('COVER BLOCKS DOOR',f,c,d,s);bad+=1
        for t in STUB[f]:
            if LineString([t[:2],t[2:]]).distance(seg(d))<.6: print('STUB HITS DOOR',f,t,d,s);bad+=1
    for w in W[f]:
        x,y,a,_=w;q=[Point(x+s,y) if a=='v' else Point(x,y+s) for s in(-.9,.9)]
        r=[any(g.contains(p) and K[n]!='out' for n,g in RM[f].items()) for p in q]
        if r[0]==r[1]: print('BAD WINDOW',f,w);bad+=1
    for s in SOFT[f]:
        L=LineString([s[:2],s[2:]])
        if sum(g.buffer(.15).intersection(L).length>L.length*.95 for g in RM[f].values())<1 : print('SOFT OFF WALL',f,s);bad+=1
        for d in D[f]:
            if L.distance(seg(d))<.3: print('SOFT OVER DOOR',f,s,d);bad+=1
    for lst,nm in((COVER[f],'COVER'),(STUB[f],'STUB')):
        for c in lst:
            g=box(*c) if nm=='COVER' else LineString([c[:2],c[2:]])
            if not any(q.buffer(.25).contains(g) for q in RM[f].values()): print(nm,'NOT INSIDE ONE ROOM',f,c);bad+=1
            if nm=='COVER' and any(g.intersects(LineString([t[:2],t[2:]]).buffer(.3)) for t in STUB[f]): print('COVER ON STUB',f,c);bad+=1
    ins=np.zeros(XX.shape,bool);wl=[]
    for n,g in RM[f].items(): ins|=contains_xy(g,XX,YY);wl.append(g.boundary)
    dg=U([seg(d).buffer(.7,cap_style=2) for d in D[f]])
    wall=U([w.buffer(.45,cap_style=2) for w in wl]).difference(dg)
    st=U([LineString([t[:2],t[2:]]).buffer(.45,cap_style=2) for t in STUB[f]])
    solid=U([wall,st]+([PIER]))
    sight[f]=(ins|contains_xy(dg,XX,YY))&~contains_xy(solid,XX,YY)
    blk=U([solid]+[box(*c) for c in COVER[f]]+([WELL] if f=='2F' else []))
    walk[f]=sight[f]&~contains_xy(blk.buffer(.95),XX,YY)
    print(f,'rooms',len(rs),'| avg corners per room',round(np.mean([len(g.simplify(.05).exterior.coords)-1 for n,k,g in rs if k!='round']),1),'| stubs',len(STUB[f]),'cover',len(COVER[f]),'| indoor area',round(sum(g.area for n,k,g in rs if k!='out')),'| dead ends',[n for n in ent if len(ent[n])<2])
    for n in ent:
        if K[n]=='site': print('   site',n,'<-',sorted(ent[n]))
# hatches
for a,b,x,y in HATCH:
    h=box(x-2,y-2,x+2,y+2)
    for f in(a,b):
        n=[n for n,g in RM[f].items() if g.contains(h.buffer(.3))]
        if not n: print('HATCH DOES NOT FIT',f,x,y);bad+=1
        if f==a and any(box(*c).intersects(h) for c in COVER[f]) : print('HATCH UNDER COVER',f,x,y);bad+=1
        if any(LineString([t[:2],t[2:]]).distance(h)<.3 for t in STUB[f]): print('HATCH ON STUB',f,x,y);bad+=1
    print('hatch',a,[n for n,g in RM[a].items() if g.contains(h)],'->',[n for n,g in RM[b].items() if g.contains(h)])
# walk graph
F=list(ROOMS);N=NX*NY;ii=[];jj=[];ww=[]
for fi,f in enumerate(F):
    w=walk[f];idx=np.arange(N).reshape(NY,NX)+fi*N
    for dy,dx in((0,1),(1,0),(1,1),(1,-1)):
        a=w[:NY-dy,max(0,-dx):NX-max(0,dx)];b=w[dy:,max(0,dx):NX+min(0,dx)]
        m=a&b;ii.append(idx[:NY-dy,max(0,-dx):NX-max(0,dx)][m]);jj.append(idx[dy:,max(0,dx):NX+min(0,dx)][m]);ww.append(np.full(m.sum(),res*math.hypot(dx,dy)))
def cells(f,n,g=None):
    m=walk[f]&contains_xy((g or RM[f][n]),XX,YY);return np.flatnonzero(m.ravel())+F.index(f)*N
extra=len(F)*N;sid={}
for k,(nm,a,b) in enumerate(STAIRS):
    na,nb=(nm.split('|')*2)[:2];v=extra+k
    for f,n in((a,na),(b,nb)):
        c=cells(f,n)
        ii.append(c);jj.append(np.full(len(c),v));ww.append(np.full(len(c),15.))
T=extra+len(STAIRS)
G=coo_matrix((np.concatenate(ww),(np.concatenate(ii),np.concatenate(jj))),shape=(T,T)).tocsr()
start=cells('1F','Lobby')[0]
d=dijkstra(G,directed=False,indices=start)
for f in F:
    for n in RM[f]:
        c=cells(f,n);r=np.isfinite(d[c]).mean() if len(c) else 0
        if K is not None and r<.97: print('NOT FULLY WALKABLE',f,n,round(r,2));bad+=1
pairs=[('2F',"Director's Office",'Chart Room'),('2F','Control Room','Signal Room'),('1F','Optics Lab','Mirror Workshop'),('B1','Boiler Room','Cistern')]
def ext(f):
    o=[]
    for x,y,a,w in D[f]:
        for s in(-.9,.9):
            q=Point(x+s,y) if a=='v' else Point(x,y+s)
            if not any(g.contains(q) for g in RM[f].values()): o.append((x,y))
    return o
E1=[(f,p) for f in F for p in ext(f)];print('outside doors',{f:len(ext(f)) for f in F})
def near(f,p):
    m=np.where(walk[f],(XX-p[0])**2+(YY-p[1])**2,1e9);return int(m.argmin())+F.index(f)*N
DD={e:dijkstra(G,directed=False,indices=near(*e)) for e in E1}
for sp,p in SPAWN.items():
    print(sp,{b:round(min(1.15*math.dist(p,e[1])+DD[e][np.r_[cells(b0,b),cells(b0,c)]].min() for e in E1)/18,1) for b0,b,c in pairs},'s sprint')
# longest straight sightline per floor
rng=np.random.default_rng(0)
for f in F:
    s=sight[f];ys,xs=np.nonzero(s);k=rng.choice(len(ys),min(2500,len(ys)),False);best=0;L=[]
    an=np.linspace(0,2*np.pi,120,endpoint=False);dx,dy=np.cos(an),np.sin(an)
    ox=xs[k][:,None].astype(float);oy=ys[k][:,None].astype(float);alive=np.ones((len(k),120),bool);ln=np.zeros((len(k),120))
    for t in range(1,420):
        cx=np.clip((ox+dx*t).round().astype(int),0,NX-1);cy=np.clip((oy+dy*t).round().astype(int),0,NY-1)
        alive&=s[cy,cx];ln[alive]=t*res
        if not alive.any():break
    tot=ln[:,:60]+ln[:,60:];i=np.unravel_index(tot.argmax(),tot.shape)
    print(f,'longest straight sightline',tot.max(),'studs at',(gx[xs[k][i[0]]],gy[ys[k][i[0]]]),'angle',round(np.degrees(an[i[1]])))
# wall overlap between floors
def ov(a,b):
    wa=U([g.boundary for n,g in RM[a].items() if 'Stairs' not in n and n not in('Rotunda','Telescope Deck','Pendulum Pit')]);wb=U([g.boundary for n,g in RM[b].items() if 'Stairs' not in n and n not in('Rotunda','Telescope Deck','Pendulum Pit')]).buffer(.6)
    return round(100*wa.intersection(wb).length/wa.length)
print('walls that line up with the floor below: 2F over 1F',ov('2F','1F'),'% | B1 under 1F',ov('B1','1F'),'%')
print('PROBLEMS',bad)
