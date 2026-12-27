"""The maps: python tools/make_map.py [canyons | mariner | sea | pole | olympus] -> assets/levels/<map>.json, assets/textures/<map>_{splat,tint,mini}.
The ground itself is tiled by shaders/ground.gdshader (tiles: tools/make_tiles.py); the splat says where which tile is.
Everything is a function of the angle to the nearest base, so the three starts are equal by construction.
tools/check_map.py measures it on the final grid."""
import numpy as np, json, os, sys, cv2
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
N = 192; C = N / 2; BASE_R = 64.0; OUT_R = 90.0; NAME = sys.argv[1] if len(sys.argv) > 1 else "canyons"
MARINER, SEA = NAME == "mariner", NAME == "sea"; POLE, OLYMPUS = NAME == "pole", NAME == "olympus"; assert MARINER or SEA or POLE or OLYMPUS or NAME == "canyons"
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

WARP = [noise((1100, 1100), 40, 3), noise((1100, 1100), 17, 4)]              # 8 samples per cell
def sample(n, x, y): return cv2.remap(n, x * 8, y * 8, cv2.INTER_LINEAR)

# Landmarks that nobody can walk through: distance from the centre, angle to the base (mirrored if not 0), radius
MARKS = [(31.0, 0, 2.7), (28.0, 38, 2.0), (80.0, 34, 2.4), (56.0, 47.5, 2.2)]
if MARINER: MARKS = [(41.0, 0, 2.7), (14.0, 32, 2.0), (80.0, 26, 2.4), (52.0, 60, 2.2)]
if POLE: MARKS = [(40.0, 0, 2.7), (52.0, 42, 2.0), (80.0, 30, 2.4), (22.0, 20, 2.2)]
if OLYMPUS: MARKS = [(42.0, 0, 2.7), (52.0, 26, 2.0), (80.0, 27, 2.4), (30.0, 17, 2.2)]
if SEA: MARKS = [(40.0, 0, 2.7), (52.0, 42, 2.0), (80.0, 38, 2.4), (24.0, 30, 2.2)]

# Valles Marineris: a deep canyon of three arms between the bases, with ramps down to it
DEEP = 4.2
def drop(X, Y):
    """How deep the bottom is here, 0 on the plateau."""
    dx, dy = X - C, Y - C; r = np.hypot(dx, dy); ph2 = np.abs((np.degrees(np.arctan2(dy, dx)) + 90 + 60) % 120 - 60)
    b = np.radians(60 - ph2); along, across = r * np.cos(b), r * np.sin(b); a = np.radians(ph2)
    wob = (sample(WARP[0], (r * np.cos(a)).astype(np.float32), (r * np.sin(a)).astype(np.float32)) - .5) * 5
    wide = 11.5 - 4.6 * np.exp(-((along - 35) / 5.5) ** 2) + 2.5 * smooth(62, 72, along)
    c = np.maximum(wide - across, 24.0 - r)                                  # inside the canyon it is positive
    way = np.maximum(smooth(7.5, 4.5, np.abs(along - 50)) * smooth(30, 36, along), smooth(7.5, 4.5, r * np.sin(a)) * smooth(40, 34, r))
    c = c + wob * (1 - way); w = 1.3 + 6.7 * way
    return DEEP * smooth(-w, w, c)
def steep(X, Y): return np.hypot(drop(X + .6, Y) - drop(X - .6, Y), drop(X, Y + .6) - drop(X, Y - .6)) / 1.2

# Olympus: three rivers of lava from the crater to the rim, half way between the bases, with two fords each
FORDS = [(33.0, 3.4), (62.0, 4.2)]
def lava(X, Y):
    """Distance to the bank in cells, positive in the lava."""
    dx, dy = X - C, Y - C; r = np.hypot(dx, dy); phi = (np.degrees(np.arctan2(dy, dx)) + 90) % 120 - 60     # from the ray between two bases
    across = r * np.radians(phi) - 3.2 * np.sin(r * .16) * smooth(16, 26, r)
    e = 2.3 + .8 * np.sin(r * .31) - np.abs(across)
    for rr, half in FORDS: e = np.minimum(e, np.abs(r - rr) - half)
    return np.minimum(e, r - 18.0)

