"""Umbra's original mood, after Mark (Dec 25) said the graphics pass lost it: black stone, cold dusk, warm lamps, shiny brass and
the red eclipse. Runs after art.dress and only touches the outside and the Telescope Deck. Has its own dice, so no other room changes."""
import math,random
from shapely.geometry import Point,LineString,Polygon
from shapely.ops import unary_union
from art import yaw
R=random.Random(77);I3=((1,0,0),(0,1,0),(0,0,1))
STONE=((132,142,168),'Slate');BLACK=((84,90,110),'Slate');DSTONE=((102,106,122),'Slate');AMBER=(255,186,104);RED=(255,58,34);LAMP=(255,178,92);TEAL=(70,190,178)
def openings(b,f):
    o=[]
    for d in b.D[f]+b.W[f]:
        x,y,a,w=d;o.append(LineString([(x,y-w/2),(x,y+w/2)] if a=='v' else [(x-w/2,y),(x+w/2,y)]))
    return o+[LineString([s[:2],s[2:]]) for s in b.SOFT[f]]
def foot(p,b):
    """plan outline of an upright block"""
    R,s=p['R'],p['size'];return [(p['pos'][0]+R[0][0]*i*s[0]/2+R[0][2]*j*s[2]/2+b.CX,b.CY-(p['pos'][2]+R[2][0]*i*s[0]/2+R[2][2]*j*s[2]/2)) for i,j in((-1,-1),(1,-1),(1,1),(-1,1))]
def walls(poly):
    """edges of an outline: start, end, length, direction, outward normal"""
    for g in getattr(poly,'geoms',[poly]):
        c=list(g.simplify(.05).exterior.coords)
        if not g.exterior.is_ccw:c=c[::-1]
        for a,e in zip(c,c[1:]):
            L=math.dist(a,e)
            if L>.5:u=((e[0]-a[0])/L,(e[1]-a[1])/L);yield a,e,L,u,(u[1],-u[0])
