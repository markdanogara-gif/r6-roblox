"""Shared shapes for the Blender props: every finish of a prop becomes one mesh. Z up here, Roblox axes on export."""
import bpy,bmesh,math,json,random
from mathutils import Matrix,Vector,noise
OUT={}
class Prop:
    def __init__(s,name):s.name=name;s.b={}
    def bm(s,m):return s.b.setdefault(m,bmesh.new())
    def put(s,m,src,M=Matrix()):
        me=bpy.data.meshes.new('t');src.transform(M);src.to_mesh(me);src.free();s.bm(m).from_mesh(me);bpy.data.meshes.remove(me)
    def lathe(s,m,prof,M=Matrix(),n=40):
        """prof: (axis,radius) pairs, turned round local Z"""
        b=bmesh.new();rings=[]
        for a,r in prof:rings.append([b.verts.new((r*math.cos(2*math.pi*i/n),r*math.sin(2*math.pi*i/n),a)) for i in range(n)] if r>1e-4 else [b.verts.new((0,0,a))])
        for p,q in zip(rings,rings[1:]):
            for i in range(n):
                j=(i+1)%n
                if len(p)==1 and len(q)==1:continue
                if len(p)==1:b.faces.new((p[0],q[j],q[i]))
                elif len(q)==1:b.faces.new((p[i],p[j],q[0]))
                else:b.faces.new((p[i],p[j],q[j],q[i]))
        s.put(m,b,M)
    def box(s,m,size,M=Matrix(),bev=.06):
        b=bmesh.new();bmesh.ops.create_cube(b,size=1);bmesh.ops.scale(b,vec=size,verts=b.verts)
        if bev:bmesh.ops.bevel(b,geom=b.edges[:],offset=bev,segments=1,affect='EDGES')
        s.put(m,b,M)
    def torus(s,m,R,r,M=Matrix(),n=40,k=8):
        b=bmesh.new();g=[[b.verts.new(((R+r*math.cos(2*math.pi*j/k))*math.cos(2*math.pi*i/n),(R+r*math.cos(2*math.pi*j/k))*math.sin(2*math.pi*i/n),r*math.sin(2*math.pi*j/k))) for j in range(k)] for i in range(n)]
        for i in range(n):
            for j in range(k):b.faces.new((g[i][j],g[(i+1)%n][j],g[(i+1)%n][(j+1)%k],g[i][(j+1)%k]))
        s.put(m,b,M)
    def ball(s,m,r,M=Matrix(),sub=1):
        b=bmesh.new();bmesh.ops.create_icosphere(b,subdivisions=sub,radius=r);s.put(m,b,M)
    def rod(s,m,p,q,r,n=10):
        p,q=Vector(p),Vector(q);d=q-p;s.lathe(m,[(0,0),(0,r),(d.length,r),(d.length,0)],Matrix.Translation(p)@d.to_track_quat('Z','Y').to_matrix().to_4x4(),n)
    def page(s,m,w,h,M=Matrix(),curl=.1,n=4,th=.012):
        """a bent sheet: paper, cloth, rugs"""
        b=bmesh.new();R=random;a,c,d=R.uniform(-1,1),R.uniform(-1,1),R.uniform(0,6);f=lambda u,v:curl*(abs(a)*u*u+.6*abs(c)*v*v+.5*abs(u*v)*c+.12*math.sin(3*u+d))
        g=[[[b.verts.new((w/2*(2*i/n-1),h/2*(2*j/n-1),f(2*i/n-1,2*j/n-1)+z)) for j in range(n+1)] for i in range(n+1)] for z in(0,th)]
        for i in range(n):
            for j in range(n):b.faces.new((g[1][i][j],g[1][i+1][j],g[1][i+1][j+1],g[1][i][j+1]));b.faces.new((g[0][i][j],g[0][i][j+1],g[0][i+1][j+1],g[0][i+1][j]))
        e=[(i,0) for i in range(n)]+[(n,j) for j in range(n)]+[(i,n) for i in range(n,0,-1)]+[(0,j) for j in range(n,0,-1)]
        for (i,j),(k,l) in zip(e,e[1:]+e[:1]):b.faces.new((g[0][i][j],g[0][k][l],g[1][k][l],g[1][i][j]))
        s.put(m,b,M)
    def tube(s,m,pts,r,k=6):
        P=[Vector(q) for q in pts];b=bmesh.new();rings=[]
        for i,q in enumerate(P):
            d=(P[min(i+1,len(P)-1)]-P[max(i-1,0)]).normalized();x=d.orthogonal().normalized() if not rings else (px-d*px.dot(d)).normalized();px=x;y=d.cross(x);rings.append([b.verts.new(q+r*(math.cos(2*math.pi*j/k)*x+math.sin(2*math.pi*j/k)*y)) for j in range(k)])
        for u,v in zip(rings,rings[1:]):
            for j in range(k):b.faces.new((u[j],u[(j+1)%k],v[(j+1)%k],v[j]))
        b.faces.new(rings[0][::-1]);b.faces.new(rings[-1]);s.put(m,b)
    def prism(s,m,poly,th,M=Matrix()):
        b=bmesh.new();lo=[b.verts.new((x,y,0)) for x,y in poly];hi=[b.verts.new((x,y,th)) for x,y in poly];n=len(poly);b.faces.new(lo[::-1]);b.faces.new(hi)
        for i in range(n):b.faces.new((lo[i],lo[(i+1)%n],hi[(i+1)%n],hi[i]))
        s.put(m,b,M)
    def chunk(s,m,r,M=Matrix(),sub=1,flat=.7):
        """a broken lump"""
        b=bmesh.new();bmesh.ops.create_icosphere(b,subdivisions=sub,radius=r)
        for v in b.verts:v.co*=random.uniform(.62,1.15);v.co.z*=flat
        s.put(m,b,M)
    def gear(s,m,R,th,teeth,M=Matrix(),spokes=6):
        b=bmesh.new();o=[];n=teeth*4
        for i in range(n):
            r=R if i%4 in(0,1) else R*.9;t=2*math.pi*(i-.5+(.18 if i%4==0 else -.18 if i%4==1 else 0))/n;o.append((r*math.cos(t),r*math.sin(t)))
        ri=R*.72;inn=[(ri*math.cos(2*math.pi*(i-.5)/n),ri*math.sin(2*math.pi*(i-.5)/n)) for i in range(n)]
        V=[[b.verts.new((x,y,z)) for x,y in L] for z in(-th/2,th/2) for L in(o,inn)]
        for i in range(n):
            j=(i+1)%n;b.faces.new((V[0][i],V[0][j],V[2][j],V[2][i]));b.faces.new((V[1][j],V[1][i],V[3][i],V[3][j]));b.faces.new((V[2][i],V[2][j],V[3][j],V[3][i]));b.faces.new((V[0][j],V[0][i],V[1][i],V[1][j]))
        s.put(m,b,M)
        for i in range(spokes):
            t=2*math.pi*i/spokes;s.box(m,(R*.6,R*.11,th*.7),M@Matrix.Rotation(t,4,'Z')@Matrix.Translation((R*.44,0,0)),.03)
        s.lathe(m,[(-th*.9,0),(-th*.9,R*.17),(-th*.7,R*.2),(th*.7,R*.2),(th*.9,R*.17),(th*.9,0)],M,20)
    def done(s):
        out={}
        for m,b in s.b.items():
            bmesh.ops.remove_doubles(b,verts=b.verts,dist=1e-4);bmesh.ops.recalc_face_normals(b,faces=b.faces)
            bmesh.ops.triangulate(b,faces=b.faces);bmesh.ops.split_edges(b,edges=[e for e in b.edges if len(e.link_faces)!=2 or e.calc_face_angle(3)>math.radians(45)])
            b.verts.index_update();me=bpy.data.meshes.new(s.name+'_'+m);b.to_mesh(me);ob=bpy.data.objects.new(me.name,me);bpy.context.scene.collection.objects.link(ob)
            out[m]=dict(v=[[round(v.co.x,4),round(v.co.z,4),round(-v.co.y,4)] for v in b.verts],f=[[l.index for l in f.verts] for f in b.faces]);print(s.name,m,len(b.verts),'verts',len(b.faces),'tris')
        OUT[s.name]=out
T=Matrix.Translation;RX=lambda a:Matrix.Rotation(math.radians(a),4,'X');RY=lambda a:Matrix.Rotation(math.radians(a),4,'Y');RZ=lambda a:Matrix.Rotation(math.radians(a),4,'Z')
