"""audio.py <ru|en>: music, sounds of the film, own booms and the narrator -> build/trailer/mix_<lang>.wav"""
import subprocess,re,os,sys,numpy as np
from scipy.signal import butter,sosfilt,fftconvolve
from plan import *
R=48000; N=int(END*R); LANG=(sys.argv+['ru'])[1]; V=str(HERE/'voice')+'/'; O=str(WORK)+'/'; rng=np.random.default_rng(3)
def load(f,ch=2,af=None):
    c=["ffmpeg","-v","error","-i",f,"-vn","-ac",str(ch),"-ar",str(R)]+(["-af",af] if af else [])+["-f","f32le","-"]
    return np.frombuffer(subprocess.run(c,capture_output=True,check=True).stdout,np.float32).reshape(-1,ch).copy()
def filt(x,kind,f,o=2): return sosfilt(butter(o,f,kind,fs=R,output='sos'),x,axis=0)
def put(bus,x,t,g=1.0):
    i=int(t*R)
    if i<0: x=x[-i:]; i=0
    n=min(len(x),len(bus)-i)
    if n>0: bus[i:i+n]+=x[:n]*g
def fade(x,a,b):
    x=x.copy(); a=int(a*R); b=int(b*R)
    if a: x[:a]*=np.linspace(0,1,a)[:,None]
    if b: x[-b:]*=np.linspace(1,0,b)[:,None]
    return x
st=lambda m: np.repeat(m[:,None],2,1)
# music: the quiet start up to the drop, then the last 34 seconds of the same tune, whole bars
m=load(str(ROOT/'assets/audio/music/battle2.ogg')); mus=np.zeros((N,2),np.float32)
cut=HIT-0.012; off=280*BEAT; k=int(cut*R); x=int(0.012*R)
mus[:k]=m[:k]; seg=m[int(off*R)+k:int(off*R)+N]; w=np.linspace(0,1,x)[:,None]
seg=seg.copy(); seg[:x]*=w; mus[k:k+len(seg)]+=seg; mus[k:k+x]+=m[k:k+x]*(1-w)
mus[:k]*=np.interp(np.arange(k)/R,[0,0.4,9,HIT],[0.5,1.25,1.3,1.15])[:,None]
# sounds of the game
g=np.zeros((N,2),np.float32); L={"mars":0,"dig":1.0,"face":0,"drop":0.9,"corp":.8,"ally":.8,"art":.9,"tunnel":.9,"buggy":.7,"mech":.75,"tank":.8,"sniper":1.1,"mines":.9,"bomb":.8,"hud":.6,"phone":.6,"final":.85,"end":0}
for n,a,b in SEG:
    f=FILM+(n+'_ru' if n in('hud','phone') else n)+'.avi'; g0=f[:-3]+'log'
    if L[n]==0 or not os.path.exists(f) or 'CUT' not in open(g0).read(): continue
    s0=int(re.search(r'FILM (\d+)',open(g0).read())[1])/F+(0.114 if n=="drop" else 0)
    x=load(f)[int(s0*R):int((s0+(b-a)/F+0.25)*R)]
    put(g,fade(x,0.004,0.25),a/F,L[n])
# own effects
def boom(d=2.2,f0=95,f1=30,noise=.5):
    t=np.arange(int(d*R))/R; ph=2*np.pi*np.cumsum(f1+(f0-f1)*np.exp(-t*9))/R
    y=np.sin(ph)*np.exp(-t*2.2)+noise*filt(rng.normal(size=len(t)),'low',900)*np.exp(-t*5)*1.6+0.6*filt(rng.normal(size=len(t)),'high',1500)*np.exp(-t*28)
    return st(np.tanh(y*1.5)).astype(np.float32)
def riser(d):
    t=np.arange(int(d*R))/R; u=t/d; n=rng.normal(size=(len(t),2)); y=np.zeros_like(n)
    for i in range(6):
        c=250*2**(i); y+=filt(n,'band',[c,c*1.9])*np.exp(-((u*5.2-i)**2)/1.0)[:,None]
    tone=np.sin(2*np.pi*np.cumsum(90*2**(u*2.2))/R)*.25*u
    return ((y*1.3+tone[:,None])*(u**2.2)[:,None]).astype(np.float32)
def whoosh(d=.55,rev=False):
    t=np.arange(int(d*R))/R; u=t/d; n=filt(rng.normal(size=(len(t),2)),'band',[350,4200]); e=np.sin(np.pi*u**(.6 if rev else 1.7))**2
    return (n*e[:,None]).astype(np.float32)
