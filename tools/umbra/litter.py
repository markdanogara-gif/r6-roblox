"""Tabletop pieces, pictures, rugs and loose furniture for Umbra, using the Blender pieces in models/dressing.json.
Loose pieces only stand against walls, away from doors, windows and hatches."""
# Mark, Dec 24: clean rooms. Nothing lies on the floor, nothing marks the walls, everything stands upright and square.
import math,random
from art import COVER
from shapely.geometry import box,Point,LineString,Polygon
R=random.Random(23)
def mul(A,B):return tuple(tuple(sum(A[i][k]*B[k][j] for k in range(3)) for j in range(3)) for i in range(3))
def ry(t):c,s=math.cos(t),math.sin(t);return((c,0,s),(0,1,0),(-s,0,c))
def rx(t):c,s=math.cos(t),math.sin(t);return((1,0,0),(0,c,-s),(0,s,c))
def rz(t):c,s=math.cos(t),math.sin(t);return((c,-s,0),(s,c,0),(0,0,1))
rad=math.radians;I_=((1,0,0),(0,1,0),(0,0,1));WARM=(255,224,190)
OFFICE=dict(top=['BookStack','OpenBook','PaperStack','Globe','Mug','Typewriter','ChartRoll'],big=['Armchair','Plant','FloorLamp','Chair'],wall=['chart'])
LAB=dict(top=['Microscope','Jars','PaperStack','Mug','OpenBook'],big=['Stool','FileCabinet','Stool'],wall=['chart','WallShelf'])
UTIL=dict(top=['Tools','Jars','Mug'],big=['Stool','FileCabinet'],wall=['WallShelf','FuseBox'])
LIVING=dict(top=['Plate','Mug','Radio','Bottle','OpenBook'],big=['Armchair','Plant','FloorLamp','Chair'],wall=['chart'])
STONE=dict(top=['Tools'],big=[],wall=['FuseBox'])
HALL=dict(top=['BookStack','Globe'],big=['Plant','Sofa','Plant'],wall=['chart'])
KIND={'Dormitory':LIVING,'Dining Hall':LIVING,'Kitchen':dict(LIVING,big=['Stool','Plant'],wall=['WallShelf']),'Pantry':UTIL,'Boot Room':UTIL,'Cloakroom':LIVING,'Washroom':dict(LAB,top=['Jars'],big=['Stool'],wall=['WallShelf']),'Lobby':HALL}
TALLTOP=dict(TableLamp=.62,BookStack=.9,OpenBook=.8,PaperStack=.6,DeskLamp=.7,Typewriter=1,Globe=.7,Mug=.25,Ashtray=.35,Candle=.35,ChartRoll=1.1,Radio=.85,Bottle=.22,Microscope=.5,Jars=.6,Tools=.85,Plate=.6,Cans=.75)
def dress(b,RM,FY,edges,gaps,doors,wins,softs,keep,placed,tops,tall,Fr,THEME,deco):
    H=b.HERO;wpos=b.wpos;count={}
    def put(name,x,y,z,M,scale=1,part=None):
        H.append(dict(name=name,id=part,pos=wpos(x,y,z),R=M,scale=(scale,)*3 if not isinstance(scale,tuple) else scale));count[name]=count.get(name,0)+1
    def card(tex,x,y,z,M,w,h):b.CARDS.append(dict(tex=tex,pos=wpos(x,y,z),R=M,size=(w,h)))
    def yaw(n):
        """turns a piece's front (local +Z in Roblox) to plan direction n"""
        return ry(math.atan2(n[0],-n[1]))
    def body(f,name,poly,z0,h):
        """plain collision block for a loose piece; hidden once the mesh stands in for it"""
        i=sum(1 for q in b.parts if q['name']==name+'Body')+1;c=list(poly.exterior.coords);a,e,g=c[0],c[1],c[2];ln=math.dist(e,g);m=((a[0]+e[0])/2,(a[1]+e[1])/2),((c[3][0]+g[0])/2,(c[3][1]+g[1])/2)
        b.strip(f'Hero/{name}{i}',name+'Body',m[0],m[1],math.dist(a,e),z0,z0+h,(60,52,44),'Wood');return f'{name}{i}'
    def rect(x,y,n,w,d):
        u=(-n[1],n[0]);return Polygon([(x+u[0]*s*w/2+n[0]*t*d/2,y+u[1]*s*w/2+n[1]*t*d/2) for s,t in((-1,-1),(-1,1),(1,1),(1,-1))])
    # ---- things on tables, counters and cabinets
    lit=set();FLAT=('OpenBook','PaperStack','ChartRoll','Plate','Mug')
    for f,F,L,D,h,room,wall in tops:
        k=KIND.get(room) or{'lux':OFFICE,'carpet':OFFICE,'hall':HALL,'lab':LAB,'util':UTIL,'stone':STONE}[THEME.get(room,'stone')];want=max(1,min(4,round(L*D/4.5)));got=[];tr=0;pool=k['top'][:];R.shuffle(pool)
        if THEME.get(room) in('lux','carpet','hall') and room not in lit and D>=1.25 and h<4.5:
            # one shaded lamp per room, near the end of its best surface
            lit.add(room);n_=len(lit);a,d=L-.9,D/2;x,y=F.p(a,d);got.append((a,d,.62));put('TableLamp',x,y,F.z+h,I_,part=f'TableLamp{n_}');b.bx(f'Hero/TableLamp{n_}','Lamp',x-.2,y-.2,x+.2,y+.2,F.z+h+1.2,F.z+h+1.6,WARM,'Neon',light=(WARM,.5,13),**deco)
        while len(got)<want and tr<40:
            tr+=1;nm=pool[(len(got)+tr//8)%len(pool)];r=TALLTOP[nm]*.8
            if r*2>D+.3 or r*2>L:continue
            a,d=R.uniform(r,L-r),R.uniform(min(r,D/2),max(D-r,D/2))
            if any(math.dist((a,d),q[:2])<r+q[2] for q in got):continue
            got.append((a,d,r));x,y=F.p(a,d);t=yaw(F.n);M=mul(t,ry(rad(R.uniform(-9,9))))
            if wall or nm in FLAT:put(nm,x,y,F.z+h,M) # out in the room, nothing on top stands in the way of your eyes
    # ---- per room: walls, floors, loose pieces
    for f in FY:
        z=FY[f]
        for n,k,g in RM[f]:
            if k in('out',):continue
            th=THEME.get(n,'stone');K_=KIND.get(n) or(HALL if k in('hall','round') and th in('lux','carpet','hall') else{'lux':OFFICE,'carpet':OFFICE,'hall':HALL,'lab':LAB,'util':UTIL,'stone':STONE}[th])
            damp=f=='B1';es=[e for e in edges(g,.5) if e[2]>2.4]
            if k=='stair':continue
            # pictures, shelves and fuse boxes
            nwall=0 if k=='cave' else max(1,min(4,round(g.length/45)));hung=[];tries=0;fuse=False
            while es and len(hung)<nwall and tries<50:
                tries+=1;a,e,L,u,nn=R.choice(es);what=R.choice(K_['wall']);
                if what=='FuseBox' and fuse:continue
                w={'chart':2.3,'WallShelf':3.3,'FuseBox':1.4}[what]
                gp=[(p,q) for p,q in gaps(a,u,nn,L,doors[f]+softs[f]+wins[f],.5) if q-p>w+.4]
                if not gp:continue
                p,q=R.choice(gp);s=R.uniform(p+w/2+.2,q-w/2-.2);x,y=a[0]+u[0]*s,a[1]+u[1]*s;me=rect(x+nn[0]*.4,y+nn[1]*.4,nn,w,.8)
                if any(me.intersects(o) for o in tall[f]) or any(Point(x,y).distance(o)<3.6 for o in hung):continue
                hung.append(Point(x,y));fuse=fuse or what=='FuseBox'
                if what=='chart':
                    M=yaw(nn);tex=R.choice(('chartsky','chartecl','chartscope'));q_=(x,y);h=5.6
                    put('FrameBlank',*q_,z+h,M);o=[M[i][2]*.06 for i in range(3)];b.CARDS.append(dict(tex=tex,pos=tuple(wpos(*q_,z+h)[i]+o[i] for i in range(3)),R=M,size=(1.9,2.5)))
                else:put(what,x,y,z+(5 if what=='WallShelf' else 5.2),yaw(nn))
            # rugs under the good rooms
            if th=='lux' and k in('room','site') and f!='B1':
                c=g.representative_point();d=max(es,key=lambda t:t[2])[4]
                if g.buffer(-1).contains(rect(c.x,c.y,d,8.4,5.2)) and all(LineString([s[:2],s[2:]]).distance(rect(c.x,c.y,d,8.4,5.2))>1 for s in b.STUB[f]):put('Rug',c.x,c.y,z+.01,mul(yaw(d),I_))
            # loose pieces
            x0,y0,x1,y1=g.bounds;inn=g.buffer(-.7);hatch=[box(x-2.2,y-2.2,x+2.2,y+2.2) for p,q,x,y in b.HATCH if f in(p,q)];used=[]
            well=Point(b.CX,b.CY).buffer(13.2) if k=='round' else None
            def fits(poly,clear):
                if not inn.contains(poly) or any(poly.intersects(o) for o in placed[f]) or any(poly.intersects(o) for o in hatch) or any(poly.intersects(o) for o in used):return False
                if well is not None and poly.intersects(well):return False
                if any(LineString([s[:2],s[2:]]).distance(poly)<.6 for s in b.STUB[f]):return False
                return not clear or all(poly.distance(l)>4 for l in doors[f]+softs[f])
            nbig=0 if k=='cave' or not K_['big'] else 1 if g.area<330 else 2 if g.area<600 else 3 if g.area<900 else 4
            for i in range(nbig):
                what=K_['big'][i%len(K_['big'])]
                for _ in range(70):
                    a,e,L,u,nn=R.choice(es) if es else(None,)*5
                    if a is None:break
                    s=R.uniform(1,max(1.1,L-1));wd,dp,h={'Armchair':(2.9,2.6,3),'FileCabinet':(1.6,2,4.2),'Chair':(1.8,1.9,3.4),'Stool':(1.4,1.4,2.1),'Sofa':(6.4,2.75,2.9),'Plant':(1.7,1.7,2),'FloorLamp':(1.6,1.6,5)}[what];k_=COVER/h if what in('Armchair','Sofa','FileCabinet') else 1;d=dp/2+.25;x,y=a[0]+u[0]*s+nn[0]*d,a[1]+u[1]*s+nn[1]*d;fp=rect(x,y,nn,wd,dp)
                    if not fits(fp,True) or any(fp.distance(l)<1 for l in wins[f]):continue
                    # always leave a man's width past it
                    if not g.buffer(-.3).contains(rect(x+nn[0]*(dp/2+2.2),y+nn[1]*(dp/2+2.2),nn,wd,4.2)) or any(rect(x+nn[0]*(dp/2+2),y+nn[1]*(dp/2+2),nn,wd,3.8).intersects(o) for o in placed[f]):continue
                    M=yaw(nn)
                    i_=body(f,what,fp.buffer(-.15 if what!='FloorLamp' else -.45,join_style=2),z,h*k_);put(what,x,y,z,M,(1,k_,1),part=i_)
                    if what=='FloorLamp':b.bx(f'Hero/{i_}','Lamp',x-.25,y-.25,x+.25,y+.25,z+4.9,z+5.4,WARM,'Neon',light=(WARM,.5,16),**deco)
                    used.append(fp.buffer(.3));keep[f].append(fp);placed[f].append(fp);break
    print('loose pieces',sum(count.values()),'cards',len(b.CARDS));return count
