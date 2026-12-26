"""Dirt, damp, cracks and wall charts, drawn here and packed as text for meshprops.lua. Writes textures.json and previews."""
import numpy as np,json,math,sys,random
from PIL import Image,ImageDraw,ImageFilter
from scipy.ndimage import gaussian_filter,zoom
rng=np.random.default_rng(4);random.seed(4);N=256;OUT={}
ALPHA=''.join(chr(i) for i in range(35,127) if chr(i) not in '\\]')
def fbm(w,h,s0=4,oct=6,p=.55):
    a=np.zeros((h,w));k=1.
    for o in range(oct):
        n=s0*2**o;g=rng.random((n+3,n+3));z=zoom(g,(h/(n)+0.,w/(n)+0.),order=1 if n>64 else 3)[:h,:w];a+=k*z;k*=p
    a-=a.min();return a/a.max()
Y,X=np.mgrid[0:N,0:N]/(N-1.);rad=np.hypot(X-.5,Y-.5)*2
def edge(e=.07):return np.clip(np.minimum(np.minimum(X,1-X),np.minimum(Y,1-Y))/e,0,1)
def side(e=.12):return np.clip(np.minimum(X,1-X)/e,0,1)
def mask(name,a,rgb,rough=None):
    a=np.clip(a,0,1);q=np.round(a*(len(ALPHA)-1)).astype(int);OUT[name]=dict(w=a.shape[1],h=a.shape[0],rgb=rgb,rough=rough,data=''.join(ALPHA[i] for i in q.ravel()));Image.fromarray((255-200*a).astype('uint8')).save(f'/tmp/u/tx_{name}.png')
f1,f2,f3=fbm(N,N),fbm(N,N,8),fbm(N,N,3)
mask('dirtlow',side()*np.clip((Y**2.2)*1.15*(.35+f1)+.55*(f2>.62)*Y*f1-.08,0,.86),[26,22,18]) # against the floor
st=np.clip(fbm(N,N,6)[0:1,:]*1.6-.6,0,1);ln=.25+.75*fbm(N,N,5)[5:6,:]
mask('dirthigh',side()*np.clip(.5*(1-Y)**3*(.4+f1)+.75*st*np.clip(1-Y/ln,0,1)*(.5+.5*f2)+.22*np.clip(f3-.55,0,1),0,.8),[34,28,22])
lk=np.zeros((N,N))
for x0,w,l,s in((.32,.035,.8,.9),(.45,.02,.95,.8),(.52,.05,.55,1),(.68,.018,.7,.7),(.6,.012,.9,.6)):
    c=x0+.012*np.sin(9*Y+x0*30)+.02*(fbm(N,N,3)-.5);lk=np.maximum(lk,s*np.exp(-((X-c)/w)**2)*np.clip((l-Y)/.35,0,1)*(.5+.5*f2))
mask('leak',np.clip(lk+.7*np.clip(1-np.hypot((X-.5)/.42,Y/.2),0,1)*(.4+f1),0,.88)*side(.05),[58,42,26])
mask('stain',np.clip(1.5*(f1*.75+.5-rad),0,1)*(.35+.65*f2)*.75*edge(),[28,24,20])
mask('scuffs',np.clip(sum(np.exp(-(((X-a)*math.cos(t)+(Y-b)*math.sin(t))/.006)**2)*np.clip(1-np.abs(-(X-a)*math.sin(t)+(Y-b)*math.cos(t))/l,0,1)*.6 for a,b,t,l in[(rng.uniform(.2,.8),rng.uniform(.2,.8),rng.uniform(0,3.1),rng.uniform(.05,.25)) for _ in range(26)])+.55*np.clip(f1-.45,0,1)*np.clip(1.2-rad,0,1),0,.7)*edge(),[22,20,18])
ed=np.abs(1.5*(f1*.75+.5-rad)-.5)
mask('puddle',np.clip(6*(f3*.8+.42-rad),0,1)*.72*edge(),[16,18,18],.04)
mask('soot',np.clip(1.25-rad*1.15+(f1-.5)*.9,0,1)**1.4*.93*edge(),[9,8,8])
im=Image.new('L',(N*2,N*2),0);d=ImageDraw.Draw(im)
def crack(x,y,a,w,n):
    for _ in range(n):
        a+=random.gauss(0,.33);L=random.uniform(7,18);q=(x+L*math.cos(a),y+L*math.sin(a));d.line((x,y,*q),fill=235,width=max(1,int(w)));x,y=q;w*=.965
        if random.random()<.17 and w>1:crack(x,y,a+random.choice((-1,1))*random.uniform(.5,1.1),w*.65,int(n*.5))