fx=np.zeros((N,2),np.float32)
put(fx,riser(3.4),HIT-3.4,.55); put(fx,boom(),HIT,.95)
for n in ["ally","tunnel"]: put(fx,boom(1.4,80,34,.35),T[n],.6); put(fx,whoosh(),T[n]-.35,.35)
put(fx,riser(2.2),BOOM-2.25,.4); put(fx,boom(3.2,110,26,.8),BOOM,1.1)
put(fx,riser(1.2),LOGO-1.2,.35); put(fx,boom(3.0,85,28,.3),LOGO,.95)
for n in ["corp","art","buggy","mech","hud","phone"]: put(fx,whoosh(.4),T[n]-.26,.22)
put(fx,boom(2.6,60,28,.15),.9,.4)
# the narrator
VA="highpass=f=70,equalizer=f=130:t=q:w=0.9:g=4,equalizer=f=3200:t=q:w=1.2:g=3,acompressor=threshold=0.09:ratio=4:attack=6:release=120:makeup=2.4"
a=load(V+'ru.mp3',1,VA); a17=load(V+'ru.mp3',1,VA+",atempo=1.07"); c=load(V+'ru_name.mp3',1,VA)
VO=[(a,.10,2.45,1.0,1),(a,3.45,6.62,T["dig"]+.25,1),(a,7.22,9.55,T["face"]+1.95,1),(a,10.2,13.95,HIT+.22,1),(a,14.38,17.3,T["ally"]+.08,1),(a,17.64,20.2,T["tunnel"]+.08,1),
    (a17,20.5/1.07,23.25/1.07,T["hud"]+.02,1),(a17,23.7/1.07,26.2/1.07,T["phone"]+.12,1),(c,0.02,1.5,LOGO+.2,1),(c,1.82,3.3,LOGO+1.95,1),(c,4.12,6.08,LOGO+3.75,.95)]
if LANG=='en':
    e=load(V+'en.mp3',1,VA); e7=load(V+'en.mp3',1,VA+",atempo=1.07"); q=1.07
    VO=[(e,.2,3.24,1.0,1),(e,4.18,7.22,T["dig"]+.25,1),(e,7.9,10.08,T["face"]+1.95,1),(e,11.08,14.87,HIT+.22,1),(e,15.48,18.44,T["ally"]+.08,1),(e,19.1,21.82,T["tunnel"]+.08,1),
        (e7,22.46/q,24.88/q,T["hud"]+.02,1),(e7,25.48/q,28.24/q,T["phone"]+.12,1),(e,28.82,29.98,LOGO+.2,1),(e,30.18,31.44,LOGO+1.95,1),(e,32.0,33.0,LOGO+3.75,.95)]
vo=np.zeros((N,1),np.float32)
for x,s,e,t,gn in VO: put(vo,fade(x[int(s*R):int(e*R)],.012,.05),t,gn); print(f"VO {t:.2f}-{t+e-s:.2f}")
t=np.arange(int(1.5*R))/R; ir=np.stack([filt(rng.normal(size=len(t)),'band',[250,5000])*np.exp(-t*4.6) for _ in 'ab'],1); ir/=np.sqrt((ir**2).sum(0))
v=np.repeat(vo,2,1); wet=np.stack([fftconvolve(vo[:,0],ir[:,i])[:N] for i in (0,1)],1); v=v+wet*.16
env=np.convolve(np.abs(vo[:,0]),np.ones(R//12)/(R//12),'same'); env=np.clip(env/0.05,0,1); env=np.convolve(env,np.ones(R//7)/(R//7),'same')[:,None]
def db(x): return 20*np.log10(np.sqrt((x**2).mean())+1e-9)
on=lambda x: x[np.abs(x).max(1)>.01]
print('levels mus %.1f game %.1f fx %.1f vo %.1f'%(db(on(mus)),db(on(g)),db(on(fx)),db(on(v))))
mix=mus*1.0*(1-.50*env)+g*.55*(1-.45*env)+fx*.38+v*(0.24/np.sqrt((on(v)**2).mean()))*.92
mix=fade(np.tanh(mix*.9)/.9,.05,.9)
mix.astype(np.float32).tofile(O+f'mix_{LANG}.f32')
ln="loudnorm=I=-14:TP=-1.2:LRA=9"
o=subprocess.run(["ffmpeg","-hide_banner","-y","-f","f32le","-ac","2","-ar",str(R),"-i",O+f"mix_{LANG}.f32","-af",ln+":print_format=json","-f","null","-"],capture_output=True,text=True).stderr
q=dict(re.findall(r'"(\w+)" : "([-\w.]+)"',o)); print(q)
subprocess.run(["ffmpeg","-v","error","-y","-f","f32le","-ac","2","-ar",str(R),"-i",O+f"mix_{LANG}.f32","-af",ln+f":measured_I={q['input_i']}:measured_TP={q['input_tp']}:measured_LRA={q['input_lra']}:measured_thresh={q['input_thresh']}:offset={q['target_offset']}:linear=true","-ar",str(R),O+f"mix_{LANG}.wav"],check=True)