def wall_dist(X, Y, marks=True, edges=True):
    """Signed distance in cells to the nearest rock wall, negative inside. X, Y in cells."""
    dx, dy = X - C, Y - C; r = np.hypot(dx, dy)
    phi = (np.degrees(np.arctan2(dy, dx)) + 90 + 60) % 120 - 60; ph2 = np.abs(phi)      # angle to the nearest base, -60..60
    # ragged rock: the noise is read in the mirrored frame of the nearest base, so it is the same for all three
    a = np.radians(ph2); nx, ny = (r * np.cos(a)).astype(np.float32), (r * np.sin(a)).astype(np.float32)
    rough = (sample(WARP[0], nx, ny) - .5) * 4.6 + (sample(WARP[1], nx, ny) - .5) * 1.7
    def polar(rr, deg): b = np.radians(ph2 - deg); return r * np.cos(b) - rr, r * np.sin(b)       # local frame of a point
    def ring(q, w, rad, th, gaps):
        rr = np.hypot(q, w); ang = np.degrees(np.arctan2(w, q)); e = np.abs(rr - rad) - th
        for g, half in gaps:                                            # opening: g is its direction, half its half width in cells
            e = np.maximum(e, half - np.radians(np.abs((ang - g + 180) % 360 - 180)) * rad)
        return e
    a = np.radians(phi); d = OUT_R - r                                  # the rim of the big crater
    d = np.minimum(d, ring(r * np.cos(a) - BASE_R, r * np.sin(a), 17.5, 2.6, [(180, 4.8), (75, 4.2), (-75, 4.2)]))
    if SEA:                                                              # an open plain: broken arcs behind the bases and a few rocks
        d = np.minimum(OUT_R - r, ring(r * np.cos(a) - BASE_R, r * np.sin(a), 17.5, 2.3, [(180, 11.0), (95, 7.5), (-95, 7.5)]))
        for rr, deg, s in [(47.0, 24, 2.9), (66.0, 44, 2.6), (30.0, 60, 2.7), (78.0, 60, 3.0), (84.5, 23, 2.4)]: d = np.minimum(d, np.hypot(*polar(rr, deg)) - s)
    elif POLE:                                                           # three pairs of long ridges of ice, wound like a spiral, each with a pass
        for off, r1, r2, holes in ((24.0, 23.0, 86.0, (42.0, 66.0)), (80.0, 27.0, 50.0, (39.0,))):
            turn = (phi - off - (r - 24.0) * 1.15 + 60) % 120 - 60
            e = np.maximum(np.abs(np.radians(turn)) * r * .78 - 3.0 - .5 * np.sin(r * .5), np.maximum(r1 - r, r - r2))
            for hh in holes: e = np.maximum(e, 4.0 - np.abs(r - hh))
            e = np.maximum(e, 21.0 - np.hypot(r * np.cos(a) - BASE_R, r * np.sin(a))); d = np.minimum(d, e)
    elif OLYMPUS:
        for rr, deg, s in [(48.0, 22, 2.8), (70.0, 38, 3.0), (84.0, 44, 2.6), (24.0, 0, 2.4), (39.0, 36, 2.2)]: d = np.minimum(d, np.hypot(*polar(rr, deg)) - s)
    elif MARINER:
        for rr, deg, s in [(47.0, 21, 3.0), (62.0, 32, 2.8), (81.0, 40, 2.6)]: d = np.minimum(d, np.hypot(*polar(rr, deg)) - s)
    else: d = canyon_walls(d, r, ph2, ring, polar)
    d = d + rough * smooth(4.0, 1.0, np.abs(d)) * (.55 if POLE else 1)
    if MARINER and edges: st = steep(X, Y); d = np.minimum(d, np.where(st < .03, 99, (.62 - st) * 4))       # the edge of the canyon
    if marks:
        for rr, deg, s in MARKS: d = np.minimum(d, np.hypot(*polar(rr, deg)) - s)
        d = np.minimum(d, r - 3.4)                                       # the volcano
    return d

