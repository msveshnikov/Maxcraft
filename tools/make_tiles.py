"""Seamless ground tiles from the painted sheets: python tools/make_tiles.py [pole | lava]
concept/sheets/map_ground.jpg (2x2) and map_cliff.jpg -> assets/textures/g_{sand,clay,basalt,frost,soil,cliff}.jpg"""
import cv2, numpy as np, os, sys
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))

def close_x(a, ov):
    """The right strip is laid over the left one along the least visible line, so the tile closes on itself."""
    h, w = a.shape[:2]; L, R = a[:, :ov].astype(np.float32), a[:, w - ov:].astype(np.float32)
    e = cv2.GaussianBlur(((L - R) ** 2).sum(2), (0, 0), 1.5); D = e.copy()
    # the line has to start and end at the same place, or the other direction would not close
    best = None
    for s in range(8, ov - 8, 6):
        D = np.full_like(e, 1e12); D[0, s] = e[0, s]
        for y in range(1, h):
            p = np.pad(D[y - 1], 1, constant_values=1e12); D[y] = e[y] + np.minimum(np.minimum(p[:-2], p[1:-1]), p[2:])
        c = D[h - 1, max(s - 1, 0):s + 2].min()
        if best is None or c < best[0]: best = (c, s, D)
    _, s, D = best; x = s; cut = np.zeros(h, int)
    for y in range(h - 1, -1, -1):
        cut[y] = x
        if y: lo = max(x - 1, 0); x = lo + int(np.argmin(D[y - 1, lo:x + 2]))
    m = np.clip((np.arange(ov)[None] - cut[:, None]) / 5 + .5, 0, 1)[..., None]
    out = a[:, :w - ov].astype(np.float32).copy(); out[:, :ov] = R * (1 - m) + L * m
    return out

def tile(a, ov): return close_x(close_x(a, ov).transpose(1, 0, 2), ov).transpose(1, 0, 2)
def flat(a, r, k):
    """Takes away the big light and dark areas, which would show the repetition."""
    p = np.pad(a, ((r, r), (r, r), (0, 0)), mode="wrap"); b = cv2.GaussianBlur(p, (0, 0), r / 2)[r:-r, r:-r]; return a - (b - b.mean((0, 1))) * k

def save(t):
    for k, v in t.items():
        n = 1024 if "cliff" in k else 512
        v = cv2.resize(np.clip(v, 0, 255).astype(np.uint8), (n, n), interpolation=cv2.INTER_AREA if v.shape[0] > n else cv2.INTER_CUBIC)
        cv2.imwrite(f"assets/textures/g_{k}.jpg", v, [cv2.IMWRITE_JPEG_QUALITY, 90]); print(k, v.reshape(-1, 3).mean(0).round()[::-1])
if len(sys.argv) > 1:                                                   # pole | lava: concept/sheets/<name>_ground.png (2x2) and <name>_cliff.png
    n = sys.argv[1]; g = cv2.imread(f"concept/sheets/{n}_ground.png"); H, W = g.shape[0] // 2, g.shape[1] // 2; m = 14; s = min(H, W) - 2 * m
    q = lambda y, x: g[y * H + m:y * H + m + s, x * W + (W - s) // 2:x * W + (W - s) // 2 + s]
    a, b, c, d = [tile(q(*p), 80) for p in ((0, 0), (0, 1), (1, 0), (1, 1))]; soil = flat(flat(a, 16, .7), 80, 1.0)
    t = {"soil": soil, "sand": a, "basalt": flat(c, 60, .5), **({"frost": flat(b, 70, .5), "clay": d} if n == "pole" else {"clay": flat(b, 70, .5), "lava": d})}
    c = cv2.imread(f"concept/sheets/{n}_cliff.png"); e = min(c.shape[:2]); t["cliff"] = tile(c[:e, (c.shape[1] - e) // 2:(c.shape[1] + e) // 2], 100)
    if n == "lava":                                                      # its ice is the ice of the pole, darker
        p = cv2.imread("concept/sheets/pole_ground.png"); h, w = p.shape[0] // 2, p.shape[1] // 2; t["frost"] = flat(tile(p[m:h - m, w + m:w + h - m], 80), 70, .5) * .72
    save({f"{n}_{k}": v for k, v in t.items()}); sys.exit()
g = cv2.imread("concept/sheets/map_ground.jpg"); q = lambda y, x: g[y:y + 500, x:x + 500]
t = {"sand": tile(q(4, 4), 90), "clay": tile(q(4, 520), 90), "basalt": flat(tile(q(520, 4), 90), 60, .5), "frost": tile(q(520, 520), 90)}
soil = tile(q(4, 4), 90); t["soil"] = flat(flat(soil, 16, .8), 80, 1.0)                     # the sand without its waves
c = cv2.imread("concept/sheets/map_cliff.jpg"); t["cliff"] = tile(c, 60)
for k, v in t.items():
    n = 1024 if k == "cliff" else 512
    v = cv2.resize(np.clip(v, 0, 255).astype(np.uint8), (n, n), interpolation=cv2.INTER_AREA if v.shape[0] > n else cv2.INTER_CUBIC)
    cv2.imwrite(f"assets/textures/g_{k}.jpg", v, [cv2.IMWRITE_JPEG_QUALITY, 90]); print(k, v.reshape(-1, 3).mean(0).round()[::-1])
s = np.vstack([np.hstack([np.tile(cv2.resize(cv2.imread(f"assets/textures/g_{k}.jpg"), (256, 256)), (2, 2, 1)) for k in r]) for r in (("sand", "clay", "basalt"), ("frost", "soil", "cliff"))])
cv2.imwrite("renders/tiles.jpg", s)
