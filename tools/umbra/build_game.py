"""Umbra Observatory as the game loads it: python3 build_game.py OUT.rbxmx (then `rojo build` it to .rbxm, see the end).
Runs build_place.py with a few numbers changed so Testing map 1's mechanics fit (window and hatch sizes), then moves everything that
can change during a round into its own model, MechanicsRange, with the attributes and tags the game's scripts look for:
  SoftPanel / SoftFloor / Hatch / Reinforceable / Glass / DoorSlot / UnderWindow   Destruction, MechanicsServer
  BombSite, BombSpot, AttackSpawn, DefendSpawn                                      MatchMap
  Cameras (folder)                                                                  GadgetServer
UmbraObservatory keeps the rest: it's put in the world once and never touched again."""
import sys,os,re,struct,base64,math,types,random
here=os.path.dirname(os.path.abspath(__file__));sys.path.insert(0,here)
import tempfile
src=open(here+'/build_place.py').read().replace('/tmp/u',tempfile.mkdtemp(prefix='umbra-').replace(os.sep,'/'))
def sw(s,a,b,n=1):
    assert s.count(a)==n,(s.count(a),a);return s.replace(a,b)
OPEN,TOP,HATCH_=3.4,6.6,2.3 # window opening and top, half a hatch: MechanicsServer's fitWindows / fitFloors
src=sw(src,"SILL=2.4 #",f"W={{f:[(x,y,a,{OPEN}) for x,y,a,w in v] for f,v in W.items()}}\nSILL=2.4 #")
src=sw(src,"solid(s,e,z+7,z+h,col,mat,'WindowHeader')",f"solid(s,e,z+{TOP},z+h,col,mat,'WindowHeader')")
src=sw(src,"P_(s),P_(e),.2,z+SILL,z+7,",f"P_(s),P_(e),.2,z+SILL,z+{TOP},")
src=sw(src,"box(x-2,y-2,x+2,y+2) for x,y in hsq",f"box(x-{HATCH_},y-{HATCH_},x+{HATCH_},y+{HATCH_}) for x,y in hsq")
src=sw(src,"'Hatch',x-2,y-2,x+2,y+2,z-.7,z+.06,",f"'Hatch',x-{HATCH_},y-{HATCH_},x+{HATCH_},y+{HATCH_},z-1,z,")
src=sw(src,"flat(f'{f}/Floor','SoftFloor',soft,z-1,z,(92,72,54),'WoodPlanks')","GAME.softfloor(globals(),f,soft,z)")
src=sw(src,"# ================================================================ XML","GAME.fit(globals())\n# ================================================================ XML")
src=sw(src,"    if cls=='Part':pr+=tk('shape'","    pr+=GAME.extra(p)\n    if cls=='Part':pr+=tk('shape'")
src=sw(src,"    if at:\n","    if False:\n")
src=sw(src,"mapm=item('Model',st('Name','UmbraObservatory'),''.join(fold(a,b) for a,b in tree.items())+mp)",
 "mapm=GAME.models(globals())")
src=src[:src.index("pts=[('Cliff Road'")] # no playtest helpers, place file or live folder

artsrc=open(here+'/art.py').read()
artsrc=sw(artsrc,"-.64,.64,b.SILL-.2,7.2,IRON)",f"-.55,.55,b.SILL-.2,{TOP+.2:.2f},IRON)")
artsrc=sw(artsrc,"((b.SILL-.2,b.SILL+.03),(6.95,7.22)):F.box('WindowFrame',-.3,w+.3,-.7,.7,",f"((b.SILL-.2,b.SILL+.03),({TOP-.05:.2f},{TOP+.22:.2f})):F.box('WindowFrame',-.3,w+.3,-.6,.6,")
artsrc=sw(artsrc,"            for i in range(1,3):F.box('Mullion',w*i/3-.07,w*i/3+.07,-.16,.16,b.SILL,7,IRON)\n            F.box('Mullion',0,w,-.16,.16,5.5,5.64,IRON)\n","") # bars would stay when the glass goes
artsrc=sw(artsrc,"[(l,7.2,9) for l in wins[f]]",f"[(l,{TOP+.2:.2f},9) for l in wins[f]]")
m=types.ModuleType('art');m.__file__=here+'/art.py';sys.modules['art']=m;exec(compile(artsrc,m.__file__,'exec'),m.__dict__)

