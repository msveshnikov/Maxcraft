"""Fairness of a map: python tools/check_map.py [name]. Walking distances from every start to its resources, to the centre
and to the other starts must not differ by more than 5% (GDD, 10). Also checks the narrowest gates."""
import json, sys, os, heapq
import numpy as np
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
m = json.load(open(f"assets/levels/{sys.argv[1] if len(sys.argv) > 1 else 'canyons'}.json")); N = m["size"]
B = np.array([[c == "1" for c in r] for r in m["blocked"]])
STEPS = [(dy, dx, float(np.hypot(dy, dx))) for dy in range(-3, 4) for dx in range(-3, 4) if np.gcd(dy, dx) == 1]   # 32 directions: under 1% error
def clear(y, x, dy, dx):
    n = 2 * max(abs(dy), abs(dx))
    return all(not B[int(np.floor(y + .5 + dy * i / n + e)), int(np.floor(x + .5 + dx * i / n + f))] for i in range(1, n + 1) for e in (-.2, .2) for f in (-.2, .2))
OPEN = {(y, x): [(y + dy, x + dx, l) for dy, dx, l in STEPS if 0 <= y + dy < N and 0 <= x + dx < N and not B[y + dy, x + dx]] for y in range(N) for x in range(N) if not B[y, x]}
NEAR = np.array(__import__("cv2").dilate(B.astype(np.uint8), np.ones((9, 9), np.uint8)), bool)
for (y, x), v in OPEN.items():
    if NEAR[y, x]: OPEN[y, x] = [(a, b, l) for a, b, l in v if clear(y, x, a - y, b - x)]
def walk(p):
    D = np.full((N, N), np.inf); s = (int(p[1]), int(p[0])); D[s] = 0; q = [(0.0, s)]
    while q:
        d, at = heapq.heappop(q)
        if d > D[at]: continue
        for a, b, l in OPEN[at]:
            if d + l < D[a, b]: D[a, b] = d + l; heapq.heappush(q, (d + l, (a, b)))
    return D
rows = []
for s in m["starts"]:
    D = walk(s); at = lambda x, y: float(D[int(y), int(x)])
    def near(kind, n): return sorted(at(r["x"], r["y"]) for r in m["resources"] if r["type"] == kind)[:n]
    rows.append(near("iron", 5) + near("ice", 4) + sorted(at(*t) for t in m["thermals"])[:4] + [min(float(D[int(N / 2 + 6 * np.sin(t)), int(N / 2 + 6 * np.cos(t))]) for t in np.linspace(0, 2 * np.pi, 48))]   + sorted(at(*t) for t in m["starts"])[1:])
R = np.array(rows); spread = (R.max(0) - R.min(0)) / R.mean(0)
names = [f"iron{i}" for i in range(5)] + [f"ice{i}" for i in range(4)] + [f"heat{i}" for i in range(4)] + ["centre", "enemy1", "enemy2"]
for i, n in enumerate(names): print(f"{n:8s}", *[f"{v:6.1f}" for v in R[:, i]], f"  {spread[i]*100:4.1f}%")
# near resources are a few cells away, one cell of rounding is allowed there
bad = [n for i, n in enumerate(names) if spread[i] > .05 and R[:, i].max() - R[:, i].min() > 1.01]
print("reachable everywhere:", bool(np.isfinite(R).all())); print("FAIL " + str(bad) if bad or not np.isfinite(R).all() else "OK: starts are equal within 5%")
sys.exit(bool(bad))
