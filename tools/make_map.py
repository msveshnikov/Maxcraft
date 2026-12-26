"""Map "Craters": python tools/make_map.py -> assets/levels/craters.json + painted ground textures.
Everything is a function of the angle to the nearest base, so the three starts are equal by construction.
tools/check_map.py measures it on the final grid."""
import numpy as np, json, os, cv2
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
N = 120; C = N / 2; BASE_R = 41.0; OUT_R = 57.5
rng = np.random.default_rng(7)

def rot(p, a): c, s = np.cos(a), np.sin(a); return np.array([p[0] * c - p[1] * s, p[0] * s + p[1] * c])
def world(r, phi, k):                    # phi in degrees from the direction of base k
    a = np.radians(-90 + 120 * k + phi); return np.array([C + r * np.cos(a), C + r * np.sin(a)])

def smooth(a, b, x): t = np.clip((x - a) / (b - a), 0, 1); return t * t * (3 - 2 * t)
def noise(shape, cell, seed):
    r = np.random.default_rng(seed); g = r.random((int(shape[0] / cell) + 3, int(shape[1] / cell) + 3)).astype(np.float32)
    ys, xs = np.mgrid[0:shape[0], 0:shape[1]].astype(np.float32) / cell
    return cv2.remap(g, xs + 1, ys + 1, cv2.INTER_CUBIC)
def fbm(shape, cell, seed, o=4): return sum(noise(shape, max(cell / 2**i, 1.01), seed + i) * .5**i for i in range(o)) / sum(.5**i for i in range(o))

WARP = [noise((640, 640), 40, 3), noise((640, 640), 17, 4)]              # 8 samples per cell
def sample(n, x, y): return cv2.remap(n, x * 8, y * 8, cv2.INTER_LINEAR)

def wall_dist(X, Y):
    """Signed distance in cells to the nearest rock wall, negative inside. X, Y in cells."""
    dx, dy = X - C, Y - C; r = np.hypot(dx, dy)
    phi = (np.degrees(np.arctan2(dy, dx)) + 90 + 60) % 120 - 60        # angle to the nearest base, -60..60
    # ragged rock: the noise is read in the mirrored frame of the nearest base, so it is the same for all three
    a = np.radians(np.abs(phi)); nx, ny = (r * np.cos(a)).astype(np.float32), (r * np.sin(a)).astype(np.float32)
    rough = (sample(WARP[0], nx, ny) - .5) * 4.2 + (sample(WARP[1], nx, ny) - .5) * 1.5
    a = np.radians(phi); lx, ly = r * np.cos(a), r * np.sin(a)          # local frame: base at (BASE_R, 0), centre of map at 0
    d = OUT_R - r                                                       # the rim of the big crater
    def ring(cx, cy, rad, th, gaps):
        q, w = lx - cx, ly - cy; rr = np.hypot(q, w); ang = np.degrees(np.arctan2(w, q)); e = np.abs(rr - rad) - th
        for g, half in gaps:                                            # opening: g is its direction, half its half width in cells
            da = np.abs((ang - g + 180) % 360 - 180); e = np.maximum(e, half - np.radians(da) * rad)
        return e
    d = np.minimum(d, ring(BASE_R, 0, 15.5, 2.2, [(180, 4.2), (75, 3.6), (-75, 3.6)]))
    ph2 = np.abs(phi)                                                   # expansions lie at +-60 degrees: mirror
    b = np.radians(60 - ph2); ex, ey = r * np.cos(b), r * np.sin(b)
    q, w = ex - 44.0, ey; rr = np.hypot(q, w); ang = np.degrees(np.arctan2(w, q))
    e = np.abs(rr - 10.0) - 1.3
    for g, half in [(180, 3.6), (75, 3.2)]:
        e = np.maximum(e, half - np.radians(np.abs((ang - g + 180) % 360 - 180)) * 10.0)
    d = np.minimum(d, e)
    e = np.abs(r - 13.5) - 1.3; e = np.maximum(e, 3.8 - np.radians(60 - ph2) * 13.5)      # central crater, three gates between the bases
    d = np.minimum(d, e)
    q, w = r * np.cos(np.radians(ph2 - 33)) - 26.5, r * np.sin(np.radians(ph2 - 33)); d = np.minimum(d, np.hypot(q, w) - 2.6)   # mesas
    return d + rough * smooth(3.5, 1.0, np.abs(d))

