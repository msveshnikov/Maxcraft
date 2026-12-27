"""comp.py <first frame> <last frame> <out.mp4> <ru|en> <0|1 vertical>: titles, flashes, punches on the beat"""
import sys,subprocess,re,numpy as np,cv2
from functools import lru_cache
from PIL import Image,ImageDraw,ImageFont,ImageFilter
from plan import *
LANG,TALL=sys.argv[4],sys.argv[5]=='1'; W,H=(1080,1920) if TALL else (1920,1080); cv2.setNumThreads(1)
A,Z,OUT=int(sys.argv[1]),int(sys.argv[2]),sys.argv[3]
EN=LANG=='en'
def srcf(n):
    if n in('hud','phone'): return FILM+(n+'q' if n=='hud' and TALL else n)+'_'+LANG
    return FILM+n+('_v' if TALL else '')
def L(ru,en): return en if EN else ru
def font(n,s):
    f=ImageFont.truetype(str(ROOT/'assets/fonts')+'/'+('RussoOne-Regular.ttf' if n=='r' else 'Rubik.ttf'),s)
    if n!='r': f.set_variation_by_axes([600])
    return f
@lru_cache(None)
def text(s,size,color,track=0,fn='r',glow=0,gc=None):
    """RGBA premultiplied float sprite"""
    f=font(fn,size); w=sum(f.getlength(c) for c in s)+track*(len(s)-1); pad=60+glow*2
    im=Image.new('L',(int(w)+pad*2,int(size*1.4)+pad*2)); d=ImageDraw.Draw(im); x=pad
    for c in s: d.text((x,pad),c,font=f,fill=255); x+=f.getlength(c)+track
    a=np.asarray(im,np.float32)/255; sh=np.asarray(im.filter(ImageFilter.GaussianBlur(9)),np.float32)/255
    o=np.zeros(a.shape+(4,),np.float32)
    al=np.clip(sh*.75,0,.75); 
    if glow:
        gl=np.asarray(im.filter(ImageFilter.GaussianBlur(glow)),np.float32)/255*.85
        o[...,:3]=np.array(gc or color,np.float32)*gl[...,None]
    o[...,3]=np.maximum(al,0)
    o[...,:3]=o[...,:3]*(1-a[...,None])+np.array(color,np.float32)*a[...,None]; o[...,3]=o[...,3]*(1-a)+a
    return o
def fit(s,size,track,mw,fn='r'):
    while sum(font(fn,size).getlength(c) for c in s)+track*(len(s)-1)>mw: size-=2
    return size
def draw(fr,sp,cx,cy,scale=1.0,alpha=1.0,anchor='c'):
    if alpha<=0.003: return
    h,w=sp.shape[:2]; 
    if anchor!='c': cx=cx+w*scale/2-anchor*scale
    M=np.float32([[scale,0,cx-w*scale/2],[0,scale,cy-h*scale/2]])
    x0=max(int(cx-w*scale/2),0); x1=min(int(cx+w*scale/2)+2,W); y0=max(int(cy-h*scale/2),0); y1=min(int(cy+h*scale/2)+2,H)
    if x1<=x0 or y1<=y0: return
    M[0,2]-=x0; M[1,2]-=y0
    q=cv2.warpAffine(sp,M,(x1-x0,y1-y0),flags=cv2.INTER_LINEAR)*alpha
    r=fr[y0:y1,x0:x1]; r*=1-q[...,3:4]; r+=q[...,:3]
def bar(fr,cx,cy,w,h,color,alpha=1.0):
    x0,x1=int(cx-w/2),int(cx+w/2); y0,y1=int(cy-h/2),int(cy+h/2)
    if x1>x0: r=fr[y0:y1,x0:x1]; r*=1-alpha; r+=np.array(color,np.float32)*alpha
ease=lambda x: 1-(1-min(max(x,0),1))**3
def env(t,a,b,i=.18,o=.22): return min(max((t-a)/i,0),1)*min(max((b-t)/o,0),1)
WHT=(1.,.97,.93); ORG=(1.,.56,.16); BLU=(.36,.74,1.); GRN=(.62,.86,.36); COL=(1.,.52,.14)
@lru_cache(None)
def SH(cy,h): return np.exp(-(((np.arange(H,dtype=np.float32)-cy)/h)**2))[:,None,None]
GAIN={"art":(1.45,.9),"mech":(1.15,.95),"final":(1.4,.88)}
def slam(fr,t,a,b,s,size,color,cy,sub=None,track=8):
    if not a<=t<b: return
    size=fit(s,size,track,W*.86); ss=fit(sub,46,7,W*.86) if sub else 0
    fr*=1-SH(cy+size*.2,size*1.35)*(.62*min((t-a)/.12,1)*min((b-t)/.16,1))
    k=ease((t-a)/.2); sc=1.55-.55*k+(t-a)*.012; al=min((t-a)/.06,1)*min((b-t)/.16,1)
    sp=text(s,size,color,track,'r',26,color); draw(fr,sp,W/2,cy,sc,al)
    w=(sp.shape[1]-200)*ease((t-a-.12)/.35); bar(fr,W/2,cy+size*.62,w,6,color,al)
    if sub: draw(fr,text(sub,ss,WHT,7),W/2,cy+size*.62+62,1.0,al*min(max((t-a-.25)/.25,0),1))
