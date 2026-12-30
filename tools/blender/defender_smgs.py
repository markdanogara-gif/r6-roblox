import bpy, math, sys, re
from mathutils import Vector
from pathlib import Path
from math import sin,cos,pi
root=Path(sys.argv[-1])
src=root/'src/shared/Guns'
bpy.ops.wm.read_factory_settings(use_empty=True)
abc=re.search('local ALPHABET = "([^"]+)',(src/'Skin.lua').read_text()).group(1)
B=len(abc)
def enc(i):return abc[i//B]+abc[i%B]
def q(x):return enc(round(max(0,min(1,x))*(B*B-1)))
def v(a):return 'V('+','.join('%.6f'%x for x in a)+')'
for row,gun in enumerate(['P90'] if '--p90' in sys.argv else ['MP7','MP5','VSN']):
 short=gun=='MP7'; tan=gun=='MP5'; long=gun=='VSN'
 col=bpy.data.collections.new(gun);bpy.context.scene.collection.children.link(col)
 colors=dict(Body=(157,131,90) if tan else (60,57,53) if short else (51,52,55),Black=(26,27,29),Steel=(87,85,82),Mag=(165,126,73) if tan else (55,55,56),Charge=(69,67,62),Accent=(156,48,32),Cut_Optic_Post=(35,34,33))
 groups={}
 def mesh(k,vs,faces):
  m=bpy.data.meshes.new(k);m.from_pydata(vs,[],faces);m.update()
  o=bpy.data.objects.new(k,m);col.objects.link(o);groups.setdefault(k,[]).append(o)
  o.rotation_euler.x=pi/2;o.location.z=2.9-row*1.7
  mat=bpy.data.materials.get(gun+k) or bpy.data.materials.new(gun+k)
  mat.diffuse_color=tuple((c/255)**2.2 for c in colors[k])+(1,);mat.metallic=.55;mat.roughness=.35;m.materials.append(mat)
 def box(k,z,y,d,h,w,x=0,a=0,b=.009):
  b=min(b,h*.35,w*.35)
  ring=[(-w/2+b,-h/2),(w/2-b,-h/2),(w/2,-h/2+b),(w/2,h/2-b),(w/2-b,h/2),(-w/2+b,h/2),(-w/2,h/2-b),(-w/2,-h/2+b)]
  mesh(k,[(x+i,y+j*cos(a)-l*sin(a),z+l*cos(a)+j*sin(a)) for l in [-d/2,d/2] for i,j in ring],[tuple(reversed(range(8))),tuple(range(8,16))]+[(i,(i+1)%8,(i+1)%8+8,i+8) for i in range(8)])
 def tube(k,z,y,d,r,x=0,side=False,n=16):
  pts=[]
  for l in [-d/2,d/2]:
   for i in range(n):
    a=2*pi*i/n;u=r*cos(a);w=r*sin(a)
    pts.append((x+l,y+w,z-u) if side else (x+u,y+w,z+l))
  mesh(k,pts,[tuple(reversed(range(n))),tuple(range(n,n*2))]+[(i,(i+1)%n,(i+1)%n+n,i+n) for i in range(n)])
 if gun=='P90':
  # Sculpt the two open loops as rings, with a radiused rim on each side.
  colors.update(Body=(48,51,52),Mag=(91,83,69),Steel=(105,108,106))
  def loop(z,y,rz,ry,w):
   pts=[];faces=[]
   profile=[(-w,.02),(-w+.02,0),(w-.02,0),(w,.02),(w,.096),(w-.022,.12),(-w+.022,.12),(-w,.096)]
   for i in range(32):
    a=i*pi/16
    for x,d in profile:
     pts.append((x,y+(ry+d)*sin(a),z+(rz+d)*cos(a)))
   for i in range(32):
    for j in range(8):
     a=i*8+j;b=i*8+(j+1)%8
     faces.append((a,(a+8)%256,(b+8)%256,b))
   mesh('Body',pts,faces)
  loop(-.344,-.14,.187,.128,.115)
  loop(.286,-.14,.202,.147,.124)
  box('Body',.735,-.026,.486,.646,.265,b=.056)
  box('Black',.987,-.026,.054,.65,.276,b=.042)
  box('Body',-.018,-.14,.178,.418,.217,a=-.18,b=.049)
  box('Body',-.668,.017,.206,.351,.228,b=.04)
  box('Body',.083,.144,1.75,.29,.246,b=.04)
  box('Black',-.09,.268,1.43,.108,.255)
  box('Mag',-.117,.37,1.27,.107,.202,b=.022)
  for j in range(27):
   box('Mag',-.693+j*.044,.37,.012,.08,.21,a=.28)
  for z in [-.736,.484]:box('Mag',z,.37,.061,.134,.228)
  for s in [-1,1]:
   box('Charge',-.49,.214,.398,.046,.045,s*.142)
   box('Charge',-.643,.213,.089,.07,.083,s*.158)
   for z,y in [(-.685,.063),(.794,.189),(.57,-.238),(-.034,-.222),(.27,-.328)]:
    tube('Steel',z,y,.014,.022,s*.131,True)
    tube('Black',z,y,.016,.011,s*.132,True)
   for z in [-.732,-.218]:box('Black',z,.434,.064,.24,.038,s*.136,a=.18)
  box('Black',-.473,.555,.62,.06,.199)
  for j in range(12):box('Steel',-.745+j*.05,.595,.026,.023,.213)
  for z in [-.737,-.206]:box('Cut_Optic_Post',z,.642,.044,.1,.024)
  box('Black',-.194,-.102,.036,.136,.062,a=.28)
  tube('Black',-.843,.235,.196,.056)
  tube('Steel',-.92,.235,.073,.062)
  tube('Black',-.961,.235,.015,.041)
 else:
  end=[-1.27,-1.85,-2.03][row]; front=end+.26
  # Sculpted upper, lower, rails and ejection port.
  box('Body',-.19,.197,1.13,.278,.233,b=.045)
  box('Body',-.14,.046,.754,.133,.202,b=.022)
  if tan:
   tube('Body',(front+.38)/2,.315,.38-front,.123)
   tube('Black',-.38,.365,.77,.105)
   tube('Accent',-.695,.365,.048,.107)
   tube('Body',(front-.68)/2,.385,-.68-front,.065)
  else:box('Steel' if short else 'Black',-.22,.396,1.08,.126,.205,b=.036)
  box('Body',(front-.51)/2,.232,-.51-front,.27,.229,b=.039)
  if not tan: box('Body',(front-.43)/2,.386,-.43-front,.135,.2,b=.027)
  box('Black',-.246,.271,.541,.075,.012,.118)
  box('Steel',-.21,.268,.375,.045,.013,.126)
  box('Black',-.32,.462,1.08,.036,.137)
  for i in range(15):box('Black',.184-i*.072,.49,.041,.023,.161)
  for s in [-1,1]:
   for i in range(5 if short else 10):
    z=front+.07+i*(-.56-front-.08)/(5 if short else 10)
    box('Black',z,.249,.043 if short else .054,.112,.022,s*.115,.51 if long else 0)
    if long:tube('Black',z,.15,.016,.021,s*.116,True,10)
   for z in [.28,.074,-.395,front+.045]:
    tube('Steel',z,.151,.019,.034,.121*s,True,10);tube('Black',z,.151,.022,.017,.124*s,True,6)
   box('Black',-.061,.102,.169,.035,.02,s*.124,.27)
  tube('Accent',-.123,.151,.012,.012,-.127,True)
  box('Charge',-.73 if tan else -.39,.36,.105,.055,.117,-.14)
  # Grip, guard and trigger.
  box('Body',.05,-.198,.21,.57,.163,a=-.12 if short else -.32,b=.036)
  for j in range(6):box('Black',.062 if short else .06+j*.012,-.137-j*.05,.133,.012,.168)
  box('Black',-.183,-.119,.272,.026,.066)
  box('Black',-.313,-.053,.032,.156,.065,a=-.19)
  box('Black',-.154,-.047,.029,.113,.037,a=.26)
  # Tapered magazine spine with a curved lower section.
  mz=.07 if short else -.55
  if not short:box('Body',mz,-.015,.286,.217,.199,a=.12)
  for i in range(9):
   f=(i+.5)/9
   y=(-.39 if short else -.06)-f*(.48 if short else .84)
   z=mz+(.03*f-.1*f*f if short else -.07*f-.142*f*f)
   box('Mag',z,y,.171 if short else .199,.073 if short else .12,.129,a=.03+.31*f,b=.016)
  box('Mag',z,y-.045,.215 if short else .235,.043,.151,a=.31)
  if short:
   box('Black',-.82,-.177,.142,.57,.142,b=.03)
   for i in range(6):box('Steel',-.813,-.21-i*.039,.142,.013,.146)
   tube('Steel',-.82,.035,.19,.062,0,True)
  # Stock, butt, muzzle and removable sight posts.
  back=[1.08,1.21,1.15][row]
  if long:
   box('Body',.73,.184,.753,.215,.182,b=.028)
   for i in range(11):box('Black',.43+i*.057,.21,.027,.107,.19,a=-.54)
  else:
   for s in [-1,1]:tube('Steel',(.32+back)/2,.226,back-.32,.033,.073*s)
  box('Body',back,.022,.129,.535,.197,a=-.084,b=.034)
  box('Black',back+.065,.016,.052,.54,.208,a=-.084)
  tube('Black',end+.145,.283,.32,.054)
  tube('Steel',end+.064,.283,.118,.069)
  tube('Black',end+.012,.283,.034,.072)
  for z in [front+.04,.128]:
   box('Cut_Optic_Post',z,.5,.068,.117,.062)
   for s in [-1,1]:box('Cut_Optic_Post',z,.577,.063,.092,.018,s*.057)
   box('Cut_Optic_Post',z,.567,.035,.067,.012)
 # Export grouped Blender geometry to the game's mesh format.
 out=['local V=Vector3.new','return {']
 for k,objects in groups.items():
  pts=[];ns=[];ts=[]
  for o in objects:
   m=o.data;m.calc_loop_triangles();seen={}
   for t in m.loop_triangles:
    n=t.normal
    for i in t.vertices:
     key=(i,tuple(round(x,4) for x in n))
     if key not in seen:
      seen[key]=len(pts);pts.append(m.vertices[i].co.copy())
      a,b,c=n/sum(abs(x) for x in n)
      if c<0:a,b=math.copysign(1-abs(b),a),math.copysign(1-abs(a),b)
      ns.append(q(a*.5+.5)+q(b*.5+.5))
     ts.append(enc(seen[key]))
  lo=Vector(map(min,zip(*pts)));hi=Vector(map(max,zip(*pts)));size=hi-lo
  out.append('%s={tint=Color3.fromRGB%s,size=%s,c=%s,verts="%s",uvs="%s",normals="%s",tris="%s"},'%(k,colors[k],v(size),v((hi+lo)/2),''.join(q((p[j]-lo[j])/size[j]) for p in pts for j in range(3)),q(.5)*2*len(pts),''.join(ns),''.join(ts)))
 (src/'Skins'/(gun+'_Mesh1.lua')).write_text('\n'.join(out+['}']))
bpy.context.preferences.filepaths.save_version=0
bpy.ops.wm.save_as_mainfile(filepath=str(root/('models/P90.blend' if '--p90' in sys.argv else 'Defender SMGs.blend')))