def canyon_walls(d, r, ph2, ring, polar):
    d = np.minimum(d, ring(*polar(70.0, 60), 13.0, 1.7, [(180, 4.2), (-75, 3.8), (75, 3.8)]))        # expansions between the bases
    e = np.maximum(np.abs(r - 41.0 - 2.5 * np.sin(np.radians(ph2 * 5))) - 1.7, np.radians(13 - ph2) * 41)     # broken canyon wall
    e = np.maximum(e, 4.4 - np.radians(np.abs(ph2 - 31)) * 41); e = np.maximum(e, np.radians(ph2 - 50) * 41); d = np.minimum(d, e)
    d = np.minimum(d, np.maximum(np.abs(r - 19.0) - 1.7, 4.6 - np.radians(60 - ph2) * 19.0))         # central crater, three gates
    for rr, deg, s in [(58.0, 38.5, 3.6), (81.0, 21.5, 2.6), (30.0, 18, 1.9)]: d = np.minimum(d, np.hypot(*polar(rr, deg)) - s)      # mesas
    return d

ys, xs = np.mgrid[0:N, 0:N]
blocked = wall_dist(xs + .5, ys + .5) < 0
if OLYMPUS: blocked |= lava(xs + .5, ys + .5) > -.25

res, thermals, starts = [], [], []
def add(kind, p, amount): res.append({"type": kind, "x": round(float(p[0]), 2), "y": round(float(p[1]), 2), "amount": amount})
def heat(p): thermals.append([round(float(p[0]), 2), round(float(p[1]), 2)])
for k in range(3):
    s = np.round(world(BASE_R, 0, k) - .5) + .5; starts.append([float(s[0]), float(s[1])])
    out = np.radians(-90 + 120 * k)
    def loc(dist, deg): return s + dist * np.array([np.cos(out + np.radians(deg)), np.sin(out + np.radians(deg))])
    add("iron", loc(8.2, 42), 2500); add("iron", loc(8.2, -42), 2500); add("ice", loc(8.2, 0), 4000)
    for deg in (112, -112): heat(loc(9.2, deg))
    if MARINER:                                                        # on the plateau above, and deep in the arms of the canyon
        add("iron", world(54, 27, k), 2500); add("ice", world(54, -27, k), 3500)
        add("iron", world(73.5, 60 + 4.4, k), 3500); add("ice", world(73.5, 60 - 4.4, k), 3500); heat(world(65, 60, k)); heat(world(40, 60, k))
    elif POLE:                                                         # ice is everywhere, iron only far from home
        add("ice", world(62, 51, k), 7000); add("iron", world(77, 52, k), 3500); add("iron", world(47, 78, k), 3000); add("ice", world(38, 14, k), 5000)
        heat(world(70, 66, k)); heat(world(33, 60, k)); heat(world(61, 85, k))
    elif OLYMPUS:                                                      # iron and warmth by the lava, ice only high on the rim
        for sgn in (1, -1): add("iron", world(50, 45 * sgn, k), 3500); heat(world(56, 47 * sgn, k)); heat(world(38, 18 * sgn, k))
        add("ice", world(78, 40, k), 5000); add("iron", world(76, -42, k), 3000); add("ice", world(35, 0, k), 3500)
    elif SEA:                                                          # the ice of the old sea lies in the open
        add("iron", world(60, 60 + 5, k), 3000); add("ice", world(60, 60 - 5, k), 7000); heat(world(70, 60, k)); heat(world(50, 60, k))
        add("iron", world(38, 27, k), 2500); add("ice", world(38, -27, k), 7000); add("ice", world(76, 24, k), 5000)
        for sgn in (1, -1): heat(world(36, 14 * sgn, k))
    else:
        add("iron", world(74.5, 60 + 3.2, k), 3000); add("ice", world(74.5, 60 - 3.2, k), 3000); heat(world(65.5, 60, k))
        for sgn in (1, -1): heat(world(49.5, 31 * sgn, k))             # the open fields behind the canyon wall
        add("iron", world(50.5, 23, k), 2500); add("ice", world(50.5, -23, k), 2500)
    add("iron", world(10.5, 0, k), 5000); add("ice", world(10.5, 60, k), 5000)
def cell_ok(p, r): return not blocked[int(p[1] - r):int(p[1] + r) + 1, int(p[0] - r):int(p[0] + r) + 1].any()
for t in res + [dict(x=a, y=b) for a, b in thermals]: assert cell_ok((t["x"], t["y"]), 2), t

