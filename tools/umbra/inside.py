"""Carries the Telescope Deck's look into every other room (Mark, Dec 26): dark cut stone or slate-blue plaster, black timber, amber
lanterns with real shadows, polished brass, a cold breath of fill, and the red eclipse through the windows that face it.
Runs after aura.dress. Moves nothing a player can touch: only colours, wall lamps and lights."""
import math
from shapely.geometry import Point
from aura import LAMP,RED
COLD=(160,176,208)
PLASTER=(158,160,170);STONEWALL=(166,170,184)  # multiplied with the painted plaster and stone
BLACKWOOD=(50,33,27);INK=(44,52,54);TRIM=(25,19,19);IRON=(24,25,29)
def dress(b,art):
    P,H=b.parts,b.HERO;CX,CY=b.CX,b.CY;n_={}
    where={f:[(n,k,g) for n,k,g in b.RM[f] if k!='out'] for f in b.FY}
    def room(f,x,y,pad=0):return next(((n,k) for n,k,g in where[f] if g.buffer(pad).contains(Point(x,y))),(None,None))
    at=lambda p:(p['pos'][0]+CX,CY-p['pos'][2])
    floor=lambda h:'B1' if h<-.5 else '1F' if h<9.5 else '2F'
    fancy=lambda n:art.THEME.get(n) in('lux','carpet','lab')
    ondeck=lambda x,y,f:f=='2F' and math.hypot(x-CX,y-CY)<22.4
    for p in P:
        fold=p['folder'];f=fold[:2]
        if f not in b.FY:
            if p['name']=='StairWall':p['color']=(96,100,114)
            continue
        x,y=at(p);nm=p['name']
        if nm=='DeckFloor':p['color']=(168,165,173) # the painted concrete got darker for the other rooms: this one stays as it was
        elif nm in('Wall','StubWall','DoorHeader','WindowHeader','WindowSill'):
            # plaster wherever a furnished room looks at it, the deck's cut stone in halls, stores and below ground
            X=(p['R'][0][2],-p['R'][2][2]);s=p['size'][0]/2-.4;U=(p['R'][0][0],-p['R'][2][0])
            near={room(f,x+X[0]*d+U[0]*s*t,y+X[1]*d+U[1]*s*t)[0] for d in(1.2,-1.2) for t in(-1,-.5,0,.5,1)}-{None}
            if f=='B1' or not any(fancy(n) for n in near):p['color'],p['mat']=STONEWALL,'Cobblestone'
            else:p['color']=PLASTER
        elif nm=='Wainscot':p['color']=BLACKWOOD if p['color']==art.WALNUT[0] else INK
        elif nm in('WainscotCap','Cornice','DoorFrame','Beam'):p['color']=TRIM if p['color']==art.TRIM[0] else IRON
        elif nm=='WindowLight':
            # Roblox parts look along -Z: windows on the eclipse's side let its red in, the others the blue dusk
            d=(-p['R'][0][2],-p['R'][2][2]);e=b.EDIR;m=math.hypot(*d)*math.hypot(e[0],e[2]);red=-(d[0]*e[0]+d[1]*e[2])/m>.55
            q=p['k']['beam'];p['k']['beam']=(RED,2.6,30,q[3]) if red else((134,160,214),2.0,28,q[3]);n_['red' if red else 'blue']=n_.get('red' if red else 'blue',0)+1
        elif nm=='LampLight' and not ondeck(x,y,f):
            k=p['k']
            if 'spot' in k: # the flat pool from the ceiling was what washed every room beige
                n,kd=room(f,x,y,.5);work=kd=='stair' or art.THEME.get(n) not in art.TIMBER and kd not in('cave','round')
                k['spot']=((255,196,132),2.9 if art.THEME.get(n)=='lab' else 2.1,26,120) if work else(COLD,.8,24,124)
                k['light']=(COLD,.62,26)
            elif 'glow' in k:
                n,_=room(f,x,y,.5);k['glow']=(LAMP,1.25,20)
    # shaded wall lights become the deck's brass lanterns
    for h in H:
        if h['name']=='Sconce':
            h['name']='Lantern';R=h['R'];h['pos']=tuple(h['pos'][i]+R[i][2]*.8 for i in range(3));h['pos']=(h['pos'][0],h['pos'][1]-.1,h['pos'][2]);n_['Lantern']=n_.get('Lantern',0)+1
    print('inside',n_)
