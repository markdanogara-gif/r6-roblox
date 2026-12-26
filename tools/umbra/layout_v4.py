"""Umbra v4: layout_v3 widened 1.5x after Mark's first playtest. Heights and normal doors (4 x 6.5) stay the same size.
Cover is thinned out: a small quota per room, none in hallways or on stairs, pushed against walls where it was near one."""
import layout_v3 as V
from layout_v3 import *
from shapely.geometry import Point
from shapely.ops import nearest_points,transform
K=1.5
def fx(x):
    """v3 x to v4 x: scaled, plus 3 extra studs inside the West Stairs (60..70.5) and inside the tower stairs (160.5..171)."""
    x*=K;return x-3*min(1,max(0,(70.5-x)/10.5))+3*min(1,max(0,(x-160.5)/10.5))
def sc(g):return transform(lambda x,y:([fx(v) for v in x],[v*K for v in y]),g)
C=(V.C[0]*K,V.C[1]*K)
ROOMS={f:[(n,k,sc(g)) for n,k,g in v] for f,v in V.ROOMS.items()}
def rooms(f):
    out=[]
    for n,k,g in ROOMS[f]:out=[(a,b,c.difference(g)) for a,b,c in out]+[(n,k,g)]
    return out
D={f:[(fx(x),y*K,a,{6:8,8:10}.get(w,4)) for x,y,a,w in v] for f,v in V.D.items()}
W={f:[(fx(x),y*K,a,w+1) for x,y,a,w in v] for f,v in V.W.items()}
SOFT={f:[(fx(s[0]),s[1]*K,fx(s[2]),s[3]*K) for s in v] for f,v in V.SOFT.items()}
HATCH=[(a,b,fx(x),y*K) for a,b,x,y in V.HATCH]
SPAWN={n:(fx(x),y*K) for n,(x,y) in V.SPAWN.items()}
PIER=ngon(5.5,16,C);WELL=ngon(12,24,C)
def _dl(d):
    x,y,a,w=d;return LineString([(x,y-w/2),(x,y+w/2)] if a=='v' else [(x-w/2,y),(x+w/2,y)])
STUB={};COVER={}
for f in ROOMS:
    rs=rooms(f);doors=[_dl(d) for d in D[f]];hat=[box(x-2,y-2,x+2,y+2) for a,b,x,y in HATCH if f in(a,b)]
    st=[];loose={}
    for s in V.STUB[f]:
        a,b=(fx(s[0]),s[1]*K),(fx(s[2]),s[3]*K);L=math.dist(a,b)/K;m=Point((a[0]+b[0])/2,(a[1]+b[1])/2)
        n,k,g=next(r for r in rs if r[2].buffer(.2).contains(m))
        if n.startswith(('Tower','Transit')):st.append((*a,*b));continue
        u=((b[0]-a[0])/L/K,(b[1]-a[1])/L/K);da,db=(g.boundary.distance(Point(q)) for q in(a,b))
        ln=min(L,2.2) if k=='hall' else min(L*1.15,6)
        if da<.6 and db<.6:st.append((*a,*b))
        elif da<.6:st.append((*a,a[0]+u[0]*ln,a[1]+u[1]*ln))
        elif db<.6:st.append((b[0]-u[0]*ln,b[1]-u[1]*ln,*b))
        elif g.area>750 and loose.get(n,0)<(2 if g.area>1500 else 1):
            loose[n]=loose.get(n,0)+1;st.append((m.x-u[0]*ln/2,m.y-u[1]*ln/2,m.x+u[0]*ln/2,m.y+u[1]*ln/2))
    STUB[f]=st;sl=[LineString([s[:2],s[2:]]) for s in st];cv=[]
    for n,k,g in rs:
        if k in('hall','stair','round') or g.area<230:continue
        quota=1 if g.area<650 else 2 if g.area<1300 else 3
        cand=[]
        for a,b,c,d in V.COVER[f]:
            x,y=fx((a+c)/2),(b+d)/2*K
            if not g.contains(Point(x,y)):continue
            w,h=min(c-a,5.5),min(d-b,5.5);p,q=nearest_points(box(x-w/2,y-h/2,x+w/2,y+h/2),g.boundary);gap=p.distance(q)
            if .05<gap<3.2:x+=(q.x-p.x)*(gap-.5)/gap;y+=(q.y-p.y)*(gap-.5)/gap
            cand.append(box(x-w/2,y-h/2,x+w/2,y+h/2))
        got=[]
        while cand and len(got)<quota:
            def score(q):
                if any(q.distance(t)<5 for t in doors) or any(q.distance(t)<4.5 for t in sl+hat) or not g.contains(q):return -1
                wall=g.boundary.distance(q)
                if .8<wall<4.5:return -1
                return min([q.distance(o) for o in got]+[30])+(3 if wall<=.8 else 0)
            best=max(cand,key=score)
            if score(best)<6:break
            cand.remove(best);got.append(best)
        cv+=[tuple(round(v,2) for v in q.bounds) for q in got]
    COVER[f]=cv
