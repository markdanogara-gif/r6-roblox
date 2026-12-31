# Makes the game's thumbnail and icon from the menu background (render-sharp/full.png in the Claude project files) and the operator preview.
# Needs Josefin Sans as jf.ttf (Google Fonts) next to it.
from PIL import Image,ImageDraw,ImageFont,ImageFilter,ImageChops
import numpy as np
from scipy import ndimage as N
bg=Image.open('/mnt/project-files/main-menu/render-sharp/full.png').convert('RGB')
op=Image.open('/home/user/r6-roblox/tools/models/previews/operators.jpg').convert('RGB');k=op.width/2000
def cut(x0,y0,x1,y1,up):
    im=op.crop([int(v*k) for v in(x0,y0,x1,y1)]);a=np.asarray(im).astype(float)
    m=None
    row=np.median(np.concatenate([a[:,:6],a[:,-6:]],1),axis=1)[:,None,:] # background per row
    d=np.abs(a-row).max(2);m=d>22;m=N.binary_closing(m,iterations=2);m=N.binary_fill_holes(m);l,n=N.label(m);m=l==(np.argmax(N.sum(m,l,range(1,n+1)))+1);m=N.binary_erosion(m)
    M=Image.fromarray((m*255).astype('uint8')).resize((im.width*up,im.height*up),Image.LANCZOS).filter(ImageFilter.GaussianBlur(up*.9)).point(lambda v:max(0,min(255,(v-90)*3)))
    return im.resize(M.size,Image.LANCZOS),M
def figure(up):
    im,M=cut(24,50,284,262,up);a=np.asarray(im).astype(float)/255;m=np.asarray(M)/255.
    lum=a.mean(2,keepdims=True);c=a*.4+lum*.6;c=c**1.25*np.array([.55,.5,.62])
    # light from behind: a red edge along the outline
    e=np.clip(m-np.asarray(M.filter(ImageFilter.GaussianBlur(up*3.2)))/255.,0,1)*2.3;yy=np.linspace(1,.35,m.shape[0])[:,None]
    c=c+(e*yy)[...,None]*np.array([1.5,.42,.3]);return Image.fromarray((np.clip(c,0,1)*255).astype('uint8')),M
def font(s,w=700):
    f=ImageFont.truetype('jf.ttf',s)
    try:f.set_variation_by_axes([w])
    except OSError:pass
    return f
def spaced(d,x,y,t,f,fill,sp):
    for ch in t:d.text((x,y),ch,font=f,fill=fill,anchor='ls');x+=d.textlength(ch,font=f)+sp
    return x-sp
def width(d,t,f,sp):return sum(d.textlength(c,font=f)+sp for c in t)-sp
# thumbnail 1920x1080
t=bg.resize((1920,1080),Image.LANCZOS)
a=np.asarray(t).astype(float);X=np.linspace(0,1,1920)[None,:,None];a*=1-.42*np.clip(1-X/.62,0,1);t=Image.fromarray(a.astype('uint8'))
d=ImageDraw.Draw(t);W=(248,246,242);A=(255,184,77)
L=[('DEFUSE',font(218),W,6),('OR DIE',font(218),(255,74,58),0)];x=92;ys=(470,672)
w=width(d,'DEFUSE',L[0][1],6);L[1]=(L[1][0],L[1][1],L[1][2],(w-width(d,'OR DIE',L[1][1],0))/5) # both lines equally wide
sh=Image.new('L',t.size,0);ds=ImageDraw.Draw(sh)
for (n,f,_,sp),y in zip(L,ys):spaced(ds,x,y,n,f,255,sp)
t=Image.composite(Image.new('RGB',t.size,(4,4,8)),t,sh.filter(ImageFilter.GaussianBlur(16)));d=ImageDraw.Draw(t)
for (n,f,c,sp),y in zip(L,ys):spaced(d,x,y,n,f,c,sp)
t.save('/mnt/project-files/launch-art/thumbnail.png')
# icon 512 (made at 1024): eclipse behind an operator
s=700;cx,cy=1296*1.28,302*1.28;ic=bg.crop([int(cx-s/2),int(cy-s*.44),int(cx+s/2),int(cy+s*.56)]).resize((1024,1024),Image.LANCZOS)
im,M=figure(3);r=1240/im.width;im=im.resize((1240,int(im.height*r)),Image.LANCZOS);M=M.resize(im.size,Image.LANCZOS);ic.paste(im,(-108,1024-im.height+190),M)
ic.resize((512,512),Image.LANCZOS).save('/mnt/project-files/launch-art/icon.png')
o=Image.new('RGB',(1500,540));o.paste(t.resize((960,540)),(0,0));o.paste(ic.resize((512,512)),(975,14));o.save('art.jpg')