SITES=[('2F',"CONTROL ROOM / SIGNAL ROOM",'Control Room','Signal Room'),('2F',"DIRECTOR'S OFFICE / CHART ROOM","Director's Office",'Chart Room'),
 ('1F','OPTICS LAB / MIRROR WORKSHOP','Optics Lab','Mirror Workshop'),('B1','BOILER ROOM / CISTERN','Boiler Room','Cistern')]
CAMS=[('1F','Lobby'),('1F','West Hall'),('1F','East Hall'),('2F','West Landing'),('2F','East Landing'),('B1','East Tunnel'),('B1','West Tunnel')]
RANGE='Range'
def softfloor(g,f,soft,z):
    """squares the size of a floor section, then strips for what's left along the edges; only slivers and corners stay solid"""
    from shapely.geometry import box
    parts,flat,bx=g['parts'],g['flat'],g['bx'];col=(92,72,54);S=9
    def tile(a,b,c,d):
        nx,ny=max(1,math.ceil((c-a)/12)),max(1,math.ceil((d-b)/12))
        for i in range(nx):
            for j in range(ny):bx(RANGE+'/Floors','SoftFloor',a+(c-a)*i/nx,b+(d-b)*j/ny,a+(c-a)*(i+1)/nx,b+(d-b)*(j+1)/ny,z-1,z,col,'WoodPlanks',attrs={'SoftFloor':True,'Boards':'X','BoardColor':(72,56,46),'CeilingColor':(50,50,55)})
    for poly in(soft.geoms if hasattr(soft,'geoms') else [soft]):
        if poly.area<.5:continue
        a,b,c,d=poly.bounds;left=poly
        for i in range(math.ceil((c-a)/S)):
            for j in range(math.ceil((d-b)/S)):
                q=box(a+i*S,b+j*S,a+i*S+S,b+j*S+S)
                if poly.buffer(1e-6).contains(q):tile(*q.bounds);left=left.difference(q)
        n=len(parts);flat(f+'/Floor','SoftFloor',left,z-1,z,col,'WoodPlanks')
        rest=parts[n:];del parts[n:]
        for p in rest:
            w,h,t=p['size']
            if p['shape']=='Block' and min(w,t)>=.6:
                x,y=p['pos'][0]+g['CX'],g['CY']-p['pos'][2];tile(x-w/2,y-t/2,x+w/2,y+t/2)
            else:parts.append(p)
