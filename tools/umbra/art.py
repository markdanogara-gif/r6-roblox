"""Umbra art pass: trim, furniture, lamps and scenery. dress(b) gets build_place's namespace and only adds parts.
Rule: anything a player could snag on is CanCollide=False, except furniture bodies, which stand where the cover boxes stood
or lie flat against a wall. Soft walls and soft floors are left plain so they stay easy to recognise."""
import math,random
from shapely.geometry import box,Point,LineString,Polygon
from shapely.ops import nearest_points,unary_union
R=random.Random(11)
BRASS=((78,68,50),'Metal');IRON=((32,32,35),'Metal');WALNUT=((66,47,37),'Wood');BLACK=((20,19,22),'SmoothPlastic');CLOTH=((56,29,27),'SmoothPlastic');PAPER=((176,164,138),'SmoothPlastic')
STEEL=((70,76,80),'Metal');TEAL=((90,205,195),'Neon');EMBER=((255,84,40),'Neon');AMBER=((255,170,90),'Neon')
# Mark, Dec 24: dark and gritty like the first realism pass, but clean, and bright enough to play in.
# Dark mahogany, black-stained frames and burgundy upstairs; olive paint and black iron in the working rooms and the basement.
PAINT=((62,67,55),'Wood');TRIM=((36,25,21),'SmoothPlastic');CAP=((36,38,38),'SmoothPlastic');CORNICE=((46,42,40),'SmoothPlastic');TIMBER=('lux','carpet','hall')
# theme: wainscot, floor finish
TH={'lux':(WALNUT,((92,72,54),'WoodPlanks')),'carpet':(WALNUT,((92,72,54),'WoodPlanks')),'hall':(WALNUT,((84,82,78),'Marble')),'lab':(PAINT,((84,82,78),'Marble')),
    'util':(PAINT,((98,98,96),'Concrete')),'stone':(PAINT,None)}
THEME={'Lobby':'hall','Dining Hall':'lux','Archive':'carpet','Porter':'lux','Cloakroom':'lux','Rotunda':'hall','North Gallery':'hall','West Hall':'hall','East Hall':'hall','Map Closet':'lux',
 'Kitchen':'lab','Pantry':'util','Boot Room':'util','Optics Lab':'lab','Dark Room':'util','Mirror Workshop':'util','Tool Cage':'util','Loading Bay':'util','Transit Tower':'stone',
 "Director's Office":'lux','Chart Room':'lux','Washroom':'lab','West Landing':'carpet','Hidden Study':'carpet','Long Gallery':'lux','Dormitory':'carpet','East Landing':'carpet','Control Room':'lab','Signal Room':'lab',
 'Relay Closet':'util','Sky Bridge':'util','Tower Top':'stone','Telescope Deck':'hall'}
# what the cover pieces become, and what stands along the walls
FLOORS={'Telescope Deck':((112,112,126),'Slate')} # rooms whose floor differs from their theme's
COVERKIND={'Boiler Room':['machine','barrel'],'Cistern':['pump','pump'],'Filter Room':['machine'],'Sea Cave':['rock','crate'],'Tower Cellar':['barrel'],'Dining Hall':['cabinet','table'],'Kitchen':['counter'],
 'Lobby':['desk','cabinet'],'Optics Lab':['console'],'Mirror Workshop':['workbench','crate'],'Loading Bay':['crate','crate'],'Transit Tower':['crate'],"Director's Office":['desk'],'Chart Room':['table'],
 'Long Gallery':['bench'],'Dormitory':['bed'],'Control Room':['console','console'],'Signal Room':['console'],'Front Balcony':['crate'],'North Terrace':['crate'],'West Roof':['vent','vent','crate'],'Storm Deck':['crate','vent','vent']}
WALLKIND={'Archive':['shelf'],'Map Closet':['shelf'],'Hidden Study':['shelf','cabinet'],"Director's Office":['shelf','cabinet'],'Chart Room':['shelf','cabinet'],'Long Gallery':['cabinet','bench'],'Lobby':['bench','cabinet'],
 'Porter':['shelf'],'Cloakroom':['coats','locker'],'Boot Room':['locker','bench'],'Dining Hall':['cabinet','shelf'],'Kitchen':['counter','locker'],'Pantry':['shelf'],'Optics Lab':['lens','cabinet','counter'],'Dark Room':['counter'],
 'Mirror Workshop':['mirror','workbench'],'Tool Cage':['locker'],'Loading Bay':['locker','barrel'],'Transit Tower':['barrel'],'Dormitory':['bed','locker'],'Washroom':['counter'],'Control Room':['rack','console'],'Signal Room':['rack','console'],
 'Relay Closet':['rack'],'Tower Top':['locker'],'Boiler Room':['boiler','machine'],'Cistern':['machine','barrel'],'Filter Room':['boiler'],'Battery Vault':['rack'],'Tower Cellar':['barrel'],'Sea Cave':['rock']}
DEPTH=dict(shelf=1.3,cabinet=1.4,bench=1.5,locker=1.3,counter=1.9,lens=1.6,mirror=1.2,workbench=1.9,barrel=1.9,bed=3.2,rack=1.4,console=1.8,boiler=3.2,machine=1.8,rock=2.2,coats=.7)
LENGTH=dict(shelf=8,cabinet=6,bench=6,locker=6,counter=8,lens=6,mirror=5,workbench=7,barrel=4,bed=6.5,rack=7,console=6,boiler=8,machine=5,rock=4,coats=7)

# Blender centrepiece per bomb site: prop, length, depth, height
CENTRE={"Director's Office":('Clock',5,1.5,8.4),'Control Room':('DomeDrive',7,2.4,6.4),'Signal Room':('SignalCoil',5,2.8,7.2),'Mirror Workshop':('GreatMirror',6.9,2.7,6.6),'Cistern':('PumpEngine',8,3.2,6.2)}
SITES={"Director's Office":'A','Chart Room':'B','Control Room':'A','Signal Room':'B','Optics Lab':'A','Mirror Workshop':'B','Boiler Room':'A','Cistern':'B'}

def yaw(n):
    """turns a piece's front (local +Z in Roblox) to plan direction n"""
    t=math.atan2(n[0],-n[1]);c,s=math.cos(t),math.sin(t);return((c,0,s),(0,1,0),(-s,0,c))