# ---- the land: river, tracks, small craters ----
def curve(pts, n=40):                                                   # Catmull-Rom through the points
    p = [2 * np.array(pts[0]) - pts[1], *map(np.array, pts), 2 * np.array(pts[-1]) - pts[-2]]; o = []
    for i in range(1, len(p) - 2):
        for t in np.linspace(0, 1, n, endpoint=False):
            o.append(.5 * (2 * p[i] + (p[i + 1] - p[i - 1]) * t + (2 * p[i - 1] - 5 * p[i] + 4 * p[i + 1] - p[i + 2]) * t**2 + (3 * p[i] - p[i - 1] - 3 * p[i + 1] + p[i + 2]) * t**3))
    return np.array(o)
def pol(r, deg): return world(r, deg, 0)                                # deg from the top, clockwise
Q = 8                                                                   # samples per cell for the drawn lines
def line_dist(lines):
    im = np.full((N * Q, N * Q), 255, np.uint8)
    for l in lines: cv2.polylines(im, [np.round(l * Q).astype(np.int32)], False, 0, 1)
    return cv2.distanceTransform(im, cv2.DIST_L2, 5) / Q
RIVER = [curve([pol(89, 38), pol(74, 34), pol(62, 40), pol(47, 31), pol(35, 38), pol(27, 60), pol(25, 95), pol(28, 130), pol(34, 152), pol(48, 151), pol(62, 160), pol(75, 154), pol(89, 158)])]
TRACKS = []
if MARINER: RIVER = [curve([pol(89, 60), pol(74, 57), pol(60, 62), pol(45, 58), pol(32, 61), pol(16, 78), pol(13, 120), pol(16, 162), pol(32, 178), pol(47, 183), pol(62, 178), pol(74, 184), pol(89, 180)]), curve([pol(89, 300), pol(73, 296), pol(60, 302), pol(44, 298), pol(30, 301), pol(17, 290), pol(14, 240), pol(16, 200), pol(30, 181)])]
if SEA or POLE or OLYMPUS: RIVER = []
for k in range(3):
    w = lambda r, a: world(r, a, k)
    if MARINER:
        TRACKS += [curve([w(56, 0), w(47, -3), w(37, -4), w(28, 0), w(20, 8), w(16, 40), w(16, 80)])]
        for sg in (1, -1): TRACKS += [curve([w(64, 9 * sg), w(67, 17 * sg), w(67, 28 * sg), w(57, 41 * sg), w(50, 52 * sg), w(44, 57 * sg), w(30, 59 * sg), w(18, 60 * sg)])]
        continue
    if POLE or OLYMPUS:
        TRACKS += [curve([w(56, 0), w(47, 5), w(35, 8), w(25, 18), w(17, 40), w(17, 75)])] + ([curve([w(65, 12), w(63, 30), w(62, 47), w(62, 60), w(62, 73), w(63, 90), w(65, 108)])] if OLYMPUS else [])
        continue
    if SEA:
        TRACKS += [curve([w(56, 0), w(47, -5), w(34, -4), w(22, 10), w(15, 45), w(15, 75)]), curve([w(57, 12), w(53, 30), w(56, 50), w(55, 70), w(53, 90), w(57, 108)])]
        continue
    TRACKS += [curve([w(56, 0), w(46, 0), w(37, 6), w(30, 11), w(25, 35), w(22, 60), w(13, 60)]), curve([w(37, 6), w(35, -14), w(30, -30), w(22, -60)]),
               curve([w(66, 9), w(68, 17), w(66, 30), w(66, 44), w(66, 60)]), curve([w(66, -9), w(68, -17), w(66, -30), w(66, -44), w(66, -60)]),
               curve([w(46, 0), w(48, 13), w(46, 26), w(41, 31), w(35, 30), w(27, 45), w(22, 60)])]
bowls = []
tries = 0
while len(bowls) < 42 and tries < 60000:
    tries += 1
    p = rng.random(2) * N; q = float(rng.uniform(1.6, 4.4))
    if float(wall_dist(np.array([[p[0]]]), np.array([[p[1]]]))[0, 0]) < q + 1.2: continue
    if any(np.hypot(p[0] - b[0], p[1] - b[1]) < q + b[2] + 2 for b in bowls) or any(np.hypot(p[0] - t["x"], p[1] - t["y"]) < q + 4 for t in res): continue
    if any(np.hypot(p[0] - a, p[1] - b) < q + 3 for a, b in thermals) or any(np.hypot(p[0] - a, p[1] - b) < q + 9 for a, b in starts): continue
    bowls.append((float(p[0]), float(p[1]), q))
