import bpy,math,re,sys
from pathlib import Path
from math import sin,cos,pi
from mathutils import Vector
bpy.ops.wm.read_factory_settings(use_empty=True)
root=Path(sys.argv[-1])
src=root/'src/shared/Guns'
alphabet=re.search('local ALPHABET = "([^"]+)',(src/'Skin.lua').read_text()).group(1)
base=len(alphabet)
def pack(n):return alphabet[n//base]+alphabet[n%base]
def q(x):return pack(round(min(1,max(0,x))*(base*base-1)))
def vec(v):return 'V('+','.join('%.6f'%x for x in v)+')'
out=['local V=Vector3.new','return {']
for big in (False,True):
 name='Bore25' if big else 'Bore15'
 col=bpy.data.collections.new(name);bpy.context.scene.collection.children.link(col)
 offset=.28 if big else -.28
 aim=.091 if not big else .086 # radius of the opening you look through
 def mesh(label,v,f,shade):
  # Clear the whole rear aperture from the 2.5x ADS eye, including rail and fasteners.
  if big:
   def flare(x,y,z):
    depth=max(0,.043-z)
    if label=='Riser': return (x,y-.13*depth if y>.05 else y,z)
    if label=='Rail shoe': return (x,y,z)
    if label in ('Lug','Socket'):
     shift=.126*depth+.006
     return (x+math.copysign(shift*.707,x),y+math.copysign(shift*.707,y-.212),z)
    if label in ('Ear','Inset'): return (x,y,z)
    scale=1+depth*1.62
    return (x*scale,.212+(y-.212)*scale,z)
   v=[flare(*pt) for pt in v]
  else:
   # The 1.5x sits close to the eye (.54) and opens forward with the view, so the ring you see has no tunnel behind it.
   def flare(x,y,z):
    depth=max(0,.043-z)
    if label=='Riser': return (x,y-.2*depth if y>.05 else y,z)
    if label in ('Rail shoe','Adjuster','Stem'): return (x,y,z)
    scale=1+depth*1.92
    return (x*scale,.212+(y-.212)*scale,z)
   v=[flare(*pt) for pt in v]
  m=bpy.data.meshes.new(label);m.from_pydata(v,[],f);m.update()
  o=bpy.data.objects.new(label,m);col.objects.link(o);o.location.x=offset
  mat=bpy.data.materials.get(shade) or bpy.data.materials.new(shade)
  mat.diffuse_color=dict(body=(.14,.095,.06,1) if big else (.027,.031,.035,1),edge=(.075,.078,.08,1),black=(.009,.01,.013,1))[shade]
  mat.metallic=.78;mat.roughness=.36;m.materials.append(mat)
 def ring(label,r,R,z,Z,shade='body',n=32,x=0,y=.212):
  b=min(.003,(R-r)/4,(Z-z)/4)
  profile=[(r,z+b),(r+b,z),(R-b,z),(R,z+b),(R,Z-b),(R-b,Z),(r+b,Z),(r,Z-b)]
  vs=[(x+a*cos(i*2*pi/n),y+a*sin(i*2*pi/n),d) for a,d in profile for i in range(n)]
  fs=[(j*n+i,j*n+(i+1)%n,(j+1)%8*n+(i+1)%n,(j+1)%8*n+i) for j in range(8) for i in range(n)]
  mesh(label,vs,fs,shade)
 def block(label,x,y,z,w,h,d,shade='body'):
  mesh(label,[(x+a*w/2,y+b*h/2,z+c*d/2) for c in (-1,1) for a,b in [(-1,-1),(1,-1),(1,1),(-1,1)]],[(3,2,1,0),(4,5,6,7)]+[(i,(i+1)%4,4+(i+1)%4,4+i) for i in range(4)],shade)
 front=-.36 if big else -.13
 ring('Barrel',.091 if big else .093,.113,front,.021)
 ring('Eyecup',aim,.12,-.048,.036,'black')
 ring('Rim',aim,aim+.009,.035,.043,'edge')
 ring('Objective',.093,.124,front-.025,front+.049)
 ring('Collar',.11,.126,*((-.114,-.081) if big else (-.078,-.052)),'edge')
 block('Rail shoe',0,.02,-.095,.175,.04,.28,'black')
 block('Riser',0,.069,-.095 if big else -.06,.113,.079,.205 if big else .18)
 for j in range(4 if big else 3):
  a=(45+j*90 if big else 90+j*120)*pi/180
  x,y=.119*cos(a),.212+.119*sin(a)
  ring('Lug',.011,.027,-.058,.028,'body',12,x,y)
  ring('Socket',.002,.017,.024,.033,'black',6,x,y)
 if big:
  for side in [-1,1]:
   block('Ear',.14*side,.212,-.04,.059,.063,.102)
   block('Inset',.145*side,.212,.014,.043,.034,.008,'black')
 else:
  block('Adjuster',-.126,.085,-.086,.058,.054,.064,'edge')
  block('Stem',-.085,.085,-.086,.055,.026,.029)
 pts=[];norm=[];uv=[];tri=[]
 for o in col.objects:
  m=o.data;m.calc_loop_triangles();idx={}
  for t in m.loop_triangles:
   n=t.normal
   for i in t.vertices:
    k=(i,tuple(round(x,4) for x in n))
    if k not in idx:
     idx[k]=len(pts);pts.append(m.vertices[i].co.copy())
     a,b,c=n/sum(abs(x) for x in n)
     if c<0:a,b=math.copysign(1-abs(b),a),math.copysign(1-abs(a),b)
     norm.append(q(a*.5+.5)+q(b*.5+.5));uv.append(''.join(map(q,dict(body=(.13,.46) if big else (.43,.04),black=(.85,.28),edge=(.04,.58))[o.active_material.name])))
    tri.append(pack(idx[k]))
 lo=Vector(map(min,zip(*pts)));hi=Vector(map(max,zip(*pts)));size=hi-lo
 if True:
  from mathutils.bvhtree import BVHTree
  ids=[alphabet.index(x)*base+alphabet.index(y) for x,y in tri]
  tree=BVHTree.FromPolygons(pts,[ids[i:i+3] for i in range(0,len(tri),3)],all_triangles=True)
  eye=Vector((0,.212,.764 if big else .584))
  hits=0
  for j in range(360):
   a=math.radians(j)
   for k in range(1,41):
    r=(.085 if big else .0895)*k/40
    if tree.ray_cast(eye,Vector((r*cos(a),r*sin(a),-.72 if big else -.54)))[0] is not None: hits+=1
  print('Blocked ADS rays:',hits,'of 14400')
  assert hits==0
 print(name,len(pts),len(tri)//3)
 out.append('%s={size=%s,c=%s,verts="%s",uvs="%s",normals="%s",tris="%s"},'%(name,vec(size),vec((hi+lo)/2),''.join(q((p[j]-lo[j])/size[j]) for p in pts for j in range(3)),''.join(uv),''.join(norm),''.join(tri)))
for i,d in enumerate(out[2:],5): (src/f'Skins/Attach_Mesh{i}.lua').write_text('\n'.join(out[:2]+[d,'}']))
if '--blend' in sys.argv: bpy.ops.wm.save_as_mainfile(filepath=str(root/'Umbra Optics v2.blend'))
