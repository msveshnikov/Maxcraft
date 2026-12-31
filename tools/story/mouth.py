"""How the mouths move: assets/audio/story/<lang>/*.ogg -> data/mouth.json, two signs for each 1/30 of a second: how wide open (0-9 a-z), "oo" .. "ee".
    python3 tools/story/mouth.py        (after pack.py; needs numpy and ffmpeg)"""
import glob, json, os, subprocess
from multiprocessing.pool import ThreadPool
import numpy as np
RATE, FPS, SIGNS = 12000, 30, "0123456789abcdefghijklmnopqrstuvwxyz"

def track(f):
    a = np.frombuffer(subprocess.run(["ffmpeg", "-v", "error", "-i", f, "-f", "s16le", "-ac", "1", "-ar", str(RATE), "-"], capture_output=True, check=True).stdout, np.int16) / 32768.0
    hop, win = RATE // FPS, 512; n = len(a) // hop + 1; a = np.concatenate([np.zeros(win // 2), a, np.zeros(win)])
    sp = np.abs(np.fft.rfft(np.stack([a[i * hop:i * hop + win] for i in range(n)]) * np.hanning(win), axis=1)); hz = np.fft.rfftfreq(win, 1 / RATE)
    band = lambda lo, hi: np.sqrt((sp[:, (hz >= lo) & (hz < hi)] ** 2).sum(1))
    voice = band(120, 1100); mid = band(420, 1100); low = band(120, 420); high = band(1500, 3200); hiss = band(3500, 6000)
    loud = voice / (np.percentile(voice, 92) + 1e-9)
    # "a" is loud and has more above 420 Hz than "oo" and "ee"; lips and hisses nearly close the mouth
    o = np.clip((loud - 0.08) / 0.92, 0, 1.15) ** 0.75 * (0.45 + 0.75 * np.clip(mid / (mid + low + 1e-9) * 1.6 - 0.25, 0, 1)); o *= 1 - 0.55 * np.clip(hiss / (voice + hiss + 1e-9) * 1.6 - 0.5, 0, 1)
    w = np.clip((high / (mid + low + 1e-9) - 0.22) * 2.6, -1, 1); w[loud < 0.1] = 0
    ease = lambda x, k: np.convolve(np.pad(x, 2, "edge"), k, "valid")
    o = ease(o, np.array([0.04, 0.2, 0.52, 0.2, 0.04])); w = ease(w, np.array([0.15, 0.2, 0.3, 0.2, 0.15]))
    q = lambda x: SIGNS[int(round(min(max(x, 0), 1) * 35))]
    return "".join(q(x) + q(y * 0.5 + 0.5) for x, y in zip(o, w))

fs = sorted(glob.glob("assets/audio/story/*/*.ogg")); out = {"ru": {}, "en": {}}
for f, t in zip(fs, ThreadPool(4).map(track, fs)): out[f.split(os.sep)[-2]][os.path.basename(f)[:-4]] = t
json.dump(out, open("data/mouth.json", "w"), separators=(",", ":")); print(len(fs), "lines", os.path.getsize("data/mouth.json") // 1024, "KB")