def fit(g):
    from shapely.geometry import Point,Polygon,LineString,box
    from shapely.ops import unary_union
    import numpy as np
    parts,FY,RM,CX,CY,wpos,add,cols=(g[k] for k in('parts','FY','RM','CX','CY','wpos','add','cols'))
    I=g['I'];rng=random.Random(5);n=dict(soft=0,door=0,win=0)
    room={(f,nm):q for f in RM for nm,k,q in RM[f]}
    indoors={f:unary_union([q for _,kind,q in RM[f] if kind!='out']) for f in RM}
    def exterior(f,pos,R):
        # Sample both sides along local Z. Roof terraces count as outdoors.
        inside=[s for s in (-1,1) if indoors[f].contains(Point(pos[0]+CX+s*R[0][2],CY-pos[2]-s*R[2][2]))]
        return {'InteriorSide':inside[0]} if len(inside)==1 else {}
    for p in list(parts):
        nm=p['name'];f=p['folder'][:2]
        if nm=='SoftWall': # one reinforcement covers a section this wide at most
            parts.remove(p);w,h,t=p['size'];k=max(1,round(w/8.25));R=np.array(p['R']);n['soft']+=k
            for i in range(k):
                c=np.array(p['pos'])+R@np.array([w*((i+.5)/k-.5),0,0])
                add(RANGE+'/Walls','SoftPanel',tuple(c),(w/k,h,t),(96,97,82) if f!='B1' else (84,86,78),'Plaster',R=p['R'],attrs={'SoftPanel':True,'Reinforceable':True,'PlasterColor':(60,57,54)})
        elif nm=='Hatch':p['folder']=RANGE+'/Floors';p['k']['attrs']={'Hatch':True,'Reinforceable':True}
        elif nm=='Glass':p['folder']=RANGE+'/Windows';p['k']['attrs']={'Glass':True,'WallFace':.72,**exterior(f,p['pos'],p['R'])};n['win']+=1
        elif nm=='WindowSill':p['folder']=RANGE+'/Windows';p['k']['attrs']={'UnderWindow':p['pos'][1]+p['size'][1]/2}
    # Include wide exterior entries, leaving wide interior passages open.
    for f in('B1','1F','2F'):
        for x,y,ax,w in g['D'][f]:
            X=(1,0,0) if ax=='h' else(0,0,-1);Z=(-X[2],0,X[0])
            side=exterior(f,wpos(x,y,FY[f]+3.25),cols(X,(0,1,0),Z))
            if abs(w-4)>.1 and not side:continue
            if any(LineString([s[:2],s[2:]]).distance(Point(x,y))<.3 for s in g['SOFT'][f]):continue
            add(RANGE+'/Doors','DoorSlot',wpos(x,y,FY[f]+3.25),(w,6.5,.3),(255,255,255),'SmoothPlastic',R=cols(X,(0,1,0),Z),attrs={'DoorSlot':True,**side},Transparency=1,CanCollide=False,CanQuery=False,CanTouch=False,CastShadow=False);n['door']+=1
    # ---- what's in the way on each floor, walls included
    def foot(p):
        s=np.array(p['size'])/2;R=np.array(p['R']);c=np.array(p['pos'])
        pts=[c+R@(s*np.array(v)) for v in[(a,b,d) for a in(-1,1) for b in(-1,1) for d in(-1,1)]]
        return Polygon([(q[0]+CX,CY-q[2]) for q in pts]).convex_hull if False else __import__('shapely').MultiPoint([(q[0]+CX,CY-q[2]) for q in pts]).convex_hull,min(q[1] for q in pts),max(q[1] for q in pts)
    B={}
    F=[(foot(p),p) for p in parts if p['k'].get('CanCollide',True)]
    for f,z in FY.items():B[f]=unary_union([q for (q,lo,hi),p in F if lo<z+5 and hi>z+.4])
    ground=unary_union([q for (q,lo,hi),p in F if abs(hi)<.6 or p['name'] in('Ground','Road')])
    def free(f,q,r):return not B[f].intersects(q.buffer(r))
    def rect(f,poly,pt): # the widest box round pt that stays in the room
        inside=poly.buffer(-.45);best=None
        for l in range(1,17):
            for r in range(1,17):
                for d in range(1,17):
                    if best and (l+r)*(d+16)<=best[0]:continue
                    for u in range(16,0,-1):
                        a=(l+r)*(d+u)
                        if best and a<=best[0]:break
                        q=box(pt.x-l,pt.y-d,pt.x+r,pt.y+u)
                        if inside.contains(q):best=(a,q);break
        return best[1]
    out=lambda fold,nm,x,y,z,size,yaw,attrs,tags:add(RANGE+'/'+fold,nm,wpos(x,y,z),size,(255,90,60),'SmoothPlastic',R=cols(yaw,(0,1,0),(-yaw[2],0,yaw[0])),attrs=attrs,tags=tags,Transparency=1,CanCollide=False,CanQuery=False,CanTouch=False,CastShadow=False)
    def facing(dx,dy): # local X for a part whose front (-Z) looks along (dx,dy) on the plan
        L=math.hypot(dx,dy);fx,fz=dx/L,-dy/L;return(-fz,0,fx)
    for sid,(f,title,ra,rb) in enumerate(SITES,1):
        z=FY[f];polys=[room[f,ra],room[f,rb]];bombs=[]
        for lab,poly,nm in zip('AB',polys,(ra,rb)):
            # Mark, Dec 26: a bomb stands with its back to a solid wall or a piece of one, never out in the open
            cand=[];HALF=1.52;gone=[LineString([s[:2],s[2:]]) for s in g['SOFT'][f]]+[LineString([(x,y-w/2),(x,y+w/2)] if ax=='v' else [(x-w/2,y),(x+w/2,y)]) for x,y,ax,w in g['D'][f]+g['W'][f]]
            hat=[box(x-HATCH_,y-HATCH_,x+HATCH_,y+HATCH_) for fa,fb,x,y in g['HATCH'] if f in(fa,fb)]
            sides=list(zip(poly.exterior.coords,poly.exterior.coords[1:]))+[(s[:2],s[2:]) for s in g['STUB'][f]]
            for p_,q_ in sides:
                L=math.dist(p_,q_)
                if L<2*HALF+.4:continue
                u=((q_[0]-p_[0])/L,(q_[1]-p_[1])/L)
                for nn in((-u[1],u[0]),(u[1],-u[0])):
                    at=lambda s,d:(p_[0]+u[0]*s+nn[0]*d,p_[1]+u[1]*s+nn[1]*d);s=HALF+.2
                    while s<=L-HALF-.2:
                        q=Point(at(s,.5+.3+HALF));body=Polygon([at(s-HALF,.8),at(s+HALF,.8),at(s+HALF,.8+2*HALF),at(s-HALF,.8+2*HALF)]);front=Polygon([at(s-HALF,3.9),at(s+HALF,3.9),at(s+HALF,8.4),at(s-HALF,8.4)]);back=LineString([at(s-HALF,0),at(s+HALF,0)]);s+=.5
                        if not poly.buffer(-.4).contains(body) or not poly.contains(front) or B[f].intersects(body) or B[f].intersects(front):continue
                        if any(back.distance(l)<.4 for l in gone) or any(body.intersects(h) for h in hat):continue
                        doors=min(math.dist((q.x,q.y),dd[:2]) for dd in g['D'][f]);cand.append((min(doors,9)-.05*q.distance(poly.centroid)-.05*q.distance(polys[lab=='A'].centroid),q.x,q.y,nn))
            _,qx,qy,nn=max(cand,key=lambda t:t[0]);q=Point(qx,qy);bombs.append(q);r=rect(f,poly,q);x0,y0,x1,y1=r.bounds
            out('Sites','BombZone',(x0+x1)/2,(y0+y1)/2,z+4.5,(x1-x0,9,y1-y0),(1,0,0),{'Site':sid,'Label':lab,'SiteName':title,'Room':nm.upper()},['BombSite'])
            dx,dy=nn
            out('Sites','BombSpot',q.x,q.y,z+.5,(3,1,3),facing(dx,dy),{'Site':sid,'Label':lab},['BombSpot'])
            print(title,lab,nm,'bomb',round(q.x,1),round(q.y,1),'zone',[round(v) for v in r.bounds])
        # five places to start, spread over both rooms, looking at the nearest way in
        got=[]
        for want,poly,bomb in((3,polys[0],bombs[0]),(2,polys[1],bombs[1])):
            a,b,c,d=poly.bounds;C_=[Point(a+(c-a)*i/40,b+(d-b)*j/40) for i in range(41) for j in range(41)];C_=[q for q in C_ if poly.buffer(-2).contains(q) and free(f,q,1.7) and q.distance(bomb)>4.5]
            for _ in range(want):
                q=max(C_,key=lambda q:min([10]+[q.distance(o) for o in got])-.03*q.distance(bomb));got.append(q)
                dr=min(g['D'][f],key=lambda dd:math.dist(dd[:2],(q.x,q.y)));out('Spawns','DefendSpawn',q.x,q.y,z+.5,(2,1,2),facing(dr[0]-q.x,dr[1]-q.y),{'Site':sid},['DefendSpawn'])
    # attackers: five side by side at each way in from outside, facing the house
    for nm,(x,y) in g['SPAWN'].items():
        z={'Old Jetty':-10}.get(nm,0);dx,dy=CX-x,CY-y;L=math.hypot(dx,dy);dx/=L;dy/=L
        def level(q): # the highest thing to stand on there
            t=[hi for (s,lo,hi),p in F if hi<z+1 and s.contains(q)];return max(t) if t else None
        near=[]
        for i in range(-14,15):
            for j in range(-10,11):
                q=Point(x+i,y+j);h=level(q)
                if h is not None and abs(h-z)<1.2 and not B['B1' if z<0 else '1F'].intersects(q.buffer(1.6)):near.append((q,h))
        got=[]
        for _ in range(5):
            q,h=max(near,key=lambda t:min([4]+[t[0].distance(o) for o,_ in got])-.08*t[0].distance(Point(x,y)));got.append((q,h))
            out('Spawns','AttackSpawn',q.x,q.y,h+.5,(2,1,2),facing(dx,dy),{'Spawn':nm},['AttackSpawn'])
        print(nm,[(round(q.x),round(q.y),round(h,1)) for q,h in got])
    # wall cameras: high in the corner that sees the most of a hall
    walls=[(foot(p)[0],p) for p in parts if p['name'] in('Wall','StubWall')]
    for f,nm in CAMS:
        poly=room[f,nm].simplify(.05);co=list(poly.exterior.coords);best=None;R_=poly.buffer(-.3);z=FY[f]
        for a,b in zip(co,co[1:]):
            L=math.dist(a,b)
            if L<4:continue
            u=((b[0]-a[0])/L,(b[1]-a[1])/L)
            for nn in((-u[1],u[0]),(u[1],-u[0])):
                for t in(2,L/2,L-2):
                    x,y=a[0]+u[0]*t+nn[0]*.5,a[1]+u[1]*t+nn[1]*.5;q=Point(x+nn[0]*.6,y+nn[1]*.6)
                    if not poly.contains(q) or not any(s.buffer(.1).contains(Point(x-nn[0]*.4,y-nn[1]*.4)) for s,p in walls if p['folder'].startswith(f)):continue
                    seen=[v for v in[(x+math.cos(k/24*math.tau)*r,y+math.sin(k/24*math.tau)*r) for k in range(24) for r in range(4,44,4)] if poly.contains(Point(v)) and R_.contains(LineString([(q.x,q.y),v]))]
                    if seen and (best is None or len(seen)>best[0]):
                        tx=sum(v[0] for v in seen)/len(seen);ty=sum(v[1] for v in seen)/len(seen);best=(len(seen),x,y,nn,tx,ty)
        _,x,y,nn,tx,ty=best
        out('Cameras','Camera',x,y,z+8,(.5,.5,.5),facing(*nn),{'Label':nm.upper(),'Target':wpos(tx,ty,z+2.5),'Order':len(CAMS)},[])
    # over the three ways in from outside, on the house itself
    steel=(64,74,75); ivory=(202,201,187); gold=(224,155,55)
    for nm,(x,y) in g['SPAWN'].items():
        z=-10 if nm=='Old Jetty' else 0
        X=facing(CX-x,CY-y); Z=(-X[2],0,X[0]); Y=(0,1,0)
        def localpos(u,h,d):return wpos(x+X[0]*u-Z[0]*d,y-X[2]*u+Z[2]*d,z+h)
        def detail(name,u,h,d,size,col,mat='Metal',pole=False,solid=True):
            add('Approaches',name,localpos(u,h,d),size,col,mat,R=cols(Y,Z,X) if pole else cols(X,Y,Z),
                shape='Cylinder' if pole else 'Block',CanCollide=solid,CanQuery=solid,CanTouch=False)
        # Retaining wall with staggered returns and two open flanks.
        detail('Breakwater',0,5,12,(32,18,2),(109,110,102),'Concrete')
        detail('Cap',0,14.15,12,(32.4,.3,2.4),steel)
        for u in (-15,-8,0,8,15):
            detail('Pier',u,5,12,(.8,18,2.6),steel)
            detail('Reflector',u,4,10.65,(.7,.25,.1),gold)
        for sign in (-1,1):
            detail('Return',sign*15,4,6,(2,18,12),(102,103,98),'Concrete')
            detail('Sconce',sign*12,6,10.81,(1.3,.52,.32),steel)
            detail('Beacon',sign*12,5.8,10.64,(1,.16,.18),(255,194,114),'Neon')
            parts[-1]['k']['light']=((255,184,101),.74,12)
            detail('PineTub',sign*14,1,14.7,(3.2,2,3.2),steel)
            # Offset a second wall beyond the exit so the player can peek in stages.
            detail('Wing',sign*21,3,7,(9,12,2), (81,88,86),'Concrete')
            detail('WingCap',sign*21,9.15,7,(9.3,.3,2.3),steel)
            detail('WingStripe',sign*21,5,5.95,(9,.32,.12),gold)
            rng=random.Random(905+sign+int(x))
            def leaf(u,h,d,r,c):
                add('Approaches','Canopy',localpos(u,h,d),(r,r*.79,r*.94),c,'Ground',
                    shape='Ball',CanCollide=False,CanQuery=False,CanTouch=False)
            for u,d,height in [(14,15,15),(21,10,11),(24,10,15)]:
                detail('Trunk',sign*u,height*.44,d,(height*.9,.56,.56),(73,55,45),'Wood',pole=True)
                for j in range(18):
                    a=j*2.4
                    r=(1-j/22)*2.4
                    leaf(sign*u+r*math.sin(a),height*(.45+j*.032),d+r*math.cos(a),
                         r*1.32+1.35,rng.choice([(29,55,50),(40,74,61),(53,86,65),(65,96,71)]))
            detail('Planter',sign*7,.55,14,(12,1.4,2),steel)
            for j in range(24):
                leaf(sign*(1.8+j*.48),rng.uniform(1.3,2.1),rng.uniform(13.6,14.7),
                     rng.uniform(1.4,2.8),rng.choice([(53,81,63),(87,107,63),(109,78,57),(67,92,70)]))
        detail('Post',-10,9.6,17,(21.4,.42,.42),ivory,pole=True)
        detail('Foot',-10,.5,17,(4,.85,.85),steel,pole=True)
        detail('Collar',-10,19.2,17,(.85,.57,.57),ivory,pole=True)
        px,h,pz=localpos(-10,19.2,17.29)
        out('Cameras','Camera',px+CX,CY-pz,h,(.5,.5,.5),X,{'Label':'OUTSIDE '+nm.upper(),'Target':localpos(0,3,42)},[])
    def lane(name,x,y,z,size,c=steel,mat='Metal'):
        add('Ballistics',name,(600+x,y,z),size,c,mat)
    for y in (-.5,14.5):lane('Slab',0,y,-48,(42,1,118),(100,101,97),'Concrete')
    for x in (-20,20):lane('Baffle',x,7,-48,(1,14,118))
    for z in (10,-106):lane('Stop',0,7,z,(41,14,2))
    for i in range(5):
        x=-14+7*i
        lane('Stripe',x,.015,-48,(.12,.03,110),gold)
        for z in range(0,-101,-10):
            lane('Tick',x,.02,z,(1,.04,.12),ivory)
    for z in range(5,-105,-10):
        lane('Light',0,13.9,z,(31,.15,.45),ivory,'Neon')
        parts[-1]['k']['light']=((219,232,255),1.7,24)
        for x in (-19,19):lane('Rib',x,7,z,(1,14,.55),(42,47,51))
    print('game parts',n,'soft floors',sum(p['name']=='SoftFloor' and p['folder'].startswith(RANGE) for p in parts),'left solid',sum(p['name']=='SoftFloor' and not p['folder'].startswith(RANGE) for p in parts))