def bowl_h(X, Y):
    o = np.zeros_like(X, float)
    for a, b, q in bowls:
        e = np.hypot(X - a, Y - b) / q; o += (np.exp(-((e - 1) / .2) ** 2) * .42 - smooth(1.0, .45, e) * .75) * min(q / 3, 1.1)
    return o

# heights on the vertices
vy, vx = np.mgrid[0:N + 1, 0:N + 1].astype(float); V = (N + 1, N + 1)
d = wall_dist(vx, vy, False); river = cv2.remap(line_dist(RIVER).astype(np.float32), (vx * Q).astype(np.float32), (vy * Q).astype(np.float32), cv2.INTER_LINEAR, borderMode=cv2.BORDER_REPLICATE)
bed = smooth(3.3, 1.9, river + (fbm(V, 5, 77) - .5) * 1.6) * smooth(.4, 1.6, d)
if MARINER: d = np.minimum(d, 99); d = wall_dist(vx, vy, False, False)
h = smooth(.35, -1.5, d) * (2.5 + 1.3 * fbm(V, 7, 21)) + smooth(-1.7, -3.0, d) * (1.3 + fbm(V, 9, 22)) + smooth(-4, -9, d) * 2.5      # two ledges
h += (fbm(V, 16, 11) - .5) * 1.0 * smooth(0, 3, d) + bowl_h(vx, vy) * smooth(.5, 2, d) - bed * .75
r0 = np.hypot(vx - C, vy - C); h -= 0 if MARINER or SEA or POLE else .8 * smooth(18, 13, r0)
if MARINER: h -= drop(vx, vy)
if POLE: h += .20 * np.sin((vx * .8 - vy * .35) * .9 + fbm(V, 18, 5) * 8) * smooth(.5, 3, d)                                   # wind in the snow
if OLYMPUS: LV = lava(vx, vy); h -= smooth(-1.0, .8, LV) * (.9 + smooth(3, .5, np.abs(h)) * h * 0); h = np.where(LV > .8, np.minimum(h, -.55), h)
if SEA: h -= .5 * smooth(42, 12, r0) - .22 * np.sin((vx * .55 + vy * .83) * .55 + fbm(V, 22, 5) * 9) * smooth(.5, 3, d)      # long waves of the sea floor
for sx, sy in starts: w = smooth(11, 6, np.hypot(vx - sx, vy - sy)); h = h * (1 - w)
for t in res: w = smooth(3.4, 1.8, np.hypot(vx - t["x"], vy - t["y"])); h = h * (1 - w) + h[int(t["y"]), int(t["x"])] * w

# ---- things that stand on the map: [x, y, scale, degrees, model] ----
props = []; SHOW = [["rocket", "lander", "dome"], ["basalt", "spires", "boulder", "spires", "basalt", "boulder"], ["digger", "tower", "rover", "panels", "cargo", "tower"], ["arch", "mesa", "basalt", "arch", "spires", "mesa"]]
def put(p, s, name, deg=None): props.append([round(float(p[0]), 2), round(float(p[1]), 2), round(float(s), 2), int(rng.integers(0, 360) if deg is None else deg), name])
for (rr, deg, s), names in zip(MARKS, SHOW):
    n = 0
    for k in range(3):
        for sg in ((1, -1) if deg else (1,)): put(world(rr, deg * sg, k), 1, names[n]); n += 1