WARM=(255,196,128);SOFT=(255,212,156);DUSK=(158,182,186)
def lights(b,RM,FY,edges,gaps,doors,wins,softs,tall,placed):
    """wall lights spaced evenly round each room, plus dusk light falling in through every outside window"""
    d=dict(CanCollide=False,CastShadow=False);n_={'Sconce':0,'Bulkhead':0};win=0
    for f in FY:
        z=FY[f]
        for n,k,g in RM[f]:
            if k in('out','stair') or THEME.get(n)=='lab':continue
            nm='Sconce' if THEME.get(n) in TIMBER else 'Bulkhead';col=WARM if nm=='Sconce' else SOFT;h=5.9 if nm=='Sconce' else 7;out=1.5;cand=[]
            for a,e,L,u,nn in edges(g,.5):
                for p,q in gaps(a,u,nn,L,doors[f]+softs[f]+wins[f],.9):
                    m=max(1,int((q-p)/4))
                    for i in range(m):
                        s=p+(q-p)*(i+.5)/m;P=Point(a[0]+u[0]*s,a[1]+u[1]*s)
                        if q-p<1.1 or any(P.distance(o)<.7 for o in tall[f]):continue
                        cand.append((P,nn,abs(i+.5-m/2)))
            want=max(2,min(8,round(g.length/28)));got=[]
            while cand and len(got)<want:
                # the next light goes where the room is darkest: farthest from the ones already hung
                best=max(cand,key=lambda c:(min([c[0].distance(o[0]) for o in got]+[60 if got else c[0].distance(g.centroid)])-c[2]*.4))
                if got and min(best[0].distance(o[0]) for o in got)<6.5:break
                got.append(best);cand.remove(best)
            for P,nn,_ in got:
                n_[nm]+=1;i=f'{nm}{n_[nm]}';x,y=P.x,P.y;b.HERO.append(dict(name=nm,id=i,pos=b.wpos(x,y,z+h),R=yaw(nn),scale=(1,1,1)))
                cx,cy=x+nn[0]*.5,y+nn[1]*.5;b.bx(f'Hero/{i}','Lamp',cx-.2,cy-.2,cx+.2,cy+.2,z+h+.1,z+h+.6,col,'Neon',**d)
                cx,cy=x+nn[0]*out,y+nn[1]*out;b.bx(f'{f}/Lamps','LampLight',cx-.1,cy-.1,cx+.1,cy+.1,z+h+.3,z+h+.5,col,'SmoothPlastic',glow=(col,.42 if nm=='Sconce' else .4,14 if nm=='Sconce' else 15),Transparency=1,**d)
        if f=='B1':continue
        inside=unary_union([g for n,k,g in RM[f] if k!='out'])
        for x,y,ax,w in b.W[f]:
            for sd in(1,-1):
                nn=(0,sd) if ax=='h' else(sd,0);q=Point(x-nn[0]*2,y-nn[1]*2)
                if inside.buffer(.6).contains(q) or not inside.contains(Point(x+nn[0]*2,y+nn[1]*2)):continue
                # aimed in and down from outside, so the glazing bars draw themselves on the floor
                o=(x-nn[0]*4.5,y-nn[1]*4.5,z+9.2);v=(nn[0]*.8,-.6,-nn[1]*.8);X=(-v[2]/.8,0,v[0]/.8);Z=tuple(-t for t in v);Y=(Z[1]*X[2]-Z[2]*X[1],Z[2]*X[0]-Z[0]*X[2],Z[0]*X[1]-Z[1]*X[0]);win+=1
                b.add(f'{f}/Lamps','WindowLight',b.wpos(*o),(.2,.2,.2),DUSK,'SmoothPlastic',R=b.cols(X,Y,Z),Transparency=1,beam=(DUSK,1.5,26,58),**d);break
    # lamps set in the ground wash the outside walls from below, the way old Siege lights its buildings at night
    up=0;hull=unary_union([g for n,k,g in RM['1F'] if k!='out']).buffer(.55,join_style=2)
    for poly in getattr(hull,'geoms',[hull]):
        c=list(poly.exterior.simplify(.4).coords)
        for p,q in zip(c,c[1:]):
            L=math.dist(p,q)
            if L<7:continue
            u=((q[0]-p[0])/L,(q[1]-p[1])/L);m=max(1,round(L/17))
            for i in range(m):
                s=L*(i+.5)/m;w=Point(p[0]+u[0]*s,p[1]+u[1]*s);nn=(-u[1],u[0])
                if hull.contains(Point(w.x+nn[0],w.y+nn[1])):nn=(u[1],-u[0])
                o=Point(w.x+nn[0]*1.5,w.y+nn[1]*1.5)
                if hull.contains(o) or any(o.distance(l)<3 for l in doors['1F']):continue
                up+=1;b.bx('Outside','GroundLamp',o.x-.45,o.y-.3,o.x+.45,o.y+.3,0,.22,*IRON,**d);b.bx('Outside','GroundLampGlow',o.x-.33,o.y-.2,o.x+.33,o.y+.2,.22,.26,(255,196,120),'Neon',up=((255,186,110),2.6,24,86),**d)
    print('wall lights',n_,'window lights',win,'ground lamps',up)