def dress(b):
    P=b.parts;H=b.HERO;wpos=b.wpos;deco=dict(CanCollide=False,CastShadow=False);CX,CY=b.CX,b.CY;n_={}
    rad=lambda q:math.hypot(q[0],q[2])
    def hero(name,x,y,z,M=I3,scale=(1,1,1),id=None):H.append(dict(name=name,id=id,pos=wpos(x,y,z),R=M,scale=scale));n_[name]=n_.get(name,0)+1
    def glow(fold,x,y,z,col,br,rg,kind='light'):b.bx(fold,'LampLight',x-.1,y-.1,x+.1,y+.1,z-.1,z+.1,col,'SmoothPlastic',Transparency=1,**{kind:(col,br,rg)},**deco)
    house=unary_union([g for f in('1F','2F') for n,k,g in b.RM[f] if k!='out'])
    def spill(x,y,z,nn,col,br,rg):
        """window light thrown out and down, so none of it soaks back through the wall into the room"""
        if house.intersects(LineString([(x+nn[0],y+nn[1]),(x+nn[0]*13,y+nn[1]*13)]).buffer(5,cap_style=2)):return # a wing opposite would let it through
        d=(nn[0]*.64,-.77,-nn[1]*.64);X=(-nn[1],0,-nn[0]);Z=tuple(-q for q in d);Y=(Z[1]*X[2]-Z[2]*X[1],Z[2]*X[0]-Z[0]*X[2],Z[0]*X[1]-Z[1]*X[0])
        b.add('Outside/Glow','LampLight',wpos(x,y,z),(.2,.2,.2),col,'SmoothPlastic',R=b.cols(X,Y,Z),Transparency=1,wash=(col,br,rg,96),**deco)
    out=lambda x,y,nn,d:(x+nn[0]*d,y+nn[1]*d)
    # ================================================================ outside
    gone={'GroundLamp','GroundLampGlow','Spire','SpireTip'};P[:]=[p for p in P if p['name'] not in gone]
    for p in P:
        if p['name'] in('Cladding','Plinth','Buttress','GatePost','Parapet'):p['color'],p['mat']=(STONE if p['name'] in('Cladding','Parapet') else BLACK)
        elif p['name']=='Ground':p['color']=(84,82,96)
        elif p['name'] in('RoofCornice','ButtressCap'):p['color']=BLACK[0]
        elif p['name']=='LampHead':p['color']=(255,150,92)
        elif p['name']=='Road':p['color']=(170,176,200)
        elif p['name']=='DomePanel':p['color'],p['mat']=(44,49,56),'Slate'
        elif p['name']=='DomeRib':p['color']=(150,104,48)
    terr=unary_union([g for f in('1F','2F') for n,k,g in b.RM[f] if k=='out']).buffer(1.2);op={f:openings(b,f) for f in('1F','2F')}
    for poly,f in((b.f1o,'1F'),(b.indoor2,'2F')):
        z=b.FY[f];roof=z+10
        for a,e,L,u,nn in walls(poly):
            m=max(1,round(L/11));mid=Point(out((a[0]+e[0])/2,(a[1]+e[1])/2,nn,.6))
            top=f=='2F' or not(b.indoor2.buffer(.4).contains(Point((a[0]+e[0])/2,(a[1]+e[1])/2)) or terr.contains(mid))
            if top:b.strip('Roof','RoofParapet',a,e,.8,roof-.2 if f=='1F' else roof+.6,roof+1.7,*BLACK,**deco)
            for i in range(m+(L>4)):
                q=(a[0]+u[0]*L*i/m,a[1]+u[1]*L*i/m)
                if top and i<m and(i or L>3):hero('RoofSpire',*q,roof-.4,yaw(nn),(.9,.9,.9))
            # blind lancet windows between the buttresses; they glow but nobody can see or climb through them
            for i in range(m):
                s=L*(i+.5)/m;q=Point(a[0]+u[0]*s,a[1]+u[1]*s)
                if L/m<5.5 or any(q.distance(l)<2.6 for l in op[f]):continue
                if f=='1F' and b.indoor2.contains(Point(out(q.x,q.y,nn,2))):continue
                t=R.random();nm='LancetAmber' if t<.42 else 'LancetRed' if t<.68 else 'LancetDark' if t<.86 else None
                if not nm:continue
                x,y=out(q.x,q.y,nn,.16);hero(nm,x,y,z+2.7,yaw(nn),(1.45,1.12,1))
                if nm!='LancetDark':spill(*out(q.x,q.y,nn,.5),z+5,nn,AMBER if nm=='LancetAmber' else RED,2.2 if nm=='LancetAmber' else 3,20 if z else 16)
        # the real windows spill lamplight too
        inside=unary_union([g for n,k,g in b.RM[f] if k!='out']).buffer(.6)
        for i,(x,y,ax,w) in enumerate(b.W[f]):
            for sg in(1,-1):
                nn=(0,sg) if ax=='h' else(sg,0)
                if not inside.contains(Point(out(x,y,nn,2))):spill(*out(x,y,nn,.8),z+5,nn,RED if i%4==1 else AMBER,2.2,20 if z else 16)
    for p in P:
        if p['name']=='Glass':p['mat']='SmoothPlastic';p['color']=(214,150,84);p['k'].update(Transparency=.74,Reflectance=.06,CastShadow=False)
    # plastered house walls that face the open air (porch, terraces) get the same stone
    indoor={f:unary_union([g for n,k,g in b.RM[f] if k!='out']).buffer(.3) for f in('1F','2F')};clad={f:unary_union([Polygon(foot(p,b)) for p in P if p['name']=='Cladding' and b.FY[f]<p['pos'][1]<b.FY[f]+10]).buffer(.3) for f in indoor}
    for p in [p for p in P if p['name'] in('Wall','DoorHeader','WindowHeader','WindowSill') and p['folder'] in('1F/Walls','2F/Walls') and p['shape']=='Block']:
        f=p['folder'][:2];o=foot(p,b);sides=[(o[i],o[(i+1)%4]) for i in range(4)];sides.sort(key=lambda s:-math.dist(*s));c=(p['pos'][0]+CX,CY-p['pos'][2])
        for a,e in sides[:2]:
            m=((a[0]+e[0])/2,(a[1]+e[1])/2);t=math.dist(m,c);nn=((m[0]-c[0])/t,(m[1]-c[1])/t);q=[Point(out(a[0]+(e[0]-a[0])*s,a[1]+(e[1]-a[1])*s,nn,.75)) for s in(.1,.5,.9)]
            if any(indoor[f].contains(v) for v in q) or clad[f].contains(q[1]):continue
            y,h=p['pos'][1],p['size'][1]/2;b.strip('Facade','PorchStone',out(*a,nn,.06),out(*e,nn,.06),.12,y-h,y+h,*STONE,**deco);n_['PorchStone']=n_.get('PorchStone',0)+1
    # doors: a lantern on each side of every way in
    solid=unary_union([g for n,k,g in b.RM['1F'] if k!='out'])
    for x,y,ax,w in b.D['1F']:
        for sg in(1,-1):
            nn=(0,sg) if ax=='h' else(sg,0);u=(1,0) if ax=='h' else(0,1)
            if solid.buffer(.6).contains(Point(out(x,y,nn,2))):continue
            for s in(-1,1):
                q=out(x+u[0]*s*(w/2+1.2),y+u[1]*s*(w/2+1.2),nn,1.7);hero('Lantern',*q,5.6,yaw(nn))
            glow('Outside/Glow',*out(x,y,nn,3),6,LAMP,1.1,18)
    # lanterns on the gate and along the fence
    for x in(84,102,63,123,43.5,142.5):
        big=x in(84,102)
        if not big:b.bx('Scenery','GatePost',x-.9,-20.9,x+.9,-19.1,0,6.4,*BLACK);
        hero('PostLantern',x,-20,9.8 if big else 6.4,scale=(1.35,1.35,1.35) if big else(1,1,1));glow('Outside/Glow',x,-20,12.6 if big else 8,LAMP,1.3,26)
    P[:]=[p for p in P if p['name']!='GateSpire']
    # the fence runs on to the outer piers
    for sg,x0 in((-1,43.5),(1,142.5)):pass
    # old bare trees frame the way in
    keep=unary_union([b.f1.buffer(9),b.TR.buffer(8),b.RAV.buffer(6)]+[Point(p).buffer(13) for p in b.SPAWN.values()]+[LineString([(93,-140),(93,12)]).buffer(10)]+[Polygon([(q[0],q[1]),(q[2],q[1]),(q[2],q[3]),(q[0],q[3])]).buffer(4) for q in b.OUTC]);spots=[(76,-62),(111,-48),(70,-34),(118,-92),(50,-70),(136,-30),(20,-40),(168,-20),(-30,120),(-20,190),(40,200),(110,190),(-45,40),(160,190)]
    for i,(x,y) in enumerate(spots):
        if keep.contains(Point(x,y)):print('tree in the way',x,y);continue
        k=R.uniform(1.15,1.6);t=R.uniform(0,6.28);b.cyl(f'Hero/DeadTree{i}','Trunk',wpos(x,y,4),(0,1,0),9,.7*k,(30,25,25),'Wood');hero('DeadTreeA' if i%2 else 'DeadTreeB',x,y,0,((math.cos(t),0,math.sin(t)),(0,1,0),(-math.sin(t),0,math.cos(t))),(k,k,k),f'DeadTree{i}')
        # Wind-swept crowns and low copper bracken along the existing tree line.
        for j in range(23):
            a=t+j*2.4
            crown=j<14
            r=(1.4+j%4*.51)*k if crown else 2+j%4
            h=(8+j%5*.84)*k if crown else .45
            w=(3+j%3*.67)*k if crown else 1.7+j%3*.54
            c=[(33,57,52),(45,74,62),(61,83,64),(79,92,65)][j%4] if crown else [(116,75,46),(74,85,52),(63,71,49)][j%3]
            b.add('Outside/Grove','Leaves',wpos(x+r*math.cos(a),y+r*math.sin(a),h),(w,w*.72,w*.93),c,'Ground',shape='Ball',**deco)
    # the eclipse catches the dome and the roofs behind it
    d=b.EDIR
    for s in(-20,20):glow('Outside/Glow',CX+d[0]*30-d[2]*s,CY-d[2]*30-d[0]*s,30,RED,1.6,30)
    # ================================================================ Telescope Deck
    deck=next(g for n,k,g in b.RM['2F'] if n=='Telescope Deck');z=10;face=deck.buffer(-.5,join_style=2)
    ondeck=lambda q,r:rad(q)<r and 9.5<q[1]<20
    P[:]=[p for p in P if not(p['folder']=='2F/Trim' and p['name'] in('Wainscot','WainscotCap','Cornice','Banner','BannerDisc','BannerMoon','BannerRod') and ondeck(p['pos'],22.35))]
    drop={'Plant','Sofa','FloorLamp','Armchair','Chair','Stool','Sconce','FrameBlank'};dead={h['id'] for h in H if ondeck(h['pos'],22.4) and h['name'] in drop}
    H[:]=[h for h in H if not(ondeck(h['pos'],22.4) and h['name'] in drop)];b.CARDS[:]=[c for c in b.CARDS if not ondeck(c['pos'],22.4)]
    P[:]=[p for p in P if not(p['folder'].startswith('Hero/') and p['folder'][5:] in dead) and not(p['name']=='LampLight' and rad(p['pos'])<22.4 and 9.5<p['pos'][1]<27 and p['folder']=='2F/Lamps')]
    lines=openings(b,'2F');c=list(face.exterior.coords);c=c if face.exterior.is_ccw else c[::-1];nshelf=0;side=[]
    for a,e in zip(c,c[1:]):
        L=math.dist(a,e);u=((e[0]-a[0])/L,(e[1]-a[1])/L);nn=(-u[1],u[0]);iv=[(-.25,L+.25,0)]
        for l in lines:
            t=[((x-a[0])*u[0]+(y-a[1])*u[1],(x-a[0])*nn[0]+(y-a[1])*nn[1]) for x,y in l.coords]
            if max(abs(t[0][1]),abs(t[1][1]))>1.2:continue
            s0,s1=min(t[0][0],t[1][0])-.36,max(t[0][0],t[1][0])+.36;soft=any(l.distance(LineString([s[:2],s[2:]]))<.01 for s in b.SOFT['2F'])
            iv=[q for p0,p1,_ in iv for q in((p0,min(p1,s0),0),(max(p0,s1),p1,0)) if q[1]-q[0]>.05]
            if not soft:side.append((a,u,nn,s0,s1))
        pt=lambda s,d:(a[0]+u[0]*s+nn[0]*d,a[1]+u[1]*s+nn[1]*d)
        for s0,s1,_ in iv:b.strip('2F/Trim','DeckStone',pt(s0,.06),pt(s1,.06),.12,z,z+9,*DSTONE,**deco)
        # a black pier in every corner
        q=(a[0],a[1]);v=(CX-q[0],CY-q[1]);m=math.hypot(*v);v=(v[0]/m,v[1]/m);w=(-v[1],v[0]);ce=(q[0]+v[0]*.25,q[1]+v[1]*.25)
        if all(Point(ce).distance(l)>1.1 for l in lines):
            b.cyl('2F/Trim','DeckColumn',wpos(*ce,z+4.8),(0,1,0),9.6,.85,(27,28,33),'Slate',**deco) # round, since flat sides seen edge-on glint as white lines in Studio
            q=(q[0]+v[0]*1.55,q[1]+v[1]*1.55);hero('Lantern',*q,z+6.2,yaw(v));glow('2F/Lamps',*(q[0]+v[0]*.9,q[1]+v[1]*.9),z+6.2,LAMP,.95,15,'glow')
        # bookcases on the blank walls
        free=max(iv,key=lambda q:q[1]-q[0]) if iv else(0,0,0);mid=(free[0]+free[1])/2;fp=Polygon([pt(mid-4,0),pt(mid+4,0),pt(mid+4,1.5),pt(mid-4,1.5)])
        if free[1]-free[0]>9.6 and nshelf<4 and not any(rad(p['pos'])<22.4 and 10<p['pos'][1]<18 and p['k'].get('CanCollide',True) and p['folder'].startswith('Hero/') and fp.distance(Point(p['pos'][0]+CX,CY-p['pos'][2]))<3 for p in P):
            nshelf+=1;q=pt(mid,.75);b.strip(f'Hero/DeckShelf{nshelf}','Bookcase',pt(mid-4,.75),pt(mid+4,.75),1.2,z,z+7.6,(40,28,22),'Wood');hero('DeckShelfA' if nshelf%2 else 'DeckShelfB',*q,z,yaw(nn),id=f'DeckShelf{nshelf}')
    for a,u,nn,s0,s1 in side: # stone over the doors, brass round them
        pt=lambda s,d:(a[0]+u[0]*s+nn[0]*d,a[1]+u[1]*s+nn[1]*d);b.strip('2F/Trim','DeckStone',pt(s0,.06),pt(s1,.06),.12,z+6.9,z+9,*DSTONE,**deco)
    hid=[p for p in P if p['name']=='Rail' and p['folder']=='Stairs' and 10<p['pos'][1]<13.2 and 12<rad(p['pos'])<12.8]
    for p in hid:p['folder']='Hero/DeckRail1'
    hero('DeckRail',CX,CY,z,id='DeckRail1');hero('Collar',CX,CY,z)
    # red eclipse light through the open dome, a cold breath of fill, and a teal glow out of the well
    o=tuple((0,12,0)[i]+d[i]*50 for i in range(3));X=(-d[2],0,d[0]);m=math.hypot(X[0],X[2]);X=tuple(q/m for q in X);Y=(d[1]*X[2]-d[2]*X[1],d[2]*X[0]-d[0]*X[2],d[0]*X[1]-d[1]*X[0])
    b.add('2F/Lamps','EclipseLight',o,(.2,.2,.2),RED,'SmoothPlastic',R=b.cols(X,Y,d),Transparency=1,beam=(RED,4,60,31),**deco)
    for i in range(4):t=math.pi/4+i*math.pi/2;glow('2F/Lamps',CX+15*math.cos(t),CY+15*math.sin(t),z+7.5,(150,168,214),.42,22)
    for i in range(6): # the lanterns catch the underside of the dome
        t=.3+i*math.pi/3;glow('2F/Lamps',CX+16*math.cos(t),CY+16*math.sin(t),z+13.5,(206,150,104) if i%2 else (120,140,170),.7,17)
    for i in range(3):t=.5+i*2*math.pi/3;glow('1F/Lamps',CX+8.6*math.cos(t),CY+8.6*math.sin(t),7.4,TEAL,1.0,13)
    print('aura',n_,'deck shelves',nshelf)