put((C, C), 1, "volcano") if not MARINER and not SEA and not POLE else put((C, C), 1.45, "arch" if MARINER else "dome" if POLE else "rocket", 40)
far = lambda p, m: all(np.hypot(p[0] - a, p[1] - b) > 10 for a, b in starts) and all(np.hypot(p[0] - q["x"], p[1] - q["y"]) > m for q in res) and all(np.hypot(p[0] - a, p[1] - b) > m for a, b in thermals)
D2 = wall_dist(vx, vy)
if OLYMPUS: D2 = np.minimum(D2, np.where(lava(vx, vy) > -1, -99, 99)); D2 = np.where(D2 < -50, .0, D2)      # nothing lies in the lava
def scatter(n, name, size, ok, m=3.2):
    i = t = 0
    while i < n and t < 90000:
        t += 1; p = 2 + rng.random(2) * (N - 4); v = float(D2[int(round(p[1])), int(round(p[0]))])
        if ok(v, p) and far(p, m): put(p, rng.uniform(*size), name); i += 1
    if i < n: print("only", i, name)
inside = lambda p: np.hypot(p[0] - C, p[1] - C) < OUT_R + 6
scatter(110, "rock", (.6, 1.4), lambda v, p: -2.4 < v < -.3 and inside(p))
scatter(560, "rock", (.16, .5), lambda v, p: .15 < v < 2.4 or (v > 2.4 and rng.random() < .10))
scatter(46, "cliff", (.6, .95), lambda v, p: -1.9 < v < -.9 and inside(p))
scatter(26, "mesa", (.45, .8), lambda v, p: v < -3.5 and inside(p))
scatter(26, "spires", (.5, .9), lambda v, p: v < -2.4 and inside(p))
scatter(60, "rubble", (.6, 1.1), lambda v, p: .1 < v < 1.4)
scatter(34, "boulder", (.45, .8), lambda v, p: -1.6 < v < -.5)
scatter(26, "basalt", (.4, .7), lambda v, p: v < -.8 and inside(p))
near_ice = lambda p, d: any(r["type"] == "ice" and np.hypot(p[0] - r["x"], p[1] - r["y"]) < d for r in res)
scatter(26, "frost", (.45, .85), lambda v, p: -1.8 < v < -.4 and near_ice(p, 13) and np.hypot(p[0] - C, p[1] - C) > 8)
for name, n in (("pipe", 7), ("cargo", 8), ("panels", 5), ("rover", 4)): scatter(n, name, (.5, .6), lambda v, p: -1.2 < v < -.55 and inside(p))      # wrecks at the walls

LOOK = {"pole": {"tiles": "pole", "mood": [.74, .76, .80], "stone": [1.0, 1.06, 1.14], "earth": [.95, 1.05, 1.18], "grey": .85, "bg": [.05, .06, .085]},
        "olympus": {"tiles": "lava", "molten": True, "mood": [1.12, 1.10, 1.14], "stone": [1.45, 1.36, 1.36], "earth": [.56, .52, .53], "grey": .75, "bg": [.05, .025, .02]}}.get(NAME)
json.dump({**({"look": LOOK} if LOOK else {}), "name": NAME, "size": N, "blocked": ["".join("1" if v else "0" for v in row) for row in blocked],
           "heights": [int(round(v * 100)) for v in h.ravel()], "starts": starts, "resources": res, "thermals": thermals, "props": props},
          open(f"assets/levels/{NAME}.json", "w"), separators=(",", ":"))