for a in(.7,1.5,2.4,-2.2):crack(N,N*.7,a,5,22)
mask('crack',np.asarray(im.filter(ImageFilter.GaussianBlur(.8)).resize((N,N),Image.LANCZOS))/255.*edge(.02)*.95,[18,16,15])
# ---- charts: aged paper with ink drawings, packed as a small palette
def chart(name,draw,paper=(196,180,146),W=192,H=248):
    im=Image.new('RGB',(W*3,H*3),paper);d=ImageDraw.Draw(im);draw(d,W*3,H*3,(52,42,36));a=np.asarray(im.resize((W,H),Image.LANCZOS)).astype(float)
    n=np.asarray(Image.fromarray((fbm(256,256)*255).astype('uint8')).resize((W,H)))/255.;yy,xx=np.mgrid[0:H,0:W];v=np.minimum(np.minimum(xx,W-xx)/W,np.minimum(yy,H-yy)/H);a*=(.66+.34*n)[...,None]*(.62+.38*np.clip(v*7,0,1))[...,None]
    q=Image.fromarray(a.clip(0,255).astype('uint8')).quantize(len(ALPHA));pal=q.getpalette()[:3*len(ALPHA)];px=np.asarray(q);OUT[name]=dict(w=W,h=H,palette=pal,data=''.join(ALPHA[i] for i in px.ravel()));q.convert('RGB').save(f'/tmp/u/tx_{name}.png')
def sky(d,W,H,ink):
    c=(W/2,H*.44);r=W*.42
    for k in(1,.97,.72,.46,.2):d.ellipse((c[0]-r*k,c[1]-r*k,c[0]+r*k,c[1]+r*k),outline=ink,width=2)
    for i in range(24):t=math.pi*i/12;d.line((c[0]+r*.2*math.cos(t),c[1]+r*.2*math.sin(t),c[0]+r*math.cos(t),c[1]+r*math.sin(t)),fill=ink,width=1)
    for _ in range(11):
        t=random.uniform(0,6.28);p=[];k=random.uniform(.3,.8)
        for _ in range(random.randint(3,6)):t+=random.uniform(.07,.2);k=min(.93,max(.22,k+random.uniform(-.12,.12)));p.append((c[0]+r*k*math.cos(t),c[1]+r*k*math.sin(t)))
        d.line(p,fill=(120,36,28),width=2);[d.ellipse((x-s,y-s,x+s,y+s),fill=ink) for (x,y) in p for s in[random.choice((4,5,7))]]
    [d.line((W*.2,H*(.84+.025*i),W*random.uniform(.55,.8),H*(.84+.025*i)),fill=ink,width=2) for i in range(4)]
def ecl(d,W,H,ink):
    for i in range(7):
        t=i/6;x=W*(.13+.74*t);y=H*(.2+.12*math.sin(math.pi*t));r=W*.055;d.ellipse((x-r,y-r,x+r,y+r),fill=(150,52,34),outline=ink,width=2);o=(i-3)*r*.62;d.ellipse((x-r+o,y-r-abs(o)*.1,x+r+o,y+r-abs(o)*.1),fill=(28,24,24))
    c=(W/2,H*.6);r=W*.27
    for i in range(72):t=math.pi*i/36;l=random.uniform(1.12,1.5);d.line((c[0]+r*math.cos(t),c[1]+r*math.sin(t),c[0]+r*l*math.cos(t),c[1]+r*l*math.sin(t)),fill=(150,60,38),width=3)
    d.ellipse((c[0]-r,c[1]-r,c[0]+r,c[1]+r),fill=(24,21,21),outline=(168,72,44),width=5);[d.line((W*.15,H*(.88+.025*i),W*random.uniform(.5,.85),H*(.88+.025*i)),fill=ink,width=2) for i in range(3)]
def scope(d,W,H,ink):
    ink=(190,196,200)
    for i in range(0,W,24):d.line((i,0,i,H),fill=(64,82,98))
    for i in range(0,H,24):d.line((0,i,W,i),fill=(64,82,98))
    q=lambda *p:d.line([(W*x,H*y) for x,y in p],fill=ink,width=3);q((.2,.72),(.68,.18),(.8,.25),(.32,.79),(.2,.72));q((.16,.8),(.24,.72),(.29,.76),(.21,.84),(.16,.8));q((.3,.9),(.47,.5),(.56,.5),(.7,.9),(.3,.9))
    for x,y,r in((.51,.5,.11),(.51,.5,.05),(.74,.215,.03)):d.ellipse((W*(x-r),H*y-W*r,W*(x+r),H*y+W*r),outline=ink,width=3)
    q((.1,.95),(.9,.95));q((.86,.2),(.86,.9));[q((.84,.2+.07*i),(.88,.2+.07*i)) for i in range(11)]
chart('chartsky',sky);chart('chartecl',ecl,(188,170,138));chart('chartscope',scope,(38,56,74))
json.dump(OUT,open(sys.argv[1],'w'))
S=Image.new('RGB',(5*200,3*250),(90,90,90))
for i,n in enumerate(OUT):S.paste(Image.open(f'/tmp/u/tx_{n}.png').convert('RGB').resize((196,246)),(i%5*200,i//5*250))
S.save('/tmp/u/tx.png');print({n:len(o['data']) for n,o in OUT.items()})