ys, xs = np.mgrid[0:N, 0:N]
blocked = wall_dist(xs + .5, ys + .5) < 0

res, thermals, starts = [], [], []
def add(kind, p, amount, rich=False): res.append({"type": kind, "x": round(float(p[0]), 2), "y": round(float(p[1]), 2), "amount": amount})
for k in range(3):
    s = np.round(world(BASE_R, 0, k) - .5) + .5; starts.append([float(s[0]), float(s[1])])
    out = np.radians(-90 + 120 * k)
    def loc(dist, deg): return s + dist * np.array([np.cos(out + np.radians(deg)), np.sin(out + np.radians(deg))])
    add("iron", loc(8.2, 42), 2500); add("iron", loc(8.2, -42), 2500); add("ice", loc(8.2, 0), 2500)
    for deg in (112, -112): thermals.append([round(float(v), 2) for v in loc(9.5, deg)])
    add("iron", world(48.5, 60 + 3.5, k), 3000); add("ice", world(48.5, 60 - 3.5, k), 3000)
    thermals.append([round(float(v), 2) for v in world(40.5, 60, k)])
    add("iron", world(6.8, 0, k), 5000); add("ice", world(6.8, 60, k), 5000)
def cell_ok(p, r):
    return not blocked[int(p[1] - r):int(p[1] + r) + 1, int(p[0] - r):int(p[0] + r) + 1].any()
for t in res + [dict(x=a, y=b) for a, b in thermals]: assert cell_ok((t["x"], t["y"]), 2), t

# heights on the vertices
vy, vx = np.mgrid[0:N + 1, 0:N + 1].astype(float)
d = wall_dist(vx, vy)
h = smooth(.35, -1.7, d) * (2.3 + 1.7 * fbm((N + 1, N + 1), 6, 21)) + smooth(-1, -7, d) * 2.5
h += (fbm((N + 1, N + 1), 14, 11) - .5) * .7 * smooth(0, 3, d)
r0 = np.hypot(vx - C, vy - C); h -= .6 * smooth(13, 9, r0)
for sx, sy in starts: w = smooth(9, 5, np.hypot(vx - sx, vy - sy)); h = h * (1 - w) + 0 * w

# scattered stones, only for looks
props = []
while len(props) < 260:
    p = rng.random(2) * N
    if not (2 < p[0] < N - 2 and 2 < p[1] < N - 2): continue
    dd = float(d[int(p[1]), int(p[0])]); 
    if any(np.hypot(p[0] - a, p[1] - b) < 9 for a, b in starts) or any(np.hypot(p[0] - q["x"], p[1] - q["y"]) < 3 for q in res) or any(np.hypot(p[0] - a, p[1] - b) < 3 for a, b in thermals): continue
    big = -2.2 < dd < -.2
    if not big and not (.2 < dd < 2.2 or rng.random() < .12): continue
    props.append([round(float(p[0]), 2), round(float(p[1]), 2), round(float(rng.uniform(.9, 2.0) if big else rng.uniform(.18, .5)), 2), int(rng.integers(0, 360))])

json.dump({"name": "craters", "size": N, "blocked": ["".join("1" if v else "0" for v in row) for row in blocked],
           "heights": [int(round(v * 100)) for v in h.ravel()], "starts": starts, "resources": res, "thermals": thermals, "props": props},
          open("assets/levels/craters.json", "w"), separators=(",", ":"))

