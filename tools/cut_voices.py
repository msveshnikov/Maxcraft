"""Cuts the ElevenLabs takes voice/<lang>/<unit>.mp3 (ten replies with pauses; three for <side>_fire) into
assets/audio/voice/<lang>/<unit>_<0..9>.ogg: 0-2 chosen, 3-5 going, 6-8 attack or work, 9 ready.
    python tools/cut_voices.py"""
import glob, os, subprocess, sys
import numpy as np
R = 44100
# ffmpeg filters that give each unit its own sound: helmet radio, robot, drone, open air
RADIO = "highpass=f=260,lowpass=f=5200,acompressor=threshold=0.1:ratio=4:makeup=2"
FX = {
    "corp_robot": f"asetrate={R}*0.86,aresample={R},atempo=1.1,aecho=0.9:0.7:9|17:0.45|0.3,highpass=f=70,lowpass=f=6500",
    "corp_exo": RADIO,
    "corp_worker": f"asetrate={R}*1.16,aresample={R},atempo=0.95,aecho=0.9:0.6:7:0.35,highpass=f=300",
    "col_worker": "highpass=f=110",
    "col_militia": "highpass=f=110,acompressor=threshold=0.12:ratio=3:makeup=1.6",
    "col_sniper": "highpass=f=140,acompressor=threshold=0.05:ratio=4:makeup=3",
    "col_buggy": "highpass=f=200,lowpass=f=7000,acompressor=threshold=0.1:ratio=4:makeup=2",
    "corp_scout": f"asetrate={R}*1.3,aresample={R},atempo=0.85,aecho=0.9:0.6:6:0.4,highpass=f=400",
    "corp_drone": f"asetrate={R}*1.05,aresample={R},aecho=0.9:0.7:5|11:0.5|0.35,highpass=f=350,lowpass=f=5000",
    "corp_mech": f"asetrate={R}*0.84,aresample={R},atempo=1.12,aecho=0.9:0.6:14|27:0.35|0.2,lowpass=f=5500,acompressor=threshold=0.1:ratio=4:makeup=2",
    "ally_worker": "highpass=f=110",
    "ally_infantry": "highpass=f=130,acompressor=threshold=0.1:ratio=3:makeup=1.7",
    "ally_scientist": "highpass=f=130",
    "ally_apc": RADIO, "ally_artillery": RADIO, "ally_tank": RADIO + ",aecho=0.9:0.5:12:0.25", "ally_lander": RADIO, "ally_interceptor": RADIO,
    "col_miner": "highpass=f=100,acompressor=threshold=0.06:ratio=4:makeup=2.5",
    "col_harvester": "highpass=f=90,acompressor=threshold=0.1:ratio=4:makeup=2,aecho=0.9:0.5:16:0.25",
    "news": "highpass=f=180,lowpass=f=8000,acompressor=threshold=0.1:ratio=3:makeup=1.8,aecho=0.9:0.5:19|31:0.22|0.14",
    "corp_fire": RADIO, "ally_fire": RADIO, "col_fire": "highpass=f=120,acompressor=threshold=0.1:ratio=3:makeup=1.6",
    "col_glider": "highpass=f=180,acompressor=threshold=0.1:ratio=3:makeup=1.8",
}

def load(f):
    b = subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-ac", "1", "-ar", str(R), "-f", "f32le", "-"], capture_output=True, check=True).stdout
    return np.frombuffer(b, np.float32)

def parts(x, count=10):
    h = R // 100
    n = len(x) // h
    e = np.sqrt((x[:n * h].reshape(n, h) ** 2).mean(1))
    loud = e > max(e.max() * 0.02, 0.004)
    on = np.flatnonzero(loud)
    gaps = [(b - a, a, b) for a, b in zip(on[:-1], on[1:]) if b - a > 1]
    cut = sorted(sorted(gaps, reverse=True)[:count - 1], key=lambda g: g[1])
    a = [on[0]] + [g[2] for g in cut]
    b = [g[1] for g in cut] + [on[-1]]
    weakest = min(g[0] for g in cut) / 100
    return [(max(0, s - 3) * h, min(n, t + 9) * h) for s, t in zip(a, b)], weakest

def one(f):
    lang, unit = os.path.basename(os.path.dirname(f)), os.path.basename(f)[:-4]
    x = load(f)
    p, weak = parts(x, 3 if unit.endswith("_fire") else 10)
    out = f"assets/audio/voice/{lang}"
    os.makedirs(out, exist_ok=True)
    for i, (s, t) in enumerate(p):
        raw = subprocess.run(["ffmpeg", "-v", "error", "-f", "f32le", "-ac", "1", "-ar", str(R), "-i", "-", "-af", FX[unit], "-f", "f32le", "-ac", "1", "-ar", str(R), "-"],
                             input=x[s:t].astype(np.float32).tobytes(), capture_output=True, check=True).stdout
        y = np.frombuffer(raw, np.float32).copy()
        k = min(len(y) // 2, R // 50)
        y[:k // 4] *= np.linspace(0, 1, k // 4); y[-k:] *= np.linspace(1, 0, k)
        h = R // 50
        e = np.sort((y[:len(y) // h * h].reshape(-1, h) ** 2).mean(1))[::-1]
        y *= 0.16 / np.sqrt(e[:max(1, len(e) // 2)].mean())            # equal loudness of the loud half
        y = np.where(np.abs(y) > 0.7, np.sign(y) * (0.7 + 0.28 * np.tanh((np.abs(y) - 0.7) / 0.28)), y)
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-f", "f32le", "-ac", "1", "-ar", str(R), "-i", "-", "-ar", "32000", "-c:a", "libvorbis", "-q:a", "3", f"{out}/{unit}_{i}.ogg"],
                       input=y.astype(np.float32).tobytes(), check=True)
    return (f"{lang} {unit:16} pause>={weak:.2f}  " + " ".join(f"{(t - s) / R:.2f}" for s, t in p))

if __name__ == "__main__":
    from multiprocessing.pool import ThreadPool
    only = sys.argv[1:]
    for r in ThreadPool(4).imap(one, [f for f in sorted(glob.glob("voice/*/*.mp3")) if not only or os.path.basename(f)[:-4] in only]):
        print(r, flush=True)