def line(fr,t,a,b,s,size,cy,color=WHT,track=16):
    if not a<=t<b: return
    rows=s.split('|') if TALL else [s.replace('|',' ')]; track=min(track,26) if TALL else track; size=int(size*1.2) if TALL else size
    size=min(fit(q,size,track,W*.86) for q in rows)
    for i,q in enumerate(rows): draw(fr,text(q,size,color,track,'r',14,(.9,.4,.15)),W/2,cy+i*size*1.25,1.0+(t-a)*.012,env(t,a,b,.45,.35))
def titles(fr,t):
    y0=H*.20 if TALL else H*.44; y1=H*.20 if TALL else H*.80; yf=H*.165 if TALL else H*.73; x=.12 if EN else 0
    line(fr,t,1.0,2.15+x,L("МАРС","MARS"),120,y0,track=60); line(fr,t,2.1+x,4.35,L("СТО ЛЕТ СПУСТЯ","A HUNDRED|YEARS LATER"),74,y0,track=26)
    line(fr,t,4.85,6.35+x,L("ТРИ СТОРОНЫ","THREE SIDES"),74,y1); line(fr,t,6.35+x,8.3,L("ОДНА КРАСНАЯ|ПЛАНЕТА","ONE RED PLANET"),74,y1); line(fr,t,8.85,11.35,L("ЖЕЛЕЗА НА ВСЕХ|НЕ ХВАТИТ","NOT ENOUGH IRON|FOR ALL"),74,y1)
    slam(fr,t,HIT,T["corp"]+1.1,L("КОРПОРАЦИЯ","CORPORATION"),170,BLU,yf,L("БАЗЫ ПАДАЮТ С ОРБИТЫ","BASES DROP FROM ORBIT"))
    slam(fr,t,T["ally"],T["art"]+.75,L("АЛЬЯНС","ALLIANCE"),170,GRN,yf,L("ЧИСЛО И БРОНЯ","NUMBERS AND ARMOR"))
    slam(fr,t,T["tunnel"],T["buggy"]+.75,L("КОЛОНИСТЫ","COLONISTS"),170,COL,yf,L("УДАР ИЗ-ПОД ЗЕМЛИ","STRIKE FROM BELOW"))
    o=[0,.75,1.5] if EN else [0,.62,1.46]
    for i,q in enumerate([L("СТРОЙ","BUILD"),L("РАЗВЕДЫВАЙ","SCOUT"),L("ШТУРМУЙ","STORM")]):
        slam(fr,t,T["hud"]+o[i],T["phone"] if i==2 else T["hud"]+o[i+1],q,150 if TALL else 140,WHT if i<2 else ORG,H*.225 if TALL else H*.16)
    if TALL and SEGT("hud",t): q=L("СТРАТЕГИЯ В РЕАЛЬНОМ ВРЕМЕНИ","REAL-TIME STRATEGY ON MARS"); draw(fr,text(q,fit(q,46,4,W*.86),WHT,4),W/2,1470,1.0,ease((t-T["hud"]-.15)/.3))
PH=T["phone"]
def phone(fr,t):
    if not SEGT("phone",t): return
    R=[(L("ОДИН","ALONE"),92,WHT),(L("ИЛИ С ДРУЗЬЯМИ","OR WITH FRIENDS"),50,ORG),(L("ДО ТРЁХ ИГРОКОВ ПО СЕТИ","UP TO 3 PLAYERS ONLINE"),30,WHT),(L("ТЕЛЕФОН · БРАУЗЕР · ПК","PHONE · BROWSER · PC"),30,WHT)]
    for i,(s,z,c) in enumerate(R):
        a=PH+[.08,.5,.95,1.15][i]; k=ease((t-a)/.3); g=12 if i<2 else 0
        if TALL: z=fit(s,[150,96,52,52][i],3,W*.86); draw(fr,text(s,z,c,3,'r',g),W/2-60*(1-k),[395,545,1385,1465][i],1.0,k)
        else: z=fit(s,z,3,500); draw(fr,text(s,z,c,3,'r',g),72-50*(1-k),[385,485,585,638][i],1.0,k,84 if i<2 else 60)