# ---- where which ground is, and the painted light and colour over it ----
T = 2048; s = N / T; H = T // 2
ty, tx = (np.mgrid[0:H, 0:H].astype(np.float32) + .5) * s * 2; fx, fy = tx.astype(float), ty.astype(float)
dt = wall_dist(fx, fy, False, False).astype(np.float32); hs = cv2.remap(h.astype(np.float32), tx, ty, cv2.INTER_CUBIC)
at = lambda im: cv2.remap(im.astype(np.float32), tx * Q, ty * Q, cv2.INTER_LINEAR)
n1, n2, n3, n4 = fbm((H, H), 170, 31), fbm((H, H), 40, 41), fbm((H, H), 110, 61), fbm((H, H), 9, 51, 2)
near = lambda x, y: np.hypot(tx - x, ty - y) + (n2 - .5) * 7
sand, clay, basalt, frost = [np.zeros((H, H), np.float32) for _ in range(4)]
sand = np.maximum(sand, smooth(.56, .68, n1)); clay = np.maximum(clay, smooth(.66, .74, n3) * .9)
rv = at(line_dist(RIVER)); clay = np.maximum(clay, smooth(3.6, 2.2, rv + (n2 - .5) * 3)); sand *= smooth(2.5, 5, rv)
big = [("frost", 70, 60), ("basalt", 70, 180), ("sand", 70, 300)]        # every expansion has its own land
if MARINER: big = [("clay", 42, 60), ("clay", 42, 180), ("clay", 42, 300), ("basalt", 72, 60), ("basalt", 72, 180), ("basalt", 72, 300), ("sand", 60, 25), ("sand", 60, 145), ("sand", 60, 265)]
if SEA: big = [("frost", 60, 55), ("frost", 60, 175), ("frost", 60, 295), ("frost", 38, 333), ("frost", 38, 93), ("frost", 38, 213), ("frost", 77, 24), ("frost", 77, 144), ("frost", 77, 264), ("sand", 50, 20), ("sand", 50, 140), ("sand", 50, 260)]
if POLE: big = [(n, r_, a_ + 120 * k) for k in range(3) for n, r_, a_ in (("frost", 62, 51), ("frost", 38, 14), ("frost", 30, 74), ("clay", 48, 80), ("basalt", 77, 54), ("sand", 74, 24))]
if OLYMPUS: big = [(n, r_, a_ + 120 * k) for k in range(3) for n, r_, a_ in (("basalt", 50, 45), ("basalt", 50, -45), ("clay", 72, 58), ("clay", 28, 60), ("sand", 74, 24), ("sand", 44, 12))]
for kind, rr, deg in big:
    p = pol(rr, deg); w = smooth(17, 9, near(*p))
    if kind == "frost": frost = np.maximum(frost, w)
    elif kind == "basalt": basalt = np.maximum(basalt, w)
    elif kind == "clay": clay = np.maximum(clay, w * .95)
    else: sand = np.maximum(sand, w)
for q in res:
    w = smooth(5.6, 2.6, near(q["x"], q["y"]))
    if q["type"] == "ice": frost = np.maximum(frost, w)
    else: basalt = np.maximum(basalt, w * .8)
for a, b in thermals: basalt = np.maximum(basalt, smooth(4.4, 1.8, near(a, b)))
basalt = np.maximum(basalt, smooth(12, 5, near(C, C))); basalt = np.maximum(basalt, smooth(.66, .74, fbm((H, H), 75, 91)) * smooth(-1, 1, dt))
frost *= 1 - basalt * .0; basalt = np.where(frost > basalt, 0, basalt); frost = np.where(basalt > 0, 0, frost)
road = at(line_dist(TRACKS)) + (n2 - .5) * 1.3; rd = smooth(1.9, .9, road) * smooth(.3, 1.5, dt)
sand *= 1 - rd * .85; clay *= 1 - rd * .8; basalt *= 1 - rd * .55; frost *= 1 - rd * .45
b = .5 + basalt * .5 - frost * .5
splat = np.clip(np.dstack([sand, clay, b]) * 255 + .5, 0, 255).astype(np.uint8)[..., ::-1]
if OLYMPUS: LQ = lava(fx, fy); splat = np.dstack([splat, np.clip(255 - smooth(-.9, .9, LQ + (n4 - .5) * .9) * 255, 0, 255).astype(np.uint8)])      # no alpha: lava
cv2.imwrite(f"assets/textures/{NAME}_splat.png", splat)

ONE = 150.0                                                             # this grey in the picture means "as the tile is"
def mul(m, *c, k=1.0): return (1 + (np.array(c, np.float32) - 1) * (m * k)[..., None])
g = np.ones((H, H, 3), np.float32) * (.92 + .22 * n1 + .16 * (n2 - .5))[..., None]
g *= mul(smooth(.5, .75, n2), .86, .74, .66, k=.55) * mul(smooth(.58, .8, n3), 1.12, 1.05, .98)
for t0 in (.42, -.42):                                                  # two ruts of the wheels
    raw = at(line_dist(TRACKS)); g *= mul(smooth(.22, .06, np.abs(raw - abs(t0) - .12)) * smooth(.3, 1.2, dt), .74, .68, .64, k=.42)
