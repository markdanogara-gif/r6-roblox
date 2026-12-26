"""3D walk test on the generated parts: 0.5 stud grid, 5 stud tall body, 0.9 radius, no jumping, max step 0.75."""
import json,sys,numpy as np
sys.path.insert(0,__file__.rsplit('/',1)[0])
from layout_v4 import *
from shapely import contains_xy
from scipy.ndimage import binary_dilation
parts=json.load(open('/tmp/u/parts.json'));pts=json.load(open('/tmp/u/pts.json'))
r=.5;x0,y0,z0=-30,-108,-11.5;NX,NY,NZ=690,710,140;dz=.25
gx=x0+(np.arange(NX)+.5)*r;gy=y0+(np.arange(NY)+.5)*r;gz=z0+(np.arange(NZ)+.5)*dz
S=np.zeros((NX,NY,NZ),bool)
for p in parts:
    if not p['k'].get('CanCollide',True) or p['folder']=='Sky':continue
    R=np.array(p['R']);h=np.array(p['size'])/2;c=np.array(p['pos']);e=np.abs(R)@h
    cx,cy=c[0]+C[0],C[1]-c[2];lo=[cx-e[0],cy-e[2],c[1]-e[1]];hi=[cx+e[0],cy+e[2],c[1]+e[1]]
    a=[max(0,int(np.floor((l-o)/s))-1) for l,o,s in zip(lo,(x0,y0,z0),(r,r,dz))];b=[min(n,int(np.ceil((q-o)/s))+1) for q,o,s,n in zip(hi,(x0,y0,z0),(r,r,dz),(NX,NY,NZ))]
    if any(i>=j for i,j in zip(a,b)):continue
    X,Y,Z=np.meshgrid(gx[a[0]:b[0]],gy[a[1]:b[1]],gz[a[2]:b[2]],indexing='ij')
    d=np.stack([X-C[0]-c[0],Z-c[1],C[1]-Y-c[2]],-1)@R
    m=(np.abs(d)<=h+1e-6).all(-1)
    if p['shape']=='Wedge':m&=(d[...,1]/h[1])<=(d[...,2]/h[2])+1e-6
    if p['shape']=='Cylinder':m&=d[...,1]**2+d[...,2]**2<=h[1]**2
    S[a[0]:b[0],a[1]:b[1],a[2]:b[2]]|=m
disk=np.array([[i*i+j*j<=3.3 for j in range(-2,3)] for i in range(-2,3)])[:,:,None]
fat=binary_dilation(S,disk)
def clear(V,lo,hi): # no solid in cells k+lo..k+hi
    c=np.concatenate([np.zeros((NX,NY,1),np.int16),np.cumsum(V,2,dtype=np.int16)],2);k=np.arange(NZ);a=np.clip(k+lo,0,NZ);b=np.clip(k+hi+1,0,NZ);return c[:,:,b]==c[:,:,a]
stand=np.zeros_like(S);stand[:,:,1:]=S[:,:,:-1]&~S[:,:,1:]
stand&=clear(S,0,19)&clear(fat,6,19)
reach=np.zeros_like(S)
sp=[(n,int((x-x0)/r),int((y-y0)/r),int(round((z-z0)/dz))) for n,(x,y),z in pts]
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
idx=np.full(S.shape,-1,np.int32);cells=np.nonzero(stand);nc=len(cells[0]);idx[cells]=np.arange(nc)
A=[];Bn=[]
for di,dj in((1,0),(0,1)):
    for dk in range(-3,4): # a step of at most 3 cells = 0.75 stud up or down
        i2,j2,k2=cells[0]+di,cells[1]+dj,cells[2]+dk;ok=(i2<NX)&(j2<NY)&(k2>=0)&(k2<NZ)
        t2=np.full(nc,-1);t2[ok]=idx[i2[ok],j2[ok],k2[ok]];g=t2>=0;A.append(np.flatnonzero(g));Bn.append(t2[g])
A=np.concatenate(A);Bn=np.concatenate(Bn)
_,lab=connected_components(coo_matrix((np.ones(len(A),bool),(A,Bn)),shape=(nc,nc)),directed=False)
n,i,j,k=sp[0];ks=np.flatnonzero(stand[i,j]);home=lab[idx[i,j,ks[np.abs(ks-k).argmin()]]]
reach[cells]=lab==home
print('standable cells',nc,'reached',int(reach.sum()))
XX,YY=np.meshgrid(gx,gy,indexing='ij');bad=0;Z={'B1':-10,'1F':0,'2F':10}
for f in ROOMS:
    k=int(round((Z[f]-z0)/dz));lv=slice(k-1,k+3)
    for n,t,g in rooms(f):
        m=contains_xy(g,XX,YY);can=stand[:,:,lv].any(2)&m;got=reach[:,:,lv].any(2)&m
        q=got.sum()/max(1,can.sum())
        if q<.95 or can.sum()/max(1,m.sum())<.3:print('CHECK',f,n,'reachable',round(q,2),'standable',round(can.sum()/m.sum(),2));bad+=1
for n,i,j,k in sp:
    ok=reach[max(0,i-2):i+3,j-2:j+3,max(0,k-3):k+4].any() if i<NX else 'outside grid'
    print('spot',n,ok)
print('rooms failing',bad)