def SEGT(n,t): i=names.index(n); return T[n]<=t<(T[names[i+1]] if i+1<len(names) else END)
def logo(fr,t):
    a=LOGO
    if t<a: return
    fr*=1-.42*ease((t-a)/.5)
    y,z,zz,bw,by=(H*.235,fit("MAXCRAFT",250,8,W*.83),fit(L("КРАСНАЯ ПЫЛЬ","RED DUST"),104,22,W*.76),760,H*.52) if TALL else (H*.38,250,92,900,H*.80)
    k=ease((t-a)/.28); sc=(1.5-.5*k)*(1+.006*(t-a)); al=min((t-a)/.08,1)
    draw(fr,text("MAXCRAFT",z,ORG,8 if TALL else 10,'r',46,(1.,.33,.06)),W/2,y,sc,al)
    q=ease((t-a-1.75)/.4); y+=z*.68; bar(fr,W/2,y,bw*q,5,ORG,q); draw(fr,text(L("КРАСНАЯ ПЫЛЬ","RED DUST"),zz,WHT,22 if TALL else 30,'r',18,(.9,.35,.1)),W/2,y+zz*.76,1.0,q)
    q=ease((t-a-3.55)/.35)
    if q>0:
        x,y=W/2,by; g=1.16 if TALL else 1.0; w,h=760*g*(.9+.1*q),104*g
        cv2.rectangle(fr,(int(x-w/2),int(y-h/2)),(int(x+w/2),int(y+h/2)),tuple(float(v)*q+.1*(1-q) for v in (.80,.27,.06)),-1,cv2.LINE_AA)
        draw(fr,text(L("ИГРАЙ БЕСПЛАТНО","PLAY FREE"),int(62*g),WHT,6),x,y+0,1.0,q)
        draw(fr,text("maxims.top/maxcraft",int(50*g*(1.2 if TALL else 1)),ORG,2,'b'),x,y+92*g*(1.12 if TALL else 1),1.0,q); draw(fr,text(L("БРАУЗЕР","BROWSER")+"  ·  ANDROID  ·  WINDOWS",int(28*g*(1.15 if TALL else 1)),WHT,4),x,y+144*g*(1.18 if TALL else 1),1.0,q*.9)
# ---------------------------------------------------------------- source frames
class Src:
    def __init__(s,n,skip,w=W,h=H):
        s.w,s.h=w,h; log=open(srcf(n)+'.log').read(); f=int(re.search(r'FILM (\d+)',log)[1])+skip; s.last=None
        s.p=subprocess.Popen(["ffmpeg","-v","error","-threads","1","-i",srcf(n)+'.avi',"-an","-vf",f"trim=start_frame={f},setpts=PTS-STARTPTS","-f","rawvideo","-pix_fmt","rgb24","-"],stdout=subprocess.PIPE)
    def get(s):
        b=s.p.stdout.read(s.w*s.h*3)
        if len(b)==s.w*s.h*3: s.last=np.frombuffer(b,np.uint8).reshape(s.h,s.w,3)
        return s.last
