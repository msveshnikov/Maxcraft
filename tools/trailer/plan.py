"""The cut of the trailer by the beats of battle2.ogg, and where everything lies."""
from pathlib import Path
HERE=Path(__file__).resolve().parent; ROOT=HERE.parents[1]; WORK=ROOT/'build/trailer'; FILM=str(WORK/'film')+'/'
BEAT=60/104.99; F=60
def bt(n): return 0.101+n*BEAT      # time of beat n
# shot, first beat of the cut (None: 0)
CUTS=[("mars",None),("dig",8),("face",12),("drop",20),("corp",28),("ally",32),("art",36),("tunnel",40),("buggy",44),("mech",48),("tank",50),("sniper",52),("mines",54),("bomb",56),("hud",58),("phone",62),("final",66),("end",74)]
END=48.6
T={n:(0.0 if b is None else bt(b)) for n,b in CUTS}
names=[n for n,_ in CUTS]
SEG=[(n,round(T[n]*F),round((T[names[i+1]] if i+1<len(names) else END)*F)) for i,(n,_) in enumerate(CUTS)]
HIT=bt(24); BOOM=bt(66+4); LOGO=bt(74)
if __name__=="__main__":
    for n,a,b in SEG: print(n,a,b,round((b-a)/F,3))
    print(HIT,BOOM,LOGO)