def dress(b):
    add,strip,flat,wpos,FY,RM,cols=b.add,b.strip,b.flat,b.wpos,b.FY,b.RM,b.cols
    deco=dict(CanCollide=False,CastShadow=False);R2=random.Random(5);tops=[];ORD={};I3=((1,0,0),(0,1,0),(0,0,1))
    class Fr:
        """local frame on the floor: s along u, d along n, z up"""
        def __init__(s,fold,o,u,n,z):s.f,s.o,s.u,s.n,s.z,s.room=fold,o,u,n,z,None
        def p(s,a,d):return(s.o[0]+s.u[0]*a+s.n[0]*d,s.o[1]+s.u[1]*a+s.n[1]*d)
        def box(s,nm,s0,s1,d0,d1,z0,z1,cm,solid=False,**k):
            if s1-s0<.05 or z1-z0<.03:return
            kk=dict(k) if solid else {**deco,**k}
            strip(s.f,nm,s.p(s0,(d0+d1)/2),s.p(s1,(d0+d1)/2),d1-d0,s.z+z0,s.z+z1,*cm,**kk)
        def rod(s,nm,a,d,z,ax,L,r,cm,solid=False,**k):
            """cylinder centred at a,d,z; ax: 's' 'd' or 'z'"""
            v={'s':(s.u[0],0,-s.u[1]),'d':(s.n[0],0,-s.n[1]),'z':(0,1,0)}[ax]
            b.cyl(s.f,nm,wpos(*s.p(a,d),s.z+z),v,L,r,*cm,**(k if solid else {**deco,**k}))
    # ------------------------------------------------------------ furniture
    def hero(F,name,L,D,z,scale):
        """Blender prop standing at the middle of an L x D footprint, front towards +n. Returns the folder for its part version."""
        i=sum(h['name']==name for h in b.HERO)+1;up=(0,1,0);n3=(F.n[0],0,-F.n[1]);X=(up[1]*n3[2]-up[2]*n3[1],up[2]*n3[0]-up[0]*n3[2],up[0]*n3[1]-up[1]*n3[0])
        b.HERO.append(dict(name=name,id=f'{name}{i}',pos=wpos(*F.p(L/2,D/2),F.z+z),R=cols(X,up,n3),scale=scale));G=Fr(f'Hero/{name}{i}',F.o,F.u,F.n,F.z);G.room=F.room;return G
    def furn(kind,F,L,D,wall):
        F0=F
        def mesh(nm,L0,D0,H0,h,names=None,z=0,back=0):
            """swap a part-built piece for a Blender one, repeated along its length and stretched to fit"""
            nonlocal F,B
            n=max(1,round(L/L0));i=ORD[nm]=ORD.get(nm,0)+1;ids=f'{nm}{i}';up=(0,1,0);n3=(F0.n[0],0,-F0.n[1]);X=(up[1]*n3[2]-up[2]*n3[1],up[2]*n3[0]-up[0]*n3[2],up[0]*n3[1]-up[1]*n3[0])
            for j in range(n):
                q=R2.choice(names or[nm]);b.HERO.append(dict(name=q,id=ids if j==0 else None,pos=wpos(*F0.p(L*(j+.5)/n,D/2 if not back else 0),F0.z+z),R=cols(X,up,n3),scale=(L/n/L0,h/H0,D/D0 if D0 else 1)))
            F=Fr(f'Hero/{ids}',F0.o,F0.u,F0.n,F0.z);F.room=F0.room;B=F.box
        top=lambda h,l=0:tops.append((F0.f[:2],F0,L,D,h,F0.room))
        if kind=='crate':mesh('Crate',3.2,3.2,3.1,3.1,['CrateA']);top(3.1)
        elif kind=='desk':mesh('Desk',6,3,3.05,3.05,['DeskA','DeskB']);top(3.06)
        elif kind=='table':mesh('Table',6,3,3.05,3.05);top(3.06)
        elif kind=='cabinet':h=3.4 if not wall else 4.2;mesh('Cabinet',6,1.4,4.2,h);top(h)
        elif kind=='shelf':mesh('Shelf',8,1.3,7.65,7.65,['ShelfA','ShelfB'])
        elif kind=='locker':mesh('Locker',6,1.3,7,7)
        elif kind=='counter':mesh('Counter',8,1.9,3.1,3.1);top(3.1)
        elif kind=='workbench':mesh('Workbench',7,1.9,3,3)
        elif kind=='bench':
            mesh('Bench',6,1.5,1.75,1.75)
            if wall:b.HERO.append({**b.HERO[-1],'name':'BenchBack','id':None,'pos':wpos(*F0.p(L/2,.12),F0.z),'scale':(L/6,1,1)})
        elif kind=='console':mesh('Console',6,1.8,3.15,3.15,['ConsoleA','ConsoleB'])
        elif kind=='rack':mesh('Rack',7,1.4,6.9,6.9)
        elif kind in('machine','pump'):mesh('Machine',5,1.8,3.4,3.4 if kind=='machine' else 2.9)
        elif kind=='vent':mesh('Vent',4,4,3,3)
        elif kind=='barrel':mesh('Barrel',1.86,1.86,3.1,3.1,['BarrelA','BarrelA','BarrelB'])
        elif kind=='mirror':
            mesh('Mirror',5,1.2,5.6,5.6)
        elif kind=='coats':mesh('Coats',7,0,1,1,back=1)
        if kind=='boiler':F=hero(F,'Boiler',L,D,0,(L/8,1,1))
        B=F.box;c=lambda *q:R.choice(q)
        if kind=='crate':
            wood=((84,60,40),'WoodPlanks');B('Crate',.08,L-.08,.08,D-.08,0,3.1,wood,True)
            for z in(0,2.8):B('CrateBand',0,L,0,D,z,z+.35,((58,40,28),'Wood'))
            for a in(0,L-.4):B('CrateBand',a,a+.4,0,D,.3,2.85,((58,40,28),'Wood'))
        elif kind in('desk','table'):
            B('Desk',.35,L-.35,.3,D-.3,0,2.8,WALNUT,True);B('DeskTop',0,L,0,D,2.8,3.05,((74,46,32),'Wood'),True);B('DeskTrim',.3,L-.3,.25,D-.25,2.35,2.5,BRASS)
            if kind=='desk':
                B('Paper',L*.3,L*.3+.9,D*.3,D*.3+.7,3.05,3.09,PAPER);
                B('Book',.5,1.1,D*.4,D*.4+.8,3.05,3.3,CLOTH)
            else:
                if F.room=='Chart Room':q=max(.55,min(1,D/3.2));F=hero(F,'Armillary',L,D,3.05,(q,q,q))
                F.rod('Orrery',L/2,D/2,3.5,'z',.9,.08,BRASS);F.rod('OrreryRing',L/2,D/2,3.75,'z',.06,min(.8,D*.45),BRASS);B('Chart',.4,L*.4,.25,D-.25,3.05,3.08,PAPER)
        elif kind=='cabinet':
            h=3.2 if not wall else 4;B('Cabinet',0,L,0,D,0,h,WALNUT,True);B('CabinetTop',-.1,L+.1,-.0,D+.1,h,h+.2,((40,26,20),'Wood'))
            n=max(1,int(L/2))
            for i in range(n):B('CabinetDoor',L*i/n+.12,L*(i+1)/n-.12,D,D+.07,.35,h-.25,((72,46,32),'Wood'));B('Handle',L*(i+.5)/n-.06,L*(i+.5)/n+.06,D+.07,D+.17,h*.5,h*.5+.4,BRASS)
        elif kind=='shelf':
            h=7.4;B('Bookcase',0,L,0,D*.55,0,h,((36,23,18),'Wood'),True)
            for a in(0,L-.2):B('BookcaseSide',a,a+.2,D*.55,D,0,h,WALNUT)
            for i in range(5):
                z=.25+i*1.45;B('Shelf',0,L,D*.5,D,z-.12,z,WALNUT)
                a=.3
                while a<L-.6 and i<5:
                    w=min(R.uniform(1.0,2.4),L-.3-a);hh=R.uniform(.8,1.12)
                    if R.random()<.86 and w>.3:B('Books',a,a+w,D*.55,D-.15,z,z+hh,(c((74,24,22),(40,48,40),(52,40,30),(34,36,50),(88,68,42)),'Fabric'))
                    a+=w+R.choice([.05,.05,.5])
            B('BookcaseTop',-.12,L+.12,0,D+.1,h,h+.25,WALNUT)
        elif kind=='locker':
            h=7;B('Locker',0,L,0,D,0,h,((44,54,56),'Metal'),True);n=max(1,round(L/1.5))
            for i in range(n):B('LockerDoor',L*i/n+.07,L*(i+1)/n-.07,D,D+.06,.3,h-.2,((58,70,72),'Metal'));B('LockerVent',L*i/n+.35,L*(i+1)/n-.35,D+.06,D+.09,h-1.3,h-.7,BLACK)
        elif kind=='counter':
            B('Counter',0,L,0,D-.15,0,2.9,((52,56,58),'Metal'),True);B('CounterTop',-.05,L+.05,0,D,2.9,3.1,((84,86,90),'Marble'),True)
            n=max(1,int(L/2.2))
            for i in range(n):B('Drawer',L*i/n+.12,L*(i+1)/n-.12,D-.15,D-.08,.4,2.6,((66,70,72),'Metal'))
            for i in range(2):F.rod('Jar',L*(.25+.4*i),D*.4,3.5,'z',.8,.25,(c((90,60,30),(50,90,80)),'Glass'),Transparency=.25)
        elif kind=='workbench':
            B('Bench',.2,L-.2,.1,D-.2,0,2.7,((62,46,34),'WoodPlanks'),True);B('BenchTop',0,L,0,D,2.7,3,((88,64,44),'Wood'),True);B('Vise',L-1.3,L-.7,D-.7,D-.1,3,3.5,IRON);F.rod('Lens',L*.35,D*.5,3.1,'z',.18,.6,((150,190,190),'Glass'),Transparency=.3);B('Toolbox',.4,1.7,.3,1,3,3.55,((92,28,24),'Metal'))
        elif kind=='bench':
            B('Bench',0,L,0,D,0,1.5,WALNUT,True);B('Cushion',.1,L-.1,.1,D-.05,1.5,1.75,CLOTH)
            if wall:B('BenchBack',0,L,0,.2,1.5,3.6,WALNUT)
        elif kind=='bed':
            if L<D:F=Fr(F.f,F.p(0,0),F.n,F.u,F.z);B=F.box;L,D=D,L
            F0=F;F0.room='Dormitory';mesh('Bed',6.5,3.2,3.6,3.6)
            B('BedFrame',0,L,0,D,0,1.3,IRON,True);B('Mattress',.15,L-.15,.15,D-.15,1.3,1.8,((112,104,92),'Fabric'));B('Blanket',L*.32,L-.1,.08,D-.08,1.35,1.9,CLOTH);B('Pillow',.3,1.3,.4,D-.4,1.8,2.1,((150,142,128),'Fabric'));B('Headboard',0,.15,0,D,1.3,3.4,IRON)
        elif kind in('console','rack'):
            h=3.1 if kind=='console' else 6.8
            B('Console',0,L,0,D,0,h,((40,46,48),'Metal'),True);n=max(1,round(L/2))
            for i in range(n):
                a,e=L*i/n+.15,L*(i+1)/n-.15
                if kind=='console':
                    B('Panel',a,e,D,D+.06,.4,2.6,((58,66,68),'Metal'));B('Screen',a+.15,e-.15,.12*D,.55*D,h,h+.06,(c((60,150,140),(150,60,34)),'Neon'));B('Dials',a+.2,e-.2,.65*D,.85*D,h,h+.12,BRASS)
                else:
                    B('RackFace',a,e,D,D+.06,.3,h-.3,BLACK)
                    for j in range(4):B('RackLight',a+.2,a+.2+R.uniform(.3,1),D+.06,D+.1,1+j*1.45,1.1+j*1.45,TEAL if R.random()<.75 else EMBER)
        elif kind in('machine','pump','vent'):
            h={'machine':3.4,'pump':2.8,'vent':3}[kind];col=((54,60,62),'Metal') if kind!='vent' else((58,62,66),'Metal');B('Machine',.1,L-.1,.1,D-.1,0,h,col,True);B('MachineBase',0,L,0,D,0,.4,IRON)
            if kind=='vent':
                for i in range(4):B('Louvre',.3,L-.3,D-.1,D-.02,.7+i*.55,.95+i*.55,BLACK)
                F.rod('Fan',L/2,D/2,h+.06,'z',.12,min(L,D)*.38,BLACK)
            else:
                F.rod('Pipe',L*.3,D*.5,h+.6,'z',1.4,.3,BRASS);F.rod('PipeCap',L*.3,D*.5,h+1.35,'z',.2,.45,IRON);F.rod('Gauge',L*.68,D-.02,h*.65,'d',.15,.36,BRASS);F.rod('GaugeFace',L*.68,D+.07,h*.65,'d',.06,.28,EMBER)
        elif kind=='boiler':
            r=D/2;F.rod('Boiler',L/2,r,r+.6,'s',L,r,((62,46,40),'Metal'),True);B('BoilerCradle',.4,L-.4,.3,D-.3,0,1,IRON,True)
            for a in(.3,L/2,L-.3):F.rod('BoilerBand',a,r,r+.6,'s',.3,r+.09,BRASS)
            F.rod('Flue',L*.75,r,(9+D)/2,'z',9-D,.4,IRON);B('FireDoor',L*.25,L*.25+1.4,D-.25,D+.06,1.1,2.2,EMBER);B('FireBars',L*.25+.62,L*.25+.78,D+.05,D+.14,1.1,2.2,IRON)
        elif kind=='barrel':
            r=min(D,L)/2-.03;n=max(1,int(L/(2*r)))
            for i in range(n):
                a=(i+.5)*L/n;cm=(c((70,34,26),(48,56,54),(66,50,34)),'Metal');F.rod('Barrel',a,D/2,1.55,'z',3.1,r,cm,True)
                for z in(.8,2.3):F.rod('Hoop',a,D/2,z,'z',.16,r+.05,IRON)
        elif kind=='lens':
            B('LensPlinth',0,L,0,D,0,1.2,((50,54,58),'Metal'),True)
            q=min(1,L/4.6);F=hero(F,'Fresnel',L,D,1.2,(q,q,q))
            for i in range(2):
                a=L*(.27+.46*i);rr=1.25-.25*i;F.rod('LensRing',a,D/2,1.3+rr,'d',.3,rr,BRASS);F.rod('LensGlass',a,D/2,1.3+rr,'d',.36,rr-.18,((140,190,190),'Glass'),Transparency=.35)
        elif kind=='mirror':
            B('MirrorBase',.3,L-.3,0,D,0,.9,WALNUT,True);F.rod('MirrorFrame',L/2,.35,3.2,'d',.35,2.3,BRASS);F.rod('MirrorGlass',L/2,.4,3.2,'d',.4,2.05,((120,132,140),'SmoothPlastic'),Reflectance=.35)
        elif kind=='coats':
            B('Rail',0,L,0,.15,5.4,5.7,WALNUT)
            for i in range(int(L/1.3)):
                if R.random()<.75:B('Coat',.3+i*1.3,1.1+i*1.3,.15,.6,2.4,5.4,(c((34,32,38),(60,22,22),(48,44,36)),'Fabric'))
        elif kind=='rock':
            keep_=R2.getstate();mesh('Rock',4,2,2.9,2.9,['RockA' if ORD.get('Rock',0)%2 else 'RockB']);R2.setstate(keep_)
            B('Rock',.1,L-.1,.1,D-.1,0,2.9,((104,102,97),'Rock'),True)
            for i in range(3):boulder(F.f,*F.p(R.uniform(.2,.8)*L,R.uniform(.3,.7)*D),F.z+1,R.uniform(.55,.8)*min(L,D),((104,102,97),'Rock'))
    def rot(a,bb):
        ca,sa,cb,sb=math.cos(a),math.sin(a),math.cos(bb),math.sin(bb);return cols((ca,0,-sa),(sa*sb,cb,ca*sb),(sa*cb,-sb,ca*cb))
    def boulder(fold,x,y,z,r,cm,solid=False):
        add(fold,'Boulder',wpos(x,y,z),(r*R.uniform(1.2,1.9),r*R.uniform(1,1.5),r*R.uniform(1.2,1.9)),*cm,R=rot(R.uniform(0,3),R.uniform(-.5,.5)),**({} if solid else deco))
    # ------------------------------------------------------------ openings per floor
    seg=lambda d:LineString([(d[0],d[1]-d[3]/2),(d[0],d[1]+d[3]/2)] if d[2]=='v' else [(d[0]-d[3]/2,d[1]),(d[0]+d[3]/2,d[1])])
    doors={f:[seg(d) for d in b.D[f]] for f in FY};wins={f:[seg(d) for d in b.W[f]] for f in FY};softs={f:[LineString([s[:2],s[2:]]) for s in b.SOFT[f]] for f in FY}
    sideonly=[box(*q) for q in()]
    def edges(g,inset,least=.4):
        q=g.buffer(-inset,join_style=2)
        for p in(q.geoms if hasattr(q,'geoms') else[q]):
            if p.is_empty:continue
            c=list(p.simplify(.02).exterior.coords)
            if not Polygon(c).exterior.is_ccw:c=c[::-1]
            for a,e in zip(c,c[1:]):
                L=math.dist(a,e)
                if L>least:
                    u=((e[0]-a[0])/L,(e[1]-a[1])/L);yield a,e,L,u,(-u[1],u[0])
    def gaps(a,u,n,L,lines,pad):
        iv=[(0,L)]
        for l in lines:
            t=[((x-a[0])*u[0]+(y-a[1])*u[1],(x-a[0])*n[0]+(y-a[1])*n[1]) for x,y in l.coords]
            if max(abs(t[0][1]),abs(t[1][1]))>1.2:continue
            s,e=min(t[0][0],t[1][0])-pad,max(t[0][0],t[1][0])+pad;o=[]
            for p,q in iv:
                if e<=p or s>=q:o.append((p,q));continue
                if s>p:o.append((p,s))
                if e<q:o.append((e,q))
            iv=o
        return [(p,q) for p,q in iv if q-p>.15]
    # the great mirror stands free in the middle of its workshop, in place of the nearest crate-sized cover
    wk=next(g for n,k,g in RM['1F'] if n=='Mirror Workshop');b.COVER['1F'][:]=[c for c in b.COVER['1F'] if not(wk.contains(box(*c).centroid) and c[0]<140)]
    placed={f:[box(*c) for c in b.COVER[f]] for f in FY}
    keep={f:[l.buffer(4.2) for l in doors[f]]+[box(x-2,y-2,x+2,y+2).buffer(2.5) for p,q,x,y in b.HATCH if f in(p,q)]+[LineString([s[:2],s[2:]]).buffer(3.2) for s in b.STUB[f]]+[c.buffer(4.5) for c in placed[f]] for f in FY}
    for f in FY:
        z=FY[f]
        # ---- cover boxes become furniture
        for n,k,g in RM[f]:
            kinds=COVERKIND.get(n,['crate']);i=0
            for c in b.COVER[f]:
                if not g.contains(box(*c).centroid):continue
                kd=kinds[i%len(kinds)];i+=1;x0,y0,x1,y1=c;w,h=x1-x0,y1-y0;mid=((x0+x1)/2,(y0+y1)/2);q=nearest_points(g.boundary,Point(mid))[0]
                if w>=h:u,nn,o,L,D=((1,0),(0,1),(x0,y0),w,h) if mid[1]>=q.y else((-1,0),(0,-1),(x1,y1),w,h)
                else:u,nn,o,L,D=((0,-1),(1,0),(x0,y1),h,w) if mid[0]>=q.x else((0,1),(-1,0),(x1,y0),h,w)
                F=Fr(f'{f}/Cover',o,u,nn,z);F.room=n;furn(kd,F,L,D,False)
        # ---- trim, wall furniture, beams
        for n,k,g in RM[f]:
            if k in('out','stair') :continue
            th=TH[THEME.get(n,'stone')];cut=doors[f]+softs[f]
            for a,e,L,u,nn in edges(g,.5,.1):
                F=Fr(f'{f}/Trim',a,u,nn,z)
                if k!='cave':
                    # a door just round the corner must not leave a sliver of bare wall on this side
                    here=lambda ls:[l for l in ls if min(L,max(t:=[(x-a[0])*u[0]+(y-a[1])*u[1] for x,y in l.coords]))-max(0,min(t))>.6]
                    for p,q in [(max(p,s),min(q,e_)) for p,q in gaps(a,u,nn,L,here(doors[f]),.3) for s,e_ in gaps(a,u,nn,L,here(softs[f]),.01) if min(q,e_)-max(p,s)>.05]:
                        lo,hi=p<.01,q>L-.01;cap=TRIM if THEME.get(n) in TIMBER else CAP
                        def panel(p,q,z1):F.box('Wainscot',p-.1*(lo and p<.01),q+.1*(hi and q>L-.01),0,.1,0,z1,th[0]);F.box('WainscotCap',p-.18*(lo and p<.01),q+.18*(hi and q>L-.01),0,.18,z1,z1+.15,cap)
                        # the panelling drops with the sill under a window
                        full=[(max(p,s),min(q,e_)) for s,e_ in gaps(a,u,nn,L,wins[f],.3) if min(q,e_)-max(p,s)>.05];t=p
                        for s,e_ in full+[(q,q)]:
                            if s-t>.05:panel(t,s,b.SILL-.35)
                            if e_>s:panel(s,e_,2.6)
                            t=e_
                    for p,q in gaps(a,u,nn,L,softs[f],0):F.box('Cornice',p-.26*(p<.01),q+.26*(q>L-.01),0,.26,8.62,9,TRIM if THEME.get(n) in TIMBER else CORNICE) if not(f=='2F' and k=='round') else None
            if n in CENTRE:
                nm,ln,D,h=CENTRE[n];lines=doors[f]+softs[f]+wins[f];best=None
                for a,e,L,u,nn in edges(g,.5):
                    pt=lambda s_,d_:(a[0]+u[0]*s_+nn[0]*d_,a[1]+u[1]*s_+nn[1]*d_)
                    for p,q in gaps(a,u,nn,L,lines,.6):
                        s=p+.1
                        while s+ln<=q-.1:
                            fp=Polygon([pt(s,.02),pt(s+ln,.02),pt(s+ln,D+.15),pt(s,D+.15)]);front=pt(s+ln/2,D)
                            if g.buffer(-.1).contains(fp.buffer(-.15)) and not any(fp.intersects(o) for o in keep[f]) and g.buffer(-.3).contains(Polygon([pt(s+.4,.4),pt(s+ln-.4,.4),pt(s+ln-.4,D+5),pt(s+.4,D+5)])):
                                # the most open view in front wins
                                ray=LineString([front,pt(s+ln/2,D+60)]).intersection(g);v=min((x.length for x in(ray.geoms if hasattr(ray,'geoms') else[ray]) if x.distance(Point(front))<.1),default=0)
                                if best is None or v>best[0]:best=(v,a,u,nn,s,fp)
                            s+=.5
                if not best:
                    x0,y0,x1,y1=g.bounds
                    for i in range(int((x1-x0)*2)):
                        for j in range(int((y1-y0)*2)):
                            for u,nn in(((1,0),(0,1)),((-1,0),(0,-1)),((0,-1),(1,0)),((0,1),(-1,0))):
                                a=(x0+i/2,y0+j/2);pt=lambda s_,d_:(a[0]+u[0]*s_+nn[0]*d_,a[1]+u[1]*s_+nn[1]*d_);fp=Polygon([pt(0,0),pt(ln,0),pt(ln,D),pt(0,D)])
                                if not g.buffer(-3.6).contains(fp) or any(fp.intersects(o) for o in keep[f]):continue
                                see=lambda q:min((x.length for t_ in[LineString([pt(q,D),pt(q,D+60)]).intersection(g)] for x in(t_.geoms if hasattr(t_,'geoms') else[t_]) if x.distance(Point(pt(q,D)))<.1),default=0);v=min(see(-1),see(ln/2),see(ln+1))+min(0,g.exterior.distance(fp)-6)
                                if best is None or v>best[0]:best=(v,a,u,nn,0,fp)
                if best:
                    v,a,u,nn,s,fp=best;F=Fr(f'{f}/Furniture',(a[0]+u[0]*s+nn[0]*.15,a[1]+u[1]*s+nn[1]*.15),u,nn,z);F.room=n;G=hero(F,nm,ln,D,0,(1,1,1))
                    G.box(nm,.1,ln-.1,0,D,0,h*.45,IRON,True);G.box(nm+'Top',ln*.18,ln*.82,D*.15,D*.85,h*.45,h,IRON,True);keep[f].append(fp.buffer(2));placed[f].append(fp);print('centrepiece',n,nm,'view',round(v,1))
                else:print('NO ROOM for centrepiece in',n)
            if k!='hall' and k!='round':
                kinds=WALLKIND.get(n)
                quota=0 if not kinds else max(1,min(5,round(g.area/260)));es=sorted(edges(g,.5),key=lambda t:-t[2]);R.shuffle(es);cnt=0
                for a,e,L,u,nn in es*2:
                    if cnt>=quota:break
                    kd=kinds[cnt%len(kinds)];D=DEPTH[kd];ln=LENGTH[kd];lines=doors[f]+softs[f]+(wins[f] if kd in('shelf','locker','rack','mirror','lens','boiler','coats','cabinet') else [])
                    for p,q in gaps(a,u,nn,L,lines,1):
                        w=min(ln,q-p-.6)
                        if w<min(3,ln*.6):continue
                        for s in(p+.3,(p+q-w)/2,q-w-.3):
                            pt=lambda s_,d_:(a[0]+u[0]*s_+nn[0]*d_,a[1]+u[1]*s_+nn[1]*d_)
                            fp=Polygon([pt(s,.02),pt(s+w,.02),pt(s+w,D),pt(s,D)])
                            if not g.buffer(-.45).contains(fp) or any(fp.intersects(o) for o in keep[f]):continue
                            # leave a clear lane in front
                            if not g.buffer(-.3).contains(Polygon([pt(s,.02),pt(s+w,.02),pt(s+w,D+5),pt(s,D+5)])):continue
                            F=Fr(f'{f}/Furniture',pt(s,.12 if kd!='boiler' else .2),u,nn,z);F.room=n;furn(kd,F,w,D-.12,True);keep[f].append(fp.buffer(2.5));placed[f].append(fp);cnt+=1;break
                        else:continue
                        break
            # beams across the short side
            if k in('site','room','hall') and g.area>300 and(f=='B1' or THEME.get(n) in TIMBER):
                x0,y0,x1,y1=g.bounds;along=x1-x0>=y1-y0;len_=(x1-x0) if along else(y1-y0);m=max(1,int(len_/9))
                for i in range(1,m+1):
                    t=(x0 if along else y0)+len_*i/(m+1);l=LineString([(t,y0-1),(t,y1+1)] if along else [(x0-1,t),(x1+1,t)]).intersection(g.buffer(-.5))
                    for s in(l.geoms if hasattr(l,'geoms') else[l]):
                        if s.length>3 and s.geom_type=='LineString':strip(f'{f}/Trim','Beam',*s.coords[:2],.8,z+8.35,z+9,*((TRIM if f!='B1' else CAP)),**deco)
            # pipes along basement walls
            if f=='B1' and k in('hall','site','room'):
                for a,e,L,u,nn in edges(g,.5):
                    if L>7:
                        F=Fr('B1/Trim',a,u,nn,z)
                        F.rod('Pipe',L/2,.5,8.32,'s',L-.6,.22,((74,58,48),'Metal'));F.rod('Pipe',L/2,.4,7.98,'s',L-.6,.12,IRON)
        # ---- short walls get the same panelling as the room they stand in
        for s in b.STUB[f]:
            a,e=s[:2],s[2:];L=math.dist(a,e);u=((e[0]-a[0])/L,(e[1]-a[1])/L);m=Point((a[0]+e[0])/2,(a[1]+e[1])/2)
            n=next((n for n,k,g in RM[f] if g.buffer(.2).contains(m)),None);th=TH[THEME.get(n,'stone')];F=Fr(f'{f}/Trim',a,u,(-u[1],u[0]),z)
            if THEME.get(n) is None and next((k for n_,k,g in RM[f] if n_==n),'')=='cave':continue
            F.box('Wainscot',-.09,L+.09,-.6,.6,0,2.6,th[0]);F.box('WainscotCap',-.16,L+.16,-.68,.68,2.6,2.75,TRIM if THEME.get(n) in TIMBER else CAP);F.box('Cornice',-.2,L+.2,-.75,.75,8.55,8.98,TRIM if THEME.get(n) in TIMBER else CORNICE)
        # ---- door and window frames
        for d in b.D[f]:
            x,y,ax,w=d;u,nn=((1,0),(0,1)) if ax=='h' else((0,1),(-1,0));F=Fr(f'{f}/Trim',(x-u[0]*w/2,y-u[1]*w/2),u,nn,z);cm=TRIM if f!='B1' else CAP
            if not any(s.buffer(.3).contains(Point(x,y)) for s in softs[f]):
                for s0,s1 in((-.4,.05),(w-.05,w+.4)):F.box('DoorFrame',s0,s1,-.66,.66,0,6.9,cm)
                F.box('DoorFrame',-.4,w+.4,-.66,.66,6.45,6.9,cm)
            # a sign over the door on each side, naming the room behind it
            for sd in(1,-1):
                q=Point(x-nn[0]*sd*1.5,y-nn[1]*sd*1.5);t=next(((n,k) for n,k,g in RM[f] if g.contains(q)),None)
                if not t or t[1] in('hall','round','stair') and 'Stairs' not in t[0]:continue
                site=SITES.get(t[0]);txt=t[0].upper()+(f'  |  BOMB {site}' if site else '')
                L=max(2.6,min(5.6,.24*len(txt)+.6));lo,hi=(.7,.82) if sd>0 else(-.82,-.7)
                F.box('Sign',w/2-L/2,w/2+L/2,lo,hi,7.15,7.85,((24,22,26),'SmoothPlastic'),sign=(txt,5 if sd>0 else 2,(255,96,64) if site else(214,196,160)))
        for d in b.W[f]:
            x,y,ax,w=d;u,nn=((1,0),(0,1)) if ax=='h' else((0,1),(-1,0));F=Fr(f'{f}/Trim',(x-u[0]*w/2,y-u[1]*w/2),u,nn,z)
            for s0,s1 in((-.3,.05),(w-.05,w+.3)):F.box('WindowFrame',s0,s1,-.64,.64,b.SILL-.2,7.2,IRON)
            for z0,z1 in((b.SILL-.2,b.SILL+.03),(6.95,7.22)):F.box('WindowFrame',-.3,w+.3,-.7,.7,z0,z1,IRON)
            for i in range(1,3):F.box('Mullion',w*i/3-.07,w*i/3+.07,-.16,.16,b.SILL,7,IRON)
            F.box('Mullion',0,w,-.16,.16,5.5,5.64,IRON)
    # ------------------------------------------------------------ clutter, litter, dirt
    tall={f:[] for f in FY}
    for p in b.parts:
        # furniture that reaches picture height
        if p['folder'].startswith('Hero/') and p['size'][1]>4.6 and p['name'] not in('Mount','Tube'):
            q=p['size'];r=max(q[0],q[2])/2;f_='B1' if p['pos'][1]<0 else '1F' if p['pos'][1]<10 else '2F';tall[f_].append(Point(p['pos'][0]+b.CX,b.CY-p['pos'][2]).buffer(r+.2))
    import litter;litter.dress(b,RM,FY,edges,gaps,doors,wins,softs,keep,placed,tops,tall,Fr,THEME,deco)
    lights(b,RM,FY,edges,gaps,doors,wins,softs,tall,placed)
    # ------------------------------------------------------------ Cistern water
    wet=((38,58,56),'SmoothPlastic');wall_=((58,60,58),'Slate');W=b.WATER
    flat('B1/Floor','TankFloor',W,-12.2,-12,(40,46,44),'Slate');flat('B1/Floor','Water',W,-10.42,-10.36,*wet,Transparency=.3,Reflectance=.22,**deco)
    c=list(W.exterior.coords)
    for a,e in zip(c,c[1:]):strip('B1/Floor','TankWall',a,e,.3,-12,-10.14,*wall_,**deco);strip('B1/Floor','TankKerb',a,e,.36,-10.14,-9.97,*IRON,**deco)
    # the bars are only for show: one flat unseen deck carries the player, so nothing snags
    flat('B1/Floor','WaterDeck',W,-10.3,-10,(40,40,40),'Metal',Transparency=1,CastShadow=False)
    x0,y0,x1,y1=W.bounds
    def bars(l,w,z0,z1):
        l=l.intersection(W)
        for s in getattr(l,'geoms',[l]):
            if s.length>.3:strip('B1/Floor','Grating',*s.coords[:2],w,z0,z1,*IRON,**deco)
    for i in range(int((x1-x0)/.62)):x=x0+.31+.62*i;bars(LineString([(x,y0-1),(x,y1+1)]),.13,-10.14,-10.01)
    for i in range(4):y=y0+1.6*(i+.75);bars(LineString([(x0-1,y),(x1+1,y)]),.16,-10.2,-10.03)
    for x,y in((84.5,36),(97.5,36)):b.bx('B1/Lamps','LampLight',x-.1,y-.1,x+.1,y+.1,-9.2,-9,(150,190,180),'SmoothPlastic',Transparency=1,light=((150,190,180),.35,8),**deco)
    # ------------------------------------------------------------ hero details
    CX,CY=b.CX,b.CY
    def ring(fold,nm,r,z0,z1,th,cm,n=36,s=0,e=360,**k):
        pts=[(CX+r*math.cos(math.radians(s+(e-s)*i/n)),CY+r*math.sin(math.radians(s+(e-s)*i/n))) for i in range(n+1)]
        for p,q in zip(pts,pts[1:]):strip(fold,nm,p,q,th,z0,z1,*cm,**{**deco,**k})
    # telescope: rings, gear wheel, counterweight
    td,at=b.td,b.at
    for q in(-8,-3,3,9,15):b.cyl('Hero/Telescope1','TubeRing',at(q),td,.6,3.62,*((98,68,34),'Metal'),**deco)
    b.cyl('Hero/Telescope1','Lens',at(21.2),td,.3,3.5,(150,40,30),'Neon',**deco)
    a=b.ta;up=(0,1,0);wz=b.tw
    for s in(-6,6):
        c=(a[0]*s,22,a[2]*s);b.cyl('Hero/Mount1','Gear',c,a,.5,3.2,*BRASS,**deco);b.cyl('Hero/Mount1','GearHub',c,a,.9,.9,*IRON,**deco)
    # eclipse banners in the rotunda and on the deck
    for f,rad in(('1F',21.4),('2F',21.4)):
        for i in range(12):
            t=math.radians(30*i);p=(CX+rad*math.cos(t),CY+rad*math.sin(t))
            wall=min(l.distance(Point(p)) for l in doors[f]+softs[f])
            if wall<3.4:continue
            g=next(g for n,k,g in RM[f] if k=='round');q=nearest_points(g.boundary,Point(p))[0];dx,dy=CX-q.x,CY-q.y;m=math.hypot(dx,dy);nn=(dx/m,dy/m);u=(nn[1],-nn[0])
            F=Fr(f'{f}/Trim',(q.x-u[0]*1.3,q.y-u[1]*1.3),u,nn,FY[f]);F.box('Banner',0,2.6,.62,.7,2.9,8.3,CLOTH);F.rod('BannerDisc',1.3,.72,6,'d',.06,.95,((120,108,84),'SmoothPlastic'));F.rod('BannerMoon',1.3,.76,6,'d',.06,.82,BLACK);F.box('BannerRod',-.2,2.8,.55,.8,8.3,8.5,BRASS)
    # dome: base ring and brass meridian ribs
    ring('Roof','DomeRing',24,20,20.9,.9,((40,52,50),'Metal'),n=36,CastShadow=True)
    Rr=b.Rr
    for i in range(14):
        t=2*math.pi*i/14
        for j in range(7):
            p0,p1=j/7*math.pi/2,(j+1)/7*math.pi/2;pm=(p0+p1)/2;lx=Rr*math.cos(pm)*math.cos(t-b.sd);ly=Rr*math.cos(pm)*math.sin(t-b.sd)
            if abs(ly)<6 and lx>-4 or j==6:continue
            r=Rr+.45;o=(math.cos(pm)*math.cos(t),math.sin(pm),-math.cos(pm)*math.sin(t));X=(-math.sin(t),0,-math.cos(t));Y=(-math.sin(pm)*math.cos(t),math.cos(pm),math.sin(pm)*math.sin(t))
            add('Roof','DomeRib',(o[0]*r,20+o[1]*r*.8,o[2]*r),(.5,Rr*(p1-p0)+.3,.4),(118,84,42),'Metal',R=cols(X,Y,o),**deco)
    # roof line: cornice, corner spires
    for poly,z in((b.indoor2,20),(b.f1,10)):
        for p in(poly.geoms if hasattr(poly,'geoms') else[poly]):
            c=list(p.simplify(.05).exterior.coords);ccw=p.exterior.is_ccw
            for a,e in zip(c,c[1:]):
                m=Point((a[0]+e[0])/2,(a[1]+e[1])/2)
                if z==10 and b.indoor2.buffer(.3).contains(m):continue
                strip('Roof','RoofCornice',a,e,1.1,z-.9,z-.1 if z==10 else z+.7,(34,34,40),'Slate',**deco)
            if z==20:
                for a in c[:-1]:
                    if R.random()<.55:
                        add('Roof','Spire',wpos(*a,z+1.2),(1.5,2.4,1.5),(40,40,46),'Slate',**deco);add('Roof','SpireTip',wpos(*a,z+3.4),(.5,2.6,.5),(26,26,30),'Metal',R=rot(.78,0),**deco)
    # black stone cladding and buttresses on the outside walls
    CLAD=((44,43,50),'Basalt');PIL=((34,33,40),'Slate')
    for poly,f in((b.f1o,'1F'),(b.indoor2,'2F')):
        z=FY[f]
        for g in(poly.geoms if hasattr(poly,'geoms') else[poly]):
            c=list(g.simplify(.05).exterior.coords)
            if not g.exterior.is_ccw:c=c[::-1]
            for a,e in zip(c,c[1:]):
                L=math.dist(a,e)
                if L<.5:continue
                u=((e[0]-a[0])/L,(e[1]-a[1])/L);nn=(u[1],-u[0]);F=Fr('Facade',a,u,nn,z)
                # openings sit on the wall centre line, half a stud inside this edge
                for i,(p,q) in enumerate(gaps(a,u,nn,L,doors[f]+wins[f]+softs[f],0)):F.box('Cladding',p,q,0,.16,0,9,CLAD)
                for l,lo,hi in[(l,0,b.SILL-.2) for l in wins[f]]+[(l,7.2,9) for l in wins[f]]+[(l,6.9,9) for l in doors[f]]:
                    s=[((x-a[0])*u[0]+(y-a[1])*u[1],(x-a[0])*nn[0]+(y-a[1])*nn[1]) for x,y in l.coords]
                    if max(abs(s[0][1]),abs(s[1][1]))<1.2 and min(s[0][0],s[1][0])>-.5 and max(s[0][0],s[1][0])<L+.5:F.box('Cladding',min(s[0][0],s[1][0]),max(s[0][0],s[1][0]),0,.16,lo,hi,CLAD)
                F.box('Plinth',0,L,0,.32,0,.9,PIL) if not any(max(abs((x-a[0])*nn[0]+(y-a[1])*nn[1]) for x,y in l.coords)<1.2 and l.distance(LineString([a,e]))<1.2 for l in doors[f]) else None
                m=max(1,round(L/11))
                for i in range(m+1):
                    s=L*i/m;P=Point(F.p(s,0))
                    if any(P.distance(l)<1.3 for l in doors[f]+wins[f]+softs[f]):continue
                    F.box('Buttress',s-.45,s+.45,0,.55,0,8.1,PIL);F.box('ButtressCap',s-.55,s+.55,0,.7,8.1,8.5,((26,26,32),'Slate'))
    # approach road, gate and lamps
    lx,rx=86,100
    strip('Scenery','Road',(93,-138),(93,9),rx-lx,0,.05,(56,54,58),'Cobblestone',**deco)
    for x in(lx-.6,rx+.6):
        for i in range(9):
            y0=-138+16*i;strip('Scenery','RoadKerb',(x,y0),(x,y0+15.4),.8,0,.35,(40,40,46),'Slate',**deco)
    for x in(lx-2,rx+2):
        b.bx('Scenery','GatePost',x-1.3,-21.3,x+1.3,-18.7,0,9,(38,37,44),'Basalt');b.bx('Scenery','GateCap',x-1.7,-21.7,x+1.7,-18.3,9,9.8,(28,28,34),'Slate',**deco);add('Scenery','GateSpire',wpos(x,-20,11),(.8,2.6,.8),(26,26,30),'Metal',R=rot(.78,0),**deco)
        for y in(-60,-100):
            b.bx('Scenery','LampPost',x-.2,y-.2,x+.2,y+.2,0,7,(30,30,34),'Metal',CastShadow=False);b.bx('Scenery','LampHead',x-.5,y-.5,x+.5,y+.5,7,8,(255,206,150),'Neon',light=((255,196,140),1.0,30),**deco)
        sg=-1 if x<93 else 1
        for i in range(8):
            x0=x+sg*(1.3+5*i);strip('Scenery','FenceRail',(x0,-20),(x0+sg*5,-20),.15,4.8,5,*IRON,**deco);strip('Scenery','FenceRail',(x0,-20),(x0+sg*5,-20),.15,1,1.2,*IRON,**deco)
            for j in range(4):b.cyl('Scenery','FenceBar',wpos(x0+sg*(.6+1.25*j),-20,2.9),(0,1,0),5.8,.08,*IRON,**deco)
    # ------------------------------------------------------------ outside
    for j,fx in enumerate(b.OUTC,1):
        x0,y0,x1,y1,z=fx;w,d=x1-x0,y1-y0;box_=next(p for p in b.parts if p['folder']==f'Hero/OutRock{j}');h=box_['size'][1];long=w>=d;m=max(1,round(max(w,d)/4.5));turn=((1,0,0),(0,1,0),(0,0,1)) if long else((0,0,1),(0,1,0),(-1,0,0))
        for i in range(m):
            q=((i+.5)/m-.5)*max(w,d);b.HERO.append(dict(name='CragA' if (i+j)%2 else 'CragB',id=f'OutRock{j}' if i==0 else None,pos=wpos((x0+x1)/2+q*long,(y0+y1)/2+q*(not long),z),R=turn,scale=(max(w,d)/m/3.7,h/2.75,min(w,d)/1.9)))
        for i in range(4):boulder(f'Hero/OutRock{j}',R.uniform(x0+.8,x1-.8),R.uniform(y0+.8,y1-.8),z+R.uniform(1,3),min(x1-x0,y1-y0)*.62,((48,50,54),'Rock'))
    sea=((14,22,28),'SmoothPlastic')
    for ix in(0,1):
        for iy in(0,1):add('Sky','Sea',(-850+1700*ix+120,-14,-850+1700*iy),(1700,2,1700),*sea,Reflectance=.12,**deco)
    # rocks and stacks round the edge of the headland
    rk=[0]
    def rocks(x,y,z,s):
        # one modelled lump the size of each block, which stays as the fallback
        rk[0]+=1;i=f'CliffRock{rk[0]}';boulder(f'Hero/{i}',x,y,z,s,((36,38,42),'Rock'));p=b.parts[-1];b.HERO.append(dict(name='Boulder',id=i,pos=p['pos'],R=p['R'],scale=tuple(v*.56 for v in p['size'])))
    for i in range(26):rocks(-112+R.uniform(-8,2),-140+395*i/25,R.uniform(-3,3),R.uniform(12,20))
    for i in range(20):
        for y in(-148,263):rocks(-105+307*i/19,y+R.uniform(-5,5),R.uniform(-4,3),R.uniform(12,20))
    for i in range(18):
        t=R.uniform(0,2*math.pi);d=R.uniform(420,700);h=R.uniform(50,130);add('Scenery','SeaStack',(d*math.cos(t),h/2-20,d*math.sin(t)),(R.uniform(26,60),h,R.uniform(26,60)),(24,25,30),'Rock',R=rot(R.uniform(0,3),R.uniform(-.12,.12)),**deco)
    # surf line on the beach
    for i in range(14):strip('Scenery','Surf',(332+R.uniform(-3,3),-140+28*i),(332+R.uniform(-3,3),-112+28*i),1.5,-10,-9.95,(90,100,104),'SmoothPlastic',Transparency=.4,**deco)
    # dead pines
    solidish=unary_union([b.f1.buffer(10),b.TR.buffer(8),b.RAV.buffer(6)]+[Point(p).buffer(14) for p in b.SPAWN.values()]+[box(*q[:4]).buffer(4) for q in b.OUTC]);k=0
    while k<46:
        x,y=R.uniform(-100,196),R.uniform(-134,250)
        if solidish.contains(Point(x,y)) or (62<x<124 and y<20):continue
        k+=1;h=R.uniform(16,30);le=(R.uniform(-.08,.08),1,R.uniform(-.08,.08));cm=((32,27,26),'Wood')
        b.cyl('Scenery','PineTrunk',wpos(x,y,h/2-.5),le,h,R.uniform(.45,.75),*cm,CastShadow=False)
        for j in range(5):
            zz=h*(.35+.13*j);t=R.uniform(0,6.28);L=(1-.13*j)*R.uniform(3.5,6.5);v=(math.cos(t),R.uniform(.05,.4),math.sin(t));p=wpos(x,y,zz);m=math.sqrt(sum(q*q for q in v));b.cyl('Scenery','PineBranch',tuple(p[i]+v[i]/m*L/2 for i in range(3)),v,L,.16,*cm,**deco)