yy,xx=np.mgrid[0:H,0:W].astype(np.float32); VIG=(1-.36*np.clip((((xx-W/2)/(W/2))**2+((yy-H/2)/(H/2))**2)/2,0,1)**1.4)[...,None]
rng=np.random.default_rng(A); GR=[cv2.resize(rng.normal(0,.013,(H//2,W//2)).astype(np.float32),(W,H))[...,None] for _ in range(7)]
PUNCH=[(T[n],.05) for n in ["corp","art","buggy","mech","tank","sniper","mines","bomb","hud"]]+[(HIT,.10),(T["ally"],.07),(T["tunnel"],.07),(BOOM,.13),(LOGO,.05)]
FLASH=[(HIT,.55,.30),(T["ally"],.35,.18),(T["tunnel"],.35,.18),(T["mech"],.22,.12),(T["tank"],.22,.12),(T["sniper"],.22,.12),(T["mines"],.22,.12),(T["bomb"],.22,.12),(BOOM,.6,.35),(LOGO,.8,.45)]
MASK=None
def blurred(im):
    if TALL: h,w=im.shape[:2]; cw=h*W//H; im=im[:,(w-cw)//2:(w+cw)//2]
    return cv2.resize(cv2.GaussianBlur(cv2.resize(im,(W//4,H//4)),(0,0),9),(W,H)).astype(np.float32)/255
def hud_frame(im,t):
    """the player's screen across the vertical frame"""
    fr=blurred(im)*.34; h=810; y=590; fr[y-5:y+h+5]=(.80,.33,.08); fr[y:y+h]=cv2.resize(im,(W,h),interpolation=cv2.INTER_AREA).astype(np.float32)/255
    return fr
def phone_frame(big,small,t):
    """the game on a phone over the blurred battle"""
    global MASK
    k=ease((t-PH)/.45); pw,ph=(960,432) if TALL else (1200,540); x=int((60 if TALL else 660)+(1-k)*500); y=(750 if TALL else 300)+int(6*np.sin(t*1.7))
    fr=blurred(small)*.38
    if MASK is None:
        ss=2; m=Image.new('L',((pw+60)*ss,(ph+60)*ss)); ImageDraw.Draw(m).rounded_rectangle([0,0,(pw+60)*ss-1,(ph+60)*ss-1],78*ss,fill=255)
        n=Image.new('L',(pw*ss,ph*ss)); ImageDraw.Draw(n).rounded_rectangle([0,0,pw*ss-1,ph*ss-1],52*ss,fill=255)
        MASK=[np.asarray(i.resize((i.width//ss,i.height//ss),Image.LANCZOS),np.float32)[...,None]/255 for i in (m,n)]
    def paste(im,m,px,py):
        x1=min(W,px+m.shape[1]); r=fr[py:py+m.shape[0],px:x1]; q=m[:,:x1-px]; im=im[:,:x1-px] if isinstance(im,np.ndarray) and im.ndim==3 else im
        r*=1-q; r+=im*q
    paste(np.full((ph+60,pw+60,3),(.42,.40,.42),np.float32),MASK[0],x-30,y-30)
    inner=cv2.resize(MASK[0],(pw+48,ph+48))[...,None]; paste(np.full((ph+48,pw+48,3),(.035,.03,.035),np.float32),inner,x-24,y-24)
    paste(cv2.resize(small,(pw,ph),interpolation=cv2.INTER_AREA).astype(np.float32)/255,MASK[1],x,y)
    return fr
enc=subprocess.Popen(["ffmpeg","-v","error","-y","-f","rawvideo","-pix_fmt","rgb24","-s",f"{W}x{H}","-r",str(F),"-i","-","-c:v","libx264","-preset","fast","-crf","15","-threads","2","-pix_fmt","yuv420p","-colorspace","bt709","-color_primaries","bt709","-color_trc","bt709","-vf","scale=out_color_matrix=bt709:out_range=tv",OUT],stdin=subprocess.PIPE)
for n,a,b in SEG:
    if b<=A or a>=Z: continue
    lo,hi=max(a,A),min(b,Z); src=Src(n,lo-a+(7 if n=="drop" else 0),*((1600,720) if n=="phone" else (1440,1080) if n=="hud" and TALL else (W,H)))
    for f in range(lo,hi):
        t=f/F; im=src.get()
        fr=phone_frame(None,im,t) if n=="phone" else hud_frame(im,t) if n=="hud" and TALL else im.astype(np.float32)/255
        if n in GAIN: g,p=GAIN[n]; fr=np.minimum(fr,1)**p; fr=fr*g/(1+fr*(g-1))
        z=1.0; ca=0.0
        for q,s in PUNCH:
            d=t-q
            if 0<=d<.35: z+=s*(1-d/.35)**3; ca+=s*90*(1-d/.35)**2
        if z>1.001 and n!="phone" and not(TALL and n=="hud"): fr=cv2.warpAffine(fr,np.float32([[z,0,W/2*(1-z)],[0,z,H/2*(1-z)]]),(W,H),borderMode=cv2.BORDER_REPLICATE)
        if ca>.8: c=int(round(ca)); fr=np.dstack([np.roll(fr[...,0],c,1),fr[...,1],np.roll(fr[...,2],-c,1)])
        if n not in("hud","phone"):
            fr=np.ascontiguousarray(fr)*VIG+GR[f%7]
        else: fr=np.ascontiguousarray(fr)
        if t<HIT+.35:                                                # the frame opens at the drop
            h=int(132*(1-ease((t-HIT)/.35))); 
            if h>0: fr[:h]=0; fr[H-h:]=0
        logo(fr,t); titles(fr,t); phone(fr,t)
        for q,s,d in FLASH:
            if 0<=t-q<d: k=s*(1-(t-q)/d)**2; fr=fr*(1-k)+np.float32([1,.93,.82])*k
        fr=fr*min(max(t-.15,0)/1.3,1)*min((END-t)/.8,1)
        enc.stdin.write((np.clip(fr,0,1)*255+.5).astype(np.uint8).tobytes())
    src.p.kill()
enc.stdin.close(); enc.wait()