bank = smooth(1.0, .0, np.abs(rv + (n2 - .5) * 3 - 3.0)); g *= mul(bank * smooth(.5, 2, dt), .62, .55, .52, k=.75); g *= mul(smooth(3.0, 1.6, rv) * smooth(.5, 2, dt), 1.10, 1.12, 1.16)      # the dry river: dark bank, pale bed
g *= mul(rd, 1.05, 1.02, 1.0)
if MARINER: dp = smooth(.8, DEEP, drop(fx, fy)).astype(np.float32); g *= mul(dp, .86, .74, .70, k=.8) * mul(1 - dp, 1.08, 1.03, .98)      # the deep is darker and redder than the plateau
if SEA: g *= np.array([1.02, 1.06, 1.14], np.float32)       # old salt
if POLE: g = g * .35 + g.mean(2, keepdims=True) * .65 * np.array([.98, 1.0, 1.05], np.float32); g *= mul(smooth(.60, .78, fbm((H, H), 60, 19)), 1.0, .80, .68, k=.5)      # rusty dust on the snow
if OLYMPUS: g = g * .45 + g.mean(2, keepdims=True) * .55; g *= mul(smooth(-9, -.5, LQ), 1.45, .92, .74, k=.65)                                      # the ground glows by the rivers
sun = np.array([-.62, -.55]); gy, gx = np.gradient(cv2.GaussianBlur(hs, (0, 0), 1.2), 2 * s); lit = np.clip(-(gx * -sun[0] + gy * -sun[1]), -1, 1)      # painted sun on dunes, bowls and banks
g *= (1 + .55 * np.clip(-lit, -.55, .45) * smooth(-.2, .8, dt))[..., None]
g *= (1 - .34 * smooth(1.5, .1, dt) * smooth(-.5, .1, dt))[..., None]                       # contact shadow at the foot
g *= mul(smooth(-.7, -1.6, dt), *((1.06, 1.08, 1.12) if POLE else (1.05, .86, .78))) * (1 - .30 * smooth(-3, -9, dt))[..., None]  # tops of the walls are redder
crack = smooth(.035, .0, np.abs(n4 - .5)) * smooth(7.5, 4, np.hypot(tx - C, ty - C)) * smooth(-1, .3, dt)
for a, bb in thermals: crack = np.maximum(crack, smooth(.05, .0, np.abs(n4 - .5)) * smooth(2.6, 1.0, np.hypot(tx - a, ty - bb)))
g = g * (1 - crack[..., None]) + np.array([1.72, 1.0, .42], np.float32) * crack[..., None]
cv2.imwrite(f"assets/textures/{NAME}_tint.jpg", cv2.resize(np.clip(g * ONE, 0, 255), (T, T), interpolation=cv2.INTER_CUBIC).clip(0, 255).astype(np.uint8)[..., ::-1], [cv2.IMWRITE_JPEG_QUALITY, 92])
# the small map: average colours of the tiles
col = lambda *c: np.array(c, np.float32); P0, P1, P2, P3, P4, PW = {"pole": (col(206, 214, 226), col(226, 230, 236), col(170, 184, 204), col(112, 112, 118), col(120, 168, 214), col(74, 104, 142)), "olympus": (col(106, 88, 84), col(128, 106, 98), col(84, 72, 72), col(60, 54, 54), col(190, 204, 222), col(38, 26, 26))}.get(NAME, (col(196, 116, 78), col(222, 150, 100), col(170, 98, 74), col(88, 76, 72), col(196, 206, 222), col(112, 48, 34)))
m = np.broadcast_to(P0, (H, H, 3)).copy()
for w, c in ((sand, P1), (clay, P2), (basalt, P3), (frost, P4)): m = m * (1 - w[..., None] * .85) + c * w[..., None] * .85
wl = smooth(.3, -.3, dt)[..., None]; m = m * (1 - wl) + PW * wl
if OLYMPUS: ll = smooth(-.6, .4, LQ)[..., None]; m = m * (1 - ll) + col(255, 120, 30) * ll
cv2.imwrite(f"assets/textures/{NAME}_mini.jpg", cv2.resize(np.clip(m * g, 0, 255), (512, 512), interpolation=cv2.INTER_AREA).astype(np.uint8)[..., ::-1], [cv2.IMWRITE_JPEG_QUALITY, 90])
from collections import Counter
print("DONE map", N, "blocked", round(float(blocked.mean()), 3), "resources", len(res), "thermals", len(thermals), "props", len(props), dict(Counter(p[4] for p in props)))
