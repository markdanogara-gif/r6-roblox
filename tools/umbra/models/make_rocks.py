"""Umbra's rocks, modelled in Blender: chiselled lumps with split faces. Writes rocks.json. Length X, front -Y, floor 0.
RockA and RockB are low clusters 4 x 2 x 2.9 that stand in for a cover box; Boulder is one lump about 2 across, centred on 0."""
import sys,os;sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import bpy;bpy.ops.wm.read_factory_settings(use_empty=True)
from kit import *
U=random.uniform
def lump(p,size,at,sub=4,cuts=16,turn=0,m='rock'):
    """a ball cut flat by random planes, then roughened, so it breaks into faces like real stone"""
    b=bmesh.new();bmesh.ops.create_icosphere(b,subdivisions=sub,radius=1);off=Vector((U(0,50),U(0,50),U(0,50)))
    planes=[(Vector((random.gauss(0,1),random.gauss(0,1),random.gauss(0,.8))).normalized(),U(.58,.86)) for _ in range(cuts)]
    for v in b.verts:
        q=v.co.copy()
        for _ in range(2):
            for n,d in planes:
                h=q.dot(n)-d
                if h>0:q-=n*h
        v.co=q*(1+.1*noise.noise(q*2.3+off)+.045*noise.noise(q*6+off))
    lo=[min(v.co[i] for v in b.verts) for i in range(3)];hi=[max(v.co[i] for v in b.verts) for i in range(3)]
    for v in b.verts:v.co=Vector([((v.co[i]-lo[i])/(hi[i]-lo[i])-.5)*size[i] for i in range(3)])
    p.put(m,b,T(at)@RZ(turn))
random.seed(21)
p=Prop('RockA');lump(p,(2.7,1.9,3.5),(-.55,.05,1.15));lump(p,(2.0,1.6,2.3),(1.0,-.05,.75),turn=14);lump(p,(1.1,.8,.8),(.5,-.75,.2),3,10,30);lump(p,(.7,.6,.5),(-1.65,-.7,.12),3,9);p.done()
p=Prop('RockB');lump(p,(2.4,1.8,2.7),(.75,.05,.95),turn=-10);lump(p,(2.2,1.9,3.3),(-.85,0,1.25),turn=8);lump(p,(.9,.8,.7),(1.55,-.75,.18),3,9);lump(p,(1.2,.7,.6),(-.3,-.8,.12),3,10,-20);p.done()
p=Prop('Boulder');lump(p,(2,2,2),(0,0,0),3,13,m='cliffrock');p.done()
# the same clusters in the headland's near-black stone
for k in'AB':OUT['Crag'+k]={'cliffrock':OUT['Rock'+k]['rock']}
json.dump(OUT,open(sys.argv[1],'w'))
