import subprocess, numpy as np, os, json
SRC="/mnt/project-files/audio/originals/"; OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","audio","cues","")
os.makedirs(OUT,exist_ok=True); SR=44100
CUES={
 "Grenade.wav":[("frag-equip",.44,1.10),("frag-throw",1.10,1.55),("frag-impact",1.62,1.86),("frag-bounce-1",1.86,2.03),("frag-bounce-2",2.03,2.22),("frag-bounce-3",2.22,2.50),("frag-roll",2.50,3.12),("frag-explode",3.15,9.45)],
 "Flashbang.wav":[("flash-equip",.10,.70),("flash-throw",.70,.92),("flash-impact",.92,1.22),("flash-bounce-1",1.24,1.44),("flash-bounce-2",1.44,1.60),("flash-bounce-3",1.60,1.80),("flash-bang",1.95,8.30)],
 "Smoke grenade.wav":[("smoke-equip",.18,.88),("smoke-throw",.88,1.90),("smoke-deploy",3.42,6.10)],
 "Breach charge.wav":[("breach-equip",.28,.80),("breach-unfold",1.88,2.42),("breach-press",2.42,3.00),("breach-stick",3.15,3.70),("breach-click",4.95,5.52),("breach-blast",5.55,9.10)],
 "Hard breach charge.wav":[("hardbreach-equip",.18,.72),("hardbreach-handle",.76,1.08),("hardbreach-place",1.08,2.15),("hardbreach-arm",2.15,3.00),("hardbreach-burn",3.20,6.58),("hardbreach-blast",6.60,9.25)],
 "Claymore.wav":[("claymore-equip",0,1.05),("claymore-place",2.50,3.50),("claymore-settle",3.65,4.20),("claymore-arm",4.98,5.32)],
 "Drone deployment.wav":[("drone-ready",.30,.88),("drone-throw",.90,1.72)],
 "Punching soft wall.wav":[("wall-punch-1",1.62,2.50),("wall-punch-2",3.15,3.95),("wall-punch-3",4.40,5.15),("wall-punch-4",5.70,6.60)],
 "Bullets hitting wall.wav":[(f"wall-bullet-{i+1}",t,t+0.5) for i,t in enumerate([.19,1.12,1.68,2.19,2.84,3.45,4.40])],
}
def load(p):
    raw=subprocess.run(["ffmpeg","-v","quiet","-i",p,"-ac","1","-ar",str(SR),"-f","s16le","-"],capture_output=True).stdout
    return np.frombuffer(raw,np.int16).astype(np.float32)/32768
meta={}
for f,lst in CUES.items():
    x=load(SRC+f); g=10**(-1/20)/np.abs(x).max()
    for name,s,e in lst:
        y=x[int(s*SR):int(min(e,len(x)/SR)*SR)]*g
        # align to onset: first sample within 40 dB of the cue's peak, minus 3 ms
        thr=np.abs(y).max()*10**(-40/20); i=max(0,int(np.argmax(np.abs(y)>thr))-int(.003*SR)); y=y[i:].copy()
        fi=int(.003*SR); fo=min(int(.06*SR),len(y)//4)
        y[:fi]*=np.linspace(0,1,fi); y[-fo:]*=np.linspace(1,0,fo)
        pcm=(np.clip(y,-1,1)*32767).astype(np.int16).tobytes()
        subprocess.run(["ffmpeg","-v","quiet","-y","-f","s16le","-ar",str(SR),"-ac","1","-i","-","-c:a","libvorbis","-q:a","6",OUT+name+".ogg"],input=pcm)
        meta[name]={"src":f,"start":float(round(s+i/SR,3)),"len":round(len(y)/SR,3),"peak_db":float(round(20*np.log10(np.abs(y).max()),1))}
json.dump(meta,open(OUT+"cues.json","w"),indent=1)
for k,v in meta.items(): print(k,v)