# ---- painted ground ----
T = 2048; s = N / T
ty, tx = (np.mgrid[0:T, 0:T].astype(np.float32) + .5) * s
dt = cv2.resize(wall_dist(tx[::2, ::2] + s / 2, ty[::2, ::2] + s / 2).astype(np.float32), (T, T), interpolation=cv2.INTER_LINEAR)
ht = cv2.resize(h.astype(np.float32), (T, T), interpolation=cv2.INTER_CUBIC)
big = lambda c, sd, o=4: cv2.resize(fbm((T // 2, T // 2), c / 2, sd, o), (T, T), interpolation=cv2.INTER_LINEAR)      # half size: 4 times faster
n1, n2, n3 = big(420, 31), big(90, 41), fbm((T, T), 14, 51, 2)
def col(*c): return np.array(c, np.float32)
def mix(a, b, t):                                                   # touches only the pixels where b shows
    m = t > .003; out = np.array(a, np.float32); k = t[m].astype(np.float32)[:, None]; bb = b[m] if b.ndim == 3 else b
    out[m] = out[m] * (1 - k) + bb * k; return out
g = mix(np.broadcast_to(col(196, 98, 56), (T, T, 3)), col(222, 138, 86), smooth(.35, .7, n1))
g = mix(g, col(158, 70, 42), smooth(.5, .75, n2) * .75)
g = mix(g, col(238, 168, 116), smooth(.62, .8, big(60, 61)) * .45)
# round pockmarks with a lit and a dark side
for _ in range(900):
    px, py, pr = rng.random() * T, rng.random() * T, rng.uniform(4, 26) * (1 if rng.random() < .85 else 1.8)
    x0, x1, y0, y1 = int(max(px - 2 * pr, 0)), int(min(px + 2 * pr, T)), int(max(py - 2 * pr, 0)), int(min(py + 2 * pr, T))
    if x1 <= x0 or y1 <= y0 or dt[min(int(py), T - 1), min(int(px), T - 1)] < 1: continue
    yy, xx = np.mgrid[y0:y1, x0:x1]; q = np.hypot(xx - px, yy - py) / pr; side = ((xx - px) + (yy - py)) / pr / 1.4
    k = np.exp(-((q - 1) / .22) ** 2) * side * 26 - smooth(1, .6, q) * 16
    g[y0:y1, x0:x1] += k[..., None] * col(1, .8, .65)
# rock walls: horizontal layers by height, light upper edge
lay = .5 + .5 * np.sin(ht * 7.5 + n2 * 5); rock = mix(np.broadcast_to(col(112, 44, 30), (T, T, 3)), col(168, 76, 48), lay * .8 + n3 * .3)
top = mix(np.broadcast_to(col(176, 84, 52), (T, T, 3)), col(206, 116, 74), n2)
rock = mix(rock, top, smooth(-1.1, -2.2, dt))
g = mix(g, rock, smooth(.45, -.05, dt))
g *= (1 - .38 * smooth(1.6, .1, dt) * smooth(-.4, .1, dt))[..., None]          # contact shadow at the foot
def window(x, y, r): return np.s_[max(int((y - r) / s), 0):int((y + r) / s), max(int((x - r) / s), 0):int((x + r) / s)]
for q in res:
    w = window(q["x"], q["y"], 6); R = np.hypot(tx[w] - q["x"], ty[w] - q["y"]) + (n2[w] - .5) * 3; ice = q["type"] == "ice"
    g[w] = mix(g[w], col(206, 226, 236) if ice else col(84, 52, 46), smooth(3.4, 1.2, R) * (.85 if ice else .7))
for a, b in thermals:
    w = window(a, b, 4); R = np.hypot(tx[w] - a, ty[w] - b) + (n2[w] - .5) * 1.6; g[w] = mix(g[w], col(66, 34, 28), smooth(2.3, .8, R) * .85)
    g[w] = mix(g[w], col(255, 150, 50), smooth(.06, .0, np.abs(n3[w] - .5)) * smooth(1.9, .6, R))
g += ((n3 - .5) * 34)[..., None]
os.makedirs("assets/textures", exist_ok=True)
cv2.imwrite("assets/textures/craters_ground.jpg", np.clip(g, 0, 255).astype(np.uint8)[..., ::-1], [cv2.IMWRITE_JPEG_QUALITY, 93])

# small tiling detail, multiplied over the ground close to the camera
D = 512; f = np.fft.fft2(rng.standard_normal((D, D))); k = np.hypot(*np.meshgrid(np.fft.fftfreq(D), np.fft.fftfreq(D)))
def band(lo, hi): v = np.real(np.fft.ifft2(f * ((k > lo) & (k < hi)) / np.maximum(k, 1e-3))); return v / v.std()
v = band(.004, .05) * .6 + band(.05, .25) * .5; gx = np.roll(v, 1, 1) - np.roll(v, -1, 1) + np.roll(v, 1, 0) - np.roll(v, -1, 0)
cv2.imwrite("assets/textures/ground_detail.png", np.clip(128 + v * 13 + gx * 26, 0, 255).astype(np.uint8))
print("DONE map", N, "blocked", round(float(blocked.mean()), 3), "resources", len(res), "thermals", len(thermals), "props", len(props))
