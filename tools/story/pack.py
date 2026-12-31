"""voice/story/<lang>/<id>.wav -> assets/audio/story/<lang>/<id>.ogg: silence cut, equal loudness, a little colour for each hero.
    python3 tools/story/pack.py [line id prefix ...]"""
import glob, json, os, subprocess, sys
from multiprocessing.pool import ThreadPool
story = json.load(open("data/story.json"))
FX = {
    "nora": "highpass=f=80", "stepan": "highpass=f=80",
    "gromov": "highpass=f=90,acompressor=threshold=0.12:ratio=3:makeup=1.5",
    "iris": "highpass=f=140,aecho=0.9:0.6:11|19:0.22|0.14,chorus=0.8:0.9:24:0.22:0.3:1.2",
    "vance": "highpass=f=170,lowpass=f=9000,acompressor=threshold=0.08:ratio=4:makeup=2",
    "leya": "highpass=f=110", "salim": "highpass=f=80",
    "seven": "highpass=f=180,lowpass=f=7000,aecho=0.9:0.7:7|13:0.3|0.2,chorus=0.8:0.9:18:0.25:0.4:1.5",
    "prime": "highpass=f=120,aecho=0.9:0.7:23|41:0.28|0.2,chorus=0.8:0.9:30:0.3:0.2:0.8",
    "lindt": "highpass=f=110",
}
CUT = "silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.05,areverse,silenceremove=start_periods=1:start_threshold=-45dB:start_silence=0.15,areverse"

def one(f):
    lang, i = f.split(os.sep)[-2], os.path.basename(f)[:-4]
    out = f"assets/audio/story/{lang}/{i}.ogg"
    os.makedirs(os.path.dirname(out), exist_ok=True)
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", f, "-af", f"{CUT},{FX[story['lines'][i]['who']]},loudnorm=I=-17:TP=-1.5:LRA=9", "-ac", "1", "-ar", "24000", "-c:a", "libvorbis", "-q:a", "2", out], check=True)
    return os.path.getsize(out)

fs = [f for f in sorted(glob.glob("voice/story/*/*.wav")) if len(sys.argv) < 2 or any(os.path.basename(f).startswith(p) for p in sys.argv[1:])]
print(len(fs), "lines", sum(ThreadPool(4).imap(one, fs)) // 1024, "KB")