def ceiling_light(b,f,x,y,k,n,i):
    """a soft pool of light with a weak fill, so corners stay dark but never black. Only working rooms and stairs show a fitting,
    a small caged lamp fixed flat to the ceiling: nothing hangs anywhere, and the good rooms are seen to be lit by their wall lights."""
    z=b.FY[f]+9;d=dict(CanCollide=False,CastShadow=False);b1=f=='B1';col=(255,218,160) if k=='stair' else (196,214,196) if k=='cave' else(236,216,172) if b1 else (244,222,176) if THEME.get(n)=='lab' else(255,208,146)
    if f=='2F' and k=='round':z+=7
    show=k=='stair' or THEME.get(n) not in TIMBER and k not in('cave','round')
    e=dict(spot=(col,2.1,24,118),light=(col,.5,24),**d)
    if show:
        m=f'CeilingLamp{i}';b.HERO.append(dict(name='Bulkhead',id=m,pos=b.wpos(x,y,z),R=((1,0,0),(0,0,-1),(0,1,0)),scale=(1.5,1.5,1)));b.bx(f'Hero/{m}','Lamp',x-.5,y-.35,x+.5,y+.35,z-.3,z-.05,col,'Neon',**d)
    b.bx(f'{f}/Lamps','LampLight',x-.1,y-.1,x+.1,y+.1,z-1.45,z-1.25,col,'SmoothPlastic',Transparency=1,**e)
