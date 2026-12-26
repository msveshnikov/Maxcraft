"""Synthesised sounds -> assets/audio/*.wav (mono, 16 bit)."""
import numpy as np, wave, os
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")); R = 32000; g = np.random.default_rng(7)
def T(s): return np.arange(int(R * s)) / R
def env(t, a, d): return np.minimum(t / a, 1) * np.exp(-t / d)
def sweep(t, f0, f1, k): f = f1 + (f0 - f1) * np.exp(-t / k); return np.sin(2 * np.pi * np.cumsum(f) / R)
def low(x, fc):                                                                       # soft low pass through the spectrum
    X = np.fft.rfft(x); f = np.fft.rfftfreq(len(x), 1 / R); return np.fft.irfft(X / (1 + (f / fc) ** 4), len(x))
def high(x, fc): return x - low(x, fc)
def noise(t): return g.uniform(-1, 1, len(t))
def save(n, x, peak=.8):
    x = np.asarray(x, float); x = x / (np.abs(x).max() + 1e-9) * peak; k = min(len(x) // 4, 200)
    if n != "wind": x[-k:] *= np.linspace(1, 0, k)
    w = wave.open(f"assets/audio/{n}.wav", "wb"); w.setnchannels(1); w.setsampwidth(2); w.setframerate(R); w.writeframes((x * 32767).astype("<i2").tobytes()); w.close()
def tones(fs, step, d, shape=lambda p: np.sin(p) + .3 * np.sin(2 * p)):
    out = np.zeros(int(R * (step * len(fs) + d * 5)))
    for i, f in enumerate(fs):
        t = T(d * 5); s = int(R * step * i); out[s:s + len(t)] += shape(2 * np.pi * f * t) * env(t, .006, d)
    return out
t = T(.07); save("click", sweep(t, 900, 500, .02) * env(t, .002, .015), .5)
save("select", tones([660, 880], .045, .03), .45); save("order", tones([520, 780], .05, .035, lambda p: np.sin(p) + .25 * np.sign(np.sin(p))), .4)
save("error", tones([220, 175], .09, .07, lambda p: np.sign(np.sin(p)) * .5 + np.sin(p)), .5); save("born", tones([392, 523, 659], .07, .06), .5); save("built", tones([330, 440, 554, 660], .08, .1), .55)
t = T(.22); save("laser", (sweep(t, 2400, 380, .045) + .4 * sweep(t, 1200, 190, .045)) * env(t, .002, .06) + .15 * high(noise(t), 3000) * env(t, .001, .015), .7)
t = T(.16); save("laser2", (sweep(t, 3200, 700, .03) + .5 * np.sign(sweep(t, 800, 170, .03))) * env(t, .002, .04), .6)
t = T(.2); save("rifle", low(noise(t), 2600) * env(t, .001, .03) + .7 * sweep(t, 260, 70, .03) * env(t, .001, .05), .75)
t = T(.8); save("sniper", low(noise(t), 3800) * env(t, .001, .05) + .9 * sweep(t, 320, 45, .05) * env(t, .001, .1) + .25 * low(noise(t), 900) * env(t, .02, .25), .9)
t = T(1.5); save("boom", low(noise(t), 700) * env(t, .003, .28) + sweep(t, 130, 32, .12) * env(t, .003, .3) + .35 * high(low(noise(t), 4000), 1200) * env(t, .002, .09), .95)
t = T(.3); save("hurt", low(noise(t), 1300) * env(t, .004, .06) + .5 * sweep(t, 240, 90, .08) * env(t, .004, .08), .6)
t = T(1.8); save("land", low(noise(t), 420) * (np.minimum(t / .5, 1) * (t < .62) * .5 + (t >= .62) * np.exp(-(t - .62) / .3)) + (t >= .62) * sweep(np.maximum(t - .62, 0), 95, 34, .1) * np.exp(-np.maximum(t - .62, 0) / .3), .95)
t = T(.5); save("dig", low(noise(t), 900) * (env(t, .01, .07) + np.roll(env(t, .01, .08), int(R * .17)) * (t > .17)), .7)
t = T(1.5); a = np.sign(np.sin(2 * np.pi * np.where((t * 3.2).astype(int) % 2 == 0, 740, 560) * t)); save("alarm", low(a, 2400) * np.minimum(t / .02, 1) * np.minimum((1.5 - t) / .3, 1), .55)
t = T(1.1); save("cannon", low(noise(t), 1700) * env(t, .001, .06) + 1.1 * sweep(t, 190, 38, .07) * env(t, .001, .16) + .3 * low(noise(t), 500) * env(t, .02, .3), .95)
t = T(.8); save("rocket", high(low(noise(t), 3600), 500) * (np.minimum(t / .03, 1) * np.exp(-t / .22)) + .4 * sweep(t, 700, 160, .2) * env(t, .01, .12), .7)
t = T(4.5); save("storm", (low(noise(t), 900) * .7 + low(noise(t), 260) * 1.6) * np.sin(np.pi * t / 4.5) ** 1.5 * (.75 + .25 * np.sin(2 * np.pi * t * 1.3)), .8)
save("win", tones([392, 494, 587, 784, 988], .17, .28), .75); save("lose", tones([392, 349, 294, 220], .27, .32), .7)
n = R * 12; x = low(g.uniform(-1, 1, n), 500); y = low(g.uniform(-1, 1, n), 160); tt = np.arange(n) / R                          # periodic by construction (circular filter)
save("wind", x * (.45 + .35 * np.sin(2 * np.pi * tt / 6) + .2 * np.sin(2 * np.pi * tt / 4)) + 2 * y * (.6 + .4 * np.sin(2 * np.pi * tt / 12)), .5); print("DONE", len(os.listdir("assets/audio")))
