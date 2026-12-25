"""python3 tools/measure_audio.py file...  Length, peak, onset (quiet run-up before the sound), how fast it dies away, loudness and
where its energy lies. S.START / S.GAIN / S.FILE_* in src/shared/Sfx.lua come from these numbers."""
import sys,subprocess,numpy as np
SR=48000
def load(p):
    r=subprocess.run(["ffmpeg","-v","quiet","-i",p,"-ac","1","-ar",str(SR),"-f","f32le","-"],capture_output=True).stdout
    return np.frombuffer(r,np.float32).astype(float)
def info(p):
    x=load(p); pk=np.abs(x).max(); on=np.argmax(np.abs(x)>pk*.1)/SR*1000; pt=np.argmax(np.abs(x))/SR*1000
    w=x[:int(.4*SR)]; X=np.abs(np.fft.rfft(w))**2; f=np.fft.rfftfreq(len(w),1/SR)
    b=[(20,120),(120,400),(400,1500),(1500,5000),(5000,16000)]; e=np.array([X[(f>=a)&(f<c)].sum() for a,c in b]); e/=X.sum()
    cen=(X*f).sum()/X.sum()
    env=np.sqrt(np.convolve(x**2,np.ones(480)/480,'same')); m=env.max(); i=env.argmax(); d=np.argmax(env[i:]<m*.1)/SR*1000
    mom=max([np.sqrt(np.mean(x[k:k+4800]**2)) for k in range(0,max(1,len(x)-4800),480)] or [0])
    print(f"{p.split('/')[-1]:28s} len {len(x)/SR:5.2f} peak {20*np.log10(pk):5.1f} onset {on:6.1f}ms peakat {pt:6.1f}ms -20dB {d:6.0f}ms rms100 {20*np.log10(mom+1e-9):6.1f} centroid {cen:5.0f} bands%", " ".join(f"{100*v:4.0f}" for v in e))
if __name__=="__main__":
    for p in sys.argv[1:]: info(p)