def extra(p):
    o='';k=p['k'];a=k.get('attrs')
    if a:
        b=struct.pack('<I',len(a));s=lambda t:struct.pack('<I',len(t.encode()))+t.encode()
        for n,v in sorted(a.items()):
            b+=s(n)
            if isinstance(v,bool):b+=b'\x03'+bytes([v])
            elif isinstance(v,(int,float)):b+=b'\x06'+struct.pack('<d',v)
            elif isinstance(v,str):b+=b'\x02'+s(v)
            elif n.endswith('Color'):b+=b'\x0f'+struct.pack('<3f',*(c/255 for c in v))
            else:b+=b'\x11'+struct.pack('<3f',*v)
        o+='<BinaryString name="AttributesSerialize">'+base64.b64encode(b).decode()+'</BinaryString>'
    if k.get('tags'):o+='<BinaryString name="Tags">'+base64.b64encode('\0'.join(k['tags']).encode()).decode()+'</BinaryString>'
    if 'CanQuery' in k:o+=''.join(f'<bool name="{n}">false</bool>' for n in('CanQuery','CanTouch'))
    return o
def rooms(g):
    o='-- Room outlines, for the room name on the HUD. {name, floor height, {x1, z1, x2, z2, ...}}\nlocal ROOMS = {\n'
    for f in g['FS']:
        for n,k,q in g['RM'][f]:o+='\t{"%s", %d, {%s}},\n'%(n.upper(),g['FY'][f],', '.join('%.1f, %.1f'%(x-g['CX'],g['CY']-y) for x,y in q.simplify(.05).exterior.coords[:-1]))
    return o+'''}
local M = {}
function M.at(pos)
	for _, r in ipairs(ROOMS) do
		if pos.Y > r[2] - 0.5 and pos.Y < r[2] + 9.5 then
			local poly, hit = r[3], false
			local jx, jz = poly[#poly - 1], poly[#poly]
			for i = 1, #poly, 2 do
				local ix, iz = poly[i], poly[i + 1]
				if (iz > pos.Z) ~= (jz > pos.Z) and pos.X < (jx - ix) * (pos.Z - iz) / (jz - iz) + ix then hit = not hit end
				jx, jz = ix, iz
			end
			if hit then return r[1] end
		end
	end
	return "OUTSIDE"
end
return M
'''
def models(g):
    item,st,fold,module=(g[k] for k in('item','st','fold','module'));tree=g['tree'];r=tree.pop(RANGE)
    return item('Model',st('Name','Umbra'),
        item('Model',st('Name','UmbraObservatory'),''.join(fold(a,b) for a,b in tree.items())+g['mp']+module('Rooms',rooms(g)))
        +item('Model',st('Name','MechanicsRange'),''.join(fold(a,b) for a,b in r.items())))
g={'__file__':here+'/build_place.py','__name__':'umbra','GAME':types.SimpleNamespace(softfloor=softfloor,fit=fit,extra=extra,models=models)}
exec(compile(src,g['__file__'],'exec'),g)
out=sys.argv[1]
open(out,'w').write('<roblox xmlns:xmime="http://www.w3.org/2005/05/xmlmime" version="4">'+g['mapm']+'</roblox>')
print(len(g['parts']),'parts',os.path.getsize(out)//1024,'KB')
# to .rbxm:  echo '{"name":"Umbra","tree":{"$path":"Umbra.rbxmx"}}' > umbra.project.json && rojo build umbra.project.json -o Umbra.rbxm
